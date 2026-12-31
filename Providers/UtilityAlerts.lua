local _, ns = ...

local Compat = ns.Compat
local Safe = ns.Safe
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })

local UtilityAlerts = {
    initialized = false,
    alerts = {},
    _alertById = {},
    _buffState = {},
    _wellFedState = nil,
    _weaponEnchantState = { mh = nil, oh = nil },
    _barElixirs = {},
    _barElixirsCount = 0,
    _barElixirsScannedOnce = false,
    _barElixirRetries = 0,
    _barElixirRetryTimer = nil,
    _bagElixirs = {},
    _bagElixirsCount = 0,
    _bagElixirsScannedOnce = false,
    _bagElixirRetries = 0,
    _bagElixirRetryTimer = nil,
    _seenElixirSpells = {},
    _seenElixirCount = 0,
    _elixirState = {},
    _elixirBarGlows = { list = {}, byItemID = {}, total = 0 },
    _elixirTimer = nil,
    _barElixirScanTimer = nil,
    _orphanItems = {},
    _questStarterItems = {},
    _bagQuestHints = { list = {}, byItemID = {}, starterCount = 0, completedCount = 0, abandonedCount = 0, total = 0 },
    _expiringBuffGlows = { list = {}, bySpellID = {}, byAuraInstanceID = {}, byName = {}, byWeaponSlot = {}, total = 0 },
    _lastKnownGlowIds = {},
    _lowDurability = nil,
    _lowBagSpace = nil,
    _cheapestJunk = nil,
    _junkCandidates = {},
    _invFullForced = false,
    _lastInvFullAt = 0,
    _pendingInvFull = false,
    _starterCache = {},
    _sellPriceCache = {},
    _sellPriceCacheCount = 0,
    _bagScanNeedFull = false,
    _questCompletedCache = {},
    _questCompletedCacheCount = 0,
    _recentlyAccepted = {},
    _recentlyTurnedIn = {},
    _recentlyRemoved = {},
    _pendingDetailItem = nil,
    _questLogLoadedOnce = false,
    _loginMono = 0,
    _coldTipRetries = 0,
    _coldTipTimer = nil,
    _sessionDismissed = {},
    _snoozedDurabilityPct = nil,
    _buffTimer = nil,
    _craftTimer = nil,
    _weaponTimer = nil,
    _elixirTimer = nil,
    _bagTimer = nil,
    _auraTimer = nil,
    _lastAlertSoundAt = 0,
    _lastKnownAlertIds = {},
    _lastLoginCraftReadyCheckDone = false,
}

-- Verified WoW Forever / Classic item & spell IDs (language-independent primary match).
local BUFF_PRESETS = {
    {
        key = "cozy_sleeping_bag",
        itemID = 211527,
        spellID = 429959, -- Well-Rested (2h, up to 3 stacks / +3% XP); 429960 is internal tracking aura
        fallbackBuffNames = {
            "well-rested",
            "bem descansado",
            "bien descansado",
        },
        defaultWarnMin = 5,
        requireItemInBags = true,
    },
}

local WELL_FED_NAMES = {
    "well fed",
    "bem alimentado",
    "bien alimentado",
}

local ELIXIR_NAME_TOKENS = {
    "elixir",
    "flask",
    "frasco",
    "troll's blood",
    "mageblood",
    "sangue de trol",
    "sangre de trol",
    "sangue arcano",
    "sangre de mago",
}

local ELIXIR_WARN_SEC = 120
local ELIXIR_EXPIRED_SHOW_SEC = 300
local ELIXIR_MIN_DURATION_SEC = 180
local ELIXIR_EXACT_FALLBACK_MIN_DUR_SEC = 180
local MAX_BAR_ELIXIRS = 24
local MAX_BAG_ELIXIRS = 48
local MAX_SEEN_ELIXIR_SPELLS = 64
local MAX_ACTION_SLOTS = 180

-- Exact-match buff names (never substring) for Classic/Forever elixirs & flasks whose aura name omits "elixir"/"flask".
local ELIXIR_EXACT_BUFF_NAMES = {
    -- English
    ["agility"] = true, ["minor agility"] = true, ["lesser agility"] = true, ["greater agility"] = true, ["increased agility"] = true,
    ["strength"] = true, ["minor strength"] = true, ["lesser strength"] = true, ["greater strength"] = true, ["lion's strength"] = true, ["ogre's strength"] = true, ["giants"] = true, ["increased strength"] = true,
    ["spirit"] = true, ["minor spirit"] = true, ["lesser spirit"] = true, ["greater spirit"] = true, ["increased spirit"] = true,
    ["intellect"] = true, ["minor intellect"] = true, ["lesser intellect"] = true, ["greater intellect"] = true, ["increased intellect"] = true, ["wisdom"] = true, ["distilled wisdom"] = true,
    ["stamina"] = true, ["minor stamina"] = true, ["lesser stamina"] = true, ["greater stamina"] = true, ["increased stamina"] = true,
    ["armor"] = true, ["armor ii"] = true, ["increased armor"] = true, ["defense"] = true, ["minor defense"] = true, ["lesser defense"] = true,
    ["greater defense"] = true, ["superior defense"] = true, ["increased defense"] = true, ["stoneshield"] = true, ["greater stoneshield"] = true,
    ["health"] = true, ["health ii"] = true, ["health iii"] = true, ["minor fortitude"] = true, ["lesser fortitude"] = true, ["fortitude"] = true, ["greater fortitude"] = true, ["major fortitude"] = true,
    ["firepower"] = true, ["greater firepower"] = true, ["frost power"] = true, ["greater frost power"] = true, ["shadow power"] = true, ["greater shadow power"] = true,
    ["arcane power"] = true, ["greater arcane power"] = true, ["arcane elixir"] = true, ["greater arcane"] = true, ["lesser arcane"] = true,
    ["spell power"] = true, ["attack power"] = true,
    ["supreme power"] = true, ["chromatic resistance"] = true, ["titans"] = true,
    ["demonslaying"] = true, ["mongoose"] = true, ["brute force"] = true, ["sages"] = true,
    ["troll's blood"] = true, ["weak troll's blood"] = true, ["lesser troll's blood"] = true, ["strong troll's blood"] = true, ["mighty troll's blood"] = true, ["greater troll's blood"] = true, ["major troll's blood"] = true,
    ["mageblood"] = true, ["lesser mageblood"] = true, ["greater mageblood"] = true,
    ["regeneration"] = true, ["health regeneration"] = true, ["mana regeneration"] = true,
    ["giant growth"] = true, ["water breathing"] = true, ["greater water breathing"] = true,
    ["water walking"] = true, ["poison resistance"] = true, ["dream vision"] = true,
    ["detect lesser invisibility"] = true, ["detect undead"] = true, ["detect demon"] = true,
    ["firewater"] = true, ["greater firewater"] = true,
    -- Portuguese
    ["agilidade"] = true, ["agilidade menor"] = true, ["agilidade inferior"] = true, ["agilidade maior"] = true, ["agilidade aumentada"] = true,
    ["força"] = true, ["força menor"] = true, ["força inferior"] = true, ["força maior"] = true, ["força do leão"] = true, ["força do ogro"] = true, ["gigantes"] = true, ["força aumentada"] = true,
    ["espírito"] = true, ["espírito menor"] = true, ["espírito inferior"] = true, ["espírito maior"] = true, ["espírito aumentado"] = true,
    ["inteligência"] = true, ["inteligência menor"] = true, ["inteligência inferior"] = true, ["inteligência maior"] = true, ["intelecto aumentado"] = true, ["sabedoria"] = true, ["sabedoria destilada"] = true,
    ["vigor"] = true, ["vigor menor"] = true, ["vigor inferior"] = true, ["vigor maior"] = true, ["vigor aumentado"] = true,
    ["armadura"] = true, ["armadura aumentada"] = true, ["defesa"] = true, ["defesa menor"] = true, ["defesa inferior"] = true,
    ["defesa maior"] = true, ["defesa superior"] = true, ["defesa aumentada"] = true, ["escudo de pedra"] = true,
    ["vida"] = true, ["vida ii"] = true, ["saúde"] = true, ["fortitude menor"] = true, ["fortitude inferior"] = true, ["fortitude"] = true, ["fortitude maior"] = true,
    ["poder de fogo"] = true, ["poder gélido"] = true, ["poder sombrio"] = true, ["poder arcano"] = true, ["elixir arcano"] = true,
    ["poder supremo"] = true, ["resistência cromática"] = true, ["titãs"] = true,
    ["sangue de trol"] = true, ["sangue de trol fraco"] = true, ["sangue de trol forte"] = true, ["sangue de trol poderoso"] = true, ["sangue de trol maior"] = true,
    ["sangue arcano"] = true, ["sangue arcano menor"] = true, ["sangue arcano maior"] = true,
    ["regeneração"] = true, ["regeneração de vida"] = true, ["regeneração de mana"] = true,
    ["crescimento gigante"] = true, ["respiração subaquática"] = true,
    -- Spanish
    ["agilidad"] = true, ["agilidad menor"] = true, ["agilidad inferior"] = true, ["agilidad superior"] = true, ["agilidad aumentada"] = true,
    ["fuerza"] = true, ["fuerza menor"] = true, ["fuerza inferior"] = true, ["fuerza superior"] = true, ["fuerza de león"] = true, ["fuerza de ogro"] = true, ["fuerza aumentada"] = true,
    ["espíritu"] = true, ["espíritu menor"] = true, ["espíritu inferior"] = true, ["espíritu superior"] = true, ["espíritu aumentado"] = true,
    ["intelecto"] = true, ["intelecto menor"] = true, ["intelecto inferior"] = true, ["intelecto superior"] = true, ["intelecto aumentado"] = true, ["sabiduría"] = true, ["sabiduría destilada"] = true,
    ["aguante"] = true, ["aguante menor"] = true, ["aguante inferior"] = true, ["aguante superior"] = true, ["aguante aumentado"] = true,
    ["armadura"] = true, ["armadura aumentada"] = true, ["defensa"] = true, ["defensa menor"] = true, ["defensa inferior"] = true, ["defensa superior"] = true, ["defensa aumentada"] = true, ["escudo de piedra"] = true,
    ["salud"] = true, ["salud ii"] = true, ["fortaleza menor"] = true, ["fortaleza inferior"] = true, ["fortaleza"] = true, ["fortaleza mayor"] = true,
    ["poder de fuego"] = true, ["poder de escarcha"] = true, ["poder de las sombras"] = true, ["poder arcano"] = true, ["elixir arcano"] = true,
    ["resistencia cromática"] = true, ["titanes"] = true,
    ["sangre de trol"] = true, ["sangre de trol débil"] = true, ["sangre de trol fuerte"] = true, ["sangre de trol poderosa"] = true, ["sangre de trol mayor"] = true,
    ["sangre de mago"] = true, ["sangre de mago menor"] = true, ["sangre de mago mayor"] = true,
    ["regeneración"] = true, ["regeneración de vida"] = true, ["regeneración de mana"] = true,
    ["crecimiento gigante"] = true, ["respiración acuática"] = true,
}

local ITEM_CRAFT_COOLDOWNS = {
    { itemID = 15846, defaultName = "Salt Shaker" },
    { itemID = 17716, defaultName = "Snowmaster 9000" },
    { itemID = 279978, defaultName = "Camp Tent", levelingOnly = true },
}

local DURABILITY_SLOTS = {
    { id = 1, key = "Head" },
    { id = 3, key = "Shoulders" },
    { id = 5, key = "Chest" },
    { id = 6, key = "Waist" },
    { id = 7, key = "Legs" },
    { id = 8, key = "Feet" },
    { id = 9, key = "Wrist" },
    { id = 10, key = "Hands" },
    { id = 16, key = "Main Hand" },
    { id = 17, key = "Off Hand" },
    { id = 18, key = "Ranged" },
}

local PRIORITY_RANK = {
    DURABILITY_CRITICAL = 1,
    BUFF_EXPIRING = 2,
    WEAPON_ENCHANT = 3,
    ELIXIR_EXPIRING = 3,
    DURABILITY_LOW = 4,
    BAG_SPACE = 5,
    CRAFT_CD = 6,
    QUEST_STARTER = 7,
    QUEST_ITEM = 8,
}

local MAX_DISMISSED_CRAFT_AGE = 14 * 86400
local MIN_SOUND_COOLDOWN_SEC = 5.0
local BAG_SCAN_DEBOUNCE_SEC = 2.0
local RECENT_QUEST_GRACE_SEC = 10.0
local RECENT_ACCEPT_GRACE_SEC = 15.0
local QUEST_COMPLETED_CACHE_TTL = 60.0
local MAX_ACCEPTED_ITEM_MAP = 80
local MAX_PLAYER_LEVEL = 60

local function IsInCombatNow()
    return ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) == true
end

local function GetSettings()
    return (ns.db and ns.db.settings) or {}
end

local function EnsureSavedBucket()
    if not ns.db then return nil end
    if type(ns.db.utilityAlerts) ~= "table" then
        ns.db.utilityAlerts = {}
    end
    local b = ns.db.utilityAlerts
    if type(b.dismissedCraft) ~= "table" then
        b.dismissedCraft = {}
    end
    if type(b.ignoredQuestItems) ~= "table" then
        b.ignoredQuestItems = {}
    end
    return b
end

local function EnsureCharUtilityBucket()
    if type(SocialCentralCharDB) ~= "table" then return nil end
    if type(SocialCentralCharDB.utilityAlerts) ~= "table" then
        SocialCentralCharDB.utilityAlerts = {}
    end
    local cb = SocialCentralCharDB.utilityAlerts
    if type(cb.acceptedItemQuests) ~= "table" then
        cb.acceptedItemQuests = {}
    end
    return cb
end

local function RecordAcceptedItemQuest(itemID, questID)
    local iid = Safe.Number(itemID)
    local qid = Safe.Number(questID)
    if not iid or iid <= 0 or not qid or qid <= 0 then return end
    local cb = EnsureCharUtilityBucket()
    if not cb then return end
    local map = cb.acceptedItemQuests
    local count = 0
    local victimKey = nil
    for k in pairs(map) do
        count = count + 1
        if victimKey == nil and k ~= iid then
            victimKey = k
        end
    end
    if map[iid] == nil and count >= MAX_ACCEPTED_ITEM_MAP and victimKey ~= nil then
        map[victimKey] = nil
    end
    map[iid] = qid
end

local function ClearAcceptedItemMappingsForQuest(questID)
    local qid = Safe.Number(questID)
    if not qid or qid <= 0 then return end
    local cb = EnsureCharUtilityBucket()
    if not (cb and type(cb.acceptedItemQuests) == "table") then return end
    for iid, mapped in pairs(cb.acceptedItemQuests) do
        if Safe.Number(mapped) == qid then
            cb.acceptedItemQuests[iid] = nil
            local nId = Safe.Number(iid)
            if nId then
                UtilityAlerts._starterCache[nId] = nil
            end
        end
    end
end

local function PruneDismissedCraft()
    local b = EnsureSavedBucket()
    if not b then return end
    local cutoff = time() - MAX_DISMISSED_CRAFT_AGE
    for k, ts in pairs(b.dismissedCraft) do
        if type(ts) ~= "number" or ts < cutoff then
            b.dismissedCraft[k] = nil
        end
    end
end

local function LowerSafe(raw)
    local s = Safe.String(raw)
    if not s or s == "" then return "" end
    if Compat and Compat.LowerUtf8 then
        return Compat.LowerUtf8(s)
    end
    return s:lower()
end

local function GetPlayerLevelSafe()
    if UnitLevel then
        local lvl = Safe.Number(Safe.Call(UnitLevel, "player"))
        if lvl and lvl > 0 then
            return lvl
        end
    end
    return 1
end

local function GetBagItemCount(itemID)
    if not itemID then return 0 end
    if C_Item and C_Item.GetItemCount then
        local ok, cnt = pcall(C_Item.GetItemCount, itemID, false)
        if ok then
            return Safe.Number(cnt) or 0
        end
    elseif _G.GetItemCount then
        local ok, cnt = pcall(_G.GetItemCount, itemID, false)
        if ok then
            return Safe.Number(cnt) or 0
        end
    end
    return 0
end

local function GetSafeItemName(itemID, fallback)
    if C_Item and C_Item.GetItemNameByID and itemID then
        local ok, nm = pcall(C_Item.GetItemNameByID, itemID)
        local s = ok and Safe.String(nm) or nil
        if s and s ~= "" then
            return s
        end
    end
    return fallback or ("Item #" .. tostring(itemID or "?"))
end

local function GetSafeItemIcon(itemID, fallback)
    if C_Item and C_Item.GetItemIconByID and itemID then
        local ok, tex = pcall(C_Item.GetItemIconByID, itemID)
        if ok and tex then
            local val = Safe.Value(tex)
            if val then return val end
        end
    end
    if _G.GetItemInfoInstant and itemID then
        local ok, _, _, _, _, icon = pcall(_G.GetItemInfoInstant, itemID)
        if ok and icon then
            local val = Safe.Value(icon)
            if val then return val end
        end
    end
    return fallback or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function GetSafeItemCooldownRemaining(itemID)
    if not itemID then return 0 end
    local now = (GetTime and GetTime()) or 0
    if C_Item and C_Item.GetItemCooldown then
        local ok, startT, dur, enable = pcall(C_Item.GetItemCooldown, itemID)
        if ok then
            local s = Safe.Number(startT) or 0
            local d = Safe.Number(dur) or 0
            local en = Safe.Number(enable)
            if (en == nil or en == 1) and s > 0 and d > 1.5 then
                return math.max(0, (s + d) - now)
            end
        end
    end
    if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID and C_Container.GetContainerItemCooldown then
        for bag = 0, 4 do
            local okN, numSlots = pcall(C_Container.GetContainerNumSlots, bag)
            local n = okN and (Safe.Number(numSlots) or 0) or 0
            for slot = 1, n do
                local okI, id = pcall(C_Container.GetContainerItemID, bag, slot)
                if okI and Safe.Number(id) == itemID then
                    local okC, startT, dur, enable = pcall(C_Container.GetContainerItemCooldown, bag, slot)
                    if okC then
                        local s = Safe.Number(startT) or 0
                        local d = Safe.Number(dur) or 0
                        local en = Safe.Number(enable)
                        if (en == nil or en == 1) and s > 0 and d > 1.5 then
                            return math.max(0, (s + d) - now)
                        end
                    end
                    return 0
                end
            end
        end
    end
    return 0
end

local function CancelTimerField(selfObj, fieldName)
    local t = selfObj[fieldName]
    if t and t.Cancel then
        pcall(t.Cancel, t)
    end
    selfObj[fieldName] = nil
end

local function ShouldPlayUtilitySound()
    local s = GetSettings()
    if s.utilityAlertsSound == false then return false end
    if Compat and Compat.IsFocusSilenced and Compat.IsFocusSilenced() then return false end
    local now = (GetTime and GetTime()) or 0
    if (now - (UtilityAlerts._lastAlertSoundAt or 0)) < MIN_SOUND_COOLDOWN_SEC then
        return false
    end
    UtilityAlerts._lastAlertSoundAt = now
    return true
end

local function PlayUtilityChime(kind)
    if not ShouldPlayUtilitySound() then return end
    if not PlaySound then return end
    local kit = nil
    if SOUNDKIT then
        if kind == "BUFF_EXPIRING" or kind == "WEAPON_ENCHANT" or kind == "ELIXIR_EXPIRING" or kind == "DURABILITY" then
            kit = SOUNDKIT.RAID_WARNING or SOUNDKIT.IG_QUEST_LIST_OPEN or SOUNDKIT.MAP_PING
        else
            kit = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.MAP_PING
        end
    end
    if kit then
        pcall(PlaySound, kit, "SFX")
    end
end

local function IsMasterEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    local s = GetSettings()
    return s.utilityAlertsEnabled ~= false
end

local function GetBuffWarnSeconds(defaultMin)
    local s = GetSettings()
    local raw = tonumber(s.utilityBuffWarnMin)
    local mins = (raw and raw >= 1) and math.min(15, math.floor(raw + 0.5)) or (defaultMin or 5)
    return mins * 60
end

local function GetCraftEarlyWarnSeconds()
    local s = GetSettings()
    local raw = tonumber(s.utilityCraftEarlyWarnMin)
    if not raw or raw <= 0 then return 0 end
    return math.min(120, math.floor(raw + 0.5)) * 60
end

local function GetActiveCraftScope()
    local s = GetSettings()
    local sc = s.utilityCraftScope
    if sc == "char" or sc == "all" or sc == "pool" then
        return sc
    end
    return "pool"
end

local function ReadPlayerPresetAura(preset)
    if not (C_UnitAuras and (C_UnitAuras.GetPlayerAuraBySpellID or C_UnitAuras.GetAuraDataByIndex)) then
        return nil
    end
    if IsInCombatNow() then
        return "combat_locked"
    end
    if C_UnitAuras.GetPlayerAuraBySpellID and preset.spellID then
        local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, preset.spellID)
        if ok and type(aura) == "table" then
            local dur = Safe.Number(aura.duration)
            local exp = Safe.Number(aura.expirationTime)
            if dur and dur > 0 and exp and exp > 0 then
                return {
                    spellID = Safe.Number(aura.spellId) or preset.spellID,
                    auraInstanceID = Safe.Number(aura.auraInstanceID),
                    name = Safe.String(aura.name) or "",
                    icon = Safe.Value(aura.icon),
                    applications = Safe.Number(aura.applications) or 0,
                    duration = dur,
                    expirationTime = exp,
                }
            end
        end
    end
    if C_UnitAuras.GetAuraDataByIndex then
        for idx = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", idx, "HELPFUL")
            if not ok or not aura then
                break
            end
            local sid = Safe.Number(aura.spellId)
            local nm = LowerSafe(aura.name)
            local matched = (preset.spellID and sid == preset.spellID) or false
            if (not matched) and nm ~= "" and type(preset.fallbackBuffNames) == "table" then
                for _, fb in ipairs(preset.fallbackBuffNames) do
                    if nm == fb or nm:find(fb, 1, true) then
                        matched = true
                        break
                    end
                end
            end
            if matched and sid ~= 429960 then
                local dur = Safe.Number(aura.duration)
                local exp = Safe.Number(aura.expirationTime)
                if dur and dur > 0 and exp and exp > 0 then
                    return {
                        spellID = sid or preset.spellID,
                        auraInstanceID = Safe.Number(aura.auraInstanceID),
                        index = idx,
                        name = Safe.String(aura.name) or "",
                        icon = Safe.Value(aura.icon),
                        applications = Safe.Number(aura.applications) or 0,
                        duration = dur,
                        expirationTime = exp,
                    }
                end
            end
        end
    end
    return nil
end

local function ReadWellFedAura()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        return nil
    end
    if IsInCombatNow() then
        return "combat_locked"
    end
    for idx = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", idx, "HELPFUL")
        if not ok or not aura then
            break
        end
        local nm = LowerSafe(aura.name)
        if nm ~= "" then
            for _, wf in ipairs(WELL_FED_NAMES) do
                if nm == wf or nm:find(wf, 1, true) then
                    local dur = Safe.Number(aura.duration)
                    local exp = Safe.Number(aura.expirationTime)
                    if dur and dur > 0 and exp and exp > 0 then
                        return {
                            spellID = Safe.Number(aura.spellId),
                            auraInstanceID = Safe.Number(aura.auraInstanceID),
                            index = idx,
                            name = Safe.String(aura.name) or L["Well Fed"],
                            icon = Safe.Value(aura.icon) or "Interface\\Icons\\Spell_Misc_Food",
                            duration = dur,
                            expirationTime = exp,
                        }
                    end
                end
            end
        end
    end
    return nil
end

local function CheckItemStartsQuestOutOfCombat(bag, slot, itemID)
    if itemID and UtilityAlerts._starterCache[itemID] ~= nil then
        return UtilityAlerts._starterCache[itemID]
    end
    if IsInCombatNow() then
        return nil -- defer classification during combat
    end
    local startsQuest = false
    local tipLoaded = false
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, tip = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        if ok and type(tip) == "table" and type(tip.lines) == "table" and #tip.lines > 0 then
            tipLoaded = true
            local gStart = Safe.String(_G.ITEM_STARTS_QUEST)
            local gStartLow = gStart and LowerSafe(gStart) or nil
            for _, ln in ipairs(tip.lines) do
                if type(ln) == "table" then
                    local txt = LowerSafe(ln.leftText)
                    if txt ~= "" then
                        if (gStartLow and gStartLow ~= "" and txt:find(gStartLow, 1, true))
                            or txt:find("begins a quest", 1, true)
                            or txt:find("starts a quest", 1, true)
                            or txt:find("inicia uma miss", 1, true)
                            or txt:find("inicia una misi", 1, true)
                        then
                            startsQuest = true
                            break
                        end
                    end
                end
            end
        end
    end
    if tipLoaded then
        if itemID then
            UtilityAlerts._starterCache[itemID] = startsQuest
        end
        return startsQuest
    end
    return nil
end

local function BuildActiveQuestSet()
    local set = {}
    local numQuests = 0
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local okN, numEntries, qCount = pcall(C_QuestLog.GetNumQuestLogEntries)
        if okN then
            local cnt = Safe.Number(numEntries) or 0
            numQuests = Safe.Number(qCount) or 0
            for i = 1, cnt do
                local okI, info = pcall(C_QuestLog.GetInfo, i)
                if okI and type(info) == "table" and Safe.Bool(info.isHeader) ~= true then
                    local qid = Safe.Number(info.questID)
                    if qid and qid > 0 then
                        set[qid] = true
                    end
                end
            end
        end
    elseif _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
        local okN, numEntries, qCount = pcall(_G.GetNumQuestLogEntries)
        if okN then
            local cnt = Safe.Number(numEntries) or 0
            numQuests = Safe.Number(qCount) or 0
            for i = 1, cnt do
                local okT, _, _, _, rHdr, _, _, _, rQid = pcall(_G.GetQuestLogTitle, i)
                if okT then
                    local isHdr = (Safe.Bool(rHdr) == true) or (Safe.Number(rHdr) == 1)
                    if not isHdr then
                        local qid = Safe.Number(rQid)
                        if qid and qid > 0 then
                            set[qid] = true
                        end
                    end
                end
            end
        end
    end
    return set, numQuests
end

local function IsQuestActiveInLog(questID, activeQuestSet)
    if not questID or questID <= 0 then return false end
    if UtilityAlerts._recentlyAccepted[questID] then
        return true
    end
    if activeQuestSet and activeQuestSet[questID] then
        return true
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local ok, onQ = pcall(C_QuestLog.IsOnQuest, questID)
        if ok and Safe.Bool(onQ) == true then
            return true
        end
    end
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, idx = pcall(C_QuestLog.GetLogIndexForQuestID, questID)
        local n = ok and Safe.Number(idx) or nil
        if n and n > 0 then
            return true
        end
    end
    if _G.GetQuestLogIndexByID then
        local ok, idx = pcall(_G.GetQuestLogIndexByID, questID)
        local n = ok and Safe.Number(idx) or nil
        if n and n > 0 then
            return true
        end
    end
    if not activeQuestSet then
        local builtSet = BuildActiveQuestSet()
        if builtSet[questID] then
            return true
        end
    end
    return false
end

local function IsQuestCompletedSafe(questID)
    if not questID or questID <= 0 then return false end
    if UtilityAlerts._recentlyTurnedIn[questID] then
        return true
    end
    local nowMono = (GetTime and GetTime()) or 0
    local cached = UtilityAlerts._questCompletedCache[questID]
    if cached and (nowMono - cached.at) < QUEST_COMPLETED_CACHE_TTL then
        return cached.val == true
    end
    local ok, done = false, nil
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
    elseif _G.IsQuestFlaggedCompleted then
        ok, done = pcall(_G.IsQuestFlaggedCompleted, questID)
    end
    if ok then
        local b = Safe.Bool(done)
        if b ~= nil then
            if (UtilityAlerts._questCompletedCacheCount or 0) >= 120 then
                UtilityAlerts._questCompletedCache = {}
                UtilityAlerts._questCompletedCacheCount = 0
            end
            if not UtilityAlerts._questCompletedCache[questID] then
                UtilityAlerts._questCompletedCacheCount = (UtilityAlerts._questCompletedCacheCount or 0) + 1
            end
            UtilityAlerts._questCompletedCache[questID] = { val = (b == true), at = nowMono }
            return b == true
        end
    end
    return false
end

local function AltMatchesCraftScope(altKey, altData, curKey, myFaction, scope)
    if type(altData) ~= "table" then return false end
    if scope == "char" then
        return altKey == curKey
    end
    local altFaction = altData.faction and Compat and Compat.NormalizeFaction and Compat.NormalizeFaction(altData.faction) or altData.faction
    if myFaction and altFaction and altFaction ~= myFaction then
        return false
    end
    if scope == "pool" and ns.Store and ns.Store.AltMatchesWorldScope then
        return ns.Store:AltMatchesWorldScope(altData, "pool") == true
    end
    return true
end

local function CollectCraftCooldownAlerts(nowWall, earlySec)
    local out = {}
    local s = GetSettings()
    if s.utilityCraftAlertsEnabled == false then
        return out, nil
    end
    local alts = ns.db and ns.db.alts
    if type(alts) ~= "table" then
        return out, nil
    end
    local bucket = EnsureSavedBucket()
    local dismissed = bucket and bucket.dismissedCraft or {}
    local curKey = ns.Store and ns.Store.GetCurrentAltKey and ns.Store:GetCurrentAltKey() or nil
    local myFaction = Compat and Compat.PlayerFaction and Compat.PlayerFaction() or nil
    local scope = GetActiveCraftScope()
    local playerLevel = GetPlayerLevelSafe()
    local nextWakeWall = nil

    for altKey, altData in pairs(alts) do
        if type(altData) == "table" and altData.deleted ~= true and type(altData.craftCooldowns) == "table"
            and AltMatchesCraftScope(altKey, altData, curKey, myFaction, scope)
        then
            local charDisp = altData.fullName or altData.name or altKey
            local isCurrentChar = (curKey ~= nil and altKey == curKey)
            for _, cd in ipairs(altData.craftCooldowns) do
                if type(cd) == "table" and cd.name and cd.name ~= ""
                    and not (cd.itemID == 279978 and isCurrentChar and playerLevel >= MAX_PLAYER_LEVEL)
                then
                    local readyAt = tonumber(cd.readyAt) or 0
                    if readyAt > 0 and (nowWall - readyAt) <= (7 * 86400) then
                        local triggerAt = readyAt - earlySec
                        local dedupKey = tostring(altKey) .. ":" .. tostring(cd.name) .. ":" .. tostring(math.floor(readyAt / 60))
                        if not dismissed[dedupKey] then
                            if triggerAt <= nowWall then
                                local remSec = math.max(0, readyAt - nowWall)
                                local isReady = (remSec <= 0)
                                local subText
                                if isReady then
                                    subText = string.format("%s · %s", charDisp, L["Ready to craft!"])
                                else
                                    subText = string.format("%s · %s", charDisp, string.format(L["Ready in %s"], Compat.FormatDurationShort(remSec)))
                                    if (not nextWakeWall) or readyAt < nextWakeWall then
                                        nextWakeWall = readyAt
                                    end
                                end
                                if cd.prof and cd.prof ~= "" and cd.prof ~= "Item" then
                                    subText = subText .. " · " .. cd.prof
                                end
                                local itemIcon = (cd.icon) or GetSafeItemIcon(cd.itemID, "Interface\\Icons\\Trade_Alchemy")
                                out[#out + 1] = {
                                    id = "craft:" .. dedupKey,
                                    dedupKey = dedupKey,
                                    kind = "CRAFT_CD",
                                    title = cd.name,
                                    subText = subText,
                                    icon = itemIcon,
                                    color = isReady and { 0.28, 0.86, 0.56 } or { 0.42, 0.78, 0.96 },
                                    readyAt = readyAt,
                                    isReady = isReady,
                                    isCurrentChar = isCurrentChar,
                                    charName = charDisp,
                                    prof = cd.prof or "",
                                    itemID = cd.itemID,
                                    priorityRank = PRIORITY_RANK.CRAFT_CD,
                                    sortTs = readyAt,
                                }
                            elseif (not nextWakeWall) or triggerAt < nextWakeWall then
                                nextWakeWall = triggerAt
                            end
                        end
                    end
                end
            end
        end
    end

    return out, nextWakeWall
end

function UtilityAlerts:ScanItemCraftCooldowns()
    local curKey = ns.Store and ns.Store.GetCurrentAltKey and ns.Store:GetCurrentAltKey()
    local rec = curKey and ns.db and ns.db.alts and ns.db.alts[curKey]
    if type(rec) ~= "table" then return end

    local nowWall = time()
    local playerLevel = GetPlayerLevelSafe()
    local foundByName = {}
    local changed = false
    for _, spec in ipairs(ITEM_CRAFT_COOLDOWNS) do
        local skipMaxLevel = (spec.levelingOnly == true) and (playerLevel >= MAX_PLAYER_LEVEL)
        local cnt = skipMaxLevel and 0 or GetBagItemCount(spec.itemID)
        if cnt > 0 then
            local rem = GetSafeItemCooldownRemaining(spec.itemID)
            local itemName = GetSafeItemName(spec.itemID, spec.defaultName)
            local icon = GetSafeItemIcon(spec.itemID)
            local prevFound = nil
            if type(rec.craftCooldowns) == "table" then
                for _, oldCd in ipairs(rec.craftCooldowns) do
                    if type(oldCd) == "table" and oldCd.itemID == spec.itemID then
                        prevFound = oldCd
                        break
                    end
                end
            end
            if rem > 60 then
                local readyAt = nowWall + math.floor(rem + 0.5)
                foundByName[itemName] = {
                    name = itemName,
                    prof = "Item",
                    itemID = spec.itemID,
                    icon = icon,
                    readyAt = readyAt,
                }
                if (not prevFound) or math.abs((tonumber(prevFound.readyAt) or 0) - readyAt) > 30 then
                    changed = true
                end
            elseif prevFound then
                local prevReady = tonumber(prevFound.readyAt) or 0
                if prevReady > 0 and (nowWall - prevReady) <= (7 * 86400) then
                    foundByName[itemName] = prevFound
                else
                    changed = true
                end
            end
        end
    end

    if not changed then
        return
    end
    local nextList = {}
    if type(rec.craftCooldowns) == "table" then
        for _, oldCd in ipairs(rec.craftCooldowns) do
            if type(oldCd) == "table" and (not oldCd.itemID) and (nowWall - (tonumber(oldCd.readyAt) or 0)) <= (7 * 86400) then
                nextList[#nextList + 1] = oldCd
            end
        end
    end
    for _, item in pairs(foundByName) do
        nextList[#nextList + 1] = item
    end
    while #nextList > 14 do
        table.remove(nextList)
    end
    rec.craftCooldowns = (#nextList > 0) and nextList or nil
end

function UtilityAlerts:ScheduleNextCraftTimer(nextWakeWall)
    CancelTimerField(self, "_craftTimer")
    if not IsMasterEnabled() then return end
    local s = GetSettings()
    if s.utilityCraftAlertsEnabled == false then return end
    if not nextWakeWall or not (C_Timer and C_Timer.NewTimer) then return end
    local delay = math.max(1.0, (nextWakeWall - time()) + 0.25)
    if delay > 43200 then delay = 43200 end
    self._craftTimer = C_Timer.NewTimer(delay, function()
        UtilityAlerts._craftTimer = nil
        if not IsMasterEnabled() or GetSettings().utilityCraftAlertsEnabled == false then return end
        UtilityAlerts:RebuildAlerts(true)
    end)
end

function UtilityAlerts:ScanBuffPresets()
    local s = GetSettings()
    local wantDisplay = (s.utilityBuffGlowEnabled ~= false) or (s.utilityBuffShowInPill == true)
    local wantPreset = wantDisplay and (s.utilityBuffAlertsEnabled ~= false)
    local wantWellFed = wantDisplay and (s.utilityWellFedAlertsEnabled ~= false)
    if (not IsMasterEnabled()) or (not wantPreset and not wantWellFed) then
        CancelTimerField(self, "_buffTimer")
        self._buffState = {}
        self._wellFedState = nil
        return
    end
    if IsInCombatNow() then
        return
    end
    local now = (GetTime and GetTime()) or 0
    local nextWakeSec = nil

    if wantPreset then
        for _, preset in ipairs(BUFF_PRESETS) do
            local warnSec = GetBuffWarnSeconds(preset.defaultWarnMin)
            local hasItem = (not preset.requireItemInBags) or (GetBagItemCount(preset.itemID) > 0)
            local aura = ReadPlayerPresetAura(preset)
            if aura == "combat_locked" then
                return
            end
            if type(aura) == "table" and hasItem then
                local rem = aura.expirationTime - now
                local itemCdRem = preset.itemID and GetSafeItemCooldownRemaining(preset.itemID) or 0
                self._buffState[preset.key] = {
                    preset = preset,
                    spellID = aura.spellID,
                    auraInstanceID = aura.auraInstanceID,
                    index = aura.index,
                    buffName = (aura.name ~= "" and aura.name) or L["Well-Rested"],
                    itemName = GetSafeItemName(preset.itemID, L["Cozy Sleeping Bag"]),
                    itemID = preset.itemID,
                    icon = aura.icon or GetSafeItemIcon(preset.itemID),
                    applications = aura.applications or 0,
                    duration = aura.duration,
                    expirationTime = aura.expirationTime,
                    itemCdRem = itemCdRem,
                    hasItem = true,
                    warnSec = warnSec,
                }
                local triggerIn = rem - warnSec
                if triggerIn > 0 and ((not nextWakeSec) or triggerIn < nextWakeSec) then
                    nextWakeSec = triggerIn
                end
            else
                self._buffState[preset.key] = nil
            end
        end
    else
        self._buffState = {}
    end

    if wantWellFed then
        local wfAura = ReadWellFedAura()
        if wfAura == "combat_locked" then
            return
        end
        if type(wfAura) == "table" then
            local warnSec = GetBuffWarnSeconds(5)
            local rem = wfAura.expirationTime - now
            self._wellFedState = {
                spellID = wfAura.spellID,
                auraInstanceID = wfAura.auraInstanceID,
                index = wfAura.index,
                buffName = wfAura.name,
                icon = wfAura.icon,
                duration = wfAura.duration,
                expirationTime = wfAura.expirationTime,
                warnSec = warnSec,
            }
            local triggerIn = rem - warnSec
            if triggerIn > 0 and ((not nextWakeSec) or triggerIn < nextWakeSec) then
                nextWakeSec = triggerIn
            end
        else
            self._wellFedState = nil
        end
    else
        self._wellFedState = nil
    end

    CancelTimerField(self, "_buffTimer")
    if nextWakeSec and nextWakeSec > 0 and C_Timer and C_Timer.NewTimer then
        self._buffTimer = C_Timer.NewTimer(math.max(0.5, nextWakeSec + 0.1), function()
            UtilityAlerts._buffTimer = nil
            if not IsMasterEnabled() then return end
            UtilityAlerts:RebuildAlerts(true)
        end)
    end
end

function UtilityAlerts:ScanWeaponEnchants()
    local s = GetSettings()
    local wantDisplay = (s.utilityBuffGlowEnabled ~= false) or (s.utilityBuffShowInPill == true)
    if (not IsMasterEnabled()) or (not wantDisplay) or (s.utilityWeaponEnchantAlertsEnabled == false) then
        CancelTimerField(self, "_weaponTimer")
        self._weaponEnchantState.mh = nil
        self._weaponEnchantState.oh = nil
        return
    end
    if IsInCombatNow() or not _G.GetWeaponEnchantInfo then
        return
    end
    local ok, hasMh, mhExp, mhCharges, _, hasOh, ohExp, ohCharges = pcall(_G.GetWeaponEnchantInfo)
    if not ok then return end
    local now = (GetTime and GetTime()) or 0
    local warnSec = GetBuffWarnSeconds(5)
    local nextWakeSec = nil

    local function CaptureSlot(flag, expMs, charges, invSlot, labelKey)
        local isOn = Safe.Bool(flag) == true
        local ms = Safe.Number(expMs) or 0
        if isOn and ms > 0 then
            local remSec = ms / 1000
            local expMono = now + remSec
            local tex = GetInventoryItemTexture and Safe.Value(Safe.Call(GetInventoryItemTexture, "player", invSlot)) or nil
            local triggerIn = remSec - warnSec
            if triggerIn > 0 and ((not nextWakeSec) or triggerIn < nextWakeSec) then
                nextWakeSec = triggerIn
            end
            return {
                slotLabel = L[labelKey],
                invSlot = invSlot,
                icon = tex or "Interface\\Icons\\INV_Stone_SharpeningStone_05",
                charges = Safe.Number(charges) or 0,
                expirationTime = expMono,
                warnSec = warnSec,
            }
        end
        return nil
    end

    self._weaponEnchantState.mh = CaptureSlot(hasMh, mhExp, mhCharges, 16, "Main Hand")
    self._weaponEnchantState.oh = CaptureSlot(hasOh, ohExp, ohCharges, 17, "Off Hand")

    CancelTimerField(self, "_weaponTimer")
    if nextWakeSec and nextWakeSec > 0 and C_Timer and C_Timer.NewTimer then
        self._weaponTimer = C_Timer.NewTimer(math.max(0.5, nextWakeSec + 0.1), function()
            UtilityAlerts._weaponTimer = nil
            if not IsMasterEnabled() or GetSettings().utilityWeaponEnchantAlertsEnabled == false then return end
            UtilityAlerts:RebuildAlerts(true)
        end)
    end
end

function UtilityAlerts:ScanDurability()
    if (not IsMasterEnabled()) or (GetSettings().utilityDurabilityAlertsEnabled == false) then
        self._lowDurability = nil
        return
    end
    if not _G.GetInventoryItemDurability then return end
    local worstPct, worstKey, worstTex = nil, nil, nil
    for _, slot in ipairs(DURABILITY_SLOTS) do
        local ok, cur, maxD = pcall(_G.GetInventoryItemDurability, slot.id)
        if ok then
            local c = Safe.Number(cur)
            local m = Safe.Number(maxD)
            if c and m and m > 0 then
                local pct = math.floor((c / m) * 100 + 0.5)
                if (worstPct == nil) or pct < worstPct then
                    worstPct = pct
                    worstKey = slot.key
                    if GetInventoryItemTexture then
                        worstTex = Safe.Value(Safe.Call(GetInventoryItemTexture, "player", slot.id))
                    end
                end
            end
        end
    end
    if worstPct and worstPct >= 80 then
        self._snoozedDurabilityPct = nil
    end
    if worstPct and worstPct <= 25 then
        local enteringCritical = (worstPct <= 10) and self._snoozedDurabilityPct and (self._snoozedDurabilityPct > 10)
        if (not enteringCritical) and self._snoozedDurabilityPct and worstPct > (self._snoozedDurabilityPct - 10) then
            self._lowDurability = nil
        else
            self._lowDurability = {
                pct = worstPct,
                slotLabel = L[worstKey or "Chest"],
                icon = worstTex or "Interface\\Icons\\Trade_BlackSmithing",
            }
        end
    else
        self._lowDurability = nil
    end
end

local function ReadBagItemSellPrice(bag, slot, hasNoValue, itemID, stackCount)
    if hasNoValue == true then
        return 0
    end
    local qty = math.max(1, tonumber(stackCount) or 1)
    if itemID and UtilityAlerts._sellPriceCache and UtilityAlerts._sellPriceCache[itemID] ~= nil then
        return UtilityAlerts._sellPriceCache[itemID] * qty
    end
    if IsInCombatNow() or not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then
        return nil
    end
    local ok, tip = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if not (ok and type(tip) == "table" and type(tip.lines) == "table") then
        return nil
    end
    if TooltipUtil and TooltipUtil.SurfaceArgs then
        pcall(TooltipUtil.SurfaceArgs, tip)
    end
    local sellType = (Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice) or 11
    for _, ln in ipairs(tip.lines) do
        if type(ln) == "table" then
            if TooltipUtil and TooltipUtil.SurfaceArgs then
                pcall(TooltipUtil.SurfaceArgs, ln)
            end
            if Safe.Number(ln.type) == sellType then
                local price = Safe.Number(ln.price)
                if price and price >= 0 then
                    local total = math.floor(price)
                    if itemID and (qty == 1 or (total % qty) == 0) then
                        local cache = UtilityAlerts._sellPriceCache
                        if (not cache) or (UtilityAlerts._sellPriceCacheCount or 0) >= 200 then
                            cache = {}
                            UtilityAlerts._sellPriceCache = cache
                            UtilityAlerts._sellPriceCacheCount = 0
                        end
                        if cache[itemID] == nil then
                            UtilityAlerts._sellPriceCacheCount = (UtilityAlerts._sellPriceCacheCount or 0) + 1
                        end
                        cache[itemID] = math.floor(total / qty)
                    end
                    return total
                end
            end
        end
    end
    return nil
end

local function ScanJunkItemsInNormalBags()
    local found = {}
    if IsInCombatNow() or not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then
        return found
    end
    for bag = 0, 4 do
        local isNormal = true
        if C_Container.GetContainerNumFreeSlots then
            local okF, _, bagType = pcall(C_Container.GetContainerNumFreeSlots, bag)
            if okF then
                local bType = Safe.Number(bagType) or 0
                isNormal = (bType == 0)
            end
        end
        if isNormal then
            local okN, numSlots = pcall(C_Container.GetContainerNumSlots, bag)
            local n = okN and (Safe.Number(numSlots) or 0) or 0
            for slot = 1, n do
                local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if okI and type(info) == "table" then
                    local itemID = Safe.Number(info.itemID)
                    local quality = Safe.Number(info.quality)
                    local isLocked = Safe.Bool(info.isLocked) == true
                    if itemID and itemID > 0 and quality == 0 and (not isLocked) then
                        local isQuest = false
                        if C_Container.GetContainerItemQuestInfo then
                            local okQ, qInfo = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
                            if okQ and type(qInfo) == "table" and Safe.Bool(qInfo.isQuestItem) == true then
                                isQuest = true
                            end
                        end
                        if (not isQuest) and _G.GetItemInfoInstant then
                            local okInst, _, _, _, _, _, cid = pcall(_G.GetItemInfoInstant, itemID)
                            if okInst and Safe.Number(cid) == 12 then
                                isQuest = true
                            end
                        end
                        if not isQuest then
                            local stackCount = math.max(1, Safe.Number(info.stackCount) or 1)
                            local hasNoValue = Safe.Bool(info.hasNoValue) == true
                            local totalPrice = ReadBagItemSellPrice(bag, slot, hasNoValue, itemID, stackCount)
                            local itemName = GetSafeItemName(itemID)
                            local icon = Safe.Value(info.iconFileID) or GetSafeItemIcon(itemID)
                            found[#found + 1] = {
                                itemID = itemID,
                                bag = bag,
                                slot = slot,
                                name = itemName,
                                icon = icon,
                                stackCount = stackCount,
                                totalValue = totalPrice,
                                hasPrice = (totalPrice ~= nil),
                            }
                        end
                    end
                end
            end
        end
    end
    table.sort(found, function(a, b)
        if a.hasPrice ~= b.hasPrice then
            return a.hasPrice == true
        end
        if a.hasPrice and b.hasPrice and a.totalValue ~= b.totalValue then
            return a.totalValue < b.totalValue
        end
        if a.stackCount ~= b.stackCount then
            return a.stackCount < b.stackCount
        end
        if a.bag ~= b.bag then
            return a.bag < b.bag
        end
        return a.slot < b.slot
    end)
    return found
end

function UtilityAlerts:DiscardJunkItem(junk)
    if type(junk) ~= "table" or not junk.bag or not junk.slot or not junk.itemID then
        return false, "invalid"
    end
    if IsInCombatNow() then
        ns:Print("%s", L["Cannot discard items during combat."])
        return false, "combat"
    end
    if CursorHasItem and CursorHasItem() then
        ns:Print("%s", L["Drop the item on your cursor first before discarding junk."])
        return false, "cursor_busy"
    end
    if not (C_Container and C_Container.GetContainerItemInfo and C_Container.PickupContainerItem and _G.DeleteCursorItem) then
        return false, "unavailable"
    end
    local okI, info = pcall(C_Container.GetContainerItemInfo, junk.bag, junk.slot)
    if not (okI and type(info) == "table") then
        self:ScheduleBagScan(0.5)
        return false, "missing"
    end
    local curId = Safe.Number(info.itemID)
    local curQ = Safe.Number(info.quality)
    local curCnt = math.max(1, Safe.Number(info.stackCount) or 1)
    local curLocked = Safe.Bool(info.isLocked) == true
    if curLocked or curQ ~= 0 or curId ~= junk.itemID or curCnt ~= (junk.stackCount or 1) then
        ns:Print("%s", L["Item moved or changed; please check your bags again."])
        self:ScheduleBagScan(0.5)
        return false, "changed"
    end
    local okPick = pcall(C_Container.PickupContainerItem, junk.bag, junk.slot)
    if not okPick or not (CursorHasItem and CursorHasItem()) then
        return false, "pickup_failed"
    end
    local okCur, curKind, curItemId = pcall(_G.GetCursorInfo)
    if not okCur or curKind ~= "item" or Safe.Number(curItemId) ~= junk.itemID then
        if ClearCursor then pcall(ClearCursor) end
        return false, "mismatch"
    end
    local okDel = pcall(_G.DeleteCursorItem)
    if not okDel then
        if ClearCursor then pcall(ClearCursor) end
        return false, "delete_failed"
    end
    local valTxt = (junk.totalValue ~= nil and Compat and Compat.FormatMoney)
        and (junk.totalValue == 0 and L["0c"] or Compat.FormatMoney(junk.totalValue))
        or ""
    local suffix = (valTxt ~= "") and (" (" .. valTxt .. ")") or ""
    ns:Print("%s", string.format(L["Discarded %s%s."], junk.name or ("Item #" .. tostring(junk.itemID)), suffix))
    self._invFullForced = false
    self:ScheduleBagScan(0.5)
    return true
end

function UtilityAlerts:ScanBagSpace()
    if (not IsMasterEnabled()) or (GetSettings().utilityBagSpaceAlertsEnabled == false) then
        self._lowBagSpace = nil
        self._cheapestJunk = nil
        self._junkCandidates = {}
        self._invFullForced = false
        return
    end
    if IsInCombatNow() or not (C_Container and C_Container.GetContainerNumFreeSlots) then
        return
    end
    local totalNormalFree = 0
    local totalNormalCap = 0
    for bag = 0, 4 do
        local okF, free, bagType = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if okF then
            local bType = Safe.Number(bagType) or 0
            if bType == 0 then
                totalNormalFree = totalNormalFree + (Safe.Number(free) or 0)
                if C_Container.GetContainerNumSlots then
                    local okS, cap = pcall(C_Container.GetContainerNumSlots, bag)
                    if okS then
                        totalNormalCap = totalNormalCap + (Safe.Number(cap) or 0)
                    end
                end
            end
        end
    end
    if totalNormalCap <= 0 then
        self._lowBagSpace = nil
        self._cheapestJunk = nil
        self._junkCandidates = {}
        self._invFullForced = false
        return
    end
    local nowMono = (GetTime and GetTime()) or 0
    if self._invFullForced and totalNormalFree > 0 and (nowMono - (self._lastInvFullAt or 0)) > 2.0 then
        self._invFullForced = false
    end
    -- Hysteresis: alert at <= 2 free normal slots (or immediately on ERR_INV_FULL), clear once >= 4 free.
    if totalNormalFree <= 2 or self._invFullForced then
        if GetSettings().utilityBagSpaceShowJunk ~= false then
            local junkList = ScanJunkItemsInNormalBags()
            self._cheapestJunk = junkList[1]
            self._junkCandidates = { junkList[1], junkList[2], junkList[3] }
        else
            self._cheapestJunk = nil
            self._junkCandidates = {}
        end
        self._lowBagSpace = {
            free = totalNormalFree,
            cap = totalNormalCap,
            forcedByError = (self._invFullForced == true),
        }
    elseif totalNormalFree >= 4 then
        self._lowBagSpace = nil
        self._cheapestJunk = nil
        self._junkCandidates = {}
        for k in pairs(self._sessionDismissed) do
            if type(k) == "string" and k:sub(1, 9) == "bagspace:" then
                self._sessionDismissed[k] = nil
            end
        end
    end
end

function UtilityAlerts:ScanOrphanQuestItems()
    local s = GetSettings()
    local wantOrphan = (s.utilityQuestItemAlertsEnabled ~= false)
    local wantStarter = (s.utilityQuestStarterAlertsEnabled ~= false)
    if (not IsMasterEnabled()) or (not wantOrphan and not wantStarter) then
        self._orphanItems = {}
        self._questStarterItems = {}
        return
    end
    if IsInCombatNow() then
        return
    end
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID and C_Container.GetContainerItemQuestInfo) then
        return
    end
    local bucket = EnsureSavedBucket()
    local ignored = bucket and bucket.ignoredQuestItems or {}
    local charBucket = EnsureCharUtilityBucket()
    local acceptedMap = charBucket and charBucket.acceptedItemQuests or {}
    local nowMono = (GetTime and GetTime()) or 0

    for qid, ts in pairs(self._recentlyAccepted) do
        if (nowMono - ts) > RECENT_ACCEPT_GRACE_SEC then
            self._recentlyAccepted[qid] = nil
        end
    end
    for qid, ts in pairs(self._recentlyTurnedIn) do
        if (nowMono - ts) > 30 then
            self._recentlyTurnedIn[qid] = nil
        end
    end
    for qid, ts in pairs(self._recentlyRemoved) do
        if (nowMono - ts) > 30 then
            self._recentlyRemoved[qid] = nil
        end
    end

    local activeQuestSet, numActiveQuests = BuildActiveQuestSet()
    if (numActiveQuests and numActiveQuests > 0) or (next(activeQuestSet) ~= nil) then
        self._questLogLoadedOnce = true
    end
    local canPruneAcceptedMap = (self._questLogLoadedOnce == true) and ((nowMono - (self._loginMono or 0)) > 8.0)
    local suppressedItemIds = {}
    for rawIid, rawQid in pairs(acceptedMap) do
        local iid = Safe.Number(rawIid)
        local mappedQid = Safe.Number(rawQid)
        if iid and mappedQid and mappedQid > 0 then
            if IsQuestActiveInLog(mappedQid, activeQuestSet) then
                suppressedItemIds[iid] = true
            elseif IsQuestCompletedSafe(mappedQid) then
                acceptedMap[rawIid] = nil
                self._starterCache[iid] = nil
            elseif canPruneAcceptedMap then
                acceptedMap[rawIid] = nil
                self._starterCache[iid] = nil
            end
        end
    end

    local foundOrphan = {}
    local foundStarter = {}
    local seenItem = {}
    local sawColdTooltip = false
    for bag = 0, 4 do
        local okN, numSlots = pcall(C_Container.GetContainerNumSlots, bag)
        local n = okN and (Safe.Number(numSlots) or 0) or 0
        for slot = 1, n do
            local okI, rawId = pcall(C_Container.GetContainerItemID, bag, slot)
            local itemID = okI and Safe.Number(rawId) or nil
            if itemID and itemID > 0 and (not ignored[itemID]) and (not suppressedItemIds[itemID]) and (not seenItem[itemID]) then
                local okQ, qInfo = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
                if okQ and type(qInfo) == "table" then
                    local questID = Safe.Number(qInfo.questID)
                    local isQuestItem = Safe.Bool(qInfo.isQuestItem) == true
                    local isActive = Safe.Bool(qInfo.isActive) == true
                    if questID and questID > 0 and not isActive then
                        local onQuest = IsQuestActiveInLog(questID, activeQuestSet)
                        if not onQuest then
                            local turnedInAt = self._recentlyTurnedIn[questID]
                            local removedAt = self._recentlyRemoved[questID]
                            local inGrace = (turnedInAt and (nowMono - turnedInAt) < RECENT_QUEST_GRACE_SEC)
                                or (removedAt and (nowMono - removedAt) < 2.0)
                            if not inGrace then
                                local completed = IsQuestCompletedSafe(questID)
                                local classID = nil
                                if _G.GetItemInfoInstant then
                                    local okInst, _, _, _, _, _, cid = pcall(_G.GetItemInfoInstant, itemID)
                                    if okInst then
                                        classID = Safe.Number(cid)
                                    end
                                end
                                local isTradeGoods = (classID == 7)
                                if completed and wantOrphan then
                                    seenItem[itemID] = true
                                    foundOrphan[#foundOrphan + 1] = {
                                        itemID = itemID,
                                        questID = questID,
                                        bag = bag,
                                        slot = slot,
                                        name = GetSafeItemName(itemID),
                                        icon = GetSafeItemIcon(itemID),
                                        status = "completed",
                                    }
                                elseif not completed then
                                    local isStarter = CheckItemStartsQuestOutOfCombat(bag, slot, itemID)
                                    if isStarter == nil then
                                        sawColdTooltip = true
                                    elseif isStarter == true and wantStarter then
                                        seenItem[itemID] = true
                                        foundStarter[#foundStarter + 1] = {
                                            itemID = itemID,
                                            questID = questID,
                                            bag = bag,
                                            slot = slot,
                                            name = GetSafeItemName(itemID),
                                            icon = GetSafeItemIcon(itemID),
                                        }
                                    elseif isStarter == false and (not isTradeGoods) and (isQuestItem or classID == 12) and wantOrphan then
                                        seenItem[itemID] = true
                                        foundOrphan[#foundOrphan + 1] = {
                                            itemID = itemID,
                                            questID = questID,
                                            bag = bag,
                                            slot = slot,
                                            name = GetSafeItemName(itemID),
                                            icon = GetSafeItemIcon(itemID),
                                            status = "abandoned",
                                        }
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    self._orphanItems = foundOrphan
    self._questStarterItems = foundStarter
    if sawColdTooltip then
        if (self._coldTipRetries or 0) < 2 and C_Timer and C_Timer.NewTimer then
            self._coldTipRetries = (self._coldTipRetries or 0) + 1
            CancelTimerField(self, "_coldTipTimer")
            self._coldTipTimer = C_Timer.NewTimer(3.0, function()
                UtilityAlerts._coldTipTimer = nil
                if IsInCombatNow() or not IsMasterEnabled() then return end
                UtilityAlerts:ScanOrphanQuestItems()
                UtilityAlerts:RebuildAlerts(true)
            end)
        end
    else
        self._coldTipRetries = 0
        CancelTimerField(self, "_coldTipTimer")
    end
end

local function ReadElixirNameMatch(lowName)
    if type(lowName) ~= "string" or lowName == "" then return false end
    for i = 1, #ELIXIR_NAME_TOKENS do
        if lowName:find(ELIXIR_NAME_TOKENS[i], 1, true) then
            return true
        end
    end
    return false
end

local function StripElixirPrefixes(lowName)
    if type(lowName) ~= "string" or lowName == "" then return "" end
    local s = lowName
    s = s:gsub("^elixir%s+of%s+the%s+", "")
    s = s:gsub("^elixir%s+of%s+", "")
    s = s:gsub("^flask%s+of%s+the%s+", "")
    s = s:gsub("^flask%s+of%s+", "")
    s = s:gsub("^elixir%s+del%s+", "")
    s = s:gsub("^frasco%s+del%s+", "")
    s = s:gsub("^elixir%s+d[eoa]s?%s+", "")
    s = s:gsub("^frasco%s+d[eoa]s?%s+", "")
    return s
end

local function IsElixirOrFlaskItem(itemID, itemName)
    if not itemID or itemID <= 0 then return false end
    local classID, subClassID = nil, nil
    if _G.GetItemInfoInstant then
        local okInst, _, _, _, _, _, cid, scid = pcall(_G.GetItemInfoInstant, itemID)
        if okInst then
            classID = Safe.Number(cid)
            subClassID = Safe.Number(scid)
        end
    end
    -- Consumable (0): Elixir (2) or Flask (3).
    if classID == 0 and (subClassID == 2 or subClassID == 3) then
        return true
    end
    if classID == 0 and ReadElixirNameMatch(LowerSafe(itemName)) then
        return true
    end
    return false
end

local function GetSafeItemSpell(itemID)
    if not itemID or itemID <= 0 then return nil, nil end
    local fn = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
    if type(fn) ~= "function" then return nil, nil end
    local ok, spName, spId = pcall(fn, itemID)
    if not ok then return nil, nil end
    return Safe.String(spName), Safe.Number(spId)
end

local function RecordSeenElixirDef(rec)
    if type(rec) ~= "table" then return end
    local key = (rec.spellID and rec.spellID > 0 and ("s:" .. tostring(rec.spellID)))
        or (rec.spellNameLow and rec.spellNameLow ~= "" and ("n:" .. rec.spellNameLow))
        or (rec.normName and rec.normName ~= "" and ("i:" .. rec.normName))
        or nil
    if not key then return end
    if type(UtilityAlerts._seenElixirSpells) ~= "table" then
        UtilityAlerts._seenElixirSpells = {}
        UtilityAlerts._seenElixirCount = 0
    end
    local cache = UtilityAlerts._seenElixirSpells
    if not cache[key] then
        if (UtilityAlerts._seenElixirCount or 0) >= MAX_SEEN_ELIXIR_SPELLS then
            local victim = next(cache)
            if victim then
                cache[victim] = nil
                UtilityAlerts._seenElixirCount = math.max(0, (UtilityAlerts._seenElixirCount or 1) - 1)
            end
        end
        UtilityAlerts._seenElixirCount = (UtilityAlerts._seenElixirCount or 0) + 1
    end
    cache[key] = rec
end

local function BuildElixirItemRecord(iid, iName)
    local spName, spId = GetSafeItemSpell(iid)
    local nmLow = LowerSafe(iName)
    local spLow = LowerSafe(spName)
    local isCold = (iName == "" or (spId == nil and (spName == nil or spName == "")))
    local rec = {
        itemID = iid,
        itemName = (iName ~= "" and iName) or ("Item #" .. tostring(iid)),
        normName = nmLow,
        coreName = StripElixirPrefixes(nmLow),
        spellID = spId,
        spellNameLow = spLow,
        icon = GetSafeItemIcon(iid, "Interface\\Icons\\INV_Potion_32"),
    }
    return rec, isCold
end

local function ExtractActionSlotItemID(slot)
    if not _G.GetActionInfo then return nil end
    local ok, aType, aId = pcall(_G.GetActionInfo, slot)
    if not ok then return nil end
    local tp = Safe.String(aType)
    if tp == "item" then
        local iid = Safe.Number(aId)
        if iid and iid > 0 then return iid end
    elseif tp == "macro" and type(_G.GetMacroItem) == "function" then
        local mIdx = Safe.Number(aId)
        if mIdx and mIdx > 0 then
            local okM, _, link = pcall(_G.GetMacroItem, mIdx)
            if okM then
                local lnk = Safe.String(link)
                local parsed = lnk and tonumber(lnk:match("item:(%d+)")) or nil
                if parsed and parsed > 0 then return parsed end
            end
        end
    end
    return nil
end

function UtilityAlerts:ScanActionBarElixirs()
    local s = GetSettings()
    if (not IsMasterEnabled()) or s.utilityElixirAlertsEnabled == false then
        CancelTimerField(self, "_barElixirRetryTimer")
        self._barElixirs = {}
        self._barElixirsCount = 0
        self._barElixirRetries = 0
        return
    end
    if not _G.GetActionInfo then return end
    local map = {}
    local count = 0
    local sawCold = false
    for slot = 1, MAX_ACTION_SLOTS do
        local iid = ExtractActionSlotItemID(slot)
        if iid and (not map[iid]) and count < MAX_BAR_ELIXIRS then
            local iName = GetSafeItemName(iid, "")
            if iName == "" then
                sawCold = true
            end
            if IsElixirOrFlaskItem(iid, iName) then
                local rec, isCold = BuildElixirItemRecord(iid, iName)
                if isCold then sawCold = true end
                count = count + 1
                map[iid] = rec
                if not isCold then
                    RecordSeenElixirDef(rec)
                end
            end
        end
    end
    self._barElixirs = map
    self._barElixirsCount = count
    self._barElixirsScannedOnce = true
    if sawCold and (self._barElixirRetries or 0) < 3 and C_Timer and C_Timer.NewTimer then
        self._barElixirRetries = (self._barElixirRetries or 0) + 1
        CancelTimerField(self, "_barElixirRetryTimer")
        self._barElixirRetryTimer = C_Timer.NewTimer(2.5, function()
            UtilityAlerts._barElixirRetryTimer = nil
            if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then return end
            UtilityAlerts:ScanActionBarElixirs()
            if not IsInCombatNow() then
                UtilityAlerts:ScanElixirs()
            end
            UtilityAlerts:RebuildAlerts(false)
        end)
    elseif not sawCold then
        self._barElixirRetries = 0
        CancelTimerField(self, "_barElixirRetryTimer")
    end
end

function UtilityAlerts:ScanBagElixirs()
    local s = GetSettings()
    if (not IsMasterEnabled()) or s.utilityElixirAlertsEnabled == false then
        CancelTimerField(self, "_bagElixirRetryTimer")
        self._bagElixirs = {}
        self._bagElixirsCount = 0
        self._bagElixirRetries = 0
        return
    end
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then
        return
    end
    local map = {}
    local seenIid = {}
    local count = 0
    local sawCold = false
    for bag = 0, 4 do
        local okN, numSlots = pcall(C_Container.GetContainerNumSlots, bag)
        local n = okN and (Safe.Number(numSlots) or 0) or 0
        for slot = 1, n do
            local okI, rawId = pcall(C_Container.GetContainerItemID, bag, slot)
            local iid = okI and Safe.Number(rawId) or nil
            if iid and iid > 0 and (not seenIid[iid]) and count < MAX_BAG_ELIXIRS then
                seenIid[iid] = true
                local iName = GetSafeItemName(iid, "")
                if IsElixirOrFlaskItem(iid, iName) then
                    local rec, isCold = BuildElixirItemRecord(iid, iName)
                    if isCold then sawCold = true end
                    count = count + 1
                    map[iid] = rec
                    if not isCold then
                        RecordSeenElixirDef(rec)
                    end
                elseif iName == "" and _G.GetItemInfoInstant then
                    local okInst, _, _, _, _, _, cid = pcall(_G.GetItemInfoInstant, iid)
                    if okInst and Safe.Number(cid) == 0 then
                        sawCold = true
                    end
                end
            end
        end
    end
    self._bagElixirs = map
    self._bagElixirsCount = count
    self._bagElixirsScannedOnce = true
    if sawCold and (self._bagElixirRetries or 0) < 2 and C_Timer and C_Timer.NewTimer then
        self._bagElixirRetries = (self._bagElixirRetries or 0) + 1
        CancelTimerField(self, "_bagElixirRetryTimer")
        self._bagElixirRetryTimer = C_Timer.NewTimer(2.5, function()
            UtilityAlerts._bagElixirRetryTimer = nil
            if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then return end
            UtilityAlerts:ScanBagElixirs()
            if not IsInCombatNow() then
                UtilityAlerts:ScanElixirs()
            end
            UtilityAlerts:RebuildAlerts(false)
        end)
    elseif not sawCold then
        self._bagElixirRetries = 0
        CancelTimerField(self, "_bagElixirRetryTimer")
    end
end

local function MatchElixirRecFromMap(map, sid, nmLow, auraCore)
    if type(map) ~= "table" then return nil end
    if sid and sid > 0 then
        for _, rec in pairs(map) do
            if rec.spellID == sid then
                return rec
            end
        end
    end
    if nmLow ~= "" then
        for _, rec in pairs(map) do
            if (rec.spellNameLow and rec.spellNameLow ~= "" and rec.spellNameLow == nmLow)
                or (rec.normName and rec.normName ~= "" and rec.normName == nmLow)
            then
                return rec
            end
        end
        if #auraCore >= 5 then
            for _, rec in pairs(map) do
                if rec.coreName and #rec.coreName >= 5 and rec.coreName == auraCore then
                    return rec
                end
            end
        end
    end
    return nil
end

function UtilityAlerts:ScanElixirs()
    local s = GetSettings()
    if (not IsMasterEnabled()) or s.utilityElixirAlertsEnabled == false then
        CancelTimerField(self, "_elixirTimer")
        CancelTimerField(self, "_barElixirScanTimer")
        CancelTimerField(self, "_barElixirRetryTimer")
        CancelTimerField(self, "_bagElixirRetryTimer")
        self._elixirState = {}
        self._barElixirs = {}
        self._barElixirsCount = 0
        self._barElixirsScannedOnce = false
        self._barElixirRetries = 0
        self._bagElixirs = {}
        self._bagElixirsCount = 0
        self._bagElixirsScannedOnce = false
        self._bagElixirRetries = 0
        self._seenElixirSpells = {}
        self._seenElixirCount = 0
        self._elixirBarGlows = { list = {}, byItemID = {}, total = 0 }
        return
    end
    if IsInCombatNow() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        return
    end
    if not self._barElixirsScannedOnce then
        self:ScanActionBarElixirs()
    end
    if not self._bagElixirsScannedOnce then
        self:ScanBagElixirs()
    end

    local now = (GetTime and GetTime()) or 0
    local barMap = self._barElixirs or {}
    local bagMap = self._bagElixirs or {}
    local seenMap = self._seenElixirSpells or {}
    local seenKeys = {}
    local nextWakeSec = nil
    local function NoteWake(sec)
        if sec and sec > 0 and ((not nextWakeSec) or sec < nextWakeSec) then
            nextWakeSec = sec
        end
    end

    for idx = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", idx, "HELPFUL")
        if not ok or not aura then break end
        local sid = Safe.Number(aura.spellId)
        local dur = Safe.Number(aura.duration)
        local exp = Safe.Number(aura.expirationTime)
        if sid and sid ~= 429960 and dur and dur >= ELIXIR_MIN_DURATION_SEC and exp and exp > now then
            local rawNm = Safe.String(aura.name) or ""
            local nmLow = LowerSafe(rawNm)
            local auraCore = (nmLow ~= "") and StripElixirPrefixes(nmLow) or ""
            -- Prioritize action-bar records so bar glow always links cleanly when present.
            local barRec = MatchElixirRecFromMap(barMap, sid, nmLow, auraCore)
            local matchedRec = barRec
                or MatchElixirRecFromMap(bagMap, sid, nmLow, auraCore)
                or MatchElixirRecFromMap(seenMap, sid, nmLow, auraCore)
            local matchedBarItemId = barRec and barRec.itemID or nil
            local isElixirAura = (matchedRec ~= nil)
                or ReadElixirNameMatch(nmLow)
                or (dur >= ELIXIR_EXACT_FALLBACK_MIN_DUR_SEC and ELIXIR_EXACT_BUFF_NAMES[nmLow] == true)
            if isElixirAura then
                if matchedBarItemId and self._elixirState["aura:" .. tostring(sid)] then
                    self._elixirState["aura:" .. tostring(sid)] = nil
                end
                local stateKey = matchedBarItemId and ("item:" .. tostring(matchedBarItemId)) or ("aura:" .. tostring(sid))
                seenKeys[stateKey] = true
                local prev = self._elixirState[stateKey]
                local dispName = rawNm
                if matchedRec and matchedRec.itemName and matchedRec.itemName ~= "" and not ReadElixirNameMatch(nmLow) then
                    dispName = matchedRec.itemName
                elseif dispName == "" then
                    dispName = (matchedRec and matchedRec.itemName) or L["Elixir"]
                end
                self._elixirState[stateKey] = {
                    key = stateKey,
                    itemID = matchedBarItemId,
                    itemName = (barRec and barRec.itemName) or (matchedRec and matchedRec.itemName) or nil,
                    spellID = sid,
                    auraInstanceID = Safe.Number(aura.auraInstanceID),
                    index = idx,
                    buffName = dispName,
                    buffNameLow = nmLow,
                    icon = Safe.Value(aura.icon) or (matchedRec and matchedRec.icon) or "Interface\\Icons\\INV_Potion_32",
                    expirationTime = exp,
                    seenActive = true,
                    expiredAt = nil,
                    expiredBucket = nil,
                    warnSec = ELIXIR_WARN_SEC,
                    lastSeenAt = now,
                    hasBarSlot = (barRec ~= nil) or (prev and prev.hasBarSlot) or nil,
                }
                local rem = exp - now
                if rem > ELIXIR_WARN_SEC then
                    NoteWake(rem - ELIXIR_WARN_SEC)
                elseif rem > 0 then
                    NoteWake(rem + 0.2)
                end
            end
        end
    end

    for k, st in pairs(self._elixirState) do
        if not seenKeys[k] then
            if st.seenActive and (not st.expiredAt) then
                -- Aura disappeared (timed out, clicked off, or died) -> mark expired for ELIXIR_EXPIRED_SHOW_SEC.
                st.expiredAt = now
                st.expiredBucket = math.floor(now / 15)
                st.expirationTime = nil
            end
            if st.expiredAt then
                local age = now - st.expiredAt
                if age >= ELIXIR_EXPIRED_SHOW_SEC then
                    self._elixirState[k] = nil
                else
                    NoteWake(ELIXIR_EXPIRED_SHOW_SEC - age + 0.2)
                end
            else
                self._elixirState[k] = nil
            end
        end
    end

    CancelTimerField(self, "_elixirTimer")
    if nextWakeSec and nextWakeSec > 0 and C_Timer and C_Timer.NewTimer then
        self._elixirTimer = C_Timer.NewTimer(math.max(0.5, nextWakeSec + 0.1), function()
            UtilityAlerts._elixirTimer = nil
            if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then return end
            UtilityAlerts:RebuildAlerts(true)
        end)
    end
end

function UtilityAlerts:ScheduleBarElixirScan(delaySec)
    CancelTimerField(self, "_barElixirScanTimer")
    if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then
        return
    end
    if not (C_Timer and C_Timer.NewTimer) then return end
    self._barElixirScanTimer = C_Timer.NewTimer(math.max(0.2, tonumber(delaySec) or 0.4), function()
        UtilityAlerts._barElixirScanTimer = nil
        if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then return end
        UtilityAlerts:ScanActionBarElixirs()
        if not IsInCombatNow() then
            UtilityAlerts:ScanElixirs()
        end
        UtilityAlerts:RebuildAlerts(false)
    end)
end

function UtilityAlerts:GetElixirBarGlows()
    if type(self._elixirBarGlows) ~= "table" then
        self._elixirBarGlows = { list = {}, byItemID = {}, total = 0 }
    end
    return self._elixirBarGlows
end

function UtilityAlerts:ScheduleBagScan(delaySec, cooldownOnly)
    CancelTimerField(self, "_bagTimer")
    if not cooldownOnly then
        self._bagScanNeedFull = true
    end
    if not IsMasterEnabled() then return end
    if not (C_Timer and C_Timer.NewTimer) then return end
    local wait = math.max(0.5, tonumber(delaySec) or BAG_SCAN_DEBOUNCE_SEC)
    self._bagTimer = C_Timer.NewTimer(wait, function()
        UtilityAlerts._bagTimer = nil
        if not IsMasterEnabled() or IsInCombatNow() then return end
        local doFull = (UtilityAlerts._bagScanNeedFull == true)
        UtilityAlerts._bagScanNeedFull = false
        UtilityAlerts:ScanItemCraftCooldowns()
        UtilityAlerts:ScanBuffPresets()
        UtilityAlerts:ScanWeaponEnchants()
        if doFull then
            UtilityAlerts:ScanBagElixirs()
            UtilityAlerts:ScanElixirs()
            UtilityAlerts:ScanBagSpace()
            UtilityAlerts:ScanOrphanQuestItems()
        end
        UtilityAlerts:RebuildAlerts(true)
    end)
end

function UtilityAlerts:ScheduleAuraScan(delaySec)
    CancelTimerField(self, "_auraTimer")
    if not IsMasterEnabled() then return end
    local s = GetSettings()
    if (s.utilityBuffGlowEnabled == false and s.utilityBuffShowInPill ~= true)
        or (s.utilityBuffAlertsEnabled == false
            and s.utilityWellFedAlertsEnabled == false
            and s.utilityWeaponEnchantAlertsEnabled == false
            and s.utilityElixirAlertsEnabled == false)
    then
        return
    end
    if not (C_Timer and C_Timer.NewTimer) then return end
    local wait = math.max(0.15, tonumber(delaySec) or 0.35)
    self._auraTimer = C_Timer.NewTimer(wait, function()
        UtilityAlerts._auraTimer = nil
        if not IsMasterEnabled() or IsInCombatNow() then return end
        local st = GetSettings()
        if (st.utilityBuffGlowEnabled == false and st.utilityBuffShowInPill ~= true)
            or (st.utilityBuffAlertsEnabled == false
                and st.utilityWellFedAlertsEnabled == false
                and st.utilityWeaponEnchantAlertsEnabled == false
                and st.utilityElixirAlertsEnabled == false)
        then
            return
        end
        UtilityAlerts:ScanBuffPresets()
        UtilityAlerts:ScanWeaponEnchants()
        UtilityAlerts:ScanElixirs()
        UtilityAlerts:RebuildAlerts(true)
    end)
end

function UtilityAlerts:RebuildAlerts(allowSound)
    local nextList = {}
    local nextById = {}

    if not IsMasterEnabled() then
        self.alerts = {}
        self._alertById = {}
        self._bagQuestHints = { list = {}, byItemID = {}, starterCount = 0, completedCount = 0, abandonedCount = 0, total = 0 }
        self._expiringBuffGlows = { list = {}, bySpellID = {}, byAuraInstanceID = {}, byName = {}, byWeaponSlot = {}, total = 0 }
        self._elixirBarGlows = { list = {}, byItemID = {}, total = 0 }
        self._barElixirs = {}
        self._barElixirsCount = 0
        self._barElixirsScannedOnce = false
        self._barElixirRetries = 0
        self._bagElixirs = {}
        self._bagElixirsCount = 0
        self._bagElixirsScannedOnce = false
        self._bagElixirRetries = 0
        self._seenElixirSpells = {}
        self._seenElixirCount = 0
        self._elixirState = {}
        self._lastKnownGlowIds = {}
        CancelTimerField(self, "_buffTimer")
        CancelTimerField(self, "_craftTimer")
        CancelTimerField(self, "_weaponTimer")
        CancelTimerField(self, "_elixirTimer")
        CancelTimerField(self, "_barElixirScanTimer")
        CancelTimerField(self, "_barElixirRetryTimer")
        CancelTimerField(self, "_bagElixirRetryTimer")
        CancelTimerField(self, "_auraTimer")
        CancelTimerField(self, "_bagTimer")
        CancelTimerField(self, "_coldTipTimer")
        if ns.Theme and ns.Theme.DismissNpcGuideSilently then
            ns.Theme:DismissNpcGuideSilently("utility_buff_glow_intro")
        end
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.Refresh then
            ns.UtilityAlertsHUD:Refresh()
        end
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshBagQuestHints then
            ns.UtilityAlertsHUD:RefreshBagQuestHints()
        end
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshExpiringBuffGlows then
            ns.UtilityAlertsHUD:RefreshExpiringBuffGlows()
        end
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshElixirBarGlows then
            ns.UtilityAlertsHUD:RefreshElixirBarGlows()
        end
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
            ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
        end
        return
    end

    local s = GetSettings()
    local nowMono = (GetTime and GetTime()) or 0
    local nowWall = time()

    -- 1. Low equipment durability (native icon glow by default; pill mirror is opt-in)
    if s.utilityDurabilityAlertsEnabled ~= false and s.utilityDurabilityShowInPill == true and self._lowDurability then
        local d = self._lowDurability
        local isCrit = (d.pct <= 10)
        nextList[#nextList + 1] = {
            id = "durability:" .. tostring(d.pct <= 10 and "crit" or "low"),
            kind = "DURABILITY",
            title = isCrit and string.format(L["Gear almost broken (%d%%)"], d.pct) or string.format(L["Low durability (%d%%)"], d.pct),
            subText = string.format("%s · %s", d.slotLabel or "", L["Visit a repair vendor soon"]),
            icon = d.icon or "Interface\\Icons\\Trade_BlackSmithing",
            color = isCrit and { 0.96, 0.24, 0.24 } or { 0.98, 0.62, 0.20 },
            durPct = d.pct,
            priorityRank = isCrit and PRIORITY_RANK.DURABILITY_CRITICAL or PRIORITY_RANK.DURABILITY_LOW,
            sortTs = d.pct,
        }
    end

    -- 2. Expiring personal buffs (Cozy Sleeping Bag + Well Fed) — icon glow by default, optional pill mirror.
    local showBuffGlow = (s.utilityBuffGlowEnabled ~= false)
    local showBuffInPill = (s.utilityBuffShowInPill == true)
    local glowList = {}
    local glowBySpell = {}
    local glowByInst = {}
    local glowByName = {}
    local glowByWeaponSlot = {}

    local function RegisterExpiringGlow(entry)
        glowList[#glowList + 1] = entry
        if entry.spellID and entry.spellID > 0 then
            glowBySpell[entry.spellID] = entry
        end
        if entry.auraInstanceID and entry.auraInstanceID > 0 then
            glowByInst[entry.auraInstanceID] = entry
        end
        if entry.buffNameLow and entry.buffNameLow ~= "" then
            glowByName[entry.buffNameLow] = entry
        end
        if type(entry.matchNames) == "table" then
            for _, mn in ipairs(entry.matchNames) do
                if mn and mn ~= "" then
                    glowByName[mn] = entry
                end
            end
        end
        if entry.invSlot and (entry.invSlot == 16 or entry.invSlot == 17) then
            glowByWeaponSlot[entry.invSlot] = entry
        end
    end

    local nextBuffWake = nil
    if s.utilityBuffAlertsEnabled ~= false and (showBuffGlow or showBuffInPill) then
        for pKey, st in pairs(self._buffState) do
            if type(st) == "table" and st.expirationTime and st.expirationTime > 0 then
                local warnSec = st.warnSec or GetBuffWarnSeconds(5)
                local rem = st.expirationTime - nowMono
                if rem > warnSec then
                    local tw = rem - warnSec + 0.15
                    if (not nextBuffWake) or tw < nextBuffWake then nextBuffWake = tw end
                end
                local alertId = "buff:" .. tostring(pKey) .. ":" .. tostring(math.floor(st.expirationTime / 30))
                if rem <= warnSec and rem > -600 and (not self._sessionDismissed[alertId]) then
                    local hasItemNow = (not st.preset or not st.preset.requireItemInBags) or (GetBagItemCount(st.itemID) > 0)
                    if hasItemNow then
                        local stacksTxt = (st.applications and st.applications > 0) and (" (" .. tostring(st.applications) .. "x)") or ""
                        local subTxt
                        if rem > 0 then
                            subTxt = string.format(L["Expires in %s · in your bag"], Compat.FormatDurationShort(math.ceil(rem)))
                        else
                            subTxt = L["Expired · ready in your bag"]
                        end
                        local itemCdRem = (not IsInCombatNow() and st.itemID) and GetSafeItemCooldownRemaining(st.itemID) or (st.itemCdRem or 0)
                        if itemCdRem > 5 then
                            subTxt = subTxt .. " · " .. string.format(L["CD %s"], Compat.FormatDurationShort(math.ceil(itemCdRem)))
                        end
                        if showBuffGlow then
                            RegisterExpiringGlow({
                                id = alertId,
                                kind = "BUFF_EXPIRING",
                                isWellFed = false,
                                spellID = st.spellID or (st.preset and st.preset.spellID),
                                auraInstanceID = st.auraInstanceID,
                                index = st.index,
                                buffName = st.buffName or L["Well-Rested"],
                                buffNameLow = LowerSafe(st.buffName),
                                matchNames = st.preset and st.preset.fallbackBuffNames or nil,
                                itemName = st.itemName,
                                itemID = st.itemID,
                                icon = st.icon or GetSafeItemIcon(st.itemID),
                                expirationTime = st.expirationTime,
                                urgent = (rem <= 60),
                            })
                        end
                        if showBuffInPill then
                            nextList[#nextList + 1] = {
                                id = alertId,
                                kind = "BUFF_EXPIRING",
                                title = (st.buffName or L["Well-Rested"]) .. stacksTxt,
                                subText = subTxt,
                                itemName = st.itemName,
                                itemID = st.itemID,
                                icon = st.icon or GetSafeItemIcon(st.itemID),
                                color = (rem <= 60) and { 0.98, 0.36, 0.28 } or { 0.98, 0.72, 0.22 },
                                expirationTime = st.expirationTime,
                                itemCdRem = itemCdRem,
                                priorityRank = PRIORITY_RANK.BUFF_EXPIRING,
                                sortTs = st.expirationTime,
                            }
                        end
                    end
                end
            end
        end
    end

    if s.utilityWellFedAlertsEnabled ~= false and (showBuffGlow or showBuffInPill) and self._wellFedState then
        local wf = self._wellFedState
        local wfWarn = wf.warnSec or 300
        local rem = wf.expirationTime - nowMono
        if rem > wfWarn then
            local tw = rem - wfWarn + 0.15
            if (not nextBuffWake) or tw < nextBuffWake then nextBuffWake = tw end
        end
        local alertId = "wellfed:" .. tostring(math.floor(wf.expirationTime / 30))
        if rem <= wfWarn and rem > -180 and (not self._sessionDismissed[alertId]) then
            if showBuffGlow then
                RegisterExpiringGlow({
                    id = alertId,
                    kind = "BUFF_EXPIRING",
                    isWellFed = true,
                    spellID = wf.spellID,
                    auraInstanceID = wf.auraInstanceID,
                    index = wf.index,
                    buffName = wf.buffName or L["Well Fed"],
                    buffNameLow = LowerSafe(wf.buffName),
                    matchNames = WELL_FED_NAMES,
                    icon = wf.icon or "Interface\\Icons\\Spell_Misc_Food",
                    expirationTime = wf.expirationTime,
                    urgent = (rem <= 60),
                })
            end
            if showBuffInPill then
                local subTxt = (rem > 0)
                    and string.format(L["Expires in %s · eat food"], Compat.FormatDurationShort(math.ceil(rem)))
                    or L["Expired · eat food"]
                nextList[#nextList + 1] = {
                    id = alertId,
                    kind = "BUFF_EXPIRING",
                    isWellFed = true,
                    title = wf.buffName or L["Well Fed"],
                    subText = subTxt,
                    icon = wf.icon or "Interface\\Icons\\Spell_Misc_Food",
                    color = (rem <= 60) and { 0.98, 0.36, 0.28 } or { 0.98, 0.76, 0.28 },
                    expirationTime = wf.expirationTime,
                    priorityRank = PRIORITY_RANK.BUFF_EXPIRING,
                    sortTs = wf.expirationTime,
                }
            end
        end
    end

    CancelTimerField(self, "_buffTimer")
    if nextBuffWake and nextBuffWake > 0 and C_Timer and C_Timer.NewTimer then
        self._buffTimer = C_Timer.NewTimer(math.max(0.5, nextBuffWake), function()
            UtilityAlerts._buffTimer = nil
            if not IsMasterEnabled() then return end
            UtilityAlerts:RebuildAlerts(true)
        end)
    end

    -- 3. Temporary weapon enchants (oils, sharpening/weightstones, poisons, imbues) — icon glow by default, optional pill mirror.
    local nextWeaponWake = nil
    if s.utilityWeaponEnchantAlertsEnabled ~= false and (showBuffGlow or showBuffInPill) then
        for _, slotKey in ipairs({ "mh", "oh" }) do
            local we = self._weaponEnchantState[slotKey]
            if type(we) == "table" and we.expirationTime then
                local weWarn = we.warnSec or 300
                local rem = we.expirationTime - nowMono
                if rem > weWarn then
                    local tw = rem - weWarn + 0.15
                    if (not nextWeaponWake) or tw < nextWeaponWake then nextWeaponWake = tw end
                end
                local alertId = "wenc:" .. slotKey .. ":" .. tostring(math.floor(we.expirationTime / 30))
                if rem <= weWarn and rem > -120 and (not self._sessionDismissed[alertId]) then
                    if showBuffGlow then
                        RegisterExpiringGlow({
                            id = alertId,
                            kind = "WEAPON_ENCHANT",
                            isWeaponEnchant = true,
                            invSlot = we.invSlot,
                            buffName = string.format(L["Weapon Enchant (%s)"], we.slotLabel or ""),
                            icon = we.icon or "Interface\\Icons\\INV_Stone_SharpeningStone_05",
                            expirationTime = we.expirationTime,
                            urgent = (rem <= 60),
                        })
                    end
                    if showBuffInPill then
                        local subTxt = (rem > 0)
                            and string.format(L["Expires in %s · reapply on weapon"], Compat.FormatDurationShort(math.ceil(rem)))
                            or L["Expired · reapply on weapon"]
                        nextList[#nextList + 1] = {
                            id = alertId,
                            kind = "WEAPON_ENCHANT",
                            title = string.format(L["Weapon Enchant (%s)"], we.slotLabel or ""),
                            subText = subTxt,
                            icon = we.icon or "Interface\\Icons\\INV_Stone_SharpeningStone_05",
                            color = (rem <= 60) and { 0.98, 0.36, 0.28 } or { 0.66, 0.56, 0.98 },
                            expirationTime = we.expirationTime,
                            priorityRank = PRIORITY_RANK.WEAPON_ENCHANT,
                            sortTs = we.expirationTime,
                        }
                    end
                end
            end
        end
    end

    CancelTimerField(self, "_weaponTimer")
    if nextWeaponWake and nextWeaponWake > 0 and C_Timer and C_Timer.NewTimer then
        self._weaponTimer = C_Timer.NewTimer(math.max(0.5, nextWeaponWake), function()
            UtilityAlerts._weaponTimer = nil
            if not IsMasterEnabled() or GetSettings().utilityWeaponEnchantAlertsEnabled == false then return end
            UtilityAlerts:RebuildAlerts(true)
        end)
    end

    -- 3b. Elixirs & Flasks: <= 2m warning on BuffFrame icon + action bar glow while expiring or for 5m after expiry.
    local elixirList = {}
    local elixirByItem = {}
    local nextElixirWake = nil
    if s.utilityElixirAlertsEnabled == false then
        CancelTimerField(self, "_elixirTimer")
        CancelTimerField(self, "_barElixirScanTimer")
        CancelTimerField(self, "_barElixirRetryTimer")
        CancelTimerField(self, "_bagElixirRetryTimer")
        if next(self._elixirState or {}) ~= nil then self._elixirState = {} end
        if next(self._barElixirs or {}) ~= nil then
            self._barElixirs = {}
            self._barElixirsCount = 0
            self._barElixirsScannedOnce = false
            self._barElixirRetries = 0
        end
        if next(self._bagElixirs or {}) ~= nil then
            self._bagElixirs = {}
            self._bagElixirsCount = 0
            self._bagElixirsScannedOnce = false
            self._bagElixirRetries = 0
        end
        if next(self._seenElixirSpells or {}) ~= nil then
            self._seenElixirSpells = {}
            self._seenElixirCount = 0
        end
    else
        local barMap = self._barElixirs or {}
        for k, st in pairs(self._elixirState or {}) do
            if type(st) == "table" then
                if st.expirationTime and st.expirationTime > 0 then
                    local rem = st.expirationTime - nowMono
                    if rem > ELIXIR_WARN_SEC then
                        local tw = rem - ELIXIR_WARN_SEC + 0.15
                        if (not nextElixirWake) or tw < nextElixirWake then
                            nextElixirWake = tw
                        end
                    elseif rem > 0 then
                        local alertId = "elixir:" .. tostring(k) .. ":" .. tostring(math.floor(st.expirationTime / 30))
                        if showBuffGlow and (not self._sessionDismissed[alertId]) then
                            RegisterExpiringGlow({
                                id = alertId,
                                kind = "ELIXIR_EXPIRING",
                                isElixir = true,
                                spellID = st.spellID,
                                auraInstanceID = st.auraInstanceID,
                                index = st.index,
                                buffName = st.buffName or st.itemName or L["Elixir"],
                                buffNameLow = st.buffNameLow,
                                itemID = st.itemID,
                                icon = st.icon or "Interface\\Icons\\INV_Potion_32",
                                expirationTime = st.expirationTime,
                                urgent = (rem <= 60),
                            })
                        end
                        if st.itemID and barMap[st.itemID] and (not self._sessionDismissed[alertId]) then
                            local bRec = {
                                id = alertId,
                                itemID = st.itemID,
                                name = st.itemName or st.buffName or L["Elixir"],
                                expirationTime = st.expirationTime,
                                isExpired = false,
                                urgent = (rem <= 60),
                            }
                            elixirList[#elixirList + 1] = bRec
                            elixirByItem[st.itemID] = bRec
                        end
                        if (not nextElixirWake) or (rem + 0.2) < nextElixirWake then
                            nextElixirWake = rem + 0.2
                        end
                    elseif rem <= 0 and st.seenActive then
                        st.expiredAt = st.expiredAt or st.expirationTime
                        st.expiredBucket = st.expiredBucket or math.floor((st.expiredAt or nowMono) / 15)
                        st.expirationTime = nil
                    end
                end
                if st.expiredAt then
                    local age = nowMono - st.expiredAt
                    if age >= ELIXIR_EXPIRED_SHOW_SEC then
                        self._elixirState[k] = nil
                    elseif st.itemID and barMap[st.itemID] then
                        local expId = "elixir_exp:" .. tostring(st.itemID) .. ":" .. tostring(st.expiredBucket or 0)
                        local bRec = {
                            id = expId,
                            itemID = st.itemID,
                            name = st.itemName or st.buffName or L["Elixir"],
                            expiredAt = st.expiredAt,
                            expiresShowAt = st.expiredAt + ELIXIR_EXPIRED_SHOW_SEC,
                            isExpired = true,
                            urgent = true,
                        }
                        elixirList[#elixirList + 1] = bRec
                        elixirByItem[st.itemID] = bRec
                        local expRem = ELIXIR_EXPIRED_SHOW_SEC - age + 0.2
                        if (not nextElixirWake) or expRem < nextElixirWake then
                            nextElixirWake = expRem
                        end
                    end
                end
            end
        end
    end
    self._elixirBarGlows = {
        list = elixirList,
        byItemID = elixirByItem,
        total = #elixirList,
    }
    CancelTimerField(self, "_elixirTimer")
    if nextElixirWake and nextElixirWake > 0 and C_Timer and C_Timer.NewTimer then
        self._elixirTimer = C_Timer.NewTimer(math.max(0.5, nextElixirWake), function()
            UtilityAlerts._elixirTimer = nil
            if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then return end
            UtilityAlerts:RebuildAlerts(true)
        end)
    end

    self._expiringBuffGlows = {
        list = glowList,
        bySpellID = glowBySpell,
        byAuraInstanceID = glowByInst,
        byName = glowByName,
        byWeaponSlot = glowByWeaponSlot,
        total = #glowList,
    }

    -- 4. Almost-full / full normal bags (+ cheapest gray junk item to discard; native backpack glow by default, pill mirror opt-in)
    if s.utilityBagSpaceAlertsEnabled ~= false and s.utilityBagSpaceShowInPill == true and self._lowBagSpace then
        local bs = self._lowBagSpace
        local bsId = "bagspace:" .. tostring(bs.forcedByError and "fullerr" or bs.free)
        if not self._sessionDismissed[bsId] then
            local isFull = (bs.free <= 0) or (bs.forcedByError == true)
            local junk = (s.utilityBagSpaceShowJunk ~= false) and self._cheapestJunk or nil
            local junkCandidates = (s.utilityBagSpaceShowJunk ~= false) and self._junkCandidates or {}
            local subTxt
            if junk then
                local shortNm = (Compat and Compat.TruncateUtf8) and Compat.TruncateUtf8(junk.name or "?", 20) or tostring(junk.name or "?")
                if junk.totalValue ~= nil then
                    local valStr = (junk.totalValue == 0) and L["0c"] or (Compat and Compat.FormatMoney and Compat.FormatMoney(junk.totalValue) or (tostring(junk.totalValue) .. "c"))
                    subTxt = string.format(L["Trash: %s (%s)"], shortNm, valStr)
                else
                    subTxt = string.format(L["Trash: %s"], shortNm)
                end
            else
                subTxt = L["Normal bags only · sell or bank"]
            end
            nextList[#nextList + 1] = {
                id = bsId,
                kind = "BAG_SPACE",
                title = isFull and L["Bags full!"] or string.format(L["Bags almost full (%d free)"], bs.free),
                subText = subTxt,
                icon = (junk and junk.icon) or "Interface\\Icons\\INV_Misc_Bag_08",
                color = isFull and { 0.96, 0.24, 0.24 } or { 0.98, 0.66, 0.24 },
                junk = junk,
                junkList = junkCandidates,
                priorityRank = PRIORITY_RANK.BAG_SPACE,
                sortTs = isFull and -1 or bs.free,
            }
        end
    end

    -- 5. Ready (or soon-ready) profession & item crafting cooldowns
    local craftAlerts, nextCraftWake = CollectCraftCooldownAlerts(nowWall, GetCraftEarlyWarnSeconds())
    local readyCraftMap = {}
    for _, item in ipairs(craftAlerts) do
        if not self._sessionDismissed[item.id] then
            nextList[#nextList + 1] = item
            if item.isReady and item.isCurrentChar and item.itemID then
                readyCraftMap[item.itemID] = item
            end
        end
    end
    self._readyCraftItemMap = readyCraftMap
    self:ScheduleNextCraftTimer(nextCraftWake)

    -- Build direct bag quest-hint snapshot (used by non-Chromie bag overlays & backpack badge).
    local hintList = {}
    local hintByItem = {}
    local starterCnt, completedCnt, abandonedCnt = 0, 0, 0
    local showInPill = (s.utilityBagQuestHintsShowInPill == true)
    if s.utilityQuestStarterAlertsEnabled ~= false then
        for _, qStart in ipairs(self._questStarterItems or {}) do
            local entry = {
                itemID = qStart.itemID,
                questID = qStart.questID,
                bag = qStart.bag,
                slot = qStart.slot,
                name = qStart.name or ("Item #" .. tostring(qStart.itemID)),
                icon = qStart.icon or GetSafeItemIcon(qStart.itemID),
                status = "starter",
            }
            hintList[#hintList + 1] = entry
            if qStart.itemID then hintByItem[qStart.itemID] = entry end
            starterCnt = starterCnt + 1
        end
    end
    if s.utilityQuestItemAlertsEnabled ~= false then
        for _, qItem in ipairs(self._orphanItems or {}) do
            local st = (qItem.status == "completed") and "completed" or "abandoned"
            local entry = {
                itemID = qItem.itemID,
                questID = qItem.questID,
                bag = qItem.bag,
                slot = qItem.slot,
                name = qItem.name or ("Item #" .. tostring(qItem.itemID)),
                icon = qItem.icon or GetSafeItemIcon(qItem.itemID),
                status = st,
            }
            hintList[#hintList + 1] = entry
            if qItem.itemID then hintByItem[qItem.itemID] = entry end
            if st == "completed" then
                completedCnt = completedCnt + 1
            else
                abandonedCnt = abandonedCnt + 1
            end
        end
    end
    self._bagQuestHints = {
        list = hintList,
        byItemID = hintByItem,
        starterCount = starterCnt,
        completedCount = completedCnt,
        abandonedCount = abandonedCnt,
        total = #hintList,
    }

    -- 6. Forgotten quest-starting items in bags (pill mirror is optional; default is direct bag markers)
    if showInPill and s.utilityQuestStarterAlertsEnabled ~= false then
        for _, qStart in ipairs(self._questStarterItems or {}) do
            local qsId = "qstart:" .. tostring(qStart.itemID) .. ":" .. tostring(qStart.questID)
            if not self._sessionDismissed[qsId] then
                local bagLbl = (qStart.bag == 0) and L["Backpack"] or string.format(L["Bag %d"], qStart.bag)
                nextList[#nextList + 1] = {
                    id = qsId,
                    kind = "QUEST_STARTER",
                    title = qStart.name or ("Item #" .. tostring(qStart.itemID)),
                    subText = string.format("%s · %s, %s", L["Starts a quest"], bagLbl, string.format(L["Slot %d"], qStart.slot or 0)),
                    itemID = qStart.itemID,
                    questID = qStart.questID,
                    bag = qStart.bag,
                    slot = qStart.slot,
                    icon = qStart.icon or GetSafeItemIcon(qStart.itemID),
                    color = { 0.35, 0.78, 1.00 },
                    priorityRank = PRIORITY_RANK.QUEST_STARTER,
                    sortTs = qStart.itemID,
                }
            end
        end
    end

    -- 7. Leftover / orphan quest items in bags (pill mirror is optional; default is direct bag markers)
    if showInPill and s.utilityQuestItemAlertsEnabled ~= false then
        for _, qItem in ipairs(self._orphanItems or {}) do
            local qId = "qitem:" .. tostring(qItem.itemID) .. ":" .. tostring(qItem.questID)
            if not self._sessionDismissed[qId] then
                local statusLbl = (qItem.status == "completed") and L["Quest completed"] or L["Quest abandoned/failed"]
                local bagLbl = (qItem.bag == 0) and L["Backpack"] or string.format(L["Bag %d"], qItem.bag)
                nextList[#nextList + 1] = {
                    id = qId,
                    kind = "QUEST_ITEM",
                    title = qItem.name or ("Item #" .. tostring(qItem.itemID)),
                    subText = string.format("%s · %s, %s", statusLbl, bagLbl, string.format(L["Slot %d"], qItem.slot or 0)),
                    itemID = qItem.itemID,
                    questID = qItem.questID,
                    bag = qItem.bag,
                    slot = qItem.slot,
                    icon = qItem.icon or GetSafeItemIcon(qItem.itemID),
                    color = (qItem.status == "completed") and { 0.98, 0.56, 0.24 } or { 0.96, 0.42, 0.36 },
                    priorityRank = PRIORITY_RANK.QUEST_ITEM,
                    sortTs = qItem.itemID,
                }
            end
        end
    end

    table.sort(nextList, function(a, b)
        local ra, rb = (a.priorityRank or 99), (b.priorityRank or 99)
        if ra ~= rb then return ra < rb end
        local ta, tb = (a.sortTs or 0), (b.sortTs or 0)
        if ta ~= tb then return ta < tb end
        return tostring(a.id or "") < tostring(b.id or "")
    end)

    local hasNew = false
    local newKind = nil
    for _, item in ipairs(nextList) do
        nextById[item.id] = item
        if not self._lastKnownAlertIds[item.id] then
            hasNew = true
            newKind = newKind or item.kind
        end
    end
    self._lastKnownAlertIds = {}
    for _, item in ipairs(nextList) do
        self._lastKnownAlertIds[item.id] = true
    end

    local hasNewGlow = false
    local newGlowKind = nil
    for _, gItem in ipairs(glowList) do
        if gItem.id and not self._lastKnownGlowIds[gItem.id] then
            hasNewGlow = true
            newGlowKind = newGlowKind or gItem.kind
        end
    end
    self._lastKnownGlowIds = {}
    for _, gItem in ipairs(glowList) do
        if gItem.id then
            self._lastKnownGlowIds[gItem.id] = true
        end
    end

    self.alerts = nextList
    self._alertById = nextById

    if allowSound then
        if hasNew and newKind then
            PlayUtilityChime(newKind)
        elseif hasNewGlow and newGlowKind then
            PlayUtilityChime(newGlowKind)
        end
    end
    local hasQuestStarter = false
    for _, item in ipairs(nextList) do
        if item.kind == "QUEST_STARTER" then
            hasQuestStarter = true
            break
        end
    end
    if (not hasQuestStarter) and ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("utility_cat_QUEST_STARTER")
    end
    if (#glowList == 0) and ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("utility_buff_glow_intro")
    end
    if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.Refresh then
        ns.UtilityAlertsHUD:Refresh()
    end
    if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshBagQuestHints then
        ns.UtilityAlertsHUD:RefreshBagQuestHints()
    end
    if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshExpiringBuffGlows then
        ns.UtilityAlertsHUD:RefreshExpiringBuffGlows()
    end
    if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshElixirBarGlows then
        ns.UtilityAlertsHUD:RefreshElixirBarGlows()
    end
    if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
        ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
    end
end

function UtilityAlerts:GetLowDurability()
    if not IsMasterEnabled() then return nil end
    local s = GetSettings()
    if s.utilityDurabilityAlertsEnabled == false or s.utilityDurabilityGlowEnabled == false then
        return nil
    end
    return self._lowDurability
end

function UtilityAlerts:GetLowBagSpace()
    if not IsMasterEnabled() then return nil end
    local s = GetSettings()
    if s.utilityBagSpaceAlertsEnabled == false or s.utilityBagSpaceGlowEnabled == false then
        return nil
    end
    local bs = self._lowBagSpace
    if not bs then return nil end
    local bsId = "bagspace:" .. tostring(bs.forcedByError and "fullerr" or bs.free)
    if self._sessionDismissed[bsId] then
        return nil
    end
    return bs, bsId
end

function UtilityAlerts:GetReadyCraftItemMap()
    if not IsMasterEnabled() then return nil end
    local s = GetSettings()
    if s.utilityCraftAlertsEnabled == false or s.utilityCraftBagGlowEnabled == false then
        return nil
    end
    return self._readyCraftItemMap
end

function UtilityAlerts:GetExpiringBuffGlows()
    if type(self._expiringBuffGlows) ~= "table" then
        self._expiringBuffGlows = { list = {}, bySpellID = {}, byAuraInstanceID = {}, byName = {}, byWeaponSlot = {}, total = 0 }
    end
    return self._expiringBuffGlows
end

function UtilityAlerts:GetBagQuestHints()
    if type(self._bagQuestHints) ~= "table" then
        self._bagQuestHints = { list = {}, byItemID = {}, starterCount = 0, completedCount = 0, abandonedCount = 0, total = 0 }
    end
    return self._bagQuestHints
end

function UtilityAlerts:GetAlerts()
    return self.alerts or {}
end

function UtilityAlerts:GetReadyCraftCount()
    local n = 0
    for _, it in ipairs(self.alerts or {}) do
        if it.kind == "CRAFT_CD" then
            n = n + 1
        end
    end
    return n
end

function UtilityAlerts:DismissAlert(alertId)
    if not alertId then return end
    local item = self._alertById[alertId]
    local isDur = (item and item.kind == "DURABILITY") or (type(alertId) == "string" and alertId:sub(1, 11) == "durability:")
    if not isDur then
        self._sessionDismissed[alertId] = true
    end
    if (item and item.kind == "CRAFT_CD" and item.dedupKey) or (type(alertId) == "string" and alertId:sub(1, 6) == "craft:") then
        local dk = (item and item.dedupKey) or alertId:sub(7)
        local bucket = EnsureSavedBucket()
        if bucket and dk and dk ~= "" then
            bucket.dismissedCraft[dk] = time()
        end
    elseif isDur then
        local pct = (item and item.durPct) or (self._lowDurability and self._lowDurability.pct) or 25
        self._snoozedDurabilityPct = pct
        self._lowDurability = nil
    end
    self:RebuildAlerts(false)
end

function UtilityAlerts:DismissAllCraftAlerts()
    local bucket = EnsureSavedBucket()
    local nowWall = time()
    for _, item in ipairs(self.alerts or {}) do
        if item.kind == "CRAFT_CD" then
            self._sessionDismissed[item.id] = true
            if bucket and item.dedupKey then
                bucket.dismissedCraft[item.dedupKey] = nowWall
            end
        end
    end
    self:RebuildAlerts(false)
end

function UtilityAlerts:IgnoreQuestItem(itemID)
    local id = Safe.Number(itemID)
    if not id or id <= 0 then return false end
    local bucket = EnsureSavedBucket()
    if not bucket then return false end
    bucket.ignoredQuestItems[id] = true
    local keptOrphan = {}
    for _, q in ipairs(self._orphanItems or {}) do
        if q.itemID ~= id then keptOrphan[#keptOrphan + 1] = q end
    end
    self._orphanItems = keptOrphan
    local keptStarter = {}
    for _, q in ipairs(self._questStarterItems or {}) do
        if q.itemID ~= id then keptStarter[#keptStarter + 1] = q end
    end
    self._questStarterItems = keptStarter
    local itemName = GetSafeItemName(id)
    local cfgLink = (ns.BuildSettingsLink and ns:BuildSettingsLink("radar", "utilityAlerts", L["Settings"])) or L["Settings"]
    ns:Print("%s %s", string.format(L["%s ignored from quest-item alerts."], itemName), cfgLink)
    self:RebuildAlerts(false)
    return true
end

function UtilityAlerts:GetIgnoredQuestItemsCount()
    local bucket = EnsureSavedBucket()
    if not bucket then return 0 end
    local n = 0
    for _ in pairs(bucket.ignoredQuestItems) do
        n = n + 1
    end
    return n
end

function UtilityAlerts:ResetIgnoredQuestItems()
    local bucket = EnsureSavedBucket()
    if not bucket then return end
    bucket.ignoredQuestItems = {}
    self._sessionDismissed = {}
    self._starterCache = {}
    self._questCompletedCache = {}
    self._questCompletedCacheCount = 0
    if not IsInCombatNow() then
        self:ScanOrphanQuestItems()
    end
    self:RebuildAlerts(false)
end

function UtilityAlerts:RefreshCraftCooldowns()
    if not IsMasterEnabled() then return end
    self:ScanItemCraftCooldowns()
    self:RebuildAlerts(true)
end

function UtilityAlerts:RefreshNow(allowSound)
    if not IsMasterEnabled() then
        self:RebuildAlerts(false)
        return
    end
    self:ScanDurability()
    if not IsInCombatNow() then
        self:ScanItemCraftCooldowns()
        self:ScanBuffPresets()
        self:ScanWeaponEnchants()
        self:ScanActionBarElixirs()
        self:ScanBagElixirs()
        self:ScanElixirs()
        self:ScanBagSpace()
        self:ScanOrphanQuestItems()
    end
    self:RebuildAlerts(allowSound == true)
end

function UtilityAlerts:Init()
    if self.initialized then return end
    self.initialized = true
    EnsureSavedBucket()
    EnsureCharUtilityBucket()
    PruneDismissedCraft()
    self._loginMono = (GetTime and GetTime()) or 0

    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        self._loginMono = (GetTime and GetTime()) or 0
        self._pendingDetailItem = nil
        self._coldTipRetries = 0
        self._questCompletedCache = {}
        self._questCompletedCacheCount = 0
        self:ScheduleBarElixirScan(1.5)
        self:ScheduleBagScan(2.5)
    end)

    ns.RegisterEvent(self, "ACTIONBAR_SLOT_CHANGED", function()
        if not IsMasterEnabled() or GetSettings().utilityElixirAlertsEnabled == false then return end
        self:ScheduleBarElixirScan(0.4)
    end)

    if not self._playerUnitFrame then
        local uf = CreateFrame("Frame")
        if uf.RegisterUnitEvent then
            uf:RegisterUnitEvent("UNIT_AURA", "player")
            uf:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
        else
            uf:RegisterEvent("UNIT_AURA")
            uf:RegisterEvent("UNIT_INVENTORY_CHANGED")
        end
        uf:SetScript("OnEvent", function(_, eventName, unit)
            if unit ~= "player" then return end
            if not IsMasterEnabled() or IsInCombatNow() then return end
            if eventName == "UNIT_AURA" then
                UtilityAlerts:ScheduleAuraScan(0.35)
            elseif eventName == "UNIT_INVENTORY_CHANGED" then
                UtilityAlerts:ScanWeaponEnchants()
                UtilityAlerts:ScanDurability()
                UtilityAlerts:RebuildAlerts(true)
            end
        end)
        self._playerUnitFrame = uf
    end

    ns.RegisterEvent(self, "BAG_UPDATE_COOLDOWN", function()
        if not IsMasterEnabled() or IsInCombatNow() then return end
        local s = GetSettings()
        local wantBuffCd = (s.utilityBuffAlertsEnabled ~= false)
            and ((s.utilityBuffGlowEnabled ~= false) or (s.utilityBuffShowInPill == true))
        if s.utilityCraftAlertsEnabled == false and not wantBuffCd then
            return
        end
        self:ScheduleBagScan(BAG_SCAN_DEBOUNCE_SEC, true)
    end)

    ns.RegisterEvent(self, "UPDATE_INVENTORY_DURABILITY", function()
        if not IsMasterEnabled() then return end
        self:ScanDurability()
        self:RebuildAlerts(true)
    end)

    ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", function()
        if not IsMasterEnabled() then return end
        self._coldTipRetries = 0
        self:ScheduleBagScan(BAG_SCAN_DEBOUNCE_SEC)
    end)

    ns.RegisterEvent(self, "QUEST_DETAIL", function(_, _, questStartItemID)
        if not IsMasterEnabled() then return end
        local s = GetSettings()
        if s.utilityQuestStarterAlertsEnabled == false and s.utilityQuestItemAlertsEnabled == false then
            return
        end
        local startId = Safe.Number(questStartItemID)
        if startId and startId > 0 then
            local dqId = nil
            if _G.GetQuestID then
                dqId = Safe.Number(Safe.Call(_G.GetQuestID))
            end
            self._pendingDetailItem = {
                itemID = startId,
                questID = (dqId and dqId > 0) and dqId or nil,
                at = (GetTime and GetTime()) or 0,
                closedAt = nil,
            }
        else
            self._pendingDetailItem = nil
        end
    end)

    ns.RegisterEvent(self, "QUEST_FINISHED", function()
        if not IsMasterEnabled() then return end
        if self._pendingDetailItem and not self._pendingDetailItem.closedAt then
            self._pendingDetailItem.closedAt = (GetTime and GetTime()) or 0
        end
    end)

    ns.RegisterEvent(self, "QUEST_ACCEPTED", function(_, _, arg1, arg2)
        if not IsMasterEnabled() then return end
        local s = GetSettings()
        if s.utilityQuestStarterAlertsEnabled == false and s.utilityQuestItemAlertsEnabled == false then
            return
        end
        local a1 = Safe.Number(arg1)
        local a2 = Safe.Number(arg2)
        local qid = (a2 and a2 > 0) and a2 or a1
        local nowMono = (GetTime and GetTime()) or 0
        local acceptedItemId = nil
        local det = self._pendingDetailItem
        if det and det.itemID and det.itemID > 0 then
            local withinOpen = (not det.closedAt and (nowMono - (det.at or 0)) <= 900)
                or (det.closedAt and (nowMono - det.closedAt) <= 3.0)
            local qMatches = (not det.questID) or (qid and qid > 0 and det.questID == qid)
            if withinOpen and qMatches then
                acceptedItemId = det.itemID
                self._pendingDetailItem = nil
            elseif not withinOpen then
                self._pendingDetailItem = nil
            end
        end
        if qid and qid > 0 then
            self._recentlyAccepted[qid] = nowMono
            self._recentlyRemoved[qid] = nil
            self._recentlyTurnedIn[qid] = nil
            self._questCompletedCache[qid] = nil
            if acceptedItemId then
                RecordAcceptedItemQuest(acceptedItemId, qid)
                self._starterCache[acceptedItemId] = nil
            end
        end
        local changed = false
        local keptStarter = {}
        for _, q in ipairs(self._questStarterItems or {}) do
            local matchQ = (qid and qid > 0 and q.questID == qid)
            local matchI = (acceptedItemId and q.itemID == acceptedItemId)
            if matchQ or matchI then
                if q.itemID then self._starterCache[q.itemID] = nil end
                changed = true
            else
                keptStarter[#keptStarter + 1] = q
            end
        end
        self._questStarterItems = keptStarter
        local keptOrphan = {}
        for _, q in ipairs(self._orphanItems or {}) do
            local matchQ = (qid and qid > 0 and q.questID == qid)
            local matchI = (acceptedItemId and q.itemID == acceptedItemId)
            if matchQ or matchI then
                if q.itemID then self._starterCache[q.itemID] = nil end
                changed = true
            else
                keptOrphan[#keptOrphan + 1] = q
            end
        end
        self._orphanItems = keptOrphan
        self._coldTipRetries = 0
        if changed then
            self:RebuildAlerts(false)
        end
        if not IsInCombatNow() then
            self:ScheduleBagScan(1.0)
        end
    end)

    ns.RegisterEvent(self, "QUEST_TURNED_IN", function(_, _, questID)
        if not IsMasterEnabled() then return end
        local qid = Safe.Number(questID)
        if qid and qid > 0 then
            self._recentlyAccepted[qid] = nil
            self._questCompletedCache[qid] = nil
            ClearAcceptedItemMappingsForQuest(qid)
            self._recentlyTurnedIn[qid] = (GetTime and GetTime()) or 0
        end
        self._pendingDetailItem = nil
        self._coldTipRetries = 0
        self:ScheduleBagScan(2.5)
    end)

    ns.RegisterEvent(self, "QUEST_REMOVED", function(_, _, questID)
        if not IsMasterEnabled() then return end
        local qid = Safe.Number(questID)
        if qid and qid > 0 then
            self._recentlyAccepted[qid] = nil
            self._questCompletedCache[qid] = nil
            ClearAcceptedItemMappingsForQuest(qid)
            self._recentlyRemoved[qid] = (GetTime and GetTime()) or 0
        end
        self._coldTipRetries = 0
        self:ScheduleBagScan(2.5)
    end)

    ns.RegisterEvent(self, "QUEST_LOG_UPDATE", function()
        self._questLogLoadedOnce = true
        if not IsMasterEnabled() then return end
        self._coldTipRetries = 0
        self:ScheduleBagScan(BAG_SCAN_DEBOUNCE_SEC)
    end)

    ns.RegisterEvent(self, "UI_ERROR_MESSAGE", function(_, _, errorType, message)
        if not IsMasterEnabled() or GetSettings().utilityBagSpaceAlertsEnabled == false then
            return
        end
        local errType = Safe.Number(errorType)
        local msg = Safe.String(message)
        local matched = (errType ~= nil and _G.LE_GAME_ERR_INV_FULL ~= nil and errType == _G.LE_GAME_ERR_INV_FULL)
            or (msg ~= nil and _G.ERR_INV_FULL ~= nil and msg == _G.ERR_INV_FULL)
        if (not matched) and msg and msg ~= "" then
            local low = LowerSafe(msg)
            if low:find("inventory is full", 1, true)
                or low:find("inventário está cheio", 1, true)
                or low:find("inventario está lleno", 1, true)
                or low:find("mochila cheia", 1, true)
                or low:find("bolsas llenas", 1, true)
            then
                matched = true
            end
        end
        if not matched then return end
        local nowMono = (GetTime and GetTime()) or 0
        if (nowMono - (self._lastInvFullAt or 0)) < 1.5 then
            return
        end
        self._lastInvFullAt = nowMono
        self._invFullForced = true
        for k in pairs(self._sessionDismissed) do
            if type(k) == "string" and k:sub(1, 9) == "bagspace:" then
                self._sessionDismissed[k] = nil
            end
        end
        if IsInCombatNow() then
            self._pendingInvFull = true
            return
        end
        self:ScanBagSpace()
        self:RebuildAlerts(true)
    end)

    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        if not IsMasterEnabled() then return end
        local hadInvFull = (self._pendingInvFull == true)
        self._pendingInvFull = false
        self:ScanDurability()
        self:ScanBuffPresets()
        self:ScanWeaponEnchants()
        self:ScanElixirs()
        if hadInvFull then
            self:ScanBagSpace()
        end
        self:RebuildAlerts(false)
        -- Defer heavy bag/tooltip scans slightly after combat end to avoid frame spikes on every mob kill.
        self:ScheduleBagScan(hadInvFull and 1.2 or 0.8)
    end)

    if ns.On then
        ns:On("ALTS_UPDATED", function()
            if IsMasterEnabled() then
                self:RebuildAlerts(true)
            end
        end)
        ns:On("SETTINGS_UPDATED", function()
            if not IsMasterEnabled() then
                self._wasMasterDisabled = true
                self:RebuildAlerts(false)
            elseif self._wasMasterDisabled then
                self._wasMasterDisabled = nil
                self:RefreshNow(false)
            end
        end)
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(4.0, function()
            if UtilityAlerts._lastLoginCraftReadyCheckDone then return end
            UtilityAlerts._lastLoginCraftReadyCheckDone = true
            UtilityAlerts:RefreshNow(true)
        end)
    end
end

function UtilityAlerts:TrimRuntimeCaches(hardTrim)
    local qcLim = hardTrim and 1 or 60
    if type(self._questCompletedCache) == "table" and ((self._questCompletedCacheCount or 0) > qcLim or next(self._questCompletedCache) == nil) then
        self._questCompletedCache = {}
        self._questCompletedCacheCount = 0
    end
    local stLim = hardTrim and 20 or 100
    if type(self._starterCache) == "table" then
        local sc = 0
        for _ in pairs(self._starterCache) do
            sc = sc + 1
            if sc > stLim then
                self._starterCache = {}
                break
            end
        end
        if sc == 0 then
            self._starterCache = {}
        end
    end
    local spLim = hardTrim and 1 or 120
    if type(self._sellPriceCache) == "table" and ((self._sellPriceCacheCount or 0) > spLim or next(self._sellPriceCache) == nil) then
        self._sellPriceCache = {}
        self._sellPriceCacheCount = 0
    end
    if type(self._sessionDismissed) == "table" and next(self._sessionDismissed) == nil then
        self._sessionDismissed = {}
    end
    local nowMono = (GetTime and GetTime()) or 0
    if type(self._recentlyTurnedIn) == "table" then
        for qid, ts in pairs(self._recentlyTurnedIn) do
            if (nowMono - (tonumber(ts) or 0)) > 600 then self._recentlyTurnedIn[qid] = nil end
        end
        if next(self._recentlyTurnedIn) == nil then self._recentlyTurnedIn = {} end
    end
    if type(self._recentlyRemoved) == "table" then
        for qid, ts in pairs(self._recentlyRemoved) do
            if (nowMono - (tonumber(ts) or 0)) > 600 then self._recentlyRemoved[qid] = nil end
        end
        if next(self._recentlyRemoved) == nil then self._recentlyRemoved = {} end
    end
    if type(self._recentlyAccepted) == "table" then
        for qid, ts in pairs(self._recentlyAccepted) do
            if (nowMono - (tonumber(ts) or 0)) > 600 then self._recentlyAccepted[qid] = nil end
        end
        if next(self._recentlyAccepted) == nil then self._recentlyAccepted = {} end
    end
    if type(self._seenElixirSpells) == "table" and ((hardTrim and (self._seenElixirCount or 0) > 24) or (self._seenElixirCount or 0) > MAX_SEEN_ELIXIR_SPELLS) then
        self._seenElixirSpells = {}
        self._seenElixirCount = 0
    end
    if type(self._elixirState) == "table" then
        for k, st in pairs(self._elixirState) do
            if type(st) ~= "table" or (st.expiredAt and (nowMono - st.expiredAt) >= ELIXIR_EXPIRED_SHOW_SEC) then
                self._elixirState[k] = nil
            end
        end
        if next(self._elixirState) == nil then self._elixirState = {} end
    end
end

ns.UtilityAlerts = UtilityAlerts
table.insert(ns.modules, UtilityAlerts)
