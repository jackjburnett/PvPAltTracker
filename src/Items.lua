-- Inventory snapshots are collected only for the current character. All
-- long-lived references, including pins, use the item's GUID, never its bag slot.
local _, A = ...
local season = A.Season
local weaponKeys = {
    INVTYPE_2HWEAPON="two", INVTYPE_RANGED="two", INVTYPE_RANGEDRIGHT="two",
    INVTYPE_WEAPON="one", INVTYPE_WEAPONMAINHAND="caster", INVTYPE_WEAPONOFFHAND="one",
    INVTYPE_SHIELD="shield", INVTYPE_HOLDABLE="off",
}
local armor = {
    INVTYPE_HEAD=true, INVTYPE_NECK=true, INVTYPE_SHOULDER=true, INVTYPE_CHEST=true,
    INVTYPE_ROBE=true, INVTYPE_WAIST=true, INVTYPE_LEGS=true, INVTYPE_FEET=true,
    INVTYPE_WRIST=true, INVTYPE_HAND=true, INVTYPE_FINGER=true, INVTYPE_TRINKET=true,
    INVTYPE_CLOAK=true,
}

-- Only the primary bonus list can prove scaling or socket eligibility.
-- The separate type/value pairs may carry the original Catalyst item ID
-- (modifier 64, redirected base stats). Gem and relic fields are unrelated.
local function decode(link)
    local raw = link:match("item:([^|]+)")
    local bonuses, gems, lastGem = {}, {}, 0
    if not raw then return bonuses, gems, lastGem end
    local i, lastBonus, lastModifier, key, original = 0, 13
    for field in (raw..":"):gmatch("([^:]*):") do
        i = i + 1
        local n = tonumber(field) or 0
        if i >= 3 and i <= 6 and n > 0 then
            lastGem = i - 2
            gems[lastGem] = true
        end
        if i == 13 then
            lastBonus = i + n
        elseif i > 13 and i <= lastBonus then
            if n > 0 then bonuses[n] = true end
        elseif i == lastBonus + 1 then
            lastModifier = i + 2*n
        elseif i > lastBonus + 1 then
            if not key then key = n
            else
                if key == 64 and n > 0 then original = n end
                key = nil
            end
        end
        if lastModifier and i >= lastModifier then break end
    end
    return bonuses, gems, lastGem, original
end

-- The Catalyst can change the item ID without granting a set bonus. Likewise
-- Lacquer and Varnish add scaling to a PvE item. The instance bonus is what
-- matters for purchases. Keep the more specific tier and recipe identities.
local b = season.bonus
local conquestLevel, starterLevel = season.scale[b.conquest], season.scale[b.honor]
local function scaledKind(id, setID, level, bonus)
    if level == conquestLevel then
        if season.catalog[id] == "competitor" then return "craft" end
        if setID and setID >= season.tierMin and setID <= season.tierMax then return "tier" end
        return "conquest"
    elseif level == starterLevel then
        return bonus == b.bloody and "bloody" or "honor"
    end
end

local function classify(id, setID, bonuses)
    local template = season.catalog[id]
    local bonus = bonuses[b.conquest] and b.conquest or bonuses[b.bloody] and b.bloody
        or bonuses[b.honor] and b.honor
    if bonus then
        local level = season.scale[bonus]
        local kind = scaledKind(id, setID, level, bonus)
        local source = kind == "tier" and "Tier set "..setID.." + PvP bonus " or "PvP bonus "
        return kind, source..bonus, level
    elseif template == "competitor" then
        if bonuses[b.epicCraft] then
            return "craft", "Gladiator Heraldry", season.scale[b.conquest]
        elseif bonuses[b.honorCraft] then
            return "honor", "Aspirant Heraldry", season.scale[b.honor]
        elseif bonuses[b.oldConquest] or bonuses[b.oldHonor] or bonuses[b.oldEpicCraft] or bonuses[b.oldHonorCraft] then
            return "old", "Previous Heraldry"
        end
        return "unknown", "Competitor piece without a known Heraldry bonus"
    elseif template then
        return template, "Vendor item ID "..id, season.scale[b[template]]
    end
    if bonuses[b.oldConquest] or bonuses[b.oldHonor] or bonuses[b.oldBloody] then
        return "old", "Previous PvP scaling"
    end
    return "other", "No recognized PvP template or bonus"
end

-- The two socket items have independent eligibility markers. A 344 PvP
-- Varnish can leave the PvE marker intact. Never infer PvE from a missing
-- PvP marker, or spend Honor on an ambiguous conversion.
local function noSocket(item, bonuses)
    if not season.settingSlots[item.equipLoc] then return nil end
    if item.kind == "old" then return "ineligible" end
    if item.kind == "unknown" or bonuses[b.settingApplied] or bonuses[b.jewelbinderApplied] then
        return "unknown"
    end
    local template = season.catalog[item.id]
    local origin = season.catalog[item.originalID]
    local pvp = bonuses[b.settingEligible] or season.eligible[template] or template == "competitor"
        or season.eligible[origin]
    if bonuses[b.jewelbinderEligible] then return pvp and "unknown" or "pve" end
    if pvp and season.eligible[item.kind] then return "none" end
    if item.pvpLevel or item.originalID then return "unknown" end
    return "ineligible"
end

-- Old snapshots stored the PvP level even when the item's template was
-- unrecognized. Repair them offline, including bank items, without querying
-- another character's inventory or changing any GUIDs, pins or targets.
function A.UpgradeItemScaling(c)
    if c.season and c.season ~= A.SeasonKey(season.expansion, season.display) then return end
    for _, item in ipairs(c.items) do
        local bonuses = {}
        if item.link then
            local ids, _, _, original = decode(item.link)
            bonuses, item.originalID = ids, original
        end
        if item.kind == "unknown" or item.kind == "other" then
            local kind, source, level = classify(item.id, nil, bonuses)
            if not level then
                level = item.pvpLevel
                kind, source = scaledKind(item.id, nil, level), "Saved PvP scaling"
            end
            if kind and level then
                item.kind, item.source, item.pvpLevel = kind, source, level
            end
        end
        if item.socketCount == 0 and item.link and season.settingSlots[item.equipLoc] then
            item.socket = noSocket(item, bonuses)
        end
    end
end

-- Abort the affected snapshot rather than branching on or persisting a secret.
-- The outer caller coalesces events and retries after the restriction clears.
local function plain(v)
    if issecretvalue and issecretvalue(v) then error("Restricted item field", 0) end
    return v
end

-- As in ItemMixin:GetCurrentItemLevel, read a loaded instance by location.
-- Only a full link can stand in for it. An item ID loses upgrades and bonuses.
local function validLevel(level)
    if type(plain(level)) == "number" and level > 0 and level < math.huge then return level end
end

local function itemLevel(location, link)
    if C_Item.GetCurrentItemLevel then
        local level = validLevel(C_Item.GetCurrentItemLevel(location))
        if level then return level end
    end
    if C_Item.GetDetailedItemLevelInfo then
        local actual, preview = C_Item.GetDetailedItemLevelInfo(link)
        if not plain(preview) then return validLevel(actual) end
    end
end

-- Only accept the full localized PvP effect. An ordinary level line (even
-- 344), a stat, a set description or an unrelated proc is not scaling.
local tooltipLevels = {}
if type(PVP_ITEM_LEVEL_TOOLTIP) == "string" then
    for _, level in ipairs({conquestLevel, starterLevel}) do
        local ok, text = pcall(string.format, PVP_ITEM_LEVEL_TOOLTIP, level)
        if ok then tooltipLevels[text] = level end
    end
end

local function readScalingLine(item, setID, text)
    if not plain(text) then return end
    local effect = text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[%w_]+:",""):gsub("|r","")
    local level = tooltipLevels[effect]
    if level then
        item.kind = scaledKind(item.id, setID, level)
        item.source, item.pvpLevel = "PvP scaling on item tooltip", level
    end
end

local function inspectItem(item, equipped, bonuses, linked, lastGem, setID)
    local link = item.link
    local total = plain(C_Item.GetItemNumSockets(link))
    local added = plain(C_Item.GetItemNumAddedSockets(link))
    -- The paper doll uses the total, which already includes added sockets.
    -- Merge evidence by position, including a filled second slot after a gap.
    local count = math.max(total or 0, added or 0, lastGem)
    local filled = 0
    for index = 1, math.max(count, equipped and 1 or 0) do
        local gemID = plain(C_Item.GetItemGemID(link, index))
        if linked[index] or (gemID and gemID > 0) then
            filled = filled + 1
            count = math.max(count, index)
        end
    end
    -- Share the existing equipped tooltip read. Bags and bank use the
    -- instance bonus list without building hundreds of tooltips per scan.
    local needLevel = not item.pvpLevel and item.kind ~= "old" and next(tooltipLevels) ~= nil
    local needSockets = count == 0
    if equipped and (needSockets or needLevel) and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local tip = plain(C_TooltipInfo.GetHyperlink(link))
        if tip then
            for _, line in ipairs(plain(tip.lines) or {}) do
                local kind = plain(plain(line).type)
                if needLevel and not item.pvpLevel then readScalingLine(item, setID, line.leftText) end
                if needSockets and kind == Enum.TooltipDataLineType.GemSocketEnchantment then
                    count, filled = count + 1, filled + 1
                elseif needSockets and kind == Enum.TooltipDataLineType.GemSocket then
                    count = count + 1
                end
            end
        end
    end
    if count == 0 and (total ~= 0 or added ~= 0) then return "unknown" end
    item.socketCount, item.gemCount = count, filled
    if count > 0 then return filled == count and "gem" or "empty" end
    return noSocket(item, bonuses)
end

local function describe(uid, id, link, equipLoc, icon, subClass, equipped)
    local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, setID = C_Item.GetItemInfo(link)
    if not plain(name) then return end
    local item = {uid=uid, id=id, link=link, name=name, icon=icon, equipLoc=equipLoc}
    local bonuses, linked, lastGem, original = decode(link)
    item.originalID = original
    item.kind, item.source, item.pvpLevel = classify(id, plain(setID), bonuses)
    item.weapon = weaponKeys[equipLoc]
    if item.weapon and (season.caster[id] or (equipLoc == "INVTYPE_RANGEDRIGHT" and subClass == 19)) then
        item.weapon = "caster"
    end
    local unique, _, limit, group = C_Item.GetItemUniquenessByID(link)
    if plain(group) and group > 0 then
        item.unique = "category:"..group
        item.uniqueLimit = plain(limit) and limit > 0 and limit or 1
    elseif plain(unique) then
        item.unique, item.uniqueLimit = "item:"..id, 1
    end
    item.socket = inspectItem(item, equipped, bonuses, linked, lastGem, setID)
    return item
end

local function collect(scan, location, id, where, slot)
    local actual, _, _, equipLoc, icon, _, subClass = C_Item.GetItemInfoInstant(id)
    if not plain(actual) then
        C_Item.RequestLoadItemDataByID(id)
        scan.pending = true
        return
    end
    if not armor[plain(equipLoc)] and not weaponKeys[equipLoc] then return end
    local uid = plain(C_Item.GetItemGUID(location))
    if not uid or plain(C_Item.IsLocked(location)) then
        scan.pending = true
        return
    end
    if not plain(C_Item.IsItemDataCached(location)) then
        C_Item.RequestLoadItemData(location)
        scan.pending = true
        return
    end
    if where ~= "equip" and C_PlayerInfo and C_PlayerInfo.CanUseItem
        and plain(C_PlayerInfo.CanUseItem(id)) == false then return end
    local link = plain(C_Item.GetItemLink(location))
    if not link then scan.pending = true; return end
    local item = describe(uid, id, link, equipLoc, plain(icon), plain(subClass), where == "equip")
    if not item then
        C_Item.RequestLoadItemData(location)
        scan.pending = true
        return
    end
    item.ilvl = itemLevel(location, link)
    item.loc, item.slot = where, slot
    scan[#scan+1] = item
end

local function bag(scan, bagID, where)
    local size = plain(C_Container.GetContainerNumSlots(bagID))
    if not size or (size == 0 and (bagID == 0 or where == "bank")) then
        scan.pending = true
        return
    end
    for pos = 1, size do
        local id = plain(C_Container.GetContainerItemID(bagID, pos))
        if id then collect(scan, ItemLocation:CreateFromBagAndSlot(bagID, pos), id, where) end
    end
end

local function scanCarried()
    local scan = {}
    for slot = 1, 17 do
        if slot ~= 4 then -- no shirt
            local location = ItemLocation:CreateFromEquipmentSlot(slot)
            if plain(C_Item.DoesItemExist(location)) then
                collect(scan, location, plain(C_Item.GetItemID(location)), "equip", slot)
            end
        end
    end
    for bagID = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do bag(scan, bagID, "bag") end
    -- Carried stock only. Never count the same banked or Warband stack for
    -- multiple characters. false args exclude bank, charges and shared storage.
    local stock = {}
    for key, id in pairs(season.stock) do
        stock[key] = plain(C_Item.GetItemCount(id, false, false, false, false))
        if not stock[key] then scan.pending = true end
    end
    return scan, stock
end

local function scanBank()
    local personal = Enum.BankType.Character
    if not plain(C_Bank.CanUseBank(personal)) then return end
    local tabs = plain(C_Bank.FetchPurchasedBankTabIDs(personal))
    if not tabs or #tabs == 0 then return end
    local scan = {}
    for _, tab in ipairs(tabs) do bag(scan, plain(tab), "bank") end
    return scan
end

-- PaperDollFrame uses the second return for equipped, the third for PvP.
-- Never infer an offline character's level from the current player.
function A.ScanLevel(c)
    if not GetAverageItemLevel or (InCombatLockdown and InCombatLockdown()) then return end
    local ok, _, equipped, pvp = pcall(GetAverageItemLevel)
    if not ok or (issecretvalue and issecretvalue(equipped)) or type(equipped)~="number" or equipped<=0 then return end
    c.ilvl,c.ilvlAt = equipped,GetServerTime()
    if not (issecretvalue and issecretvalue(pvp)) and type(pvp)=="number" and pvp>0 then
        c.ilvlPvp,c.ilvlPvpAt = pvp,c.ilvlAt
    end
end

-- Commit only complete snapshots. A missing bank tab cannot blank carried
-- gear and a withdrawn GUID always replaces its older bank record.
function A.ScanItems(c, bankOpen)
    if InCombatLockdown and InCombatLockdown() then c.scanPending = true; return true end
    local ok, carried, stock = pcall(scanCarried)
    local bankOK, bank = true, nil
    if bankOpen then bankOK, bank = pcall(scanBank) end
    local carriedReady = ok and not carried.pending
    local bankReady = bankOK and bank and not bank.pending
    c.scanPending = not carriedReady or not bankOK or (bank and bank.pending) or nil
    c.scanError = not ok and "Inventory read unavailable" or not bankOK and "Bank read unavailable" or nil
    if not carriedReady then return true end
    local items, seen = {}, {}
    local function include(item)
        if not seen[item.uid] then
            seen[item.uid] = true
            items[#items+1] = item
        end
    end
    for _, item in ipairs(carried) do include(item) end
    for _, item in ipairs(bankReady and bank or c.items or {}) do
        if item.loc == "bank" then include(item) end
    end
    c.items, c.stock, c.itemsAt = items, stock, GetServerTime()
    if bankReady then c.bankAt = c.itemsAt end
    return c.scanPending == true
end
