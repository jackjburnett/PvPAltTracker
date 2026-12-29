-- Midnight Season 2. Data snapshot 2026-12-22, Retail 12.1.7.71586.
-- Check vendor prices, bonus IDs and scaling against the live season before updating this catalog.
local _, A = ...

-- Keys are inventory slot numbers or weapon price groups. The default trinket
-- pair is a Medallion and an Insignia. No jewelry/trinkets on the War Mode list.
local season = {
    id=40, expansion=11, display=2, name="Venomous", build=71586,
    -- Rated Blitz win previews for this season, excluding role bonuses.
    blitzConquest={first=150, subsequent=100},
    -- Silvermoon quartermasters. Other locations can be recognised by stock.
    pvpVendors={
        [243220]=true, -- Irissa Bloodstar, Conquest
        [243221]=true, -- Captain Dawnrunner, Honor
        [243224]=true, -- Knight-Lord Bloodvalor, War Mode
        [243225]=true, -- Mirvedon, Heraldry and settings
        [255844]=true, -- Soryn, Elite Conquest
    },
    stock={heraldry=275385, token=270560, setting=276187, reagent=253307},
    settingIcon=4624557,
    btIcon="Interface\\Icons\\inv_10_dungeonjewelry_titan_trinket_2_color2",
    heraldry=175, setting=5000, perSetting=3, reagent=2500,
    conquest={
        [1]=875, [2]=525, [3]=700, [5]=875, [6]=700, [7]=875, [8]=700, [9]=525,
        [10]=700, [11]=525, [12]=525, [13]=525, [14]=700, [15]=525,
        one=875, caster=1225, two=1750, shield=525, off=525, dualTwo=1750,
    },
    bloody={
        [1]=875, [3]=700, [5]=875, [6]=700, [7]=875, [8]=700, [9]=525, [10]=700, [15]=525,
        one=875, caster=1225, two=1750, shield=525, off=525,
    },
    craft={
        [1]=5, [2]=3, [3]=4, [5]=5, [6]=4, [7]=5, [8]=4, [9]=3,
        [10]=4, [11]=3, [12]=3, [13]=3, [14]=4, [15]=3,
        one=5, caster=7, two=10, shield=3, off=3,
    },
    token={one=1, caster=1, two=2, shield=1, off=1, dualTwo=1},
    dualTwoID=270835,
    settingSlots={INVTYPE_HEAD=1, INVTYPE_WRIST=9, INVTYPE_WAIST=6},
    jewelrySlots={[2]=true,[11]=true,[12]=true},
    -- Permanent enchants, including leg kits, spellthread and weapon runeforges.
    enchantSlots={[1]=true,[3]=true,[5]=true,[7]=true,[8]=true,[11]=true,[12]=true,[16]=true,[17]=true},
    eligible={conquest=true, tier=true, craft=true, honor=true, bloody=true},
    -- ItemBonus type 43 gives the minimum PvP level. A shared item template
    -- (e.g. a crafted ring) needs this or the Heraldry-specific quality bonus.
    bonus={
        conquest=13658, honor=13657, bloody=13659,
        -- Venomous Jeweler's Setting (spell 1309139, item condition 180).
        -- A Varnish adds scaling without adding the eligibility marker.
        settingEligible=13554, settingApplied=13576,
        -- Miasmic Jewelbinder (item 275707, spell 1309820, conditions 181/184).
        jewelbinderEligible=13696, jewelbinderApplied=13695,
        epicCraft=13766, honorCraft=13765,
        oldConquest=13448, oldHonor=13447, oldBloody=13449,
        oldEpicCraft=13571, oldHonorCraft=13570,
    },
    scale={[13658]=344, [13657]=331, [13659]=331},
    tierMin=2055, tierMax=2067,
    -- Some intellect weapons use INVTYPE_WEAPON (and wands RANGEDRIGHT).
    -- Their price matches a caster main hand.
    caster={
        [237911]=true, [237914]=true, [270384]=true, [270387]=true, [270390]=true,
        [270394]=true, [270407]=true, [270455]=true, [270456]=true, [270460]=true,
        [270464]=true, [270822]=true, [270824]=true, [270827]=true, [270830]=true,
        [270833]=true, [277951]=true,
    },
}
-- Venomous Aspirant gear shares the Gladiator slot prices. Only Conquest
-- purchases can use weapon tokens.
season.honor = {}
for slot, price in pairs(season.conquest) do season.honor[slot] = price end
season.settingInventorySlots = {}
for _, slot in pairs(season.settingSlots) do season.settingInventorySlots[slot] = true end
A.Season = season

-- Exact runs of equipment IDs in ItemSparse. Holes and appearance-only items
-- are deliberately excluded. The same IDs work regardless of client language.
local catalog = {}
season.catalog = catalog
local function ranges(key, ...)
    for i = 1, select("#", ...), 2 do
        local low, high = select(i, ...)
        for id = low, high do catalog[id] = key end
    end
end
ranges("conquest", 270563,270839, 270843,270853, 284846,284846)
ranges("honor", 270445,270461, 270464,270541, 270552,270559, 277951,277951,
       280097,280097, 280118,280118)
ranges("bloody", 270347,270388, 270390,270390, 270392,270392, 270394,270408,
       270542,270542, 270549,270551, 277970,277970)
ranges("competitor", 237901,237916, 239677,239685, 240951,240952, 244553,244568,
       244735,244742, 244763,244766, 245751,245753, 245868,245870, 268365,268365, 268479,268479)
-- Previous Midnight season and the three War Within PvP vendor sets.
ranges("old", 255262,255402, 255404,255427, 255429,255576, 255578,255617, 255619,255639,
       255882,255939, 265601,265601, 267371,267371, 267375,267375, 267417,267417,
       218357,218449, 218451,218452, 218460,218737, 223617,223617, 223807,223842,
       223844,223848, 223851,223865, 223867,223868,
       229427,229592, 229594,229713, 229715,229719, 229721,229748, 229750,229763,
       229765,229804, 230106,230151, 230153,230164, 231638,231638, 232620,232620,
       230288,230424, 230426,230548, 230550,230720, 244234,244234, 248340,248341)

-- Representative Thalassian Competitor recipes. Materials are informational:
-- their auction prices, optional reagents and crafter fees are outside the
-- currency plan. SpellReagents and ModifiedCraftingSpellSlot both contribute.
local armorType = {
    WARRIOR="plate", PALADIN="plate", DEATHKNIGHT="plate",
    EVOKER="mail", HUNTER="mail", SHAMAN="mail",
    ROGUE="leather", DRUID="leather", MONK="leather", DEMONHUNTER="leather",
    MAGE="cloth", PRIEST="cloth", WARLOCK="cloth",
}
local recipe = {
    [2]="5 Duskshrouded Stone, 5 Glimmering Gemdust",
    [13]="Medallion - 4 Soul Cipher, 2 Sienna Ink, 3 Thalassian Songwater",
    [14]="Insignia - 4 Soul Cipher, 2 Munsell Ink, 3 Thalassian Songwater",
    [15]="6 Imbued Bright Linen Bolt, 2 Silverleaf Thread, 4 Mote of Light",
    one="Sword - 2 Gloaming Alloy, 1 Silvermoon Weapon Wrap, 8 Luminant Flux",
    caster="Skewer - 2 Gloaming Alloy, 1 Silvermoon Weapon Wrap, 5 Luminant Flux",
    two="Staff or bow - 3 Codified Azeroot. Greatsword - 2 Gloaming Alloy, 1 Silvermoon Weapon Wrap, 8 Luminant Flux",
    shield="Bulwark - 2 Gloaming Alloy, 1 Silvermoon Weapon Wrap, 8 Luminant Flux",
    off="Lamp - 2 Codified Azeroot, 1 Soul Cipher",
}
local flux = {[1]=4,[3]=6,[5]=6,[6]=3,[7]=6,[8]=4,[9]=3,[10]=4}
local leather = {[1]=30,[3]=40,[5]=30,[6]=20,[7]=40,[8]=40,[9]=20,[10]=20}
local scales = {[1]=30,[3]=40,[5]=40,[6]=20,[7]=40,[8]=30,[9]=20,[10]=20}
local mote = {[1]="Wild Magic",[3]="Primal Energy",[5]="Pure Void",[6]="Pure Void",
              [7]="Wild Magic",[8]="Light",[9]="Primal Energy",[10]="Light"}
function A.CraftMaterials(class, slot, weapon)
    if slot == 11 or slot == 12 then return recipe[2] end
    if recipe[slot] or recipe[weapon] then return recipe[slot] or recipe[weapon] end
    local armor = armorType[class]
    if not flux[slot] or not armor then return "Check the crafter's recipe for other materials." end
    if armor == "plate" then
        return "2 Gloaming Alloy, 1 Sin'dorei Armor Banding, "..flux[slot].." Luminant Flux"
    elseif armor == "cloth" then
        return "6 Imbued Bright Linen Bolt, 2 Silverleaf Thread, 4 Carving Canine, 4 Mote of "..mote[slot]
    elseif armor == "mail" then
        return scales[slot].." Void-Tempered Scales, "..(scales[slot]/2).." Void-Tempered Leather, 1 Void-Tempered Plating, 1 Sin'dorei Armor Banding"
    end
    return leather[slot].." Void-Tempered Leather, "..(leather[slot]/2).." Void-Tempered Scales, 1 Void-Tempered Hide, 1 Sin'dorei Armor Banding"
end
