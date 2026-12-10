-- ProvisioningTrainer's connection to the game: builds the planner input from the live state and
-- turns the plan's next step into a craft at the cooking fire.

local NS = ProvisioningTrainer
local Game = {}
NS.Game = Game
local Core, Candidates, Catalogue = NS.Core, NS.Candidates, NS.Catalogue

-- Recipe Quality has no engine getter; this is its ability id (as LibLazyCrafting uses), with a
-- fallback search for the provisioning passive with four ranks that is not Recipe Improvement.
local RECIPE_QUALITY_ABILITY_ID = 69953

function Game.Passives()
    local improvementData = NS.Skill.SkillDataForAbility(GetTradeskillLevelPassiveAbilityId(CRAFTING_TYPE_PROVISIONING))
    local qualityData = NS.Skill.SkillDataForAbility(RECIPE_QUALITY_ABILITY_ID)
    if not qualityData or qualityData == improvementData then
        qualityData = nil
        local line = NS.Skill.LineData()
        for i = 1, line and line:GetNumSkills() or 0 do
            local sd = line:GetSkillDataByIndex(i)
            if sd and sd ~= improvementData and sd:IsPassive() and sd:GetNumRanks() == 4 then
                qualityData = sd
                break
            end
        end
    end
    local improvement = NS.Skill.Passive("improvement", improvementData, NON_COMBAT_BONUS_PROVISIONING_LEVEL)
    local quality = NS.Skill.Passive("quality", qualityData, NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL)
    return improvement, quality
end

local function vendorLists()
    local lists = {}
    for id, vendors in pairs(NS.Store.VendorsByRecipe()) do
        local names = {}
        for vendor in pairs(vendors) do names[#names + 1] = vendor end
        table.sort(names)
        lists[id] = names
    end
    return lists
end

local function recipePrice(recipeItemId)
    if NS.Inventory.Count(recipeItemId) > 0 then return 0, "npc" end -- already bought, not learned
    local vendorPrice = NS.Store.KnownVendorPrice(recipeItemId)
    local price, source = NS.Prices.Get(recipeItemId)
    if vendorPrice and (not price or vendorPrice <= price) then return vendorPrice, "npc" end
    if price then return price, (source == "npc") and "npc" or "trader" end
    return nil
end

-- XP per craft: measured on this account for the dish's level, else the built-in table (scaled by
-- the player's measured bonus), else a guess at the same 300 XP per level, never below what a
-- lower level is known to give.
local function makeXpFor()
    local boost = NS.xpModel:Boost()
    local known = {}
    for _, key in ipairs(NS.xpModel:Keys()) do
        local level = tonumber(tostring(key):match("^L(%d+)$"))
        local xp = NS.xpModel:Get(key)
        if level and xp then known[#known + 1] = { level = level, xp = xp } end
    end
    return function(recipe)
        local xp, record = NS.xpModel:Get(Candidates.XpKey(recipe))
        if xp then return xp, NS.XpModel.SourceOf(record) end
        local guess = Candidates.EstimateXp(recipe) * boost
        local level = ((recipe.foodCP or 0) > 0) and 51 or (recipe.foodLevel or 1)
        for _, m in ipairs(known) do
            if m.level < level then guess = math.max(guess, m.xp) end
        end
        return math.max(1, math.floor(guess)), "estimate"
    end
end

function Game.BuildPlan()
    local progress = NS.Skill.Progress()
    if not progress or progress.maxRank == 0 then return nil, "skill data is not loaded yet" end
    local catalogue, why = Catalogue.Get()
    if not catalogue then return nil, why end
    local improvement, quality = Game.Passives()
    if not improvement then return nil, "could not find the Recipe Improvement passive" end

    local settings = NS.settings
    local prices, owned, seen = {}, {}, {}
    local recipes = {}
    for _, base in ipairs(catalogue) do
        local r = Core.ShallowCopy(base)
        r.known = Catalogue.IsKnown(base)
        if not r.known then r.price, r.source = recipePrice(r.recipeItemId) end
        local affordable = true
        for _, ing in ipairs(r.ingredients) do
            if not seen[ing.id] then
                seen[ing.id] = true
                prices[ing.id] = NS.Prices.Get(ing.id)
                owned[ing.id] = NS.Inventory.Count(ing.id)
            end
            local p = prices[ing.id]
            if p and settings.maxUnitPrice and p > settings.maxUnitPrice then affordable = false end
        end
        if affordable and (r.known or settings.buyRecipes) then recipes[#recipes + 1] = r end
    end

    local candidates = Candidates.Build(recipes, { xpFor = makeXpFor() })
    local plan = NS.Planner.Run({
        currentRank = progress.rank, currentXP = progress.xp, maxRank = Core.TargetRank(progress),
        rankStartXP = progress.rankStartXP, passives = { improvement, quality },
        pointsAvailable = GetAvailableSkillPoints(),
        candidates = candidates, prices = prices, owned = owned, ownedValue = settings.ownedValue,
    })
    return plan, progress, { improvement = improvement, quality = quality, recipes = recipes, prices = prices }
end

local function dueSpendFrom(plan, ctx)
    local nextAction = NS.Planner.NextAction(plan)
    if nextAction and #nextAction.buys > 0 then
        local b = nextAction.buys[1]
        local passive = (b.passive == "quality") and ctx.quality or ctx.improvement
        return passive.skillData, string.format("%s rank %d", passive.name, b.rank)
    end
    return nil
end

local function findInBackpack(itemId)
    for slot = 0, (GetBagSize(BAG_BACKPACK) or 0) - 1 do
        if GetItemId(BAG_BACKPACK, slot) == itemId then return slot end
    end
    return nil
end

-- opts.dry: describe the step without doing anything (no recipe is learned).
function Game.NextAction(opts)
    opts = opts or {}
    local plan, progress, ctx = Game.BuildPlan()
    if not plan then return nil, progress end
    if plan.complete and #plan.segments == 0 then
        local target = Core.TargetRank(progress)
        if target < progress.maxRank then
            return { kind = "done", message = string.format("Provisioning has reached rank %d, the target (%s start 50 to go on).", target, NS.slash) }
        end
        return { kind = "done", message = "Provisioning is at the maximum rank." }
    end
    local skillData, name = dueSpendFrom(plan, ctx)
    if skillData then return { kind = "spend", skillData = skillData, name = name } end

    local nextAction = NS.Planner.NextAction(plan)
    local step = nextAction and nextAction.step
    if not step then return nil, plan.warnings[1] or "no recipe can be crafted" end
    local recipe = step.candidate.recipe

    if not recipe.known then
        local slot = findInBackpack(recipe.recipeItemId)
        if slot and NS.settings.autoLearn and not IsUnitInCombat("player") then
            if opts.dry then return { kind = "wait", ms = 0, label = "learn the recipe for " .. recipe.name } end
            CallSecureProtected("UseItem", BAG_BACKPACK, slot)
            Core.Print("Learning %s.", recipe.name)
            return { kind = "wait", ms = 1000 }
        end
        return nil, string.format("the plan needs the recipe for %s (%s shop shows where to buy it)", recipe.name, NS.slash)
    end

    local listIndex, recipeIndex = recipe.listIndex, recipe.recipeIndex
    local maxIterations = GetMaxIterationsPossibleForRecipe(listIndex, recipeIndex) or 0
    local n = math.min(step.crafts, NS.settings.batchSize, maxIterations)
    if step.candidate.xpSource == "estimate" then n = math.min(n, 1) end -- measure before committing
    if NS.Inventory.FreeSlots() < NS.settings.minFreeSlots then
        return nil, string.format("fewer than %d free bag slots", NS.settings.minFreeSlots)
    end
    if n < 1 then
        local missing
        for _, ing in ipairs(recipe.ingredients) do
            if NS.Inventory.Count(ing.id) < ing.qty then missing = ing.id break end
        end
        if missing then
            return nil, string.format("out of %s; buy it (%s buy shows the list) and start again", Core.ItemName(missing), NS.slash)
        end
        return nil, "the game allows no craft of " .. recipe.name .. " right now"
    end

    return {
        kind = "craft", label = recipe.name, iterations = n, xpKey = Candidates.XpKey(recipe),
        Craft = function(k) CraftProvisionerItem(listIndex, recipeIndex, k) end,
    }
end

function Game.OnCraftCompleted(action, iterations, inspiration)
    if not iterations or iterations < 1 or not inspiration or inspiration <= 0 then return end
    local progress = NS.Skill.Progress()
    NS.xpModel:Record(action.xpKey, inspiration / iterations, { rank = progress and progress.rank })
end

-- What a craft (by hand or by any addon) will be measured as. Same arguments as CraftProvisionerItem.
function Game.DescribeCraft(listIndex, recipeIndex, n)
    if not Catalogue.Get() then return nil end
    local recipe = Catalogue.ByIndices(listIndex, recipeIndex)
    if not recipe then return nil end
    return { xpKey = Candidates.XpKey(recipe), iterations = n or 1 }
end

function Game.CheckLines(plan, progress, ctx)
    local lines = {}
    for _, p in ipairs({ ctx.improvement, ctx.quality }) do
        if p then lines[#lines + 1] = string.format("%s: rank %d bought, level %d.", p.name, p.purchased, p.level) end
    end
    if not ctx.quality then lines[#lines + 1] = "|cFF8040Recipe Quality passive not found; recipes that need it are left out of the plan.|r" end
    local known = 0
    for _, r in ipairs(ctx.recipes) do if r.known then known = known + 1 end end
    lines[#lines + 1] = string.format("Recipes: %d known, %d on the plan still to buy.", known, #(plan.oneOffs or {}))
    for _, g in ipairs(Candidates.ShoppingByVendor(plan, vendorLists())) do
        lines[#lines + 1] = string.format("  %d at %s (%s)", #g.items, g.where, Core.FormatGold(g.gold))
    end
    local estimated = 0
    for _, seg in ipairs(plan.segments) do if seg.estimated then estimated = estimated + 1 end end
    if estimated > 0 then
        lines[#lines + 1] = "XP per recipe is estimated until crafted once; the first craft of each kind is a single one to measure it."
    end
    if not NS.settings.spendPoints then
        lines[#lines + 1] = "Skill points are not spent automatically (" .. NS.slash .. " set spendPoints true)."
    end
    return lines
end

function Game.ShopLines()
    local plan, why = Game.BuildPlan()
    if not plan then return { "No plan: " .. tostring(why) } end
    local lines = {}
    local groups = Candidates.ShoppingByVendor(plan, vendorLists())
    if #groups == 0 then
        lines[#lines + 1] = "No recipes to buy: the plan uses recipes you know."
    end
    for _, g in ipairs(groups) do
        lines[#lines + 1] = string.format("|cFFFFFF%s|r: %d recipe(s), %s", g.where, #g.items, Core.FormatGold(g.gold))
        for _, o in ipairs(g.items) do
            lines[#lines + 1] = string.format("  %s %s", o.label, Core.FormatGold(o.cost))
        end
    end
    return lines
end

function Game.XpLines()
    local lines = NS.Commands.BonusLines()
    lines[#lines + 1] = "XP per craft by level of the dish (L = level, CP = champion points; quality does not count):"
    for _, key in ipairs(NS.xpModel:Keys()) do
        local xp, info = NS.xpModel:Get(key)
        if xp then
            local how = info.builtIn and "built-in" or string.format(info.n == 1 and "%d craft" or "%d crafts", info.n)
            lines[#lines + 1] = string.format("  %s: %s (%s%s)", key, Core.FormatNumber(xp), how,
                info.rank and string.format(", at rank %d", info.rank) or "")
        end
    end
    return lines
end

function Game.DumpLines()
    local lines = {}
    local progress = NS.Skill.Progress()
    if progress then
        lines[#lines + 1] = string.format("%s rank %d, XP %d, max rank %d.", progress.name, progress.rank, progress.xp, progress.maxRank)
    end
    local improvement, quality = Game.Passives()
    if improvement then lines[#lines + 1] = NS.Skill.DescribePassive(improvement) end
    if quality then lines[#lines + 1] = NS.Skill.DescribePassive(quality) end
    local catalogue, why = Catalogue.Get()
    if catalogue then
        local byLevel = {}
        for _, r in ipairs(catalogue) do
            local k = Candidates.XpKey(r)
            byLevel[k] = (byLevel[k] or 0) + 1
        end
        local keys = {}
        for k in pairs(byLevel) do keys[#keys + 1] = k end
        table.sort(keys)
        local parts = {}
        for _, k in ipairs(keys) do parts[#parts + 1] = k .. ":" .. byLevel[k] end
        lines[#lines + 1] = string.format("%d recipes by dish level: %s", #catalogue, table.concat(parts, " "))
    else
        lines[#lines + 1] = "Catalogue: " .. tostring(why)
    end
    lines[#lines + 1] = string.format("Skill points available: %d.", GetAvailableSkillPoints())
    return lines
end
