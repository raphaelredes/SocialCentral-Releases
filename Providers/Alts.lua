local _, ns = ...

local Safe = ns.Safe
local Compat = ns.Compat
local L = ns.L

-- Records snapshots of the player's own characters across logins (WoW: Forever FirstName + Surname aware).
local Alts = {}
ns.Alts = Alts
table.insert(ns.modules, Alts)

local cachedMyGuid
local mySurnameConfirmed = false
local surnameChatRegistered = false

local function CurrentAltKey()
    if ns.Store and ns.Store.GetCurrentAltKey then
        return ns.Store:GetCurrentAltKey()
    end
    return Compat.CharacterKey and Compat.CharacterKey() or nil
end

local SURNAME_CHAT_EVENTS = {
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_WHISPER",
}

local function UnregisterSurnameChatEvents()
    if not surnameChatRegistered then return end
    surnameChatRegistered = false
    for _, chatEv in ipairs(SURNAME_CHAT_EVENTS) do
        ns.UnregisterEvent(Alts, chatEv)
    end
end

local function ApplyAuthorSurname(author, guid)
    if mySurnameConfirmed then
        UnregisterSurnameChatEvents()
        return
    end
    if not (ns.db and ns.db.alts) then return end
    if not cachedMyGuid then
        cachedMyGuid = Safe.String(Safe.Call(UnitGUID, "player"))
    end
    local cleanGuid = Safe.String(guid)
    if not (cachedMyGuid and cleanGuid and cleanGuid == cachedMyGuid) then return end
    local cleanAuthor = Safe.String(author)
    if not cleanAuthor then return end

    local key = CurrentAltKey()
    local rec = key and ns.db.alts[key]
    if not rec then
        Alts:Snapshot()
        rec = key and ns.db.alts[key]
    end
    if not rec then return end

    local parsed = Compat.ParseForeverFullName(cleanAuthor)
    local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
    if parsed and parsed.surname and lowerFn(parsed.firstName) == lowerFn(rec.firstName or rec.name or "") then
        if rec.surname ~= parsed.surname or rec.fullName ~= parsed.fullName then
            rec.firstName = parsed.firstName
            rec.surname = parsed.surname
            rec.fullName = parsed.fullName
            if Compat.CacheForeverFullName then
                Compat.CacheForeverFullName(cachedMyGuid, rec.fullName, rec.firstName)
            end
            ns:Emit("ALTS_UPDATED")
        end
        mySurnameConfirmed = true
        UnregisterSurnameChatEvents()
    end
end

local EQUIP_SLOT_COUNT = 19
local BAG_IDS = { 0, 1, 2, 3, 4 }
local BANK_BAG_IDS = { -1, 5, 6, 7, 8, 9, 10, 11 }
local MAX_CONTAINER_ITEMS = 260

local SECONDARY_PROF_PATTERNS = {
    "first aid", "primeiros socorros", "primeros auxilios",
    "cooking", "culinaria", "culinária", "cocina",
    "fishing", "pescaria", "pesca",
}

local CLASS_REAGENT_ITEMS = {
    WARLOCK = { [6265] = "Soul Shards" },
    SHAMAN  = { [17030] = "Ankh", [17058] = "Fish Oil", [17057] = "Shiny Fish Scales" },
    MAGE    = { [17031] = "Rune of Teleportation", [17032] = "Rune of Portals", [17020] = "Arcane Powder" },
    PRIEST  = { [17029] = "Sacred Candle", [17028] = "Holy Candle" },
    DRUID   = { [17026] = "Wild Thornroot", [17038] = "Ironwood Seed" },
    PALADIN = { [17033] = "Symbol of Divinity", [21177] = "Symbol of Kings" },
    ROGUE   = { [5140] = "Flash Powder", [5530] = "Blinding Powder", [5060] = "Thieves' Tools" },
}

local catalogParsedCache = {}
local catalogCacheCount = 0

local function ExtractLinkDisplayName(link)
    if type(link) ~= "string" then return "" end
    return link:match("%[(.-)%]") or ""
end

local function CompactItemLinkStr(link)
    if type(link) ~= "string" or link == "" then return nil end
    local raw = link:match("|H(item:[^|]+)|h") or link:match("^(item:[^|]+)")
    if not raw then return nil end
    local f = { strsplit(":", raw) }
    local hasMod = false
    for idx = 3, 8 do
        if f[idx] and f[idx] ~= "" and f[idx] ~= "0" then
            hasMod = true
            break
        end
    end
    if not hasMod then
        local modsMask = f[12]
        local numBonus = tonumber(f[14]) or 0
        if (modsMask and modsMask ~= "" and modsMask ~= "0") or numBonus > 0 then
            hasMod = true
        end
    end
    if not hasMod then
        return nil
    end
    while #f > 2 and (f[#f] == "" or f[#f]:find("^Player%-")) do
        f[#f] = nil
    end
    return table.concat(f, ":")
end

local function CatalogUpsert(itemID, link, name, icon, quality)
    local id = tonumber(itemID)
    if not id or id <= 0 then
        if type(link) == "string" then
            id = tonumber(link:match("item:(%d+)"))
        end
    end
    if not id or id <= 0 then return nil end

    local catalog = ns.db and ns.db.itemCatalog
    local existingRaw = catalog and catalog[id]
    local cName, cIcon, cQual, cClass, cSub, cEquip
    if type(existingRaw) == "string" and existingRaw ~= "" then
        local p1, p2, p3, p4, p5, p6 = strsplit("\t", existingRaw)
        cName = p1 ~= "" and p1 or nil
        cIcon = tonumber(p2) or (p2 ~= "" and p2 or nil)
        cQual = tonumber(p3)
        cClass = tonumber(p4)
        cSub = tonumber(p5)
        cEquip = (p6 and p6 ~= "") and p6 or nil
    end

    local resolvedName = (type(name) == "string" and name ~= "") and name or ExtractLinkDisplayName(link)
    if (not resolvedName or resolvedName == "") and not cName and C_Item and C_Item.GetItemNameByID then
        local okN, iName = pcall(C_Item.GetItemNameByID, id)
        local cleanN = okN and Safe.String(iName) or nil
        if cleanN and cleanN ~= "" then resolvedName = cleanN end
    end
    local finalName = resolvedName or cName or ""
    finalName = finalName:gsub("[\t\r\n]+", " ")

    local needInstant = (cClass == nil) or (not icon and not cIcon)
    local instIcon, classID, subClassID, equipLoc = cIcon, cClass, cSub, cEquip
    if needInstant and GetItemInfoInstant then
        local okI, _, _, _, eqLoc, fIcon, cId, sId = pcall(GetItemInfoInstant, link or id)
        if okI then
            equipLoc = Safe.String(eqLoc) or equipLoc
            instIcon = Safe.Value(fIcon) or instIcon
            classID = Safe.Number(cId) or classID
            subClassID = Safe.Number(sId) or subClassID
        end
    end

    local finalIcon = icon or instIcon or cIcon
    if not finalIcon and C_Item and C_Item.GetItemIconByID then
        local okIc, fID = pcall(C_Item.GetItemIconByID, id)
        if okIc and Safe.Value(fID) then finalIcon = Safe.Value(fID) end
    end

    local finalQual = quality
    if (not finalQual or finalQual == 1) and (cQual == nil or cQual == 1) and C_Item and C_Item.GetItemQualityByID then
        local okQ, qVal = pcall(C_Item.GetItemQualityByID, id)
        if okQ and Safe.Number(qVal) then finalQual = Safe.Number(qVal) end
    end
    finalQual = finalQual or cQual or 1

    if catalog and (not existingRaw or (finalName ~= "" and not cName) or (cClass == nil and classID ~= nil) or (finalIcon and not cIcon) or (finalQual ~= cQual)) then
        local packed = table.concat({
            finalName,
            tostring(finalIcon or ""),
            tostring(finalQual),
            tostring(classID or ""),
            tostring(subClassID or ""),
            tostring(equipLoc or ""),
        }, "\t")
        if packed ~= existingRaw then
            catalog[id] = packed
            catalogParsedCache[id] = nil
        end
    end
    return id, finalName, finalIcon, finalQual, classID, subClassID, equipLoc
end

local function CatalogLookup(itemID)
    local id = tonumber(itemID)
    if not id or id <= 0 then return nil end
    local cached = catalogParsedCache[id]
    if cached then
        return cached[1], cached[2], cached[3], cached[4], cached[5], cached[6]
    end
    local catalog = ns.db and ns.db.itemCatalog
    local raw = catalog and catalog[id]
    if type(raw) ~= "string" or raw == "" then
        return nil
    end
    local p1, p2, p3, p4, p5, p6 = strsplit("\t", raw)
    local name = (p1 and p1 ~= "") and p1 or nil
    local icon = tonumber(p2) or ((p2 and p2 ~= "") and p2 or nil)
    local qual = tonumber(p3)
    local cls = tonumber(p4)
    local sub = tonumber(p5)
    local eq = (p6 and p6 ~= "") and p6 or nil
    if catalogCacheCount >= 500 then
        catalogParsedCache = {}
        catalogCacheCount = 0
    end
    catalogParsedCache[id] = { name, icon, qual, cls, sub, eq }
    catalogCacheCount = catalogCacheCount + 1
    return name, icon, qual, cls, sub, eq
end

local function BuildPackedSlotString(itemID, count, itemStr)
    local cnt = math.max(1, tonumber(count) or 1)
    if itemStr and itemStr ~= "" then
        return string.format("%d\t%d\t%s", itemID, cnt, itemStr:gsub("[\r\n]", ""))
    elseif cnt > 1 then
        return string.format("%d\t%d", itemID, cnt)
    end
    return tostring(itemID)
end

local function PackRawItem(raw)
    if type(raw) == "string" then
        return raw
    end
    if type(raw) ~= "table" then return nil end
    local id = tonumber(raw.itemID)
    if not id or id <= 0 then
        id = type(raw.link) == "string" and tonumber(raw.link:match("item:(%d+)")) or nil
    end
    if not id or id <= 0 then
        return raw
    end
    CatalogUpsert(id, raw.link, raw.name, raw.icon, raw.quality)
    local customStr = CompactItemLinkStr(raw.link)
    return BuildPackedSlotString(id, raw.count or 1, customStr)
end

local function PackContainerList(rawItems)
    if type(rawItems) ~= "table" then return {}, "" end
    local packed = {}
    local mergedPlainIdx = {}
    for _, raw in ipairs(rawItems) do
        if type(raw) == "string" then
            local p1, p2, p3 = strsplit("\t", raw)
            local id = tonumber(p1)
            local cnt = math.max(1, tonumber(p2) or 1)
            local itemStr = (p3 and p3 ~= "") and p3 or nil
            if id and not itemStr then
                local existingIdx = mergedPlainIdx[id]
                if existingIdx then
                    local ep1, ep2 = strsplit("\t", packed[existingIdx])
                    packed[existingIdx] = BuildPackedSlotString(id, (tonumber(ep2) or 1) + cnt, nil)
                else
                    local idx = #packed + 1
                    packed[idx] = BuildPackedSlotString(id, cnt, nil)
                    mergedPlainIdx[id] = idx
                end
            else
                packed[#packed + 1] = raw
            end
        elseif type(raw) == "table" then
            local id = tonumber(raw.itemID) or (type(raw.link) == "string" and tonumber(raw.link:match("item:(%d+)")))
            if id and id > 0 then
                CatalogUpsert(id, raw.link, raw.name, raw.icon, raw.quality)
                local customStr = CompactItemLinkStr(raw.link)
                local cnt = math.max(1, tonumber(raw.count) or 1)
                if not customStr then
                    local existingIdx = mergedPlainIdx[id]
                    if existingIdx then
                        local _, ep2 = strsplit("\t", packed[existingIdx])
                        packed[existingIdx] = BuildPackedSlotString(id, (tonumber(ep2) or 1) + cnt, nil)
                    else
                        local idx = #packed + 1
                        packed[idx] = BuildPackedSlotString(id, cnt, nil)
                        mergedPlainIdx[id] = idx
                    end
                else
                    packed[#packed + 1] = BuildPackedSlotString(id, cnt, customStr)
                end
            else
                packed[#packed + 1] = raw
            end
        end
    end
    local sigParts = {}
    for i = 1, #packed do
        local v = packed[i]
        if type(v) == "string" then
            sigParts[i] = v
        elseif type(v) == "table" then
            sigParts[i] = string.format("raw:%s:%s:%s:%s", tostring(v.name or ""), tostring(v.icon or ""), tostring(v.count or 1), tostring(v.quality or 1))
        else
            sigParts[i] = tostring(v)
        end
    end
    return packed, table.concat(sigParts, "\n")
end

local function BuildEquipDigest(equipTbl)
    if type(equipTbl) ~= "table" then return "" end
    local parts = {}
    for slotId = 1, EQUIP_SLOT_COUNT do
        local v = equipTbl[slotId]
        if type(v) == "string" then
            parts[slotId] = v
        elseif type(v) == "table" then
            parts[slotId] = tostring(PackRawItem(v) or "")
        else
            parts[slotId] = ""
        end
    end
    return table.concat(parts, "\n")
end

local function IsSecondarySkillName(skillName)
    if type(skillName) ~= "string" then return false end
    local low = skillName:lower()
    for _, pat in ipairs(SECONDARY_PROF_PATTERNS) do
        if low:find(pat, 1, true) then
            return true
        end
    end
    return false
end

local function SnapshotProfessions(prevProfs)
    local out = {}
    local seen = {}
    if GetProfessions and GetProfessionInfo then
        local okP, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
        if okP then
            local slots = {
                Safe.Value(p1),
                Safe.Value(p2),
                Safe.Value(p3),
                Safe.Value(p4),
                Safe.Value(p5),
                Safe.Value(p6),
            }
            for idx = 1, 6 do
                local pId = slots[idx]
                if pId then
                    local ok, name, icon, rank, maxRank = pcall(GetProfessionInfo, pId)
                    name = ok and Safe.String(name) or nil
                    local nameKey = name and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(name)) or name:lower()) or nil
                    if name and name ~= "" and not seen[nameKey] then
                        seen[nameKey] = true
                        out[#out + 1] = {
                            name = name,
                            rank = Safe.Number(rank) or 0,
                            maxRank = Safe.Number(maxRank) or 0,
                            icon = Safe.Value(icon),
                            isPrimary = (idx <= 2),
                        }
                    end
                end
            end
        end
    end

    if GetNumSkillLines and GetSkillLineInfo then
        local count = Safe.Number(Safe.Call(GetNumSkillLines)) or 0
        local currentHeader = ""
        for i = 1, count do
            local ok, sName, isHeader, _, sRank, _, _, sMaxRank, isAbandonable = pcall(GetSkillLineInfo, i)
            if ok then
                sName = Safe.String(sName)
                if Safe.Value(isHeader) then
                    currentHeader = sName and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(sName)) or sName:lower()) or ""
                elseif sName and sName ~= "" then
                    local sNameKey = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(sName)) or sName:lower()
                    if not seen[sNameKey] then
                        local inProfHeader = currentHeader:find("profiss", 1, true)
                            or currentHeader:find("profession", 1, true)
                            or currentHeader:find("profesion", 1, true)
                            or currentHeader:find("profesi\195\179n", 1, true)
                        local abandonable = (Safe.Value(isAbandonable) == true) or (Safe.Number(isAbandonable) == 1)
                        local secondary = IsSecondarySkillName(sName)
                        if inProfHeader or abandonable or secondary then
                            seen[sNameKey] = true
                            out[#out + 1] = {
                                name = sName,
                                rank = Safe.Number(sRank) or 0,
                                maxRank = Safe.Number(sMaxRank) or 0,
                                isPrimary = (abandonable or (inProfHeader and not secondary)) and true or false,
                            }
                        end
                    end
                end
            end
        end
    end

    local skillCount = GetNumSkillLines and (Safe.Number(Safe.Call(GetNumSkillLines)) or 0) or 0
    if #out == 0 and skillCount == 0 and type(prevProfs) == "table" and #prevProfs > 0 then
        return prevProfs
    end
    return out
end

local function SnapshotLockouts(prevLockouts)
    local out = {}
    local now = time()
    if GetNumSavedInstances and GetSavedInstanceInfo then
        local count = Safe.Number(Safe.Call(GetNumSavedInstances)) or 0
        for i = 1, count do
            local ok, name, id, reset, _, locked, extended, _, isRaid, _, difficultyName, numEncounters, encounterProgress = pcall(GetSavedInstanceInfo, i)
            if ok then
                name = Safe.String(name)
                local cleanReset = Safe.Number(reset) or 0
                local isLocked = Safe.Value(locked) == true
                local isExt = Safe.Value(extended) == true
                if name and name ~= "" and (isLocked or isExt or cleanReset > 0) then
                    out[#out + 1] = {
                        name = name,
                        id = Safe.Number(id) or 0,
                        reset = cleanReset,
                        expiresAt = (cleanReset > 0) and (now + cleanReset) or 0,
                        locked = isLocked,
                        extended = isExt,
                        isRaid = Safe.Value(isRaid) == true,
                        difficultyName = Safe.String(difficultyName) or "",
                        numEncounters = Safe.Number(numEncounters) or 0,
                        encounterProgress = Safe.Number(encounterProgress) or 0,
                    }
                end
            end
        end
    end
    if #out == 0 and not Alts._instanceInfoReady and type(prevLockouts) == "table" then
        for _, lk in ipairs(prevLockouts) do
            if type(lk) == "table" and (lk.expiresAt or 0) > now then
                out[#out + 1] = lk
            end
        end
    end
    return out
end

local TRACKED_MARK_ITEM_IDS = {
    [20558] = true,
    [20559] = true,
    [20560] = true,
    [29024] = true,
    [29434] = true,
    [22526] = true,
    [19698] = true,
    [19699] = true,
    [19700] = true,
    [12840] = true,
    [12841] = true,
    [12843] = true,
    [21229] = true,
}

local function SnapshotReputations(prevReps)
    local out = {}
    if GetNumFactions and GetFactionInfo then
        local total = Safe.Number(Safe.Call(GetNumFactions)) or 0
        for i = 1, math.min(total, 120) do
            local ok, name, _, standingId, barMin, barMax, barValue, _, _, isHeader, _, hasRep = pcall(GetFactionInfo, i)
            if ok then
                name = Safe.String(name)
                local st = Safe.Number(standingId) or 0
                local hdr = Safe.Value(isHeader) == true
                local hRep = Safe.Value(hasRep) == true
                if name and name ~= "" and ((not hdr) or hRep) and st >= 5 then
                    local bMin = Safe.Number(barMin) or 0
                    local bMax = Safe.Number(barMax) or 1
                    local bVal = Safe.Number(barValue) or 0
                    local span = math.max(1, bMax - bMin)
                    local cur = math.max(0, bVal - bMin)
                    out[#out + 1] = {
                        name = name,
                        standing = st,
                        cur = cur,
                        max = span,
                    }
                end
            end
        end
        table.sort(out, function(a, b)
            if (a.standing or 0) ~= (b.standing or 0) then
                return (a.standing or 0) > (b.standing or 0)
            end
            if (a.cur or 0) ~= (b.cur or 0) then
                return (a.cur or 0) > (b.cur or 0)
            end
            return tostring(a.name or "") < tostring(b.name or "")
        end)
        while #out > 24 do
            table.remove(out)
        end
    end
    if #out == 0 and type(prevReps) == "table" then
        return prevReps
    end
    return out
end

local function SnapshotMarksFromStorage(bags, bank)
    local byId = {}
    local function scanList(list)
        if type(list) ~= "table" then return end
        for _, it in ipairs(list) do
            local iid, cnt, name, icon = nil, 1, nil, nil
            if Alts.ParseItemRaw then
                local pId, pCnt, _, pName, pIcon = Alts:ParseItemRaw(it)
                iid = pId
                cnt = pCnt or 1
                name = pName
                icon = pIcon
            elseif type(it) == "string" then
                local p1, p2 = strsplit("\t", it)
                iid = tonumber(p1)
                cnt = math.max(1, tonumber(p2) or 1)
            elseif type(it) == "table" then
                iid = tonumber(it.itemID or it.id)
                cnt = math.max(1, tonumber(it.count) or 1)
                name = it.name
                icon = it.icon
            end
            if iid and TRACKED_MARK_ITEM_IDS[iid] then
                if (not name or name == "") and C_Item and C_Item.GetItemNameByID then
                    name = Safe.String(Safe.Call(C_Item.GetItemNameByID, iid))
                end
                if (not icon) and C_Item and C_Item.GetItemIconByID then
                    icon = Safe.Value(Safe.Call(C_Item.GetItemIconByID, iid))
                end
                local rec = byId[iid]
                if not rec then
                    rec = { id = iid, name = name or ("Item #" .. tostring(iid)), count = 0, icon = icon }
                    byId[iid] = rec
                else
                    if (not rec.name or rec.name:find("^Item #")) and name and name ~= "" then
                        rec.name = name
                    end
                    if not rec.icon and icon then
                        rec.icon = icon
                    end
                end
                rec.count = rec.count + (tonumber(cnt) or 1)
            end
        end
    end
    scanList(bags)
    scanList(bank)
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize and C_CurrencyInfo.GetCurrencyListInfo then
        local cSize = Safe.Number(Safe.Call(C_CurrencyInfo.GetCurrencyListSize)) or 0
        for i = 1, math.min(cSize, 60) do
            local info = Safe.Call(C_CurrencyInfo.GetCurrencyListInfo, i)
            if type(info) == "table" and Safe.Value(info.isHeader) ~= true then
                local q = Safe.Number(info.quantity) or 0
                local nm = Safe.String(info.name)
                if q > 0 and nm and nm ~= "" then
                    local key = "cur:" .. nm
                    byId[key] = { id = 0, name = nm, count = q, icon = Safe.Value(info.iconFileID) }
                end
            end
        end
    end
    local out = {}
    for _, rec in pairs(byId) do
        if (rec.count or 0) > 0 then
            out[#out + 1] = rec
        end
    end
    table.sort(out, function(a, b)
        if (a.count or 0) ~= (b.count or 0) then
            return (a.count or 0) > (b.count or 0)
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    while #out > 12 do
        table.remove(out)
    end
    return out
end

function Alts:GetStandingLabel(standing)
    if standing == 8 then return L["Exalted"]
    elseif standing == 7 then return L["Revered"]
    elseif standing == 6 then return L["Honored"]
    elseif standing == 5 then return L["Friendly"]
    end
    return L["Neutral"]
end

function Alts:GetReputations(altData)
    if type(altData) ~= "table" or type(altData.reputations) ~= "table" then
        return {}
    end
    return altData.reputations
end

function Alts:GetMarks(altData)
    if type(altData) ~= "table" or type(altData.marks) ~= "table" then
        return {}
    end
    return altData.marks
end

local function ResolveItemVisuals(itemRef, icon, quality, link)
    if itemRef and C_Item then
        if not icon and C_Item.GetItemIconByID then
            local ok, fileID = pcall(C_Item.GetItemIconByID, itemRef)
            if ok and Safe.Value(fileID) then
                icon = Safe.Value(fileID)
            end
        end
        if not quality and C_Item.GetItemQualityByID then
            local ok, itemQual = pcall(C_Item.GetItemQualityByID, itemRef)
            if ok and Safe.Number(itemQual) then
                quality = Safe.Number(itemQual)
            end
        end
    end
    return icon, quality or 1, link
end

local function ReadEquipSlot(slotId)
    local itemID = Safe.Number(Safe.Call(GetInventoryItemID, "player", slotId))
    local link = Safe.String(Safe.Call(GetInventoryItemLink, "player", slotId))
    local icon = Safe.Value(Safe.Call(GetInventoryItemTexture, "player", slotId))
    local quality = Safe.Number(Safe.Call(GetInventoryItemQuality, "player", slotId))
    if itemID or link then
        icon, quality, link = ResolveItemVisuals(link or itemID, icon, quality, link)
        local id = CatalogUpsert(itemID, link, nil, icon, quality)
        if id then
            return BuildPackedSlotString(id, 1, CompactItemLinkStr(link))
        end
        return {
            itemID = itemID,
            link = link,
            icon = icon,
            quality = quality or 1,
        }
    end
    return nil
end

local function SnapshotEquipment()
    local equip = {}
    for slotId = 1, EQUIP_SLOT_COUNT do
        local slotRec = ReadEquipSlot(slotId)
        if slotRec then
            equip[slotId] = slotRec
        end
    end
    return equip
end

local function SnapshotEquipmentDelta(prevEquip, dirtySlots, isFull, ownerKey)
    if isFull or type(prevEquip) ~= "table" or not Alts._equipCacheValid or Alts._equipCacheOwner ~= ownerKey then
        local equip = SnapshotEquipment()
        Alts._equipCacheValid = true
        Alts._equipCacheOwner = ownerKey
        local changed = true
        if type(prevEquip) == "table" and BuildEquipDigest(equip) == BuildEquipDigest(prevEquip) then
            changed = false
        end
        return equip, changed
    end
    if type(dirtySlots) ~= "table" or next(dirtySlots) == nil then
        return prevEquip, false
    end
    local out = {}
    for k, v in pairs(prevEquip) do
        out[k] = PackRawItem(v) or v
    end
    for slotId in pairs(dirtySlots) do
        if type(slotId) == "number" and slotId >= 1 and slotId <= EQUIP_SLOT_COUNT then
            out[slotId] = ReadEquipSlot(slotId)
        end
    end
    local changed = BuildEquipDigest(out) ~= BuildEquipDigest(prevEquip)
    return out, changed
end

local function SnapshotContainerRange(bagList)
    local items = {}
    local freeSlots = 0
    local totalSlots = 0

    local getNumSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
    local getItemInfo = C_Container and C_Container.GetContainerItemInfo
    local legacyGetItemInfo = _G.GetContainerItemInfo
    local getLegacyLink = _G.GetContainerItemLink

    if not getNumSlots then
        return items, freeSlots, totalSlots
    end

    for _, bagId in ipairs(bagList) do
        local okNum, numSlots = pcall(getNumSlots, bagId)
        numSlots = okNum and Safe.Number(numSlots) or 0
        if numSlots and numSlots > 0 then
            totalSlots = totalSlots + numSlots
            for slotId = 1, numSlots do
                local icon, count, quality, link, itemID
                if getItemInfo then
                    local okInfo, info, r2, _, r4, _, _, r7, _, _, r10 = pcall(getItemInfo, bagId, slotId)
                    if okInfo and type(info) == "table" then
                        icon = Safe.Value(info.iconFileID)
                        count = Safe.Number(info.stackCount) or 1
                        quality = Safe.Number(info.quality)
                        link = Safe.String(info.hyperlink)
                        itemID = Safe.Number(info.itemID)
                    elseif okInfo and info ~= nil and type(info) ~= "table" then
                        icon = Safe.Value(info)
                        count = Safe.Number(r2) or 1
                        quality = Safe.Number(r4)
                        link = Safe.String(r7)
                        itemID = Safe.Number(r10)
                    end
                end
                if not icon and not link and not itemID and legacyGetItemInfo then
                    local okLegacy, lTex, lCnt, _, lQual, _, _, lLink, _, _, lId = pcall(legacyGetItemInfo, bagId, slotId)
                    if okLegacy and (lTex or lLink or lId) then
                        icon = Safe.Value(lTex)
                        count = Safe.Number(lCnt) or 1
                        quality = Safe.Number(lQual)
                        link = Safe.String(lLink)
                        itemID = Safe.Number(lId)
                    end
                end
                if not link and getLegacyLink then
                    link = Safe.String(Safe.Call(getLegacyLink, bagId, slotId))
                end

                if icon or link or itemID then
                    icon, quality, link = ResolveItemVisuals(link or itemID, icon, quality, link)
                    if #items < MAX_CONTAINER_ITEMS then
                        local id = CatalogUpsert(itemID, link, nil, icon, quality)
                        if id then
                            items[#items + 1] = BuildPackedSlotString(id, count or 1, CompactItemLinkStr(link))
                        else
                            items[#items + 1] = {
                                itemID = itemID,
                                link = link,
                                icon = icon,
                                count = (count and count > 1) and count or 1,
                                quality = quality or 1,
                            }
                        end
                    end
                else
                    freeSlots = freeSlots + 1
                end
            end
        end
    end

    return items, freeSlots, totalSlots
end

local function SnapshotBagsIncremental(prevAlt, dirtyBags, isFull, ownerKey)
    Alts._bagContainerCache = Alts._bagContainerCache or {}
    local cacheValid = (not isFull) and Alts._bagCacheValid and (Alts._bagCacheOwner == ownerKey)
    if cacheValid and type(prevAlt) == "table" and type(prevAlt.bags) == "table" and type(dirtyBags) == "table" and next(dirtyBags) == nil then
        return prevAlt.bags, prevAlt.bagFree or 0, prevAlt.bagTotal or 0, false, prevAlt._bagsSig
    end

    local rawBags = {}
    local bagFree = 0
    local bagTotal = 0
    for _, bagId in ipairs(BAG_IDS) do
        local bagCache = Alts._bagContainerCache[bagId]
        if (not cacheValid) or (not bagCache) or (dirtyBags and dirtyBags[bagId]) then
            local bItems, bFree, bTot = SnapshotContainerRange({ bagId })
            bagCache = {
                items = bItems,
                free = bFree,
                total = bTot,
            }
            Alts._bagContainerCache[bagId] = bagCache
        end
        bagFree = bagFree + (bagCache.free or 0)
        bagTotal = bagTotal + (bagCache.total or 0)
        if type(bagCache.items) == "table" then
            for i = 1, #bagCache.items do
                if #rawBags >= MAX_CONTAINER_ITEMS then break end
                rawBags[#rawBags + 1] = bagCache.items[i]
            end
        end
    end
    local bags, bagsSig = PackContainerList(rawBags)
    Alts._bagCacheValid = true
    Alts._bagCacheOwner = ownerKey
    local prevSig = (type(prevAlt) == "table") and (prevAlt._bagsSig or (type(prevAlt.bags) == "table" and select(2, PackContainerList(prevAlt.bags)))) or nil
    local changed = (bagsSig ~= prevSig) or (bagFree ~= (prevAlt and prevAlt.bagFree)) or (bagTotal ~= (prevAlt and prevAlt.bagTotal))
    if not changed and type(prevAlt) == "table" and type(prevAlt.bags) == "table" and type(prevAlt.bags[1]) ~= "table" then
        return prevAlt.bags, bagFree, bagTotal, false, bagsSig
    end
    return bags, bagFree, bagTotal, true, bagsSig
end

function Alts:GetHearthstoneStatus(altData)
    local isCurrent = (not altData) or (altData.key == CurrentAltKey())
    if isCurrent then
        local getItemCd = (C_Container and C_Container.GetItemCooldown) or _G.GetItemCooldown
        local getItemCnt = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
        if getItemCd then
            local hasHs = (not getItemCnt) or (Safe.Number(Safe.Call(getItemCnt, 6948)) or 0) > 0
            if hasHs then
                local okCd, st, dur = pcall(getItemCd, 6948)
                st = okCd and Safe.Number(st) or nil
                dur = okCd and Safe.Number(dur) or nil
                if st and dur and st > 0 and dur > 1.5 then
                    local nowClock = (GetTime and GetTime()) or 0
                    local rem = (st + dur) - nowClock
                    if rem > 1 then
                        return time() + math.ceil(rem), math.ceil(rem)
                    end
                end
                return 0, 0
            end
        end
        return nil, nil
    end

    if type(altData.hearthReadyAt) == "number" then
        local rem = math.max(0, altData.hearthReadyAt - time())
        return altData.hearthReadyAt, rem
    end
    return nil, nil
end

function Alts:GetArmoryURL(altEntry)
    if not altEntry then return nil end
    local full = altEntry.fullName or altEntry.name or ""
    full = full:gsub("^%s+", ""):gsub("%s+$", "")
    if full == "" then return nil end
    local slug = full:gsub("%s+", "-")
    slug = slug:gsub("[^%w%-]", function(ch)
        return string.format("%%%02X", string.byte(ch))
    end)
    -- Region and ruleset come from the character's realm pool / world type (e.g. "camwowus1realmpvp").
    local pool = tostring(altEntry.realmPool or altEntry.realmName or Compat.RealmPool(Compat.Realm()) or ""):lower()
    local region = pool:match("^camwow(%a%a)%d*") or "us"
    local wt = type(altEntry.worldType) == "string" and altEntry.worldType:lower() or ""
    local ruleset = ((wt:find("pve", 1, true) or wt:find("normal", 1, true)) and "pve")
        or (wt:find("pvp", 1, true) and "pvp")
        or ((pool:find("pve", 1, true) or pool:find("normal", 1, true)) and "pve")
        or (pool:find("pvp", 1, true) and "pvp")
        or pool:match("realm(%a+)$")
        or "pvp"
    if region ~= "us" and region ~= "eu" then region = "us" end
    return "https://armorywowforever.com/c/forever/" .. region .. "/" .. ruleset .. "/" .. slug
end

function Alts:Snapshot(includeBank, force)
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then return end
    if not (ns.db and ns.db.alts) then return end
    local monoNow = GetTime and GetTime() or 0
    if not includeBank and not force and self._lastSnapshotAt and (monoNow - self._lastSnapshotAt) < 0.5 then
        if C_Timer and C_Timer.After then
            self:QueueSnapshot(false, 0.55)
        end
        return
    end
    local name = Safe.String(Safe.Call(UnitName, "player"))
    if not name then return end

    local key = CurrentAltKey()
    if not key then return end
    local prev = ns.db.alts[key]
    local prevFull = (type(prev) == "table") and prev.fullName or nil
    local resolved = Compat.ResolvePlayerFullName(prevFull) or Compat.ParseForeverFullName(name)

    local className, classFile = Safe.Call(UnitClass, "player")
    local raceName, raceFile = Safe.Call(UnitRace, "player")
    local sex = Safe.Number(Safe.Call(UnitSex, "player"))
    local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))
    local bindLocation = Safe.String(Safe.Call(GetBindLocation))
    if (not bindLocation or bindLocation == "") and type(prev) == "table" then
        bindLocation = prev.bindLocation
    end
    local isOwnerMatch = (self._snapshotOwnerKey == key)
    self._snapshotOwnerKey = key

    local fullProfs = force or (not isOwnerMatch) or (self._dirtyProfs ~= false) or type(prev) ~= "table" or type(prev.professions) ~= "table" or #prev.professions == 0
    local professions = fullProfs and SnapshotProfessions(type(prev) == "table" and prev.professions or nil) or prev.professions
    self._dirtyProfs = false
    local level = Safe.Number(Safe.Call(UnitLevel, "player")) or (type(prev) == "table" and prev.level) or 1
    local xp = Safe.Number(Safe.Call(UnitXP, "player")) or 0
    local liveXpMax = Safe.Number(Safe.Call(UnitXPMax, "player")) or 0
    local xpMax = liveXpMax
    if xpMax <= 1 and type(prev) == "table" and (prev.xpMax or 0) > 1 then
        xp = prev.xp or xp
        xpMax = prev.xpMax
    elseif xpMax <= 0 then
        xpMax = 1
    end
    local restedLive = Safe.Number(Safe.Call(GetXPExhaustion))
    local rested
    if restedLive ~= nil then
        rested = math.max(0, restedLive)
    elseif liveXpMax <= 1 and type(prev) == "table" and prev.rested ~= nil then
        rested = tonumber(prev.rested) or 0
    else
        rested = 0
    end
    local money = Safe.Number(Safe.Call(GetMoney)) or 0
    local inGuildNow = Safe.Value(IsInGuild and IsInGuild()) == true
    local guild = inGuildNow and Safe.String(Safe.Call(GetGuildInfo, "player")) or nil
    if inGuildNow and (not guild or guild == "") and ns.Store and ns.Store.guildInfo and ns.Store.guildInfo.inGuild ~= false and ns.Store.guildInfo.name then
        guild = ns.Store.guildInfo.name
    end
    if inGuildNow and (not guild or guild == "") and type(prev) == "table" and prev.guild and prev.guild ~= "" then
        guild = prev.guild
    end
    guild = guild or ""
    local faction = Compat.PlayerFaction()

    local itemLevel
    if Compat and Compat.GetEquippedAverageItemLevel then
        local eqRounded = Compat.GetEquippedAverageItemLevel()
        if eqRounded and eqRounded > 0 then
            itemLevel = eqRounded
        end
    end
    if not itemLevel then
        local avgTotal, avgEquipped
        if GetAverageItemLevel then
            local ok, tot, eq = pcall(GetAverageItemLevel)
            if ok then
                avgTotal = Safe.Number(tot)
                avgEquipped = Safe.Number(eq)
            end
        end
        itemLevel = (avgEquipped and avgEquipped > 0 and math.floor(avgEquipped + 0.5))
            or (avgTotal and avgTotal > 0 and math.floor(avgTotal + 0.5))
            or (prev and prev.itemLevel)
            or nil
    end

    local dirtyEquip = self._dirtyEquipSlots
    if dirtyEquip and next(dirtyEquip) ~= nil then
        self._dirtyEquipSlots = {}
    else
        dirtyEquip = self._emptyScratchMap or {}
        self._emptyScratchMap = dirtyEquip
    end
    local fullEquip = force or (not isOwnerMatch) or (self._dirtyEquipAll == true)
    self._dirtyEquipAll = false
    local equipment, equipChanged = SnapshotEquipmentDelta(type(prev) == "table" and prev.equipment or nil, dirtyEquip, fullEquip, key)

    local dirtyBags = self._dirtyBags
    if dirtyBags and next(dirtyBags) ~= nil then
        self._dirtyBags = {}
    else
        dirtyBags = self._emptyScratchMap or {}
        self._emptyScratchMap = dirtyBags
    end
    local fullBags = force or (not isOwnerMatch) or (self._dirtyBagsAll == true)
    self._dirtyBagsAll = false
    local bags, bagFree, bagTotal, bagsChanged = SnapshotBagsIncremental(prev, dirtyBags, fullBags, key)
    local bank = type(prev) == "table" and prev.bank or nil
    local bankFree = type(prev) == "table" and prev.bankFree or 0
    local bankTotal = type(prev) == "table" and prev.bankTotal or 0
    local bankUpdatedAt = type(prev) == "table" and prev.bankUpdatedAt or nil
    local bankChanged = false
    if includeBank then
        local bankBags = {}
        for i = 1, #BANK_BAG_IDS do
            bankBags[i] = BANK_BAG_IDS[i]
        end
        local getNum = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
        if getNum then
            local reagentBag = REAGENTBANK_CONTAINER
            if reagentBag then
                local okR, rSlots = pcall(getNum, reagentBag)
                if okR and (Safe.Number(rSlots) or 0) > 0 then
                    bankBags[#bankBags + 1] = reagentBag
                end
            end
        end
        local bItems, bFree, bTot = SnapshotContainerRange(bankBags)
        if bTot > 0 then
            local bankPacked, bankSig = PackContainerList(bItems)
            self._lastBankSigByChar = self._lastBankSigByChar or {}
            local prevBankSig = self._lastBankSigByChar[key]
            if not prevBankSig and type(prev) == "table" and type(prev.bank) == "table" then
                prevBankSig = select(2, PackContainerList(prev.bank))
            end
            self._lastBankSigByChar[key] = bankSig
            bankChanged = (bankSig ~= prevBankSig) or (bFree ~= bankFree) or (bTot ~= bankTotal)
            bank = bankPacked
            bankFree = bFree
            bankTotal = bTot
            bankUpdatedAt = time()
        end
    end

    local currentZone = Compat.CurrentZoneName()
    if (not currentZone or currentZone == "") and type(prev) == "table" and prev.zone and prev.zone ~= "" then
        currentZone = prev.zone
    end
    local fullLocks = force or (not isOwnerMatch) or (self._dirtyLocks ~= false) or type(prev) ~= "table" or type(prev.lockouts) ~= "table"
    local lockouts = fullLocks and SnapshotLockouts(prev and prev.lockouts) or prev.lockouts
    self._dirtyLocks = false
    local fullReps = force or (not isOwnerMatch) or (self._dirtyReps ~= false) or type(prev) ~= "table" or type(prev.reputations) ~= "table"
    local reputations = fullReps and SnapshotReputations(prev and prev.reputations) or prev.reputations
    self._dirtyReps = false
    local marks = (bagsChanged or bankChanged or type(prev) ~= "table" or type(prev.marks) ~= "table")
        and SnapshotMarksFromStorage(bags, bank)
        or prev.marks
    local hasNewMail = (HasNewMail and Safe.Value(Safe.Call(HasNewMail)) == true) or false
    local mailSenders = nil
    local mailSince = nil
    if hasNewMail then
        if GetLatestThreeSenders then
            local okM, s1, s2, s3 = pcall(GetLatestThreeSenders)
            if okM then
                local list = {}
                local c1 = Safe.String(s1); if c1 and c1 ~= "" then list[#list + 1] = c1 end
                local c2 = Safe.String(s2); if c2 and c2 ~= "" then list[#list + 1] = c2 end
                local c3 = Safe.String(s3); if c3 and c3 ~= "" then list[#list + 1] = c3 end
                if #list > 0 then
                    mailSenders = list
                end
            end
        end
        if not mailSenders and type(prev) == "table" and type(prev.mailSenders) == "table" then
            mailSenders = prev.mailSenders
        end
        mailSince = (type(prev) == "table" and prev.hasMail and prev.mailSince) or time()
    end
    local hearthReadyAt = self:GetHearthstoneStatus(nil)
    local nextItemSeq = (type(prev) == "table" and tonumber(prev._itemSeq)) or 0
    local itemsChanged = (equipChanged or bagsChanged or bankChanged or type(prev) ~= "table") and true or false
    if itemsChanged then
        nextItemSeq = nextItemSeq + 1
    end
    local wasResting = (IsResting and Safe.Value(Safe.Call(IsResting)) == true) or false
    local needDurability = force or (not isOwnerMatch) or equipChanged or (self._dirtyDurability ~= false) or type(prev) ~= "table" or prev.durabilityPct == nil
    local durPct = (type(prev) == "table") and prev.durabilityPct or nil
    if needDurability then
        self._dirtyDurability = false
        if GetInventoryItemDurability then
            local dCur, dMax = 0, 0
            for slotId = 1, EQUIP_SLOT_COUNT do
                local okD, cVal, mVal = pcall(GetInventoryItemDurability, slotId)
                cVal = okD and Safe.Number(cVal) or nil
                mVal = okD and Safe.Number(mVal) or nil
                if cVal and mVal and mVal > 0 then
                    dCur = dCur + cVal
                    dMax = dMax + mVal
                end
            end
            durPct = (dMax > 0) and math.floor((dCur / dMax) * 100 + 0.5) or nil
        end
    end
    local prevValidRealm = type(prev) == "table" and prev.realmName and (not Compat.LooksLikeServerRealm or Compat.LooksLikeServerRealm(prev.realmName))
    local liveRealm = Compat.Realm()
    local liveValid = type(liveRealm) == "string" and liveRealm ~= "" and (not Compat.LooksLikeServerRealm or Compat.LooksLikeServerRealm(liveRealm))
    local realmNorm = (liveValid and liveRealm) or (prevValidRealm and prev.realmName) or liveRealm
    local liveRaw = GetRealmName and Safe.String(Safe.Call(GetRealmName)) or nil
    local realmRaw = (liveRaw and (not Compat.LooksLikeServerRealm or Compat.LooksLikeServerRealm(liveRaw))) and liveRaw
        or (type(prev) == "table" and prev.realmRaw)
        or liveRaw
    local worldType = (Compat.DetectWorldType and Compat.DetectWorldType(realmNorm, realmRaw))
        or (type(prev) == "table" and prev.worldType)
        or nil
    local realmPool = Compat.RealmPool(realmNorm)
    local resolvedFirst = (resolved and resolved.firstName) or (type(prev) == "table" and prev.firstName) or name
    local resolvedSurname = (resolved and resolved.surname)
    local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
    if (not resolvedSurname or resolvedSurname == "") and type(prev) == "table" and type(prev.surname) == "string" and prev.surname ~= ""
        and type(prev.firstName or prev.name) == "string" and lowerFn(prev.firstName or prev.name) == lowerFn(tostring(resolvedFirst or name))
    then
        resolvedSurname = prev.surname
    end
    local resolvedFull = (resolvedSurname and resolvedSurname ~= "") and (tostring(resolvedFirst or name) .. " " .. resolvedSurname)
        or (resolved and resolved.fullName)
        or name
    local recipes = type(prev) == "table" and prev.recipes or nil
    local profsChanged = false
    if fullProfs and type(prev) == "table" then
        if type(recipes) == "table" and self.PruneUnlearnedRecipes then
            if self:PruneUnlearnedRecipes(recipes, prev.professions, professions) then
                profsChanged = true
            end
        end
        if type(prev.professions) == "table" and type(professions) == "table" then
            if #prev.professions ~= #professions then
                profsChanged = true
            else
                for idx, ap in ipairs(professions) do
                    local oldAp = prev.professions[idx]
                    if not oldAp or oldAp.name ~= ap.name or oldAp.rank ~= ap.rank or oldAp.maxRank ~= ap.maxRank then
                        profsChanged = true
                        break
                    end
                end
            end
        end
    end

    ns.db.alts[key] = {
        key = key,
        legacyKey = type(prev) == "table" and prev.legacyKey or nil,
        name = name,
        firstName = resolvedFirst,
        surname = resolvedSurname,
        fullName = resolvedFull,
        realmName = realmNorm,
        realmRaw = realmRaw,
        worldType = worldType,
        realmPool = realmPool,
        faction = faction,
        className = Safe.String(className) or (type(prev) == "table" and prev.className or nil),
        classFile = Safe.String(classFile),
        raceName = Safe.String(raceName),
        raceFile = Safe.String(raceFile),
        sex = sex,
        guid = myGuid or (type(prev) == "table" and prev.guid or nil),
        level = level,
        itemLevel = itemLevel,
        durabilityPct = durPct,
        xp = xp,
        xpMax = xpMax,
        rested = rested,
        wasResting = wasResting,
        money = money,
        zone = currentZone or "",
        bindLocation = bindLocation or "",
        hearthReadyAt = hearthReadyAt,
        professions = professions,
        recipes = recipes,
        craftCooldowns = type(prev) == "table" and prev.craftCooldowns or nil,
        lockouts = lockouts,
        reputations = reputations,
        marks = marks,
        guild = guild,
        equipment = equipment,
        bags = bags,
        bagFree = bagFree,
        bagTotal = bagTotal,
        bank = bank,
        bankFree = bankFree,
        bankTotal = bankTotal,
        bankUpdatedAt = bankUpdatedAt,
        hasMail = hasNewMail,
        mailSenders = mailSenders,
        mailSince = mailSince,
        firstSeen = (type(prev) == "table" and prev.firstSeen) or time(),
        _itemSeq = nextItemSeq,
        lastActive = time(),
    }

    if self._dupAltsCleanedForKey ~= key and ns.Store and ns.Store.CleanupDuplicateSameWorldAlts then
        self._dupAltsCleanedForKey = key
        ns.Store:CleanupDuplicateSameWorldAlts(key, myGuid, resolved and resolved.fullName or name, realmPool, worldType)
    end

    if resolved and resolved.surname and resolved.fullName and Compat.CacheForeverFullName then
        Compat.CacheForeverFullName(myGuid, resolved.fullName, resolved.firstName)
    end

    self._lastSnapshotAt = GetTime and GetTime() or 0
    if itemsChanged then
        self.itemIndex = nil
    end
    if profsChanged then
        self._recipeSeq = (self._recipeSeq or 0) + 1
        self._recipeIndexCache = nil
    end
    ns:Emit("ALTS_UPDATED")
end

--- Lightweight O(1) update for currency, XP, level, and zone without scanning containers or skills.
function Alts:UpdateScalars()
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then return end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if ns.db and ns.db.settings and ns.db.settings.embedCharacterWindow == false then return end
    if not (ns.db and ns.db.alts) then return end
    local key = CurrentAltKey()
    local rec = key and ns.db.alts[key]
    if type(rec) ~= "table" then
        self:QueueSnapshot(false, 0.5)
        return
    end
    if rec.deleted then
        rec.deleted = nil
        rec.deletedAt = nil
        rec.deletedSource = nil
        self._deletedAutoRecovered = true
    end

    local level = Safe.Number(Safe.Call(UnitLevel, "player"))
    if level and level > 0 then rec.level = level end
    local xp = Safe.Number(Safe.Call(UnitXP, "player"))
    local xpMax = Safe.Number(Safe.Call(UnitXPMax, "player"))
    if xp then rec.xp = xp end
    if xpMax and xpMax > 0 then rec.xpMax = xpMax end
    local rested = Safe.Number(Safe.Call(GetXPExhaustion))
    if rested ~= nil then
        rec.rested = math.max(0, rested)
    elseif xpMax and xpMax > 1 then
        rec.rested = 0
    end
    if IsResting then
        rec.wasResting = (Safe.Value(Safe.Call(IsResting)) == true) or false
    end
    local money = Safe.Number(Safe.Call(GetMoney))
    if money and money >= 0 then rec.money = money end
    local currentZone = Compat.CurrentZoneName()
    if currentZone and currentZone ~= "" then
        rec.zone = currentZone
    end
    if HasNewMail then
        local hasNew = Safe.Value(Safe.Call(HasNewMail)) == true
        rec.hasMail = hasNew
        if hasNew then
            rec.mailSince = rec.mailSince or time()
            if (not rec.mailSenders or #rec.mailSenders == 0) and GetLatestThreeSenders then
                local okM, s1, s2, s3 = pcall(GetLatestThreeSenders)
                if okM then
                    local list = {}
                    local c1 = Safe.String(s1); if c1 and c1 ~= "" then list[#list + 1] = c1 end
                    local c2 = Safe.String(s2); if c2 and c2 ~= "" then list[#list + 1] = c2 end
                    local c3 = Safe.String(s3); if c3 and c3 ~= "" then list[#list + 1] = c3 end
                    if #list > 0 then
                        rec.mailSenders = list
                    end
                end
            end
        else
            rec.mailSince = nil
            rec.mailSenders = nil
        end
    end
    rec.lastActive = time()

    if ns.UI and ns.UI.IsAltsVisible and ns.UI:IsAltsVisible() then
        ns:Emit("ALTS_UPDATED")
    end
end

--- Debounced full alt snapshot so rapid bag/equipment/skill events coalesce cleanly.
function Alts:QueueSnapshot(includeBank, delay)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    if ns.db and ns.db.settings and ns.db.settings.embedCharacterWindow == false then
        return
    end
    if includeBank then
        self._pendingIncludeBank = true
    end
    if self._snapshotQueued then return end
    self._snapshotQueued = true
    local waitSec = tonumber(delay) or 1.5
    if C_Timer and C_Timer.After then
        C_Timer.After(waitSec, function()
            Alts._snapshotQueued = false
            local doBank = Alts._pendingIncludeBank == true
            Alts._pendingIncludeBank = false
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            Alts:Snapshot(doBank)
        end)
    else
        self._snapshotQueued = false
        local doBank = self._pendingIncludeBank == true
        self._pendingIncludeBank = false
        self:Snapshot(doBank)
    end
end

local function BuildDisplayHyperlink(itemID, itemStr, name, quality)
    local rawStr = (type(itemStr) == "string" and itemStr ~= "") and itemStr or (itemID and ("item:" .. tostring(itemID)))
    if not rawStr then return nil end
    local q = tonumber(quality) or 1
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    local hex = (qc and qc.hex) or "|cffffffff"
    local disp = (type(name) == "string" and name ~= "") and name or ("Item #" .. tostring(itemID or "?"))
    return hex .. "|H" .. rawStr .. "|h[" .. disp .. "]|h|r"
end

function Alts:ParseItemRaw(entry)
    if type(entry) == "string" then
        local p1, p2, p3 = strsplit("\t", entry)
        local id = tonumber(p1)
        if not id or id <= 0 then return nil end
        local cnt = math.max(1, tonumber(p2) or 1)
        local itemStr = (p3 and p3 ~= "") and p3 or nil
        local name, icon, quality, classID, subClassID, equipLoc = CatalogLookup(id)
        if not name or not icon or classID == nil then
            local _, cName, cIcon, cQual, cCls, cSub, cEq = CatalogUpsert(id, itemStr, name, icon, quality)
            name = name or cName
            icon = icon or cIcon
            quality = quality or cQual
            classID = classID or cCls
            subClassID = subClassID or cSub
            equipLoc = equipLoc or cEq
        end
        return id, cnt, itemStr, name, icon, quality or 1, classID, subClassID, equipLoc
    elseif type(entry) == "table" then
        local id = tonumber(entry.itemID)
        if not id or id <= 0 then
            id = type(entry.link) == "string" and tonumber(entry.link:match("item:(%d+)")) or nil
        end
        local cnt = math.max(1, tonumber(entry.count) or 1)
        local name = (type(entry.name) == "string" and entry.name ~= "") and entry.name or ExtractLinkDisplayName(entry.link)
        local icon = entry.icon
        local quality = entry.quality
        local classID, subClassID, equipLoc
        if id and id > 0 then
            local cName, cIcon, cQual, cCls, cSub, cEq = CatalogLookup(id)
            if not cName or cCls == nil then
                local _, uName, uIcon, uQual, uCls, uSub, uEq = CatalogUpsert(id, entry.link, name, icon, quality)
                cName, cIcon, cQual, cCls, cSub, cEq = uName, uIcon, uQual, uCls, uSub, uEq
            end
            name = (name ~= "" and name) or cName
            icon = icon or cIcon
            quality = quality or cQual
            classID, subClassID, equipLoc = cCls, cSub, cEq
        end
        return id, cnt, entry.link, name, icon, quality or 1, classID, subClassID, equipLoc
    end
    return nil
end

function Alts:UnpackItem(entry, locLabel, slotId)
    local id, cnt, rawLink, name, icon, quality, classID, subClassID, equipLoc = self:ParseItemRaw(entry)
    if not id and type(entry) ~= "table" then return nil end
    local fullLink = (type(rawLink) == "string" and rawLink:find("|Hitem:", 1, true))
        and rawLink
        or BuildDisplayHyperlink(id, rawLink, name, quality)
    return {
        itemID = id,
        link = fullLink,
        name = name,
        icon = icon,
        quality = quality or 1,
        count = cnt or 1,
        classID = classID,
        subClassID = subClassID,
        equipLoc = equipLoc,
        _isEquip = slotId ~= nil or nil,
        _slotId = slotId,
        _locLabel = locLabel,
    }
end

local function MatchItemFilters(itemCat, minQuality, quality, classID, subClassID, equipLoc)
    if minQuality and minQuality > 0 and (quality or 1) < minQuality then
        return false
    end
    if not itemCat or itemCat == "all" then
        return true
    end
    local c = tonumber(classID)
    local eq = (type(equipLoc) == "string" and equipLoc ~= "")
    if itemCat == "equip" then
        return eq or c == 2 or c == 4
    elseif itemCat == "consumable" then
        return c == 0
    elseif itemCat == "trade" then
        return c == 7 or c == 9
    elseif itemCat == "other" then
        return not (eq or c == 2 or c == 4 or c == 0 or c == 7 or c == 9)
    end
    return true
end

function Alts:GetEstimatedRested(altData)
    if type(altData) ~= "table" then
        return 0, false, 0, false, 0
    end
    local lvl = tonumber(altData.level) or 0
    if lvl >= 60 then
        return 0, false, 0, false, 0
    end
    local curKey = CurrentAltKey()
    local xpMax = math.max(1, tonumber(altData.xpMax) or 1)
    if altData.key == curKey then
        local liveRested = Safe.Number(Safe.Call(GetXPExhaustion))
        local liveMax = Safe.Number(Safe.Call(UnitXPMax, "player")) or 0
        local val
        if liveRested ~= nil then
            val = math.max(0, liveRested)
        elseif liveMax > 1 then
            val = 0
        else
            val = math.max(0, tonumber(altData.rested) or 0)
        end
        local denom = (liveMax > 1) and liveMax or xpMax
        local pct = math.min(150, math.floor((val / denom) * 100 + 0.5))
        local restingLive = IsResting and Safe.Bool(Safe.Call(IsResting))
        local restingNow = (restingLive ~= nil) and restingLive or (altData.wasResting == true)
        return pct, false, 0, restingNow, pct
    end
    local baseRested = math.max(0, tonumber(altData.rested) or 0)
    local recordedPct = math.min(150, math.floor((baseRested / xpMax) * 100 + 0.5))
    local lastTs = tonumber(altData.lastActive) or time()
    local elapsed = math.max(0, time() - lastTs)
    local wasResting = (altData.wasResting == true)
    -- WoW Classic/Forever Rested XP accumulation: 5% level per 8h in Inn/City, 4x slower outdoors.
    local ratePerSec = wasResting and ((xpMax * 0.05) / 28800) or ((xpMax * 0.05) / 115200)
    local maxRested = xpMax * 1.5
    local estRested = math.min(maxRested, baseRested + (elapsed * ratePerSec))
    local estPct = math.min(150, math.floor((estRested / xpMax) * 100 + 0.5))
    local remRested = math.max(0, maxRested - estRested)
    local etaSec = (remRested > 1 and ratePerSec > 0) and math.ceil(remRested / ratePerSec) or 0
    return estPct, (elapsed >= 1800 and estPct > recordedPct), etaSec, wasResting, recordedPct
end

function Alts:GetCraftCooldowns(altData)
    if type(altData) ~= "table" or type(altData.craftCooldowns) ~= "table" then
        return {}
    end
    local now = time()
    local out = {}
    for _, cd in ipairs(altData.craftCooldowns) do
        if type(cd) == "table" and cd.name and cd.name ~= "" then
            local readyAt = tonumber(cd.readyAt) or 0
            local rem = math.max(0, readyAt - now)
            if (now - readyAt) <= (7 * 86400) then
                out[#out + 1] = {
                    name = cd.name,
                    prof = cd.prof or "",
                    readyAt = readyAt,
                    remaining = rem,
                    isReady = rem == 0,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        local ar, br = (a.isReady == true), (b.isReady == true)
        if ar ~= br then return ar end
        local ra, rb = (a.remaining or 0), (b.remaining or 0)
        if ra ~= rb then return ra < rb end
        return tostring(a.name or a.spellID or "") < tostring(b.name or b.spellID or "")
    end)
    return out
end

function Alts:HasReadyCraftCooldown(altData)
    if type(altData) ~= "table" or type(altData.craftCooldowns) ~= "table" then
        return false
    end
    local now = time()
    for _, cd in ipairs(altData.craftCooldowns) do
        if type(cd) == "table" and (tonumber(cd.readyAt) or 0) > 0 then
            local readyAt = tonumber(cd.readyAt)
            if readyAt <= now and (now - readyAt) <= (7 * 86400) then
                return true
            end
        end
    end
    return false
end

local RECIPE_FOLD_MAP = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
    ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o", ["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
    ["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

local function FoldRecipeText(str)
    if type(str) ~= "string" or str == "" then return "" end
    local s = str:gsub("[%z\1-\127\194-\244][\128-\191]*", function(ch)
        return RECIPE_FOLD_MAP[ch] or ch
    end)
    s = s:lower():gsub("[%p]+", " "):gsub("%s+", " ")
    return Compat.Trim and Compat.Trim(s) or s:match("^%s*(.-)%s*$")
end

local function NormalizeRecipeLookupName(folded)
    if not folded or folded == "" then return "" end
    local s = folded:gsub("^encantamento d[aeo] ", "encantar "):gsub("^encantamento ", "encantar "):gsub("^encantamiento d[aeo] ", "encantar "):gsub("^encantamiento ", "encantar ")
    s = s:gsub("^formula ", ""):gsub("^recipe ", ""):gsub("^receita ", ""):gsub("^receta ", ""):gsub("^plans ", ""):gsub("^projeto ", ""):gsub("^pattern ", ""):gsub("^molde ", ""):gsub("^schematic ", ""):gsub("^esquema ", ""):gsub("^design ", ""):gsub("^desenho ", "")
    return Compat.Trim and Compat.Trim(s) or s:match("^%s*(.-)%s*$")
end

local function NormalizeTradeProfCode(rawName)
    if type(rawName) ~= "string" or rawName == "" then return "OTHER" end
    local f = FoldRecipeText(rawName)
    if f:find("alch", 1, true) or f:find("alquim", 1, true) then return "ALCHEMY"
    elseif f:find("blacksmith", 1, true) or f:find("ferraria", 1, true) or f:find("herrer", 1, true) then return "BLACKSMITHING"
    elseif f:find("enchant", 1, true) or f:find("encant", 1, true) then return "ENCHANTING"
    elseif f:find("engineer", 1, true) or f:find("engenh", 1, true) or f:find("ingenier", 1, true) then return "ENGINEERING"
    elseif f:find("leatherwork", 1, true) or f:find("courar", 1, true) or f:find("peleter", 1, true) then return "LEATHERWORKING"
    elseif f:find("tailor", 1, true) or f:find("alfaiat", 1, true) or f:find("sastr", 1, true) then return "TAILORING"
    elseif f:find("cook", 1, true) or f:find("culin", 1, true) or f:find("cocin", 1, true) then return "COOKING"
    elseif f:find("first aid", 1, true) or f:find("primeiros socorros", 1, true) or f:find("primeros auxilios", 1, true) then return "FIRST_AID"
    elseif f:find("jewelcraft", 1, true) or f:find("joalher", 1, true) or f:find("joyer", 1, true) then return "JEWELCRAFTING"
    elseif f:find("inscrip", 1, true) or f:find("escriv", 1, true) then return "INSCRIPTION"
    elseif f:find("min", 1, true) or f:find("smelt", 1, true) or f:find("fundic", 1, true) then return "MINING"
    elseif f:find("fish", 1, true) or f:find("pesc", 1, true) then return "FISHING"
    elseif f:find("herb", 1, true) or f:find("herbor", 1, true) then return "HERBALISM"
    end
    return f:upper():gsub("%s+", "_")
end

local RECIPE_SUBCLASS_TO_PROF = {
    [1] = "LEATHERWORKING",
    [2] = "TAILORING",
    [3] = "ENGINEERING",
    [4] = "BLACKSMITHING",
    [5] = "COOKING",
    [6] = "ALCHEMY",
    [7] = "FIRST_AID",
    [8] = "ENCHANTING",
    [9] = "FISHING",
    [10] = "JEWELCRAFTING",
    [11] = "INSCRIPTION",
}

local function BuildRecipeKey(profCode, recipeName, outItemID, spId)
    if spId and spId > 0 then
        return "s:" .. tostring(spId)
    end
    local fold = NormalizeRecipeLookupName(FoldRecipeText(recipeName or ""))
    if fold == "" then
        fold = FoldRecipeText(recipeName or "")
    end
    fold = fold:gsub(",", "")
    local cleanProf = (type(profCode) == "string" and profCode ~= "") and profCode:gsub(",", "") or ""
    local pPrefix = (cleanProf ~= "") and (cleanProf .. ":") or ""
    if outItemID and outItemID > 0 then
        if fold ~= "" then
            return "i:" .. tostring(outItemID) .. ":" .. pPrefix .. fold:sub(1, 32)
        end
        return "i:" .. tostring(outItemID) .. ((cleanProf ~= "") and (":" .. cleanProf) or "")
    end
    return "n:" .. pPrefix .. fold:sub(1, 38)
end

local recipeCatalogCache = {}
local recipeCatalogCacheCount = 0

local function ParseRecipeCatalogRaw(rKey, raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    local cached = recipeCatalogCache[rKey]
    if cached and cached._raw == raw then
        return cached
    end
    local p1, p2, p3, p4, p5, p6, p7, p8 = strsplit("\t", raw)
    local obj = {
        _raw = raw,
        key = rKey,
        name = (p1 and p1 ~= "") and p1 or rKey,
        profCode = (p2 and p2 ~= "") and p2 or "OTHER",
        profDisp = (p3 and p3 ~= "") and p3 or "",
        itemID = tonumber(p4),
        spellID = tonumber(p5),
        quality = tonumber(p6) or 1,
        icon = tonumber(p7) or ((p7 and p7 ~= "") and p7 or nil),
        reagentsStr = (p8 and p8 ~= "") and p8 or nil,
    }
    if recipeCatalogCacheCount >= 500 then
        recipeCatalogCache = {}
        recipeCatalogCacheCount = 0
    end
    recipeCatalogCache[rKey] = obj
    recipeCatalogCacheCount = recipeCatalogCacheCount + 1
    return obj
end

function Alts:TrimRuntimeCaches(hardTrim)
    if catalogCacheCount > (hardTrim and 1 or 60) then
        catalogParsedCache = {}
        catalogCacheCount = 0
    end
    if recipeCatalogCacheCount > (hardTrim and 1 or 60) then
        recipeCatalogCache = {}
        recipeCatalogCacheCount = 0
    end
    local mainOpen = (ns.UI and ns.UI.IsMainVisible and ns.UI:IsMainVisible()) == true
    if (not mainOpen) or hardTrim then
        self.itemIndex = nil
        self._recipeIndexCache = nil
        self._recipeIndexSig = nil
        if self._bagContainerCache and next(self._bagContainerCache) ~= nil then
            self._bagContainerCache = {}
        end
    end
    if hardTrim and self.CompactSavedAlts then
        self:CompactSavedAlts()
    end
end

local function RecipeCatalogUpsert(rKey, name, profCode, profDisp, itemID, spellID, quality, icon, reagentsStr)
    if not (ns.db and rKey and rKey ~= "") then return nil end
    ns.db.recipeCatalog = ns.db.recipeCatalog or {}
    local existing = ns.db.recipeCatalog[rKey]
    local prev = existing and ParseRecipeCatalogRaw(rKey, existing) or nil
    local fName = ((type(name) == "string" and name ~= "") and name or (prev and prev.name) or ""):gsub("[\t\r\n]+", " ")
    if fName == "" then return nil end
    local fCode = (type(profCode) == "string" and profCode ~= "") and profCode or (prev and prev.profCode) or "OTHER"
    local fProf = ((type(profDisp) == "string" and profDisp ~= "") and profDisp or (prev and prev.profDisp) or ""):gsub("[\t\r\n]+", " ")
    local fItem = tonumber(itemID) or (prev and prev.itemID)
    local fSpell = tonumber(spellID) or (prev and prev.spellID)
    local explicitQual = tonumber(quality)
    local fQual = explicitQual
    local fIcon = icon or (prev and prev.icon)
    if not fIcon and fItem and C_Item and C_Item.GetItemIconByID then
        local okIc, idIc = pcall(C_Item.GetItemIconByID, fItem)
        if okIc and Safe.Value(idIc) then fIcon = Safe.Value(idIc) end
    end
    if (not fQual or fQual == 1) and fItem and C_Item and C_Item.GetItemQualityByID then
        local okQ, qVal = pcall(C_Item.GetItemQualityByID, fItem)
        if okQ and Safe.Number(qVal) then fQual = Safe.Number(qVal) end
    end
    if not fQual then
        fQual = (prev and prev.quality) or 1
    elseif prev and prev.quality and prev.quality > 1 and fQual == 1 and not explicitQual then
        fQual = prev.quality
    end
    local fReag = (type(reagentsStr) == "string" and reagentsStr ~= "") and reagentsStr:gsub("[\t\r\n]+", "") or (prev and prev.reagentsStr) or ""

    if existing and prev and prev.name == fName and prev.profCode == fCode
        and (prev.profDisp or "") == fProf
        and (prev.icon or "") == (fIcon or "")
        and (prev.reagentsStr or "") == fReag and prev.itemID == fItem and prev.spellID == fSpell
        and (prev.quality or 1) == (fQual or 1)
    then
        return rKey
    end
    local packed = table.concat({
        fName,
        fCode,
        fProf,
        tostring(fItem or ""),
        tostring(fSpell or ""),
        tostring(fQual or 1),
        tostring(fIcon or ""),
        fReag,
    }, "\t")
    if packed ~= existing then
        ns.db.recipeCatalog[rKey] = packed
        recipeCatalogCache[rKey] = nil
        if existing then
            Alts._recipeSeq = (Alts._recipeSeq or 0) + 1
            Alts._recipeIndexCache = nil
        end
    end
    return rKey
end

local function FormatReagentsSummary(reagentsStr)
    if type(reagentsStr) ~= "string" or reagentsStr == "" then return nil end
    local parts = {}
    for pair in reagentsStr:gmatch("[^,]+") do
        local ridStr, qtyStr = pair:match("^(%d+):(%d+)$")
        local rid = tonumber(ridStr)
        local qty = tonumber(qtyStr) or 1
        if rid and rid > 0 then
            local rName = CatalogLookup(rid)
            if (not rName or rName == "") and C_Item and C_Item.GetItemNameByID then
                local okN, iN = pcall(C_Item.GetItemNameByID, rid)
                rName = okN and Safe.String(iN) or nil
            end
            parts[#parts + 1] = ("%dx %s"):format(qty, (rName and rName ~= "") and rName or ("#" .. tostring(rid)))
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, ", ")
end

local function CompareRecipeAltEntries(a, b)
    local curKey = CurrentAltKey()
    local aCur = (a.altKey == curKey)
    local bCur = (b.altKey == curKey)
    if aCur ~= bCur then return aCur end
    local an, bn = (a.displayName or ""):lower(), (b.displayName or ""):lower()
    if an ~= bn then return an < bn end
    return tostring(a.altKey or "") < tostring(b.altKey or "")
end

function Alts:GetRecipeIndex(worldScope, factionFilter)
    local rawScope = worldScope
    if rawScope == nil then
        rawScope = ns.db and ns.db.settings and ns.db.settings.altsWorldScope
    end
    local wantScope = (Compat.NormalizeWorldScope and Compat.NormalizeWorldScope(rawScope))
        or ((rawScope == "all") and "all" or "pool")
    local wantFac = factionFilter
    if wantFac == nil then
        wantFac = Compat.PlayerFaction and Compat.PlayerFaction() or "ALL"
    end
    local sig = tostring(self._recipeSeq or 0) .. "|" .. tostring(wantScope) .. "|" .. tostring(wantFac)
    if self._recipeIndexCache and self._recipeIndexSig == sig then
        return self._recipeIndexCache
    end

    local byItemID = {}
    local bySpellID = {}
    local byFoldedName = {}
    local byProfCode = {}
    local altProfs = {}
    local totalCount = 0
    local uniqueKeys = {}

    local alts = (ns.Store and ns.Store.GetAltsList) and ns.Store:GetAltsList(wantScope) or {}
    for _, alt in ipairs(alts) do
        local sameFac = (wantFac == "ALL") or (not wantFac) or (not alt.faction) or (alt.faction == wantFac)
        if type(alt) == "table" and sameFac then
            local disp = alt.fullName or alt.name or alt.key or "?"
            local profMap = {}
            if type(alt.professions) == "table" then
                for _, ap in ipairs(alt.professions) do
                    if type(ap) == "table" and ap.name and ap.name ~= "" then
                        local pc = NormalizeTradeProfCode(ap.name)
                        profMap[pc] = {
                            profCode = pc,
                            profName = ap.name,
                            rank = tonumber(ap.rank) or 0,
                            maxRank = tonumber(ap.maxRank) or 0,
                            hasScanned = false,
                        }
                    end
                end
            end
            if type(alt.recipes) == "table" then
                for profCode, rBucket in pairs(alt.recipes) do
                    local keysStr = type(rBucket) == "table" and rBucket.keys or (type(rBucket) == "string" and rBucket or nil)
                    local pn = (type(rBucket) == "table" and rBucket.pn) or profCode
                    if not profMap[profCode] then
                        profMap[profCode] = {
                            profCode = profCode,
                            profName = pn,
                            rank = (type(rBucket) == "table" and tonumber(rBucket.rank)) or 0,
                            maxRank = 0,
                            hasScanned = true,
                        }
                    else
                        profMap[profCode].hasScanned = true
                        if type(rBucket) == "table" and (tonumber(rBucket.rank) or 0) > 0 then
                            profMap[profCode].rank = tonumber(rBucket.rank)
                        end
                    end
                    if type(keysStr) == "string" and keysStr ~= "" then
                        for rKey in keysStr:gmatch("[^,]+") do
                            local raw = ns.db and ns.db.recipeCatalog and ns.db.recipeCatalog[rKey]
                            local obj = raw and ParseRecipeCatalogRaw(rKey, raw)
                            if obj then
                                totalCount = totalCount + 1
                                uniqueKeys[rKey] = true
                                local entry = {
                                    altKey = alt.key,
                                    displayName = disp,
                                    classFile = alt.classFile,
                                    faction = alt.faction,
                                    worldType = alt.worldType,
                                    profCode = obj.profCode or profCode,
                                    profName = (obj.profDisp ~= "" and obj.profDisp) or pn,
                                    rKey = rKey,
                                    recipeName = obj.name,
                                    itemID = obj.itemID,
                                    spellID = obj.spellID,
                                    quality = obj.quality,
                                    icon = obj.icon,
                                    reagentsStr = obj.reagentsStr,
                                }
                                if entry.itemID and entry.itemID > 0 then
                                    byItemID[entry.itemID] = byItemID[entry.itemID] or {}
                                    byItemID[entry.itemID][#byItemID[entry.itemID] + 1] = entry
                                end
                                if entry.spellID and entry.spellID > 0 then
                                    bySpellID[entry.spellID] = bySpellID[entry.spellID] or {}
                                    bySpellID[entry.spellID][#bySpellID[entry.spellID] + 1] = entry
                                end
                                local fName = NormalizeRecipeLookupName(FoldRecipeText(entry.recipeName))
                                if fName ~= "" then
                                    byFoldedName[fName] = byFoldedName[fName] or {}
                                    byFoldedName[fName][#byFoldedName[fName] + 1] = entry
                                end
                                byProfCode[entry.profCode] = byProfCode[entry.profCode] or {}
                                byProfCode[entry.profCode][#byProfCode[entry.profCode] + 1] = entry
                            end
                        end
                    end
                end
            end
            altProfs[alt.key] = {
                altKey = alt.key,
                displayName = disp,
                classFile = alt.classFile,
                profs = profMap,
            }
        end
    end

    for _, list in pairs(byItemID) do
        if #list > 1 then table.sort(list, CompareRecipeAltEntries) end
    end
    for _, list in pairs(byFoldedName) do
        if #list > 1 then table.sort(list, CompareRecipeAltEntries) end
    end

    local uniqueCount = 0
    for _ in pairs(uniqueKeys) do uniqueCount = uniqueCount + 1 end

    local idx = {
        byItemID = byItemID,
        bySpellID = bySpellID,
        byFoldedName = byFoldedName,
        byProfCode = byProfCode,
        altProfs = altProfs,
        totalInstances = totalCount,
        uniqueCount = uniqueCount,
    }
    self._recipeIndexCache = idx
    self._recipeIndexSig = sig
    return idx
end

function Alts:GetRecipeSummaryStats()
    local curKey = CurrentAltKey()
    local curRec = curKey and ns.db and ns.db.alts and ns.db.alts[curKey]
    local myCount = 0
    if curRec and type(curRec.recipes) == "table" then
        for _, bucket in pairs(curRec.recipes) do
            if type(bucket) == "table" then
                myCount = myCount + (tonumber(bucket.cnt) or 0)
            end
        end
    end
    local idx = self:GetRecipeIndex()
    local altCnt = 0
    for _, ap in pairs(idx.altProfs or {}) do
        for _, pInfo in pairs(ap.profs or {}) do
            if pInfo.hasScanned then
                altCnt = altCnt + 1
                break
            end
        end
    end
    return myCount, (idx.uniqueCount or 0), altCnt
end

function Alts:GetRecipeCrafters(itemID, itemName, worldScope)
    local idx = self:GetRecipeIndex(worldScope)
    local list = (itemID and itemID > 0 and idx.byItemID[itemID]) or nil
    if (not list or #list == 0) and type(itemName) == "string" and itemName ~= "" then
        local fName = NormalizeRecipeLookupName(FoldRecipeText(itemName))
        list = idx.byFoldedName[fName]
    end
    return list or {}
end

function Alts:MatchRecipeScrollItem(itemID, itemName, subClassID, worldScope)
    if type(itemName) ~= "string" or itemName == "" then
        return nil, nil
    end
    local cleanTitle = Compat.Trim and Compat.Trim(itemName) or itemName
    local afterColon = cleanTitle:match("^[^:]+:%s*(.+)$") or cleanTitle
    local fTarget = NormalizeRecipeLookupName(FoldRecipeText(afterColon))
    if fTarget == "" then return nil, nil end

    local targetProf = subClassID and RECIPE_SUBCLASS_TO_PROF[subClassID] or nil
    local idx = self:GetRecipeIndex(worldScope)
    local rawMatches = idx.byFoldedName[fTarget] or {}
    local knownBy, knownSet = {}, {}
    for _, m in ipairs(rawMatches) do
        if (not targetProf or m.profCode == targetProf or m.profCode == "OTHER") and not knownSet[m.altKey] then
            knownSet[m.altKey] = true
            knownBy[#knownBy + 1] = m
        end
    end

    local missingOn = {}
    if targetProf then
        for aKey, aData in pairs(idx.altProfs or {}) do
            local pInfo = aData.profs and aData.profs[targetProf]
            if pInfo and not knownSet[aKey] then
                missingOn[#missingOn + 1] = {
                    altKey = aKey,
                    displayName = aData.displayName,
                    classFile = aData.classFile,
                    profName = pInfo.profName,
                    rank = pInfo.rank or 0,
                    maxRank = pInfo.maxRank or 0,
                    confirmedMissing = (pInfo.hasScanned == true),
                }
            end
        end
        table.sort(missingOn, CompareRecipeAltEntries)
    end
    if #knownBy == 0 and #missingOn == 0 then
        return nil, nil
    end
    return knownBy, missingOn
end

function Alts:MatchMyRecipesForQuery(itemID, queryText, maxCount)
    local curKey = CurrentAltKey()
    local curRec = curKey and ns.db and ns.db.alts and ns.db.alts[curKey]
    if not (curRec and type(curRec.recipes) == "table") then
        return {}
    end
    local cap = math.max(1, math.min(8, tonumber(maxCount) or 4))
    local numId = tonumber(itemID)
    local fQuery = (type(queryText) == "string" and queryText ~= "") and FoldRecipeText(queryText) or ""
    if (not numId or numId <= 0) and fQuery == "" then
        return {}
    end
    local out = {}
    for profCode, bucket in pairs(curRec.recipes) do
        local keysStr = type(bucket) == "table" and bucket.keys or (type(bucket) == "string" and bucket or nil)
        if type(keysStr) == "string" and keysStr ~= "" then
            for rKey in keysStr:gmatch("[^,]+") do
                local raw = ns.db and ns.db.recipeCatalog and ns.db.recipeCatalog[rKey]
                local obj = raw and ParseRecipeCatalogRaw(rKey, raw)
                if obj then
                    local hit = false
                    if numId and numId > 0 and obj.itemID == numId then
                        hit = true
                    elseif fQuery ~= "" and FoldRecipeText(obj.name):find(fQuery, 1, true) then
                        hit = true
                    end
                    if hit then
                        out[#out + 1] = {
                            rKey = rKey,
                            name = obj.name,
                            itemID = obj.itemID,
                            spellID = obj.spellID,
                            profCode = obj.profCode or profCode,
                            profDisp = obj.profDisp,
                        }
                        if #out >= cap then
                            return out
                        end
                    end
                end
            end
        end
    end
    return out
end

function Alts:SearchAllRecipes(queryText, onlyAltKey, factionFilter, worldScope)
    local qFold = FoldRecipeText(queryText or "")
    local alts = (ns.Store and ns.Store.GetAltsList) and ns.Store:GetAltsList(worldScope, onlyAltKey ~= nil) or {}
    local curKey = CurrentAltKey()
    local wantFac = factionFilter
    if wantFac == nil then
        wantFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    elseif wantFac == "ALL" then
        wantFac = nil
    end

    local groups = {}
    for _, alt in ipairs(alts) do
        local sameFac = (not wantFac) or (not alt.faction) or (alt.faction == wantFac)
        if type(alt) == "table" and sameFac and (not onlyAltKey or alt.key == onlyAltKey) and type(alt.recipes) == "table" then
            local matched = {}
            local seenKeys = {}
            for profCode, bucket in pairs(alt.recipes) do
                local keysStr = type(bucket) == "table" and bucket.keys or (type(bucket) == "string" and bucket or nil)
                local pn = (type(bucket) == "table" and bucket.pn) or profCode
                if type(keysStr) == "string" and keysStr ~= "" then
                    for rKey in keysStr:gmatch("[^,]+") do
                        if not seenKeys[rKey] then
                            seenKeys[rKey] = true
                            local raw = ns.db and ns.db.recipeCatalog and ns.db.recipeCatalog[rKey]
                            local obj = raw and ParseRecipeCatalogRaw(rKey, raw)
                            if obj then
                                local profLabel = (obj.profDisp ~= "" and obj.profDisp) or pn or profCode
                                local reagTxt = FormatReagentsSummary(obj.reagentsStr)
                                local pass = (qFold == "")
                                    or FoldRecipeText(obj.name):find(qFold, 1, true)
                                    or FoldRecipeText(profLabel):find(qFold, 1, true)
                                    or (reagTxt and FoldRecipeText(reagTxt):find(qFold, 1, true))
                                if pass then
                                    local link = obj.itemID and BuildDisplayHyperlink(obj.itemID, nil, obj.name, obj.quality) or nil
                                    local ic = obj.icon
                                    if not ic and obj.itemID and C_Item and C_Item.GetItemIconByID then
                                        local okIc, idIc = pcall(C_Item.GetItemIconByID, obj.itemID)
                                        if okIc and Safe.Value(idIc) then ic = Safe.Value(idIc) end
                                    end
                                    matched[#matched + 1] = {
                                        itemID = obj.itemID,
                                        spellID = obj.spellID,
                                        link = link,
                                        name = obj.name,
                                        icon = ic or "Interface\\Icons\\INV_Misc_Note_01",
                                        quality = obj.quality or 1,
                                        count = 1,
                                        _isRecipe = true,
                                        _recipeKey = rKey,
                                        _profCode = profCode,
                                        _profName = profLabel,
                                        _reagentsSummary = reagTxt,
                                        _locLabel = profLabel,
                                    }
                                end
                            end
                        end
                    end
                end
            end
            if #matched > 0 then
                table.sort(matched, function(a, b)
                    if (a._profName or "") ~= (b._profName or "") then
                        return (a._profName or "") < (b._profName or "")
                    end
                    return (a.name or "") < (b.name or "")
                end)
                groups[#groups + 1] = {
                    altKey = alt.key,
                    displayName = alt.fullName or alt.name or alt.key or "?",
                    classFile = alt.classFile,
                    faction = alt.faction,
                    worldType = alt.worldType,
                    realmName = alt.realmName,
                    realmPool = alt.realmPool,
                    isCurrent = (alt.key == curKey),
                    items = matched,
                }
            end
        end
    end
    return groups
end

function Alts:ScanLearnedRecipes(isCraftFrame)
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then
        return false
    end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if ns.db and ns.db.settings and ns.db.settings.embedProfessionWindow == false then
        return false
    end
    local key = CurrentAltKey()
    local rec = key and ns.db and ns.db.alts and ns.db.alts[key]
    if type(rec) ~= "table" then return false end

    local profName, profRank, profMax = nil, 0, 0
    local capturedKeys = {}
    local seenNew = {}
    local seenNewFolded = {}
    local isPartialScan = false

    local function PushRecipe(rKey, rawRecipeName)
        if rKey and not seenNew[rKey] then
            seenNew[rKey] = true
            capturedKeys[#capturedKeys + 1] = rKey
        end
        if type(rawRecipeName) == "string" and rawRecipeName ~= "" then
            local f = NormalizeRecipeLookupName(FoldRecipeText(rawRecipeName))
            if f ~= "" then
                seenNewFolded[f] = true
            end
        end
    end

    if (not isCraftFrame) and C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo then
        if C_TradeSkillUI.GetChildProfessionInfo then
            local okP, pInfo = pcall(C_TradeSkillUI.GetChildProfessionInfo)
            if okP and type(pInfo) == "table" then
                profName = Safe.String(pInfo.professionName)
                profRank = Safe.Number(pInfo.skillLevel) or 0
                profMax = Safe.Number(pInfo.maxSkillLevel) or 0
            end
        end
        if (not profName or profName == "") and GetTradeSkillLine then
            local p1, p2, p3 = Safe.Call(GetTradeSkillLine)
            profName = Safe.String(p1)
            profRank = Safe.Number(p2) or profRank
            profMax = Safe.Number(p3) or profMax
        end
        local profCode = NormalizeTradeProfCode(profName or "")
        local okIds, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        if okIds and type(ids) == "table" and profName and profName ~= "" and profName ~= "UNKNOWN" then
            for i = 1, math.min(#ids, 900) do
                local rid = ids[i]
                local okInfo, rInfo = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
                if okInfo and type(rInfo) == "table" and rInfo.learned == true then
                    local rName = Safe.String(rInfo.name)
                    if rName and rName ~= "" then
                        local outItemID, icon, qual = nil, Safe.Value(rInfo.icon), nil
                        local outLink = nil
                        local reagentsParts = {}
                        if C_TradeSkillUI.GetRecipeSchematic then
                            local okS, schem = pcall(C_TradeSkillUI.GetRecipeSchematic, rid, false)
                            if okS and type(schem) == "table" then
                                outItemID = Safe.Number(schem.outputItemID)
                                icon = icon or Safe.Value(schem.icon)
                                if type(schem.reagentSlotSchematics) == "table" then
                                    for rs = 1, math.min(#schem.reagentSlotSchematics, 6) do
                                        local slot = schem.reagentSlotSchematics[rs]
                                        local rFirst = slot and type(slot.reagents) == "table" and slot.reagents[1]
                                        local reagId = rFirst and Safe.Number(rFirst.itemID)
                                        local qty = slot and Safe.Number(slot.quantityRequired) or 1
                                        if reagId and reagId > 0 then
                                            CatalogUpsert(reagId)
                                            reagentsParts[#reagentsParts + 1] = tostring(reagId) .. ":" .. tostring(math.max(1, qty))
                                        end
                                    end
                                end
                            end
                        end
                        if C_TradeSkillUI.GetRecipeItemLink then
                            local okL, rLink = pcall(C_TradeSkillUI.GetRecipeItemLink, rid)
                            outLink = okL and Safe.String(rLink) or nil
                            if (not outItemID or outItemID <= 0) and outLink then
                                outItemID = tonumber(outLink:match("item:(%d+)")) or outItemID
                            end
                        end
                        if outItemID and outItemID > 0 then
                            local _, _, cIc, cQl = CatalogUpsert(outItemID, outLink, nil, icon, nil)
                            icon = icon or cIc
                            qual = cQl
                        end
                        local spId = Safe.Number(rInfo.recipeID) or Safe.Number(rid)
                        local rKey = BuildRecipeKey(profCode, rName, outItemID, spId)
                        PushRecipe(RecipeCatalogUpsert(rKey, rName, profCode, profName, outItemID, spId, qual, icon, table.concat(reagentsParts, ",")), rName)
                    end
                end
            end
        end
    end

    if (not isCraftFrame) and #capturedKeys == 0 and GetNumTradeSkills and GetTradeSkillInfo then
        local p1, p2, p3 = Safe.Call(GetTradeSkillLine)
        profName = Safe.String(p1)
        profRank = Safe.Number(p2) or 0
        profMax = Safe.Number(p3) or 0
        local profCode = NormalizeTradeProfCode(profName or "")
        if GetTradeSkillItemNameFilter then
            local nf = Safe.String(Safe.Call(GetTradeSkillItemNameFilter))
            if nf and nf ~= "" then isPartialScan = true end
        end
        if profName and profName ~= "" and profName ~= "UNKNOWN" then
            local numSkills = Safe.Number(Safe.Call(GetNumTradeSkills)) or 0
            for i = 1, math.min(numSkills, 900) do
                local okI, sName, sType, _, isExpanded = pcall(GetTradeSkillInfo, i)
                if okI then
                    if sType == "header" or sType == "subheader" then
                        if not isExpanded then isPartialScan = true end
                    else
                        sName = Safe.String(sName)
                        if sName and sName ~= "" then
                            local outLink = GetTradeSkillItemLink and Safe.String(Safe.Call(GetTradeSkillItemLink, i)) or nil
                            local recLink = GetTradeSkillRecipeLink and Safe.String(Safe.Call(GetTradeSkillRecipeLink, i)) or nil
                            local outItemID = outLink and tonumber(outLink:match("item:(%d+)")) or nil
                            local spId = recLink and (tonumber(recLink:match("enchant:(%d+)")) or tonumber(recLink:match("spell:(%d+)"))) or nil
                            local icon = GetTradeSkillIcon and Safe.Value(Safe.Call(GetTradeSkillIcon, i)) or nil
                            local qual = nil
                            if outItemID and outItemID > 0 then
                                local _, _, cIc, cQl = CatalogUpsert(outItemID, outLink, nil, icon, nil)
                                icon = icon or cIc
                                qual = cQl
                            end
                            local reagentsParts = {}
                            if GetTradeSkillNumReagents and GetTradeSkillReagentItemLink then
                                local numR = Safe.Number(Safe.Call(GetTradeSkillNumReagents, i)) or 0
                                for rIdx = 1, math.min(numR, 6) do
                                    local rl = Safe.String(Safe.Call(GetTradeSkillReagentItemLink, i, rIdx))
                                    local rId = rl and tonumber(rl:match("item:(%d+)")) or nil
                                    local qty = nil
                                    if GetTradeSkillReagentInfo then
                                        local _, _, rawQty = Safe.Call(GetTradeSkillReagentInfo, i, rIdx)
                                        qty = rawQty
                                    end
                                    qty = Safe.Number(qty) or 1
                                    if rId and rId > 0 then
                                        CatalogUpsert(rId, rl)
                                        reagentsParts[#reagentsParts + 1] = tostring(rId) .. ":" .. tostring(math.max(1, qty))
                                    end
                                end
                            end
                            local rKey = BuildRecipeKey(profCode, sName, outItemID, spId)
                            PushRecipe(RecipeCatalogUpsert(rKey, sName, profCode, profName, outItemID, spId, qual, icon, table.concat(reagentsParts, ",")), sName)
                        end
                    end
                end
            end
        end
    end

    if isCraftFrame and GetNumCrafts and GetCraftInfo then
        local cLine, cRank, cMax
        if GetCraftDisplaySkillLine then
            cLine, cRank, cMax = Safe.Call(GetCraftDisplaySkillLine)
        end
        profName = Safe.String(cLine) or profName
        profRank = Safe.Number(cRank) or profRank
        profMax = Safe.Number(cMax) or profMax
        local profCode = NormalizeTradeProfCode(profName or "ENCHANTING")
        if profName and profName ~= "" and profName ~= "UNKNOWN" then
            local numCrafts = Safe.Number(Safe.Call(GetNumCrafts)) or 0
            for i = 1, math.min(numCrafts, 700) do
                local okC, cName, _, cType = pcall(GetCraftInfo, i)
                if okC and cType ~= "header" then
                    cName = Safe.String(cName)
                    if cName and cName ~= "" then
                        local outLink = GetCraftItemLink and Safe.String(Safe.Call(GetCraftItemLink, i)) or nil
                        local recLink = GetCraftRecipeLink and Safe.String(Safe.Call(GetCraftRecipeLink, i)) or nil
                        local outItemID = outLink and tonumber(outLink:match("item:(%d+)")) or nil
                        local spId = recLink and (tonumber(recLink:match("enchant:(%d+)")) or tonumber(recLink:match("spell:(%d+)"))) or nil
                        local icon = GetCraftIcon and Safe.Value(Safe.Call(GetCraftIcon, i)) or nil
                        local qual = nil
                        if outItemID and outItemID > 0 then
                            local _, _, cIc, cQl = CatalogUpsert(outItemID, outLink, nil, icon, nil)
                            icon = icon or cIc
                            qual = cQl
                        end
                        local reagentsParts = {}
                        if GetCraftNumReagents and GetCraftReagentItemLink then
                            local numR = Safe.Number(Safe.Call(GetCraftNumReagents, i)) or 0
                            for rIdx = 1, math.min(numR, 6) do
                                local rl = Safe.String(Safe.Call(GetCraftReagentItemLink, i, rIdx))
                                local rId = rl and tonumber(rl:match("item:(%d+)")) or nil
                                local qty = nil
                                if GetCraftReagentInfo then
                                    local _, _, rawQty = Safe.Call(GetCraftReagentInfo, i, rIdx)
                                    qty = rawQty
                                end
                                qty = Safe.Number(qty) or 1
                                if rId and rId > 0 then
                                    CatalogUpsert(rId, rl)
                                    reagentsParts[#reagentsParts + 1] = tostring(rId) .. ":" .. tostring(math.max(1, qty))
                                end
                            end
                        end
                        local rKey = BuildRecipeKey(profCode, cName, outItemID, spId)
                        PushRecipe(RecipeCatalogUpsert(rKey, cName, profCode, profName, outItemID, spId, qual, icon, table.concat(reagentsParts, ",")), cName)
                    end
                end
            end
        end
    end

    if not profName or profName == "" or profName == "UNKNOWN" or #capturedKeys == 0 then
        return false
    end

    local profCode = NormalizeTradeProfCode(profName)
    rec.recipes = rec.recipes or {}
    local prevBucket = rec.recipes[profCode]
    local prevStr = type(prevBucket) == "table" and prevBucket.keys or ""
    local prevRank = type(prevBucket) == "table" and (tonumber(prevBucket.rank) or 0) or 0
    local prevMax = type(prevBucket) == "table" and (tonumber(prevBucket.maxRank) or 0) or 0
    local prevPn = type(prevBucket) == "table" and prevBucket.pn or nil
    if isPartialScan and prevStr ~= "" then
        for oldKey in prevStr:gmatch("[^,]+") do
            local skipLegacy = false
            if oldKey:match("^i:%d+$") then
                local oldRaw = ns.db and ns.db.recipeCatalog and ns.db.recipeCatalog[oldKey]
                local oldObj = oldRaw and ParseRecipeCatalogRaw(oldKey, oldRaw)
                if oldObj and oldObj.name then
                    local fOld = NormalizeRecipeLookupName(FoldRecipeText(oldObj.name))
                    if fOld ~= "" and seenNewFolded[fOld] then
                        skipLegacy = true
                    end
                end
            end
            if not skipLegacy then
                PushRecipe(oldKey)
            end
        end
    end

    table.sort(capturedKeys)
    local joined = table.concat(capturedKeys, ",")
    local changed = (prevStr ~= joined)
        or (prevRank ~= (profRank or 0))
        or (prevMax ~= (profMax or 0))
        or (prevPn ~= profName)
    rec.recipes[profCode] = {
        pn = profName,
        rank = profRank or 0,
        maxRank = profMax or 0,
        keys = joined,
        cnt = #capturedKeys,
        updatedAt = time(),
    }
    if changed then
        self._recipeSeq = (self._recipeSeq or 0) + 1
        self._recipeIndexCache = nil
        ns:Emit("ALTS_UPDATED")
    end
    return true
end

function Alts:PruneUnlearnedRecipes(recipes, prevProfs, curProfs)
    if type(recipes) ~= "table" or type(prevProfs) ~= "table" or type(curProfs) ~= "table" then
        return false
    end
    local skillLines = GetNumSkillLines and (Safe.Number(Safe.Call(GetNumSkillLines)) or 0) or 0
    if skillLines <= 0 or #curProfs == 0 then
        return false
    end
    local curCodes = {}
    for _, ap in ipairs(curProfs) do
        if type(ap) == "table" and ap.name and ap.name ~= "" then
            curCodes[NormalizeTradeProfCode(ap.name)] = true
        end
    end
    local pruned = false
    for _, oldAp in ipairs(prevProfs) do
        if type(oldAp) == "table" and oldAp.name and oldAp.name ~= "" then
            local oldCode = NormalizeTradeProfCode(oldAp.name)
            if not curCodes[oldCode] and recipes[oldCode] ~= nil then
                recipes[oldCode] = nil
                pruned = true
            end
        end
    end
    return pruned
end

function Alts:ScanTradeSkillCooldowns()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if ns.db and ns.db.settings and ns.db.settings.embedCharacterWindow == false then return end
    local key = CurrentAltKey()
    local rec = key and ns.db and ns.db.alts and ns.db.alts[key]
    if type(rec) ~= "table" then return end

    local now = time()
    local profName
    local foundMap = {}
    local sharedBuckets = {}

    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeCooldown then
        if C_TradeSkillUI.GetChildProfessionInfo then
            local okP, pInfo = pcall(C_TradeSkillUI.GetChildProfessionInfo)
            if okP and type(pInfo) == "table" then
                profName = Safe.String(pInfo.professionName)
            end
        end
        if not profName and GetTradeSkillLine then
            profName = Safe.String(Safe.Call(GetTradeSkillLine))
        end
        local okIds, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        if okIds and type(ids) == "table" then
            for i = 1, math.min(#ids, 600) do
                local rid = ids[i]
                local okCd, rem = pcall(C_TradeSkillUI.GetRecipeCooldown, rid)
                rem = okCd and Safe.Number(rem) or nil
                if rem and rem > 60 then
                    local okInfo, rInfo
                    if C_TradeSkillUI.GetRecipeInfo then
                        okInfo, rInfo = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
                    end
                    local rName = (okInfo and type(rInfo) == "table") and Safe.String(rInfo.name) or nil
                    if rName and rName ~= "" then
                        local readyAt = now + math.floor(rem + 0.5)
                        local bucket = (profName or "Trade") .. ":" .. tostring(math.floor(readyAt / 15))
                        sharedBuckets[bucket] = (sharedBuckets[bucket] or 0) + 1
                        if not foundMap[bucket] then
                            foundMap[bucket] = { name = rName, prof = profName or "", readyAt = readyAt, count = 1 }
                        else
                            foundMap[bucket].count = sharedBuckets[bucket]
                            local low = rName:lower()
                            if low:find("transmut", 1, true) then
                                foundMap[bucket].isTransmute = true
                            end
                        end
                    end
                end
            end
        end
    end

    if next(foundMap) == nil and GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillCooldown then
        if not profName and GetTradeSkillLine then
            profName = Safe.String(Safe.Call(GetTradeSkillLine))
        end
        local numSkills = Safe.Number(Safe.Call(GetNumTradeSkills)) or 0
        for i = 1, math.min(numSkills, 600) do
            local okI, sName, sType = pcall(GetTradeSkillInfo, i)
            if okI and sType ~= "header" then
                sName = Safe.String(sName)
                local okCd, rem = pcall(GetTradeSkillCooldown, i)
                rem = okCd and Safe.Number(rem) or nil
                if sName and sName ~= "" and rem and rem > 60 then
                    local readyAt = now + math.floor(rem + 0.5)
                    local bucket = (profName or "Trade") .. ":" .. tostring(math.floor(readyAt / 15))
                    sharedBuckets[bucket] = (sharedBuckets[bucket] or 0) + 1
                    if not foundMap[bucket] then
                        foundMap[bucket] = { name = sName, prof = profName or "", readyAt = readyAt, count = 1 }
                    else
                        foundMap[bucket].count = sharedBuckets[bucket]
                        if sName:lower():find("transmut", 1, true) then
                            foundMap[bucket].isTransmute = true
                        end
                    end
                end
            end
        end
    end

    if not profName or profName == "" or profName == "UNKNOWN" then
        return
    end

    local nextList = {}
    if type(rec.craftCooldowns) == "table" then
        for _, oldCd in ipairs(rec.craftCooldowns) do
            if type(oldCd) == "table" and oldCd.prof ~= profName and (now - (tonumber(oldCd.readyAt) or 0)) <= (7 * 86400) then
                nextList[#nextList + 1] = oldCd
            end
        end
    end
    for _, item in pairs(foundMap) do
        local label = item.name
        if (item.count or 1) > 1 and item.isTransmute then
            label = L["Transmutation"]
        elseif (item.count or 1) > 2 then
            label = string.format("%s (+%d)", item.name, item.count - 1)
        end
        nextList[#nextList + 1] = {
            name = label,
            prof = profName,
            readyAt = item.readyAt,
        }
    end
    while #nextList > 12 do
        table.remove(nextList)
    end
    rec.craftCooldowns = (#nextList > 0) and nextList or nil
    if ns.UtilityAlerts and ns.UtilityAlerts.RefreshCraftCooldowns then
        ns.UtilityAlerts:RefreshCraftCooldowns()
    end
    if ns.UI and ns.UI.IsAltsVisible and ns.UI:IsAltsVisible() then
        ns:Emit("ALTS_UPDATED")
    end
end

function Alts:GetClassSuppliesSummary(altData)
    if type(altData) ~= "table" or type(altData.bags) ~= "table" then
        return nil
    end
    local cls = altData.classFile
    local counts = {}
    local labels = {}
    local ammoTotal = 0
    local wantMap = cls and CLASS_REAGENT_ITEMS[cls] or nil
    if cls ~= "HUNTER" and not wantMap then
        return nil
    end
    for _, entry in ipairs(altData.bags) do
        local id, cnt, _, name, _, _, classID = self:ParseItemRaw(entry)
        if id then
            if cls == "HUNTER" and tonumber(classID) == 6 then
                ammoTotal = ammoTotal + (cnt or 1)
            elseif wantMap and wantMap[id] then
                counts[id] = (counts[id] or 0) + (cnt or 1)
                if not labels[id] then
                    labels[id] = (name and name ~= "") and name or L[wantMap[id]]
                end
            end
        end
    end
    local parts = {}
    if ammoTotal > 0 then
        parts[#parts + 1] = string.format("%s: %d", L["Ammo"], ammoTotal)
    end
    for id, qty in pairs(counts) do
        parts[#parts + 1] = string.format("%s: %d", labels[id] or "?", qty)
    end
    if #parts == 0 then return nil end
    table.sort(parts)
    return table.concat(parts, " · ")
end

function Alts:CompactSavedAlts()
    if not (ns.db and ns.db.alts) then return end
    ns.db.itemCatalog = ns.db.itemCatalog or {}
    local usedIds = {}
    local anyChanged = false
    for _, alt in pairs(ns.db.alts) do
        if type(alt) == "table" then
            if type(alt.equipment) == "table" then
                for slotId, item in pairs(alt.equipment) do
                    local packed = PackRawItem(item)
                    if packed ~= item then
                        alt.equipment[slotId] = packed
                        anyChanged = true
                    end
                    local id = self:ParseItemRaw(alt.equipment[slotId])
                    if id then usedIds[id] = true end
                end
            end
            for _, field in ipairs({ "bags", "bank" }) do
                local list = alt[field]
                if type(list) == "table" then
                    local needsPack = false
                    for _, item in ipairs(list) do
                        if type(item) == "table" then
                            needsPack = true
                            break
                        end
                    end
                    if needsPack then
                        local packed = PackContainerList(list)
                        alt[field] = packed
                        anyChanged = true
                    end
                    for _, item in ipairs(alt[field]) do
                        local id = self:ParseItemRaw(item)
                        if id then usedIds[id] = true end
                    end
                end
            end
        end
    end
    if type(ns.db.recipeCatalog) == "table" then
        local usedRecipeKeys = {}
        for _, alt in pairs(ns.db.alts) do
            if type(alt) == "table" and type(alt.recipes) == "table" then
                for _, bucket in pairs(alt.recipes) do
                    local kStr = type(bucket) == "table" and bucket.keys or (type(bucket) == "string" and bucket or nil)
                    if type(kStr) == "string" and kStr ~= "" then
                        for rk in kStr:gmatch("[^,]+") do
                            usedRecipeKeys[rk] = true
                        end
                    end
                end
            end
        end
        for rk, rRaw in pairs(ns.db.recipeCatalog) do
            if not usedRecipeKeys[rk] then
                ns.db.recipeCatalog[rk] = nil
                recipeCatalogCache[rk] = nil
            else
                local rObj = ParseRecipeCatalogRaw(rk, rRaw)
                if rObj then
                    if rObj.itemID and rObj.itemID > 0 then usedIds[rObj.itemID] = true end
                    if type(rObj.reagentsStr) == "string" and rObj.reagentsStr ~= "" then
                        for ridStr in rObj.reagentsStr:gmatch("(%d+):%d+") do
                            local rId = tonumber(ridStr)
                            if rId and rId > 0 then usedIds[rId] = true end
                        end
                    end
                end
            end
        end
    end
    for cid in pairs(ns.db.itemCatalog) do
        if not usedIds[cid] then
            ns.db.itemCatalog[cid] = nil
            if catalogParsedCache then
                catalogParsedCache[cid] = nil
            end
        end
    end
    if anyChanged then
        self._itemIndexBuilt = false
        self.itemIndex = nil
    end
end

local function CompareAltOwners(a, b)
    local curKey = CurrentAltKey()
    local aCur = (a.key == curKey or a.altKey == curKey)
    local bCur = (b.key == curKey or b.altKey == curKey)
    if aCur ~= bCur then return aCur end
    if a.total ~= b.total then return a.total > b.total end
    return (a.displayName or "") < (b.displayName or "")
end

function Alts:RebuildItemIndex(factionFilter, worldScope)
    local index = {}
    local scopeArg = (Compat.NormalizeWorldScope and Compat.NormalizeWorldScope(worldScope))
        or ((worldScope == "all") and "all" or "pool")
    local alts = ns.Store and ns.Store.GetAltsList and ns.Store:GetAltsList(scopeArg) or {}
    local curKey = CurrentAltKey()
    local wantFaction = factionFilter
    if wantFaction == nil then
        wantFaction = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    elseif wantFaction == "ALL" then
        wantFaction = nil
    end
    local buckets = self._altBuckets
    if type(buckets) ~= "table" or self._itemIndexBuilt == false then
        buckets = {}
        self._altBuckets = buckets
        self._itemIndexBuilt = true
    end

    local liveKeys = {}
    for _, alt in ipairs(alts) do
        local sameFac = (not wantFaction) or (not alt.faction) or (alt.faction == wantFaction)
        if sameFac then
            liveKeys[alt.key] = true
            local displayName = alt.fullName or alt.name or alt.key or "?"
            local classFile = alt.classFile
            local itemSeq = tonumber(alt._itemSeq) or 0
            local cached = buckets[alt.key]
            local perItem

            if cached
                and cached.itemSeq == itemSeq
                and cached.meta
                and cached.meta.displayName == displayName
                and cached.meta.classFile == classFile
                and cached.meta.worldType == alt.worldType
                and cached.meta.realmPool == alt.realmPool
                and (alt.key ~= curKey or itemSeq > 0)
            then
                perItem = cached.perItem
            else
                perItem = {}
                local altMeta = {
                    altKey = alt.key,
                    displayName = displayName,
                    classFile = classFile,
                    faction = alt.faction,
                    worldType = alt.worldType,
                    realmName = alt.realmName,
                    realmPool = alt.realmPool,
                }
                local metaMT = { __index = altMeta }

                local function AddBucket(list, field)
                    if type(list) ~= "table" then return end
                    for _, item in pairs(list) do
                        local itemID, qty = Alts:ParseItemRaw(item)
                        if itemID then
                            local rec = perItem[itemID]
                            if not rec then
                                rec = setmetatable({
                                    equipped = 0,
                                    bags = 0,
                                    bank = 0,
                                    total = 0,
                                }, metaMT)
                                perItem[itemID] = rec
                            end
                            local nQty = math.max(1, tonumber(qty) or 1)
                            rec[field] = rec[field] + nQty
                            rec.total = rec.total + nQty
                        end
                    end
                end

                AddBucket(alt.equipment, "equipped")
                AddBucket(alt.bags, "bags")
                AddBucket(alt.bank, "bank")

                buckets[alt.key] = {
                    itemSeq = itemSeq,
                    meta = altMeta,
                    perItem = perItem,
                }
            end

            for itemID, rec in pairs(perItem) do
                local owners = index[itemID]
                if not owners then
                    owners = {}
                    index[itemID] = owners
                end
                owners[#owners + 1] = rec
            end
        end
    end

    for k in pairs(buckets) do
        if not liveKeys[k] then
            buckets[k] = nil
        end
    end

    for _, owners in pairs(index) do
        if #owners > 1 then
            table.sort(owners, CompareAltOwners)
        end
    end

    self._itemIndexScope = scopeArg
    self._itemIndexFaction = wantFaction or "ALL"
    self.itemIndex = index
    return index
end

function Alts:GetItemOwners(itemID, factionFilter, worldScope)
    local numId = tonumber(itemID)
    if not numId or numId <= 0 then return nil end
    local wantScope = worldScope
    if wantScope == nil then
        local rawSet = ns.db and ns.db.settings and ns.db.settings.altsWorldScope
        wantScope = (Compat.NormalizeWorldScope and Compat.NormalizeWorldScope(rawSet))
            or ((rawSet == "all") and "all" or "pool")
    elseif Compat.NormalizeWorldScope then
        wantScope = Compat.NormalizeWorldScope(wantScope)
    end
    local wantFaction = factionFilter
    if wantFaction == nil then
        wantFaction = Compat.PlayerFaction and Compat.PlayerFaction() or "ALL"
    end
    local cacheFac = (wantFaction == "ALL" or not wantFaction) and "ALL" or wantFaction
    if not self.itemIndex or self._itemIndexFaction ~= cacheFac or self._itemIndexScope ~= wantScope or self._itemIndexBuilt == false then
        self:RebuildItemIndex(wantFaction, wantScope)
    end
    return self.itemIndex and self.itemIndex[numId]
end

function Alts:GetAccountItemTotal(itemID, factionFilter, worldScope)
    local owners = self:GetItemOwners(itemID, factionFilter, worldScope)
    if not owners then return 0 end
    local total = 0
    for _, o in ipairs(owners) do
        total = total + (o.total or 0)
    end
    return total
end

local function ExtractItemDisplayName(link)
    if type(link) ~= "string" then return "" end
    return link:match("%[(.-)%]") or ""
end

function Alts:ResolveItemName(item)
    if type(item) ~= "table" then return "" end
    local fromLink = ExtractItemDisplayName(item.link)
    if fromLink ~= "" then return fromLink end
    if type(item.name) == "string" and item.name ~= "" then return item.name end
    local id = tonumber(item.itemID)
    if id and id > 0 then
        local cName = CatalogLookup(id)
        if cName and cName ~= "" then return cName end
        if C_Item and C_Item.GetItemNameByID then
            local ok, iName = pcall(C_Item.GetItemNameByID, id)
            local clean = ok and Safe.String(iName) or nil
            if clean and clean ~= "" then
                return clean
            end
        end
        return "Item #" .. tostring(id)
    end
    return ""
end

function Alts:GetLockouts(altData)
    if type(altData) ~= "table" then return {} end
    local now = time()
    local curKey = CurrentAltKey()
    local raw = (altData.key == curKey) and SnapshotLockouts(altData.lockouts) or altData.lockouts
    local out = {}
    if type(raw) ~= "table" then return out end
    for _, lk in ipairs(raw) do
        if type(lk) == "table" then
            local expAt = tonumber(lk.expiresAt) or 0
            local rem
            if expAt > 0 then
                if expAt > now then
                    rem = expAt - now
                elseif altData.key == curKey and self._instanceInfoReady then
                    rem = tonumber(lk.reset) or 0
                end
            elseif altData.key == curKey then
                rem = tonumber(lk.reset) or 0
            end
            if rem ~= nil and (rem > 0 or lk.locked or lk.extended) then
                out[#out + 1] = {
                    name = lk.name or "?",
                    id = lk.id or 0,
                    reset = rem,
                    locked = lk.locked == true,
                    extended = lk.extended == true,
                    isRaid = lk.isRaid == true,
                    difficultyName = lk.difficultyName or "",
                    numEncounters = lk.numEncounters or 0,
                    encounterProgress = lk.encounterProgress or 0,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        local ra, rb = (a.reset or 0), (b.reset or 0)
        if ra ~= rb then return ra < rb end
        return tostring(a.name or a.instance or "") < tostring(b.name or b.instance or "")
    end)
    return out
end

function Alts:GetMailStatus(altData)
    if type(altData) ~= "table" or altData.deleted == true or not altData.hasMail then
        return false, 0, 30, nil
    end
    local ageDays = 0
    if type(altData.mailSince) == "number" and altData.mailSince > 0 then
        ageDays = math.floor(math.max(0, time() - altData.mailSince) / 86400)
    end
    local remDays = math.max(0, 30 - ageDays)
    return true, ageDays, remDays, altData.mailSenders
end

--- Search items across recorded characters on the current realm pool (or all Forever worlds).
function Alts:SearchAllItems(queryText, excludeAltKey, sourceFilter, factionFilter, worldScope, opts)
    local q = Compat.Trim and Compat.Trim(queryText or "") or tostring(queryText or "")
    local qLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(q)) or q:lower()
    local src = sourceFilter or "all"
    local alts = ns.Store and ns.Store.GetAltsList and ns.Store:GetAltsList(worldScope) or {}
    local curKey = CurrentAltKey()
    local wantFaction = factionFilter
    if wantFaction == nil then
        wantFaction = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    elseif wantFaction == "ALL" then
        wantFaction = nil
    end
    local itemCat = type(opts) == "table" and opts.itemCat or "all"
    local minQuality = type(opts) == "table" and tonumber(opts.minQuality) or 0
    local groups = {}

    local function EntryMatches(entry)
        local id, cnt, rawLink, name, icon, quality, classID, subClassID, equipLoc = self:ParseItemRaw(entry)
        if not id and type(entry) ~= "table" then return false end
        if not MatchItemFilters(itemCat, minQuality, quality, classID, subClassID, equipLoc) then
            return false
        end
        if qLow ~= "" then
            local nm = (name and name ~= "") and name or (id and ("Item #" .. tostring(id)) or "")
            local nmLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(nm)) or nm:lower()
            if not nmLow:find(qLow, 1, true) then
                return false
            end
        end
        return true, id, cnt, rawLink, name, icon, quality, classID, subClassID, equipLoc
    end

    for _, alt in ipairs(alts) do
        local sameFac = (not wantFaction) or (not alt.faction) or (alt.faction == wantFaction)
        if type(alt) == "table" and alt.key ~= excludeAltKey and sameFac then
            local matched = {}
            if (src == "all" or src == "all_alts" or src == "equip") and type(alt.equipment) == "table" then
                for slotId = 1, EQUIP_SLOT_COUNT do
                    local entry = alt.equipment[slotId]
                    if entry then
                        local ok, id, _, rawLink, name, icon, quality, classID, subClassID, equipLoc = EntryMatches(entry)
                        if ok then
                            matched[#matched + 1] = {
                                itemID = id,
                                link = (type(rawLink) == "string" and rawLink:find("|Hitem:", 1, true)) and rawLink or BuildDisplayHyperlink(id, rawLink, name, quality),
                                name = name,
                                icon = icon,
                                quality = quality or 1,
                                count = 1,
                                classID = classID,
                                subClassID = subClassID,
                                equipLoc = equipLoc,
                                _isEquip = true,
                                _slotId = slotId,
                                _locLabel = L["Equipped"],
                            }
                        end
                    end
                end
            end
            if (src == "all" or src == "all_alts" or src == "bags") and type(alt.bags) == "table" then
                for _, entry in ipairs(alt.bags) do
                    local ok, id, cnt, rawLink, name, icon, quality, classID, subClassID, equipLoc = EntryMatches(entry)
                    if ok then
                        matched[#matched + 1] = {
                            itemID = id,
                            link = (type(rawLink) == "string" and rawLink:find("|Hitem:", 1, true)) and rawLink or BuildDisplayHyperlink(id, rawLink, name, quality),
                            name = name,
                            icon = icon,
                            quality = quality or 1,
                            count = cnt or 1,
                            classID = classID,
                            subClassID = subClassID,
                            equipLoc = equipLoc,
                            _locLabel = L["Bags"],
                        }
                    end
                end
            end
            if (src == "all" or src == "all_alts" or src == "bank") and type(alt.bank) == "table" then
                for _, entry in ipairs(alt.bank) do
                    local ok, id, cnt, rawLink, name, icon, quality, classID, subClassID, equipLoc = EntryMatches(entry)
                    if ok then
                        matched[#matched + 1] = {
                            itemID = id,
                            link = (type(rawLink) == "string" and rawLink:find("|Hitem:", 1, true)) and rawLink or BuildDisplayHyperlink(id, rawLink, name, quality),
                            name = name,
                            icon = icon,
                            quality = quality or 1,
                            count = cnt or 1,
                            classID = classID,
                            subClassID = subClassID,
                            equipLoc = equipLoc,
                            _locLabel = L["Bank"],
                        }
                    end
                end
            end
            if #matched > 0 then
                groups[#groups + 1] = {
                    altKey = alt.key,
                    displayName = alt.fullName or alt.name or alt.key or "?",
                    classFile = alt.classFile,
                    faction = alt.faction,
                    worldType = alt.worldType,
                    realmName = alt.realmName,
                    realmPool = alt.realmPool,
                    isCurrent = (alt.key == curKey),
                    items = matched,
                }
            end
        end
    end
    return groups
end

local itemTooltipRegistered = false

local function AppendAltItemTooltip(tooltip, data, isLegacyHook)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if not tooltip or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
    if tooltip.IsForbidden then
        local okForb, isForb = pcall(tooltip.IsForbidden, tooltip)
        if not okForb or isForb then return end
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("alts") then return end
    local st = ns.db and ns.db.settings
    local showOwnCounts = not st or (st.embedCharacterWindow ~= false and st.tooltipItemAlts ~= false)
    local showRecipesTip = not st or (st.tooltipRecipeAlts ~= false)
    if not showOwnCounts and not showRecipesTip then return end

    local itemID = (type(data) == "table" and Safe and Safe.Number) and Safe.Number(data.id) or nil
    if itemID and itemID > 0 and tooltip._scAltItemId == itemID then
        return
    end
    local tipItemName, tipLink = nil, nil
    if tooltip.GetItem then
        local ok, gName, gLink = pcall(tooltip.GetItem, tooltip)
        if ok then
            tipItemName = Safe.String(gName)
            tipLink = Safe.String(gLink)
            if (not itemID or itemID <= 0) and tipLink then
                itemID = tonumber(tipLink:match("item:(%d+)")) or nil
            end
        end
    end
    if (not tipItemName or tipItemName == "") and tooltip.GetName then
        local tName = tooltip:GetName()
        local fs1 = tName and _G[tName .. "TextLeft1"]
        if fs1 and fs1.GetText then
            tipItemName = Safe.String(fs1:GetText())
        end
    end
    if not itemID or itemID <= 0 or tooltip._scAltItemId == itemID then
        return
    end
    if (not tipItemName or tipItemName == "") and C_Item and C_Item.GetItemNameByID then
        local okN, iN = pcall(C_Item.GetItemNameByID, itemID)
        tipItemName = okN and Safe.String(iN) or nil
    end

    local rawScope = st and st.altsWorldScope
    local worldScope = (Compat.NormalizeWorldScope and Compat.NormalizeWorldScope(rawScope))
        or ((rawScope == "all") and "all" or "pool")
    local owners = showOwnCounts and Alts:GetItemOwners(itemID, nil, worldScope) or nil

    local crafters, guildCrafters, scrollKnown, scrollMissing = nil, nil, nil, nil
    if showRecipesTip then
        local _, _, _, classID, subClassID = CatalogLookup(itemID)
        if classID == nil and GetItemInfoInstant then
            local okI, _, _, _, _, _, cId, sId = pcall(GetItemInfoInstant, tipLink or itemID)
            if okI then
                classID = Safe.Number(cId)
                subClassID = Safe.Number(sId)
            end
        end
        if classID == 9 then
            scrollKnown, scrollMissing = Alts:MatchRecipeScrollItem(itemID, tipItemName, subClassID, worldScope)
        else
            local foundAlts = Alts:GetRecipeCrafters(itemID, tipItemName, worldScope)
            if foundAlts and #foundAlts > 0 then
                crafters = foundAlts
            end
            if ns.Clan and ns.Clan.GetCachedRecipeCrafters then
                local gList = ns.Clan:GetCachedRecipeCrafters(itemID, tipItemName)
                if gList and #gList > 0 then
                    guildCrafters = gList
                end
            end
        end
    end

    local hasOwners = owners and #owners > 0
    local hasRecipesInfo = (crafters and #crafters > 0)
        or (guildCrafters and #guildCrafters > 0)
        or (scrollKnown and #scrollKnown > 0)
        or (scrollMissing and #scrollMissing > 0)

    if not hasOwners and not hasRecipesInfo then
        tooltip._scAltItemId = itemID
        return
    end

    tooltip._scAltItemId = itemID
    tooltip:AddLine(" ")

    local curPool = (worldScope ~= "pool" and Compat.RealmPool) and Compat.RealmPool(Compat.Realm()) or nil
    local curWorld = (worldScope ~= "pool" and Compat.DetectWorldType) and Compat.DetectWorldType(Compat.Realm()) or nil
    if hasOwners then
        local grandTotal = 0
        local shown = 0
        for _, o in ipairs(owners) do
            grandTotal = grandTotal + (o.total or 0)
            if shown < 8 then
                shown = shown + 1
                local hex = Compat.ClassHex(o.classFile)
                local wTag = ""
                if worldScope ~= "pool" then
                    local oWorld, oPool, oLbl
                    if Compat.GetAltWorldInfo then
                        oWorld, oPool, oLbl = Compat.GetAltWorldInfo(o)
                    else
                        oPool = o.realmName and Compat.RealmPool and Compat.RealmPool(o.realmName) or o.realmPool
                        oWorld = o.worldType or (Compat.DetectWorldType and Compat.DetectWorldType(o.realmName or o.realmPool))
                        oLbl = oWorld or o.realmName
                    end
                    if (oPool and curPool and oPool ~= curPool) or (oWorld and curWorld and oWorld ~= curWorld) then
                        local wtLabel = oLbl or "?"
                        local wtCol = (oWorld == "PvP" or oWorld == "RP-PvP") and "|cffd29922" or "|cff58a6ff"
                        wTag = " " .. wtCol .. "[" .. wtLabel .. "]|r"
                    end
                end
                local locParts = {}
                if (o.equipped or 0) > 0 then
                    table.insert(locParts, L["Eq: %d"]:format(o.equipped))
                end
                if (o.bags or 0) > 0 then
                    table.insert(locParts, L["Bags: %d"]:format(o.bags))
                end
                if (o.bank or 0) > 0 then
                    table.insert(locParts, L["Bank: %d"]:format(o.bank))
                end
                local rightTxt = ("|cffffffff%d|r |cff9da7b5(%s)|r"):format(o.total or 0, table.concat(locParts, ", "))
                tooltip:AddDoubleLine(hex .. (o.displayName or "?") .. "|r" .. wTag, rightTxt)
            end
        end
        if #owners > 8 then
            tooltip:AddLine("|cff9da7b5" .. L["+%d more characters..."]:format(#owners - 8) .. "|r")
        end
        if #owners > 1 or grandTotal > (owners[1].total or 0) then
            tooltip:AddDoubleLine("|cff9da7b5" .. L["Total (Account)"] .. "|r", "|cffffd24d" .. grandTotal .. "|r")
        end
    end

    if crafters and #crafters > 0 then
        local cParts = {}
        local seenCraftOwner = {}
        local shownCraft = 0
        local extraCraft = 0
        for i = 1, #crafters do
            local cr = crafters[i]
            local ownerSig = tostring(cr.altKey or cr.displayName or i) .. "|" .. tostring(cr.profCode or cr.profName or "")
            if not seenCraftOwner[ownerSig] then
                seenCraftOwner[ownerSig] = true
                if shownCraft < 5 then
                    shownCraft = shownCraft + 1
                    local hex = Compat.ClassHex(cr.classFile)
                    local pSuffix = (cr.profName and cr.profName ~= "") and (" (" .. cr.profName .. ")") or ""
                    cParts[#cParts + 1] = hex .. (cr.displayName or "?") .. "|r|cff9da7b5" .. pSuffix .. "|r"
                else
                    extraCraft = extraCraft + 1
                end
            end
        end
        if extraCraft > 0 then
            cParts[#cParts + 1] = "|cff9da7b5+" .. tostring(extraCraft) .. "|r"
        end
        tooltip:AddLine("|cff3fb950" .. L["Craftable by Alt"] .. ":|r " .. table.concat(cParts, ", "), 0.90, 0.96, 0.92, true)
    end

    if guildCrafters and #guildCrafters > 0 then
        local gParts = {}
        for i = 1, math.min(#guildCrafters, 5) do
            local gc = guildCrafters[i]
            local pSuffix = (gc.profName and gc.profName ~= "") and (" (" .. gc.profName .. ")") or ""
            gParts[#gParts + 1] = "|cff58a6ff" .. (gc.displayName or "?") .. "|r|cff9da7b5" .. pSuffix .. "|r"
        end
        if #guildCrafters > 5 then
            gParts[#gParts + 1] = "|cff9da7b5+" .. tostring(#guildCrafters - 5) .. "|r"
        end
        tooltip:AddLine("|cff58a6ff" .. L["In Guild"] .. ":|r " .. table.concat(gParts, ", "), 0.86, 0.93, 1.0, true)
    end

    if scrollKnown and #scrollKnown > 0 then
        local kParts = {}
        for i = 1, math.min(#scrollKnown, 5) do
            local kr = scrollKnown[i]
            local hex = Compat.ClassHex(kr.classFile)
            kParts[#kParts + 1] = hex .. (kr.displayName or "?") .. "|r"
        end
        tooltip:AddLine("|cff3fb950" .. L["Recipe already known by"] .. ":|r " .. table.concat(kParts, ", "), 0.72, 0.96, 0.78, true)
    end

    if scrollMissing and #scrollMissing > 0 then
        local mParts = {}
        for i = 1, math.min(#scrollMissing, 5) do
            local mr = scrollMissing[i]
            local hex = Compat.ClassHex(mr.classFile)
            local rankTxt = ((mr.rank or 0) > 0) and (" " .. tostring(mr.rank)) or ""
            local statusHint = mr.confirmedMissing
                and (" (" .. (mr.profName or "") .. rankTxt .. ")")
                or (" (" .. (mr.profName or "") .. " · " .. L["open window to verify"] .. ")")
            mParts[#mParts + 1] = hex .. (mr.displayName or "?") .. "|r|cff9da7b5" .. statusHint .. "|r"
        end
        tooltip:AddLine("|cffffd24d" .. L["Can still be learned by"] .. ":|r " .. table.concat(mParts, ", "), 1.0, 0.90, 0.55, true)
    end

    if isLegacyHook then
        pcall(tooltip.Show, tooltip)
    end
end

local function RegisterItemTooltipIntegration()
    if itemTooltipRegistered then return end
    itemTooltipRegistered = true

    local function ClearItemTip(tip)
        if tip then
            tip._scAltItemId = nil
        end
    end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tip and tip.HookScript then
            if tip:HasScript("OnTooltipCleared") then
                tip:HookScript("OnTooltipCleared", ClearItemTip)
            end
            if tip:HasScript("OnHide") then
                tip:HookScript("OnHide", ClearItemTip)
            end
        end
    end

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            AppendAltItemTooltip(tooltip, data, false)
        end)
    else
        for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tip and tip.HookScript and tip:HasScript("OnTooltipSetItem") then
                tip:HookScript("OnTooltipSetItem", function(t)
                    AppendAltItemTooltip(t, nil, true)
                end)
            end
        end
    end
end

local mailPickerBar, mailPickerBtn, mailOutboxBtn, mailQuickBtn, mailHelpBtn

local function SyncMailPickerBar(mailComposeFrame)
    mailComposeFrame = mailComposeFrame or _G["SendMailFrame"]
    local mailRoot = _G["MailFrame"]
    local mailAnchor = mailRoot or mailComposeFrame
    local s = ns.db and ns.db.settings
    local addonOff = (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
        or (Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("alts"))
    local pendingOutbox = (ns.Chat and ns.Chat.GetPendingMailOutbox) and ns.Chat:GetPendingMailOutbox() or {}
    local outboxCount = type(pendingOutbox) == "table" and #pendingOutbox or 0
    local pickerDisabled = (s and (s.embedCharacterWindow == false or s.embedMailPicker == false)) == true
    if addonOff or not (mailComposeFrame and mailAnchor) or (pickerDisabled and outboxCount == 0) then
        if mailPickerBar then mailPickerBar:Hide() end
        if mailOutboxBtn then mailOutboxBtn:Hide() end
        if mailPickerBtn then mailPickerBtn:Hide() end
        if mailQuickBtn then mailQuickBtn:Hide() end
        if mailHelpBtn then mailHelpBtn:Hide() end
        return nil
    end

    if not mailPickerBar then
        local bar = CreateFrame("Frame", "SocialCentralMailAltBar", mailComposeFrame, "BackdropTemplate")
        bar._scCompactTrim = true
        bar:EnableMouse(true)
        bar:SetClampedToScreen(true)
        local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints(bar)
        bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        bg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
        bar._solidOpaqueBg = bg
        if ns.Theme and ns.Theme.RegisterListener and not bar._scThemeReg then
            bar._scThemeReg = true
            ns.Theme:RegisterListener(function()
                if bar and bar:IsShown() then
                    SyncMailPickerBar(_G["SendMailFrame"])
                end
            end)
        end
        mailPickerBar = bar
    end
    if mailPickerBar.GetParent and mailPickerBar:GetParent() ~= mailComposeFrame then
        mailPickerBar:SetParent(mailComposeFrame)
    end

    local prevBarCtrl = nil
    if mailOutboxBtn then
        if outboxCount > 0 then
            if mailOutboxBtn.GetParent and mailOutboxBtn:GetParent() ~= mailPickerBar then
                mailOutboxBtn:SetParent(mailPickerBar)
            end
            if ns.Theme and ns.Theme.SetButtonText then
                ns.Theme:SetButtonText(mailOutboxBtn, string.format(L["Outbox (%d) v"], outboxCount))
            end
            if ns.Theme and ns.Theme.StyleButton then
                ns.Theme:StyleButton(mailOutboxBtn, "primary")
            end
            if ns.Theme and ns.Theme.AutoFitButton then
                ns.Theme:AutoFitButton(mailOutboxBtn, 78, 12, 160)
            end
            mailOutboxBtn:SetHeight(20)
            mailOutboxBtn:ClearAllPoints()
            mailOutboxBtn:SetPoint("LEFT", mailPickerBar, "LEFT", 5, 0)
            mailOutboxBtn:Show()
            prevBarCtrl = mailOutboxBtn
        else
            mailOutboxBtn:Hide()
        end
    end

    if mailPickerBtn and not pickerDisabled then
        if mailPickerBtn.GetParent and mailPickerBtn:GetParent() ~= mailPickerBar then
            mailPickerBtn:SetParent(mailPickerBar)
        end
        if ns.Theme and ns.Theme.StyleButton then
            ns.Theme:StyleButton(mailPickerBtn, "default")
        end
        if ns.Theme and ns.Theme.AutoFitButton then
            ns.Theme:AutoFitButton(mailPickerBtn, 68, 12, 130)
        end
        mailPickerBtn:SetHeight(20)
        mailPickerBtn:ClearAllPoints()
        if prevBarCtrl then
            mailPickerBtn:SetPoint("LEFT", prevBarCtrl, "RIGHT", 4, 0)
        else
            mailPickerBtn:SetPoint("LEFT", mailPickerBar, "LEFT", 5, 0)
        end
        mailPickerBtn:Show()
        prevBarCtrl = mailPickerBtn
        if not mailPickerBtn._scBarSyncHooked and mailPickerBtn.HookScript then
            mailPickerBtn._scBarSyncHooked = true
            mailPickerBtn:HookScript("OnShow", function()
                if mailPickerBar and not mailPickerBar._scSyncing then
                    SyncMailPickerBar(mailComposeFrame)
                end
            end)
        end
    elseif mailPickerBtn then
        mailPickerBtn:Hide()
    end

    if mailQuickBtn and not pickerDisabled then
        if mailQuickBtn.GetParent and mailQuickBtn:GetParent() ~= mailPickerBar then
            mailQuickBtn:SetParent(mailPickerBar)
        end
        if mailQuickBtn.RefreshTheme then
            mailQuickBtn:RefreshTheme()
        end
        mailQuickBtn:ClearAllPoints()
        if prevBarCtrl then
            mailQuickBtn:SetPoint("LEFT", prevBarCtrl, "RIGHT", 4, 0)
        else
            mailQuickBtn:SetPoint("LEFT", mailPickerBar, "LEFT", 5, 0)
        end
        mailQuickBtn:Show()
        prevBarCtrl = mailQuickBtn
    elseif mailQuickBtn then
        mailQuickBtn:Hide()
    end

    if not mailHelpBtn and ns.Theme and ns.Theme.CreateHelpButton then
        local hBtn = ns.Theme:CreateHelpButton(
            mailPickerBar,
            L["Official Mailbox (Alts & Outbox)"],
            L["Lists your saved characters for 1-click To: fill and, whenever offline letters are saved in your Outbox, lets you pre-fill To:, Subject, and Message in 1 click without sending automatically."],
            L["Click 'Outbox (N) v' to fill a saved offline letter or 'Alts v' to pick a saved alt on this world & faction, then review and click Blizzard's Send button."],
            18,
            {
                target = function()
                    return (mailPickerBar and mailPickerBar:IsShown() and mailPickerBar)
                        or (mailPickerBtn and mailPickerBtn:IsVisible() and mailPickerBtn)
                        or nil
                end,
            }
        )
        mailHelpBtn = hBtn
    elseif mailHelpBtn and ns.Theme and ns.Theme.SetHelpButtonInfo then
        ns.Theme:SetHelpButtonInfo(
            mailHelpBtn,
            L["Official Mailbox (Alts & Outbox)"],
            L["Lists your saved characters for 1-click To: fill and, whenever offline letters are saved in your Outbox, lets you pre-fill To:, Subject, and Message in 1 click without sending automatically."],
            L["Click 'Outbox (N) v' to fill a saved offline letter or 'Alts v' to pick a saved alt on this world & faction, then review and click Blizzard's Send button."]
        )
    end
    if mailHelpBtn then
        if mailHelpBtn.GetParent and mailHelpBtn:GetParent() ~= mailPickerBar then
            mailHelpBtn:SetParent(mailPickerBar)
        end
        mailHelpBtn:ClearAllPoints()
        if prevBarCtrl then
            mailHelpBtn:SetPoint("LEFT", prevBarCtrl, "RIGHT", 4, 0)
        else
            mailHelpBtn:SetPoint("LEFT", mailPickerBar, "LEFT", 5, 0)
        end
        if mailHelpBtn.RefreshTheme then
            mailHelpBtn:RefreshTheme()
        end
        mailHelpBtn:Show()
    end

    local pal = ns.Theme and ns.Theme.GetPalette and ns.Theme:GetPalette() or nil
    if ns.Theme and ns.Theme.ApplyBackdrop then
        ns.Theme:ApplyBackdrop(mailPickerBar, "window", pal)
    end
    if mailPickerBar._solidOpaqueBg then
        local cbg = (pal and (pal.surfaceBg or pal.windowBg)) or { 0.08, 0.075, 0.07 }
        mailPickerBar._solidOpaqueBg:SetVertexColor(cbg[1] or 0.08, cbg[2] or 0.075, cbg[3] or 0.07, 1.0)
    end
    if mailPickerBar.SetBackdropBorderColor and pal and not (ns.Theme and ns.Theme.IsBlizzard and ns.Theme:IsBlizzard(pal)) then
        local bc = pal.accentBorder or pal.surfaceBorder or { 0.55, 0.45, 0.25 }
        mailPickerBar:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.95)
    end

    local outW = (mailOutboxBtn and mailOutboxBtn:IsShown()) and ((mailOutboxBtn.GetWidth and mailOutboxBtn:GetWidth() or 78) + 4) or 0
    local btnW = (mailPickerBtn and mailPickerBtn:IsShown()) and (mailPickerBtn.GetWidth and mailPickerBtn:GetWidth() or 78) or 0
    local qW = (mailQuickBtn and mailQuickBtn:IsShown()) and ((mailQuickBtn.GetWidth and mailQuickBtn:GetWidth() or 20) + 4) or 0
    local hW = (mailHelpBtn and mailHelpBtn:IsShown()) and ((mailHelpBtn.GetWidth and mailHelpBtn:GetWidth() or 18) + 4) or 0
    mailPickerBar:SetSize(math.floor(outW + btnW + qW + hW + 10 + 0.5), 26)

    local strata = (mailAnchor.GetFrameStrata and mailAnchor:GetFrameStrata())
        or (mailComposeFrame.GetFrameStrata and mailComposeFrame:GetFrameStrata())
        or "MEDIUM"
    mailPickerBar:SetFrameStrata(strata)
    local nsLvl = (mailRoot and mailRoot.NineSlice and mailRoot.NineSlice.GetFrameLevel and mailRoot.NineSlice:GetFrameLevel()) or 0
    local barLvl = math.min(9500, math.max(16, (mailComposeFrame:GetFrameLevel() or 1) + 14, (mailAnchor:GetFrameLevel() or 1) + 14, (nsLvl > 0) and (nsLvl + 14) or 0))
    mailPickerBar:SetFrameLevel(barLvl)
    if mailOutboxBtn and mailOutboxBtn.SetFrameLevel then mailOutboxBtn:SetFrameLevel(barLvl + 2) end
    if mailPickerBtn and mailPickerBtn.SetFrameLevel then mailPickerBtn:SetFrameLevel(barLvl + 2) end
    if mailQuickBtn and mailQuickBtn.SetFrameLevel then mailQuickBtn:SetFrameLevel(barLvl + 3) end
    if mailHelpBtn and mailHelpBtn.SetFrameLevel then mailHelpBtn:SetFrameLevel(barLvl + 3) end

    mailPickerBar:ClearAllPoints()
    mailPickerBar:SetPoint("BOTTOMRIGHT", mailAnchor, "TOPRIGHT", -6, 2)
    mailPickerBar._scSyncing = true
    mailPickerBar:Show()
    mailPickerBar._scSyncing = nil
    return mailPickerBar
end

local function EnsureMailRecipientPicker()
    local mailComposeFrame = _G["SendMailFrame"]
    local recipientInput = _G["SendMailNameEditBox"]
    if not (mailComposeFrame and recipientInput) then return end
    local sCheck = ns.db and ns.db.settings
    local altsAddonOff = Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("alts")
    local pickerDisabled = altsAddonOff or ((sCheck and (sCheck.embedCharacterWindow == false or sCheck.embedMailPicker == false)) == true)
    local pendingCheck = (not altsAddonOff) and (ns.Chat and ns.Chat.GetPendingMailOutbox) and ns.Chat:GetPendingMailOutbox() or {}
    if pickerDisabled and #pendingCheck == 0 then
        if mailPickerBar then mailPickerBar:Hide() end
        if mailOutboxBtn then mailOutboxBtn:Hide() end
        if mailPickerBtn then mailPickerBtn:Hide() end
        if mailQuickBtn then mailQuickBtn:Hide() end
        return
    end
    if not mailOutboxBtn and ns.Theme and ns.Theme.CreateButton then
        local oBtn = ns.Theme:CreateButton(mailComposeFrame, 84, 20, string.format(L["Outbox (%d) v"], 0), "primary")
        oBtn:HookScript("OnEnter", function(selfBtn)
            if not GameTooltip then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Queued Offline Mail Outbox"], 1, 0.88, 0.35, true)
            GameTooltip:AddLine(L["Pick a saved offline message below to pre-fill To:, Subject, and Message in 1 click. Nothing is sent until you click Send."], 0.85, 0.88, 0.94, true)
            GameTooltip:Show()
        end)
        oBtn:HookScript("OnLeave", function(selfBtn)
            if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
        end)
        oBtn:SetScript("OnClick", function(selfBtn)
            if InCombatLockdown and InCombatLockdown() then return end
            local list = (ns.Chat and ns.Chat.GetPendingMailOutbox) and ns.Chat:GetPendingMailOutbox() or {}
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                    root:CreateTitle(L["Queued Offline Mail Outbox"])
                    if #list == 0 then
                        root:CreateTitle("|cff8d98a6" .. L["No queued offline messages."] .. "|r")
                        return
                    end
                    for _, item in ipairs(list) do
                        local rec = item
                        local snippet = tostring(rec.body or ""):gsub("[\r\n]+", " ")
                        if #snippet > 28 then
                            snippet = snippet:sub(1, 28) .. "..."
                        end
                        local lbl = "|cffffd24d" .. tostring(rec.targetDisplay or "?") .. "|r · |cffc6ceda" .. snippet .. "|r"
                        local entryBtn = root:CreateButton(lbl, function()
                            if recipientInput and recipientInput.SetText and rec.targetDisplay then
                                recipientInput:SetText(rec.targetDisplay)
                            end
                            local subjBox = _G["SendMailSubjectEditBox"]
                            if subjBox and subjBox.SetText then
                                subjBox:SetText(tostring(rec.subject or L["Offline Message"]))
                            end
                            local bodyBox = _G["SendMailBodyEditBox"]
                            if bodyBox and bodyBox.SetText then
                                bodyBox:SetText(tostring(rec.body or ""))
                                if bodyBox.SetFocus then
                                    pcall(bodyBox.SetFocus, bodyBox)
                                end
                            elseif subjBox and subjBox.SetFocus then
                                pcall(subjBox.SetFocus, subjBox)
                            end
                            if ns.Chat and ns.Chat.ArmOutboxMailSelection then
                                ns.Chat:ArmOutboxMailSelection(rec)
                            end
                        end)
                        if entryBtn then
                            entryBtn:CreateButton(L["Fill Send Mail Form"], function()
                                if recipientInput and recipientInput.SetText and rec.targetDisplay then
                                    recipientInput:SetText(rec.targetDisplay)
                                end
                                local subjBox = _G["SendMailSubjectEditBox"]
                                if subjBox and subjBox.SetText then
                                    subjBox:SetText(tostring(rec.subject or L["Offline Message"]))
                                end
                                local bodyBox = _G["SendMailBodyEditBox"]
                                if bodyBox and bodyBox.SetText then
                                    bodyBox:SetText(tostring(rec.body or ""))
                                end
                                if ns.Chat and ns.Chat.ArmOutboxMailSelection then
                                    ns.Chat:ArmOutboxMailSelection(rec)
                                end
                            end)
                            entryBtn:CreateButton("|cfff54747" .. L["Remove from Outbox"] .. "|r", function()
                                if ns.Chat and ns.Chat.RemoveQueuedMail then
                                    ns.Chat:RemoveQueuedMail(rec.id)
                                end
                            end)
                        end
                    end
                    root:CreateDivider()
                    root:CreateButton("|cfff54747" .. L["Clear Outbox"] .. "|r", function()
                        if ns.Chat and ns.Chat.ClearPendingMailOutbox then
                            ns.Chat:ClearPendingMailOutbox()
                        end
                    end)
                    if ns.Theme and ns.Theme.AttachMenuElevationToRoot then
                        ns.Theme:AttachMenuElevationToRoot(root, mailPickerBar or selfBtn)
                    end
                end)
            end
        end)
        oBtn:Hide()
        mailOutboxBtn = oBtn
    end
    if not mailPickerBtn and ns.Theme and ns.Theme.CreateButton then
        local btn = ns.Theme:CreateButton(mailComposeFrame, 78, 20, L["Alts"] .. " v", "default")
        local mailRoot = _G["MailFrame"]
        local nsLvl = (mailRoot and mailRoot.NineSlice and mailRoot.NineSlice.GetFrameLevel and mailRoot.NineSlice:GetFrameLevel()) or 0
        local baseLvl = math.max(10, (mailComposeFrame:GetFrameLevel() or 1) + 12, (nsLvl > 0) and (nsLvl + 12) or 0)
        btn:SetFrameLevel(math.min(9500, baseLvl))
        btn:SetPoint("BOTTOMRIGHT", mailRoot or mailComposeFrame, "TOPRIGHT", -32, 4)
        btn:HookScript("OnEnter", function(selfBtn)
            if not GameTooltip then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Quick Select Alt Recipient"], 1, 0.88, 0.35, true)
            GameTooltip:AddLine(L["Pick one of your saved characters on this world & faction to fill the recipient field in 1 click."], 0.85, 0.88, 0.94, true)
            GameTooltip:Show()
        end)
        btn:HookScript("OnLeave", function(selfBtn)
            if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
        end)
        btn:SetScript("OnClick", function(selfBtn)
            if InCombatLockdown and InCombatLockdown() then return end
            local myKey = CurrentAltKey()
            local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
            local rawAlts = (ns.Store and ns.Store.GetAltsList) and ns.Store:GetAltsList("pool") or {}
            local candidates = {}
            for _, alt in ipairs(rawAlts) do
                if type(alt) == "table" and alt.key ~= myKey and (not myFac or not alt.faction or alt.faction == myFac) then
                    candidates[#candidates + 1] = alt
                end
            end
            table.sort(candidates, function(a, b)
                local na, nb = (a.fullName or a.name or ""):lower(), (b.fullName or b.name or ""):lower()
                if na ~= nb then return na < nb end
                return tostring(a.key or "") < tostring(b.key or "")
            end)
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                    root:CreateTitle(L["My Alts"])
                    if #candidates == 0 then
                        root:CreateTitle("|cff8d98a6" .. L["No other saved characters on this world & faction."] .. "|r")
                        return
                    end
                    for _, alt in ipairs(candidates) do
                        local targetName = alt.fullName or alt.name or ""
                        local hex = Compat.ClassHex(alt.classFile)
                        local mailTag = alt.hasMail and (" |cffffd24d[" .. L["Mailbox"] .. "]|r") or ""
                        local lvlTxt = L["Lv %d"]:format(tonumber(alt.level) or 0)
                        local lbl = ("%s%s|r |cffc6ceda(%s)|r%s"):format(hex, targetName, lvlTxt, mailTag)
                        root:CreateButton(lbl, function()
                            if recipientInput and recipientInput.SetText and targetName ~= "" then
                                recipientInput:SetText(targetName)
                                local subjBox = _G["SendMailSubjectEditBox"]
                                if subjBox and subjBox.SetFocus then
                                    pcall(subjBox.SetFocus, subjBox)
                                elseif recipientInput.ClearFocus then
                                    pcall(recipientInput.ClearFocus, recipientInput)
                                end
                            end
                        end)
                    end
                end)
            end
        end)
        mailPickerBtn = btn
    end
    if not mailQuickBtn and mailPickerBtn and ns.Theme and ns.Theme.CreateOfficialQuickButton then
        local qBtn = ns.Theme:CreateOfficialQuickButton(mailComposeFrame, {
            name = "SocialCentralMailQuickBtn",
            size = 20,
            title = L["Official Mailbox (Alts)"],
            tooltipAnchor = "ANCHOR_TOP",
            getStatusState = function()
                local curS = ns.db and ns.db.settings
                if curS and (curS.embedCharacterWindow == false or curS.embedMailPicker == false) then
                    return "off"
                end
                return "active"
            end,
            getTooltipLines = function()
                return {
                    L["Quick Select Alt Recipient attached to Blizzard's Mailbox."],
                }
            end,
            buildMenu = function(root)
                root:CreateTitle("SocialCentral — " .. L["Official Mailbox (Alts)"])
                root:CreateButton(L["Disable in this window"], function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.embedMailPicker = false
                    end
                    Alts:MarkMailPickerPromptAnswered()
                    EnsureMailRecipientPicker()
                    ns:Emit("SETTINGS_UPDATED")
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    if ns.BuildSettingsLink then
                        ns:Print("%s %s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("overview", "windows"))
                    else
                        ns:Print("%s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."])
                    end
                    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                        ns.Theme:NotifyElementHiddenByChromie({
                            key = "hidden_mail_alts",
                            title = L["Official Mailbox (Alts)"],
                            silentRepeatNotice = true,
                            howText = L["To show the 'Alts v' recipient selector above the Mail window again anytime, open Settings -> Summary & Windows (or type /sc)."],
                            settingsTab = "overview",
                            settingsSection = "windows",
                            isStillHidden = function()
                                return ns.db and ns.db.settings and ns.db.settings.embedMailPicker == false
                            end,
                            onReenable = function()
                                if ns.db and ns.db.settings then
                                    ns.db.settings.embedMailPicker = true
                                end
                                EnsureMailRecipientPicker()
                                ns:Emit("SETTINGS_UPDATED")
                                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                            end,
                        })
                    end
                end)
                root:CreateButton(L["Settings"], function()
                    if ns.Settings and ns.Settings.Open then ns.Settings:Open("overview", "windows") end
                end)
            end,
        })
        mailQuickBtn = qBtn
    end
    SyncMailPickerBar(mailComposeFrame)
    if mailComposeFrame.HookScript and not mailComposeFrame._scMailPickerPromptHooked then
        mailComposeFrame._scMailPickerPromptHooked = true
        local sendBtn = _G["SendMailMailButton"]
        if sendBtn and sendBtn.HookScript and not sendBtn._scOutboxHooked then
            sendBtn._scOutboxHooked = true
            sendBtn:HookScript("OnClick", function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                if ns.Chat and ns.Chat.RecordOutboxMailSubmit then
                    local rawTo = recipientInput and recipientInput.GetText and recipientInput:GetText() or ""
                    local subjBox = _G["SendMailSubjectEditBox"]
                    local bodyBox = _G["SendMailBodyEditBox"]
                    local rawSubj = subjBox and subjBox.GetText and subjBox:GetText() or ""
                    local rawBody = bodyBox and bodyBox.GetText and bodyBox:GetText() or ""
                    local toTxt = (Safe and Safe.String and Safe.String(rawTo)) or ""
                    local subjTxt = (Safe and Safe.String and Safe.String(rawSubj)) or ""
                    local bodyTxt = (Safe and Safe.String and Safe.String(rawBody)) or ""
                    ns.Chat:RecordOutboxMailSubmit(toTxt, subjTxt, bodyTxt)
                end
            end)
        end
        mailComposeFrame:HookScript("OnShow", function()
            SyncMailPickerBar(mailComposeFrame)
            Alts:MaybeShowMailPickerPrompt()
        end)
        mailComposeFrame:HookScript("OnHide", function()
            if ns.Theme and ns.Theme.DismissNpcGuideSilently then
                ns.Theme:DismissNpcGuideSilently("mail_picker_prompt")
            end
        end)
    end
    if mailComposeFrame.IsVisible and mailComposeFrame:IsVisible() then
        Alts:MaybeShowMailPickerPrompt()
    end
end

function Alts:MarkMailPickerPromptAnswered()
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("mailPickerPromptAnswered", true)
    elseif ns.db and ns.db.settings then
        ns.db.settings.mailPickerPromptAnswered = true
    end
    if ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("mail_picker_prompt")
    end
end

function Alts:MaybeShowMailPickerPrompt()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local Theme = ns.Theme
    if Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
        return
    end
    local s = ns.db and ns.db.settings
    if not s or s.embedCharacterWindow == false or s.embedMailPicker == false then
        return
    end
    local answered = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("mailPickerPromptAnswered"))
        or (s.mailPickerPromptAnswered == true)
    if answered then
        return
    end
    local sendFrame = _G["SendMailFrame"]
    if not (sendFrame and sendFrame.IsVisible and sendFrame:IsVisible() and mailPickerBtn and mailPickerBtn.IsVisible and mailPickerBtn:IsVisible()) then
        return
    end
    if not (Theme and Theme.QueueNpcIntervention) then
        return
    end
    local decided = false
    Theme:QueueNpcIntervention({
        key = "mail_picker_prompt",
        title = L["Official Mailbox (Alts)"],
        skipLabel = L["Hide in Mailbox"],
        doneLabel = L["Keep Alts Picker"],
        showSkipOnLast = true,
        dropIfHiddenInQueue = true,
        defaultTarget = function()
            return (mailPickerBar and mailPickerBar:IsVisible() and mailPickerBar)
                or ((mailPickerBtn and mailPickerBtn:IsVisible()) and mailPickerBtn)
                or nil
        end,
        isStillValid = function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return false
            end
            if ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll() then
                return false
            end
            local curS = ns.db and ns.db.settings
            local done = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("mailPickerPromptAnswered"))
                or (curS and curS.mailPickerPromptAnswered == true)
            return (not done) and (not curS or (curS.embedCharacterWindow ~= false and curS.embedMailPicker ~= false))
        end,
        isAnchorVisible = function()
            return ((mailPickerBar and mailPickerBar.IsVisible and mailPickerBar:IsVisible())
                or (mailPickerBtn and mailPickerBtn.IsVisible and mailPickerBtn:IsVisible())) == true
        end,
        steps = {
            {
                title = L["Official Mailbox (Alts)"],
                tag = "|cff6b3b09" .. L["Quick Select Alt Recipient"] .. "|r",
                text = L["Click the 'Alts v' button here to fill in any of your saved characters on this world and faction in 1 click.\n|cff5c4a35Change anytime via the [SC] button here or Settings -> Summary & Windows.|r"],
                target = function()
                    return (mailPickerBar and mailPickerBar:IsVisible() and mailPickerBar)
                        or ((mailPickerBtn and mailPickerBtn:IsVisible()) and mailPickerBtn)
                        or nil
                end,
            },
        },
        detailSteps = {
            {
                title = L["1-Click Same-Faction Alts"],
                tag = "|cff1d4ed8" .. L["Mailbox Helper"] .. "|r",
                text = L["Lists your saved characters from the same world and compatible faction, showing class color, level, and a [Mailbox] tag whenever an alt already has pending mail waiting."],
                target = function()
                    return (mailPickerBar and mailPickerBar:IsVisible() and mailPickerBar)
                        or ((mailPickerBtn and mailPickerBtn:IsVisible()) and mailPickerBtn)
                        or nil
                end,
            },
            {
                title = L["Safe Addressing & Quick Focus"],
                tag = "|cff15803d" .. L["Controls & Toggle"] .. "|r",
                text = L["Selecting an alt fills the exact full character name into To: (preventing typos) and moves focus straight to Subject. Use the [SC] button beside it anytime to hide this helper just in Mail."],
                target = function()
                    return (mailPickerBar and mailPickerBar:IsVisible() and mailPickerBar)
                        or ((mailPickerBtn and mailPickerBtn:IsVisible()) and mailPickerBtn)
                        or nil
                end,
            },
        },
        onSkip = function()
            decided = true
            if ns.db and ns.db.settings then
                ns.db.settings.embedMailPicker = false
            end
            Alts:MarkMailPickerPromptAnswered()
            EnsureMailRecipientPicker()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onComplete = function()
            decided = true
            if ns.db and ns.db.settings then
                ns.db.settings.embedMailPicker = true
            end
            Alts:MarkMailPickerPromptAnswered()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onClose = function()
            if not decided then
                Alts:MarkMailPickerPromptAnswered()
            end
        end,
    })
end

function Alts:RemoveAlt(altKey)
    if not (ns.db and ns.db.alts and altKey) then return false end
    if altKey == CurrentAltKey() then
        ns:Print("%s", L["Cannot remove the currently logged-in character."])
        return false
    end
    if ns.db.alts[altKey] then
        ns.db.alts[altKey] = nil
        if self._altBuckets then
            self._altBuckets[altKey] = nil
        end
        self.itemIndex = nil
        self._recipeSeq = (self._recipeSeq or 0) + 1
        self._recipeIndexCache = nil
        ns:Emit("ALTS_UPDATED")
        return true
    end
    return false
end

function Alts:SetAltDeleted(altKey, isDeleted, source)
    if not (ns.db and ns.db.alts and altKey) then return false end
    local wantDeleted = (isDeleted == true)
    if wantDeleted and altKey == CurrentAltKey() then
        return false
    end
    local rec = ns.db.alts[altKey]
    if type(rec) ~= "table" then return false end

    if wantDeleted then
        local srcTag = source or "manual"
        if rec.deleted == true and rec.deletedSource == srcTag then
            return false
        end
        rec.deleted = true
        rec.deletedAt = rec.deletedAt or time()
        rec.deletedSource = srcTag
    else
        if not rec.deleted then
            return false
        end
        rec.deleted = nil
        rec.deletedAt = nil
        rec.deletedSource = nil
    end

    self.itemIndex = nil
    self._itemIndexBuilt = false
    self._recipeSeq = (self._recipeSeq or 0) + 1
    self._recipeIndexCache = nil
    ns:Emit("ALTS_UPDATED")
    return true
end

local function NormalizeAutoCompleteEntryName(rawName)
    local clean = Safe.String(rawName)
    if not clean or clean == "" then return nil end
    clean = clean:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    clean = clean:gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then return nil end
    if Compat and Compat.ParseCharacterFields then
        local lKey, _, _, sName = Compat.ParseCharacterFields(clean)
        if lKey and sName and sName ~= "" then
            return lKey
        end
        if lKey then
            return lKey
        end
    end
    local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
    return lowerFn(clean:gsub("%s+", "-"))
end

local function ExtractAltProbeInfo(alt)
    if type(alt) ~= "table" then return nil end
    local rawFull = (type(alt.fullName) == "string" and alt.fullName ~= "") and alt.fullName or alt.name
    if type(rawFull) ~= "string" or rawFull == "" then return nil end
    local lKey, fName, _, sName = nil, nil, nil, nil
    if Compat and Compat.ParseCharacterFields then
        lKey, fName, _, sName = Compat.ParseCharacterFields(rawFull)
        if (not sName or sName == "") and type(alt.surname) == "string" and alt.surname ~= "" then
            local fFallback = (type(alt.firstName) == "string" and alt.firstName ~= "") and alt.firstName or alt.name
            if type(fFallback) == "string" and fFallback ~= "" then
                lKey, fName, _, sName = Compat.ParseCharacterFields(fFallback .. " " .. alt.surname)
                rawFull = fFallback .. " " .. alt.surname
            end
        end
    end
    -- Guard: only auto-verify characters whose complete "FirstName Surname" identity is known.
    if not (lKey and fName and fName ~= "" and sName and sName ~= "") then
        return nil
    end
    return {
        lookupKey = lKey,
        firstName = fName,
        fullName = fName .. " " .. sName,
    }
end

local function ExtractAutoCompleteHits(entries, allowedPriorities, hits)
    if type(entries) ~= "table" then return 0 end
    local rawCount = #entries
    for i = 1, rawCount do
        local item = entries[i]
        local itemType = type(item)
        if itemType == "table" then
            local priOk = true
            if allowedPriorities then
                local pri = Safe.Number(item.priority)
                priOk = (pri ~= nil and allowedPriorities[pri] == true)
            end
            if priOk then
                local norm = NormalizeAutoCompleteEntryName(item.name or item.characterName)
                if norm then
                    hits[norm] = true
                end
            end
        elseif itemType == "string" and not allowedPriorities then
            local norm = NormalizeAutoCompleteEntryName(item)
            if norm then
                hits[norm] = true
            end
        end
    end
    return rawCount
end

local function QueryNativeAutoComplete(queryText, includeFlags, excludeFlags, maxResults, allowedPriorities)
    local q = Safe.String(queryText)
    if not q or #q < 2 then return nil, false end

    local cap = maxResults or 50
    local hits = {}
    local anySuccess = false
    local anyTrunc = false

    local cursors = { #q }
    local uLenFn = _G and _G.strlenutf8
    if type(uLenFn) == "function" then
        local uLen = Safe.Number(Safe.Call(uLenFn, q))
        if uLen and uLen > 0 and uLen ~= #q then
            cursors[#cursors + 1] = uLen
        end
    end

    -- 1. Forever 16001 native C_AutoComplete API:
    --    C_AutoComplete.GetAutoCompleteResults(name, numResults, cursorPosition, allowFullMatch, includeFlags, excludeFlags)
    local cAuto = _G and _G.C_AutoComplete
    local cFn = cAuto and cAuto.GetAutoCompleteResults
    if type(cFn) == "function" then
        for _, curPos in ipairs(cursors) do
            local okC, resC = pcall(cFn, q, cap, curPos, true, includeFlags, excludeFlags)
            if okC and type(resC) == "table" then
                anySuccess = true
                local cnt = ExtractAutoCompleteHits(resC, allowedPriorities, hits)
                if cnt >= cap then
                    anyTrunc = true
                end
                if cnt > 0 then
                    return hits, anyTrunc
                end
            end
        end
    end

    -- 2. Legacy/wrapper global GetAutoCompleteResults fallbacks (Modern 5-arg wrapper order first, then Classic order, including vararg string returns).
    local gFn = _G and _G.GetAutoCompleteResults
    if type(gFn) == "function" then
        local function CollectPackedAutoComplete(packed)
            if not (type(packed) == "table" and packed[1] == true and #packed >= 2) then
                return false, false
            end
            if type(packed[2]) == "table" then
                local cnt = ExtractAutoCompleteHits(packed[2], allowedPriorities, hits)
                return true, (cnt > 0), (cnt >= cap)
            end
            if not allowedPriorities then
                local added = false
                for i = 2, #packed do
                    local norm = NormalizeAutoCompleteEntryName(packed[i])
                    if norm then
                        hits[norm] = true
                        added = true
                    end
                end
                return true, added, ((#packed - 1) >= cap)
            end
            return true, false, false
        end

        for _, curPos in ipairs(cursors) do
            local okPack, hadHit, hitTrunc = CollectPackedAutoComplete({ pcall(gFn, q, includeFlags, excludeFlags, cap, curPos) })
            if okPack then
                anySuccess = true
                if hitTrunc then anyTrunc = true end
                if hadHit then return hits, anyTrunc end
            end
            local okLegacy, hadLegacyHit, legacyTrunc = CollectPackedAutoComplete({ pcall(gFn, q, curPos, includeFlags, excludeFlags, cap) })
            if okLegacy then
                anySuccess = true
                if legacyTrunc then anyTrunc = true end
                if hadLegacyHit then return hits, anyTrunc end
            end
        end
    end

    if anySuccess then
        return hits, anyTrunc
    end
    return nil, false
end

--- Verify same-faction saved alts against native Blizzard AccountCharacter autocomplete (Forever 16001).
--- Fails closed unless at least one canary account character match confirms the API cache is populated.
function Alts:VerifyAccountAltsExistence(opts)
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then return false, "demo" end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return false, "disabled" end
    if not (ns.db and ns.db.alts) then return false, "no_db" end

    local cAuto = _G and _G.C_AutoComplete
    local hasApi = (type(cAuto and cAuto.GetAutoCompleteResults) == "function")
        or (type(_G and _G.GetAutoCompleteResults) == "function")
    if not hasApi then
        return false, "no_api"
    end

    local force = type(opts) == "table" and opts.force == true
    local verbose = type(opts) == "table" and opts.verbose == true
    local nowMono = (GetTime and GetTime()) or 0
    local minGap = force and 0 or 30
    if self._lastAccountVerifyAt and (nowMono - self._lastAccountVerifyAt) < minGap then
        return false, "throttled"
    end

    -- Confirmed Forever 16001 rule: restrict automatic detection strictly to same-faction alts.
    local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    if myFac ~= "Alliance" and myFac ~= "Horde" then
        if verbose then
            ns:Print("%s", L["Alts: Unable to determine your current faction."])
        end
        return false, "unknown_faction"
    end

    local acctFlag = Enum and Enum.AutoCompleteEntryFlag and Safe.Number(Enum.AutoCompleteEntryFlag.AccountCharacter)
    if not (acctFlag and acctFlag > 0) then
        acctFlag = Safe.Number(_G.AUTO_COMPLETE_ACCOUNT_CHARACTER)
    end
    local noneFlag = (Enum and Enum.AutoCompleteEntryFlag and Safe.Number(Enum.AutoCompleteEntryFlag.None)) or 0
    local acctPriSet = nil
    if Enum and Enum.AutoCompletePriority then
        local p1 = Safe.Number(Enum.AutoCompletePriority.AccountCharacter)
        local p2 = Safe.Number(Enum.AutoCompletePriority.AccountCharacterSameRealm)
        if p1 or p2 then
            acctPriSet = {}
            if p1 then acctPriSet[p1] = true end
            if p2 then acctPriSet[p2] = true end
        end
    end
    local mailParams = (_G.AUTOCOMPLETE_LIST and _G.AUTOCOMPLETE_LIST.MAIL)
        or (_G.SendMailNameEditBox and _G.SendMailNameEditBox.autoCompleteParams)
    local mailInclude = mailParams and Safe.Number(mailParams.include) or nil

    local modes = {}
    if acctFlag and acctFlag > 0 then
        modes[#modes + 1] = {
            include = acctFlag,
            exclude = noneFlag,
            allowSelfCanary = true,
            allowIsRecognized = true,
            requireNonGuildHit = false,
            priorities = nil,
        }
        if acctFlag < 16 and _G.bit and _G.bit.lshift then
            local shifted = Safe.Number(Safe.Call(_G.bit.lshift, 1, acctFlag))
            if shifted and shifted > 0 and shifted ~= acctFlag then
                modes[#modes + 1] = {
                    include = shifted,
                    exclude = noneFlag,
                    allowSelfCanary = true,
                    allowIsRecognized = true,
                    requireNonGuildHit = false,
                    priorities = nil,
                }
            end
        end
    end
    if mailInclude and mailInclude > 0 and acctPriSet then
        modes[#modes + 1] = {
            include = mailInclude,
            exclude = noneFlag,
            allowSelfCanary = true,
            allowIsRecognized = false,
            requireNonGuildHit = false,
            priorities = acctPriSet,
        }
    end
    if mailInclude and mailInclude > 0 then
        modes[#modes + 1] = {
            include = mailInclude,
            exclude = noneFlag,
            allowSelfCanary = false,
            allowIsRecognized = false,
            requireNonGuildHit = true,
            priorities = nil,
        }
    end
    if #modes == 0 then
        if verbose then
            ns:Print("%s", L["Alts: Could not verify account characters right now. Try again after opening Mail."])
        end
        return false, "unsupported_flags"
    end

    local curKey = CurrentAltKey()
    local curGuild = Safe.String(Safe.Call(GetGuildInfo, "player"))
    local curRec = curKey and ns.db.alts[curKey] or nil
    local curProbe = ExtractAltProbeInfo(curRec)
    if not curProbe then
        local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName(curRec and curRec.fullName or nil) or nil
        local myFull = (resolvedSelf and resolvedSelf.fullName)
            or Safe.String(Safe.Call(UnitName, "player"))
        curProbe = ExtractAltProbeInfo({ fullName = myFull, name = myFull })
    end

    local candidates = {}
    for key, rec in pairs(ns.db.alts) do
        if type(rec) == "table" and key ~= curKey and rec.faction == myFac then
            local probe = ExtractAltProbeInfo(rec)
            if probe then
                candidates[#candidates + 1] = {
                    key = key,
                    rec = rec,
                    probe = probe,
                    isNonGuild = (not curGuild or curGuild == "" or not rec.guild or rec.guild ~= curGuild),
                }
            end
        end
    end
    if #candidates == 0 then
        self._lastAccountVerifyAt = nowMono
        if verbose then
            ns:Print(L["Alts: All %d same-faction characters verified active on this account."], 0)
        end
        return false, "no_candidates"
    end

    local recFn = cAuto and cAuto.IsRecognizedName
    local function ProbeInMode(probe, mode, firstQueryCache, fullQueryCache)
        local fLow = (Compat.LowerUtf8 and Compat.LowerUtf8(probe.firstName)) or probe.firstName:lower()
        local cachedFirst = firstQueryCache[fLow]
        local hits, trunc = nil, false
        if cachedFirst == nil then
            hits, trunc = QueryNativeAutoComplete(probe.firstName, mode.include, mode.exclude, 50, mode.priorities)
            firstQueryCache[fLow] = { hits = hits or false, trunc = trunc == true }
        else
            trunc = cachedFirst.trunc == true
            hits = cachedFirst.hits or nil
        end
        if hits and hits[probe.lookupKey] then
            return true
        end
        if probe.fullName ~= probe.firstName and (trunc or (hits and not hits[probe.lookupKey]) or not hits) then
            local fullLow = (Compat.LowerUtf8 and Compat.LowerUtf8(probe.fullName)) or probe.fullName:lower()
            local fHits = fullQueryCache[fullLow]
            if fHits == nil then
                local qRes = QueryNativeAutoComplete(probe.fullName, mode.include, mode.exclude, 50, mode.priorities)
                fHits = qRes or false
                fullQueryCache[fullLow] = fHits
            end
            if fHits and fHits[probe.lookupKey] then
                return true
            end
        end
        if mode.allowIsRecognized and type(recFn) == "function" then
            local okR, isRec = pcall(recFn, probe.fullName, mode.include, mode.exclude)
            if okR and Safe.Value(isRec) == true then
                return true
            end
        end
        return false
    end

    local chosenMatched, chosenMissing
    for _, mode in ipairs(modes) do
        local firstCache, fullCache = {}, {}
        local selfConfirmed = (mode.allowSelfCanary and curProbe ~= nil and ProbeInMode(curProbe, mode, firstCache, fullCache)) or false
        local livingHits = 0
        local nonGuildHits = 0
        local matchedMap = {}
        local missingList = {}

        for _, cand in ipairs(candidates) do
            if ProbeInMode(cand.probe, mode, firstCache, fullCache) then
                livingHits = livingHits + 1
                if cand.isNonGuild then
                    nonGuildHits = nonGuildHits + 1
                end
                matchedMap[cand.key] = true
            else
                missingList[#missingList + 1] = cand
            end
        end

        local canaryOk = false
        if mode.requireNonGuildHit then
            canaryOk = (nonGuildHits >= 1)
        else
            canaryOk = (selfConfirmed or livingHits >= 1)
        end
        if canaryOk then
            chosenMatched = matchedMap
            chosenMissing = missingList
            break
        end
    end

    self._lastAccountVerifyAt = nowMono
    if not chosenMatched then
        if type(opts) == "table" and opts.retryIfEmpty and not self._verifyRetryScheduled and C_Timer and C_Timer.After then
            self._verifyRetryScheduled = true
            C_Timer.After(5.0, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                Alts:VerifyAccountAltsExistence({ force = true })
            end)
        end
        if verbose then
            ns:Print("%s", L["Alts: Could not verify account characters right now. Try again after opening Mail."])
        end
        return false, "no_canary_hits"
    end

    local nowTs = time()
    local changed = false
    local newlyDeleted = {}
    local newlyRestored = {}
    for _, cand in ipairs(candidates) do
        local rec = cand.rec
        if chosenMatched[cand.key] and rec.deleted == true and rec.deletedSource == "autocomplete" then
            rec.deleted = nil
            rec.deletedAt = nil
            rec.deletedSource = nil
            changed = true
            newlyRestored[#newlyRestored + 1] = (rec.fullName or rec.name or cand.key)
        end
    end
    for _, cand in ipairs(chosenMissing) do
        local rec = cand.rec
        if not rec.deleted then
            rec.deleted = true
            rec.deletedAt = nowTs
            rec.deletedSource = "autocomplete"
            changed = true
            newlyDeleted[#newlyDeleted + 1] = (rec.fullName or rec.name or cand.key)
        end
    end

    if changed then
        self.itemIndex = nil
        self._itemIndexBuilt = false
        self._recipeSeq = (self._recipeSeq or 0) + 1
        self._recipeIndexCache = nil
        ns:Emit("ALTS_UPDATED")
        if #newlyDeleted > 0 then
            table.sort(newlyDeleted)
            ns:Print(string.format(L["Alts: Character(s) marked as deleted (no longer found on this account): %s."], table.concat(newlyDeleted, ", ")))
        end
        if #newlyRestored > 0 and verbose then
            table.sort(newlyRestored)
            ns:Print(string.format(L["Alts: Character(s) confirmed active and restored: %s."], table.concat(newlyRestored, ", ")))
        end
    elseif verbose then
        ns:Print(L["Alts: All %d same-faction characters verified active on this account."], #candidates)
    end
    return true, #newlyDeleted
end

function Alts:Init()
    local altsModOn = (not Compat or not Compat.IsAddonModuleLoaded) or Compat.IsAddonModuleLoaded("alts")
    local mainWinOn = (Compat and Compat.IsMainWindowEnabled) and Compat.IsMainWindowEnabled() or false
    if (not altsModOn) and (not mainWinOn) then
        return
    end
    if altsModOn then
        RegisterItemTooltipIntegration()
    end
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return
        end
        if altsModOn and ns.db and ns.db.settings and ns.db.settings.embedCharacterWindow == false then
            return
        end
        local curKey = CurrentAltKey()
        if ns.db and ns.db.alts and curKey and not ns.db.alts[curKey] then
            self:Snapshot(false)
        else
            self:QueueSnapshot(false, 1.5)
        end
        if not self._compactedSavedOnce and C_Timer and C_Timer.After then
            self._compactedSavedOnce = true
            C_Timer.After(2.5, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                Alts:CompactSavedAlts()
            end)
        end
        if RequestRaidInfo and not self._raidInfoRequested and C_Timer and C_Timer.After then
            self._raidInfoRequested = true
            C_Timer.After(3.0, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                pcall(RequestRaidInfo)
            end)
        end
        if not self._accountVerifyScheduled and C_Timer and C_Timer.After then
            self._accountVerifyScheduled = true
            C_Timer.After(5.0, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                Alts:VerifyAccountAltsExistence({ retryIfEmpty = true })
            end)
        end
        if not self._mailExpiryWarned and C_Timer and C_Timer.After then
            self._mailExpiryWarned = true
            C_Timer.After(6.5, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                local myAltKey = CurrentAltKey()
                local nowTs = time()
                local alts = ns.Store and ns.Store.GetAltsList and ns.Store:GetAltsList("all") or {}
                local curPool = Compat.RealmPool and Compat.RealmPool(Compat.Realm()) or nil
                local curWorld = Compat.DetectWorldType and Compat.DetectWorldType(Compat.Realm()) or nil
                local pendingAlts = {}
                for _, alt in ipairs(alts) do
                    if type(alt) == "table" and alt.key ~= myAltKey and alt.hasMail and alt.mailSince then
                        local ageDays = math.floor((nowTs - alt.mailSince) / 86400)
                        if ageDays >= 7 then
                            local altPool = (alt.realmName and Compat.RealmPool and Compat.RealmPool(alt.realmName)) or alt.realmPool
                            local altWorld = alt.worldType or (Compat.DetectWorldType and Compat.DetectWorldType(alt.realmName or alt.realmPool))
                            local worldSuffix = ((altPool and curPool and altPool ~= curPool) or (altWorld and curWorld and altWorld ~= curWorld))
                                and (" [" .. tostring(altWorld or alt.realmName or "?") .. "]") or ""
                            pendingAlts[#pendingAlts + 1] = ("%s%s (%dd+)"):format(alt.fullName or alt.name or "Alt", worldSuffix, ageDays)
                        end
                    end
                end
                if #pendingAlts > 0 then
                    ns:Print(string.format(L["Mail Reminder: Unclaimed mail detected earlier on: %s."], table.concat(pendingAlts, ", ")))
                end
            end)
        end
    end)

    ns.RegisterEvent(self, "MAIL_SHOW", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("alts"))
        then
            SyncMailPickerBar()
            return
        end
        EnsureMailRecipientPicker()
        self:QueueSnapshot(false, 0.6)
        self:VerifyAccountAltsExistence()
    end)

    for _, mailEvent in ipairs({
        "UPDATE_PENDING_MAIL",
        "MAIL_CLOSED",
    }) do
        ns.RegisterEvent(self, mailEvent, function()
            self:QueueSnapshot(false, 0.6)
        end)
    end

    for _, scalarEvent in ipairs({
        "PLAYER_XP_UPDATE",
        "UPDATE_EXHAUSTION",
        "PLAYER_UPDATE_RESTING",
        "PLAYER_MONEY",
        "ZONE_CHANGED_NEW_AREA",
    }) do
        ns.RegisterEvent(self, scalarEvent, function()
            self:UpdateScalars()
        end)
    end

    ns.RegisterEvent(self, "PLAYER_LEVEL_UP", function()
        self._dirtyLocks = true
        self:QueueSnapshot(false, 1.0)
    end)

    ns.RegisterEvent(self, "UPDATE_FACTION", function()
        self._dirtyReps = true
        self:QueueSnapshot(false, 2.0)
    end)

    ns.RegisterEvent(self, "PLAYER_GUILD_UPDATE", function(_, _, unit)
        local cleanUnit = (unit ~= nil and Safe and Safe.String) and Safe.String(unit) or unit
        if (unit == nil) or cleanUnit == "player" then
            self:QueueSnapshot(false, 1.5)
        end
    end)

    ns.RegisterEvent(self, "PLAYER_EQUIPMENT_CHANGED", function(_, _, slotId)
        local sid = (Safe and Safe.Number) and Safe.Number(slotId) or tonumber(slotId)
        if sid and sid >= 1 and sid <= EQUIP_SLOT_COUNT then
            self._dirtyEquipSlots = self._dirtyEquipSlots or {}
            self._dirtyEquipSlots[sid] = true
        else
            self._dirtyEquipAll = true
        end
        self:QueueSnapshot(false, 0.8)
    end)

    ns.RegisterEvent(self, "PLAYER_AVG_ITEM_LEVEL_UPDATE", function()
        self:QueueSnapshot(false, 1.0)
    end)

    ns.RegisterEvent(self, "SKILL_LINES_CHANGED", function()
        self._dirtyProfs = true
        self._recipeSeq = (self._recipeSeq or 0) + 1
        self._recipeIndexCache = nil
        self:QueueSnapshot(false, 1.5)
    end)

    for _, tsEvent in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE" }) do
        local isCraft = (tsEvent == "CRAFT_SHOW" or tsEvent == "CRAFT_UPDATE")
        ns.RegisterEvent(self, tsEvent, function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            self._dirtyProfs = true
            self:QueueSnapshot(false, 1.5)
            if C_Timer and C_Timer.After then
                self._pendingTradeIsCraft = isCraft
                if isCraft then
                    self._pendingScanCraft = true
                else
                    self._pendingScanTrade = true
                end
                if not self._cdScanQueued then
                    self._cdScanQueued = true
                    C_Timer.After(0.45, function()
                        Alts._cdScanQueued = false
                        local wantCraft = Alts._pendingTradeIsCraft == true
                        local bothKinds = Alts._pendingScanCraft and Alts._pendingScanTrade
                        Alts._pendingScanCraft = nil
                        Alts._pendingScanTrade = nil
                        Alts._pendingTradeIsCraft = nil
                        if bothKinds then
                            if _G.CraftFrame and _G.CraftFrame.IsShown and _G.CraftFrame:IsShown() then
                                wantCraft = true
                            elseif _G.TradeSkillFrame and _G.TradeSkillFrame.IsShown and _G.TradeSkillFrame:IsShown() then
                                wantCraft = false
                            end
                        end
                        if altsModOn then
                            Alts:ScanTradeSkillCooldowns()
                            Alts:ScanLearnedRecipes(wantCraft)
                            if ns.LFGFrameTab and ns.LFGFrameTab.AttachProfessionButton then
                                ns.LFGFrameTab:AttachProfessionButton()
                            end
                        end
                    end)
                end
            else
                self:ScanTradeSkillCooldowns()
                self:ScanLearnedRecipes(isCraft)
                if ns.LFGFrameTab and ns.LFGFrameTab.AttachProfessionButton then
                    ns.LFGFrameTab:AttachProfessionButton()
                end
            end
        end)
    end

    ns.RegisterEvent(self, "BAG_UPDATE", function(_, _, bagId)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return
        end
        if ns.db and ns.db.settings and ns.db.settings.embedCharacterWindow == false then
            return
        end
        self._sawBagUpdateEvent = true
        local b = (Safe and Safe.Number) and Safe.Number(bagId) or tonumber(bagId)
        if b and b >= 0 and b <= 4 then
            self._dirtyBags = self._dirtyBags or {}
            self._dirtyBags[b] = true
        elseif b == nil then
            self._dirtyBagsAll = true
        end
    end)

    ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return
        end
        if ns.db and ns.db.settings and ns.db.settings.embedCharacterWindow == false then
            return
        end
        if not self._sawBagUpdateEvent then
            self._dirtyBagsAll = true
        end
        local bankShown = (self._bankOpen == true) or (_G.BankFrame and _G.BankFrame.IsShown and _G.BankFrame:IsShown())
        self:QueueSnapshot(bankShown == true, bankShown and 0.4 or 1.5)
    end)

    ns.RegisterEvent(self, "GUILD_ROSTER_UPDATE", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        if mySurnameConfirmed or not (ns.db and ns.db.alts) then return end
        local key = CurrentAltKey()
        local rec = key and ns.db.alts[key]
        if type(rec) ~= "table" then return end
        if rec.userSetSurname ~= nil then rec.userSetSurname = nil end
        local resolved = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName(rec.fullName)
        if resolved and resolved.surname and resolved.fullName and resolved.fullName ~= rec.fullName then
            rec.firstName = resolved.firstName or rec.firstName
            rec.surname = resolved.surname
            rec.fullName = resolved.fullName
            mySurnameConfirmed = true
            UnregisterSurnameChatEvents()
            self.itemIndex = nil
            ns:Emit("ALTS_UPDATED")
        end
    end)

    ns.RegisterEvent(self, "UPDATE_INSTANCE_INFO", function()
        self._instanceInfoReady = true
        self._dirtyLocks = true
        self:QueueSnapshot(false, 0.8)
    end)

    ns.RegisterEvent(self, "UPDATE_INVENTORY_DURABILITY", function()
        self._dirtyDurability = true
    end)

    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        self._dirtyDurability = true
    end)

    ns.RegisterEvent(self, "BANKFRAME_OPENED", function()
        self._bankOpen = true
        self:QueueSnapshot(true, 0.25)
    end)

    ns.RegisterEvent(self, "BANKFRAME_CLOSED", function()
        self._bankOpen = false
    end)

    for _, bankEvent in ipairs({
        "PLAYERBANKSLOTS_CHANGED",
        "PLAYERREAGENTBANKSLOTS_CHANGED",
        "REAGENTBANK_UPDATE",
        "BANK_TABS_CHANGED",
    }) do
        ns.RegisterEvent(self, bankEvent, function()
            self:QueueSnapshot(true, 0.4)
        end)
    end

    ns.RegisterEvent(self, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, _, interactionType)
        local bankerType = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker
        local cleanType = (Safe and Safe.Number) and Safe.Number(interactionType) or nil
        if bankerType and cleanType and cleanType == bankerType then
            self._bankOpen = true
            self:QueueSnapshot(true, 0.35)
        end
    end)

    ns.RegisterEvent(self, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, _, interactionType)
        local bankerType = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker
        local cleanType = (Safe and Safe.Number) and Safe.Number(interactionType) or nil
        if bankerType and cleanType and cleanType == bankerType then
            self._bankOpen = false
        end
    end)

    local key = CurrentAltKey()
    local rec = key and ns.db and ns.db.alts and ns.db.alts[key]
    if rec and rec.surname and rec.surname ~= "" then
        mySurnameConfirmed = true
    end

    if not mySurnameConfirmed then
        surnameChatRegistered = true
        for _, chatEvent in ipairs(SURNAME_CHAT_EVENTS) do
            ns.RegisterEvent(self, chatEvent, function(_, _, text, author, ...)
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                local guid = select(10, ...)
                ApplyAuthorSurname(author, guid)
            end)
        end
    end

    ns:On("MAIL_OUTBOX_UPDATED", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        if _G["SendMailFrame"] and _G["SendMailFrame"].IsVisible and _G["SendMailFrame"]:IsVisible() then
            EnsureMailRecipientPicker()
        end
    end)

    ns:On("SETTINGS_UPDATED", function()
        local disabled = (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and (ns.db.settings.embedCharacterWindow == false or ns.db.settings.embedMailPicker == false))
        local pendingCount = (ns.Chat and ns.Chat.GetPendingMailOutbox) and #(ns.Chat:GetPendingMailOutbox()) or 0
        if disabled and pendingCount == 0 then
            if mailPickerBar then mailPickerBar:Hide() end
            if mailOutboxBtn then mailOutboxBtn:Hide() end
            if mailPickerBtn then mailPickerBtn:Hide() end
            if mailQuickBtn then mailQuickBtn:Hide() end
            if mailHelpBtn then mailHelpBtn:Hide() end
            if ns.Theme and ns.Theme.DismissNpcGuideSilently then
                ns.Theme:DismissNpcGuideSilently("mail_picker_prompt")
            end
        elseif _G["MailFrame"] and _G["MailFrame"].IsShown and _G["MailFrame"]:IsShown() then
            EnsureMailRecipientPicker()
        end
    end)
end
