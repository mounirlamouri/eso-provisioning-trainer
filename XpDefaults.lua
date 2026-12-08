-- Built-in XP per craft (base, before ESO+ / champion / racial bonuses; the addon scales these by
-- the bonus it measures on the first craft). A value measured on the player's own account always
-- takes priority.
--
-- Provisioning XP is 300 x the level of the food or drink made, whatever its quality: a purple
-- level-15 dish gives what a green one does. Source: Sunshine Daydream's provisioning guide
-- (athome360.com/craft-provisioning.html, levels 5-45 in steps of 5). Its craft counts match UESP's
-- per-rank totals (Online:Crafting): 96 level-15 dishes for ranks 1-20 (427,785 XP), 77 level-25
-- for 20-30 (575,270), 91 level-35 for 30-40 (959,080), 127 level-45 for 40-50 (1,705,760).
-- Other guides agree on quality not counting (erros.gg, the official forum). Level 50 and champion
-- recipes are not listed anywhere found; Recipe Improvement only opens them at rank 50 anyway, so
-- they are estimated. Checked November 2026.

local NS = TrainerCore_Target
NS.XP_DEFAULTS = {
    ["L1"] = 300,
    ["L2"] = 600,
    ["L3"] = 900,
    ["L4"] = 1200,
    ["L5"] = 1500,
    ["L6"] = 1800,
    ["L7"] = 2100,
    ["L8"] = 2400,
    ["L9"] = 2700,
    ["L10"] = 3000,
    ["L11"] = 3300,
    ["L12"] = 3600,
    ["L13"] = 3900,
    ["L14"] = 4200,
    ["L15"] = 4500,
    ["L16"] = 4800,
    ["L17"] = 5100,
    ["L18"] = 5400,
    ["L19"] = 5700,
    ["L20"] = 6000,
    ["L21"] = 6300,
    ["L22"] = 6600,
    ["L23"] = 6900,
    ["L24"] = 7200,
    ["L25"] = 7500,
    ["L26"] = 7800,
    ["L27"] = 8100,
    ["L28"] = 8400,
    ["L29"] = 8700,
    ["L30"] = 9000,
    ["L31"] = 9300,
    ["L32"] = 9600,
    ["L33"] = 9900,
    ["L34"] = 10200,
    ["L35"] = 10500,
    ["L36"] = 10800,
    ["L37"] = 11100,
    ["L38"] = 11400,
    ["L39"] = 11700,
    ["L40"] = 12000,
    ["L41"] = 12300,
    ["L42"] = 12600,
    ["L43"] = 12900,
    ["L44"] = 13200,
    ["L45"] = 13500,
    -- BEGIN IMPORTED (core/tools/import_xp.py: keys measured in game that are not listed above)
    -- END IMPORTED
}
