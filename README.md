# Provisioning Trainer

An Elder Scrolls Online (PC) addon that levels Provisioning to 50 as cheaply as possible.

- **Plans the cheapest route:** for each stretch between Recipe Improvement / Recipe Quality
  breakpoints, the cheapest recipe, priced through LibPrice (Tamriel Trade Centre first, then Arkadius
  Trade Tools, then Master Merchant; or Master Merchant first, a setting). It counts the price of recipes you would have to buy.
- **Finds the recipes:** groups the recipes to buy by merchant, visiting as few as possible, buys
  them when you talk to the merchant, and learns them.
- **Shows the plan and its cost anywhere,** with a shopping list, before you go to a cooking fire.
- **Crafts at the cooking fire** in batches sized to the next breakpoint, and spends each skill point
  when the plan first needs it.
- **Uses your own stock first.** Owned ingredients are valued at market price by default;
  `set ownedValue 0` treats them as free.

Part of the Trainer family with [Alchemy Trainer](https://github.com/mounirlamouri/eso-alchemy-trainer);
they share the `/train` command.

**Not yet tested in game.**

## Install
Not on ESOUI yet. From GitHub, clone it with its submodule straight into your AddOns folder, under
the addon's name:
```
cd "Documents/Elder Scrolls Online/live/AddOns"
git clone --recurse-submodules https://github.com/mounirlamouri/eso-provisioning-trainer ProvisioningTrainer
```
GitHub's "Download ZIP" leaves out the `core/` folder, so the addon would not load. To update:
`git pull --recurse-submodules`.

Not being on ESOUI, it can't be installed by an addon manager yet, but the libraries it needs can:
install LibPrice, LibCharacterKnowledge and a price addon (Tamriel Trade Centre, Master Merchant or
Arkadius Trade Tools) with [Grimoire](https://github.com/mounirlamouri/grimoire#installation), an
open-source addon manager for ESO, or by hand from ESOUI.

## Commands
`/provtrain <command>`, or `/train prov <command>` (with only this Trainer installed, or at a
cooking fire, `/train <command>`). If another addon already uses `/train`, this uses `/trainer` and
says so once after login.

| Command | What it does |
|---|---|
| `plan [rank]` | the plan rank by rank, its cost, and what to check before starting, in a window; totals in chat. A rank sets where plans and `start` stop for this session; `plan 50` resets it |
| `buy [rank]` | shopping list: what to buy and what comes from your stock |
| `start [rank]` | level up at the cooking fire, stopping at `rank` if given (also the **Start levelling** button at the bottom of the cooking fire). Leaving the fire stops it |
| `info` | your inspiration bonus, XP per dish level, and what the game reports |
| `price` | list price overrides; `price <item>` shows the price used; `price <item> <gold>` sets one, `price <item> clear` removes it, `price clear` removes them all |
| `set [name value]` | settings (no arguments lists them) |
| `shop` | recipes to buy, grouped by merchant |
| `buy-here` | buy the plan's recipes this merchant sells |
| `learn` | learn unknown recipes in your bags |
| `vendors` | merchants seen selling recipes |

Settings are in Settings > Addons > Provisioning Trainer when LibAddonMenu-2.0 is installed, or with
`set`: `spendPoints` (default true), `autoStart`, `ownedValue 0..1`, `batchSize`, `minFreeSlots`,
`maxUnitPrice`, `buyRecipes`, `autoLearn`, `offerToBuy`.

## Where the XP values come from
The base XP per craft is built in (`XpDefaults.lua`), from a published community table checked
against UESP's per-rank XP totals: 300 × the level of the dish (1,500 at level 5 … 13,500 at level
45). Quality does not count, so a green recipe levels as fast as a purple one with fewer
ingredients.

Your character's inspiration bonus is read from the game and every value is scaled by it: ESO Plus
+10%, the Orc racial Craftsman +10%, and the Inspiration Boost champion star +10% per 15 points (up
to 30%). Crafts you make are measured, saved for your account without the bonus, and beat the
built-in values.

## Dependencies
**LibPrice**, and at least one price addon for it to read (Tamriel Trade Centre, Master Merchant or
Arkadius Trade Tools); **LibCharacterKnowledge**. Optional: LibAddonMenu-2.0 (the settings panel),
LibDebugLogger.

## Limits
- Not yet tested in game.
- PC only; messages in English.

## Development
The shared code is the [`core/` submodule](https://github.com/mounirlamouri/eso-trainer-core).
```
git clone --recurse-submodules https://github.com/mounirlamouri/eso-provisioning-trainer
py -3 tests/run.py                   # unit tests + simulated levelling 1 to 50 (needs lupa)
py -3 core/tools/check_api.py        # every game global exists (needs a clone of esoui/esoui)
py -3 core/tools/build.py --install  # build/ProvisioningTrainer, copied into the live AddOns folder
py -3 core/tools/build.py --zip      # build/ProvisioningTrainer-<version>.zip for ESOUI
```
`docs/analysis-provisioning.md` holds the API research behind it.

## Licence
GPL-3.0: see [LICENSE](LICENSE).
