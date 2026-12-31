local _, ns = ...

local L = ns.L
local Safe = ns.Safe
local Compat = ns.Compat
local Store = ns.Store

-- Passively tracks shared player history (dungeons, completed trades, duels,
-- and first-met milestones) strictly using safe WoW events and character keys.
-- Zero CLEU, zero automated /who, zero NotifyInspect, zero BattleTag storage.
local SocialMemory = {
    _seeded = false,
    _activeTrade = nil,
    _pendingClosingTrade = nil,
    _recentTradeSigAt = 0,
    _recentTradeSig = nil,
    _recentDuelAt = 0,
    _recentDuelKey = nil,
    _duelPatterns = nil,
    _eventsActive = false,
}

ns.SocialMemory = SocialMemory
table.insert(ns.modules, SocialMemory)

local MAX_MEMORY_PLAYERS = 100
local MAX_PLAYER_EVENTS = 6
local MAX_TRADE_HISTORY = 50
local MAX_TRADE_ITEMS = 7
local DEFAULT_ITEM_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local ENCHANT_SCROLL_ICON = "Interface\\Icons\\INV_Enchant_EssenceCosmicGreater"

local DRESSABLE_EQUIP_LOCS = {
    INVTYPE_HEAD = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_BODY = true,
    INVTYPE_CHEST = true,
    INVTYPE_WAIST = true,
    INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
    INVTYPE_WRIST = true,
    INVTYPE_HAND = true,
    INVTYPE_WEAPON = true,
    INVTYPE_SHIELD = true,
    INVTYPE_RANGED = true,
    INVTYPE_CLOAK = true,
    INVTYPE_2HWEAPON = true,
    INVTYPE_ROBE = true,
    INVTYPE_TABARD = true,
    INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true,
    INVTYPE_HOLDABLE = true,
    INVTYPE_THROWN = true,
    INVTYPE_RANGEDRIGHT = true,
}

local pendingItemRequests = {}
local resolvedItemCache = {}
local resolvedItemCacheCount = 0
local itemRefreshQueued = false

local function ExtractPlainItemName(rawLink, fallbackName)
    if type(rawLink) == "string" and rawLink ~= "" then
        local inBr = rawLink:match("%[(.-)%]")
        if inBr and inBr ~= "" then
            return inBr
        end
    end
    return fallbackName or "?"
end

local function SanitizeTradeItemLink(rawLink)
    if type(rawLink) ~= "string" or rawLink == "" then
        return nil
    end
    if Compat.CleanChatMessage then
        return Compat.CleanChatMessage(rawLink)
    end
    return rawLink
end

local function NormalizeMoneyCopper(val)
    local n = Safe.Number(val) or 0
    if n < 0 then n = 0 end
    return math.floor(n)
end

local function QueueItemInfoRefresh()
    if itemRefreshQueued then return end
    itemRefreshQueued = true
    local fireFn = function()
        itemRefreshQueued = false
        ns:Emit("SOCIAL_MEMORY_ITEM_LOADED")
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.10, fireFn)
    else
        fireFn()
    end
end

local function LookupCatalogItemMeta(itemID)
    if not itemID or itemID <= 0 then return nil, nil, nil, nil, nil, nil end
    local cat = ns.db and ns.db.itemCatalog
    local raw = cat and cat[itemID]
    if type(raw) ~= "string" or raw == "" then
        return nil, nil, nil, nil, nil, nil
    end
    local p1, p2, p3, p4, p5, p6 = strsplit("\t", raw)
    local cName = (p1 and p1 ~= "") and p1 or nil
    local cIcon = tonumber(p2) or ((p2 and p2 ~= "") and p2 or nil)
    local cQual = tonumber(p3)
    local cClass = tonumber(p4)
    local cSub = tonumber(p5)
    local cEquip = (p6 and p6 ~= "") and p6 or nil
    return cName, cIcon, cQual, cClass, cSub, cEquip
end

local function SaveCatalogItemMeta(itemID, name, icon, quality, classID, subClassID, equipLoc)
    if not itemID or itemID <= 0 then return end
    local cat = ns.db and ns.db.itemCatalog
    if type(cat) ~= "table" then return end
    local cName, cIcon, cQual, cClass, cSub, cEquip = LookupCatalogItemMeta(itemID)
    local finalName = (type(name) == "string" and name ~= "" and name ~= "?") and name:gsub("[\t\r\n]+", " ") or cName or ""
    local finalIcon = icon or cIcon or ""
    local finalQual = quality or cQual or 1
    local finalClass = classID ~= nil and classID or cClass
    local finalSub = subClassID ~= nil and subClassID or cSub
    local finalEquip = (type(equipLoc) == "string" and equipLoc ~= "") and equipLoc or cEquip or ""
    local packed = table.concat({
        finalName,
        tostring(finalIcon),
        tostring(finalQual),
        tostring(finalClass or ""),
        tostring(finalSub or ""),
        tostring(finalEquip),
    }, "\t")
    if packed ~= cat[itemID] and finalName ~= "" then
        cat[itemID] = packed
    end
end

local function ResolveQualityStyle(quality, fallbackLink)
    local qNum = tonumber(quality)
    if (not qNum or qNum < 0) and type(fallbackLink) == "string" then
        local iq = fallbackLink:match("|cnIQ(%d):")
        if iq then qNum = tonumber(iq) end
    end
    qNum = qNum or 1
    if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[qNum] then
        local q = ITEM_QUALITY_COLORS[qNum]
        local hex = q.hex or string.format("|cff%02x%02x%02x", math.floor((q.r or 1) * 255), math.floor((q.g or 1) * 255), math.floor((q.b or 1) * 255))
        return qNum, hex, q.r or 1, q.g or 1, q.b or 1
    end
    return qNum, "|cffffffff", 1, 1, 1
end

local function EnsureWrappedItemLink(rawLink, itemID, dispName, qHex)
    if type(rawLink) == "string" and rawLink ~= "" and rawLink:find("|H", 1, true) then
        if rawLink:sub(1, 2) == "|c" then
            return rawLink
        end
        return (qHex or "|cffffffff") .. rawLink .. "|r"
    end
    if itemID and itemID > 0 then
        local nm = (type(dispName) == "string" and dispName ~= "" and dispName ~= "?") and dispName or ("Item " .. tostring(itemID))
        return (qHex or "|cffffffff") .. "|Hitem:" .. tostring(itemID) .. "::::::::::::|h[" .. nm .. "]|h|r"
    end
    return nil
end

local function IsValidCharacterName(raw)
    if type(raw) ~= "string" or raw == "" then
        return false
    end
    if raw:find("#", 1, true) or raw:find("|K", 1, true) or raw:find("|k", 1, true) or raw:find("@", 1, true) then
        return false
    end
    return true
end

local function ResolveCharIdentity(rawName, guidHint)
    if not IsValidCharacterName(rawName) then
        return nil, nil, nil
    end
    if Compat.IsMe and Compat.IsMe(rawName, guidHint) then
        return nil, nil, nil
    end
    local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(rawName)
    if not parsed or not parsed.lookupKey or not parsed.displayName then
        return nil, nil, nil
    end
    if Compat.IsMe and Compat.IsMe(parsed.displayName, guidHint) then
        return nil, nil, nil
    end
    return parsed.lookupKey, parsed.displayName, parsed
end

local function GetMyFullNameAndClass()
    local resolved = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local meName = (resolved and resolved.fullName and resolved.fullName ~= "")
        and resolved.fullName
        or Safe.String(Safe.Call(UnitName, "player"))
        or "Player"
    local meClass = nil
    if UnitClass then
        local _, rawCls = Safe.Call(UnitClass, "player")
        meClass = Safe.String(rawCls)
    end
    return meName, meClass
end

local function EscapeLuaPattern(txt)
    return txt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
end

local function FormatGlobalToPattern(globalFmt, defaultOrder)
    if type(globalFmt) ~= "string" or globalFmt == "" then
        return nil, defaultOrder
    end
    local actualOrder = {}
    local prepared = globalFmt:gsub("%%%%", "\4")
    local seqIdx = 0
    local token = prepared:gsub("%%(%d*)%$?([sdu])", function(posStr)
        seqIdx = seqIdx + 1
        local idx = tonumber(posStr)
        local fieldName = (idx and defaultOrder and defaultOrder[idx]) or (defaultOrder and defaultOrder[seqIdx]) or ("cap" .. tostring(seqIdx))
        actualOrder[#actualOrder + 1] = fieldName
        return "\1"
    end)
    token = EscapeLuaPattern(token)
    token = token:gsub("%%%.$", "%%.?")
    token = token:gsub("\4", "%%%%")
    token = token:gsub("\1", "(.+)")
    return "^" .. token .. "%s*$", actualOrder
end

local function BuildDuelPatterns()
    if SocialMemory._duelPatterns then
        return SocialMemory._duelPatterns
    end
    local out = {}
    local defs = {
        { key = "DUEL_WINNER_KNOCKOUT", mode = "KNOCKOUT", order = { "winner", "loser" } },
        { key = "DUEL_WINNER_RETREAT", mode = "RETREAT", order = { "loser", "winner" } },
    }
    for _, def in ipairs(defs) do
        local fmt = _G[def.key]
        if type(fmt) == "string" and fmt ~= "" then
            local pat, order = FormatGlobalToPattern(fmt, def.order)
            if pat then
                out[#out + 1] = {
                    pattern = pat,
                    mode = def.mode,
                    order = order,
                }
            end
        end
    end
    SocialMemory._duelPatterns = out
    return out
end

local function FormatShortDateText(ts)
    local t = tonumber(ts) or 0
    if t <= 0 then return "" end
    return date("%d/%m", t) or ""
end

local function FormatTradeItemsShort(items, moneyCopper, maxItems)
    local parts = {}
    local cap = maxItems or 2
    if type(items) == "table" then
        for i = 1, #items do
            local it = items[i]
            if type(it) == "table" then
                if i <= cap then
                    local info = SocialMemory:ResolveTradeItemInfo(it)
                    if info.isEnchantService then
                        local itemSuffix = (info.targetItemName and info.targetItemName ~= "" and info.targetItemName ~= info.enchant)
                            and (" |cff9da7b5(" .. info.targetItemName .. ")|r")
                            or ""
                        parts[#parts + 1] = "|cff70e070[" .. (info.enchant or info.name or "?") .. "]|r" .. itemSuffix
                    else
                        local cntTxt = (info.count > 1) and (" x" .. tostring(info.count)) or ""
                        local encTxt = (info.enchant and info.enchant ~= "") and (" (" .. info.enchant .. ")") or ""
                        parts[#parts + 1] = info.qualityHex .. "[" .. (info.name or "?") .. "]|r" .. cntTxt .. encTxt
                    end
                elseif i == cap + 1 then
                    parts[#parts + 1] = "|cff9da7b5+" .. tostring(#items - cap) .. "|r"
                    break
                end
            end
        end
    end
    local copper = tonumber(moneyCopper) or 0
    if copper > 0 then
        local moneyStr = Compat.FormatMoney and Compat.FormatMoney(copper) or (tostring(math.floor(copper / 10000)) .. "g")
        parts[#parts + 1] = moneyStr
    end
    return table.concat(parts, ", ")
end

--- Resolves live World of Warcraft item database metadata (icon, quality, name, clickable link, iLvl, and Dressing Room support) for a stored trade entry.
function SocialMemory:ResolveTradeItemInfo(it)
    if type(it) ~= "table" then
        return {
            itemID = 0,
            lookupItemID = 0,
            name = "?",
            quality = 1,
            qualityHex = "|cffffffff",
            r = 1,
            g = 1,
            b = 1,
            icon = DEFAULT_ITEM_ICON,
            count = 1,
            isEnchantService = false,
            isDressable = false,
        }
    end
    local savedId = tonumber(it.id) or 0
    local linkId = (type(it.lnk) == "string" and it.lnk ~= "") and (tonumber(it.lnk:match("Hitem:(%d+)")) or 0) or 0
    local isEnchantService = (type(it.enc) == "string" and it.enc ~= "" and savedId == 0)
    local lookupId = (savedId > 0 and savedId) or linkId
    local cacheKey = tostring(savedId) .. "|" .. tostring(linkId) .. "|" .. tostring(it.lnk or "") .. "|" .. tostring(it.n or "") .. "|" .. tostring(it.enc or "") .. "|" .. tostring(it.q or "") .. "|" .. tostring(it.cnt or 1)
    local cached = resolvedItemCache[cacheKey]
    if cached and (cached._resolvedAt or 0) > 0 then
        -- Return cached entry unless item was still waiting on WoW server data and is now loaded.
        if not cached._pendingLoad then
            return cached
        end
    end

    local cName, cIcon, cQual, cClass, cSub, cEquip = LookupCatalogItemMeta(lookupId)
    local instType, instSub, instEquip, instIcon, instClass, instSubClass
    if (lookupId > 0 or (type(it.lnk) == "string" and it.lnk ~= "")) then
        local instantFn = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
        if type(instantFn) == "function" then
            local okI, _, iType, iSub, iEq, iTex, iCls, iSubCls = pcall(instantFn, it.lnk or lookupId)
            if okI then
                instType = Safe.String(iType)
                instSub = Safe.String(iSub)
                instEquip = Safe.String(iEq)
                instIcon = Safe.Number(iTex) or Safe.String(iTex)
                instClass = Safe.Number(iCls)
                instSubClass = Safe.Number(iSubCls)
            end
        end
    end

    local dbName = nil
    if lookupId > 0 and C_Item and C_Item.GetItemNameByID then
        local okN, nVal = pcall(C_Item.GetItemNameByID, lookupId)
        if okN then
            local cleanN = Safe.String(nVal)
            if cleanN and cleanN ~= "" then
                dbName = cleanN
            end
        end
    end

    local dbIcon = nil
    if lookupId > 0 and C_Item and C_Item.GetItemIconByID then
        local okIc, texVal = pcall(C_Item.GetItemIconByID, lookupId)
        if okIc then
            dbIcon = Safe.Number(texVal) or Safe.String(texVal)
        end
    end

    local dbQual = nil
    if lookupId > 0 and C_Item and C_Item.GetItemQualityByID then
        local okQ, qVal = pcall(C_Item.GetItemQualityByID, lookupId)
        if okQ then
            local qn = Safe.Number(qVal)
            if qn and qn >= 0 then
                dbQual = qn
            end
        end
    end

    local itemLvl = nil
    if (type(it.lnk) == "string" and it.lnk ~= "") or lookupId > 0 then
        if C_Item and C_Item.GetDetailedItemLevelInfo then
            local okLvl, ilvl = pcall(C_Item.GetDetailedItemLevelInfo, it.lnk or lookupId)
            if okLvl then
                local nLvl = Safe.Number(ilvl)
                if nLvl and nLvl > 0 then
                    itemLvl = math.floor(nLvl)
                end
            end
        end
    end

    local targetItemName = dbName or cName or ExtractPlainItemName(it.lnk, it.n)
    local finalQual, qHex, qr, qg, qb = ResolveQualityStyle(dbQual or cQual or it.q, it.lnk)
    if isEnchantService and (not dbQual) and (finalQual == nil or finalQual < 2) then
        qr, qg, qb = 0.44, 0.88, 0.44
        qHex = "|cff70e070"
    end

    local finalIcon = dbIcon or instIcon or cIcon or it.tex
    if isEnchantService and (not finalIcon or finalIcon == "" or finalIcon == DEFAULT_ITEM_ICON) then
        finalIcon = ENCHANT_SCROLL_ICON
    end
    local needsLoad = false
    if lookupId > 0 and ((not dbName) or (not finalIcon) or (dbQual == nil and it.q == nil and cQual == nil)) then
        needsLoad = true
        if not pendingItemRequests[lookupId] then
            pendingItemRequests[lookupId] = true
            self:EnsureItemInfoEvents()
            if C_Item and C_Item.RequestLoadItemDataByID then
                pcall(C_Item.RequestLoadItemDataByID, lookupId)
            end
        end
    end
    if not finalIcon or finalIcon == "" then
        finalIcon = DEFAULT_ITEM_ICON
    end

    local finalEquip = (instEquip and instEquip ~= "") and instEquip or cEquip
    local finalClass = instClass ~= nil and instClass or cClass
    local finalSubClass = instSubClass ~= nil and instSubClass or cSub

    if lookupId > 0 and dbName and finalIcon ~= DEFAULT_ITEM_ICON then
        SaveCatalogItemMeta(lookupId, targetItemName, finalIcon, finalQual, finalClass, finalSubClass, finalEquip)
    end

    local isDressable = false
    if lookupId > 0 then
        if C_Item and C_Item.IsDressableItemByID then
            local okDr, drVal = pcall(C_Item.IsDressableItemByID, it.lnk or lookupId)
            if okDr then
                isDressable = Safe.Bool(drVal) == true
            end
        end
        if (not isDressable) and ((finalEquip and DRESSABLE_EQUIP_LOCS[finalEquip]) or finalClass == 2 or (finalClass == 4 and finalEquip ~= "INVTYPE_NECK" and finalEquip ~= "INVTYPE_FINGER" and finalEquip ~= "INVTYPE_TRINKET")) then
            isDressable = true
        end
    end

    local dispName = isEnchantService and (it.enc or targetItemName or "?") or (targetItemName or "?")
    local fullLink = EnsureWrappedItemLink(it.lnk, lookupId, targetItemName, qHex)
    local cleanHyper = fullLink and fullLink:match("|H([^|]+)|h") or (lookupId > 0 and ("item:" .. tostring(lookupId)) or nil)

    local info = {
        itemID = savedId,
        lookupItemID = lookupId,
        name = dispName,
        targetItemName = targetItemName,
        quality = finalQual,
        qualityHex = qHex,
        r = qr,
        g = qg,
        b = qb,
        icon = finalIcon,
        count = math.max(1, math.floor(tonumber(it.cnt) or 1)),
        enchant = (type(it.enc) == "string" and it.enc ~= "") and it.enc or nil,
        isEnchantService = isEnchantService,
        isDressable = isDressable,
        itemLevel = itemLvl,
        itemType = instType,
        itemSubType = instSub,
        equipLoc = finalEquip,
        classID = finalClass,
        subClassID = finalSubClass,
        link = fullLink,
        hyperlink = cleanHyper,
        _resolvedAt = time(),
        _pendingLoad = needsLoad,
    }
    if resolvedItemCacheCount > 60 then
        resolvedItemCache = {}
        resolvedItemCacheCount = 0
    end
    resolvedItemCacheCount = resolvedItemCacheCount + 1
    resolvedItemCache[cacheKey] = info
    return info
end

function SocialMemory:EnsureItemInfoEvents()
    if self._itemInfoEventsHooked then return end
    self._itemInfoEventsHooked = true
    ns.RegisterEvent(self, "GET_ITEM_INFO_RECEIVED", function(_, _, loadedId, success)
        local nid = Safe.Number(loadedId)
        if not nid or not pendingItemRequests[nid] then
            return
        end
        pendingItemRequests[nid] = nil
        if Safe.Bool(success) then
            for k, v in pairs(resolvedItemCache) do
                if type(v) == "table" and v.lookupItemID == nid then
                    resolvedItemCache[k] = nil
                end
            end
            QueueItemInfoRefresh()
        else
            for _, v in pairs(resolvedItemCache) do
                if type(v) == "table" and v.lookupItemID == nid then
                    v._pendingLoad = false
                end
            end
        end
    end)
end

local function GetMemoryRetentionScore(rec, lk)
    if type(rec) ~= "table" then return 0 end
    local score = (tonumber(rec.lAt) or 0)
    if Store then
        if Store.IsSocialFavorite and Store:IsSocialFavorite(lk) then
            score = score + 90 * 86400
        end
        local meta = Store.GetSocialMeta and Store:GetSocialMeta(lk)
        if meta and (meta.flag == "GOOD" or meta.flag == "AVOID") then
            score = score + 60 * 86400
        end
        if Store.socialByLookup and Store.socialByLookup[lk] then
            score = score + 45 * 86400
        end
    end
    if ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(lk) then
        score = score + 45 * 86400
    end
    local activity = (tonumber(rec.runs) or 0) * 3 + (tonumber(rec.trades) or 0) * 4 + (tonumber(rec.duels) or 0) * 2
    score = score + math.min(30, activity) * 86400
    return score
end

local function PruneSocialMemoryBucket(tbl)
    if type(tbl) ~= "table" then return end
    local count = 0
    for _ in pairs(tbl) do
        count = count + 1
    end
    if count <= MAX_MEMORY_PLAYERS then
        return
    end
    local rows = {}
    for lk, rec in pairs(tbl) do
        if type(rec) ~= "table" or not IsValidCharacterName(lk) then
            tbl[lk] = nil
        else
            rows[#rows + 1] = {
                lk = lk,
                score = GetMemoryRetentionScore(rec, lk),
            }
        end
    end
    if #rows > MAX_MEMORY_PLAYERS then
        table.sort(rows, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.lk < b.lk
        end)
        for i = MAX_MEMORY_PLAYERS + 1, #rows do
            tbl[rows[i].lk] = nil
        end
    end
end

function SocialMemory:IsEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    local socialOn = (not Compat or not Compat.IsAddonModuleLoaded) or Compat.IsAddonModuleLoaded("social")
    local mainWinOn = (Compat and Compat.IsMainWindowEnabled) and Compat.IsMainWindowEnabled() or false
    if (not socialOn) and (not mainWinOn) then
        return false
    end
    local s = ns.db and ns.db.settings
    return (not s) or (s.socialMemoryEnabled ~= false)
end

function SocialMemory:IsTradeHistoryEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    local socialOn = (not Compat or not Compat.IsAddonModuleLoaded) or Compat.IsAddonModuleLoaded("social")
    local mainWinOn = (Compat and Compat.IsMainWindowEnabled) and Compat.IsMainWindowEnabled() or false
    if (not socialOn) and (not mainWinOn) then
        return false
    end
    local s = ns.db and ns.db.settings
    return (not s) or (s.tradeHistoryEnabled ~= false)
end

function SocialMemory:GetMemoryBucket()
    if not (ns.db and Store and Store.EnsureScopedBucket) then
        return {}
    end
    if type(ns.db.socialMemory) ~= "table" then
        ns.db.socialMemory = {}
    end
    return Store:EnsureScopedBucket(ns.db.socialMemory, "socialMemory")
end

function SocialMemory:GetTradeHistoryBucket()
    if not (ns.db and Store and Store.EnsureScopedBucket) then
        return {}
    end
    if type(ns.db.tradeHistory) ~= "table" then
        ns.db.tradeHistory = {}
    end
    return Store:EnsureScopedBucket(ns.db.tradeHistory, "tradeHistory")
end

function SocialMemory:EnsurePlayerRecord(rawName, opts)
    local lk, disp, parsed = ResolveCharIdentity(rawName, opts and opts.guid)
    if not lk or not disp then
        return nil, nil
    end
    local tbl = self:GetMemoryBucket()
    local ts = (opts and tonumber(opts.ts)) or time()
    local zone = (opts and type(opts.zone) == "string" and opts.zone ~= "") and opts.zone or nil
    local rec = tbl[lk]
    if type(rec) ~= "table" then
        rec = {
            k = lk,
            n = disp,
            c = opts and opts.classFile or nil,
            fAt = ts,
            fZ = zone,
            fKind = (opts and opts.kind) or "social",
            lAt = ts,
            lZ = zone,
            lSum = opts and opts.summary or nil,
            runs = 0,
            trades = 0,
            duels = 0,
            duelsW = 0,
            duelsL = 0,
            events = {},
        }
        tbl[lk] = rec
    else
        if parsed and parsed.surname and parsed.surname ~= "" then
            rec.n = disp
        end
        if (not rec.c or rec.c == "") and opts and opts.classFile and opts.classFile ~= "" then
            rec.c = opts.classFile
        end
        if (tonumber(rec.fAt) or 0) == 0 or (ts > 0 and ts < rec.fAt) then
            rec.fAt = ts
            if zone then rec.fZ = zone end
            if opts and opts.kind then rec.fKind = opts.kind end
        end
    end
    if type(rec.events) ~= "table" then
        rec.events = {}
    end
    PruneSocialMemoryBucket(tbl)
    return rec, lk
end

local function AppendTimelineEvent(rec, ev)
    if type(rec) ~= "table" or type(ev) ~= "table" then return end
    rec.events = type(rec.events) == "table" and rec.events or {}
    local evTs = tonumber(ev.ts) or time()
    local evKind = ev.kind or "social"
    local evText = ev.text or ""
    for i = 1, math.min(#rec.events, 4) do
        local ex = rec.events[i]
        if type(ex) == "table" and ex.kind == evKind and math.abs((tonumber(ex.ts) or 0) - evTs) <= 15 and ex.text == evText then
            return
        end
    end
    table.insert(rec.events, 1, {
        ts = evTs,
        kind = evKind,
        zone = ev.zone,
        text = evText,
        tradeId = ev.tradeId,
        sub = ev.sub,
    })
    if #rec.events > 1 then
        table.sort(rec.events, function(a, b)
            local ta = (type(a) == "table" and tonumber(a.ts)) or 0
            local tb = (type(b) == "table" and tonumber(b.ts)) or 0
            if ta ~= tb then return ta > tb end
            return tostring(type(a) == "table" and a.text or "") < tostring(type(b) == "table" and b.text or "")
        end)
    end
    while #rec.events > MAX_PLAYER_EVENTS do
        table.remove(rec.events)
    end
    if evTs >= (tonumber(rec.lAt) or 0) then
        rec.lAt = evTs
        if ev.zone and ev.zone ~= "" then
            rec.lZ = ev.zone
        end
        if evText ~= "" then
            rec.lSum = evText
        end
    end
end

function SocialMemory:RecordDungeonRun(runRec, silentEmit)
    if not self:IsEnabled() or type(runRec) ~= "table" or type(runRec.m) ~= "table" then
        return 0
    end
    local runTs = tonumber(runRec.en) or tonumber(runRec.st) or time()
    local zone = runRec.z or L["Instance"]
    local dur = tonumber(runRec.dur) or 0
    local durTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(dur) or ""
    local statusTxt = (runRec.done == true) and L["Clear"] or ((runRec.bk and runRec.bk > 0) and (tostring(runRec.bk) .. " " .. L["Bosses"]) or nil)
    local detailParts = {}
    if durTxt ~= "" then detailParts[#detailParts + 1] = durTxt end
    if statusTxt then detailParts[#detailParts + 1] = statusTxt end
    local subTxt = table.concat(detailParts, " · ")

    local recorded = 0
    for i = 1, #runRec.m do
        local mem = runRec.m[i]
        local mName = type(mem) == "table" and (mem.n or mem.k) or nil
        if IsValidCharacterName(mName) then
            local rec = self:EnsurePlayerRecord(mName, {
                ts = runTs,
                zone = zone,
                classFile = type(mem) == "table" and mem.c or nil,
                kind = "run",
                summary = zone,
            })
            if rec then
                rec.runs = (tonumber(rec.runs) or 0) + 1
                AppendTimelineEvent(rec, {
                    ts = runTs,
                    kind = "run",
                    zone = zone,
                    text = zone,
                    sub = subTxt ~= "" and subTxt or nil,
                })
                recorded = recorded + 1
            end
        end
    end
    if recorded > 0 and not silentEmit then
        ns:Emit("SOCIAL_MEMORY_UPDATED")
    end
    return recorded
end

function SocialMemory:MarkPromptAnswered()
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("socialMemoryPromptAnswered", true)
    elseif ns.db and ns.db.settings then
        ns.db.settings.socialMemoryPromptAnswered = true
    end
    if ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("social_memory_prompt")
    end
end

function SocialMemory:MaybeShowFirstEventPrompt(kindLabel, partnerDisp)
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
        or (ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll())
    then
        return
    end
    local s = ns.db and ns.db.settings
    if not s or (not self:IsEnabled() and not self:IsTradeHistoryEnabled()) then
        return
    end
    local answered = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("socialMemoryPromptAnswered"))
        or (s.socialMemoryPromptAnswered == true)
    if answered then
        return
    end
    local Theme = ns.Theme
    if not (Theme and Theme.QueueNpcIntervention) then
        return
    end
    local decided = false
    local evText = (type(kindLabel) == "string" and kindLabel ~= "") and kindLabel or L["Trade"]
    local whoText = (type(partnerDisp) == "string" and partnerDisp ~= "") and partnerDisp or L["Player"]
    Theme:QueueNpcIntervention({
        key = "social_memory_prompt",
        title = L["Social Memory & Trade History"],
        skipLabel = L["Disable History"],
        midActionLabel = L["Open Timeline"],
        doneLabel = L["Keep Saving"],
        showSkipOnLast = true,
        isStillValid = function()
            local curS = ns.db and ns.db.settings
            local done = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("socialMemoryPromptAnswered"))
                or (curS and curS.socialMemoryPromptAnswered == true)
            return (not Compat or not Compat.IsAddonEnabled or Compat.IsAddonEnabled())
                and not (ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll())
                and (not done)
                and (SocialMemory:IsEnabled() or SocialMemory:IsTradeHistoryEnabled())
        end,
        isAnchorVisible = function()
            return true
        end,
        steps = {
            {
                title = L["Social Memory & Trade History"],
                tag = "|cff6b3b09" .. string.format("%s — %s", evText, whoText) .. "|r",
                text = L["SocialCentral just saved this event passively so you can check items, gold balance, and shared history anytime via /sc or player tooltips.\n|cff5c4a35Change anytime in Settings -> General & Tools.|r"],
            },
        },
        detailSteps = {
            {
                title = L["Trades, Duels & Shared Runs"],
                tag = "|cff1d4ed8" .. L["Automatic Timeline"] .. "|r",
                text = L["Saves every completed player trade (items, slot-7 enchants, and gold), duel score (W/L), and dungeon/raid run together — adding a compact 1-line summary directly inside player hover tooltips."],
            },
            {
                title = L["Searchable History & Slash Commands"],
                tag = "|cff15803d" .. L["Browse & Export"] .. "|r",
                text = L["Open anytime via /sc history or /sc trades to search by player, traded item, enchant, gold, or zone, inspect net gold balance, or right-click any row to copy or delete records."],
            },
        },
        onSkip = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.socialMemoryEnabled = false
                curS.tradeHistoryEnabled = false
                curS.tooltipSocialHistory = false
            end
            SocialMemory:MarkPromptAnswered()
            ns:Emit("SOCIAL_MEMORY_UPDATED")
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onMidAction = function()
            decided = true
            SocialMemory:MarkPromptAnswered()
            if ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
                ns.SocialMemoryUI:Open({ tab = "all" })
            end
        end,
        onComplete = function()
            decided = true
            SocialMemory:MarkPromptAnswered()
        end,
        onClose = function()
            if not decided then
                SocialMemory:MarkPromptAnswered()
            end
        end,
    })
end

function SocialMemory:RecordDuelResult(opponentName, won, zoneHint, tsHint, classHint)
    if not self:IsEnabled() then return false end
    local lk, disp = ResolveCharIdentity(opponentName)
    if not lk or not disp then return false end
    local now = tonumber(tsHint) or time()
    if self._recentDuelKey == lk and math.abs(now - (self._recentDuelAt or 0)) <= 6 then
        return false
    end
    self._recentDuelKey = lk
    self._recentDuelAt = now

    local zone = (type(zoneHint) == "string" and zoneHint ~= "") and zoneHint or (Compat.CurrentZoneName and Compat.CurrentZoneName()) or ""
    local rec = self:EnsurePlayerRecord(disp, {
        ts = now,
        zone = zone,
        classFile = classHint,
        kind = "duel",
        summary = won and L["Duel Won"] or L["Duel Lost"],
    })
    if not rec then return false end
    rec.duels = (tonumber(rec.duels) or 0) + 1
    if won == true then
        rec.duelsW = (tonumber(rec.duelsW) or 0) + 1
    elseif won == false then
        rec.duelsL = (tonumber(rec.duelsL) or 0) + 1
    end
    AppendTimelineEvent(rec, {
        ts = now,
        kind = "duel",
        zone = zone,
        text = (won == true) and L["Duel Won"] or L["Duel Lost"],
        sub = zone ~= "" and zone or nil,
    })
    if Store and Store.RecordCharacterInteraction then
        Store:RecordCharacterInteraction(disp, "social", { ts = now, zone = zone })
    end
    ns:Emit("SOCIAL_MEMORY_UPDATED")
    self:MaybeShowFirstEventPrompt(won and L["Duel Won"] or L["Duel Lost"], disp)
    return true
end

function SocialMemory:SeedFromExistingHistory(force)
    if not ns.db then return 0 end
    local scope = Compat.ScopeKey and Compat.ScopeKey() or nil
    if not scope or scope == "" then
        return 0
    end
    if type(ns.db.socialMemorySeededScopes) ~= "table" then
        ns.db.socialMemorySeededScopes = {}
    end
    if ns.db.socialMemorySeededScopes[scope] == true and not force then
        self._seeded = true
        return 0
    end
    local curPool = (Compat.RealmPool and Compat.RealmPool()) or ""
    if curPool == "" or curPool == "default" then
        return 0
    end
    local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    self._seeded = true
    local added = 0
    local dHist = ns.db.dungeonHistory
    if type(dHist) == "table" and #dHist > 0 then
        -- Seed oldest -> newest so firstMetAt and recent timeline stay accurate
        for i = #dHist, 1, -1 do
            local runRec = dHist[i]
            if type(runRec) == "table" then
                local runPool = (type(runRec.rl) == "string" and runRec.rl ~= "") and (Compat.RealmPool and Compat.RealmPool(runRec.rl) or runRec.rl) or nil
                local poolMatch = (not runPool) or (runPool == curPool)
                local facMatch = true
                if myFac and Compat.ResolveCharacterFaction and runRec.ch and runRec.ch ~= "" then
                    local runFac = Compat.ResolveCharacterFaction(runRec.ch)
                    if (runFac == "Alliance" or runFac == "Horde") and (myFac == "Alliance" or myFac == "Horde") and runFac ~= myFac then
                        facMatch = false
                    end
                end
                if poolMatch and facMatch then
                    added = added + self:RecordDungeonRun(runRec, true)
                end
            end
        end
    end
    ns.db.socialMemorySeededScopes[scope] = true
    return added
end

function SocialMemory:GetPlayerRecord(rawNameOrKey)
    if not self._seeded then
        self:SeedFromExistingHistory(false)
    end
    if type(rawNameOrKey) ~= "string" or rawNameOrKey == "" then
        return nil
    end
    local lk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(rawNameOrKey)
    if not lk then
        local p = Compat.ParseCharacterName and Compat.ParseCharacterName(rawNameOrKey)
        lk = p and p.lookupKey
    end
    if not lk then return nil end
    local tbl = self:GetMemoryBucket()
    return tbl[lk]
end

function SocialMemory:GetTooltipSummaryLine(rawNameOrKey)
    if not self:IsEnabled() then return nil end
    local s = ns.db and ns.db.settings
    if s and s.tooltipSocialHistory == false then
        return nil
    end
    local rec = self:GetPlayerRecord(rawNameOrKey)
    if type(rec) ~= "table" then
        return nil
    end
    local runs = tonumber(rec.runs) or 0
    local trades = tonumber(rec.trades) or 0
    local duels = tonumber(rec.duels) or 0
    if runs == 0 and trades == 0 and duels == 0 then
        return nil
    end
    local bits = {}
    if runs > 0 then
        bits[#bits + 1] = (runs == 1) and ("1 " .. L["Dungeon"]) or (tostring(runs) .. " " .. L["Dungeons"])
    end
    if trades > 0 then
        bits[#bits + 1] = (trades == 1) and ("1 " .. L["Trade"]) or (tostring(trades) .. " " .. L["Trades"])
    end
    if duels > 0 then
        bits[#bits + 1] = (duels == 1) and ("1 " .. L["Duel"]) or (tostring(duels) .. " " .. L["Duels"])
    end
    local sinceTxt = (rec.fAt and rec.fAt > 0) and (" · " .. L["Since %s"]:format(FormatShortDateText(rec.fAt))) or ""
    return "|cff6ec1e4" .. L["History"] .. ":|r " .. table.concat(bits, " · ") .. sinceTxt
end

function SocialMemory:GetPlayerTrades(rawNameOrKey)
    local lk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(rawNameOrKey)
    if not lk and type(rawNameOrKey) == "string" then
        lk = Compat.LowerUtf8 and Compat.LowerUtf8(rawNameOrKey) or rawNameOrKey:lower()
    end
    if not lk or lk == "" then return {} end
    local bucket = self:GetTradeHistoryBucket()
    local out = {}
    for i = 1, #bucket do
        local tr = bucket[i]
        if type(tr) == "table" and tr.pk == lk then
            out[#out + 1] = tr
        end
    end
    return out
end

function SocialMemory:GetTradeDirection(tr)
    if type(tr) ~= "table" then return "none" end
    local hasGave = (type(tr.g) == "table" and #tr.g > 0) or ((tonumber(tr.mg) or 0) > 0)
    local hasRec = (type(tr.r) == "table" and #tr.r > 0) or ((tonumber(tr.mr) or 0) > 0)
    if hasGave and hasRec then
        return "swap"
    elseif hasRec then
        return "received"
    elseif hasGave then
        return "gave"
    end
    return "none"
end

function SocialMemory:ComputeTradeStats(trades)
    local stats = {
        count = 0,
        goldIn = 0,
        goldOut = 0,
        netGold = 0,
        itemsGave = 0,
        itemsReceived = 0,
    }
    if type(trades) ~= "table" then
        return stats
    end
    stats.count = #trades
    for i = 1, #trades do
        local tr = trades[i]
        if type(tr) == "table" then
            stats.goldIn = stats.goldIn + (tonumber(tr.mr) or 0)
            stats.goldOut = stats.goldOut + (tonumber(tr.mg) or 0)
            if type(tr.g) == "table" then
                for _, it in ipairs(tr.g) do
                    stats.itemsGave = stats.itemsGave + (type(it) == "table" and math.max(1, tonumber(it.cnt) or 1) or 0)
                end
            end
            if type(tr.r) == "table" then
                for _, it in ipairs(tr.r) do
                    stats.itemsReceived = stats.itemsReceived + (type(it) == "table" and math.max(1, tonumber(it.cnt) or 1) or 0)
                end
            end
        end
    end
    stats.netGold = stats.goldIn - stats.goldOut
    return stats
end

function SocialMemory:BuildTradeChatShareText(tr)
    if type(tr) ~= "table" then return "" end
    local parts = {}
    local function BuildSide(lbl, items, copper)
        local subParts = {}
        if type(items) == "table" then
            for i = 1, #items do
                local it = items[i]
                if type(it) == "table" then
                    local info = self:ResolveTradeItemInfo(it)
                    if info.isEnchantService then
                        local gearTag = info.link or ("[" .. (info.targetItemName or "?") .. "]")
                        subParts[#subParts + 1] = "[" .. (info.enchant or "?") .. "] (" .. gearTag .. ")"
                    else
                        local linkTxt = info.link or ("[" .. (info.name or "?") .. "]")
                        local cntTxt = (info.count > 1) and (" x" .. tostring(info.count)) or ""
                        subParts[#subParts + 1] = linkTxt .. cntTxt
                    end
                end
            end
        end
        local cp = tonumber(copper) or 0
        if cp > 0 then
            local mStr = (Compat and Compat.FormatMoney) and Compat.FormatMoney(cp) or (tostring(math.floor(cp / 10000)) .. "g")
            subParts[#subParts + 1] = mStr
        end
        if #subParts > 0 then
            parts[#parts + 1] = lbl .. ": " .. table.concat(subParts, ", ")
        end
    end
    BuildSide(L["Gave"], tr.g, tr.mg)
    BuildSide(L["Received"], tr.r, tr.mr)
    local payload = table.concat(parts, " | ")
    if payload == "" then return "" end
    return string.format("%s (%s): %s", L["Trade"], tostring(tr.p or "?"), payload)
end

local function TradeMatchesFilterMode(self, tr, filterMode)
    if not filterMode or filterMode == "all" then
        return true
    end
    if filterMode == "gave" then
        return (type(tr.g) == "table" and #tr.g > 0) or ((tonumber(tr.mg) or 0) > 0)
    elseif filterMode == "received" then
        return (type(tr.r) == "table" and #tr.r > 0) or ((tonumber(tr.mr) or 0) > 0)
    elseif filterMode == "gold" then
        return ((tonumber(tr.mg) or 0) > 0) or ((tonumber(tr.mr) or 0) > 0)
    elseif filterMode == "enchant" then
        local function SideHasEnchant(side)
            if type(side) == "table" then
                for _, it in ipairs(side) do
                    if type(it) == "table" and type(it.enc) == "string" and it.enc ~= "" then
                        return true
                    end
                end
            end
            return false
        end
        return SideHasEnchant(tr.g) or SideHasEnchant(tr.r)
    end
    return true
end

function SocialMemory:TradeMatchesQuery(tr, qFold)
    if type(tr) ~= "table" then return false end
    if type(qFold) ~= "string" or qFold == "" then return true end
    local pLow = tr.p and (Compat.LowerUtf8 and Compat.LowerUtf8(tr.p) or tr.p:lower()) or ""
    local zLow = tr.z and (Compat.LowerUtf8 and Compat.LowerUtf8(tr.z) or tr.z:lower()) or ""
    local meLow = tr.me and (Compat.LowerUtf8 and Compat.LowerUtf8(tr.me) or tr.me:lower()) or ""
    if pLow:find(qFold, 1, true) or zLow:find(qFold, 1, true) or meLow:find(qFold, 1, true) then
        return true
    end
    if (tonumber(tr.mg) or 0) > 0 or (tonumber(tr.mr) or 0) > 0 then
        if qFold == "gold" or qFold == "ouro" or qFold == "oro" then
            return true
        end
    end
    local function SideMatchesQuery(side)
        if type(side) == "table" then
            for _, it in ipairs(side) do
                if type(it) == "table" then
                    local info = self:ResolveTradeItemInfo(it)
                    local iname = (info.name or "") .. " " .. (info.targetItemName or "") .. " " .. (it.n or "") .. " " .. (it.enc or "")
                    local iLow = Compat.LowerUtf8 and Compat.LowerUtf8(iname) or iname:lower()
                    if iLow:find(qFold, 1, true) then
                        return true
                    end
                end
            end
        end
        return false
    end
    if SideMatchesQuery(tr.g) or SideMatchesQuery(tr.r) then
        return true
    end
    return false
end

function SocialMemory:GetAllTrades(query, filterMode)
    local bucket = self:GetTradeHistoryBucket()
    local q = (type(query) == "string" and query ~= "") and (Compat.LowerUtf8 and Compat.LowerUtf8(query) or query:lower()) or nil
    local out = {}
    for i = 1, #bucket do
        local tr = bucket[i]
        if type(tr) == "table" and TradeMatchesFilterMode(self, tr, filterMode) and self:TradeMatchesQuery(tr, q) then
            out[#out + 1] = tr
        end
    end
    return out
end

function SocialMemory:GetRememberedPlayersList(query)
    if not self._seeded then
        self:SeedFromExistingHistory(false)
    end
    local tbl = self:GetMemoryBucket()
    local q = (type(query) == "string" and query ~= "") and (Compat.LowerUtf8 and Compat.LowerUtf8(query) or query:lower()) or nil
    local out = {}
    for _, rec in pairs(tbl) do
        if type(rec) == "table" and ((tonumber(rec.runs) or 0) > 0 or (tonumber(rec.trades) or 0) > 0 or (tonumber(rec.duels) or 0) > 0) then
            if not q then
                out[#out + 1] = rec
            else
                local nLow = rec.n and (Compat.LowerUtf8 and Compat.LowerUtf8(rec.n) or rec.n:lower()) or ""
                local zLow = rec.lZ and (Compat.LowerUtf8 and Compat.LowerUtf8(rec.lZ) or rec.lZ:lower()) or ""
                local sLow = rec.lSum and (Compat.LowerUtf8 and Compat.LowerUtf8(rec.lSum) or rec.lSum:lower()) or ""
                if nLow:find(q, 1, true) or zLow:find(q, 1, true) or sLow:find(q, 1, true) then
                    out[#out + 1] = rec
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local la, lb = tonumber(a.lAt) or 0, tonumber(b.lAt) or 0
        if la ~= lb then return la > lb end
        return tostring(a.n or "") < tostring(b.n or "")
    end)
    return out
end

function SocialMemory:FormatTradeSummaryText(tr)
    if type(tr) ~= "table" then return "" end
    local gaveTxt = FormatTradeItemsShort(tr.g, tr.mg, 2)
    local gotTxt = FormatTradeItemsShort(tr.r, tr.mr, 2)
    local parts = {}
    if gaveTxt ~= "" then
        parts[#parts + 1] = "|cffffa657" .. L["Gave"] .. ":|r " .. gaveTxt
    end
    if gotTxt ~= "" then
        parts[#parts + 1] = "|cff56d364" .. L["Received"] .. ":|r " .. gotTxt
    end
    return table.concat(parts, "   |cff6e7681||r   ")
end

function SocialMemory:GetTradeById(tradeId)
    if not tradeId then return nil end
    local bucket = self:GetTradeHistoryBucket()
    for i = 1, #bucket do
        if type(bucket[i]) == "table" and bucket[i].id == tradeId then
            return bucket[i]
        end
    end
    return nil
end

function SocialMemory:DeleteTrade(tradeId)
    if not tradeId then return false end
    local bucket = self:GetTradeHistoryBucket()
    for i = 1, #bucket do
        if type(bucket[i]) == "table" and bucket[i].id == tradeId then
            local targetPk = bucket[i].pk
            table.remove(bucket, i)
            if targetPk and targetPk ~= "" then
                local tbl = self:GetMemoryBucket()
                local rec = tbl[targetPk]
                if type(rec) == "table" then
                    if (tonumber(rec.trades) or 0) > 0 then
                        rec.trades = math.max(0, (tonumber(rec.trades) or 0) - 1)
                    end
                    if type(rec.events) == "table" then
                        for ei = #rec.events, 1, -1 do
                            local ev = rec.events[ei]
                            if type(ev) == "table" and ev.tradeId == tradeId then
                                table.remove(rec.events, ei)
                            end
                        end
                        local latest = rec.events[1]
                        if type(latest) == "table" then
                            rec.lAt = tonumber(latest.ts) or rec.lAt
                            rec.lZ = latest.zone or rec.lZ
                            rec.lSum = latest.text or rec.lSum
                        else
                            rec.lZ = nil
                            rec.lSum = nil
                        end
                    end
                    if (tonumber(rec.runs) or 0) == 0 and (tonumber(rec.trades) or 0) == 0 and (tonumber(rec.duels) or 0) == 0 and (#(rec.events or {}) == 0) then
                        tbl[targetPk] = nil
                    end
                end
            end
            ns:Emit("SOCIAL_MEMORY_UPDATED")
            return true
        end
    end
    return false
end

function SocialMemory:ClearPlayerHistory(rawNameOrKey)
    local lk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(rawNameOrKey)
    if not lk and type(rawNameOrKey) == "string" then
        lk = Compat.LowerUtf8 and Compat.LowerUtf8(rawNameOrKey) or rawNameOrKey:lower()
    end
    if not lk or lk == "" then return false end
    local tbl = self:GetMemoryBucket()
    tbl[lk] = nil
    local trades = self:GetTradeHistoryBucket()
    for i = #trades, 1, -1 do
        if type(trades[i]) == "table" and trades[i].pk == lk then
            table.remove(trades, i)
        end
    end
    ns:Emit("SOCIAL_MEMORY_UPDATED")
    return true
end

function SocialMemory:ClearAll(scopeMode)
    if scopeMode == "trades" then
        local trades = self:GetTradeHistoryBucket()
        for i = #trades, 1, -1 do
            trades[i] = nil
        end
        local tbl = self:GetMemoryBucket()
        for pk, rec in pairs(tbl) do
            if type(rec) == "table" then
                rec.trades = 0
                if type(rec.events) == "table" then
                    for ei = #rec.events, 1, -1 do
                        local ev = rec.events[ei]
                        if type(ev) == "table" and ev.kind == "trade" then
                            table.remove(rec.events, ei)
                        end
                    end
                    local latest = rec.events[1]
                    if type(latest) == "table" then
                        rec.lAt = tonumber(latest.ts) or rec.lAt
                        rec.lZ = latest.zone or rec.lZ
                        rec.lSum = latest.text or rec.lSum
                    else
                        rec.lZ = nil
                        rec.lSum = nil
                    end
                end
                if (tonumber(rec.runs) or 0) == 0 and (tonumber(rec.duels) or 0) == 0 and (#(rec.events or {}) == 0) then
                    tbl[pk] = nil
                end
            end
        end
    else
        local tbl = self:GetMemoryBucket()
        for k in pairs(tbl) do
            tbl[k] = nil
        end
        local trades = self:GetTradeHistoryBucket()
        for i = #trades, 1, -1 do
            trades[i] = nil
        end
    end
    ns:Emit("SOCIAL_MEMORY_UPDATED")
    return true
end

local function CaptureTradeSlotList(isPlayerSide, outOtherSideEnchants)
    local items = {}
    local infoFn = isPlayerSide and _G.GetTradePlayerItemInfo or _G.GetTradeTargetItemInfo
    local linkFn = isPlayerSide and _G.GetTradePlayerItemLink or _G.GetTradeTargetItemLink
    if type(infoFn) ~= "function" then
        return items
    end
    for slot = 1, MAX_TRADE_ITEMS do
        local okInfo, rawName, rawTexture, rawQty, rawQual, raw5, raw6 = pcall(infoFn, slot)
        if okInfo then
            local nameStr = Safe.String(rawName)
            local texVal = Safe.Number(rawTexture) or Safe.String(rawTexture)
            local qty = Safe.Number(rawQty) or 1
            local qual = Safe.Number(rawQual) or 1
            -- Player slot returns enchantment in #5 (before canLoseTransmog); Target returns isUsable (#5) then enchant (#6).
            local encStr = isPlayerSide and (Safe.String(raw5) or Safe.String(raw6)) or (Safe.String(raw6) or Safe.String(raw5))
            local rawLink = nil
            if type(linkFn) == "function" then
                local okLnk, lVal = pcall(linkFn, slot)
                if okLnk then
                    rawLink = Safe.String(lVal)
                end
            end
            if (nameStr and nameStr ~= "") or (encStr and encStr ~= "") or (rawLink and rawLink ~= "") then
                local cleanLink = SanitizeTradeItemLink(rawLink)
                local itemID = 0
                if cleanLink then
                    local idMatch = cleanLink:match("Hitem:(%d+)")
                    itemID = tonumber(idMatch) or 0
                end
                local plainName = ExtractPlainItemName(cleanLink, nameStr)
                if itemID > 0 then
                    SaveCatalogItemMeta(itemID, plainName, texVal, qual, nil, nil, nil)
                end
                if slot == 7 then
                    -- Slot 7 ("Will not be traded"): partner enchants YOUR slot 7 (Received); YOU enchant PARTNER's slot 7 (Gave).
                    if encStr and encStr ~= "" and type(outOtherSideEnchants) == "table" then
                        outOtherSideEnchants[#outOtherSideEnchants + 1] = {
                            id = 0,
                            n = plainName,
                            q = qual,
                            cnt = 1,
                            lnk = cleanLink,
                            tex = texVal,
                            enc = encStr,
                        }
                    end
                else
                    items[#items + 1] = {
                        id = itemID,
                        n = plainName,
                        q = qual,
                        cnt = math.max(1, math.floor(qty)),
                        lnk = cleanLink,
                        tex = texVal,
                        enc = (encStr and encStr ~= "") and encStr or nil,
                    }
                end
            end
        end
    end
    return items
end

local function DraftHasPayload(pMoney, tMoney, pItems, tItems)
    return (pMoney or 0) > 0 or (tMoney or 0) > 0 or #(pItems or {}) > 0 or #(tItems or {}) > 0
end

local function SnapshotActiveTrade(self)
    local draft = self._activeTrade
    if not draft or draft.committed then return end
    if (not draft.partner or draft.partner == "" or draft.partner == "Unknown") and UnitName then
        local npcGuid = UnitGUID and Safe.String(Safe.Call(UnitGUID, "NPC")) or draft.partnerGuid
        local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("NPC", npcGuid, nil, true)
        local npcName = (resolved and resolved.fullName)
            or Safe.String(Safe.Call(UnitName, "NPC"))
            or (_G.TradeFrameRecipientNameText and _G.TradeFrameRecipientNameText.GetText and Safe.String(Safe.Call(_G.TradeFrameRecipientNameText.GetText, _G.TradeFrameRecipientNameText)))
            or nil
        if npcName and npcName ~= "Unknown" and IsValidCharacterName(npcName) then
            draft.partner = npcName
            draft.partnerGuid = npcGuid or draft.partnerGuid
        end
    end
    local pMoney = _G.GetPlayerTradeMoney and NormalizeMoneyCopper(Safe.Call(_G.GetPlayerTradeMoney)) or (draft.playerMoney or 0)
    local tMoney = _G.GetTargetTradeMoney and NormalizeMoneyCopper(Safe.Call(_G.GetTargetTradeMoney)) or (draft.targetMoney or 0)
    local pEnchants, tEnchants = {}, {}
    local pBase = CaptureTradeSlotList(true, tEnchants)
    local tBase = CaptureTradeSlotList(false, pEnchants)
    for i = 1, #pEnchants do pBase[#pBase + 1] = pEnchants[i] end
    for i = 1, #tEnchants do tBase[#tBase + 1] = tEnchants[i] end

    if DraftHasPayload(pMoney, tMoney, pBase, tBase) then
        draft.playerMoney = pMoney
        draft.targetMoney = tMoney
        draft.playerItems = pBase
        draft.targetItems = tBase
        draft._lastNonEmpty = {
            playerMoney = pMoney,
            targetMoney = tMoney,
            playerItems = pBase,
            targetItems = tBase,
        }
    elseif not draft.playerAccept and not draft.targetAccept then
        -- Only wipe snapshot if both players have explicitly unlocked/unaccepted and cleared all slots.
        draft.playerMoney = 0
        draft.targetMoney = 0
        draft.playerItems = pBase
        draft.targetItems = tBase
        draft._lastNonEmpty = nil
        draft.bothAcceptedAt = nil
    end
end

local function CommitTradeDraft(self, draft)
    if not draft or draft.committed then return false end
    if not (self:IsTradeHistoryEnabled() or self:IsEnabled()) then
        draft.committed = true
        return false
    end
    if not DraftHasPayload(draft.playerMoney, draft.targetMoney, draft.playerItems, draft.targetItems)
        and type(draft._lastNonEmpty) == "table"
    then
        draft.playerMoney = draft._lastNonEmpty.playerMoney
        draft.targetMoney = draft._lastNonEmpty.targetMoney
        draft.playerItems = draft._lastNonEmpty.playerItems
        draft.targetItems = draft._lastNonEmpty.targetItems
    end
    local hasItemsOrMoney = DraftHasPayload(draft.playerMoney, draft.targetMoney, draft.playerItems, draft.targetItems)
    if not hasItemsOrMoney then
        draft.committed = true
        return false
    end

    local lk, disp = ResolveCharIdentity(draft.partner, draft.partnerGuid)
    if not lk or not disp then
        draft.committed = true
        return false
    end

    local now = time()
    local function BuildSideSig(items)
        if type(items) ~= "table" or #items == 0 then return "" end
        local parts = {}
        for i = 1, #items do
            local it = items[i]
            if type(it) == "table" then
                parts[#parts + 1] = tostring(it.id or 0) .. ":" .. tostring(it.n or "") .. ":" .. tostring(it.cnt or 1) .. ":" .. tostring(it.enc or "")
            end
        end
        return table.concat(parts, ";")
    end
    local sig = lk .. "|" .. tostring(draft.playerMoney or 0) .. "|" .. tostring(draft.targetMoney or 0)
        .. "|" .. BuildSideSig(draft.playerItems) .. "|" .. BuildSideSig(draft.targetItems)
    if self._recentTradeSig == sig and math.abs(now - (self._recentTradeSigAt or 0)) <= 4 then
        draft.committed = true
        return false
    end
    self._recentTradeSig = sig
    self._recentTradeSigAt = now
    draft.committed = true

    local meName, meClass = GetMyFullNameAndClass()
    local tradeId = tostring(now) .. "-" .. tostring(math.random(1000, 9999))
    local trRec = {
        id = tradeId,
        ts = now,
        z = draft.zone or "",
        p = disp,
        pk = lk,
        pc = draft.partnerClass,
        me = meName,
        mc = meClass,
        mg = (draft.playerMoney or 0) > 0 and draft.playerMoney or nil,
        mr = (draft.targetMoney or 0) > 0 and draft.targetMoney or nil,
        g = (#(draft.playerItems or {}) > 0) and draft.playerItems or nil,
        r = (#(draft.targetItems or {}) > 0) and draft.targetItems or nil,
    }

    if self:IsTradeHistoryEnabled() then
        local bucket = self:GetTradeHistoryBucket()
        table.insert(bucket, 1, trRec)
        while #bucket > MAX_TRADE_HISTORY do
            table.remove(bucket)
        end
    end

    if self:IsEnabled() then
        local memRec = self:EnsurePlayerRecord(disp, {
            ts = now,
            zone = draft.zone,
            guid = draft.partnerGuid,
            classFile = draft.partnerClass,
            kind = "trade",
            summary = L["Trade"],
        })
        if memRec then
            memRec.trades = (tonumber(memRec.trades) or 0) + 1
            local lineSub = self:FormatTradeSummaryText(trRec)
            AppendTimelineEvent(memRec, {
                ts = now,
                kind = "trade",
                zone = draft.zone,
                text = L["Trade"],
                sub = lineSub ~= "" and lineSub or nil,
                tradeId = tradeId,
            })
        end
    end

    if Store and Store.RecordCharacterInteraction then
        Store:RecordCharacterInteraction(disp, "social", { ts = now, zone = draft.zone, guid = draft.partnerGuid })
    end
    ns:Emit("SOCIAL_MEMORY_UPDATED")
    self:MaybeShowFirstEventPrompt(L["Trade"], disp)
    return true
end

local function OnTradeShow()
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then
        return
    end
    if not (SocialMemory:IsTradeHistoryEnabled() or SocialMemory:IsEnabled()) then
        return
    end
    local npcGuid = UnitGUID and Safe.String(Safe.Call(UnitGUID, "NPC")) or nil
    local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("NPC", npcGuid, nil, true)
    local npcName = (resolved and resolved.fullName)
        or (UnitName and Safe.String(Safe.Call(UnitName, "NPC")))
        or (_G.TradeFrameRecipientNameText and _G.TradeFrameRecipientNameText.GetText and Safe.String(Safe.Call(_G.TradeFrameRecipientNameText.GetText, _G.TradeFrameRecipientNameText)))
        or nil
    if npcName == "Unknown" then npcName = nil end
    if npcName and not IsValidCharacterName(npcName) then
        SocialMemory._activeTrade = nil
        return
    end
    local npcClass = nil
    if UnitClass then
        local _, rawCls = Safe.Call(UnitClass, "NPC")
        npcClass = Safe.String(rawCls)
    end
    local zone = (Compat.CurrentZoneName and Compat.CurrentZoneName()) or ""
    SocialMemory._pendingClosingTrade = nil
    SocialMemory._activeTrade = {
        partner = npcName,
        partnerGuid = npcGuid,
        partnerClass = npcClass,
        zone = zone,
        startedAt = time(),
        playerMoney = 0,
        targetMoney = 0,
        playerItems = {},
        targetItems = {},
        playerAccept = false,
        targetAccept = false,
        committed = false,
    }
    SnapshotActiveTrade(SocialMemory)
end

local function OnTradeUpdated()
    if SocialMemory._activeTrade and not SocialMemory._activeTrade.committed then
        SnapshotActiveTrade(SocialMemory)
    end
end

local function InterpretAcceptArg(val)
    local b = Safe.Bool(val)
    if b ~= nil then return b end
    local n = Safe.Number(val)
    if n ~= nil then return (n == 1) end
    return nil
end

local function OnTradeAcceptUpdate(_, _, playerAgreed, targetAgreed)
    local draft = SocialMemory._activeTrade
    if not draft or draft.committed then return end
    local pAcc = InterpretAcceptArg(playerAgreed)
    local tAcc = InterpretAcceptArg(targetAgreed)
    if pAcc ~= nil then draft.playerAccept = pAcc end
    if tAcc ~= nil then draft.targetAccept = tAcc end
    if draft.playerAccept and draft.targetAccept then
        draft.bothAcceptedAt = time()
    end
    SnapshotActiveTrade(SocialMemory)
end

local function OnTradeClosed()
    local draft = SocialMemory._activeTrade
    if not draft then return end
    SocialMemory._activeTrade = nil
    local hasAny = DraftHasPayload(draft.playerMoney, draft.targetMoney, draft.playerItems, draft.targetItems)
        or type(draft._lastNonEmpty) == "table"
    -- Keep draft briefly awaiting ERR_TRADE_COMPLETE regardless of whether targetAccept fired before close.
    if not draft.committed and not draft.cancelled and hasAny then
        SocialMemory._pendingClosingTrade = draft
        if C_Timer and C_Timer.After then
            if draft.bothAcceptedAt then
                C_Timer.After(0.55, function()
                    if SocialMemory._pendingClosingTrade == draft and not draft.committed and not draft.cancelled then
                        SocialMemory._pendingClosingTrade = nil
                        CommitTradeDraft(SocialMemory, draft)
                    end
                end)
            end
            C_Timer.After(4.0, function()
                if SocialMemory._pendingClosingTrade == draft then
                    SocialMemory._pendingClosingTrade = nil
                end
            end)
        end
    end
end

local function TryHandleTradeCompletionMessage(errId, msg)
    local completeStr = Safe.String(_G.ERR_TRADE_COMPLETE)
    if not msg and errId and _G.GetGameMessageInfo then
        msg = Safe.String(Safe.Call(_G.GetGameMessageInfo, errId))
    end
    if type(msg) == "string" and Compat and Compat.Trim then
        msg = Compat.Trim(msg)
    end
    local isComplete = (completeStr and completeStr ~= "" and msg == completeStr)
        or (_G.LE_GAME_ERR_TRADE_COMPLETE ~= nil and errId == _G.LE_GAME_ERR_TRADE_COMPLETE)
    if isComplete then
        local targetDraft = SocialMemory._activeTrade or SocialMemory._pendingClosingTrade
        SocialMemory._pendingClosingTrade = nil
        if targetDraft and not targetDraft.committed and not targetDraft.cancelled then
            if targetDraft == SocialMemory._activeTrade then
                SnapshotActiveTrade(SocialMemory)
            end
            CommitTradeDraft(SocialMemory, targetDraft)
        end
        return true
    end
    local cancelKeys = {
        "ERR_TRADE_CANCELLED",
        "ERR_TRADE_BAG_FULL",
        "ERR_TRADE_TARGET_BAG_FULL",
        "ERR_TRADE_MAX_COUNT_EXCEEDED",
        "ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED",
        "ERR_TRADE_GROUND_ITEM",
        "ERR_TRADE_BOUND_ITEM",
        "ERR_TRADE_QUEST_ITEM",
    }
    local isCancelled = (_G.LE_GAME_ERR_TRADE_CANCELLED ~= nil and errId == _G.LE_GAME_ERR_TRADE_CANCELLED)
    if not isCancelled and msg then
        for i = 1, #cancelKeys do
            local cs = Safe.String(_G[cancelKeys[i]])
            if cs and cs ~= "" and msg == cs then
                isCancelled = true
                break
            end
        end
    end
    if isCancelled then
        if SocialMemory._pendingClosingTrade then
            SocialMemory._pendingClosingTrade.cancelled = true
            SocialMemory._pendingClosingTrade.committed = true
        end
        SocialMemory._pendingClosingTrade = nil
        if SocialMemory._activeTrade then
            SocialMemory._activeTrade.cancelled = true
            SocialMemory._activeTrade.committed = true
        end
        return true
    end
    return false
end

local function OnUiInfoMessage(_, _, msgType, rawMsg)
    local msg = Safe.String(rawMsg) or Safe.String(msgType)
    local errId = Safe.Number(msgType)
    TryHandleTradeCompletionMessage(errId, msg)
end

local function MatchesMeForDuel(rawName)
    if type(rawName) ~= "string" or rawName == "" then return false end
    local clean = Compat.Trim and Compat.Trim(rawName) or rawName
    return Compat.IsMe and Compat.IsMe(clean) == true or false
end

local function OnSystemMessage(_, _, rawText)
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then return end
    local text = Safe.String(rawText)
    if not text or text == "" then return end
    if TryHandleTradeCompletionMessage(nil, text) then
        return
    end
    if not SocialMemory:IsEnabled() then return end
    local patterns = BuildDuelPatterns()
    for i = 1, #patterns do
        local def = patterns[i]
        local c1, c2 = text:match(def.pattern)
        if c1 and c2 then
            local fields = {}
            if def.order and def.order[1] then fields[def.order[1]] = c1 end
            if def.order and def.order[2] then fields[def.order[2]] = c2 end
            local winner = fields.winner
            local loser = fields.loser
            if winner and loser then
                local iWon = MatchesMeForDuel(winner)
                local iLost = (not iWon) and MatchesMeForDuel(loser)
                if iWon or iLost then
                    local opp = iWon and loser or winner
                    local cleanOpp = Compat.Trim and Compat.Trim(opp) or opp
                    SocialMemory:RecordDuelResult(cleanOpp, iWon == true)
                end
            end
            return
        end
    end
end

function SocialMemory:SyncEvents()
    local wantAny = self:IsEnabled() or self:IsTradeHistoryEnabled()
    if wantAny and not self._eventsActive then
        self._eventsActive = true
        ns.RegisterEvent(self, "TRADE_SHOW", OnTradeShow)
        ns.RegisterEvent(self, "TRADE_PLAYER_ITEM_CHANGED", OnTradeUpdated)
        ns.RegisterEvent(self, "TRADE_TARGET_ITEM_CHANGED", OnTradeUpdated)
        ns.RegisterEvent(self, "TRADE_MONEY_CHANGED", OnTradeUpdated)
        ns.RegisterEvent(self, "TRADE_ACCEPT_UPDATE", OnTradeAcceptUpdate)
        ns.RegisterEvent(self, "TRADE_CLOSED", OnTradeClosed)
        ns.RegisterEvent(self, "UI_INFO_MESSAGE", OnUiInfoMessage)
        ns.RegisterEvent(self, "UI_ERROR_MESSAGE", OnUiInfoMessage)
        ns.RegisterEvent(self, "CHAT_MSG_SYSTEM", OnSystemMessage)
    elseif (not wantAny) and self._eventsActive then
        self._eventsActive = false
        ns.UnregisterEvent(self, "TRADE_SHOW")
        ns.UnregisterEvent(self, "TRADE_PLAYER_ITEM_CHANGED")
        ns.UnregisterEvent(self, "TRADE_TARGET_ITEM_CHANGED")
        ns.UnregisterEvent(self, "TRADE_MONEY_CHANGED")
        ns.UnregisterEvent(self, "TRADE_ACCEPT_UPDATE")
        ns.UnregisterEvent(self, "TRADE_CLOSED")
        ns.UnregisterEvent(self, "UI_INFO_MESSAGE")
        ns.UnregisterEvent(self, "UI_ERROR_MESSAGE")
        ns.UnregisterEvent(self, "CHAT_MSG_SYSTEM")
    end
end

function SocialMemory:Init()
    if self:IsEnabled() or self:IsTradeHistoryEnabled() then
        self:SeedFromExistingHistory(false)
    end
    self:SyncEvents()
    ns:On("SETTINGS_UPDATED", function()
        SocialMemory:SyncEvents()
        if (SocialMemory:IsEnabled() or SocialMemory:IsTradeHistoryEnabled()) and not SocialMemory._seeded then
            SocialMemory:SeedFromExistingHistory(false)
        end
    end)
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        if not (SocialMemory:IsEnabled() or SocialMemory:IsTradeHistoryEnabled()) then
            return
        end
        SocialMemory._seeded = false
        SocialMemory:SeedFromExistingHistory(false)
    end)
end

function SocialMemory:TrimRuntimeCaches(hardTrim)
    if resolvedItemCacheCount > (hardTrim and 1 or 40) then
        resolvedItemCache = {}
        resolvedItemCacheCount = 0
    end
    local memRoot = ns.db and ns.db.socialMemory
    if type(memRoot) == "table" then
        for _, scopeTbl in pairs(memRoot) do
            if type(scopeTbl) == "table" then
                local cnt = 0
                local rows = nil
                for k, rec in pairs(scopeTbl) do
                    cnt = cnt + 1
                    if type(rec) == "table" and type(rec.events) == "table" and #rec.events > MAX_PLAYER_EVENTS then
                        for i = #rec.events, MAX_PLAYER_EVENTS + 1, -1 do
                            rec.events[i] = nil
                        end
                    end
                end
                if cnt > MAX_MEMORY_PLAYERS then
                    rows = {}
                    for k, rec in pairs(scopeTbl) do
                        rows[#rows + 1] = { k = k, ts = (type(rec) == "table" and tonumber(rec.lAt)) or 0 }
                    end
                    table.sort(rows, function(a, b)
                        if a.ts ~= b.ts then return a.ts > b.ts end
                        return tostring(a.k) < tostring(b.k)
                    end)
                    for i = MAX_MEMORY_PLAYERS + 1, #rows do
                        scopeTbl[rows[i].k] = nil
                    end
                end
            end
        end
    end
    local tradeRoot = ns.db and ns.db.tradeHistory
    if type(tradeRoot) == "table" then
        for _, bucket in pairs(tradeRoot) do
            if type(bucket) == "table" and #bucket > MAX_TRADE_HISTORY then
                for i = #bucket, MAX_TRADE_HISTORY + 1, -1 do
                    bucket[i] = nil
                end
            end
        end
    end
end
