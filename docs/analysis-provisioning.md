# Provisioning levelling addon — design analysis

Produced by an independent analysis agent (saved in substance, lightly condensed).
Citations: `DOC` = `C:/src/esoui/ESOUIDocumentation.txt` (API 101051); `UI/` = `C:/src/esoui/esoui/`; `ADD/` = installed AddOns.
[verified] = from source/docs/working addon code. [unverified] = mechanic to measure.

## 1. Mechanics
### Recipe info [verified]
`GetRecipeInfo(list, idx)` → known, name, numIngredients, provisionerLevelReq, qualityReq, specialIngredientType, requiredCraftingStationType, resultItemId (DOC:17430).
- provisionerLevelReq compared with `GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(ts))` = NON_COMBAT_BONUS_PROVISIONING_LEVEL (provisioner_manager.lua:102-110) — a Recipe Improvement rank, not a char level.
- Multiple tradeskill reqs: `GetNumRecipeTradeskillRequirements` / `GetRecipeTradeskillRequirement` (DOC:17445-17449). `GetItemLinkRecipeRankRequirement` is a compat shim (addoncompatibilityaliases_pc.lua:162-171).
- qualityReq vs `GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL)`; 0 = none (provisioner_manager.lua:112-119).
- Keep `requiredCraftingStationType == CRAFTING_TYPE_PROVISIONING` and `specialIngredientType ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING`.
- `GetRecipeResultQuantity(list, idx, n)` (DOC:17457); `GetCostToCraftProvisionerItem` (DOC:17463).

### Passives and breakpoints [verified]
- Skill line: `SKILLS_DATA_MANAGER:GetCraftingSkillLineData(CRAFTING_TYPE_PROVISIONING)` (skillsdatamanager.lua:310-320) → :GetIndices(), :GetId(), :GetCurrentRank(), :SkillIterator().
- Recipe Improvement: `GetTradeskillLevelPassiveAbilityId(CRAFTING_TYPE_PROVISIONING)` (DOC:17346). LibLazyCrafting hardcodes 44650.
- Recipe Quality: no engine getter; LibLazyCrafting hardcodes ability id 69953 (Smithing.lua:370). Confirm with EVENT_NON_COMBAT_BONUS_CHANGED(RARITY_LEVEL).
- Breakpoints: `GetSpecificSkillAbilityInfo(type, line, skill, 0, rank)` → abilityId, skillLineRankNeeded, characterLevelNeeded (DOC:16597); object form `skillData:GetRankData(r):GetLineRankNeededToUnlock()`.
- [unverified] RI 6 ranks, RQ 4 ranks, unlocking roughly at 1/10/20/30/40/50; qualityReq 1-4 = green..gold. Don't hardcode.

### XP per craft
[verified] `GetLastCraftingResultTotalInspiration()` (DOC:17313); `EVENT_SKILL_XP_UPDATE` (DOC:28009); reasons incl. PROGRESS_REASON_TRADESKILL, _RECIPE (DOC:878-884). **No function predicts provisioning XP** (DOC:17390 predictor is alchemy-only).
[unverified] XP depends on (levelReq, result quality); food = drink; multi-craft N× XP; learning a recipe gives XP (_RECIPE reason). Measure with samples keyed by (levelReq, quality, food/drink), normalising inspiration bonuses (`GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_INSPIRATION_BONUS)`).
XP needed: `GetSkillLineRankXPExtents` for any rank (future readable).

### Ingredients
Known: `GetRecipeIngredient*` (DOC:17436-17443); unknown: `GetItemLinkRecipeIngredient*` (DOC:22011-22015).

## 2. Recipe data
- `GetNumRecipeLists`/`GetRecipeListInfo` numRecipes counts unknown recipes too; for unknown, `GetRecipeInfo` returns resultItemId but `GetRecipeResultItemLink` returns "" (LibLazyCrafting Provisioning.lua:52-56).
- Engine has recipe item → indices (`GetItemLinkGrantedRecipeIndices`, DOC:22086) but not reverse → library needed.
- **LibCharacterKnowledge (recommended)**: `GetItemIdsForCategory(ITEM_CATEGORY_RECIPE)` (Public.lua:177-198) = exactly food/drink recipes (576 for 101051), `GetSourceItemIdFromResultItem` (Public.lua:200-216), `GetItemLinkFromItemId` (Public.lua:101-107). Empty until initialised: `RegisterForCallback(name, EVENT_INITIALIZED, fn)` (Public.lua:504-510).
- LibRecipe: fallback (async scan, stale API). SousChef: known recipes by name only, not useful.
- Catalogue build per LCK id: link, `GetItemLinkGrantedRecipeIndices`, `IsItemLinkRecipeKnown`, `GetItemLinkRecipeTradeskillRequirement`, `GetItemLinkRecipeQualityRequirement`, `GetItemLinkRecipeResultItemLink`, `GetItemLinkRecipeIngredientItemLink`/`Info` (DOC:22002-22026). ZOS tooltip uses these (itemtooltips.lua:1255-1330).
- Known refresh on EVENT_RECIPE_LEARNED (DOC:27946), EVENT_MULTIPLE_RECIPES_LEARNED (DOC:27845).

## 3. Buying recipes
- MasterMerchant `vendor_price_table[ITEMTYPE_RECIPE]` (MasterMerchant_PricingData.lua:50-147): 77 food/drink recipes in six NPC price tiers 270/540/810/1080/1350/1620 [unverified: tiers ↔ RI bands]. LibPrice exposes as npcPurchase only with MM.
- Which NPCs: unverified (probably Chef/Brewer merchants, uniform stock). No installed addon has vendor data.
- Guild trader functions unprotected (DOC:15066-15125) but throttled.
- Store API: EVENT_OPEN_STORE (DOC:27863), EVENT_CLOSE_STORE, EVENT_BUY_RECEIPT (DOC:27405); `GetNumStoreItems` (DOC:16118), `GetStoreItemLink` (DOC:16131), `GetStoreEntryInfo` (DOC:16103), `GetStoreEntryMaxBuyable` (DOC:16144); **`BuyStoreItem(entryIndex, quantity)` unprotected** (DOC:16153). Vendor identity: `GetUnitName("interact")`, `GetUnitCaption`, `GetCurrentMapId`.
- Approach: price recipes (learned NPC price > MM npcPurchase > market); learn vendor stock as player visits (account-wide); flag needed recipes at any store with "Buy all" (one at a time, wait for EVENT_BUY_RECEIPT); auto-learn; minimise distinct vendors; leftover → trader list with `GetItemLinkTradingHouseItemSearchName`.

## 4. APIs
- `CraftProvisionerItem(list, idx, numIterations)` (DOC:17466) unprotected; `GetMaxIterationsPossibleForRecipe` → max, limitReason (DOC:17460); `GetCurrentRecipeIngredientCount` (DOC:17468); busy `ZO_CraftingUtils_IsPerformingCraftProcess()`; station `GetCraftingInteractionType` (DOC:17307); same events as alchemy.
- Counting: `GetItemLinkInventoryCount(link, INVENTORY_COUNT_BAG_OPTION_BACKPACK_AND_BANK_AND_CRAFT_BAG)`.
- **Learning recipes: `UseItem` is protected** (DOC:21489) → `CallSecureProtected("UseItem", bag, slot)` (DOC:11); Writ Creator does this from event context (LootHandler.lua:464-474); guard combat.
- Skill points: same allocator path as alchemy (Purchase()/IncreaseRank() in purchase-only mode; auto-saved next frame). RI rank 1 may be auto-grant → check IsPurchased. Default auto-spend off, mirror ZOS confirm.

## 5. Libraries
LibPrice (depend; always pass "mm","att","ttc"; npc price via ItemLinkToPriceData(link,"npc").npc.npcPurchase). LibCharacterKnowledge (depend). LibLazyCrafting: no (own ~80-line loop; warn if `LibLazyCrafting.isCurrentlyCrafting`). LibRecipe fallback; SousChef no.

## 6. Algorithm
Snapshot: rank, XP table, RI/RQ current & future ranks, points, catalogue, owned ingredients, prices, XP model.
Segments = unlock ranks of unpurchased passive ranks + cap; eligible recipes levelReq ≤ RI and qualityReq ≤ RQ.
Pricing: bought at market (ask/avg/NPC), owned at market (opportunity cost; setting for zero/fraction), caps, reserves; recipe purchase one-off.
Optimisation: greedy fill per segment by lowest marginal cost/XP using owned stock first; recipe purchase fixed point (buy if savings > price); tie-break fewer vendors.
XP model: account-wide samples; calibration craft (n=1) per unmeasured class; monotone heuristic for ranking; re-plan if >5% off.

## 7. Automation
Idle → preflight → step: spend point at breakpoint (confirm unless auto) → calibration craft if unmeasured → craft n = min(to breakpoint, plan batch, max possible, user cap) → wait (completed → sample → step; failed → pause; leave → idle) → done.
Controls: /prov run|stop, keybind, HUD; settings autoSpendPoints off, autoLearnRecipes on, autoStartAtStation off, calibrate on, minFreeSlots 5, caps, reserve list. Safety: caps, bag space, writ reserves (GetQuestConditionItemInfo), never auto-buy at traders, combat pause, detect other crafters.

## 8. Pre-flight
Data ready; skill points needed vs available; allocation mode; recipes needed vs known (this vendor / NPC / trader); ingredients per segment; gold; free slots; price data coverage; XP confidence.

## 9. Modules
Pure: Catalogue, Breakpoints, XPModel, Pricing, Planner, StateMachine (reducer returning action data). Glue: Snapshot, CatalogueProvider, PriceProvider, Station, Skills, Store, Learn, UI. Slash: plan, cost, shop, check, run, stop, learn, calibrate, xp, vendors.

## 10. Risks
XP formula unknown (forecast until calibrated); recipe-learning XP; skill automation untested; RQ id hardcoded; NPC stock unknown offline; GetRecipeInfo fields for unknown recipes unverified; iteration cap; LibPrice npc fallback; illiquid prices; LCK init; writ addons sharing ingredients.
