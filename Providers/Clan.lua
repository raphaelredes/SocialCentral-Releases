local _, ns = ...

local L = ns.L
local Safe = ns.Safe
local Compat = ns.Compat
local Store = ns.Store

-- Clan Hub & DBM-style Peer Version Check provider.
-- Features:
--   1. Shared Clan Status Tags (opt-in GUILD addon messaging, strictly rate-limited).
--   2. Guild Event Calls & Dungeon/Raid Signups (opt-in GUILD addon messaging).
--   3. Passive rate-limited Peer Version Detection (VH/VR on GUILD/group, toggleable).
-- Every outgoing message respects InCombatLockdown(), InChatMessagingLockdown(),
-- AreOutgoingAddonChatMessagesRestricted(), MAX_PAYLOAD_BYTES, and throttle circuit-breakers.
local Clan = {
    PREFIX = "SCentral1",
    MIN_SEND_INTERVAL = 5,
    VERSION_MIN_INTERVAL = 60,
    MAX_PAYLOAD_BYTES = 240,
    MAX_EXTERNAL_LFG = 25,
    MAX_GLOBAL_CHAT_LFG = 25,
    MAX_ROSTER_HISTORY = 60,
    MAX_PASSIVE_PROFS = 50,
    PASSIVE_PROF_TTL = 1800,
    lastSyncSentAt = 0,
    lastAlfgSentAt = 0,
    lastAlfgRelayAt = 0,
    lastAlmRelayAt = 0,
    lastVersionSentAt = 0,
    lastReqReplyAt = 0,
    lastIntelReplyAt = 0,
    lastCalendarRefreshAt = 0,
    lastClanSoundAt = 0,
    isStoppedThisSession = false,
    throttledCount = 0,
    throttleStrike = 0,
    backoffUntil = 0,
    unreadAlertsCount = 0,
    latestRemoteVersion = nil,
    latestReportedBy = nil,
    notifiedVersion = nil,
    peerVersions = {},
    lfgAlertCooldowns = {},
    signupAlertCooldowns = {},
    seenAllianceRelay = {},
    externalLFG = {},
    calendarEvents = {},
    preferredRightView = nil,
    intelQueue = {},
    activeScopeToken = nil,
}

local function PlayClanAlertSound(self, kit)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    if Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("clan") then
        return
    end
    if Compat.IsFocusSilenced and Compat.IsFocusSilenced() then
        return
    end
    local s = ns.db and ns.db.settings
    local inCombat = ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) == true
    if inCombat and (not s or s.msgPreviewSilenceCombat ~= false) then
        return
    end
    local nowMono = GetTime and GetTime() or time()
    if (nowMono - (self.lastClanSoundAt or 0)) < 3.0 then
        return
    end
    local resolvedKit = kit or (SOUNDKIT and (SOUNDKIT.MAP_PING or 3175)) or 3175
    if PlaySound and resolvedKit then
        self.lastClanSoundAt = nowMono
        pcall(PlaySound, resolvedKit, "Master")
    end
end

local function TruncateUtf8Bytes(str, maxBytes)
    if type(str) ~= "string" then return "" end
    if #str <= maxBytes then return str end
    if maxBytes <= 0 then return "" end
    local cut = maxBytes
    local nextB = str:byte(cut + 1)
    if nextB and nextB >= 128 and nextB <= 191 then
        while cut > 0 do
            local b = str:byte(cut)
            if b and b >= 128 and b <= 191 then
                cut = cut - 1
            else
                cut = cut - 1
                break
            end
        end
    end
    if cut <= 0 then return "" end
    return str:sub(1, cut)
end

local function DaysInCalendarMonth(y, m)
    y = tonumber(y) or 2026
    m = tonumber(m) or 1
    if m == 2 then
        if (y % 4 == 0 and y % 100 ~= 0) or (y % 400 == 0) then
            return 29
        end
        return 28
    elseif m == 4 or m == 6 or m == 9 or m == 11 then
        return 30
    end
    return 31
end

local function CivilDays(y, m, d)
    y = tonumber(y) or 2026
    m = tonumber(m) or 1
    d = tonumber(d) or 1
    if m <= 2 then
        y = y - 1
    end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local doy = math.floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local function GetCurrentCalendarParts()
    local today = (C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and Safe.Call(C_DateAndTime.GetCurrentCalendarTime)) or date("*t")
    local y = tonumber(today and today.year) or 2026
    local m = tonumber(today and today.month) or 1
    local d = tonumber(today and (today.monthDay or today.day)) or 1
    local hr = tonumber(today and today.hour) or 0
    local mn = tonumber(today and (today.minute or today.min)) or 0
    return y, m, d, hr, mn
end

local function ExtractEventClockTime(trimmed)
    if type(trimmed) ~= "string" or trimmed == "" then
        return nil, nil
    end
    local low = trimmed:lower()
    local hour, minute = nil, nil

    local hStr, mStr = trimmed:match("(%d%d?):(%d%d)")
    if hStr then
        hour = tonumber(hStr)
        minute = tonumber(mStr) or 0
    else
        local hh, mm = trimmed:match("(%d%d?)[Hh](%d%d)")
        if hh then
            hour = tonumber(hh)
            minute = tonumber(mm) or 0
        else
            -- Strip dd/mm(/yyyy) date tokens first so "21h 15/06" never parses "15" as minutes.
            local noDate = trimmed:gsub("%d%d?/%d%d?/?%d*", " ")
            local nh, nm = noDate:match("(%d%d?)%s*[Hh]%s*(%d%d?)")
            if nh then
                hour = tonumber(nh)
                minute = tonumber(nm) or 0
            else
                local bareH = noDate:match("(%d%d?)%s*[Hh]%f[%W]")
                    or noDate:match("(%d%d?)%s*[Hh][Rr][Ss]?%f[%W]")
                    or noDate:match("(%d%d?)%s*[Hh][Ss]%f[%W]")
                    or noDate:match("(%d%d?)%s*[Hh][Oo][Rr][Aa][Ss]?%f[%W]")
                    or noDate:lower():match("(%d%d?)%s*[ap]m%f[%W]")
                if bareH then
                    hour = tonumber(bareH)
                    minute = 0
                end
            end
        end
    end

    if not hour then
        return nil, nil
    end
    if (low:find("%d%s*pm%f[%W]") or low:find("%f[%w]pm%f[%W]")) and hour < 12 then
        hour = hour + 12
    elseif (low:find("%d%s*am%f[%W]") or low:find("%f[%w]am%f[%W]")) and hour == 12 then
        hour = 0
    end
    return hour, minute
end

local function IsVisibleClanEvent(self, evt)
    if type(evt) ~= "table" then return false end
    if evt.isAlliedEvent and evt.originGuild and evt.originGuild ~= "" and not self:IsAlliedEventSharingMutual(evt.originGuild) then
        return false
    end
    return true
end

local function RecordClanThrottleStrike(self)
    local monoNow = GetTime and GetTime() or 0
    local nextStrikes = math.max(self.throttledCount or 0, self.throttleStrike or 0) + 1
    self.throttledCount = nextStrikes
    self.throttleStrike = nextStrikes
    self.backoffUntil = monoNow + 12
    if nextStrikes >= 3 then
        self.isStoppedThisSession = true
    end
end

function Clan:GetNotificationCount()
    return self.unreadAlertsCount or 0
end

function Clan:IncrementNotificationCount(delta)
    self.unreadAlertsCount = math.max(0, (self.unreadAlertsCount or 0) + (delta or 1))
    ns:Emit("CLAN_UPDATED")
end

function Clan:ClearNotificationCount()
    if (self.unreadAlertsCount or 0) > 0 then
        self.unreadAlertsCount = 0
        ns:Emit("CLAN_UPDATED")
    end
end

local function IsClanOrLFGVisible()
    if ns.LFGFrameTab and ns.LFGFrameTab.subPanel and ns.LFGFrameTab.subPanel.IsShown and ns.LFGFrameTab.subPanel:IsShown() then
        return true
    end
    if ns.SocialPanels and ns.SocialPanels._browseViewActive == true then
        return true
    end
    if _G.SocialCentralGuildEmbeddedFrame and _G.SocialCentralGuildEmbeddedFrame.IsShown and _G.SocialCentralGuildEmbeddedFrame:IsShown() then
        return true
    end
    if _G.SocialCentralFrame and _G.SocialCentralFrame.IsShown and _G.SocialCentralFrame:IsShown() then
        local activeTab = ns.UI and ns.UI.activeTab
        if (not activeTab) or activeTab == "clan" or activeTab == "group" then
            return true
        end
    end
    return false
end

function Clan:MarkLfgUiActive()
    self._lastLfgUiActiveAt = (GetTime and GetTime()) or 0
end

function Clan:HasActiveLfgWatchers()
    if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("lfg") then
        return false
    end
    local s = ns.db and ns.db.settings
    if not s then return false end
    if s.lfgWatchersEnabled == false then
        return false
    end
    if type(s.lfgWatchedActivities) == "table" and next(s.lfgWatchedActivities) ~= nil then
        return true
    end
    if type(s.clanLfgAlertFilter) == "string" and s.clanLfgAlertFilter:match("%S") ~= nil then
        return true
    end
    return false
end

local function IsGlobalLfgListenerActive()
    if IsClanOrLFGVisible() then
        Clan._lastLfgUiActiveAt = (GetTime and GetTime()) or 0
        return true
    end
    local lfgHost = _G.LFGParentFrame
    if lfgHost and lfgHost.IsShown and lfgHost:IsShown() then
        Clan._lastLfgUiActiveAt = (GetTime and GetTime()) or 0
        return true
    end
    if Clan:HasActiveLfgWatchers() then
        return true
    end
    local lastSeen = Clan._lastLfgUiActiveAt or 0
    return lastSeen > 0 and (((GetTime and GetTime()) or 0) - lastSeen) <= 20
end

local function QueueClanEmit(delay)
    Clan._trustedBdDirty = true
    Clan._badgeLfgDirty = true
    Clan._lfgListRev = (Clan._lfgListRev or 0) + 1
    if Clan._clanEmitQueued then return end
    Clan._clanEmitQueued = true
    local waitSec = tonumber(delay) or 0.8
    if C_Timer and C_Timer.After then
        C_Timer.After(waitSec, function()
            Clan._clanEmitQueued = false
            ns:Emit("CLAN_UPDATED")
        end)
    else
        Clan._clanEmitQueued = false
        ns:Emit("CLAN_UPDATED")
    end
end

function Clan:InvalidateLfgListCache()
    self._trustedBdDirty = true
    self._badgeLfgDirty = true
    self._lfgListRev = (self._lfgListRev or 0) + 1
    self._lfgListCache = nil
    self._lfgListCacheCount = 0
end

function Clan:SyncOfficialLfgEvents()
    if self:HasActiveLfgWatchers() and self.ScanOfficialLfgResults then
        self:ScanOfficialLfgResults(true)
    end
    QueueClanEmit(0.25)
end

local function ResolveSelfIdentity()
    local resolved = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local fullName = (resolved and resolved.fullName and resolved.fullName ~= "" and resolved.fullName)
        or Safe.String(Safe.Call(UnitName, "player"))
        or "Player"
    local cleanName = Compat.CleanInput and Compat.CleanInput(fullName) or fullName
    local lookupKey
    if Compat.ParseCharacterFields then
        local lKey = Compat.ParseCharacterFields(cleanName)
        lookupKey = lKey
    elseif Compat.ParseCharacterName then
        local p = Compat.ParseCharacterName(cleanName)
        lookupKey = p and p.lookupKey
    end
    return cleanName, lookupKey
end

local function PruneAndBoundByTimestamp(tbl, maxCount, ttlSeconds, nowTs)
    if type(tbl) ~= "table" then return end
    local limit = maxCount or 40
    local count = 0
    local oldestKey, oldestTs
    for k, v in pairs(tbl) do
        local ts = (type(v) == "table" and tonumber(v.updatedAt)) or 0
        if type(v) ~= "table" or (ttlSeconds and (nowTs - ts) > ttlSeconds) then
            tbl[k] = nil
        else
            count = count + 1
            if not oldestTs or ts < oldestTs then
                oldestTs = ts
                oldestKey = k
            end
        end
    end
    if count > limit and oldestKey then
        tbl[oldestKey] = nil
        count = count - 1
        while count > limit do
            local nextOldK, nextOldTs
            for k, v in pairs(tbl) do
                local ts = (type(v) == "table" and tonumber(v.updatedAt)) or 0
                if not nextOldTs or ts < nextOldTs then
                    nextOldTs = ts
                    nextOldK = k
                end
            end
            if not nextOldK then break end
            tbl[nextOldK] = nil
            count = count - 1
        end
    end
end

local function GetGuildSocialLookupMap()
    local socialByLookup = Store and Store.socialByLookup
    if socialByLookup then
        return socialByLookup
    end
    local out = {}
    if Store and type(Store.social) == "table" then
        for _, row in pairs(Store.social) do
            if type(row) == "table" and row.sources and row.sources.guild == true and row.lookupKey then
                out[row.lookupKey] = row
            end
        end
    end
    return out
end

local function GetLiveGuildRowFromMap(socialByLookup, key)
    local row = key and socialByLookup and socialByLookup[key]
    if row and row.sources and row.sources.guild == true then
        return row
    end
    return nil
end

Clan.STATUS_TAGS = {
    { id = "NONE", labelKey = "No Status" },
    { id = "LFG", labelKey = "LFG (Looking for Group)" },
    { id = "MPLUS", labelKey = "Dungeons" },
    { id = "RAID", labelKey = "Raid Ready" },
    { id = "PVP", labelKey = "PvP / Arena" },
    { id = "LEVELING", labelKey = "Leveling / Questing" },
    { id = "CRAFTING", labelKey = "Crafting / Professions" },
    { id = "BUSY", labelKey = "Busy" },
}

Clan.EVENT_CATEGORIES = {
    { id = "DUNGEON", labelKey = "Dungeons" },
    { id = "QUEST", labelKey = "Group Quest" },
    { id = "RAID", labelKey = "Raid" },
    { id = "BOSS", labelKey = "World Boss" },
    { id = "PVP", labelKey = "PvP" },
    { id = "GUILD", labelKey = "Guild Event" },
}

Clan.ROLES = { "TANK", "HEALER", "DPS", "MAYBE", "DECLINE" }

Clan.PROFESSIONS = {
    { id = "NONE", labelKey = "None" },
    { id = "ALCHEMY", labelKey = "Alchemy" },
    { id = "BLACKSMITHING", labelKey = "Blacksmithing" },
    { id = "ENCHANTING", labelKey = "Enchanting" },
    { id = "ENGINEERING", labelKey = "Engineering" },
    { id = "HERBALISM", labelKey = "Herbalism" },
    { id = "LEATHERWORKING", labelKey = "Leatherworking" },
    { id = "MINING", labelKey = "Mining" },
    { id = "SKINNING", labelKey = "Skinning" },
    { id = "TAILORING", labelKey = "Tailoring" },
    { id = "COOKING", labelKey = "Cooking" },
    { id = "FISHING", labelKey = "Fishing" },
    { id = "FIRST_AID", labelKey = "First Aid" },
}

Clan.DUNGEON_PRESETS = {
    { id = "ENDGAME_DNG", labelKey = "Level 60 Dungeons (BRD / Strat / Scholo / DM)", category = "DUNGEON" },
    { id = "RANDOM_NORM", labelKey = "Leveling Dungeons", category = "DUNGEON" },
    { id = "ELITE_QUEST", labelKey = "Elite & Attunement Quests", category = "DUNGEON" },
    { id = "RAID_NIGHT", labelKey = "Guild Raid Run", category = "RAID" },
    { id = "WORLD_BOSS", labelKey = "World Boss", category = "BOSS" },
}

Clan.guildChatLFG = {}
Clan.globalChatLFG = {}

local function IsValidProfession(profId)
    for _, item in ipairs(Clan.PROFESSIONS) do
        if item.id == profId then return true end
    end
    return false
end

ns.Clan = Clan
table.insert(ns.modules, Clan)

local function IsValidTag(tagId)
    for _, item in ipairs(Clan.STATUS_TAGS) do
        if item.id == tagId then return true end
    end
    return false
end

local function IsValidCategory(catId)
    for _, item in ipairs(Clan.EVENT_CATEGORIES) do
        if item.id == catId then return true end
    end
    return false
end

local function IsValidRole(roleId)
    for _, r in ipairs(Clan.ROLES) do
        if r == roleId then return true end
    end
    return false
end

local function IsSaneRemoteSemVer(ver)
    if type(ver) ~= "string" then return false end
    local maj, min, pat = ver:match("^(%d+)%.(%d+)%.(%d+)$")
    if not maj then return false end
    return (tonumber(maj) or 999) <= 50 and (tonumber(min) or 999) <= 999 and (tonumber(pat) or 999) <= 999
end

local function SplitTilde(str)
    local out = {}
    local start = 1
    while true do
        local pos = str:find("~", start, true)
        if not pos then
            table.insert(out, str:sub(start))
            break
        end
        table.insert(out, str:sub(start, pos - 1))
        start = pos + 1
    end
    return out
end

-- Note: Do not pre-block on AreOutgoingAddonChatMessagesRestricted(), which returns
-- false positives on WoW Forever (16001) while SendAddonMessage works normally.
function Clan:IsMessagingLocked()
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return true, "combat"
    end
    if not (C_ChatInfo or SendAddonMessage) then return true, "unavailable" end
    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked == true then
            return true, "lockdown"
        end
    end
    return false, nil
end

local function TransmitAddonMessage(self, payload, channel, isVersionMsg)
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end
    local sendFn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if not sendFn then return false end
    if channel == "GUILD" and not (IsInGuild and IsInGuild()) then return false end
    if type(payload) ~= "string" or payload == "" or #payload > self.MAX_PAYLOAD_BYTES then return false end
    if payload:find("[%c|]") then return false end

    local now = GetTime()
    if self.backoffUntil and now < self.backoffUntil then return false end
    if isVersionMsg then
        if not (ns.db and ns.db.settings and ns.db.settings.versionCheck ~= false) then
            return false
        end
        self.lastVersionSentByChannel = self.lastVersionSentByChannel or {}
        local prevChanAt = self.lastVersionSentByChannel[channel] or 0
        if (now - prevChanAt) < self.VERSION_MIN_INTERVAL then
            return false
        end
        if (now - (self.lastVersionSentAt or 0)) < self.MIN_SEND_INTERVAL then
            return false
        end
        self.lastVersionSentByChannel[channel] = now
        self.lastVersionSentAt = now
    else
        if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
            return false
        end
        if channel ~= "GUILD" then
            return false
        end
        if (now - (self.lastSyncSentAt or 0)) < self.MIN_SEND_INTERVAL then
            return false
        end
        self.lastSyncSentAt = now
    end

    local ok, result = pcall(sendFn, self.PREFIX, payload, channel)
    if not ok then return false end

    if Enum and Enum.SendAddonMessageResult and type(result) == "number" then
        for name, value in pairs(Enum.SendAddonMessageResult) do
            if value == result and name:find("Throttle") then
                RecordClanThrottleStrike(self)
                return false
            end
        end
    end
    return true
end

function Clan:SendGuildSync(payload)
    return TransmitAddonMessage(self, payload, "GUILD", false)
end

function Clan:CheckAutoCloseFullDungeonLFG()
    if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("lfg") then
        return false
    end
    if not (ns.db and ns.db.settings and ns.db.settings.clanAutoCloseFullLfg ~= false) then
        return false
    end
    if self:IsMessagingLocked() then
        return false
    end
    local _, myKey = ResolveSelfIdentity()
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local mine = (myKey and bucket and bucket.lfg) and bucket.lfg[myKey] or nil
    local hasOfficial = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true) == true
    local numMembers = Compat.GetNumGroupMembers and Compat.GetNumGroupMembers() or 0
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    local inRaid = Compat.IsInRaid and Compat.IsInRaid()
    local canManageGroup = (not inGroup) or (
        (not (Compat.CanManageGroupListing and not Compat.CanManageGroupListing()))
        and (not (Compat.IsGroupLeader and not Compat.IsGroupLeader("player")))
    )

    if inGroup and (not inRaid) and numMembers >= 5 and hasOfficial and canManageGroup then
        local offMax = 5
        local aInfo = C_LFGList.GetActiveEntryInfo and Safe.Call(C_LFGList.GetActiveEntryInfo) or nil
        if type(aInfo) == "table" and type(aInfo.activityIDs) == "table" and aInfo.activityIDs[1] then
            local aTbl = self:GetCachedOfficialActivityInfo(aInfo.activityIDs[1])
            local mNum = aTbl and Safe.Number(aTbl.maxNumPlayers)
            if mNum and mNum > 0 then offMax = mNum end
        end
        if offMax <= 5 then
            local nowT = time()
            if (nowT - (self._lastFullOfficialRemindAt or 0)) >= 90 then
                self._lastFullOfficialRemindAt = nowT
                ns:Print("%s", L["Party complete (5/5)! Remember to click Remove on Blizzard's Official Tab 1 to close your public listing."])
                if ns.NotificationToast and ns.NotificationToast.PushNotification then
                    ns.NotificationToast:PushNotification({
                        id = "lfgdelist:full",
                        kind = "CLAN_LFG",
                        lfgDelistOfficial = true,
                        sender = L["Party Complete (5/5)"],
                        text = L["Click Delist Listing below to close your Official Group Finder entry now."],
                        sourceTag = L["Group Finder"],
                        ts = nowT,
                        priority = 2,
                    })
                end
            end
        end
    end

    if type(mine) ~= "table" then
        return false
    end
    if not inGroup then
        if (not hasOfficial) and mine.mode == "LFM" and mine._hadGroupPeers == true then
            local closedDisbanded = self:ClearMyLFG(false)
            if closedDisbanded then
                ns:Print("%s", L["Auto-closed your disbanded LFM listing."])
                return true
            end
        end
        local oldNote = mine.note or ""
        if oldNote:find("%[%d/5[^%]]*%]") then
            local stripped = oldNote:gsub("%s*%[%d/5[^%]]*%]", ""):match("^%s*(.-)%s*$") or ""
            mine.note = Compat.TruncateUtf8 and Compat.TruncateUtf8(Compat.CleanPayloadField(stripped, 76), 76) or Compat.CleanPayloadField(stripped, 76)
            mine.updatedAt = time()
            ns:Emit("CLAN_UPDATED")
        end
        return false
    end
    if not canManageGroup then
        if mine.mode == "LFG" and not (hasOfficial and mine.isOfficial) then
            local closedJoined = self:ClearMyLFG(false)
            if closedJoined then
                ns:Print("%s", L["Paused your solo LFG listing because you joined a group."])
                return true
            end
        end
        return false
    end
    if numMembers >= 2 then
        mine._hadGroupPeers = true
    end
    local inInst, instType = Safe.Call(IsInInstance)
    local actCap = tonumber(mine.maxMembers) or 0
    if actCap <= 0 and type(mine.activityIds) == "table" and mine.activityIds[1] and self.GetCachedOfficialActivityInfo then
        local cInfo = self:GetCachedOfficialActivityInfo(mine.activityIds[1])
        actCap = (cInfo and Safe.Number(cInfo.maxNumPlayers)) or 0
    end
    if actCap <= 0 and mine.activity and mine.activity ~= "" and (mine.activity:lower():find("ubrs", 1, true) or mine.activity:lower():find("upper blackrock", 1, true)) then
        actCap = 10
    end
    local isFiveManDungeon = (actCap <= 5) and (
        (mine.categoryKind == "DUNGEONS")
        or (mine.isDungeon == true)
        or (mine.mode == "LFM" and mine.categoryKind ~= "RAIDS" and mine.categoryKind ~= "PVP")
    )
    if (not inRaid) and isFiveManDungeon and (numMembers >= 5 or (inInst == true and instType == "party" and numMembers >= 5)) then
        if not (hasOfficial and mine.isOfficial) then
            local closedPrivate = self:ClearMyLFG(false)
            if closedPrivate then
                ns:Print("%s", L["Auto-closed your full Dungeon LFM listing (party complete)."])
                return true
            end
        end
    elseif (not inRaid) and isFiveManDungeon and numMembers >= 2 and numMembers < 5 then
        local prevMode = mine.mode
        local oldNote = mine.note or ""
        local newBracket
        if oldNote:find("%[%d/5%s*·") or oldNote:find("Need:", 1, true) then
            local counts = (ns.Group and ns.Group.GetSummaryCounts and ns.Group:GetSummaryCounts()) or { total = numMembers, TANK = 0, HEALER = 0, DAMAGER = 0 }
            local openSlots = math.max(0, 5 - numMembers)
            local needT = math.min(openSlots, math.max(0, 1 - (counts.TANK or 0)))
            openSlots = openSlots - needT
            local needH = math.min(openSlots, math.max(0, 1 - (counts.HEALER or 0)))
            openSlots = openSlots - needH
            local needD = math.min(openSlots, math.max(0, 3 - (counts.DAMAGER or 0)))
            local needParts = {}
            if needT > 0 then needParts[#needParts + 1] = needT .. "T" end
            if needH > 0 then needParts[#needParts + 1] = needH .. "H" end
            if needD > 0 then needParts[#needParts + 1] = needD .. "D" end
            local needPartsStr = (#needParts > 0) and table.concat(needParts, " ") or L["Any"]
            newBracket = L["[%d/5 · Need: %s]"]:format(numMembers, needPartsStr)
        else
            newBracket = ("[%d/5]"):format(numMembers)
        end
        local strippedOld = oldNote:gsub("%s*%[%d/5[^%]]*%]", ""):match("^%s*(.-)%s*$") or ""
        local newNote = (strippedOld ~= "") and (newBracket .. " " .. strippedOld) or newBracket
        newNote = Compat.CleanPayloadField(newNote, 76)
        if newNote ~= oldNote or prevMode ~= "LFM" then
            mine.mode = "LFM"
            mine.note = newNote
            mine.updatedAt = time()
            ns:Emit("CLAN_UPDATED")
            if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() and (GetTime() - (self.lastSyncSentAt or 0)) >= 10 then
                local wireNote = Compat.CleanPayloadField(newNote, 44)
                local payload = ("LFG~%s~%s~%s~%s~%d~%d~%s"):format(
                    ns.version or "0.0.0",
                    mine.mode,
                    mine.role or "ANY",
                    Compat.CleanPayloadField(mine.activity or "", 40),
                    tonumber(mine.keyLvl) or 0,
                    tonumber(mine.ilvl) or 0,
                    wireNote
                )
                self:SendGuildSync(payload)
            end
        end
    end
    return false
end

function Clan:CheckInviteLockoutWarning(inviterName)
    if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("lfg") then
        return nil
    end
    local safeInv = Safe.String(inviterName)
    local cleanInv = (safeInv and Compat.CleanInput) and Compat.CleanInput(safeInv) or safeInv
    if type(cleanInv) ~= "string" or cleanInv == "" then
        return nil
    end
    local invLk, invFirst, _, invSurname = Compat.ParseCharacterFields(cleanInv)
    if not invLk then
        return nil
    end
    local invHasSurname = (type(invSurname) == "string" and invSurname ~= "") or (cleanInv:find("[%s%-]") ~= nil)
    local locks = self.GetSavedLockouts and self:GetSavedLockouts(true) or nil
    if type(locks) ~= "table" or #locks == 0 then
        return nil
    end
    local nowSec = time()
    local monoNow = (GetTime and GetTime()) or 0
    if self._lastInviteLockoutWarnKey == invLk and (monoNow - (self._lastInviteLockoutWarnAt or 0)) < 25 then
        return nil
    end

    local matchedRec = nil
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local pools = {
        self.officialLfgCache,
        self.globalChatLFG,
        bucket and bucket.lfg or nil,
    }
    for _, pool in ipairs(pools) do
        if type(pool) == "table" then
            for _, rec in pairs(pool) do
                if type(rec) == "table" and (nowSec - (rec.updatedAt or 0)) <= 600 then
                    local recLk = rec.lookupKey
                    local recDisp = rec.displayName or rec.sender
                    local recFirst = recDisp and select(2, Compat.ParseCharacterFields(recDisp))
                    if (recLk and recLk == invLk) or ((not invHasSurname) and invFirst and recFirst and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(recFirst)) or recFirst:lower()) == ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(invFirst)) or invFirst:lower())) then
                        matchedRec = rec
                        break
                    end
                end
            end
        end
        if matchedRec then break end
    end
    if not matchedRec then
        return nil
    end
    local lk = self.MatchSavedLockout and self:MatchSavedLockout(matchedRec, locks) or nil
    if not lk then
        return nil
    end
    self._lastInviteLockoutWarnKey = invLk
    self._lastInviteLockoutWarnAt = monoNow
    local actLabel = (matchedRec.activity and matchedRec.activity ~= "" and matchedRec.activity) or lk.name or L["Instance"]
    local progSuffix = (lk.numEncounters and lk.numEncounters > 0)
        and string.format(" (%d/%d)", lk.encounterProgress or 0, lk.numEncounters)
        or ""
    local warnMsg = L["Lockout Warning: %s is forming %s, and you are already saved to %s."]:format(cleanInv, actLabel, (lk.name or actLabel) .. progSuffix)
    ns:Print("%s", warnMsg)
    return lk
end

local function GetActiveGroupChannel()
    if not Compat.IsInGroup() then return nil end
    local numMembers = (Compat.GetNumGroupMembers and Compat.GetNumGroupMembers()) or 0
    local hasRealPeer = (Compat.IsInRaid and Compat.IsInRaid())
        or (numMembers >= 2)
        or (UnitExists and (UnitExists("party1") or UnitExists("raid1")))
    if not hasRealPeer then return nil end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if Compat.IsInRaid() then
        return "RAID"
    end
    return "PARTY"
end

local silentWhisperTargets = {}
local silentWhisperFilterAdded = false
local silentNotFoundPat = nil

local function BuildSilentNotFoundPattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local esc = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    esc = esc:gsub("%%%%%d*%$?s", "(.+)")
    return esc:gsub("%%%%%d*%$?d", "(%%d+)")
end

local function EnsureSilentBackgroundWhisperFilter()
    if silentWhisperFilterAdded then return end
    silentWhisperFilterAdded = true
    if not silentNotFoundPat and _G.ERR_CHAT_PLAYER_NOT_FOUND_S then
        silentNotFoundPat = BuildSilentNotFoundPattern(_G.ERR_CHAT_PLAYER_NOT_FOUND_S)
    end
    local function filterFnImpl(_, _, msgRaw)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return false end
        if next(silentWhisperTargets) == nil then return false end
        if Safe.IsSecret and Safe.IsSecret(msgRaw) then return false end
        local msg = Safe.String(msgRaw)
        if not msg or msg == "" then return false end
        local lowerMsg = msg:lower()
        local isNotFound = (silentNotFoundPat and msg:find(silentNotFoundPat))
            or lowerMsg:find("no player named", 1, true)
            or lowerMsg:find("not currently playing", 1, true)
            or lowerMsg:find("nenhum jogador", 1, true)
            or lowerMsg:find("ningún jugador", 1, true)
            or lowerMsg:find("ningun jugador", 1, true)
        if not isNotFound then return false end

        local monoNow = GetTime and GetTime() or 0
        local msgFold = (Compat.LowerUtf8 and Compat.LowerUtf8(lowerMsg)) or lowerMsg
        for key, rec in pairs(silentWhisperTargets) do
            if monoNow > (rec.expiresAt or 0) then
                silentWhisperTargets[key] = nil
            elseif msgFold:find(key, 1, true) then
                rec.expiresAt = math.min(rec.expiresAt or (monoNow + 2.0), monoNow + 2.0)
                if not rec.syncedOffline then
                    rec.syncedOffline = true
                    if rec.lookupKey and ns.Chat then
                        ns.Chat.sessionOfflineChars = ns.Chat.sessionOfflineChars or {}
                        ns.Chat.sessionOfflineChars[rec.lookupKey] = monoNow + 90
                    end
                    if rec.lookupKey and Store and Store.SyncWatchlistObservation and ns.Watchlist and ns.Watchlist.GetEntry and ns.Watchlist:GetEntry(rec.lookupKey) then
                        local socRow = Store.socialByLookup and Store.socialByLookup[rec.lookupKey]
                        if not (socRow and socRow.online == true) then
                            Store:SyncWatchlistObservation(rec.displayName or rec.lookupKey, {
                                online = false,
                                source = "whisper_miss",
                            })
                        end
                    end
                end
                return true
            end
        end
        return false
    end
    local function filterFn(...)
        local ok, res = pcall(filterFnImpl, ...)
        if ok and res == true then
            return true
        end
        return false
    end
    if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
        pcall(ChatFrameUtil.AddMessageEventFilter, "CHAT_MSG_SYSTEM", filterFn)
    elseif ChatFrame_AddMessageEventFilter then
        pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_SYSTEM", filterFn)
    end
end

local function TrackSilentWhisperTarget(targetName)
    if type(targetName) ~= "string" or targetName == "" then return end
    EnsureSilentBackgroundWhisperFilter()
    local monoNow = GetTime and GetTime() or 0
    for k, rec in pairs(silentWhisperTargets) do
        if monoNow > (rec.expiresAt or 0) then
            silentWhisperTargets[k] = nil
        end
    end
    local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(targetName)
    local lowRaw = (Compat.LowerUtf8 and Compat.LowerUtf8(targetName)) or targetName:lower()
    local lk = parsed and parsed.lookupKey or lowRaw
    local lowSpaced = (lowRaw:gsub("%-", " "))
    local exp = monoNow + 8.0
    silentWhisperTargets[lowRaw] = { expiresAt = exp, lookupKey = lk, displayName = parsed and parsed.displayName or targetName, syncedOffline = false }
    if lowSpaced ~= lowRaw then
        silentWhisperTargets[lowSpaced] = { expiresAt = exp, lookupKey = lk, displayName = parsed and parsed.displayName or targetName, syncedOffline = false }
    end
    if ns.Chat and ns.Chat.RegisterSilentNotFoundTarget then
        ns.Chat:RegisterSilentNotFoundTarget(targetName, 8.0)
    end
end

function Clan:IsSilentWhisperNotFound(msgRaw)
    if next(silentWhisperTargets) == nil then return false end
    if Safe.IsSecret and Safe.IsSecret(msgRaw) then return false end
    local msg = Safe.String(msgRaw)
    if not msg or msg == "" then return false end
    local lowerMsg = msg:lower()
    local isNotFound = (silentNotFoundPat and msg:find(silentNotFoundPat))
        or lowerMsg:find("no player named", 1, true)
        or lowerMsg:find("not currently playing", 1, true)
        or lowerMsg:find("nenhum jogador", 1, true)
        or lowerMsg:find("ningún jugador", 1, true)
        or lowerMsg:find("ningun jugador", 1, true)
    if not isNotFound then return false end
    local monoNow = GetTime and GetTime() or 0
    local msgFold = (Compat.LowerUtf8 and Compat.LowerUtf8(lowerMsg)) or lowerMsg
    for key, rec in pairs(silentWhisperTargets) do
        if monoNow > (rec.expiresAt or 0) then
            silentWhisperTargets[key] = nil
        elseif msgFold:find(key, 1, true) then
            return true
        end
    end
    return false
end

local function SendExternalLFGPacket(self, payload, channel, target)
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end
    if self.backoffUntil and (GetTime and GetTime() or 0) < self.backoffUntil then return false end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return false end
    local sendFn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if not sendFn then return false end
    if type(payload) ~= "string" or payload == "" or #payload > self.MAX_PAYLOAD_BYTES then return false end
    if payload:find("[%c|]") then return false end

    local ok, result
    if channel == "WHISPER" then
        if type(target) ~= "string" or target == "" then return false end
        TrackSilentWhisperTarget(target)
        ok, result = pcall(sendFn, self.PREFIX, payload, "WHISPER", target)
    else
        ok, result = pcall(sendFn, self.PREFIX, payload, channel)
    end
    if not ok then return false end

    if Enum and Enum.SendAddonMessageResult and type(result) == "number" then
        for name, value in pairs(Enum.SendAddonMessageResult) do
            if value == result and name:find("Throttle") then
                RecordClanThrottleStrike(self)
                return false
            end
        end
    end
    return true
end

local function CollectExternalLFGRecipients(self, maxCount)
    local targets = {}
    local seen = {}
    local limit = maxCount or 8
    local myFaction = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    local now = time()
    local monoNow = GetTime and GetTime() or 0

    local function IsSameFactionAndPool(lookupKey, row)
        if row then
            if row.samePool == false then return false end
            if row.sameFaction == false then return false end
            if myFaction and row.faction and row.faction ~= "" and row.faction ~= myFaction then
                return false
            end
        end
        local socRow = lookupKey and Store and Store.socialByLookup and Store.socialByLookup[lookupKey]
        if socRow then
            if socRow.samePool == false then return false end
            if socRow.sameFaction == false then return false end
            if myFaction and socRow.faction and socRow.faction ~= "" and socRow.faction ~= myFaction then
                return false
            end
        end
        return true
    end

    local function IsConfirmedLiveOnline(lookupKey, rawName, row)
        if not lookupKey or lookupKey == "" then return false end
        local offUntil = ns.Chat and ns.Chat.sessionOfflineChars and ns.Chat.sessionOfflineChars[lookupKey]
        if offUntil and monoNow < offUntil then
            return false
        end
        local dirRow = Store and Store.socialDirectoryByLookup and Store.socialDirectoryByLookup[lookupKey]
        if dirRow and dirRow.online == false then
            return false
        end
        local socRow = Store and Store.socialByLookup and Store.socialByLookup[lookupKey]
        if socRow and socRow.online == true then
            return true
        end
        if Compat.IsInMyGroup and Compat.IsInMyGroup(rawName, row and row.guid) then
            return true
        end
        local nRow = Store and Store.nearby and Store.nearby[lookupKey]
        if type(nRow) == "table" and nRow.online ~= false and (now - (nRow.lastSeen or 0)) <= 120 then
            return true
        end
        return false
    end

    local function PushTarget(rawName, row)
        if #targets >= limit then return end
        local foreverClean = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(rawName)) or rawName
        local clean = Compat.CleanPayloadField and Compat.CleanPayloadField(foreverClean or "", 40) or Safe.String(foreverClean)
        if not clean or clean == "" or clean:find("|", 1, true) or Compat.IsMe(clean) then return end
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(clean)
        local key = (parsed and parsed.lookupKey) or clean:lower()
        if not IsSameFactionAndPool(key, row) then return end
        if not IsConfirmedLiveOnline(key, clean, row) then return end
        if seen[key] then return end
        seen[key] = true
        table.insert(targets, clean)
    end

    if type(Store.social) == "table" then
        for _, row in pairs(Store.social) do
            if #targets >= limit then break end
            if type(row) == "table" and row.online and row.sources and not row.sources.guild then
                local isCharFriend = (row.sources.friend == true)
                local isBNetWoW = (row.sources.bnet == true)
                    and (row.hasCharacterName ~= false)
                    and (row.sameFaction ~= false)
                    and (row.samePool ~= false)
                    and (not row.bnetState or row.bnetState == "wow_forever")
                if isCharFriend or isBNetWoW then
                    local candName = row.characterName or row.displayName
                    if type(candName) == "string" and candName ~= "" and not candName:find("|", 1, true) then
                        PushTarget(candName, row)
                    end
                end
            end
        end
    end

    if type(Store.nearby) == "table" then
        for _, nRow in pairs(Store.nearby) do
            if #targets >= limit then break end
            if type(nRow) == "table" and (now - (nRow.lastSeen or 0)) <= 120 and nRow.guild and self:IsAlliedGuild(nRow.guild) then
                PushTarget(nRow.displayName, nRow)
            end
        end
    end

    if Store and Store.GetWatchlistTable then
        for wKey, wRow in pairs(Store:GetWatchlistTable()) do
            if #targets >= limit then break end
            if type(wRow) == "table" and wRow.status == "online" and IsConfirmedLiveOnline(wKey, wRow.displayName, wRow) then
                local isAlliedWl = wRow.guild and wRow.guild ~= "" and self:IsAlliedGuild(wRow.guild)
                local isScWl = (self.peerVersions and self.peerVersions[wKey] ~= nil)
                    or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(wKey, wRow.bnetAccountID))
                if (isAlliedWl or isScWl) and not Compat.IsGuildMember(wRow.displayName, wRow.guid, wRow.displayName) then
                    PushTarget(wRow.displayName or wKey, wRow)
                end
            end
        end
    end

    if Store and Store.GetRecentCompanionsList then
        for _, comp in ipairs(Store:GetRecentCompanionsList()) do
            if #targets >= limit then break end
            local cKey = comp and comp.lookupKey
            if cKey and not Compat.IsGuildMember(comp.displayName, comp.guid, comp.displayName) then
                local sMeta = Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(cKey)
                if not (sMeta and sMeta.flag == "AVOID") then
                    local socRow = Store.socialByLookup and Store.socialByLookup[cKey]
                    if IsConfirmedLiveOnline(cKey, comp.displayName, socRow or comp) then
                        PushTarget(comp.displayName, socRow or comp)
                    end
                end
            end
        end
    end

    return targets
end

local function BroadcastExternalLFG(self, payload)
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return false end
    local now = GetTime()
    if (now - (self.lastAlfgSentAt or 0)) < self.MIN_SEND_INTERVAL then
        return false
    end
    self.lastAlfgSentAt = now

    local anySent = false
    local grpChan = GetActiveGroupChannel()
    if grpChan then
        if SendExternalLFGPacket(self, payload, grpChan) then
            anySent = true
        end
    end

    for _, recipient in ipairs(CollectExternalLFGRecipients(self, 8)) do
        if SendExternalLFGPacket(self, payload, "WHISPER", recipient) then
            anySent = true
        end
    end
    return anySent
end

function Clan:BroadcastGroupInstanceCap(used, max)
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end
    if not (Compat.IsInGroup and Compat.IsInGroup()) then return false end
    local monoNow = GetTime and GetTime() or 0
    if self.lastIcapSentAt and (monoNow - self.lastIcapSentAt) < 15 then
        return false
    end
    local grpChan = GetActiveGroupChannel()
    if not grpChan then return false end
    if grpChan == "PARTY" and Compat.IsInRaid and Compat.IsInRaid() then
        return false
    end
    local payload = ("ICAP~%d~%d"):format(
        math.max(0, math.min(30, tonumber(used) or 0)),
        math.max(1, math.min(30, tonumber(max) or 5))
    )
    if SendExternalLFGPacket(self, payload, grpChan) then
        self.lastIcapSentAt = monoNow
        return true
    end
    return false
end

function Clan:RequestExternalLFGCatchup()
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return false end
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end
    local monoNow = GetTime and GetTime() or 0
    if self.lastExtLfgReqAt and (monoNow - self.lastExtLfgReqAt) < 45 then
        return false
    end
    self.lastExtLfgReqAt = monoNow
    local payload = "ALFGR~" .. Compat.CleanPayloadField(ns.version or "0.0.0", 24)
    local sentAny = false
    for _, recipient in ipairs(CollectExternalLFGRecipients(self, 6)) do
        if SendExternalLFGPacket(self, payload, "WHISPER", recipient) then
            sentAny = true
        end
    end
    return sentAny
end

function Clan:SendVersionHello(preferChannel)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return false end
    if not (ns.db and ns.db.settings and ns.db.settings.versionCheck ~= false) then return false end
    if not IsSaneRemoteSemVer(ns.version) then return false end

    local channel = preferChannel
    if not channel then
        if IsInGuild and IsInGuild() then
            channel = "GUILD"
        else
            channel = GetActiveGroupChannel()
        end
    end
    if not channel then return false end
    if channel == "GUILD" and Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("clan") then
        return false
    end

    return TransmitAddonMessage(self, "VH~" .. ns.version, channel, true)
end

local function ResolveForeverGuildSender(senderDisplay, senderLookupKey)
    if type(senderLookupKey) == "string" and not senderLookupKey:find("-", 1, true) then
        local cached = Compat.LookupForeverFullName and Compat.LookupForeverFullName(nil, senderLookupKey, false)
        local cParsed = cached and cached.fullName and Compat.ParseCharacterName and Compat.ParseCharacterName(cached.fullName)
        if cParsed and cParsed.displayName and cParsed.lookupKey then
            return cParsed.displayName, cParsed.lookupKey
        end
        if Store and type(Store.guildRosterRanks) == "table" then
            local matchCount, matchRec = 0, nil
            for _, rk in pairs(Store.guildRosterRanks) do
                if type(rk) == "table" and rk.displayName and not rk.isSelf then
                    local _, fn = Compat.ParseCharacterFields(rk.displayName)
                    if fn and fn:lower() == senderLookupKey then
                        matchCount = matchCount + 1
                        matchRec = rk
                        if matchCount > 1 then break end
                    end
                end
            end
            if matchCount == 1 and matchRec and matchRec.lookupKey then
                return matchRec.displayName, matchRec.lookupKey
            end
        end
    end
    return senderDisplay, senderLookupKey
end

--- Record a remote peer version from Guild, Group, or 1-on-1 Chat without circular re-entry.
function Clan:NoteRemoteVersion(senderDisplay, senderLookupKey, remoteVer, chatType)
    if not IsSaneRemoteSemVer(remoteVer) then return end
    if senderLookupKey and senderLookupKey ~= "" then
        Clan.peerVersions = Clan.peerVersions or {}
        Clan.peerVersions[senderLookupKey] = remoteVer
        Clan.peerChatSources = Clan.peerChatSources or {}
        Clan.peerChatSources[senderLookupKey] = chatType or Clan.peerChatSources[senderLookupKey]
    end

    if IsSaneRemoteSemVer(ns.version) and Compat.CompareSemVer(remoteVer, ns.version) > 0 then
        if not Clan.latestRemoteVersion or Compat.CompareSemVer(remoteVer, Clan.latestRemoteVersion) > 0 then
            Clan.latestRemoteVersion = remoteVer
            Clan.latestReportedBy = senderDisplay
        end
        if Clan.notifiedVersion ~= remoteVer then
            Clan.notifiedVersion = remoteVer
            local sVer = ns.db and ns.db.settings
            if not sVer or sVer.versionCheck ~= false then
                local linkText = "|Haddon:SCentral:update|h|cff35c4ff[" .. L["GitHub Releases"] .. "]|r|h"
                ns:Print(L["New version v%s detected (you have v%s)! Click %s to update."]:format(remoteVer, ns.version, linkText))
                ns:Emit("ADDON_MESSAGE_NOTIFY", {
                    kind = "VERSION_UPDATE",
                    sourceTag = L["Update Available"],
                    sender = "SocialCentral v" .. tostring(remoteVer),
                    text = L["Version v%s is available (you have v%s). Click to update!"]:format(remoteVer, ns.version or "0.0.0"),
                    priority = 2,
                    ts = time(),
                })
            end
            ns:Emit("VERSION_UPDATE_FOUND", remoteVer)
        end
    end
end

local function ProcessPeerVersion(senderDisplay, senderLookupKey, remoteVer, chatType)
    if not IsSaneRemoteSemVer(remoteVer) then return end

    if chatType == "GUILD" then
        senderDisplay, senderLookupKey = ResolveForeverGuildSender(senderDisplay, senderLookupKey)
    end

    Clan:NoteRemoteVersion(senderDisplay, senderLookupKey, remoteVer, chatType)

    if (chatType == "GUILD" or chatType == "WHISPER") and ns.Chat and ns.Chat.MarkPeerVerified then
        ns.Chat:MarkPeerVerified(senderDisplay, nil, remoteVer, chatType)
    end

    if chatType == "GUILD" and IsInGuild and IsInGuild() then
        local bucket = Store:GetClanScopeData()
        local peer = bucket.peers[senderLookupKey] or { displayName = senderDisplay, lookupKey = senderLookupKey }
        peer.displayName = senderDisplay
        peer.version = remoteVer
        peer.updatedAt = time()
        bucket.peers[senderLookupKey] = peer
    end
end

local function EnsureEventRecord(bucket, eventId)
    local evt = bucket.events[eventId]
    if evt and type(evt.signups) ~= "table" then
        evt.signups = {}
    end
    return evt
end

-- Single-pass O(L) token sets + minimal C-level literal/prefix fallbacks (replaces O(K*L) scans).
local function FoldChatAscii(str)
    if type(str) ~= "string" then return "" end
    local s = (Compat.LowerUtf8 and Compat.LowerUtf8(str)) or str:lower()
    s = s:gsub("á", "a"):gsub("à", "a"):gsub("â", "a"):gsub("ã", "a")
    s = s:gsub("é", "e"):gsub("ê", "e")
    s = s:gsub("í", "i")
    s = s:gsub("ó", "o"):gsub("ô", "o"):gsub("õ", "o")
    s = s:gsub("ú", "u"):gsub("ç", "c"):gsub("ñ", "n")
    return s
end

local DUNGEON_EXACT_WORDS = {
    dg = true, dungeon = true, dungeons = true, masmorra = true, masmorras = true,
    mazmorra = true, mazmorras = true, mythic = true, mythics = true,
    mitic = true, mitica = true, miticas = true,
    heroic = true, heroics = true, heroica = true, heroico = true, heroicas = true, heroicos = true,
    hc = true, chave = true, chaves = true, pedra = true, pedras = true,
    piedra = true, piedras = true, keystone = true, keystones = true, key = true,
    timewalking = true, caminhada = true, cam = true, delve = true, delves = true,
    follower = true, followers = true, deadmines = true, deadmine = true, strath = true, stratholme = true,
    scholo = true, scholomance = true, scolomantia = true, brd = true, ubrs = true, lbrs = true,
    maraudon = true, gnomer = true, gnomeregan = true, sunken = true, wailing = true,
    shadowfang = true, sfk = true, sm = true, rfc = true, wc = true,
    stockade = true, stockades = true, uldaman = true, blackrock = true,
    dm = true, dme = true, dmw = true, dmn = true, dmt = true,
    strat = true,
    bfd = true, rfk = true, rfd = true, st = true, ["zul'farrak"] = true, zf = true,
    thanes = true, lordaeron = true, igneas = true, ululante = true, mortas = true,
    carcere = true, urzal = true, escarlate = true, armaria = true, armeria = true,
    cemiterio = true, cementerio = true, submerso = true, gladio = true,
    rocha = true, minas = true, bastilha = true, profundezas = true, cavernas = true,
    digsite = true, excavation = true, wetlands = true, afogada = true, drowned = true, sumergida = true,
    kroldok = true, alcaz = true, blackmaw = true, bocanera = true, shapers = true,
    moldador = true, moldeador = true, barrow = true, dalaran = true, hyjal = true,
}

local DUNGEON_LITERALS = {
    "calabou", "calabozo", "scarlet", "dire maul", "razorfen", "m+",
    "strath", "heroic", "mitic", "masmorra", "mazmorra",
    "hall of thanes", "salao dos thanes",
    "ruins of lordaeron", "ruinas de lordaeron",
    "digsite: wetlands", "excavation site", "sitio de escavacao",
    "drowned city", "cidade afogada", "ciudad sumergida",
    "krol dok", "kroldok", "krol'dok", "alcaz island", "alcaz prison", "blackmaw", "bocanera",
    "shapers terrace", "shaper's terrace", "terraco do moldador", "terraza del moldeador",
    "barrow deeps", "city of dalaran", "hyjal summit",
    "cavernas igneas", "caverna ululante", "minas mortas",
    "presa negra", "profundezas negras", "o carcere",
    "monasterio escarlate", "templo submerso",
    "abismo rocha negra", "pico da rocha negra", "gladio cruel",
    "camara de las sombras", "cuevas de los lamentos", "minas de la muerte",
}

local WTS_SPAM_WORDS = {
    wts = true, wtb = true, g2g = true, carry = true, carries = true,
    boost = true, boosting = true,
}

local WTS_SPAM_LITERALS = {
    "venda de ouro", "venda de gold", "vendo gold", "vendo ouro",
    "vendo boost", "vendo carry", "compro ouro", "compro gold",
    "gold only", "cheap gold", "recruiting guild", "guilda recrutando",
    "guild recrutando", "hermandad recluta", "esta recrutando", "estamos recrutando",
    "is recruiting for", "recrutando para", "recluta para", "reclutando para",
    "faco portal", "faço portal", "discord.gg", "twitch.tv",
}

local function MatchesSpamText(rawOrLow)
    if type(rawOrLow) ~= "string" or rawOrLow == "" then return false end
    local low = FoldChatAscii(rawOrLow)
    local hasExplicitGroupCall = (low:find("lf%d+m") ~= nil)
    for w in low:gmatch("[%w']+") do
        if w == "lfm" or w == "lfg" or w == "bora" then
            hasExplicitGroupCall = true
        end
        if WTS_SPAM_WORDS[w] then
            return true
        end
    end
    for i = 1, #WTS_SPAM_LITERALS do
        if low:find(WTS_SPAM_LITERALS[i], 1, true) then
            return true
        end
    end
    if not hasExplicitGroupCall then
        if low:find("vendo ", 1, true) or low:find("compro ", 1, true)
            or low:find("selling ", 1, true) or low:find("buying ", 1, true)
            or low:find("lockpick", 1, true) or low:find("enchanter", 1, true)
            or low:find("enchanting", 1, true) or low:find("lfw ", 1, true)
            or low:find("portal para ", 1, true) or low:find("portal pra ", 1, true)
            or low:find("portal to ", 1, true)
        then
            return true
        end
    end
    return false
end

local function IsDungeonLFGText(text, category)
    if category == "DUNGEON" then
        return true
    end
    if type(text) ~= "string" or text == "" then
        return false
    end
    local low = FoldChatAscii(text)
    for w in low:gmatch("[%w']+") do
        if DUNGEON_EXACT_WORDS[w] then
            return true
        end
    end
    for i = 1, #DUNGEON_LITERALS do
        if low:find(DUNGEON_LITERALS[i], 1, true) then
            return true
        end
    end
    return low:find("%+%d+") ~= nil
end

local function ScheduleStatusLfgFollowup(self, seq, wantLfg, hadLfg)
    if not (C_Timer and C_Timer.After) then return end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild()) then return end
    local minInt = (self.MIN_SEND_INTERVAL or 5) + 0.15
    local mono = GetTime and GetTime() or 0
    local waitSec = math.max(minInt, minInt - (mono - (self.lastSyncSentAt or 0)))
    C_Timer.After(waitSec, function()
        if seq ~= Clan._statusFollowupSeq then return end
        if Clan.isStoppedThisSession or Clan:IsMessagingLocked() then return end
        if not (ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild()) then return end
        local elapsed = (GetTime and GetTime() or 0) - (Clan.lastSyncSentAt or 0)
        if elapsed < (Clan.MIN_SEND_INTERVAL or 5) then
            ScheduleStatusLfgFollowup(Clan, seq, wantLfg, hadLfg)
            return
        end
        local b = Store and Store.GetClanScopeData and Store:GetClanScopeData()
        local _, curKey = ResolveSelfIdentity()
        if wantLfg then
            local curLfg = b and b.lfg and curKey and b.lfg[curKey]
            if type(curLfg) == "table" then
                local payload = ("LFG~%s~%s~%s~%s~%d~%d~%s"):format(
                    ns.version or "0.0.0",
                    curLfg.mode or "LFG",
                    curLfg.role or "ANY",
                    Compat.CleanPayloadField(curLfg.activity or "", 40),
                    tonumber(curLfg.keyLvl) or 0,
                    tonumber(curLfg.ilvl) or 0,
                    Compat.CleanPayloadField(curLfg.note or "", 44)
                )
                Clan:SendGuildSync(payload)
            end
        elseif hadLfg and not (b and b.lfg and curKey and b.lfg[curKey]) then
            Clan:SendGuildSync("LFX")
        end
    end)
end

function Clan:SetMyStatus(tagId, note)
    if not IsValidTag(tagId) then tagId = "NONE" end
    local bucket = Store:GetClanScopeData()
    local cleanNote = Compat.CleanPayloadField(note or "", 36)
    bucket.myTag = tagId
    bucket.myNote = cleanNote

    self._statusFollowupSeq = (self._statusFollowupSeq or 0) + 1
    local seq = self._statusFollowupSeq

    local sent = self:SendGuildSync("TAG~" .. (ns.version or "0.0.0") .. "~" .. tagId .. "~" .. cleanNote)
    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player"))
    local myParsed = myName and Compat.ParseCharacterName(myName)
    local wantLfg = false
    local hadLfg = false
    if myParsed then
        bucket.lfg = bucket.lfg or {}
        if tagId == "LFG" or tagId == "MPLUS" or tagId == "RAID" or tagId == "PVP" then
            local _, myClass = Safe.Call(UnitClass, "player")
            local role = self:GetMySpecAndRole()
            local act = cleanNote ~= "" and cleanNote or (L[tagId] or tagId)
            local keyLvl = (tagId == "MPLUS") and 1 or 0
            local sum = self.GetPlayerGameSummary and self:GetPlayerGameSummary() or {}
            local iLvl = sum.avgItemLevel or 0
            bucket.lfg[myParsed.lookupKey] = {
                lookupKey = myParsed.lookupKey,
                displayName = myParsed.displayName,
                classFile = Safe.String(myClass),
                mode = "LFG",
                role = role,
                activity = act,
                keyLvl = keyLvl,
                ilvl = iLvl,
                note = cleanNote,
                isDungeon = (tagId == "LFG" or tagId == "MPLUS" or IsDungeonLFGText(act, nil)),
                updatedAt = time(),
            }
            wantLfg = true
        else
            if bucket.lfg[myParsed.lookupKey] then
                bucket.lfg[myParsed.lookupKey] = nil
                hadLfg = true
            end
            if self.externalLFG and self.externalLFG[myParsed.lookupKey] then
                self.externalLFG[myParsed.lookupKey] = nil
                BroadcastExternalLFG(self, ("ALFX~%s"):format(Compat.CleanPayloadField(myParsed.displayName, 28)))
            end
        end
    end
    if sent and (wantLfg or hadLfg) then
        ScheduleStatusLfgFollowup(self, seq, wantLfg, hadLfg)
    elseif (not sent) and (ns.db and ns.db.settings and ns.db.settings.clanSync) and IsInGuild and IsInGuild() then
        if C_Timer and C_Timer.After then
            local mono = GetTime and GetTime() or 0
            local tagWait = math.max(0.25, (self.MIN_SEND_INTERVAL or 5) + 0.15 - (mono - (self.lastSyncSentAt or 0)))
            C_Timer.After(tagWait, function()
                if seq ~= Clan._statusFollowupSeq then return end
                if Clan.isStoppedThisSession or Clan:IsMessagingLocked() then return end
                local b = Store and Store.GetClanScopeData and Store:GetClanScopeData()
                if not b then return end
                local tSent = Clan:SendGuildSync("TAG~" .. (ns.version or "0.0.0") .. "~" .. (b.myTag or "NONE") .. "~" .. Compat.CleanPayloadField(b.myNote or "", 36))
                if tSent and (wantLfg or hadLfg) then
                    ScheduleStatusLfgFollowup(Clan, seq, wantLfg, hadLfg)
                end
            end)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

-- ============================================================================
-- Zero-Leakage Clan Management Info & Guild Diplomacy Registry (ALLY / ENEMY)
-- ============================================================================

local function NormalizeGuildKey(rawGuildName)
    local clean = Compat.CleanInput(rawGuildName)
    if not clean then return "" end
    return Compat.Plain(clean)
end

local function ComputeGuildScopeToken()
    local info = Store and Store.guildInfo
    local gName = info and info.inGuild and info.name
    if (not gName or gName == "") and IsInGuild and IsInGuild() and GetGuildInfo then
        local ok, n = pcall(GetGuildInfo, "player")
        if ok then gName = Safe.String(n) end
    end
    if not gName or gName == "" then return "" end
    local raw = Compat.ScopeKey() .. "::" .. Compat.Plain(gName)
    local h = 5381
    for i = 1, #raw do
        h = (h * 33 + raw:byte(i)) % 16777216
    end
    return string.format("%06x", h)
end

local function IsPlayerGuildOfficer()
    if not (IsInGuild and IsInGuild()) then
        return false
    end
    if IsGuildLeader and Safe.Value(IsGuildLeader()) == true then
        return true
    end
    if C_GuildInfo then
        if C_GuildInfo.CanEditOfficerNote and Safe.Value(Safe.Call(C_GuildInfo.CanEditOfficerNote)) == true then
            return true
        end
        if C_GuildInfo.CanEditMOTD and Safe.Value(Safe.Call(C_GuildInfo.CanEditMOTD)) == true then
            return true
        end
    end
    if CanEditOfficerNote and Safe.Value(Safe.Call(CanEditOfficerNote)) == true then
        return true
    end
    return false
end

local function IsSenderConfirmedInGuild(lookupKey)
    if not (IsInGuild and IsInGuild()) or not lookupKey or lookupKey == "" then
        return false
    end
    local liveRow = Store and Store.socialByLookup and Store.socialByLookup[lookupKey]
    if liveRow and liveRow.sources and liveRow.sources.guild == true then
        return true
    end
    local total = GetNumGuildMembers and Safe.Number(GetNumGuildMembers()) or 0
    if not total or total <= 0 then
        -- Guild roster cache not yet hydrated right at login; Blizzard's GUILD channel + scope token still apply.
        return true
    end
    for i = 1, total do
        local ok, fullName = pcall(GetGuildRosterInfo, i)
        if ok and fullName then
            local cleanName = Safe.String(fullName)
            if cleanName then
                if Compat.ParseCharacterFields then
                    local lKey = Compat.ParseCharacterFields(cleanName)
                    if lKey == lookupKey then
                        return true
                    end
                else
                    local p = Compat.ParseCharacterName(cleanName)
                    if p and p.lookupKey == lookupKey then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function DrainIntelQueue()
    Clan._intelDrainScheduled = false
    if Clan.isStoppedThisSession then
        wipe(Clan.intelQueue)
        return
    end
    local locked, lockReason = Clan:IsMessagingLocked()
    if locked then
        if #Clan.intelQueue > 0 then
            if lockReason == "combat" then
                Clan._intelDrainPendingCombat = true
            elseif lockReason == "lockdown" and C_Timer and C_Timer.After then
                Clan._intelDrainScheduled = true
                C_Timer.After(4.0, DrainIntelQueue)
            end
        end
        return
    end
    Clan._intelDrainPendingCombat = false
    if Clan.backoffUntil and (GetTime and GetTime() or 0) < Clan.backoffUntil then
        if #Clan.intelQueue > 0 and C_Timer and C_Timer.After then
            Clan._intelDrainScheduled = true
            C_Timer.After(4.0, DrainIntelQueue)
        end
        return
    end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) or not (IsInGuild and IsInGuild()) then
        wipe(Clan.intelQueue)
        return
    end
    local pkt = table.remove(Clan.intelQueue, 1)
    if not pkt then
        return
    end
    local sendFn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if sendFn and type(pkt) == "string" and #pkt <= Clan.MAX_PAYLOAD_BYTES and not pkt:find("[%c|]") then
        local ok, result = pcall(sendFn, Clan.PREFIX, pkt, "GUILD")
        if ok and Enum and Enum.SendAddonMessageResult and type(result) == "number" then
            for name, value in pairs(Enum.SendAddonMessageResult) do
                if value == result and name:find("Throttle") then
                    RecordClanThrottleStrike(Clan)
                    if Clan.isStoppedThisSession then
                        wipe(Clan.intelQueue)
                        return
                    end
                end
            end
        end
    end
    if #Clan.intelQueue > 0 then
        Clan._intelDrainScheduled = true
        C_Timer.After(1.4, DrainIntelQueue)
    end
end

local function EnqueueIntelPacket(payload)
    if type(payload) ~= "string" or payload == "" or #payload > Clan.MAX_PAYLOAD_BYTES then
        return false
    end
    if payload:find("[%c|]") then
        return false
    end
    if Clan.isStoppedThisSession or not (ns.db and ns.db.settings and ns.db.settings.clanSync) or not (IsInGuild and IsInGuild()) then
        return false
    end
    for _, existing in ipairs(Clan.intelQueue) do
        if existing == payload then
            return true
        end
    end
    if #Clan.intelQueue >= 18 then
        table.remove(Clan.intelQueue, 1)
    end
    table.insert(Clan.intelQueue, payload)
    if not Clan._intelDrainScheduled then
        Clan._intelDrainScheduled = true
        C_Timer.After(0.35, DrainIntelQueue)
    end
    return true
end

local function EvaluateRankRule(isGM, isNativeOfficer, rankIndex, rankName, mode, maxRank)
    if isGM then
        return true
    end
    if mode == "ALL" then
        return true
    end
    if mode == "OFFICERS" then
        if isNativeOfficer ~= nil then
            return isNativeOfficer == true
        end
        if rankIndex ~= nil and rankIndex <= 2 then
            return true
        end
        if type(rankName) == "string" and rankName ~= "" then
            local rn = rankName:lower()
            if rn:find("officer", 1, true) or rn:find("oficial", 1, true)
                or rn:find("leader", 1, true) or rn:find("lider", 1, true)
                or rn:find("guild master", 1, true) or rn == "gm"
            then
                return true
            end
        end
        return false
    end
    if mode == "RANK" then
        return rankIndex ~= nil and rankIndex <= (tonumber(maxRank) or 0)
    end
    return false
end

function Clan:IsGuildLeader()
    if not (IsInGuild and IsInGuild()) then
        return false
    end
    if IsGuildLeader and Safe.Value(Safe.Call(IsGuildLeader)) == true then
        return true
    end
    local info = Store and Store.guildInfo
    if info and info.isGuildLeader == true then
        return true
    end
    if info and info.myRankIndex == 0 then
        return true
    end
    if C_GuildInfo and C_GuildInfo.GetGuildRankOrder and UnitGUID then
        local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))
        if myGuid then
            local rankOrder = Safe.Number(Safe.Call(C_GuildInfo.GetGuildRankOrder, myGuid))
            if rankOrder == 1 then
                return true
            end
        end
    end
    return false
end

function Clan:GetMemberGuildRank(lookupKey)
    if not (IsInGuild and IsInGuild()) or not lookupKey or lookupKey == "" then
        return nil, nil, nil, nil
    end
    local rosterRanks = Store and Store.guildRosterRanks
    local r = rosterRanks and rosterRanks[lookupKey]
    if type(r) == "table" and r.rankIndex ~= nil then
        return r.rankIndex, r.rankName, r.guid, r.rosterIndex
    end
    local liveRow = Store and Store.socialByLookup and Store.socialByLookup[lookupKey]
    if liveRow and liveRow.sources and liveRow.sources.guild == true and liveRow.rankIndex ~= nil then
        return liveRow.rankIndex, liveRow.rankName, liveRow.guid, nil
    end
    if GetNumGuildMembers and GetGuildRosterInfo then
        local total = Safe.Number(Safe.Call(GetNumGuildMembers)) or 0
        for i = 1, total do
            local okG, fullName, rankName, rankIndex, _, _, _, _, _, _, _, _, _, _, _, _, _, guid = pcall(GetGuildRosterInfo, i)
            if okG and fullName then
                local cleanName = Safe.String(fullName)
                if cleanName then
                    local lKey
                    if Compat.ParseCharacterFields then
                        lKey = Compat.ParseCharacterFields(cleanName)
                    else
                        local p = Compat.ParseCharacterName(cleanName)
                        lKey = p and p.lookupKey
                    end
                    if lKey == lookupKey then
                        return Safe.Number(rankIndex), Safe.String(rankName) or "", Safe.String(guid), i
                    end
                end
            end
        end
    end
    return nil, nil, nil, nil
end

local function ReadRankInviteFlag(rankOrder)
    if not (C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags and rankOrder and rankOrder >= 1) then
        return nil
    end
    local ok, a, _, _, _, _, _, g = pcall(C_GuildInfo.GuildControlGetRankFlags, rankOrder)
    if not ok then
        return nil
    end
    local opt1 = type(_G.GUILDCONTROL_OPTION1) == "string" and _G.GUILDCONTROL_OPTION1:lower() or ""
    local isRetailOrder = opt1 ~= "" and (
        opt1:find("chat", 1, true)
        or opt1:find("bate-papo", 1, true)
        or opt1:find("hermandad", 1, true)
        or opt1:find("ouvir", 1, true)
        or opt1:find("listen", 1, true)
        or opt1:find("escuchar", 1, true)
    )
    if type(a) == "table" then
        local n = #a
        if n <= 0 then
            return nil
        end
        local idx = (n >= 15 or isRetailOrder) and 7 or 1
        if a[idx] ~= nil then
            return Safe.Value(a[idx]) == true
        end
        return nil
    elseif type(a) == "boolean" then
        if isRetailOrder and g ~= nil then
            return Safe.Value(g) == true
        end
        return Safe.Value(a) == true
    end
    return nil
end

--- Fail-closed verification of whether the active character is actually permitted to invite players to the guild.
function Clan:CanInviteToGuild(rankIndexOverride)
    if not (IsInGuild and Safe.Value(Safe.Call(IsInGuild)) == true) then
        return false
    end
    if self:IsGuildLeader() then
        return true
    end
    local myIdx = rankIndexOverride
    if myIdx == nil then
        local info = Store and Store.guildInfo
        myIdx = info and info.myRankIndex
    end
    if myIdx == nil then
        local _, myKey = ResolveSelfIdentity()
        if myKey then
            myIdx = self:GetMemberGuildRank(myKey)
        end
    end
    if myIdx == nil and C_GuildInfo and C_GuildInfo.GetGuildRankOrder and UnitGUID then
        local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))
        if myGuid then
            local rankOrder = Safe.Number(Safe.Call(C_GuildInfo.GetGuildRankOrder, myGuid))
            if rankOrder and rankOrder >= 1 then
                myIdx = rankOrder - 1
            end
        end
    end
    if myIdx == 0 then
        return true
    end

    local clubApproved = nil
    if C_Club and C_Club.GetGuildClubId and C_Club.GetClubPrivileges then
        local clubId = Safe.Call(C_Club.GetGuildClubId)
        if clubId then
            local priv = Safe.Call(C_Club.GetClubPrivileges, clubId)
            if type(priv) == "table" and priv.canSendInvitation ~= nil then
                local allow = Safe.Value(priv.canSendInvitation) == true
                if not allow then
                    return false
                end
                clubApproved = true
            end
        end
    end

    local flagApproved = nil
    if myIdx ~= nil then
        local rf = ReadRankInviteFlag(myIdx + 1)
        if rf == false then
            return false
        elseif rf == true then
            flagApproved = true
        end
    end

    local apiApproved = nil
    if C_GuildInfo and C_GuildInfo.CanGuildInvite then
        if Safe.Value(Safe.Call(C_GuildInfo.CanGuildInvite)) ~= true then
            return false
        end
        apiApproved = true
    end
    if CanGuildInvite then
        if Safe.Value(Safe.Call(CanGuildInvite)) ~= true then
            return false
        end
        apiApproved = true
    end

    if myIdx == nil and not clubApproved and not flagApproved then
        return false
    end
    return (clubApproved == true) or (flagApproved == true) or (apiApproved == true)
end

function Clan:GetSelfGuildRank()
    local inGuild = (IsInGuild and Safe.Value(Safe.Call(IsInGuild)) == true) or false
    local info = Store and Store.guildInfo or {}
    local isGM = self:IsGuildLeader()
    local myIdx = info.myRankIndex
    local myName = info.myRankName
    if inGuild and myIdx == nil then
        local _, myKey = ResolveSelfIdentity()
        if myKey then
            local idx, rName = self:GetMemberGuildRank(myKey)
            myIdx = idx
            myName = rName or myName
        end
    end
    if inGuild and myIdx == nil and C_GuildInfo and C_GuildInfo.GetGuildRankOrder and UnitGUID then
        local myGuid = Safe.String(Safe.Call(UnitGUID, "player"))
        if myGuid then
            local rankOrder = Safe.Number(Safe.Call(C_GuildInfo.GetGuildRankOrder, myGuid))
            if rankOrder and rankOrder >= 1 then
                myIdx = rankOrder - 1
            end
        end
    end
    if inGuild and (not myName or myName == "") and myIdx ~= nil and GuildControlGetRankName then
        myName = Safe.String(Safe.Call(GuildControlGetRankName, myIdx + 1)) or myName
    end

    local canEditOfficerNote = inGuild and ((C_GuildInfo and C_GuildInfo.CanEditOfficerNote and Safe.Value(Safe.Call(C_GuildInfo.CanEditOfficerNote)) == true)
        or (CanEditOfficerNote and Safe.Value(Safe.Call(CanEditOfficerNote)) == true) or false)
    local canViewOfficerNote = inGuild and ((C_GuildInfo and C_GuildInfo.CanViewOfficerNote and Safe.Value(Safe.Call(C_GuildInfo.CanViewOfficerNote)) == true)
        or (CanViewOfficerNote and Safe.Value(Safe.Call(CanViewOfficerNote)) == true) or false)
    local canEditMOTD = inGuild and ((CanEditMOTD and Safe.Value(Safe.Call(CanEditMOTD)) == true)
        or (C_GuildInfo and C_GuildInfo.CanEditMOTD and Safe.Value(Safe.Call(C_GuildInfo.CanEditMOTD)) == true) or false)
    local canEditGuildInfo = inGuild and ((CanEditGuildInfo and Safe.Value(Safe.Call(CanEditGuildInfo)) == true)
        or (C_GuildInfo and C_GuildInfo.CanEditGuildInfo and Safe.Value(Safe.Call(C_GuildInfo.CanEditGuildInfo)) == true) or false)
    local canEditPublicNote = inGuild and ((CanEditPublicNote and Safe.Value(Safe.Call(CanEditPublicNote)) == true)
        or (C_GuildInfo and C_GuildInfo.CanEditPublicNote and Safe.Value(Safe.Call(C_GuildInfo.CanEditPublicNote)) == true) or false)
    local canInvite = inGuild and self:CanInviteToGuild(myIdx) or false
    local canPromote = inGuild and ((C_GuildInfo and C_GuildInfo.CanGuildPromote and Safe.Value(Safe.Call(C_GuildInfo.CanGuildPromote)) == true)
        or (CanGuildPromote and Safe.Value(Safe.Call(CanGuildPromote)) == true) or false)
    local canDemote = inGuild and ((C_GuildInfo and C_GuildInfo.CanGuildDemote and Safe.Value(Safe.Call(C_GuildInfo.CanGuildDemote)) == true)
        or (CanGuildDemote and Safe.Value(Safe.Call(CanGuildDemote)) == true) or false)
    local canEditCalendar = inGuild and ((CanEditGuildEvent and Safe.Value(Safe.Call(CanEditGuildEvent)) == true) or false)

    return {
        inGuild = inGuild,
        rankIndex = myIdx,
        rankName = myName or "",
        isGuildLeader = isGM,
        isOfficer = isGM or canEditOfficerNote or canEditMOTD or canEditGuildInfo or IsPlayerGuildOfficer(),
        canEditMOTD = canEditMOTD,
        canEditGuildInfo = canEditGuildInfo,
        canEditOfficerNote = canEditOfficerNote,
        canViewOfficerNote = canViewOfficerNote,
        canEditPublicNote = canEditPublicNote,
        canInvite = canInvite,
        canPromote = canPromote,
        canDemote = canDemote,
        canEditCalendar = canEditCalendar,
    }
end

function Clan:GetGuildRanks()
    local ranks = {}
    if not (IsInGuild and IsInGuild()) then
        return ranks
    end
    local countsTotal = {}
    local countsOnline = {}
    local nameFallback = {}
    if Store and type(Store.guildRosterRanks) == "table" then
        for _, m in pairs(Store.guildRosterRanks) do
            if type(m) == "table" and m.rankIndex ~= nil then
                local idx = m.rankIndex
                countsTotal[idx] = (countsTotal[idx] or 0) + 1
                if m.online then
                    countsOnline[idx] = (countsOnline[idx] or 0) + 1
                end
                if m.rankName and m.rankName ~= "" and not nameFallback[idx] then
                    nameFallback[idx] = m.rankName
                end
            end
        end
    end

    local numRanks = GuildControlGetNumRanks and Safe.Number(Safe.Call(GuildControlGetNumRanks)) or 0
    if numRanks and numRanks > 0 then
        for orderIdx = 1, math.min(10, numRanks) do
            local rIdx = orderIdx - 1
            local rName = (GuildControlGetRankName and Safe.String(Safe.Call(GuildControlGetRankName, orderIdx))) or nameFallback[rIdx] or (L["Rank"] .. " " .. tostring(orderIdx))
            table.insert(ranks, {
                rankOrder = orderIdx,
                rankIndex = rIdx,
                name = rName,
                totalMembers = countsTotal[rIdx] or 0,
                onlineMembers = countsOnline[rIdx] or 0,
                isLeader = (rIdx == 0),
            })
        end
    else
        local maxSeen = -1
        for idx in pairs(nameFallback) do
            if idx > maxSeen then maxSeen = idx end
        end
        for rIdx = 0, math.max(0, maxSeen) do
            if nameFallback[rIdx] or (countsTotal[rIdx] or 0) > 0 then
                table.insert(ranks, {
                    rankOrder = rIdx + 1,
                    rankIndex = rIdx,
                    name = nameFallback[rIdx] or (rIdx == 0 and L["Guild Leader"] or (L["Rank"] .. " " .. tostring(rIdx + 1))),
                    totalMembers = countsTotal[rIdx] or 0,
                    onlineMembers = countsOnline[rIdx] or 0,
                    isLeader = (rIdx == 0),
                })
            end
        end
    end
    return ranks
end

local function GetRankLabelByIndex(ranks, rankIdx)
    local target = tonumber(rankIdx) or 0
    for _, r in ipairs(ranks or {}) do
        if r.rankIndex == target then
            return r.name
        end
    end
    return (L["Rank"] or "Rank") .. " " .. tostring(target + 1)
end

local function IsSenderAuthorizedForPolicy(self, lookupKey, mode, maxRank)
    if not (IsInGuild and IsInGuild()) or not lookupKey or lookupKey == "" then
        return false
    end
    local total = GetNumGuildMembers and Safe.Number(Safe.Call(GetNumGuildMembers)) or 0
    local rankIdx, rankName = self:GetMemberGuildRank(lookupKey)
    if rankIdx == nil then
        -- Grace only while roster hasn't hydrated at login
        return (not total or total <= 0)
    end
    return EvaluateRankRule(rankIdx == 0, nil, rankIdx, rankName, mode, maxRank)
end

function Clan:GetGuildHierarchyPolicy()
    local bucket = Store:GetClanScopeData()
    local h = bucket.hierarchy or {}
    return {
        rev = h.rev or 0,
        updatedAt = h.updatedAt or 0,
        updatedBy = h.updatedBy or "",
        diplomacyMode = (h.diplomacyMode == "OFFICERS" or h.diplomacyMode == "RANK") and h.diplomacyMode or "LEADER",
        diplomacyMaxRank = math.max(0, math.min(9, tonumber(h.diplomacyMaxRank) or 1)),
        infoMode = (h.infoMode == "LEADER" or h.infoMode == "RANK" or h.infoMode == "ALL") and h.infoMode or "OFFICERS",
        infoMaxRank = math.max(0, math.min(9, tonumber(h.infoMaxRank) or 1)),
        eventModMode = (h.eventModMode == "LEADER" or h.eventModMode == "RANK") and h.eventModMode or "OFFICERS",
        eventModMaxRank = math.max(0, math.min(9, tonumber(h.eventModMaxRank) or 1)),
        allianceMinRank = (tonumber(h.allianceMinRank) and tonumber(h.allianceMinRank) >= 0) and math.min(9, tonumber(h.allianceMinRank)) or -1,
    }
end

function Clan:CanConfigureHierarchy()
    return self:IsGuildLeader()
end

function Clan:GetRuleAuthoritySummary(mode, maxRank)
    if mode == "ALL" then
        return L["All Guild Members"]
    elseif mode == "OFFICERS" then
        return L["Leader & Game Officers"]
    elseif mode == "RANK" then
        local rName = GetRankLabelByIndex(self:GetGuildRanks(), maxRank or 1)
        return string.format(L["Up to Rank: %s"], rName)
    end
    return L["Guild Leader Only"]
end

function Clan:GetDiplomacyAuthoritySummary()
    local pol = self:GetGuildHierarchyPolicy()
    return self:GetRuleAuthoritySummary(pol.diplomacyMode, pol.diplomacyMaxRank)
end

function Clan:CanManageDiplomacy()
    if not (IsInGuild and IsInGuild()) then
        return false, L["No guild"]
    end
    local selfRank = self:GetSelfGuildRank()
    local pol = self:GetGuildHierarchyPolicy()
    local allowed = EvaluateRankRule(selfRank.isGuildLeader, selfRank.isOfficer, selfRank.rankIndex, selfRank.rankName, pol.diplomacyMode, pol.diplomacyMaxRank)
    return allowed, self:GetRuleAuthoritySummary(pol.diplomacyMode, pol.diplomacyMaxRank)
end

function Clan:CanModerateEvents()
    if not (IsInGuild and IsInGuild()) then
        return false
    end
    local selfRank = self:GetSelfGuildRank()
    local pol = self:GetGuildHierarchyPolicy()
    return EvaluateRankRule(selfRank.isGuildLeader, selfRank.isOfficer, selfRank.rankIndex, selfRank.rankName, pol.eventModMode, pol.eventModMaxRank)
end

function Clan:CanEditClanManagement()
    if not (IsInGuild and IsInGuild()) then
        return false, false
    end
    local selfRank = self:GetSelfGuildRank()
    local pol = self:GetGuildHierarchyPolicy()
    local allowed = EvaluateRankRule(selfRank.isGuildLeader, selfRank.isOfficer, selfRank.rankIndex, selfRank.rankName, pol.infoMode, pol.infoMaxRank)
    return allowed, selfRank.isOfficer
end

function Clan:SaveGuildHierarchyPolicy(patch)
    if not (IsInGuild and IsInGuild()) then
        ns:Print(L["No guild"])
        return false
    end
    if not self:IsGuildLeader() then
        ns:Print(L["Only the Guild Leader can configure Guild Hierarchy & Rank Permissions."])
        return false
    end
    local bucket = Store:GetClanScopeData()
    local h = bucket.hierarchy
    if type(patch) == "table" then
        if patch.diplomacyMode == "LEADER" or patch.diplomacyMode == "OFFICERS" or patch.diplomacyMode == "RANK" then
            h.diplomacyMode = patch.diplomacyMode
        end
        if patch.diplomacyMaxRank ~= nil then
            h.diplomacyMaxRank = math.max(0, math.min(9, tonumber(patch.diplomacyMaxRank) or 1))
        end
        if patch.infoMode == "LEADER" or patch.infoMode == "OFFICERS" or patch.infoMode == "RANK" or patch.infoMode == "ALL" then
            h.infoMode = patch.infoMode
            if bucket.clanInfo then
                bucket.clanInfo.editMode = (h.infoMode == "ALL") and "ALL" or "OFFICERS"
            end
        end
        if patch.infoMaxRank ~= nil then
            h.infoMaxRank = math.max(0, math.min(9, tonumber(patch.infoMaxRank) or 1))
        end
        if patch.eventModMode == "LEADER" or patch.eventModMode == "OFFICERS" or patch.eventModMode == "RANK" then
            h.eventModMode = patch.eventModMode
        end
        if patch.eventModMaxRank ~= nil then
            h.eventModMaxRank = math.max(0, math.min(9, tonumber(patch.eventModMaxRank) or 1))
        end
        if patch.allianceMinRank ~= nil then
            local ar = tonumber(patch.allianceMinRank)
            h.allianceMinRank = (ar and ar >= 0 and ar <= 9) and ar or -1
        end
    end

    local nextRev = math.max(time(), (h.rev or 0) + 1)
    h.rev = nextRev
    h.updatedAt = time()
    h.updatedBy = ResolveSelfIdentity()

    local tok = ComputeGuildScopeToken()
    if tok ~= "" and ns.db and ns.db.settings and ns.db.settings.clanSync then
        EnqueueIntelPacket(("CHIR~%s~%d~%s~%d~%s~%d~%s~%d~%d"):format(
            tok,
            nextRev,
            h.diplomacyMode,
            h.diplomacyMaxRank,
            h.infoMode,
            h.infoMaxRank,
            h.eventModMode,
            h.eventModMaxRank,
            h.allianceMinRank
        ))
    end
    ns:Emit("CLAN_UPDATED")
    ns:Emit("CLAN_DIPLOMACY_UPDATED")
    ns:Emit("CLAN_HIERARCHY_UPDATED")
    return true
end

function Clan:PromoteMember(lookupKey, targetName, targetGuid)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        ns:Print(L["Unavailable during combat."])
        return false
    end
    local selfRank = self:GetSelfGuildRank()
    if not selfRank.canPromote and not selfRank.isGuildLeader then
        ns:Print(L["Your guild rank does not have permission to promote members."])
        return false
    end
    local curIdx, _, resolvedGuid = self:GetMemberGuildRank(lookupKey)
    local guid = targetGuid or resolvedGuid
    if curIdx and curIdx <= 1 then
        ns:Print(L["Cannot promote to Guild Leader using quick promote."])
        return false
    end
    if C_GuildInfo and C_GuildInfo.SetGuildRankOrder and guid and curIdx and curIdx > 1 then
        local nextOrder = curIdx
        local allowed = (not C_GuildInfo.IsGuildRankAssignmentAllowed) or Safe.Value(Safe.Call(C_GuildInfo.IsGuildRankAssignmentAllowed, guid, nextOrder)) == true
        if allowed then
            local ok = pcall(C_GuildInfo.SetGuildRankOrder, guid, nextOrder)
            if ok then
                if C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
                return true
            end
        end
    end
    if _G.GuildPromote and targetName and targetName ~= "" then
        local ok = pcall(_G.GuildPromote, targetName)
        if ok then
            if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
            return true
        end
    end
    return false
end

function Clan:DemoteMember(lookupKey, targetName, targetGuid)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        ns:Print(L["Unavailable during combat."])
        return false
    end
    local selfRank = self:GetSelfGuildRank()
    if not selfRank.canDemote and not selfRank.isGuildLeader then
        ns:Print(L["Your guild rank does not have permission to demote members."])
        return false
    end
    local curIdx, _, resolvedGuid = self:GetMemberGuildRank(lookupKey)
    local guid = targetGuid or resolvedGuid
    if curIdx and curIdx == 0 then
        ns:Print(L["Cannot demote the Guild Leader."])
        return false
    end
    local ranks = self:GetGuildRanks()
    local maxIdx = (#ranks > 0) and (#ranks - 1) or 9
    if C_GuildInfo and C_GuildInfo.SetGuildRankOrder and guid and curIdx ~= nil and curIdx < maxIdx then
        local nextOrder = curIdx + 2
        local allowed = (not C_GuildInfo.IsGuildRankAssignmentAllowed) or Safe.Value(Safe.Call(C_GuildInfo.IsGuildRankAssignmentAllowed, guid, nextOrder)) == true
        if allowed then
            local ok = pcall(C_GuildInfo.SetGuildRankOrder, guid, nextOrder)
            if ok then
                if C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
                return true
            end
        end
    end
    if _G.GuildDemote and targetName and targetName ~= "" then
        local ok = pcall(_G.GuildDemote, targetName)
        if ok then
            if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
            return true
        end
    end
    return false
end

function Clan:SetMemberRank(lookupKey, targetGuid, targetRankIndex)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        ns:Print(L["Unavailable during combat."])
        return false
    end
    local _, _, resolvedGuid = self:GetMemberGuildRank(lookupKey)
    local guid = targetGuid or resolvedGuid
    local targetIdx = tonumber(targetRankIndex)
    if not (guid and targetIdx and targetIdx >= 1) then
        return false
    end
    local order = targetIdx + 1
    if C_GuildInfo and C_GuildInfo.SetGuildRankOrder then
        if C_GuildInfo.IsGuildRankAssignmentAllowed and Safe.Value(Safe.Call(C_GuildInfo.IsGuildRankAssignmentAllowed, guid, order)) ~= true then
            ns:Print(L["Your guild rank cannot assign that rank."])
            return false
        end
        local ok = pcall(C_GuildInfo.SetGuildRankOrder, guid, order)
        if ok then
            if C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
            return true
        end
    end
    return false
end

function Clan:SetMemberPublicNote(lookupKey, rawNote)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        ns:Print(L["Unavailable during combat."])
        return false
    end
    if not self:CanEditMyGuildNote() then
        ns:Print(L["Your guild rank cannot edit Guild Public Notes."])
        return false
    end
    local _, _, _, rosterIdx = self:GetMemberGuildRank(lookupKey)
    if not rosterIdx then
        ns:Print(L["Guild roster not loaded yet."])
        return false
    end
    local noteText = TruncateUtf8Bytes(Compat.CleanInput and Compat.CleanInput(rawNote or "") or tostring(rawNote or ""), 31)
    local ok = false
    if C_GuildInfo and C_GuildInfo.SetNote then
        ok = pcall(C_GuildInfo.SetNote, rosterIdx, noteText, true)
    elseif GuildRosterSetPublicNote then
        ok = pcall(GuildRosterSetPublicNote, rosterIdx, noteText)
    end
    if ok then
        if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
        ns:Emit("CLAN_UPDATED")
        return true
    end
    return false
end

function Clan:CanManageAlliance()
    if not (IsInGuild and IsInGuild()) then
        return false
    end
    if self:IsGuildLeader() then
        return true
    end
    local _, myKey = ResolveSelfIdentity()
    if myKey then
        local bucket = Store:GetClanScopeData()
        if bucket.alliance and bucket.alliance.managers and bucket.alliance.managers[myKey] == true then
            return true
        end
    end
    return false
end

function Clan:GetAllianceConfig()
    local bucket = Store:GetClanScopeData()
    return bucket.alliance or {}
end

function Clan:SaveAllianceConfig(enabled, name, token, accessMode)
    if not self:CanManageAlliance() then
        ns:Print(L["Only the Guild Leader or appointed Alliance Managers can configure the Alliance."])
        return false
    end
    local bucket = Store:GetClanScopeData()
    bucket.alliance = bucket.alliance or {}
    local nextRev = math.max(time(), (bucket.alliance.rev or 0) + 1)
    bucket.alliance.enabled = enabled and true or false
    bucket.alliance.name = Compat.CleanPayloadField(name or "", 40)
    bucket.alliance.token = Compat.CleanPayloadField(token or "", 32)
    bucket.alliance.accessMode = (accessMode == "ALL") and "ALL" or "WHITELIST"
    bucket.alliance.rev = nextRev
    bucket.alliance.updatedAt = time()

    local tok = ComputeGuildScopeToken()
    if tok ~= "" and ns.db and ns.db.settings and ns.db.settings.clanSync then
        EnqueueIntelPacket(("ALLC~%s~%d~%s~%s~%s~%s"):format(
            tok,
            nextRev,
            bucket.alliance.enabled and "1" or "0",
            bucket.alliance.accessMode,
            bucket.alliance.name,
            bucket.alliance.token
        ))
    end
    ns:Emit("CLAN_UPDATED")
    ns:Emit("ALLIANCE_UPDATED")
    return true
end

function Clan:SetMemberAllianceAccess(lookupKey, allowed, asManager)
    if not self:CanManageAlliance() then
        return false
    end
    if not lookupKey or lookupKey == "" then return false end
    local bucket = Store:GetClanScopeData()
    bucket.alliance = bucket.alliance or {}
    bucket.alliance.whitelist = bucket.alliance.whitelist or {}
    bucket.alliance.managers = bucket.alliance.managers or {}
    if allowed then
        bucket.alliance.whitelist[lookupKey] = true
    else
        bucket.alliance.whitelist[lookupKey] = nil
    end
    if self:IsGuildLeader() then
        if asManager then
            bucket.alliance.managers[lookupKey] = true
        else
            bucket.alliance.managers[lookupKey] = nil
        end
    end
    ns:Emit("CLAN_UPDATED")
    ns:Emit("ALLIANCE_UPDATED")
    return true
end

function Clan:IsMemberAllianceAuthorized(lookupKey)
    local demoInGuild = ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive()
        and Store and Store.guildInfo and Store.guildInfo.inGuild
    if not (demoInGuild or (IsInGuild and IsInGuild())) then
        return false
    end
    local bucket = Store:GetClanScopeData()
    local all = bucket.alliance
    if not all or not all.enabled then
        return false
    end
    if all.accessMode == "ALL" then
        return true
    end
    if not lookupKey or lookupKey == "" then
        if self:IsGuildLeader() then
            return true
        end
        local _, myKey = ResolveSelfIdentity()
        lookupKey = myKey
    elseif Compat.IsMe and Compat.IsMe(lookupKey) and self:IsGuildLeader() then
        return true
    end
    if lookupKey and lookupKey ~= "" then
        if all.managers and all.managers[lookupKey] == true then
            return true
        end
        if all.whitelist and all.whitelist[lookupKey] == true then
            return true
        end
        local mRankIdx = self:GetMemberGuildRank(lookupKey)
        if mRankIdx == 0 then
            return true
        end
        local minRank = bucket.hierarchy and tonumber(bucket.hierarchy.allianceMinRank)
        if minRank and minRank >= 0 and mRankIdx ~= nil and mRankIdx <= minRank then
            return true
        end
    end
    return false
end

function Clan:GetGuildMembersWithAllianceStatus()
    local out = {}
    local bucket = Store:GetClanScopeData()
    local all = bucket.alliance or {}
    local wl = all.whitelist or {}
    local mgrs = all.managers or {}
    local minRank = bucket.hierarchy and tonumber(bucket.hierarchy.allianceMinRank)

    local _, myKey = ResolveSelfIdentity()

    if type(Store.social) == "table" then
        for _, m in pairs(Store.social) do
            if type(m) == "table" and m.sources and m.sources.guild == true and m.lookupKey then
                local mRankIdx = m.rankIndex
                if mRankIdx == nil and Store.guildRosterRanks and Store.guildRosterRanks[m.lookupKey] then
                    mRankIdx = Store.guildRosterRanks[m.lookupKey].rankIndex
                end
                local byRank = (mRankIdx == 0) or (minRank ~= nil and minRank >= 0 and mRankIdx ~= nil and mRankIdx <= minRank)
                table.insert(out, {
                    lookupKey = m.lookupKey,
                    displayName = m.displayName or m.name or "?",
                    classFile = m.classFile,
                    level = m.level or 0,
                    rank = m.rankName or m.rank or "",
                    rankIndex = mRankIdx,
                    authorized = (all.accessMode == "ALL") or (wl[m.lookupKey] == true) or (mgrs[m.lookupKey] == true) or byRank,
                    isEffectiveAuthorized = (all.enabled == true) and ((all.accessMode == "ALL") or (wl[m.lookupKey] == true) or (mgrs[m.lookupKey] == true) or byRank),
                    isManager = mgrs[m.lookupKey] == true,
                    isSelf = (m.lookupKey == myKey),
                })
            end
        end
    end

    table.sort(out, function(a, b)
        local aMgr, bMgr = (a.isManager == true), (b.isManager == true)
        if aMgr ~= bMgr then
            return aMgr
        end
        local aAuth, bAuth = (a.authorized == true), (b.authorized == true)
        if aAuth ~= bAuth then
            return aAuth
        end
        return (a.displayName or "") < (b.displayName or "")
    end)
    return out
end

local function CollectExternalAllianceRecipients(self, maxCount)
    local targets = {}
    local seen = {}
    local limit = maxCount or 6
    local myGuildNorm = NormalizeGuildKey((Store.guildInfo and Store.guildInfo.name) or "")
    local myFaction = Compat.PlayerFaction and Compat.PlayerFaction() or nil

    local function PushTarget(rawName, guildName, row)
        if #targets >= limit then return end
        if not guildName or guildName == "" or not self:IsAlliedGuild(guildName) then return end
        if myGuildNorm ~= "" and NormalizeGuildKey(guildName) == myGuildNorm then return end
        local foreverClean = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(rawName)) or rawName
        local clean = Compat.CleanPayloadField and Compat.CleanPayloadField(foreverClean or "", 40) or Safe.String(foreverClean)
        if not clean or clean == "" or Compat.IsMe(clean) then return end
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(clean)
        local key = (parsed and parsed.lookupKey) or clean:lower()
        local socRow = (row and row.faction) and row or (Store and Store.socialByLookup and Store.socialByLookup[key])
        if socRow then
            if socRow.samePool == false then return end
            if myFaction and socRow.faction and socRow.faction ~= "" and socRow.faction ~= myFaction then return end
        end
        if seen[key] then return end
        seen[key] = true
        table.insert(targets, clean)
    end

    if type(Store.social) == "table" then
        for _, row in pairs(Store.social) do
            if #targets >= limit then break end
            if type(row) == "table" and row.online and not (row.sources and row.sources.guild) then
                PushTarget(row.characterName or row.displayName, row.guild, row)
            end
        end
    end

    if type(Store.nearby) == "table" then
        local now = time()
        for _, nRow in pairs(Store.nearby) do
            if #targets >= limit then break end
            if type(nRow) == "table" and (now - (nRow.lastSeen or 0)) <= 600 then
                PushTarget(nRow.displayName, nRow.guild, nRow)
            end
        end
    end

    return targets
end

function Clan:SendAllianceChat(rawText)
    if not (IsInGuild and IsInGuild()) then
        ns:Print(L["No guild"])
        return false
    end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
        if ns.BuildSettingsLink then
            ns:Print("%s %s", L["Enable Clan guild sync (opt-in) in Settings or above to sync with guildmates."], ns:BuildSettingsLink("general", "guild"))
        else
            ns:Print(L["Enable Clan guild sync (opt-in) in Settings or above to sync with guildmates."])
        end
        return false
    end
    if not self:IsMemberAllianceAuthorized() then
        ns:Print(L["You do not have permission to use Alliance Chat."])
        return false
    end
    local cleanText = Compat.CleanPayloadField(rawText or "", 120)
    if cleanText == "" then return false end

    local myGuild = Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
    local myName = ResolveSelfIdentity()
    local _, myClass = Safe.Call(UnitClass, "player")
    local msgId = ("a%d_%d"):format(time() % 100000, math.random(10, 99))

    local payload = string.format(
        "ALM~%s~%s~%s~%s~%s",
        Compat.CleanPayloadField(myGuild, 32),
        Compat.CleanPayloadField(myName, 36),
        myClass or "",
        cleanText,
        msgId
    )
    local sent = self:SendGuildSync(payload)
    if not sent then
        ns:Print(L["Please wait a moment before sending another alliance message."])
        return false
    end

    for _, recipient in ipairs(CollectExternalAllianceRecipients(self, 6)) do
        SendExternalLFGPacket(self, payload, "WHISPER", recipient)
    end
    return true, msgId
end

function Clan:IsAlliedGuild(rawGuildName)
    if not rawGuildName or rawGuildName == "" then return false end
    local stance = self:LookupGuildStance(rawGuildName)
    if stance == "ALLY" then return true end
    local bucket = Store:GetClanScopeData()
    local norm = NormalizeGuildKey(rawGuildName)
    if bucket.alliance and bucket.alliance.alliedGuilds and bucket.alliance.alliedGuilds[norm] then
        return true
    end
    return false
end

function Clan:BroadcastScoutAlert(targetName, targetGuild, level, classFile, zone, coordsText)
    if not targetName or targetName == "" then return false end
    local cleanName = Compat.CleanPayloadField(targetName, 32)
    local cleanGuild = Compat.CleanPayloadField(targetGuild or "", 32)
    local cleanZone = Compat.CleanPayloadField(zone or "", 32)
    local cleanCoords = Compat.CleanPayloadField(coordsText or "", 16)
    local lvl = level or 0

    local guildTag = cleanGuild ~= "" and (" <" .. cleanGuild .. ">") or ""
    local lvlTag = lvl > 0 and (" (Lv " .. lvl .. ")") or ""
    local locTag = (cleanZone ~= "" and cleanCoords ~= "") and (" - " .. cleanZone .. " (" .. cleanCoords .. ")") or ""
    local chatMsg = string.format("[SocialCentral Scout] %s%s%s%s!", cleanName, guildTag, lvlTag, locTag)

    if IsInGuild and IsInGuild() then
        self:SendGuildSync("SCT~" .. cleanName .. "~" .. cleanGuild .. "~" .. lvl .. "~" .. (classFile or "") .. "~" .. cleanZone .. "~" .. cleanCoords)
    end

    ns:Print("|cffff4444%s|r", chatMsg)
    return true
end

function Clan:GetClanInfo()
    local bucket = Store:GetClanScopeData()
    local info = bucket.clanInfo or {}
    return {
        rev = info.rev or 0,
        updatedAt = info.updatedAt or 0,
        updatedBy = info.updatedBy or "",
        editMode = (info.editMode == "ALL") and "ALL" or "OFFICERS",
        summary = info.summary or "",
        schedule = info.schedule or "",
        rules = info.rules or "",
        contacts = info.contacts or "",
    }
end

function Clan:SaveClanInfo(summary, schedule, rules, contacts, editMode)
    if not (IsInGuild and IsInGuild()) then
        ns:Print(L["No guild"])
        return false
    end
    local canEdit, isOfficer = self:CanEditClanManagement()
    if not canEdit then
        ns:Print(L["Only guild officers can edit Clan Management right now."])
        return false
    end

    local bucket = Store:GetClanScopeData()
    local info = bucket.clanInfo
    local myName = ResolveSelfIdentity()
    local nextRev = math.max(time(), (info.rev or 0) + 1)

    info.summary = Compat.CleanPayloadField(summary or "", 60)
    info.schedule = Compat.CleanPayloadField(schedule or "", 55)
    info.rules = Compat.CleanPayloadField(rules or "", 115)
    info.contacts = Compat.CleanPayloadField(contacts or "", 60)
    if self:IsGuildLeader() and (editMode == "LEADER" or editMode == "OFFICERS" or editMode == "ALL") then
        info.editMode = (editMode == "ALL") and "ALL" or "OFFICERS"
        if bucket.hierarchy then
            bucket.hierarchy.infoMode = editMode
            bucket.hierarchy.rev = math.max(time(), (bucket.hierarchy.rev or 0) + 1)
            bucket.hierarchy.updatedAt = time()
            bucket.hierarchy.updatedBy = myName
        end
    elseif isOfficer and (editMode == "ALL" or editMode == "OFFICERS") then
        info.editMode = editMode
        if bucket.hierarchy and (bucket.hierarchy.infoMode == "ALL" or bucket.hierarchy.infoMode == "OFFICERS") then
            bucket.hierarchy.infoMode = editMode
        end
    end
    info.rev = nextRev
    info.updatedAt = time()
    info.updatedBy = myName

    local tok = ComputeGuildScopeToken()
    if tok ~= "" and ns.db and ns.db.settings and ns.db.settings.clanSync then
        EnqueueIntelPacket(("CINF~%s~%s~%d~%s~%s~%s"):format(
            tok,
            ns.version or "0.0.0",
            nextRev,
            info.editMode,
            info.summary,
            info.schedule
        ))
        EnqueueIntelPacket(("CINF2~%s~%d~%s~%s"):format(
            tok,
            nextRev,
            info.rules,
            info.contacts
        ))
        if self:IsGuildLeader() and bucket.hierarchy then
            local h = bucket.hierarchy
            EnqueueIntelPacket(("CHIR~%s~%d~%s~%d~%s~%d~%s~%d~%d"):format(
                tok,
                h.rev or nextRev,
                h.diplomacyMode or "LEADER",
                h.diplomacyMaxRank or 1,
                h.infoMode or "OFFICERS",
                h.infoMaxRank or 1,
                h.eventModMode or "OFFICERS",
                h.eventModMaxRank or 1,
                h.allianceMinRank or -1
            ))
        end
    end
    ns:Emit("CLAN_UPDATED")
    ns:Emit("CLAN_DIPLOMACY_UPDATED")
    ns:Emit("CLAN_HIERARCHY_UPDATED")
    return true
end

function Clan:LookupGuildStance(rawGuildName)
    local key = NormalizeGuildKey(rawGuildName)
    if key == "" then
        return nil, nil
    end
    local bucket = Store:GetClanScopeData()
    local entry = bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[key]
    if type(entry) == "table" and (entry.stance == "ALLY" or entry.stance == "ENEMY" or entry.stance == "NEUTRAL") then
        return entry.stance, entry
    end
    return nil, nil
end

function Clan:GetDiplomacyList(filterStance)
    local out = {}
    local bucket = Store:GetClanScopeData()
    local guilds = bucket.diplomacy and bucket.diplomacy.guilds or {}
    local rank = { ENEMY = 1, ALLY = 2, NEUTRAL = 3 }
    for _, entry in pairs(guilds) do
        if type(entry) == "table" and entry.name and entry.name ~= "" then
            if not filterStance or filterStance == "all" or entry.stance == filterStance then
                table.insert(out, entry)
            end
        end
    end
    table.sort(out, function(a, b)
        local ra, rb = rank[a.stance] or 9, rank[b.stance] or 9
        if ra ~= rb then return ra < rb end
        return (a.name or ""):lower() < (b.name or ""):lower()
    end)
    return out
end

function Clan:CanManageAlliedEventSharing()
    if not (IsInGuild and Safe.Value(Safe.Call(IsInGuild)) == true) then
        return false, L["No guild"]
    end
    local canDip, dipSummary = self:CanManageDiplomacy()
    local canAlly = self:CanManageAlliance()
    local allowed = (self:IsGuildLeader() or canDip or canAlly) == true
    return allowed, dipSummary or L["Guild Leader Only"]
end

function Clan:GetAlliedEventShareState(rawGuildName)
    local key = NormalizeGuildKey(rawGuildName)
    if key == "" then
        return "NONE", false, false, nil
    end
    local bucket = Store:GetClanScopeData()
    local entry = bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[key]
    if type(entry) ~= "table" or entry.stance ~= "ALLY" then
        return "NONE", false, false, nil
    end
    local ourAuth = (entry.shareEvents == true)
    local peerAuth = (entry.peerShareEvents == true)
    local state
    if ourAuth and peerAuth then
        state = "MUTUAL"
    elseif ourAuth then
        state = "PENDING_PEER"
    elseif peerAuth then
        state = "PENDING_US"
    else
        state = "OFF"
    end
    return state, ourAuth, peerAuth, entry
end

function Clan:IsAlliedEventSharingMutual(rawGuildName)
    local st = self:GetAlliedEventShareState(rawGuildName)
    return st == "MUTUAL"
end

function Clan:GetMutuallyAuthorizedAlliedGuilds()
    local allies = self:GetDiplomacyList("ALLY") or {}
    local mutualList = {}
    local mutualCount, pendingPeerCount, pendingUsCount = 0, 0, 0
    for i = 1, #allies do
        local g = allies[i]
        local st = self:GetAlliedEventShareState(g.name or g.key)
        if st == "MUTUAL" then
            mutualCount = mutualCount + 1
            mutualList[#mutualList + 1] = g
        elseif st == "PENDING_PEER" then
            pendingPeerCount = pendingPeerCount + 1
        elseif st == "PENDING_US" then
            pendingUsCount = pendingUsCount + 1
        end
    end
    return mutualList, mutualCount, pendingPeerCount, pendingUsCount, #allies
end

local function CollectAlliedGuildOnlineTargets(self, targetGuildName, maxCount)
    local targetKey = NormalizeGuildKey(targetGuildName)
    if targetKey == "" then return {} end
    local targets = {}
    local seen = {}
    local limit = maxCount or 4
    local myFaction = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    local now = time()
    local monoNow = GetTime and GetTime() or 0

    local function PushTarget(rawName, rowGuild, row)
        if #targets >= limit then return end
        if NormalizeGuildKey(rowGuild) ~= targetKey then return end
        local foreverClean = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(rawName)) or rawName
        local clean = Compat.CleanPayloadField and Compat.CleanPayloadField(foreverClean or "", 40) or Safe.String(foreverClean)
        if not clean or clean == "" or clean:find("|", 1, true) or Compat.IsMe(clean) then return end
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(clean)
        local key = (parsed and parsed.lookupKey) or clean:lower()
        local offUntil = ns.Chat and ns.Chat.sessionOfflineChars and ns.Chat.sessionOfflineChars[key]
        if offUntil and monoNow < offUntil then return end
        local socRow = (row and row.faction) and row or (Store and Store.socialByLookup and Store.socialByLookup[key])
        if socRow then
            if socRow.samePool == false or socRow.sameFaction == false then return end
            if myFaction and socRow.faction and socRow.faction ~= "" and socRow.faction ~= myFaction then return end
        end
        if seen[key] then return end
        seen[key] = true
        targets[#targets + 1] = clean
    end

    if type(Store.social) == "table" then
        for _, row in pairs(Store.social) do
            if #targets >= limit then break end
            if type(row) == "table" and row.online and not (row.sources and row.sources.guild) then
                PushTarget(row.characterName or row.displayName, row.guild, row)
            end
        end
    end
    if type(Store.nearby) == "table" then
        for _, nRow in pairs(Store.nearby) do
            if #targets >= limit then break end
            if type(nRow) == "table" and (now - (nRow.lastSeen or 0)) <= 600 then
                PushTarget(nRow.displayName, nRow.guild, nRow)
            end
        end
    end
    if type(self.externalLFG) == "table" then
        for _, eRow in pairs(self.externalLFG) do
            if #targets >= limit then break end
            if type(eRow) == "table" and (now - (eRow.updatedAt or 0)) <= 1200 then
                PushTarget(eRow.displayName, eRow.guild, eRow)
            end
        end
    end
    if Store and Store.GetWatchlistTable then
        for _, wRow in pairs(Store:GetWatchlistTable()) do
            if #targets >= limit then break end
            if type(wRow) == "table" and wRow.status == "online" and not Compat.IsGuildMember(wRow.displayName, wRow.guid, wRow.displayName) then
                PushTarget(wRow.displayName or wRow.id, wRow.guild, wRow)
            end
        end
    end
    return targets
end

local function CollectAuthorizedAlliedEventRecipients(self, maxCount)
    local targets = {}
    local seen = {}
    local limit = maxCount or 6
    local myGuildNorm = NormalizeGuildKey((Store.guildInfo and Store.guildInfo.name) or "")
    local myFaction = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    local now = time()

    local function PushTarget(rawName, guildName, row)
        if #targets >= limit then return end
        if not guildName or guildName == "" or not self:IsAlliedEventSharingMutual(guildName) then return end
        if myGuildNorm ~= "" and NormalizeGuildKey(guildName) == myGuildNorm then return end
        local foreverClean = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(rawName)) or rawName
        local clean = Compat.CleanPayloadField and Compat.CleanPayloadField(foreverClean or "", 40) or Safe.String(foreverClean)
        if not clean or clean == "" or Compat.IsMe(clean) then return end
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(clean)
        local key = (parsed and parsed.lookupKey) or clean:lower()
        local socRow = (row and row.faction) and row or (Store and Store.socialByLookup and Store.socialByLookup[key])
        if socRow then
            if socRow.samePool == false or socRow.sameFaction == false then return end
            if myFaction and socRow.faction and socRow.faction ~= "" and socRow.faction ~= myFaction then return end
        end
        if seen[key] then return end
        seen[key] = true
        targets[#targets + 1] = clean
    end

    if type(Store.social) == "table" then
        for _, row in pairs(Store.social) do
            if #targets >= limit then break end
            if type(row) == "table" and row.online and not (row.sources and row.sources.guild) then
                PushTarget(row.characterName or row.displayName, row.guild, row)
            end
        end
    end
    if type(Store.nearby) == "table" then
        for _, nRow in pairs(Store.nearby) do
            if #targets >= limit then break end
            if type(nRow) == "table" and (now - (nRow.lastSeen or 0)) <= 600 then
                PushTarget(nRow.displayName, nRow.guild, nRow)
            end
        end
    end
    if type(self.externalLFG) == "table" then
        for _, eRow in pairs(self.externalLFG) do
            if #targets >= limit then break end
            if type(eRow) == "table" and (now - (eRow.updatedAt or 0)) <= 1200 then
                PushTarget(eRow.displayName, eRow.guild, eRow)
            end
        end
    end
    return targets
end

function Clan:SendAlliedEventHandshake(targetGuildName, requestCatchup)
    if not (IsInGuild and Safe.Value(Safe.Call(IsInGuild)) == true) then return false end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return false end
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end

    local myGuild = Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 32)
    if myGuild == "" then return false end
    local myName = Compat.CleanPayloadField(ResolveSelfIdentity() or "", 36)
    local bucket = Store:GetClanScopeData()
    local allies = {}
    if targetGuildName and targetGuildName ~= "" then
        local k = NormalizeGuildKey(targetGuildName)
        local ent = bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[k]
        if type(ent) == "table" and ent.stance == "ALLY" then
            allies[1] = ent
        end
    else
        allies = self:GetDiplomacyList("ALLY") or {}
    end

    local monoNow = GetTime and GetTime() or 0
    local sentAny = false
    self._lastAlliedEvtReqAt = self._lastAlliedEvtReqAt or {}
    for _, ent in ipairs(allies) do
        local allyName = Compat.CleanPayloadField(ent.name or "", 32)
        if allyName ~= "" then
            local flag = (ent.shareEvents == true) and "1" or "0"
            local payload = ("AESH~%s~%s~%s~%s"):format(myGuild, allyName, flag, myName)
            local targets = CollectAlliedGuildOnlineTargets(self, allyName, 4)
            for _, recipient in ipairs(targets) do
                if SendExternalLFGPacket(self, payload, "WHISPER", recipient) then
                    sentAny = true
                end
            end
            if requestCatchup and self:IsAlliedEventSharingMutual(allyName) and #targets > 0 then
                local rKey = NormalizeGuildKey(allyName)
                if (monoNow - (self._lastAlliedEvtReqAt[rKey] or 0)) >= 15 then
                    self._lastAlliedEvtReqAt[rKey] = monoNow
                    local reqPayload = "AEVR~" .. myGuild
                    SendExternalLFGPacket(self, reqPayload, "WHISPER", targets[1])
                end
            end
        end
    end
    return sentAny
end

function Clan:RequestAlliedEventsSync()
    return self:SendAlliedEventHandshake(nil, true)
end

function Clan:SetAlliedEventSharing(rawGuildName, enabled)
    if not (IsInGuild and Safe.Value(Safe.Call(IsInGuild)) == true) then
        ns:Print(L["No guild"])
        return false
    end
    local canShare, authSummary = self:CanManageAlliedEventSharing()
    if not canShare then
        ns:Print(L["Only the Guild Leader or designated members (%s) can authorize Allied Event Sharing."]:format(authSummary or L["Guild Leader Only"]))
        return false
    end
    local cleanGuild = Compat.CleanPayloadField(rawGuildName or "", 40)
    local key = NormalizeGuildKey(cleanGuild)
    if cleanGuild == "" or key == "" then
        return false
    end
    local bucket = Store:GetClanScopeData()
    local existing = bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[key]
    local gName = (existing and existing.name) or cleanGuild
    local gReason = (existing and existing.reason) or ""
    local gFaction = (existing and existing.faction) or ""
    return self:SetGuildStance(gName, "ALLY", gReason, gFaction, enabled == true)
end

function Clan:SetGuildStance(rawGuildName, stance, reason, faction, shareEvents)
    local inGuild = Safe.Value(IsInGuild and IsInGuild()) == true
    if not inGuild then
        ns:Print(L["No guild"])
        return false
    end
    local cleanStance = (stance == "ALLY" or stance == "ENEMY") and stance or "NEUTRAL"
    local canDip, authSummary = self:CanManageDiplomacy()
    local canShareOnly = self:CanManageAlliedEventSharing()
    if not canDip and not (cleanStance == "ALLY" and shareEvents ~= nil and canShareOnly) then
        ns:Print(L["Only guild leaders (%s) can define Allied or Enemy guilds."]:format(authSummary or L["Guild Leader Only"]))
        return false
    end
    local cleanGuild = Compat.CleanPayloadField(rawGuildName or "", 40)
    local key = NormalizeGuildKey(cleanGuild)
    if cleanGuild == "" or key == "" then
        ns:Print(L["Type a valid guild name."])
        return false
    end
    local myGuildKey = NormalizeGuildKey((Store.guildInfo and Store.guildInfo.name) or "")
    if myGuildKey ~= "" and key == myGuildKey then
        ns:Print(L["Cannot mark your own guild in Diplomacy."])
        return false
    end
    local cleanReason = Compat.CleanPayloadField(reason or "", 48)
    local cleanFaction = (faction == "Alliance" or faction == "Horde") and faction or ""
    if cleanFaction == "" and Store then
        if type(Store.social) == "table" then
            for _, row in pairs(Store.social) do
                if type(row) == "table" and row.guild and NormalizeGuildKey(row.guild) == key and (row.faction == "Alliance" or row.faction == "Horde") then
                    cleanFaction = row.faction
                    break
                end
            end
        end
        if cleanFaction == "" and type(Store.nearby) == "table" then
            for _, nRow in pairs(Store.nearby) do
                if type(nRow) == "table" and nRow.guild and NormalizeGuildKey(nRow.guild) == key and (nRow.faction == "Alliance" or nRow.faction == "Horde") then
                    cleanFaction = nRow.faction
                    break
                end
            end
        end
    end
    local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    if cleanStance == "ALLY" and myFac and cleanFaction ~= "" and cleanFaction ~= myFac then
        ns:Print(L["Allied Clans can only be set for guilds of your own faction."])
        return false
    end
    local bucket = Store:GetClanScopeData()
    local dip = bucket.diplomacy
    local prev = dip.guilds and dip.guilds[key]
    if not canDip and (not prev or prev.stance ~= "ALLY") then
        ns:Print(L["Only guild leaders (%s) can define Allied or Enemy guilds."]:format(authSummary or L["Guild Leader Only"]))
        return false
    end
    local nextRev = math.max(time(), (dip.rev or 0) + 1)
    local myName = ResolveSelfIdentity()
    local effShareEvents = false
    local effPeerShare = false
    local effPeerBy = ""
    local effPeerAt = 0
    if cleanStance == "ALLY" then
        if shareEvents ~= nil then
            effShareEvents = (shareEvents == true)
        elseif prev and prev.shareEvents ~= nil then
            effShareEvents = (prev.shareEvents == true)
        end
        effPeerShare = (prev and prev.peerShareEvents == true) or false
        effPeerBy = (prev and prev.peerApprovedBy) or ""
        effPeerAt = (prev and prev.peerApprovedAt) or 0
    end

    dip.rev = nextRev
    dip.updatedAt = time()
    dip.updatedBy = myName
    dip.guilds[key] = {
        key = key,
        name = (prev and prev.name and not canDip) and prev.name or cleanGuild,
        stance = cleanStance,
        reason = (not canDip and prev) and (prev.reason or cleanReason) or cleanReason,
        faction = cleanFaction,
        shareEvents = effShareEvents,
        peerShareEvents = effPeerShare,
        peerApprovedBy = effPeerBy,
        peerApprovedAt = effPeerAt,
        addedBy = myName,
        localOnly = false,
        rev = nextRev,
        updatedAt = time(),
    }

    local tok = ComputeGuildScopeToken()
    if tok ~= "" and ns.db and ns.db.settings and ns.db.settings.clanSync then
        EnqueueIntelPacket(("CDIP~%s~%s~%d~%s~%s~%s~%s~%s~%s~%s"):format(
            tok,
            ns.version or "0.0.0",
            nextRev,
            cleanStance,
            key:sub(1, 40),
            dip.guilds[key].name,
            cleanFaction,
            dip.guilds[key].reason or "",
            effShareEvents and "1" or "0",
            effPeerShare and "1" or "0"
        ))
        if cleanStance == "ALLY" then
            self:SendAlliedEventHandshake(dip.guilds[key].name, effShareEvents == true)
        end
    end

    ns:Emit("CLAN_UPDATED")
    ns:Emit("CLAN_DIPLOMACY_UPDATED")
    return true
end

function Clan:RemoveGuildDiplomacy(guildKey)
    if not guildKey or guildKey == "" then return false end
    local bucket = Store:GetClanScopeData()
    local existing = bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[guildKey]
    if not existing then return false end

    local canDip, authSummary = self:CanManageDiplomacy()
    if not canDip then
        ns:Print(L["Only guild leaders (%s) can define Allied or Enemy guilds."]:format(authSummary or L["Guild Leader Only"]))
        return false
    end

    bucket.diplomacy.guilds[guildKey] = nil
    local nextRev = math.max(time(), (bucket.diplomacy.rev or 0) + 1)
    bucket.diplomacy.rev = nextRev

    if not existing.localOnly then
        local tok = ComputeGuildScopeToken()
        if tok ~= "" and ns.db and ns.db.settings and ns.db.settings.clanSync then
            EnqueueIntelPacket(("CDEL~%s~%s~%d~%s"):format(tok, ns.version or "0.0.0", nextRev, guildKey:sub(1, 40)))
        end
    end

    ns:Emit("CLAN_UPDATED")
    ns:Emit("CLAN_DIPLOMACY_UPDATED")
    return true
end

function Clan:BroadcastDeltaIntel(peerInfoRev, peerDipRev, peerHirRev, peerAllcRev)
    if not (IsInGuild and IsInGuild()) or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
        return false
    end
    local tok = ComputeGuildScopeToken()
    if tok == "" then return false end

    local bucket = Store:GetClanScopeData()
    local h = self:GetGuildHierarchyPolicy()
    if self:IsGuildLeader() and (peerHirRev == nil or (h.rev or 0) > peerHirRev) then
        EnqueueIntelPacket(("CHIR~%s~%d~%s~%d~%s~%d~%s~%d~%d"):format(
            tok,
            h.rev or 0,
            h.diplomacyMode,
            h.diplomacyMaxRank,
            h.infoMode,
            h.infoMaxRank,
            h.eventModMode,
            h.eventModMaxRank,
            h.allianceMinRank
        ))
    end

    local info = self:GetClanInfo()
    local canEdit = self:CanEditClanManagement()
    if canEdit and (peerInfoRev == nil or (info.rev or 0) > peerInfoRev) and (info.summary ~= "" or info.rules ~= "" or info.schedule ~= "" or info.contacts ~= "") then
        EnqueueIntelPacket(("CINF~%s~%s~%d~%s~%s~%s"):format(
            tok,
            ns.version or "0.0.0",
            info.rev or 0,
            info.editMode or "OFFICERS",
            Compat.CleanPayloadField(info.summary or "", 60),
            Compat.CleanPayloadField(info.schedule or "", 55)
        ))
        EnqueueIntelPacket(("CINF2~%s~%d~%s~%s"):format(
            tok,
            info.rev or 0,
            Compat.CleanPayloadField(info.rules or "", 115),
            Compat.CleanPayloadField(info.contacts or "", 60)
        ))
    end

    if self:CanManageAlliance() then
        local allCfg = self:GetAllianceConfig()
        if allCfg and (allCfg.enabled or (allCfg.rev or 0) > 0) and (peerAllcRev == nil or (allCfg.rev or 0) > peerAllcRev) then
            EnqueueIntelPacket(("ALLC~%s~%d~%s~%s~%s~%s"):format(
                tok,
                allCfg.rev or 0,
                allCfg.enabled and "1" or "0",
                (allCfg.accessMode == "ALL") and "ALL" or "WHITELIST",
                Compat.CleanPayloadField(allCfg.name or "", 40),
                Compat.CleanPayloadField(allCfg.token or "", 32)
            ))
        end
    end

    local myDipRev = (bucket and bucket.diplomacy and bucket.diplomacy.rev) or 0
    if (self:CanManageDiplomacy() or self:CanManageAlliedEventSharing()) and (peerDipRev == nil or myDipRev > peerDipRev) then
        local sentCount = 0
        for _, g in ipairs(self:GetDiplomacyList("all")) do
            if not g.localOnly and sentCount < 10 and (peerDipRev == nil or (g.rev or 0) > peerDipRev) then
                EnqueueIntelPacket(("CDIP~%s~%s~%d~%s~%s~%s~%s~%s~%s~%s"):format(
                    tok,
                    ns.version or "0.0.0",
                    g.rev or 0,
                    g.stance or "NEUTRAL",
                    (g.key or ""):sub(1, 40),
                    Compat.CleanPayloadField(g.name or "", 40),
                    Compat.CleanPayloadField(g.faction or "", 12),
                    Compat.CleanPayloadField(g.reason or "", 48),
                    (g.stance == "ALLY" and g.shareEvents == true) and "1" or "0",
                    (g.stance == "ALLY" and g.peerShareEvents == true) and "1" or "0"
                ))
                sentCount = sentCount + 1
            end
        end
    end
    return true
end

function Clan:BroadcastFullIntel()
    return self:BroadcastDeltaIntel(-1, -1, -1, -1)
end

function Clan:RequestIntelSync()
    if not (IsInGuild and IsInGuild()) or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
        return false
    end
    local tok = ComputeGuildScopeToken()
    if tok == "" then return false end
    local info = self:GetClanInfo()
    local bucket = Store:GetClanScopeData()
    return self:SendGuildSync(("CREQ~%s~%d~%d~%d~%d"):format(
        tok,
        info.rev or 0,
        (bucket.diplomacy and bucket.diplomacy.rev) or 0,
        (bucket.hierarchy and bucket.hierarchy.rev) or 0,
        (bucket.alliance and bucket.alliance.rev) or 0
    ))
end

function Clan:GetActiveScopeToken()
    return ComputeGuildScopeToken()
end

function Clan:GetMySpecAndRole()
    local specName, roleToken
    if ns.TalentGuide and type(ns.TalentGuide.GetAllLiveTrees) == "function" then
        local trees = ns.TalentGuide:GetAllLiveTrees()
        if type(trees) == "table" and #trees > 0 then
            local bestPts, bestTabIdx, bestTabName = 0, nil, nil
            for t, tInfo in ipairs(trees) do
                if type(tInfo) == "table" then
                    local pts = Safe.Number(tInfo.committedSpent)
                    if pts == nil then
                        pts = Safe.Number(tInfo.pointsSpent) or 0
                    end
                    if pts > bestPts then
                        bestPts = pts
                        bestTabIdx = t
                        bestTabName = Safe.String(tInfo.name)
                    end
                end
            end
            if bestTabIdx and bestPts > 0 then
                specName = bestTabName
                local _, classFile = Safe.Call(UnitClass, "player")
                local cf = Safe.String(classFile)
                if cf == "WARRIOR" then
                    roleToken = (bestTabIdx == 3) and "TANK" or "DPS"
                elseif cf == "PALADIN" then
                    if bestTabIdx == 1 then
                        roleToken = "HEALER"
                    elseif bestTabIdx == 2 then
                        roleToken = "TANK"
                    else
                        roleToken = "DPS"
                    end
                elseif cf == "PRIEST" then
                    roleToken = (bestTabIdx == 3) and "DPS" or "HEALER"
                elseif cf == "SHAMAN" then
                    roleToken = (bestTabIdx == 3) and "HEALER" or "DPS"
                elseif cf == "DRUID" then
                    if bestTabIdx == 3 then
                        roleToken = "HEALER"
                    elseif bestTabIdx == 2 then
                        local isBear = false
                        local formId = GetShapeshiftFormID and Safe.Number(Safe.Call(GetShapeshiftFormID)) or nil
                        if formId == 5 or formId == 8 then
                            isBear = true
                        elseif GetShapeshiftForm and GetShapeshiftFormInfo then
                            local curForm = Safe.Number(Safe.Call(GetShapeshiftForm)) or 0
                            if curForm > 0 then
                                local okF, iconPath = pcall(GetShapeshiftFormInfo, curForm)
                                local ico = okF and Safe.String(iconPath)
                                if ico and ico:lower():find("bear", 1, true) then
                                    isBear = true
                                end
                            end
                        end
                        if not isBear and type(ns.TalentGuide.GetLiveTalents) == "function" then
                            local feralTalents = ns.TalentGuide:GetLiveTalents(2)
                            if type(feralTalents) == "table" then
                                for _, tal in ipairs(feralTalents) do
                                    local r = Safe.Number(tal.committedRank)
                                    if r == nil then
                                        r = Safe.Number(tal.rank) or 0
                                    end
                                    if r >= 2 then
                                        local tn = (Safe.String(tal.normName) or ""):lower()
                                        if tn:find("thick hide", 1, true)
                                            or tn:find("pele grossa", 1, true)
                                            or tn:find("pellejo grueso", 1, true)
                                            or tn:find("survival of the fittest", 1, true)
                                            or tn:find("sobreviv", 1, true)
                                            or tn:find("natural reaction", 1, true)
                                            or tn:find("reac", 1, true)
                                            or tn:find("protector of the pack", 1, true)
                                        then
                                            isBear = true
                                            break
                                        end
                                    end
                                end
                            end
                        end
                        roleToken = isBear and "TANK" or "DPS"
                    else
                        roleToken = "DPS"
                    end
                else
                    roleToken = "DPS"
                end
            end
        end
    end
    if not roleToken and GetSpecialization and GetSpecializationInfo then
        local specIdx = Safe.Number(Safe.Call(GetSpecialization))
        if specIdx and specIdx > 0 then
            local ok, _, sName, _, _, sRole = pcall(GetSpecializationInfo, specIdx)
            if ok then
                specName = Safe.String(sName)
                roleToken = Safe.String(sRole)
            end
        end
    end
    if not roleToken and GetSpecializationRole and GetSpecialization then
        local specIdx = Safe.Number(Safe.Call(GetSpecialization))
        if specIdx and specIdx > 0 then
            roleToken = Safe.String(Safe.Call(GetSpecializationRole, specIdx))
        end
    end
    if not roleToken and GetNumTalentTabs and GetTalentTabInfo then
        local numTabs = Safe.Number(Safe.Call(GetNumTalentTabs)) or 0
        local bestPts, bestTabIdx, bestTabName = 0, nil, nil
        for t = 1, numTabs do
            local okT, tName, _, ptsSpent = pcall(GetTalentTabInfo, t)
            if okT then
                local cleanName = Safe.String(tName)
                local pts = Safe.Number(ptsSpent) or 0
                if pts > bestPts then
                    bestPts = pts
                    bestTabIdx = t
                    bestTabName = cleanName
                end
            end
        end
        if bestTabIdx and bestPts > 0 then
            specName = bestTabName
            local _, classFile = Safe.Call(UnitClass, "player")
            local cf = Safe.String(classFile)
            if cf == "WARRIOR" then
                roleToken = (bestTabIdx == 3) and "TANK" or "DPS"
            elseif cf == "PALADIN" then
                if bestTabIdx == 1 then
                    roleToken = "HEALER"
                elseif bestTabIdx == 2 then
                    roleToken = "TANK"
                else
                    roleToken = "DPS"
                end
            elseif cf == "PRIEST" then
                roleToken = (bestTabIdx == 3) and "DPS" or "HEALER"
            elseif cf == "SHAMAN" then
                roleToken = (bestTabIdx == 3) and "HEALER" or "DPS"
            elseif cf == "DRUID" then
                if bestTabIdx == 3 then
                    roleToken = "HEALER"
                elseif bestTabIdx == 2 then
                    local isBear = false
                    local formId = GetShapeshiftFormID and Safe.Number(Safe.Call(GetShapeshiftFormID)) or nil
                    if formId == 5 or formId == 8 then
                        isBear = true
                    elseif GetShapeshiftForm and GetShapeshiftFormInfo then
                        local curForm = Safe.Number(Safe.Call(GetShapeshiftForm)) or 0
                        if curForm > 0 then
                            local okF, iconPath = pcall(GetShapeshiftFormInfo, curForm)
                            local ico = okF and Safe.String(iconPath)
                            if ico and ico:lower():find("bear", 1, true) then
                                isBear = true
                            end
                        end
                    end
                    if not isBear and GetNumTalents and GetTalentInfo then
                        local numT = Safe.Number(Safe.Call(GetNumTalents, 2)) or 0
                        for ti = 1, numT do
                            local okT, tName, _, _, _, curRank = pcall(GetTalentInfo, 2, ti)
                            if okT and (Safe.Number(curRank) or 0) >= 2 then
                                local tn = (Safe.String(tName) or ""):lower()
                                if tn:find("thick hide", 1, true)
                                    or tn:find("pele grossa", 1, true)
                                    or tn:find("pellejo grueso", 1, true)
                                    or tn:find("survival of the fittest", 1, true)
                                    or tn:find("sobreviv", 1, true)
                                    or tn:find("natural reaction", 1, true)
                                    or tn:find("reac", 1, true)
                                    or tn:find("protector of the pack", 1, true)
                                then
                                    isBear = true
                                    break
                                end
                            end
                        end
                    end
                    roleToken = isBear and "TANK" or "DPS"
                else
                    roleToken = "DPS"
                end
            else
                roleToken = "DPS"
            end
        end
    end
    if roleToken == "TANK" or roleToken == "HEALER" then
        return roleToken, specName
    end
    return "DPS", specName
end

local CLASS_CAPABLE_ROLES = {
    WARRIOR = { TANK = true, HEALER = false, DPS = true },
    PALADIN = { TANK = true, HEALER = true,  DPS = true },
    DRUID   = { TANK = true, HEALER = true,  DPS = true },
    PRIEST  = { TANK = false, HEALER = true, DPS = true },
    SHAMAN  = { TANK = false, HEALER = true, DPS = true },
    HUNTER  = { TANK = false, HEALER = false, DPS = true },
    MAGE    = { TANK = false, HEALER = false, DPS = true },
    ROGUE   = { TANK = false, HEALER = false, DPS = true },
    WARLOCK = { TANK = false, HEALER = false, DPS = true },
}

local TANK_FAVORED_RACES = {
    Tauren = true,
    Dwarf = true,
    NightElf = true,
    Human = true,
    Orc = true,
}

local HEAL_FAVORED_RACES = {
    Human = true,
    Dwarf = true,
    NightElf = true,
    Draenei = true,
    BloodElf = true,
    Troll = true,
    Scourge = true,
    Undead = true,
    Tauren = true,
}

function Clan:GetRecommendedRolesForCharacter()
    local classLoc, classFile = Safe.Call(UnitClass, "player")
    classLoc = Safe.String(classLoc) or ""
    classFile = Safe.String(classFile) or "WARRIOR"
    local raceLoc, raceFile = Safe.Call(UnitRace, "player")
    raceLoc = Safe.String(raceLoc) or ""
    raceFile = Safe.String(raceFile) or ""
    local lvl = Safe.Number(Safe.Call(UnitLevel, "player")) or 1

    local primaryRole, specName = self:GetMySpecAndRole()
    local capSrc = CLASS_CAPABLE_ROLES[classFile] or { TANK = false, HEALER = false, DPS = true }
    local capable = {
        TANK = capSrc.TANK == true,
        HEALER = capSrc.HEALER == true,
        DPS = capSrc.DPS ~= false,
    }

    local rec = { TANK = false, HEALER = false, DPS = false }
    local totalTalentPts = 0
    if ns.TalentGuide and type(ns.TalentGuide.GetAllLiveTrees) == "function" then
        local _, liveTotal = ns.TalentGuide:GetAllLiveTrees()
        totalTalentPts = Safe.Number(liveTotal) or 0
    end
    if totalTalentPts == 0 and GetNumTalentTabs and GetTalentTabInfo then
        local numTabs = Safe.Number(Safe.Call(GetNumTalentTabs)) or 0
        for t = 1, numTabs do
            local okT, _, _, ptsSpent = pcall(GetTalentTabInfo, t)
            if okT then
                totalTalentPts = totalTalentPts + (Safe.Number(ptsSpent) or 0)
            end
        end
    end

    if classFile == "WARRIOR" then
        if primaryRole == "TANK" then
            rec.TANK = true
            if lvl < 50 then rec.DPS = true end
        else
            rec.DPS = true
            if lvl < 52 or totalTalentPts < 15 then
                rec.TANK = true
            end
        end
    elseif classFile == "PALADIN" then
        if primaryRole == "HEALER" then
            rec.HEALER = true
            if lvl < 45 then rec.TANK = true end
        elseif primaryRole == "TANK" then
            rec.TANK = true
            if lvl < 45 then rec.HEALER = true end
        else
            rec.DPS = true
            if lvl < 50 then
                rec.HEALER = true
                rec.TANK = true
            elseif totalTalentPts < 15 then
                rec.HEALER = true
            end
        end
    elseif classFile == "DRUID" then
        if primaryRole == "HEALER" then
            rec.HEALER = true
            if lvl < 45 then rec.DPS = true end
        elseif primaryRole == "TANK" then
            rec.TANK = true
            if lvl < 52 then rec.DPS = true end
        else
            rec.DPS = true
            if lvl < 55 then
                rec.TANK = true
            end
            if lvl < 45 or totalTalentPts < 15 then
                rec.HEALER = true
            end
        end
    elseif classFile == "PRIEST" then
        if primaryRole == "HEALER" or lvl < 45 or totalTalentPts < 15 then
            rec.HEALER = true
        end
        if primaryRole == "DPS" or lvl < 52 then
            rec.DPS = true
        end
    elseif classFile == "SHAMAN" then
        if primaryRole == "HEALER" or lvl < 45 or totalTalentPts < 15 then
            rec.HEALER = true
        end
        if primaryRole == "DPS" or lvl < 55 then
            rec.DPS = true
        end
    else
        rec.DPS = true
    end

    if not (rec.TANK or rec.HEALER or rec.DPS) then
        rec[primaryRole] = true
    end

    local roleNames = {}
    if rec.TANK then roleNames[#roleNames + 1] = L["Tank"] end
    if rec.HEALER then roleNames[#roleNames + 1] = L["Healer"] end
    if rec.DPS then roleNames[#roleNames + 1] = L["DPS"] end
    local whoDesc = (raceLoc ~= "" and classLoc ~= "") and (raceLoc .. " " .. classLoc) or (classLoc ~= "" and classLoc or L["Player"])

    return {
        primaryRole = primaryRole,
        specName = specName,
        classFile = classFile,
        classLoc = classLoc,
        raceFile = raceFile,
        raceLoc = raceLoc,
        capable = capable,
        recommended = rec,
        whoDesc = whoDesc,
        rolesLabel = table.concat(roleNames, " / "),
    }
end

function Clan:CreateEventCall(category, title, whenText, needT, needH, needD, minLvl, creatorRole, shareAllies)
    if not IsValidCategory(category) then category = "DUNGEON" end
    local cleanTitle = Compat.CleanPayloadField(title or "", 40)
    if cleanTitle == "" then
        ns:Print(L["Enter a valid title for the Clan event."])
        return false
    end
    local cleanWhen = Compat.CleanPayloadField(whenText or "", 24)
    if cleanWhen == "" then cleanWhen = L["Now"] end

    local nT = math.max(0, math.min(5, tonumber(needT) or 0))
    local nH = math.max(0, math.min(10, tonumber(needH) or 0))
    local nD = math.max(0, math.min(30, tonumber(needD) or 0))
    local nMinLvl = math.max(0, math.min(100, tonumber(minLvl) or 0))
    local allowAllies = (shareAllies ~= false)

    local resolvedRole = creatorRole
    if resolvedRole == "DAMAGER" then resolvedRole = "DPS" end
    if not IsValidRole(resolvedRole) then
        resolvedRole = self:GetMySpecAndRole()
    end

    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player")) or "Player"
    local parsed = Compat.ParseCharacterName(myName)
    local shortTag = (parsed and parsed.firstName or "me"):sub(1, 6):lower()
    local eventId = shortTag .. "-" .. tostring(time() % 100000)

    local bucket = Store:GetClanScopeData()
    local myParsed = parsed
    local _, myClass = Safe.Call(UnitClass, "player")
    local myGuild = Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 28)
    bucket.events[eventId] = {
        id = eventId,
        category = category,
        title = cleanTitle,
        whenText = cleanWhen,
        needT = nT,
        needH = nH,
        needD = nD,
        minLvl = nMinLvl,
        isOpen = true,
        originGuild = myGuild,
        shareAllies = allowAllies,
        creator = (myParsed and myParsed.displayName) or myName,
        creatorKey = (myParsed and myParsed.lookupKey) or shortTag,
        createdAt = time(),
        updatedAt = time(),
        signups = {
            [(myParsed and myParsed.lookupKey) or shortTag] = {
                name = (myParsed and myParsed.displayName) or myName,
                classFile = Safe.String(myClass),
                guild = myGuild,
                role = resolvedRole,
                updatedAt = time(),
            },
        },
    }

    local payload = ("EVT~%s~%s~%s~%s~%d~%d~%d~%d~1~%s~%s"):format(
        eventId,
        category,
        cleanTitle,
        cleanWhen,
        nT,
        nH,
        nD,
        nMinLvl,
        myGuild,
        allowAllies and "1" or "0"
    )
    local sentSync = self:SendGuildSync(payload)
    if allowAllies then
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 6)) do
            SendExternalLFGPacket(self, payload, "WHISPER", recipient)
        end
    end
    local syncLabel = sentSync and L["shared with Guild [SC]"] or L["saved locally — Guild Sync is off"]
    ns:Print(L["Event '%s' created (%s)."]:format(cleanTitle, syncLabel))
    ns:Emit("CLAN_UPDATED")
    return true, bucket.events[eventId]
end

function Clan:ToggleEventOpen(eventId)
    local bucket = Store:GetClanScopeData()
    local evt = bucket.events[eventId]
    if not evt then return false end
    local _, myKey = ResolveSelfIdentity()
    local isCreator = (myKey ~= nil and evt.creatorKey == myKey)
    if not isCreator and not self:CanModerateEvents() then
        ns:Print(L["Only the group creator can open or close this Clan listing."])
        return false
    end
    evt.isOpen = evt.isOpen == false
    evt.updatedAt = time()
    local payload = ("EVS~%s~%s"):format(Compat.CleanPayloadField(eventId, 16), evt.isOpen and "1" or "0")
    self:SendGuildSync(payload)
    if not evt.isAlliedEvent and evt.shareAllies ~= false then
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 6)) do
            SendExternalLFGPacket(self, payload, "WHISPER", recipient)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:ReannounceEvent(eventId)
    local bucket = Store:GetClanScopeData()
    local evt = bucket.events[eventId]
    if not evt then return false end
    local myGuild = Compat.CleanPayloadField(evt.originGuild or (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 28)
    local allowAllies = (evt.shareAllies ~= false)
    local payload = ("EVT~%s~%s~%s~%s~%d~%d~%d~%d~%s~%s~%s"):format(
        Compat.CleanPayloadField(evt.id, 16),
        evt.category or "DUNGEON",
        Compat.CleanPayloadField(evt.title or "", 40),
        Compat.CleanPayloadField(evt.whenText or L["Now"], 24),
        tonumber(evt.needT) or 0,
        tonumber(evt.needH) or 0,
        tonumber(evt.needD) or 0,
        tonumber(evt.minLvl) or 0,
        evt.isOpen ~= false and "1" or "0",
        myGuild,
        allowAllies and "1" or "0"
    )
    local sent = self:SendGuildSync(payload)
    if allowAllies and not evt.isAlliedEvent then
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 6)) do
            SendExternalLFGPacket(self, payload, "WHISPER", recipient)
        end
    end
    if not sent then
        ns:Print(L["Clan sync throttled or blocked during combat."])
        return false
    end
    evt.updatedAt = time()
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:SetEventAlliedSharing(eventId, shareAllies)
    local bucket = Store:GetClanScopeData()
    local evt = bucket.events[eventId]
    if not evt or evt.isAlliedEvent then return false end
    local _, myKey = ResolveSelfIdentity()
    local isCreator = (myKey ~= nil and evt.creatorKey == myKey)
    if not isCreator and not self:CanModerateEvents() then
        ns:Print(L["Only the group creator can open or close this Clan listing."])
        return false
    end
    local allow = (shareAllies == true)
    evt.shareAllies = allow
    evt.updatedAt = time()
    local myGuild = Compat.CleanPayloadField(evt.originGuild or (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 28)
    local evtPayload = ("EVT~%s~%s~%s~%s~%d~%d~%d~%d~%s~%s~%s"):format(
        Compat.CleanPayloadField(evt.id, 16),
        evt.category or "DUNGEON",
        Compat.CleanPayloadField(evt.title or "", 40),
        Compat.CleanPayloadField(evt.whenText or L["Now"], 24),
        tonumber(evt.needT) or 0,
        tonumber(evt.needH) or 0,
        tonumber(evt.needD) or 0,
        tonumber(evt.minLvl) or 0,
        evt.isOpen ~= false and "1" or "0",
        myGuild,
        allow and "1" or "0"
    )
    self:SendGuildSync(evtPayload)
    if allow then
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 6)) do
            SendExternalLFGPacket(self, evtPayload, "WHISPER", recipient)
        end
    else
        local delPayload = "DEL~" .. Compat.CleanPayloadField(evt.id, 16)
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 6)) do
            SendExternalLFGPacket(self, delPayload, "WHISPER", recipient)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:SetMyProfessions(prof1, prof2, craftNote, prof1Rank, prof2Rank)
    if not IsValidProfession(prof1) then prof1 = "NONE" end
    if not IsValidProfession(prof2) then prof2 = "NONE" end
    local bucket = Store:GetClanScopeData()
    local cleanNote = Compat.CleanPayloadField(craftNote or "", 40)
    local r1Fallback = (self._myDetectedRanks and self._myDetectedRanks[prof1] and self._myDetectedRanks[prof1].rank) or ""
    local r2Fallback = (self._myDetectedRanks and self._myDetectedRanks[prof2] and self._myDetectedRanks[prof2].rank) or ""
    local cleanR1 = Compat.CleanPayloadField((prof1Rank and prof1Rank ~= "" and prof1Rank) or r1Fallback, 12)
    local cleanR2 = Compat.CleanPayloadField((prof2Rank and prof2Rank ~= "" and prof2Rank) or r2Fallback, 12)
    bucket.myProf1 = prof1
    bucket.myProf2 = prof2
    bucket.myProf1Rank = (prof1 ~= "NONE") and cleanR1 or ""
    bucket.myProf2Rank = (prof2 ~= "NONE") and cleanR2 or ""
    bucket.myCraftNote = cleanNote
    bucket.userClearedProfs = (prof1 == "NONE" and prof2 == "NONE" and cleanNote == "") or nil

    self:SendGuildSync(("PRF~%s~%s~%s~%s~%s"):format(prof1, prof2, cleanNote, bucket.myProf1Rank, bucket.myProf2Rank))
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:SignupEvent(eventId, role)
    if not IsValidRole(role) then return false end
    local bucket = Store:GetClanScopeData()
    local evt = EnsureEventRecord(bucket, eventId)
    if not evt then return false end

    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player")) or "Player"
    local myParsed = Compat.ParseCharacterName(myName)
    if not myParsed then return false end
    local _, myClass = Safe.Call(UnitClass, "player")
    local myGuild = Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 28)

    if role == "DECLINE" then
        evt.signups[myParsed.lookupKey] = nil
    else
        evt.signups[myParsed.lookupKey] = {
            name = myParsed.displayName,
            classFile = Safe.String(myClass),
            guild = myGuild,
            role = role,
            updatedAt = time(),
        }
    end
    evt.updatedAt = time()

    local sigPayload = ("SIG~%s~%s~%s~%s"):format(Compat.CleanPayloadField(eventId, 16), role, Safe.String(myClass) or "", myGuild)
    self:SendGuildSync(sigPayload)
    if evt.isAlliedEvent then
        local sentSet = {}
        if evt.creator and not Compat.IsMe(evt.creator) then
            local target = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(evt.creator)) or evt.creator
            if target and target ~= "" then
                sentSet[(Compat and Compat.LowerUtf8 and Compat.LowerUtf8(target)) or target:lower()] = true
                SendExternalLFGPacket(self, sigPayload, "WHISPER", target)
            end
        end
        if evt.originGuild and evt.originGuild ~= "" then
            for _, recipient in ipairs(CollectAlliedGuildOnlineTargets(self, evt.originGuild, 2)) do
                local recLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(recipient)) or recipient:lower()
                if not sentSet[recLow] then
                    sentSet[recLow] = true
                    SendExternalLFGPacket(self, sigPayload, "WHISPER", recipient)
                end
            end
        end
    elseif evt.shareAllies ~= false then
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 4)) do
            SendExternalLFGPacket(self, sigPayload, "WHISPER", recipient)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:RemoveEvent(eventId)
    local bucket = Store:GetClanScopeData()
    local evt = bucket.events[eventId]
    if not evt then return false end
    local _, myKey = ResolveSelfIdentity()
    local isCreator = (myKey ~= nil and evt.creatorKey == myKey)
    local canMod = self:CanModerateEvents()
    if not isCreator and not canMod then
        ns:Print(L["Only the creator or authorized guild officers can remove this event."])
        return false
    end

    local wasOwnShared = (not evt.isAlliedEvent and evt.shareAllies ~= false)
    bucket.events[eventId] = nil
    local delPayload = "DEL~" .. Compat.CleanPayloadField(eventId, 16)
    self:SendGuildSync(delPayload)
    if wasOwnShared then
        for _, recipient in ipairs(CollectAuthorizedAlliedEventRecipients(self, 6)) do
            SendExternalLFGPacket(self, delPayload, "WHISPER", recipient)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:RequestClanSync()
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
        if ns.BuildSettingsLink then
            ns:Print("%s %s", L["Enable Clan guild sync (opt-in) in Settings or above to sync with guildmates."], ns:BuildSettingsLink("general", "guild"))
        else
            ns:Print(L["Enable Clan guild sync (opt-in) in Settings or above to sync with guildmates."])
        end
        return false
    end
    self:RequestExternalLFGCatchup()
    if not (IsInGuild and IsInGuild()) then
        ns:Print(L["No guild"])
        return false
    end
    local bucket = Store:GetClanScopeData()
    local tag = IsValidTag(bucket.myTag) and bucket.myTag or "NONE"
    local note = Compat.CleanPayloadField(bucket.myNote or "", 36)
    local p1 = IsValidProfession(bucket.myProf1) and bucket.myProf1 or "NONE"
    local p2 = IsValidProfession(bucket.myProf2) and bucket.myProf2 or "NONE"
    local cNote = Compat.CleanPayloadField(bucket.myCraftNote or "", 40)
    local sent = self:SendGuildSync(("REQ~%s~%s~%s~%s~%s~%s"):format(ns.version or "0.0.0", tag, note, p1, p2, cNote))
    if not sent then
        ns:Print(L["Clan sync throttled or blocked during combat."])
        return false
    end
    return true
end

function Clan:GetPeersList()
    local bucket = Store:GetClanScopeData()
    local socialByLookup = GetGuildSocialLookupMap()

    local out = {}
    for key, peer in pairs(bucket.peers) do
        local live = GetLiveGuildRowFromMap(socialByLookup, key)
        table.insert(out, {
            lookupKey = key,
            displayName = (live and live.displayName) or peer.displayName or key,
            version = peer.version,
            tag = IsValidTag(peer.tag) and peer.tag or "NONE",
            note = peer.note or "",
            level = live and live.level,
            classFile = live and live.classFile,
            area = live and live.area or "",
            online = live ~= nil,
            updatedAt = peer.updatedAt or 0,
        })
    end

    table.sort(out, function(a, b)
        local aOn, bOn = (a.online == true), (b.online == true)
        if aOn ~= bOn then return aOn end
        return (a.updatedAt or 0) > (b.updatedAt or 0)
    end)
    return out
end

-- ============================================================================
-- Guild Absences (ABS), Polls (POL/PVT/PDL), Recruitment (GRC) & Social Profile (SPR)
-- ============================================================================
function Clan:GetMemberAbsence(lookupKey)
    if not lookupKey or lookupKey == "" then return nil end
    local bucket = Store:GetClanScopeData()
    local abs = type(bucket.absences) == "table" and bucket.absences[lookupKey] or nil
    if type(abs) == "table" and abs.untilDate and abs.untilDate ~= "" then
        return abs
    end
    return nil
end

function Clan:SetMyAbsence(untilDate, reason)
    local cleanDate = Compat.CleanPayloadField(untilDate or "", 18)
    local cleanReason = Compat.CleanPayloadField(reason or "", 48)
    if cleanDate == "" then
        return self:ClearMyAbsence()
    end
    local _, selfKey = ResolveSelfIdentity()
    if not selfKey or selfKey == "" then return false end
    local bucket = Store:GetClanScopeData()
    bucket.absences = type(bucket.absences) == "table" and bucket.absences or {}
    bucket.absences[selfKey] = {
        untilDate = cleanDate,
        reason = cleanReason,
        updatedAt = time(),
    }
    if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        self:SendGuildSync(("ABS~%s~1~%s~%s"):format(ns.version or "0.0.0", cleanDate, cleanReason))
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:ClearMyAbsence()
    local _, selfKey = ResolveSelfIdentity()
    local bucket = Store:GetClanScopeData()
    if type(bucket.absences) == "table" and selfKey then
        bucket.absences[selfKey] = nil
    end
    if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        self:SendGuildSync(("ABS~%s~0~~"):format(ns.version or "0.0.0"))
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:CanManagePolls()
    if self.IsGuildLeader and self:IsGuildLeader() then return true end
    if CanEditOfficerNote and Safe.Value(CanEditOfficerNote()) == true then return true end
    if CanEditPublicNote and Safe.Value(CanEditPublicNote()) == true then return true end
    local _, selfKey = ResolveSelfIdentity()
    local pol = self.GetGuildHierarchyPolicy and self:GetGuildHierarchyPolicy() or nil
    if pol and selfKey then
        return IsSenderAuthorizedForPolicy(self, selfKey, pol.eventModMode or "OFFICERS", pol.eventModMaxRank or 1)
    end
    return false
end

function Clan:GetPollsList()
    local bucket = Store:GetClanScopeData()
    local polls = type(bucket.polls) == "table" and bucket.polls or {}
    local _, selfKey = ResolveSelfIdentity()
    local out = {}
    for id, p in pairs(polls) do
        if type(p) == "table" and type(p.options) == "table" and #p.options >= 2 then
            local counts = {}
            for oi = 1, #p.options do counts[oi] = 0 end
            local totalVotes = 0
            if type(p.votes) == "table" then
                for _, choiceIdx in pairs(p.votes) do
                    local idxNum = tonumber(choiceIdx)
                    if idxNum and counts[idxNum] ~= nil then
                        counts[idxNum] = counts[idxNum] + 1
                        totalVotes = totalVotes + 1
                    end
                end
            end
            out[#out + 1] = {
                id = id,
                title = p.title or "?",
                creator = p.creator or "?",
                creatorKey = p.creatorKey,
                options = p.options,
                counts = counts,
                totalVotes = totalVotes,
                myVote = (selfKey and type(p.votes) == "table") and tonumber(p.votes[selfKey]) or nil,
                closed = p.closed == true,
                createdAt = p.createdAt or 0,
            }
        end
    end
    table.sort(out, function(a, b)
        if (a.closed == true) ~= (b.closed == true) then
            return not a.closed
        end
        if (a.createdAt or 0) ~= (b.createdAt or 0) then
            return (a.createdAt or 0) > (b.createdAt or 0)
        end
        return tostring(a.id or "") < tostring(b.id or "")
    end)
    return out
end

function Clan:CreatePoll(title, optionsList)
    if not self:CanManagePolls() then
        ns:Print("%s", L["Only guild officers can create Guild Polls."])
        return false
    end
    local cleanTitle = Compat.CleanPayloadField(title or "", 48)
    if cleanTitle == "" then return false end
    local cleanOpts = {}
    if type(optionsList) == "table" then
        for _, rawOpt in ipairs(optionsList) do
            local co = Compat.CleanPayloadField(rawOpt or "", 24)
            if co ~= "" and #cleanOpts < 5 then
                cleanOpts[#cleanOpts + 1] = co
            end
        end
    end
    if #cleanOpts < 2 then return false end
    local selfDisp, selfKey = ResolveSelfIdentity()
    local bucket = Store:GetClanScopeData()
    bucket.polls = type(bucket.polls) == "table" and bucket.polls or {}
    local pollId = tostring((time() % 900000) + 100000)
    bucket.polls[pollId] = {
        id = pollId,
        title = cleanTitle,
        creator = selfDisp or "?",
        creatorKey = selfKey,
        options = cleanOpts,
        votes = {},
        closed = false,
        createdAt = time(),
    }
    if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        local payload = ("POL~%s~%s~%s~%s~%s"):format(
            ns.version or "0.0.0",
            pollId,
            Compat.CleanPayloadField(selfDisp or "?", 24),
            cleanTitle,
            table.concat(cleanOpts, "~")
        )
        if #payload <= 238 then
            self:SendGuildSync(payload)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true, pollId
end

function Clan:VotePoll(pollId, optIdx)
    local bucket = Store:GetClanScopeData()
    local p = type(bucket.polls) == "table" and bucket.polls[pollId] or nil
    if not p or p.closed or type(p.options) ~= "table" then return false end
    local idxNum = tonumber(optIdx)
    if not idxNum or idxNum < 1 or idxNum > #p.options then return false end
    local _, selfKey = ResolveSelfIdentity()
    if not selfKey or selfKey == "" then return false end
    p.votes = type(p.votes) == "table" and p.votes or {}
    p.votes[selfKey] = idxNum
    if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        self:SendGuildSync(("PVT~%s~%s~%d"):format(ns.version or "0.0.0", tostring(pollId), idxNum))
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:CloseOrDeletePoll(pollId, deleteFlag)
    local bucket = Store:GetClanScopeData()
    local p = type(bucket.polls) == "table" and bucket.polls[pollId] or nil
    if not p then return false end
    local _, selfKey = ResolveSelfIdentity()
    if (not self:CanManagePolls()) and p.creatorKey ~= selfKey then
        return false
    end
    if deleteFlag then
        bucket.polls[pollId] = nil
    else
        p.closed = true
    end
    if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        self:SendGuildSync(("PDL~%s~%s~%s"):format(ns.version or "0.0.0", tostring(pollId), deleteFlag and "1" or "0"))
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:GetGuildRecruitment()
    local bucket = Store:GetClanScopeData()
    return type(bucket.recruitment) == "table" and bucket.recruitment or {
        recruiting = false,
        roles = "",
        schedule = "",
        minLevel = 1,
        pitch = "",
    }
end

function Clan:SaveGuildRecruitment(recruiting, roles, schedule, minLevel, pitch)
    if not self:CanManagePolls() then
        ns:Print("%s", L["Only guild officers can edit Guild Recruitment."])
        return false
    end
    local selfDisp = ResolveSelfIdentity()
    local bucket = Store:GetClanScopeData()
    local cleanRoles = Compat.CleanPayloadField(roles or "", 28)
    local cleanSched = Compat.CleanPayloadField(schedule or "", 36)
    local cleanPitch = Compat.CleanPayloadField(pitch or "", 90)
    local minLv = math.max(1, math.min(70, tonumber(minLevel) or 1))
    bucket.recruitment = {
        recruiting = recruiting == true,
        roles = cleanRoles,
        schedule = cleanSched,
        minLevel = minLv,
        pitch = cleanPitch,
        updatedBy = selfDisp,
        updatedAt = time(),
    }
    if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        local payload = ("GRC~%s~%s~%s~%s~%d~%s"):format(
            ns.version or "0.0.0",
            (recruiting == true) and "1" or "0",
            cleanRoles,
            cleanSched,
            minLv,
            cleanPitch
        )
        if #payload <= 238 then
            self:SendGuildSync(payload)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:FormatGuildRecruitmentAd()
    local gName = (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or L["Guild"]
    local rec = self:GetGuildRecruitment()
    local parts = { "<" .. gName .. ">" }
    if rec.pitch and rec.pitch ~= "" then
        parts[#parts + 1] = rec.pitch
    else
        parts[#parts + 1] = L["is recruiting active players!"]
    end
    if rec.roles and rec.roles ~= "" then
        parts[#parts + 1] = L["Need"] .. ": " .. rec.roles
    end
    if rec.schedule and rec.schedule ~= "" then
        parts[#parts + 1] = rec.schedule
    end
    if (rec.minLevel or 1) > 1 then
        parts[#parts + 1] = L["Lv %d+"]:format(rec.minLevel)
    end
    parts[#parts + 1] = L["Whisper for invite!"]
    local ad = table.concat(parts, " · ")
    if #ad > 250 then
        ad = ad:sub(1, 247) .. "..."
    end
    return ad
end

function Clan:GetMySocialProfile()
    if type(ns.db) ~= "table" then
        return { enabled = false, role = "DPS", availability = "OPEN", langs = "PT/EN", hours = "", bio = "" }
    end
    if type(ns.db.mySocialProfile) ~= "table" then
        ns.db.mySocialProfile = { enabled = false, role = "DPS", availability = "OPEN", langs = "PT/EN", hours = "", bio = "" }
    end
    return ns.db.mySocialProfile
end

function Clan:SaveMySocialProfile(tbl)
    if type(tbl) ~= "table" then return false end
    local prof = self:GetMySocialProfile()
    prof.enabled = tbl.enabled == true
    prof.role = Compat.CleanPayloadField(tbl.role or "DPS", 12)
    prof.availability = Compat.CleanPayloadField(tbl.availability or "OPEN", 16)
    prof.langs = Compat.CleanPayloadField(tbl.langs or "", 18)
    prof.hours = Compat.CleanPayloadField(tbl.hours or "", 28)
    prof.bio = Compat.CleanPayloadField(tbl.bio or "", 70)
    if prof.enabled and ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
        local payload = ("SPR~%s~%s~%s~%s~%s~%s"):format(
            ns.version or "0.0.0",
            prof.role,
            prof.availability,
            prof.langs,
            prof.hours,
            prof.bio
        )
        if #payload <= 238 then
            self:SendGuildSync(payload)
        end
    end
    ns:Emit("SOCIAL_UPDATED")
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:GetPlayerSocialProfile(lookupKey)
    if not lookupKey or lookupKey == "" then return nil end
    local _, selfKey = ResolveSelfIdentity()
    if selfKey and selfKey == lookupKey then
        local mine = self:GetMySocialProfile()
        return mine.enabled and mine or nil
    end
    local scope = (Compat.ScopeKey and Compat.ScopeKey()) or "default"
    local map = ns.db and ns.db.socialProfiles and ns.db.socialProfiles[scope]
    local rec = type(map) == "table" and map[lookupKey] or nil
    if type(rec) == "table" then
        return rec
    end
    return nil
end

function Clan:_HandleCommunityPacket(cmd, parts, parsed, bucket, now)
    if cmd == "ABS" then
        local flag = parts[3]
        bucket.absences = type(bucket.absences) == "table" and bucket.absences or {}
        if flag == "1" then
            local uDate = Compat.CleanPayloadField(parts[4] or "", 18)
            local reason = Compat.CleanPayloadField(parts[5] or "", 48)
            if uDate ~= "" then
                bucket.absences[parsed.lookupKey] = { untilDate = uDate, reason = reason, updatedAt = now }
            end
        else
            bucket.absences[parsed.lookupKey] = nil
        end
        QueueClanEmit(0.5)
        return true
    elseif cmd == "POL" then
        if not IsSenderConfirmedInGuild(parsed.lookupKey) then return true end
        local pol = Clan:GetGuildHierarchyPolicy()
        if not IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.eventModMode or "OFFICERS", pol.eventModMaxRank or 1) then
            return true
        end
        local pollId = Compat.CleanPayloadField(parts[3] or "", 16)
        local creator = Compat.CleanPayloadField(parts[4] or parsed.displayName, 24)
        local title = Compat.CleanPayloadField(parts[5] or "", 48)
        if pollId ~= "" and title ~= "" then
            local opts = {}
            for i = 6, math.min(#parts, 10) do
                local co = Compat.CleanPayloadField(parts[i] or "", 24)
                if co ~= "" then opts[#opts + 1] = co end
            end
            if #opts >= 2 then
                bucket.polls = type(bucket.polls) == "table" and bucket.polls or {}
                local cur = bucket.polls[pollId]
                bucket.polls[pollId] = {
                    id = pollId,
                    title = title,
                    creator = creator,
                    creatorKey = parsed.lookupKey,
                    options = opts,
                    votes = (cur and type(cur.votes) == "table") and cur.votes or {},
                    closed = cur and cur.closed or false,
                    createdAt = (cur and cur.createdAt) or now,
                }
                QueueClanEmit(0.5)
            end
        end
        return true
    elseif cmd == "PVT" then
        local pollId = Compat.CleanPayloadField(parts[3] or "", 16)
        local optIdx = tonumber(parts[4])
        local p = type(bucket.polls) == "table" and bucket.polls[pollId] or nil
        if p and not p.closed and optIdx and optIdx >= 1 and optIdx <= #(p.options or {}) then
            p.votes = type(p.votes) == "table" and p.votes or {}
            p.votes[parsed.lookupKey] = optIdx
            QueueClanEmit(0.5)
        end
        return true
    elseif cmd == "PDL" then
        if not IsSenderConfirmedInGuild(parsed.lookupKey) then return true end
        local pollId = Compat.CleanPayloadField(parts[3] or "", 16)
        local del = (parts[4] == "1")
        local p = type(bucket.polls) == "table" and bucket.polls[pollId] or nil
        if p then
            local pol = Clan:GetGuildHierarchyPolicy()
            local canDel = (p.creatorKey and p.creatorKey == parsed.lookupKey)
                or IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.eventModMode or "OFFICERS", pol.eventModMaxRank or 1)
            if not canDel then return true end
            if del then
                bucket.polls[pollId] = nil
            else
                p.closed = true
            end
            QueueClanEmit(0.5)
        end
        return true
    elseif cmd == "GRC" then
        if not IsSenderConfirmedInGuild(parsed.lookupKey) then return true end
        local pol = Clan:GetGuildHierarchyPolicy()
        if not IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.infoMode or "OFFICERS", pol.infoMaxRank or 1) then
            return true
        end
        local recFlag = (parts[3] == "1")
        bucket.recruitment = {
            recruiting = recFlag,
            roles = Compat.CleanPayloadField(parts[4] or "", 28),
            schedule = Compat.CleanPayloadField(parts[5] or "", 36),
            minLevel = math.max(1, math.min(70, tonumber(parts[6]) or 1)),
            pitch = Compat.CleanPayloadField(parts[7] or "", 90),
            updatedBy = parsed.displayName,
            updatedAt = now,
        }
        QueueClanEmit(0.5)
        return true
    elseif cmd == "SPR" then
        if ns.db then
            ns.db.socialProfiles = type(ns.db.socialProfiles) == "table" and ns.db.socialProfiles or {}
            local scope = (Compat.ScopeKey and Compat.ScopeKey()) or "default"
            ns.db.socialProfiles[scope] = type(ns.db.socialProfiles[scope]) == "table" and ns.db.socialProfiles[scope] or {}
            ns.db.socialProfiles[scope][parsed.lookupKey] = {
                role = Compat.CleanPayloadField(parts[3] or "DPS", 12),
                availability = Compat.CleanPayloadField(parts[4] or "OPEN", 16),
                langs = Compat.CleanPayloadField(parts[5] or "", 18),
                hours = Compat.CleanPayloadField(parts[6] or "", 28),
                bio = Compat.CleanPayloadField(parts[7] or "", 70),
                updatedAt = now,
            }
            ns:Emit("SOCIAL_UPDATED")
        end
        return true
    end
    return false
end

function Clan:GetEventsList(filterId)
    local bucket = Store:GetClanScopeData()
    local out = {}
    for _, evt in pairs(bucket.events) do
        local include = true
        if evt.isAlliedEvent and evt.originGuild and evt.originGuild ~= "" and not self:IsAlliedEventSharingMutual(evt.originGuild) then
            include = false
        end
        if include and filterId and filterId ~= "all" then
            if filterId == "open" then
                include = evt.isOpen ~= false
            elseif filterId == "guild" then
                include = evt.isAlliedEvent ~= true
            elseif filterId == "allied" then
                include = evt.isAlliedEvent == true
            elseif filterId == "need_tank" then
                local sum = self:GetSignupSummary(evt)
                include = evt.isOpen ~= false and (tonumber(evt.needT) or 0) > sum.TANK
            elseif filterId == "need_heal" then
                local sum = self:GetSignupSummary(evt)
                include = evt.isOpen ~= false and (tonumber(evt.needH) or 0) > sum.HEALER
            else
                include = evt.category == filterId
            end
        end
        if include then
            table.insert(out, evt)
        end
    end
    table.sort(out, function(a, b)
        local aOpen = a.isOpen ~= false
        local bOpen = b.isOpen ~= false
        if aOpen ~= bOpen then return aOpen end
        return (a.createdAt or 0) > (b.createdAt or 0)
    end)
    return out
end

function Clan:GetOpenEventsCount()
    local bucket = Store:GetClanScopeData()
    local count = 0
    for _, evt in pairs(bucket.events) do
        if type(evt) == "table" and evt.isOpen ~= false and IsVisibleClanEvent(self, evt) then
            count = count + 1
        end
    end
    return count
end

local PROF_ID_TO_KEY = {}
for _, item in ipairs(Clan.PROFESSIONS) do
    if item.id ~= "NONE" and item.labelKey then
        PROF_ID_TO_KEY[item.id] = item.labelKey
    end
end
PROF_ID_TO_KEY.FIRST_AID = "First Aid"

local UTF8_ACCENT_FOLD = {
    ["á"] = "a", ["Á"] = "a", ["à"] = "a", ["À"] = "a", ["â"] = "a", ["Â"] = "a", ["ã"] = "a", ["Ã"] = "a",
    ["é"] = "e", ["É"] = "e", ["ê"] = "e", ["Ê"] = "e", ["è"] = "e", ["È"] = "e",
    ["í"] = "i", ["Í"] = "i", ["ì"] = "i", ["Ì"] = "i", ["î"] = "i", ["Î"] = "i",
    ["ó"] = "o", ["Ó"] = "o", ["ô"] = "o", ["Ô"] = "o", ["õ"] = "o", ["Õ"] = "o", ["ò"] = "o", ["Ò"] = "o",
    ["ú"] = "u", ["Ú"] = "u", ["ù"] = "u", ["Ù"] = "u", ["û"] = "u", ["Û"] = "u", ["ü"] = "u", ["Ü"] = "u",
    ["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

local function FoldProfText(str)
    if type(str) ~= "string" or str == "" then return "" end
    if not str:find("[\128-\255]") then
        return str:lower()
    end
    local lower = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(str)) or str:lower()
    return (lower:gsub("[\194-\244][\128-\191]+", UTF8_ACCENT_FOLD))
end

local function NormalizeProfId(val)
    if type(val) ~= "string" or val == "" then return "NONE" end
    if val == "FIRST_AID" or IsValidProfession(val) then
        return val
    end
    return "NONE"
end

local EXACT_PROF_ALIASES = {
    alchemy = "ALCHEMY", alquimia = "ALCHEMY",
    blacksmithing = "BLACKSMITHING", ferraria = "BLACKSMITHING", herreria = "BLACKSMITHING",
    enchanting = "ENCHANTING", encantamento = "ENCHANTING", encantamiento = "ENCHANTING",
    engineering = "ENGINEERING", engenharia = "ENGINEERING", ingenieria = "ENGINEERING",
    herbalism = "HERBALISM", herborismo = "HERBALISM", herboristeria = "HERBALISM", botanica = "HERBALISM",
    leatherworking = "LEATHERWORKING", couraria = "LEATHERWORKING", peleteria = "LEATHERWORKING", coureiro = "LEATHERWORKING",
    mining = "MINING", mineracao = "MINING", mineria = "MINING",
    skinning = "SKINNING", esfolamento = "SKINNING", desuello = "SKINNING",
    tailoring = "TAILORING", alfaiataria = "TAILORING", sastreria = "TAILORING",
    cooking = "COOKING", culinaria = "COOKING", cocina = "COOKING",
    fishing = "FISHING", pesca = "FISHING",
    ["first aid"] = "FIRST_AID", ["primeiros socorros"] = "FIRST_AID", ["primeros auxilios"] = "FIRST_AID",
}

local NOTE_TOKEN_RULES = {
    { pat = "primeiros socor", id = "FIRST_AID" },
    { pat = "primeros auxil", id = "FIRST_AID" },
    { pat = "first aid", id = "FIRST_AID" },
    { pat = "%f[%w]alchem", id = "ALCHEMY" },
    { pat = "%f[%w]alquim", id = "ALCHEMY" },
    { pat = "%f[%w]alch%f[%W]", id = "ALCHEMY" },
    { pat = "%f[%w]alq%f[%W]", id = "ALCHEMY" },
    { pat = "%f[%w]blacksmit", id = "BLACKSMITHING" },
    { pat = "%f[%w]ferrar", id = "BLACKSMITHING" },
    { pat = "%f[%w]ferreiro", id = "BLACKSMITHING" },
    { pat = "%f[%w]herrer", id = "BLACKSMITHING" },
    { pat = "%f[%w]bs%f[%W]", id = "BLACKSMITHING" },
    { pat = "%f[%w]enchant", id = "ENCHANTING" },
    { pat = "%f[%w]encant", id = "ENCHANTING" },
    { pat = "%f[%w]ench%f[%W]", id = "ENCHANTING" },
    { pat = "%f[%w]eng[ie]", id = "ENGINEERING" },
    { pat = "%f[%w]engenh", id = "ENGINEERING" },
    { pat = "%f[%w]ingeni", id = "ENGINEERING" },
    { pat = "%f[%w]eng%f[%W]", id = "ENGINEERING" },
    { pat = "%f[%w]herbal", id = "HERBALISM" },
    { pat = "%f[%w]herbor", id = "HERBALISM" },
    { pat = "%f[%w]herb%f[%W]", id = "HERBALISM" },
    { pat = "%f[%w]botan", id = "HERBALISM" },
    { pat = "%f[%w]leather", id = "LEATHERWORKING" },
    { pat = "%f[%w]courar", id = "LEATHERWORKING" },
    { pat = "%f[%w]peleter", id = "LEATHERWORKING" },
    { pat = "%f[%w]lw%f[%W]", id = "LEATHERWORKING" },
    { pat = "%f[%w]mining%f[%W]", id = "MINING" },
    { pat = "%f[%w]minera", id = "MINING" },
    { pat = "%f[%w]mineria", id = "MINING" },
    { pat = "%f[%w]miner%f[%W]", id = "MINING" },
    { pat = "%f[%w]min%f[%W]%s*[/+&]", id = "MINING" },
    { pat = "[/+&]%s*min%f[%W]", id = "MINING" },
    { pat = "%f[%w]skinning", id = "SKINNING" },
    { pat = "%f[%w]esfol", id = "SKINNING" },
    { pat = "%f[%w]desuell", id = "SKINNING" },
    { pat = "%f[%w]tailor", id = "TAILORING" },
    { pat = "%f[%w]alfaiat", id = "TAILORING" },
    { pat = "%f[%w]sastrer", id = "TAILORING" },
    { pat = "%f[%w]cooking", id = "COOKING" },
    { pat = "%f[%w]culin", id = "COOKING" },
    { pat = "%f[%w]cocina", id = "COOKING" },
    { pat = "%f[%w]fishing", id = "FISHING" },
    { pat = "%f[%w]pesca%f[%W]", id = "FISHING" },
}

function Clan:MatchProfessionId(rawName)
    if type(rawName) ~= "string" or rawName == "" then return "NONE" end
    local up = rawName:upper()
    if IsValidProfession(up) or up == "FIRST_AID" then
        return up
    end
    local folded = Compat.Trim and Compat.Trim(FoldProfText(rawName)) or FoldProfText(rawName)
    if EXACT_PROF_ALIASES[folded] then
        return EXACT_PROF_ALIASES[folded]
    end
    for _, rule in ipairs(NOTE_TOKEN_RULES) do
        if folded:find(rule.pat) then
            return rule.id
        end
    end
    return "NONE"
end

function Clan:ParseProfessionsFromNote(noteText)
    if type(noteText) ~= "string" or noteText == "" then
        return "NONE", "NONE"
    end
    local folded = FoldProfText(noteText)
    local found = {}
    local seen = {}
    for _, rule in ipairs(NOTE_TOKEN_RULES) do
        local pos = folded:find(rule.pat)
        if pos and not seen[rule.id] then
            seen[rule.id] = true
            table.insert(found, { id = rule.id, pos = pos })
        end
    end
    table.sort(found, function(a, b)
        if a.pos ~= b.pos then return a.pos < b.pos end
        return tostring(a.id or "") < tostring(b.id or "")
    end)
    local p1 = found[1] and found[1].id or "NONE"
    local p2 = found[2] and found[2].id or "NONE"
    return p1, p2
end

local function CollectLiveCharacterProfessions()
    local list = {}
    local seen = {}
    if GetProfessions and GetProfessionInfo then
        local okP, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
        if okP then
            local slots = { Safe.Value(p1), Safe.Value(p2), Safe.Value(p3), Safe.Value(p4), Safe.Value(p5), Safe.Value(p6) }
            for idx = 1, 6 do
                if slots[idx] then
                    local ok, name, _, rank, maxRank = pcall(GetProfessionInfo, slots[idx])
                    name = ok and Safe.String(name) or nil
                    local nameLow = name and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(name)) or name:lower()) or ""
                    if name and name ~= "" and not seen[nameLow] then
                        seen[nameLow] = true
                        list[#list + 1] = {
                            name = name,
                            rank = Safe.Number(rank) or 0,
                            maxRank = Safe.Number(maxRank) or 0,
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
                    currentHeader = sName and FoldProfText(sName) or ""
                elseif sName and sName ~= "" and not seen[sName:lower()] then
                    local inProfHeader = currentHeader:find("profiss", 1, true)
                        or currentHeader:find("profession", 1, true)
                        or currentHeader:find("profesion", 1, true)
                    local abandonable = (Safe.Value(isAbandonable) == true) or (Safe.Number(isAbandonable) == 1)
                    local pid = Clan:MatchProfessionId(sName)
                    if inProfHeader or abandonable or (pid ~= "NONE") then
                        seen[sName:lower()] = true
                        list[#list + 1] = {
                            name = sName,
                            rank = Safe.Number(sRank) or 0,
                            maxRank = Safe.Number(sMaxRank) or 0,
                            isPrimary = (abandonable or (inProfHeader and pid ~= "COOKING" and pid ~= "FIRST_AID" and pid ~= "FISHING")) and true or false,
                        }
                    end
                end
            end
        end
    end
    if #list == 0 and ns.db and ns.db.alts then
        local cur = (Store and Store.GetCurrentAltRecord and Store:GetCurrentAltRecord())
            or (Compat.CharacterKey and ns.db.alts[Compat.CharacterKey()])
        if cur and type(cur.professions) == "table" then
            return cur.professions
        end
    end
    return list
end

function Clan:AutoDetectMyProfessions(forceApply)
    self._lastProfAutoDetectAt = (GetTime and GetTime()) or time()
    local rawList = CollectLiveCharacterProfessions()
    local primaries, secondaries = {}, {}
    local rankById = {}
    for _, ap in ipairs(rawList) do
        if ap and ap.name then
            local pid = self:MatchProfessionId(ap.name)
            if pid ~= "NONE" then
                local rStr = ((ap.maxRank or 0) > 0) and string.format("%d/%d", ap.rank or 0, ap.maxRank or 0) or ""
                if not rankById[pid] then
                    rankById[pid] = { rank = rStr, label = ap.name }
                end
                if ap.isPrimary ~= false and pid ~= "COOKING" and pid ~= "FIRST_AID" and pid ~= "FISHING" then
                    if #primaries < 2 and primaries[1] ~= pid then
                        primaries[#primaries + 1] = pid
                    end
                else
                    secondaries[pid] = { id = pid, name = ap.name, rank = rStr }
                end
            end
        end
    end
    self._myDetectedPrimary = primaries
    self._myDetectedSecondaries = secondaries
    self._myDetectedRanks = rankById

    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    if not bucket then return false end

    local changed = false
    local p1 = NormalizeProfId(bucket.myProf1)
    local p2 = NormalizeProfId(bucket.myProf2)
    if (forceApply or (not bucket.userClearedProfs and p1 == "NONE" and p2 == "NONE")) and #primaries > 0 then
        local np1 = primaries[1] or "NONE"
        local np2 = primaries[2] or "NONE"
        if np1 ~= p1 or np2 ~= p2 then
            bucket.myProf1 = np1
            bucket.myProf2 = np2
            p1, p2 = np1, np2
            changed = true
        end
        if forceApply then
            bucket.userClearedProfs = nil
        end
    end
    local r1 = (p1 ~= "NONE" and rankById[p1] and rankById[p1].rank) or ""
    local r2 = (p2 ~= "NONE" and rankById[p2] and rankById[p2].rank) or ""
    if r1 ~= "" and bucket.myProf1Rank ~= r1 then
        bucket.myProf1Rank = r1
        changed = true
    elseif p1 == "NONE" and bucket.myProf1Rank ~= "" then
        bucket.myProf1Rank = ""
    end
    if r2 ~= "" and bucket.myProf2Rank ~= r2 then
        bucket.myProf2Rank = r2
        changed = true
    elseif p2 == "NONE" and bucket.myProf2Rank ~= "" then
        bucket.myProf2Rank = ""
    end

    if changed then
        ns:Emit("CLAN_UPDATED")
    end
    local profSig = table.concat({ p1, p2, r1, r2 }, "|")
    if profSig ~= "NONE|NONE||" and profSig ~= self._lastAutoSyncedProfSig then
        local hadPrev = (self._lastAutoSyncedProfSig ~= nil)
        self._lastAutoSyncedProfSig = profSig
        if hadPrev and ns.db and ns.db.settings and ns.db.settings.clanSync and not self:IsMessagingLocked() and IsInGuild and IsInGuild() then
            if C_Timer and C_Timer.After and not self._autoProfSyncQueued then
                self._autoProfSyncQueued = true
                C_Timer.After(4.5, function()
                    Clan._autoProfSyncQueued = false
                    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) or Clan:IsMessagingLocked() then return end
                    local curB = Store and Store.GetClanScopeData and Store:GetClanScopeData()
                    if curB then
                        local cp1 = IsValidProfession(curB.myProf1) and curB.myProf1 or "NONE"
                        local cp2 = IsValidProfession(curB.myProf2) and curB.myProf2 or "NONE"
                        local cNote = Compat.CleanPayloadField(curB.myCraftNote or "", 40)
                        Clan:SendGuildSync(("PRF~%s~%s~%s~%s~%s"):format(cp1, cp2, cNote, curB.myProf1Rank or "", curB.myProf2Rank or ""))
                    end
                end)
            end
        end
    end
    return (#primaries > 0 or next(secondaries) ~= nil), p1, p2, r1, r2
end

function Clan:CanEditMyGuildNote()
    if not (IsInGuild and IsInGuild()) then return false end
    return (CanEditPublicNote and Safe.Value(Safe.Call(CanEditPublicNote)) == true) or false
end

function Clan:PublishProfessionsToGuildNote(customNote)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false, L["In Combat"]
    end
    if not self:CanEditMyGuildNote() then
        return false, L["Your guild rank cannot edit your Guild Public Note."]
    end
    local bucket = Store:GetClanScopeData()
    local p1 = NormalizeProfId(bucket.myProf1)
    local p2 = NormalizeProfId(bucket.myProf2)
    if p1 == "NONE" and p2 == "NONE" then
        self:AutoDetectMyProfessions(true)
        p1 = NormalizeProfId(bucket.myProf1)
        p2 = NormalizeProfId(bucket.myProf2)
    end
    if p1 == "NONE" and p2 == "NONE" then
        return false, L["No professions detected to publish."]
    end

    local function ShortProf(pid, rankStr)
        local key = PROF_ID_TO_KEY[pid]
        local lbl = (key and L[key]) or pid
        if lbl and #lbl > 12 then lbl = TruncateUtf8Bytes(lbl, 12) end
        if rankStr and rankStr ~= "" then
            local cur = rankStr:match("^(%d+)")
            if cur then return lbl .. " " .. cur end
        end
        return lbl
    end

    local parts = {}
    if p1 ~= "NONE" then parts[#parts + 1] = ShortProf(p1, bucket.myProf1Rank) end
    if p2 ~= "NONE" then parts[#parts + 1] = ShortProf(p2, bucket.myProf2Rank) end
    local noteText = table.concat(parts, " / ")
    local extra = Compat.CleanInput(customNote or bucket.myCraftNote or "")
    if extra and extra ~= "" and (#noteText + 3 + #extra) <= 31 then
        noteText = noteText .. " - " .. extra
    end
    if #noteText > 31 then
        parts = {}
        if p1 ~= "NONE" then parts[#parts + 1] = ShortProf(p1, nil) end
        if p2 ~= "NONE" then parts[#parts + 1] = ShortProf(p2, nil) end
        noteText = table.concat(parts, "/")
    end
    if #noteText > 31 then
        noteText = TruncateUtf8Bytes(noteText, 31)
    end

    local targetIdx = nil
    if GetNumGuildMembers and GetGuildRosterInfo then
        local total = Safe.Number(Safe.Call(GetNumGuildMembers)) or 0
        for i = 1, total do
            local okRoster, fullName, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, guid = pcall(GetGuildRosterInfo, i)
            if okRoster then
                fullName = Safe.String(fullName)
                guid = Safe.String(guid)
                if Compat.IsMe(fullName, guid) then
                    targetIdx = i
                    break
                end
            end
        end
    end
    if not targetIdx then
        return false, L["Guild roster not loaded yet."]
    end
    local ok = false
    if C_GuildInfo and C_GuildInfo.SetNote then
        ok = pcall(C_GuildInfo.SetNote, targetIdx, noteText, true)
    elseif GuildRosterSetPublicNote then
        ok = pcall(GuildRosterSetPublicNote, targetIdx, noteText)
    end
    if ok then
        if C_GuildInfo and C_GuildInfo.GuildRoster then
            pcall(C_GuildInfo.GuildRoster)
        end
        ns:Emit("CLAN_UPDATED")
        return true, noteText
    end
    return false, L["Unable to update Guild Public Note right now."]
end

local CRAFT_KEYWORD_PROF_MAP = {
    flask = "ALCHEMY", frasco = "ALCHEMY", elixir = "ALCHEMY", potion = "ALCHEMY", pocao = "ALCHEMY", pocion = "ALCHEMY", pot = "ALCHEMY", transmut = "ALCHEMY",
    gem = "JEWELCRAFTING", gema = "JEWELCRAFTING", ring = "JEWELCRAFTING", anel = "JEWELCRAFTING", anillo = "JEWELCRAFTING", neck = "JEWELCRAFTING", colar = "JEWELCRAFTING", collar = "JEWELCRAFTING",
    bag = "TAILORING", bolsa = "TAILORING", mochila = "TAILORING", cloth = "TAILORING", tecido = "TAILORING", tela = "TAILORING", spellthread = "TAILORING",
    enchant = "ENCHANTING", encant = "ENCHANTING", vellum = "ENCHANTING", pergaminho = "ENCHANTING", rod = "ENCHANTING",
    scope = "ENGINEERING", mira = "ENGINEERING", bot = "ENGINEERING", repair = "ENGINEERING", jeeves = "ENGINEERING", ammo = "ENGINEERING", bullet = "ENGINEERING",
    buckle = "BLACKSMITHING", fivela = "BLACKSMITHING", hebilla = "BLACKSMITHING", plate = "BLACKSMITHING", placa = "BLACKSMITHING", shield = "BLACKSMITHING", escudo = "BLACKSMITHING",
    glyph = "INSCRIPTION", glifo = "INSCRIPTION", shoulder = "INSCRIPTION", deck = "INSCRIPTION", card = "INSCRIPTION",
    kit = "LEATHERWORKING", drum = "LEATHERWORKING", tambor = "LEATHERWORKING", leg = "LEATHERWORKING", leather = "LEATHERWORKING", couro = "LEATHERWORKING", cuero = "LEATHERWORKING",
    feast = "COOKING", banquete = "COOKING", food = "COOKING", comida = "COOKING",
    bandage = "FIRST_AID", atadura = "FIRST_AID", venda = "FIRST_AID",
    herb = "HERBALISM", erva = "HERBALISM", planta = "HERBALISM",
    ore = "MINING", miner = "MINING", bar = "MINING", barra = "MINING",
}

function Clan:GetProfessionsList(query, profFilter, sourceFilter)
    local nowClock = (GetTime and GetTime()) or 0
    if not self._myDetectedPrimary or (nowClock - (self._lastProfAutoDetectAt or 0)) >= 15 then
        self:AutoDetectMyProfessions(false)
    end
    local bucket = Store:GetClanScopeData()
    local q = (type(query) == "string" and query ~= "") and FoldProfText(query) or nil
    self._lastProfQuery = (type(query) == "string" and query ~= "") and Compat.CleanInput(query) or nil
    local craftProfHint = nil
    if q then
        for kw, mappedProf in pairs(CRAFT_KEYWORD_PROF_MAP) do
            if q:find(kw, 1, true) then
                craftProfHint = mappedProf
                break
            end
        end
    end
    local pf = (type(profFilter) == "string" and profFilter ~= "" and profFilter ~= "ALL") and NormalizeProfId(profFilter) or nil
    local sf = (type(sourceFilter) == "string" and sourceFilter ~= "") and sourceFilter:upper() or "ALL"

    local socialByLookup = GetGuildSocialLookupMap()
    local function GetLiveGuildRow(key)
        return GetLiveGuildRowFromMap(socialByLookup, key)
    end

    local entries = {}
    local function UpsertEntry(key, data)
        if not key or key == "" then return end
        local p1 = NormalizeProfId(data.prof1)
        local p2 = NormalizeProfId(data.prof2)
        if p1 == "NONE" and p2 ~= "NONE" then
            p1, p2 = p2, "NONE"
        end
        local hasSec = type(data.secProfIds) == "table" and next(data.secProfIds) ~= nil
        if p1 == "NONE" and p2 == "NONE" and not hasSec then
            return
        end
        local cur = entries[key]
        if cur then
            if data.isSelf then cur.isSelf = true end
            if data.isAlt and not cur.isSelf then cur.isAlt = true end
            if data.altGuild and data.altGuild ~= "" and (not cur.altGuild or cur.altGuild == "") then
                cur.altGuild = data.altGuild
            end
            if data.online then cur.online = true end
            if p1 ~= "NONE" and (cur.prof1 == "NONE" or (data.priority or 0) >= (cur.priority or 0)) then
                cur.prof1 = p1
                cur.prof2 = p2
                if data.prof1Rank and data.prof1Rank ~= "" then cur.prof1Rank = data.prof1Rank end
                if data.prof2Rank and data.prof2Rank ~= "" then cur.prof2Rank = data.prof2Rank end
                if data.sourceTag then cur.sourceTag = data.sourceTag end
                cur.priority = data.priority or cur.priority
            end
            if data.craftNote and data.craftNote ~= "" and (not cur.craftNote or cur.craftNote == "") then
                cur.craftNote = data.craftNote
            end
            if data.guildNote and data.guildNote ~= "" and (not cur.guildNote or cur.guildNote == "") then
                cur.guildNote = data.guildNote
            end
            if data.secSummary and data.secSummary ~= "" then cur.secSummary = data.secSummary end
            if data.secProfIds then
                cur.secProfIds = cur.secProfIds or {}
                for k, v in pairs(data.secProfIds) do cur.secProfIds[k] = v end
            end
            if (not cur.updatedAt or (data.updatedAt or 0) > cur.updatedAt) and data.updatedAt then
                cur.updatedAt = data.updatedAt
            end
            return
        end
        data.lookupKey = key
        data.prof1 = p1
        data.prof2 = p2
        entries[key] = data
    end

    -- 1. Current Player (auto-detected + synced craftNote)
    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myDisplay = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player")) or "Player"
    local myParsed = Compat.ParseCharacterName(myDisplay)
    local myKey = (myParsed and myParsed.lookupKey) or myDisplay:lower()
    local myGuildRow = GetLiveGuildRow(myKey)
    local _, myClass = Safe.Call(UnitClass, "player")
    local secIds, secParts = {}, {}
    for sid, sInfo in pairs(self._myDetectedSecondaries or {}) do
        secIds[sid] = true
        local kLbl = PROF_ID_TO_KEY[sid]
        local lbl = (kLbl and L[kLbl]) or sInfo.name or sid
        secParts[#secParts + 1] = (sInfo.rank and sInfo.rank ~= "") and (lbl .. " " .. sInfo.rank) or lbl
    end
    table.sort(secParts)
    UpsertEntry(myKey, {
        displayName = (myParsed and myParsed.displayName) or myDisplay,
        prof1 = bucket.myProf1,
        prof2 = bucket.myProf2,
        prof1Rank = bucket.myProf1Rank or "",
        prof2Rank = bucket.myProf2Rank or "",
        craftNote = bucket.myCraftNote or "",
        guildNote = (myGuildRow and myGuildRow.note) or "",
        secProfIds = secIds,
        secSummary = table.concat(secParts, " · "),
        isSelf = true,
        isGuild = (IsInGuild and IsInGuild() == true) or (myGuildRow ~= nil),
        online = true,
        level = Safe.Number(Safe.Call(UnitLevel, "player")) or (myGuildRow and myGuildRow.level),
        classFile = Safe.String(myClass) or (myGuildRow and myGuildRow.classFile),
        rankName = myGuildRow and myGuildRow.rankName or nil,
        area = Compat.CurrentZoneName and Compat.CurrentZoneName() or (myGuildRow and myGuildRow.area),
        guid = Safe.String(Safe.Call(UnitGUID, "player")),
        sourceTag = "SELF",
        priority = 4,
        updatedAt = time(),
    })

    -- 2. Synced SocialCentral Guild Peers (SCentral1)
    for key, peer in pairs(bucket.peers or {}) do
        if type(peer) == "table" then
            local live = GetLiveGuildRow(key)
            local isOnline = (live and live.online == true) or ((time() - (peer.updatedAt or 0)) <= 900)
            UpsertEntry(key, {
                displayName = (live and live.displayName) or peer.displayName or key,
                prof1 = peer.prof1,
                prof2 = peer.prof2,
                prof1Rank = peer.prof1Rank or "",
                prof2Rank = peer.prof2Rank or "",
                craftNote = peer.craftNote or "",
                guildNote = (live and live.note) or "",
                isSelf = Compat.IsMe(peer.displayName or key, live and live.guid),
                isGuild = true,
                online = isOnline,
                level = live and live.level,
                classFile = (live and live.classFile) or peer.classFile,
                rankName = live and live.rankName,
                area = live and live.area,
                guid = live and live.guid,
                hasAddon = true,
                sourceTag = "SC",
                priority = 3,
                updatedAt = peer.updatedAt,
            })
        end
    end

    -- 3. Passive Guild Chat |Htrade: links & craft offers
    local nowTs = time()
    for key, chatRec in pairs(self.passiveChatProfs or {}) do
        if type(chatRec) == "table" and (nowTs - (chatRec.updatedAt or 0)) <= 21600 then
            local live = GetLiveGuildRow(key)
            UpsertEntry(key, {
                displayName = (live and live.displayName) or chatRec.displayName or key,
                prof1 = chatRec.prof1,
                prof2 = chatRec.prof2,
                prof1Rank = chatRec.prof1Rank or "",
                prof2Rank = chatRec.prof2Rank or "",
                craftNote = chatRec.craftNote or "",
                guildNote = (live and live.note) or "",
                isSelf = false,
                isGuild = true,
                online = (live == nil) and true or (live.online == true),
                level = live and live.level,
                classFile = live and live.classFile,
                rankName = live and live.rankName,
                area = live and live.area,
                guid = live and live.guid,
                sourceTag = "CHAT",
                priority = 2,
                updatedAt = chatRec.updatedAt,
            })
        else
            self.passiveChatProfs[key] = nil
        end
    end

    -- 4. Guild Roster Public Note Profession Scanner (zero addon required on guildmate!)
    for key, live in pairs(socialByLookup or {}) do
        if type(live) == "table" and live.sources and live.sources.guild == true and type(live.note) == "string" and live.note ~= "" then
            local np1, np2 = self:ParseProfessionsFromNote(live.note)
            if np1 ~= "NONE" or np2 ~= "NONE" then
                UpsertEntry(key, {
                    displayName = live.displayName or key,
                    prof1 = np1,
                    prof2 = np2,
                    craftNote = "",
                    guildNote = live.note,
                    isSelf = Compat.IsMe(live.displayName or key, live.guid),
                    isGuild = true,
                    online = (live.online == true),
                    level = live.level,
                    classFile = live.classFile,
                    rankName = live.rankName,
                    area = live.area,
                    guid = live.guid,
                    sourceTag = "NOTE",
                    priority = 1,
                    updatedAt = live.lastOnlineTs or (live.online and nowTs or nil),
                })
            end
        end
    end

    -- 5. Player's Own Alts on Current Realm Pool
    local curAltKey = (Store and Store.GetCurrentAltKey and Store:GetCurrentAltKey()) or ""
    local curCharKey = Compat.CharacterKey and Compat.CharacterKey() or ""
    if Store and Store.GetAltsList then
        for _, alt in ipairs(Store:GetAltsList()) do
            if type(alt) == "table" and alt.key ~= curAltKey and alt.key ~= curCharKey and alt.legacyKey ~= curCharKey and (not alt.faction or alt.faction == Compat.PlayerFaction()) and type(alt.professions) == "table" and #alt.professions > 0 then
                local altName = alt.fullName or alt.name or alt.key
                local altParsed = Compat.ParseCharacterName(altName)
                local altKey = (altParsed and altParsed.lookupKey) or ("alt:" .. tostring(alt.key))
                local ap1, ap2, ar1, ar2 = "NONE", "NONE", "", ""
                local aSecIds, aSecParts = {}, {}
                for _, ap in ipairs(alt.professions) do
                    if ap and ap.name then
                        local pid = self:MatchProfessionId(ap.name)
                        if pid ~= "NONE" then
                            local rStr = ((ap.maxRank or 0) > 0) and string.format("%d/%d", ap.rank or 0, ap.maxRank or 0) or ""
                            if ap.isPrimary ~= false and pid ~= "COOKING" and pid ~= "FIRST_AID" and pid ~= "FISHING" then
                                if ap1 == "NONE" then
                                    ap1, ar1 = pid, rStr
                                elseif ap2 == "NONE" and pid ~= ap1 then
                                    ap2, ar2 = pid, rStr
                                end
                            else
                                aSecIds[pid] = true
                                local kLbl = PROF_ID_TO_KEY[pid]
                                local lbl = (kLbl and L[kLbl]) or ap.name or pid
                                aSecParts[#aSecParts + 1] = (rStr ~= "") and (lbl .. " " .. rStr) or lbl
                            end
                        end
                    end
                end
                if ap1 == "NONE" and next(aSecIds) ~= nil then
                    if aSecIds.COOKING then
                        ap1 = "COOKING"
                    elseif aSecIds.FIRST_AID then
                        ap1 = "FIRST_AID"
                    else
                        local bestSid
                        for sid in pairs(aSecIds) do
                            if not bestSid or sid < bestSid then
                                bestSid = sid
                            end
                        end
                        ap1 = bestSid or "NONE"
                    end
                end
                if ap1 ~= "NONE" then
                    UpsertEntry(altKey, {
                        displayName = (altParsed and altParsed.displayName) or altName,
                        prof1 = ap1,
                        prof2 = ap2,
                        prof1Rank = ar1,
                        prof2Rank = ar2,
                        craftNote = "",
                        guildNote = (alt.guild and alt.guild ~= "") and ("<" .. alt.guild .. ">") or "",
                        secProfIds = aSecIds,
                        secSummary = table.concat(aSecParts, " · "),
                        isSelf = false,
                        isAlt = true,
                        isGuild = false,
                        online = false,
                        level = alt.level,
                        classFile = alt.classFile,
                        area = alt.zone,
                        altGuild = alt.guild,
                        altKey = alt.key,
                        sourceTag = "ALT",
                        priority = 1,
                        updatedAt = alt.lastActive,
                    })
                end
            end
        end
    end

    local function MatchesSource(e)
        if sf == "ONLINE" then
            return e.online == true and (e.isGuild or e.isSelf)
        elseif sf == "GUILD" then
            return e.isGuild == true or e.isSelf == true
        elseif sf == "ALTS" then
            return e.isAlt == true or e.isSelf == true
        elseif sf == "SYNC" then
            return e.sourceTag == "SC" or e.isSelf == true
        end
        return true
    end

    local profCounts = {}
    local out = {}
    local altRecipesByDisp = nil
    for _, entry in pairs(entries) do
        if MatchesSource(entry) then
            local counted = {}
            local profIds = { entry.prof1, entry.prof2 }
            for pi = 1, 2 do
                local pid = profIds[pi]
                if pid and pid ~= "NONE" and not counted[pid] then
                    counted[pid] = true
                    profCounts[pid] = (profCounts[pid] or 0) + 1
                end
            end
            for sid in pairs(entry.secProfIds or {}) do
                if not counted[sid] then
                    counted[sid] = true
                    profCounts[sid] = (profCounts[sid] or 0) + 1
                end
            end

            local passProf = (not pf)
                or entry.prof1 == pf
                or entry.prof2 == pf
                or (entry.secProfIds and entry.secProfIds[pf] == true)
            if passProf then
                local matchedRecipeObj = nil
                local recCount = 0
                if entry.isSelf and ns.Alts and ns.Alts.GetRecipeSummaryStats then
                    recCount = select(1, ns.Alts:GetRecipeSummaryStats()) or 0
                elseif entry.isAlt and ns.db and ns.db.alts then
                    local foundAlt = (entry.altKey and ns.db.alts[entry.altKey]) or ns.db.alts[entry.lookupKey]
                    if not foundAlt then
                        for _, aRec in pairs(ns.db.alts) do
                            if type(aRec) == "table" and (not Store or not Store.AltMatchesWorldScope or Store:AltMatchesWorldScope(aRec, "pool")) then
                                local aLk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(aRec.fullName or aRec.name)
                                if (aLk and aLk == entry.lookupKey)
                                    or (aRec.fullName and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(aRec.fullName)) or aRec.fullName:lower()) == entry.lookupKey)
                                    or (aRec.name and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(aRec.name)) or aRec.name:lower()) == entry.lookupKey)
                                then
                                    foundAlt = aRec
                                    break
                                end
                            end
                        end
                    end
                    if foundAlt and type(foundAlt.recipes) == "table" then
                        for _, rb in pairs(foundAlt.recipes) do
                            if type(rb) == "table" then
                                recCount = recCount + (tonumber(rb.cnt) or 0)
                            end
                        end
                    end
                end
                if recCount > 0 then
                    entry.recipeCount = recCount
                end

                local passQuery = true
                if q then
                    local k1 = PROF_ID_TO_KEY[entry.prof1]
                    local k2 = PROF_ID_TO_KEY[entry.prof2]
                    local p1Label = (k1 and L[k1]) or entry.prof1 or ""
                    local p2Label = (k2 and L[k2]) or entry.prof2 or ""
                    local hay = FoldProfText(
                        (entry.displayName or "") .. " " ..
                        p1Label .. " " .. (entry.prof1 or "") .. " " ..
                        p2Label .. " " .. (entry.prof2 or "") .. " " ..
                        (entry.secSummary or "") .. " " ..
                        (entry.craftNote or "") .. " " ..
                        (entry.guildNote or "") .. " " ..
                        (entry.rankName or "") .. " " ..
                        (entry.area or "")
                    )
                    local matchesCraftHint = craftProfHint and (
                        entry.prof1 == craftProfHint
                        or entry.prof2 == craftProfHint
                        or (entry.secProfIds and entry.secProfIds[craftProfHint] == true)
                    )
                    if entry.isSelf and ns.Alts and ns.Alts.MatchMyRecipesForQuery then
                        local myHits = ns.Alts:MatchMyRecipesForQuery(nil, query, 1)
                        if myHits and myHits[1] then
                            matchedRecipeObj = myHits[1]
                        end
                    elseif entry.isAlt and ns.Alts and ns.Alts.SearchAllRecipes then
                        if not altRecipesByDisp then
                            altRecipesByDisp = {}
                            local altGroups = ns.Alts:SearchAllRecipes(query, nil, Compat.PlayerFaction and Compat.PlayerFaction() or nil, "pool")
                            for _, ag in ipairs(altGroups or {}) do
                                if ag.displayName and type(ag.items) == "table" and #ag.items > 0 then
                                    local dispLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(ag.displayName)) or ag.displayName:lower()
                                    altRecipesByDisp[dispLow] = ag.items
                                end
                            end
                        end
                        local eDispLow = entry.displayName and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(entry.displayName)) or entry.displayName:lower()) or nil
                        local altItems = eDispLow and altRecipesByDisp[eDispLow]
                        if type(altItems) == "table" then
                            for _, it in ipairs(altItems) do
                                if it and (not pf or it._profCode == pf) then
                                    matchedRecipeObj = {
                                        name = it.name,
                                        itemID = it.itemID,
                                        profCode = it._profCode,
                                        reagents = it._reagentsSummary,
                                    }
                                    break
                                end
                            end
                        end
                    elseif type(bucket.recipesCache) == "table" then
                        for _, recItem in pairs(bucket.recipesCache) do
                            if type(recItem) == "table" and type(recItem.crafters) == "table" and recItem.crafters[entry.lookupKey] then
                                if (not pf or recItem.profCode == pf) and FoldProfText(recItem.name or ""):find(q, 1, true) then
                                    matchedRecipeObj = recItem
                                    break
                                end
                            end
                        end
                    end
                    if matchedRecipeObj then
                        entry.matchedRecipe = matchedRecipeObj.name
                        entry.matchedRecipeItemID = matchedRecipeObj.itemID
                        entry.matchedRecipeReagents = matchedRecipeObj.reagents
                    elseif not matchesCraftHint and not hay:find(q, 1, true) then
                        passQuery = false
                    end
                end
                if passQuery then
                    table.insert(out, entry)
                end
            end
        end
    end

    table.sort(out, function(a, b)
        local aHit = (a.matchedRecipe ~= nil)
        local bHit = (b.matchedRecipe ~= nil)
        if aHit ~= bHit then return aHit end
        if a.isSelf ~= b.isSelf then return a.isSelf == true end
        local aOn = a.online == true
        local bOn = b.online == true
        if aOn ~= bOn then return aOn end
        if (a.priority or 0) ~= (b.priority or 0) then return (a.priority or 0) > (b.priority or 0) end
        return (a.displayName or "") < (b.displayName or "")
    end)
    return out, profCounts
end

function Clan:RecordGuildRecipeMatch(lookupKey, displayName, profCode, itemID, spellID, recipeName)
    if not lookupKey or lookupKey == "" or not recipeName or recipeName == "" then return end
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    if type(bucket) ~= "table" then return end
    bucket.recipesCache = bucket.recipesCache or {}

    local numId = tonumber(itemID) or 0
    local numSpell = tonumber(spellID) or 0
    local rKey = (numId > 0 and ("i:" .. numId))
        or (numSpell > 0 and ("s:" .. numSpell))
        or ("n:" .. FoldProfText(recipeName):sub(1, 36))

    local totalEntries = 0
    for _ in pairs(bucket.recipesCache) do totalEntries = totalEntries + 1 end
    if totalEntries >= 100 and not bucket.recipesCache[rKey] then
        local oldestKey, oldestTs = nil, math.huge
        for k, v in pairs(bucket.recipesCache) do
            local ts = (type(v) == "table" and tonumber(v.updatedAt)) or 0
            if ts < oldestTs then
                oldestTs = ts
                oldestKey = k
            end
        end
        if oldestKey then bucket.recipesCache[oldestKey] = nil end
    end

    local now = time()
    local rec = bucket.recipesCache[rKey]
    if type(rec) ~= "table" then
        rec = {
            rKey = rKey,
            name = recipeName,
            itemID = (numId > 0) and numId or nil,
            spellID = (numSpell > 0) and numSpell or nil,
            profCode = NormalizeProfId(profCode),
            updatedAt = now,
            crafters = {},
        }
        bucket.recipesCache[rKey] = rec
    else
        rec.updatedAt = now
        if rec.name == "" then rec.name = recipeName end
        if (not rec.profCode or rec.profCode == "NONE") then rec.profCode = NormalizeProfId(profCode) end
    end

    rec.crafters = rec.crafters or {}
    rec.crafters[lookupKey] = {
        displayName = displayName or lookupKey,
        profCode = NormalizeProfId(profCode),
        updatedAt = now,
    }
    local cCount = 0
    for _ in pairs(rec.crafters) do cCount = cCount + 1 end
    if cCount > 12 then
        local dropKey, dropTs = nil, math.huge
        for ck, cv in pairs(rec.crafters) do
            local ts = (type(cv) == "table" and tonumber(cv.updatedAt)) or 0
            if ts < dropTs then
                dropTs = ts
                dropKey = ck
            end
        end
        if dropKey then rec.crafters[dropKey] = nil end
    end
end

function Clan:GetCachedRecipeCrafters(itemID, itemName)
    if not (IsInGuild and IsInGuild()) then return nil end
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local cache = type(bucket) == "table" and bucket.recipesCache
    if type(cache) ~= "table" or next(cache) == nil then return nil end

    local numId = tonumber(itemID) or 0
    local entry = (numId > 0) and cache["i:" .. numId] or nil
    if not entry and type(itemName) == "string" and itemName ~= "" then
        local qFold = FoldProfText(itemName)
        if qFold ~= "" then
            for _, cand in pairs(cache) do
                if type(cand) == "table" and FoldProfText(cand.name or "") == qFold then
                    entry = cand
                    break
                end
            end
        end
    end
    if not (entry and type(entry.crafters) == "table") then
        return nil
    end

    local out = {}
    local pMap = PROF_ID_TO_KEY
    for lk, info in pairs(entry.crafters) do
        if type(info) == "table" and not Compat.IsMe(info.displayName or lk) then
            local kLbl = pMap[info.profCode or entry.profCode]
            out[#out + 1] = {
                lookupKey = lk,
                displayName = info.displayName or lk,
                profCode = info.profCode or entry.profCode,
                profName = (kLbl and L[kLbl]) or info.profCode or "",
                updatedAt = info.updatedAt or 0,
            }
        end
    end
    if #out == 0 then return nil end
    table.sort(out, function(a, b)
        local au, bu = a.updatedAt or 0, b.updatedAt or 0
        if au ~= bu then return au > bu end
        return tostring(a.lookupKey or "") < tostring(b.lookupKey or "")
    end)
    return out
end

function Clan:RequestGuildRecipeSearch(queryText, itemID)
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
        if ns.BuildSettingsLink then
            ns:Print("%s %s", L["Enable Clan guild sync (opt-in) in Settings or above to sync with guildmates."], ns:BuildSettingsLink("general", "guild"))
        else
            ns:Print(L["Enable Clan guild sync (opt-in) in Settings or above to sync with guildmates."])
        end
        return false, "sync_off"
    end
    if not (IsInGuild and IsInGuild()) then
        ns:Print(L["No guild"])
        return false, "no_guild"
    end
    local cleanQ = Compat.CleanPayloadField(queryText or "", 44)
    local numId = math.max(0, tonumber(itemID) or 0)
    if (#cleanQ < 2) and numId <= 0 then
        return false, "short_query"
    end
    local monoNow = GetTime and GetTime() or 0
    if (monoNow - (self.lastRecipeQueryAt or 0)) < 8.0 then
        local rem = math.ceil(8.0 - (monoNow - (self.lastRecipeQueryAt or 0)))
        ns:Print(L["Recipe search cooldown: %ds remaining."]:format(math.max(1, rem)))
        return false, "cooldown"
    end
    self._recipeQuerySeq = (self._recipeQuerySeq or 0) + 1
    local reqId = tostring(time() % 100000) .. tostring(self._recipeQuerySeq)
    local payload = ("CRQ~%s~%d~%s"):format(reqId, numId, cleanQ)
    local sent = TransmitAddonMessage(self, payload, "GUILD", false)
    if sent then
        self.lastRecipeQueryAt = monoNow
        return true, reqId
    end
    ns:Print(L["Clan sync throttled or blocked during combat."])
    return false, "throttled"
end

function Clan:SetPreferredRightView(viewId)
    self.preferredRightView = viewId
end

function Clan:ConsumePreferredRightView()
    local v = self.preferredRightView
    self.preferredRightView = nil
    return v
end

local function MatchesAlertFilter(haystack)
    local rawFilter = ns.db and ns.db.settings and ns.db.settings.clanLfgAlertFilter
    if type(rawFilter) ~= "string" then return true end
    local trimmed = rawFilter:match("^%s*(.-)%s*$")
    if trimmed == "" then return true end
    local low = (haystack or ""):lower()
    for token in trimmed:gmatch("[^,;]+") do
        local kw = token:match("^%s*(.-)%s*$"):lower()
        if kw ~= "" and low:find(kw, 1, true) then
            return true
        end
    end
    return false
end

function Clan:MaybeNotifyClanLFG(lookupKey, displayName, classFile, summaryText, activityText, isDungeon, sourceType, peerLevelHint, sourceBadgeOverride)
    local s = ns.db and ns.db.settings
    if not (s and s.clanLfgAlertEnabled) then return false end
    if not lookupKey or not displayName or Compat.IsMe(displayName) then return false end

    local myLevel = Safe.Number(Safe.Call(UnitLevel, "player")) or 0
    local peerLevel = tonumber(peerLevelHint) or 0
    if peerLevel <= 0 and Store then
        local rRec = Store.guildRosterRanks and Store.guildRosterRanks[lookupKey]
        local sRec = Store.socialByLookup and Store.socialByLookup[lookupKey]
        peerLevel = (rRec and tonumber(rRec.level)) or (sRec and tonumber(sRec.level)) or 0
    end
    local isNearLevel = (myLevel > 0 and peerLevel > 0) and ((myLevel >= 60 and peerLevel >= 60) or math.abs(peerLevel - myLevel) <= 5)
    if s.clanLfgAlertNearLevel ~= false and myLevel > 0 and peerLevel > 0 and not isNearLevel then
        return false
    end

    if s.clanLfgAlertDungeonsOnly ~= false and not isDungeon and not (isNearLevel and (sourceType == "LFG" or sourceType == "OFFICIAL_LFG" or sourceType == "TAG" or sourceType == "ALLY_LFG")) then
        return false
    end

    local combined = ((activityText or "") .. " " .. (summaryText or ""))
    if not MatchesAlertFilter(combined) then
        return false
    end

    local now = time()
    self.lfgAlertCooldowns = self.lfgAlertCooldowns or {}
    if not self._lastAlertCooldownPruneAt or (now - self._lastAlertCooldownPruneAt) >= 60 then
        self._lastAlertCooldownPruneAt = now
        for k, ts in pairs(self.lfgAlertCooldowns) do
            if (now - (ts or 0)) >= 180 then
                self.lfgAlertCooldowns[k] = nil
            end
        end
    end
    local prevAt = self.lfgAlertCooldowns[lookupKey] or 0
    if (now - prevAt) < 180 then
        return false
    end
    self.lfgAlertCooldowns[lookupKey] = now

    local badgeLabel = (type(sourceBadgeOverride) == "string" and sourceBadgeOverride ~= "") and sourceBadgeOverride or L["Clan LFG"]
    local hex = Compat.ClassHex(classFile)
    local nameCol = hex .. displayName .. "|r"
    local cleanMsg = Compat.CleanPayloadField(summaryText ~= "" and summaryText or activityText or "LFG", 90)
    local focusSilenced = (Compat.IsFocusSilenced and Compat.IsFocusSilenced(lookupKey or displayName)) == true
    local wLink = "|Haddon:SCentral:w:" .. displayName .. "|h|cff58a6ff[" .. L["Chat"] .. "]|r|h"
    local cLink = "|Haddon:SCentral:clanlfg:" .. tostring(lookupKey or "") .. "|h|cfff2c94c[" .. badgeLabel .. "]|r|h"
    if not focusSilenced then
        ns:Print(("|cff3fb950[%s]|r %s: %s %s %s"):format(L["Dungeon LFG Alert"], nameCol, cleanMsg, wLink, cLink))
        if s.clanLfgAlertSound ~= false then
            PlayClanAlertSound(self, SOUNDKIT and (SOUNDKIT.MAP_PING or 3175))
        end
        self:IncrementNotificationCount(1)
    end
    ns:Emit("CLAN_LFG_ALERT", {
        lookupKey = lookupKey,
        displayName = displayName,
        classFile = classFile,
        summary = cleanMsg,
        activity = activityText or "",
        isDungeon = isDungeon,
        sourceType = sourceType or "LFG",
        ts = now,
    })
    ns:Emit("ADDON_MESSAGE_NOTIFY", {
        id = "clanlfg:" .. lookupKey .. ":" .. tostring(now),
        kind = "CLAN_LFG",
        sourceTag = badgeLabel,
        lookupKey = lookupKey,
        sender = displayName,
        senderClass = classFile,
        activity = activityText or "",
        text = cleanMsg,
        ts = now,
        priority = 1,
    })
    return true
end

local function FoldWatcherText(text)
    if type(text) ~= "string" or text == "" then return "" end
    return text:lower()
        :gsub("á", "a"):gsub("à", "a"):gsub("ã", "a"):gsub("â", "a")
        :gsub("é", "e"):gsub("ê", "e"):gsub("í", "i")
        :gsub("ó", "o"):gsub("ô", "o"):gsub("õ", "o")
        :gsub("ú", "u"):gsub("ç", "c"):gsub("ñ", "n")
        :gsub("'", ""):gsub("`", "")
end

function Clan:MatchWatchedLfgActivity(activityText, noteText, activityIds, canonicalKey, canonicalLabel)
    local s = ns.db and ns.db.settings
    if not s or s.lfgWatchersEnabled == false then
        return false, nil
    end
    local watched = type(s.lfgWatchedActivities) == "table" and s.lfgWatchedActivities or nil
    if watched and next(watched) ~= nil then
        if canonicalKey and watched[canonicalKey] then
            local lbl = (type(watched[canonicalKey]) == "string" and watched[canonicalKey] ~= "") and watched[canonicalKey] or canonicalLabel or canonicalKey
            return true, lbl
        end
        if type(activityIds) == "table" then
            for i = 1, #activityIds do
                local offKey = "off_" .. tostring(activityIds[i])
                if watched[offKey] then
                    local lbl = (type(watched[offKey]) == "string" and watched[offKey] ~= "") and watched[offKey] or canonicalLabel or activityText or offKey
                    return true, lbl
                end
            end
        end
        local foldedHay = FoldWatcherText((activityText or "") .. " " .. (noteText or ""))
        if foldedHay ~= "" then
            local paddedHay = " " .. foldedHay:gsub("[%p%c]", " ") .. " "
            for _, wVal in pairs(watched) do
                if type(wVal) == "string" and #wVal >= 2 then
                    local foldedW = FoldWatcherText(wVal):match("^([^(]+)") or ""
                    foldedW = foldedW:match("^%s*(.-)%s*$") or ""
                    if #foldedW >= 4 and foldedHay:find(foldedW, 1, true) then
                        return true, wVal
                    elseif #foldedW >= 2 and paddedHay:find(" " .. foldedW .. " ", 1, true) then
                        return true, wVal
                    end
                end
            end
        end
    end

    local rawFilter = s.clanLfgAlertFilter
    if type(rawFilter) == "string" and rawFilter:match("%S") then
        local foldedHay = FoldWatcherText((activityText or "") .. " " .. (noteText or ""))
        if foldedHay ~= "" then
            for token in rawFilter:gmatch("[^,;]+") do
                local kw = FoldWatcherText(token):match("^%s*(.-)%s*$") or ""
                if #kw >= 2 and foldedHay:find(kw, 1, true) then
                    return true, token:match("^%s*(.-)%s*$") or kw
                end
            end
        end
    end
    return false, nil
end

function Clan:MaybeTriggerLfgWatcher(item, sourceType)
    if not item or item.isSelf or item.isUnknownLeader or item.secretLeaderName ~= nil then
        return false
    end
    if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("lfg") then
        return false
    end
    local s = ns.db and ns.db.settings
    if not s or s.lfgWatchersEnabled == false then
        return false
    end
    if not self:HasActiveLfgWatchers() then
        return false
    end
    local lookupKey = item.lookupKey or (item.displayName and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(item.displayName)) or item.displayName:lower()))
    local displayName = item.displayName or item.lookupKey
    if not lookupKey or not displayName or displayName == "" or (Compat.IsMe and Compat.IsMe(displayName, item.guid)) then
        return false
    end
    if item.hasAvoidMember or item.hasAvoidSignup or item.isEnemyGuild then
        return false
    end
    if Store then
        if Store.IsAccountIgnored and Store:IsAccountIgnored(lookupKey) then
            return false
        end
        local sMeta = Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lookupKey)
        if sMeta and sMeta.flag == "AVOID" then
            return false
        end
    end

    local canonicalKey, canonicalLabel = item._canonicalBucketKey, item._canonicalActivityLabel
    if (not canonicalKey or not canonicalLabel) and ns.LFGFrameTab and ns.LFGFrameTab.ResolveItemCanonicalBucket then
        canonicalKey, canonicalLabel = ns.LFGFrameTab:ResolveItemCanonicalBucket(item)
    end
    local matched, matchedLabel = self:MatchWatchedLfgActivity(item.activity, item.note, item.activityIds, canonicalKey, canonicalLabel)
    if not matched then
        return false
    end

    local now = time()
    self.lfgWatcherCooldowns = self.lfgWatcherCooldowns or {}
    if not self._lastWatcherPruneAt or (now - self._lastWatcherPruneAt) >= 60 then
        self._lastWatcherPruneAt = now
        for k, ts in pairs(self.lfgWatcherCooldowns) do
            if (now - (ts or 0)) >= 120 then
                self.lfgWatcherCooldowns[k] = nil
            end
        end
    end
    local prevAt = self.lfgWatcherCooldowns[lookupKey] or 0
    if (now - prevAt) < 120 then
        return false
    end
    self.lfgWatcherCooldowns[lookupKey] = now

    local hex = Compat.ClassHex(item.classFile)
    local nameCol = hex .. displayName .. "|r"
    local rawDesc = (item.note and item.note ~= "") and item.note or item.activity or matchedLabel or "LFG"
    local cleanMsg = Compat.CleanPayloadField(rawDesc, 90)
    local actLabel = Compat.CleanPayloadField(matchedLabel or canonicalLabel or item.activity or L["Dungeon"], 40)
    local cleanActLink = actLabel:gsub("[|:\r\n]", " ")
    local cleanWhoLink = displayName:gsub("[|:\r\n]", "")
    local silenceCombat = (Compat.IsFocusSilenced and Compat.IsFocusSilenced(lookupKey or displayName)) == true
    local applyLink = "|Haddon:SCentral:lfgapply:" .. cleanWhoLink .. ":" .. cleanActLink .. "|h|cff58a6ff[" .. L["Apply (/w)"] .. "]|r|h"
    local lfgLink = "|Haddon:SCentral:clanlfg:" .. tostring(lookupKey) .. "|h|cfff2c94c[" .. L["View in LFG"] .. "]|r|h"
    if not silenceCombat then
        ns:Print(("|cff3fb950[%s]|r |cffffd24d[%s]|r %s: %s %s %s"):format(L["LFG Watcher Alert"], actLabel, nameCol, cleanMsg, applyLink, lfgLink))
        if s.clanLfgAlertSound ~= false then
            PlayClanAlertSound(self, SOUNDKIT and (SOUNDKIT.MAP_PING or 3175))
        end
    end

    ns:Emit("ADDON_MESSAGE_NOTIFY", {
        id = "lfgwatch:" .. lookupKey .. ":" .. tostring(now),
        kind = "CLAN_LFG",
        sourceTag = L["LFG Watcher Alert"],
        lookupKey = lookupKey,
        sender = displayName,
        senderClass = item.classFile,
        activity = actLabel,
        text = "[" .. actLabel .. "] " .. cleanMsg,
        ts = now,
        priority = 2,
    })
    return true
end

local function ClassifyOfficialActivityKind(categoryId, catName, aInfo)
    if categoryId == 2 then return "DUNGEONS" end
    if categoryId == 114 or categoryId == 3 then return "RAIDS" end
    if categoryId == 116 or categoryId == 1 then return "QUESTS" end
    if categoryId == 118 or categoryId == 7 or categoryId == 8 or categoryId == 9 then return "PVP" end
    if categoryId == 120 or categoryId == 6 then return "CUSTOM" end
    local hay = ((Safe.String(catName) or "") .. " " .. (aInfo and (Safe.String(aInfo.fullName) or Safe.String(aInfo.shortName) or "") or "")):lower()
    if aInfo then
        local maxP = Safe.Number(aInfo.maxNumPlayers) or 0
        if Safe.Value(aInfo.isCurrentRaidActivity) == true or hay:find("raid") or hay:find("raide") or hay:find("banda") then
            return "RAIDS"
        end
        if Safe.Value(aInfo.isRatedPvpActivity) == true or Safe.Value(aInfo.isPvpActivity) == true or hay:find("pvp") or hay:find("jcj") or hay:find("arena") or hay:find("battleground") or hay:find("campo de batalha") then
            return "PVP"
        end
        if maxP >= 10 then
            return "RAIDS"
        end
        if hay:find("quest") or hay:find("miss") or hay:find("misi") or hay:find("zona") or hay:find("zone") then
            return "QUESTS"
        end
        if hay:find("custom") or hay:find("personaliz") then
            return "CUSTOM"
        end
        if maxP == 5 or hay:find("dungeon") or hay:find("masmorra") or hay:find("mazmorra") then
            return "DUNGEONS"
        end
    end
    if hay:find("raid") or hay:find("raide") or hay:find("banda") then
        return "RAIDS"
    elseif hay:find("pvp") or hay:find("jcj") or hay:find("arena") or hay:find("battle") or hay:find("batalha") or hay:find("batalla") then
        return "PVP"
    elseif hay:find("quest") or hay:find("miss") or hay:find("misi") or hay:find("zona") or hay:find("zone") then
        return "QUESTS"
    elseif hay:find("custom") or hay:find("personaliz") then
        return "CUSTOM"
    elseif hay:find("dungeon") or hay:find("masmorra") or hay:find("mazmorra") then
        return "DUNGEONS"
    end
    return "DUNGEONS"
end

function Clan:GetOfficialCategoryKind(categoryId, catName, aInfo)
    return ClassifyOfficialActivityKind(categoryId, catName, aInfo)
end

local function ExtractActiveOfficialEntryMeta(info)
    local actIdsList = {}
    local seenAid = {}
    local maxCap = (Constants and Constants.LFGConstsExposed and Constants.LFGConstsExposed.GROUP_FINDER_MAX_ACTIVITY_CAPACITY) or 16
    if type(info) == "table" then
        if type(info.activityIDs) == "table" then
            for j = 1, #info.activityIDs do
                local aid = Safe.Number(info.activityIDs[j])
                if aid and aid > 0 and not seenAid[aid] then
                    seenAid[aid] = true
                    actIdsList[#actIdsList + 1] = aid
                    if #actIdsList >= maxCap then
                        break
                    end
                end
            end
        end
        local scalarAid = Safe.Number(info.activityID)
        if #actIdsList == 0 and scalarAid and scalarAid > 0 then
            actIdsList[1] = scalarAid
        end
    end

    local actNames = {}
    local catKind = "DUNGEONS"
    local hasKind = false
    if C_LFGList and C_LFGList.GetActivityInfoTable then
        for i = 1, #actIdsList do
            local aInfo = Safe.Call(C_LFGList.GetActivityInfoTable, actIdsList[i])
            if type(aInfo) == "table" then
                local nm = Safe.String(aInfo.fullName) or Safe.String(aInfo.shortName)
                if nm and nm ~= "" then
                    actNames[#actNames + 1] = nm
                end
                if not hasKind then
                    catKind = ClassifyOfficialActivityKind(Safe.Number(aInfo.categoryID), nil, aInfo)
                    hasKind = true
                end
            end
        end
    end

    local actDisplay = Safe.String(info and info.name)
    if #actNames == 1 then
        actDisplay = actNames[1]
    elseif #actNames >= 2 then
        actDisplay = actNames[1] .. " (+" .. tostring(#actNames - 1) .. ")"
    end
    if not actDisplay or actDisplay == "" then
        actDisplay = L["Group"]
    end

    return {
        activityIds = actIdsList,
        actNames = actNames,
        actDisplay = actDisplay,
        activityAllNames = (#actNames > 0) and table.concat(actNames, ", ") or actDisplay,
        categoryKind = catKind,
        newPlayerFriendly = (type(info) == "table" and Safe.Value(info.newPlayerFriendly) == true) or false,
        comment = (type(info) == "table" and Safe.String(info.comment)) or "",
    }
end

function Clan:GetPlayerGameSummary()
    local role, specName = self:GetMySpecAndRole()
    local level = Safe.Number(Safe.Call(UnitLevel, "player")) or 0
    local avgIlvl = 0
    if Compat and Compat.GetEquippedAverageItemLevel then
        avgIlvl = Compat.GetEquippedAverageItemLevel() or 0
    elseif GetAverageItemLevel then
        local overall, equipped = Safe.Call(GetAverageItemLevel)
        avgIlvl = math.floor((Safe.Number(equipped) or Safe.Number(overall) or 0) + 0.5)
    end

    local mplusScore = 0
    local keyLvl, keyMapId, keyName = 0, nil, nil

    local lfgQueued, lfgCategory = false, nil
    if GetLFGMode then
        for _, cat in ipairs({ LE_LFG_CATEGORY_LFD or 1, LE_LFG_CATEGORY_RF or 3, LE_LFG_CATEGORY_SCENARIO or 4 }) do
            local mode = Safe.String(Safe.Call(GetLFGMode, cat))
            if mode and mode ~= "" and mode ~= "abandonedInDungeon" then
                lfgQueued = true
                lfgCategory = mode
                break
            end
        end
    end

    local premadeTitle, premadeApplicants = nil, 0
    if C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true then
        local info = C_LFGList.GetActiveEntryInfo and Safe.Call(C_LFGList.GetActiveEntryInfo)
        if type(info) == "table" then
            premadeTitle = Safe.String(info.name)
            if not premadeTitle or premadeTitle == "" then
                premadeTitle = ExtractActiveOfficialEntryMeta(info).actDisplay
            end
        end
        if C_LFGList.GetApplicants then
            local apps = Safe.Call(C_LFGList.GetApplicants)
            if type(apps) == "table" then
                premadeApplicants = #apps
            end
        end
    end

    local inInst, instType = Safe.Call(IsInInstance)
    local instName = inInst == true and Safe.String(Safe.Call(GetInstanceInfo)) or nil

    return {
        level = level,
        specName = specName or "",
        role = role,
        avgItemLevel = avgIlvl,
        mplusScore = mplusScore,
        keystoneLevel = keyLvl,
        keystoneMapId = keyMapId,
        keystoneName = keyName,
        lfgQueued = lfgQueued,
        lfgCategory = lfgCategory,
        premadeTitle = premadeTitle,
        premadeApplicants = premadeApplicants,
        inInstance = inInst == true,
        instanceType = Safe.String(instType),
        instanceName = instName,
        zoneName = Compat.CurrentZoneName(),
        canEditMOTD = (C_GuildInfo and C_GuildInfo.CanEditMOTD and Safe.Value(Safe.Call(C_GuildInfo.CanEditMOTD)) == true)
            or (CanEditMOTD and Safe.Value(Safe.Call(CanEditMOTD)) == true) or false,
        canEditCalendar = (CanEditGuildEvent and Safe.Value(Safe.Call(CanEditGuildEvent)) == true) or false,
        canInviteGuild = self:CanInviteToGuild(),
    }
end

function Clan:FormatResetDuration(secs)
    local s = math.max(0, math.floor(tonumber(secs) or 0))
    if s <= 0 then
        return "0m"
    end
    local days = math.floor(s / 86400)
    local hours = math.floor((s % 86400) / 3600)
    local mins = math.floor((s % 3600) / 60)
    if days > 0 then
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, mins)
    end
    return string.format("%dm", math.max(1, mins))
end

function Clan:RequestLockoutsRefresh(force)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false
    end
    if not RequestRaidInfo then
        return false
    end
    local monoNow = GetTime and GetTime() or 0
    if not force and (monoNow - (self.lastLockoutRefreshAt or 0)) < 15 then
        return false
    end
    self.lastLockoutRefreshAt = monoNow
    pcall(RequestRaidInfo)
    return true
end

local function CopySavedLockoutEntry(lk)
    return {
        index = lk.index,
        name = lk.name,
        id = lk.id,
        reset = lk.reset,
        locked = lk.locked,
        extended = lk.extended,
        isRaid = lk.isRaid,
        difficultyName = lk.difficultyName,
        numEncounters = lk.numEncounters,
        encounterProgress = lk.encounterProgress,
    }
end

function Clan:GetSavedLockouts(skipSort)
    local nowClock = GetTime and GetTime() or 0
    local cache = self._savedLockoutsCache
    if cache and not self._savedLockoutsDirty and (nowClock - (cache.at or 0)) < 30.0 then
        return skipSort and cache.unsorted or cache.sorted
    end

    local out = {}
    if GetNumSavedInstances and GetSavedInstanceInfo then
        local count = Safe.Number(Safe.Call(GetNumSavedInstances)) or 0
        for i = 1, count do
            local ok, name, id, reset, _, locked, extended, _, isRaid, _, difficultyName, numEncounters, encounterProgress = pcall(GetSavedInstanceInfo, i)
            if ok then
                name = Safe.String(name)
                if name and (Safe.Value(locked) == true or Safe.Value(extended) == true or (Safe.Number(reset) or 0) > 0) then
                    table.insert(out, {
                        index = i,
                        name = name,
                        id = Safe.Number(id) or 0,
                        reset = Safe.Number(reset) or 0,
                        locked = Safe.Value(locked) == true,
                        extended = Safe.Value(extended) == true,
                        isRaid = Safe.Value(isRaid) == true,
                        difficultyName = Safe.String(difficultyName) or "",
                        numEncounters = Safe.Number(numEncounters) or 0,
                        encounterProgress = Safe.Number(encounterProgress) or 0,
                    })
                end
            end
        end
    end

    local sorted = {}
    for i = 1, #out do
        sorted[i] = out[i]
    end
    if #sorted > 1 then
        table.sort(sorted, function(a, b)
            return (a.reset or 0) < (b.reset or 0)
        end)
    end
    self._savedLockoutsCache = {
        at = nowClock,
        unsorted = out,
        sorted = sorted,
    }
    self._savedLockoutsDirty = false
    return skipSort and out or sorted
end

function Clan:MatchSavedLockout(itemOrText, cachedLocks)
    if self._matchSavedLockoutImpl then
        return self._matchSavedLockoutImpl(self, itemOrText, cachedLocks)
    end
    return nil
end

function Clan:GetAllLockouts()
    local out = {}
    local now = time()
    local myResolved = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (myResolved and myResolved.fullName) or Safe.String(Safe.Call(UnitName, "player")) or "Player"
    local _, myClass = Safe.Call(UnitClass, "player")
    myClass = Safe.String(myClass)

    for _, lk in ipairs(self:GetSavedLockouts(true)) do
        local copyLk = CopySavedLockoutEntry(lk)
        copyLk.charName = myName
        copyLk.classFile = myClass
        copyLk.isSelf = true
        copyLk.isAlt = false
        table.insert(out, copyLk)
    end

    local curAltKey = (Store and Store.GetCurrentAltKey and Store:GetCurrentAltKey()) or ""
    local curCharKey = Compat.CharacterKey and Compat.CharacterKey() or ""
    if Store and Store.GetAltsList then
        for _, alt in ipairs(Store:GetAltsList()) do
            if type(alt) == "table" and alt.key ~= curAltKey and alt.key ~= curCharKey and alt.legacyKey ~= curCharKey and (not alt.faction or alt.faction == Compat.PlayerFaction()) and type(alt.lockouts) == "table" then
                for _, lk in ipairs(alt.lockouts) do
                    if type(lk) == "table" and (lk.expiresAt or 0) > now then
                        local rem = math.max(0, (lk.expiresAt or 0) - now)
                        table.insert(out, {
                            name = lk.name or "?",
                            id = lk.id or 0,
                            reset = rem,
                            locked = lk.locked == true,
                            extended = lk.extended == true,
                            isRaid = lk.isRaid == true,
                            difficultyName = lk.difficultyName or "",
                            numEncounters = lk.numEncounters or 0,
                            encounterProgress = lk.encounterProgress or 0,
                            charName = alt.fullName or alt.name or alt.key or "Alt",
                            classFile = alt.classFile,
                            isSelf = false,
                            isAlt = true,
                        })
                    end
                end
            end
        end
    end

    table.sort(out, function(a, b)
        local aSelf, bSelf = (a.isSelf == true), (b.isSelf == true)
        if aSelf ~= bSelf then return aSelf end
        if a.charName ~= b.charName then return (a.charName or "") < (b.charName or "") end
        return (a.reset or 0) < (b.reset or 0)
    end)
    return out
end

function Clan:RefreshGameCalendar(force)
    local clanOn = (not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan") or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("clan"))
    if not clanOn then return false end
    if not C_Calendar then return false end
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false
    end
    local monoNow = GetTime and GetTime() or time()
    if C_Calendar.OpenCalendar and (force or (monoNow - (self.lastCalendarRefreshAt or 0)) >= 30) then
        self.lastCalendarRefreshAt = monoNow
        pcall(C_Calendar.OpenCalendar)
    end

    local baseYear, baseMonth, baseDay = GetCurrentCalendarParts()

    local monthInfo = C_Calendar.GetMonthInfo and Safe.Call(C_Calendar.GetMonthInfo, 0)
    local calMonth = Safe.Number(monthInfo and monthInfo.month)
    local calYear = Safe.Number(monthInfo and monthInfo.year)
    local calUiOpen = _G.CalendarFrame and _G.CalendarFrame.IsShown and _G.CalendarFrame:IsShown() == true
    local mOffsetBase = 0
    if (not calMonth or calMonth ~= baseMonth or calYear ~= baseYear) then
        if (force == true or not calUiOpen) and C_Calendar.SetAbsMonth then
            pcall(C_Calendar.SetAbsMonth, baseMonth, baseYear)
            monthInfo = C_Calendar.GetMonthInfo and Safe.Call(C_Calendar.GetMonthInfo, 0)
            calMonth = Safe.Number(monthInfo and monthInfo.month)
            calYear = Safe.Number(monthInfo and monthInfo.year)
        elseif calMonth and calYear then
            mOffsetBase = (baseYear - calYear) * 12 + (baseMonth - calMonth)
            if math.abs(mOffsetBase) > 1 then
                return self.calendarEvents
            end
        end
    end
    local curMonthInfo = (mOffsetBase == 0) and monthInfo or (C_Calendar.GetMonthInfo and Safe.Call(C_Calendar.GetMonthInfo, mOffsetBase))
    local numDaysInMonth = Safe.Number(curMonthInfo and curMonthInfo.numDays) or DaysInCalendarMonth(baseYear, baseMonth)

    local found = {}
    if C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent then
        for delta = 0, 14 do
            local mOffset = mOffsetBase
            local dayNum = baseDay + delta
            local evMonth = baseMonth
            local evYear = baseYear
            if dayNum > numDaysInMonth then
                mOffset = mOffsetBase + 1
                dayNum = dayNum - numDaysInMonth
                evMonth = baseMonth + 1
                if evMonth > 12 then
                    evMonth = 1
                    evYear = evYear + 1
                end
            end
            local nEvents = Safe.Number(Safe.Call(C_Calendar.GetNumDayEvents, mOffset, dayNum)) or 0
            for idx = 1, nEvents do
                local ev = Safe.Call(C_Calendar.GetDayEvent, mOffset, dayNum, idx)
                if type(ev) == "table" then
                    local calType = Safe.String(ev.calendarType) or ""
                    local title = Safe.String(ev.title) or ""
                    local isRelevant = calType == "GUILD_EVENT" or calType == "GUILD_ANNOUNCEMENT" or calType == "PLAYER" or calType == "RAID_LOCKOUT"
                    if isRelevant and title ~= "" then
                        table.insert(found, {
                            title = title,
                            calendarType = calType,
                            monthOffset = mOffset,
                            month = evMonth,
                            year = evYear,
                            monthDay = dayNum,
                            dayDelta = delta,
                            hour = Safe.Number(ev.startTime and ev.startTime.hour) or 0,
                            minute = Safe.Number(ev.startTime and ev.startTime.minute) or 0,
                            inviteStatus = Safe.Number(ev.inviteStatus),
                            invitedBy = Safe.String(ev.invitedBy) or "",
                            isGuild = (calType == "GUILD_EVENT" or calType == "GUILD_ANNOUNCEMENT"),
                            eventID = ev.eventID,
                        })
                    end
                end
            end
        end
    end
    self.calendarEvents = found
    return true
end

function Clan:GetUpcomingCalendarEvents()
    return self.calendarEvents or {}
end

local function IsGroupRecommendedQuestTag(tagId, tagName)
    local qt = Enum and Enum.QuestTag
    if tagId and qt then
        if tagId == qt.Group or tagId == qt.Dungeon or tagId == qt.Raid or tagId == qt.Heroic then
            local isDng = (qt.Dungeon ~= nil and tagId == qt.Dungeon) or (qt.Heroic ~= nil and tagId == qt.Heroic)
            return true, isDng
        end
    end
    if tagId == 1 or tagId == 81 or tagId == 62 or tagId == 85 then
        return true, (tagId == 81 or tagId == 85)
    end
    if type(tagName) == "string" and tagName ~= "" then
        local low = tagName:lower()
        if low:find("group", 1, true) or low:find("grupo", 1, true)
            or low:find("dungeon", 1, true) or low:find("masmorr", 1, true) or low:find("mazmorr", 1, true)
            or low:find("raid", 1, true) or low:find("raide", 1, true)
            or low:find("elite", 1, true) or low:find("heroic", 1, true) or low:find("heróic", 1, true) then
            local isDng = (low:find("dungeon", 1, true) ~= nil) or (low:find("masmorr", 1, true) ~= nil) or (low:find("mazmorr", 1, true) ~= nil)
            return true, isDng
        end
    end
    return false, false
end

function Clan:GetActiveGroupQuests()
    local nowClock = GetTime and GetTime() or 0
    local cache = self._activeGroupQuestsCache
    if cache and not self._activeGroupQuestsDirty and (nowClock - (cache.at or 0)) < 30.0 then
        return cache.list
    end

    local out = {}
    local seen = {}
    local currentZone = ""

    local function PushQuest(qId, title, lvl, sugGroup, tagName, isComplete, isDungeonTag)
        local cleanTitle = Compat.CleanInput and Compat.CleanInput(title or "") or title
        if not cleanTitle or cleanTitle == "" then return end
        local key = (qId and qId > 0) and tostring(qId) or cleanTitle:lower()
        if seen[key] then return end
        seen[key] = true
        out[#out + 1] = {
            questID = qId or 0,
            title = cleanTitle,
            level = lvl or 0,
            suggestedGroup = sugGroup or 0,
            tagName = tagName or "",
            zone = currentZone or "",
            isComplete = isComplete == true,
            isDungeon = isDungeonTag == true,
        }
    end

    if _G.C_QuestLog and _G.C_QuestLog.GetNumQuestLogEntries and _G.C_QuestLog.GetInfo then
        local n = Safe.Number(Safe.Call(_G.C_QuestLog.GetNumQuestLogEntries)) or 0
        for i = 1, math.min(n, 80) do
            local info = Safe.Call(_G.C_QuestLog.GetInfo, i)
            if type(info) == "table" then
                local title = Safe.String(info.title)
                local isHdr = Safe.Bool(info.isHeader) == true
                local isHidden = Safe.Bool(info.isHidden) == true
                if isHdr then
                    currentZone = (title and title ~= "") and title or currentZone
                elseif not isHidden and title and title ~= "" then
                    local qId = Safe.Number(info.questID) or 0
                    local lvl = Safe.Number(info.level) or 0
                    local sugGroup = Safe.Number(info.suggestedGroup) or 0
                    local isComp = Safe.Bool(info.isComplete) == true
                    local tagId, tagName = nil, nil
                    if qId > 0 and _G.C_QuestLog.GetQuestTagInfo then
                        local tInfo = Safe.Call(_G.C_QuestLog.GetQuestTagInfo, qId)
                        if type(tInfo) == "table" then
                            tagId = Safe.Number(tInfo.tagID)
                            tagName = Safe.String(tInfo.tagName)
                        end
                    end
                    if (tagId == nil) and qId > 0 and _G.GetQuestTagInfo then
                        local rId, rName = Safe.Call(_G.GetQuestTagInfo, qId)
                        tagId = Safe.Number(rId)
                        tagName = Safe.String(rName)
                    end
                    local tagGroup, isDngTag = IsGroupRecommendedQuestTag(tagId, tagName)
                    if sugGroup >= 2 or tagGroup then
                        PushQuest(qId, title, lvl, sugGroup, tagName, isComp, isDngTag)
                    end
                end
            end
        end
    elseif _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
        local n = Safe.Number(Safe.Call(_G.GetNumQuestLogEntries)) or 0
        for i = 1, math.min(n, 80) do
            local ok, rTitle, rLvl, rSug, rHdr, _, rComp, _, rQid = pcall(_G.GetQuestLogTitle, i)
            if ok then
                local title = Safe.String(rTitle)
                local isHdr = (Safe.Bool(rHdr) == true) or (Safe.Number(rHdr) == 1)
                if isHdr then
                    currentZone = (title and title ~= "") and title or currentZone
                elseif title and title ~= "" then
                    local qId = Safe.Number(rQid) or 0
                    local lvl = Safe.Number(rLvl) or 0
                    local sugGroup = Safe.Number(rSug) or 0
                    local isComp = (Safe.Number(rComp) == 1) or (Safe.Bool(rComp) == true)
                    local tagId, tagName = nil, nil
                    if qId > 0 and _G.GetQuestTagInfo then
                        local rId, rName = Safe.Call(_G.GetQuestTagInfo, qId)
                        tagId = Safe.Number(rId)
                        tagName = Safe.String(rName)
                    end
                    local tagGroup, isDngTag = IsGroupRecommendedQuestTag(tagId, tagName)
                    if sugGroup >= 2 or tagGroup then
                        PushQuest(qId, title, lvl, sugGroup, tagName, isComp, isDngTag)
                    end
                end
            end
        end
    end

    table.sort(out, function(a, b)
        local aComp, bComp = (a.isComplete == true), (b.isComplete == true)
        if aComp ~= bComp then return not aComp end
        if (a.suggestedGroup or 0) ~= (b.suggestedGroup or 0) then
            return (a.suggestedGroup or 0) > (b.suggestedGroup or 0)
        end
        if (a.level or 0) ~= (b.level or 0) then
            return (a.level or 0) < (b.level or 0)
        end
        return (a.title or "") < (b.title or "")
    end)
    self._activeGroupQuestsCache = { at = nowClock, list = out }
    self._activeGroupQuestsDirty = false
    return out
end

function Clan:GetMotdEventSuggestion()
    local info = Store and Store.guildInfo
    if not (info and info.inGuild and type(info.motd) == "string" and info.motd ~= "") then
        return nil
    end
    local cleanMotd = Compat.CleanInput and Compat.CleanInput(info.motd) or info.motd
    if not cleanMotd or cleanMotd == "" then return nil end
    local low = cleanMotd:lower()
    local looksLikeEvent = low:find("evento", 1, true)
        or low:find("event", 1, true)
        or low:find("raide", 1, true)
        or low:find("%f[%w]raid%f[%W]") ~= nil
        or low:find("%d%d?/%d%d?") ~= nil
        or low:find("%d%d?:%d%d") ~= nil
    if not looksLikeEvent then
        return nil
    end
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local events = bucket and bucket.events
    if type(events) == "table" then
        for _, evt in pairs(events) do
            if type(evt) == "table" and evt.isOpen ~= false and type(evt.title) == "string" and #evt.title >= 5 then
                local eTitleLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(evt.title)) or evt.title:lower()
                if low:find(eTitleLow, 1, true) then
                    return nil
                end
            end
        end
    end
    local motdForMatch = cleanMotd:gsub("À", "A"):gsub("à", "a"):gsub("Á", "A"):gsub("á", "a")
    local datePart, timePart = motdForMatch:match("(%d%d?/%d%d?)%s*[Aa]?[Ss]?%s*[Ll]?[Aa]?[Ss]?%s*@?%-?%s*(%d%d?[:Hh]%d?%d?)")
    if not datePart then
        local bareHour
        datePart, bareHour = motdForMatch:match("(%d%d?/%d%d?)%s*[Aa]?[Ss]?%s*[Ll]?[Aa]?[Ss]?%s*@?%-?%s*(%d%d?)%s+[Hh][OoRrAaSs]*")
        if datePart and bareHour then
            timePart = bareHour .. ":00"
        end
    end
    local dateHit
    if datePart and timePart then
        dateHit = datePart .. " " .. timePart
    else
        dateHit = cleanMotd:match("(%d%d?/%d%d?%s*%d?%d?:?%d?%d?)") or cleanMotd:match("(%d%d?:%d%d)") or cleanMotd:match("%f[%d](%d%d?[Hh]%d?%d?)%f[%W]")
    end
    local titleSeg = cleanMotd:match("[Ee][Vv][Ee][Nn][Tt][Oo]?:?%s*(.+)") or cleanMotd
    titleSeg = Compat.CleanPayloadField(titleSeg, 38)
    if titleSeg == "" then
        titleSeg = Compat.CleanPayloadField(cleanMotd, 38)
    end
    return {
        _isMotdSuggestion = true,
        title = titleSeg,
        whenText = dateHit and Compat.CleanPayloadField(dateHit, 20) or L["Today"],
        motd = cleanMotd,
        category = (low:find("raid", 1, true) or low:find("raide", 1, true)) and "RAID" or "GUILD",
    }
end

function Clan:GetCombinedEventsList(filterId)
    local evts = self:GetEventsList(filterId)
    if filterId == "calendar" then
        self:RefreshGameCalendar(false)
        local cals = self:GetUpcomingCalendarEvents() or {}
        local calOut = {}
        for i = 1, #cals do
            local c = {}
            for k, v in pairs(cals[i]) do c[k] = v end
            c._isCalendarEvent = true
            calOut[#calOut + 1] = c
        end
        return calOut
    end
    if filterId == "all" then
        self:RefreshGameCalendar(false)
        local cals = self:GetUpcomingCalendarEvents() or {}
        local seenTitles = {}
        for i = 1, #evts do
            if type(evts[i].title) == "string" then
                seenTitles[(Compat and Compat.LowerUtf8 and Compat.LowerUtf8(evts[i].title)) or evts[i].title:lower()] = true
            end
        end
        for i = 1, #cals do
            local rawC = cals[i]
            local tLow = type(rawC.title) == "string" and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(rawC.title)) or rawC.title:lower()) or ""
            if tLow ~= "" and not seenTitles[tLow] then
                seenTitles[tLow] = true
                local c = {}
                for k, v in pairs(rawC) do c[k] = v end
                c._isCalendarEvent = true
                evts[#evts + 1] = c
            end
        end
    end
    if filterId == "all" or filterId == "open" then
        local motdSug = self:GetMotdEventSuggestion()
        if motdSug then
            table.insert(evts, 1, motdSug)
        end
    end
    return evts
end

function Clan:ShareEventToGuildChat(evt)
    if type(evt) ~= "table" then return false end
    local sum = self:GetSignupSummary(evt)
    local needT = tonumber(evt.needT) or 0
    local needH = tonumber(evt.needH) or 0
    local needD = tonumber(evt.needD) or 0
    local slotsPart = (needT + needH + needD > 0)
        and (" - T:%d/%d H:%d/%d D:%d/%d"):format(sum.TANK or 0, needT, sum.HEALER or 0, needH, sum.DPS or 0, needD)
        or (" - T:%d H:%d D:%d"):format(sum.TANK or 0, sum.HEALER or 0, sum.DPS or 0)
    local draft = ("/g [Evento] %s (%s)%s"):format(
        Compat.CleanPayloadField(evt.title or "", 40),
        Compat.CleanPayloadField(evt.whenText or L["Now"], 24),
        slotsPart
    )
    if ChatFrameUtil and ChatFrameUtil.OpenChat then
        pcall(ChatFrameUtil.OpenChat, draft)
        return true
    elseif ChatFrame_OpenChat then
        pcall(ChatFrame_OpenChat, draft)
        return true
    end
    return false
end

function Clan:SetGuildMOTD(rawText)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        ns:Print(L["In Combat"])
        return false
    end
    if not (CanEditMOTD and Safe.Value(Safe.Call(CanEditMOTD)) == true) then
        ns:Print(L["Only guild officers with MOTD permission can edit this."])
        return false
    end
    local clean = Compat.CleanInput(rawText) or ""
    if C_GuildInfo and C_GuildInfo.SetMOTD then
        pcall(C_GuildInfo.SetMOTD, clean)
    elseif GuildSetMOTD then
        pcall(GuildSetMOTD, clean)
    else
        return false
    end
    if Store and Store.guildInfo then
        Store.guildInfo.motd = clean
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:ParseEventWhenDateTime(whenText)
    local text = Safe.String(whenText) or ""
    local trimmed = Compat.Trim(text)
    local cy, cm, cd = GetCurrentCalendarParts()
    local hour, minute = 20, 0

    local pHour, pMin = ExtractEventClockTime(trimmed)
    if pHour then
        hour = pHour
        minute = pMin or 0
    end
    if hour == 24 then hour = 0 end
    if hour < 0 then hour = 0 elseif hour > 23 then hour = 23 end
    if minute < 0 then minute = 0 elseif minute > 59 then minute = 59 end

    local dayOffset = 0
    local low = trimmed:lower()
    if low:find("tomorrow", 1, true) or low:find("amanh", 1, true) or low:find("mañan", 1, true) or low:find("manan", 1, true) then
        dayOffset = 1
    elseif not (low:find("today", 1, true) or low:find("hoje", 1, true) or low:find("hoy", 1, true) or low:find("tonight", 1, true)) then
        local dStr, moStr, yStr = trimmed:match("(%d%d?)/(%d%d?)/?(%d*)")
        local tDay = dStr and tonumber(dStr)
        local tMonth = moStr and tonumber(moStr)
        if tDay and tMonth and tDay >= 1 and tDay <= 31 and tMonth >= 1 and tMonth <= 12 then
            local tYear = (yStr and yStr ~= "" and tonumber(yStr)) or nil
            if tYear and tYear < 100 then
                tYear = 2000 + tYear
            elseif not tYear then
                tYear = cy
                if tMonth < cm or (tMonth == cm and tDay < cd) then
                    tYear = tYear + 1
                end
            end
            local maxDay = DaysInCalendarMonth(tYear, tMonth)
            if tDay > maxDay then tDay = maxDay end
            local delta = CivilDays(tYear, tMonth, tDay) - CivilDays(cy, cm, cd)
            if delta >= 0 and delta < 366 then
                dayOffset = delta
            end
        end
    end

    return dayOffset, hour, minute
end

function Clan:PublishGameCalendarEvent(category, title, note, dayOffset, hour, minute)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false, L["In Combat"]
    end
    if not C_Calendar then
        return false, L["WoW Calendar API is unavailable right now."]
    end
    local canGuild = CanEditGuildEvent and Safe.Value(Safe.Call(CanEditGuildEvent)) == true
    if not canGuild then
        return false, L["Your guild rank cannot create WoW Guild Calendar events; posted to SocialCentral Clan Events instead."]
    end

    local okOpen = pcall(C_Calendar.OpenCalendar)
    if not okOpen then
        return false, L["WoW Calendar API is unavailable right now."]
    end

    local today = (C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and Safe.Call(C_DateAndTime.GetCurrentCalendarTime)) or date("*t")
    local baseDay = tonumber(today and (today.monthDay or today.day)) or 1
    local baseMonth = tonumber(today and today.month) or 1
    local baseYear = tonumber(today and today.year) or 2026

    local monthInfo = C_Calendar.GetMonthInfo and Safe.Call(C_Calendar.GetMonthInfo, 0)
    local daysInCur = Safe.Number(monthInfo and monthInfo.numDays) or DaysInCalendarMonth(baseYear, baseMonth)
    local targetDay = baseDay + (tonumber(dayOffset) or 0)
    local targetMonth = baseMonth
    local targetYear = baseYear
    local guard = 0
    while targetDay > daysInCur and guard < 24 do
        guard = guard + 1
        targetDay = targetDay - daysInCur
        targetMonth = targetMonth + 1
        if targetMonth > 12 then
            targetMonth = 1
            targetYear = targetYear + 1
        end
        daysInCur = DaysInCalendarMonth(targetYear, targetMonth)
    end

    pcall(C_Calendar.CloseEvent)
    local created = false
    if C_Calendar.CreateGuildSignUpEvent then
        created = pcall(C_Calendar.CreateGuildSignUpEvent)
    elseif C_Calendar.CreateGuildAnnouncementEvent then
        created = pcall(C_Calendar.CreateGuildAnnouncementEvent)
    end
    if not created then
        return false, L["Could not initialize WoW Guild Calendar event."]
    end

    if C_Calendar.EventSetTitle then
        pcall(C_Calendar.EventSetTitle, Compat.CleanPayloadField(title or "", 40))
    end
    if C_Calendar.EventSetDescription then
        pcall(C_Calendar.EventSetDescription, Compat.CleanPayloadField(note or ("SocialCentral: " .. (category or "EVENT")), 180))
    end
    if C_Calendar.EventSetDate then
        pcall(C_Calendar.EventSetDate, targetMonth, targetDay, targetYear)
    end
    if C_Calendar.EventSetTime then
        pcall(C_Calendar.EventSetTime, tonumber(hour) or 20, tonumber(minute) or 0)
    end
    if C_Calendar.EventSetType and Enum and Enum.CalendarEventType then
        local evType = Enum.CalendarEventType.Other
        if category == "RAID" then evType = Enum.CalendarEventType.Raid
        elseif category == "DUNGEON" then evType = Enum.CalendarEventType.Dungeon
        elseif category == "PVP" then evType = Enum.CalendarEventType.PvP
        end
        pcall(C_Calendar.EventSetType, evType)
    end

    local added = C_Calendar.AddEvent and pcall(C_Calendar.AddEvent)
    if added then
        self:RefreshGameCalendar(true)
        ns:Emit("CLAN_UPDATED")
        return true
    end
    return false, L["Could not commit event to WoW Calendar; created in SocialCentral Clan Events instead."]
end

function Clan:GetDungeonQuickPresets()
    local list = {}
    local sum = self:GetPlayerGameSummary()
    local myLvl = (sum and sum.level) or (Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if myLvl <= 0 then myLvl = 60 end

    if sum.premadeTitle and sum.premadeTitle ~= "" then
        table.insert(list, {
            id = "ACTIVE_PREMADE",
            label = "[Premade] " .. sum.premadeTitle,
            activity = sum.premadeTitle,
            keyLvl = 0,
            category = "DUNGEON",
            mode = "LFM",
        })
    end

    local gQuests = self:GetActiveGroupQuests()
    for i = 1, math.min(2, #gQuests) do
        local q = gQuests[i]
        table.insert(list, {
            id = "QUEST_" .. tostring(q.questID or i),
            label = q.title,
            activity = q.title,
            keyLvl = 0,
            category = q.isDungeon and "DUNGEON" or "QUEST",
            mode = "LFM",
            suggestedGroup = q.suggestedGroup,
        })
    end

    if myLvl < 18 then
        table.insert(list, { id = "LOW_RFC", label = L["Ragefire Chasm"], activity = L["Ragefire Chasm"], keyLvl = 0, category = "DUNGEON", mode = "LFG" })
        table.insert(list, { id = "LOW_THN", label = L["Hall of Thanes"], activity = L["Hall of Thanes"], keyLvl = 0, category = "DUNGEON", mode = "LFG" })
        table.insert(list, { id = "LOW_WC", label = L["Wailing Caverns"], activity = L["Wailing Caverns"], keyLvl = 0, category = "DUNGEON", mode = "LFG" })
    end

    for _, item in ipairs(self.DUNGEON_PRESETS) do
        local skipItem = (myLvl < 52 and item.id == "ENDGAME_DNG") or (myLvl >= 52 and item.id == "RANDOM_NORM")
        if not skipItem then
            table.insert(list, {
                id = item.id,
                label = L[item.labelKey],
                activity = L[item.labelKey],
                keyLvl = 0,
                category = item.category or "DUNGEON",
                mode = "LFG",
            })
        end
    end
    return list
end

function Clan:PostLFG(mode, role, activity, keyLvl, note, clanOnly, forceIsDungeon)
    if (not self._syncingFromOfficial) and Compat.IsInGroup and Compat.IsInGroup() and Compat.CanManageGroupListing and not Compat.CanManageGroupListing() then
        return false, "not_leader"
    end
    local cleanMode = (mode == "LFM") and "LFM" or "LFG"
    local cleanRole = (role == "TANK" or role == "HEALER" or role == "DPS" or role == "DAMAGER" or role == "ANY") and role or self:GetMySpecAndRole()
    if cleanRole == "DAMAGER" then cleanRole = "DPS" end
    local cleanAct = Compat.CleanPayloadField(activity or "", 40)
    if cleanAct == "" then
        cleanAct = L["Random / Any Dungeon"]
    end
    local cleanKey = 0
    local wireNote = Compat.CleanPayloadField(note or "", 44)
    local localNote = Compat.CleanPayloadField(note or "", 76)
    if Compat.TruncateUtf8 then
        localNote = Compat.TruncateUtf8(localNote, 76)
        wireNote = Compat.TruncateUtf8(wireNote, 44)
    end
    local cleanNote = wireNote
    local sum = self:GetPlayerGameSummary()
    local iLvl = sum.avgItemLevel or 0

    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player")) or "Player"
    local myParsed = Compat.ParseCharacterName(myName)
    local _, myClass = Safe.Call(UnitClass, "player")
    if not myParsed then return false end

    local bucket = Store:GetClanScopeData()
    bucket.lfg = bucket.lfg or {}
    self._statusFollowupSeq = (self._statusFollowupSeq or 0) + 1
    bucket.lfg[myParsed.lookupKey] = {
        lookupKey = myParsed.lookupKey,
        displayName = myParsed.displayName,
        classFile = Safe.String(myClass),
        mode = cleanMode,
        role = cleanRole,
        activity = cleanAct,
        keyLvl = cleanKey,
        ilvl = iLvl,
        note = localNote,
        isDungeon = (forceIsDungeon == true) or IsDungeonLFGText(cleanAct .. " " .. localNote, nil),
        updatedAt = time(),
    }
    bucket.myTag = "LFG"
    bucket.myNote = Compat.CleanPayloadField(cleanAct, 36)

    local payload = ("LFG~%s~%s~%s~%s~%d~%d~%s"):format(ns.version or "0.0.0", cleanMode, cleanRole, cleanAct, cleanKey, iLvl, cleanNote)
    local sent = self:SendGuildSync(payload)
    if sent then
        self._heardGuildLfgKey = self._heardGuildLfgKey or {}
        self._heardGuildLfgKey[myParsed.lookupKey] = GetTime and GetTime() or time()
    end

    if not clanOnly then
        local myGuildName = Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 24)
        local extAct = Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanAct, 30) or cleanAct:sub(1, 30)
        local extNote = Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanNote, 30) or cleanNote:sub(1, 30)
        local extPayload = ("ALFG~%s~%s~%s~%s~%s~%s~%d~%d~%s"):format(
            ns.version or "0.0.0",
            Compat.CleanPayloadField(myParsed.displayName, 26),
            myGuildName,
            cleanMode,
            cleanRole,
            extAct,
            cleanKey,
            iLvl,
            extNote
        )
        BroadcastExternalLFG(self, extPayload)
    end

    self._lfgRetrySeq = (self._lfgRetrySeq or 0) + 1
    local lfgSeq = self._lfgRetrySeq
    if (ns.db and ns.db.settings and ns.db.settings.clanSync) and not sent and IsInGuild and IsInGuild() and C_Timer and C_Timer.After then
        local mono = GetTime and GetTime() or 0
        local waitSec = math.max(0.25, (self.MIN_SEND_INTERVAL or 5) + 0.25 - (mono - (self.lastSyncSentAt or 0)))
        C_Timer.After(waitSec, function()
            if lfgSeq ~= Clan._lfgRetrySeq then return end
            if Clan.isStoppedThisSession or Clan:IsMessagingLocked() then return end
            local b = Store and Store.GetClanScopeData and Store:GetClanScopeData()
            local cur = b and b.lfg and myParsed and b.lfg[myParsed.lookupKey]
            if not cur then return end
            local retrySent = Clan:SendGuildSync(payload)
            if retrySent then
                Clan._heardGuildLfgKey = Clan._heardGuildLfgKey or {}
                Clan._heardGuildLfgKey[myParsed.lookupKey] = GetTime and GetTime() or time()
            end
        end)
    end
    ns:Emit("CLAN_UPDATED")
    return true, bucket.lfg[myParsed.lookupKey]
end

function Clan:PostSmartGroupFormation(optionalActivity)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        ns:Print("%s", L["Unavailable during combat."])
        return false
    end
    if Compat.IsInGroup and Compat.IsInGroup() and Compat.CanManageGroupListing and not Compat.CanManageGroupListing() then
        local leaderName = Compat.GetGroupLeaderName and Compat.GetGroupLeaderName()
        if leaderName and leaderName ~= "" then
            ns:Print("%s", L["Only the party leader (%s) can list or broadcast this group."]:format(leaderName))
        else
            ns:Print("%s", L["Only the party leader can list or broadcast this group."])
        end
        return false, "not_leader"
    end
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    local inRaid = Compat.IsInRaid and Compat.IsInRaid()
    local counts = (ns.Group and ns.Group.GetSummaryCounts and ns.Group:GetSummaryCounts()) or { total = 0, TANK = 0, HEALER = 0, DAMAGER = 0 }
    local sum = self:GetPlayerGameSummary()
    local primaryRole = self:GetMySpecAndRole()

    local noteStr = ""
    if inGroup and not inRaid and (counts.total or 0) >= 1 and (counts.total or 0) < 5 then
        local openSlots = math.max(0, 5 - (counts.total or 0))
        local needT = math.min(openSlots, math.max(0, 1 - (counts.TANK or 0)))
        openSlots = openSlots - needT
        local needH = math.min(openSlots, math.max(0, 1 - (counts.HEALER or 0)))
        openSlots = openSlots - needH
        local needD = math.min(openSlots, math.max(0, 3 - (counts.DAMAGER or 0)))
        local needParts = {}
        if needT > 0 then needParts[#needParts + 1] = needT .. "T" end
        if needH > 0 then needParts[#needParts + 1] = needH .. "H" end
        if needD > 0 then needParts[#needParts + 1] = needD .. "D" end
        local needPartsStr = (#needParts > 0) and table.concat(needParts, " ") or L["Any"]
        noteStr = L["[%d/5 · Need: %s]"]:format(counts.total, needPartsStr)
    end

    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player"))
    local myKey = myName and Compat.ParseCharacterFields and select(1, Compat.ParseCharacterFields(myName)) or nil
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local prevLfg = bucket and bucket.lfg and myKey and bucket.lfg[myKey]

    local activity = type(optionalActivity) == "string" and optionalActivity:match("^%s*(.-)%s*$") or nil
    if (not activity or activity == "") and C_LFGList and C_LFGList.HasActiveEntryInfo and C_LFGList.GetActiveEntryInfo then
        if Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true then
            local aEntry = Safe.Call(C_LFGList.GetActiveEntryInfo)
            if type(aEntry) == "table" then
                activity = Safe.String(aEntry.name)
                if not activity or activity == "" then
                    local meta = ExtractActiveOfficialEntryMeta(aEntry)
                    if meta and meta.actDisplay and meta.actDisplay ~= "" and meta.actDisplay ~= L["Group"] then
                        activity = meta.actDisplay
                    end
                end
            end
        end
    end
    if not activity or activity == "" then
        activity = (prevLfg and prevLfg.activity and prevLfg.activity ~= "" and prevLfg.activity)
            or (sum.premadeTitle and sum.premadeTitle ~= "" and sum.premadeTitle)
            or (sum.instanceName and sum.instanceName ~= "" and sum.instanceName)
    end
    if not activity or activity == "" then
        return false, "needs_activity"
    end

    local ok, row = self:PostLFG(inGroup and "LFM" or "LFG", primaryRole, activity, 0, noteStr, false)
    if ok then
        ns:Print("%s", L["Group formation broadcasted to Guild, Allied Clans, Friends & [SC] users."])
    end
    return ok, row
end

function Clan:GetActiveLfgForPlayer(rawNameOrKey)
    if type(rawNameOrKey) ~= "string" or rawNameOrKey == "" then return nil end
    local key = (Compat.ParseCharacterFields and select(1, Compat.ParseCharacterFields(rawNameOrKey))) or rawNameOrKey:lower()
    if not key or key == "" then return nil end
    local now = time()
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()

    local rec = bucket and bucket.lfg and bucket.lfg[key]
    if type(rec) == "table" and (now - (rec.updatedAt or 0)) <= 1800 then
        return {
            mode = rec.mode or "LFG",
            role = rec.role or "ANY",
            soloRoles = rec.soloRoles,
            activity = rec.activity or L["Dungeon"],
            note = rec.note or "",
            sourceType = "LFG",
        }
    end
    local ext = self.externalLFG and self.externalLFG[key]
    if type(ext) == "table" and (now - (ext.updatedAt or 0)) <= 1800 then
        return {
            mode = ext.mode or "LFG",
            role = ext.role or "ANY",
            activity = ext.activity or L["Dungeon"],
            note = ext.note or "",
            sourceType = ext.sourceType or "ALLY_LFG",
        }
    end
    local off = self.officialLfgCache and self.officialLfgCache[key]
    if type(off) == "table" and (now - (off.updatedAt or 0)) <= 900 then
        return {
            mode = off.mode or "LFM",
            role = off.role or "ANY",
            activity = off.activity or L["Official LFG"],
            note = off.note or "",
            sourceType = "OFFICIAL_LFG",
        }
    end
    if bucket and type(bucket.events) == "table" then
        for _, evt in pairs(bucket.events) do
            if type(evt) == "table" and evt.isOpen ~= false and IsVisibleClanEvent(self, evt) and evt.creatorKey == key then
                return {
                    mode = "LFM",
                    role = "ANY",
                    activity = evt.title or L["Guild Event"],
                    note = evt.whenText or "",
                    sourceType = "EVENT",
                }
            end
        end
    end
    if type(self.guildChatLFG) == "table" then
        for i = 1, #self.guildChatLFG do
            local row = self.guildChatLFG[i]
            if type(row) == "table" and row.lookupKey == key and (now - (row.timestamp or row.ts or 0)) <= 900 then
                local msgMode = (row.text and row.text:lower():find("lfg", 1, true)) and "LFG" or "LFM"
                return {
                    mode = msgMode,
                    role = "ANY",
                    activity = row.text or L["Guild Chat"],
                    note = "",
                    sourceType = "GCHAT",
                }
            end
        end
    end
    local peer = bucket and bucket.peers and bucket.peers[key]
    if type(peer) == "table" and (peer.tag == "LFG" or peer.tag == "MPLUS") and (now - (peer.updatedAt or 0)) <= 1800 then
        return {
            mode = "LFG",
            role = "ANY",
            activity = (peer.note and peer.note ~= "" and peer.note) or (peer.tag == "MPLUS" and L["Dungeons"] or L["LFG (Looking for Group)"]),
            note = peer.note or "",
            sourceType = "TAG",
        }
    end
    local pub = self.globalChatLFG and self.globalChatLFG[key]
    if type(pub) == "table" and (now - (pub.updatedAt or 0)) <= 600 then
        return {
            mode = pub.mode or "LFM",
            role = pub.role or "ANY",
            activity = pub.activity or L["Global Chat LFG"],
            note = pub.note or "",
            sourceType = "PUBLIC_CHAT",
        }
    end
    return nil
end

function Clan:ClearMyLFG(isHardwareEvent)
    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player"))
    local myParsed = myName and Compat.ParseCharacterName(myName)
    if not myParsed then return false end
    self._statusFollowupSeq = (self._statusFollowupSeq or 0) + 1
    local bucket = Store:GetClanScopeData()
    if bucket.lfg then
        bucket.lfg[myParsed.lookupKey] = nil
        for k, entry in pairs(bucket.lfg) do
            if Compat.IsMe(entry and entry.displayName or k) then
                bucket.lfg[k] = nil
            end
        end
    end
    if bucket.peers then
        for k, peer in pairs(bucket.peers) do
            if type(peer) == "table" and (k == myParsed.lookupKey or Compat.IsMe(peer.displayName or k)) then
                if peer.tag == "LFG" or peer.tag == "MPLUS" then
                    peer.tag = "NONE"
                    peer.note = ""
                end
            end
        end
    end
    if self.externalLFG then
        self.externalLFG[myParsed.lookupKey] = nil
        for k, ext in pairs(self.externalLFG) do
            if Compat.IsMe(ext and ext.displayName or k) then
                self.externalLFG[k] = nil
            end
        end
    end
    if self.officialLfgCache then
        self.officialLfgCache[myParsed.lookupKey] = nil
        for k, off in pairs(self.officialLfgCache) do
            if Compat.IsMe(off and off.displayName or k) then
                self.officialLfgCache[k] = nil
            end
        end
    end
    if self.globalChatLFG then
        self.globalChatLFG[myParsed.lookupKey] = nil
        for k, pub in pairs(self.globalChatLFG) do
            if Compat.IsMe(pub and pub.displayName or k, pub and pub.guid) then
                self.globalChatLFG[k] = nil
            end
        end
    end
    if type(self.guildChatLFG) == "table" then
        for i = #self.guildChatLFG, 1, -1 do
            local row = self.guildChatLFG[i]
            if type(row) == "table" and Compat.IsMe(row.displayName or row.lookupKey) then
                table.remove(self.guildChatLFG, i)
            end
        end
    end
    if bucket.myTag == "LFG" or bucket.myTag == "MPLUS" then
        bucket.myTag = "NONE"
        bucket.myNote = ""
    end
    if isHardwareEvent == true and not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
        if C_LFGList and C_LFGList.HasActiveEntryInfo and C_LFGList.RemoveListing then
            if Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true then
                self._officialLfgActive = false
                pcall(C_LFGList.RemoveListing)
            end
        end
    end
    self:SendGuildSync("LFX")
    BroadcastExternalLFG(self, ("ALFX~%s"):format(Compat.CleanPayloadField(myParsed.displayName, 28)))
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:GetOfficialLfgSyncMode()
    local m = ns.db and ns.db.settings and ns.db.settings.officialLfgSyncMode
    if m == "GUILD_ONLY" or m == "OFF" then
        return m
    end
    return "GUILD_ALLIES"
end

function Clan:SetOfficialLfgSyncMode(mode)
    if mode ~= "GUILD_ALLIES" and mode ~= "GUILD_ONLY" and mode ~= "OFF" then
        mode = "GUILD_ALLIES"
    end
    if ns.db and ns.db.settings then
        ns.db.settings.officialLfgSyncMode = mode
    end
    local hasActive = C_LFGList and C_LFGList.HasActiveEntryInfo and (Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
    if hasActive then
        if mode == "OFF" then
            self:ClearMyLFG(false)
            ns:Print("%s", L["Stopped mirroring your Official LFG listing to SocialCentral (your Official listing remains active)."])
        else
            self._lastSyncedOfficialSig = nil
            self:SyncOfficialActiveLfg(true)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return true
end

function Clan:ShareActiveOfficialToGuildChat()
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        ns:Print(L["Looking for Group (I)"] .. ": " .. L["Unavailable during combat."])
        return false
    end
    if not (IsInGuild and IsInGuild()) then
        ns:Print("%s", L["Your character is not currently in a guild."])
        return false
    end
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    local mode = inGroup and "LFM" or "LFG"
    local role = self:GetMySpecAndRole()
    local activity, comment = nil, ""
    if C_LFGList and C_LFGList.HasActiveEntryInfo and C_LFGList.GetActiveEntryInfo and (Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true) then
        local aInfo = Safe.Call(C_LFGList.GetActiveEntryInfo)
        if type(aInfo) == "table" then
            local meta = ExtractActiveOfficialEntryMeta(aInfo)
            activity = (meta and meta.actDisplay) or L["Group"]
            comment = (meta and meta.comment) or ""
        end
    end
    if (not activity or activity == "") then
        local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
        local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player"))
        local myKey = myName and Compat.ParseCharacterFields and select(1, Compat.ParseCharacterFields(myName)) or nil
        local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
        local myLfg = bucket and bucket.lfg and myKey and bucket.lfg[myKey]
        if type(myLfg) == "table" then
            mode = myLfg.mode or mode
            role = myLfg.role or role
            activity = myLfg.activity
            comment = myLfg.note or ""
        end
    end
    if not activity or activity == "" then
        ns:Print("%s", L["Create a group listing first to share it in Guild Chat (/g)."])
        return false
    end
    return self:OpenGuildChatLFG(mode, role, activity, 0, comment)
end

function Clan:SyncOfficialActiveLfg(forceResync)
    if self._syncingFromOfficial then return end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if Compat and Compat.IsModuleEnabled and (not Compat.IsModuleEnabled("lfg")) and (not Compat.IsModuleEnabled("clan")) then return end
    if not (C_LFGList and C_LFGList.HasActiveEntryInfo and C_LFGList.GetActiveEntryInfo) then
        return
    end
    self._bootedAt = self._bootedAt or (GetTime and GetTime() or 0)
    local hasActive = Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true
    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player"))
    local myParsed = myName and Compat.ParseCharacterName(myName)
    if hasActive then
        local info = Safe.Call(C_LFGList.GetActiveEntryInfo)
        if type(info) == "table" then
            local meta = ExtractActiveOfficialEntryMeta(info)
            local officialRole = self:GetMySpecAndRole()
            local officialSoloRoles = nil
            if not (Compat.IsInGroup and Compat.IsInGroup()) and C_LFGListRoles then
                local fn = C_LFGListRoles.GetRoles or C_LFGListRoles.GetSavedRoles
                if fn then
                    local r1, r2, r3 = Safe.Call(fn)
                    local isT, isH, isD
                    if type(r1) == "table" then
                        isT = (Safe.Value(r1.tank) == true)
                        isH = (Safe.Value(r1.healer) == true)
                        isD = (Safe.Value(r1.dps) == true)
                    elseif r1 ~= nil or r2 ~= nil or r3 ~= nil then
                        isT = (r1 == true)
                        isH = (r2 == true)
                        isD = (r3 == true)
                    end
                    if isT ~= nil or isH ~= nil or isD ~= nil then
                        isT = (isT == true)
                        isH = (isH == true)
                        isD = (isD == true)
                        if isT or isH or isD then
                            officialSoloRoles = {
                                TANK = isT,
                                HEALER = isH,
                                DPS = isD,
                            }
                            local cnt = (isT and 1 or 0) + (isH and 1 or 0) + (isD and 1 or 0)
                            if cnt == 1 then
                                if isT then officialRole = "TANK"
                                elseif isH then officialRole = "HEALER"
                                elseif isD then officialRole = "DPS" end
                            elseif cnt > 1 then
                                officialRole = "ANY"
                            end
                        end
                    end
                end
            end

            self._officialLfgActive = true
            local syncMode = self:GetOfficialLfgSyncMode()
            if syncMode == "OFF" then
                self._lastSyncedOfficialSig = nil
                return
            end

            local clanOnly = (syncMode == "GUILD_ONLY") and (IsInGuild and IsInGuild() == true) or false
            local rawComment = Compat.Trim(meta.comment or "")
            local effComment = rawComment
            if clanOnly and not effComment:find(L["Same Clan"], 1, true) then
                local tag = "[" .. L["Same Clan"] .. "]"
                if effComment ~= "" then
                    local maxBase = math.max(8, 76 - #tag - 1)
                    if #effComment > maxBase then
                        effComment = TruncateUtf8Bytes(effComment, math.max(5, maxBase - 3)) .. "..."
                    end
                    effComment = effComment .. " " .. tag
                else
                    effComment = tag
                end
            end

            local officialMode = (Compat.IsInGroup and Compat.IsInGroup()) and "LFM" or "LFG"
            local actLabel = meta.actDisplay or L["Group"]
            local nowClock = GetTime and GetTime() or 0
            local newSig = officialMode .. "|" .. tostring(officialRole) .. "|" .. tostring(actLabel) .. "|" .. tostring(effComment) .. "|" .. tostring(syncMode)
            if (not forceResync) and myParsed and (nowClock - (self._lastAddonOfficialPublishAt or 0)) <= 4.0 and self._lastSyncedOfficialSig == newSig then
                local bucket = Store:GetClanScopeData()
                local existing = bucket and bucket.lfg and bucket.lfg[myParsed.lookupKey]
                if type(existing) == "table" then
                    existing.isOfficial = true
                    existing.activityIds = meta.activityIds
                    if not existing.activityAllNames or existing.activityAllNames == "" then
                        existing.activityAllNames = meta.activityAllNames
                    end
                    existing.categoryKind = existing.categoryKind or meta.categoryKind
                    existing.newPlayerFriendly = meta.newPlayerFriendly
                    existing.soloRoles = officialSoloRoles
                    QueueClanEmit(0.15)
                    return
                end
            end
            self._lastSyncedOfficialSig = newSig

            self._syncingFromOfficial = true
            local officialMode = (Compat.IsInGroup and Compat.IsInGroup()) and "LFM" or "LFG"
            local actLabel = meta.actDisplay or L["Group"]
            local _, row = self:PostLFG(
                officialMode,
                officialRole,
                actLabel,
                0,
                effComment,
                clanOnly,
                meta.categoryKind == "DUNGEONS"
            )
            if type(row) == "table" then
                row.isOfficial = true
                row.activityIds = meta.activityIds
                row.activityAllNames = meta.activityAllNames
                row.categoryKind = meta.categoryKind
                row.newPlayerFriendly = meta.newPlayerFriendly
                row.soloRoles = officialSoloRoles
                row.clanOnly = clanOnly
            end
            self._syncingFromOfficial = false
        end
    elseif self._officialLfgActive then
        self._officialLfgActive = false
        self._lastSyncedOfficialSig = nil
        if myParsed then
            local bucket = Store:GetClanScopeData()
            if bucket.lfg and bucket.lfg[myParsed.lookupKey] then
                self:ClearMyLFG(false)
            end
        end
    end
end

function Clan:GetCachedOfficialActivityInfo(aid)
    local numId = Safe.Number(aid)
    if not numId or numId <= 0 then
        return nil
    end
    local cache = self._officialActInfoCache
    if not cache then
        cache = {}
        self._officialActInfoCache = cache
        self._officialActInfoCount = 0
    end
    local cached = cache[numId]
    if cached ~= nil then
        return cached ~= false and cached or nil
    end
    if not (C_LFGList and C_LFGList.GetActivityInfoTable) then
        return nil
    end
    local raw = Safe.Call(C_LFGList.GetActivityInfoTable, numId)
    if (self._officialActInfoCount or 0) >= 400 then
        cache = {}
        self._officialActInfoCache = cache
        self._officialActInfoCount = 0
    end
    if type(raw) ~= "table" then
        cache[numId] = false
        self._officialActInfoCount = (self._officialActInfoCount or 0) + 1
        return nil
    end
    local entry = {
        fullName = Safe.String(raw.fullName),
        shortName = Safe.String(raw.shortName),
        categoryID = Safe.Number(raw.categoryID),
        maxNumPlayers = Safe.Number(raw.maxNumPlayers),
        minLevelSuggestion = Safe.Number(raw.minLevelSuggestion),
        maxLevelSuggestion = Safe.Number(raw.maxLevelSuggestion),
        recommendedMinLevel = Safe.Number(raw.recommendedMinLevel),
        recommendedMaxLevel = Safe.Number(raw.recommendedMaxLevel),
        minLevel = Safe.Number(raw.minLevel),
        maxLevel = Safe.Number(raw.maxLevel),
        groupFinderActivityGroupID = Safe.Number(raw.groupFinderActivityGroupID),
    }
    cache[numId] = entry
    self._officialActInfoCount = (self._officialActInfoCount or 0) + 1
    return entry
end

function Clan:GetOfficialCategoryMap()
    local nowClock = GetTime and GetTime() or 0
    if self._officialCatMapCache and next(self._officialCatMapCache) ~= nil and (nowClock - (self._officialCatMapAt or 0)) < 180 then
        return self._officialCatMapCache
    end
    if not (C_LFGList and C_LFGList.GetAvailableCategories) then
        return self._officialCatMapCache or {}
    end
    local r1 = Safe.Call(C_LFGList.GetAvailableCategories)
    local cats = (type(r1) == "table") and r1 or nil
    if not cats then return {} end

    local map = {}
    for _, catId in ipairs(cats) do
        local numId = Safe.Number(catId)
        if numId then
            local catName = nil
            if C_LFGList.GetLfgCategoryInfo then
                local cInfo = Safe.Call(C_LFGList.GetLfgCategoryInfo, numId)
                if type(cInfo) == "table" then
                    catName = Safe.String(cInfo.name)
                end
            end
            if (not catName or catName == "") and C_LFGList.GetCategoryInfo then
                local c1 = Safe.Call(C_LFGList.GetCategoryInfo, numId)
                if type(c1) == "table" then
                    catName = Safe.String(c1.name)
                else
                    catName = Safe.String(c1)
                end
            end
            local sampleInfo = nil
            if C_LFGList.GetAvailableActivities then
                local actList = Safe.Call(C_LFGList.GetAvailableActivities, numId)
                if type(actList) == "table" and actList[1] then
                    sampleInfo = self:GetCachedOfficialActivityInfo(actList[1])
                end
            end
            local kind = ClassifyOfficialActivityKind(numId, catName, sampleInfo)
            if not map[kind] then
                map[kind] = numId
            end
        end
    end
    if next(map) ~= nil then
        self._officialCatMapCache = map
        self._officialCatMapAt = nowClock
    end
    return map
end

local function NormalizeActivityLookupText(text)
    if type(text) ~= "string" then return "" end
    local s = text:lower()
    s = s:gsub("á", "a"):gsub("à", "a"):gsub("ã", "a"):gsub("â", "a")
        :gsub("é", "e"):gsub("ê", "e")
        :gsub("í", "i")
        :gsub("ó", "o"):gsub("ô", "o"):gsub("õ", "o")
        :gsub("ú", "u"):gsub("ç", "c")
        :gsub("'", ""):gsub("`", "")
    return s
end

local KNOWN_ACTIVITY_LEVELS = {
    { key = "ragefire",     minL = 13, maxL = 18 },
    { key = "cavernas igneas", minL = 13, maxL = 18 },
    { key = "simas igneas", minL = 13, maxL = 18 },
    { key = "thanes",       minL = 13, maxL = 20 },
    { key = "lordaeron",    minL = 15, maxL = 22 },
    { key = "wailing caverns", minL = 15, maxL = 24 },
    { key = "caverna ululante", minL = 15, maxL = 24 },
    { key = "cuevas de los lamentos", minL = 15, maxL = 24 },
    { key = "deadmines",    minL = 17, maxL = 26 },
    { key = "minas mortas", minL = 17, maxL = 26 },
    { key = "minas de la muerte", minL = 17, maxL = 26 },
    { key = "shadowfang",   minL = 20, maxL = 30 },
    { key = "presa negra",  minL = 20, maxL = 30 },
    { key = "colmillo oscuro", minL = 20, maxL = 30 },
    { key = "blackfathom",  minL = 24, maxL = 32 },
    { key = "profundezas negras", minL = 24, maxL = 32 },
    { key = "cavernas de brazanegra", minL = 24, maxL = 32 },
    { key = "stockade",     minL = 24, maxL = 32 },
    { key = "carcere",      minL = 24, maxL = 32 },
    { key = "mazmorras de ventormenta", minL = 24, maxL = 32 },
    { key = "excavation site", minL = 26, maxL = 33 },
    { key = "sitio de escavacao", minL = 26, maxL = 33 },
    { key = "digsite: wetlands", minL = 26, maxL = 33 },
    { key = "excavacion",   minL = 26, maxL = 33 },
    { key = "city of dalaran", minL = 28, maxL = 35 },
    { key = "cidade de dalaran", minL = 28, maxL = 35 },
    { key = "ciudad de dalaran", minL = 28, maxL = 35 },
    { key = "cemiterio",    minL = 30, maxL = 38 },
    { key = "graveyard",    minL = 30, maxL = 38 },
    { key = "cementerio",   minL = 30, maxL = 38 },
    { key = "gnomeregan",   minL = 29, maxL = 38 },
    { key = "razorfen kraul", minL = 29, maxL = 38 },
    { key = "urzal dos tuscos", minL = 29, maxL = 38 },
    { key = "horado rajacieno", minL = 29, maxL = 38 },
    { key = "biblioteca",   minL = 33, maxL = 41 },
    { key = "library",      minL = 33, maxL = 41 },
    { key = "libreria",     minL = 33, maxL = 41 },
    { key = "cidade afogada", minL = 35, maxL = 42 },
    { key = "drowned city", minL = 35, maxL = 42 },
    { key = "ciudad sumergida", minL = 35, maxL = 42 },
    { key = "armaria",      minL = 36, maxL = 44 },
    { key = "armory",       minL = 36, maxL = 44 },
    { key = "armeria",      minL = 36, maxL = 44 },
    { key = "catedral",     minL = 38, maxL = 46 },
    { key = "cathedral",    minL = 38, maxL = 46 },
    { key = "scarlet monastery", minL = 30, maxL = 46 },
    { key = "monasterio escarlate", minL = 30, maxL = 46 },
    { key = "razorfen downs", minL = 37, maxL = 46 },
    { key = "urzal dos mortos", minL = 37, maxL = 46 },
    { key = "zahurda rajacieno", minL = 37, maxL = 46 },
    { key = "kroldok",      minL = 40, maxL = 47 },
    { key = "krol dok",     minL = 40, maxL = 47 },
    { key = "uldaman",      minL = 41, maxL = 51 },
    { key = "zulfarrak",    minL = 44, maxL = 54 },
    { key = "maraudon",     minL = 46, maxL = 55 },
    { key = "alcaz",        minL = 48, maxL = 55 },
    { key = "sunken temple", minL = 50, maxL = 60 },
    { key = "templo submerso", minL = 50, maxL = 60 },
    { key = "atalhakkar",   minL = 50, maxL = 60 },
    { key = "blackrock depths", minL = 52, maxL = 60 },
    { key = "abismo rocha negra", minL = 52, maxL = 60 },
    { key = "profundidades de rocanegra", minL = 52, maxL = 60 },
    { key = "lower blackrock", minL = 55, maxL = 60 },
    { key = "rocha negra inferior", minL = 55, maxL = 60 },
    { key = "rocanegra inferior", minL = 55, maxL = 60 },
    { key = "dire maul",    minL = 54, maxL = 60 },
    { key = "gladio cruel", minL = 54, maxL = 60 },
    { key = "la masacre",   minL = 54, maxL = 60 },
    { key = "upper blackrock", minL = 59, maxL = 60 },
    { key = "rocha negra superior", minL = 59, maxL = 60 },
    { key = "rocanegra superior", minL = 59, maxL = 60 },
    { key = "stratholme",   minL = 58, maxL = 60 },
    { key = "scholomance",  minL = 58, maxL = 60 },
    { key = "scolomantia",  minL = 58, maxL = 60 },
    { key = "bocanera",     minL = 55, maxL = 60 },
    { key = "blackmaw",     minL = 55, maxL = 60 },
    { key = "terraco do moldador", minL = 58, maxL = 60 },
    { key = "shapers terrace", minL = 58, maxL = 60 },
    { key = "terraza del moldeador", minL = 58, maxL = 60 },
    { key = "zulgurub",     minL = 60, maxL = 60 },
    { key = "molten core",  minL = 60, maxL = 60 },
    { key = "nucleo derretido", minL = 60, maxL = 60 },
    { key = "nucleo de magma", minL = 60, maxL = 60 },
    { key = "onyxia",       minL = 60, maxL = 60 },
    { key = "blackwing",    minL = 60, maxL = 60 },
    { key = "asa negra",    minL = 60, maxL = 60 },
    { key = "alanegra",     minL = 60, maxL = 60 },
    { key = "ahnqiraj",     minL = 60, maxL = 60 },
    { key = "naxxramas",    minL = 60, maxL = 60 },
    { key = "warsong",      minL = 10, maxL = 60 },
    { key = "brado guerreiro", minL = 10, maxL = 60 },
    { key = "grito de guerra", minL = 10, maxL = 60 },
    { key = "arathi",       minL = 20, maxL = 60 },
    { key = "alterac",      minL = 51, maxL = 60 },
}

function Clan:ResolveActivityLevelRange(aInfo, activityName, catKind)
    if type(aInfo) == "table" then
        local sugMin = Safe.Number(aInfo.minLevelSuggestion)
        local sugMax = Safe.Number(aInfo.maxLevelSuggestion)
        if sugMin and sugMin > 0 and sugMax and sugMax >= sugMin then
            return sugMin, sugMax
        end
        local recMin = Safe.Number(aInfo.recommendedMinLevel)
        local recMax = Safe.Number(aInfo.recommendedMaxLevel)
        if recMin and recMin > 0 and recMax and recMax >= recMin then
            return recMin, recMax
        end
        local rawMin = Safe.Number(aInfo.minLevel)
        local rawMax = Safe.Number(aInfo.maxLevel)
        if rawMin and rawMin > 0 and rawMax and rawMax >= rawMin and not (rawMin <= 1 and rawMax >= 60) then
            return rawMin, rawMax
        end
    end
    local norm = NormalizeActivityLookupText(activityName)
    if norm ~= "" then
        for i = 1, #KNOWN_ACTIVITY_LEVELS do
            local entry = KNOWN_ACTIVITY_LEVELS[i]
            if norm:find(entry.key, 1, true) then
                return entry.minL, entry.maxL
            end
        end
    end
    if catKind == "RAIDS" then
        return 60, 60
    end
    return nil, nil
end

function Clan:GetOfficialActivitiesForKind(catKind)
    local kindKey = catKind or "DUNGEONS"
    local nowClock = GetTime and GetTime() or 0
    local actCache = self._officialActivitiesCache
    local cached = actCache and actCache[kindKey]
    if cached and ((cached.empty and (nowClock - (cached.at or 0)) < 45) or (#cached.list > 0 and (nowClock - (cached.at or 0)) < 180)) then
        return cached.list
    end
    local emptyList = self._emptyOfficialActs
    if not emptyList then
        emptyList = {}
        self._emptyOfficialActs = emptyList
    end
    if not (C_LFGList and C_LFGList.GetAvailableCategories and C_LFGList.GetAvailableActivities and C_LFGList.GetActivityInfoTable) then
        return emptyList
    end
    local catMap = self:GetOfficialCategoryMap()
    local catId = catMap and catMap[kindKey]
    if not catId then
        self._officialActivitiesCache = self._officialActivitiesCache or {}
        self._officialActivitiesCache[kindKey] = { at = nowClock, list = emptyList, empty = true }
        return emptyList
    end
    local actIds = Safe.Call(C_LFGList.GetAvailableActivities, catId)
    if type(actIds) ~= "table" or #actIds == 0 then
        self._officialActivitiesCache = self._officialActivitiesCache or {}
        self._officialActivitiesCache[kindKey] = { at = nowClock, list = emptyList, empty = true }
        return emptyList
    end
    local out = {}
    local seen = {}
    for _, rawId in ipairs(actIds) do
        local aid = Safe.Number(rawId)
        if aid and not seen[aid] then
            seen[aid] = true
            local aInfo = self:GetCachedOfficialActivityInfo(aid)
            if type(aInfo) == "table" then
                local full = aInfo.fullName or aInfo.shortName
                if full and full ~= "" then
                    local minL, maxL = self:ResolveActivityLevelRange(aInfo, full, catKind)
                    out[#out + 1] = {
                        officialId = aid,
                        categoryId = catId,
                        label = full,
                        shortLabel = aInfo.shortName or full,
                        minLvl = minL,
                        maxLvl = maxL,
                        maxPlayers = aInfo.maxNumPlayers or ((catKind == "RAIDS") and 40 or 5),
                    }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local am = a.minLvl or 999
        local bm = b.minLvl or 999
        if am ~= bm then
            return am < bm
        end
        return (a.label or "") < (b.label or "")
    end)
    self._officialActivitiesCache = self._officialActivitiesCache or {}
    if #out > 0 then
        self._officialActivitiesCache[kindKey] = { at = nowClock, list = out }
        return out
    end
    self._officialActivitiesCache[kindKey] = { at = nowClock, list = emptyList, empty = true }
    return emptyList
end

function Clan:ResolveOfficialActivityIds(catKind, selectedItems)
    local out = {}
    local seen = {}
    local maxCap = (Constants and Constants.LFGConstsExposed and Constants.LFGConstsExposed.GROUP_FINDER_MAX_ACTIVITY_CAPACITY) or 16
    local function AddId(rawId)
        local nid = Safe.Number(rawId)
        if nid and nid > 0 and not seen[nid] and #out < maxCap then
            seen[nid] = true
            out[#out + 1] = nid
            return true
        end
        return false
    end

    local items = (type(selectedItems) == "table") and selectedItems or {}
    for i = 1, #items do
        local it = items[i]
        if type(it) == "table" and it.officialId then
            AddId(it.officialId)
        end
    end

    local offList = self:GetOfficialActivitiesForKind(catKind or "DUNGEONS")
    if #offList > 0 then
        local function CleanNorm(text)
            local norm = NormalizeActivityLookupText(text)
            local stripped = norm:match("^([^(]+)")
            return (stripped or norm):match("^%s*(.-)%s*$")
        end
        for i = 1, #items do
            local it = items[i]
            if type(it) == "table" and not it.officialId and #out < maxCap then
                local probes = {
                    CleanNorm(it.summaryLabel),
                    CleanNorm(it.label),
                    CleanNorm(it.engLabel),
                    CleanNorm(it.zone),
                }
                local matchedId = nil
                for pIdx = 1, #probes do
                    local probe = probes[pIdx]
                    if probe and #probe >= 3 then
                        for oIdx = 1, #offList do
                            local o = offList[oIdx]
                            local nFull = CleanNorm(o.label)
                            local nShort = CleanNorm(o.shortLabel)
                            if probe == nFull or probe == nShort
                                or (nFull ~= "" and (nFull:find(probe, 1, true) or probe:find(nFull, 1, true)))
                                or (nShort ~= "" and (nShort:find(probe, 1, true) or probe:find(nShort, 1, true)))
                            then
                                matchedId = o.officialId
                                break
                            end
                        end
                    end
                    if matchedId then break end
                end
                if matchedId then
                    AddId(matchedId)
                end
            end
        end
        if #out == 0 and (catKind == "QUESTS" or catKind == "CUSTOM") then
            AddId(offList[1] and offList[1].officialId)
        end
    end
    return out
end

function Clan:SearchOfficialLfg(catKind, specificActivityIds, forceIgnoreCooldown, isQueuedSweep)
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then return false end
    if not (C_LFGList and C_LFGList.Search) then return false end

    local actIds = {}
    local seenIds = {}
    if type(specificActivityIds) == "table" then
        for i = 1, #specificActivityIds do
            local nid = Safe.Number(specificActivityIds[i])
            if nid and nid > 0 and not seenIds[nid] then
                seenIds[nid] = true
                actIds[#actIds + 1] = nid
            end
        end
    end

    if not isQueuedSweep then
        self._allSweepGen = (self._allSweepGen or 0) + 1
        self._allSweepQueue = nil
    end

    local now = GetTime()
    local minWait = forceIgnoreCooldown and 0.6 or 1.2
    local elapsed = now - (self._lastOfficialSearchAt or 0)
    if elapsed < minWait then
        if not isQueuedSweep then
            self._queuedOfficialSearch = {
                catKind = catKind,
                specificActivityIds = actIds,
                forceIgnoreCooldown = forceIgnoreCooldown == true,
            }
            if (not self._queuedOfficialSearchTimer) and C_Timer and C_Timer.After then
                self._queuedOfficialSearchTimer = true
                local delay = math.max(0.1, minWait - elapsed + 0.05)
                C_Timer.After(delay, function()
                    Clan._queuedOfficialSearchTimer = false
                    local q = Clan._queuedOfficialSearch
                    Clan._queuedOfficialSearch = nil
                    if q and not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) and IsGlobalLfgListenerActive() then
                        Clan:SearchOfficialLfg(q.catKind, q.specificActivityIds, q.forceIgnoreCooldown)
                    end
                end)
            end
        end
        return false
    end

    local wantsAllSweep = (not isQueuedSweep) and (not catKind or catKind == "ALL") and (#actIds == 0)
    local targetKind = (catKind and catKind ~= "ALL") and catKind or nil
    local catMap = self:GetOfficialCategoryMap()
    local myLvl = (Safe and Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if not targetKind then
        targetKind = "DUNGEONS"
        if myLvl > 0 and myLvl < 13 and catMap and catMap.QUESTS then
            targetKind = "QUESTS"
        end
    end

    local catId = nil
    if #actIds > 0 and C_LFGList.GetActivityInfoTable then
        local firstInfo = Safe.Call(C_LFGList.GetActivityInfoTable, actIds[1])
        if type(firstInfo) == "table" then
            catId = Safe.Number(firstInfo.categoryID)
            if catId then
                targetKind = ClassifyOfficialActivityKind(catId, nil, firstInfo)
            end
        end
    end
    if not catId then
        catId = (catMap and catMap[targetKind]) or (catMap and catMap.DUNGEONS)
    end
    if not catId then
        local r1 = C_LFGList.GetAvailableCategories and Safe.Call(C_LFGList.GetAvailableCategories)
        catId = (type(r1) == "table" and Safe.Number(r1[1])) or 2
    end
    if not catId then return false end

    local hasExplicitIds = (#actIds > 0)
    if #actIds == 0 then
        if C_LFGList.GetAvailableActivities then
            local allActs = Safe.Call(C_LFGList.GetAvailableActivities, catId)
            if type(allActs) == "table" then
                for i = 1, #allActs do
                    local nid = Safe.Number(allActs[i])
                    if nid and nid > 0 and not seenIds[nid] then
                        seenIds[nid] = true
                        actIds[#actIds + 1] = nid
                    end
                end
            end
        end
        if #actIds == 0 and type(_G.LFGUtil_GetFilteredActivities) == "function" then
            local okF, filtered = pcall(_G.LFGUtil_GetFilteredActivities, catId)
            if okF and type(filtered) == "table" and #filtered > 0 then
                for i = 1, #filtered do
                    local nid = Safe.Number(filtered[i])
                    if nid and nid > 0 and not seenIds[nid] then
                        seenIds[nid] = true
                        actIds[#actIds + 1] = nid
                    end
                end
            end
        end
    end

    local prevKind = self._lastOfficialSearchKind
    self._officialChunkScanActive = false
    self._pendingSweepAfterScan = false
    self._officialScanToken = (self._officialScanToken or 0) + 1
    self._lastOfficialSearchAt = now
    self._lastOfficialSearchKind = targetKind
    self._lastOfficialSearchActivityIds = actIds
    self._lastOfficialSearchScoped = hasExplicitIds
    self._lastOfficialSearchActivitySet = hasExplicitIds and seenIds or nil
    self._officialSearchSeq = (self._officialSearchSeq or 0) + 1
    local searchSeq = self._officialSearchSeq
    self._officialSearchPendingUntil = now + 1.8

    local langFilter = (ns.LFG and ns.LFG.BuildLanguageSearchFilter) and ns.LFG:BuildLanguageSearchFilter() or nil
    local ok = false
    if hasExplicitIds and #actIds > 0 then
        ok = pcall(C_LFGList.Search, catId, 0, 0, langFilter, false, nil, actIds)
        if not ok and langFilter ~= nil then
            ok = pcall(C_LFGList.Search, catId, 0, 0, nil, false, nil, actIds)
        end
        if not ok then
            ok = pcall(C_LFGList.Search, catId, actIds)
        end
    end
    if not ok then
        ok = pcall(C_LFGList.Search, catId, 0, 0, langFilter, false)
        if not ok and langFilter ~= nil then
            ok = pcall(C_LFGList.Search, catId, 0, 0, nil, false)
        end
    end
    if not ok then
        ok = pcall(C_LFGList.Search, catId)
    end
    if not ok then
        self._officialSearchPendingUntil = 0
        QueueClanEmit(0.1)
    else
        if self.ScanOfficialLfgResults and (prevKind == nil or prevKind == targetKind) then
            -- Only harvest already-cached results when staying in the same category so a category switch never stamps old category entries
            self:ScanOfficialLfgResults(true)
        end
        if wantsAllSweep and type(catMap) == "table" then
            local extraKinds = {}
            if catMap.DUNGEONS and targetKind ~= "DUNGEONS" then
                extraKinds[#extraKinds + 1] = "DUNGEONS"
            end
            if myLvl >= 50 and catMap.RAIDS and targetKind ~= "RAIDS" then
                extraKinds[#extraKinds + 1] = "RAIDS"
            end
            if catMap.QUESTS and targetKind ~= "QUESTS" then
                extraKinds[#extraKinds + 1] = "QUESTS"
            end
            if catMap.PVP and targetKind ~= "PVP" then
                extraKinds[#extraKinds + 1] = "PVP"
            end
            self._allSweepQueue = { gen = self._allSweepGen, kinds = extraKinds }
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(1.9, function()
                if Clan._officialSearchSeq == searchSeq and (Clan._officialSearchPendingUntil or 0) > 0 then
                    Clan._officialSearchPendingUntil = 0
                    if Clan.ScanOfficialLfgResults then
                        Clan:ScanOfficialLfgResults(false)
                    end
                    if Clan.AdvanceOfficialAllSweep then
                        Clan:AdvanceOfficialAllSweep()
                    end
                    QueueClanEmit(0.05)
                end
            end)
        end
    end
    return ok
end

function Clan:AdvanceOfficialAllSweep()
    local q = self._allSweepQueue
    if type(q) ~= "table" or q.gen ~= self._allSweepGen or type(q.kinds) ~= "table" or #q.kinds == 0 then
        return false
    end
    if self._queuedOfficialSearch ~= nil or not IsClanOrLFGVisible() then
        self._allSweepQueue = nil
        return false
    end
    if self._officialChunkScanActive then
        self._pendingSweepAfterScan = true
        return false
    end
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false
    end
    local nextKind = table.remove(q.kinds, 1)
    if not nextKind then
        self._allSweepQueue = nil
        return false
    end
    if #q.kinds == 0 then
        self._allSweepQueue = nil
    end
    local now = GetTime()
    local waitSec = math.max(0.25, 1.05 - (now - (self._lastOfficialSearchAt or 0)))
    local expectedGen = q.gen
    if C_Timer and C_Timer.After then
        C_Timer.After(waitSec, function()
            if Clan._allSweepGen == expectedGen and Clan._queuedOfficialSearch == nil and IsClanOrLFGVisible() then
                Clan:SearchOfficialLfg(nextKind, nil, true, true)
            end
        end)
        return true
    end
    return self:SearchOfficialLfg(nextKind, nil, true, true)
end

local function PushUniqueText(list, seenSet, text)
    if type(text) == "string" and text ~= "" and not seenSet[text] then
        seenSet[text] = true
        list[#list + 1] = text
    end
end

local function CleanOfficialLeaderCandidate(cand)
    if cand == nil then return nil, nil end
    if Safe.IsSecret and Safe.IsSecret(cand) then
        return nil, cand
    end
    local rawStr = Safe.String(cand)
    if not rawStr or rawStr == "" then
        return nil, nil
    end
    local cleaned = Compat.CleanInput and Compat.CleanInput(rawStr) or rawStr
    if not cleaned or cleaned == "" then
        return nil, nil
    end
    if Compat.ParseCharacterFields then
        local lk, _, disp = Compat.ParseCharacterFields(cleaned)
        if lk and disp and disp ~= "" and disp ~= L["Official LFG"] then
            return cleaned, nil
        end
        return nil, nil
    end
    if cleaned == L["Official LFG"] then
        return nil, nil
    end
    return cleaned, nil
end

local function PickOfficialNameFromTable(tbl, curSecret)
    if type(tbl) ~= "table" or (Safe.IsSecret and Safe.IsSecret(tbl)) then
        return nil, curSecret
    end
    local clean, sec
    clean, sec = CleanOfficialLeaderCandidate(tbl.name)
    if clean then return clean, nil end
    if sec and not curSecret then curSecret = sec end
    clean, sec = CleanOfficialLeaderCandidate(tbl.leaderName)
    if clean then return clean, nil end
    if sec and not curSecret then curSecret = sec end
    clean, sec = CleanOfficialLeaderCandidate(tbl.fullName)
    if clean then return clean, nil end
    if sec and not curSecret then curSecret = sec end
    clean, sec = CleanOfficialLeaderCandidate(tbl.characterName)
    if clean then return clean, nil end
    if sec and not curSecret then curSecret = sec end
    return nil, curSecret
end

local inspectMSeenScratch = {}
local inspectSearchPartsScratch = {}
local inspectTagsScratch = {}

local function NoteCachedLfgPlayerInfo(self, dispName, lookupKey, level, classFile, area, guild, nowTs)
    if not self then return end
    local lk = (type(lookupKey) == "string" and lookupKey ~= "") and lookupKey or nil
    if (not lk) and type(dispName) == "string" and dispName ~= "" and Compat.ParseCharacterFields then
        lk = Compat.ParseCharacterFields(dispName)
    end
    if not lk or lk == "" then return end
    if Compat.IsMe and Compat.IsMe(dispName or lk) then return end

    local lvlNum = tonumber(level)
    lvlNum = (lvlNum and lvlNum > 0) and math.floor(lvlNum) or nil
    local cleanCls = (type(classFile) == "string" and classFile ~= "") and classFile or nil
    local cleanArea = (type(area) == "string" and area ~= "") and area or nil
    local cleanGuild = (type(guild) == "string" and guild ~= "") and guild or nil
    if not (lvlNum or cleanCls or cleanArea or cleanGuild or (type(dispName) == "string" and dispName ~= "")) then
        return
    end

    self.lfgPlayerInfoByLookup = self.lfgPlayerInfoByLookup or {}
    local cache = self.lfgPlayerInfoByLookup
    local ts = tonumber(nowTs) or time()
    local existing = cache[lk]
    if type(existing) ~= "table" then
        self._lfgPlayerInfoCount = (self._lfgPlayerInfoCount or 0) + 1
        if self._lfgPlayerInfoCount > 160 then
            PruneAndBoundByTimestamp(cache, 120, 900, ts)
            local recount = 0
            for _ in pairs(cache) do recount = recount + 1 end
            self._lfgPlayerInfoCount = recount
        end
        existing = {
            lookupKey = lk,
            displayName = (type(dispName) == "string" and dispName ~= "") and dispName or nil,
            level = lvlNum,
            classFile = cleanCls,
            area = cleanArea,
            guild = cleanGuild,
            updatedAt = ts,
        }
        cache[lk] = existing
    else
        if type(dispName) == "string" and dispName ~= "" and (not existing.displayName or dispName:find(" ", 1, true)) then
            existing.displayName = dispName
        end
        if lvlNum and ((not existing.level) or lvlNum >= existing.level) then
            existing.level = lvlNum
        end
        if cleanCls then existing.classFile = cleanCls end
        if cleanArea then existing.area = cleanArea end
        if cleanGuild then existing.guild = cleanGuild end
        existing.updatedAt = ts
    end
end

local function InspectRecordMember(self, st, mName, mLvl, mClass, mRole, mIsLeader, hasSolo, sT, sH, sD, slotIdx, mArea)
    local out = st.out
    local clsSet = st.clsSet
    local clsList = st.clsList
    local totalMembers = st.totalMembers
    if mClass and mClass ~= "" then
        clsSet[mClass] = true
        if #clsList < 5 then
            if mIsLeader then
                table.insert(clsList, 1, mClass)
                while #clsList > 5 do table.remove(clsList) end
            else
                clsList[#clsList + 1] = mClass
            end
        end
    end
    if (type(mName) ~= "string" or mName == "") and (mIsLeader or (totalMembers == 1 and slotIdx == 1)) then
        if st.leaderDisp and st.leaderDisp ~= L["Official LFG"] then
            mName = st.leaderDisp
        end
    end
    if mIsLeader or slotIdx == 1 then
        if (mLvl or 0) > 0 and out.leaderLvl == 0 then
            out.leaderLvl = mLvl
        end
        if mClass and mClass ~= "" and not out.leaderClass then
            out.leaderClass = mClass
        end
    end
    if hasSolo and not out.soloRoles and totalMembers == 1 then
        local sr = (type(st.targetRec) == "table" and type(st.targetRec.soloRoles) == "table") and st.targetRec.soloRoles or {}
        sr.TANK = (sT == true)
        sr.HEALER = (sH == true)
        sr.DPS = (sD == true)
        out.soloRoles = sr
    end
    if type(mName) == "string" and mName ~= "" then
        local mLk, mDisp
        if Compat.ParseCharacterFields then
            mLk, _, mDisp = Compat.ParseCharacterFields(mName)
        elseif Compat.ParseCharacterName then
            local p = Compat.ParseCharacterName(mName)
            mLk, mDisp = p and p.lookupKey, p and p.displayName
        end
        local uniq = mLk or mName
        if st.mSeen[uniq] then return end
        st.mSeen[uniq] = true
        local disp = mDisp or mName
        st.searchParts[#st.searchParts + 1] = disp:lower()
        if mIsLeader and not out.promotedLeaderName and disp ~= "" and disp ~= L["Official LFG"] then
            out.promotedLeaderName = disp
        end
        if mIsLeader or (st.leaderLk and mLk == st.leaderLk) or (st.leaderDisp and disp == st.leaderDisp) then
            st.leaderAdded = true
        end

        local isMe = Compat.IsMe and Compat.IsMe(disp)
        if mLk and not isMe then
            local mClan, mAllied, mFriend, mWatch, mGuild = self:GetPlayerRelationshipFlags(mLk, disp)
            local sFlag = Store and (Store.GetSocialFlags and Store:GetSocialFlags(mLk)
                or ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(mLk) or Store:GetSocialMeta(mLk)) or {}).flag) or nil
            local comp = Store and Store.GetRecentCompanion and Store:GetRecentCompanion(mLk)
            local mGood = (sFlag == "GOOD") or (comp ~= nil)
            local mAvoid = (not mGood) and (sFlag == "AVOID")
            local mAddon = ((self.peerVersions and self.peerVersions[mLk] ~= nil)
                or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(mLk))) == true
            local mEnemy = (not mClan and not mAllied and mGuild and mGuild ~= "" and ns.Spotter and ns.Spotter.ClassifyGuild and ns.Spotter:ClassifyGuild(mGuild) == "ENEMY") == true

            if mIsLeader or mClan or mAllied or mFriend or mWatch or mGood or mAvoid then
                NoteCachedLfgPlayerInfo(self, disp, mLk, mLvl, mClass, mArea or out.areaName, mGuild, st.nowTs)
            end

            local pools = st.pools
            if mClan then
                out.hasGuildMember = true
                PushUniqueText(pools.gNames, pools.gSeen, disp)
            elseif mAllied then
                out.hasAlliedMember = true
                PushUniqueText(pools.aNames, pools.aSeen, (mGuild and mGuild ~= "") and (disp .. " <" .. mGuild .. ">") or disp)
            elseif mEnemy then
                out.hasEnemyGuildMember = true
                PushUniqueText(pools.egNames, pools.egSeen, (mGuild and mGuild ~= "") and (disp .. " <" .. mGuild .. ">") or disp)
            end
            if mFriend then
                out.hasFriendMember = true
                PushUniqueText(pools.fNames, pools.fSeen, disp)
            end
            if mWatch then
                out.hasWatchlistMember = true
                PushUniqueText(pools.wNames, pools.wSeen, disp)
            end
            if mGood then
                out.hasGoodPartnerMember = true
                PushUniqueText(pools.gpNames, pools.gpSeen, disp)
            end
            if mAvoid then
                out.hasAvoidMember = true
                PushUniqueText(pools.avNames, pools.avSeen, disp)
            end
            if mAddon then
                out.hasAddonMember = true
            end
        end
    elseif (mClass and mClass ~= "") or (mLvl and mLvl > 0) then
        if mIsLeader or (totalMembers == 1 and slotIdx == 1) then
            st.leaderAdded = true
        end
    end
end

local function InspectOfficialGroupMembers(self, resId, info, leaderLk, leaderDisp, targetRec, preLeaderInfo, preSlots, preSlotCount)
    local out = self._inspectOutScratch
    if not out then
        out = {}
        self._inspectOutScratch = out
    end
    local clsSet = (type(targetRec) == "table" and type(targetRec.memberClassSet) == "table") and targetRec.memberClassSet or {}
    local clsList = (type(targetRec) == "table" and type(targetRec.memberClasses) == "table") and targetRec.memberClasses or {}
    wipe(clsSet)
    wipe(clsList)
    out.leaderLvl = Safe.Number(info and info.leaderLevel) or 0
    out.leaderClass = nil
    out.areaName = nil
    out.soloRoles = nil
    out.promotedLeaderName = nil
    out.memberClassSet = clsSet
    out.memberClasses = clsList
    out.numGuildMates = Safe.Number(info and info.numGuildMates) or 0
    out.numBNetFriends = Safe.Number(info and info.numBNetFriends) or 0
    out.numCharFriends = Safe.Number(info and info.numCharFriends) or 0
    out.hasGuildMember = false
    out.hasAlliedMember = false
    out.hasFriendMember = false
    out.hasWatchlistMember = false
    out.hasGoodPartnerMember = false
    out.hasAvoidMember = false
    out.hasEnemyGuildMember = false
    out.hasAddonMember = false
    out.guildMemberNames = ""
    out.alliedMemberNames = ""
    out.friendMemberNames = ""
    out.watchlistMemberNames = ""
    out.goodPartnerNames = ""
    out.avoidSignupNames = ""
    out.enemyGuildNames = ""
    out.memberSearchText = ""

    local pools = self._inspectTagPoolsScratch
    if not pools then
        pools = {
            gNames = {}, gSeen = {},
            aNames = {}, aSeen = {},
            fNames = {}, fSeen = {},
            wNames = {}, wSeen = {},
            gpNames = {}, gpSeen = {},
            avNames = {}, avSeen = {},
            egNames = {}, egSeen = {},
        }
        self._inspectTagPoolsScratch = pools
    else
        wipe(pools.gNames); wipe(pools.gSeen)
        wipe(pools.aNames); wipe(pools.aSeen)
        wipe(pools.fNames); wipe(pools.fSeen)
        wipe(pools.wNames); wipe(pools.wSeen)
        wipe(pools.gpNames); wipe(pools.gpSeen)
        wipe(pools.avNames); wipe(pools.avSeen)
        wipe(pools.egNames); wipe(pools.egSeen)
    end
    wipe(inspectMSeenScratch)
    wipe(inspectSearchPartsScratch)
    local totalMembers = math.min(math.max(1, Safe.Number(info and info.numMembers) or 1), 40)
    local nowTs = time()
    local st = self._inspectStateScratch
    if not st then
        st = {}
        self._inspectStateScratch = st
    end
    st.out = out
    st.clsSet = clsSet
    st.clsList = clsList
    st.targetRec = targetRec
    st.leaderLk = leaderLk
    st.leaderDisp = leaderDisp
    st.totalMembers = totalMembers
    st.nowTs = nowTs
    st.leaderAdded = false
    st.mSeen = inspectMSeenScratch
    st.searchParts = inspectSearchPartsScratch
    st.pools = pools

    local leaderInfo = preLeaderInfo
    if leaderInfo == nil and C_LFGList and C_LFGList.GetSearchResultLeaderInfo then
        leaderInfo = Safe.Call(C_LFGList.GetSearchResultLeaderInfo, resId)
    end
    if type(leaderInfo) == "table" then
        local lLvl = Safe.Number(leaderInfo.level) or 0
        if lLvl > 0 and out.leaderLvl == 0 then
            out.leaderLvl = lLvl
        end
        local lCls = Safe.String(leaderInfo.classFilename)
        if lCls and lCls ~= "" and not out.leaderClass then
            out.leaderClass = lCls
        end
        if totalMembers == 1 then
            local lArea = Safe.String(leaderInfo.areaName)
            if lArea and lArea ~= "" and not out.areaName then
                out.areaName = lArea
            end
        end
        if totalMembers == 1 and type(leaderInfo.lfgRoles) == "table" and not out.soloRoles then
            local sr = (type(targetRec) == "table" and type(targetRec.soloRoles) == "table") and targetRec.soloRoles or {}
            sr.TANK = (Safe.Value(leaderInfo.lfgRoles.tank) == true)
            sr.HEALER = (Safe.Value(leaderInfo.lfgRoles.healer) == true)
            sr.DPS = (Safe.Value(leaderInfo.lfgRoles.dps) == true)
            out.soloRoles = sr
        end
    end

    local skipSoloPlayerScan = (totalMembers == 1)
        and (type(leaderInfo) == "table")
        and (out.leaderLvl > 0)
        and (out.leaderClass ~= nil and out.leaderClass ~= "")
        and (out.areaName ~= nil and out.areaName ~= "")
        and (out.soloRoles ~= nil)
        and (leaderDisp ~= nil and leaderDisp ~= L["Official LFG"])
    local wlTbl = (Store and Store.GetWatchlistTable) and Store:GetWatchlistTable() or nil
    local hasActiveWatch = (type(wlTbl) == "table" and next(wlTbl) ~= nil)
    local socialRelations = (out.numGuildMates + out.numBNetFriends + out.numCharFriends)
    local sCfgInsp = ns.db and ns.db.settings
    local showClassIconsCfg = (not sCfgInsp) or (sCfgInsp.lfgShowClassIconsOnRows ~= false)
    local hasExcludedClassFilter = (ns.LFG and ns.LFG.GetFilterSnapshot and (ns.LFG:GetFilterSnapshot().exCnt or 0) > 0) == true
    local memberLoopLimit
    if socialRelations > 0 then
        memberLoopLimit = math.min(totalMembers, 20)
    elseif hasActiveWatch or hasExcludedClassFilter then
        memberLoopLimit = math.min(totalMembers, 10)
    elseif (not showClassIconsCfg) and (type(leaderInfo) == "table" or (leaderDisp ~= nil and leaderDisp ~= L["Official LFG"])) then
        memberLoopLimit = 0
    else
        memberLoopLimit = math.min(totalMembers, 5)
    end
    if not skipSoloPlayerScan and memberLoopLimit > 0 then
        local cachedLimit = (type(preSlots) == "table" and (preSlotCount or 0) > 0) and math.min(memberLoopLimit, preSlotCount) or 0
        for mIdx = 1, cachedLimit do
            local ps = preSlots[mIdx]
            if ps then
                if totalMembers == 1 and not out.areaName and ps.mArea and ps.mArea ~= "" then
                    out.areaName = ps.mArea
                end
                InspectRecordMember(self, st, ps.mName, ps.mLvl, ps.mClass, ps.mRole, ps.mIsLeader, ps.hasSolo, ps.sT, ps.sH, ps.sD, mIdx, ps.mArea)
            end
        end
        if (cachedLimit < memberLoopLimit) and C_LFGList and C_LFGList.GetSearchResultPlayerInfo then
            for mIdx = cachedLimit + 1, memberLoopLimit do
                local mi = Safe.Call(C_LFGList.GetSearchResultPlayerInfo, resId, mIdx)
                if type(mi) == "table" then
                    local mArea = Safe.String(mi.areaName)
                    if totalMembers == 1 and not out.areaName and mArea and mArea ~= "" then
                        out.areaName = mArea
                    end
                    local mClean = PickOfficialNameFromTable(mi, nil)
                    local lr = mi.lfgRoles
                    local hasSolo = (type(lr) == "table")
                    local sT = hasSolo and (Safe.Value(lr.tank) == true) or false
                    local sH = hasSolo and (Safe.Value(lr.healer) == true) or false
                    local sD = hasSolo and (Safe.Value(lr.dps) == true) or false
                    InspectRecordMember(
                        self,
                        st,
                        mClean or Safe.String(mi.name),
                        Safe.Number(mi.level) or 0,
                        Safe.String(mi.classFilename),
                        Safe.String(mi.assignedRole),
                        Safe.Value(mi.isLeader) == true,
                        hasSolo, sT, sH, sD,
                        mIdx,
                        mArea
                    )
                end
            end
        end
    end
    if not st.leaderAdded and type(leaderInfo) == "table" then
        local liClean = PickOfficialNameFromTable(leaderInfo, nil)
        if not liClean and leaderDisp and leaderDisp ~= L["Official LFG"] then
            liClean = leaderDisp
        end
        local lr = leaderInfo.lfgRoles
        local hasSolo = (type(lr) == "table")
        local sT = hasSolo and (Safe.Value(lr.tank) == true) or false
        local sH = hasSolo and (Safe.Value(lr.healer) == true) or false
        local sD = hasSolo and (Safe.Value(lr.dps) == true) or false
        InspectRecordMember(
            self,
            st,
            liClean,
            Safe.Number(leaderInfo.level) or 0,
            Safe.String(leaderInfo.classFilename),
            Safe.String(leaderInfo.assignedRole),
            true,
            hasSolo, sT, sH, sD,
            1,
            Safe.String(leaderInfo.areaName)
        )
    end
    if not st.leaderAdded and leaderDisp and leaderDisp ~= L["Official LFG"] then
        InspectRecordMember(self, st, leaderDisp, out.leaderLvl, out.leaderClass, nil, true, false, false, false, false, 1, out.areaName)
    end

    if out.numGuildMates > 0 then out.hasGuildMember = true end
    if (out.numBNetFriends + out.numCharFriends) > 0 then out.hasFriendMember = true end
    out.guildMemberNames = (#pools.gNames > 0) and table.concat(pools.gNames, ", ") or ""
    out.alliedMemberNames = (#pools.aNames > 0) and table.concat(pools.aNames, ", ") or ""
    out.friendMemberNames = (#pools.fNames > 0) and table.concat(pools.fNames, ", ") or ""
    out.watchlistMemberNames = (#pools.wNames > 0) and table.concat(pools.wNames, ", ") or ""
    out.goodPartnerNames = (#pools.gpNames > 0) and table.concat(pools.gpNames, ", ") or ""
    out.avoidSignupNames = (#pools.avNames > 0) and table.concat(pools.avNames, ", ") or ""
    out.enemyGuildNames = (#pools.egNames > 0) and table.concat(pools.egNames, ", ") or ""
    out.memberSearchText = (#inspectSearchPartsScratch > 0) and table.concat(inspectSearchPartsScratch, " ") or ""
    return out
end

function Clan:GetOfficialGroupMembersForTooltip(item)
    if type(item) ~= "table" then return nil end
    if type(item.members) == "table" and #item.members > 0 then
        return item.members
    end
    local resId = item._resId
    if (not resId or resId == 0) and item.lookupKey and type(self.officialLfgCache) == "table" then
        local cachedOff = self.officialLfgCache[item.lookupKey]
        resId = cachedOff and cachedOff._resId or nil
    end
    if not resId or not (C_LFGList and C_LFGList.GetSearchResultInfo) then
        return nil
    end

    local monoNow = (GetTime and GetTime()) or 0
    local cache = self._tooltipMembersCache
    if cache and cache.resId == resId and (monoNow - (cache.at or 0)) < 3.0 then
        return cache.members
    end
    local info = Safe.Call(C_LFGList.GetSearchResultInfo, resId)
    if type(info) ~= "table" or Safe.Value(info.isDelisted) == true then
        return nil
    end

    if not cache then
        cache = { resId = 0, at = 0, members = {}, rowPool = {} }
        self._tooltipMembersCache = cache
    end
    cache.resId = resId
    cache.at = monoNow
    local list = cache.members
    local pool = cache.rowPool
    wipe(list)
    wipe(inspectMSeenScratch)
    local mSeen = inspectMSeenScratch

    local totalMembers = math.min(math.max(1, Safe.Number(info.numMembers) or 1), 15)
    local leaderAdded = false
    local leaderDisp = item.displayName

    local function PushTooltipMember(mName, mLvl, mClass, mRole, mIsLeader, slotIdx)
        if #list >= 15 then return end
        local disp = nil
        local mLk = nil
        local isFallback = false
        if (type(mName) ~= "string" or mName == "") and (mIsLeader or (totalMembers == 1 and slotIdx == 1)) then
            if type(leaderDisp) == "string" and leaderDisp ~= "" and leaderDisp ~= L["Official LFG"] then
                mName = leaderDisp
            end
        end
        if type(mName) == "string" and mName ~= "" then
            if Compat.ParseCharacterFields then
                mLk, _, disp = Compat.ParseCharacterFields(mName)
            elseif Compat.ParseCharacterName then
                local p = Compat.ParseCharacterName(mName)
                mLk, disp = p and p.lookupKey, p and p.displayName
            end
            local uniq = mLk or mName
            if mSeen[uniq] then return end
            mSeen[uniq] = true
            disp = disp or mName
        elseif (mClass and mClass ~= "") or (mLvl and mLvl > 0) then
            isFallback = true
            disp = (mClass and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[mClass]) or mClass or L["Player"]
        else
            return
        end
        if mIsLeader or (item.lookupKey and mLk == item.lookupKey) or (leaderDisp and disp == leaderDisp) then
            leaderAdded = true
        end

        local tagStr = nil
        if (not isFallback) and mLk and not (Compat.IsMe and Compat.IsMe(disp)) then
            local mClan, mAllied, mFriend, mWatch, mGuild = self:GetPlayerRelationshipFlags(mLk, disp)
            local sMeta = Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(mLk) or (Store.GetSocialMeta and Store:GetSocialMeta(mLk)))
            local comp = Store and Store.GetRecentCompanion and Store:GetRecentCompanion(mLk)
            local mGood = (sMeta and sMeta.flag == "GOOD") or comp ~= nil
            local mAvoid = (sMeta and sMeta.flag == "AVOID") == true
            local mAddon = ((self.peerVersions and self.peerVersions[mLk] ~= nil)
                or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(mLk))) == true
            local mEnemy = (not mClan and not mAllied and mGuild and mGuild ~= "" and ns.Spotter and ns.Spotter.ClassifyGuild and ns.Spotter:ClassifyGuild(mGuild) == "ENEMY") == true
            wipe(inspectTagsScratch)
            local tags = inspectTagsScratch
            if mClan then tags[#tags + 1] = L["Guild"] end
            if mAllied then tags[#tags + 1] = L["ALLY"] end
            if mFriend then tags[#tags + 1] = L["FRIEND"] end
            if mWatch then tags[#tags + 1] = L["WATCHLIST"] end
            if mGood then tags[#tags + 1] = "+" end
            if mAvoid then tags[#tags + 1] = L["AVOID"] end
            if mEnemy then tags[#tags + 1] = L["Enemy Guild"] end
            if mAddon then tags[#tags + 1] = "SC" end
            if #tags > 0 then
                tagStr = table.concat(tags, ", ")
            end
        end

        local idx = #list + 1
        local row = pool[idx]
        if not row then
            row = {}
            pool[idx] = row
        end
        row.name = disp
        row.classFile = mClass
        row.level = (mLvl and mLvl > 0) and mLvl or nil
        row.role = mRole
        row.isLeader = mIsLeader == true
        row.isFallbackClass = isFallback
        row.tag = tagStr
        list[idx] = row
    end

    if C_LFGList.GetSearchResultPlayerInfo then
        for mIdx = 1, totalMembers do
            local mi = Safe.Call(C_LFGList.GetSearchResultPlayerInfo, resId, mIdx)
            if type(mi) == "table" then
                local mClean = PickOfficialNameFromTable(mi, nil)
                PushTooltipMember(
                    mClean or Safe.String(mi.name),
                    Safe.Number(mi.level) or 0,
                    Safe.String(mi.classFilename),
                    Safe.String(mi.assignedRole),
                    Safe.Value(mi.isLeader) == true,
                    mIdx
                )
            end
        end
    end
    local leaderInfo = C_LFGList.GetSearchResultLeaderInfo and Safe.Call(C_LFGList.GetSearchResultLeaderInfo, resId) or nil
    if not leaderAdded and type(leaderInfo) == "table" then
        local liClean = PickOfficialNameFromTable(leaderInfo, nil)
        if not liClean and leaderDisp and leaderDisp ~= L["Official LFG"] then
            liClean = leaderDisp
        end
        PushTooltipMember(
            liClean,
            Safe.Number(leaderInfo.level) or 0,
            Safe.String(leaderInfo.classFilename),
            Safe.String(leaderInfo.assignedRole),
            true,
            1
        )
    end
    if not leaderAdded and leaderDisp and leaderDisp ~= L["Official LFG"] then
        PushTooltipMember(leaderDisp, item.level or 0, item.classFile, nil, true, 1)
    end
    return list
end

local function RemoveOfficialCacheByResId(self, cache, resId)
    if type(cache) ~= "table" or not resId then return false end
    local removed = false
    local byRes = self and self._officialByResId
    if type(byRes) == "table" then
        local mapped = byRes[resId]
        if type(mapped) == "table" and mapped.lookupKey and cache[mapped.lookupKey] == mapped then
            cache[mapped.lookupKey] = nil
            removed = true
        end
        byRes[resId] = nil
    end
    local fallbackKey = "official_" .. tostring(resId)
    if cache[fallbackKey] ~= nil then
        cache[fallbackKey] = nil
        removed = true
    end
    for k, rec in pairs(cache) do
        if type(rec) == "table" and rec._resId == resId then
            cache[k] = nil
            removed = true
        end
    end
    return removed
end

local function ScanSingleOfficialSearchResult(self, resId, searchOrder, now, scannedKind, hasActiveSelf, freshKeys, forceInspect)
    local info = resId and Safe.Call(C_LFGList.GetSearchResultInfo, resId)
    if type(info) ~= "table" or Safe.Value(info.isDelisted) == true then
        if RemoveOfficialCacheByResId(self, self.officialLfgCache, resId) then
            return true
        end
        return false
    end

    local leaderRaw, rawSecretLeader = CleanOfficialLeaderCandidate(info.leaderName)
    local preLeaderInfo = nil
    if (not leaderRaw or leaderRaw == "") and C_LFGList.GetSearchResultLeaderInfo then
        local okLi, li = pcall(C_LFGList.GetSearchResultLeaderInfo, resId)
        if okLi and li ~= nil then
            if type(li) == "table" and (not Safe.IsSecret or not Safe.IsSecret(li)) then
                preLeaderInfo = li
                leaderRaw, rawSecretLeader = PickOfficialNameFromTable(li, rawSecretLeader)
            else
                local liClean, liSec = CleanOfficialLeaderCandidate(li)
                if liClean then
                    leaderRaw = liClean
                    rawSecretLeader = nil
                elseif liSec and not rawSecretLeader then
                    rawSecretLeader = liSec
                end
            end
        end
    end
    local rawTitleStr = Safe.String(info.name) or ""
    local rawCommentStr = Safe.String(info.comment) or ""
    local rawPartyGuid = Safe.String(info.partyGUID)
    local numRawMembers = math.min(math.max(1, Safe.Number(info.numMembers) or 1), 15)
    local byResMap = self._officialByResId
    local byResRec = byResMap and byResMap[resId] or nil
    if (not leaderRaw or leaderRaw == "")
        and (not forceInspect)
        and type(byResRec) == "table"
        and byResRec._resId == resId
        and byResRec.isUnknownLeader ~= true
        and (now - (byResRec.updatedAt or 0)) < 90
        and (byResRec.numMembers or 1) == (Safe.Number(info.numMembers) or 1)
        and byResRec._rawTitle == rawTitleStr
        and byResRec._rawComment == rawCommentStr
        and ((not rawPartyGuid or rawPartyGuid == "") or byResRec.partyGUID == rawPartyGuid)
        and byResRec.displayName and byResRec.displayName ~= "" and byResRec.displayName ~= L["Official LFG"]
    then
        leaderRaw = byResRec.displayName
        rawSecretLeader = nil
    end
    local preSlots, preSlotCount = nil, 0
    if (not leaderRaw or leaderRaw == "") and C_LFGList.GetSearchResultPlayerInfo then
        preSlots = self._scanPreSlotsScratch
        if not preSlots then
            preSlots = {}
            self._scanPreSlotsScratch = preSlots
        end
        local fallbackCand = nil
        for slotIdx = 1, numRawMembers do
            local mi = Safe.Call(C_LFGList.GetSearchResultPlayerInfo, resId, slotIdx)
            local ps = preSlots[slotIdx]
            if not ps then
                ps = {}
                preSlots[slotIdx] = ps
            end
            if type(mi) == "table" then
                local slotClean, slotSec = PickOfficialNameFromTable(mi, rawSecretLeader)
                if slotSec and not rawSecretLeader then
                    rawSecretLeader = slotSec
                end
                local mIsLdr = Safe.Value(mi.isLeader) == true
                local lr = mi.lfgRoles
                local hasSolo = (type(lr) == "table")
                ps.mName = slotClean or Safe.String(mi.name)
                ps.mLvl = Safe.Number(mi.level) or 0
                ps.mClass = Safe.String(mi.classFilename)
                ps.mRole = Safe.String(mi.assignedRole)
                ps.mIsLeader = mIsLdr
                ps.hasSolo = hasSolo
                ps.sT = hasSolo and (Safe.Value(lr.tank) == true) or false
                ps.sH = hasSolo and (Safe.Value(lr.healer) == true) or false
                ps.sD = hasSolo and (Safe.Value(lr.dps) == true) or false
                ps.mArea = Safe.String(mi.areaName)
                preSlotCount = slotIdx
                if slotClean then
                    if mIsLdr then
                        leaderRaw = slotClean
                        rawSecretLeader = nil
                        break
                    elseif not fallbackCand then
                        fallbackCand = slotClean
                    end
                end
            else
                ps.mName = nil
                ps.mLvl = 0
                ps.mClass = nil
                ps.mRole = nil
                ps.mIsLeader = false
                ps.hasSolo = false
                ps.mArea = nil
                preSlotCount = slotIdx
            end
        end
        if (not leaderRaw or leaderRaw == "") and fallbackCand then
            leaderRaw = fallbackCand
            rawSecretLeader = nil
        end
    end

    local leaderLk, leaderDisp
    if leaderRaw then
        if Compat.ParseCharacterFields then
            leaderLk, _, leaderDisp = Compat.ParseCharacterFields(leaderRaw)
        elseif Compat.ParseCharacterName then
            local p = Compat.ParseCharacterName(leaderRaw)
            leaderLk, leaderDisp = p and p.lookupKey, p and p.displayName
        end
    end
    local isSelfLeader = (Safe.Value(info.hasSelf) == true) or (leaderDisp and Compat.IsMe and Compat.IsMe(leaderDisp)) == true
    if isSelfLeader then
        if not hasActiveSelf then
            return false
        end
        local myDisp, myKey = ResolveSelfIdentity()
        if myDisp and myDisp ~= "" then leaderDisp = myDisp end
        if myKey and myKey ~= "" then leaderLk = myKey end
        rawSecretLeader = nil
    elseif not leaderLk or not leaderDisp then
        leaderLk = "official_" .. tostring(resId)
        leaderDisp = L["Official LFG"]
    end
    if not (leaderLk and leaderDisp) then
        return false
    end

    local actIdsList = self._scanActIdsScratch
    if not actIdsList then
        actIdsList = {}
        self._scanActIdsScratch = actIdsList
    else
        wipe(actIdsList)
    end
    local seenActIds = self._scanActSeenScratch
    if not seenActIds then
        seenActIds = {}
        self._scanActSeenScratch = seenActIds
    else
        wipe(seenActIds)
    end
    local rawScalar = Safe.Number(info.activityID)
    if rawScalar and rawScalar > 0 then
        seenActIds[rawScalar] = true
        actIdsList[1] = rawScalar
    end
    if type(info.activityIDs) == "table" then
        for j = 1, #info.activityIDs do
            local aid = Safe.Number(info.activityIDs[j])
            if aid and aid > 0 and not seenActIds[aid] then
                seenActIds[aid] = true
                actIdsList[#actIdsList + 1] = aid
            end
        end
    end

    local actNames = self._scanActNamesScratch
    if not actNames then
        actNames = {}
        self._scanActNamesScratch = actNames
    else
        wipe(actNames)
    end
    local catKind = scannedKind or "DUNGEONS"
    local maxMembers = 5
    local minActLvl, maxActLvl = nil, nil
    for idx = 1, #actIdsList do
        local aInfo = self:GetCachedOfficialActivityInfo(actIdsList[idx])
        if type(aInfo) == "table" then
            local nm = aInfo.fullName or aInfo.shortName
            if nm and nm ~= "" then
                actNames[#actNames + 1] = nm
            end
            if idx == 1 then
                catKind = ClassifyOfficialActivityKind(aInfo.categoryID, nil, aInfo)
                maxMembers = aInfo.maxNumPlayers or ((catKind == "RAIDS") and 40 or 5)
                minActLvl, maxActLvl = self:ResolveActivityLevelRange(aInfo, nm, catKind)
            end
        end
    end

    local customTitle = rawTitleStr
    local actDisplay = ""
    if #actNames == 1 then
        actDisplay = actNames[1]
    elseif #actNames >= 2 then
        actDisplay = actNames[1] .. " (+" .. tostring(#actNames - 1) .. ")"
    end
    if actDisplay == "" then
        actDisplay = customTitle
    end
    if not minActLvl and actDisplay ~= "" then
        minActLvl, maxActLvl = self:ResolveActivityLevelRange(nil, actDisplay, catKind)
    end

    local comment = rawCommentStr
    if customTitle ~= "" and customTitle ~= actDisplay and customTitle:lower() ~= actDisplay:lower() then
        comment = (comment ~= "") and (customTitle .. " - " .. comment) or customTitle
    end

    local numMembers = Safe.Number(info.numMembers) or 0
    local filledT, filledH, filledD, filledNoRole = 0, 0, 0, 0
    local needT, needH, needD
    local mc = (C_LFGList.GetSearchResultMemberCounts) and Safe.Call(C_LFGList.GetSearchResultMemberCounts, resId) or nil
    if type(mc) == "table" then
        filledT = Safe.Number(mc.TANK) or 0
        filledH = Safe.Number(mc.HEALER) or 0
        filledD = Safe.Number(mc.DAMAGER) or 0
        filledNoRole = Safe.Number(mc.NOROLE) or 0
        local effectiveCap = (maxMembers and maxMembers > 0) and maxMembers or ((catKind == "RAIDS") and 40 or 5)
        local openSlots = math.max(0, effectiveCap - numMembers)
        if openSlots <= 0 then
            needT, needH, needD = 0, 0, 0
        elseif effectiveCap <= 5 then
            if (filledT + filledH + filledD) > 0 or filledNoRole == 0 then
                needT = math.min(openSlots, math.max(0, 1 - filledT))
                openSlots = openSlots - needT
                needH = math.min(openSlots, math.max(0, 1 - filledH))
                openSlots = openSlots - needH
                needD = math.min(openSlots, math.max(0, 3 - filledD))
            elseif filledNoRole > 0 then
                -- Classic/Forever parties without strict LFG role tags: keep open slots matchable by Tank, Healer, or DPS without hiding near-full 4/5 runs
                needT = math.min(openSlots, 1)
                needH = math.min(openSlots, 1)
                needD = math.min(openSlots, 3)
            end
        else
            -- 10-man (UBRS), 20-man (ZG/AQ20), 40-man (MC/BWL/AQ40/Naxx)
            local wantT = (effectiveCap <= 10) and 2 or ((effectiveCap <= 20) and 2 or 3)
            local wantH = (effectiveCap <= 10) and 2 or ((effectiveCap <= 20) and 4 or 8)
            if (filledT + filledH + filledD) > 0 or filledNoRole == 0 then
                needT = math.min(openSlots, math.max(0, wantT - filledT))
                needH = math.min(openSlots, math.max(0, wantH - filledH))
                needD = openSlots
            else
                needT = math.min(openSlots, wantT)
                needH = math.min(openSlots, wantH)
                needD = openSlots
            end
        end
    end

    local generalPlaystyle = Safe.Number(info.generalPlaystyle)
    local psKey, psLabel = nil, nil
    if generalPlaystyle and ns.LFG and ns.LFG.ResolvePlaystyle then
        psKey, psLabel = ns.LFG:ResolvePlaystyle(generalPlaystyle)
    end
    local partyGuidStr = Safe.String(info.partyGUID)
    local ageSec = Safe.Number(info.age) or 0
    local reqIlvl = Safe.Number(info.requiredItemLevel) or 0
    local isNewPlayer = (Safe.Value(info.newPlayerFriendly) == true)
    local voiceStr = Safe.String(info.voiceChat) or ""

    local scanSig = ("%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s"):format(
        tostring(resId),
        leaderDisp,
        numMembers,
        filledT,
        filledH,
        filledD,
        filledNoRole,
        generalPlaystyle or 0,
        reqIlvl,
        isNewPlayer and 1 or 0,
        Safe.Number(info.numGuildMates) or 0,
        Safe.Number(info.numBNetFriends) or 0,
        Safe.Number(info.numCharFriends) or 0,
        voiceStr,
        actDisplay,
        comment
    )
    local fallbackKey = "official_" .. tostring(resId)
    local prevRec = self.officialLfgCache[leaderLk]
    if not prevRec and type(byResRec) == "table" and (byResRec.lookupKey == leaderLk or byResRec.lookupKey == fallbackKey) then
        prevRec = byResRec
    end
    local unknownRetrySec = (numRawMembers > 5) and 45 or 20
    if (not forceInspect) and type(prevRec) == "table" and prevRec._scanSig == scanSig
        and (
            ((now - (prevRec.updatedAt or 0)) < 120 and prevRec.isUnknownLeader ~= true and prevRec.displayName ~= L["Official LFG"])
            or ((now - (prevRec.updatedAt or 0)) < unknownRetrySec)
        )
    then
        prevRec.updatedAt = now
        prevRec.age = ageSec
        if (not prevRec._hadServerAge) and ageSec > 0 then
            prevRec.listedAt = now - ageSec
            prevRec._hadServerAge = true
        end
        if searchOrder then prevRec.searchOrder = searchOrder end
        if freshKeys then freshKeys[leaderLk] = true end
        return false
    end

    if leaderLk == fallbackKey then
        local existingRec = byResRec
        if (not existingRec) and not byResMap then
            for _, candRec in pairs(self.officialLfgCache) do
                if type(candRec) == "table" and candRec._resId == resId then
                    existingRec = candRec
                    break
                end
            end
        end
        if (not forceInspect) and type(existingRec) == "table" and existingRec._resId == resId and existingRec._scanSig == scanSig
            and (
                ((now - (existingRec.updatedAt or 0)) < 120 and existingRec.isUnknownLeader ~= true and existingRec.displayName ~= L["Official LFG"])
                or ((now - (existingRec.updatedAt or 0)) < unknownRetrySec)
            )
        then
            existingRec.updatedAt = now
            existingRec.age = ageSec
            if (not existingRec._hadServerAge) and ageSec > 0 then
                existingRec.listedAt = now - ageSec
                existingRec._hadServerAge = true
            end
            if searchOrder then existingRec.searchOrder = searchOrder end
            if freshKeys and existingRec.lookupKey then freshKeys[existingRec.lookupKey] = true end
            return false
        end
    end
    local mbrMeta = InspectOfficialGroupMembers(self, resId, info, leaderLk, leaderDisp, prevRec, preLeaderInfo, preSlots, preSlotCount)
    if (not leaderRaw or leaderRaw == "" or not leaderDisp or leaderDisp == "" or leaderDisp == L["Official LFG"] or leaderLk == fallbackKey)
        and not isSelfLeader and type(mbrMeta.promotedLeaderName) == "string" and mbrMeta.promotedLeaderName ~= ""
    then
        local promotedName = mbrMeta.promotedLeaderName
        if promotedName and Compat.ParseCharacterFields then
            local pLk, _, pDisp = Compat.ParseCharacterFields(promotedName)
            if pLk and pDisp and pDisp ~= "" and pDisp ~= L["Official LFG"] then
                leaderRaw = promotedName
                leaderLk = pLk
                leaderDisp = pDisp
                rawSecretLeader = nil
                scanSig = ("%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s"):format(
                    tostring(resId),
                    leaderDisp,
                    numMembers,
                    filledT,
                    filledH,
                    filledD,
                    filledNoRole,
                    generalPlaystyle or 0,
                    reqIlvl,
                    isNewPlayer and 1 or 0,
                    Safe.Number(info.numGuildMates) or 0,
                    Safe.Number(info.numBNetFriends) or 0,
                    Safe.Number(info.numCharFriends) or 0,
                    voiceStr,
                    actDisplay,
                    comment
                )
            end
        end
    end

    local leaderLvl = (mbrMeta.leaderLvl and mbrMeta.leaderLvl > 0) and mbrMeta.leaderLvl or (Safe.Number(info.leaderLevel) or 0)
    local isClan, isAllied, isFriend, isWatchlist, resolvedGuild
    if isSelfLeader then
        isClan, isAllied, isFriend, isWatchlist = false, false, false, false
        resolvedGuild = Store and Store.guildInfo and Store.guildInfo.name
    else
        isClan, isAllied, isFriend, isWatchlist, resolvedGuild = self:GetPlayerRelationshipFlags(leaderLk, leaderDisp)
    end

    local entryMode = (numMembers == 1) and "LFG" or "LFM"
    if entryMode == "LFG" then
        needT, needH, needD = nil, nil, nil
        if not mbrMeta.soloRoles and type(mc) == "table" then
            local lt = Safe.Value(mc.LEADER_ROLE_TANK) == true
            local lh = Safe.Value(mc.LEADER_ROLE_HEALER) == true
            local ld = Safe.Value(mc.LEADER_ROLE_DAMAGER) == true
            if lt or lh or ld then
                local sr = (type(prevRec) == "table" and type(prevRec.soloRoles) == "table") and prevRec.soloRoles or {}
                sr.TANK, sr.HEALER, sr.DPS = lt, lh, ld
                mbrMeta.soloRoles = sr
            end
        end
    end
    local entryRole = "ANY"
    if entryMode == "LFG" and mbrMeta.soloRoles then
        local sr = mbrMeta.soloRoles
        local srCount = (sr.TANK and 1 or 0) + (sr.HEALER and 1 or 0) + (sr.DPS and 1 or 0)
        if srCount == 1 then
            if sr.TANK then entryRole = "TANK"
            elseif sr.HEALER then entryRole = "HEALER"
            elseif sr.DPS then entryRole = "DPS" end
        end
    end

    local derivedListedAt = (ageSec > 0) and (now - ageSec) or now
    local nextListedAt = derivedListedAt
    if type(prevRec) == "table" and (prevRec.listedAt or 0) > 0 then
        if (not prevRec._hadServerAge) and ageSec > 0 then
            nextListedAt = derivedListedAt
        elseif (prevRec._resId ~= resId or (prevRec.age or 0) > 45) and ageSec > 0 and ageSec < 15 then
            nextListedAt = derivedListedAt
        else
            nextListedAt = prevRec.listedAt
        end
    end

    local rec = (type(prevRec) == "table") and prevRec or {}
    rec._resId = resId
    rec._scanSig = scanSig
    rec._rawTitle = rawTitleStr
    rec._rawComment = rawCommentStr
    rec.lookupKey = leaderLk
    rec.displayName = leaderDisp
    rec.secretLeaderName = rawSecretLeader
    rec.isUnknownLeader = (not leaderRaw or leaderRaw == "")
    rec.voiceChat = (voiceStr ~= "") and voiceStr or nil
    rec.guild = resolvedGuild
    rec.classFile = mbrMeta.leaderClass
    rec.level = leaderLvl > 0 and leaderLvl or nil
    rec.area = mbrMeta.areaName or ""
    rec.partyGUID = partyGuidStr
    rec.age = ageSec
    rec.listedAt = nextListedAt
    rec._hadServerAge = (ageSec > 0)
    rec.generalPlaystyle = generalPlaystyle
    rec.playstyleKey = psKey
    rec.playstyleLabel = psLabel
    rec.memberClassSet = mbrMeta.memberClassSet
    rec.memberClasses = mbrMeta.memberClasses
    rec.mode = entryMode
    rec.role = entryRole
    rec.soloRoles = mbrMeta.soloRoles
    rec.newPlayerFriendly = isNewPlayer
    rec.filledT = filledT
    rec.filledH = filledH
    rec.filledD = filledD
    rec.filledNoRole = filledNoRole
    rec.needT = needT
    rec.needH = needH
    rec.needD = needD
    rec.numMembers = numMembers > 0 and numMembers or nil
    rec.maxMembers = maxMembers
    local recActIds = (type(rec.activityIds) == "table") and rec.activityIds or {}
    wipe(recActIds)
    for ai = 1, #actIdsList do
        recActIds[ai] = actIdsList[ai]
    end
    rec.activity = actDisplay ~= "" and actDisplay or L["Official LFG"]
    rec.activityAllNames = (#actNames > 0) and table.concat(actNames, ", ") or actDisplay
    rec.activityIds = recActIds
    rec.categoryKind = catKind
    rec.minActLvl = minActLvl
    rec.maxActLvl = maxActLvl
    rec.note = comment
    rec.ilvl = reqIlvl
    rec.isDungeon = (catKind == "DUNGEONS")
    rec.isOfficial = true
    rec.searchOrder = searchOrder or rec.searchOrder or nil
    rec.numGuildMates = mbrMeta.numGuildMates
    rec.numBNetFriends = mbrMeta.numBNetFriends
    rec.numCharFriends = mbrMeta.numCharFriends
    rec.hasGuildMember = isClan or mbrMeta.hasGuildMember
    rec.hasAlliedMember = isAllied or mbrMeta.hasAlliedMember
    rec.hasFriendMember = isFriend or mbrMeta.hasFriendMember
    rec.hasWatchlistMember = isWatchlist or mbrMeta.hasWatchlistMember
    rec.hasGoodPartnerMember = mbrMeta.hasGoodPartnerMember
    rec.hasAvoidMember = mbrMeta.hasAvoidMember
    rec.hasEnemyGuildMember = mbrMeta.hasEnemyGuildMember
    rec.hasAddonMember = mbrMeta.hasAddonMember
    rec.guildMemberNames = mbrMeta.guildMemberNames
    rec.alliedMemberNames = mbrMeta.alliedMemberNames
    rec.friendMemberNames = mbrMeta.friendMemberNames
    rec.watchlistMemberNames = mbrMeta.watchlistMemberNames
    rec.goodPartnerNames = mbrMeta.goodPartnerNames
    rec.avoidSignupNames = mbrMeta.avoidSignupNames
    rec.enemyGuildNames = mbrMeta.enemyGuildNames
    rec.members = nil
    rec.memberSearchText = mbrMeta.memberSearchText
    rec.updatedAt = now
    if type(byResRec) == "table" and byResRec ~= rec and byResRec.lookupKey and self.officialLfgCache[byResRec.lookupKey] == byResRec then
        self.officialLfgCache[byResRec.lookupKey] = nil
    end
    if leaderLk ~= fallbackKey and self.officialLfgCache[fallbackKey] ~= nil then
        self.officialLfgCache[fallbackKey] = nil
    end
    self.officialLfgCache[leaderLk] = rec
    self._officialByResId = self._officialByResId or {}
    self._officialByResId[resId] = rec
    NoteCachedLfgPlayerInfo(self, leaderDisp, leaderLk, leaderLvl, mbrMeta.leaderClass, mbrMeta.areaName, resolvedGuild, now)
    if freshKeys then freshKeys[leaderLk] = true end
    local notifiedClan = false
    if (not isSelfLeader) and (rec.hasGuildMember or rec.hasAlliedMember or rec.hasFriendMember or rec.hasWatchlistMember) then
        local summary = ("%s%s"):format(rec.activity, (comment ~= "" and (" - " .. comment) or ""))
        notifiedClan = self:MaybeNotifyClanLFG(leaderLk, leaderDisp, nil, summary, rec.activity, rec.isDungeon, "OFFICIAL_LFG", leaderLvl) == true
    end
    if not isSelfLeader then
        self:MaybeTriggerLfgWatcher(rec, "OFFICIAL_LFG")
    end
    return true
end

function Clan:GetCachedLfgPlayerInfo(lookupKey, displayName)
    local lk = (type(lookupKey) == "string" and lookupKey ~= "") and lookupKey or nil
    if (not lk) and type(displayName) == "string" and displayName ~= "" and Compat.ParseCharacterFields then
        lk = Compat.ParseCharacterFields(displayName)
    end
    if not lk or lk == "" then return nil end

    local nowTs = time()
    local map = self.lfgPlayerInfoByLookup
    local cached = map and map[lk]
    if type(cached) == "table" and ((not cached.updatedAt) or (nowTs - cached.updatedAt) <= 3600) then
        return cached
    end

    if type(self.officialLfgCache) == "table" then
        local directRec = self.officialLfgCache[lk]
        if type(directRec) == "table" and ((directRec.level and directRec.level > 0) or directRec.classFile or (directRec.area and directRec.area ~= "")) then
            NoteCachedLfgPlayerInfo(self, directRec.displayName or displayName, lk, directRec.level, directRec.classFile, directRec.area, directRec.guild, directRec.updatedAt or nowTs)
            return self.lfgPlayerInfoByLookup and self.lfgPlayerInfoByLookup[lk] or directRec
        end
    end

    if type(self.externalLFG) == "table" and type(self.externalLFG[lk]) == "table" then
        local ext = self.externalLFG[lk]
        if ext.displayName or ext.guild or ext.classFile then
            NoteCachedLfgPlayerInfo(self, ext.displayName, lk, ext.level, ext.classFile, ext.area, ext.guild, ext.updatedAt or nowTs)
            return self.lfgPlayerInfoByLookup and self.lfgPlayerInfoByLookup[lk]
        end
    end

    -- Read-only passive leader peek into already-fetched C_LFGList results in client memory (never invokes Search()).
    local monoNow = GetTime and GetTime() or 0
    if C_LFGList and (C_LFGList.GetSearchResults or C_LFGList.GetFilteredSearchResults) and C_LFGList.GetSearchResultInfo
        and (monoNow - (self._lastPassiveLfgPeekAt or 0)) >= 15.0
    then
        self._lastPassiveLfgPeekAt = monoNow
        local r1, r2
        if C_LFGList.GetSearchResults then
            r1, r2 = Safe.Call(C_LFGList.GetSearchResults)
        end
        local results = (type(r2) == "table" and r2) or (type(r1) == "table" and r1)
        if (type(results) ~= "table" or #results == 0) and C_LFGList.GetFilteredSearchResults then
            r1, r2 = Safe.Call(C_LFGList.GetFilteredSearchResults)
            results = (type(r2) == "table" and r2) or (type(r1) == "table" and r1)
        end
        if type(results) == "table" and #results > 0 then
            for i = 1, math.min(#results, 40) do
                local resId = results[i]
                local info = resId and Safe.Call(C_LFGList.GetSearchResultInfo, resId)
                if type(info) == "table" and Safe.Value(info.isDelisted) ~= true then
                    local lName = CleanOfficialLeaderCandidate(info.leaderName)
                    local lInfo = C_LFGList.GetSearchResultLeaderInfo and Safe.Call(C_LFGList.GetSearchResultLeaderInfo, resId) or nil
                    if (not lName or lName == "") and lInfo ~= nil then
                        if type(lInfo) == "table" and (not Safe.IsSecret or not Safe.IsSecret(lInfo)) then
                            lName = PickOfficialNameFromTable(lInfo, nil)
                        else
                            lName = CleanOfficialLeaderCandidate(lInfo)
                        end
                    end
                    local lLk = nil
                    if lName and Compat.ParseCharacterFields then
                        lLk = Compat.ParseCharacterFields(lName)
                    end
                    if lName and lLk then
                        local lLvl = (Safe.Number(info.leaderLevel) or 0)
                        if lLvl <= 0 and type(lInfo) == "table" then
                            lLvl = Safe.Number(lInfo.level) or 0
                        end
                        local lCls = type(lInfo) == "table" and Safe.String(lInfo.classFilename) or nil
                        local lArea = type(lInfo) == "table" and Safe.String(lInfo.areaName) or nil
                        NoteCachedLfgPlayerInfo(self, lName, lLk, lLvl, lCls, lArea, nil, nowTs)
                    end
                end
            end
        end
        return self.lfgPlayerInfoByLookup and self.lfgPlayerInfoByLookup[lk] or nil
    end
    return nil
end

local function FinalizeOfficialScanResults(self, skipPruningEmpty, resultCount, now, scannedKind, freshKeys, didChange)
    if (not skipPruningEmpty) and resultCount > 0 then
        local scopedSet = (self._lastOfficialSearchScoped and type(self._lastOfficialSearchActivitySet) == "table") and self._lastOfficialSearchActivitySet or nil
        local byRes = self._officialByResId
        for k, oldRec in pairs(self.officialLfgCache) do
            if not freshKeys[k] then
                if (now - (oldRec and oldRec.updatedAt or 0)) > 180 then
                    self.officialLfgCache[k] = nil
                    if byRes and oldRec and oldRec._resId and byRes[oldRec._resId] == oldRec then
                        byRes[oldRec._resId] = nil
                    end
                    didChange = true
                elseif scopedSet then
                    local overlaps = false
                    if type(oldRec and oldRec.activityIds) == "table" then
                        for _, aid in ipairs(oldRec.activityIds) do
                            if scopedSet[aid] then
                                overlaps = true
                                break
                            end
                        end
                    end
                    if overlaps then
                        self.officialLfgCache[k] = nil
                        if byRes and oldRec and oldRec._resId and byRes[oldRec._resId] == oldRec then
                            byRes[oldRec._resId] = nil
                        end
                        didChange = true
                    end
                elseif (scannedKind and oldRec and oldRec.categoryKind == scannedKind) or (not scannedKind) then
                    self.officialLfgCache[k] = nil
                    if byRes and oldRec and oldRec._resId and byRes[oldRec._resId] == oldRec then
                        byRes[oldRec._resId] = nil
                    end
                    didChange = true
                end
            end
        end
    else
        PruneAndBoundByTimestamp(self.officialLfgCache, 120, 240, now)
        if type(self._officialByResId) == "table" then
            for rid, cached in pairs(self._officialByResId) do
                if type(cached) ~= "table" or self.officialLfgCache[cached.lookupKey] ~= cached then
                    self._officialByResId[rid] = nil
                end
            end
        end
    end
    if didChange then
        self:InvalidateLfgListCache()
    end
    if didChange or not skipPruningEmpty then
        QueueClanEmit(self._allSweepQueue and 0.32 or 0.2)
    end
    if self._pendingSweepAfterScan and not self._officialChunkScanActive then
        self._pendingSweepAfterScan = false
        if self.AdvanceOfficialAllSweep then
            self:AdvanceOfficialAllSweep()
        end
    end
end

function Clan:ScanOfficialLfgResults(skipPruningEmpty, specificResIds)
    if not IsGlobalLfgListenerActive() then
        return
    end
    if not (C_LFGList and (C_LFGList.GetFilteredSearchResults or C_LFGList.GetSearchResults) and C_LFGList.GetSearchResultInfo) then
        return
    end

    self.officialLfgCache = self.officialLfgCache or {}
    local now = time()
    local monoNow = GetTime and GetTime() or 0
    local uiVisible = IsClanOrLFGVisible()
    local scannedKind = self._lastOfficialSearchKind
    local hasActiveSelf = C_LFGList.HasActiveEntryInfo and (Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
    local didChange = false

    if type(specificResIds) == "table" and next(specificResIds) ~= nil then
        local byRes = self._officialByResId
        for resId in pairs(specificResIds) do
            local prev = byRes and byRes[resId]
            local needForce = (type(prev) == "table" and (prev.isUnknownLeader == true or prev.displayName == L["Official LFG"]) and (now - (prev.updatedAt or 0)) >= 20) == true
            if ScanSingleOfficialSearchResult(self, resId, nil, now, scannedKind, hasActiveSelf, nil, needForce) then
                didChange = true
            end
        end
        if didChange or (monoNow - (self._lastOfficialPruneAt or 0)) >= 15.0 then
            self._lastOfficialPruneAt = monoNow
            PruneAndBoundByTimestamp(self.officialLfgCache, 120, 240, now)
            if type(byRes) == "table" then
                for rid, cached in pairs(byRes) do
                    if type(cached) ~= "table" or self.officialLfgCache[cached.lookupKey] ~= cached then
                        byRes[rid] = nil
                    end
                end
            end
        end
        if didChange then
            self:InvalidateLfgListCache()
            QueueClanEmit(0.45)
        end
        return
    end

    if skipPruningEmpty and self._officialChunkScanActive then
        return
    end
    if skipPruningEmpty and (monoNow - (self._lastOfficialFullScanAt or 0)) < (uiVisible and 3.0 or 5.0) then
        return
    end
    self._lastOfficialFullScanAt = monoNow

    local r1, r2
    if C_LFGList.GetSearchResults then
        r1, r2 = Safe.Call(C_LFGList.GetSearchResults)
    end
    local results = (type(r2) == "table" and r2) or (type(r1) == "table" and r1)
    if (type(results) ~= "table" or #results == 0) and C_LFGList.GetFilteredSearchResults then
        r1, r2 = Safe.Call(C_LFGList.GetFilteredSearchResults)
        results = (type(r2) == "table" and r2) or (type(r1) == "table" and r1)
    end
    if not skipPruningEmpty then
        self._officialSearchPendingUntil = 0
    end
    if type(results) ~= "table" then
        if not skipPruningEmpty then
            QueueClanEmit(0.15)
        end
        return
    end
    local freshKeys = self._officialFreshKeysScratch
    if not freshKeys then
        freshKeys = {}
        self._officialFreshKeysScratch = freshKeys
    else
        wipe(freshKeys)
    end
    self._officialScanToken = (self._officialScanToken or 0) + 1
    local myToken = self._officialScanToken
    self._officialChunkScanActive = false

    local limit = math.min(#results, 120)
    self._lastOfficialScanCount = limit
    local firstChunkEnd = (C_Timer and C_Timer.After and limit > 24) and 24 or limit
    for i = 1, firstChunkEnd do
        local resId = results[i]
        if resId and ScanSingleOfficialSearchResult(self, resId, i, now, scannedKind, hasActiveSelf, freshKeys) then
            didChange = true
        end
    end

    if firstChunkEnd >= limit then
        FinalizeOfficialScanResults(self, skipPruningEmpty, limit, now, scannedKind, freshKeys, didChange)
        return
    end

    local queueIds = self._officialScanQueueResults
    if not queueIds then
        queueIds = {}
        self._officialScanQueueResults = queueIds
    else
        wipe(queueIds)
    end
    for i = firstChunkEnd + 1, limit do
        queueIds[i] = results[i]
    end
    self._officialChunkScanActive = true
    local nextIdx = firstChunkEnd + 1
    local function StepChunk()
        if Clan._officialScanToken ~= myToken or not IsGlobalLfgListenerActive() then
            if Clan._officialScanToken == myToken then
                Clan._officialChunkScanActive = false
                if didChange then
                    Clan:InvalidateLfgListCache()
                end
            end
            return
        end
        local batchEnd = math.min(limit, nextIdx + 19)
        for i = nextIdx, batchEnd do
            local resId = queueIds[i]
            if resId and ScanSingleOfficialSearchResult(Clan, resId, i, now, scannedKind, hasActiveSelf, freshKeys) then
                didChange = true
            end
        end
        nextIdx = batchEnd + 1
        if nextIdx <= limit then
            C_Timer.After(0.02, StepChunk)
        else
            Clan._officialChunkScanActive = false
            FinalizeOfficialScanResults(Clan, skipPruningEmpty, limit, now, scannedKind, freshKeys, didChange)
        end
    end
    C_Timer.After(0.02, StepChunk)
end

local function MapPlaystyleToOfficialEnums(styleId)
    if not styleId or styleId == "NONE" then
        return nil, nil
    end
    local gpEnum = _G.Enum and _G.Enum.LFGEntryGeneralPlaystyle
    local pEnum = _G.Enum and _G.Enum.LFGEntryPlaystyle
    local genVal, pVal = nil, nil
    if gpEnum then
        if styleId == "NORMAL" then
            genVal = gpEnum.FunRelaxed
        elseif styleId == "FAST" then
            genVal = gpEnum.Expert
        elseif styleId == "FULL" then
            genVal = gpEnum.FunSerious
        end
    end
    if pEnum then
        if styleId == "NORMAL" then
            pVal = pEnum.Standard
        elseif styleId == "FAST" then
            pVal = pEnum.Hardcore
        elseif styleId == "FULL" then
            pVal = pEnum.Casual
        end
    end
    return genVal, pVal
end

function Clan:PublishOfficialLfgListing(opts)
    if type(opts) ~= "table" or opts.isHardwareEvent ~= true then
        return false, "no_hardware_event"
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        return false, "combat"
    end
    if Compat.IsInGroup and Compat.IsInGroup() and Compat.CanManageGroupListing and not Compat.CanManageGroupListing() then
        return false, "not_leader"
    end
    if not (C_LFGList and C_LFGList.CreateListing) then
        return false, "no_api"
    end

    local resolvedIds = {}
    if type(opts.activityIds) == "table" and #opts.activityIds > 0 then
        local seen = {}
        local maxCap = (Constants and Constants.LFGConstsExposed and Constants.LFGConstsExposed.GROUP_FINDER_MAX_ACTIVITY_CAPACITY) or 16
        for i = 1, #opts.activityIds do
            local nid = Safe.Number(opts.activityIds[i])
            if nid and nid > 0 and not seen[nid] and #resolvedIds < maxCap then
                seen[nid] = true
                resolvedIds[#resolvedIds + 1] = nid
            end
        end
    end
    if #resolvedIds == 0 and self.ResolveOfficialActivityIds then
        resolvedIds = self:ResolveOfficialActivityIds(opts.catKind, opts.selectedItems)
    end
    if #resolvedIds == 0 then
        return false, "no_activity_ids"
    end

    if not (Compat.IsInGroup and Compat.IsInGroup()) and C_LFGListRoles and C_LFGListRoles.SetRoles and type(opts.roles) == "table" then
        pcall(C_LFGListRoles.SetRoles, {
            tank = opts.roles.TANK == true,
            healer = opts.roles.HEALER == true,
            dps = opts.roles.DPS == true,
        })
    end

    local newPlayerFriendly = (opts.newPlayerFriendly == true)
    local createData = {
        activityIDs = resolvedIds,
        newPlayerFriendly = newPlayerFriendly,
    }
    local genPlaystyle, legacyPlaystyle = MapPlaystyleToOfficialEnums(opts.playstyle)
    if genPlaystyle ~= nil then
        createData.generalPlaystyle = genPlaystyle
    end
    if legacyPlaystyle ~= nil then
        createData.playstyle = legacyPlaystyle
    end

    local hasActive = C_LFGList.HasActiveEntryInfo and (Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
    local apiFn = (hasActive and C_LFGList.UpdateListing) or C_LFGList.CreateListing
    if not apiFn then
        return false, "no_api"
    end

    self._lastAddonOfficialPublishAt = GetTime and GetTime() or 0
    self._lastAddonOfficialActivityIds = resolvedIds

    local ok, res = pcall(apiFn, createData)
    if (not ok or res == false) and (genPlaystyle ~= nil or legacyPlaystyle ~= nil) then
        ok, res = pcall(apiFn, {
            activityIDs = resolvedIds,
            newPlayerFriendly = newPlayerFriendly,
        })
    end

    local activeNow = C_LFGList.HasActiveEntryInfo and (Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
    if (ok and res ~= false) or activeNow then
        self._officialLfgActive = true
        local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
        local myName = (resolvedSelf and resolvedSelf.fullName) or Safe.String(Safe.Call(UnitName, "player"))
        local myParsed = myName and Compat.ParseCharacterName and Compat.ParseCharacterName(myName)
        if myParsed then
            local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
            local existing = bucket and bucket.lfg and bucket.lfg[myParsed.lookupKey]
            if type(existing) == "table" then
                existing.isOfficial = true
                existing.activityIds = resolvedIds
                existing.newPlayerFriendly = newPlayerFriendly
            end
        end
        QueueClanEmit(0.2)
        return true, hasActive and "updated" or "created", resolvedIds
    end
    return false, "rejected"
end

function Clan:OpenOfficialLfgForGuild(preferredSyncMode, rolesToSync)
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        ns:Print(L["Looking for Group (I)"] .. ": " .. L["Unavailable during combat."])
        return false
    end
    if Compat.IsInGroup and Compat.IsInGroup() and ((Compat.CanManageGroupListing and not Compat.CanManageGroupListing()) or (Compat.IsGroupLeader and not Compat.IsGroupLeader())) then
        ns:Print("%s", L["Only the party leader can list the group in Blizzard's Group Finder; your Guild & Allies broadcast was sent."])
        return false
    end
    if (preferredSyncMode == "GUILD_ALLIES" or preferredSyncMode == "GUILD_ONLY" or preferredSyncMode == "OFF") and ns.db and ns.db.settings then
        ns.db.settings.officialLfgSyncMode = preferredSyncMode
    end
    if not (Compat.IsInGroup and Compat.IsInGroup()) and type(rolesToSync) == "table" and C_LFGListRoles and C_LFGListRoles.SetRoles then
        pcall(C_LFGListRoles.SetRoles, {
            tank = rolesToSync.TANK == true,
            healer = rolesToSync.HEALER == true,
            dps = rolesToSync.DPS == true,
        })
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.SwitchToOfficialListingTab then
        return ns.LFGFrameTab:SwitchToOfficialListingTab(preferredSyncMode)
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.HideSubPanel then
        ns.LFGFrameTab:HideSubPanel(false)
    end
    local listingTab = (_G.LFGParentFrame and _G.LFGParentFrame.ListingTab) or _G.LFGParentFrameTab1
    if listingTab and listingTab.Click then
        pcall(listingTab.Click, listingTab)
    elseif _G.LFGListingFrame and _G.LFGListingFrame.Show then
        pcall(_G.LFGListingFrame.Show, _G.LFGListingFrame)
    end
    return true
end

function Clan:OpenGuildChatLFG(mode, role, activity, keyLvl, note)
    local cleanAct = Compat.CleanPayloadField(activity or "", 40)
    local cleanNote = Compat.CleanPayloadField(note or "", 44)
    local prefix = (mode == "LFM") and "LFM" or "LFG"
    local draft = ("/g [%s] %s%s%s%s"):format(
        prefix,
        (role and role ~= "" and role ~= "ANY") and (role .. " - ") or "",
        (tonumber(keyLvl) or 0) > 0 and ("+" .. tonumber(keyLvl) .. " ") or "",
        cleanAct ~= "" and cleanAct or "Dungeon",
        cleanNote ~= "" and (" (" .. cleanNote .. ")") or ""
    )
    if ChatFrameUtil and ChatFrameUtil.OpenChat then
        pcall(ChatFrameUtil.OpenChat, draft)
        return true
    elseif ChatFrame_OpenChat then
        pcall(ChatFrame_OpenChat, draft)
        return true
    end
    return false
end

function Clan:ShareQueueOrEventToClanLFG()
    local sum = self:GetPlayerGameSummary()
    local role = sum.role or "DPS"
    if sum.premadeTitle and sum.premadeTitle ~= "" then
        return self:PostLFG("LFM", role, sum.premadeTitle, sum.keystoneLevel or 0, L["Active Premade Group"])
    elseif (sum.keystoneLevel or 0) > 0 and sum.keystoneName then
        return self:PostLFG("LFM", role, sum.keystoneName, sum.keystoneLevel, L["My Keystone"])
    elseif sum.lfgQueued then
        return self:PostLFG("LFG", role, L["Dungeon Finder Queue"], 0, L["Queued in LFD"])
    elseif sum.inInstance and sum.instanceName then
        return self:PostLFG("LFG", role, sum.instanceName, 0, L["Inside Instance"])
    end
    return self:PostLFG("LFG", role, L["Random Heroic Dungeon"], 0, "")
end

local function ApplyMatchedSocialRowFlags(row, cleanGuid, key, isClan, isFriend, resolvedGuild)
    if type(row) ~= "table" then return isClan, isFriend, resolvedGuild, false end
    local matched = (cleanGuid and row.guid and row.guid == cleanGuid)
        or (not (cleanGuid and row.guid and row.guid ~= cleanGuid) and key and row.lookupKey and row.lookupKey == key)
    if not matched then return isClan, isFriend, resolvedGuild, false end
    if row.sources and row.sources.guild == true then
        isClan = true
    end
    if row.sources and (row.sources.friend == true or row.sources.bnet == true) then
        isFriend = true
    end
    if (not resolvedGuild or resolvedGuild == "") and row.guild and row.guild ~= "" then
        resolvedGuild = row.guild
    end
    return isClan, isFriend, resolvedGuild, true
end

function Clan:GetPlayerRelationshipFlags(lookupKey, rawName, guid, rawGuild)
    local key = lookupKey
    local firstName = rawName
    local hasSurname = false
    if rawName and rawName ~= "" then
        if Compat.ParseCharacterFields then
            local pLk, pFirst, _, pSurname = Compat.ParseCharacterFields(rawName)
            if (not key or key == "") and pLk then
                key = pLk
            end
            if pFirst and pFirst ~= "" then
                firstName = pFirst
            end
            hasSurname = (pSurname ~= nil)
        elseif Compat.ParseCharacterName then
            local parsed = Compat.ParseCharacterName(rawName)
            if parsed then
                if (not key or key == "") and parsed.lookupKey then
                    key = parsed.lookupKey
                end
                if parsed.firstName and parsed.firstName ~= "" then
                    firstName = parsed.firstName
                end
                hasSurname = (parsed.surname ~= nil)
            end
        end
    end
    local cleanGuid = Safe.String(guid)
    local isClan, isAllied, isFriend, isWatchlist = false, false, false, false
    local resolvedGuild = (type(rawGuild) == "string" and rawGuild ~= "") and rawGuild or nil

    local myGuildName = (Store.guildInfo and Store.guildInfo.name) or ""
    if myGuildName == "" and IsInGuild and IsInGuild() then
        myGuildName = Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
    end
    local myNormGuild = ""
    if myGuildName ~= "" then
        if self._cachedMyGuildRaw ~= myGuildName then
            self._cachedMyGuildRaw = myGuildName
            self._cachedMyNormGuild = NormalizeGuildKey(myGuildName)
        end
        myNormGuild = self._cachedMyNormGuild or ""
    end

    if Compat.IsGuildMember and Compat.IsGuildMember(firstName, cleanGuid, rawName) then
        isClan = true
    end

    if Store.socialByGuid or Store.socialByLookup then
        local gRow = cleanGuid and Store.socialByGuid and Store.socialByGuid[cleanGuid]
        local matched
        isClan, isFriend, resolvedGuild, matched = ApplyMatchedSocialRowFlags(gRow, cleanGuid, key, isClan, isFriend, resolvedGuild)
        if not matched and key and Store.socialByLookup then
            isClan, isFriend, resolvedGuild = ApplyMatchedSocialRowFlags(Store.socialByLookup[key], cleanGuid, key, isClan, isFriend, resolvedGuild)
        end
    elseif type(Store.social) == "table" then
        for _, row in pairs(Store.social) do
            local matched
            isClan, isFriend, resolvedGuild, matched = ApplyMatchedSocialRowFlags(row, cleanGuid, key, isClan, isFriend, resolvedGuild)
            if matched then
                break
            end
        end
    end

    if not isFriend and cleanGuid and C_FriendList and C_FriendList.IsFriend then
        local okF, resF = pcall(C_FriendList.IsFriend, cleanGuid)
        if okF and Safe.Value(resF) == true then
            isFriend = true
        end
    end

    if Store.GetWatchlistTable and key then
        local wl = Store:GetWatchlistTable()
        local firstLower = (type(firstName) == "string" and firstName ~= "") and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(firstName)) or firstName:lower()) or nil
        local wRow = wl and (wl[key] or (not hasSurname and firstLower and wl[firstLower]))
        if type(wRow) == "table" and not (cleanGuid and wRow.guid and wRow.guid ~= cleanGuid) then
            isWatchlist = true
            if (not resolvedGuild or resolvedGuild == "") and wRow.guild and wRow.guild ~= "" then
                resolvedGuild = wRow.guild
            end
        end
    end

    if not resolvedGuild and type(Store.nearby) == "table" and key then
        local nRow = Store.nearby[key]
        if type(nRow) == "table" and not (cleanGuid and nRow.guid and nRow.guid ~= cleanGuid) and nRow.guild and nRow.guild ~= "" then
            resolvedGuild = nRow.guild
        end
    end

    if resolvedGuild and resolvedGuild ~= "" then
        local normG = NormalizeGuildKey(resolvedGuild)
        if myNormGuild ~= "" and normG == myNormGuild then
            isClan = true
        elseif self:IsAlliedGuild(resolvedGuild) then
            isAllied = true
        end
    end

    return isClan, isAllied, isFriend, isWatchlist, resolvedGuild
end

local function MergeOfficialCacheFields(item, off)
    if type(item) ~= "table" or type(off) ~= "table" then return end
    item.isOfficial = true
    item._resId = item._resId or off._resId
    item.listedAt = item.listedAt or off.listedAt
    item.filledT = item.filledT or off.filledT
    item.filledH = item.filledH or off.filledH
    item.filledD = item.filledD or off.filledD
    item.filledNoRole = item.filledNoRole or off.filledNoRole
    item.needT = item.needT or off.needT
    item.needH = item.needH or off.needH
    item.needD = item.needD or off.needD
    item.numMembers = item.numMembers or off.numMembers
    item.maxMembers = item.maxMembers or off.maxMembers
    item.activityIds = item.activityIds or off.activityIds
    item.categoryKind = item.categoryKind or off.categoryKind
    item.newPlayerFriendly = item.newPlayerFriendly or (off.newPlayerFriendly == true)
    item.soloRoles = item.soloRoles or off.soloRoles
    item.classFile = item.classFile or off.classFile
    item.level = item.level or off.level
    item.searchOrder = item.searchOrder or off.searchOrder
    item.numGuildMates = math.max(item.numGuildMates or 0, off.numGuildMates or 0)
    item.numBNetFriends = math.max(item.numBNetFriends or 0, off.numBNetFriends or 0)
    item.numCharFriends = math.max(item.numCharFriends or 0, off.numCharFriends or 0)
    item.hasGuildMember = (item.hasGuildMember == true) or (off.hasGuildMember == true)
    item.hasAlliedMember = (item.hasAlliedMember == true) or (off.hasAlliedMember == true)
    item.hasFriendMember = (item.hasFriendMember == true) or (off.hasFriendMember == true)
    item.hasWatchlistMember = (item.hasWatchlistMember == true) or (off.hasWatchlistMember == true)
    item.hasGoodPartnerMember = (item.hasGoodPartnerMember == true) or (off.hasGoodPartnerMember == true)
    item.hasAvoidMember = (item.hasAvoidMember == true) or (off.hasAvoidMember == true)
    item.hasEnemyGuildMember = (item.hasEnemyGuildMember == true) or (off.hasEnemyGuildMember == true)
    item.hasAddonMember = (item.hasAddonMember == true) or (off.hasAddonMember == true)
    item.guildMemberNames = (item.guildMemberNames and item.guildMemberNames ~= "") and item.guildMemberNames or off.guildMemberNames
    item.alliedMemberNames = (item.alliedMemberNames and item.alliedMemberNames ~= "") and item.alliedMemberNames or off.alliedMemberNames
    item.friendMemberNames = (item.friendMemberNames and item.friendMemberNames ~= "") and item.friendMemberNames or off.friendMemberNames
    item.watchlistMemberNames = (item.watchlistMemberNames and item.watchlistMemberNames ~= "") and item.watchlistMemberNames or off.watchlistMemberNames
    item.goodPartnerNames = (item.goodPartnerNames and item.goodPartnerNames ~= "") and item.goodPartnerNames or off.goodPartnerNames
    item.avoidSignupNames = (item.avoidSignupNames and item.avoidSignupNames ~= "") and item.avoidSignupNames or off.avoidSignupNames
    item.enemyGuildNames = (item.enemyGuildNames and item.enemyGuildNames ~= "") and item.enemyGuildNames or off.enemyGuildNames
    item.members = (item.members and #item.members > 0) and item.members or off.members
    item.memberSearchText = (item.memberSearchText and item.memberSearchText ~= "") and item.memberSearchText or off.memberSearchText
    item.partyGUID = item.partyGUID or off.partyGUID
    item.age = item.age or off.age
    item.generalPlaystyle = item.generalPlaystyle or off.generalPlaystyle
    item.playstyleKey = item.playstyleKey or off.playstyleKey
    item.playstyleLabel = item.playstyleLabel or off.playstyleLabel
    item.memberClassSet = item.memberClassSet or off.memberClassSet
    item.memberClasses = item.memberClasses or off.memberClasses
    if (not item.area or item.area == "") and off.area and off.area ~= "" then
        item.area = off.area
    end
end

local clanSortInGroup = false

local function SortClanLfgComparator(a, b)
    local aSelf, bSelf = (a.isSelf == true), (b.isSelf == true)
    if aSelf ~= bSelf then return aSelf end
    local aOn, bOn = (a.online == true), (b.online == true)
    if aOn ~= bOn then return aOn end
    local aWarn = (not aSelf) and ((a.hasAvoidSignup == true) or (a.isEnemyGuild == true) or (a._isAvoidFlag == true))
    local bWarn = (not bSelf) and ((b.hasAvoidSignup == true) or (b.isEnemyGuild == true) or (b._isAvoidFlag == true))
    if aWarn ~= bWarn then return not aWarn end
    local aTrusted = (a.isClan or a.isAllied or a.isFriend or a.isWatchlist or a.hasFriendOrWatchlistSignup or a.hasGoodPartnerSignup or a.isCompanion or a._isGoodFlag) and 1 or 0
    local bTrusted = (b.isClan or b.isAllied or b.isFriend or b.isWatchlist or b.hasFriendOrWatchlistSignup or b.hasGoodPartnerSignup or b.isCompanion or b._isGoodFlag) and 1 or 0
    if aTrusted ~= bTrusted then return aTrusted > bTrusted end
    local aRel = (a.isFriend or a.isWatchlist or a.hasFriendOrWatchlistSignup) and 1 or 0
    local bRel = (b.isFriend or b.isWatchlist or b.hasFriendOrWatchlistSignup) and 1 or 0
    if aRel ~= bRel then return aRel > bRel end
    local aClan, bClan = (a.isClan == true), (b.isClan == true)
    if aClan ~= bClan then return aClan end
    local aAllied, bAllied = (a.isAllied == true), (b.isAllied == true)
    if aAllied ~= bAllied then return aAllied end
    local aBonus = ((a.hasGoodPartnerSignup or a._isGoodFlag) and 3 or 0) + (a.isCompanion and 2 or 0) + (a.hasAddon and 1 or 0)
    local bBonus = ((b.hasGoodPartnerSignup or b._isGoodFlag) and 3 or 0) + (b.isCompanion and 2 or 0) + (b.hasAddon and 1 or 0)
    if aBonus ~= bBonus then return aBonus > bBonus end
    local aSolo = (a.mode == "LFG")
    local bSolo = (b.mode == "LFG")
    if aSolo ~= bSolo then
        if clanSortInGroup then
            return aSolo
        else
            return not aSolo
        end
    end
    if not aSolo then
        local aL, bL = a.listedAt or a.updatedAt or 0, b.listedAt or b.updatedAt or 0
        if aL ~= bL then return aL > bL end
    else
        local aL, bL = a.listedAt or a.updatedAt or 0, b.listedAt or b.updatedAt or 0
        if aL ~= bL then return aL > bL end
    end
    local aName = type(a.displayName) == "string" and a.displayName or tostring(a.displayName or "")
    local bName = type(b.displayName) == "string" and b.displayName or tostring(b.displayName or "")
    if aName ~= bName then return aName < bName end
    return tostring(a.lookupKey or "") < tostring(b.lookupKey or "")
end

function Clan:_AcquireBrowseWrapper(wrapKey)
    local pool = self._lfgWrapperPool
    if not pool then
        pool = {}
        self._lfgWrapperPool = pool
        self._lfgWrapperPoolCount = 0
    end
    local slot = pool[wrapKey]
    if slot then
        wipe(slot)
    else
        slot = {}
        pool[wrapKey] = slot
        self._lfgWrapperPoolCount = (self._lfgWrapperPoolCount or 0) + 1
    end
    return slot
end

local function ItemMatchesSingleRole(item, targetRole)
    if item.sourceType == "EVENT" then
        if targetRole == "TANK" then return (item.needT or 0) > 0 end
        if targetRole == "HEALER" then return (item.needH or 0) > 0 end
        if targetRole == "DPS" then return (item.needD or 0) > 0 end
        return false
    end
    local lowNote = type(item.note) == "string" and item.note:lower() or ""
    local hasTankNote = lowNote:find("tank", 1, true) or lowNote:find("tanque", 1, true) or lowNote:find("1t", 1, true)
    local hasHealNote = lowNote:find("heal", 1, true) or ((" " .. lowNote .. " "):find("[^%a]cura[^%a]") ~= nil) or lowNote:find("1h", 1, true)
    local hasDpsNote = lowNote:find("dps", 1, true) or lowNote:find("dano", 1, true) or lowNote:find("1d", 1, true) or lowNote:find("2d", 1, true) or lowNote:find("3d", 1, true)
    local hasExplicitRoleNote = hasTankNote or hasHealNote or hasDpsNote
    if item.mode == "LFM" then
        if hasExplicitRoleNote then
            if targetRole == "TANK" then return hasTankNote ~= nil end
            if targetRole == "HEALER" then return hasHealNote ~= nil end
            if targetRole == "DPS" then return hasDpsNote ~= nil end
        elseif item.needT ~= nil or item.needH ~= nil or item.needD ~= nil then
            if targetRole == "TANK" then return (item.needT or 0) > 0 end
            if targetRole == "HEALER" then return (item.needH or 0) > 0 end
            if targetRole == "DPS" then return (item.needD or 0) > 0 end
        end
        return true
    end
    if item.mode == "LFG" and type(item.soloRoles) == "table" and (item.soloRoles.TANK or item.soloRoles.HEALER or item.soloRoles.DPS) then
        return item.soloRoles[targetRole] == true
    end
    if item.role == targetRole or item.role == "ANY" or not item.role or item.role == "" then
        return true
    end
    if hasExplicitRoleNote then
        if targetRole == "TANK" and hasTankNote then return true end
        if targetRole == "HEALER" and hasHealNote then return true end
        if targetRole == "DPS" and hasDpsNote then return true end
    end
    return false
end

local function PushClanLfgItem(self, ctx, item)
    local now = ctx.now
    if item.sourceType ~= "OFFICIAL_LFG" and item.lookupKey and self.officialLfgCache then
        local offMatch = self.officialLfgCache[item.lookupKey]
        if type(offMatch) == "table" and (now - (offMatch.updatedAt or 0)) <= 240 then
            MergeOfficialCacheFields(item, offMatch)
        end
    end
    if item.isSelf == nil and Compat.IsMe then
        item.isSelf = Compat.IsMe(item.displayName or item.lookupKey, item.guid) == true
    else
        item.isSelf = item.isSelf == true
    end
    local isClan, isAllied, isFriend, isWatchlist, resolvedGuild = self:GetPlayerRelationshipFlags(
        item.lookupKey,
        item.displayName,
        item.guid,
        item.guild
    )
    if item._forceClan then isClan = true end
    if item._forceAllied then isAllied = true end
    isClan = isClan or (item.hasGuildMember == true) or ((item.numGuildMates or 0) > 0)
    isAllied = isAllied or (item.hasAlliedMember == true)
    isFriend = isFriend or (item.hasFriendMember == true) or ((item.numBNetFriends or 0) > 0) or ((item.numCharFriends or 0) > 0)
    isWatchlist = isWatchlist or (item.hasWatchlistMember == true)
    item.isClan = isClan
    item.isAllied = isAllied
    item.isFriend = isFriend or item.isFriend == true
    item.isWatchlist = isWatchlist or item.isWatchlist == true
    if item.hasWatchlistMember then item.hasFriendOrWatchlistSignup = true end
    if item.hasGoodPartnerMember then item.hasGoodPartnerSignup = true end
    if item.hasAvoidMember then item.hasAvoidSignup = true end
    if resolvedGuild and resolvedGuild ~= "" then
        item.guild = resolvedGuild
    end

    local bucket = ctx.bucket
    local hasAddon = (item.isSelf == true)
        or (item.hasAddonMember == true)
        or (item.sourceType == "LFG" or item.sourceType == "EVENT" or item.sourceType == "TAG" or item.sourceType == "ALLY_LFG")
        or (item.lookupKey and self.peerVersions and self.peerVersions[item.lookupKey] ~= nil)
        or (item.lookupKey and bucket.peers and bucket.peers[item.lookupKey] ~= nil)
        or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(item.lookupKey or item.displayName, item.bnetAccountID))
    item.hasAddon = hasAddon == true

    local leaderFlag = Store and (Store.GetSocialFlags and Store:GetSocialFlags(item.lookupKey or item.displayName)
        or ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(item.lookupKey or item.displayName)
            or (Store.GetSocialMeta and Store:GetSocialMeta(item.lookupKey or item.displayName))) or {}).flag) or nil
    if leaderFlag == "AVOID" then
        item._isAvoidFlag = true
    elseif leaderFlag == "GOOD" then
        item._isGoodFlag = true
    end

    local compRec = (item.lookupKey and Store and Store.GetRecentCompanion) and Store:GetRecentCompanion(item.lookupKey) or nil
    if compRec then
        item.isCompanion = true
        item.companionRuns = tonumber(compRec.runs) or 1
    end

    local isTrusted = (item.isClan or item.isAllied or item.isFriend or item.isWatchlist or item.hasFriendOrWatchlistSignup or item.hasGoodPartnerSignup or item.isCompanion or item._isGoodFlag) == true
    item.isTrusted = isTrusted
    local gStr = item.guild or resolvedGuild
    local isEnemyGuild = (not isClan and not isAllied and gStr and gStr ~= "" and ns.Spotter and ns.Spotter.ClassifyGuild and ns.Spotter:ClassifyGuild(gStr) == "ENEMY") == true
    item.isEnemyGuild = isEnemyGuild or (item.hasEnemyGuildMember == true)
    local filterMode = ctx.filterMode
    if not item.isSelf then
        if filterMode == "CLAN" and not item.isClan then
            return
        elseif filterMode == "ALLY" and not item.isAllied then
            return
        elseif filterMode == "FRIENDS" and not (item.isFriend or item.isWatchlist or item.hasFriendOrWatchlistSignup) then
            return
        elseif filterMode == "PUBLIC_CHAT" and item.sourceType ~= "PUBLIC_CHAT" then
            return
        elseif filterMode == "TRUSTED" and not isTrusted then
            return
        elseif filterMode == "SC_USERS" and not item.hasAddon then
            return
        elseif filterMode == "OFFICIAL" and item.sourceType ~= "OFFICIAL_LFG" then
            return
        end
    end

    local cleanRoleFilter = ctx.cleanRoleFilter
    if cleanRoleFilter ~= "ALL" and not item.isSelf then
        local myRecRoles = ctx.myRecRoles
        local roleMatches = false
        if cleanRoleFilter == "MINE" and myRecRoles then
            for rKey, isRec in pairs(myRecRoles) do
                if isRec and ItemMatchesSingleRole(item, rKey) then
                    roleMatches = true
                    break
                end
            end
        else
            roleMatches = ItemMatchesSingleRole(item, cleanRoleFilter)
        end
        if not roleMatches then
            return
        end
    end

    if ctx.dungeonsOnly and not item.isDungeon then
        return
    end
    local q = ctx.q
    if q then
        local hay = (
            (item.displayName or "") .. " " ..
            (item.guild or "") .. " " ..
            (item.activity or "") .. " " ..
            (item.activityAllNames or "") .. " " ..
            (item.note or "") .. " " ..
            (item.role or "") .. " " ..
            (item.mode or "") .. " " ..
            (item.friendOrWatchlistNames or "") .. " " ..
            (item.memberSearchText or "")
        ):lower()
        if not hay:find(q, 1, true) then
            return
        end
    end
    if item.sourceType ~= "EVENT" and item.lookupKey then
        ctx.seen[item.lookupKey] = true
    end
    local out = ctx.out
    out[#out + 1] = item
end

function Clan:GetClanLFGList(query, dungeonsOnly, sourceFilter, roleFilter)
    local filterMode = (type(sourceFilter) == "string" and sourceFilter:upper()) or "ALL"
    if filterMode ~= "CLAN" and filterMode ~= "ALLY" and filterMode ~= "FRIENDS" and filterMode ~= "PUBLIC_CHAT" and filterMode ~= "TRUSTED" and filterMode ~= "SC_USERS" and filterMode ~= "OFFICIAL" then
        filterMode = "ALL"
    end
    local cleanRoleFilter = (type(roleFilter) == "string" and roleFilter:upper()) or "ALL"
    if cleanRoleFilter ~= "TANK" and cleanRoleFilter ~= "HEALER" and cleanRoleFilter ~= "DPS" and cleanRoleFilter ~= "MINE" then
        cleanRoleFilter = "ALL"
    end
    local q = (type(query) == "string" and query ~= "") and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(query)) or query:lower()) or nil
    local inGrp = (Compat.IsInGroup and Compat.IsInGroup()) == true
    local curRev = self._lfgListRev or 0
    local nowClock = (GetTime and GetTime()) or 0
    local cacheKey = filterMode .. "|" .. cleanRoleFilter .. "|" .. (dungeonsOnly and "1" or "0") .. "|" .. (inGrp and "1" or "0") .. "|" .. (q or "")
    local lfgCache = self._lfgListCache
    if lfgCache then
        local hit = lfgCache[cacheKey]
        if hit and hit.rev == curRev and (nowClock - (hit.at or 0)) < 4.0 then
            return hit.rows
        end
    end

    local bucket = Store:GetClanScopeData()
    local liveByLookup = Store.socialByLookup
    if not liveByLookup then
        liveByLookup = {}
        if type(Store.social) == "table" then
            for _, row in pairs(Store.social) do
                if type(row) == "table" and row.lookupKey and not liveByLookup[row.lookupKey] then
                    liveByLookup[row.lookupKey] = row
                end
            end
        end
    end

    local myRecRoles = (cleanRoleFilter == "MINE" and self.GetRecommendedRolesForCharacter)
        and (self:GetRecommendedRolesForCharacter().recommended)
        or nil

    local out = {}
    if (self._lfgWrapperPoolCount or 0) >= 220 then
        self._lfgWrapperPool = {}
        self._lfgWrapperPoolCount = 0
    end
    local seen = self._lfgListSeenScratch
    if not seen then
        seen = {}
        self._lfgListSeenScratch = seen
    else
        wipe(seen)
    end
    local now = time()
    local pushCtx = self._lfgPushCtxScratch
    if not pushCtx then
        pushCtx = {}
        self._lfgPushCtxScratch = pushCtx
    end
    pushCtx.filterMode = filterMode
    pushCtx.cleanRoleFilter = cleanRoleFilter
    pushCtx.dungeonsOnly = dungeonsOnly == true
    pushCtx.q = q
    pushCtx.out = out
    pushCtx.seen = seen
    pushCtx.bucket = bucket
    pushCtx.myRecRoles = myRecRoles
    pushCtx.now = now

    local hasOfficialSelf = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true) == true
    for key, rec in pairs(bucket.lfg or {}) do
        local age = now - (rec.updatedAt or 0)
        if age > 1800 and not (hasOfficialSelf and rec.isOfficial and Compat.IsMe(rec.displayName or key)) then
            bucket.lfg[key] = nil
        else
            local live = liveByLookup[key]
            local item = self:_AcquireBrowseWrapper("LFG:" .. tostring(key))
            item.sourceType = "LFG"
            item.lookupKey = key
            item.guid = live and live.guid
            item.displayName = (live and live.displayName) or rec.displayName or key
            item.classFile = (live and live.classFile) or rec.classFile
            item.level = live and live.level
            item.area = live and live.area or ""
            item.guild = live and live.guild
            item.online = (live ~= nil) or Compat.IsMe(rec.displayName or key)
            item.mode = rec.mode or "LFG"
            item.role = rec.role or "ANY"
            item.soloRoles = rec.soloRoles
            item.activity = rec.activity or L["Dungeon"]
            item.keyLvl = tonumber(rec.keyLvl) or 0
            item.ilvl = tonumber(rec.ilvl) or 0
            item.note = rec.note or ""
            item.isDungeon = rec.isDungeon ~= false or IsDungeonLFGText(rec.activity or "", nil)
            item.isOfficial = rec.isOfficial == true
            item.activityIds = rec.activityIds
            item.activityAllNames = rec.activityAllNames
            item.categoryKind = rec.categoryKind
            item.newPlayerFriendly = rec.newPlayerFriendly == true
            item.listedAt = rec.listedAt or rec.updatedAt or 0
            item.updatedAt = rec.updatedAt or 0
            item.isSelf = Compat.IsMe(rec.displayName or key)
            item._forceClan = true
            PushClanLfgItem(self, pushCtx, item)
        end
    end

    for _, evt in pairs(bucket.events or {}) do
        if type(evt) == "table" and evt.isOpen ~= false and IsVisibleClanEvent(self, evt) then
            local sum = self:GetSignupSummary(evt)
            local remT = math.max(0, (tonumber(evt.needT) or 0) - sum.TANK)
            local remH = math.max(0, (tonumber(evt.needH) or 0) - sum.HEALER)
            local remD = math.max(0, (tonumber(evt.needD) or 0) - sum.DPS)
            local needText = string.format("%s T:%d H:%d D:%d", L["Need"], remT, remH, remD)
            local live = evt.creatorKey and liveByLookup[evt.creatorKey]

            local hasFW, hasGoodP, hasAvoidP = false, false, false
            local fwNames, goodNames, avoidNames = {}, {}, {}
            for sKey, sRec in pairs(evt.signups or {}) do
                if type(sRec) == "table" and sRec.role ~= "DECLINE" then
                    local sName = sRec.name or sKey
                    local _, _, sFriend, sWatch = self:GetPlayerRelationshipFlags(sKey, sRec.name)
                    if sFriend or sWatch then
                        hasFW = true
                        table.insert(fwNames, sName)
                    end
                    local sMeta = Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(sKey) or (Store.GetSocialMeta and Store:GetSocialMeta(sKey)))
                    local sComp = Store and Store.GetRecentCompanion and Store:GetRecentCompanion(sKey)
                    if sMeta and sMeta.flag == "AVOID" then
                        hasAvoidP = true
                        table.insert(avoidNames, sName)
                    elseif (sMeta and sMeta.flag == "GOOD") or sComp ~= nil then
                        hasGoodP = true
                        table.insert(goodNames, sName)
                    end
                end
            end

            local evItem = self:_AcquireBrowseWrapper("EVENT:" .. tostring(evt.id or evt.creatorKey or "?"))
            evItem.sourceType = "EVENT"
            evItem.eventId = evt.id
            evItem.lookupKey = evt.creatorKey
            evItem.guid = live and live.guid
            evItem.displayName = evt.creator or "?"
            evItem.classFile = live and live.classFile
            evItem.level = live and live.level
            evItem.area = live and live.area or ""
            evItem.guild = live and live.guild
            evItem.online = live ~= nil or Compat.IsMe(evt.creator or "")
            evItem.mode = "LFM"
            evItem.role = "ANY"
            evItem.needT = remT
            evItem.needH = remH
            evItem.needD = remD
            evItem.activity = evt.title or "?"
            evItem.keyLvl = 0
            evItem.ilvl = 0
            evItem.note = needText .. " | " .. (evt.whenText or L["Now"])
            evItem.isDungeon = IsDungeonLFGText(evt.title or "", evt.category)
            evItem.hasFriendOrWatchlistSignup = hasFW
            evItem.friendOrWatchlistNames = (#fwNames > 0) and table.concat(fwNames, ", ") or ""
            evItem.hasGoodPartnerSignup = hasGoodP
            evItem.goodPartnerNames = (#goodNames > 0) and table.concat(goodNames, ", ") or ""
            evItem.hasAvoidSignup = hasAvoidP
            evItem.avoidSignupNames = (#avoidNames > 0) and table.concat(avoidNames, ", ") or ""
            evItem.listedAt = evt.createdAt or evt.updatedAt or 0
            evItem.updatedAt = evt.updatedAt or evt.createdAt or 0
            evItem._forceClan = (evt.isAlliedEvent ~= true)
            evItem._forceAllied = (evt.isAlliedEvent == true)
            PushClanLfgItem(self, pushCtx, evItem)
        end
    end

    for key, peer in pairs(bucket.peers or {}) do
        if not seen[key] and (peer.tag == "LFG" or peer.tag == "MPLUS") then
            local live = liveByLookup[key]
            local isDng = (peer.tag == "MPLUS") or IsDungeonLFGText(peer.note or "", nil)
            local tagItem = self:_AcquireBrowseWrapper("TAG:" .. tostring(key))
            tagItem.sourceType = "TAG"
            tagItem.lookupKey = key
            tagItem.guid = live and live.guid
            tagItem.displayName = (live and live.displayName) or peer.displayName or key
            tagItem.classFile = (live and live.classFile) or peer.classFile
            tagItem.level = live and live.level
            tagItem.area = live and live.area or ""
            tagItem.guild = live and live.guild
            tagItem.online = live ~= nil
            tagItem.mode = "LFG"
            tagItem.role = "ANY"
            tagItem.activity = peer.tag == "MPLUS" and L["Dungeons"] or L["LFG (Looking for Group)"]
            tagItem.keyLvl = 0
            tagItem.ilvl = 0
            tagItem.note = peer.note or ""
            tagItem.isDungeon = isDng or (peer.tag == "LFG")
            tagItem.listedAt = peer.updatedAt or 0
            tagItem.updatedAt = peer.updatedAt or 0
            tagItem._forceClan = true
            PushClanLfgItem(self, pushCtx, tagItem)
        end
    end

    local gList = self.guildChatLFG
    if type(gList) == "table" then
        for gi = #gList, 1, -1 do
            local row = gList[gi]
            if type(row) ~= "table" or (now - (row.timestamp or 0)) > 900 then
                table.remove(gList, gi)
            elseif row.lookupKey and not seen[row.lookupKey] then
                local live = liveByLookup[row.lookupKey]
                local gMode = row.mode or ((row.text and row.text:lower():find("lfg", 1, true)) and "LFG" or "LFM")
                local gItem = self:_AcquireBrowseWrapper("GCHAT:" .. tostring(row.lookupKey))
                gItem.sourceType = "GCHAT"
                gItem.lookupKey = row.lookupKey
                gItem.guid = live and live.guid
                gItem.displayName = row.displayName
                gItem.classFile = live and live.classFile
                gItem.level = live and live.level
                gItem.area = live and live.area or ""
                gItem.guild = live and live.guild
                gItem.online = true
                gItem.mode = gMode
                gItem.role = row.role or "ANY"
                gItem.soloRoles = row.soloRoles
                gItem.activity = row.activity or L["Guild Chat"]
                gItem.categoryKind = row.categoryKind
                gItem.numMembers = row.numMembers
                gItem.maxMembers = row.maxMembers
                gItem.needT = row.needT
                gItem.needH = row.needH
                gItem.needD = row.needD
                gItem.keyLvl = 0
                gItem.ilvl = 0
                gItem.note = row.text or ""
                gItem.isDungeon = row.isDungeon == true or IsDungeonLFGText(row.text or "", nil)
                gItem.listedAt = row.listedAt or row.timestamp or 0
                gItem.updatedAt = row.timestamp or 0
                gItem._forceClan = true
                PushClanLfgItem(self, pushCtx, gItem)
            end
        end
    end

    for key, ext in pairs(self.externalLFG or {}) do
        if type(ext) == "table" and (now - (ext.updatedAt or 0)) <= 1800 and not seen[key] then
            local live = liveByLookup[key]
            local srcTyp = ext.sourceType or "ALLY_LFG"
            local eItem = self:_AcquireBrowseWrapper(tostring(srcTyp) .. ":" .. tostring(key))
            eItem.sourceType = srcTyp
            eItem.lookupKey = key
            eItem.guid = (live and live.guid) or ext.guid
            eItem.displayName = (live and live.displayName) or ext.displayName or key
            eItem.classFile = (live and live.classFile) or ext.classFile
            eItem.level = live and live.level
            eItem.area = live and live.area or ""
            eItem.guild = (ext.guild and ext.guild ~= "" and ext.guild) or (live and live.guild)
            eItem.online = (live ~= nil) or ((now - (ext.updatedAt or 0)) <= 900)
            eItem.mode = ext.mode or "LFG"
            eItem.role = ext.role or "ANY"
            eItem.soloRoles = ext.soloRoles
            eItem.activity = ext.activity or L["Dungeon"]
            eItem.categoryKind = ext.categoryKind
            eItem.minActLvl = ext.minActLvl
            eItem.maxActLvl = ext.maxActLvl
            eItem.numMembers = ext.numMembers
            eItem.maxMembers = ext.maxMembers
            eItem.needT = ext.needT
            eItem.needH = ext.needH
            eItem.needD = ext.needD
            eItem.keyLvl = tonumber(ext.keyLvl) or 0
            eItem.ilvl = tonumber(ext.ilvl) or 0
            eItem.note = ext.note or ""
            eItem.isDungeon = ext.isDungeon == true or IsDungeonLFGText((ext.activity or "") .. " " .. (ext.note or ""), nil)
            eItem.listedAt = ext.listedAt or ext.updatedAt or 0
            eItem.updatedAt = ext.updatedAt or 0
            eItem.isSelf = Compat.IsMe(ext.displayName or key)
            PushClanLfgItem(self, pushCtx, eItem)
        elseif type(ext) == "table" and (now - (ext.updatedAt or 0)) > 1800 then
            self.externalLFG[key] = nil
        end
    end

    for key, off in pairs(self.officialLfgCache or {}) do
        if type(off) == "table" and (now - (off.updatedAt or 0)) <= 240 then
            if seen[key] then
                for _, existing in ipairs(out) do
                    if existing.lookupKey == key then
                        MergeOfficialCacheFields(existing, off)
                        if off.hasGuildMember or (off.numGuildMates or 0) > 0 then existing.isClan = true end
                        if off.hasAlliedMember then existing.isAllied = true end
                        if off.hasFriendMember or (off.numBNetFriends or 0) > 0 or (off.numCharFriends or 0) > 0 then existing.isFriend = true end
                        if off.hasWatchlistMember then existing.isWatchlist = true; existing.hasFriendOrWatchlistSignup = true end
                        if off.hasGoodPartnerMember then existing.hasGoodPartnerSignup = true end
                        if off.hasAvoidMember then existing.hasAvoidSignup = true end
                        if off.hasEnemyGuildMember then existing.isEnemyGuild = true end
                        if off.hasAddonMember then existing.hasAddon = true end
                        break
                    end
                end
            else
                local live = liveByLookup[key]
                local oItem = self:_AcquireBrowseWrapper("OFF:" .. tostring(key))
                oItem.sourceType = "OFFICIAL_LFG"
                oItem._resId = off._resId
                oItem.lookupKey = key
                oItem.guid = (live and live.guid) or off.guid
                oItem.displayName = (live and live.displayName) or off.displayName or key
                oItem.secretLeaderName = off.secretLeaderName
                oItem.isUnknownLeader = off.isUnknownLeader == true
                oItem.voiceChat = off.voiceChat
                oItem.classFile = (live and live.classFile) or off.classFile
                oItem.level = (live and live.level) or off.level
                oItem.area = (off.area and off.area ~= "" and off.area) or (live and live.area) or ""
                oItem.guild = (off.guild and off.guild ~= "" and off.guild) or (live and live.guild)
                oItem.partyGUID = off.partyGUID
                oItem.age = off.age
                oItem.generalPlaystyle = off.generalPlaystyle
                oItem.playstyleKey = off.playstyleKey
                oItem.playstyleLabel = off.playstyleLabel
                oItem.memberClassSet = off.memberClassSet
                oItem.memberClasses = off.memberClasses
                oItem.online = true
                oItem.mode = off.mode or "LFM"
                oItem.role = off.role or "ANY"
                oItem.soloRoles = off.soloRoles
                oItem.newPlayerFriendly = off.newPlayerFriendly == true
                oItem.filledT = off.filledT
                oItem.filledH = off.filledH
                oItem.filledD = off.filledD
                oItem.filledNoRole = off.filledNoRole
                oItem.needT = off.needT
                oItem.needH = off.needH
                oItem.needD = off.needD
                oItem.numMembers = off.numMembers
                oItem.maxMembers = off.maxMembers
                oItem.activity = off.activity or L["Dungeon"]
                oItem.activityAllNames = off.activityAllNames
                oItem.activityIds = off.activityIds
                oItem.categoryKind = off.categoryKind or "DUNGEONS"
                oItem.minActLvl = off.minActLvl
                oItem.maxActLvl = off.maxActLvl
                oItem.keyLvl = tonumber(off.keyLvl) or 0
                oItem.ilvl = tonumber(off.ilvl) or 0
                oItem.note = off.note or ""
                oItem.isDungeon = off.isDungeon ~= false
                oItem.isOfficial = true
                oItem.searchOrder = off.searchOrder
                oItem.numGuildMates = off.numGuildMates
                oItem.numBNetFriends = off.numBNetFriends
                oItem.numCharFriends = off.numCharFriends
                oItem.hasGuildMember = off.hasGuildMember
                oItem.hasAlliedMember = off.hasAlliedMember
                oItem.hasFriendMember = off.hasFriendMember
                oItem.hasWatchlistMember = off.hasWatchlistMember
                oItem.hasGoodPartnerMember = off.hasGoodPartnerMember
                oItem.hasAvoidMember = off.hasAvoidMember
                oItem.hasEnemyGuildMember = off.hasEnemyGuildMember
                oItem.hasAddonMember = off.hasAddonMember
                oItem.guildMemberNames = off.guildMemberNames
                oItem.alliedMemberNames = off.alliedMemberNames
                oItem.friendMemberNames = off.friendMemberNames
                oItem.watchlistMemberNames = off.watchlistMemberNames
                oItem.goodPartnerNames = off.goodPartnerNames
                oItem.avoidSignupNames = off.avoidSignupNames
                oItem.enemyGuildNames = off.enemyGuildNames
                oItem.members = nil
                oItem.memberSearchText = off.memberSearchText
                oItem.listedAt = off.listedAt or off.updatedAt or 0
                oItem.updatedAt = off.updatedAt or 0
                oItem.isSelf = Compat.IsMe(off.displayName or key)
                PushClanLfgItem(self, pushCtx, oItem)
            end
        elseif type(off) == "table" and (now - (off.updatedAt or 0)) > 240 then
            self.officialLfgCache[key] = nil
            if off._resId and self._officialByResId and self._officialByResId[off._resId] == off then
                self._officialByResId[off._resId] = nil
            end
        end
    end

    local s = ns.db and ns.db.settings
    if (not s or s.globalChatLfgScan ~= false)
        and (filterMode == "ALL" or filterMode == "PUBLIC_CHAT" or filterMode == "SC_USERS") then
        self.globalChatLFG = self.globalChatLFG or {}
        for key, pub in pairs(self.globalChatLFG) do
            if type(pub) == "table" and (now - (pub.updatedAt or 0)) <= 600 then
                if not seen[key] then
                    local live = liveByLookup[key]
                    local pItem = self:_AcquireBrowseWrapper("PUB:" .. tostring(key))
                    pItem.sourceType = "PUBLIC_CHAT"
                    pItem.lookupKey = key
                    pItem.guid = (live and live.guid) or pub.guid
                    pItem.displayName = (live and live.displayName) or pub.displayName or key
                    pItem.classFile = (live and live.classFile) or pub.classFile
                    pItem.level = live and live.level
                    pItem.area = live and live.area or pub.channel or ""
                    pItem.guild = (live and live.guild) or pub.guild
                    pItem.online = true
                    pItem.mode = pub.mode or "LFM"
                    pItem.role = pub.role or "ANY"
                    pItem.soloRoles = pub.soloRoles
                    pItem.activity = pub.activity or L["Global Chat LFG"]
                    pItem.categoryKind = pub.categoryKind
                    pItem.numMembers = pub.numMembers
                    pItem.maxMembers = pub.maxMembers
                    pItem.needT = pub.needT
                    pItem.needH = pub.needH
                    pItem.needD = pub.needD
                    pItem.keyLvl = 0
                    pItem.ilvl = 0
                    pItem.note = pub.note or ""
                    pItem.isDungeon = pub.isDungeon == true or IsDungeonLFGText(pub.note or "", nil)
                    pItem.listedAt = pub.listedAt or pub.updatedAt or 0
                    pItem.updatedAt = pub.updatedAt or 0
                    pItem.isSelf = Compat.IsMe(pub.displayName or key, pub.guid)
                    PushClanLfgItem(self, pushCtx, pItem)
                end
            elseif type(pub) == "table" and (now - (pub.updatedAt or 0)) > 600 then
                self.globalChatLFG[key] = nil
            end
        end
    end

    clanSortInGroup = inGrp
    table.sort(out, SortClanLfgComparator)
    lfgCache = self._lfgListCache
    if not lfgCache then
        lfgCache = {}
        self._lfgListCache = lfgCache
        self._lfgListCacheCount = 0
    elseif (self._lfgListCacheCount or 0) >= 6 then
        lfgCache = {}
        self._lfgListCache = lfgCache
        self._lfgListCacheCount = 0
    end
    if not lfgCache[cacheKey] then
        self._lfgListCacheCount = (self._lfgListCacheCount or 0) + 1
    end
    lfgCache[cacheKey] = {
        rev = curRev,
        at = nowClock,
        rows = out,
    }
    return out
end

function Clan:GetOfficialLfgCount()
    local cnt = 0
    local now = time()
    for _, off in pairs(self.officialLfgCache or {}) do
        if type(off) == "table" and (now - (off.updatedAt or 0)) <= 240 then
            cnt = cnt + 1
        end
    end
    return cnt
end

local trustedBdSeen = {}
local trustedBdResult = { total = 0, clan = 0, ally = 0, friends = 0, sc = 0 }
local trustedBdAt = 0

local function CountTrustedLfgEntry(res, uid, isSelf, isClan, isAllied, isFriend, isWatchlist, hasAddon, lk, isCompanion)
    if not uid or isSelf or trustedBdSeen[uid] then return end
    local isTrusted = isClan or isAllied or isFriend or isWatchlist or isCompanion
    if not (isTrusted or hasAddon) then return end
    trustedBdSeen[uid] = true
    res.total = res.total + 1
    if isClan then res.clan = res.clan + 1 end
    if isAllied then res.ally = res.ally + 1 end
    if isFriend or isWatchlist then res.friends = res.friends + 1 end
    if isCompanion and not isClan and not isAllied and not isFriend and not isWatchlist then
        res.companions = res.companions + 1
    end
    if hasAddon then res.sc = res.sc + 1 end
    if lk then trustedBdSeen["lk:" .. tostring(lk)] = true end
end

function Clan:GetTrustedLFGBreakdown()
    local nowClock = GetTime and GetTime() or 0
    if (not self._trustedBdDirty) and (nowClock - trustedBdAt) < 2.0 then
        return trustedBdResult
    end
    trustedBdAt = nowClock
    self._trustedBdDirty = false
    wipe(trustedBdSeen)
    local res = trustedBdResult
    res.total = 0
    res.clan = 0
    res.ally = 0
    res.friends = 0
    res.companions = 0
    res.sc = 0
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData() or nil
    local now = time()

    for key, rec in pairs((bucket and bucket.lfg) or {}) do
        if type(rec) == "table" and (now - (rec.updatedAt or 0)) <= 1800 then
            local off = self.officialLfgCache and self.officialLfgCache[key]
            local hasFriend = (off and (off.hasFriendMember or (off.numBNetFriends or 0) > 0 or (off.numCharFriends or 0) > 0)) == true
            local hasWatch = (off and off.hasWatchlistMember) == true
            local hasAlly = (off and off.hasAlliedMember) == true
            CountTrustedLfgEntry(res, key, Compat.IsMe(rec.displayName or key), true, hasAlly, hasFriend, hasWatch, true, key, false)
        end
    end

    for _, evt in pairs((bucket and bucket.events) or {}) do
        if type(evt) == "table" and evt.isOpen ~= false and IsVisibleClanEvent(self, evt) then
            local hasFW = false
            for sKey, sRec in pairs(evt.signups or {}) do
                if type(sRec) == "table" and sRec.role ~= "DECLINE" then
                    local _, _, sFriend, sWatch = self:GetPlayerRelationshipFlags(sKey, sRec.name)
                    if sFriend or sWatch then
                        hasFW = true
                        break
                    end
                end
            end
            CountTrustedLfgEntry(res, evt.id or evt.creatorKey, Compat.IsMe(evt.creator or ""), evt.isAlliedEvent ~= true, evt.isAlliedEvent == true, hasFW, hasFW, true, evt.creatorKey, false)
        end
    end

    for key, peer in pairs((bucket and bucket.peers) or {}) do
        if type(peer) == "table" and (peer.tag == "LFG" or peer.tag == "MPLUS") then
            CountTrustedLfgEntry(res, key, Compat.IsMe(peer.displayName or key), true, false, false, false, true, key, false)
        end
    end

    local gList = self.guildChatLFG
    if type(gList) == "table" then
        for gi = #gList, 1, -1 do
            local row = gList[gi]
            if type(row) ~= "table" or (now - (row.timestamp or 0)) > 900 then
                table.remove(gList, gi)
            elseif row.lookupKey then
                local isAddon = ((self.peerVersions and self.peerVersions[row.lookupKey] ~= nil)
                    or (bucket and bucket.peers and bucket.peers[row.lookupKey] ~= nil)
                    or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(row.lookupKey))) == true
                CountTrustedLfgEntry(res, row.lookupKey, Compat.IsMe(row.displayName or row.lookupKey), true, false, false, false, isAddon, row.lookupKey, false)
            end
        end
    end

    for key, ext in pairs(self.externalLFG or {}) do
        if type(ext) == "table" and (now - (ext.updatedAt or 0)) <= 1800 and not trustedBdSeen["lk:" .. key] then
            local isClan, isAllied, isFriend, isWatch = self:GetPlayerRelationshipFlags(key, ext.displayName, ext.guid, ext.guild)
            local hasAddon = (ext.sourceType == "ALLY_LFG")
                or (self.peerVersions and self.peerVersions[key] ~= nil)
                or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(key))
            local isComp = (Store and Store.GetRecentCompanion and Store:GetRecentCompanion(key) ~= nil) == true
            CountTrustedLfgEntry(res, key, Compat.IsMe(ext.displayName or key), isClan, isAllied, isFriend or ext.isFriend == true, isWatch or ext.isWatchlist == true, hasAddon == true, key, isComp)
        end
    end

    for key, off in pairs(self.officialLfgCache or {}) do
        if type(off) == "table" and (now - (off.updatedAt or 0)) <= 240 and not trustedBdSeen["lk:" .. key] then
            local isClan = (off.hasGuildMember == true) or ((off.numGuildMates or 0) > 0)
            local isAllied = (off.hasAlliedMember == true)
            local isFriend = (off.hasFriendMember == true) or ((off.numBNetFriends or 0) > 0) or ((off.numCharFriends or 0) > 0)
            local isWatch = (off.hasWatchlistMember == true)
            local isGood = (off.hasGoodPartnerMember == true)
            local isComp = isGood or ((Store and Store.GetRecentCompanion and Store:GetRecentCompanion(key) ~= nil) == true)
            local hasAddon = (off.hasAddonMember == true)
                or (self.peerVersions and self.peerVersions[key] ~= nil)
                or (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(key))
            CountTrustedLfgEntry(res, key, Compat.IsMe(off.displayName or key), isClan, isAllied, isFriend, isWatch, hasAddon == true, key, isComp)
        end
    end

    return res
end

function Clan:GetGuildPresentClasses()
    local classes = {}
    local seen = {}
    if Store and type(Store.guildRosterRanks) == "table" then
        for _, rec in pairs(Store.guildRosterRanks) do
            if type(rec) == "table" and rec.classFile and rec.classFile ~= "" and not seen[rec.classFile] then
                seen[rec.classFile] = true
                local locName = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[rec.classFile]) or rec.classFile
                classes[#classes + 1] = { id = rec.classFile, label = locName }
            end
        end
    end
    table.sort(classes, function(a, b) return (a.label or "") < (b.label or "") end)
    return classes
end

local mergedRowPool = {}
local mergedSeenBuf = {}

function Clan:GetGuildRosterQuickStats(outClassCounts)
    local bucket = Store:GetClanScopeData()
    local socialByLookup = Store and Store.socialByLookup
    local scUsers, onlineTotal, totalCount = 0, 0, 0
    if outClassCounts then
        wipe(outClassCounts)
    end
    wipe(mergedSeenBuf)
    if Store and type(Store.guildRosterRanks) == "table" then
        for key, rec in pairs(Store.guildRosterRanks) do
            if type(rec) == "table" and rec.displayName then
                mergedSeenBuf[key] = true
                totalCount = totalCount + 1
                local live = GetLiveGuildRowFromMap(socialByLookup, key)
                local peer = bucket.peers and bucket.peers[key]
                local isOnline = (live and live.online == true) or (rec.online == true)
                local hasAddon = (rec.isSelf == true) or (peer ~= nil) or (ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(key))
                if hasAddon then scUsers = scUsers + 1 end
                if isOnline then
                    onlineTotal = onlineTotal + 1
                    local cf = (live and live.classFile) or rec.classFile
                    if outClassCounts and cf and cf ~= "" then
                        outClassCounts[cf] = (outClassCounts[cf] or 0) + 1
                    end
                end
            end
        end
    end
    if type(Store.social) == "table" then
        for _, live in pairs(Store.social) do
            if type(live) == "table" and live.sources and live.sources.guild == true and live.lookupKey and not mergedSeenBuf[live.lookupKey] then
                mergedSeenBuf[live.lookupKey] = true
                totalCount = totalCount + 1
                onlineTotal = onlineTotal + 1
                local peer = bucket.peers and bucket.peers[live.lookupKey]
                if (peer ~= nil) or (ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(live.lookupKey)) then
                    scUsers = scUsers + 1
                end
                if outClassCounts and live.classFile and live.classFile ~= "" then
                    outClassCounts[live.classFile] = (outClassCounts[live.classFile] or 0) + 1
                end
            end
        end
    end
    for key in pairs(bucket.peers or {}) do
        if not mergedSeenBuf[key] then
            totalCount = totalCount + 1
            scUsers = scUsers + 1
        end
    end
    return scUsers, onlineTotal, totalCount
end

function Clan:GetMergedGuildMembers(query, opts)
    local bucket = Store:GetClanScopeData()
    local q = (type(query) == "string" and query ~= "") and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(query)) or query:lower()) or nil
    opts = type(opts) == "table" and opts or {}
    local statusFilter = opts.statusFilter or "all"
    local rankFilter = opts.rankFilter
    if rankFilter == "all" or rankFilter == "" then rankFilter = nil end
    local classFilter = opts.classFilter
    if classFilter == "all" or classFilter == "" then classFilter = nil end
    local sortBy = opts.sortBy or "level_desc"

    local out = {}
    local seen = mergedSeenBuf
    wipe(seen)
    local poolIdx = 0
    local nowTs = time()
    local socialByLookup = GetGuildSocialLookupMap()

    local function AcquirePooledRow()
        poolIdx = poolIdx + 1
        local r = mergedRowPool[poolIdx]
        if not r then
            r = {}
            mergedRowPool[poolIdx] = r
        end
        return r
    end

    local function RowMatches(row)
        if statusFilter == "online" and not row.online then
            return false
        elseif statusFilter == "offline" and row.online then
            return false
        elseif statusFilter == "sc" and not row.hasAddon then
            return false
        elseif statusFilter == "lfg" and (not row.tag or row.tag == "NONE") then
            return false
        elseif statusFilter == "inactive30" and (row.online or (row.offlineDays or 0) < 30) then
            return false
        elseif statusFilter == "inactive60" and (row.online or (row.offlineDays or 0) < 60) then
            return false
        elseif statusFilter == "inactive90" and (row.online or (row.offlineDays or 0) < 90) then
            return false
        elseif statusFilter == "fav" then
            local rk = row.lookupKey or row.displayName
            if not (rk and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(rk) == true) then
                return false
            end
        elseif statusFilter == "good" or statusFilter == "avoid" then
            local rk = row.lookupKey or row.displayName
            local rMeta = rk and Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(rk) or (Store.GetSocialMeta and Store:GetSocialMeta(rk))) or nil
            local wantFlag = (statusFilter == "good") and "GOOD" or "AVOID"
            if not (rMeta and rMeta.flag == wantFlag) then
                return false
            end
        end
        if rankFilter ~= nil and row.rankIndex ~= rankFilter then
            return false
        end
        if classFilter ~= nil and row.classFile ~= classFilter then
            return false
        end
        if not q then
            return true
        end
        local clsLoc = (row.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[row.classFile]) or row.classFile or ""
        local hay = ((row.displayName or "") .. " " .. (row.rankName or "") .. " " .. clsLoc .. " " .. (row.area or "") .. " " .. (row.note or "") .. " " .. (row.tag or "")):lower()
        return hay:find(q, 1, true) ~= nil
    end

    if Store and type(Store.guildRosterRanks) == "table" then
        for key, rec in pairs(Store.guildRosterRanks) do
            if type(rec) == "table" and rec.displayName then
                local live = GetLiveGuildRowFromMap(socialByLookup, key)
                local peer = bucket.peers and bucket.peers[key]
                local isOnline = (live and live.online == true) or (rec.online == true)
                local isMe = rec.isSelf == true
                local resolvedTag = (isMe and bucket.myTag) or (peer and peer.tag) or "NONE"
                local resolvedNote = (isMe and bucket.myNote and bucket.myNote ~= "" and bucket.myNote)
                    or (peer and peer.note and peer.note ~= "" and peer.note)
                    or (live and live.note and live.note ~= "" and live.note)
                    or rec.note or ""
                local row = AcquirePooledRow()
                row.lookupKey = key
                row.displayName = (live and live.displayName) or rec.displayName
                row.version = isMe and ns.version or (peer and peer.version or nil)
                row.tag = IsValidTag(resolvedTag) and resolvedTag or "NONE"
                row.note = resolvedNote
                row.rankName = (live and live.rankName and live.rankName ~= "" and live.rankName) or rec.rankName or ""
                row.rankIndex = (live and live.rankIndex ~= nil) and live.rankIndex or rec.rankIndex
                row.guid = (live and live.guid) or rec.guid
                row.rosterIndex = rec.rosterIndex
                row.level = (live and live.level and live.level > 0 and live.level) or rec.level or 0
                row.classFile = (live and live.classFile) or rec.classFile
                row.area = (live and live.area and live.area ~= "" and live.area) or rec.area or ""
                row.online = isOnline
                row.offlineDays = rec.offlineDays or 0
                row.isSelf = isMe
                row.hasAddon = isMe or (peer ~= nil) or (ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(key))
                row.updatedAt = (peer and peer.updatedAt) or (isOnline and nowTs or 0)
                seen[key] = true
                if RowMatches(row) then
                    out[#out + 1] = row
                else
                    poolIdx = poolIdx - 1
                end
            end
        end
    end

    if type(Store.social) == "table" then
        for _, live in pairs(Store.social) do
            if type(live) == "table" and live.sources and live.sources.guild == true and live.lookupKey and not seen[live.lookupKey] then
                local peer = bucket.peers and bucket.peers[live.lookupKey]
                local row = AcquirePooledRow()
                row.lookupKey = live.lookupKey
                row.displayName = live.displayName
                row.version = peer and peer.version or nil
                row.tag = peer and IsValidTag(peer.tag) and peer.tag or "NONE"
                row.note = (peer and peer.note and peer.note ~= "" and peer.note) or live.note or ""
                row.rankName = live.rankName or ""
                row.rankIndex = live.rankIndex
                row.guid = live.guid
                row.rosterIndex = nil
                row.level = live.level or 0
                row.classFile = live.classFile
                row.area = live.area or ""
                row.online = true
                row.offlineDays = 0
                row.isSelf = false
                row.hasAddon = (peer ~= nil) or (ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(live.lookupKey))
                row.updatedAt = (peer and peer.updatedAt) or nowTs
                seen[live.lookupKey] = true
                if RowMatches(row) then
                    out[#out + 1] = row
                else
                    poolIdx = poolIdx - 1
                end
            end
        end
    end

    for key, peer in pairs(bucket.peers or {}) do
        if not seen[key] then
            local row = AcquirePooledRow()
            row.lookupKey = key
            row.displayName = peer.displayName or key
            row.version = peer.version
            row.tag = IsValidTag(peer.tag) and peer.tag or "NONE"
            row.note = peer.note or ""
            row.rankName = ""
            row.rankIndex = nil
            row.guid = nil
            row.rosterIndex = nil
            row.level = 0
            row.classFile = peer.classFile
            row.area = ""
            row.online = false
            row.offlineDays = 0
            row.isSelf = false
            row.hasAddon = true
            row.updatedAt = peer.updatedAt or 0
            if RowMatches(row) then
                out[#out + 1] = row
            else
                poolIdx = poolIdx - 1
            end
        end
    end

    table.sort(out, function(a, b)
        local aOn, bOn = (a.online == true), (b.online == true)
        if aOn ~= bOn then return aOn end
        if sortBy == "rank" then
            local ra, rb = a.rankIndex or 99, b.rankIndex or 99
            if ra ~= rb then return ra < rb end
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        elseif sortBy == "name" then
            if (a.displayName or "") ~= (b.displayName or "") then
                return (a.displayName or "") < (b.displayName or "")
            end
        elseif sortBy == "zone" then
            local za, zb = a.area or "", b.area or ""
            if za ~= zb then return za < zb end
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        else -- "level_desc" (default: Online first, then Level high -> low, then Rank)
            local la, lb = tonumber(a.level) or 0, tonumber(b.level) or 0
            if la ~= lb then return la > lb end
            local ra, rb = a.rankIndex or 99, b.rankIndex or 99
            if ra ~= rb then return ra < rb end
        end
        return (a.displayName or "") < (b.displayName or "")
    end)
    return out
end

function Clan:GetGuildChatLFGList()
    local now = time()
    local out = {}
    for i = #self.guildChatLFG, 1, -1 do
        local row = self.guildChatLFG[i]
        if (now - (row.timestamp or 0)) > 900 then
            table.remove(self.guildChatLFG, i)
        else
            table.insert(out, row)
        end
    end
    return out
end

function Clan:HasGuildChatLFG(lookupKey)
    if not lookupKey or lookupKey == "" or type(self.guildChatLFG) ~= "table" then
        return false
    end
    local now = time()
    for i = #self.guildChatLFG, 1, -1 do
        local row = self.guildChatLFG[i]
        if type(row) ~= "table" or (now - (row.timestamp or 0)) > 900 then
            table.remove(self.guildChatLFG, i)
        elseif row.lookupKey == lookupKey then
            return true
        end
    end
    return false
end

function Clan:GetClanBadgeLFGCount()
    local nowClock = (GetTime and GetTime()) or 0
    if (not self._badgeLfgDirty) and self._badgeLfgAt and (nowClock - self._badgeLfgAt) < 2.0 and self._badgeLfgCount ~= nil then
        return self._badgeLfgCount
    end
    self._badgeLfgAt = nowClock
    self._badgeLfgDirty = false
    local bucket = Store:GetClanScopeData()
    local now = time()
    local count = 0
    local seen = self._badgeLfgSeen
    if not seen then
        seen = {}
        self._badgeLfgSeen = seen
    else
        wipe(seen)
    end
    for key, rec in pairs(bucket.lfg or {}) do
        if type(rec) == "table" and (now - (rec.updatedAt or 0)) <= 1800 then
            seen[key] = true
            count = count + 1
        end
    end
    for _, evt in pairs(bucket.events or {}) do
        if type(evt) == "table" and evt.isOpen ~= false and IsVisibleClanEvent(self, evt) then
            count = count + 1
        end
    end
    for key, peer in pairs(bucket.peers or {}) do
        if not seen[key] and type(peer) == "table" and (peer.tag == "LFG" or peer.tag == "MPLUS") then
            seen[key] = true
            count = count + 1
        end
    end
    for i = #self.guildChatLFG, 1, -1 do
        local row = self.guildChatLFG[i]
        if (now - (row.timestamp or 0)) > 900 then
            table.remove(self.guildChatLFG, i)
        elseif row.lookupKey and not seen[row.lookupKey] then
            seen[row.lookupKey] = true
            count = count + 1
        end
    end
    for key, ext in pairs(self.externalLFG or {}) do
        if type(ext) == "table" then
            if (now - (ext.updatedAt or 0)) > 1800 then
                self.externalLFG[key] = nil
            elseif not seen[key] then
                count = count + 1
            end
        end
    end
    self._badgeLfgCount = count
    return count
end

function Clan:GetSignupSummary(evt)
    local counts = { TANK = 0, HEALER = 0, DPS = 0, MAYBE = 0 }
    local signups = {}
    if evt and type(evt.signups) == "table" then
        for key, s in pairs(evt.signups) do
            if type(s) == "table" and counts[s.role] ~= nil then
                counts[s.role] = counts[s.role] + 1
                table.insert(signups, {
                    key = key,
                    name = s.name or key,
                    classFile = s.classFile,
                    role = s.role,
                })
            end
        end
    end
    table.sort(signups, function(a, b)
        return (a.name or "") < (b.name or "")
    end)
    counts.signups = signups
    return counts
end

local function BuildPeerDigestSuffix(baseLen)
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local peers = bucket and bucket.peers
    if type(peers) ~= "table" then return "" end

    local now = time()
    local cutoff = now - (14 * 86400)
    local items = {}
    for k, rec in pairs(peers) do
        if type(k) == "string" and k ~= "" and not k:find("[%s:~|,]") and type(rec) == "table" then
            local ver = Safe.String(rec.version)
            local ts = tonumber(rec.updatedAt) or 0
            if ver and ver ~= "" and IsSaneRemoteSemVer(ver) and ts >= cutoff and Store and Store.guildRosterRanks and Store.guildRosterRanks[k] ~= nil then
                items[#items + 1] = { key = k, ver = ver, ts = ts }
            end
        end
    end
    if #items == 0 then return "" end
    if #items > 1 then
        table.sort(items, function(a, b)
            if a.ts ~= b.ts then return a.ts > b.ts end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    end

    local parts = {}
    local curLen = (baseLen or 12) + 1
    local count = 0
    for i = 1, math.min(8, #items) do
        local entry = items[i].key .. ":" .. items[i].ver
        local addLen = #entry + (count > 0 and 1 or 0)
        if (curLen + addLen) > 235 then
            break
        end
        parts[#parts + 1] = entry
        curLen = curLen + addLen
        count = count + 1
    end
    if count == 0 then return "" end
    return "~" .. table.concat(parts, ",")
end

local function ProcessGuildPeerDigest(digestStr, senderLookupKey)
    if type(digestStr) ~= "string" or digestStr == "" or not senderLookupKey then return end
    if not (Compat.IsInGuild and Compat.IsInGuild()) then return end
    if not IsSenderConfirmedInGuild(senderLookupKey) then return end

    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    if not bucket then return end
    bucket.peers = bucket.peers or {}

    local now = time()
    local gossipStamp = now - 600
    local processed = 0
    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local myFull = (type(resolvedSelf) == "table" and (resolvedSelf.fullName or resolvedSelf.displayName))
        or (type(resolvedSelf) == "string" and resolvedSelf ~= "" and resolvedSelf)
        or (Safe and Safe.String and UnitName and Safe.String(Safe.Call(UnitName, "player")))
        or ""
    local myKey = (myFull ~= "" and Compat.ParseCharacterFields) and select(1, Compat.ParseCharacterFields(myFull)) or nil

    for token in digestStr:gmatch("([^,]+)") do
        processed = processed + 1
        if processed > 10 then break end
        local lk, ver = token:match("^([^:%s~|,]+):([%d]+%.[%d]+%.[%d]+)$")
        if lk and lk ~= "" and lk ~= myKey and not Compat.IsMe(lk) and ver and IsSaneRemoteSemVer(ver) then
            local rosterRec = Store and Store.guildRosterRanks and Store.guildRosterRanks[lk]
            local inGuild = (rosterRec ~= nil) or (Compat.IsGuildMember and Compat.IsGuildMember(lk, nil, lk))
            if inGuild then
                local existing = bucket.peers[lk]
                local sr = Store and Store.socialByLookup and Store.socialByLookup[lk]
                local parsedDisp = (Compat.ParseCharacterFields and lk ~= "") and select(3, Compat.ParseCharacterFields(lk)) or nil
                local dispName = (rosterRec and type(rosterRec.displayName) == "string" and rosterRec.displayName ~= "" and rosterRec.displayName)
                    or (existing and type(existing.displayName) == "string" and existing.displayName ~= "" and existing.displayName)
                    or (existing and type(existing.name) == "string" and existing.name ~= "" and existing.name)
                    or (sr and type(sr.displayName) == "string" and sr.displayName ~= "" and sr.displayName)
                    or (sr and type(sr.name) == "string" and sr.name ~= "" and sr.name)
                    or (type(parsedDisp) == "string" and parsedDisp ~= "" and parsedDisp)
                    or lk
                if not Compat.IsMe(dispName) then
                    if type(existing) ~= "table" then
                        bucket.peers[lk] = {
                            displayName = dispName,
                            name = dispName,
                            lookupKey = lk,
                            version = ver,
                            updatedAt = gossipStamp,
                        }
                    elseif (tonumber(existing.updatedAt) or 0) < gossipStamp then
                        existing.version = ver
                        existing.updatedAt = gossipStamp
                        existing.lookupKey = lk
                        if dispName ~= lk or type(existing.displayName) ~= "string" or existing.displayName == "" then
                            existing.displayName = dispName
                            existing.name = dispName
                        end
                    end
                    if ns.Chat and ns.Chat.RecordPassiveSavedPeer then
                        ns.Chat:RecordPassiveSavedPeer(lk, dispName, ver, gossipStamp)
                    end
                end
            end
        end
    end
end

local HEARD_EVT_RELAY_TTL = 15

local function RecordHeardGuildEvtRelay(relayKey)
    if type(relayKey) ~= "string" or relayKey == "" then return end
    local nowMono = (GetTime and GetTime()) or time()
    Clan._heardGuildEvtSig = Clan._heardGuildEvtSig or {}
    Clan._heardGuildEvtSig[relayKey] = nowMono
    local count = 0
    for k, ts in pairs(Clan._heardGuildEvtSig) do
        if type(ts) ~= "number" or (nowMono - ts) > HEARD_EVT_RELAY_TTL then
            Clan._heardGuildEvtSig[k] = nil
        else
            count = count + 1
        end
    end
    if count > 120 then
        Clan._heardGuildEvtSig = { [relayKey] = nowMono }
    end
end

local function HasRecentGuildEvtRelay(relayKey)
    local cache = Clan._heardGuildEvtSig
    if not cache or type(relayKey) ~= "string" or relayKey == "" then return false end
    local ts = cache[relayKey]
    if type(ts) ~= "number" then return false end
    local nowMono = (GetTime and GetTime()) or time()
    if (nowMono - ts) <= HEARD_EVT_RELAY_TTL then
        return true
    end
    cache[relayKey] = nil
    return false
end

local function RecordHeardIntelRev(bucketKey, rev)
    if type(bucketKey) ~= "string" or bucketKey == "" then return end
    local numRev = tonumber(rev) or 0
    if numRev <= 0 then return end
    local nowMono = (GetTime and GetTime()) or time()
    Clan._heardIntelRev = Clan._heardIntelRev or {}
    local cur = Clan._heardIntelRev[bucketKey]
    if type(cur) == "table" and (nowMono - (cur.at or 0)) <= 15 then
        cur.rev = math.max(cur.rev or 0, numRev)
        cur.at = nowMono
    else
        Clan._heardIntelRev[bucketKey] = { rev = numRev, at = nowMono }
    end
end

local function GetRecentHeardIntelRev(bucketKey, sinceMono)
    local rec = Clan._heardIntelRev and Clan._heardIntelRev[bucketKey]
    if type(rec) ~= "table" or not rec.at then return 0 end
    local nowMono = (GetTime and GetTime()) or time()
    if rec.at >= (sinceMono or 0) and (nowMono - rec.at) <= 15 then
        return tonumber(rec.rev) or 0
    end
    return 0
end

local function OnAddonMessage(_, _, prefix, text, chatType, sender)
    if prefix ~= Clan.PREFIX then return end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if chatType ~= "GUILD" and chatType ~= "PARTY" and chatType ~= "RAID" and chatType ~= "INSTANCE_CHAT" and chatType ~= "WHISPER" then
        return
    end

    local cleanText = Safe.String(text)
    local cleanSender = Safe.String(sender)
    if not cleanText or not cleanSender or cleanText:find("%c") or cleanText:find("|", 1, true) then
        return
    end
    if Compat.IsMe(cleanSender) then return end

    local parsed = Compat.ParseCharacterName(cleanSender)
    if not parsed then return end

    local parts = SplitTilde(cleanText)
    local cmd = parts[1]

    -- Version discovery packets (allowed for PARTY/RAID/INSTANCE_CHAT/GUILD when versionCheck ~= false)
    if cmd == "VH" or cmd == "VR" then
        if chatType == "WHISPER" then return end
        if not (ns.db and ns.db.settings and ns.db.settings.versionCheck ~= false) then return end
        local remoteVer = parts[2]
        ProcessPeerVersion(parsed.displayName, parsed.lookupKey, remoteVer, chatType)
        if cmd == "VR" and chatType == "GUILD" and parts[3] and parts[3] ~= "" then
            ProcessGuildPeerDigest(parts[3], parsed.lookupKey)
        end

        if cmd == "VH" and IsSaneRemoteSemVer(ns.version) and IsSaneRemoteSemVer(remoteVer) and Compat.CompareSemVer(ns.version, remoteVer) >= 0 then
            local delay = 1.5 + math.random() * 2.5
            local targetChannel = chatType
            if targetChannel == "GUILD" and GetNumGuildMembers then
                local okCount, _, online = pcall(GetNumGuildMembers)
                local onlineCount = (okCount and Safe.Number(online)) or 1
                local chances = math.max(1, math.ceil(onlineCount / 40))
                if math.random(1, chances) ~= 1 then
                    return
                end
            end
            C_Timer.After(delay, function()
                local baseMsg = "VR~" .. ns.version
                local msg = baseMsg .. ((targetChannel == "GUILD") and BuildPeerDigestSuffix(#baseMsg) or "")
                TransmitAddonMessage(Clan, msg, targetChannel, true)
            end)
        end
        if chatType == "GUILD" then QueueClanEmit(0.8) end
        return
    end

    -- Legacy PING support
    if cmd and cmd:find("^PING:") then
        if chatType ~= "GUILD" or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return end
        local ver = cmd:match("^PING:(.*)$")
        ProcessPeerVersion(parsed.displayName, parsed.lookupKey, ver, chatType)
        QueueClanEmit(0.8)
        return
    end

    -- Group hourly instance cap synchronization
    if cmd == "ICAP" then
        if (chatType == "PARTY" or chatType == "RAID" or chatType == "INSTANCE_CHAT") and (ns.db and ns.db.settings and ns.db.settings.clanSync) then
            if ns.Group and ns.Group.ReceiveMemberInstanceCap then
                ns.Group:ReceiveMemberInstanceCap(parsed.lookupKey, tonumber(parts[2]) or 0, tonumber(parts[3]) or 5)
            end
        end
        return
    end

    -- External Allied / Friend LFG catchup query
    if cmd == "ALFGR" then
        if chatType ~= "WHISPER" or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
            return
        end
        if ns.Chat and ns.Chat.MarkPeerVerified then
            ns.Chat:MarkPeerVerified(parsed.displayName, nil, parts[2], "WHISPER")
        end
        if IsSaneRemoteSemVer(parts[2]) then
            ProcessPeerVersion(parsed.displayName, parsed.lookupKey, parts[2], "WHISPER")
        end
        local monoNow = GetTime and GetTime() or 0
        if (monoNow - (Clan.lastAlfgCatchupReplyAt or 0)) < 10 then
            return
        end
        local bucketNow = Store and Store.GetClanScopeData and Store:GetClanScopeData()
        local myDispNow, myKeyNow = ResolveSelfIdentity()
        local myLfgNow = bucketNow and bucketNow.lfg and myKeyNow and bucketNow.lfg[myKeyNow]
        if type(myLfgNow) == "table" and (time() - (myLfgNow.updatedAt or 0)) <= 1800 and C_Timer and C_Timer.After then
            Clan.lastAlfgCatchupReplyAt = monoNow
            local replyTarget = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(parsed.displayName)) or parsed.displayName
            local myGuildNow = Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or "", 24)
            local extPayload = ("ALFG~%s~%s~%s~%s~%s~%s~%d~%d~%s"):format(
                ns.version or "0.0.0",
                Compat.CleanPayloadField(myDispNow or myLfgNow.displayName or "", 26),
                myGuildNow,
                myLfgNow.mode or "LFG",
                myLfgNow.role or "ANY",
                Compat.CleanPayloadField(myLfgNow.activity or "", 30),
                tonumber(myLfgNow.keyLvl) or 0,
                tonumber(myLfgNow.ilvl) or 0,
                Compat.CleanPayloadField(myLfgNow.note or "", 30)
            )
            C_Timer.After(0.8 + math.random() * 1.2, function()
                SendExternalLFGPacket(Clan, extPayload, "WHISPER", replyTarget)
            end)
        end
        return
    end

    -- Cross-guild Allied / Friend / Group LFG exchange (strictly opt-in via clanSync)
    if cmd == "ALFG" or cmd == "ALFX" then
        if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
            return
        end
        if chatType == "WHISPER" and ns.Chat and ns.Chat.MarkPeerVerified then
            ns.Chat:MarkPeerVerified(parsed.displayName, nil, nil, chatType)
        end
        Clan.externalLFG = Clan.externalLFG or {}

        if cmd == "ALFX" then
            local originParsed = Compat.ParseCharacterName(parts[2] ~= "" and parts[2] or parsed.displayName)
            if originParsed and not Compat.IsMe(originParsed.displayName) then
                Clan.externalLFG[originParsed.lookupKey] = nil
                QueueClanEmit(0.5)
            end
            return
        end

        local ver = parts[2]
        local originRaw = Compat.CleanPayloadField(parts[3] or "", 30)
        local originGuild = Compat.CleanPayloadField(parts[4] or "", 28)
        local mode = (parts[5] == "LFM") and "LFM" or "LFG"
        local role = (parts[6] == "TANK" or parts[6] == "HEALER" or parts[6] == "DPS" or parts[6] == "ANY") and parts[6] or "ANY"
        local activity = Compat.CleanPayloadField(parts[7] or "", 40)
        local keyLvl = math.max(0, math.min(99, tonumber(parts[8]) or 0))
        local iLvl = math.max(0, math.min(2000, tonumber(parts[9]) or 0))
        local note = Compat.CleanPayloadField(parts[10] or "", 40)

        local originParsed = Compat.ParseCharacterName(originRaw ~= "" and originRaw or parsed.displayName)
        if not originParsed or Compat.IsMe(originParsed.displayName) then
            return
        end
        if IsSaneRemoteSemVer(ver) and chatType == "WHISPER" then
            ProcessPeerVersion(parsed.displayName, parsed.lookupKey, ver, "WHISPER")
        end

        local _, isAllied, isFriend, isWatchlist, resolvedGuild = Clan:GetPlayerRelationshipFlags(
            originParsed.lookupKey,
            originParsed.displayName,
            nil,
            originGuild
        )
        local finalGuild = (originGuild ~= "" and originGuild) or resolvedGuild
        local sig = mode .. "|" .. role .. "|" .. activity .. "|" .. keyLvl .. "|" .. note
        local existing = Clan.externalLFG[originParsed.lookupKey]
        local alreadyRelayed = existing and existing._sig == sig and (time() - (existing.updatedAt or 0)) < 60

        local extNow = time()
        Clan.externalLFG[originParsed.lookupKey] = {
            sourceType = "ALLY_LFG",
            lookupKey = originParsed.lookupKey,
            displayName = originParsed.displayName,
            guild = finalGuild,
            mode = mode,
            role = role,
            activity = activity ~= "" and activity or L["Dungeon"],
            keyLvl = keyLvl,
            ilvl = iLvl,
            note = note,
            isDungeon = IsDungeonLFGText(activity .. " " .. note, keyLvl > 0 and "DUNGEON" or nil),
            isFriend = isFriend,
            isWatchlist = isWatchlist,
            updatedAt = extNow,
            _sig = sig,
        }

        PruneAndBoundByTimestamp(Clan.externalLFG, Clan.MAX_EXTERNAL_LFG or 40, 1800, extNow)

        if chatType == "GUILD" then
            local monoT = GetTime and GetTime() or extNow
            Clan._heardGuildAlfgSig = Clan._heardGuildAlfgSig or {}
            for sk, sAt in pairs(Clan._heardGuildAlfgSig) do
                if type(sAt) ~= "number" or (monoT - sAt) > 90 then
                    Clan._heardGuildAlfgSig[sk] = nil
                end
            end
            Clan._heardGuildAlfgSig[sig] = monoT
        elseif chatType == "WHISPER" and isAllied and not alreadyRelayed and IsInGuild and IsInGuild() and (GetTime() - (Clan.lastAlfgRelayAt or 0)) >= 15 then
            Clan.lastAlfgRelayAt = GetTime()
            local relayPayload = cleanText
            local relaySig = sig
            local relayDelay = 1.0 + math.random() * 1.5
            C_Timer.After(relayDelay, function()
                local heardAt = Clan._heardGuildAlfgSig and Clan._heardGuildAlfgSig[relaySig]
                if heardAt and ((GetTime and GetTime() or 0) - heardAt) < 30 then
                    return
                end
                if not Clan:IsMessagingLocked() then
                    Clan:SendGuildSync(relayPayload)
                end
            end)
        end
        if not alreadyRelayed then
            local compRec = Store and Store.GetRecentCompanion and Store:GetRecentCompanion(originParsed.lookupKey)
            local srcBadge = (isFriend or isWatchlist) and L["Friends"]
                or (isAllied and L["Allied Clans"]
                or (compRec and L["PARTNER"] or L["Clan LFG"]))
            local summary = ("%s [%s] %s%s"):format(
                mode,
                role,
                keyLvl > 0 and ("+" .. keyLvl .. " ") or "",
                activity ~= "" and activity or L["Dungeon"]
            )
            Clan:MaybeNotifyClanLFG(
                originParsed.lookupKey,
                originParsed.displayName,
                nil,
                summary,
                activity,
                Clan.externalLFG[originParsed.lookupKey].isDungeon or mode == "LFG" or mode == "LFM",
                "ALLY_LFG",
                nil,
                srcBadge
            )
        end
        QueueClanEmit(0.6)
        return
    end

    if cmd == "ALM" then
        if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
            return
        end
        if not Clan:IsMemberAllianceAuthorized() then
            return
        end
        local senderGuild = Compat.CleanPayloadField(parts[2] or "", 32)
        local authorName = Compat.CleanPayloadField(parts[3] or "", 36)
        local classFile = parts[4]
        local msgText = Compat.CleanPayloadField(parts[5] or "", 140)
        local msgId = Compat.CleanPayloadField(parts[6] or "", 24)
        if authorName == "" or msgText == "" or Compat.IsMe(authorName) then
            return
        end
        if chatType == "GUILD" then
            if not IsSenderConfirmedInGuild(parsed.lookupKey) then
                return
            end
        elseif senderGuild == "" or not Clan:IsAlliedGuild(senderGuild) then
            return
        end

        local monoNow = GetTime and GetTime() or time()
        Clan.seenAllianceRelay = Clan.seenAllianceRelay or {}
        for k, seenAt in pairs(Clan.seenAllianceRelay) do
            if (monoNow - (seenAt or 0)) > 120 then
                Clan.seenAllianceRelay[k] = nil
            end
        end
        local dedupeKey = (msgId ~= "") and msgId or (senderGuild .. "|" .. authorName .. "|" .. msgText:sub(1, 32))
        if Clan.seenAllianceRelay[dedupeKey] then
            return
        end
        Clan.seenAllianceRelay[dedupeKey] = monoNow
        if chatType == "GUILD" then
            Clan._heardGuildAlmKey = Clan._heardGuildAlmKey or {}
            for ak, aAt in pairs(Clan._heardGuildAlmKey) do
                if type(aAt) ~= "number" or (monoNow - aAt) > 180 then
                    Clan._heardGuildAlmKey[ak] = nil
                end
            end
            Clan._heardGuildAlmKey[dedupeKey] = monoNow
        end

        if ns.Chat and ns.Chat.MarkPeerVerified then
            ns.Chat:MarkPeerVerified(parsed.displayName, nil, nil, "ALM")
            if authorName ~= "" then
                ns.Chat:MarkPeerVerified(authorName, nil, nil, "ALM")
            end
        end

        if ns.Chat and ns.Chat.ReceiveAllianceMessage then
            ns.Chat:ReceiveAllianceMessage(senderGuild, authorName, classFile, msgText, dedupeKey)
        end

        local myGuild = Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
        if chatType == "WHISPER" and senderGuild ~= myGuild and IsInGuild and IsInGuild() and (monoNow - (Clan.lastAlmRelayAt or 0)) >= 10 then
            Clan.lastAlmRelayAt = monoNow
            local relayPayload = cleanText
            local relayKey = dedupeKey
            local relayDelay = 0.8 + math.random() * 1.4
            C_Timer.After(relayDelay, function()
                if Clan._heardGuildAlmKey and Clan._heardGuildAlmKey[relayKey] then
                    return
                end
                if not Clan:IsMessagingLocked() then
                    Clan:SendGuildSync(relayPayload)
                end
            end)
        end
        return
    end

    -- All Clan Hub interactive features require explicit clanSync opt-in (and GUILD, except Allied event whispers).
    local isWhisperEventCmd = (chatType == "WHISPER") and (cmd == "EVT" or cmd == "EVS" or cmd == "DEL" or cmd == "SIG" or cmd == "AESH" or cmd == "AEVR")
    if (not (ns.db and ns.db.settings and ns.db.settings.clanSync)) or (chatType ~= "GUILD" and not isWhisperEventCmd) then
        return
    end

    local bucket = Store:GetClanScopeData()
    local now = time()

    if chatType == "GUILD" then
        local resolvedDisplay, resolvedLookup = ResolveForeverGuildSender(parsed.displayName, parsed.lookupKey)
        parsed.displayName = resolvedDisplay or parsed.displayName
        parsed.lookupKey = resolvedLookup or parsed.lookupKey
    end

    if ns.Chat and ns.Chat.MarkPeerVerified then
        ns.Chat:MarkPeerVerified(parsed.displayName, nil, nil, chatType)
    end

    if cmd == "TAG" or cmd == "REQ" then
        local ver, tagId, note = parts[2], parts[3], Compat.CleanPayloadField(parts[4] or "", 36)
        local peer = bucket.peers[parsed.lookupKey] or {}
        peer.displayName = parsed.displayName
        peer.lookupKey = parsed.lookupKey
        if IsSaneRemoteSemVer(ver) then
            peer.version = ver
            ProcessPeerVersion(parsed.displayName, parsed.lookupKey, ver, "GUILD")
        end
        peer.tag = IsValidTag(tagId) and tagId or "NONE"
        peer.note = note
        if parts[5] and IsValidProfession(parts[5]) then peer.prof1 = parts[5] end
        if parts[6] and IsValidProfession(parts[6]) then peer.prof2 = parts[6] end
        if parts[7] ~= nil then peer.craftNote = Compat.CleanPayloadField(parts[7], 40) end
        peer.updatedAt = now
        bucket.peers[parsed.lookupKey] = peer
        if cmd == "TAG" and (peer.tag == "LFG" or peer.tag == "MPLUS") then
            local isDng = (peer.tag == "MPLUS") or IsDungeonLFGText(note, nil)
            Clan:MaybeNotifyClanLFG(parsed.lookupKey, parsed.displayName, peer.classFile, note ~= "" and note or (L[peer.tag] or peer.tag), peer.tag, isDng, "TAG")
        end
        QueueClanEmit(0.6)

        if cmd == "REQ" and (GetTime() - (Clan.lastReqReplyAt or 0)) >= 15 then
            Clan.lastReqReplyAt = GetTime()
            local replyDelay = 0.8 + math.random() * 2.2
            C_Timer.After(replyDelay, function()
                local b = Store:GetClanScopeData()
                local myTag = IsValidTag(b.myTag) and b.myTag or "NONE"
                local myNote = Compat.CleanPayloadField(b.myNote or "", 36)
                local p1 = IsValidProfession(b.myProf1) and b.myProf1 or "NONE"
                local p2 = IsValidProfession(b.myProf2) and b.myProf2 or "NONE"
                local cNote = Compat.CleanPayloadField(b.myCraftNote or "", 40)
                Clan:SendGuildSync(("TAG~%s~%s~%s~%s~%s~%s"):format(ns.version or "0.0.0", myTag, myNote, p1, p2, cNote))

                local _, selfKey = ResolveSelfIdentity()
                local myLfg = b and b.lfg and selfKey and b.lfg[selfKey]
                if type(myLfg) == "table" and (time() - (myLfg.updatedAt or 0)) <= 1800 and C_Timer and C_Timer.After then
                    local reqSentAt = GetTime and GetTime() or 0
                    C_Timer.After(5.5 + math.random() * 1.5, function()
                        if Clan.isStoppedThisSession or Clan:IsMessagingLocked() then return end
                        if not (ns.db and ns.db.settings and ns.db.settings.clanSync) or not (IsInGuild and IsInGuild()) then return end
                        local monoNow = GetTime and GetTime() or 0
                        if (monoNow - (Clan.lastSyncSentAt or 0)) < (Clan.MIN_SEND_INTERVAL or 5) then return end
                        local b2 = Store and Store.GetClanScopeData and Store:GetClanScopeData()
                        local _, curKey = ResolveSelfIdentity()
                        local lfg2 = b2 and b2.lfg and curKey and b2.lfg[curKey]
                        if type(lfg2) ~= "table" or (time() - (lfg2.updatedAt or 0)) > 1800 then return end
                        local heardAt = Clan._heardGuildLfgKey and Clan._heardGuildLfgKey[curKey]
                        if heardAt and heardAt >= reqSentAt then return end
                        local lfgPayload = ("LFG~%s~%s~%s~%s~%d~%d~%s"):format(
                            ns.version or "0.0.0",
                            lfg2.mode or "LFG",
                            lfg2.role or "ANY",
                            Compat.CleanPayloadField(lfg2.activity or "", 40),
                            tonumber(lfg2.keyLvl) or 0,
                            tonumber(lfg2.ilvl) or 0,
                            Compat.CleanPayloadField(lfg2.note or "", 44)
                        )
                        if Clan:SendGuildSync(lfgPayload) then
                            Clan._heardGuildLfgKey = Clan._heardGuildLfgKey or {}
                            Clan._heardGuildLfgKey[curKey] = GetTime and GetTime() or monoNow
                        end
                    end)
                end
            end)
        end

    elseif cmd == "LFG" then
        Clan._heardGuildLfgKey = Clan._heardGuildLfgKey or {}
        Clan._heardGuildLfgKey[parsed.lookupKey] = GetTime and GetTime() or now
        local ver, mode, role, activity = parts[2], parts[3], parts[4], Compat.CleanPayloadField(parts[5] or "", 40)
        local keyLvl = math.max(0, math.min(99, tonumber(parts[6]) or 0))
        local iLvl = math.max(0, math.min(2000, tonumber(parts[7]) or 0))
        local note = Compat.CleanPayloadField(parts[8] or "", 44)
        if IsSaneRemoteSemVer(ver) then
            ProcessPeerVersion(parsed.displayName, parsed.lookupKey, ver, "GUILD")
        end
        bucket.lfg = bucket.lfg or {}
        local cleanMode = (mode == "LFM") and "LFM" or "LFG"
        local cleanRole = (role == "TANK" or role == "HEALER" or role == "DPS" or role == "ANY") and role or "ANY"
        local isDng = IsDungeonLFGText(activity .. " " .. note, keyLvl > 0 and "DUNGEON" or nil)
        bucket.lfg[parsed.lookupKey] = {
            lookupKey = parsed.lookupKey,
            displayName = parsed.displayName,
            mode = cleanMode,
            role = cleanRole,
            activity = activity ~= "" and activity or L["Dungeon"],
            keyLvl = keyLvl,
            ilvl = iLvl,
            note = note,
            isDungeon = isDng,
            updatedAt = now,
        }
        local summary = ("%s [%s] %s%s"):format(cleanMode, cleanRole, keyLvl > 0 and ("+" .. keyLvl .. " ") or "", activity)
        Clan:MaybeNotifyClanLFG(parsed.lookupKey, parsed.displayName, nil, summary, activity, isDng or cleanMode == "LFG" or cleanMode == "LFM", "LFG")
        QueueClanEmit(0.5)

    elseif cmd == "LFX" then
        if bucket.lfg then
            bucket.lfg[parsed.lookupKey] = nil
        end
        QueueClanEmit(0.5)

    elseif cmd == "AESH" then
        if chatType ~= "WHISPER" then return end
        local myGuildName = (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
        local myGuildKey = NormalizeGuildKey(myGuildName)
        if myGuildKey == "" then return end
        local senderGuild = Compat.CleanPayloadField(parts[2] or "", 40)
        local targetGuild = Compat.CleanPayloadField(parts[3] or "", 40)
        local senderGKey = NormalizeGuildKey(senderGuild)
        local targetGKey = NormalizeGuildKey(targetGuild)
        if senderGKey == "" or senderGKey == myGuildKey then return end
        if targetGKey ~= "" and targetGKey ~= myGuildKey then return end

        local dipEntry = bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[senderGKey]
        if not dipEntry or dipEntry.stance ~= "ALLY" then return end

        local isClanW, _, _, _, knownGuild = Clan:GetPlayerRelationshipFlags(parsed.lookupKey, parsed.displayName)
        if isClanW then return end
        if knownGuild and knownGuild ~= "" and NormalizeGuildKey(knownGuild) ~= senderGKey then
            return
        end

        local flag = (parts[4] == "1")
        local authorName = Compat.CleanPayloadField(parts[5] or parsed.displayName or "", 32)
        local wasMutual = Clan:IsAlliedEventSharingMutual(senderGuild)
        local changed = (dipEntry.peerShareEvents ~= flag) or (authorName ~= "" and dipEntry.peerApprovedBy ~= authorName)
        dipEntry.peerShareEvents = flag
        if authorName ~= "" then
            dipEntry.peerApprovedBy = authorName
        end
        dipEntry.peerApprovedAt = now
        dipEntry.updatedAt = now

        local myTok = ComputeGuildScopeToken()
        if myTok ~= "" then
            EnqueueIntelPacket(("AEOK~%s~%s~%s~%s"):format(
                myTok,
                senderGKey:sub(1, 40),
                flag and "1" or "0",
                authorName
            ))
        end

        local isNowMutual = Clan:IsAlliedEventSharingMutual(senderGuild)
        if changed and isNowMutual and not wasMutual and (dipEntry.name or senderGuild) ~= "" then
            ns:Print("%s", string.format(L["Allied Calendar & Event sharing with <%s> is now mutually authorized!"], dipEntry.name or senderGuild))
        end
        ns:Emit("CLAN_UPDATED")
        ns:Emit("CLAN_DIPLOMACY_UPDATED")

        local monoNow = GetTime and GetTime() or 0
        Clan._lastAeshReplyAt = Clan._lastAeshReplyAt or {}
        if flag and dipEntry.shareEvents == true and (monoNow - (Clan._lastAeshReplyAt[senderGKey] or 0)) >= 20 then
            Clan._lastAeshReplyAt[senderGKey] = monoNow
            local replyTarget = parsed.displayName
            local mySelfName = Compat.CleanPayloadField(ResolveSelfIdentity() or "", 32)
            local allyGName = Compat.CleanPayloadField(dipEntry.name or senderGuild, 40)
            local cleanMyG = Compat.CleanPayloadField(myGuildName, 40)
            C_Timer.After(0.6 + math.random() * 0.6, function()
                if Clan.isStoppedThisSession or Clan:IsMessagingLocked() or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
                    return
                end
                local aeshBack = ("AESH~%s~%s~1~%s"):format(cleanMyG, allyGName, mySelfName)
                SendExternalLFGPacket(Clan, aeshBack, "WHISPER", replyTarget)
            end)
            C_Timer.After(5.8 + math.random() * 0.6, function()
                if Clan.isStoppedThisSession or Clan:IsMessagingLocked() or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
                    return
                end
                SendExternalLFGPacket(Clan, "AEVR~" .. cleanMyG, "WHISPER", replyTarget)
            end)
        end

    elseif cmd == "AEVR" then
        if chatType ~= "WHISPER" then return end
        local myGuildName = (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
        local myGuildKey = NormalizeGuildKey(myGuildName)
        if myGuildKey == "" then return end
        local senderGuild = Compat.CleanPayloadField(parts[2] or "", 40)
        local senderGKey = NormalizeGuildKey(senderGuild)
        if senderGKey == "" or senderGKey == myGuildKey then return end
        if not Clan:IsAlliedEventSharingMutual(senderGuild) then return end

        local isClanW, _, _, _, knownGuild = Clan:GetPlayerRelationshipFlags(parsed.lookupKey, parsed.displayName)
        if isClanW then return end
        if knownGuild and knownGuild ~= "" and NormalizeGuildKey(knownGuild) ~= senderGKey then
            return
        end

        local monoNow = GetTime and GetTime() or 0
        Clan._lastAevrReplyAt = Clan._lastAevrReplyAt or {}
        local replyKey = parsed.lookupKey or senderGKey
        if (monoNow - (Clan._lastAevrReplyAt[replyKey] or 0)) < 15 then
            return
        end
        Clan._lastAevrReplyAt[replyKey] = monoNow

        local candidates = {}
        for _, e in pairs(bucket.events or {}) do
            if type(e) == "table" and not e.isAlliedEvent and e.isOpen ~= false and e.shareAllies ~= false and e.id and e.title then
                table.insert(candidates, e)
            end
        end
        table.sort(candidates, function(a, b)
            local ua, ub = (a.updatedAt or 0), (b.updatedAt or 0)
            if ua ~= ub then return ua > ub end
            return tostring(a.id or a.title or "") < tostring(b.id or b.title or "")
        end)

        local cleanMyG = Compat.CleanPayloadField(myGuildName, 40)
        local replyTarget = parsed.displayName
        local limit = math.min(3, #candidates)
        for i = 1, limit do
            local ev = candidates[i]
            local evtPkt = ("EVT~%s~%s~%s~%s~%d~%d~%d~%d~%s~%s~1"):format(
                Compat.CleanPayloadField(ev.id, 16),
                ev.category or "DUNGEON",
                Compat.CleanPayloadField(ev.title or "", 40),
                Compat.CleanPayloadField(ev.whenText or L["Now"], 24),
                tonumber(ev.needT) or 0,
                tonumber(ev.needH) or 0,
                tonumber(ev.needD) or 0,
                tonumber(ev.minLvl) or 0,
                ev.isOpen ~= false and "1" or "0",
                cleanMyG
            )
            local delay = ((i - 1) * 5.4) + 0.5 + math.random() * 0.5
            C_Timer.After(delay, function()
                if Clan.isStoppedThisSession or Clan:IsMessagingLocked() or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then
                    return
                end
                SendExternalLFGPacket(Clan, evtPkt, "WHISPER", replyTarget)
            end)
        end

    elseif cmd == "EVT" then
        local myGuildName = (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
        local myGuildKey = NormalizeGuildKey(myGuildName)
        local originGuild = Compat.CleanPayloadField(parts[11] or "", 40)
        local shareAllies = (parts[12] ~= "0")
        local relayCreator = Compat.CleanPayloadField(parts[13] or "", 32)
        local eventId = Compat.CleanPayloadField(parts[2] or "", 16)
        local cat = parts[3]
        local title = Compat.CleanPayloadField(parts[4] or "", 40)
        local whenText = Compat.CleanPayloadField(parts[5] or "", 24)
        local nT = math.max(0, math.min(5, tonumber(parts[6]) or 0))
        local nH = math.max(0, math.min(10, tonumber(parts[7]) or 0))
        local nD = math.max(0, math.min(30, tonumber(parts[8]) or 0))
        local nMinLvl = math.max(0, math.min(100, tonumber(parts[9]) or 0))
        local isOpen = parts[10] ~= "0"

        local existing = bucket.events[eventId]
        local effGuild = originGuild
        local isAlliedEvent = false
        local effCreator = parsed.displayName
        local effCreatorKey = parsed.lookupKey

        if chatType == "WHISPER" then
            local isClanW, isAlliedW, _, _, knownGuild = Clan:GetPlayerRelationshipFlags(parsed.lookupKey, parsed.displayName)
            if effGuild == "" and knownGuild and knownGuild ~= "" then
                effGuild = Compat.CleanPayloadField(knownGuild, 40)
            end
            if knownGuild and knownGuild ~= "" and effGuild ~= "" and NormalizeGuildKey(knownGuild) ~= NormalizeGuildKey(effGuild) then
                return
            end
            local effGKey = NormalizeGuildKey(effGuild)
            isAlliedEvent = ((effGKey ~= "" and myGuildKey ~= "" and effGKey ~= myGuildKey) or (isAlliedW == true and not isClanW)) and true or false
            if isAlliedEvent then
                if effGKey == "" or not shareAllies or not Clan:IsAlliedEventSharingMutual(effGuild) then
                    return
                end
                if not isAlliedW and knownGuild and knownGuild ~= "" then
                    return
                end
            elseif not isClanW then
                return
            end
        else
            local originKey = NormalizeGuildKey(effGuild)
            if originKey ~= "" and myGuildKey ~= "" and originKey ~= myGuildKey then
                if not IsSenderConfirmedInGuild(parsed.lookupKey) or not shareAllies or not Clan:IsAlliedEventSharingMutual(effGuild) then
                    return
                end
                isAlliedEvent = true
                if relayCreator ~= "" and Compat.ParseCharacterName then
                    local cp = Compat.ParseCharacterName(relayCreator)
                    effCreator = (cp and cp.displayName) or relayCreator
                    effCreatorKey = (cp and cp.lookupKey) or (existing and existing.creatorKey) or parsed.lookupKey
                else
                    effCreator = (existing and existing.creator) or effGuild
                    effCreatorKey = (existing and existing.creatorKey) or parsed.lookupKey
                end
            else
                if effGuild == "" and myGuildName ~= "" then
                    effGuild = Compat.CleanPayloadField(myGuildName, 40)
                end
            end
            if eventId ~= "" then
                RecordHeardGuildEvtRelay("EVT:" .. eventId)
            end
        end

        if eventId ~= "" and IsValidCategory(cat) and title ~= "" then
            bucket.events[eventId] = {
                id = eventId,
                category = cat,
                title = title,
                whenText = whenText ~= "" and whenText or L["Now"],
                needT = nT,
                needH = nH,
                needD = nD,
                minLvl = nMinLvl,
                isOpen = isOpen,
                shareAllies = shareAllies,
                originGuild = (effGuild ~= "" and effGuild) or (existing and existing.originGuild) or nil,
                isAlliedEvent = isAlliedEvent or (existing and existing.isAlliedEvent) or nil,
                creator = effCreator,
                creatorKey = effCreatorKey,
                createdAt = existing and existing.createdAt or now,
                updatedAt = now,
                signups = existing and existing.signups or {},
            }
            if chatType == "WHISPER" and isAlliedEvent and effGuild ~= "" then
                local relayKey = "EVT:" .. eventId
                local relayPayload = ("EVT~%s~%s~%s~%s~%d~%d~%d~%d~%s~%s~1~%s"):format(
                    eventId,
                    cat,
                    title,
                    whenText,
                    nT,
                    nH,
                    nD,
                    nMinLvl,
                    isOpen and "1" or "0",
                    Compat.CleanPayloadField(effGuild, 40),
                    Compat.CleanPayloadField(effCreator or "", 32)
                ):sub(1, Clan.MAX_PAYLOAD_BYTES or 240)
                C_Timer.After(0.9 + math.random() * 1.4, function()
                    if HasRecentGuildEvtRelay(relayKey) then
                        return
                    end
                    if not Clan:IsMessagingLocked() then
                        EnqueueIntelPacket(relayPayload)
                    end
                end)
            end
            if isOpen and not existing then
                local isDng = IsDungeonLFGText(title, cat)
                local srcOv = isAlliedEvent and (effGuild ~= "" and effGuild or L["Allied Clans"]) or nil
                local didLfg = Clan:MaybeNotifyClanLFG(effCreatorKey, effCreator, nil, title .. " (" .. (whenText ~= "" and whenText or L["Now"]) .. ")", title, isDng, "EVT", nil, srcOv)
                local s = ns.db and ns.db.settings
                if not didLfg and s and s.clanEventAlertEnabled == true and not Compat.IsMe(effCreator) then
                    local evtFocusSil = (Compat.IsFocusSilenced and Compat.IsFocusSilenced(effCreatorKey or effCreator)) == true
                    local evtWhen = whenText ~= "" and whenText or L["Now"]
                    local openLink = "|Haddon:SCentral:clanevt:" .. eventId .. "|h|cff58a6ff[" .. L["Open"] .. "]|r|h"
                    if not evtFocusSil then
                        ns:Print("%s", ("|cff58a6ff[%s]|r %s: %s (%s) %s"):format(srcOv or L["Guild Event"], effCreator, title, evtWhen, openLink))
                        if s.clanLfgAlertSound ~= false then
                            PlayClanAlertSound(Clan, SOUNDKIT and (SOUNDKIT.MAP_PING or 3175))
                        end
                        Clan:IncrementNotificationCount(1)
                    end
                    local evtCreatorRow = effCreatorKey and ns.Store and ((ns.Store.socialByLookup and ns.Store.socialByLookup[effCreatorKey]) or (ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[effCreatorKey])) or nil
                    ns:Emit("ADDON_MESSAGE_NOTIFY", {
                        id = "clanevt:" .. eventId,
                        kind = "CLAN_EVENT",
                        sourceTag = srcOv or L["Guild Event"],
                        sender = effCreator,
                        senderClass = evtCreatorRow and evtCreatorRow.classFile or nil,
                        lookupKey = effCreatorKey,
                        text = title .. " (" .. evtWhen .. ")",
                        eventId = eventId,
                        ts = now,
                        priority = 1,
                    })
                end
            end
            QueueClanEmit(0.6)
        end

    elseif cmd == "EVS" then
        local eventId = Compat.CleanPayloadField(parts[2] or "", 16)
        local evt = bucket.events[eventId]
        if evt then
            local canEvtMod = (evt.creatorKey == parsed.lookupKey)
            if evt.isAlliedEvent and evt.originGuild and evt.originGuild ~= "" and Clan:IsAlliedEventSharingMutual(evt.originGuild) then
                if chatType == "GUILD" then
                    if IsSenderConfirmedInGuild(parsed.lookupKey) then
                        RecordHeardGuildEvtRelay("EVS:" .. eventId .. ":" .. (parts[3] ~= "0" and "1" or "0"))
                        canEvtMod = true
                    end
                elseif chatType == "WHISPER" then
                    local isClanW, _, _, _, knownGuild = Clan:GetPlayerRelationshipFlags(parsed.lookupKey, parsed.displayName)
                    if not isClanW and ((knownGuild and knownGuild ~= "" and NormalizeGuildKey(knownGuild) == NormalizeGuildKey(evt.originGuild)) or (evt.creatorKey == parsed.lookupKey)) then
                        canEvtMod = true
                    end
                end
            elseif not canEvtMod and chatType == "GUILD" then
                local pol = Clan:GetGuildHierarchyPolicy()
                canEvtMod = IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.eventModMode, pol.eventModMaxRank)
            end
            if canEvtMod then
                local newState = parts[3] ~= "0"
                evt.isOpen = newState
                evt.updatedAt = now
                if chatType == "WHISPER" and evt.isAlliedEvent then
                    local rKey = "EVS:" .. eventId .. ":" .. (newState and "1" or "0")
                    local rPay = ("EVS~%s~%s"):format(eventId, newState and "1" or "0")
                    C_Timer.After(0.8 + math.random() * 1.2, function()
                        if HasRecentGuildEvtRelay(rKey) then return end
                        if not Clan:IsMessagingLocked() then
                            EnqueueIntelPacket(rPay)
                        end
                    end)
                end
                QueueClanEmit(0.6)
            end
        end

    elseif cmd == "PRF" then
        local p1, p2, cNote = parts[2], parts[3], Compat.CleanPayloadField(parts[4] or "", 40)
        local r1 = Compat.CleanPayloadField(parts[5] or "", 12)
        local r2 = Compat.CleanPayloadField(parts[6] or "", 12)
        local peer = bucket.peers[parsed.lookupKey] or {
            displayName = parsed.displayName,
            lookupKey = parsed.lookupKey,
            tag = "NONE",
            note = "",
        }
        peer.prof1 = IsValidProfession(p1) and p1 or "NONE"
        peer.prof2 = IsValidProfession(p2) and p2 or "NONE"
        peer.prof1Rank = r1
        peer.prof2Rank = r2
        peer.craftNote = cNote
        peer.updatedAt = now
        bucket.peers[parsed.lookupKey] = peer
        QueueClanEmit(0.8)

    elseif cmd == "SIG" then
        local eventId = Compat.CleanPayloadField(parts[2] or "", 16)
        local role = parts[3]
        local classFile = Compat.CleanPayloadField(parts[4] or "", 16)
        local sigGuild = Compat.CleanPayloadField(parts[5] or "", 28)
        local relSigner = Compat.CleanPayloadField(parts[6] or "", 32)
        local evt = (chatType == "WHISPER") and (bucket.events and bucket.events[eventId]) or EnsureEventRecord(bucket, eventId)
        if chatType == "WHISPER" and not evt then
            return
        end

        local signerKey = parsed.lookupKey
        local signerName = parsed.displayName
        local signerGuild = sigGuild
        local relayNeeded = false

        if chatType == "WHISPER" then
            local isClanW, isAlliedW, _, _, knownGuild = Clan:GetPlayerRelationshipFlags(parsed.lookupKey, parsed.displayName)
            if signerGuild == "" and knownGuild and knownGuild ~= "" then
                signerGuild = Compat.CleanPayloadField(knownGuild, 28)
            end
            if isClanW then
                signerGuild = signerGuild ~= "" and signerGuild or Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or "", 28)
            else
                if (not evt.isAlliedEvent) and evt.shareAllies == false then
                    return
                end
                if knownGuild and knownGuild ~= "" then
                    if not isAlliedW then return end
                    if sigGuild ~= "" and NormalizeGuildKey(knownGuild) ~= NormalizeGuildKey(sigGuild) then
                        return
                    end
                    if not Clan:IsAlliedEventSharingMutual(knownGuild) then
                        return
                    end
                else
                    if sigGuild == "" or not Clan:IsAlliedEventSharingMutual(sigGuild) then
                        return
                    end
                end
                relayNeeded = true
            end
            evt.signups = evt.signups or {}
        elseif relSigner ~= "" then
            local myGuildName = (Store.guildInfo and Store.guildInfo.name) or Safe.String(Safe.Call(GetGuildInfo, "player")) or ""
            local myGKey = NormalizeGuildKey(myGuildName)
            local sigGKey = NormalizeGuildKey(sigGuild)
            if not IsSenderConfirmedInGuild(parsed.lookupKey) or sigGKey == "" or sigGKey == myGKey or not Clan:IsAlliedEventSharingMutual(sigGuild) then
                return
            end
            if Compat.ParseCharacterName then
                local rp = Compat.ParseCharacterName(relSigner)
                if not rp or not rp.lookupKey then return end
                signerKey = rp.lookupKey
                signerName = rp.displayName or relSigner
            else
                return
            end
        elseif signerGuild == "" then
            signerGuild = Compat.CleanPayloadField((Store.guildInfo and Store.guildInfo.name) or "", 28)
        end

        if chatType == "GUILD" and eventId ~= "" and signerKey ~= "" and IsValidRole(role) then
            RecordHeardGuildEvtRelay("SIG:" .. eventId .. ":" .. signerKey .. ":" .. role)
        end

        if evt and IsValidRole(role) then
            if role == "DECLINE" then
                evt.signups[signerKey] = nil
            else
                evt.signups[signerKey] = {
                    name = signerName,
                    classFile = classFile ~= "" and classFile or nil,
                    role = role,
                    guild = (signerGuild ~= "" and signerGuild) or nil,
                    updatedAt = now,
                }
            end
            evt.updatedAt = now
            if relayNeeded and eventId ~= "" and signerKey ~= "" then
                local rKey = "SIG:" .. eventId .. ":" .. signerKey .. ":" .. role
                local rPay = ("SIG~%s~%s~%s~%s~%s"):format(
                    eventId,
                    role,
                    classFile,
                    Compat.CleanPayloadField(signerGuild or "", 28),
                    Compat.CleanPayloadField(signerName or "", 32)
                ):sub(1, Clan.MAX_PAYLOAD_BYTES or 240)
                C_Timer.After(0.8 + math.random() * 1.2, function()
                    if Clan._heardGuildEvtSig and Clan._heardGuildEvtSig[rKey] then return end
                    if not Clan:IsMessagingLocked() then
                        EnqueueIntelPacket(rPay)
                    end
                end)
            end
            local _, myKey = ResolveSelfIdentity()
            local s = ns.db and ns.db.settings
            if myKey and evt.creatorKey == myKey and not Compat.IsMe(signerName) and s and s.clanSignupAlertEnabled ~= false then
                local cdKey = (signerKey or "") .. ":" .. eventId
                local monoNow = GetTime and GetTime() or time()
                Clan.signupAlertCooldowns = Clan.signupAlertCooldowns or {}
                for sk, sAt in pairs(Clan.signupAlertCooldowns) do
                    if type(sAt) ~= "number" or (monoNow - sAt) > 60 then
                        Clan.signupAlertCooldowns[sk] = nil
                    end
                end
                if (monoNow - (Clan.signupAlertCooldowns[cdKey] or 0)) >= 15 then
                    Clan.signupAlertCooldowns[cdKey] = monoNow
                    local sigFocusSil = (Compat.IsFocusSilenced and Compat.IsFocusSilenced(signerKey or signerName)) == true
                    local roleLbl = L[role] or role
                    local evtName = (evt.title and evt.title ~= "") and evt.title or eventId
                    local msgBody = string.format(L["%s signed (%s): %s"], signerName, roleLbl, evtName)
                    local openLink = "|Haddon:SCentral:clanevt:" .. eventId .. "|h|cff58a6ff[" .. L["Open"] .. "]|r|h"
                    if not sigFocusSil then
                        ns:Print("%s", "|cff3fb950[" .. L["Event Signup"] .. "]|r " .. msgBody .. " " .. openLink)
                        if s.chatSound ~= false then
                            PlayClanAlertSound(Clan, SOUNDKIT and (SOUNDKIT.MAP_PING or 3175))
                        end
                        Clan:IncrementNotificationCount(1)
                    end
                    ns:Emit("ADDON_MESSAGE_NOTIFY", {
                        id = "sig:" .. cdKey .. ":" .. tostring(now),
                        kind = "CLAN_SIGNUP",
                        sourceTag = L["Event Signup"],
                        sender = signerName,
                        senderClass = classFile ~= "" and classFile or nil,
                        lookupKey = signerKey,
                        text = msgBody,
                        eventId = eventId,
                        ts = now,
                        priority = 2,
                    })
                end
            end
            QueueClanEmit(0.5)
        end

    elseif cmd == "DEL" then
        local eventId = Compat.CleanPayloadField(parts[2] or "", 16)
        local evt = bucket.events[eventId]
        if evt then
            local canEvtDel = (evt.creatorKey == parsed.lookupKey)
            if evt.isAlliedEvent and evt.originGuild and evt.originGuild ~= "" and Clan:IsAlliedEventSharingMutual(evt.originGuild) then
                if chatType == "GUILD" then
                    if IsSenderConfirmedInGuild(parsed.lookupKey) then
                        RecordHeardGuildEvtRelay("DEL:" .. eventId)
                        canEvtDel = true
                    end
                elseif chatType == "WHISPER" then
                    local isClanW, _, _, _, knownGuild = Clan:GetPlayerRelationshipFlags(parsed.lookupKey, parsed.displayName)
                    if not isClanW and ((knownGuild and knownGuild ~= "" and NormalizeGuildKey(knownGuild) == NormalizeGuildKey(evt.originGuild)) or (evt.creatorKey == parsed.lookupKey)) then
                        canEvtDel = true
                    end
                end
            elseif not canEvtDel and chatType == "GUILD" then
                local pol = Clan:GetGuildHierarchyPolicy()
                canEvtDel = IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.eventModMode, pol.eventModMaxRank)
            end
            if canEvtDel then
                local wasAlliedWhisper = (chatType == "WHISPER" and evt.isAlliedEvent)
                bucket.events[eventId] = nil
                if wasAlliedWhisper then
                    local rKey = "DEL:" .. eventId
                    local rPay = "DEL~" .. eventId
                    C_Timer.After(0.8 + math.random() * 1.2, function()
                        if HasRecentGuildEvtRelay(rKey) then return end
                        if not Clan:IsMessagingLocked() then
                            EnqueueIntelPacket(rPay)
                        end
                    end)
                end
                QueueClanEmit(0.5)
            end
        end

    elseif cmd == "ABS" or cmd == "POL" or cmd == "PVT" or cmd == "PDL" or cmd == "GRC" or cmd == "SPR" then
        if chatType == "GUILD" and Clan._HandleCommunityPacket then
            Clan:_HandleCommunityPacket(cmd, parts, parsed, bucket, now)
        end

    elseif cmd == "CINF" or cmd == "CINF2" or cmd == "CDIP" or cmd == "CDEL" or cmd == "CREQ" or cmd == "CHIR" or cmd == "ALLC" or cmd == "AEOK" then
        -- Strict multi-layer anti-leakage guard: scope token + active guild roster verification
        local myTok = ComputeGuildScopeToken()
        local pktTok = parts[2] or ""
        if myTok == "" or pktTok ~= myTok or not IsSenderConfirmedInGuild(parsed.lookupKey) then
            return
        end

        if cmd == "AEOK" then
            local gKey = NormalizeGuildKey(parts[3] or "")
            local flag = (parts[4] == "1")
            local authorName = Compat.CleanPayloadField(parts[5] or "", 32)
            local cur = gKey ~= "" and bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[gKey]
            if cur and cur.stance == "ALLY" then
                cur.peerShareEvents = flag
                if authorName ~= "" then
                    cur.peerApprovedBy = authorName
                end
                cur.peerApprovedAt = now
                cur.updatedAt = now
                ns:Emit("CLAN_UPDATED")
                ns:Emit("CLAN_DIPLOMACY_UPDATED")
            end
            return
        elseif cmd == "ALLC" then
            local canAll = IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, "LEADER", 0)
                or (bucket.alliance and bucket.alliance.managers and bucket.alliance.managers[parsed.lookupKey] == true)
            if not canAll then
                return
            end
            local rev = tonumber(parts[3]) or 0
            RecordHeardIntelRev("allc", rev)
            bucket.alliance = bucket.alliance or {}
            if rev >= (bucket.alliance.rev or 0) then
                bucket.alliance.enabled = (parts[4] == "1")
                bucket.alliance.accessMode = (parts[5] == "ALL") and "ALL" or "WHITELIST"
                bucket.alliance.name = Compat.CleanPayloadField(parts[6] or "", 40)
                bucket.alliance.token = Compat.CleanPayloadField(parts[7] or "", 32)
                bucket.alliance.rev = rev
                bucket.alliance.updatedAt = now
                ns:Emit("CLAN_UPDATED")
                ns:Emit("ALLIANCE_UPDATED")
            end
            return
        elseif cmd == "CHIR" then
            if not IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, "LEADER", 0) then
                return
            end
            local rev = tonumber(parts[3]) or 0
            RecordHeardIntelRev("hir", rev)
            local h = bucket.hierarchy or {}
            if rev >= (h.rev or 0) then
                local dMode = (parts[4] == "OFFICERS" or parts[4] == "RANK") and parts[4] or "LEADER"
                local dMax = math.max(0, math.min(9, tonumber(parts[5]) or 1))
                local iMode = (parts[6] == "LEADER" or parts[6] == "RANK" or parts[6] == "ALL") and parts[6] or "OFFICERS"
                local iMax = math.max(0, math.min(9, tonumber(parts[7]) or 1))
                local eMode = (parts[8] == "LEADER" or parts[8] == "RANK") and parts[8] or "OFFICERS"
                local eMax = math.max(0, math.min(9, tonumber(parts[9]) or 1))
                local aMin = tonumber(parts[10])
                aMin = (aMin and aMin >= 0 and aMin <= 9) and aMin or -1
                bucket.hierarchy = {
                    rev = rev,
                    updatedAt = now,
                    updatedBy = parsed.displayName,
                    diplomacyMode = dMode,
                    diplomacyMaxRank = dMax,
                    infoMode = iMode,
                    infoMaxRank = iMax,
                    eventModMode = eMode,
                    eventModMaxRank = eMax,
                    allianceMinRank = aMin,
                }
                bucket.clanInfo = bucket.clanInfo or {}
                bucket.clanInfo.editMode = (iMode == "ALL") and "ALL" or "OFFICERS"
                ns:Emit("CLAN_UPDATED")
                ns:Emit("CLAN_DIPLOMACY_UPDATED")
                ns:Emit("CLAN_HIERARCHY_UPDATED")
            end
        elseif cmd == "CINF" then
            local pol = Clan:GetGuildHierarchyPolicy()
            if not IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.infoMode, pol.infoMaxRank) then
                return
            end
            local ver = parts[3]
            local rev = tonumber(parts[4]) or 0
            RecordHeardIntelRev("info", rev)
            local editMode = (parts[5] == "ALL") and "ALL" or "OFFICERS"
            local summary = Compat.CleanPayloadField(parts[6] or "", 60)
            local schedule = Compat.CleanPayloadField(parts[7] or "", 55)
            if IsSaneRemoteSemVer(ver) then
                ProcessPeerVersion(parsed.displayName, parsed.lookupKey, ver, "GUILD")
            end
            bucket.clanInfo = bucket.clanInfo or {}
            if rev >= (bucket.clanInfo.rev or 0) then
                bucket.clanInfo.rev = rev
                bucket.clanInfo.editMode = editMode
                bucket.clanInfo.summary = summary
                bucket.clanInfo.schedule = schedule
                bucket.clanInfo.updatedAt = now
                bucket.clanInfo.updatedBy = parsed.displayName
                ns:Emit("CLAN_UPDATED")
                ns:Emit("CLAN_DIPLOMACY_UPDATED")
            end
        elseif cmd == "CINF2" then
            local pol = Clan:GetGuildHierarchyPolicy()
            if not IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.infoMode, pol.infoMaxRank) then
                return
            end
            local rev = tonumber(parts[3]) or 0
            local rules = Compat.CleanPayloadField(parts[4] or "", 115)
            local contacts = Compat.CleanPayloadField(parts[5] or "", 60)
            bucket.clanInfo = bucket.clanInfo or {}
            if rev >= (bucket.clanInfo.rev or 0) then
                bucket.clanInfo.rev = rev
                bucket.clanInfo.rules = rules
                bucket.clanInfo.contacts = contacts
                bucket.clanInfo.updatedAt = now
                bucket.clanInfo.updatedBy = parsed.displayName
                ns:Emit("CLAN_UPDATED")
                ns:Emit("CLAN_DIPLOMACY_UPDATED")
            end
        elseif cmd == "CDIP" then
            local pol = Clan:GetGuildHierarchyPolicy()
            local canFullDip = IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.diplomacyMode, pol.diplomacyMaxRank)
            local isAllMgr = (bucket.alliance and bucket.alliance.managers and bucket.alliance.managers[parsed.lookupKey] == true)
            if not canFullDip and not isAllMgr then
                return
            end
            local ver = parts[3]
            local rev = tonumber(parts[4]) or 0
            RecordHeardIntelRev("dip", rev)
            local stance = (parts[5] == "ALLY" or parts[5] == "ENEMY") and parts[5] or "NEUTRAL"
            local gName = Compat.CleanPayloadField(parts[7] or "", 40)
            local gKey = NormalizeGuildKey(gName)
            if gKey == "" then gKey = NormalizeGuildKey(parts[6] or "") end
            local gFaction = Compat.CleanPayloadField(parts[8] or "", 12)
            local reason = Compat.CleanPayloadField(parts[9] or "", 48)
            local shareEvtFlag = (parts[10] == "1")
            local hasPeerFlag = (parts[11] ~= nil and parts[11] ~= "")
            local myGuildKey = NormalizeGuildKey((Store.guildInfo and Store.guildInfo.name) or "")
            if IsSaneRemoteSemVer(ver) then
                ProcessPeerVersion(parsed.displayName, parsed.lookupKey, ver, "GUILD")
            end
            if gKey ~= "" and gName ~= "" and gKey ~= myGuildKey then
                bucket.diplomacy = bucket.diplomacy or { rev = 0, guilds = {} }
                local cur = bucket.diplomacy.guilds[gKey]
                if not canFullDip and (not cur or cur.stance ~= "ALLY" or stance ~= "ALLY") then
                    return
                end
                if not cur or cur.localOnly or rev >= (cur.rev or 0) then
                    local effPeerShare = (cur and cur.peerShareEvents == true) or false
                    if hasPeerFlag then
                        effPeerShare = (parts[11] == "1")
                    end
                    bucket.diplomacy.guilds[gKey] = {
                        key = gKey,
                        name = canFullDip and gName or cur.name,
                        stance = canFullDip and stance or cur.stance,
                        reason = canFullDip and reason or cur.reason,
                        faction = canFullDip and gFaction or cur.faction,
                        addedBy = canFullDip and parsed.displayName or cur.addedBy,
                        shareEvents = (stance == "ALLY") and shareEvtFlag or false,
                        peerShareEvents = (stance == "ALLY") and effPeerShare or false,
                        peerApprovedBy = (stance == "ALLY") and cur and cur.peerApprovedBy or nil,
                        peerApprovedAt = (stance == "ALLY") and cur and cur.peerApprovedAt or nil,
                        localOnly = false,
                        rev = rev,
                        updatedAt = now,
                    }
                    if rev > (bucket.diplomacy.rev or 0) then
                        bucket.diplomacy.rev = rev
                    end
                    ns:Emit("CLAN_UPDATED")
                    ns:Emit("CLAN_DIPLOMACY_UPDATED")
                end
            end
        elseif cmd == "CDEL" then
            local pol = Clan:GetGuildHierarchyPolicy()
            if not IsSenderAuthorizedForPolicy(Clan, parsed.lookupKey, pol.diplomacyMode, pol.diplomacyMaxRank) then
                return
            end
            local rev = tonumber(parts[4]) or 0
            RecordHeardIntelRev("dip", rev)
            local gKey = NormalizeGuildKey(parts[5] or "")
            if gKey ~= "" and bucket.diplomacy and bucket.diplomacy.guilds and bucket.diplomacy.guilds[gKey] then
                if not bucket.diplomacy.guilds[gKey].localOnly and rev >= (bucket.diplomacy.guilds[gKey].rev or 0) then
                    bucket.diplomacy.guilds[gKey] = nil
                    if rev > (bucket.diplomacy.rev or 0) then
                        bucket.diplomacy.rev = rev
                    end
                    ns:Emit("CLAN_UPDATED")
                    ns:Emit("CLAN_DIPLOMACY_UPDATED")
                end
            end
        elseif cmd == "CREQ" then
            local peerInfoRev = tonumber(parts[3]) or 0
            local peerDipRev = tonumber(parts[4]) or 0
            local peerHirRev = tonumber(parts[5]) or 0
            local peerAllcRev = tonumber(parts[6]) or 0
            local myInfoRev = (bucket.clanInfo and bucket.clanInfo.rev) or 0
            local myDipRev = (bucket.diplomacy and bucket.diplomacy.rev) or 0
            local myHirRev = (bucket.hierarchy and bucket.hierarchy.rev) or 0
            local myAllcRev = (bucket.alliance and bucket.alliance.rev) or 0
            if (myInfoRev > peerInfoRev or myDipRev > peerDipRev or myHirRev > peerHirRev or myAllcRev > peerAllcRev) and (GetTime() - (Clan.lastIntelReplyAt or 0)) >= 25 then
                local reqStartedAt = (GetTime and GetTime()) or time()
                Clan.lastIntelReplyAt = reqStartedAt
                local d = Clan:IsGuildLeader() and (0.6 + math.random() * 0.6) or (1.4 + math.random() * 1.8)
                C_Timer.After(d, function()
                    if ComputeGuildScopeToken() == myTok then
                        local effInfo = math.max(peerInfoRev, GetRecentHeardIntelRev("info", reqStartedAt))
                        local effDip = math.max(peerDipRev, GetRecentHeardIntelRev("dip", reqStartedAt))
                        local effHir = math.max(peerHirRev, GetRecentHeardIntelRev("hir", reqStartedAt))
                        local effAllc = math.max(peerAllcRev, GetRecentHeardIntelRev("allc", reqStartedAt))
                        if Clan.BroadcastDeltaIntel then
                            Clan:BroadcastDeltaIntel(effInfo, effDip, effHir, effAllc)
                        else
                            Clan:BroadcastFullIntel()
                        end
                    end
                end)
            end
        end

    elseif cmd == "SCT" then
        local targetName = Compat.CleanPayloadField(parts[2] or "", 32)
        local targetGuild = Compat.CleanPayloadField(parts[3] or "", 32)
        local lvl = tonumber(parts[4]) or 0
        local classFile = parts[5]
        local zone = Compat.CleanPayloadField(parts[6] or "", 32)
        local coords = Compat.CleanPayloadField(parts[7] or "", 16)
        if targetName ~= "" then
            local s = ns.db and ns.db.settings
            if not s or s.spotterScoutAlert ~= false then
                local sctKey = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(targetName)) or targetName:lower()
                local monoSct = (GetTime and GetTime()) or time()
                Clan.scoutAlertCooldowns = Clan.scoutAlertCooldowns or {}
                for sk, sAt in pairs(Clan.scoutAlertCooldowns) do
                    if type(sAt) ~= "number" or (monoSct - sAt) > 60 then
                        Clan.scoutAlertCooldowns[sk] = nil
                    end
                end
                if (monoSct - (Clan.scoutAlertCooldowns[sctKey] or 0)) >= 15 then
                    Clan.scoutAlertCooldowns[sctKey] = monoSct
                    local sctFocusSil = (Compat.IsFocusSilenced and Compat.IsFocusSilenced(parsed.lookupKey or parsed.displayName)) == true
                    local guildTag = targetGuild ~= "" and (" <" .. targetGuild .. ">") or ""
                    local lvlTag = lvl > 0 and (" (Lv " .. lvl .. ")") or ""
                    local locTag = (zone ~= "" and coords ~= "") and (" - " .. zone .. " (" .. coords .. ")") or ""
                    local radarLink = "|Haddon:SCentral:spotter|h|cff58a6ff[" .. L["Target Radar"] .. "]|r|h"
                    if not sctFocusSil then
                        ns:Print("%s", string.format("|cffff4444[SocialCentral Scout] %s%s%s%s (%s)|r %s", targetName, guildTag, lvlTag, locTag, parsed.displayName, radarLink))
                        if not s or s.spotterSound ~= false then
                            PlayClanAlertSound(Clan, SOUNDKIT and (SOUNDKIT.INTERFACE_SOUND_LOST_TARGET_UNIT or 180))
                        end
                        Clan:IncrementNotificationCount(1)
                    end
                    local scoutRow = parsed.lookupKey and ns.Store and ((ns.Store.socialByLookup and ns.Store.socialByLookup[parsed.lookupKey]) or (ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[parsed.lookupKey])) or nil
                    local scoutClass = (scoutRow and scoutRow.classFile) or nil
                    ns:Emit("ADDON_MESSAGE_NOTIFY", {
                        id = "sct:" .. targetName .. ":" .. tostring(now),
                        kind = "SCOUT",
                        sourceTag = L["Scout Alert"],
                        sender = parsed.displayName,
                        senderClass = scoutClass,
                        lookupKey = parsed.lookupKey,
                        text = targetName .. guildTag .. locTag,
                        ts = now,
                        priority = 3,
                    })
                end
            end
        end

    elseif cmd == "CRQ" then
        if chatType ~= "GUILD" or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return end
        if ns.db.settings.guildRecipeReply == false then return end
        if not IsSenderConfirmedInGuild(parsed.lookupKey) then return end
        if not (ns.Alts and ns.Alts.MatchMyRecipesForQuery) then return end
        local reqId = Compat.CleanPayloadField(parts[2] or "", 16)
        local wantItemID = tonumber(parts[3]) or 0
        local qText = Compat.CleanPayloadField(parts[4] or "", 44)
        if reqId == "" or (wantItemID <= 0 and #qText < 2) then return end

        local monoNow = GetTime and GetTime() or 0
        if Clan.lastRecipeReplyAt and (monoNow - Clan.lastRecipeReplyAt) < 8.0 then
            return
        end
        local hits = ns.Alts:MatchMyRecipesForQuery(wantItemID, qText, 3)
        if not hits or #hits == 0 then return end

        Clan.lastRecipeReplyAt = monoNow
        local delay = 0.5 + math.random() * 1.6
        if C_Timer and C_Timer.After then
            C_Timer.After(delay, function()
                if Clan.isStoppedThisSession or Clan:IsMessagingLocked() then return end
                if not (ns.db and ns.db.settings and ns.db.settings.clanSync and ns.db.settings.guildRecipeReply ~= false) then return end
                if not (IsInGuild and IsInGuild()) then return end
                local heardCnt = (Clan._heardRecipeReplies and Clan._heardRecipeReplies[reqId]) or 0
                if heardCnt >= 4 then return end

                local chunks = {}
                for hi = 1, math.min(3, #hits) do
                    local h = hits[hi]
                    local safeName = Compat.CleanPayloadField(h.name or "", 36):gsub("[~;:|\r\n]", " ")
                    local safeProf = NormalizeProfId(h.profCode or "NONE")
                    if safeName ~= "" then
                        chunks[#chunks + 1] = ("%d:%d:%s:%s"):format(tonumber(h.itemID) or 0, tonumber(h.spellID) or 0, safeProf, safeName)
                    end
                end
                if #chunks > 0 then
                    local rawPack = table.concat(chunks, ";")
                    local payload = "CRP~" .. reqId .. "~" .. rawPack
                    if #payload > 225 then
                        payload = payload:sub(1, 225)
                    end
                    TransmitAddonMessage(Clan, payload, "GUILD", false)
                end
            end)
        end

    elseif cmd == "CRP" then
        if chatType ~= "GUILD" or not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return end
        if not IsSenderConfirmedInGuild(parsed.lookupKey) then return end
        local reqId = Compat.CleanPayloadField(parts[2] or "", 16)
        local packedList = parts[3]
        if reqId ~= "" then
            Clan._heardRecipeReplies = Clan._heardRecipeReplies or {}
            Clan._heardRecipeReplies[reqId] = (Clan._heardRecipeReplies[reqId] or 0) + 1
            local rCount = 0
            for _ in pairs(Clan._heardRecipeReplies) do rCount = rCount + 1 end
            if rCount > 40 then Clan._heardRecipeReplies = {} end
        end
        if type(packedList) == "string" and packedList ~= "" then
            local recorded = 0
            for chunk in packedList:gmatch("[^;]+") do
                local idS, spS, pfS, rNm = chunk:match("^(%d+):(%d+):([%w_]+):(.+)$")
                if rNm and rNm ~= "" then
                    Clan:RecordGuildRecipeMatch(parsed.lookupKey, parsed.displayName, pfS, tonumber(idS) or 0, tonumber(spS) or 0, rNm)
                    recorded = recorded + 1
                end
            end
            if recorded > 0 then
                QueueClanEmit(0.25)
            end
        end

    elseif cmd == "SGT" then
        if not IsSenderConfirmedInGuild(parsed.lookupKey) then
            return
        end
        local sName = Compat.CleanPayloadField(parts[2] or "", 32)
        local sGuid = Compat.CleanPayloadField(parts[3] or "", 44)
        local sLvl = tonumber(parts[4]) or 0
        local sClass = Compat.CleanPayloadField(parts[5] or "", 16)
        local sGuild = Compat.CleanPayloadField(parts[6] or "", 32)
        local sZone = Compat.CleanPayloadField(parts[7] or "", 28)
        local sParsed = (sName ~= "" and Compat.ParseCharacterName) and Compat.ParseCharacterName(sName) or nil
        if sParsed and sParsed.surname and sParsed.surname ~= "" and not Compat.IsMe(sParsed.displayName, sGuid) then
            local monoNow = GetTime and GetTime() or time()
            Clan._heardGuildSightingAt = Clan._heardGuildSightingAt or {}
            for sk, sAt in pairs(Clan._heardGuildSightingAt) do
                if type(sAt) ~= "number" or (monoNow - sAt) > 180 then
                    Clan._heardGuildSightingAt[sk] = nil
                end
            end
            Clan._heardGuildSightingAt[sParsed.lookupKey] = monoNow
            Clan._seenSightingByKey = Clan._seenSightingByKey or {}
            for sk, sAt in pairs(Clan._seenSightingByKey) do
                if type(sAt) ~= "number" or (monoNow - sAt) > 180 then
                    Clan._seenSightingByKey[sk] = nil
                end
            end
            Clan._seenSightingByKey[sParsed.lookupKey] = monoNow
            if sGuid ~= "" and Compat.CacheForeverFullName then
                Compat.CacheForeverFullName(sGuid, sParsed.displayName, sParsed.firstName)
            end
            if Store and Store.RecordLiveUnitObservation and (sLvl > 0 or sGuild ~= "" or sClass ~= "" or sZone ~= "") then
                Store:RecordLiveUnitObservation(sParsed.displayName, {
                    guid = sGuid ~= "" and sGuid or nil,
                    level = sLvl > 0 and sLvl or nil,
                    classFile = sClass ~= "" and sClass or nil,
                    guild = sGuild ~= "" and sGuild or nil,
                    area = sZone ~= "" and sZone or nil,
                    source = "guild_sighting",
                })
            end
            if Store and Store.SyncWatchlistObservation then
                local authOff = Store.IsAuthoritativeOffline and Store:IsAuthoritativeOffline(sParsed.lookupKey, sParsed.displayName, sGuid ~= "" and sGuid or nil)
                local recentOff = Store.IsSessionOfflineAfter and Store:IsSessionOfflineAfter(sParsed.lookupKey, time() - 60)
                if not authOff and not recentOff then
                    Store:SyncWatchlistObservation(sParsed.displayName, {
                        online = true,
                        level = sLvl > 0 and sLvl or nil,
                        classFile = sClass ~= "" and sClass or nil,
                        area = sZone,
                        guild = sGuild,
                        guid = sGuid ~= "" and sGuid or nil,
                        source = "guild_sighting",
                    }, { allowUnknownTransition = true })
                end
            end
        end
    end
end

function Clan:QueueCooperativeSighting(fullName, guid, level, classFile, guildName, zone)
    if self.isStoppedThisSession or self:IsMessagingLocked() then return false end
    if not (ns.db and ns.db.settings and ns.db.settings.clanSync) then return false end
    if not (IsInGuild and IsInGuild()) then return false end
    local targetKey, _, dispName, surname = Compat.ParseCharacterFields(fullName)
    if not targetKey or not surname or surname == "" or Compat.IsMe(dispName, guid) then
        return false
    end
    local monoNow = GetTime and GetTime() or 0
    self._seenSightingByKey = self._seenSightingByKey or {}
    for sk, sAt in pairs(self._seenSightingByKey) do
        if type(sAt) ~= "number" or (monoNow - sAt) > 180 then
            self._seenSightingByKey[sk] = nil
        end
    end
    if (monoNow - (self._seenSightingByKey[targetKey] or 0)) < 90 then
        return false
    end
    if self._lastSightingSentAt and (monoNow - self._lastSightingSentAt) < 18 then
        return false
    end
    self._seenSightingByKey[targetKey] = monoNow

    local cleanName = Compat.CleanPayloadField(dispName, 32)
    local cleanGuid = Compat.CleanPayloadField(guid or "", 44)
    local cleanLvl = math.max(0, math.min(80, math.floor(tonumber(level) or 0)))
    local cleanClass = Compat.CleanPayloadField(classFile or "", 16)
    local cleanGuild = Compat.CleanPayloadField(guildName or "", 32)
    local cleanZone = Compat.CleanPayloadField(zone or "", 28)
    local payload = ("SGT~%s~%s~%d~%s~%s~%s"):format(cleanName, cleanGuid, cleanLvl, cleanClass, cleanGuild, cleanZone)

    if C_Timer and C_Timer.After then
        local delay = 0.5 + math.random() * 1.2
        C_Timer.After(delay, function()
            if Clan.isStoppedThisSession or Clan:IsMessagingLocked() then return end
            if not (ns.db and ns.db.settings and ns.db.settings.clanSync) or not (IsInGuild and IsInGuild()) then return end
            local nowT = GetTime and GetTime() or 0
            local heardAt = Clan._heardGuildSightingAt and Clan._heardGuildSightingAt[targetKey]
            if heardAt and (nowT - heardAt) < 60 then
                return
            end
            if Clan._lastSightingSentAt and (nowT - Clan._lastSightingSentAt) < 18 then
                return
            end
            if TransmitAddonMessage(Clan, payload, "GUILD", false) then
                Clan._lastSightingSentAt = GetTime and GetTime() or nowT
            end
        end)
        return true
    end
    if TransmitAddonMessage(Clan, payload, "GUILD", false) then
        self._lastSightingSentAt = monoNow
        return true
    end
    return false
end

local LFG_EXACT_WORDS = {
    lfm = true, lfg = true, bora = true, alguem = true, alguien = true,
    tank = true, tanks = true, tanque = true, tanques = true,
    heal = true, heals = true, healer = true, healers = true, cura = true, curador = true, curadores = true, curandeiro = true, sanador = true,
    dps = true, dg = true, vaga = true, vagas = true, need = true, needs = true, needed = true,
    recruiting = true, recrutando = true, reclutando = true, llamando = true, chamando = true,
    masmorra = true, masmorras = true, mazmorra = true, mazmorras = true, dungeon = true, dungeons = true,
    mythic = true, chave = true, chaves = true, pedra = true, pedras = true,
    raid = true, raids = true, raide = true, raides = true, boss = true, bosses = true,
    procuro = true, busco = true, falta = true, faltam = true, faltan = true,
    preciso = true, precisa = true, precisamos = true, precisando = true, necesita = true, necesitamos = true,
    -- Forever & Classic dungeon/raid calls
    thanes = true, lordaeron = true, digsite = true, excavation = true, drowned = true, afogada = true, sumergida = true,
    kroldok = true, alcaz = true, blackmaw = true, bocanera = true, shapers = true, moldador = true, moldeador = true,
    barrow = true, hyjal = true, ragefire = true, deadmines = true, deadmine = true, wailing = true,
    shadowfang = true, blackfathom = true, stockade = true, gnomer = true, gnomeregan = true,
    razorfen = true, scarlet = true, armaria = true, armeria = true, cemiterio = true, cementerio = true,
    uldaman = true, zulfarrak = true, maraudon = true, sunken = true, blackrock = true,
    stratholme = true, scholomance = true, scolomantia = true, molten = true,
    blackwing = true, onyxia = true, zulgurub = true, naxx = true, naxxramas = true,
    dme = true, dmw = true, dmn = true, dmt = true,
    ubrs = true, lbrs = true, scholo = true, strat = true, zf = true,
    rfk = true, rfd = true, sfk = true, bfd = true, rfc = true,
    brd = true, aq20 = true, aq40 = true, bwl = true,
}

local LFG_LITERALS = {
    "precis", "falta", "procur", "busc", "masmorr", "mazmorr", "m+",
    "dire maul", "krol dok", "shapers terrace", "drowned city", "cidade afogada",
    "sm cath", "sm arm", "sm lib", "sm gy",
}

local function MatchesLfgText(rawOrLow)
    if type(rawOrLow) ~= "string" or rawOrLow == "" then return false end
    local low = FoldChatAscii(rawOrLow)
    for w in low:gmatch("[%w']+") do
        if LFG_EXACT_WORDS[w] then
            return true
        end
    end
    for i = 1, #LFG_LITERALS do
        if low:find(LFG_LITERALS[i], 1, true) then
            return true
        end
    end
    if low:find("lf%d+m") ~= nil then
        return true
    end
    if low:find("%d+%s*/%s*[5124]0?") ~= nil then
        for w in low:gmatch("[%w']+") do
            if w == "sm" or w == "wc" or w == "vc" or w == "dm" or w == "mc" or w == "zg" or w == "ony" or w == "bg" or w == "wsg" or w == "ab" or w == "av" then
                return true
            end
        end
    end
    return false
end

local function CapturePassiveGuildProfession(rawMsg, cleanMsg, parsed)
    if not (Clan.ParseProfessionsFromNote and parsed and parsed.lookupKey) then return end
    Clan.passiveChatProfs = Clan.passiveChatProfs or {}
    if Compat.IsMe(parsed.displayName) then return end

    -- 1) Official Blizzard trade hyperlink: |Htrade:guid:spell:cur:max:...|h[Prof]|h
    local p1, p2, r1, r2, noteHint = "NONE", "NONE", "", "", ""
    if type(rawMsg) == "string" and rawMsg:find("|Htrade:", 1, true) then
        for cur, maxVal, linkLabel in rawMsg:gmatch("|Htrade:[^:]*:[^:]*:(%d+):(%d+)[^|]*|h%[([^%]]+)%]|h") do
            local pid = Clan:MatchProfessionId(linkLabel)
            if pid and pid ~= "NONE" then
                if p1 == "NONE" then
                    p1 = pid
                    if tonumber(maxVal) and tonumber(maxVal) > 0 then
                        r1 = ("%d/%d"):format(tonumber(cur) or 0, tonumber(maxVal) or 0)
                    end
                elseif p2 == "NONE" and pid ~= p1 then
                    p2 = pid
                    if tonumber(maxVal) and tonumber(maxVal) > 0 then
                        r2 = ("%d/%d"):format(tonumber(cur) or 0, tonumber(maxVal) or 0)
                    end
                end
            end
        end
    end

    -- 2) Craft offer / service mention alongside a profession keyword in /g
    if p1 == "NONE" and type(cleanMsg) == "string" then
        local padded = " " .. ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(cleanMsg)) or cleanMsg:lower()) .. " "
        local hasOfferVerb = padded:find("[^%a]faco[^%a]")
            or padded:find("faço", 1, true)
            or padded:find("[^%a]craft")
            or padded:find("[^%a]hago[^%a]")
            or padded:find("[^%a]mats[^%a]")
            or padded:find("[^%a]wts[^%a]")
            or padded:find("[^%a]gratis[^%a]")
            or padded:find("[^%a]free[^%a]")
        if hasOfferVerb then
            local dp1, dp2 = Clan:ParseProfessionsFromNote(cleanMsg)
            if dp1 ~= "NONE" then
                p1, p2 = dp1, dp2
                noteHint = Compat.CleanPayloadField(cleanMsg, 40)
            end
        end
    end

    if p1 ~= "NONE" then
        local nowProf = time()
        local ttl = Clan.PASSIVE_PROF_TTL or (6 * 3600)
        local profCount, oldestProfKey, oldestProfTs = 0, nil, nil
        for k, rec in pairs(Clan.passiveChatProfs) do
            if type(rec) ~= "table" or (nowProf - (rec.updatedAt or 0)) > ttl then
                Clan.passiveChatProfs[k] = nil
            else
                profCount = profCount + 1
                if not oldestProfTs or (rec.updatedAt or 0) < oldestProfTs then
                    oldestProfTs = rec.updatedAt or 0
                    oldestProfKey = k
                end
            end
        end
        if not Clan.passiveChatProfs[parsed.lookupKey] and profCount >= (Clan.MAX_PASSIVE_PROFS or 100) and oldestProfKey then
            Clan.passiveChatProfs[oldestProfKey] = nil
        end
        Clan.passiveChatProfs[parsed.lookupKey] = {
            lookupKey = parsed.lookupKey,
            displayName = parsed.displayName,
            prof1 = p1,
            prof2 = p2,
            prof1Rank = r1,
            prof2Rank = r2,
            craftNote = (noteHint ~= "") and noteHint or Compat.CleanPayloadField(cleanMsg or "", 40),
            updatedAt = nowProf,
        }
        QueueClanEmit(0.8)
    end
end

local function OnGuildChatPassive(_, _, text, sender)
    local clanOn = (not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan") or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("clan"))
    if not clanOn then return end
    if Safe.IsSecret(text) or Safe.IsSecret(sender) then return end
    local rawText = Safe.String(text)
    local cleanSender = Safe.String(sender)
    if not rawText or not cleanSender then return end
    local cleanMsg = Compat.CleanInput(rawText)
    local parsed = Compat.ParseCharacterName(cleanSender)
    if not cleanMsg or not parsed then return end
    local resDisp, resLk = ResolveForeverGuildSender(parsed.displayName, parsed.lookupKey)
    parsed.displayName = resDisp or parsed.displayName
    parsed.lookupKey = resLk or parsed.lookupKey

    CapturePassiveGuildProfession(rawText, cleanMsg, parsed)

    local s = ns.db and ns.db.settings
    if not (s and (s.guildChatFinder or s.clanLfgAlertEnabled)) then return end

    local low = FoldChatAscii(cleanMsg)
    if not MatchesLfgText(low) then return end

    local isDng = IsDungeonLFGText(cleanMsg, nil)
    local msgMode, roleHint, chatMeta = Clan:ClassifyChatLfgMessage(low)
    if chatMeta and chatMeta.categoryKind == "DUNGEONS" then
        isDng = true
    end
    local gNowTs = time()
    local prevGuildListedAt = nil
    local shortGuildMsg = (Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 120)) or cleanMsg:sub(1, 120)
    for i = #Clan.guildChatLFG, 1, -1 do
        local oldG = Clan.guildChatLFG[i]
        if oldG.lookupKey == parsed.lookupKey then
            if oldG.text == shortGuildMsg and (gNowTs - (oldG.listedAt or oldG.timestamp or 0)) < 180 then
                prevGuildListedAt = oldG.listedAt or oldG.timestamp
            end
            table.remove(Clan.guildChatLFG, i)
        end
    end
    local gRow = {
        lookupKey = parsed.lookupKey,
        sender = parsed.displayName,
        displayName = parsed.displayName,
        mode = msgMode,
        role = roleHint,
        soloRoles = chatMeta and chatMeta.soloRoles or nil,
        activity = (chatMeta and chatMeta.activityName) or L["Guild Chat"],
        categoryKind = (chatMeta and chatMeta.categoryKind) or (isDng and "DUNGEONS" or nil),
        minActLvl = chatMeta and chatMeta.minActLvl or nil,
        maxActLvl = chatMeta and chatMeta.maxActLvl or nil,
        numMembers = chatMeta and chatMeta.numMembers or nil,
        maxMembers = chatMeta and chatMeta.maxMembers or nil,
        needT = chatMeta and chatMeta.needT or nil,
        needH = chatMeta and chatMeta.needH or nil,
        needD = chatMeta and chatMeta.needD or nil,
        text = shortGuildMsg,
        isDungeon = isDng,
        listedAt = prevGuildListedAt or gNowTs,
        timestamp = gNowTs,
        ts = gNowTs,
    }
    table.insert(Clan.guildChatLFG, 1, gRow)
    while #Clan.guildChatLFG > 16 do
        table.remove(Clan.guildChatLFG)
    end
    if not Compat.IsMe(parsed.displayName) then
        local actNote = (chatMeta and chatMeta.activityName) or ""
        Clan:MaybeNotifyClanLFG(parsed.lookupKey, parsed.displayName, nil, shortGuildMsg, actNote, isDng, "GCHAT")
        Clan:MaybeTriggerLfgWatcher(gRow, "GCHAT")
    end
    QueueClanEmit(0.6)
end

local RECRUIT_WORDS = {
    lfm = true, falta = true, faltam = true, faltan = true, precisa = true, precisamos = true, precisam = true,
    precisando = true, vagas = true, need = true, needs = true, needed = true,
    recruiting = true, recrutando = true, reclutando = true, necesita = true, necesitamos = true, necesitando = true,
    bora = true, chamando = true, llamando = true, buscamo = true, buscamos = true,
}
local TANK_WORDS = { tank = true, tanks = true, tanque = true, tanques = true, prot = true, mt = true, ot = true, bear = true, urso = true, oso = true }
local HEAL_WORDS = { heal = true, heals = true, healer = true, healers = true, cura = true, curador = true, curadores = true, curandeiro = true, sanador = true, resto = true, holy = true, rdruid = true, rsham = true, hpal = true, hpala = true }
local DPS_WORDS = { dps = true, dano = true, dd = true, mage = true, mago = true, rogue = true, ladino = true, hunter = true, lock = true, warlock = true, bruxo = true }

local CHAT_ACTIVITY_MATCHERS = {
    -- Forever custom + Classic 5-man Dungeons
    { kind = "DUNGEONS", maxM = 5, name = "Hall of Thanes",        tokens = { "thanes", "hall of thanes", "salao dos thanes" } },
    { kind = "DUNGEONS", maxM = 5, name = "Ruins of Lordaeron",    tokens = { "lordaeron", "ruins of lordaeron", "ruinas de lordaeron" } },
    { kind = "DUNGEONS", maxM = 5, name = "Excavation Site: Wetlands", tokens = { "excavation site", "digsite", "sitio de escavacao", "wetlands digsite" } },
    { kind = "DUNGEONS", maxM = 5, name = "The Drowned City",      tokens = { "drowned city", "cidade afogada", "ciudad sumergida" } },
    { kind = "DUNGEONS", maxM = 5, name = "Krol'dok Stronghold",   tokens = { "kroldok", "krol dok", "krol'dok" } },
    { kind = "DUNGEONS", maxM = 5, name = "Alcaz Prison",          tokens = { "alcaz", "alcaz island", "alcaz prison" } },
    { kind = "DUNGEONS", maxM = 5, name = "Blackmaw Hold",         tokens = { "blackmaw", "bocanera" } },
    { kind = "DUNGEONS", maxM = 5, name = "Shaper's Terrace",      tokens = { "shapers terrace", "shaper's terrace", "terraco do moldador", "terraza del moldeador" } },
    { kind = "DUNGEONS", maxM = 5, name = "Barrow Deeps",          tokens = { "barrow deeps" } },
    { kind = "DUNGEONS", maxM = 5, name = "City of Dalaran",       tokens = { "city of dalaran" } },
    { kind = "DUNGEONS", maxM = 5, name = "Hyjal Summit",          tokens = { "hyjal summit" } },
    { kind = "DUNGEONS", maxM = 5, name = "Ragefire Chasm",        tokens = { "rfc", "ragefire", "cavernas igneas", "simas igneas" } },
    { kind = "DUNGEONS", maxM = 5, name = "Wailing Caverns",       tokens = { "wc", "wailing", "caverna ululante", "cuevas de los lamentos" } },
    { kind = "DUNGEONS", maxM = 5, name = "Dire Maul",             tokens = { "dme", "dmw", "dmn", "dmt", "dire maul", "dm east", "dm west", "dm north", "dm este", "dm trib", "dm tribute", "dm tributo", "dm jump", "dm buff", "gladio cruel", "la masacre" } },
    { kind = "DUNGEONS", maxM = 5, name = "Deadmines",             tokens = { "deadmines", "deadmine", "dm", "minas mortas", "minas de la muerte" } },
    { kind = "DUNGEONS", maxM = 5, name = "Shadowfang Keep",       tokens = { "sfk", "shadowfang", "presa negra", "colmillo oscuro" } },
    { kind = "DUNGEONS", maxM = 5, name = "Blackfathom Deeps",     tokens = { "bfd", "blackfathom", "profundezas negras", "brazanegra" } },
    { kind = "DUNGEONS", maxM = 5, name = "The Stockade",          tokens = { "stocks", "stockade", "stockades", "carcere", "mazmorras de ventormenta" } },
    { kind = "DUNGEONS", maxM = 5, name = "Gnomeregan",            tokens = { "gnomer", "gnomeregan" } },
    { kind = "DUNGEONS", maxM = 5, name = "Razorfen Kraul",        tokens = { "rfk", "razorfen kraul", "urzal dos tuscos", "horado rajacieno" } },
    { kind = "DUNGEONS", maxM = 5, name = "Scarlet Monastery - Cathedral", tokens = { "sm cath", "cath", "catedral" } },
    { kind = "DUNGEONS", maxM = 5, name = "Scarlet Monastery - Armory",    tokens = { "sm arm", "armory", "arsenal", "armaria", "armeria" } },
    { kind = "DUNGEONS", maxM = 5, name = "Scarlet Monastery - Library",   tokens = { "sm lib", "library", "biblioteca", "libreria" } },
    { kind = "DUNGEONS", maxM = 5, name = "Scarlet Monastery - Graveyard", tokens = { "sm gy", "graveyard", "cemiterio", "cementerio" } },
    { kind = "DUNGEONS", maxM = 5, name = "Scarlet Monastery",     tokens = { "sm", "scarlet", "monasterio" } },
    { kind = "DUNGEONS", maxM = 5, name = "Razorfen Downs",        tokens = { "rfd", "razorfen downs", "urzal dos mortos", "zahurda rajacieno" } },
    { kind = "DUNGEONS", maxM = 5, name = "Uldaman",               tokens = { "ulda", "uldaman" } },
    { kind = "DUNGEONS", maxM = 5, name = "Zul'Farrak",            tokens = { "zf", "zulfarrak", "zul'farrak" } },
    { kind = "DUNGEONS", maxM = 5, name = "Maraudon",              tokens = { "mara", "maraudon" } },
    { kind = "DUNGEONS", maxM = 5, name = "Sunken Temple",         tokens = { "sunken", "atal'hakkar", "atalhakkar", "templo submerso", "st" } },
    { kind = "DUNGEONS", maxM = 5, name = "Blackrock Depths",      tokens = { "brd", "blackrock depths", "abismo rocha negra", "profundidades de rocanegra" } },
    { kind = "DUNGEONS", maxM = 10, name = "Upper Blackrock Spire",tokens = { "ubrs", "upper blackrock", "rocha negra superior" } },
    { kind = "DUNGEONS", maxM = 5, name = "Lower Blackrock Spire", tokens = { "lbrs", "lower blackrock", "rocha negra inferior" } },
    { kind = "DUNGEONS", maxM = 5, name = "Stratholme",            tokens = { "strat", "stratholme" } },
    { kind = "DUNGEONS", maxM = 5, name = "Scholomance",           tokens = { "scholo", "scholomance", "scolomantia" } },
    -- Raids
    { kind = "RAIDS",    maxM = 40, name = "Onyxia's Lair",        tokens = { "ony", "onyxia" } },
    { kind = "RAIDS",    maxM = 40, name = "Molten Core",          tokens = { "mc", "molten core", "nucleo derretido", "nucleo de magma" } },
    { kind = "RAIDS",    maxM = 40, name = "Blackwing Lair",       tokens = { "bwl", "blackwing", "asa negra", "alanegra" } },
    { kind = "RAIDS",    maxM = 20, name = "Zul'Gurub",            tokens = { "zg", "zulgurub", "zul'gurub" } },
    { kind = "RAIDS",    maxM = 20, name = "Ruins of Ahn'Qiraj",   tokens = { "aq20", "ruins of ahn" } },
    { kind = "RAIDS",    maxM = 40, name = "Temple of Ahn'Qiraj",  tokens = { "aq40", "temple of ahn" } },
    { kind = "RAIDS",    maxM = 40, name = "Naxxramas",            tokens = { "naxx", "naxxramas" } },
    -- PvP
    { kind = "PVP",      maxM = 10, name = "Battlegrounds",        tokens = { "wsg", "ab", "av", "bg", "battleground", "premade pvp", "pvp premade" } },
}

local function MatchChatToken(folded, wordsSet, tok)
    if tok:find(" ", 1, true) then
        return folded:find(tok, 1, true) ~= nil
    end
    return wordsSet[tok] == true
end

function Clan:ClassifyChatLfgMessage(low)
    if type(low) ~= "string" or low == "" then return "LFM", "ANY", nil end
    local folded = FoldChatAscii(low)
    local wordsSet = self._chatWordsScratch
    if not wordsSet then
        wordsSet = {}
        self._chatWordsScratch = wordsSet
    else
        wipe(wordsSet)
    end
    local hasLfg, hasRecruit = false, false
    local hasTank, hasHeal, hasDps = false, false, false
    local needT, needH, needD = 0, 0, 0
    local inHaveClause = false
    local pendingRoleNum = nil
    local soloRoleDecl = (folded:find("sou tank", 1, true) or folded:find("sou heal", 1, true) or folded:find("sou dps", 1, true)
        or folded:find("sou cura", 1, true) or folded:find("soy tank", 1, true) or folded:find("soy heal", 1, true)
        or folded:find("soy dps", 1, true) or folded:find("im tank", 1, true) or folded:find("im heal", 1, true)
        or folded:find("im dps", 1, true) or folded:find("procuro grupo", 1, true) or folded:find("procuro dg", 1, true)
        or folded:find("procuro pt", 1, true) or folded:find("busco grupo", 1, true) or folded:find("busco pt", 1, true)
        or folded:find("tem vaga", 1, true) or folded:find("alguma vaga", 1, true)) ~= nil

    local isShadowMsg = (folded:find("shadow", 1, true) ~= nil)
    for w in folded:gmatch("[%w']+") do
        wordsSet[w] = true
        if w == "lfg" then
            hasLfg = true
        elseif w == "have" or w == "got" or w == "temos" or w == "tenemos" or w == "ja" or w == "full" then
            inHaveClause = true
            pendingRoleNum = nil
        elseif RECRUIT_WORDS[w] or w:find("^lf%d+m$") then
            hasRecruit = true
            inHaveClause = false
            pendingRoleNum = nil
        elseif w == "com" or w == "with" or w == "con" then
            if hasRecruit and not inHaveClause then
                inHaveClause = true
            end
        end

        local numW = tonumber(w)
        local compactNum, compactRole = w:match("^(%d)([thd])$")
        if numW and numW >= 1 and numW <= 9 then
            pendingRoleNum = numW
        elseif compactNum and compactRole then
            local cCnt = tonumber(compactNum) or 1
            if compactRole == "t" then
                hasTank = true
                if not inHaveClause then needT = math.max(needT, cCnt) end
            elseif compactRole == "h" then
                hasHeal = true
                if not inHaveClause then needH = math.max(needH, cCnt) end
            elseif compactRole == "d" then
                hasDps = true
                if not inHaveClause then needD = math.max(needD, cCnt) end
            end
            pendingRoleNum = nil
        else
            local roleMatched = false
            if TANK_WORDS[w] then
                roleMatched = true
                hasTank = true
                if not inHaveClause then
                    needT = math.max(needT, pendingRoleNum or 1)
                end
            end
            if HEAL_WORDS[w] or w == "curador" or w == "curandeiro" or ((w == "priest" or w == "sacer" or w == "sacerdote") and not isShadowMsg) then
                roleMatched = true
                hasHeal = true
                if not inHaveClause then
                    needH = math.max(needH, pendingRoleNum or 1)
                end
            end
            if DPS_WORDS[w] or ((w == "priest" or w == "sacer") and isShadowMsg) then
                roleMatched = true
                hasDps = true
                if not inHaveClause then
                    needD = math.max(needD, pendingRoleNum or 1)
                end
            end
            if roleMatched then
                pendingRoleNum = nil
            elseif w ~= "and" and w ~= "e" and w ~= "y" then
                pendingRoleNum = nil
            end
        end
    end

    if not hasRecruit and folded:find("lf%d+m") then
        hasRecruit = true
    end
    if wordsSet["vaga"] and (wordsSet["need"] or wordsSet["temos"] or hasRecruit) and not soloRoleDecl then
        hasRecruit = true
    end
    if soloRoleDecl then
        hasLfg = true
    end
    -- Solo role declarations like "bora SM Cath sou tank" describe a solo player, not a recruiter
    local msgMode = (hasLfg and (soloRoleDecl or not hasRecruit)) and "LFG" or "LFM"
    if msgMode == "LFM" and needT == 0 and needH == 0 and needD == 0 then
        if hasTank then needT = 1 end
        if hasHeal then needH = 1 end
        if hasDps then needD = 1 end
    end
    local wantT = (msgMode == "LFM" and needT > 0) or (msgMode ~= "LFM" and hasTank)
    local wantH = (msgMode == "LFM" and needH > 0) or (msgMode ~= "LFM" and hasHeal)
    local wantD = (msgMode == "LFM" and needD > 0) or (msgMode ~= "LFM" and hasDps)
    local roleCount = (wantT and 1 or 0) + (wantH and 1 or 0) + (wantD and 1 or 0)
    local roleHint = "ANY"
    if roleCount == 1 then
        if wantT then
            roleHint = "TANK"
        elseif wantH then
            roleHint = "HEALER"
        else
            roleHint = "DPS"
        end
    end

    local meta = self._chatMetaScratch
    if not meta then
        meta = {}
        self._chatMetaScratch = meta
    end
    meta.hasTank = hasTank
    meta.hasHeal = hasHeal
    meta.hasDps = hasDps
    meta.activityName = nil
    meta.categoryKind = nil
    meta.maxMembers = nil
    meta.minActLvl = nil
    meta.maxActLvl = nil
    meta.numMembers = nil
    meta.needT = nil
    meta.needH = nil
    meta.needD = nil
    meta.soloRoles = nil
    for i = 1, #CHAT_ACTIVITY_MATCHERS do
        local entry = CHAT_ACTIVITY_MATCHERS[i]
        for ti = 1, #entry.tokens do
            local tok = entry.tokens[ti]
            -- Disambiguate "dm" (Deadmines Lv17-26 vs Dire Maul Lv54-60)
            if tok == "dm" and entry.name == "Deadmines" and wordsSet["dm"] then
                if wordsSet["60"] or wordsSet["58"] or wordsSet["59"] or wordsSet["57"] or wordsSet["56"]
                    or wordsSet["trib"] or wordsSet["tribute"] or wordsSet["tributo"] or wordsSet["jump"]
                    or wordsSet["north"] or wordsSet["east"] or wordsSet["west"] or wordsSet["buff"]
                    or wordsSet["norte"] or wordsSet["leste"] or wordsSet["oeste"] or wordsSet["este"] then
                    entry = CHAT_ACTIVITY_MATCHERS[i - 1]
                end
            end
            if MatchChatToken(folded, wordsSet, tok) then
                meta.activityName = L[entry.name] or entry.name
                meta.categoryKind = entry.kind
                meta.maxMembers = entry.maxM
                break
            end
        end
        if meta.activityName then break end
    end
    if not meta.activityName and wordsSet["vc"] then
        -- Only treat "vc" as Deadmines (VanCleef) when not used as Portuguese shorthand for "você"
        local isPtPronoun = wordsSet["precisa"] or wordsSet["vai"] or wordsSet["quer"] or wordsSet["tem"]
            or wordsSet["eh"] or wordsSet["ta"] or wordsSet["pode"] or wordsSet["faz"] or wordsSet["sabe"]
            or folded:find("vc dps", 1, true) or folded:find("vc heal", 1, true) or folded:find("vc tank", 1, true)
        if not isPtPronoun and (hasRecruit or hasLfg) then
            meta.activityName = L["Deadmines"] or "Deadmines"
            meta.categoryKind = "DUNGEONS"
            meta.maxMembers = 5
        end
    end

    local rMin, rMax = folded:match("(%d%d?)%s*%-%s*(%d%d?)")
    rMin, rMax = tonumber(rMin), tonumber(rMax)
    if rMin and rMax and rMin >= 10 and rMax <= 60 and rMin <= rMax then
        meta.minActLvl = rMin
        meta.maxActLvl = rMax
    else
        local lvSingle = tonumber(folded:match("lv[l]?%s*(%d%d?)"))
        if lvSingle and lvSingle >= 10 and lvSingle <= 60 then
            meta.minActLvl = lvSingle
            meta.maxActLvl = math.min(60, lvSingle + 6)
        end
    end

    local curM, capM = folded:match("(%d+)%s*/%s*(%d+)")
    curM = tonumber(curM)
    capM = tonumber(capM)
    if curM and capM and curM >= 1 and curM <= capM and (capM == 5 or capM == 10 or capM == 20 or capM == 40) then
        meta.numMembers = curM
        meta.maxMembers = capM
    elseif msgMode == "LFM" then
        local lfNeed = tonumber(folded:match("lf(%d+)m"))
            or tonumber(folded:match("falta[mn]?%s+(%d+)"))
            or tonumber(folded:match("precis[ao]?[mn]?d?o?%s+(%d+)"))
            or tonumber(folded:match("need%s+(%d+)"))
        local totalNeedRoles = needT + needH + needD
        if (not lfNeed or lfNeed <= 0) and totalNeedRoles >= 1 and totalNeedRoles < (meta.maxMembers or 5) then
            lfNeed = totalNeedRoles
        end
        local baseCap = meta.maxMembers or 5
        if lfNeed and lfNeed >= 1 and lfNeed < baseCap then
            meta.numMembers = baseCap - lfNeed
            meta.maxMembers = baseCap
        end
    end

    if msgMode == "LFM" then
        if needT > 0 then meta.needT = needT end
        if needH > 0 then meta.needH = needH end
        if needD > 0 then meta.needD = needD end
    else
        if hasTank or hasHeal or hasDps then
            meta.soloRoles = { TANK = hasTank, HEALER = hasHeal, DPS = hasDps }
        end
    end

    return msgMode, roleHint, meta
end

local function FindLockoutMatcherForText(foldedStr, wordsTbl)
    for i = 1, #CHAT_ACTIVITY_MATCHERS do
        local entry = CHAT_ACTIVITY_MATCHERS[i]
        local enLow = entry._enLowFolded
        if enLow == nil then
            enLow = FoldChatAscii(entry.name)
            entry._enLowFolded = enLow
            entry._locLowFolded = FoldChatAscii(L[entry.name] or entry.name)
        end
        local locLow = entry._locLowFolded
        if foldedStr:find(enLow, 1, true) or foldedStr:find(locLow, 1, true) then
            return entry.name
        end
        if wordsTbl then
            for ti = 1, #entry.tokens do
                if MatchChatToken(foldedStr, wordsTbl, entry.tokens[ti]) then
                    return entry.name
                end
            end
        end
    end
    return nil
end

function Clan:_matchSavedLockoutImpl(itemOrText, cachedLocks)
    local locks = type(cachedLocks) == "table" and cachedLocks or self:GetSavedLockouts(true)
    if type(locks) ~= "table" or #locks == 0 then
        return nil
    end
    local actA, actB = "", ""
    if type(itemOrText) == "table" then
        actA = itemOrText.activity or ""
        actB = itemOrText.activityAllNames or ""
        if #actA + #actB < 2 then return nil end
    elseif type(itemOrText) == "string" then
        if #itemOrText < 2 then return nil end
        actA = itemOrText
    else
        return nil
    end

    local memo = self._lockoutMatchMemo
    if not memo or memo.locksRef ~= locks or memo.count > 300 then
        memo = { locksRef = locks, map = {}, count = 0 }
        self._lockoutMatchMemo = memo
    end
    local memoKey = actA .. "|" .. actB
    local cachedHit = memo.map[memoKey]
    if cachedHit ~= nil then
        return (cachedHit ~= false) and cachedHit or nil
    end

    local hay = (actB ~= "" and (actA .. " " .. actB) or actA):lower()
    if #hay < 2 then
        memo.map[memoKey] = false
        memo.count = memo.count + 1
        return nil
    end

    local hayFolded = nil
    local hayCanon = nil
    local hayCanonComputed = false
    local matchedLk = nil

    for i = 1, #locks do
        local lk = locks[i]
        if type(lk) == "table" and (lk.locked or lk.extended) then
            local inst = lk._instLower
            if inst == nil and lk.name then
                inst = tostring(lk.name):lower()
                lk._instLower = inst
                lk._shortInst = (#inst >= 4)
                    and inst:gsub("^the ", ""):gsub("^o ", ""):gsub("^a ", ""):gsub("^el ", ""):gsub("^os ", ""):gsub("^as ", ""):gsub("^las? ", ""):gsub("^los ", "")
                    or ""
            end
            if inst and #inst >= 4 then
                if hay:find(inst, 1, true) then
                    matchedLk = lk
                    break
                end
                local shortInst = lk._shortInst
                if shortInst and #shortInst >= 4 and hay:find(shortInst, 1, true) then
                    matchedLk = lk
                    break
                end
                if not hayCanonComputed then
                    hayCanonComputed = true
                    hayFolded = FoldChatAscii(hay)
                    local hayWords = {}
                    for w in hayFolded:gmatch("[%w']+") do
                        hayWords[w] = true
                    end
                    hayCanon = FindLockoutMatcherForText(hayFolded, hayWords)
                end
                if hayCanon then
                    local lkCanon = lk._canonName
                    if lkCanon == nil then
                        lkCanon = FindLockoutMatcherForText(FoldChatAscii(inst), nil) or false
                        lk._canonName = lkCanon
                    end
                    if lkCanon and lkCanon == hayCanon then
                        matchedLk = lk
                        break
                    end
                end
            end
        end
    end

    memo.map[memoKey] = matchedLk or false
    memo.count = memo.count + 1
    return matchedLk
end

function Clan:GetSuggestedContextActivity()
    local gqList = self.GetActiveGroupQuests and self:GetActiveGroupQuests() or nil
    if type(gqList) == "table" then
        for _, q in ipairs(gqList) do
            if type(q) == "table" and type(q.header) == "string" and q.header ~= "" then
                local hFold = FoldChatAscii(q.header)
                local hWords = {}
                for w in hFold:gmatch("[%w']+") do hWords[w] = true end
                for i = 1, #CHAT_ACTIVITY_MATCHERS do
                    local entry = CHAT_ACTIVITY_MATCHERS[i]
                    local matched = hFold:find(FoldChatAscii(entry.name), 1, true) or hFold:find(FoldChatAscii(L[entry.name] or entry.name), 1, true)
                    if not matched then
                        for ti = 1, #entry.tokens do
                            if MatchChatToken(hFold, hWords, entry.tokens[ti]) then
                                matched = true
                                break
                            end
                        end
                    end
                    if matched then
                        local actDisp = L[entry.name] or entry.name
                        if not self:MatchSavedLockout({ activity = actDisp, activityAllNames = entry.name }) then
                            return {
                                category = entry.kind,
                                activityName = actDisp,
                                englishName = entry.name,
                                reason = "quest",
                                detail = q.title,
                            }
                        end
                    end
                end
            end
        end
    end
    local zoneRaw = Compat.EnglishZoneName and Compat.EnglishZoneName() or (Compat.CurrentZoneName and Compat.CurrentZoneName()) or ""
    local zLow = FoldChatAscii(zoneRaw)
    if zLow == "" then return nil end
    local myLvl = (Safe and Safe.Number(UnitLevel and UnitLevel("player"))) or 1
    local zoneMap = self._zoneDungeonMap
    if not zoneMap then
        zoneMap = {
            { pat = "westfall", cat = "DUNGEONS", name = "Deadmines", minL = 17, maxL = 26 },
            { pat = "silverpine", cat = "DUNGEONS", name = "Shadowfang Keep", minL = 20, maxL = 30 },
            { pat = "barrens", cat = "DUNGEONS", name = "Wailing Caverns", minL = 15, maxL = 24 },
            { pat = "ashenvale", cat = "DUNGEONS", name = "Blackfathom Deeps", minL = 24, maxL = 32 },
            { pat = "loch modan", cat = "DUNGEONS", name = "Hall of Thanes", minL = 13, maxL = 20 },
            { pat = "wetlands", cat = "DUNGEONS", name = "Excavation Site: Wetlands", minL = 26, maxL = 33 },
            { pat = "tirisfal", cat = "DUNGEONS", name = "Scarlet Monastery", minL = 26, maxL = 44 },
            { pat = "badlands", cat = "DUNGEONS", name = "Uldaman", minL = 35, maxL = 47 },
            { pat = "tanaris", cat = "DUNGEONS", name = "Zul'Farrak", minL = 41, maxL = 52 },
            { pat = "desolace", cat = "DUNGEONS", name = "Maraudon", minL = 42, maxL = 55 },
            { pat = "swamp of sorrows", cat = "DUNGEONS", name = "Sunken Temple", minL = 46, maxL = 58 },
            { pat = "searing gorge", cat = "DUNGEONS", name = "Blackrock Depths", minL = 48, maxL = 60 },
            { pat = "burning steppes", cat = "DUNGEONS", name = "Blackrock Depths", minL = 48, maxL = 60 },
            { pat = "feralas", cat = "DUNGEONS", name = "Dire Maul", minL = 53, maxL = 60 },
            { pat = "eastern plaguelands", cat = "DUNGEONS", name = "Stratholme", minL = 54, maxL = 60 },
            { pat = "western plaguelands", cat = "DUNGEONS", name = "Scholomance", minL = 54, maxL = 60 },
            { pat = "stranglethorn", cat = "RAIDS", name = "Zul'Gurub", minL = 58, maxL = 60 },
            { pat = "dustwallow", cat = "RAIDS", name = "Onyxia's Lair", minL = 58, maxL = 60 },
            { pat = "silithus", cat = "RAIDS", name = "Ruins of Ahn'Qiraj", minL = 58, maxL = 60 },
        }
        self._zoneDungeonMap = zoneMap
    end
    for _, zm in ipairs(zoneMap) do
        if zLow:find(zm.pat, 1, true) and myLvl >= (zm.minL - 2) and myLvl <= (zm.maxL + 8) then
            local dispName = L[zm.name] or zm.name
            if not self:MatchSavedLockout({ activity = dispName, activityAllNames = zm.name }) then
                return {
                    category = zm.cat,
                    activityName = dispName,
                    englishName = zm.name,
                    reason = "zone",
                    detail = Compat.CurrentZoneName and Compat.CurrentZoneName() or zoneRaw,
                }
            end
        end
    end
    return nil
end

function Clan:GetOfficialApplicantsSummary()
    local out = {}
    if not (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true) then
        return out
    end
    local apps = C_LFGList.GetApplicants and Safe.Call(C_LFGList.GetApplicants) or nil
    if type(apps) ~= "table" or #apps == 0 then
        return out
    end
    for _, appId in ipairs(apps) do
        local info = (appId and C_LFGList.GetApplicantInfo) and Safe.Call(C_LFGList.GetApplicantInfo, appId) or nil
        if type(info) == "table" then
            local statusStr = Safe.String(info.applicationStatus) or ""
            if statusStr == "" or statusStr == "applied" or statusStr == "invited" then
                local numMem = math.min(math.max(1, Safe.Number(info.numMembers) or 1), 5)
                local m1 = (C_LFGList.GetApplicantMemberInfo) and Safe.Call(C_LFGList.GetApplicantMemberInfo, appId, 1) or nil
                local rawName, classFile, lvl, roleT, roleH, roleD
                if type(m1) == "table" then
                    rawName = Safe.String(m1.name) or Safe.String(m1.fullName)
                    classFile = Safe.String(m1.classFileName) or Safe.String(m1.classFilename)
                    lvl = Safe.Number(m1.level)
                    roleT = (Safe.Value(m1.assignedRole) == "TANK") or (Safe.Value(m1.isTank) == true)
                    roleH = (Safe.Value(m1.assignedRole) == "HEALER") or (Safe.Value(m1.isHealer) == true)
                    roleD = (Safe.Value(m1.assignedRole) == "DAMAGER") or (Safe.Value(m1.isDamage) == true)
                end
                local lk, _, disp = nil, nil, rawName or L["Applicant"]
                if rawName and rawName ~= "" and Compat.ParseCharacterFields then
                    local pLk, _, pDisp = Compat.ParseCharacterFields(rawName)
                    lk = pLk
                    if pDisp and pDisp ~= "" then disp = pDisp end
                end
                local isClan, isAlly, isFriend, isWatch = false, false, false, false
                if lk then
                    isClan, isAlly, isFriend, isWatch = self:GetPlayerRelationshipFlags(lk, disp)
                end
                local sMeta = lk and Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lk) or (Store.GetSocialMeta and Store:GetSocialMeta(lk))) or nil
                local ignored = lk and Store and Store.IsAccountIgnored and Store:IsAccountIgnored(lk) or false
                out[#out + 1] = {
                    appId = appId,
                    numMembers = numMem,
                    lookupKey = lk,
                    displayName = disp,
                    classFile = classFile,
                    level = lvl,
                    comment = Safe.String(info.comment) or "",
                    status = statusStr,
                    tank = roleT == true,
                    healer = roleH == true,
                    dps = roleD == true,
                    isClan = isClan == true,
                    isAllied = isAlly == true,
                    isFriend = isFriend == true,
                    isWatchlist = isWatch == true,
                    isGood = (sMeta and sMeta.flag == "GOOD") == true,
                    isAvoid = ((sMeta and sMeta.flag == "AVOID") or ignored) == true,
                    ignored = ignored == true,
                }
            end
        end
    end
    return out
end

function Clan:HandlePotentialLfgApplicantWhisper(text, sender, rawGuid, bnPresenceId)
    local s = ns.db and ns.db.settings
    if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("lfg") then return end
    if s and s.lfgApplicantToasts == false then return end
    if Safe.IsSecret(text) or Safe.IsSecret(sender) then return end
    local rawMsg = Safe.String(text)
    if not rawMsg or rawMsg == "" then return end

    -- Strict gate: only trigger when the player currently has an active LFM listing and can invite
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    if inGroup and Compat.CanManageGroupListing and not Compat.CanManageGroupListing() then
        return
    end
    local inRaid = Compat.IsInRaid and Compat.IsInRaid()
    if inGroup and Compat.GetNumGroupMembers then
        local curM = Compat.GetNumGroupMembers() or 0
        if (not inRaid and curM >= 5) or (inRaid and curM >= 40) then
            return
        end
    end

    local hasActiveLfm = false
    local activeActivity = nil
    local _, myKey = ResolveSelfIdentity()
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local mine = bucket and bucket.lfg and myKey and bucket.lfg[myKey]
    if C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true then
        local aInfo = C_LFGList.GetActiveEntryInfo and Safe.Call(C_LFGList.GetActiveEntryInfo) or nil
        if inGroup or (type(mine) == "table" and mine.mode == "LFM") then
            hasActiveLfm = true
        elseif type(aInfo) == "table" and type(aInfo.activityIDs) == "table" and aInfo.activityIDs[1] then
            local aTbl = self:GetCachedOfficialActivityInfo(aInfo.activityIDs[1])
            local commentStr = Safe.String(aInfo.comment) or ""
            if commentStr ~= "" and commentStr:lower():find("lf", 1, true) and not commentStr:lower():find("lfg", 1, true) then
                hasActiveLfm = true
            elseif aTbl and (Safe.Number(aTbl.maxNumPlayers) or 0) > 1 and mine == nil and inGroup then
                hasActiveLfm = true
            end
        end
        if hasActiveLfm and type(aInfo) == "table" then
            local aMeta = ExtractActiveOfficialEntryMeta(aInfo)
            activeActivity = aMeta and aMeta.actDisplay or nil
        end
    elseif type(mine) == "table" and (mine.mode == "LFM" or inGroup) and (time() - (mine.updatedAt or 0)) <= 1800 then
        hasActiveLfm = true
        activeActivity = mine.activity
    end
    if not hasActiveLfm then return end

    local cleanGuid = Safe.String(rawGuid)
    local senderLk, senderDisp, resolvedLvl, bnetAccId, bnetName, isSameFaction
    if bnPresenceId then
        local bnRec = (ns.Chat and ns.Chat.GetBNetOnlineInviteTarget) and ns.Chat:GetBNetOnlineInviteTarget(bnPresenceId) or nil
        local fallbackSender = Safe.String(sender)
        bnetAccId = (bnRec and bnRec.accId) or bnPresenceId
        bnetName = (bnRec and bnRec.accName) or fallbackSender
        if bnRec and bnRec.fullChar and bnRec.fullChar ~= "" then
            senderDisp = bnRec.fullChar
            senderLk = bnRec.lookupKey or (Compat.ParseCharacterFields and Compat.ParseCharacterFields(bnRec.fullChar)) or ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(bnRec.fullChar)) or bnRec.fullChar:lower())
            resolvedLvl = bnRec.charLevel
        elseif fallbackSender and fallbackSender ~= "" then
            senderDisp = fallbackSender
            senderLk = "bn:" .. tostring(bnetAccId)
        else
            return
        end
        local bInfo = (ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(senderLk) or nil
        isSameFaction = not (bInfo and bInfo.sameFaction == false)
    else
        local cleanSender = Safe.String(sender)
        if not cleanSender or cleanSender == "" then return end
        local parsedLk, parsedShort, parsedDisp = Compat.ParseCharacterFields(cleanSender)
        senderLk = parsedLk or (type(parsedShort) == "string" and parsedShort:lower()) or cleanSender:lower()
        senderDisp = parsedDisp or cleanSender
        isSameFaction = true
    end

    if not senderLk or not senderDisp or Compat.IsMe(senderDisp, cleanGuid) then return end
    if (Store and Store.IsAccountIgnored and Store:IsAccountIgnored(senderLk)) then
        return
    end
    local appMeta = Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(senderLk) or (Store.GetSocialMeta and Store:GetSocialMeta(senderLk)))
    if appMeta and appMeta.flag == "AVOID" then
        return
    end
    if (Store and Store.groupByLookup and Store.groupByLookup[senderLk])
        or (Compat.IsInMyGroup and Compat.IsInMyGroup(senderDisp, cleanGuid))
    then
        return
    end

    local cleanMsg = Compat.CleanInput(rawMsg)
    if not cleanMsg or cleanMsg == "" then return end
    local folded = FoldChatAscii(cleanMsg)
    if folded:find("%?") and (folded:find("achou ", 1, true) or folded:find("got a ", 1, true) or folded:find("have a ", 1, true) or folded:find("vai de ", 1, true))
        and (not folded:find("inv", 1, true)) and (not folded:find("vaga", 1, true))
    then
        return
    end
    local isApplicant = false
    local appTank, appHeal, appDps = false, false, false
    local explicitRoleDecl = (folded:find("sou tank", 1, true) or folded:find("sou heal", 1, true) or folded:find("sou dps", 1, true)
        or folded:find("sou cura", 1, true) or folded:find("soy tank", 1, true) or folded:find("soy heal", 1, true)
        or folded:find("soy dps", 1, true) or folded:find("im tank", 1, true) or folded:find("im heal", 1, true)
        or folded:find("im dps", 1, true) or folded:find("i am tank", 1, true) or folded:find("i am heal", 1, true)
        or folded:find("i am dps", 1, true)) ~= nil
    if explicitRoleDecl then
        isApplicant = true
    end
    for w in folded:gmatch("[%w']+") do
        if w == "inv" or w == "invite" or w == "invita" or w == "invitas" or w == "vaga" or w == "lfg" then
            isApplicant = true
        end
        if TANK_WORDS[w] then appTank = true end
        if HEAL_WORDS[w] or w == "curador" or w == "curandeiro" then appHeal = true end
        if DPS_WORDS[w] then appDps = true end
    end
    if not isApplicant then
        if folded:find("quero ir", 1, true) or folded:find("posso ir", 1, true)
            or folded:find("eu vou", 1, true) or folded:find("bota eu", 1, true)
            or folded:find("puedo ir", 1, true) or folded:find("me chama", 1, true)
            or folded:find("me invita", 1, true) or folded:find("tem vaga", 1, true)
            or folded:find("hay sitio", 1, true) or folded:find("need spot", 1, true)
            or ((appTank or appHeal or appDps) and #folded <= 22)
        then
            isApplicant = true
        end
    end
    if not isApplicant then return end
    if not resolvedLvl then
        local lvlHit = tonumber(folded:match("lv[l]?%s*(%d%d?)")) or tonumber(folded:match("^(%d%d?)%s+"))
        if lvlHit and lvlHit >= 10 and lvlHit <= 60 then
            resolvedLvl = lvlHit
        end
    end

    local now = time()
    self._applicantToastCooldowns = self._applicantToastCooldowns or {}
    local prevAt = self._applicantToastCooldowns[senderLk] or 0
    if (now - prevAt) < 45 then return end
    self._applicantToastCooldowns[senderLk] = now
    local cdCount = 0
    for k, ts in pairs(self._applicantToastCooldowns) do
        if (now - ts) > 300 then
            self._applicantToastCooldowns[k] = nil
        else
            cdCount = cdCount + 1
        end
    end
    if cdCount > 50 then
        self._applicantToastCooldowns = { [senderLk] = now }
    end

    if not resolvedLvl or resolvedLvl <= 0 then
        resolvedLvl = (ns.Chat and ns.Chat.ResolvePlayerLevel) and ns.Chat:ResolvePlayerLevel(senderLk, senderDisp, cleanGuid, bnetAccId) or nil
    end
    local live = Store and Store.socialByLookup and Store.socialByLookup[senderLk]
    local clsFile = (live and live.classFile) or nil
    if not clsFile and cleanGuid and GetPlayerInfoByGUID then
        local _, engCls = Safe.Call(GetPlayerInfoByGUID, cleanGuid)
        clsFile = Safe.String(engCls)
    end
    local roleParts = {}
    if appTank then roleParts[#roleParts + 1] = L["Tank"] end
    if appHeal then roleParts[#roleParts + 1] = L["Healer"] end
    if appDps then roleParts[#roleParts + 1] = L["DPS"] end
    local metaParts = {}
    if #roleParts > 0 then
        metaParts[#metaParts + 1] = table.concat(roleParts, "/")
    end
    if resolvedLvl and resolvedLvl > 0 then
        metaParts[#metaParts + 1] = L["Lv %d"]:format(resolvedLvl)
    end
    local truncBody = (Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 120)) or cleanMsg:sub(1, 120)
    local fullText = (#metaParts > 0) and ("[" .. table.concat(metaParts, " · ") .. "] " .. truncBody) or truncBody
    if ns.NotificationToast and ns.NotificationToast.PushNotification then
        ns.NotificationToast:PushNotification({
            id = "lfgapp:" .. senderLk .. ":" .. tostring(now),
            kind = "CLAN_LFG",
            lfgApplicantInvite = true,
            sender = senderDisp,
            lookupKey = senderLk,
            bnetAccountID = bnetAccId,
            bnetName = bnetName,
            sameFaction = isSameFaction,
            activity = activeActivity,
            senderClass = clsFile,
            text = fullText,
            sourceTag = L["LFG Applicant"],
            ts = now,
            priority = 2,
        })
    end
end

local function AcquireGlobalChatSlot(tbl, senderLk)
    local slot = tbl and tbl[senderLk]
    if type(slot) == "table" then
        return slot
    end
    return {}
end

local function OnExternalChatPassive(_, eventName, text, sender, ...)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    local sTop = ns.db and ns.db.settings
    if sTop and sTop.embedLfgWindow == false then return end
    if Safe.IsSecret(text) or Safe.IsSecret(sender) then return end
    local rawMsg = Safe.String(text)
    local cleanSender = Safe.String(sender)
    if not rawMsg or not cleanSender then return end

    local chRawPre = (eventName == "CHAT_MSG_CHANNEL") and Safe.String(select(2, ...)) or ""
    local chShortPre = chRawPre:match("^%d+%.%s*(.+)$") or chRawPre
    local chLowPre = chShortPre:lower()
    local isDedicatedLfgChan = (eventName == "CHAT_MSG_CHANNEL") and (
        chLowPre:find("lookingforgroup", 1, true) ~= nil
        or chLowPre:find("procurandogrupo", 1, true) ~= nil
        or chLowPre:find("buscargrupo", 1, true) ~= nil
        or chLowPre == "lfg"
        or chLowPre == "world"
        or chLowPre == "global"
    )
    local bgGlobalOn = isDedicatedLfgChan and ((not sTop) or sTop.globalChatLfgScan ~= false)

    -- Idle optimization: always capture dedicated LFG/World channels passively in background;
    -- otherwise skip strangers before allocating cleaned strings unless LFG UI/watchers are active.
    local listenGlobal = bgGlobalOn or IsGlobalLfgListenerActive()
    local senderLkPre, _, senderDispPre = Compat.ParseCharacterFields(cleanSender)
    if not listenGlobal then
        if not senderLkPre then return end
        local alertsOn = (not sTop) or sTop.clanLfgAlertEnabled ~= false
        if not alertsOn then return end
        local quickSocial = (Store.socialByLookup and Store.socialByLookup[senderLkPre] ~= nil)
            or (Store.GetWatchlistTable and (Store:GetWatchlistTable() or {})[senderLkPre] ~= nil)
            or (Compat.IsGuildMember and Compat.IsGuildMember(nil, nil, senderDispPre or cleanSender))
        if not quickSocial then
            return
        end
    end

    local cleanMsg
    if rawMsg:find("|", 1, true) then
        cleanMsg = Compat.CleanInput(rawMsg)
        if not cleanMsg then return end
    end

    local scanLow = FoldChatAscii(cleanMsg or rawMsg)
    if not MatchesLfgText(scanLow) then return end

    local s = ns.db and ns.db.settings
    if (not s) or (s.lfgAntiSpam ~= false) then
        if MatchesSpamText(scanLow) then
            return
        end
    end

    cleanMsg = cleanMsg or Compat.CleanInput(rawMsg)
    local cleanGuid = Safe.String(select(10, ...))
    local senderLk, senderDisp = senderLkPre, senderDispPre
    if not senderLk or not senderDisp then
        senderLk, _, senderDisp = Compat.ParseCharacterFields(cleanSender)
    end
    if not cleanMsg or not senderLk or Compat.IsMe(senderDisp, cleanGuid) then return end

    local isClan, isAllied, isFriend, isWatchlist, resolvedGuild = Clan:GetPlayerRelationshipFlags(
        senderLk,
        senderDisp,
        cleanGuid,
        nil
    )
    local scanGlobal = listenGlobal and ((not s) or (s.embedLfgWindow ~= false and s.globalChatLfgScan ~= false))
    if (not scanGlobal) and not (isAllied or isFriend or isWatchlist or isClan) then
        return
    end

    local low = (cleanMsg == rawMsg) and scanLow or FoldChatAscii(cleanMsg)
    local isDng = IsDungeonLFGText(cleanMsg, nil)
    local msgMode, roleHint, chatMeta = Clan:ClassifyChatLfgMessage(low)
    if (not isDedicatedLfgChan) and (not (isAllied or isFriend or isWatchlist or isClan)) and (not (chatMeta and chatMeta.activityName)) and (not isDng) then
        return
    end
    if chatMeta and chatMeta.categoryKind == "DUNGEONS" then
        isDng = true
    end
    local nowTs = time()

    if scanGlobal then
        Clan.globalChatLFG = Clan.globalChatLFG or {}
        local chShort = chShortPre
        if eventName == "CHAT_MSG_SAY" then
            chShort = L["Say"]
        elseif eventName == "CHAT_MSG_YELL" then
            chShort = L["Yell"]
        end
        local row = AcquireGlobalChatSlot(Clan.globalChatLFG, senderLk)
        local newNote = (Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 130)) or cleanMsg:sub(1, 130)
        local newAct = (chatMeta and chatMeta.activityName)
            or ((chShort ~= "" and ("[" .. chShort .. "] ") or "") .. ((Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 36)) or cleanMsg:sub(1, 36)))
        local sameRecentMacro = (row.lookupKey == senderLk)
            and (row.note == newNote)
            and (row.activity == newAct)
            and (row.mode == msgMode)
            and (row.role == roleHint)
            and (nowTs - (row.listedAt or row.updatedAt or 0)) < 180
        row.sourceType = "PUBLIC_CHAT"
        row.lookupKey = senderLk
        row.guid = cleanGuid
        row.displayName = senderDisp
        row.guild = resolvedGuild
        row.channel = Compat.CleanPayloadField and Compat.CleanPayloadField(chShort, 28) or ""
        row.mode = msgMode
        row.role = roleHint
        row.activity = newAct
        row.note = newNote
        row.isDungeon = isDng
        row.categoryKind = (chatMeta and chatMeta.categoryKind) or (isDng and "DUNGEONS" or nil)
        row.minActLvl = chatMeta and chatMeta.minActLvl or nil
        row.maxActLvl = chatMeta and chatMeta.maxActLvl or nil
        row.numMembers = chatMeta and chatMeta.numMembers or nil
        row.maxMembers = chatMeta and chatMeta.maxMembers or nil
        row.needT = chatMeta and chatMeta.needT or nil
        row.needH = chatMeta and chatMeta.needH or nil
        row.needD = chatMeta and chatMeta.needD or nil
        row.soloRoles = chatMeta and chatMeta.soloRoles or nil
        if not sameRecentMacro then
            row.listedAt = nowTs
        else
            row.listedAt = row.listedAt or row.updatedAt or nowTs
        end
        row.updatedAt = nowTs
        Clan.globalChatLFG[senderLk] = row
        PruneAndBoundByTimestamp(Clan.globalChatLFG, Clan.MAX_GLOBAL_CHAT_LFG or 35, 600, nowTs)
        if not sameRecentMacro then
            Clan:InvalidateLfgListCache()
            Clan:MaybeTriggerLfgWatcher(row, "PUBLIC_CHAT")
            if IsClanOrLFGVisible() then
                local nowMonoEmit = (GetTime and GetTime()) or 0
                local lastPubAt = Clan._lastPublicLfgEmitAt or 0
                if (nowMonoEmit - lastPubAt) >= 3.5 then
                    Clan._lastPublicLfgEmitAt = nowMonoEmit
                    QueueClanEmit(2.2)
                elseif not Clan._clanEmitQueued then
                    Clan._lastPublicLfgEmitAt = nowMonoEmit
                    QueueClanEmit(3.5 - (nowMonoEmit - lastPubAt))
                end
            end
        end
    end

    if not (isAllied or isFriend or isWatchlist or isClan) then
        return
    end

    Clan.externalLFG = Clan.externalLFG or {}
    local extNote = Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 120) or cleanMsg:sub(1, 120)
    local extAct = (chatMeta and chatMeta.activityName) or (Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 44) or cleanMsg:sub(1, 44))
    local extSlot = Clan.externalLFG[senderLk]
    local extSameRecent = type(extSlot) == "table"
        and extSlot.note == extNote
        and extSlot.activity == extAct
        and extSlot.mode == msgMode
        and (nowTs - (extSlot.listedAt or extSlot.updatedAt or 0)) < 180
    if type(extSlot) ~= "table" then
        extSlot = {}
        Clan.externalLFG[senderLk] = extSlot
    end
    extSlot.sourceType = "CHAT"
    extSlot.lookupKey = senderLk
    extSlot.guid = cleanGuid
    extSlot.displayName = senderDisp
    extSlot.guild = resolvedGuild
    extSlot.mode = msgMode
    extSlot.role = roleHint
    extSlot.soloRoles = chatMeta and chatMeta.soloRoles or nil
    extSlot.activity = extAct
    extSlot.categoryKind = (chatMeta and chatMeta.categoryKind) or (isDng and "DUNGEONS" or nil)
    extSlot.minActLvl = chatMeta and chatMeta.minActLvl or nil
    extSlot.maxActLvl = chatMeta and chatMeta.maxActLvl or nil
    extSlot.numMembers = chatMeta and chatMeta.numMembers or nil
    extSlot.maxMembers = chatMeta and chatMeta.maxMembers or nil
    extSlot.needT = chatMeta and chatMeta.needT or nil
    extSlot.needH = chatMeta and chatMeta.needH or nil
    extSlot.needD = chatMeta and chatMeta.needD or nil
    extSlot.keyLvl = 0
    extSlot.ilvl = 0
    extSlot.note = extNote
    extSlot.isDungeon = isDng
    extSlot.isFriend = isFriend
    extSlot.isWatchlist = isWatchlist
    if not extSameRecent then
        extSlot.listedAt = nowTs
    else
        extSlot.listedAt = extSlot.listedAt or extSlot.updatedAt or nowTs
    end
    extSlot.updatedAt = nowTs

    PruneAndBoundByTimestamp(Clan.externalLFG, Clan.MAX_EXTERNAL_LFG or 40, 1800, nowTs)

    local srcBadge = (isFriend or isWatchlist) and L["Friends"] or (isAllied and L["Allied Clans"] or L["Clan LFG"])
    local shortNotifNote = Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 90) or cleanMsg:sub(1, 90)
    local shortNotifAct = (chatMeta and chatMeta.activityName) or (Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanMsg, 44) or cleanMsg:sub(1, 44))
    local notifiedExternal = Clan:MaybeNotifyClanLFG(
        senderLk,
        senderDisp,
        nil,
        shortNotifNote,
        shortNotifAct,
        isDng,
        "ALLY_LFG",
        nil,
        srcBadge
    )
    Clan:MaybeTriggerLfgWatcher(Clan.externalLFG[senderLk], "CHAT")

    QueueClanEmit(0.6)
end

function Clan:ApplyAutoInstanceStatus()
    local clanOn = (not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan") or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("clan"))
    if not clanOn then return end
    if not (ns.db and ns.db.settings and ns.db.settings.autoStatusInstance) then return end
    if self:IsMessagingLocked() then return end
    local inInst, instType = Safe.Call(IsInInstance)
    local bucket = Store:GetClanScopeData()
    if inInst ~= true then
        if self._didAutoBusyTag then
            self._didAutoBusyTag = false
            bucket.myTag = "NONE"
            if ns.db.settings.clanSync and (GetTime() - (self.lastSyncSentAt or 0)) >= (self.MIN_SEND_INTERVAL or 5) then
                self:SendGuildSync(("TAG~%s~NONE~%s"):format(ns.version or "0.0.0", Compat.CleanPayloadField(bucket.myNote or "", 36)))
            end
            ns:Emit("CLAN_UPDATED")
        end
        return
    end
    local autoTag
    if instType == "party" then
        autoTag = "MPLUS"
    elseif instType == "raid" then
        autoTag = "RAID"
    elseif instType == "pvp" or instType == "arena" then
        autoTag = "PVP"
    end
    if not autoTag then return end
    if bucket.myTag == autoTag then return end
    self._didAutoBusyTag = true
    bucket.myTag = autoTag
    if ns.db.settings.clanSync and (GetTime() - (self.lastSyncSentAt or 0)) >= (self.MIN_SEND_INTERVAL or 5) then
        self:SendGuildSync(("TAG~%s~%s~%s"):format(ns.version or "0.0.0", autoTag, Compat.CleanPayloadField(bucket.myNote or "", 36)))
    end
    ns:Emit("CLAN_UPDATED")
end

local function ParseEventCountdownMinutes(whenText, createdAt)
    if type(whenText) ~= "string" or whenText == "" then return nil end
    local low = whenText:lower()

    -- Relative offsets written by players: "in 20m", "em 30 min", "in 1h", etc.
    if createdAt and createdAt > 0 then
        local relMins = tonumber(low:match("^%s*[ie][nm]%s+(%d+)%s*m")) or tonumber(low:match("^(%d+)%s*min"))
        if relMins and relMins > 0 and relMins <= 720 then
            return ((createdAt + relMins * 60) - time()) / 60
        end
        local relHours = tonumber(low:match("^%s*[ie][nm]%s+(%d+)%s*h"))
        if relHours and relHours > 0 and relHours <= 12 then
            return ((createdAt + relHours * 3600) - time()) / 60
        end
    end

    local hour, minute = ExtractEventClockTime(whenText)
    if not hour or hour > 24 or minute > 59 then
        return nil
    end
    if hour == 24 then hour = 0 end

    local nowTs = time()
    local nowTbl = date("*t", nowTs)
    local todayDays = CivilDays(nowTbl.year, nowTbl.month, nowTbl.day)
    local targetDays = nil

    local dayStr, monStr, yrStr = low:match("(%d%d?)/(%d%d?)/(%d%d%d?%d?)")
    if not dayStr then
        dayStr, monStr = low:match("(%d%d?)/(%d%d?)")
    end
    if dayStr and monStr then
        local dNum = tonumber(dayStr)
        local mNum = tonumber(monStr)
        if not mNum or mNum < 1 or mNum > 12 or not dNum or dNum < 1 or dNum > 31 then
            return nil
        end
        local refTbl = (createdAt and createdAt > 0) and date("*t", createdAt) or nowTbl
        local yNum = tonumber(yrStr)
        if yNum and yNum < 100 then
            yNum = 2000 + yNum
        elseif not yNum then
            yNum = refTbl.year or nowTbl.year or 2026
            if mNum < (refTbl.month or 1) and ((refTbl.month or 1) >= 11 or mNum <= 2) then
                yNum = yNum + 1
            end
        end
        if dNum > DaysInCalendarMonth(yNum, mNum) then
            return nil
        end
        targetDays = CivilDays(yNum, mNum, dNum)
    elseif low:find("tomorrow", 1, true) or low:find("amanh", 1, true) or low:find("mañan", 1, true) or low:find("manan", 1, true) then
        local refTbl = (createdAt and createdAt > 0) and date("*t", createdAt) or nowTbl
        targetDays = CivilDays(refTbl.year, refTbl.month, refTbl.day) + 1
    elseif low:find("today", 1, true) or low:find("hoje", 1, true) or low:find("hoy", 1, true) then
        if createdAt and (nowTs - createdAt) > 72000 then
            return nil
        end
        local refTbl = (createdAt and createdAt > 0) and date("*t", createdAt) or nowTbl
        targetDays = CivilDays(refTbl.year, refTbl.month, refTbl.day)
    end

    local nowMins = (nowTbl.hour or 0) * 60 + (nowTbl.min or 0)
    local evtMins = hour * 60 + minute
    if targetDays ~= nil then
        return ((targetDays - todayDays) * 1440) + (evtMins - nowMins)
    end

    -- Dateless clock timestamps like "21:00" only stay eligible within 20 hours of creation.
    if createdAt and (nowTs - createdAt) > 72000 then
        return nil
    end
    local diff = evtMins - nowMins
    if diff < -60 then
        diff = diff + 1440
    end
    return diff
end

local function ComputeCalendarCountdownMinutes(calEvt)
    if type(calEvt) ~= "table" then
        return nil
    end
    local curYear, curMonth, curDay, curHour, curMin = GetCurrentCalendarParts()
    local deltaDays
    if calEvt.year and calEvt.month and calEvt.monthDay then
        deltaDays = CivilDays(calEvt.year, calEvt.month, calEvt.monthDay) - CivilDays(curYear, curMonth, curDay)
    else
        deltaDays = tonumber(calEvt.dayDelta) or 99
    end
    if deltaDays < -1 or deltaDays > 1 then
        return nil
    end
    local nowMins = (curHour * 60) + curMin
    local targetMins = (deltaDays * 1440) + ((calEvt.hour or 0) * 60) + (calEvt.minute or 0)
    return targetMins - nowMins
end

function Clan:CheckUpcomingEventReminders()
    local s = ns.db and ns.db.settings
    if s and s.clanEventReminders == false then return 600 end
    if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("clan") then return 600 end
    local bucket = Store and Store.GetClanScopeData and Store:GetClanScopeData()
    local hasGuildEvents = (bucket and type(bucket.events) == "table" and next(bucket.events) ~= nil)
    local hasCalEvents = (type(self.calendarEvents) == "table" and #self.calendarEvents > 0)
    if not hasGuildEvents and not hasCalEvents then
        return 600
    end
    self._remindedEventStages = self._remindedEventStages or {}
    local minUpcomingMins = nil

    local function FireReminder(remKey, title, minsUntil, eventId, rightView)
        if minsUntil > 15 or minsUntil < -1 then return end
        if type(remKey) == "string" and remKey:sub(1, 3) == "sc:" and Compat.ShouldShowGuildFeatures and not Compat.ShouldShowGuildFeatures() then
            return
        end
        local stage = (minsUntil <= 5) and 5 or 15
        if (self._remindedEventStages[remKey] or 99) <= stage then
            return
        end
        self._remindedEventStages[remKey] = stage

        local remFocusSil = (Compat.IsFocusSilenced and Compat.IsFocusSilenced()) == true
        local timeLabel = (minsUntil <= 1) and L["Starting now!"] or L["Starts in ~%d min"]:format(math.max(1, math.ceil(minsUntil)))
        local evtLink = eventId
            and ("|Haddon:SCentral:clanevt:" .. tostring(eventId) .. "|h|cff58a6ff[" .. L["Open"] .. "]|r|h")
            or ("|Haddon:SCentral:clanevt:calendar|h|cff58a6ff[" .. L["Open"] .. "]|r|h")
        if not remFocusSil then
            ns:Print("|cfff2c94c[%s]|r %s — %s %s", L["Event Reminder"], title, timeLabel, evtLink)
            PlayClanAlertSound(self, SOUNDKIT and (SOUNDKIT.MAP_PING or 3175))
        end
        ns:Emit("ADDON_MESSAGE_NOTIFY", {
            id = "evrem:" .. remKey .. ":" .. tostring(stage),
            kind = "CLAN_EVENT",
            sourceTag = L["Event Reminder"],
            sender = title,
            text = timeLabel,
            eventId = eventId,
            clanRightView = rightView or "events",
            ts = time(),
            priority = 2,
            totalDuration = 16.0,
        })
    end

    local _, myKey = ResolveSelfIdentity()
    if hasGuildEvents and myKey then
        for _, evt in pairs(bucket.events) do
            if IsVisibleClanEvent(self, evt) and evt.isOpen ~= false and evt.signups and evt.signups[myKey] then
                local mins = ParseEventCountdownMinutes(evt.whenText, evt.createdAt)
                if mins then
                    if mins > -1 and (not minUpcomingMins or mins < minUpcomingMins) then
                        minUpcomingMins = mins
                    end
                    FireReminder("sc:" .. tostring(evt.id), evt.title or L["Guild Event"], mins, evt.id, "events")
                end
            end
        end
    end

    local calEnum = Enum and Enum.CalendarStatus
    local statusAvail = (calEnum and calEnum.Available) or 1
    local statusConf = (calEnum and calEnum.Confirmed) or 3
    local statusStandby = (calEnum and calEnum.Standby) or 5
    local statusSigned = (calEnum and calEnum.Signedup) or 6
    local statusTent = (calEnum and calEnum.Tentative) or 8

    if type(self.calendarEvents) == "table" then
        for _, cal in ipairs(self.calendarEvents) do
            if type(cal) == "table" then
                local st = tonumber(cal.inviteStatus)
                local attending = (st == statusAvail or st == statusConf or st == statusStandby or st == statusSigned or st == statusTent)
                    or (cal.invitedBy and cal.invitedBy ~= "" and Compat.IsMe(cal.invitedBy))
                if attending then
                    local mins = ComputeCalendarCountdownMinutes(cal)
                    if mins then
                        if mins > -1 and (not minUpcomingMins or mins < minUpcomingMins) then
                            minUpcomingMins = mins
                        end
                        local calKey = ("cal:%s:%d-%d-%d:%d:%d"):format(
                            tostring(cal.eventID or cal.title),
                            tonumber(cal.year) or 0,
                            tonumber(cal.month) or 0,
                            tonumber(cal.monthDay) or 0,
                            tonumber(cal.hour) or 0,
                            tonumber(cal.minute) or 0
                        )
                        FireReminder(calKey, cal.title or L["Calendar Event"], mins, nil, "events")
                    end
                end
            end
        end
    end

    local nextDelay = 600
    if minUpcomingMins then
        if minUpcomingMins <= 5 then
            nextDelay = 60
        elseif minUpcomingMins <= 15 then
            nextDelay = math.max(30, math.floor((minUpcomingMins - 5) * 60))
        elseif minUpcomingMins <= 60 then
            nextDelay = math.max(60, math.floor((minUpcomingMins - 15) * 60))
        else
            nextDelay = 600
        end
    end
    return nextDelay
end

function Clan:ScheduleNextEventReminderCheck()
    if self._reminderTimer then
        self._reminderTimer:Cancel()
        self._reminderTimer = nil
    end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if not (C_Timer and C_Timer.After) then return end
    local delay = self:CheckUpcomingEventReminders() or 600
    self._reminderTimer = C_Timer.NewTimer(delay, function()
        self._reminderTimer = nil
        Clan:ScheduleNextEventReminderCheck()
    end)
end

function Clan:GetRosterHistoryLimit()
    local raw = ns.db and ns.db.settings and tonumber(ns.db.settings.clanRosterHistoryLimit)
    local lim = raw and math.floor(raw) or (Clan.MAX_ROSTER_HISTORY or 60)
    if lim < 25 then lim = 25 elseif lim > 200 then lim = 200 end
    return lim
end

function Clan:SetRosterHistoryLimit(limit)
    local lim = math.floor(tonumber(limit) or 60)
    if lim < 25 then lim = 25 elseif lim > 200 then lim = 200 end
    if ns.db and ns.db.settings then
        ns.db.settings.clanRosterHistoryLimit = lim
    end
    local bucket = Store:GetClanScopeData()
    if type(bucket.rosterHistory) == "table" then
        while #bucket.rosterHistory > lim do
            table.remove(bucket.rosterHistory)
        end
    end
    ns:Emit("CLAN_UPDATED")
    return lim
end

function Clan:ClearRosterHistory()
    local bucket = Store:GetClanScopeData()
    if type(bucket.rosterHistory) == "table" then
        wipe(bucket.rosterHistory)
    else
        bucket.rosterHistory = {}
    end
    ns:Emit("CLAN_UPDATED")
end

function Clan:GetRosterHistory()
    local bucket = Store:GetClanScopeData()
    return bucket.rosterHistory or {}
end

local histSeenScratch = {}
local histSnapScratch = {}
local histPackBuf = {}

local function PackSnapshotMember(name, rank, rankIdx, level, classFile)
    return table.concat({
        tostring(name or ""):gsub("[\t\r\n]", " "),
        tostring(rank or ""):gsub("[\t\r\n]", " "),
        tostring(tonumber(rankIdx) or -1),
        tostring(tonumber(level) or 0),
        tostring(classFile or ""):gsub("[\t\r\n]", ""),
    }, "\t")
end

local function UnpackSnapshotMember(val)
    if type(val) == "string" then
        local n, r, ri, lvl, cls = val:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
        if n ~= nil then
            return n, r or "", tonumber(ri) or -1, tonumber(lvl) or 0, (cls ~= "" and cls or nil)
        end
        local n2, r2 = val:match("^([^\t]*)\t(.*)$")
        return n2 or val, r2 or "", -1, 0, nil
    elseif type(val) == "table" then
        return val.name or "", val.rank or "", tonumber(val.rankIdx) or -1, tonumber(val.level) or 0, val.classFile
    end
    return "", "", -1, 0, nil
end

local function UnpackPackedRosterSnapshot(prevSnap, dest)
    wipe(dest)
    if type(prevSnap) ~= "table" then return end
    if type(prevSnap.packed) == "string" and prevSnap.packed ~= "" then
        for line in prevSnap.packed:gmatch("[^\n]+") do
            local lk, rest = line:match("^([^\t]+)\t(.*)$")
            if lk and lk ~= "" and rest then
                dest[lk] = rest
            end
        end
    elseif type(prevSnap.members) == "table" then
        for lk, val in pairs(prevSnap.members) do
            if type(val) == "string" then
                dest[lk] = val
            elseif type(val) == "table" then
                dest[lk] = PackSnapshotMember(val.name, val.rank, val.rankIdx, val.level, val.classFile)
            end
        end
    end
end

local function UpdateGuildRosterHistory()
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then return end
    if not (IsInGuild and IsInGuild()) then return end
    local nowClock = (GetTime and GetTime()) or 0
    if Clan._lastRosterHistoryAt and (nowClock - Clan._lastRosterHistoryAt) < 60 then
        return
    end
    local gName = GetGuildInfo and Safe.String(GetGuildInfo("player"))
    local total = GetNumGuildMembers and Safe.Number(GetNumGuildMembers()) or 0
    if not gName or gName == "" or not total or total <= 0 then return end
    Clan._lastRosterHistoryAt = nowClock

    local bucket = Store:GetClanScopeData()
    local prevSnap = bucket.rosterSnapshot
    bucket.rosterHistory = bucket.rosterHistory or {}
    local hasStoredData = type(prevSnap) == "table" and prevSnap._initialized and prevSnap._guild == gName
        and (type(prevSnap.packed) == "string" or type(prevSnap.members) == "table")
    local snapMembers = histSnapScratch
    if hasStoredData then
        UnpackPackedRosterSnapshot(prevSnap, snapMembers)
    else
        wipe(snapMembers)
        bucket.rosterSnapshot = {
            _initialized = true,
            _guild = gName,
            packed = "",
        }
    end
    local canDiff = hasStoredData and next(snapMembers) ~= nil

    wipe(histSeenScratch)
    local now = time()
    local currentCount = 0
    local histChanged = false
    local snapDirty = (not hasStoredData)

    local function PushHist(kind, name, detail, classFile, level, rawZone)
        histChanged = true
        local entry = {
            kind = kind,
            name = name,
            detail = detail or "",
            ts = now,
        }
        if classFile and classFile ~= "" then entry.classFile = classFile end
        if level and level > 0 then entry.level = level end
        if rawZone and rawZone ~= "" then
            local cleanZone = rawZone:gsub("[\t\r\n]", " ")
            if cleanZone ~= "" then
                entry.zone = (Compat.TruncateUtf8 and Compat.TruncateUtf8(cleanZone, 36)) or cleanZone:sub(1, 36)
            end
        end
        table.insert(bucket.rosterHistory, 1, entry)
    end

    for i = 1, total do
        local ok, fullName, rankName, rankIndex, level, _, zone, _, _, _, _, classFile = pcall(GetGuildRosterInfo, i)
        if ok and fullName then
            local lk, _, dispName = Compat.ParseCharacterFields(Safe.String(fullName))
            if lk and dispName then
                histSeenScratch[lk] = true
                currentCount = currentCount + 1
                local cleanName = dispName:gsub("[\t\r\n]", " ")
                local cleanRank = (Safe.String(rankName) or ""):gsub("[\t\r\n]", " ")
                local cleanRankIdx = Safe.Number(rankIndex) or -1
                local cleanLvl = Safe.Number(level) or 0
                local cleanCls = Safe.String(classFile) or ""
                local packedNow = PackSnapshotMember(cleanName, cleanRank, cleanRankIdx, cleanLvl, cleanCls)
                local prevRaw = snapMembers[lk]
                if not prevRaw then
                    snapDirty = true
                    snapMembers[lk] = packedNow
                    if canDiff then
                        PushHist("JOINED", cleanName, cleanRank, cleanCls, cleanLvl, Safe.String(zone))
                    end
                elseif prevRaw ~= packedNow then
                    snapDirty = true
                    local _, prevRank, prevRankIdx = UnpackSnapshotMember(prevRaw)
                    snapMembers[lk] = packedNow
                    if prevRank ~= cleanRank and cleanRank ~= "" then
                        if canDiff then
                            local rKind = "RANK"
                            if prevRankIdx >= 0 and cleanRankIdx >= 0 and prevRankIdx ~= cleanRankIdx then
                                rKind = (cleanRankIdx < prevRankIdx) and "PROMOTED" or "DEMOTED"
                            end
                            PushHist(rKind, cleanName, (prevRank ~= "" and (prevRank .. " -> " .. cleanRank)) or cleanRank, cleanCls, cleanLvl, Safe.String(zone))
                        end
                    end
                end
            end
        end
    end
    if currentCount == 0 then
        wipe(snapMembers)
        return
    end

    for k, prevRaw in pairs(snapMembers) do
        if not histSeenScratch[k] then
            snapDirty = true
            if canDiff then
                local prevName, prevRank, _, prevLvl, prevCls = UnpackSnapshotMember(prevRaw)
                PushHist("LEFT", prevName, prevRank, prevCls, prevLvl, nil)
            end
            snapMembers[k] = nil
        end
    end

    if snapDirty then
        -- Serialize as one packed string so login does not hold 1,000+ hash-table entries in memory.
        wipe(histPackBuf)
        local nPack = 0
        for lk, pairStr in pairs(snapMembers) do
            local cleanLk = tostring(lk):gsub("[\t\r\n]", "")
            nPack = nPack + 1
            histPackBuf[nPack] = cleanLk .. "\t" .. tostring(pairStr or "\t")
        end
        bucket.rosterSnapshot._initialized = true
        bucket.rosterSnapshot._guild = gName
        bucket.rosterSnapshot.packed = table.concat(histPackBuf, "\n")
        bucket.rosterSnapshot.members = nil
        bucket.rosterSnapshot.updatedAt = now
        wipe(histPackBuf)
    end
    wipe(snapMembers)

    if histChanged and #bucket.rosterHistory > 0 then
        local maxKeep = Clan:GetRosterHistoryLimit()
        for i = #bucket.rosterHistory, 1, -1 do
            local h = bucket.rosterHistory[i]
            if type(h) ~= "table" or (now - (h.ts or 0)) > (60 * 86400) then
                table.remove(bucket.rosterHistory, i)
            end
        end
        while #bucket.rosterHistory > maxKeep do
            table.remove(bucket.rosterHistory)
        end
    end
end

local CLAN_EXTERNAL_CHAT_EVENTS = { "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL" }

function Clan:SyncExternalChatEvents()
    local s = ns.db and ns.db.settings
    local modOk = (not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan") or Compat.IsModuleEnabled("lfg")
    local wantExternal = modOk and ((not s) or (s.embedLfgWindow ~= false) or (s.clanLfgAlertEnabled ~= false))
    if wantExternal then
        if not self._externalChatEventsOn then
            self._externalChatEventsOn = true
            for _, ev in ipairs(CLAN_EXTERNAL_CHAT_EVENTS) do
                ns.RegisterEvent(self, ev, OnExternalChatPassive)
            end
        end
    elseif self._externalChatEventsOn then
        self._externalChatEventsOn = false
        for _, ev in ipairs(CLAN_EXTERNAL_CHAT_EVENTS) do
            ns.UnregisterEvent(self, ev)
        end
    end
end

function Clan:TrimBrowseUiMemory(skipGc)
    self._allSweepGen = (self._allSweepGen or 0) + 1
    self._allSweepQueue = nil
    self._lfgListCache = nil
    self._lfgListCacheCount = 0
    self._lfgWrapperPool = nil
    self._lfgWrapperPoolCount = 0
    self._badgeLfgDirty = true
    self._tooltipMembersCache = nil
    self._inspectOutScratch = nil
    self._inspectStateScratch = nil
    self._inspectTagPoolsScratch = nil
    self._scanPreSlotsScratch = nil
    self._lfgListSeenScratch = nil
    self._lfgPushCtxScratch = nil
    self._chatWordsScratch = nil
    self._chatMetaScratch = nil
    self._dirtySearchIds = nil
    self._dirtySearchIdCount = 0
    self._dirtySearchBatchBuf = nil
    self._dirtySearchTooMany = false
    self._officialFreshKeysScratch = nil
    self._officialScanQueueResults = nil
    self._scanActIdsScratch = nil
    self._scanActSeenScratch = nil
    self._scanActNamesScratch = nil
    self._trustedBdDirty = true
    local nowEpoch = time()
    local watchActive = self:HasActiveLfgWatchers()
    if type(self.officialLfgCache) == "table" then
        if next(self.officialLfgCache) == nil then
            self.officialLfgCache = {}
            self._officialByResId = {}
        else
            PruneAndBoundByTimestamp(self.officialLfgCache, 80, watchActive and 240 or 150, nowEpoch)
            if type(self._officialByResId) == "table" then
                for rid, cached in pairs(self._officialByResId) do
                    if type(cached) ~= "table" or self.officialLfgCache[cached.lookupKey] ~= cached then
                        self._officialByResId[rid] = nil
                    end
                end
            end
        end
    end
    if type(self.lfgPlayerInfoByLookup) == "table" then
        if next(self.lfgPlayerInfoByLookup) == nil then
            self.lfgPlayerInfoByLookup = {}
            self._lfgPlayerInfoCount = 0
        else
            PruneAndBoundByTimestamp(self.lfgPlayerInfoByLookup, 60, 600, nowEpoch)
            local recount = 0
            for _ in pairs(self.lfgPlayerInfoByLookup) do recount = recount + 1 end
            self._lfgPlayerInfoCount = recount
        end
    end
    if (not skipGc) and ns.RequestIdleGcStep then
        ns:RequestIdleGcStep(120, 0.8)
    end
end

function Clan:TrimRuntimeCaches(hardTrim)
    local nowEpoch = time()
    local nowMono = (GetTime and GetTime()) or 0
    local uiVisible = IsClanOrLFGVisible()
    if (not uiVisible) and (self._lfgListCache ~= nil or self._lfgWrapperPool ~= nil or self._tooltipMembersCache ~= nil or self._scanPreSlotsScratch ~= nil) then
        self:TrimBrowseUiMemory(true)
    end
    if type(self.lfgAlertCooldowns) == "table" then
        for k, ts in pairs(self.lfgAlertCooldowns) do
            if (nowEpoch - (tonumber(ts) or 0)) >= 240 then
                self.lfgAlertCooldowns[k] = nil
            end
        end
        if next(self.lfgAlertCooldowns) == nil or hardTrim then self.lfgAlertCooldowns = {} end
    end
    if type(self.lfgWatcherCooldowns) == "table" then
        for k, ts in pairs(self.lfgWatcherCooldowns) do
            if (nowEpoch - (tonumber(ts) or 0)) >= 240 then
                self.lfgWatcherCooldowns[k] = nil
            end
        end
        if next(self.lfgWatcherCooldowns) == nil or hardTrim then self.lfgWatcherCooldowns = {} end
    end
    if type(self.globalChatLFG) == "table" and next(self.globalChatLFG) ~= nil then
        PruneAndBoundByTimestamp(self.globalChatLFG, hardTrim and 12 or (self.MAX_GLOBAL_CHAT_LFG or 25), hardTrim and 180 or 420, nowEpoch)
    elseif type(self.globalChatLFG) == "table" then
        self.globalChatLFG = {}
    end
    if type(self.externalLFG) == "table" and next(self.externalLFG) ~= nil then
        PruneAndBoundByTimestamp(self.externalLFG, hardTrim and 15 or (self.MAX_EXTERNAL_LFG or 25), hardTrim and 600 or 1200, nowEpoch)
    elseif type(self.externalLFG) == "table" then
        self.externalLFG = {}
    end
    if type(self.officialLfgCache) == "table" and next(self.officialLfgCache) ~= nil then
        local offCap = (hardTrim and not uiVisible) and 20 or (uiVisible and 100 or 50)
        PruneAndBoundByTimestamp(self.officialLfgCache, offCap, uiVisible and 240 or 120, nowEpoch)
        if type(self._officialByResId) == "table" then
            for rid, cached in pairs(self._officialByResId) do
                if type(cached) ~= "table" or self.officialLfgCache[cached.lookupKey] ~= cached then
                    self._officialByResId[rid] = nil
                end
            end
            if next(self._officialByResId) == nil then self._officialByResId = {} end
        end
    elseif type(self.officialLfgCache) == "table" then
        self.officialLfgCache = {}
        self._officialByResId = {}
    end
    if type(self.lfgPlayerInfoByLookup) == "table" and next(self.lfgPlayerInfoByLookup) ~= nil then
        local piCap = (hardTrim and not uiVisible) and 20 or (uiVisible and 80 or 40)
        PruneAndBoundByTimestamp(self.lfgPlayerInfoByLookup, piCap, 600, nowEpoch)
        local recount = 0
        for _ in pairs(self.lfgPlayerInfoByLookup) do recount = recount + 1 end
        self._lfgPlayerInfoCount = recount
        if recount == 0 then self.lfgPlayerInfoByLookup = {} end
    elseif type(self.lfgPlayerInfoByLookup) == "table" then
        self.lfgPlayerInfoByLookup = {}
        self._lfgPlayerInfoCount = 0
    end
    if type(self.seenAllianceRelay) == "table" then
        for k, ts in pairs(self.seenAllianceRelay) do
            if (nowMono - (tonumber(ts) or 0)) > 180 then
                self.seenAllianceRelay[k] = nil
            end
        end
        if next(self.seenAllianceRelay) == nil then self.seenAllianceRelay = {} end
    end
    if type(self.signupAlertCooldowns) == "table" then
        for k, ts in pairs(self.signupAlertCooldowns) do
            if (nowMono - (tonumber(ts) or 0)) > 60 then
                self.signupAlertCooldowns[k] = nil
            end
        end
        if next(self.signupAlertCooldowns) == nil then self.signupAlertCooldowns = {} end
    end
    if type(self.scoutAlertCooldowns) == "table" then
        for k, ts in pairs(self.scoutAlertCooldowns) do
            if (nowMono - (tonumber(ts) or 0)) > 60 then
                self.scoutAlertCooldowns[k] = nil
            end
        end
        if next(self.scoutAlertCooldowns) == nil then self.scoutAlertCooldowns = {} end
    end
    if type(self.passiveChatProfs) == "table" then
        local maxAge = self.PASSIVE_PROF_TTL or 1800
        local pCnt = 0
        for k, rec in pairs(self.passiveChatProfs) do
            if type(rec) ~= "table" or (nowEpoch - (tonumber(rec.ts or rec.updatedAt) or 0)) > maxAge then
                self.passiveChatProfs[k] = nil
            else
                pCnt = pCnt + 1
            end
        end
        if pCnt == 0 or (hardTrim and pCnt > 25) then
            self.passiveChatProfs = {}
        end
    end
    if type(self.peerVersions) == "table" then
        local vc = 0
        for _ in pairs(self.peerVersions) do vc = vc + 1 end
        if vc > (hardTrim and 100 or 200) then
            self.peerVersions = {}
        end
    end
    if type(self.peerChatSources) == "table" then
        local sc = 0
        for _ in pairs(self.peerChatSources) do sc = sc + 1 end
        if sc > (hardTrim and 100 or 200) then
            self.peerChatSources = {}
        end
    end
    local clanRoot = ns.db and ns.db.clan
    if type(clanRoot) == "table" then
        local curScope = (Store and Store._clanScopeCached and not Store._clanScopeCached:find("::_noguild", 1, true)) and Store._clanScopeCached or nil
        if (not curScope or curScope == "") and Compat and Compat.ScopeKey and Compat.Plain and Compat.GuildName then
            local gNow = Compat.GuildName()
            if type(gNow) == "string" and gNow ~= "" then
                curScope = Compat.ScopeKey() .. "::" .. Compat.Plain(gNow)
            end
        end
        local maxHist = self:GetRosterHistoryLimit()
        for sk, bkt in pairs(clanRoot) do
            if type(bkt) == "table" then
                if type(bkt.rosterHistory) == "table" and #bkt.rosterHistory > maxHist then
                    for i = #bkt.rosterHistory, maxHist + 1, -1 do
                        bkt.rosterHistory[i] = nil
                    end
                end
                if curScope and sk ~= curScope and type(bkt.rosterSnapshot) == "table" and bkt.rosterSnapshot.packed ~= nil then
                    bkt.rosterSnapshot.packed = nil
                    bkt.rosterSnapshot._initialized = nil
                end
                if hardTrim and not uiVisible and type(bkt.recipesCache) == "table" then
                    local rc = 0
                    for _ in pairs(bkt.recipesCache) do rc = rc + 1 end
                    if rc > 60 then bkt.recipesCache = {} end
                end
            end
        end
    end
    if not uiVisible then
        self._lfgListCache = nil
        self._lfgListCacheCount = 0
        self._lfgWrapperPool = nil
        self._lfgWrapperPoolCount = 0
        self._badgeLfgSeen = nil
        self._tooltipMembersCache = nil
    end
end

function Clan:Init()
    local guildModOn = (not Compat or not Compat.IsAddonModuleLoaded) or Compat.IsAddonModuleLoaded("guild")
    local lfgModOn = (not Compat or not Compat.IsAddonModuleLoaded) or Compat.IsAddonModuleLoaded("lfg")
    local mainWinOn = (Compat and Compat.IsMainWindowEnabled) and Compat.IsMainWindowEnabled() or false
    if (not guildModOn) and (not lfgModOn) and (not mainWinOn) then
        return
    end
    if guildModOn or mainWinOn then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            pcall(C_ChatInfo.RegisterAddonMessagePrefix, self.PREFIX)
        elseif RegisterAddonMessagePrefix then
            pcall(RegisterAddonMessagePrefix, self.PREFIX)
        end
        ns.RegisterEvent(self, "CHAT_MSG_ADDON", OnAddonMessage)
        ns.RegisterEvent(self, "CHAT_MSG_GUILD", OnGuildChatPassive)
    end
    self:SyncExternalChatEvents()
    ns:On("SETTINGS_UPDATED", function()
        Clan:SyncExternalChatEvents()
    end)
    if guildModOn or mainWinOn then
        ns.RegisterEvent(self, "CALENDAR_UPDATE_EVENT_LIST", function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            Clan:RefreshGameCalendar(false)
            QueueClanEmit(1.0)
        end)
    end
    ns.RegisterEvent(self, "UPDATE_INSTANCE_INFO", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan._savedLockoutsDirty = true
        QueueClanEmit(0.8)
    end)
    ns.RegisterEvent(self, "LFG_UPDATE", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        QueueClanEmit(0.8)
    end)
    ns.RegisterEvent(self, "QUEST_LOG_UPDATE", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan._activeGroupQuestsDirty = true
        if IsClanOrLFGVisible() then
            QueueClanEmit(0.8)
        end
    end)
    ns:On("CLAN_UPDATED", function()
        Clan:InvalidateLfgListCache()
    end)
    ns:On("CLAN_DIPLOMACY_UPDATED", function()
        Clan:InvalidateLfgListCache()
    end)
    ns:On("SOCIAL_UPDATED", function()
        Clan:InvalidateLfgListCache()
    end)
    ns:On("WATCHLIST_UPDATED", function()
        Clan:InvalidateLfgListCache()
    end)
    ns:On("GROUP_UPDATED", function()
        Clan:InvalidateLfgListCache()
    end)
    ns.RegisterEvent(self, "PLAYER_LEVEL_UP", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan._officialActivitiesCache = nil
        Clan:InvalidateLfgListCache()
        if IsClanOrLFGVisible() then
            QueueClanEmit(0.5)
        end
    end)
    ns.RegisterEvent(self, "GUILD_ROSTER_UPDATE", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        local uiVisible = IsClanOrLFGVisible()
        if Compat.SyncRosterForeverNames then
            Compat.SyncRosterForeverNames(false, not uiVisible)
        end
        local nowClock = (GetTime and GetTime()) or 0
        if uiVisible or (Clan._lastRosterHistoryAt == nil) or (nowClock - Clan._lastRosterHistoryAt) >= 180 then
            UpdateGuildRosterHistory()
        end
        QueueClanEmit(1.5)
    end)
    ns.RegisterEvent(self, "GUILD_RANKS_UPDATE", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        QueueClanEmit(0.5)
    end)
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        local clanOn = (not Compat or not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan") or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("clan"))
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (not clanOn)
        then
            Clan._intelDrainPendingCombat = false
            return
        end
        if Clan._intelDrainPendingCombat and type(Clan.intelQueue) == "table" and #Clan.intelQueue > 0 then
            Clan._intelDrainPendingCombat = false
            if C_Timer and C_Timer.After then
                C_Timer.After(0.5, DrainIntelQueue)
            else
                DrainIntelQueue()
            end
        else
            Clan._intelDrainPendingCombat = false
        end
    end)
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        local clanOn = (not Compat or not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan") or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("clan"))
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (not clanOn)
        then
            return
        end
        Clan._pewSeq = (Clan._pewSeq or 0) + 1
        local seq = Clan._pewSeq
        local pewAt = (GetTime and GetTime()) or 0

        local syncSteps = {
            function() Clan:ApplyAutoInstanceStatus() end,
            function() Clan:CheckAutoCloseFullDungeonLFG() end,
            function()
                if Clan.SyncOfficialActiveLfg then
                    Clan:SyncOfficialActiveLfg()
                end
            end,
            function()
                if ns.db and ns.db.settings and ns.db.settings.clanSync and IsInGuild and IsInGuild() then
                    Clan:RequestIntelSync()
                end
            end,
        }

        local function RunPewSyncSteps(idx)
            if Clan._pewSeq ~= seq or idx > #syncSteps then return end
            if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("clan") then return end
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                if ns.RunAfterCombat then
                    ns:RunAfterCombat("clan_pew_sync_steps", function()
                        RunPewSyncSteps(idx)
                    end, false)
                end
                return
            end
            local nowMono = (GetTime and GetTime()) or 0
            local minInt = (Clan.MIN_SEND_INTERVAL or 5) + 0.35
            local waitRem = ((Clan.lastSyncSentAt or 0) + minInt) - nowMono
            if idx == #syncSteps then
                local wbRem = (pewAt + 12.5) - nowMono
                if wbRem > waitRem then
                    waitRem = wbRem
                end
            end
            if waitRem > 0 and C_Timer and C_Timer.After then
                C_Timer.After(waitRem, function()
                    RunPewSyncSteps(idx)
                end)
                return
            end
            syncSteps[idx]()
            RunPewSyncSteps(idx + 1)
        end

        C_Timer.After(6, function()
            if Clan._pewSeq ~= seq then return end
            local function ExecutePewInitSync()
                if Clan._pewSeq ~= seq then return end
                Clan.activeScopeToken = ComputeGuildScopeToken()
                if not Compat.IsModuleEnabled or Compat.IsModuleEnabled("clan") then
                    Clan:AutoDetectMyProfessions(false)
                    Clan:SendVersionHello()
                    Clan:RefreshGameCalendar(false)
                    RunPewSyncSteps(1)
                end
            end
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                if ns.RunAfterCombat then
                    ns:RunAfterCombat("clan_pew_init_sync", ExecutePewInitSync, false)
                end
                return
            end
            ExecutePewInitSync()
        end)
    end)
    ns.RegisterEvent(self, "SKILL_LINES_CHANGED", function()
        if Compat.IsModuleEnabled and not Compat.IsModuleEnabled("clan") then return end
        Clan:AutoDetectMyProfessions(false)
    end)
    ns:On("ALTS_UPDATED", function()
        if Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("clan") then return end
        Clan:AutoDetectMyProfessions(false)
    end)
    ns.RegisterEvent(self, "PLAYER_GUILD_UPDATE", function(_, _, unit)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        local cleanUnit = (unit ~= nil and Safe and Safe.String) and Safe.String(unit) or nil
        if unit ~= nil and cleanUnit ~= "player" then return end
        local newTok = ComputeGuildScopeToken()
        if newTok ~= Clan.activeScopeToken then
            Clan.activeScopeToken = newTok
            Clan.peerVersions = {}
            Clan.guildChatLFG = {}
            wipe(Clan.intelQueue)
            if ns.Spotter and ns.Spotter.OnGuildChanged then
                ns.Spotter:OnGuildChanged()
            end
            ns:Emit("CLAN_UPDATED")
            ns:Emit("CLAN_DIPLOMACY_UPDATED")
        end
    end)
    local function HasUnverifiedGroupMembers()
        if not (Compat.IsInGroup and Compat.IsInGroup()) then return false end
        local isRaid = Compat.IsInRaid and Compat.IsInRaid()
        local prefix = isRaid and "raid" or "party"
        local count = (GetNumGroupMembers and Safe.Number(Safe.Call(GetNumGroupMembers))) or 0
        local maxIdx = isRaid and count or math.min(4, count)
        for i = 1, maxIdx do
            local u = prefix .. i
            if UnitExists and Safe.Value(Safe.Call(UnitExists, u)) == true then
                local uGuid = Safe.String(Safe.Call(UnitGUID, u))
                if not Compat.IsMe(nil, uGuid) then
                    local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName(u, uGuid, nil, true)
                    local fullName = (resolved and resolved.fullName) or Safe.String(Safe.Call(UnitName, u))
                    local lk = fullName and Compat.ParseCharacterFields and select(1, Compat.ParseCharacterFields(fullName))
                    if lk and not ((Clan.peerVersions and Clan.peerVersions[lk]) or (ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(lk))) then
                        return true
                    end
                end
            end
        end
        return false
    end

    for _, grpEv in ipairs({ "GROUP_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED", "RAID_ROSTER_UPDATE", "ROLE_CHANGED_INFORM" }) do
        ns.RegisterEvent(self, grpEv, function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            Clan:InvalidateLfgListCache()
            if C_Timer and C_Timer.After and not Clan._autoCloseLfgQueued then
                Clan._autoCloseLfgQueued = true
                C_Timer.After(2.0, function()
                    Clan._autoCloseLfgQueued = false
                    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                    Clan:CheckAutoCloseFullDungeonLFG()
                end)
            end
            local grpChan = GetActiveGroupChannel()
            if not grpChan then
                Clan._wasInGroupForVer = false
                if Clan.lastVersionSentByChannel then
                    Clan.lastVersionSentByChannel["PARTY"] = nil
                    Clan.lastVersionSentByChannel["RAID"] = nil
                    Clan.lastVersionSentByChannel["INSTANCE_CHAT"] = nil
                end
                return
            end
            if not Clan._wasInGroupForVer then
                Clan._wasInGroupForVer = true
            end
            if Clan._groupVerPending then return end
            Clan._groupVerPending = true
            C_Timer.After(2.8, function()
                Clan._groupVerPending = false
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                local ch = GetActiveGroupChannel()
                if ch and HasUnverifiedGroupMembers() then
                    Clan:SendVersionHello(ch)
                end
            end)
        end)
    end

    ns.RegisterEvent(self, "ZONE_CHANGED_NEW_AREA", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        C_Timer.After(2.0, function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            Clan:ApplyAutoInstanceStatus()
            Clan:CheckAutoCloseFullDungeonLFG()
        end)
    end)

    ns.RegisterEvent(self, "LFG_LIST_ACTIVE_ENTRY_UPDATE", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        QueueClanEmit(0.8)
        if Clan.SyncOfficialActiveLfg then
            Clan:SyncOfficialActiveLfg()
        end
    end)

    ns.RegisterEvent(self, "LFG_LIST_APPLICANT_LIST_UPDATED", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        QueueClanEmit(0.25)
    end)

    ns.RegisterEvent(self, "LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan._officialSearchPendingUntil = 0
        if Clan.ScanOfficialLfgResults then
            Clan:ScanOfficialLfgResults()
        end
        if Clan.AdvanceOfficialAllSweep then
            Clan:AdvanceOfficialAllSweep()
        end
    end)

    ns.RegisterEvent(self, "LFG_LIST_SEARCH_FAILED", function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan._officialSearchPendingUntil = 0
        if Clan.AdvanceOfficialAllSweep then
            Clan:AdvanceOfficialAllSweep()
        end
        QueueClanEmit(0.1)
    end)

    ns.RegisterEvent(self, "CHAT_MSG_WHISPER", function(_, _, text, sender, ...)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan:HandlePotentialLfgApplicantWhisper(text, sender, select(10, ...))
    end)

    ns.RegisterEvent(self, "CHAT_MSG_BN_WHISPER", function(_, _, text, sender, ...)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        Clan:HandlePotentialLfgApplicantWhisper(text, sender, nil, Safe.Number(select(11, ...)))
    end)

    ns.RegisterEvent(self, "LFG_LIST_SEARCH_RESULT_UPDATED", function(_, _, searchResultID)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        if not IsGlobalLfgListenerActive() then
            return
        end
        local rid = Safe.Number(searchResultID)
        if rid and rid > 0 and not Clan._dirtySearchTooMany then
            Clan._dirtySearchIds = Clan._dirtySearchIds or {}
            if not Clan._dirtySearchIds[rid] then
                Clan._dirtySearchIdCount = (Clan._dirtySearchIdCount or 0) + 1
                if Clan._dirtySearchIdCount > 120 then
                    Clan._dirtySearchTooMany = true
                else
                    Clan._dirtySearchIds[rid] = true
                end
            end
        else
            Clan._dirtySearchTooMany = true
        end
        if Clan._searchResultUpdatePending then return end
        Clan._searchResultUpdatePending = true
        if not Clan._flushDirtySearchResultsFn then
            Clan._dirtySearchBatchBuf = {}
            Clan._flushDirtySearchResultsFn = function()
                Clan._searchResultUpdatePending = false
                local batch = nil
                local batchBuf = Clan._dirtySearchBatchBuf
                if not batchBuf then
                    batchBuf = {}
                    Clan._dirtySearchBatchBuf = batchBuf
                end
                wipe(batchBuf)
                if (not Clan._dirtySearchTooMany) and Clan._dirtySearchIds and (Clan._dirtySearchIdCount or 0) > 0 then
                    for rKey in pairs(Clan._dirtySearchIds) do
                        batchBuf[rKey] = true
                    end
                    batch = batchBuf
                end
                if Clan._dirtySearchIds then
                    wipe(Clan._dirtySearchIds)
                end
                Clan._dirtySearchIdCount = 0
                Clan._dirtySearchTooMany = false
                local nowMonoScan = (GetTime and GetTime()) or 0
                if batch == nil then
                    local uiNowOpen = IsClanOrLFGVisible() or (_G.LFGParentFrame and _G.LFGParentFrame.IsShown and _G.LFGParentFrame:IsShown())
                    local minFullGap = uiNowOpen and 6.0 or 12.0
                    if (nowMonoScan - (Clan._lastUnscopedUpdateScanAt or 0)) < minFullGap then
                        return
                    end
                    Clan._lastUnscopedUpdateScanAt = nowMonoScan
                end
                if Clan.ScanOfficialLfgResults then
                    Clan:ScanOfficialLfgResults(true, batch)
                end
            end
        end
        if C_Timer and C_Timer.After then
            local uiOpen = IsClanOrLFGVisible() or (_G.LFGParentFrame and _G.LFGParentFrame.IsShown and _G.LFGParentFrame:IsShown())
            local flushDelay = (not uiOpen) and 4.5 or (((Clan._lastOfficialScanCount or 0) > 25) and 3.0 or 2.0)
            C_Timer.After(flushDelay, Clan._flushDirtySearchResultsFn)
        else
            Clan._flushDirtySearchResultsFn()
        end
    end)

    ns:On("SETTINGS_UPDATED", function()
        local s = ns.db and ns.db.settings
        local addonOff = Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled()
        if addonOff or (s and (s.embedLfgWindow == false or s.globalChatLfgScan == false)) then
            if Clan.globalChatLFG and next(Clan.globalChatLFG) ~= nil then
                wipe(Clan.globalChatLFG)
                ns:Emit("CLAN_UPDATED")
            end
        end
        Clan:ScheduleNextEventReminderCheck()
    end)

    Clan:ScheduleNextEventReminderCheck()
end
