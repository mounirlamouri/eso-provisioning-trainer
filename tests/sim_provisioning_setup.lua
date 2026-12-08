-- Fake provisioning mechanics, loaded before ProvisioningTrainer's files.

FAKE.levelPassiveId = { [CRAFTING_TYPE_PROVISIONING] = 2000 }
local improvement = FAKE.Passive(2000, "Recipe Improvement", { 1, 10, 20, 30, 40, 50 }, NON_COMBAT_BONUS_PROVISIONING_LEVEL)
local quality = FAKE.Passive(69952, "Recipe Quality", { 1, 10, 35, 50 }, NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL)
FAKE.lineSkills = { improvement, quality }
FAKE.points = 10

-- Recipes: for each Recipe Improvement level 1..6 and quality requirement 0..3, two recipes with
-- different ingredients and dish levels (as in the game: improvement 1 makes dishes up to level 15,
-- 2 up to 25, ... 5 level 50 and CP10, 6 CP150). Recipe item ids 3000+, results 9000+, ingredients
-- 500..529.
local FOOD = { { { 10, 0 }, { 15, 0 } }, { { 20, 0 }, { 25, 0 } }, { { 30, 0 }, { 35, 0 } },
               { { 40, 0 }, { 45, 0 } }, { { 50, 0 }, { 50, 10 } }, { { 50, 150 }, { 50, 150 } } }
FAKE.recipes, FAKE.recipeIds, FAKE.known, FAKE.backpack = {}, {}, {}, {}
do
    local n = 0
    for level = 1, 6 do
        for q = 0, 3 do
            for v = 1, 2 do
                n = n + 1
                local id = 3000 + n
                local ings = { { id = 500 + (n % 30), qty = 1 } }
                if q >= 1 then ings[2] = { id = 500 + ((n * 7) % 30), qty = 1 } end
                if ings[2] and ings[2].id == ings[1].id then ings[2].id = 500 + ((n + 1) % 30) end
                FAKE.recipes[id] = { id = id, level = level, q = q, quality = q + 1, list = level, index = q * 2 + v, ings = ings,
                    foodLevel = FOOD[level][v][1], foodCP = FOOD[level][v][2] }
                FAKE.recipeIds[#FAKE.recipeIds + 1] = id
            end
        end
    end
    -- One furnishing recipe that must be ignored.
    FAKE.recipes[3999] = { id = 3999, level = 1, q = 0, quality = 1, list = 9, index = 1, ings = { { id = 500, qty = 1 } }, furnishing = true, foodLevel = 1, foodCP = 0 }
    FAKE.recipeIds[#FAKE.recipeIds + 1] = 3999
    FAKE.known[3001] = true -- the character knows one basic recipe
end
local byIndex = {}
for id, r in pairs(FAKE.recipes) do byIndex[r.list .. ":" .. r.index] = r end
local function recipeOf(link) return FAKE.recipes[FAKE.idOf(link)] end
local function resultOf(link)
    local id = FAKE.idOf(link)
    return FAKE.recipes[id - 6000]
end

LibCharacterKnowledge = {
    ITEM_CATEGORY_RECIPE = 1,
    GetItemIdsForCategory = function(cat) return cat == 1 and FAKE.recipeIds or {} end,
}

local function link(id) return string.format("|H1:item:%d:0|h|h", id) end
function GetItemLinkGrantedRecipeIndices(l) local r = recipeOf(l) if r then return r.list, r.index end end
function GetRecipeInfo(list, index)
    local r = byIndex[list .. ":" .. index]
    return FAKE.known[r.id] or false, "R", #r.ings, r.level, r.q,
        r.furnishing and PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING or PROVISIONER_SPECIAL_INGREDIENT_TYPE_NONE,
        CRAFTING_TYPE_PROVISIONING, 6000 + r.id
end
function GetItemLinkRecipeNumTradeskillRequirements() return 1 end
function GetItemLinkRecipeTradeskillRequirement(l) return CRAFTING_TYPE_PROVISIONING, recipeOf(l).level end
function GetItemLinkRecipeQualityRequirement(l) return recipeOf(l).q end
function GetItemLinkRecipeResultItemLink(l) return link(recipeOf(l).id + 6000) end
function GetItemLinkFunctionalQuality(l) local r = resultOf(l) return r and r.quality or 1 end
function GetItemLinkRequiredLevel(l) local r = resultOf(l) return r and r.foodLevel or 0 end
function GetItemLinkRequiredChampionPoints(l) local r = resultOf(l) return r and r.foodCP or 0 end
function GetItemLinkItemType(l)
    local id = FAKE.idOf(l)
    if FAKE.recipes[id] then return ITEMTYPE_RECIPE end
    return ITEMTYPE_FOOD
end
function GetItemLinkRecipeNumIngredients(l) return #recipeOf(l).ings end
function GetItemLinkRecipeIngredientItemLink(l, i) return link(recipeOf(l).ings[i].id) end
function GetItemLinkRecipeIngredientInfo(l, i) local ing = recipeOf(l).ings[i] return "I", FAKE.inventory[ing.id] or 0, ing.qty end
function IsItemLinkRecipeKnown(l) return FAKE.known[FAKE.idOf(l)] or false end

-- The game's rule as researched: 300 XP per dish level, quality does not count. Champion food is
-- not documented; the fake gives it a value the addon cannot know, to exercise its estimates.
-- Times the character's inspiration bonus (FAKE.Multiplier).
local function xpFor(r)
    local base = (r.foodCP or 0) > 0 and 16500 or 300 * r.foodLevel
    return math.floor(base * FAKE.Multiplier() + 0.5)
end
function GetMaxIterationsPossibleForRecipe(list, index)
    local r = byIndex[list .. ":" .. index]
    if not FAKE.known[r.id] then return 0 end
    local n = 100
    for _, ing in ipairs(r.ings) do n = math.min(n, math.floor((FAKE.inventory[ing.id] or 0) / ing.qty)) end
    return n
end
function CraftProvisionerItem(list, index, n)
    local r = byIndex[list .. ":" .. index]
    assert(FAKE.known[r.id], "crafted an unknown recipe")
    assert(not r.furnishing, "crafted a furnishing recipe")
    assert(GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_LEVEL) >= r.level, "recipe level above the passive")
    assert(GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL) >= r.q, "recipe quality above the passive")
    assert(n >= 1 and n <= 100, "bad iteration count")
    for _, ing in ipairs(r.ings) do FAKE.Use(ing.id, ing.qty * n) end
    FAKE.GainXp(FAKE.zeroXp and 0 or xpFor(r), n)
end

-- Backpack (recipes only); everything else is in the craft bag.
function GetBagSize(bag) return bag == BAG_BACKPACK and #FAKE.backpack or 0 end
function GetItemId(bag, slot) return bag == BAG_BACKPACK and (FAKE.backpack[slot + 1] or 0) or 0 end
FAKE.GetItemId = GetItemId
function GetItemType(bag, slot) return FAKE.recipes[GetItemId(bag, slot)] and ITEMTYPE_RECIPE or 0 end
local baseStack = GetSlotStackSize
function GetSlotStackSize(bag, slot)
    if bag == BAG_BACKPACK then return FAKE.backpack[slot + 1] and 1 or 0 end
    return baseStack(bag, slot)
end
function FAKE.GiveRecipe(id)
    FAKE.backpack[#FAKE.backpack + 1] = id
    FAKE.inventory[id] = (FAKE.inventory[id] or 0) + 1
end
function CallSecureProtected(fnName, bag, slot)
    assert(fnName == "UseItem", "unexpected protected call " .. tostring(fnName))
    local id = FAKE.backpack[slot + 1]
    FAKE.backpack[slot + 1] = false -- slots keep their index, like the real bag
    assert(FAKE.recipes[id], "used something that is not a recipe")
    FAKE.inventory[id] = FAKE.inventory[id] - 1
    FAKE.known[id] = true
    FAKE.learned = (FAKE.learned or 0) + 1
    return true
end

-- A merchant selling every recipe with an odd id at a fixed price per level.
FAKE.store = {}
for _, id in ipairs(FAKE.recipeIds) do
    if id % 2 == 1 and not FAKE.recipes[id].furnishing then
        FAKE.store[#FAKE.store + 1] = { id = id, price = 270 * FAKE.recipes[id].level }
    end
end
function GetNumStoreItems() return #FAKE.store end
function GetStoreItemLink(i) return link(FAKE.store[i].id) end
function GetStoreEntryInfo(i) return "", "R", 1, FAKE.store[i].price, 0, true, true, 1, false, CURT_NONE, 0 end
function BuyStoreItem(i, q)
    FAKE.gold = (FAKE.gold or 1000000) - FAKE.store[i].price
    FAKE.GiveRecipe(FAKE.store[i].id)
    FAKE.bought = (FAKE.bought or 0) + 1
    zo_callLater(function() FAKE.Fire(EVENT_BUY_RECEIPT) end, 100)
end

FAKE.SetupPrices = function()
    for i = 500, 529 do FAKE.prices[i] = 3 + (i * 13) % 40 end
    -- Even-numbered recipes are only on guild traders, at market prices.
    for _, id in ipairs(FAKE.recipeIds) do
        if id % 2 == 0 then FAKE.prices[id] = 600 * FAKE.recipes[id].level end
    end
end

FAKE.XpFor = xpFor
