-- Recipe merchants: remember which recipes each merchant sells (no addon ships that data), offer
-- to buy the ones the plan needs, and learn bought recipes.

local NS = ProvisioningTrainer
NS.Store = {}
local Store = NS.Store
local Core = NS.Core

local DIALOG = "PROVISIONINGTRAINER_BUY_RECIPES"
local BUY_TIMEOUT_MS = 3000
local LEARN_DELAY_MS = 400

local storeOpen = false
local queue, buying

local function vendorKey()
    local npc = GetUnitName("interact") or "?"
    local zone = GetPlayerActiveZoneName() or GetUnitZone("player") or "?"
    return string.format("%s (%s)", zo_strformat("<<1>>", npc), zo_strformat("<<1>>", zone))
end

-- recipeItemId -> { [vendorKey] = price }
function Store.VendorsByRecipe()
    local result = {}
    for vendor, info in pairs(NS.settings.vendors or {}) do
        for id, price in pairs(info.recipes or {}) do
            result[id] = result[id] or {}
            result[id][vendor] = price
        end
    end
    return result
end

-- Lowest price a visited merchant asks for a recipe, or nil.
function Store.KnownVendorPrice(recipeItemId)
    local best
    for _, info in pairs(NS.settings.vendors or {}) do
        local p = info.recipes and info.recipes[recipeItemId]
        if p and (not best or p < best) then best = p end
    end
    return best
end

-- { [recipeItemId] = { entryIndex, price } } for the open store.
local function scanStore()
    local found = {}
    for i = 1, GetNumStoreItems() do
        local link = GetStoreItemLink(i, LINK_STYLE_DEFAULT)
        if link and link ~= "" and GetItemLinkItemType(link) == ITEMTYPE_RECIPE then
            local _, _, _, price, _, _, _, _, _, currency1, currencyQty1 = GetStoreEntryInfo(i)
            local goldOnly = (currency1 == nil or currency1 == CURT_NONE or (currencyQty1 or 0) == 0)
            if goldOnly and price and price > 0 then
                found[GetItemLinkItemId(link)] = { entryIndex = i, price = price }
            end
        end
    end
    return found
end

local function recordStock(stock)
    local recipes, n = {}, 0
    for id, e in pairs(stock) do
        if NS.Catalogue.ByItemId(id) then
            recipes[id] = e.price
            n = n + 1
        end
    end
    if n > 0 then
        NS.settings.vendors[vendorKey()] = { recipes = recipes, seen = Core.Now() }
    end
    return n
end

-- Recipes the current plan wants that this store sells.
local function neededHere(stock)
    local plan = NS.Game.BuildPlan()
    if not plan then return {} end
    local wanted = {}
    for _, o in ipairs(plan.oneOffs or {}) do
        local e = stock[o.id]
        if e and NS.Inventory.Count(o.id) == 0 then
            wanted[#wanted + 1] = { id = o.id, entryIndex = e.entryIndex, price = e.price, label = o.label }
        end
    end
    return wanted
end

local function buyNext()
    if not storeOpen then queue = nil buying = false return end
    local item = queue and table.remove(queue, 1)
    if not item then
        buying = false
        Core.Print("Done buying recipes.")
        if NS.settings.autoLearn then zo_callLater(Store.LearnAll, LEARN_DELAY_MS) end
        return
    end
    if NS.Inventory.Gold() < item.price then
        buying = false
        queue = nil
        return Core.Print("Not enough gold for %s.", item.label)
    end
    buying = item
    BuyStoreItem(item.entryIndex, 1)
    zo_callLater(function()
        if buying == item then
            buying = false
            queue = nil
            Core.Print("No answer from the merchant for %s; stopped buying.", item.label)
        end
    end, BUY_TIMEOUT_MS)
end

function Store.BuyNeeded()
    if not storeOpen then return Core.Print("Talk to a merchant first.") end
    if buying then return end
    local wanted = neededHere(scanStore())
    if #wanted == 0 then return Core.Print("This merchant sells no recipe the plan needs.") end
    queue = wanted
    buyNext()
end

local function onBuyReceipt()
    if buying then
        buying = false
        zo_callLater(buyNext, 200)
    end
end

local function onOpenStore()
    storeOpen = true
    if not NS.Catalogue.Get() then return end
    local stock = scanStore()
    local n = recordStock(stock)
    if n == 0 then return end
    local wanted = neededHere(stock)
    if #wanted == 0 then return end
    local total = 0
    for _, w in ipairs(wanted) do total = total + w.price end
    Core.Print("This merchant sells %d recipe(s) on your plan for %s. %s buy-here buys them.", #wanted, Core.FormatGold(total), NS.slash)
    if NS.settings.offerToBuy then
        ZO_Dialogs_ShowDialog(DIALOG, nil, { mainTextParams = { #wanted, Core.FormatGold(total) } })
    end
end

local function onCloseStore()
    storeOpen = false
    queue = nil
    buying = false
end

-- Learns every unknown provisioning recipe in the backpack, one per short delay.
function Store.LearnAll()
    if IsUnitInCombat("player") then return Core.Print("Cannot learn recipes in combat.") end
    local slots = {}
    for slot = 0, (GetBagSize(BAG_BACKPACK) or 0) - 1 do
        local id = GetItemId(BAG_BACKPACK, slot)
        if id and id ~= 0 and GetItemType(BAG_BACKPACK, slot) == ITEMTYPE_RECIPE then
            local recipe = NS.Catalogue.ByItemId(id)
            if recipe and not NS.Catalogue.IsKnown(recipe) then slots[#slots + 1] = { slot = slot, name = recipe.name } end
        end
    end
    if #slots == 0 then return Core.Print("No unknown recipes in your bags.") end
    local i = 0
    local function nextOne()
        i = i + 1
        local s = slots[i]
        if not s then return end
        local ok = CallSecureProtected("UseItem", BAG_BACKPACK, s.slot)
        if ok then Core.Print("Learned: %s", s.name) else Core.Print("Could not learn %s.", s.name) end
        zo_callLater(nextOne, LEARN_DELAY_MS)
    end
    nextOne()
end

function Store.VendorLines()
    local lines = { "Merchants seen selling provisioning recipes:" }
    local names = {}
    for vendor in pairs(NS.settings.vendors or {}) do names[#names + 1] = vendor end
    table.sort(names)
    for _, vendor in ipairs(names) do
        local n = 0
        for _ in pairs(NS.settings.vendors[vendor].recipes or {}) do n = n + 1 end
        lines[#lines + 1] = string.format("  %s: %d recipes", vendor, n)
    end
    if #names == 0 then lines[#lines + 1] = "  none yet: talk to Chef and Brewer merchants in any city." end
    return lines
end

function Store.Init()
    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        title = { text = NS.title },
        mainText = { text = "Buy the <<1>> recipe(s) this merchant sells for your levelling plan, for <<2>>?" },
        buttons = {
            { text = SI_DIALOG_CONFIRM, callback = function() Store.BuyNeeded() end },
            { text = SI_DIALOG_CANCEL },
        },
    })
    EVENT_MANAGER:RegisterForEvent(NS.name .. "Store", EVENT_OPEN_STORE, onOpenStore)
    EVENT_MANAGER:RegisterForEvent(NS.name .. "Store", EVENT_CLOSE_STORE, onCloseStore)
    EVENT_MANAGER:RegisterForEvent(NS.name .. "Store", EVENT_BUY_RECEIPT, onBuyReceipt)
end
