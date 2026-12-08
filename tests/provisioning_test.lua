local NS = ProvisioningTrainer
local C = NS.Candidates

local function recipe(id, fields)
    local r = { recipeItemId = id, name = "R" .. id, known = true, levelReq = 1, qualityReq = 0, quality = 2,
        foodLevel = 10, foodCP = 0, ingredients = { { id = 1000 + id, qty = 1 } } }
    for k, v in pairs(fields or {}) do r[k] = v end
    return r
end

local xpTable = { ["L10"] = 10, ["L20"] = 30, ["L15"] = 20 }
local function xpFor(r) return xpTable[C.XpKey(r)], "measured" end

-- Build: unknown recipes need a price; requirements map to passives.
do
    local list = C.Build({
        recipe(1),
        recipe(2, { known = false, price = 300 }),
        recipe(3, { known = false }),               -- no price: cannot be planned
        recipe(4, { levelReq = 2, qualityReq = 1, foodLevel = 20 }),
        recipe(5, { levelReq = 9, foodLevel = 99 }), -- no XP known: skipped
    }, { xpFor = xpFor })
    eq(#list, 3, "three usable")
    eq(list[1].requires.improvement, 1, "level requirement")
    eq(list[1].requires.quality, nil, "no quality requirement")
    eq(list[2].oneOff.cost, 300, "recipe price as one-off")
    eq(list[3].requires.quality, 1, "quality requirement")
    eq(list[1].preference, 0, "known preferred")
end

-- Full plan: two passives; a better recipe unlocks at rank 10; a buyable recipe pays off.
do
    local recipes = {
        recipe(1, { ingredients = { { id = 1, qty = 2 } } }),                         -- 10 XP, 2 x 5g = 10g -> 1 g/XP
        recipe(2, { known = false, price = 200, source = "npc", quality = 3, foodLevel = 15,
                    ingredients = { { id = 2, qty = 1 } } }),                           -- 20 XP, 6g -> 0.3 g/XP
        recipe(3, { levelReq = 2, foodLevel = 20, ingredients = { { id = 3, qty = 1 } } }), -- 30 XP, 9g -> 0.3 g/XP
    }
    local list = C.Build(recipes, { xpFor = xpFor })
    local input = {
        currentRank = 1, currentXP = 0, maxRank = 20, rankStartXP = linearRanks(20, 100),
        passives = {
            { key = "improvement", name = "Recipe Improvement", purchased = 1, level = 1,
              ranks = { [1] = { lineRank = 1 }, [2] = { lineRank = 10 } } },
            { key = "quality", name = "Recipe Quality", purchased = 0, level = 0,
              ranks = { [1] = { lineRank = 1 } } },
        },
        pointsAvailable = 3, candidates = list,
        prices = { [1] = 5, [2] = 6, [3] = 9 }, owned = {}, ownedValue = 1,
    }
    local plan = NS.Planner.Run(input)
    check(plan.complete, "complete")
    eq(#plan.segments[1].buys, 0, "Recipe Quality not bought: no planned recipe needs it")
    eq(plan.segments[1].steps[1].candidate.key, "r:2", "buys the recipe (900 XP x 0.7 g saved > 200)")
    eq(#plan.oneOffs, 1, "one recipe")
    eq(plan.oneOffs[1].id, 2, "recipe 2")
    -- Tie at 0.3 g/XP: the already-owned recipe 2 vs recipe 3; both fine, but it must not re-buy,
    -- and Recipe Improvement 2 is bought only if recipe 3 is used.
    eq(#plan.oneOffs, 1, "not bought twice")
    local usesThree = false
    for _, seg in ipairs(plan.segments) do
        for _, step in ipairs(seg.steps) do if step.candidate.key == "r:3" then usesThree = true end end
    end
    eq(plan.points.needed, usesThree and 1 or 0, "a point only for a rank that is used")
    if usesThree then eq(plan.segments[2].buys[1].passive, "improvement", "improvement rank 2 at 10") end

    local groups = C.ShoppingByVendor(plan, { [2] = { "Chef (Vivec City)" } })
    eq(#groups, 1, "one place")
    eq(groups[1].where, "Chef (Vivec City)", "visited vendor")
    groups = C.ShoppingByVendor(plan, {})
    eq(groups[1].where:sub(1, 6), "an NPC", "unvisited NPC")
end

-- Set cover prefers the vendor that sells the most.
do
    local plan = { oneOffs = { { id = 1, cost = 1 }, { id = 2, cost = 1 }, { id = 3, cost = 1, source = "trader" } } }
    local groups = C.ShoppingByVendor(plan, { [1] = { "A", "B" }, [2] = { "B" } })
    eq(groups[1].where, "B", "B sells both")
    eq(#groups[1].items, 2, "two at B")
    eq(groups[2].where, "guild traders", "rest at traders")
end

-- XP is keyed by the dish's level, not its quality; champion food by its points.
do
    eq(C.XpKey(recipe(1, { foodLevel = 25, quality = 2 })), "L25", "level key")
    eq(C.XpKey(recipe(1, { foodLevel = 25, quality = 4 })), "L25", "quality does not change the key")
    eq(C.XpKey(recipe(1, { foodLevel = 50, foodCP = 150 })), "CP150", "champion key")
    eq(C.EstimateXp(recipe(1, { foodLevel = 48 })), 14400, "300 per level")
    eq(C.EstimateXp(recipe(1, { foodLevel = 50, foodCP = 160 })), 15000, "champion food guessed as level 50")
end

-- The built-in table matches the published values (Sunshine Daydream's guide).
do
    local defaults = NS.XP_DEFAULTS
    eq(defaults["L5"], 1500, "level 5")
    eq(defaults["L15"], 4500, "level 15")
    eq(defaults["L45"], 13500, "level 45")
    eq(defaults["L50"], nil, "level 50 not published")
end
