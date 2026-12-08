-- Builds the planner's craft options for provisioning. Pure Lua.
--
-- Every food and drink recipe is an option: known recipes directly, unknown ones with the recipe's
-- price as a one-off cost (only if the recipe has a price — it must be buyable to be planned).

local NS = TrainerCore_Target
NS.Candidates = NS.Candidates or {}
local Candidates = NS.Candidates

-- XP depends on the level of the food or drink made, not on its quality (see XpDefaults.lua).
-- Keys: "L<level>" for levels 1-50, "CP<points>" for champion food.
function Candidates.XpKey(recipe)
    if (recipe.foodCP or 0) > 0 then return string.format("CP%d", recipe.foodCP) end
    return string.format("L%d", recipe.foodLevel or 0)
end

-- recipes = { {
--   recipeItemId, name, known, levelReq, qualityReq, quality, foodLevel, foodCP,
--   ingredients = { { id, qty } },
--   price,            -- gold to buy the recipe, nil if no source is known
--   source,           -- "npc" | "trader" | nil
-- } }
-- args = { xpFor = function(recipe) -> xp, source; includeUnknown = true }
function Candidates.Build(recipes, args)
    local list = {}
    for _, r in ipairs(recipes) do
        local xp, source = args.xpFor(r)
        local usable = xp and xp > 0 and #r.ingredients > 0
        local oneOff
        if usable and not r.known then
            if args.includeUnknown == false or r.price == nil then
                usable = false
            else
                oneOff = { id = r.recipeItemId, cost = r.price, label = "Recipe: " .. (r.name or tostring(r.recipeItemId)), source = r.source }
            end
        end
        if usable then
            local requires = { improvement = r.levelReq or 1 }
            if (r.qualityReq or 0) > 0 then requires.quality = r.qualityReq end
            list[#list + 1] = {
                key = "r:" .. tostring(r.recipeItemId),
                label = r.name or tostring(r.recipeItemId),
                xp = xp, xpSource = source,
                ingredients = r.ingredients,
                requires = requires,
                oneOff = oneOff,
                -- Ties: known first, then NPC-sold, then traders.
                preference = r.known and 0 or (r.source == "npc" and 1 or 2),
                recipe = r,
            }
        end
    end
    return list
end

-- Base XP per craft for keys the built-in table lacks (level 46-50 and champion food): the same
-- 300 per level, with champion food assumed no better than level 50. A guess, labelled
-- "estimated" wherever it shows; only reachable at rank 50, where it no longer matters.
Candidates.XP_PER_LEVEL = 300
function Candidates.EstimateXp(recipe)
    local level = ((recipe.foodCP or 0) > 0) and 50 or math.min(recipe.foodLevel or 1, 50)
    return Candidates.XP_PER_LEVEL * math.max(1, level)
end

-- Recipes to buy from a plan, grouped by where to buy them, visiting as few places as possible
-- (greedy set cover: repeatedly take the vendor that sells the most of what is left).
-- vendorsByRecipe: { [recipeItemId] = { "Vendor name (zone)", ... } }
function Candidates.ShoppingByVendor(plan, vendorsByRecipe)
    local remaining, result = {}, {}
    for _, o in ipairs(plan.oneOffs or {}) do remaining[#remaining + 1] = o end

    while #remaining > 0 do
        local counts = {}
        for _, o in ipairs(remaining) do
            for _, v in ipairs((vendorsByRecipe and vendorsByRecipe[o.id]) or {}) do
                counts[v] = (counts[v] or 0) + 1
            end
        end
        local bestVendor, bestCount
        for v, n in pairs(counts) do
            if not bestCount or n > bestCount or (n == bestCount and v < bestVendor) then
                bestVendor, bestCount = v, n
            end
        end
        if not bestVendor then break end
        local group, rest = { where = bestVendor, items = {}, gold = 0, visited = true }, {}
        for _, o in ipairs(remaining) do
            local sold = false
            for _, v in ipairs((vendorsByRecipe and vendorsByRecipe[o.id]) or {}) do
                if v == bestVendor then sold = true break end
            end
            if sold then
                group.items[#group.items + 1] = o
                group.gold = group.gold + (o.cost or 0)
            else
                rest[#rest + 1] = o
            end
        end
        result[#result + 1] = group
        remaining = rest
    end

    -- Whatever no visited vendor sells: NPC-priced recipes first, then guild traders.
    local npc = { where = "an NPC merchant not visited yet (Chefs and Brewers)", items = {}, gold = 0 }
    local trader = { where = "guild traders", items = {}, gold = 0 }
    for _, o in ipairs(remaining) do
        local g = (o.source == "npc") and npc or trader
        g.items[#g.items + 1] = o
        g.gold = g.gold + (o.cost or 0)
    end
    if #npc.items > 0 then result[#result + 1] = npc end
    if #trader.items > 0 then result[#result + 1] = trader end
    return result
end
