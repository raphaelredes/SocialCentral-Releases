local _, ns = ...

-- Secret-value and WoW: Forever (16001 / Project Camelot) compatibility layer.
-- Protects unit/chat/who reads against 12.x secret values and normalizes
-- Forever's backend shard labels (CAMWOWUS1Realm2PvP -> camwowus1realmpvp)
-- plus Name / Name-Surname identities.

local Safe = {}
local Compat = {}
ns.Safe = Safe
ns.Compat = Compat

function Safe.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) or false
end

function Safe.CanAccess(value)
    if value == nil then return false end
    if Safe.IsSecret(value) then return false end
    if canaccessvalue ~= nil then
        local ok, accessible = pcall(canaccessvalue, value)
        return ok and accessible == true
    end
    return true
end

function Safe.Value(value)
    if not Safe.CanAccess(value) then return nil end
    return value
end

function Safe.String(value)
    value = Safe.Value(value)
    if type(value) ~= "string" or value == "" then return nil end
    return value
end

function Safe.Number(value)
    value = Safe.Value(value)
    if type(value) ~= "number" then return nil end
    return value
end

function Safe.Bool(value)
    value = Safe.Value(value)
    if type(value) ~= "boolean" then return nil end
    return value
end

local function SafeIndexMethod(tbl, key)
    return tbl[key]
end

--- Invoke a method on a UI frame or Blizzard manager returning a boolean, failing safely on secret values.
function Safe.MethodBool(obj, methodName, ...)
    if type(obj) ~= "table" or Safe.IsSecret(obj) or type(methodName) ~= "string" then return nil end
    local okFn, fn = pcall(SafeIndexMethod, obj, methodName)
    if not okFn or type(fn) ~= "function" then return nil end
    local ok, val = pcall(fn, obj, ...)
    if not ok then return nil end
    return Safe.Bool(val)
end

function Safe.XY(pos)
    if not Safe.CanAccess(pos) or type(pos) ~= "table" then return nil, nil end
    local x, y = Safe.Number(pos.x), Safe.Number(pos.y)
    if (not x or not y) and type(pos.GetXY) == "function" then
        local ok, rx, ry = pcall(pos.GetXY, pos)
        if ok then
            x, y = Safe.Number(rx), Safe.Number(ry)
        end
    end
    return x, y
end

function Safe.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return nil end
    return Safe.Value(a), Safe.Value(b), Safe.Value(c)
end

--- Invoke a Blizzard API expected to return a table, checking secret/table access without passing a table to scalar canaccessvalue.
function Safe.TableCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, tbl = pcall(fn, ...)
    if not ok or tbl == nil then return nil end
    if Safe.IsSecret(tbl) then return nil end
    if _G.issecrettable ~= nil then
        local okSt, isSecT = pcall(_G.issecrettable, tbl)
        if okSt and isSecT == true then return nil end
    end
    if _G.canaccesstable ~= nil then
        local okAt, accT = pcall(_G.canaccesstable, tbl)
        if not okAt or accT ~= true then return nil end
    end
    if type(tbl) ~= "table" then return nil end
    return tbl
end

local function ReadFieldRaw(obj, key)
    return obj[key]
end

--- Zero-closure secret-safe field read (returns ok, value without allocating a closure per pcall).
function Safe.Field(obj, key)
    if obj == nil or Safe.IsSecret(obj) then return false, nil end
    local ok, val = pcall(ReadFieldRaw, obj, key)
    if not ok then return false, nil end
    return true, val
end

local cachedRealm
local cachedRealmIsLive = false

local function Plain(text)
    return (text:gsub("[%s%-']", "")):lower()
end

function Compat.Plain(text)
    if type(text) ~= "string" then return "" end
    return Plain(text)
end

local function LooksLikeServerRealm(raw)
    if type(raw) ~= "string" or raw == "" then return false end
    local p = Plain(raw)
    if p == "" then return false end
    if p:sub(1, 6) == "camwow" then return true end
    if p:find("realm", 1, true) then return true end
    local lastByte = p:byte(#p)
    -- Only strings ending in 'p' (112), 'e' (101), or 'l' (108) can end in pvp/pve/normal.
    if (lastByte == 112 or lastByte == 101 or lastByte == 108) and #p >= 3 then
        if p:match("rppvp$") or p:match("rppve$") or p:match("rpnormal$")
            or p:match("pvp$") or p:match("pve$") or p:match("normal$") then
            return true
        end
    end
    return false
end

Compat.LooksLikeServerRealm = LooksLikeServerRealm

local realmPoolCache = {}
local realmPoolCacheCount = 0

-- Collapse numbered Forever shard/cluster realms into a single ruleset pool key:
-- "CAMWOWUS1Realm6PvP" and "CAMWOWUS2Realm4PvP" -> "camwowrealmpvp",
-- "CAMWOWUS2Realm1PvE" and "CAMWOWUS1Realm3Normal" -> "camwowrealmpve",
-- keeping PvE, PvP, RP-PvP, RP-PvE, and RP worlds strictly separated while
-- surviving dynamic Forever cluster/shard rotations (US1/US2/US3/SA1...).
local function NormalizeRealmPoolKey(realmName)
    if type(realmName) ~= "string" or realmName == "" then
        return "default"
    end
    local cached = realmPoolCache[realmName]
    if cached then return cached end
    local plain = Plain(realmName)
    if plain == "" then return "default" end
    local key = plain
    local function normalizeRulesetTag(t)
        if t == "normal" then return "pve" end
        if t == "rpnormal" then return "rppve" end
        if t == "rppvp" or t == "rppve" or t == "pvp" or t == "pve" or t == "rp" then
            return t
        end
        return nil
    end
    if plain:sub(1, 6) == "camwow" then
        local rawTag = plain:match("^camwow.-realm%d*(%a+)$")
            or plain:match("^camwow.-(rppvp)$")
            or plain:match("^camwow.-(rppve)$")
            or plain:match("^camwow.-(rpnormal)$")
            or plain:match("^camwow.-(pvp)$")
            or plain:match("^camwow.-(pve)$")
            or plain:match("^camwow.-(normal)$")
        local normTag = rawTag and normalizeRulesetTag(rawTag) or nil
        if normTag then
            key = "camwowrealm" .. normTag
        end
    else
        local base, tag = plain:match("^(.-)realm%d+(%a+)$")
        if tag then
            local normTag = normalizeRulesetTag(tag)
            if normTag then
                key = (base or "") .. "realm" .. normTag
            end
        else
            local basePlain, tagOnly = plain:match("^(.-)realm(%a+)$")
            local normTag = tagOnly and normalizeRulesetTag(tagOnly) or nil
            if normTag then
                key = (basePlain or "") .. "realm" .. normTag
            end
        end
    end
    if realmPoolCacheCount >= 64 then
        realmPoolCache = {}
        realmPoolCacheCount = 0
    end
    realmPoolCache[realmName] = key
    realmPoolCacheCount = realmPoolCacheCount + 1
    return key
end

local function IsKnownPlayerSurnameCandidate(cand)
    if type(cand) ~= "string" or cand == "" then return false end
    if LooksLikeServerRealm(cand) then return false end
    local pCand = Plain(cand)
    if pCand == "" then return false end
    local db = ns and ns.db
    local alts = db and db.alts
    if type(alts) == "table" then
        local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))
        local myRec = myGuid and alts["guid:" .. myGuid]
        if type(myRec) == "table" then
            if type(myRec.surname) == "string" and myRec.surname ~= "" and Plain(myRec.surname) == pCand then
                return true
            end
            if type(myRec.realmName) == "string" and myRec.realmName ~= "" and Plain(myRec.realmName) == pCand and not LooksLikeServerRealm(myRec.realmName) then
                return true
            end
        end
        local myFirst = Safe.String(Safe.Call(UnitName, "player"))
        local pFirst = myFirst and Plain(myFirst) or nil
        for _, rec in pairs(alts) do
            if type(rec) == "table" and type(rec.surname) == "string" and rec.surname ~= "" then
                local recFirst = rec.firstName or rec.name
                if pFirst and type(recFirst) == "string" and Plain(recFirst) == pFirst and Plain(rec.surname) == pCand then
                    return true
                end
            end
        end
    end
    return false
end

local function TryLiveServerRealm()
    local norm = Safe.String(Safe.Call(GetNormalizedRealmName))
    if norm and norm ~= "" and not IsKnownPlayerSurnameCandidate(norm) then
        return norm
    end
    local raw = Safe.String(Safe.Call(GetRealmName))
    if raw and raw ~= "" then
        local compact = raw:gsub("[%s%-]", "")
        if compact ~= "" and not IsKnownPlayerSurnameCandidate(compact) then
            return compact
        end
    end
    -- On Forever (16001), UnitFullName("player") returns (FirstName, Surname) when realm APIs are nil;
    -- only accept its 2nd return when it unambiguously looks like a real server/realm identifier.
    local _, unitRealm = Safe.Call(UnitFullName, "player")
    unitRealm = Safe.String(unitRealm)
    if unitRealm and unitRealm ~= "" and LooksLikeServerRealm(unitRealm) and not IsKnownPlayerSurnameCandidate(unitRealm) then
        return unitRealm
    end
    return nil
end

local function CountTableEntries(tbl)
    if type(tbl) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(tbl) do
        n = n + 1
    end
    return n
end

local function ResolveSavedRealmFallback()
    local db = ns and ns.db
    if type(db) ~= "table" then return nil end
    local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))
    local alts = db.alts
    local myRec = (myGuid and type(alts) == "table") and alts["guid:" .. myGuid] or nil
    if type(myRec) == "table" then
        local cands = { myRec.realmName, myRec.realmRaw, myRec.realmPool }
        for i = 1, 3 do
            local cand = cands[i]
            if type(cand) == "string" and cand ~= "" and LooksLikeServerRealm(cand) and not IsKnownPlayerSurnameCandidate(cand) then
                return (cand:gsub("[%s%-]", ""))
            end
        end
    end

    local myFac
    if UnitFactionGroup then
        local ok, eng = pcall(UnitFactionGroup, "player")
        if ok then
            eng = Safe.String(eng)
            if eng == "Horde" or eng == "Alliance" then
                myFac = eng
            end
        end
    end
    local myGuild = Safe.String(Safe.Call(GetGuildInfo, "player"))
        or (type(myRec) == "table" and type(myRec.guild) == "string" and myRec.guild ~= "" and myRec.guild or nil)

    if type(alts) == "table" and myGuild and myGuild ~= "" then
        for _, rec in pairs(alts) do
            if type(rec) == "table" and rec.guild == myGuild and (not myFac or not rec.faction or rec.faction == myFac) then
                local cands = { rec.realmName, rec.realmRaw, rec.realmPool }
                for i = 1, 3 do
                    local cand = cands[i]
                    if type(cand) == "string" and cand ~= "" and LooksLikeServerRealm(cand) then
                        return (cand:gsub("[%s%-]", ""))
                    end
                end
            end
        end
    end

    -- Fallback: pick the most populated real-realm saved scope matching this faction so updates/reloads never open an empty phantom world.
    if myFac then
        local poolScores = {}
        local bestPool, bestScore = nil, 0
        for _, field in ipairs({ "watchlist", "chatHistory", "socialMeta", "addonPeers", "recentCompanions" }) do
            local root = db[field]
            if type(root) == "table" then
                local weight = (field == "watchlist" or field == "chatHistory") and 10 or 3
                for scopeKey, sub in pairs(root) do
                    if type(scopeKey) == "string" and type(sub) == "table" then
                        local pool, fac = scopeKey:match("^([^:]+):(.+)$")
                        if pool and fac == myFac and LooksLikeServerRealm(pool) then
                            local normPool = NormalizeRealmPoolKey(pool)
                            local cnt = CountTableEntries(sub)
                            if cnt > 0 then
                                local total = (poolScores[normPool] or 0) + (cnt * weight)
                                poolScores[normPool] = total
                                if total > bestScore then
                                    bestScore = total
                                    bestPool = normPool
                                end
                            end
                        end
                    end
                end
            end
        end
        if bestPool and bestPool ~= "" then
            return bestPool
        end
    end
    return nil
end

local cachedCharacterKey
local shardLabelCache = {}
local shardLabelCacheCount = 0

function Compat.InvalidateRealmCache()
    cachedRealm = nil
    cachedRealmIsLive = false
    cachedCharacterKey = nil
    shardLabelCache = {}
    shardLabelCacheCount = 0
end

function Compat.Realm()
    if cachedRealm and cachedRealm ~= "" and cachedRealmIsLive then
        return cachedRealm
    end
    local live = TryLiveServerRealm()
    if live and live ~= "" then
        cachedRealm = live
        cachedRealmIsLive = true
        return cachedRealm
    end
    local fallback = ResolveSavedRealmFallback()
    if fallback and fallback ~= "" then
        cachedRealm = fallback
        cachedRealmIsLive = false
        return cachedRealm
    end
    return cachedRealm or ""
end

function Compat.RealmPool(realmName)
    if type(realmName) ~= "string" or realmName == "" then
        realmName = Compat.Realm()
    end
    if realmName == "" then return "default" end
    return NormalizeRealmPoolKey(realmName)
end

function Compat.DetectWorldType(realmName, rawRealmName)
    local combined = ((type(realmName) == "string" and realmName or "") .. " " .. (type(rawRealmName) == "string" and rawRealmName or "")):lower()
    if combined == " " and GetRealmName then
        local rn = Safe.String(Safe.Call(GetRealmName)) or ""
        combined = (Compat.Realm() .. " " .. rn):lower()
    end
    -- Check compound RP modes before generic PvP / PvE so "RP-PvE" never degrades into plain "PvE".
    if combined:find("rppvp", 1, true) or combined:find("rp-pvp", 1, true) or combined:find("rp pvp", 1, true) then
        return "RP-PvP"
    elseif combined:find("rppve", 1, true) or combined:find("rp-pve", 1, true) or combined:find("rp pve", 1, true)
        or combined:find("rpnormal", 1, true) or combined:find("rp-normal", 1, true) or combined:find("rp normal", 1, true) then
        return "RP-PvE"
    elseif combined:find("pve", 1, true) or combined:find("normal", 1, true) then
        return "PvE"
    elseif combined:find("pvp", 1, true) then
        return "PvP"
    elseif combined:find("%f[%a]rp%f[%A]") or combined:find("realmrp%f[%A]") then
        return "RP"
    end
    return nil
end

function Compat.FormatWorldTypeLabel(worldType)
    if worldType == "RP-PvE" then
        return "RP PvE"
    elseif worldType == "RP-PvP" then
        return "RP PvP"
    end
    return worldType
end

function Compat.GetAltWorldInfo(alt)
    if type(alt) ~= "table" then
        local curPool = Compat.RealmPool(Compat.Realm())
        local rawCur = GetRealmName and Safe.String(Safe.Call(GetRealmName)) or nil
        local curWorld = Compat.DetectWorldType(Compat.Realm(), rawCur)
        return curWorld, curPool, Compat.FormatWorldTypeLabel(curWorld) or Compat.Realm()
    end
    local rName = (type(alt.realmName) == "string" and alt.realmName ~= "") and alt.realmName or nil
    local rPool = (type(alt.realmPool) == "string" and alt.realmPool ~= "") and alt.realmPool or nil
    local rRaw = (type(alt.realmRaw) == "string" and alt.realmRaw ~= "") and alt.realmRaw or nil
    local detected = Compat.DetectWorldType(rName or rPool, rRaw)
    local wt = detected or alt.worldType
    local pool = (rName and Compat.RealmPool(rName))
        or (rPool and Compat.RealmPool(rPool))
        or Compat.RealmPool(Compat.Realm())
    local label = Compat.FormatWorldTypeLabel(wt) or rRaw or rName or pool
    return wt, pool, label
end

function Compat.NormalizeWorldScope(scopeMode)
    if scopeMode == "all" then
        return "all"
    elseif type(scopeMode) == "string" and ((scopeMode:sub(1, 6) == "world:" and #scopeMode > 6) or (scopeMode:sub(1, 5) == "pool:" and #scopeMode > 5)) then
        return scopeMode
    end
    return "pool"
end

function Compat.IsForeverShardLabel(label)
    if type(label) ~= "string" or label == "" then return false end
    local cached = shardLabelCache[label]
    if cached ~= nil then
        return cached
    end
    local res = false
    local p = Plain(label)
    if p ~= "" then
        if p:match("^camwow%a*%d*realm%d*%a+$") then
            res = true
        elseif LooksLikeServerRealm(label) then
            local own = Compat.Realm()
            res = (own ~= "" and LooksLikeServerRealm(own) and Compat.RealmPool(p) == Compat.RealmPool(own))
        end
    end
    if shardLabelCacheCount >= 512 then
        shardLabelCache = {}
        shardLabelCacheCount = 0
    end
    shardLabelCache[label] = res
    shardLabelCacheCount = shardLabelCacheCount + 1
    return res
end

local cachedEngFaction, cachedLocFaction

function Compat.PlayerFaction()
    if cachedEngFaction then
        return cachedEngFaction, cachedLocFaction
    end
    if UnitFactionGroup then
        local ok, eng, loc = pcall(UnitFactionGroup, "player")
        if ok then
            eng = Safe.String(eng)
            loc = Safe.String(loc)
            if eng == "Horde" or eng == "Alliance" then
                cachedEngFaction = eng
                cachedLocFaction = loc
                return eng, loc
            end
        end
    end
    return "Alliance", nil
end

function Compat.ScopeKey()
    return Compat.RealmPool(Compat.Realm()) .. ":" .. Compat.PlayerFaction()
end

function Compat.CharacterKey()
    if cachedCharacterKey and not cachedCharacterKey:find("@default$", 1, false) then
        return cachedCharacterKey
    end
    local name = Safe.String(Safe.Call(UnitName, "player"))
    if name and name ~= "" and name ~= "Unknown" then
        cachedCharacterKey = name .. "@" .. Compat.RealmPool(Compat.Realm())
        return cachedCharacterKey
    end
    return "Unknown@" .. Compat.RealmPool(Compat.Realm())
end

-- Trim leading and trailing whitespace cleanly (always returns a string).
function Compat.Trim(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("^%s*(.-)%s*$", "%1"))
end

-- Sanitize user-entered text: strip UI escape sequences, newlines, trim whitespace.
function Compat.CleanInput(text)
    text = Safe.String(text)
    if not text then return nil end
    local cleaned = text:gsub("|cn[%a%d_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|[Ww]", "")
    cleaned = cleaned:gsub("[%c|]", " "):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+", " ")
    if cleaned == "" then return nil end
    return cleaned
end

-- Sanitize user-entered official chat text while preserving native WoW item/spell/quest hyperlinks.
function Compat.CleanChatMessage(text)
    if type(text) ~= "string" then return nil end
    if Safe and Safe.IsSecret and Safe.IsSecret(text) then return nil end
    local cleaned = text
    if cleaned:find("|Haddon:", 1, true) then
        cleaned = cleaned:gsub("|Haddon:[^|]*|h(.-)|h", "%1")
    end
    if cleaned:find("[%c]") then
        cleaned = cleaned:gsub("[%c]+", " ")
    end
    cleaned = cleaned:gsub("^%s*(.-)%s*$", "%1")
    if cleaned == "" then return nil end
    return cleaned
end

local function TruncateUtf8String(text, maxBytes)
    if type(text) ~= "string" then return "" end
    local cap = tonumber(maxBytes) or #text
    if cap <= 0 then return "" end
    if #text <= cap then return text end
    local cut = cap
    while cut > 0 do
        local b = text:byte(cut)
        if not b then break end
        if b >= 128 and b <= 191 then
            cut = cut - 1
        elseif b >= 194 then
            local seqLen = (b >= 240 and 4) or (b >= 224 and 3) or 2
            local endPos = cut + seqLen - 1
            if endPos <= cap then
                return text:sub(1, endPos)
            end
            return (cut > 1) and text:sub(1, cut - 1) or ""
        else
            return text:sub(1, cut)
        end
    end
    return ""
end
Compat.TruncateUtf8 = TruncateUtf8String

-- Sanitize a single-line addon payload field, removing delimiters (~ |) and capping length cleanly at UTF-8 boundaries.
function Compat.CleanPayloadField(text, maxLen)
    local cleaned = Compat.CleanInput(text)
    if not cleaned then return "" end
    cleaned = cleaned:gsub("[~^]", " "):gsub("^%s*(.-)%s*$", "%1"):gsub("%s+", " ")
    if maxLen and #cleaned > maxLen then
        cleaned = TruncateUtf8String(cleaned, maxLen)
    end
    return cleaned
end

--- Extract an explicit Main character reference from a public Guild Note (e.g. "Alt de X", "Main: X").
function Compat.ExtractMainFromGuildNote(rawNote)
    local note = Compat.CleanInput(rawNote)
    if not note or note == "" then
        return nil
    end
    local lower = note:lower()
    local cand = lower:match("alt%s+de%s+([^,;:/%(%)%[%]<>]+)")
        or lower:match("alt%s+of%s+([^,;:/%(%)%[%]<>]+)")
        or lower:match("main%s*[:%-=]%s*([^,;:/%(%)%[%]<>]+)")
        or lower:match("^alt%s*[:%-=]%s*([^,;:/%(%)%[%]<>]+)")
    if not cand then
        return nil
    end
    local sIdx, eIdx = lower:find(cand, 1, true)
    local orig = sIdx and eIdx and note:sub(sIdx, eIdx) or cand
    orig = Compat.Trim(orig):gsub("^%s*(.-)%s*$", "%1")
    -- Keep at most 2 words (FirstName Surname on Forever) and validate reasonable length.
    local words = {}
    for w in orig:gmatch("%S+") do
        words[#words + 1] = w
        if #words >= 2 then break end
    end
    local joined = table.concat(words, " ")
    if #joined < 2 or #joined > 28 or joined:find("#", 1, true) or joined:find("%d") then
        return nil
    end
    return joined
end

-- Compare strict MAJOR.MINOR.PATCH SemVer strings. Returns 1 (a>b), -1 (a<b), or 0.
function Compat.CompareSemVer(verA, verB)
    if type(verA) ~= "string" or type(verB) ~= "string" then return 0 end
    local a1, a2, a3 = verA:match("^(%d+)%.(%d+)%.(%d+)$")
    local b1, b2, b3 = verB:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a1 or not b1 then return 0 end
    local va = { tonumber(a1), tonumber(a2), tonumber(a3) }
    local vb = { tonumber(b1), tonumber(b2), tonumber(b3) }
    for i = 1, 3 do
        if va[i] > vb[i] then return 1 end
        if va[i] < vb[i] then return -1 end
    end
    return 0
end

local parseCharCache = {}
local parseCharCacheCount = 0
local parseForeverCache = {}
local parseForeverCacheCount = 0
local PARSE_CACHE_LIMIT = 600

local function IterChildrenVararg(fn, ...)
    local n = select("#", ...)
    for i = 1, n do
        local child = select(i, ...)
        if child then
            fn(child)
        end
    end
end

--- Iterate child frames of a WoW UI container without allocating temporary wrapper tables.
function Compat.ForEachChild(parent, fn)
    if not (parent and parent.GetChildren and type(fn) == "function") then
        return
    end
    if parent.IsForbidden then
        local okF, forb = pcall(parent.IsForbidden, parent)
        if not okF or forb then
            return
        end
    end
    IterChildrenVararg(fn, parent:GetChildren())
end

local function CopyCharParsed(entry)
    return {
        firstName = entry.firstName,
        surname = entry.surname,
        displayName = entry.displayName,
        lookupKey = entry.lookupKey,
    }
end

local function CopyForeverParsed(entry)
    return {
        firstName = entry.firstName,
        surname = entry.surname,
        fullName = entry.fullName,
    }
end

local UTF8_LOWER_MAP = {
    ["Á"] = "á", ["À"] = "à", ["Â"] = "â", ["Ã"] = "ã", ["Ä"] = "ä", ["Å"] = "å",
    ["Æ"] = "æ", ["Ç"] = "ç", ["È"] = "è", ["É"] = "é", ["Ê"] = "ê", ["Ë"] = "ë",
    ["Ì"] = "ì", ["Í"] = "í", ["Î"] = "î", ["Ï"] = "ï", ["Ð"] = "ð", ["Ñ"] = "ñ",
    ["Ò"] = "ò", ["Ó"] = "ó", ["Ô"] = "ô", ["Õ"] = "õ", ["Ö"] = "ö", ["Ø"] = "ø",
    ["Ù"] = "ù", ["Ú"] = "ú", ["Û"] = "û", ["Ü"] = "ü", ["Ý"] = "ý", ["Þ"] = "þ",
    ["Ÿ"] = "ÿ", ["Œ"] = "œ", ["Š"] = "š", ["Ž"] = "ž",
}

local function LowerUtf8(text)
    if type(text) ~= "string" or text == "" then return "" end
    if not text:find("[\194-\244]") then
        return text:lower()
    end
    return (text:gsub("[\194-\244][\128-\191]+", UTF8_LOWER_MAP)):lower()
end

Compat.LowerUtf8 = LowerUtf8

-- Capitalize the first UTF-8 letter of a WoW character name word (ASCII + Latin-1 accented letters).
-- Preserves intentional inner casing (e.g. "McCree") while fixing manual lowercase input ("aiden" -> "Aiden", "álvaro" -> "Álvaro").
local function CapitalizeNameWord(word)
    if type(word) ~= "string" or word == "" then return word end
    local b1 = word:byte(1)
    if b1 and b1 >= 97 and b1 <= 122 then
        return string.char(b1 - 32) .. word:sub(2)
    end
    if b1 == 195 and #word >= 2 then
        local b2 = word:byte(2)
        if b2 and b2 >= 160 and b2 <= 190 and b2 ~= 183 then
            return string.char(195, b2 - 32) .. word:sub(3)
        end
    end
    return word
end

Compat.CapitalizeNameWord = CapitalizeNameWord

-- Strip trailing Forever shard suffixes (hyphen- or space-separated) and accidental duplicated "-Surname" tags
-- (e.g. "Francisco Camundongo-Camundongo" -> "Francisco Camundongo").
local function StripForeverSuffixes(cleaned)
    local head, tail = cleaned:match("^(.-)[%s%-]+([^%s%-]+)$")
    if head and head ~= "" and tail and Compat.IsForeverShardLabel(tail) then
        cleaned = head
    end
    local f3, s3, t3 = cleaned:match("^([^%s%-]+)[%s%-]+([^%s%-]+)%-([^%s%-]+)$")
    if f3 and s3 and t3 and (LowerUtf8(s3) == LowerUtf8(t3) or Compat.IsForeverShardLabel(t3)) then
        cleaned = f3 .. " " .. s3
    end
    return cleaned
end

-- Internal read-only memoized lookup (callers MUST NOT mutate returned tables).
local function ParseCharInternal(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    local cached = parseCharCache[raw]
    if cached ~= nil then
        if cached == false then return nil end
        return cached
    end

    local cleaned = Compat.CleanInput(raw)
    if not cleaned then
        if parseCharCacheCount >= PARSE_CACHE_LIMIT then
            parseCharCache = {}
            parseCharCacheCount = 0
        end
        parseCharCache[raw] = false
        parseCharCacheCount = parseCharCacheCount + 1
        return nil
    end

    cleaned = StripForeverSuffixes(cleaned)

    local result
    -- Forever characters use space-separated "FirstName Surname"; strip trailing shard suffixes whether hyphen- or space-separated.
    local first, _, second = cleaned:match("^([^%s%-]+)([%s%-]+)([^%s%-]+)$")
    if first and second then
        if Compat.IsForeverShardLabel(second) then
            local capFirst = CapitalizeNameWord(first)
            result = {
                firstName = capFirst,
                surname = nil,
                displayName = capFirst,
                lookupKey = LowerUtf8(first),
            }
        else
            local capFirst = CapitalizeNameWord(first)
            local capSecond = CapitalizeNameWord(second)
            result = {
                firstName = capFirst,
                surname = capSecond,
                displayName = capFirst .. " " .. capSecond,
                lookupKey = LowerUtf8(first .. "-" .. second),
            }
        end
    else
        local single = cleaned:match("^([^%s%-]+)$") or cleaned
        local capSingle = CapitalizeNameWord(single)
        result = {
            firstName = capSingle,
            surname = nil,
            displayName = capSingle,
            lookupKey = LowerUtf8(single),
        }
    end

    if parseCharCacheCount >= PARSE_CACHE_LIMIT then
        parseCharCache = {}
        parseCharCacheCount = 0
    end
    parseCharCache[raw] = result
    parseCharCacheCount = parseCharCacheCount + 1
    return result
end

-- Parse a character identifier into firstName, optional surname, displayName, and lookupKey.
-- Handles Forever formats: "Name", "Name-Surname", "Name Surname", or "Name-CAMWOW...".
function Compat.ParseCharacterName(raw)
    local cached = ParseCharInternal(raw)
    return cached and CopyCharParsed(cached) or nil
end

-- Allocation-free read-only accessor over the internal ParseCharacterName memo cache.
function Compat.ParseCharacterFields(raw)
    local cached = ParseCharInternal(raw)
    if not cached then return nil, nil, nil, nil end
    return cached.lookupKey, cached.firstName, cached.displayName, cached.surname
end

-- Internal read-only memoized Forever parser (callers MUST NOT mutate returned tables).
local function ParseForeverInternal(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    local cached = parseForeverCache[raw]
    if cached ~= nil then
        if cached == false then return nil end
        return cached
    end

    local cleaned = Compat.CleanInput(raw)
    if not cleaned then
        if parseForeverCacheCount >= PARSE_CACHE_LIMIT then
            parseForeverCache = {}
            parseForeverCacheCount = 0
        end
        parseForeverCache[raw] = false
        parseForeverCacheCount = parseForeverCacheCount + 1
        return nil
    end

    cleaned = StripForeverSuffixes(cleaned)

    local result
    local first, _, second = cleaned:match("^([^%s%-]+)([%s%-]+)([^%s%-]+)$")
    if first and second then
        if Compat.IsForeverShardLabel(second) then
            local capFirst = CapitalizeNameWord(first)
            result = {
                firstName = capFirst,
                surname = nil,
                fullName = capFirst,
            }
        else
            local capFirst = CapitalizeNameWord(first)
            local capSecond = CapitalizeNameWord(second)
            result = {
                firstName = capFirst,
                surname = capSecond,
                fullName = capFirst .. " " .. capSecond,
            }
        end
    else
        local single = cleaned:match("^([^%s%-]+)$") or cleaned
        local capSingle = CapitalizeNameWord(single)
        result = {
            firstName = capSingle,
            surname = nil,
            fullName = capSingle,
        }
    end

    if parseForeverCacheCount >= PARSE_CACHE_LIMIT then
        parseForeverCache = {}
        parseForeverCacheCount = 0
    end
    parseForeverCache[raw] = result
    parseForeverCacheCount = parseForeverCacheCount + 1
    return result
end

-- Parse a WoW Forever character name preserving space-separated "FirstName Surname".
-- Strips any trailing Forever backend shard suffix (e.g. "-CAMWOWUS1Realm2PvP").
function Compat.ParseForeverFullName(raw)
    local cached = ParseForeverInternal(raw)
    return cached and CopyForeverParsed(cached) or nil
end

--- Iterate in-game WoW Character Friends safely using Safe.TableCall and legacy fallback when needed.
function Compat.ForEachCharacterFriend(callback)
    if type(callback) ~= "function" then return 0 end
    local yielded = 0
    local hadCFL = (C_FriendList ~= nil and C_FriendList.GetNumFriends ~= nil and C_FriendList.GetFriendInfoByIndex ~= nil)
    local count = 0
    if hadCFL then
        count = Safe.Number(Safe.Call(C_FriendList.GetNumFriends)) or 0
        for i = 1, count do
            local f = Safe.TableCall(C_FriendList.GetFriendInfoByIndex, i)
            if f then
                local rawName = Safe.String(f.name) or Safe.String(f.characterName)
                if rawName and rawName ~= "" then
                    yielded = yielded + 1
                    local guid = Safe.String(f.guid)
                    local conn = Safe.Value(f.connected)
                    local isOnline = (conn == true or conn == 1)
                    local lvl = Safe.Number(f.level)
                    local classLoc = Safe.String(f.className)
                    local area = Safe.String(f.area) or ""
                    local notes = Safe.String(f.notes)
                    local afkVal = Safe.Value(f.afk)
                    local dndVal = Safe.Value(f.dnd)
                    local cont = callback(
                        rawName, guid, isOnline, lvl, classLoc, area, notes,
                        (afkVal == true or afkVal == 1),
                        (dndVal == true or dndVal == 1)
                    )
                    if cont == false then
                        return yielded
                    end
                end
            end
        end
    end
    if (not hadCFL or (count > 0 and yielded == 0)) and GetNumFriends and GetFriendInfo then
        local legacyCount = Safe.Number(Safe.Call(GetNumFriends)) or 0
        for i = 1, legacyCount do
            local okF, rawName, level, classLoc, area, connected, status, notes = pcall(GetFriendInfo, i)
            if okF then
                local sName = Safe.String(rawName)
                if sName and sName ~= "" then
                    yielded = yielded + 1
                    local cleanStatus = Safe.String(status)
                    local isAfk = (cleanStatus == "<AFK>" or (CHAT_FLAG_AFK and cleanStatus == CHAT_FLAG_AFK))
                    local isDnd = (cleanStatus == "<DND>" or (CHAT_FLAG_DND and cleanStatus == CHAT_FLAG_DND))
                    local connV = Safe.Value(connected)
                    local cont = callback(
                        sName, nil, (connV == true or connV == 1), Safe.Number(level),
                        Safe.String(classLoc), Safe.String(area) or "", Safe.String(notes),
                        isAfk, isDnd
                    )
                    if cont == false then
                        return yielded
                    end
                end
            end
        end
    end
    return yielded
end

--- Return true when the player/GUID is on the active character's in-game WoW Friends list.
function Compat.IsCharacterFriend(nameOrKey, guid)
    local cleanGuid = Safe.String(guid)
    if cleanGuid and C_FriendList and C_FriendList.IsFriend then
        local okF, resF = pcall(C_FriendList.IsFriend, cleanGuid)
        if okF and Safe.Bool(resF) == true then
            return true
        end
    end
    local targetKey
    if type(nameOrKey) == "string" and nameOrKey ~= "" then
        local parsed = ParseCharInternal(nameOrKey)
        targetKey = (parsed and parsed.lookupKey) or LowerUtf8(nameOrKey)
    end
    local store = ns and ns.Store
    if targetKey and store and store.socialDirectoryByLookup then
        local dirRow = store.socialDirectoryByLookup[targetKey]
        if dirRow and dirRow.sources and dirRow.sources.friend == true then
            return true
        end
    end
    if not targetKey and not cleanGuid then
        return false
    end
    local found = false
    Compat.ForEachCharacterFriend(function(rawName, fGuid)
        if cleanGuid and fGuid and fGuid == cleanGuid then
            found = true
            return false
        end
        if targetKey and rawName then
            local p = ParseCharInternal(rawName)
            if p and p.lookupKey == targetKey then
                found = true
                return false
            end
        end
    end)
    return found
end

-- Resolve the active WoW Forever character's full "FirstName Surname" name using
-- client APIs, Guild Roster (by player GUID), Friends list, or cached fullName.
function Compat.ResolvePlayerFullName(existingFullName)
    local baseFirst = Safe.String(Safe.Call(UnitName, "player"))
    if not baseFirst then return nil end

    local baseParsed = Compat.ParseForeverFullName(baseFirst)
    if baseParsed and baseParsed.surname then
        return baseParsed
    end

    local firstLower = LowerUtf8(baseParsed and baseParsed.firstName or baseFirst)
    local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))

    -- Check UnitFullName / GetUnitName in case the Forever client populates surname there.
    local candidates = {}
    local fullA = Safe.String(Safe.Call(GetUnitName, "player", false))
    if fullA then candidates[#candidates + 1] = fullA end
    local fullB = Safe.String(Safe.Call(UnitFullName, "player"))
    if fullB then candidates[#candidates + 1] = fullB end

    for _, cand in ipairs(candidates) do
        local parsed = Compat.ParseForeverFullName(cand)
        if parsed and parsed.surname and parsed.firstName:lower() == firstLower then
            return parsed
        end
    end

    -- Check Guild Roster matching player GUID (Forever exposes "FirstName Surname" here).
    local numGuild = Safe.Number(Safe.Call(GetNumGuildMembers)) or 0
    if numGuild > 0 and GetGuildRosterInfo then
        for i = 1, numGuild do
            local ok, rosterName, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, rosterGuid = pcall(GetGuildRosterInfo, i)
            if ok then
                local gName = Safe.String(rosterName)
                local gGuid = Safe.String(rosterGuid)
                if gName and myGuid and gGuid == myGuid then
                    local parsed = Compat.ParseForeverFullName(gName)
                    if parsed and parsed.surname and parsed.firstName:lower() == firstLower then
                        return parsed
                    end
                end
            end
        end
    end

    -- Check Character Friends list (e.g., if the player added their own Forever character).
    local matchedSelfFriend
    Compat.ForEachCharacterFriend(function(fName, fGuid)
        if fName and myGuid and fGuid == myGuid then
            local parsed = Compat.ParseForeverFullName(fName)
            if parsed and parsed.surname and LowerUtf8(parsed.firstName) == firstLower then
                matchedSelfFriend = parsed
                return false
            end
        end
    end)
    if matchedSelfFriend then
        return matchedSelfFriend
    end

    -- Preserve cached Forever surname if its first name still matches this character.
    if existingFullName and existingFullName ~= "" then
        local cached = Compat.ParseForeverFullName(existingFullName)
        if cached and cached.surname and cached.firstName:lower() == firstLower then
            return cached
        end
    end

    return {
        firstName = baseParsed and baseParsed.firstName or baseFirst,
        surname = nil,
        fullName = baseParsed and baseParsed.firstName or baseFirst,
    }
end

local foreverNameByGuid = {}
local foreverNameByGuidCount = 0
local foreverNameByFirst = {}
local foreverNameByFirstCount = 0
local guildMemberByGuid = {}
local guildMemberByFirst = {}
local guildMemberByKey = {}
local unitGuildByGuid = {}
local unitGuildByGuidCount = 0
local foreverLookupMissAt = {}
local foreverLookupMissCount = 0
local GUID_CACHE_LIMIT = 220
local ROSTER_SYNC_THROTTLE = 15
local lastRosterSyncAt = nil
local lastSyncedGuildTotal = -1
local lastSyncedGuildOnline = -1

local function PutBoundedMap(tbl, curCount, maxCount, key, val)
    if tbl[key] == nil then
        if curCount >= maxCount then
            tbl = {}
            curCount = 0
        end
        curCount = curCount + 1
    end
    tbl[key] = val
    return tbl, curCount
end

function Compat.TrimMemoryCaches(hardTrim)
    local parseLim = hardTrim and 120 or 450
    if parseCharCacheCount >= parseLim then
        parseCharCache = {}
        parseCharCacheCount = 0
    end
    if parseForeverCacheCount >= parseLim then
        parseForeverCache = {}
        parseForeverCacheCount = 0
    end
    if foreverLookupMissCount > (hardTrim and 0 or 120) then
        foreverLookupMissAt = {}
        foreverLookupMissCount = 0
    end
    local guildUnitLim = hardTrim and 60 or 180
    if unitGuildByGuidCount >= guildUnitLim then
        unitGuildByGuid = {}
        unitGuildByGuidCount = 0
    end
    local shardLim = hardTrim and 120 or 260
    if shardLabelCacheCount >= shardLim then
        shardLabelCache = {}
        shardLabelCacheCount = 0
    end
    if hardTrim then
        if foreverNameByGuidCount > 90 then
            foreverNameByGuid = {}
            foreverNameByGuidCount = 0
        end
        if foreverNameByFirstCount > 90 then
            foreverNameByFirst = {}
            foreverNameByFirstCount = 0
        end
    end
end

local function MakeForeverRecord(parsed, cleanGuid)
    return {
        firstName = parsed.firstName,
        surname = parsed.surname,
        fullName = parsed.fullName,
        guid = cleanGuid,
    }
end

local TITLE_PARTICLES = {
    ["the"] = true,
    ["of"] = true,
    ["from"] = true,
    ["da"] = true,
    ["do"] = true,
    ["dos"] = true,
    ["das"] = true,
    ["de"] = true,
    ["del"] = true,
}

local function ExtractForeverNameFromLine(lineText, firstName)
    local cleaned = Compat.CleanInput(lineText)
    if not cleaned or not firstName or firstName == "" then return nil end

    -- Strip trailing shard suffix if present.
    local head, tail = cleaned:match("^(.-)%-([^%-]+)$")
    if head and tail and Compat.IsForeverShardLabel(tail) then
        cleaned = head
    end

    local firstLower = firstName:lower()
    local tokens = {}
    for tok in cleaned:gmatch("%S+") do
        tokens[#tokens + 1] = tok
    end
    for i = 1, #tokens - 1 do
        local cur = tokens[i]
        local nxt = tokens[i + 1]
        if cur:lower() == firstLower and nxt and not nxt:match("^[<%[%(]") then
            local cleanNext = nxt:gsub("[,;:%.!?]+$", "")
            cleanNext = cleanNext:match("^([^%-]+)") or ""
            if cleanNext ~= "" and not Compat.IsForeverShardLabel(cleanNext) and not TITLE_PARTICLES[cleanNext:lower()] then
                return {
                    firstName = cur,
                    surname = cleanNext,
                    fullName = cur .. " " .. cleanNext,
                }
            end
        end
    end
    return nil
end

local function ReadShownGameTooltipUnit(unit)
    local gt = _G.GameTooltip
    if not (unit and gt and gt.IsShown and gt:IsShown() and gt.GetUnit) then
        return false
    end
    local okU, _, gtUnit = pcall(gt.GetUnit, gt)
    gtUnit = okU and Safe.String(gtUnit) or nil
    if not gtUnit then
        return false
    end
    return UnitIsUnit and Safe.Bool(Safe.Call(UnitIsUnit, gtUnit, unit)) == true or false
end

local function ReadUnitTooltipTitle(unit, guid)
    if not unit then
        return nil
    end
    if ReadShownGameTooltipUnit(unit) and _G["GameTooltipTextLeft1"] then
        local txt = Safe.String(_G["GameTooltipTextLeft1"]:GetText())
        if txt then
            return txt
        end
    end
    return nil
end

local function IsLikelyTooltipMetaLine(lineText)
    if not lineText or lineText == "" then return true end
    local clean = Compat.CleanInput(lineText)
    if not clean then return true end
    local lower = clean:lower()
    if lower:find("^level%s") or lower:find("%slevel%s%d")
        or lower:find("^nivel%s") or lower:find("%snivel%s%d")
        or lower:find("^nível%s") or lower:find("%snível%s%d")
        or lower:find("^nÍvel%s") or lower:find("%snÍvel%s%d") then
        return true
    end
    if LEVEL and type(LEVEL) == "string" and clean:find(LEVEL, 1, true) then
        return true
    end
    if lower == "pvp" or lower == "jcj" or lower == "alliance" or lower == "horde"
        or lower == "aliança" or lower == "alian\195\135a" or lower == "alianca"
        or lower == "horda" or lower == "alianza" then
        return true
    end
    return false
end

local function MatchBracketedGuildLine(ln)
    local s = Safe.String(ln)
    if s and s ~= "" then
        local bracketed = s:match("^%s*<([^<>]+)>%s*$")
        if bracketed then
            local cleaned = Compat.CleanInput(bracketed)
            if cleaned and cleaned ~= "" then
                return cleaned
            end
        end
    end
    return nil
end

local function ExtractGuildFromTooltipLines(line2, line3)
    local b = MatchBracketedGuildLine(line2) or MatchBracketedGuildLine(line3)
    if b then return b end

    local s2 = Safe.String(line2)
    local s3 = Safe.String(line3)
    if s2 and s2 ~= "" and not IsLikelyTooltipMetaLine(s2) and s3 and IsLikelyTooltipMetaLine(s3) then
        local cleaned = Compat.CleanInput(s2:gsub("^<", ""):gsub(">$", ""))
        if cleaned and cleaned ~= "" then
            return cleaned
        end
    end
    return nil
end

function Compat.ReadUnitTooltipGuild(unit, guid, cacheOnly)
    local cleanGuid = Safe.String(guid) or (unit and Safe.String(Safe.Call(UnitGUID, unit)))
    if cleanGuid and unitGuildByGuid[cleanGuid] then
        return unitGuildByGuid[cleanGuid]
    end
    if cacheOnly or not unit then
        return nil
    end

    local foundGuild
    if ReadShownGameTooltipUnit(unit) then
        local l2 = _G["GameTooltipTextLeft2"] and _G["GameTooltipTextLeft2"]:GetText()
        local l3 = _G["GameTooltipTextLeft3"] and _G["GameTooltipTextLeft3"]:GetText()
        foundGuild = ExtractGuildFromTooltipLines(l2, l3)
    end

    if foundGuild and cleanGuid then
        unitGuildByGuid, unitGuildByGuidCount = PutBoundedMap(unitGuildByGuid, unitGuildByGuidCount, GUID_CACHE_LIMIT, cleanGuid, foundGuild)
    end
    return foundGuild
end

local function StoreFirstNameSurnameCandidate(firstLower, parsed, cleanGuid)
    if not firstLower or firstLower == "" or not parsed or not parsed.surname then
        return
    end
    if foreverNameByFirst[firstLower] == false then
        return
    end
    local existing = foreverNameByFirst[firstLower]
    if type(existing) == "table" then
        local guidConflict = (cleanGuid and existing.guid and cleanGuid ~= existing.guid)
        local surnameConflict = (existing.surname and parsed.surname and existing.surname:lower() ~= parsed.surname:lower())
        if guidConflict or surnameConflict then
            -- Multiple distinct Forever characters share this first name; mark ambiguous so we never cross-assign surnames.
            foreverNameByFirst[firstLower] = false
            return
        end
    end
    local rec = (cleanGuid and not parsed.guid) and MakeForeverRecord(parsed, cleanGuid) or parsed
    foreverNameByFirst, foreverNameByFirstCount = PutBoundedMap(foreverNameByFirst, foreverNameByFirstCount, GUID_CACHE_LIMIT, firstLower, rec)
end

function Compat.CacheForeverFullName(guid, fullName, firstNameHint)
    local cleanGuid = Safe.String(guid)
    local parsed = ParseForeverInternal(fullName)
    if not parsed or not parsed.surname then
        local alt = ParseCharInternal(fullName)
        if alt and alt.surname then
            parsed = {
                firstName = alt.firstName,
                surname = alt.surname,
                fullName = alt.displayName,
            }
        end
    end
    if parsed and parsed.surname then
        local stored = cleanGuid and MakeForeverRecord(parsed, cleanGuid) or parsed
        if cleanGuid then
            foreverNameByGuid, foreverNameByGuidCount = PutBoundedMap(foreverNameByGuid, foreverNameByGuidCount, GUID_CACHE_LIMIT, cleanGuid, stored)
            foreverLookupMissAt[cleanGuid] = nil
        end
        if stored.firstName then
            StoreFirstNameSurnameCandidate(stored.firstName:lower(), stored, cleanGuid)
        end
        if firstNameHint and firstNameHint ~= "" then
            StoreFirstNameSurnameCandidate(firstNameHint:lower(), stored, cleanGuid)
        end
    end
end

function Compat.CacheGuildMember(guid, firstName, fullName)
    local cleanGuid = Safe.String(guid)
    if cleanGuid then
        guildMemberByGuid[cleanGuid] = true
    end
    -- Always index the member's full canonical roster name ("FirstName Surname" -> "firstname-surname")
    -- rather than indexing their firstName alone, which would collide with non-guild players sharing a firstName.
    local canonical = (fullName and fullName ~= "") and fullName or firstName
    if canonical and canonical ~= "" then
        local parsed = ParseCharInternal(canonical)
        if parsed and parsed.lookupKey and parsed.lookupKey ~= "" then
            guildMemberByKey[parsed.lookupKey] = true
            if not parsed.surname and parsed.firstName then
                guildMemberByFirst[parsed.firstName:lower()] = true
            end
        end
    end
end

function Compat.ClearGuildMembers()
    wipe(guildMemberByGuid)
    wipe(guildMemberByFirst)
    wipe(guildMemberByKey)
    Compat._guildRosterIsComplete = false
    lastSyncedGuildTotal = -1
    lastSyncedGuildOnline = -1
    lastRosterSyncAt = nil
end

function Compat.IsGuildMember(firstName, guid, fullName)
    if next(guildMemberByKey) == nil and next(guildMemberByGuid) == nil and IsInGuild and Safe.Value(IsInGuild()) == true and Compat.SyncRosterForeverNames then
        Compat.SyncRosterForeverNames()
    end
    local cleanGuid = Safe.String(guid)
    if cleanGuid then
        if guildMemberByGuid[cleanGuid] then
            return true
        end
        if Compat._guildRosterIsComplete == true then
            return false
        end
    end
    local canonical = (fullName and fullName ~= "") and fullName or firstName
    if canonical and canonical ~= "" then
        local parsed = ParseCharInternal(canonical)
        if parsed and parsed.lookupKey and guildMemberByKey[parsed.lookupKey] then
            -- Full "FirstName Surname" match is safe even if GUID roster cache hasn't refreshed yet.
            if not cleanGuid or parsed.surname ~= nil or next(guildMemberByGuid) == nil then
                return true
            end
        end
        if not cleanGuid and parsed and not parsed.surname and parsed.firstName and guildMemberByFirst[parsed.firstName:lower()] then
            return true
        end
    end
    return false
end

function Compat.LookupForeverFullName(guid, firstName, allowRosterSync)
    local cleanGuid = Safe.String(guid)
    local firstLower = (firstName and firstName ~= "") and firstName:lower() or nil

    if cleanGuid and foreverNameByGuid[cleanGuid] then
        local c = foreverNameByGuid[cleanGuid]
        if not firstLower or c.firstName:lower() == firstLower then
            return c
        end
    end

    if cleanGuid then
        local nowClock = (GetTime and GetTime()) or 0
        if allowRosterSync ~= false and (not foreverLookupMissAt[cleanGuid] or (nowClock - foreverLookupMissAt[cleanGuid]) >= 20) then
            if (not lastRosterSyncAt or (nowClock - lastRosterSyncAt) >= ROSTER_SYNC_THROTTLE) and Compat.SyncRosterForeverNames then
                Compat.SyncRosterForeverNames()
            end
            if foreverNameByGuid[cleanGuid] then
                local c = foreverNameByGuid[cleanGuid]
                if not firstLower or c.firstName:lower() == firstLower then
                    return c
                end
            end
            foreverLookupMissAt, foreverLookupMissCount = PutBoundedMap(foreverLookupMissAt, foreverLookupMissCount, GUID_CACHE_LIMIT, cleanGuid, nowClock)
        end
    end

    if firstLower and type(foreverNameByFirst[firstLower]) == "table" then
        local candidate = foreverNameByFirst[firstLower]
        -- Never assign another player's cached surname when both GUIDs exist and belong to different characters.
        if not (cleanGuid and candidate.guid and cleanGuid ~= candidate.guid) then
            return candidate
        end
    end

    return nil
end

function Compat.SyncRosterForeverNames(force, friendsOnly)
    if Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local nowClock = (GetTime and GetTime()) or 0
    local rawTotal, rawOnline = Safe.Call(GetNumGuildMembers)
    local numGuild = Safe.Number(rawTotal) or 0
    local numOnline = Safe.Number(rawOnline) or 0
    if not force and not friendsOnly and lastRosterSyncAt and (nowClock - lastRosterSyncAt) < ROSTER_SYNC_THROTTLE
        and lastSyncedGuildTotal == numGuild and lastSyncedGuildOnline == numOnline
    then
        return
    end
    if not friendsOnly then
        lastRosterSyncAt = nowClock
        lastSyncedGuildTotal = numGuild
        lastSyncedGuildOnline = numOnline
        foreverLookupMissAt = {}
        foreverLookupMissCount = 0
    end

    if not friendsOnly and numGuild > 0 and GetGuildRosterInfo then
        local scanMax = math.min(1000, numGuild)
        local guidHits = 0
        for i = 1, scanMax do
            local okG, gNameRaw, _, _, _, _, _, _, _, gOnline, _, _, _, _, _, _, _, gGuidRaw = pcall(GetGuildRosterInfo, i)
            if okG then
                local gName = Safe.String(gNameRaw)
                local cleanGuid = Safe.String(gGuidRaw)
                if cleanGuid then
                    guidHits = guidHits + 1
                end
                local parsed = gName and ParseForeverInternal(gName)
                if parsed then
                    Compat.CacheGuildMember(cleanGuid, parsed.firstName, parsed.fullName)
                    if (force or gOnline == true or gOnline == 1) and parsed.surname then
                        local rec = cleanGuid and MakeForeverRecord(parsed, cleanGuid) or parsed
                        if cleanGuid then
                            foreverNameByGuid, foreverNameByGuidCount = PutBoundedMap(foreverNameByGuid, foreverNameByGuidCount, GUID_CACHE_LIMIT, cleanGuid, rec)
                        end
                        if rec.firstName then
                            StoreFirstNameSurnameCandidate(rec.firstName:lower(), rec, cleanGuid)
                        end
                    end
                end
            end
        end
        if numGuild <= 1000 and guidHits >= numGuild then
            Compat._guildRosterIsComplete = true
        end
    end

    Compat.ForEachCharacterFriend(function(fName, cleanGuid)
        local parsed = fName and ParseForeverInternal(fName)
        if parsed and parsed.surname then
            local rec = cleanGuid and MakeForeverRecord(parsed, cleanGuid) or parsed
            if cleanGuid then
                foreverNameByGuid, foreverNameByGuidCount = PutBoundedMap(foreverNameByGuid, foreverNameByGuidCount, GUID_CACHE_LIMIT, cleanGuid, rec)
                foreverLookupMissAt[cleanGuid] = nil
            end
            if rec.firstName then
                StoreFirstNameSurnameCandidate(LowerUtf8(rec.firstName), rec, cleanGuid)
            end
        end
    end)
end

local function CleanForeverUnitRealm(resolvedParsed, rawRealm)
    if type(rawRealm) ~= "string" or rawRealm == "" then
        return nil
    end
    if Compat.IsForeverShardLabel(rawRealm) then
        return nil
    end
    local ownRealm = Compat.Realm()
    if ownRealm ~= "" and Plain(rawRealm) == Plain(ownRealm) then
        return nil
    end
    -- Forever's client can populate the character's surname in UnitFullName's realm return.
    if resolvedParsed and resolvedParsed.surname and Plain(rawRealm) == Plain(resolvedParsed.surname) then
        return nil
    end
    if ownRealm ~= "" and Plain(ownRealm):match("^camwow") and resolvedParsed and resolvedParsed.surname then
        return nil
    end
    return rawRealm
end

-- Resolve full WoW Forever "FirstName Surname" for any unit token ("target", "mouseover", "nameplate1", "party1", etc.).
local PLACEHOLDER_UNIT_NAMES = {
    unknown = true,
    unknownobject = true,
    desconhecido = true,
    desconocido = true,
}

--- Return true when a unit or character string is empty or a temporary client placeholder ("Unknown" / UNKNOWNOBJECT).
function Compat.IsPlaceholderUnitName(raw)
    if type(raw) ~= "string" then return true end
    local clean = Compat.CleanInput and Compat.CleanInput(raw) or raw:gsub("^%s*(.-)%s*$", "%1")
    if not clean or clean == "" then return true end
    clean = clean:gsub("%s*%([^%)]*%)$", ""):gsub("%s*%*$", ""):gsub("^%s*(.-)%s*$", "%1")
    if clean == "" then return true end
    local low = clean:lower()
    if PLACEHOLDER_UNIT_NAMES[low] then
        return true
    end
    local basePart = low:match("^([^%-]+)%-")
    if basePart and PLACEHOLDER_UNIT_NAMES[basePart] then
        return true
    end
    local unkObj = Safe.String(_G.UNKNOWNOBJECT)
    if unkObj and unkObj ~= "" and low == unkObj:lower() then
        return true
    end
    local unkPlain = Safe.String(_G.UNKNOWN)
    if unkPlain and unkPlain ~= "" and low == unkPlain:lower() then
        return true
    end
    return false
end

function Compat.ResolveUnitFullName(unit, guidHint, existingFullName, fastOnly)
    if not unit or Safe.IsSecret(unit) then return nil, nil end

    local rawName, rawRealm
    if UnitFullName then
        local okFn, fn, fr = pcall(UnitFullName, unit)
        if okFn then
            rawName = Safe.String(fn)
            rawRealm = Safe.String(fr)
        end
    end
    if not rawName or rawName == "" or Compat.IsPlaceholderUnitName(rawName) then
        local fallbackName = Safe.String(Safe.Call(UnitName, unit))
        if fallbackName and not Compat.IsPlaceholderUnitName(fallbackName) then
            rawName = fallbackName
        end
    end

    local guid = Safe.String(guidHint) or Safe.String(Safe.Call(UnitGUID, unit))
    if not rawName or rawName == "" or Compat.IsPlaceholderUnitName(rawName) then
        local getUnitTry = GetUnitName and Safe.String(Safe.Call(GetUnitName, unit, true)) or nil
        if getUnitTry and not Compat.IsPlaceholderUnitName(getUnitTry) then
            rawName = getUnitTry
        elseif guid and foreverNameByGuid[guid] and not Compat.IsPlaceholderUnitName(foreverNameByGuid[guid].fullName or foreverNameByGuid[guid].firstName) then
            local rec = foreverNameByGuid[guid]
            return rec, CleanForeverUnitRealm(rec, rawRealm)
        elseif guid and Compat.LookupForeverFullName then
            local cachedRec = Compat.LookupForeverFullName(guid, nil, not fastOnly)
            if cachedRec and not Compat.IsPlaceholderUnitName(cachedRec.fullName or cachedRec.firstName) then
                return cachedRec, CleanForeverUnitRealm(cachedRec, rawRealm)
            end
        end
        if (not rawName or rawName == "" or Compat.IsPlaceholderUnitName(rawName))
            and existingFullName and existingFullName ~= "" and not Compat.IsPlaceholderUnitName(existingFullName)
        then
            rawName = existingFullName
        end
    end
    if not rawName or rawName == "" or Compat.IsPlaceholderUnitName(rawName) then
        return nil, nil
    end

    local function SaveResolved(parsed)
        if not parsed or not parsed.surname then return parsed end
        local rec = guid and MakeForeverRecord(parsed, guid) or parsed
        if guid then
            foreverNameByGuid, foreverNameByGuidCount = PutBoundedMap(foreverNameByGuid, foreverNameByGuidCount, GUID_CACHE_LIMIT, guid, rec)
            foreverLookupMissAt[guid] = nil
        end
        if rec.firstName then
            StoreFirstNameSurnameCandidate(rec.firstName:lower(), rec, guid)
        end
        return rec
    end

    local baseParsed = ParseForeverInternal(rawName)
    if not baseParsed then return nil, CleanForeverUnitRealm(nil, rawRealm) end
    if baseParsed.surname then
        local saved = SaveResolved(baseParsed)
        return saved, CleanForeverUnitRealm(saved, rawRealm)
    end

    local getUnitFull = Safe.String(Safe.Call(GetUnitName, unit, false))
    if getUnitFull then
        local gParsed = ParseForeverInternal(getUnitFull)
        if gParsed and gParsed.surname and gParsed.firstName:lower() == baseParsed.firstName:lower() then
            local saved = SaveResolved(gParsed)
            return saved, CleanForeverUnitRealm(saved, rawRealm)
        end
    end

    if guid and foreverNameByGuid[guid] then
        local exactGuidMatch = foreverNameByGuid[guid]
        if exactGuidMatch.firstName:lower() == baseParsed.firstName:lower() then
            return exactGuidMatch, CleanForeverUnitRealm(exactGuidMatch, rawRealm)
        end
    end

    if not fastOnly then
        if UnitPVPName then
            local okPvp, rawPvp = pcall(UnitPVPName, unit)
            local pvpName = okPvp and Safe.String(rawPvp) or nil
            if pvpName and pvpName ~= "" then
                local pParsed = ExtractForeverNameFromLine(pvpName, baseParsed.firstName)
                if pParsed and pParsed.surname then
                    local saved = SaveResolved(pParsed)
                    return saved, CleanForeverUnitRealm(saved, rawRealm)
                end
            end
        end

        local tooltipTitle = ReadUnitTooltipTitle(unit, guid)
        if tooltipTitle then
            local tipParsed = ExtractForeverNameFromLine(tooltipTitle, baseParsed.firstName)
            if tipParsed then
                local saved = SaveResolved(tipParsed)
                return saved, CleanForeverUnitRealm(saved, rawRealm)
            end
        end
    end

    local rosterMatch = Compat.LookupForeverFullName(guid, baseParsed.firstName, not fastOnly)
    if rosterMatch then
        return rosterMatch, CleanForeverUnitRealm(rosterMatch, rawRealm)
    end

    if existingFullName and existingFullName ~= "" then
        local prevParsed = ParseForeverInternal(existingFullName)
        if prevParsed and prevParsed.surname and prevParsed.firstName:lower() == baseParsed.firstName:lower() then
            local saved = SaveResolved(prevParsed)
            return saved, CleanForeverUnitRealm(saved, rawRealm)
        end
    end

    return baseParsed, CleanForeverUnitRealm(baseParsed, rawRealm)
end

local cachedMyGuid
local cachedMyName
local cachedMyParsed
local cachedMyFirstLow
local lastMyResolveAttemptAt = 0

function Compat.IsMe(rawName, guid)
    if not cachedMyGuid then
        cachedMyGuid = Safe.String(Safe.Call(UnitGUID, "player"))
    end
    if guid ~= nil and cachedMyGuid then
        local cleanGuid = Safe.String(guid)
        if cleanGuid then
            return cleanGuid == cachedMyGuid
        end
    end
    local parsed = ParseCharInternal(rawName)
    if not cachedMyName or cachedMyName == "Unknown" or not (cachedMyParsed and cachedMyParsed.surname) then
        local nowMono = (GetTime and GetTime()) or 0
        if (not cachedMyParsed) or lastMyResolveAttemptAt == 0 or (nowMono - lastMyResolveAttemptAt) >= 5.0 then
            lastMyResolveAttemptAt = nowMono
            local resolved = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
            local liveName = (resolved and resolved.fullName) or Safe.String(Safe.Call(UnitName, "player"))
            if liveName and liveName ~= "" and liveName ~= "Unknown" then
                cachedMyName = liveName
                cachedMyParsed = ParseCharInternal(liveName)
                cachedMyFirstLow = cachedMyParsed and cachedMyParsed.firstName and LowerUtf8(cachedMyParsed.firstName) or nil
            end
        end
    end
    if not parsed or not cachedMyParsed then return false end
    if parsed.lookupKey == cachedMyParsed.lookupKey then return true end
    if not parsed.surname and cachedMyFirstLow and LowerUtf8(parsed.firstName) == cachedMyFirstLow then
        return true
    end
    return false
end

function Compat.ClassColor(classFile)
    if type(classFile) == "string" and classFile ~= "" then
        if C_ClassColor and C_ClassColor.GetClassColor then
            local color = C_ClassColor.GetClassColor(classFile)
            if color then return color.r, color.g, color.b end
        end
        if RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
            local c = RAID_CLASS_COLORS[classFile]
            return c.r, c.g, c.b
        end
    end
    return 0.85, 0.88, 0.92
end

local classHexCache = {}

function Compat.ClassHex(classFile)
    local cacheKey = type(classFile) == "string" and classFile ~= "" and classFile or "__DEFAULT__"
    local cached = classHexCache[cacheKey]
    if cached then return cached end
    local r, g, b = Compat.ClassColor(classFile)
    local hex = ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
    if classFile and classFile ~= "" then
        classHexCache[cacheKey] = hex
    elseif (r ~= 0.85 or g ~= 0.88 or b ~= 0.92) or (RAID_CLASS_COLORS or C_ClassColor) then
        classHexCache[cacheKey] = hex
    end
    return hex
end

local classByLocalized
function Compat.ClassFileFromLocalized(localized)
    if type(localized) ~= "string" or localized == "" then return nil end
    if not classByLocalized then
        classByLocalized = {}
        for file, label in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do classByLocalized[label] = file end
        for file, label in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do classByLocalized[label] = file end
    end
    return classByLocalized[localized]
end

function Compat.ClassFileFromGuid(guid)
    local cleanGuid = Safe.String(guid)
    if not cleanGuid then return nil end
    if GetPlayerInfoByGUID then
        local ok, _, classFile = pcall(GetPlayerInfoByGUID, cleanGuid)
        if ok and classFile and classFile ~= "" then
            local clean = Safe.String(classFile)
            if clean then return clean end
        end
    end
    if ns.Store then
        local byGuid = ns.Store.socialByGuid
        if byGuid then
            local sRow = byGuid[cleanGuid]
            if sRow and sRow.classFile and sRow.classFile ~= "" then
                return sRow.classFile
            end
        elseif ns.Store.social then
            for _, sRow in pairs(ns.Store.social) do
                if sRow.guid == cleanGuid and sRow.classFile and sRow.classFile ~= "" then
                    return sRow.classFile
                end
            end
        end
    end
    return nil
end

local cachedZoneName
local cachedZoneAt

function Compat.CurrentZoneName()
    local nowClock = (GetTime and GetTime()) or 0
    if cachedZoneName and cachedZoneName ~= "" and cachedZoneAt and (nowClock - cachedZoneAt) < 1.0 then
        return cachedZoneName
    end
    local mapID = Safe.Number(Safe.Call(C_Map and C_Map.GetBestMapForUnit, "player"))
    if mapID and C_Map and C_Map.GetMapInfo then
        local info = Safe.Call(C_Map.GetMapInfo, mapID)
        if type(info) == "table" and Safe.String(info.name) then
            cachedZoneName = info.name
            cachedZoneAt = nowClock
            return cachedZoneName
        end
    end
    local txt = Safe.String(Safe.Call(GetRealZoneText)) or Safe.String(Safe.Call(GetZoneText)) or ""
    if txt ~= "" then
        cachedZoneName = txt
        cachedZoneAt = nowClock
    end
    return txt
end

-- Return ordered WoW Forever whisper/addon target candidates for a character name.
-- Forever exposes two-word names ("FirstName Surname") in chat/roster, while
-- some internal tables store "FirstName-Surname" or "FirstName".
function Compat.BuildForeverTargetCandidates(raw)
    local parsed = ParseCharInternal(raw)
    if not parsed then return {} end

    local out, seen = {}, {}
    local function push(v)
        if v and v ~= "" and not seen[v] then
            seen[v] = true
            out[#out + 1] = v
        end
    end

    local firstName = parsed.firstName
    local surname = parsed.surname
    if (not surname or surname == "") and firstName and Compat.LookupForeverFullName then
        local fullRec = Compat.LookupForeverFullName(nil, firstName, false)
        if fullRec and fullRec.surname and fullRec.surname ~= "" then
            firstName = fullRec.firstName or firstName
            surname = fullRec.surname
        end
    end

    -- On WoW: Forever (16001), characters with surnames are addressed as "FirstName Surname"
    -- (or "FirstName-Surname", which the server maps "-" -> " "). Never append "-CAMWOW...Realm..."
    -- shard suffixes because the server maps "-" to a space and treats the shard label as a surname.
    if surname and surname ~= "" then
        push(firstName .. " " .. surname)
        push(firstName .. "-" .. surname)
    else
        push(firstName)
    end
    return out
end

-- Return ordered targeting candidates for TargetByName / macro targeting.
-- In WoW C-engine, character units are primarily addressed by their core firstName,
-- with full display name or hyphenated names as secondary candidates.
function Compat.GetForeverTargetVariants(raw)
    local parsed = ParseCharInternal(raw)
    if not parsed then
        local clean = Compat.CleanInput(raw)
        return (clean and clean ~= "") and { clean } or {}
    end

    local out, seen = {}, {}
    local function push(v)
        if v and v ~= "" and not seen[v] then
            seen[v] = true
            out[#out + 1] = v
        end
    end

    if parsed.surname and parsed.surname ~= "" then
        push(parsed.firstName .. " " .. parsed.surname)
        push(parsed.firstName .. "-" .. parsed.surname)
    end
    push(parsed.firstName)
    return out
end

function Compat.FormatForeverTarget(raw)
    local parsed = ParseCharInternal(raw)
    if not parsed then return Compat.CleanInput(raw) end
    if parsed.surname and parsed.surname ~= "" then
        return parsed.firstName .. " " .. parsed.surname
    end
    return parsed.firstName
end

local function GetActiveEditableChatBox()
    local eb = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
        or (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
    if (not eb) and _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.editBox then
        local defBox = _G.DEFAULT_CHAT_FRAME.editBox
        if defBox.IsShown and defBox:IsShown() then
            eb = defBox
        end
    end
    return eb
end

local function InsertDraftIntoActiveChatBox(draftText)
    local draft = (Compat.CleanChatMessage and Compat.CleanChatMessage(draftText)) or Compat.CleanInput(draftText)
    if not draft or draft == "" then return true end
    local eb = GetActiveEditableChatBox()
    if eb and eb.IsShown and eb:IsShown() and eb.GetText then
        local cur = Safe.String(eb:GetText()) or ""
        if cur == draft or cur:find(draft, 1, true) then
            if eb.SetCursorPosition then
                pcall(eb.SetCursorPosition, eb, #cur)
            end
            return true
        end
        if cur == "" or cur:match("^/%S+%s*$") or cur:match("^/%S+%s+%S+%s*$") then
            if eb.Insert then
                pcall(eb.Insert, eb, draft)
            end
            local after = Safe.String(eb:GetText()) or ""
            if (not after:find(draft, 1, true)) and cur == "" and eb.SetText then
                pcall(eb.SetText, eb, draft)
                after = Safe.String(eb:GetText()) or ""
            end
            if after:find(draft, 1, true) then
                if eb.SetCursorPosition then
                    pcall(eb.SetCursorPosition, eb, #after)
                end
                return true
            end
        end
    end
    return false
end

local function BeginIntentionalOfficialTell()
    local qr = ns.QuickReply
    if qr then
        qr._scIntentionalOfficialTellDepth = (qr._scIntentionalOfficialTellDepth or 0) + 1
    end
end

local function EndIntentionalOfficialTell()
    local qr = ns.QuickReply
    if qr and (qr._scIntentionalOfficialTellDepth or 0) > 0 then
        qr._scIntentionalOfficialTellDepth = qr._scIntentionalOfficialTellDepth - 1
    end
end

function Compat.Whisper(target, draftText)
    local clean = Compat.FormatForeverTarget(target)
    if not clean then return false end
    local parsedTarget = ParseCharInternal(clean)
    local slashName = clean:gsub("%s+", "-")
    local tellArg = clean:find("%s") and slashName or clean
    local draft = (Compat.CleanChatMessage and Compat.CleanChatMessage(draftText)) or Compat.CleanInput(draftText)
    local hasDraft = (draft and draft ~= "") and true or false
    local combatRedirecting = (ns.QuickReply and ns.QuickReply._redirectingBlizzCombatChat == true)
    if (not combatRedirecting) and ns.QuickReply and ns.QuickReply.PrepareTemporaryOfficialEditBox then
        ns.QuickReply:PrepareTemporaryOfficialEditBox(25)
    end
    BeginIntentionalOfficialTell()

    local function NormalizeTellCompare(rawTell)
        if type(rawTell) ~= "string" or rawTell == "" then
            return ""
        end
        local norm = Compat.FormatForeverTarget(rawTell) or rawTell
        return (Compat.LowerUtf8 and Compat.LowerUtf8(norm)) or norm:lower()
    end

    local wantTellNorm = NormalizeTellCompare(clean)
    local surnameLow = (parsedTarget and parsedTarget.surname and parsedTarget.surname ~= "")
        and ((Compat.LowerUtf8 and Compat.LowerUtf8(parsedTarget.surname)) or parsedTarget.surname:lower())
        or nil

    local function VerifyOrForceWhisperEditBox(forceParse, parseLine)
        local activeEb = GetActiveEditableChatBox()
        if not activeEb then return false end
        local curType = activeEb.GetChatType and Safe.String(activeEb:GetChatType())
            or (activeEb.GetAttribute and Safe.String(activeEb:GetAttribute("chatType")))
            or nil
        local curTell = activeEb.GetTellTarget and Safe.String(activeEb:GetTellTarget())
            or (activeEb.GetAttribute and Safe.String(activeEb:GetAttribute("tellTarget")))
            or nil
        local curTxt = Safe.String(activeEb.GetText and activeEb:GetText() or nil) or ""
        local curTrimLow = (Compat.LowerUtf8 and Compat.LowerUtf8(Compat.Trim(curTxt))) or Compat.Trim(curTxt):lower()
        local isSplitResidue = surnameLow ~= nil and curTrimLow == surnameLow
        local hasUnparsedSlash = curTxt:match("^%s*/%S+%s+") ~= nil
        local tellMismatch = (wantTellNorm ~= "") and (NormalizeTellCompare(curTell) ~= wantTellNorm)

        if curType ~= "WHISPER" or tellMismatch or isSplitResidue or hasUnparsedSlash then
            local isProt = (activeEb.IsProtected and activeEb:IsProtected()) == true
            if forceParse then
                local lineToParse = parseLine or ("/w " .. slashName .. " ")
                if activeEb.SetText and not isProt then
                    pcall(activeEb.SetText, activeEb, lineToParse)
                end
                if type(activeEb.ParseText) == "function" then
                    pcall(activeEb.ParseText, activeEb, 0)
                elseif ChatFrameUtil and type(ChatFrameUtil.ParseText) == "function" then
                    pcall(ChatFrameUtil.ParseText, activeEb, 0)
                elseif ChatEdit_ParseText then
                    pcall(ChatEdit_ParseText, activeEb, 0)
                end
                curType = activeEb.GetChatType and Safe.String(activeEb:GetChatType())
                    or (activeEb.GetAttribute and Safe.String(activeEb:GetAttribute("chatType")))
                    or nil
                curTell = activeEb.GetTellTarget and Safe.String(activeEb:GetTellTarget())
                    or (activeEb.GetAttribute and Safe.String(activeEb:GetAttribute("tellTarget")))
                    or nil
                curTxt = Safe.String(activeEb.GetText and activeEb:GetText() or nil) or ""
                tellMismatch = (wantTellNorm ~= "") and (NormalizeTellCompare(curTell) ~= wantTellNorm)
                hasUnparsedSlash = curTxt:match("^%s*/%S+%s+") ~= nil
            end
            if (curType ~= "WHISPER" or tellMismatch) and not isProt then
                if type(activeEb.SetChatType) == "function" then
                    pcall(activeEb.SetChatType, activeEb, "WHISPER")
                    if type(activeEb.SetTellTarget) == "function" then
                        pcall(activeEb.SetTellTarget, activeEb, clean)
                    end
                elseif activeEb.SetAttribute then
                    pcall(activeEb.SetAttribute, activeEb, "chatType", "WHISPER")
                    pcall(activeEb.SetAttribute, activeEb, "tellTarget", clean)
                end
                if hasUnparsedSlash and not parseLine and activeEb.SetText then
                    pcall(activeEb.SetText, activeEb, "")
                elseif isSplitResidue and activeEb.SetText then
                    pcall(activeEb.SetText, activeEb, "")
                end
                if type(activeEb.UpdateHeader) == "function" then
                    pcall(activeEb.UpdateHeader, activeEb)
                elseif ChatFrameUtil and type(ChatFrameUtil.UpdateHeader) == "function" then
                    pcall(ChatFrameUtil.UpdateHeader, activeEb)
                elseif ChatEdit_UpdateHeader then
                    pcall(ChatEdit_UpdateHeader, activeEb)
                end
            end
        end
        return true
    end

    local handled = false
    if ChatFrameUtil and ChatFrameUtil.SendTell then
        local ok = pcall(ChatFrameUtil.SendTell, tellArg)
        if ok then
            VerifyOrForceWhisperEditBox(true)
            if (not hasDraft) or InsertDraftIntoActiveChatBox(draft) then
                if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
                    ns.QuickReply:ShowActiveOfficialEditBox()
                end
                handled = true
            end
        end
    end
    if (not handled) and ChatFrame_SendTell then
        local ok = pcall(ChatFrame_SendTell, tellArg)
        if ok then
            VerifyOrForceWhisperEditBox(true)
            if (not hasDraft) or InsertDraftIntoActiveChatBox(draft) then
                if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
                    ns.QuickReply:ShowActiveOfficialEditBox()
                end
                handled = true
            end
        end
    end
    if not handled then
        local line = "/w " .. slashName .. " " .. (draft or "")
        if ChatFrameUtil and ChatFrameUtil.OpenChat then
            local ok = pcall(ChatFrameUtil.OpenChat, line)
            if ok then
                VerifyOrForceWhisperEditBox(true, line)
                if (not hasDraft) or InsertDraftIntoActiveChatBox(draft) then
                    if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
                        ns.QuickReply:ShowActiveOfficialEditBox()
                    end
                    handled = true
                end
            end
        end
        if (not handled) and ChatFrame_OpenChat then
            local ok = pcall(ChatFrame_OpenChat, line)
            if ok then
                VerifyOrForceWhisperEditBox(true, line)
                if (not hasDraft) or InsertDraftIntoActiveChatBox(draft) then
                    if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
                        ns.QuickReply:ShowActiveOfficialEditBox()
                    end
                    handled = true
                end
            end
        end
    end
    EndIntentionalOfficialTell()
    return handled
end

function Compat.BNetWhisper(bnetName, fallbackTarget, draftText)
    local cleanBNet
    if type(bnetName) == "string" and bnetName:find("|K", 1, true) then
        cleanBNet = bnetName:gsub("[%c]", ""):gsub("^%s*(.-)%s*$", "%1")
        if cleanBNet == "" then cleanBNet = nil end
    else
        cleanBNet = Compat.CleanInput(bnetName)
    end
    local cleanFallback = Compat.CleanInput(fallbackTarget)
    if cleanFallback and (cleanFallback:find("#", 1, true) or cleanFallback:match("^BNet #")) then
        cleanFallback = nil
    end
    if not cleanBNet and not cleanFallback then
        return false
    end
    local draft = (Compat.CleanChatMessage and Compat.CleanChatMessage(draftText)) or Compat.CleanInput(draftText)
    local hasDraft = (draft and draft ~= "") and true or false
    if (not (ns.QuickReply and ns.QuickReply._redirectingBlizzCombatChat == true))
        and ns.QuickReply and ns.QuickReply.PrepareTemporaryOfficialEditBox
    then
        ns.QuickReply:PrepareTemporaryOfficialEditBox(25)
    end
    if cleanBNet then
        BeginIntentionalOfficialTell()
        local handled = false
        if ChatFrameUtil and ChatFrameUtil.SendBNetTell then
            local ok = pcall(ChatFrameUtil.SendBNetTell, cleanBNet)
            if ok and ((not hasDraft) or InsertDraftIntoActiveChatBox(draft)) then
                if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
                    ns.QuickReply:ShowActiveOfficialEditBox()
                end
                handled = true
            end
        end
        if (not handled) and ChatFrame_SendBNetTell then
            local ok = pcall(ChatFrame_SendBNetTell, cleanBNet)
            if ok and ((not hasDraft) or InsertDraftIntoActiveChatBox(draft)) then
                if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
                    ns.QuickReply:ShowActiveOfficialEditBox()
                end
                handled = true
            end
        end
        EndIntentionalOfficialTell()
        if handled then
            return true
        end
    end
    if cleanFallback then
        return Compat.Whisper(cleanFallback, draftText)
    end
    return false
end

function Compat.GetMyGroupMemberConnection(target, guid)
    if not (Compat.IsInGroup and Compat.IsInGroup()) then
        return nil
    end
    local cleanGuid = Safe.String(guid)
    local lk, first, _, surname
    if type(target) == "string" and target ~= "" then
        lk, first, _, surname = Compat.ParseCharacterFields(target)
    end
    local members = ns.Group and ns.Group.members
    if type(members) == "table" and #members > 0 then
        for _, m in ipairs(members) do
            local matched = false
            if cleanGuid and m.guid and cleanGuid == m.guid then
                matched = true
            elseif lk and m.lookupKey then
                if lk == m.lookupKey then
                    matched = true
                elseif (not surname) and first and m.displayName then
                    local _, mFirst = Compat.ParseCharacterFields(m.displayName)
                    if mFirst and mFirst:lower() == first:lower() then
                        matched = true
                    end
                end
            end
            if matched then
                if m.unit and UnitIsConnected then
                    local liveConn = Safe.Value(Safe.Call(UnitIsConnected, m.unit))
                    if liveConn ~= nil then
                        return liveConn == true
                    end
                end
                return m.online ~= false
            end
        end
    end
    if Compat.IsInRaid then
        local isRaid = Compat.IsInRaid()
        local count = Compat.GetNumGroupMembers and Compat.GetNumGroupMembers() or 0
        local prefix = isRaid and "raid" or "party"
        local limit = isRaid and math.min(40, count) or math.min(4, count)
        for i = 1, limit do
            local unit = prefix .. i
            if UnitExists and Safe.Value(Safe.Call(UnitExists, unit)) == true then
                local mGuid = Safe.String(Safe.Call(UnitGUID, unit))
                local matched = (cleanGuid ~= nil and mGuid ~= nil and mGuid == cleanGuid)
                if not matched and lk then
                    local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName(unit, mGuid, nil, true)
                    local uName = (resolved and resolved.fullName) or Safe.String(Safe.Call(UnitName, unit))
                    local uLk, uFirst = nil, nil
                    if uName and uName ~= "" then
                        uLk, uFirst = Compat.ParseCharacterFields(uName)
                    end
                    if uLk == lk or ((not surname) and first and uFirst and uFirst:lower() == first:lower()) then
                        matched = true
                    end
                end
                if matched then
                    if UnitIsConnected then
                        return Safe.Value(Safe.Call(UnitIsConnected, unit)) == true
                    end
                    return true
                end
            end
        end
    end
    return nil
end

function Compat.IsInMyGroupConnected(target, guid)
    return Compat.GetMyGroupMemberConnection(target, guid) == true
end

function Compat.IsInMyGroup(target, guid)
    return Compat.GetMyGroupMemberConnection(target, guid) ~= nil
end

local function FindOnlineBNetGameForInvite(bnetAccountID, cleanCharName)
    local targetBNetId = Safe.Number(bnetAccountID)
    if (not targetBNetId) and cleanCharName and ns.Store then
        local lk = Compat.ParseCharacterFields and select(1, Compat.ParseCharacterFields(cleanCharName))
        local row = lk and ((ns.Store.socialByLookup and ns.Store.socialByLookup[lk]) or (ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[lk]))
        if row and row.bnetAccountID then
            targetBNetId = Safe.Number(row.bnetAccountID)
        end
    end
    if not targetBNetId or not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then
        return nil, nil
    end
    local ok, accInfo = pcall(C_BattleNet.GetAccountInfoByID, targetBNetId)
    if not (ok and type(accInfo) == "table") then return nil, nil end
    local gi = accInfo.gameAccountInfo
    if type(gi) ~= "table" or Safe.Value(gi.isOnline) ~= true then
        return nil, nil
    end
    local wowProg = BNET_CLIENT_WOW or "WoW"
    if Safe.String(gi.clientProgram) ~= wowProg then
        return nil, nil
    end
    local gId = Safe.Number(gi.gameAccountID)
    if not gId then return nil, nil end
    local canCoop = true
    if CanCooperateWithGameAccount then
        local okC, coop = pcall(CanCooperateWithGameAccount, accInfo)
        if okC and coop ~= nil then
            canCoop = Safe.Value(coop) == true
        end
    end
    return gId, {
        canCoop = canCoop,
        charName = Safe.String(gi.characterName),
        factionName = Safe.String(gi.factionName),
    }
end

function Compat.Invite(target, bnetAccountID)
    local clean = Compat.FormatForeverTarget(target)
    if clean and clean ~= "" and Compat.IsMe and Compat.IsMe(clean) then
        return false
    end
    local gId, giMeta = FindOnlineBNetGameForInvite(bnetAccountID, clean)
    local myFaction = UnitFactionGroup and Safe.String(Safe.Call(UnitFactionGroup, "player"))
    local isKnownCrossFaction = (giMeta and giMeta.factionName and myFaction and giMeta.factionName ~= myFaction) == true

    local preferBNet = false
    if gId and BNInviteFriend then
        if not clean or clean == "" then
            preferBNet = true
        elseif isKnownCrossFaction then
            -- Cross-faction or BNet-mediated invite must go through Battle.net friend invite.
            preferBNet = true
        elseif giMeta and giMeta.charName and clean then
            local cFirst = Compat.ParseCharacterFields and select(2, Compat.ParseCharacterFields(clean))
            local bFirst = Compat.ParseCharacterFields and select(2, Compat.ParseCharacterFields(giMeta.charName))
            if cFirst and bFirst and cFirst:lower() ~= bFirst:lower() then
                preferBNet = true
            end
        end
    end

    if preferBNet and gId and BNInviteFriend then
        local ok = pcall(BNInviteFriend, gId)
        if ok then return true end
    end

    if clean and clean ~= "" and not isKnownCrossFaction then
        if C_PartyInfo and C_PartyInfo.InviteUnit then
            local ok = pcall(C_PartyInfo.InviteUnit, clean)
            if ok then return true end
        end
        if InviteUnit then
            local ok = pcall(InviteUnit, clean)
            if ok then return true end
        end
    end

    if gId and BNInviteFriend then
        local ok = pcall(BNInviteFriend, gId)
        if ok then return true end
    end
    return false
end

local function IsInCombatNow()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function RefreshFriendsAfterEdit()
    if not IsInCombatNow() then
        if C_FriendList and C_FriendList.ShowFriends then
            pcall(C_FriendList.ShowFriends)
        elseif ShowFriends then
            pcall(ShowFriends)
        end
    end
    if ns and ns.Social and ns.Social.QueueScan then
        ns.Social:QueueScan(0.2, true)
    end
end

function Compat.AddCharacterFriend(targetName, noteText)
    if IsInCombatNow() then return false end
    local clean = Compat.FormatForeverTarget(targetName)
    if not clean or clean == "" then return false end
    local cleanNote = Compat.CleanPayloadField(noteText or "", 48)
    if C_FriendList and C_FriendList.AddFriend then
        local ok = pcall(C_FriendList.AddFriend, clean, cleanNote)
        if ok then
            RefreshFriendsAfterEdit()
            return true
        end
    end
    if AddFriend then
        local ok = pcall(AddFriend, clean)
        if ok then
            RefreshFriendsAfterEdit()
            return true
        end
    end
    return false
end

function Compat.RemoveCharacterFriend(targetName)
    if IsInCombatNow() then return false end
    local clean = Compat.FormatForeverTarget(targetName)
    if not clean or clean == "" then return false end
    if C_FriendList and C_FriendList.RemoveFriend then
        local ok, removed = pcall(C_FriendList.RemoveFriend, clean)
        if ok and removed ~= false then
            RefreshFriendsAfterEdit()
            return true
        end
    end
    if RemoveFriend then
        local ok = pcall(RemoveFriend, clean)
        if ok then
            RefreshFriendsAfterEdit()
            return true
        end
    end
    return false
end

function Compat.SetCharacterFriendNote(targetName, noteText)
    if IsInCombatNow() then return false end
    local clean = Compat.FormatForeverTarget(targetName)
    if not clean or clean == "" then return false end
    local cleanNote = Compat.CleanPayloadField(noteText or "", 48)
    if C_FriendList and C_FriendList.SetFriendNotes then
        local ok, updated = pcall(C_FriendList.SetFriendNotes, clean, cleanNote)
        if ok and updated ~= false then
            RefreshFriendsAfterEdit()
            return true
        end
    end
    if SetFriendNotes then
        local ok = pcall(SetFriendNotes, clean, cleanNote)
        if ok then
            RefreshFriendsAfterEdit()
            return true
        end
    end
    return false
end

function Compat.SetBNetFriendNote(bnetAccountID, noteText)
    if IsInCombatNow() then return false end
    local accId = Safe.Number(bnetAccountID)
    if not accId then return false end
    local cleanNote = Compat.CleanPayloadField(noteText or "", 127)
    if C_BattleNet and C_BattleNet.SetFriendNote then
        local ok = pcall(C_BattleNet.SetFriendNote, accId, cleanNote)
        if ok then return true end
    end
    if BNSetFriendNote then
        local ok = pcall(BNSetFriendNote, accId, cleanNote)
        if ok then return true end
    end
    return false
end

function Compat.SetBNetFriendFavorite(bnetAccountID, isFav)
    if IsInCombatNow() then return false end
    local accId = Safe.Number(bnetAccountID)
    if not accId then return false end
    local fav = isFav == true
    if C_BattleNet and C_BattleNet.SetFriendFavorite then
        local ok = pcall(C_BattleNet.SetFriendFavorite, accId, fav)
        if ok then return true end
    end
    if BNSetFriendFavorite then
        local ok = pcall(BNSetFriendFavorite, accId, fav)
        if ok then return true end
    end
    return false
end

function Compat.SendBNetFriendInvite(tagOrEmail, noteText)
    if IsInCombatNow() then return false end
    local clean = Compat.Trim and Compat.Trim(tagOrEmail or "") or tostring(tagOrEmail or "")
    clean = clean:gsub("[%c]", "")
    if clean == "" or (not clean:find("#", 1, true) and not clean:find("@", 1, true)) then
        return false
    end
    local cleanNote = Compat.CleanPayloadField(noteText or "", 127)
    if BNSendFriendInvite then
        local ok = pcall(BNSendFriendInvite, clean, cleanNote ~= "" and cleanNote or nil)
        if ok then return true end
    end
    return false
end

function Compat.RemoveBNetFriend(bnetAccountID)
    if IsInCombatNow() then return false end
    local accId = Safe.Number(bnetAccountID)
    if not accId then return false end
    if BNRemoveFriend then
        local ok = pcall(BNRemoveFriend, accId)
        if ok then return true end
    end
    return false
end

function Compat.GetPendingBNetInvites()
    local out = {}
    if not BNGetNumFriendInvites then
        return out
    end
    local count = Safe.Number(Safe.Call(BNGetNumFriendInvites)) or 0
    for i = 1, count do
        local inviteID, accountName
        if C_BattleNet and C_BattleNet.GetFriendInviteInfoByIndex then
            local info = Safe.Call(C_BattleNet.GetFriendInviteInfoByIndex, i)
            if type(info) == "table" then
                inviteID = Safe.Number(info.inviteID)
                accountName = Safe.String(info.accountName) or Safe.String(info.battleTag)
            end
        elseif BNGetFriendInviteInfo then
            local ok, id, acc = pcall(BNGetFriendInviteInfo, i)
            if ok then
                inviteID = Safe.Number(id)
                accountName = Safe.String(acc)
            end
        end
        if inviteID then
            out[#out + 1] = {
                inviteID = inviteID,
                accountName = accountName or ("Battle.net #" .. tostring(inviteID)),
            }
        end
    end
    return out
end

function Compat.RespondBNetInvite(inviteID, accept)
    if IsInCombatNow() then return false end
    local id = Safe.Number(inviteID)
    if not id then return false end
    if accept then
        if BNAcceptFriendInvite then
            local ok = pcall(BNAcceptFriendInvite, id)
            return ok == true
        end
    else
        if BNDeclineFriendInvite then
            local ok = pcall(BNDeclineFriendInvite, id)
            return ok == true
        end
    end
    return false
end

function Compat.FormatMoney(copper)
    copper = tonumber(copper) or 0
    local neg = copper < 0
    local abs = math.floor(math.abs(copper) + 0.5)
    local g = math.floor(abs / 10000)
    local s = math.floor(abs / 100) % 100
    local c = abs % 100
    local prefix = (neg and abs > 0) and "-" or ""
    if g > 0 then
        return prefix .. ("%dg %ds"):format(g, s)
    elseif s > 0 then
        return prefix .. ("%ds %dc"):format(s, c)
    end
    return prefix .. ("%dc"):format(c)
end

function Compat.FormatRelativeTime(timestamp, L)
    if not timestamp or timestamp <= 0 then return "-" end
    local delta = math.max(0, time() - timestamp)
    if delta < 45 then
        return L["just now"]
    elseif delta < 60 then
        return L["%ds ago"]:format(delta)
    elseif delta < 3600 then
        return L["%dm ago"]:format(math.floor(delta / 60))
    elseif delta < 86400 then
        return L["%dh ago"]:format(math.floor(delta / 3600))
    end
    return L["%dd ago"]:format(math.floor(delta / 86400))
end

-- Universal Group / Raid / Party compatibility for WoW Forever (16001 / 1.12 backend).
function Compat.IsInGroup()
    if IsInGroup then
        local ok, val = pcall(IsInGroup)
        if ok and Safe.Value(val) == true then
            return true
        end
        if _G.LE_PARTY_CATEGORY_INSTANCE then
            local okInst, valInst = pcall(IsInGroup, _G.LE_PARTY_CATEGORY_INSTANCE)
            if okInst and Safe.Value(valInst) == true then
                return true
            end
        end
        if ok and Safe.Value(val) ~= nil then
            return Safe.Value(val) == true
        end
    end
    if IsInRaid then
        local ok, val = pcall(IsInRaid)
        if ok and Safe.Value(val) == true then
            return true
        end
    end
    if GetNumRaidMembers then
        local ok, num = pcall(GetNumRaidMembers)
        if ok and Safe.Number(num) and num > 0 then
            return true
        end
    end
    if GetNumPartyMembers then
        local ok, num = pcall(GetNumPartyMembers)
        if ok and Safe.Number(num) and num > 0 then
            return true
        end
    end
    if GetNumGroupMembers then
        local ok, num = pcall(GetNumGroupMembers)
        if ok and Safe.Number(num) and num > 0 then
            return true
        end
    end
    return false
end

function Compat.IsInRaid()
    if IsInRaid then
        local ok, val = pcall(IsInRaid)
        if ok and Safe.Value(val) ~= nil then
            return Safe.Value(val) == true
        end
    end
    if GetNumRaidMembers then
        local ok, num = pcall(GetNumRaidMembers)
        if ok and Safe.Number(num) and num > 0 then
            return true
        end
    end
    return false
end

function Compat.GetNumGroupMembers()
    if GetNumGroupMembers then
        local ok, num = pcall(GetNumGroupMembers)
        if ok and Safe.Number(num) and num > 0 then
            return num
        end
    end
    if GetNumRaidMembers then
        local ok, num = pcall(GetNumRaidMembers)
        if ok and Safe.Number(num) and num > 0 then
            return num
        end
    end
    if GetNumPartyMembers then
        local ok, num = pcall(GetNumPartyMembers)
        if ok and Safe.Number(num) and num > 0 then
            return num + 1
        end
    end
    if Compat.IsInGroup() then
        return 1
    end
    return 0
end

function Compat.IsGroupLeader(unit)
    unit = unit or "player"
    if UnitIsGroupLeader then
        local ok, val = pcall(UnitIsGroupLeader, unit)
        if ok and Safe.Value(val) == true then
            return true
        end
    end
    if unit == "player" then
        if IsPartyLeader then
            local ok, val = pcall(IsPartyLeader)
            if ok and Safe.Value(val) == true then
                return true
            end
        end
        if IsRaidLeader then
            local ok, val = pcall(IsRaidLeader)
            if ok and Safe.Value(val) == true then
                return true
            end
        end
    end
    if UnitIsPartyLeader then
        local ok, val = pcall(UnitIsPartyLeader, unit)
        if ok and Safe.Value(val) == true then
            return true
        end
    end
    return false
end

function Compat.IsGroupAssistant(unit)
    unit = unit or "player"
    if UnitIsGroupAssistant then
        local ok, val = pcall(UnitIsGroupAssistant, unit)
        if ok and Safe.Value(val) == true then
            return true
        end
    end
    if unit == "player" and IsRaidOfficer then
        local ok, val = pcall(IsRaidOfficer)
        if ok and Safe.Value(val) == true then
            return true
        end
    end
    return false
end

function Compat.LeaveGroup()
    if C_PartyInfo and C_PartyInfo.LeaveParty then
        local ok = pcall(C_PartyInfo.LeaveParty)
        if ok then return true end
    end
    if LeaveParty then
        local ok = pcall(LeaveParty)
        if ok then return true end
    end
    return false
end

function Compat.CanManageGroupListing()
    if not Compat.IsInGroup() then
        return true
    end
    return Compat.IsGroupLeader("player") == true
end

function Compat.CanInviteToGroup()
    if not Compat.IsInGroup() then
        return true
    end
    if Compat.IsGroupLeader("player") then
        return true
    end
    if Compat.IsInRaid() and Compat.IsGroupAssistant("player") then
        return true
    end
    return false
end

function Compat.GetGroupLeaderName()
    if not Compat.IsInGroup() then
        return nil
    end
    local function ResolveUnitLabel(unit)
        if Compat.ResolveUnitFullName then
            local rec = Compat.ResolveUnitFullName(unit, nil, nil, true)
            if type(rec) == "table" and (rec.displayName or rec.fullName) then
                return rec.displayName or rec.fullName
            end
        end
        if UnitName then
            return Safe.String(Safe.Call(UnitName, unit))
        end
        return nil
    end
    if Compat.IsGroupLeader("player") then
        return ResolveUnitLabel("player")
    end
    if Compat.IsInRaid() then
        local maxCount = (GetNumGroupMembers and Safe.Number(Safe.Call(GetNumGroupMembers))) or 40
        for i = 1, math.min(40, math.max(1, maxCount)) do
            local unit = "raid" .. i
            if Compat.IsGroupLeader(unit) then
                return ResolveUnitLabel(unit)
            end
        end
    else
        for i = 1, 4 do
            local unit = "party" .. i
            if Compat.IsGroupLeader(unit) then
                return ResolveUnitLabel(unit)
            end
        end
    end
    return nil
end

local ALLIANCE_RACE_SET = {
    human = true, humano = true, humana = true,
    dwarf = true, anao = true, ["anão"] = true, enano = true, enana = true,
    nightelf = true, ["night elf"] = true, ["elfo noturno"] = true, ["elfa noturna"] = true, ["elfo de la noche"] = true, ["elfa de la noche"] = true,
    gnome = true, gnomo = true, gnoma = true,
    draenei = true, worgen = true,
    highelf = true, ["high elf"] = true, ["alto elfo"] = true, ["alta elfa"] = true,
}

local HORDE_RACE_SET = {
    orc = true, orco = true,
    scourge = true, undead = true, renegado = true, renegada = true, ["morto-vivo"] = true, ["morta-viva"] = true, ["no-muerto"] = true, ["no-muerta"] = true,
    tauren = true, troll = true, goblin = true,
    bloodelf = true, ["blood elf"] = true, ["elfo sangrento"] = true, ["elfa sangrenta"] = true, ["elfo de sangre"] = true, ["elfa de sangre"] = true,
}

local function NormalizeFactionTag(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    if raw == "Alliance" or raw == "Horde" then return raw end
    local low = raw:lower()
    if low == "alliance" or low:find("alian", 1, true) then
        return "Alliance"
    elseif low == "horde" or low:find("hord", 1, true) then
        return "Horde"
    end
    return nil
end

function Compat.NormalizeFaction(raw)
    return NormalizeFactionTag(raw)
end

function Compat.FactionIconMarkup(faction, size)
    local norm = NormalizeFactionTag(faction)
    if not norm then return "" end
    local sz = tonumber(size) or 13
    if sz < 8 then sz = 8 elseif sz > 32 then sz = 32 end
    if norm == "Alliance" then
        return string.format("|TInterface\\TargetingFrame\\UI-PVP-Alliance:%d:%d:0:0:64:64:5:37:3:37|t ", sz, sz)
    end
    return string.format("|TInterface\\TargetingFrame\\UI-PVP-Horde:%d:%d:0:0:64:64:5:37:3:37|t ", sz, sz)
end

function Compat.FavoriteStarMarkup(size)
    local sz = tonumber(size) or 13
    if sz < 8 then sz = 8 elseif sz > 32 then sz = 32 end
    return string.format("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:%d:%d:0:0|t ", sz, sz)
end

function Compat.BNetIconMarkup(size)
    local sz = tonumber(size) or 14
    if sz < 8 then sz = 8 elseif sz > 32 then sz = 32 end
    return string.format("|TInterface\\ChatFrame\\UI-ChatIcon-BattleNet:%d:%d:0:0|t", sz, sz)
end

function Compat.AddonIconMarkup(verified, size)
    local sz = tonumber(size) or 13
    if sz < 8 then sz = 8 elseif sz > 32 then sz = 32 end
    if verified == false then
        return string.format("|TInterface\\AddOns\\SocialCentral\\Media\\icon:%d:%d:0:0:64:64:0:64:0:64:145:195:240|t", sz, sz)
    end
    return string.format("|TInterface\\AddOns\\SocialCentral\\Media\\icon:%d:%d:0:0|t", sz, sz)
end

function Compat.StatusIconMarkup(kind, size)
    local sz = tonumber(size) or 13
    if sz < 8 then sz = 8 elseif sz > 32 then sz = 32 end
    local k = type(kind) == "string" and kind:upper() or ""
    if k == "AFK" then
        local tex = (type(FRIENDS_TEXTURE_AFK) == "string" and FRIENDS_TEXTURE_AFK ~= "") and FRIENDS_TEXTURE_AFK or "Interface\\FriendsFrame\\StatusIcon-Away"
        return string.format("|T%s:%d:%d:0:0|t", tex, sz, sz)
    elseif k == "DND" then
        local tex = (type(FRIENDS_TEXTURE_DND) == "string" and FRIENDS_TEXTURE_DND ~= "") and FRIENDS_TEXTURE_DND or "Interface\\FriendsFrame\\StatusIcon-DnD"
        return string.format("|T%s:%d:%d:0:0|t", tex, sz, sz)
    elseif k == "GOOD" or k == "READY" then
        return string.format("|TInterface\\RAIDFRAME\\ReadyCheck-Ready:%d:%d:0:0|t", sz, sz)
    elseif k == "AVOID" or k == "NOTREADY" then
        return string.format("|TInterface\\RAIDFRAME\\ReadyCheck-NotReady:%d:%d:0:0|t", sz, sz)
    elseif k == "BLOCK" or k == "DEAD" then
        return string.format("|TInterface\\TARGETINGFRAME\\UI-TargetingFrame-Skull:%d:%d:0:0|t", sz, sz)
    elseif k == "LEADER" or k == "GROUP" then
        return string.format("|TInterface\\GroupFrame\\UI-Group-LeaderIcon:%d:%d:0:0|t", sz, sz)
    elseif k == "FRIEND" then
        return string.format("|TInterface\\FriendsFrame\\UI-Toast-FriendOnlineIcon:%d:%d:0:0|t", sz, sz)
    elseif k == "CHAT" then
        return string.format("|TInterface\\ChatFrame\\UI-ChatIcon-Chat-Up:%d:%d:0:0|t", sz, sz)
    elseif k == "WATCH" then
        return string.format("|TInterface\\Icons\\INV_Misc_Spyglass_03:%d:%d:0:0:64:64:5:59:5:59|t", sz, sz)
    end
    return ""
end

function Compat.FactionFromRace(raceStrOrId)
    if type(raceStrOrId) == "number" then
        if C_CreatureInfo and C_CreatureInfo.GetFactionInfo then
            local fInfo = Safe.Call(C_CreatureInfo.GetFactionInfo, raceStrOrId)
            local fGroup = type(fInfo) == "table" and NormalizeFactionTag(Safe.String(fInfo.groupTag))
            if fGroup then return fGroup end
        end
        return nil
    end
    if type(raceStrOrId) ~= "string" or raceStrOrId == "" then
        return nil
    end
    local clean = (Compat.Trim(raceStrOrId)):lower()
    local compact = clean:gsub("[%s%-']", "")
    if ALLIANCE_RACE_SET[clean] or ALLIANCE_RACE_SET[compact] then
        return "Alliance"
    end
    if HORDE_RACE_SET[clean] or HORDE_RACE_SET[compact] then
        return "Horde"
    end
    return nil
end

function Compat.ResolveCharacterFaction(nameOrKey, guidHint, bnetAccountID)
    local cleanName = Safe.String(nameOrKey)
    local cleanGuid = Safe.String(guidHint)
    if (cleanName or cleanGuid) and Compat.IsMe and Compat.IsMe(cleanName, cleanGuid) then
        return (Compat.PlayerFaction())
    end
    if cleanGuid and GetPlayerInfoByGUID then
        local ok, _, _, locRace, engRace = pcall(GetPlayerInfoByGUID, cleanGuid)
        if ok then
            local fac = Compat.FactionFromRace(Safe.String(engRace) or Safe.String(locRace))
            if fac then return fac end
        end
    end

    local lookupKey, firstName, _, surname
    if cleanName and cleanName ~= "" then
        lookupKey, firstName, _, surname = Compat.ParseCharacterFields(cleanName)
    end

    local Store = ns.Store
    if lookupKey then
        local altsTbl = ns.db and ns.db.alts
        if type(altsTbl) == "table" then
            local curPool = Compat.RealmPool(Compat.Realm())
            local firstLow = firstName and firstName:lower() or nil
            local surnameLow = (surname and surname ~= "") and surname:lower() or nil
            local altFacMatch, altFirstCount, altFirstFac = nil, 0, nil
            for _, alt in pairs(altsTbl) do
                if type(alt) == "table" and alt.faction and not (cleanGuid and alt.guid and alt.guid ~= cleanGuid) then
                    local rName = (type(alt.realmName) == "string" and alt.realmName ~= "") and alt.realmName or nil
                    local rPool = (type(alt.realmPool) == "string" and alt.realmPool ~= "") and alt.realmPool or nil
                    local altPool = (rName and Compat.RealmPool(rName))
                        or (rPool and Compat.RealmPool(rPool))
                        or curPool
                    if altPool == curPool then
                        local altParsedKey, altFirst, _, altSurname = Compat.ParseCharacterFields(alt.fullName or alt.name or "")
                        if (not altSurname or altSurname == "") and type(alt.surname) == "string" and alt.surname ~= "" then
                            altSurname = alt.surname
                        end
                        local altSurnameLow = (altSurname and altSurname ~= "") and altSurname:lower() or nil
                        local surnameMismatch = surnameLow and altSurnameLow and (surnameLow ~= altSurnameLow)
                        if altParsedKey == lookupKey then
                            altFacMatch = alt.faction
                            break
                        elseif firstLow and altFirst and altFirst:lower() == firstLow and not surnameMismatch then
                            altFirstCount = altFirstCount + 1
                            altFirstFac = alt.faction
                        end
                    end
                end
            end
            local normAlt = NormalizeFactionTag(altFacMatch or (altFirstCount == 1 and altFirstFac or nil))
            if normAlt then return normAlt end
        end

        if Store then
            local myFac = Compat.PlayerFaction()
            local oppFac = (myFac == "Horde") and "Alliance" or "Horde"

            local dirRow = Store.socialDirectoryByLookup and Store.socialDirectoryByLookup[lookupKey]
            local socRow = Store.socialByLookup and Store.socialByLookup[lookupKey]
            for i = 1, 2 do
                local row = (i == 1) and socRow or dirRow
                if type(row) == "table" then
                    local rf = NormalizeFactionTag(row.faction)
                    if rf then return rf end
                    if row.sameFaction == false then return oppFac end
                    if row.sameFaction == true or (row.sources and (row.sources.guild or row.sources.friend)) then
                        return myFac
                    end
                end
            end

            if ns.Social and ns.Social.GetBNetLinkInfo then
                local bInfo = ns.Social:GetBNetLinkInfo(lookupKey)
                if type(bInfo) == "table" then
                    local bf = NormalizeFactionTag(bInfo.faction)
                    if bf then return bf end
                    if bInfo.sameFaction == false and (bInfo.activeLookupKey == lookupKey or not bInfo.activeLookupKey) then
                        return oppFac
                    elseif bInfo.sameFaction == true and (bInfo.activeLookupKey == lookupKey or not bInfo.activeLookupKey) then
                        return myFac
                    end
                end
            end

            if Store.guildRosterRanks and Store.guildRosterRanks[lookupKey] then
                return myFac
            end
            if Store.nearby and Store.nearby[lookupKey] then
                return myFac
            end
            if Store.GetRecentCompanion and Store:GetRecentCompanion(lookupKey) then
                return myFac
            end
        end
    end

    if bnetAccountID and Store then
        local bRow = (Store.socialDirectoryByBNet and (Store.socialDirectoryByBNet[bnetAccountID] or Store.socialDirectoryByBNet[tonumber(bnetAccountID)]))
            or (Store.socialDirectoryByKey and Store.socialDirectoryByKey["bnet:" .. tostring(bnetAccountID)])
        if type(bRow) == "table" then
            local bf = NormalizeFactionTag(bRow.faction)
            if bf then return bf end
            if bRow.sameFaction == false then
                return (Compat.PlayerFaction() == "Horde") and "Alliance" or "Horde"
            elseif bRow.sameFaction == true then
                return Compat.PlayerFaction()
            end
        end
    end

    if lookupKey and ns.Chat and type(ns.Chat.knownFactionByKey) == "table" then
        local kf = NormalizeFactionTag(ns.Chat.knownFactionByKey[lookupKey])
        if kf then return kf end
    end

    return nil
end

function Compat.IsInGuild()
    if IsInGuild and Safe and Safe.Value and Safe.Value(Safe.Call(IsInGuild)) == true then
        return true
    end
    if GetGuildInfo and Safe and Safe.String then
        local gName = Safe.String(Safe.Call(GetGuildInfo, "player"))
        if gName and gName ~= "" then
            return true
        end
    end
    if GetNumGuildMembers and Safe and Safe.Number then
        local total = Safe.Number(Safe.Call(GetNumGuildMembers)) or 0
        if total > 0 then
            return true
        end
    end
    if C_Club and C_Club.GetGuildClubId and Safe and Safe.Number then
        local gClubId = Safe.Number(Safe.Call(C_Club.GetGuildClubId)) or 0
        if gClubId > 0 then
            return true
        end
    end
    return false
end

function Compat.ShouldShowGuildFeatures()
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive()
        and ns.Store and ns.Store.guildInfo and ns.Store.guildInfo.inGuild
    then
        return true
    end
    local s = ns.db and ns.db.settings
    if not s or s.hideGuildFeaturesWhenNoGuild ~= false then
        return Compat.IsInGuild()
    end
    return true
end

function Compat.IsAddonEnabled()
    local s = ns.db and ns.db.settings
    if s and s.addonEnabled == false then
        return false
    end
    return true
end

function Compat.GetChatUiMode()
    if not Compat.IsAddonEnabled() then
        return "official"
    end
    if Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("chat") then
        return "official"
    end
    local s = ns.db and ns.db.settings
    if s and s.moduleChatEnabled == false then
        return "official"
    end
    if s and s.chatUiMode == "official" then
        return "official"
    end
    if not s or (s.chatUiMode ~= "addon" and s.chatUiMode ~= "official") then
        return "official"
    end
    return "addon"
end

function Compat.HasChosenChatUiMode()
    local s = ns.db and ns.db.settings
    return (s ~= nil) and (s.chatUiMode == "addon" or s.chatUiMode == "official")
end

function Compat.IsAddonChatMode()
    return Compat.GetChatUiMode() == "addon"
end

function Compat.IsOfficialChatMode()
    return Compat.GetChatUiMode() == "official"
end

local ADDON_MODULE_MAP = {
    alts = "SocialCentral_Alts",
    c = "SocialCentral_Alts",
    character = "SocialCentral_Alts",
    mail = "SocialCentral_Alts",
    sendmail = "SocialCentral_Alts",
    tradeskill = "SocialCentral_Alts",
    profession = "SocialCentral_Alts",
    professions = "SocialCentral_Alts",
    bars = "SocialCentral_Bars",
    quickbar = "SocialCentral_Bars",
    skillcombo = "SocialCentral_Bars",
    combo = "SocialCentral_Bars",
    chat = "SocialCentral_Chat",
    rooms = "SocialCentral_Chat",
    chatframe = "SocialCentral_Chat",
    officialchat = "SocialCentral_Chat",
    worldbubbles = "SocialCentral_Chat",
    mentions = "SocialCentral_Chat",
    chromie = "SocialCentral_Guide",
    guides = "SocialCentral_Guide",
    guide = "SocialCentral_Guide",
    encyclopedia = "SocialCentral_Guide",
    ask = "SocialCentral_Guide",
    chromieguide = "SocialCentral_Guide",
    talentguide = "SocialCentral_Guide",
    talents = "SocialCentral_Guide",
    group = "SocialCentral_Group",
    runs = "SocialCentral_Group",
    lfg = "SocialCentral_Group",
    i = "SocialCentral_Group",
    clan = "SocialCentral_Guild",
    guild = "SocialCentral_Guild",
    diplomacy = "SocialCentral_Guild",
    j = "SocialCentral_Guild",
    loot = "SocialCentral_Loot",
    lootroll = "SocialCentral_Loot",
    roll = "SocialCentral_Loot",
    loottracker = "SocialCentral_Loot",
    drops = "SocialCentral_Loot",
    saques = "SocialCentral_Loot",
    quempegou = "SocialCentral_Loot",
    heldloot = "SocialCentral_Loot",
    keyitems = "SocialCentral_Loot",
    mainwindow = "SocialCentral_MainWindow",
    hub = "SocialCentral_MainWindow",
    window = "SocialCentral_MainWindow",
    radar = "SocialCentral_Radar",
    spotter = "SocialCentral_Radar",
    targets = "SocialCentral_Radar",
    social = "SocialCentral_Social",
    o = "SocialCentral_Social",
    watchlist = "SocialCentral_Social",
    watch = "SocialCentral_Social",
    nearby = "SocialCentral_Social",
    socialmemory = "SocialCentral_Social",
    world = "SocialCentral_World",
    gather = "SocialCentral_World",
    gatherhighlight = "SocialCentral_World",
    keeptracking = "SocialCentral_World",
    tracking = "SocialCentral_World",
    flighttimes = "SocialCentral_World",
    flight = "SocialCentral_World",
}

local LOD_ADDON_MODULES = {
    SocialCentral_Guide = true,
}

local addonModulesSettled = false
local addonSettlerFrame = CreateFrame("Frame")
addonSettlerFrame:RegisterEvent("PLAYER_LOGIN")
addonSettlerFrame:SetScript("OnEvent", function(self)
    addonModulesSettled = true
    self:UnregisterAllEvents()
end)

function Compat.GetAddonModuleFolder(modKey)
    local m = type(modKey) == "string" and modKey:lower() or ""
    return ADDON_MODULE_MAP[m]
end

function Compat.DoesAddonModuleExist(modKey)
    local folder = Compat.GetAddonModuleFolder(modKey)
    if not folder then return false end
    if C_AddOns and C_AddOns.DoesAddOnExist then
        local ok, exists = pcall(C_AddOns.DoesAddOnExist, folder)
        if ok then return exists == true end
    end
    return false
end

function Compat.IsAddonModuleEnabledInList(modKey)
    local folder = Compat.GetAddonModuleFolder(modKey)
    if not folder then return true end
    if C_AddOns and C_AddOns.DoesAddOnExist then
        local okEx, exists = pcall(C_AddOns.DoesAddOnExist, folder)
        if okEx and not exists then
            return true
        end
    end
    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local pName = UnitName and UnitName("player")
        local ok, state
        if pName and pName ~= "" then
            ok, state = pcall(C_AddOns.GetAddOnEnableState, folder, pName)
        else
            ok, state = pcall(C_AddOns.GetAddOnEnableState, folder)
        end
        if ok and type(state) == "number" then
            return state > 0
        end
    elseif GetAddOnEnableState then
        local pName = UnitName and UnitName("player")
        local ok, state = pcall(GetAddOnEnableState, pName, folder)
        if ok and type(state) == "number" then
            return state > 0
        end
    end
    return true
end

function Compat.IsAddonModuleLoaded(modKey)
    local folder = Compat.GetAddonModuleFolder(modKey)
    if not folder then return true end
    if C_AddOns and C_AddOns.DoesAddOnExist then
        local okEx, exists = pcall(C_AddOns.DoesAddOnExist, folder)
        if okEx and not exists then
            return true
        end
    end
    if addonModulesSettled and not LOD_ADDON_MODULES[folder] then
        if C_AddOns and C_AddOns.IsAddOnLoaded then
            local okL, loaded = pcall(C_AddOns.IsAddOnLoaded, folder)
            if okL and loaded ~= nil then
                return loaded == true
            end
        elseif IsAddOnLoaded then
            local okL, loaded = pcall(IsAddOnLoaded, folder)
            if okL and loaded ~= nil then
                return loaded == true
            end
        end
    end
    return Compat.IsAddonModuleEnabledInList(modKey)
end

function Compat.SetAddonModuleEnabledInList(modKey, enabled)
    local folder = Compat.GetAddonModuleFolder(modKey)
    if not folder then return false end
    local pName = UnitName and UnitName("player")
    if enabled then
        if C_AddOns and C_AddOns.EnableAddOn then
            if pName and pName ~= "" then
                return pcall(C_AddOns.EnableAddOn, folder, pName)
            end
            return pcall(C_AddOns.EnableAddOn, folder)
        elseif EnableAddOn then
            return pcall(EnableAddOn, folder, pName)
        end
    else
        if C_AddOns and C_AddOns.DisableAddOn then
            if pName and pName ~= "" then
                return pcall(C_AddOns.DisableAddOn, folder, pName)
            end
            return pcall(C_AddOns.DisableAddOn, folder)
        elseif DisableAddOn then
            return pcall(DisableAddOn, folder, pName)
        end
    end
    return false
end

function Compat.SetAddonEnabled(enabled)
    local s = ns.db and ns.db.settings
    if not s then return end
    local wantOn = (enabled ~= false)
    local prev = (s.addonEnabled ~= false)
    s.addonEnabled = wantOn
    if ns.Social and ns.Social.SyncBlizzardToastSuppression then
        pcall(ns.Social.SyncBlizzardToastSuppression, ns.Social)
    end
    if ns.GatherHighlight and ns.GatherHighlight.SyncOfficialCVars then
        pcall(ns.GatherHighlight.SyncOfficialCVars, ns.GatherHighlight)
    end
    if ns.LootRoll and ns.LootRoll.SyncEventRegistration then
        pcall(ns.LootRoll.SyncEventRegistration, ns.LootRoll)
    end
    if ns.Minimap and ns.Minimap.ApplyExclusiveChatMode then
        pcall(ns.Minimap.ApplyExclusiveChatMode, ns.Minimap)
    end
    if ns.Minimap and ns.Minimap.Update then
        pcall(ns.Minimap.Update, ns.Minimap)
    end
    if ns.QuickReply and ns.QuickReply.SyncEnterBinding then
        pcall(ns.QuickReply.SyncEnterBinding, ns.QuickReply)
    end
    if ns.QuickReply and ns.QuickReply.SyncQuickReplyHotkeys then
        pcall(ns.QuickReply.SyncQuickReplyHotkeys, ns.QuickReply)
    end
    if ns.QuickReply and ns.QuickReply.SyncInstanceAutoMode then
        pcall(ns.QuickReply.SyncInstanceAutoMode, ns.QuickReply, false)
    end
    if ns.SkillComboUI and ns.SkillComboUI.SyncAll then
        pcall(ns.SkillComboUI.SyncAll, ns.SkillComboUI)
    end
    if ns.WorldChatBubbles and ns.WorldChatBubbles.RefreshAll then
        pcall(ns.WorldChatBubbles.RefreshAll, ns.WorldChatBubbles)
    end
    if ns.RefreshOfficialChatConfigToggle then
        pcall(ns.RefreshOfficialChatConfigToggle, ns)
    end
    if not wantOn and ns.Theme and ns.Theme.HideAllOverlaysForDisable then
        pcall(ns.Theme.HideAllOverlaysForDisable, ns.Theme)
    end
    if prev ~= wantOn and ns.Emit then
        ns:Emit("ADDON_MASTER_TOGGLED", wantOn)
        ns:Emit("SETTINGS_UPDATED")
        ns:Emit("CHAT_UPDATED")
        ns:Emit("CLAN_UPDATED")
        ns:Emit("ALTS_UPDATED")
        ns:Emit("WATCHLIST_UPDATED")
        ns:Emit("SOCIAL_UPDATED")
        ns:Emit("GROUP_UPDATED")
        ns:Emit("NEARBY_UPDATED")
    end
end

function Compat.IsWindowIntegrationEnabled(winKey)
    if not Compat.IsAddonEnabled() then
        return false
    end
    local s = ns.db and ns.db.settings
    if winKey == "O" or winKey == "social" or winKey == "watchlist" or winKey == "nearby" then
        if not Compat.IsAddonModuleLoaded("social") then return false end
        return not s or s.embedSocialWindow ~= false
    elseif winKey == "I" or winKey == "lfg" then
        if not Compat.IsAddonModuleLoaded("lfg") then return false end
        return not s or s.embedLfgWindow ~= false
    elseif winKey == "J" or winKey == "clan" or winKey == "guild" or winKey == "diplomacy" then
        if not Compat.IsAddonModuleLoaded("guild") then return false end
        if s and s.embedGuildWindow == false then
            return false
        end
        return Compat.ShouldShowGuildFeatures()
    elseif winKey == "C" or winKey == "alts" or winKey == "character" then
        if not Compat.IsAddonModuleLoaded("alts") then return false end
        return not s or s.embedCharacterWindow ~= false
    elseif winKey == "M" or winKey == "buffs" or winKey == "map" then
        return false
    elseif winKey == "chatframe" or winKey == "officialchat" then
        if not Compat.IsAddonModuleLoaded("chat") then return false end
        return Compat.IsOfficialChatMode() and (not s or s.embedOfficialChat ~= false)
    elseif winKey == "mail" or winKey == "sendmail" then
        if not Compat.IsAddonModuleLoaded("alts") then return false end
        return not s or (s.embedCharacterWindow ~= false and s.embedMailPicker ~= false)
    elseif winKey == "tradeskill" or winKey == "profession" or winKey == "professions" then
        if not Compat.IsAddonModuleLoaded("alts") then return false end
        return not s or s.embedProfessionWindow ~= false
    end
    return true
end

function Compat.IsModuleEnabled(modKey)
    if not Compat.IsAddonEnabled() then
        return false
    end
    local s = ns.db and ns.db.settings
    local m = type(modKey) == "string" and modKey:lower() or ""
    if ADDON_MODULE_MAP[m] and not Compat.IsAddonModuleLoaded(m) then
        return false
    end
    if m == "watchlist" or m == "watch" then
        return not s or s.moduleWatchlistEnabled ~= false
    elseif m == "nearby" then
        return not s or s.moduleNearbyEnabled ~= false
    elseif m == "socialmemory" then
        return not s or s.socialMemoryEnabled ~= false
    elseif m == "chat" or m == "rooms" then
        return Compat.IsAddonChatMode() and (not s or s.moduleChatEnabled ~= false)
    elseif m == "worldbubbles" then
        return (not s or s.moduleChatEnabled ~= false) and (not s or s.worldChatBubblesStyled ~= false)
    elseif m == "mentions" then
        return Compat.IsAddonChatMode() and (not s or s.moduleChatEnabled ~= false) and (not s or s.mentionAlertsEnabled ~= false)
    elseif m == "group" or m == "runs" then
        return not s or s.moduleGroupEnabled ~= false
    elseif m == "lootroll" or m == "roll" then
        return Compat.IsAddonModuleLoaded("lootroll")
    elseif m == "loottracker" or m == "drops" or m == "saques" or m == "quempegou" or m == "heldloot" or m == "keyitems" then
        return (s ~= nil) and s.lootTrackerEnabled == true
    elseif m == "radar" or m == "spotter" or m == "targets" then
        return not s or s.spotterEnabled ~= false
    elseif m == "gather" or m == "gatherhighlight" then
        return (s ~= nil) and s.gatherHighlightEnabled == true
    elseif m == "keeptracking" or m == "tracking" then
        return not s or s.keepTrackingEnabled ~= false
    elseif m == "flighttimes" or m == "flight" then
        return not s or (s.flightMapTimesEnabled ~= false or s.flightTimerBarEnabled ~= false)
    elseif m == "skillcombo" or m == "combo" then
        return not s or s.skillComboEnabled ~= false
    elseif m == "talentguide" or m == "talents" then
        return not s or s.talentGuideEnabled ~= false
    elseif m == "quickbar" then
        return not s or s.quickBarEnabled ~= false
    elseif m == "chromie" or m == "guides" then
        return not s or s.tutorialDismissAll ~= true
    elseif m == "alts" or m == "c" then
        return not s or s.embedCharacterWindow ~= false
    elseif m == "buffs" or m == "m" then
        return false
    elseif m == "lfg" or m == "i" then
        return not s or s.embedLfgWindow ~= false
    elseif m == "clan" or m == "guild" or m == "diplomacy" or m == "j" then
        if s and s.embedGuildWindow == false then
            return false
        end
        return Compat.ShouldShowGuildFeatures()
    elseif m == "social" or m == "o" then
        return not s or s.embedSocialWindow ~= false
    elseif m == "mainwindow" or m == "hub" or m == "window" then
        return not s or s.moduleMainWindowEnabled ~= false
    end
    return true
end

function Compat.IsMainWindowEnabled()
    return Compat.IsModuleEnabled("mainwindow")
end

function Compat.IsHubTabEnabled(tabId)
    if not Compat.IsAddonEnabled() or not Compat.IsMainWindowEnabled() then
        return false
    end
    local s = ns.db and ns.db.settings
    local m = type(tabId) == "string" and tabId:lower() or ""
    if m == "watchlist" or m == "watch" then
        return not s or s.moduleWatchlistEnabled ~= false
    elseif m == "nearby" then
        return not s or s.moduleNearbyEnabled ~= false
    elseif m == "chat" or m == "rooms" then
        if s and s.moduleChatEnabled == false then
            return false
        end
        if Compat.IsAddonModuleLoaded("chat") then
            return Compat.IsAddonChatMode()
        end
        return true
    elseif m == "group" or m == "runs" then
        return not s or s.moduleGroupEnabled ~= false
    elseif m == "clan" or m == "guild" or m == "diplomacy" or m == "j" then
        if Compat.IsAddonModuleLoaded("guild") and s and s.embedGuildWindow == false then
            return false
        end
        return Compat.ShouldShowGuildFeatures()
    elseif m == "alts" or m == "c" then
        if Compat.IsAddonModuleLoaded("alts") and s and s.embedCharacterWindow == false then
            return false
        end
        return true
    elseif m == "social" or m == "o" then
        if Compat.IsAddonModuleLoaded("social") and s and s.embedSocialWindow == false then
            return false
        end
        return true
    end
    return true
end

local focusWatcherHost = nil

local function IsCurrentlyInInstance()
    if not IsInInstance then return false, "none" end
    local ok, inInst, instType = pcall(IsInInstance)
    if ok and Safe and Safe.Value(inInst) == true then
        local t = Safe.String(instType)
        if t and t ~= "none" then
            return true, t
        end
    end
    return false, "none"
end

local function IsGamePlayerDnd()
    if not UnitIsDND then return false end
    local ok, isDnd = pcall(UnitIsDND, "player")
    local v = ok and Safe and Safe.Value(isDnd)
    return (v == true or v == 1) or false
end

local function EmitFocusEndedSummary()
    if Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local L = ns.L or {}
    local unread = (ns.Chat and ns.Chat.GetTotalUnread) and ns.Chat:GetTotalUnread(false) or 0
    if unread <= 0 then
        return
    end
    local msgTxt = (unread == 1)
        and (L["Focus Mode ended — you have 1 unread message."] or "Focus Mode ended — you have 1 unread message.")
        or (L["Focus Mode ended — you have %d unread messages."] or "Focus Mode ended — you have %d unread messages."):format(unread)
    if ns.Print then
        ns:Print("%s", msgTxt)
    end
    if ns.Emit then
        ns:Emit("ADDON_MESSAGE_NOTIFY", {
            id = "focus_summary:" .. tostring(time()),
            kind = "FOCUS_SUMMARY",
            sourceTag = L["Focus Mode"] or "Focus Mode",
            sender = L["Focus Mode Ended"] or "Focus Mode Ended",
            text = (unread == 1)
                and (L["You have 1 unread message."] or "You have 1 unread message.")
                or (L["You have %d unread messages."] or "You have %d unread messages."):format(unread),
            ts = time(),
            priority = 2,
        })
    end
end

local function ScheduleTimedDndCheck(delaySec)
    if not (C_Timer and C_Timer.After) then return end
    Compat._dndTimerGen = (Compat._dndTimerGen or 0) + 1
    local gen = Compat._dndTimerGen
    local waitSec = math.max(0.5, math.min(86400, tonumber(delaySec) or 1))
    C_Timer.After(waitSec, function()
        if Compat._dndTimerGen ~= gen then return end
        if Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        if Compat.CheckExpiredDnd then
            Compat.CheckExpiredDnd(true, false)
        end
    end)
end

function Compat.IsSenderFavorite(senderKeyOrName, bnetAccountID)
    local Store = ns.Store
    if not (Store and Store.IsSocialFavorite) then return false end
    local bnId = bnetAccountID
    local cleanSender = senderKeyOrName
    if type(cleanSender) == "string" then
        if cleanSender:sub(1, 2) == "w:" then
            cleanSender = cleanSender:sub(3)
        elseif cleanSender:sub(1, 3) == "bn:" then
            bnId = bnId or tonumber(cleanSender:sub(4))
            cleanSender = nil
        elseif cleanSender:sub(1, 5) == "room:" or cleanSender:sub(1, 3) == "ch:" or cleanSender:sub(1, 9) == "mentions:" or cleanSender:sub(1, 6) == "notes:" then
            cleanSender = nil
        end
    end
    if cleanSender and cleanSender ~= "" then
        if Store:IsSocialFavorite(cleanSender) then
            return true
        end
        local lk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(cleanSender) or nil
        if lk and lk ~= "" and Store:IsSocialFavorite(lk) then
            return true
        end
    end
    if bnId then
        local bRow = (Store.socialDirectoryByBNet and (Store.socialDirectoryByBNet[bnId] or Store.socialDirectoryByBNet[tonumber(bnId)]))
            or (Store.socialDirectoryByKey and Store.socialDirectoryByKey["bnet:" .. tostring(bnId)])
        if type(bRow) == "table" then
            if bRow.favorite == true then
                return true
            end
            local activeLk = bRow.lookupKey
            if activeLk and activeLk ~= "" and Store:IsSocialFavorite(activeLk) then
                return true
            end
        end
    end
    return false
end

function Compat.OnFocusModeEnded()
    EmitFocusEndedSummary()
end

function Compat.CheckExpiredDnd(scheduleTimerIfPending, deferEmit)
    if Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return false end
    if Compat._checkingDnd then return false end
    local s = ns.db and ns.db.settings
    if not s or s.doNotDisturb ~= true then
        return false
    end
    Compat._checkingDnd = true
    local cleared = false
    local now = time()
    if type(s.dndUntil) == "number" and s.dndUntil > 0 then
        if now >= s.dndUntil then
            s.doNotDisturb = false
            s.dndUntil = 0
            s.dndUntilLeaveInstance = false
            s.dndUntilLeaveGroup = false
            s.dndInstanceEntered = nil
            s.dndGroupEntered = nil
            cleared = true
        elseif scheduleTimerIfPending then
            ScheduleTimedDndCheck((s.dndUntil - now) + 0.5)
        end
    end
    if (not cleared) and s.dndUntilLeaveInstance == true then
        local inInst = IsCurrentlyInInstance()
        if inInst then
            s.dndInstanceEntered = true
        elseif s.dndInstanceEntered == true then
            s.doNotDisturb = false
            s.dndUntil = 0
            s.dndUntilLeaveInstance = false
            s.dndUntilLeaveGroup = false
            s.dndInstanceEntered = nil
            s.dndGroupEntered = nil
            cleared = true
        end
    end
    if (not cleared) and s.dndUntilLeaveGroup == true then
        local inGrp = Compat.IsInGroup()
        if inGrp then
            s.dndGroupEntered = true
        elseif s.dndGroupEntered == true then
            s.doNotDisturb = false
            s.dndUntil = 0
            s.dndUntilLeaveInstance = false
            s.dndUntilLeaveGroup = false
            s.dndInstanceEntered = nil
            s.dndGroupEntered = nil
            cleared = true
        end
    end
    Compat._checkingDnd = nil
    if cleared then
        local stillSilenced = (s.syncGameDnd ~= false and IsGamePlayerDnd())
            or (s.autoSilenceInInstances == true and IsCurrentlyInInstance())
        if not stillSilenced then
            Compat._lastGlobalFocusReason = nil
        end
        local function notifyCleared()
            Compat._focusEndPending = nil
            if not stillSilenced then
                Compat.OnFocusModeEnded()
            end
            if IsInCombatNow() then
                if ns.RunAfterCombat then
                    ns:RunAfterCombat("focus_dnd_expired_sync", function()
                        if ns.Emit then
                            ns:Emit("SETTINGS_UPDATED")
                        end
                        if ns.Settings and ns.Settings.Refresh then
                            ns.Settings:Refresh()
                        end
                    end, false)
                end
                return
            end
            if ns.Emit then
                ns:Emit("SETTINGS_UPDATED")
            end
            if ns.Settings and ns.Settings.Refresh then
                ns.Settings:Refresh()
            end
        end
        if deferEmit and C_Timer and C_Timer.After then
            if not Compat._focusEndPending then
                Compat._focusEndPending = true
                C_Timer.After(0, notifyCleared)
            end
        else
            notifyCleared()
        end
    end
    return cleared
end

function Compat.SetDoNotDisturb(state, durationSec, untilLeaveInstance, untilLeaveGroup)
    local s = ns.db and ns.db.settings
    if not s then return end
    local prevReason = Compat.GetFocusSilenceReason()
    local enable = (state == true)
    s.doNotDisturb = enable
    if enable then
        if type(durationSec) == "number" and durationSec > 0 then
            s.dndUntil = time() + math.floor(durationSec + 0.5)
            s.dndUntilLeaveInstance = false
            s.dndUntilLeaveGroup = false
            s.dndInstanceEntered = nil
            s.dndGroupEntered = nil
            ScheduleTimedDndCheck(durationSec + 0.5)
        elseif untilLeaveInstance == true then
            s.dndUntil = 0
            s.dndUntilLeaveInstance = true
            s.dndUntilLeaveGroup = false
            s.dndInstanceEntered = IsCurrentlyInInstance() and true or false
            s.dndGroupEntered = nil
            Compat._dndTimerGen = (Compat._dndTimerGen or 0) + 1
        elseif untilLeaveGroup == true then
            s.dndUntil = 0
            s.dndUntilLeaveInstance = false
            s.dndUntilLeaveGroup = true
            s.dndInstanceEntered = nil
            s.dndGroupEntered = Compat.IsInGroup() and true or false
            Compat._dndTimerGen = (Compat._dndTimerGen or 0) + 1
        else
            s.dndUntil = 0
            s.dndUntilLeaveInstance = false
            s.dndUntilLeaveGroup = false
            s.dndInstanceEntered = nil
            s.dndGroupEntered = nil
            Compat._dndTimerGen = (Compat._dndTimerGen or 0) + 1
        end
    else
        s.dndUntil = 0
        s.dndUntilLeaveInstance = false
        s.dndUntilLeaveGroup = false
        s.dndInstanceEntered = nil
        s.dndGroupEntered = nil
        Compat._dndTimerGen = (Compat._dndTimerGen or 0) + 1
    end
    local curReason = Compat.GetFocusSilenceReason()
    Compat._lastGlobalFocusReason = curReason
    if prevReason ~= nil and curReason == nil then
        Compat.OnFocusModeEnded()
    end
    if ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
    end
    if ns.Settings and ns.Settings.Refresh then
        ns.Settings:Refresh()
    end
end

function Compat.InitFocusWatcher()
    Compat.CheckExpiredDnd(true, false)
    Compat._lastGlobalFocusReason = Compat.GetFocusSilenceReason()
    if not focusWatcherHost then
        focusWatcherHost = {}
        local function HandleFocusEnvChange(_, ev, unit)
            if Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            if ev == "PLAYER_FLAGS_CHANGED" then
                if Safe and Safe.IsSecret and Safe.IsSecret(unit) then return end
                local u = (Safe and Safe.String) and Safe.String(unit) or nil
                if u ~= "player" then return end
            end
            Compat.CheckExpiredDnd(true, false)
            local curReason = Compat.GetFocusSilenceReason()
            if curReason ~= Compat._lastGlobalFocusReason then
                local prevReason = Compat._lastGlobalFocusReason
                Compat._lastGlobalFocusReason = curReason
                if prevReason ~= nil and curReason == nil then
                    Compat.OnFocusModeEnded()
                end
                if IsInCombatNow() then
                    if ns.RunAfterCombat then
                        ns:RunAfterCombat("focus_env_settings_sync", function()
                            if ns.Emit then
                                ns:Emit("SETTINGS_UPDATED")
                            end
                            if ns.Settings and ns.Settings.Refresh then
                                ns.Settings:Refresh()
                            end
                        end, false)
                    end
                    return
                end
                if ns.Emit then
                    ns:Emit("SETTINGS_UPDATED")
                end
                if ns.Settings and ns.Settings.Refresh then
                    ns.Settings:Refresh()
                end
            end
        end
        if ns.RegisterEvent then
            ns.RegisterEvent(focusWatcherHost, "PLAYER_FLAGS_CHANGED", HandleFocusEnvChange)
            ns.RegisterEvent(focusWatcherHost, "PLAYER_ENTERING_WORLD", HandleFocusEnvChange)
            ns.RegisterEvent(focusWatcherHost, "ZONE_CHANGED_NEW_AREA", HandleFocusEnvChange)
            ns.RegisterEvent(focusWatcherHost, "GROUP_ROSTER_UPDATE", HandleFocusEnvChange)
        end
    end
end

function Compat.GetFocusSilenceReason(senderKeyOrName, bnetAccountID)
    local s = ns.db and ns.db.settings
    if not s then return nil end
    Compat.CheckExpiredDnd(false, true)
    if s.focusAllowFavorites ~= false and (senderKeyOrName or bnetAccountID) then
        if Compat.IsSenderFavorite(senderKeyOrName, bnetAccountID) then
            return nil
        end
    end
    if s.doNotDisturb == true then
        return "dnd"
    end
    if s.syncGameDnd ~= false and IsGamePlayerDnd() then
        return "game_dnd"
    end
    if s.autoSilenceInInstances == true and IsCurrentlyInInstance() then
        return "instance"
    end
    return nil
end

function Compat.IsFocusSilenced(senderKeyOrName, bnetAccountID)
    return Compat.GetFocusSilenceReason(senderKeyOrName, bnetAccountID) ~= nil
end

function Compat.IsStreamerMode()
    return (ns.db and ns.db.settings and ns.db.settings.streamerMode == true) or false
end

function Compat.MaskStreamerBNetName(rawName, seedIdx)
    if not Compat.IsStreamerMode() then
        return rawName
    end
    local L = ns.L or {}
    if type(seedIdx) == "number" and seedIdx > 0 then
        return (L["BNet #%d"] or "BNet #%d"):format(seedIdx)
    end
    return L["BNet Friend"] or "BNet Friend"
end

function Compat.TruncateUtf8(text, maxBytes)
    if type(text) ~= "string" then return "" end
    local cap = tonumber(maxBytes) or #text
    if cap <= 0 then return "" end
    if #text <= cap then return text end
    local cut = cap
    while cut > 0 do
        local b = text:byte(cut)
        if not b then break end
        if b >= 128 and b <= 191 then
            cut = cut - 1
        elseif b >= 194 then
            local seqLen = (b >= 240 and 4) or (b >= 224 and 3) or 2
            local endPos = cut + seqLen - 1
            if endPos <= cap then
                return text:sub(1, endPos)
            end
            return (cut > 1) and text:sub(1, cut - 1) or ""
        else
            return text:sub(1, cut)
        end
    end
    return ""
end

function Compat.GuildName()
    if not (Compat.IsInGuild and Compat.IsInGuild()) then
        return nil
    end
    local g = GetGuildInfo and Safe and Safe.String and Safe.String(Safe.Call(GetGuildInfo, "player")) or nil
    if (not g or g == "") and C_Club and C_Club.GetGuildClubId and C_Club.GetClubInfo and Safe and Safe.Number then
        local gClubId = Safe.Number(Safe.Call(C_Club.GetGuildClubId)) or 0
        if gClubId > 0 then
            local cInfo = Safe.Call(C_Club.GetClubInfo, gClubId)
            if type(cInfo) == "table" and Safe.String then
                g = Safe.String(cInfo.name)
            end
        end
    end
    if (not g or g == "") and ns.Store and ns.Store.guildInfo then
        g = ns.Store.guildInfo.name
    end
    if type(g) == "string" and g ~= "" then
        return g
    end
    return nil
end

function Compat.MyFullName()
    local resolved = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    if resolved and type(resolved.fullName) == "string" and resolved.fullName ~= "" then
        return resolved.fullName
    end
    return Safe.String(Safe.Call(UnitName, "player")) or "Player"
end

function Compat.FormatDurationShort(sec)
    local s = tonumber(sec) or 0
    if s <= 0 then return "0m" end
    local days = math.floor(s / 86400)
    local hrs = math.floor((s % 86400) / 3600)
    local mins = math.floor((s % 3600) / 60)
    if days > 0 then return ("%dd %dh"):format(days, hrs) end
    if hrs > 0 then return ("%dh %dm"):format(hrs, mins) end
    return ("%dm"):format(math.max(1, mins))
end

Compat._ENGLISH_CLASS_NAMES = {
    WARRIOR = "Warrior",
    PALADIN = "Paladin",
    HUNTER = "Hunter",
    ROGUE = "Rogue",
    PRIEST = "Priest",
    DEATHKNIGHT = "Death Knight",
    SHAMAN = "Shaman",
    MAGE = "Mage",
    WARLOCK = "Warlock",
    MONK = "Monk",
    DRUID = "Druid",
    DEMONHUNTER = "Demon Hunter",
    EVOKER = "Evoker",
}

function Compat.EnglishClassName(classFile)
    if type(classFile) == "string" and Compat._ENGLISH_CLASS_NAMES[classFile] then
        return Compat._ENGLISH_CLASS_NAMES[classFile]
    end
    local locClass, token = Safe.Call(UnitClass, "player")
    if type(token) == "string" and Compat._ENGLISH_CLASS_NAMES[token] then
        return Compat._ENGLISH_CLASS_NAMES[token]
    end
    return Safe.String(locClass) or ""
end

Compat._CLASSIC_ZONE_ID_TO_EN = {
    [1411] = "Durotar",
    [1412] = "Mulgore",
    [1413] = "The Barrens",
    [1416] = "Alterac Mountains",
    [1417] = "Arathi Highlands",
    [1418] = "Badlands",
    [1419] = "Blasted Lands",
    [1420] = "Tirisfal Glades",
    [1421] = "Silverpine Forest",
    [1422] = "Western Plaguelands",
    [1423] = "Eastern Plaguelands",
    [1424] = "Hillsbrad Foothills",
    [1425] = "The Hinterlands",
    [1426] = "Dun Morogh",
    [1427] = "Searing Gorge",
    [1428] = "Burning Steppes",
    [1429] = "Elwynn Forest",
    [1430] = "Deadwind Pass",
    [1431] = "Duskwood",
    [1432] = "Loch Modan",
    [1433] = "Redridge Mountains",
    [1434] = "Stranglethorn Vale",
    [1435] = "Swamp of Sorrows",
    [1436] = "Westfall",
    [1437] = "Wetlands",
    [1438] = "Teldrassil",
    [1439] = "Darkshore",
    [1440] = "Ashenvale",
    [1441] = "Thousand Needles",
    [1442] = "Stonetalon Mountains",
    [1443] = "Desolace",
    [1444] = "Feralas",
    [1445] = "Dustwallow Marsh",
    [1446] = "Tanaris",
    [1447] = "Azshara",
    [1448] = "Felwood",
    [1449] = "Un'Goro Crater",
    [1450] = "Moonglade",
    [1451] = "Silithus",
    [1452] = "Winterspring",
    [1453] = "Stormwind City",
    [1454] = "Orgrimmar",
    [1455] = "Ironforge",
    [1456] = "Thunder Bluff",
    [1457] = "Darnassus",
    [1458] = "Undercity",
    [1459] = "Alterac Valley",
    [1460] = "Warsong Gulch",
    [1461] = "Arathi Basin",
    [1941] = "Eversong Woods",
    [1942] = "Ghostlands",
    [1943] = "Azuremyst Isle",
    [1944] = "Hellfire Peninsula",
    [1946] = "Zangarmarsh",
    [1947] = "The Exodar",
    [1948] = "Shadowmoon Valley",
    [1949] = "Blade's Edge Mountains",
    [1950] = "Bloodmyst Isle",
    [1951] = "Nagrand",
    [1952] = "Terokkar Forest",
    [1953] = "Netherstorm",
    [1954] = "Silvermoon City",
    [1955] = "Shattrath City",
    [1957] = "Isle of Quel'Danas",
}

Compat._LOC_ZONE_TO_EN = {
    -- Portuguese & Spanish Azeroth / Outland / Cities / Dungeons -> Canonical English
    ["os sertões"] = "The Barrens",
    ["sertões"] = "The Barrens",
    ["los baldíos"] = "The Barrens",
    ["montanhas de alterac"] = "Alterac Mountains",
    ["montañas de alterac"] = "Alterac Mountains",
    ["planalto arathi"] = "Arathi Highlands",
    ["tierras altas de arathi"] = "Arathi Highlands",
    ["ermos"] = "Badlands",
    ["tierras inhóspitas"] = "Badlands",
    ["barreira do inferno"] = "Blasted Lands",
    ["las tierras devastadas"] = "Blasted Lands",
    ["clareiras de tirisfal"] = "Tirisfal Glades",
    ["claros de tirisfal"] = "Tirisfal Glades",
    ["floresta de pinhaprata"] = "Silverpine Forest",
    ["bosque de argénteos"] = "Silverpine Forest",
    ["terras pestilentas ocidentais"] = "Western Plaguelands",
    ["tierras de la peste del oeste"] = "Western Plaguelands",
    ["terras pestilentas orientais"] = "Eastern Plaguelands",
    ["tierras de la peste del este"] = "Eastern Plaguelands",
    ["contraforte de eira dos montes"] = "Hillsbrad Foothills",
    ["laderas de trabalomas"] = "Hillsbrad Foothills",
    ["terras agrestes"] = "The Hinterlands",
    ["tierras del interior"] = "The Hinterlands",
    ["garganta abrasadora"] = "Searing Gorge",
    ["la garganta de fuego"] = "Searing Gorge",
    ["estepes ardentes"] = "Burning Steppes",
    ["las estepas ardientes"] = "Burning Steppes",
    ["floresta de elwynn"] = "Elwynn Forest",
    ["bosque de elwynn"] = "Elwynn Forest",
    ["trilha do vento morto"] = "Deadwind Pass",
    ["paso de la muerte"] = "Deadwind Pass",
    ["floresta do crepúsculo"] = "Duskwood",
    ["bosque del ocaso"] = "Duskwood",
    ["montanhas cristorrubro"] = "Redridge Mountains",
    ["montañas crestagrana"] = "Redridge Mountains",
    ["selva do espinhaço"] = "Stranglethorn Vale",
    ["vega de tuercespina"] = "Stranglethorn Vale",
    ["pântano das mágoas"] = "Swamp of Sorrows",
    ["pantano de las penas"] = "Swamp of Sorrows",
    ["cerro oeste"] = "Westfall",
    ["páramos de poniente"] = "Westfall",
    ["pantanal"] = "Wetlands",
    ["los humedales"] = "Wetlands",
    ["costa negra"] = "Darkshore",
    ["costa oscura"] = "Darkshore",
    ["vale gris"] = "Ashenvale",
    ["vallefresno"] = "Ashenvale",
    ["mil agulhas"] = "Thousand Needles",
    ["las mil agujas"] = "Thousand Needles",
    ["cordilheira das torres de pedra"] = "Stonetalon Mountains",
    ["sierra espolón"] = "Stonetalon Mountains",
    ["desolação"] = "Desolace",
    ["pântano vadeoso"] = "Dustwallow Marsh",
    ["marjal revolcafango"] = "Dustwallow Marsh",
    ["selva maleva"] = "Felwood",
    ["frondavil"] = "Felwood",
    ["cratera un'goro"] = "Un'Goro Crater",
    ["cráter de un'goro"] = "Un'Goro Crater",
    ["clareira da lua"] = "Moonglade",
    ["claro de la luna"] = "Moonglade",
    ["hibérnia"] = "Winterspring",
    ["cuna del invierno"] = "Winterspring",
    ["ventobravo"] = "Stormwind City",
    ["cidade de ventobravo"] = "Stormwind City",
    ["ciudad de ventormenta"] = "Stormwind City",
    ["ventormenta"] = "Stormwind City",
    ["altaforja"] = "Ironforge",
    ["forjaz"] = "Ironforge",
    ["penhasco do trovão"] = "Thunder Bluff",
    ["cima del trueno"] = "Thunder Bluff",
    ["cidade baixa"] = "Undercity",
    ["entrañas"] = "Undercity",
    ["luaprata"] = "Silvermoon City",
    ["cidade de luaprata"] = "Silvermoon City",
    ["ciudad de lunargenta"] = "Silvermoon City",
    ["exodar"] = "The Exodar",
    ["el exodar"] = "The Exodar",
    ["shattrath"] = "Shattrath City",
    ["cidade de shattrath"] = "Shattrath City",
    ["ciudad de shattrath"] = "Shattrath City",
    ["floresta do canto eterno"] = "Eversong Woods",
    ["bosque canción eterna"] = "Eversong Woods",
    ["terra fantasma"] = "Ghostlands",
    ["tierras fantasma"] = "Ghostlands",
    ["ilha névoa azul"] = "Azuremyst Isle",
    ["isla bruma azur"] = "Azuremyst Isle",
    ["ilha névoa rubra"] = "Bloodmyst Isle",
    ["isla bruma de sangre"] = "Bloodmyst Isle",
    ["península fogo do inferno"] = "Hellfire Peninsula",
    ["península del fuego infernal"] = "Hellfire Peninsula",
    ["pântano zíngaro"] = "Zangarmarsh",
    ["marisma de zangar"] = "Zangarmarsh",
    ["floresta terokkar"] = "Terokkar Forest",
    ["bosque de terokkar"] = "Terokkar Forest",
    ["montanhas da lâmina afiada"] = "Blade's Edge Mountains",
    ["montañas filoszpada"] = "Blade's Edge Mountains",
    ["montañas filospada"] = "Blade's Edge Mountains",
    ["eterna"] = "Netherstorm",
    ["etormenta"] = "Netherstorm",
    ["etertormenta"] = "Netherstorm",
    ["tormenta abisal"] = "Netherstorm",
    ["vale da lua negra"] = "Shadowmoon Valley",
    ["valle sombraluna"] = "Shadowmoon Valley",
    ["ilha de quel'danas"] = "Isle of Quel'Danas",
    ["isla de quel'danas"] = "Isle of Quel'Danas",
    ["vale alterac"] = "Alterac Valley",
    ["valle de alterac"] = "Alterac Valley",
    ["ravina brado guerreiro"] = "Warsong Gulch",
    ["garganta grito de guerra"] = "Warsong Gulch",
    ["bacia arathi"] = "Arathi Basin",
    ["cuenca de arathi"] = "Arathi Basin",
    -- Major Classic / Forever Dungeons & Raids
    ["abismo ígneo"] = "Ragefire Chasm",
    ["cavernas ígneas"] = "Ragefire Chasm",
    ["sima ígnea"] = "Ragefire Chasm",
    ["simas ígneas"] = "Ragefire Chasm",
    ["salão dos thanes"] = "Hall of Thanes",
    ["salón de los thanes"] = "Hall of Thanes",
    ["ruínas de lordaeron"] = "Ruins of Lordaeron",
    ["ruinas de lordaeron"] = "Ruins of Lordaeron",
    ["terraço do moldador"] = "Shaper's Terrace",
    ["terraza del moldeador"] = "Shaper's Terrace",
    ["bocanera"] = "Blackmaw Hold",
    ["caverna ululante"] = "Wailing Caverns",
    ["cavernas ululantes"] = "Wailing Caverns",
    ["cuevas de los lamentos"] = "Wailing Caverns",
    ["minas mortas"] = "Deadmines",
    ["as minas mortas"] = "Deadmines",
    ["las minas de la muerte"] = "Deadmines",
    ["baía da angra do butim"] = "Booty Bay",
    ["bahía del botín"] = "Booty Bay",
    ["bastilha da presagris"] = "Shadowfang Keep",
    ["bastilha da presa negra"] = "Shadowfang Keep",
    ["presa negra"] = "Shadowfang Keep",
    ["castillo de colmillo oscuro"] = "Shadowfang Keep",
    ["cárcere"] = "The Stockade",
    ["o cárcere"] = "The Stockade",
    ["las mazmorras"] = "The Stockade",
    ["profundezas negras"] = "Blackfathom Deeps",
    ["cavernas de brazanegra"] = "Blackfathom Deeps",
    ["mosteiro escarlate"] = "Scarlet Monastery",
    ["monastério escarlate"] = "Scarlet Monastery",
    ["monasterio escarlata"] = "Scarlet Monastery",
    ["kraal urzino"] = "Razorfen Kraul",
    ["urzal dos tuscos"] = "Razorfen Kraul",
    ["horado rajacieno"] = "Razorfen Kraul",
    ["urzais urzinos"] = "Razorfen Downs",
    ["urzal dos mortos"] = "Razorfen Downs",
    ["zahúrda rajacieno"] = "Razorfen Downs",
    ["zahúrda rojocieno"] = "Razorfen Downs",
    ["depósito da rocha negra"] = "Blackrock Depths",
    ["abismo rocha negra"] = "Blackrock Depths",
    ["abismo da rocha negra"] = "Blackrock Depths",
    ["profundezas da rocha negra"] = "Blackrock Depths",
    ["profundidades de rocanegra"] = "Blackrock Depths",
    ["profundidades de roca negra"] = "Blackrock Depths",
    ["pico da rocha negra"] = "Blackrock Spire",
    ["pico da rocha negra inferior"] = "Lower Blackrock Spire",
    ["pico da rocha negra superior"] = "Upper Blackrock Spire",
    ["rocha negra inferior"] = "Lower Blackrock Spire",
    ["rocha negra superior"] = "Upper Blackrock Spire",
    ["cumbre de rocanegra"] = "Blackrock Spire",
    ["cumbre de roca negra inferior"] = "Lower Blackrock Spire",
    ["cumbre de roca negra superior"] = "Upper Blackrock Spire",
    ["gládio cruel"] = "Dire Maul",
    ["la masacre"] = "Dire Maul",
    ["núcleo derretido"] = "Molten Core",
    ["núcleo de magma"] = "Molten Core",
    ["covil de asa negra"] = "Blackwing Lair",
    ["covil asa negra"] = "Blackwing Lair",
    ["guarida alanegra"] = "Blackwing Lair",
    ["covil de onyxia"] = "Onyxia's Lair",
    ["covil da onyxia"] = "Onyxia's Lair",
    ["guarida de onyxia"] = "Onyxia's Lair",
    ["ruínas de ahn'qiraj"] = "Ruins of Ahn'Qiraj",
    ["ruinas de ahn'qiraj"] = "Ruins of Ahn'Qiraj",
    ["templo de ahn'qiraj"] = "Temple of Ahn'Qiraj",
    ["templo submerso"] = "The Temple of Atal'Hakkar",
    ["templo de atal'hakkar"] = "The Temple of Atal'Hakkar",
    ["templo sumergido"] = "The Temple of Atal'Hakkar",
    ["escola de nigromancia"] = "Scholomance",
    ["guilnéas"] = "Gilneas",
    ["enclave escarlate"] = "Scarlet Enclave",
}

function Compat.EnglishZoneName()
    local mapID = Safe.Number(Safe.Call(C_Map and C_Map.GetBestMapForUnit, "player"))
    if mapID and Compat._CLASSIC_ZONE_ID_TO_EN[mapID] then
        return Compat._CLASSIC_ZONE_ID_TO_EN[mapID]
    end
    local curZone = Compat.CurrentZoneName()
    if type(curZone) == "string" and curZone ~= "" then
        local low = Compat.LowerUtf8(curZone)
        if Compat._LOC_ZONE_TO_EN[low] then
            return Compat._LOC_ZONE_TO_EN[low]
        end
    end
    return curZone or ""
end

function Compat.GetEquippedAverageItemLevel()
    local detailFn = (_G.C_Item and _G.C_Item.GetDetailedItemLevelInfo) or _G.GetDetailedItemLevelInfo
    local slots = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
    local sum, count, seenEquipped = 0, 0, 0
    if detailFn and (GetInventoryItemLink or GetInventoryItemID) then
        for _, slot in ipairs(slots) do
            local link = GetInventoryItemLink and Safe.String(Safe.Call(GetInventoryItemLink, "player", slot)) or nil
            local itemId = ((not link or link == "") and GetInventoryItemID) and Safe.Number(Safe.Call(GetInventoryItemID, "player", slot)) or nil
            local ref = (link and link ~= "") and link or ((itemId and itemId > 0) and itemId or nil)
            if ref then
                seenEquipped = seenEquipped + 1
                local ok, eff, _, base = pcall(detailFn, ref)
                if ok then
                    local lvl = Safe.Number(eff) or Safe.Number(base)
                    if lvl and lvl > 0 then
                        sum = sum + lvl
                        count = count + 1
                    end
                end
            end
        end
    end
    if count > 0 then
        local avg = sum / count
        return math.floor(avg + 0.5), avg
    end
    if seenEquipped == 0 and (GetInventoryItemLink or GetInventoryItemID) then
        return 0, 0
    end
    if GetAverageItemLevel then
        local okAvg, tot, eq = pcall(GetAverageItemLevel)
        if okAvg then
            local val = Safe.Number(eq) or Safe.Number(tot)
            if val and val > 0 then
                return math.floor(val + 0.5), val
            end
        end
    end
    return 0, 0
end
