# Provisioning Trainer — working notes

ESO addon at the repo root; the shared code is the `core/` submodule (eso-trainer-core: read its
CLAUDE.md for the core rules and facts). Split on 2026-12-07 from the former monorepo
C:/src/eso-frugal (kept locally, not pushed); first named FrugalProvisioning.

## Commands
```bash
git submodule update --init          # the core
py -3 tests/run.py                   # unit tests + simulations (levelling 1->50) via core/testing/harness.py
py -3 core/tools/check_api.py        # globals vs C:/src/esoui
py -3 core/tools/build.py --install  # build/ProvisioningTrainer -> live AddOns (--zip for a release)
py -3 core/tools/import_xp.py        # compare saved XP samples with XpDefaults.lua
```
A core change: commit it in eso-trainer-core, then `git -C core pull` here and commit the new
submodule pointer (and in the other addon repos).

## Commands (players)
`/provtrain` or the shared `/train` (`/train prov ...`): plan [rank], buy [rank], start [rank], info,
price, set, plus shop (recipes to buy by merchant), buy-here (at a merchant), learn, vendors.
Settings: the core ones plus buyRecipes, autoLearn, offerToBuy.

## Rules
- `Namespace.lua` sets `TrainerCore_Target`; `Main.lua` clears it. Manifest order matters; the test
  harness and the build read the manifest, so there is no second file list.
- `Logic/*` stays free of game calls in the functions the unit tests use.
- `tests/sim_provisioning_setup.lua` fakes the provisioning calls on top of `core/testing/fake_eso.lua`.

## Facts relied on (citations in docs/analysis-provisioning.md)
- XP = 300 x the dish's level (`GetItemLinkRequiredLevel` of the result), quality ignored; keys
  `L<level>` / `CP<points>`. Levels 1-45 are built in; level 50 and champion food are estimated (only
  reachable at rank 50). Source: Sunshine Daydream's guide, checked against UESP's per-rank totals.
- Recipe Improvement rank = crafting cap (`GetNonCombatBonus(..._PROVISIONING_LEVEL)`), from the
  user's CraftStore data (rank-50 provisioners at 6); it is only the recipe gate.
- Recipe Quality's ability id 69953 is hard-coded, with a fallback search for a 4-rank passive.
- Recipes come from LibCharacterKnowledge's recipe ids and the engine's `GetItemLinkRecipe*`
  functions; `UseItem` is protected, so recipes are learned with `CallSecureProtected("UseItem", ...)`.

## Status
Not yet run in game. Next planned step (2026-12-09): review its own commands (shop, buy-here, learn,
vendors) the way /alchtrain's were trimmed, then test it in game like Alchemy Trainer (target rank,
plan from a low rank, logs via LibDebugLogger), then publish on ESOUI the same way.
