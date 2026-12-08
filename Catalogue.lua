-- Every food and drink recipe in the game, known or not, read through LibCharacterKnowledge's
-- list of recipe item ids and the engine's item-link recipe functions (which work for recipes the
-- character has not learned, as ZOS's own recipe tooltip shows).

local NS = ProvisioningTrainer
NS.Catalogue = {}
local Catalogue = NS.Catalogue
local Core = NS.Core

local cache -- array of recipe tables, built once per session

local function provisioningLevel(link, fallback)
    local n = GetItemLinkRecipeNumTradeskillRequirements(link) or 0
    for i = 1, n do
        local tradeskill, level = GetItemLinkRecipeTradeskillRequirement(link, i)
        if tradeskill == CRAFTING_TYPE_PROVISIONING then return level end
    end
    return fallback
end

local function readRecipe(recipeItemId)
    local link = Core.ItemLink(recipeItemId)
    local listIndex, recipeIndex = GetItemLinkGrantedRecipeIndices(link)
    if not listIndex then return nil end
    local _, _, _, levelReq, _, special, station = GetRecipeInfo(listIndex, recipeIndex)
    if station ~= CRAFTING_TYPE_PROVISIONING or special == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then
        return nil
    end
    local resultLink = GetItemLinkRecipeResultItemLink(link, LINK_STYLE_DEFAULT)
    local ingredients = {}
    for i = 1, GetItemLinkRecipeNumIngredients(link) or 0 do
        local ingLink = GetItemLinkRecipeIngredientItemLink(link, i, LINK_STYLE_DEFAULT)
        local _, _, required = GetItemLinkRecipeIngredientInfo(link, i)
        local id = ingLink and GetItemLinkItemId(ingLink) or 0
        if id == 0 then return nil end
        ingredients[#ingredients + 1] = { id = id, qty = (required and required > 0) and required or 1 }
    end
    if #ingredients == 0 then return nil end
    local name = GetItemLinkName(resultLink)
    local foodLevel = GetItemLinkRequiredLevel(resultLink) or 0
    local foodCP = GetItemLinkRequiredChampionPoints(resultLink) or 0
    return {
        recipeItemId = recipeItemId,
        listIndex = listIndex, recipeIndex = recipeIndex,
        name = (name and name ~= "") and zo_strformat("<<t:1>>", name) or ("recipe " .. recipeItemId),
        levelReq = provisioningLevel(link, levelReq) or 1,
        qualityReq = GetItemLinkRecipeQualityRequirement(link) or 0,
        quality = GetItemLinkFunctionalQuality(resultLink) or 1,
        foodLevel = foodLevel > 0 and foodLevel or 1,
        foodCP = foodCP,
        resultItemId = GetItemLinkItemId(resultLink),
        isDrink = GetItemLinkItemType(resultLink) == ITEMTYPE_DRINK,
        ingredients = ingredients,
    }
end

-- Returns the recipe list, or nil and a reason.
function Catalogue.Get()
    if cache then return cache end
    local lck = LibCharacterKnowledge
    if not (lck and lck.GetItemIdsForCategory) then return nil, "LibCharacterKnowledge is not loaded" end
    local ids = lck.GetItemIdsForCategory(lck.ITEM_CATEGORY_RECIPE)
    if not ids or #ids == 0 then return nil, "LibCharacterKnowledge is still loading; try again in a moment" end
    local list = {}
    for _, id in ipairs(ids) do
        local r = readRecipe(id)
        if r then list[#list + 1] = r end
    end
    if #list == 0 then return nil, "no provisioning recipes found" end
    cache = list
    return cache
end

function Catalogue.Reset() cache = nil end

-- Known state changes as recipes are learned, so it is read fresh each time.
function Catalogue.IsKnown(recipe)
    return IsItemLinkRecipeKnown(Core.ItemLink(recipe.recipeItemId))
end

function Catalogue.ByIndices(listIndex, recipeIndex)
    for _, r in ipairs(cache or {}) do
        if r.listIndex == listIndex and r.recipeIndex == recipeIndex then return r end
    end
    return nil
end

function Catalogue.ByItemId(recipeItemId)
    for _, r in ipairs(cache or {}) do
        if r.recipeItemId == recipeItemId then return r end
    end
    return nil
end
