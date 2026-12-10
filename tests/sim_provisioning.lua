-- Runs ProvisioningTrainer against the fake client from rank 1 to 50, buying and learning recipes.
local NS = ProvisioningTrainer
FAKE.SetupPrices()
FAKE.Boot("ProvisioningTrainer")
check(SLASH_COMMANDS["/provtrain"] ~= nil, "slash command registered")
eq(TrainerSlash.command, "/train", "/train installed")
FAKE.printed = {}
SLASH_COMMANDS["/train"]("price")
check(FAKE.printed[1] and FAKE.printed[1]:find("No price overrides", 1, true), "alone, /train needs no craft word")

for _, cmd in ipairs({ "plan", "buy", "info", "price", "shop", "vendors", "learn", "set", "help", "start" }) do
    SLASH_COMMANDS["/provtrain"](cmd)
end
for _, msg in ipairs(FAKE.printed) do
    check(not msg:find("Error"), "no error from a command: " .. msg)
end

local plan = NS.Game.BuildPlan()
check(plan.complete, "a complete plan exists")
check(plan.points.needed >= 1 and plan.points.needed <= 8, "only the passive ranks the plan uses (" .. plan.points.needed .. ")")
check(#plan.oneOffs > 0, "the plan buys recipes")
for _, seg in ipairs(plan.segments) do
    for _, step in ipairs(seg.steps) do
        check(step.candidate.recipe.recipeItemId ~= 3999, "furnishing recipe never planned")
    end
end

-- Visit the merchant: stock is learned, the dialog offered, the needed recipes bought and learned.
local function visitMerchant()
    FAKE.Fire(EVENT_OPEN_STORE)
    SLASH_COMMANDS["/provtrain"]("buy-here")
    FAKE.Drain()
    FAKE.Fire(EVENT_CLOSE_STORE)
end
-- Recipes the merchant does not sell come from guild traders (the player buys them by hand).
local function buyAtTraders()
    local p = NS.Game.BuildPlan()
    for _, o in ipairs(p.oneOffs) do
        if o.id % 2 == 0 and not FAKE.known[o.id] and (FAKE.inventory[o.id] or 0) == 0 then FAKE.GiveRecipe(o.id) end
    end
end
local function buyShoppingList()
    local p = NS.Game.BuildPlan()
    for _, e in ipairs(p.shoppingList) do
        if e.buy > 0 then FAKE.inventory[e.id] = (FAKE.inventory[e.id] or 0) + e.buy end
    end
end

visitMerchant()
check(FAKE.dialogShown, "offered to buy at the merchant")
check((FAKE.bought or 0) > 0, "bought recipes at the merchant")
check((FAKE.learned or 0) > 0, "learned the bought recipes")
local vendors = 0
for _ in pairs(NS.settings.vendors) do vendors = vendors + 1 end
eq(vendors, 1, "merchant stock remembered")

local rounds = 0
while FAKE.Rank() < 50 and rounds < 60 do
    rounds = rounds + 1
    buyAtTraders()
    buyShoppingList()
    FAKE.station = CRAFTING_TYPE_PROVISIONING
    FAKE.Fire(EVENT_CRAFTING_STATION_INTERACT, CRAFTING_TYPE_PROVISIONING, false)
    FAKE.ShowScene("provisioner") -- started with the fire's Start levelling button
    local button = FAKE.Button("UI_SHORTCUT_TERTIARY")
    check(button ~= nil, "the fire shows a Start levelling button")
    if button then button.Press() end
    FAKE.Drain()
    FAKE.HideScene("provisioner")
    FAKE.station = 0
    if FAKE.Rank() < 50 then visitMerchant() end
end
eq(FAKE.Rank(), 50, "reached rank 50")
check(FAKE.spent >= 1 and FAKE.spent <= 8, "spent only useful points (" .. FAKE.spent .. ")")
check(rounds <= 30, "restocking rounds: " .. rounds)
for _, msg in ipairs(FAKE.printed) do
    check(not msg:find("Error"), "no error while levelling: " .. msg)
end
-- The last batch is cut short by the cap; it must not lower any value.
for key, s in pairs(NS.settings.xp.samples) do
    local level = tonumber(key:match("^L(%d+)$"))
    if level then
        check(math.abs(s.xp - 300 * level) < 0.01, "sample " .. key .. " is the full value (" .. s.xp .. ")")
    end
    check(not s.rank or s.rank < 50, "no sample from the batch that reached 50")
end
local keys = #NS.xpModel:Keys()
check(keys >= 3, "XP measured for each recipe kind used (" .. keys .. ")")
