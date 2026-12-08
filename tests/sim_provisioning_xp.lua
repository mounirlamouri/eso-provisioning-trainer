-- XP recording (crafts made by hand), inspiration bonuses and price overrides, against the fake client.
local NS = ProvisioningTrainer
local C = NS.Candidates
FAKE.SetupPrices()
FAKE.Boot("ProvisioningTrainer")
local function say(cmd) SLASH_COMMANDS["/provtrain"](cmd) end
local function printed(text)
    for _, m in ipairs(FAKE.printed) do if m:find(text, 1, true) then return true end end
    return false
end
local function close(a, b, msg) check(a and math.abs(a - b) < 0.01, msg .. " (" .. tostring(a) .. " vs " .. b .. ")") end
local function keyOf(r) return C.XpKey({ foodLevel = r.foodLevel, foodCP = r.foodCP }) end

-- Plenty of every ingredient; the character knows the recipes of improvement levels 1-3 and has the
-- passives for them (Recipe Improvement 3, Recipe Quality 2): dishes of level 10 to 35.
for i = 500, 529 do FAKE.inventory[i] = 50 end
for id, r in pairs(FAKE.recipes) do
    if r.level <= 3 and not r.furnishing then FAKE.known[id] = true end
end
FAKE.bonus[NON_COMBAT_BONUS_PROVISIONING_LEVEL] = 3
FAKE.bonus[NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL] = 2
FAKE.station = CRAFTING_TYPE_PROVISIONING

FAKE.printed = {}
say("measure")
check(printed("Commands ("), "measure is gone: the help is shown")

-- 1. The bonus is read from the game (ESO Plus + 30 champion points = +30%) and scales the table.
FAKE.SetBonus(true, 1, 30)
local xp, info = NS.xpModel:Get("L45")
eq(xp, 17550, "level 45: 13,500 x 1.3")
check(info.builtIn, "still a built-in value")

-- 2. A craft made by hand is measured per iteration, stored without the bonus, and matches the table.
NS.xpModel:Forget()
local r = FAKE.recipes[3001]
CraftProvisionerItem(r.list, r.index, 3)
FAKE.Drain()
eq(NS.xpModel:GetMeasured(keyOf(r)), FAKE.XpFor(r), "manual craft measured")
close(NS.settings.xp.samples[keyOf(r)].xp, 300 * r.foodLevel, "stored without the bonus")
close(NS.xpModel:Calibration(), 1, "the table and the detected bonus agree")

-- 3. Zero XP (rank cap): nothing is recorded.
NS.xpModel:Forget()
FAKE.zeroXp = true
CraftProvisionerItem(r.list, r.index, 1)
FAKE.Drain()
eq(NS.xpModel:GetMeasured(keyOf(r)), nil, "zero XP is not a measurement")
FAKE.zeroXp = false

-- 4. Quality does not split the XP: two qualities of the same dish level share one key.
local a, b
for _, x in pairs(FAKE.recipes) do
    if x.foodLevel == 20 and x.foodCP == 0 then
        if x.q == 0 then a = x elseif x.q == 2 then b = x end
    end
end
eq(keyOf(a), keyOf(b), "same key for a green and a purple level-20 dish")

-- 5. Price overrides work the same in both addons (shared command).
say("price 500 7")
say("price 501 9")
FAKE.printed = {}
say("price clear")
check(printed("Cleared 2 price override"), "clear all")
eq(next(NS.settings.priceOverrides), nil, "none left")

FAKE.SetBonus(false, 1, 0)
for _, m in ipairs(FAKE.printed) do check(not m:find("Error"), "no error: " .. m) end
