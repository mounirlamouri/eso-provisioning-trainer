-- Entry point: settings, slash command, keybind, events.

local NS = ProvisioningTrainer
TrainerCore_Target = nil -- the core has bound its copy; nothing else may use the pointer

local ADDON_DEFAULTS = {
    buyRecipes = true,   -- plan with recipes you do not know yet, if they have a price
    autoLearn = true,    -- learn bought recipes automatically
    offerToBuy = true,   -- ask at merchants that sell recipes on the plan
    vendors = {},        -- learned merchant stock: [vendor] = { recipes = { [id] = price }, seen }
}
local ADDON_SPECS = {
    buyRecipes = { type = "boolean", help = "plan with recipes you do not know yet (bought once)" },
    autoLearn = { type = "boolean", help = "learn bought recipes automatically" },
    offerToBuy = { type = "boolean", help = "offer to buy needed recipes when talking to a merchant" },
}

-- This addon's own group in the settings panel (core/Panel.lua places it before "Advanced").
NS.panelExtras = {
    { type = "header", name = "Recipes" },
    { type = "checkbox", name = "Plan with recipes I don't know yet",
      tooltip = "They are bought once, from a merchant or a guild trader, when that is cheaper overall.",
      getFunc = function() return NS.settings.buyRecipes end, setFunc = function(v) NS.settings.buyRecipes = v end,
      default = ADDON_DEFAULTS.buyRecipes },
    { type = "checkbox", name = "Learn bought recipes automatically",
      getFunc = function() return NS.settings.autoLearn end, setFunc = function(v) NS.settings.autoLearn = v end,
      default = ADDON_DEFAULTS.autoLearn },
    { type = "checkbox", name = "Offer to buy recipes at merchants",
      getFunc = function() return NS.settings.offerToBuy end, setFunc = function(v) NS.settings.offerToBuy = v end,
      default = ADDON_DEFAULTS.offerToBuy },
}

NS.extraCommands = {
    shop = { help = "recipes to buy, grouped by merchant", fn = function()
        for _, l in ipairs(NS.Game.ShopLines()) do NS.Core.Print(l) end
    end },
    ["buy-here"] = { help = "buy the recipes on the plan that this merchant sells", fn = function() NS.Store.BuyNeeded() end },
    learn = { help = "learn the unknown recipes in your bags", fn = function() NS.Store.LearnAll() end },
    vendors = { help = "merchants seen selling recipes", fn = function()
        for _, l in ipairs(NS.Store.VendorLines()) do NS.Core.Print(l) end
    end },
}

local function onLoaded(_, name)
    if name ~= NS.name then return end
    EVENT_MANAGER:UnregisterForEvent(NS.name, EVENT_ADD_ON_LOADED)
    NS.SettingsCore.Init(NS.savedVariables, ADDON_DEFAULTS, ADDON_SPECS)
    NS.Commands.Init()
    NS.Runner.Init()
    NS.Store.Init()
end

ZO_CreateStringId("SI_BINDING_NAME_PROVISIONINGTRAINER_TOGGLE", "Start / stop levelling")

-- Keybind entry point (bindings.xml).
function ProvisioningTrainer_Toggle()
    NS.Runner.Toggle()
end

EVENT_MANAGER:RegisterForEvent(NS.name, EVENT_ADD_ON_LOADED, onLoaded)
