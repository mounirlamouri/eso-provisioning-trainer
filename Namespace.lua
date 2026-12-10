-- Loaded first: creates the addon table and points the shared core at it.
ProvisioningTrainer = {
    name = "ProvisioningTrainer",
    title = "Provisioning Trainer",
    shortTitle = "ProvisioningTrainer",
    slash = "/provtrain",
    slashWords = { "prov", "provisioning" }, -- "/train prov plan"
    stationName = "cooking fire",
    craftingType = CRAFTING_TYPE_PROVISIONING,
    craftFunctionName = "CraftProvisionerItem",
    stationScene = "provisioner",
    savedVariables = "ProvisioningTrainer_SV",
}
TrainerCore_Target = ProvisioningTrainer
