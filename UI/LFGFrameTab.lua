local _, ns = ...

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat
local Store = ns.Store
local Theme = ns.Theme

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_TEX = "Interface\\AddOns\\SocialCentral\\Media\\icon"
local STAR_TEX = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t"

local LFGFrameTab = {
    sideTab = nil,
    subPanel = nil,
    active = false,
    hooked = false,
    viewMode = "categories",     -- "categories" | "activities" | "browse"
    activeCategory = "DUNGEONS", -- "DUNGEONS" | "RAIDS" | "QUESTS" | "PVP" | "CUSTOM"
    roles = { TANK = false, HEALER = false, DPS = false, GUIDE = false },
    rolesInitialized = false,
    listingMode = "LFG",         -- "LFG" | "LFM"
    playstyle = "NONE",          -- "NONE" | "NORMAL" | "FAST" | "FULL"
    showAllLevels = false,
    broadcastMode = "ALL",       -- "ALL" | "CLAN" | "GCHAT" | "OFFICIAL"
    _suppressNativeTakeoverUntil = 0,
    selectedActivities = {},     -- activityId -> true
    commentText = "",
    categoryFilter = "ALL",      -- "ALL" | "DUNGEONS" | "RAIDS" | "QUESTS" | "PVP" | "CUSTOM"
    sourceFilter = "ALL",        -- "ALL" | "TRUSTED" | "CLAN" | "ALLY" | "FRIENDS" | "SC_USERS" | "PUBLIC_CHAT"
    roleFilter = "ALL",          -- "ALL" | "MINE" | "TANK" | "HEALER" | "DPS"
    browseActivityFilter = {},   -- key -> { key, officialId, label, labelLower, shortLower }
    suitableLevelOnly = true,    -- pre-selected by default like official LFG
    _hasSearchedThisSession = false, -- stays false until player picks a filter or clicks search/refresh in current session
    _filtersLoadedFromDb = false,
    dungeonsOnly = false,
    pendingSelectKey = nil,
    selectedKey = nil,
    selectedItem = nil,
    query = "",
    collapsedBuckets = {},
    list = nil,
    activityList = nil,
    controls = {},
    socialTab = nil,
    socialHooked = false,
    guildTab = nil,
    guildHooked = false,
    charTab = nil,
    charHooked = false,
    chatBtn = nil,
    chatHooked = false,
    mapBtn = nil,
    mapSideTab = nil,
    mapHooked = false,
    _attachedSocialHosts = setmetatable({}, { __mode = "k" }),
    _attachedGuildHosts = setmetatable({}, { __mode = "k" }),
    _attachedCharHosts = setmetatable({}, { __mode = "k" }),
    _attachedLfgHosts = setmetatable({}, { __mode = "k" }),
    _socialTabsByHost = setmetatable({}, { __mode = "k" }),
    _guildTabsByHost = setmetatable({}, { __mode = "k" }),
    _hostOpenState = setmetatable({}, { __mode = "k" }),
}

ns.LFGFrameTab = LFGFrameTab
table.insert(ns.modules, LFGFrameTab)

local CATEGORY_OPTIONS = {
    { id = "ALL", labelKey = "All Categories" },
    { id = "DUNGEONS", labelKey = "Dungeons" },
    { id = "RAIDS", labelKey = "Raids" },
    { id = "QUESTS", labelKey = "Quests & Zones" },
    { id = "PVP", labelKey = "Battlegrounds & PvP" },
    { id = "CUSTOM", labelKey = "Custom" },
}

local LISTING_CATEGORIES = {
    {
        id = "DUNGEONS",
        labelKey = "Dungeons",
        subtitleKey = "5-player instances, classics & leveling",
        atlas = "groupfinder-button-dungeons",
        fallbackTex = "Interface\\FrameGeneral\\UI-Background-Marble",
        iconTex = "Interface\\Icons\\Ability_DualWield",
        tint = { 0.24, 0.36, 0.56 },
        accent = { 0.32, 0.68, 1.00 },
        gradLeft = { 0.08, 0.16, 0.30, 0.90 },
        gradRight = { 0.12, 0.25, 0.46, 0.35 },
    },
    {
        id = "RAIDS",
        labelKey = "Raids",
        subtitleKey = "10 to 40 player raids & world bosses",
        atlas = "groupfinder-button-raids",
        fallbackTex = "Interface\\EncounterJournal\\UI-EJ-Boss-Ragnaros",
        iconTex = "Interface\\TARGETINGFRAME\\UI-TargetingFrame-Skull",
        tint = { 0.78, 0.36, 0.26 },
        accent = { 1.00, 0.42, 0.28 },
        gradLeft = { 0.26, 0.07, 0.05, 0.90 },
        gradRight = { 0.42, 0.12, 0.06, 0.24 },
    },
    {
        id = "QUESTS",
        labelKey = "Quests & Zones",
        subtitleKey = "Elite quests, zone runs & world goals",
        atlas = "groupfinder-button-questing",
        fallbackTex = "Interface\\FrameGeneral\\UI-Background-Marble",
        iconTex = "Interface\\Icons\\INV_Misc_Map_01",
        tint = { 0.46, 0.38, 0.22 },
        accent = { 0.96, 0.78, 0.30 },
        gradLeft = { 0.20, 0.15, 0.06, 0.90 },
        gradRight = { 0.36, 0.27, 0.10, 0.34 },
    },
    {
        id = "PVP",
        labelKey = "Battlegrounds & PvP",
        subtitleKey = "Battlegrounds, arenas & world PvP",
        atlas = "groupfinder-button-battlegrounds",
        fallbackTex = "Interface\\FrameGeneral\\UI-Background-Marble",
        iconTex = "Interface\\Icons\\Ability_Warrior_BattleShout",
        tint = { 0.44, 0.20, 0.38 },
        accent = { 0.90, 0.45, 0.85 },
        gradLeft = { 0.20, 0.08, 0.18, 0.90 },
        gradRight = { 0.34, 0.14, 0.28, 0.34 },
    },
    {
        id = "CUSTOM",
        labelKey = "Clan, Alliance & Custom",
        subtitleKey = "Guild calls, allied runs & social groups",
        atlas = "groupfinder-button-custom",
        fallbackTex = "Interface\\FrameGeneral\\UI-Background-Marble",
        iconTex = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
        tint = { 0.18, 0.44, 0.34 },
        accent = { 0.26, 0.84, 0.56 },
        gradLeft = { 0.06, 0.18, 0.14, 0.90 },
        gradRight = { 0.10, 0.32, 0.24, 0.34 },
    },
}

local CURATED_ACTIVITIES = {
    DUNGEONS = {
        { id = "dng_rfc", labelKey = "Ragefire Chasm", minLvl = 13, maxLvl = 18 },
        { id = "dng_thanes", labelKey = "Hall of Thanes", minLvl = 13, maxLvl = 20 },
        { id = "dng_lordaeron", labelKey = "Ruins of Lordaeron", minLvl = 15, maxLvl = 22 },
        { id = "dng_wc", labelKey = "Wailing Caverns", minLvl = 15, maxLvl = 24 },
        { id = "dng_dm", labelKey = "Deadmines", minLvl = 17, maxLvl = 26 },
        { id = "dng_sfk", labelKey = "Shadowfang Keep", minLvl = 20, maxLvl = 30 },
        { id = "dng_bfd", labelKey = "Blackfathom Deeps", minLvl = 24, maxLvl = 32 },
        { id = "dng_stocks", labelKey = "The Stockade", minLvl = 24, maxLvl = 32 },
        { id = "dng_digsite", labelKey = "Excavation Site: Wetlands", minLvl = 26, maxLvl = 33 },
        { id = "dng_dalaran", labelKey = "City of Dalaran", minLvl = 28, maxLvl = 35 },
        { id = "dng_gnomer", labelKey = "Gnomeregan", minLvl = 29, maxLvl = 38 },
        { id = "dng_rfk", labelKey = "Razorfen Kraul", minLvl = 29, maxLvl = 38 },
        { id = "dng_sm_gy", labelKey = "Scarlet Monastery: Graveyard", minLvl = 30, maxLvl = 38 },
        { id = "dng_sm_lib", labelKey = "Scarlet Monastery: Library", minLvl = 33, maxLvl = 41 },
        { id = "dng_drowned", labelKey = "The Drowned City", minLvl = 35, maxLvl = 42 },
        { id = "dng_sm_arm", labelKey = "Scarlet Monastery: Armory", minLvl = 36, maxLvl = 44 },
        { id = "dng_rfd", labelKey = "Razorfen Downs", minLvl = 37, maxLvl = 46 },
        { id = "dng_sm_cath", labelKey = "Scarlet Monastery: Cathedral", minLvl = 38, maxLvl = 46 },
        { id = "dng_kroldok", labelKey = "Krol'dok Stronghold", minLvl = 40, maxLvl = 47 },
        { id = "dng_uld", labelKey = "Uldaman", minLvl = 41, maxLvl = 51 },
        { id = "dng_zf", labelKey = "Zul'Farrak", minLvl = 44, maxLvl = 54 },
        { id = "dng_mara", labelKey = "Maraudon", minLvl = 46, maxLvl = 55 },
        { id = "dng_alcaz", labelKey = "Alcaz Prison", minLvl = 48, maxLvl = 55 },
        { id = "dng_st", labelKey = "Sunken Temple", minLvl = 50, maxLvl = 60 },
        { id = "dng_brd", labelKey = "Blackrock Depths", minLvl = 52, maxLvl = 60 },
        { id = "dng_dm_east", labelKey = "Dire Maul: East", minLvl = 54, maxLvl = 60 },
        { id = "dng_lbrs", labelKey = "Lower Blackrock Spire", minLvl = 55, maxLvl = 60 },
        { id = "dng_blackmaw", labelKey = "Blackmaw Hold", minLvl = 55, maxLvl = 60 },
        { id = "dng_dm_west", labelKey = "Dire Maul: West", minLvl = 56, maxLvl = 60 },
        { id = "dng_dm_north", labelKey = "Dire Maul: North", minLvl = 56, maxLvl = 60 },
        { id = "dng_barrow", labelKey = "Barrow Deeps", minLvl = 56, maxLvl = 60 },
        { id = "dng_strat_live", labelKey = "Stratholme: Living", minLvl = 58, maxLvl = 60 },
        { id = "dng_strat_ud", labelKey = "Stratholme: Undead", minLvl = 58, maxLvl = 60 },
        { id = "dng_scholo", labelKey = "Scholomance", minLvl = 58, maxLvl = 60 },
        { id = "dng_shapers", labelKey = "Shaper's Terrace", minLvl = 58, maxLvl = 60 },
        { id = "dng_ubrs", labelKey = "Upper Blackrock Spire", minLvl = 59, maxLvl = 60 },
    },
    RAIDS = {
        { id = "raid_zg", labelKey = "Zul'Gurub", minLvl = 60, maxLvl = 60 },
        { id = "raid_aq20", labelKey = "Ruins of Ahn'Qiraj (AQ20)", minLvl = 60, maxLvl = 60 },
        { id = "raid_mc", labelKey = "Molten Core", minLvl = 60, maxLvl = 60 },
        { id = "raid_ony", labelKey = "Onyxia's Lair", minLvl = 60, maxLvl = 60 },
        { id = "raid_bwl", labelKey = "Blackwing Lair", minLvl = 60, maxLvl = 60 },
        { id = "raid_aq40", labelKey = "Temple of Ahn'Qiraj (AQ40)", minLvl = 60, maxLvl = 60 },
        { id = "raid_naxx", labelKey = "Naxxramas", minLvl = 60, maxLvl = 60 },
        { id = "raid_wb", labelKey = "World Bosses (Azuregos / Kazzak / Dragons)", minLvl = 60, maxLvl = 60 },
    },
    QUESTS = {
        { id = "q_elite", labelKey = "Elite & Group Quests", minLvl = 1, maxLvl = 60 },
        { id = "q_zone", labelKey = "Zone Leveling & Grinding", minLvl = 1, maxLvl = 60 },
        { id = "q_dng", labelKey = "Dungeon Quests Run", minLvl = 13, maxLvl = 60 },
    },
    PVP = {
        { id = "pvp_wsg", labelKey = "Warsong Gulch", minLvl = 10, maxLvl = 60 },
        { id = "pvp_ab", labelKey = "Arathi Basin", minLvl = 20, maxLvl = 60 },
        { id = "pvp_av", labelKey = "Alterac Valley", minLvl = 51, maxLvl = 60 },
        { id = "pvp_world", labelKey = "World PvP & Clan Scout Squad", minLvl = 1, maxLvl = 60 },
    },
    CUSTOM = {
        { id = "sc_event", labelKey = "Clan Scheduled Event", minLvl = 1, maxLvl = 60 },
        { id = "sc_alliance", labelKey = "Cross-Guild Alliance Group", minLvl = 1, maxLvl = 60 },
        { id = "sc_friends", labelKey = "Friends & Watchlist Group", minLvl = 1, maxLvl = 60 },
        { id = "sc_buffs", labelKey = "World Buffs Coordination", minLvl = 1, maxLvl = 60 },
        { id = "sc_prof", labelKey = "Professions & Crafting Order", minLvl = 1, maxLvl = 60 },
    },
}

local LISTING_MODES = {
    { id = "LFG", labelKey = "Mode: LFG (Join)" },
    { id = "LFM", labelKey = "Mode: LFM (Recruit)" },
}

local PLAYSTYLE_OPTIONS = {
    { id = "NONE", labelKey = "Select Playstyle (...)" },
    { id = "NORMAL", labelKey = "Playstyle: Normal" },
    { id = "FAST", labelKey = "Playstyle: Fast / Speedrun" },
    { id = "FULL", labelKey = "Playstyle: Full Clear / Quests" },
}

local BROADCAST_OPTIONS = {
    { id = "ALL", labelKey = "Clan & Allies Only (Private)" },
    { id = "CLAN", labelKey = "My Clan Only (Private)" },
    { id = "GCHAT", labelKey = "Private + Guild Chat (/g)" },
    { id = "OFFICIAL", labelKey = "Official LFG + Clan & Allies (Official Tab)" },
}

local OFFICIAL_MIRROR_OPTIONS = {
    { id = "GUILD_ALLIES", labelKey = "Mirror: Allies", fullKey = "Mirror: Guild & Allies" },
    { id = "GUILD_ONLY", labelKey = "Mirror: Guild", fullKey = "Mirror: My Guild Only" },
    { id = "OFF", labelKey = "Mirror: Off", fullKey = "Official Only (No Mirror)" },
}

local SOURCE_FILTERS = {
    { id = "ALL", labelKey = "All", dropdownKey = "Filter: All" },
    { id = "OFFICIAL", labelKey = "Official Only", dropdownKey = "Filter: Official Blizzard Only" },
    { id = "TRUSTED", labelKey = "Trusted Network", dropdownKey = "Filter: Trusted Network" },
    { id = "FRIENDS", labelKey = "Friends / Watchlist", dropdownKey = "Filter: Friends & Watchlist" },
    { id = "CLAN", labelKey = "Same Clan", dropdownKey = "Filter: Same Clan" },
    { id = "ALLY", labelKey = "Allied Clans", dropdownKey = "Filter: Allied Clans" },
    { id = "SC_USERS", labelKey = "SocialCentral [SC]", dropdownKey = "Filter: SocialCentral [SC]" },
    { id = "PUBLIC_CHAT", labelKey = "Global Chat LFG", dropdownKey = "Filter: Global Chat LFG" },
}

local function GetCategoryLabel(catId, shortMode)
    if shortMode and catId == "ALL" then
        return L["All Cat."]
    end
    for _, opt in ipairs(CATEGORY_OPTIONS) do
        if opt.id == catId then
            return L[opt.labelKey]
        end
    end
    for _, opt in ipairs(LISTING_CATEGORIES) do
        if opt.id == catId then
            return L[opt.labelKey]
        end
    end
    return L["Category"]
end

local function GetListingModeLabel(modeId)
    for _, opt in ipairs(LISTING_MODES) do
        if opt.id == modeId then
            return L[opt.labelKey]
        end
    end
    return L["Mode: LFG (Join)"]
end

local function GetPlaystyleLabel(styleId)
    for _, opt in ipairs(PLAYSTYLE_OPTIONS) do
        if opt.id == styleId then
            return L[opt.labelKey]
        end
    end
    return L["Select Playstyle (...)"]
end

local function GetBroadcastLabel(modeId)
    for _, opt in ipairs(BROADCAST_OPTIONS) do
        if opt.id == modeId then
            return L[opt.labelKey]
        end
    end
    return L["Clan & Allies Only (Private)"]
end

local function GetOfficialMirrorLabel(modeId)
    for _, opt in ipairs(OFFICIAL_MIRROR_OPTIONS) do
        if opt.id == modeId then
            return L[opt.labelKey]
        end
    end
    return L["Mirror: Allies"]
end

local function RoleShortLabel(roleId)
    if roleId == "TANK" then return L["Tank"] end
    if roleId == "HEALER" then return L["Healer"] end
    if roleId == "DPS" then return L["DPS"] end
    if roleId == "MINE" then return L["My Roles"] end
    return L["Any"]
end

local function GetSourceFilterDropdownLabel(sourceId)
    local shortSource = L["All"]
    for _, opt in ipairs(SOURCE_FILTERS) do
        if opt.id == sourceId then
            shortSource = L[opt.labelKey]
            break
        end
    end
    local rf = LFGFrameTab.roleFilter
    local baseLabel
    if rf == "TANK" or rf == "HEALER" or rf == "DPS" or rf == "MINE" then
        baseLabel = shortSource .. " · " .. RoleShortLabel(rf)
    else
        baseLabel = shortSource .. " · " .. L["Any"]
    end
    local advCount = (ns.LFG and ns.LFG.CountActiveAdvancedFilters) and ns.LFG:CountActiveAdvancedFilters() or 0
    if advCount > 0 then
        return baseLabel .. " (" .. tostring(advCount) .. ")"
    end
    return baseLabel
end

local function GetItemIdentityKey(item)
    if not item then return nil end
    if item.sourceType == "OFFICIAL_LFG" then
        if type(item.partyGUID) == "string" and item.partyGUID ~= "" then
            return "OFFICIAL_PG:" .. item.partyGUID
        end
        if item.isUnknownLeader ~= true and type(item.lookupKey) == "string" and item.lookupKey ~= "" and item.lookupKey:sub(1, 9) ~= "official_" then
            return "OFFICIAL_LDR:" .. item.lookupKey
        end
        local rid = tonumber(item._resId)
        if rid and rid > 0 then
            return "OFFICIAL_RES:" .. tostring(rid)
        end
    end
    return tostring(item.sourceType or "LFG") .. ":" .. tostring(item.eventId or item.lookupKey or item.displayName or "?")
end

local function GetActivityLockout(item, cachedLocks)
    if ns.Clan and ns.Clan.MatchSavedLockout then
        return ns.Clan:MatchSavedLockout(item, cachedLocks)
    end
    return nil
end

local function MatchesCategoryFilter(item, catId)
    if not catId or catId == "ALL" then
        return true
    end
    if item and item.categoryKind and item.categoryKind ~= "" then
        return item.categoryKind == catId
    end
    if catId == "DUNGEONS" then
        return item and item.isDungeon == true
    end
    local hay = (
        (item and item.activity or "") .. " " ..
        (item and item.activityAllNames or "") .. " " ..
        (item and item.note or "") .. " " ..
        (item and item.sourceType or "")
    ):lower()
    local padded = " " .. hay:gsub("[%p%c]", " ") .. " "
    if catId == "RAIDS" then
        local hasZulRaid = (padded:find(" zul ", 1, true) ~= nil and not hay:find("farrak", 1, true))
            or (hay:find("zul'gurub", 1, true) ~= nil)
            or (hay:find("zulgurub", 1, true) ~= nil)
        return hay:find("raid", 1, true) ~= nil or hay:find("raide", 1, true) ~= nil or hay:find("banda", 1, true) ~= nil
            or hay:find("molten", 1, true) ~= nil or hay:find("nucleo", 1, true) ~= nil or hay:find("núcleo", 1, true) ~= nil
            or hay:find("onyx", 1, true) ~= nil or padded:find(" bwl ", 1, true) ~= nil or hay:find("covil", 1, true) ~= nil
            or hay:find("guarida", 1, true) ~= nil or hay:find("naxx", 1, true) ~= nil or padded:find(" zg ", 1, true) ~= nil
            or hasZulRaid or hay:find("aq20", 1, true) ~= nil or hay:find("aq40", 1, true) ~= nil
            or hay:find("ahn'qiraj", 1, true) ~= nil or hay:find("boss", 1, true) ~= nil or hay:find("chefe", 1, true) ~= nil
            or hay:find("jefe", 1, true) ~= nil
    elseif catId == "QUESTS" then
        local hasMissQuest = (padded:find(" miss ", 1, true) ~= nil)
            or hay:find("missao", 1, true) ~= nil or hay:find("missão", 1, true) ~= nil
            or hay:find("missoes", 1, true) ~= nil or hay:find("missões", 1, true) ~= nil
            or hay:find("mision", 1, true) ~= nil or hay:find("misión", 1, true) ~= nil
        return hay:find("quest", 1, true) ~= nil or hasMissQuest
            or hay:find("zona", 1, true) ~= nil or hay:find("zone", 1, true) ~= nil or hay:find("area", 1, true) ~= nil
            or hay:find("área", 1, true) ~= nil or hay:find("level", 1, true) ~= nil or hay:find("farm", 1, true) ~= nil
            or hay:find("grind", 1, true) ~= nil or hay:find("elite", 1, true) ~= nil
    elseif catId == "PVP" then
        return hay:find("pvp", 1, true) ~= nil or hay:find("jcj", 1, true) ~= nil or hay:find("arena", 1, true) ~= nil
            or padded:find(" bg ", 1, true) ~= nil or padded:find(" bgs ", 1, true) ~= nil
            or padded:find(" wsg ", 1, true) ~= nil or padded:find(" ab ", 1, true) ~= nil
            or padded:find(" av ", 1, true) ~= nil or hay:find("batalha", 1, true) ~= nil or hay:find("batalla", 1, true) ~= nil
            or hay:find("battle", 1, true) ~= nil or hay:find("warsong", 1, true) ~= nil or hay:find("arathi", 1, true) ~= nil
            or hay:find("alterac", 1, true) ~= nil or hay:find("patrulha", 1, true) ~= nil or hay:find("scout", 1, true) ~= nil
    elseif catId == "CUSTOM" then
        return not (item and item.isDungeon == true)
    end
    return true
end

local CANONICAL_ACTIVITY_SYNONYMS = {
    ["the deadmines"] = "deadmines",
    ["minas mortas"] = "deadmines",
    ["as minas mortas"] = "deadmines",
    ["minas de la muerte"] = "deadmines",
    ["digsite wetlands"] = "excavation site wetlands",
    ["sitio de escavacao pantanal"] = "excavation site wetlands",
    ["excavacion los humedales"] = "excavation site wetlands",
    ["krol dok"] = "kroldok stronghold",
    ["krol dok stronghold"] = "kroldok stronghold",
    ["kroldok"] = "kroldok stronghold",
    ["fortaleza kroldok"] = "kroldok stronghold",
    ["bastion kroldok"] = "kroldok stronghold",
    ["alcaz"] = "alcaz prison",
    ["ilha alcaz"] = "alcaz prison",
    ["ilha de alcaz"] = "alcaz prison",
    ["isla de alcaz"] = "alcaz prison",
    ["prisao de alcaz"] = "alcaz prison",
    ["prision de alcaz"] = "alcaz prison",
    ["blackmaw"] = "blackmaw hold",
    ["bocanera"] = "blackmaw hold",
    ["fortaleza bocanera"] = "blackmaw hold",
    ["bastion bocanera"] = "blackmaw hold",
    ["shapers terrace"] = "shaper s terrace",
    ["terraco do moldador"] = "shaper s terrace",
    ["terraza del moldeador"] = "shaper s terrace",
    ["stockades"] = "stockade",
    ["carcere"] = "stockade",
    ["mazmorras de ventormenta"] = "stockade",
    ["temple of atal hakkar"] = "sunken temple",
    ["atal hakkar"] = "sunken temple",
    ["templo de atal hakkar"] = "sunken temple",
    ["templo submerso"] = "sunken temple",
    ["templo sumergido"] = "sunken temple",
}

local PRESERVE_WING_PARENS = {
    east = true, west = true, north = true,
    graveyard = true, library = true, armory = true, cathedral = true,
    living = true, undead = true, live = true,
    leste = true, oeste = true, norte = true,
    cemiterio = true, cementerio = true, biblioteca = true, libreria = true,
    armaria = true, armeria = true, catedral = true, viva = true,
}

local function CanonicalBrowseActivityKey(s)
    local low = (type(s) == "string") and s:lower() or ""
    low = low
        :gsub("á", "a"):gsub("à", "a"):gsub("ã", "a"):gsub("â", "a")
        :gsub("é", "e"):gsub("ê", "e"):gsub("í", "i")
        :gsub("ó", "o"):gsub("ô", "o"):gsub("õ", "o")
        :gsub("ú", "u"):gsub("ç", "c"):gsub("ñ", "n")
    local pre, inside = low:match("^(.-)%s*%(([^)]+)%)%s*$")
    local short = low
    if pre and inside then
        local cleanInside = inside:gsub("[%p%s]+", " "):match("^%s*(.-)%s*$") or ""
        if PRESERVE_WING_PARENS[cleanInside] then
            short = pre .. " " .. cleanInside
        else
            short = low:match("^([^(]+)") or low
        end
    else
        short = low:match("^([^(]+)") or low
    end
    local clean = short:gsub("[%p%s]+", " "):match("^%s*(.-)%s*$") or ""
    clean = clean
        :gsub("^the%s+", "")
        :gsub("^las%s+", ""):gsub("^los%s+", ""):gsub("^la%s+", ""):gsub("^el%s+", "")
        :gsub("^as%s+", ""):gsub("^os%s+", ""):gsub("^a%s+", ""):gsub("^o%s+", "")
    return CANONICAL_ACTIVITY_SYNONYMS[clean] or clean
end

local GENERIC_PARENT_WINGS = {
    ["scarlet monastery"] = {
        "scarlet monastery graveyard",
        "scarlet monastery library",
        "scarlet monastery armory",
        "scarlet monastery cathedral",
    },
    ["dire maul"] = {
        "dire maul east",
        "dire maul west",
        "dire maul north",
    },
    ["stratholme"] = {
        "stratholme living",
        "stratholme undead",
    },
}

local function MarkSeenCanonicalActivity(seenMap, key)
    if type(seenMap) ~= "table" or not key or key == "" then
        return
    end
    seenMap[key] = true
    local wings = GENERIC_PARENT_WINGS[key]
    if wings then
        for i = 1, #wings do
            seenMap[wings[i]] = true
        end
    end
end

local function CheckActivityLevelSuitability(item, cachedMyLvl)
    if not item then return true, false end
    local myLvl = cachedMyLvl or (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if myLvl <= 0 then myLvl = 60 end

    if item.minActLvl and item.minActLvl > 0 and item.maxActLvl and item.maxActLvl > 0 then
        return (myLvl >= item.minActLvl and myLvl <= item.maxActLvl), true
    end

    local memo = LFGFrameTab._lvlRangeMemo
    if not memo then
        memo = { map = {}, count = 0 }
        LFGFrameTab._lvlRangeMemo = memo
    elseif memo.count > 300 then
        wipe(memo.map)
        memo.count = 0
    end
    local hasIds = (type(item.activityIds) == "table" and #item.activityIds > 0)
    local actStr = item.activity or ""
    local allStr = item.activityAllNames or ""
    local noteStr = (not hasIds) and (item.note or "") or ""
    local memoKey = tostring(item.categoryKind or "") .. "|" .. actStr .. "|" .. allStr .. "|" .. noteStr
    local hit = memo.map[memoKey]
    if hit ~= nil then
        if hit == false then
            if item.level and item.level > 0 then
                local near = (myLvl >= 58 and item.level >= 55) or math.abs(item.level - myLvl) <= 6
                return near, true
            end
            return true, false
        end
        item.minActLvl = hit[1]
        item.maxActLvl = hit[2]
        return (myLvl >= hit[1] and myLvl <= hit[2]), true
    end

    local hay = (actStr .. " " .. allStr .. " " .. noteStr):lower()
    if hay ~= "" then
        if ns.Clan and ns.Clan.ResolveActivityLevelRange then
            local rMin, rMax = ns.Clan:ResolveActivityLevelRange(nil, item.activity or item.activityAllNames, item.categoryKind)
            if rMin and rMin > 0 and rMax and rMax >= rMin and not (rMin <= 1 and rMax >= 60) then
                memo.map[memoKey] = { rMin, rMax }
                memo.count = memo.count + 1
                item.minActLvl = rMin
                item.maxActLvl = rMax
                return (myLvl >= rMin and myLvl <= rMax), true
            end
        end
        if not LFGFrameTab._suitCats then
            LFGFrameTab._suitCats = { "DUNGEONS", "RAIDS", "PVP" }
        end
        for ci = 1, #LFGFrameTab._suitCats do
            local cat = LFGFrameTab._suitCats[ci]
            local list = CURATED_ACTIVITIES[cat]
            if list then
                for i = 1, #list do
                    local act = list[i]
                    local matchedAct = false
                    local locLbl = L[act.labelKey]
                    for li = 1, 2 do
                        local rawLbl = (li == 1) and locLbl or act.labelKey
                        if type(rawLbl) == "string" and #rawLbl >= 4 then
                            local lowLbl = rawLbl:lower()
                            local shortLbl = lowLbl:match("^([^(]+)")
                            shortLbl = shortLbl and shortLbl:match("^%s*(.-)%s*$") or lowLbl
                            if hay:find(lowLbl, 1, true) or (#shortLbl >= 4 and hay:find(shortLbl, 1, true)) then
                                matchedAct = true
                                break
                            end
                        end
                    end
                    if matchedAct then
                        local minL = act.minLvl or 1
                        local maxL = act.maxLvl or 60
                        memo.map[memoKey] = { minL, maxL }
                        memo.count = memo.count + 1
                        item.minActLvl = minL
                        item.maxActLvl = maxL
                        return (myLvl >= minL and myLvl <= maxL), true
                    end
                end
            end
        end
    end

    memo.map[memoKey] = false
    memo.count = memo.count + 1
    if item.level and item.level > 0 then
        local near = (myLvl >= 58 and item.level >= 55) or math.abs(item.level - myLvl) <= 6
        return near, true
    end
    return true, false
end

local browseActivityOptionsCache = {}
local browseActivityOptionsCacheLvl = nil

local function GetBrowseActivityOptions(catId)
    if not catId or catId == "ALL" then
        if not LFGFrameTab._emptyBrowseOpts then
            LFGFrameTab._emptyBrowseOpts = {}
        end
        return LFGFrameTab._emptyBrowseOpts
    end
    local myLvl = (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if myLvl <= 0 then myLvl = 60 end
    local nowClock = GetTime and GetTime() or 0
    if browseActivityOptionsCacheLvl ~= myLvl then
        browseActivityOptionsCache = {}
        if LFGFrameTab._browseActIdxCache then LFGFrameTab._browseActIdxCache = {} end
        if LFGFrameTab._canonicalBucketMemo then
            LFGFrameTab._canonicalBucketMemo.map = {}
            LFGFrameTab._canonicalBucketMemo.count = 0
        end
        browseActivityOptionsCacheLvl = myLvl
    end
    local cached = browseActivityOptionsCache[catId]
    if cached ~= nil and ((#cached > 0 and (nowClock - (cached._builtAt or 0)) < 120) or (#cached == 0 and (nowClock - (cached._builtAt or 0)) < 45)) then
        return cached
    end

    local merged = {}
    local seenName = {}

    local function CleanBase(s)
        return CanonicalBrowseActivityKey(s)
    end

    if ns.Clan and ns.Clan.GetOfficialActivitiesForKind then
        local offList = ns.Clan:GetOfficialActivitiesForKind(catId)
        for i = 1, #offList do
            local o = offList[i]
            local base = CleanBase(o.shortLabel or o.label)
            local baseFull = CleanBase(o.label)
            if o.officialId then
                MarkSeenCanonicalActivity(seenName, base)
                MarkSeenCanonicalActivity(seenName, baseFull)
                local minL = o.minLvl
                local maxL = o.maxLvl
                if (not minL or minL <= 0) and ns.Clan.ResolveActivityLevelRange then
                    minL, maxL = ns.Clan:ResolveActivityLevelRange(nil, o.label, catId)
                end
                local hasRange = (minL ~= nil and minL > 0 and maxL ~= nil and maxL >= minL)
                local suitable = (not hasRange) or (myLvl >= minL and myLvl <= maxL)
                merged[#merged + 1] = {
                    key = "off_" .. tostring(o.officialId),
                    officialId = o.officialId,
                    label = o.label,
                    labelLower = (o.label or ""):lower(),
                    shortLower = (base ~= "" and base or baseFull),
                    minLvl = hasRange and minL or nil,
                    maxLvl = hasRange and maxL or nil,
                    isSuitable = suitable,
                    hasKnownRange = hasRange,
                }
            end
        end
    end

    local curated = CURATED_ACTIVITIES[catId] or {}
    for i = 1, #curated do
        local c = curated[i]
        local lbl = L[c.labelKey] or c.labelKey
        local base = CleanBase(lbl)
        local altBase = CleanBase(c.labelKey)
        if (base == "" or not seenName[base]) and (altBase == "" or not seenName[altBase]) then
            MarkSeenCanonicalActivity(seenName, base)
            MarkSeenCanonicalActivity(seenName, altBase)
            local minL = c.minLvl
            local maxL = c.maxLvl
            if (not minL or minL <= 0) and ns.Clan and ns.Clan.ResolveActivityLevelRange then
                minL, maxL = ns.Clan:ResolveActivityLevelRange(nil, lbl, catId)
            end
            local hasRange = (minL ~= nil and minL > 0 and maxL ~= nil and maxL >= minL and not (minL <= 1 and maxL >= 60))
            local suitable = (not hasRange) or (myLvl >= minL and myLvl <= maxL)
            merged[#merged + 1] = {
                key = c.id,
                officialId = nil,
                label = lbl,
                labelLower = lbl:lower(),
                shortLower = base ~= "" and base or altBase,
                minLvl = hasRange and minL or nil,
                maxLvl = hasRange and maxL or nil,
                isSuitable = suitable,
                hasKnownRange = hasRange,
            }
        end
    end
    for i = 1, #merged do
        local m = merged[i]
        m.isFavorite = (ns.LFG and ns.LFG.IsFavoriteActivity and ns.LFG:IsFavoriteActivity(m.key, m.officialId)) == true
    end
    table.sort(merged, function(a, b)
        local af = (a.isFavorite == true)
        local bf = (b.isFavorite == true)
        if af ~= bf then
            return af
        end
        local am = a.minLvl or 999
        local bm = b.minLvl or 999
        if am ~= bm then
            return am < bm
        end
        return (a.label or "") < (b.label or "")
    end)
    local suitableCount = 0
    for i = 1, #merged do
        if merged[i].hasKnownRange and merged[i].isSuitable then
            suitableCount = suitableCount + 1
        end
    end
    merged._suitableCount = suitableCount
    merged._builtAt = nowClock
    browseActivityOptionsCache[catId] = merged
    if LFGFrameTab._browseActIdxCache then
        LFGFrameTab._browseActIdxCache[catId] = nil
    end
    return merged
end

function LFGFrameTab:InvalidateBrowseActivityCache()
    browseActivityOptionsCache = {}
    if self._browseActIdxCache then
        self._browseActIdxCache = {}
    end
    if self._canonicalBucketMemo then
        self._canonicalBucketMemo.map = {}
        self._canonicalBucketMemo.count = 0
    end
end

function LFGFrameTab:GetBrowseActivityOptions(catId)
    return GetBrowseActivityOptions(catId)
end

local ACTIVITY_ALIAS_RULES = {
    { keys = { "ragefire", "caverna ignea", "cavernas igneas", "simas igneas" }, aliases = { "rfc", "ci", "ragefire" } },
    { keys = { "thanes" }, aliases = { "thanes", "thane" } },
    { keys = { "lordaeron" }, aliases = { "lordaeron", "ruins of lordaeron", "ruinas de lordaeron" } },
    { keys = { "digsite", "excavation", "escavacao", "excavacion" }, aliases = { "digsite", "excavation", "wetlands" } },
    { keys = { "drowned", "afogada", "sumergida" }, aliases = { "drowned", "afogada", "sumergida" } },
    { keys = { "kroldok", "krol dok", "krol'dok" }, aliases = { "kroldok", "krol", "stronghold" } },
    { keys = { "alcaz" }, aliases = { "alcaz" } },
    { keys = { "dalaran" }, aliases = { "dalaran" } },
    { keys = { "blackmaw", "bocanera" }, aliases = { "blackmaw", "bocanera" } },
    { keys = { "shapers", "shaper's", "moldador", "moldeador" }, aliases = { "shapers", "moldador", "moldeador" } },
    { keys = { "barrow" }, aliases = { "barrow" } },
    { keys = { "wailing", "ululante", "lamentos" }, aliases = { "wc", "cu", "wailing" } },
    { keys = { "deadmines", "minas mortas", "minas de la muerte" }, aliases = { "dm", "vc", "mm", "deadmines" } },
    { keys = { "shadowfang", "presa negra", "colmillo oscuro" }, aliases = { "sfk", "shadowfang" } },
    { keys = { "blackfathom", "profundezas negras", "brazanegra" }, aliases = { "bfd", "blackfathom" } },
    { keys = { "stockade", "carcere", "mazmorras de ventormenta" }, aliases = { "stocks", "stock", "carcere" } },
    { keys = { "gnomeregan" }, aliases = { "gnomer", "gnom" } },
    { keys = { "razorfen kraul", "urzal dos tuscos", "horado rajacieno" }, aliases = { "rfk", "kraul" } },
    { keys = { "monastery", "monasterio" }, aliases = { "sm", "arm", "armaria", "armeria", "cath", "lib", "gy", "monastery" } },
    { keys = { "razorfen downs", "urzal dos mortos", "zahurda" }, aliases = { "rfd", "downs" } },
    { keys = { "uldaman" }, aliases = { "ulda", "uld" } },
    { keys = { "zul'farrak", "zulfarrak" }, aliases = { "zf" } },
    { keys = { "maraudon" }, aliases = { "mara" } },
    { keys = { "sunken", "submerso", "sumergido" }, aliases = { "st", "atal" } },
    { keys = { "blackrock depths", "profundidades de rocha negra", "abismo" }, aliases = { "brd" } },
    { keys = { "lower blackrock", "pico da rocha negra inferior" }, aliases = { "lbrs" } },
    { keys = { "upper blackrock", "pico da rocha negra superior" }, aliases = { "ubrs" } },
    { keys = { "dire maul", "gladio cruel", "la masacre" }, aliases = { "dme", "dmw", "dmn", "dmt", "dire" } },
    { keys = { "stratholme" }, aliases = { "strat" } },
    { keys = { "scholomance" }, aliases = { "scholo" } },
}

local foldLfgTextCache = {}
local foldLfgTextCount = 0

local function FoldLfgLookupText(s)
    if type(s) ~= "string" then return "" end
    local cached = foldLfgTextCache[s]
    if cached ~= nil then
        return cached
    end
    local lowerStr = (Compat and Compat.LowerUtf8) and Compat.LowerUtf8(s) or s:lower()
    local folded = lowerStr
        :gsub("á", "a"):gsub("à", "a"):gsub("ã", "a"):gsub("â", "a")
        :gsub("é", "e"):gsub("ê", "e"):gsub("í", "i")
        :gsub("ó", "o"):gsub("ô", "o"):gsub("õ", "o")
        :gsub("ú", "u"):gsub("ç", "c"):gsub("ñ", "n")
    if foldLfgTextCount >= 300 then
        foldLfgTextCache = {}
        foldLfgTextCount = 0
    end
    if #s <= 140 then
        foldLfgTextCache[s] = folded
        foldLfgTextCount = foldLfgTextCount + 1
    end
    return folded
end

function LFGFrameTab:TrimBrowseCaches(releaseOptions)
    if foldLfgTextCount > 0 then
        foldLfgTextCache = {}
        foldLfgTextCount = 0
    end
    self._lvlRangeMemo = nil
    self._canonicalBucketMemo = nil
    self._cachedGqListRef = nil
    self._cachedActiveQuestSet = nil
    self._cachedActivityLockouts = nil
    self._cachedActivityGroupCounts = nil
    local browseVisible = (
        (self.active == true)
        and (self.viewMode == "browse")
        and (self.subPanel and self.subPanel.IsShown and self.subPanel:IsShown()) == true
    ) or (ns.SocialPanels and ns.SocialPanels._browseViewActive == true)
    if releaseOptions or not browseVisible then
        self._browseStableOrder = nil
        self._browseBulletinBucketOrder = nil
        self._deferredBrowseRefresh = false
        self._lastBrowseDataSig = nil
    end
    if releaseOptions or (not browseVisible) then
        browseActivityOptionsCache = {}
        browseActivityOptionsCacheLvl = nil
        self._bullPools = nil
        self._secGrpPools = nil
        self._browseRowsBuf = nil
        self._browseReasonsBuf = nil
    end
end

function LFGFrameTab:ResetStableBrowseOrder()
    self._browseStableOrder = nil
    self._browseBulletinBucketOrder = nil
    self._deferredBrowseRefresh = false
    self._lastBrowseDataSig = nil
end

function LFGFrameTab:IsBrowseHoverFrozen()
    local listCont = self.list and self.list.container
    if listCont and listCont.IsMouseOver and listCont:IsMouseOver() then
        return true
    end
    if _G.Menu and _G.Menu.GetManager and Safe and Safe.MethodBool then
        local mgr = _G.Menu.GetManager()
        if mgr and Safe.MethodBool(mgr, "IsAnyMenuOpen") == true then
            return true
        end
    end
    return false
end

function LFGFrameTab:ScheduleDeferredBrowseFlush(delaySec)
    if not (self._deferredBrowseRefresh and self.active and self.viewMode == "browse") then
        return
    end
    if self._browseFlushTimerPending then return end
    if C_Timer and C_Timer.After then
        self._browseFlushTimerPending = true
        C_Timer.After(delaySec or 0.25, function()
            LFGFrameTab._browseFlushTimerPending = false
            if LFGFrameTab._deferredBrowseRefresh and LFGFrameTab.active and LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() and LFGFrameTab.viewMode == "browse" then
                if not LFGFrameTab:IsBrowseHoverFrozen() then
                    LFGFrameTab._deferredBrowseRefresh = false
                    LFGFrameTab:RefreshData(true)
                elseif not (LFGFrameTab.list and LFGFrameTab.list.container and LFGFrameTab.list.container:IsMouseOver()) then
                    LFGFrameTab:ScheduleDeferredBrowseFlush(0.8)
                end
            end
        end)
    elseif not self:IsBrowseHoverFrozen() then
        self._deferredBrowseRefresh = false
        self:RefreshData(true)
    end
end

local function MatchesBrowseActivityFilter(item)
    local sel = LFGFrameTab.browseActivityFilter
    if type(sel) ~= "table" or next(sel) == nil then
        return true
    end
    if type(item and item.activityIds) == "table" then
        for _, entry in pairs(sel) do
            if entry and entry.officialId then
                for i = 1, #item.activityIds do
                    if item.activityIds[i] == entry.officialId then
                        return true
                    end
                end
            end
        end
    end
    local hasActivityIds = (type(item and item.activityIds) == "table" and #item.activityIds > 0)
    local rawHay = hasActivityIds
        and ((item and item.activity or "") .. " " .. (item and item.activityAllNames or ""))
        or ((item and item.activity or "") .. " " .. (item and item.activityAllNames or "") .. " " .. (item and item.note or ""))
    local hay = FoldLfgLookupText(rawHay)
    if hay ~= "" then
        local paddedHay = nil
        for _, entry in pairs(sel) do
            if entry then
                local lblFolded = entry._lblFolded
                if lblFolded == nil then
                    lblFolded = entry.labelLower and FoldLfgLookupText(entry.labelLower) or ""
                    entry._lblFolded = lblFolded
                end
                if #lblFolded >= 4 and hay:find(lblFolded, 1, true) then
                    return true
                end
                local shortFolded = entry._shortFolded
                if shortFolded == nil then
                    shortFolded = entry.shortLower and FoldLfgLookupText(entry.shortLower) or ""
                    entry._shortFolded = shortFolded
                end
                if #shortFolded >= 4 and hay:find(shortFolded, 1, true) then
                    return true
                end
                local matchedRules = entry._matchedAliasRules
                if matchedRules == nil then
                    local foldedEntry = (lblFolded ~= "" or shortFolded ~= "") and (lblFolded .. " " .. shortFolded) or ""
                    local rList = {}
                    if foldedEntry ~= "" then
                        for r = 1, #ACTIVITY_ALIAS_RULES do
                            local rule = ACTIVITY_ALIAS_RULES[r]
                            for k = 1, #rule.keys do
                                if foldedEntry:find(rule.keys[k], 1, true) then
                                    rList[#rList + 1] = rule
                                    break
                                end
                            end
                        end
                    end
                    matchedRules = (#rList > 0) and rList or false
                    entry._matchedAliasRules = matchedRules
                end
                if matchedRules then
                    if not paddedHay then
                        paddedHay = " " .. hay:gsub("[%p%c]", " ") .. " "
                    end
                    for r = 1, #matchedRules do
                        local aliases = matchedRules[r].aliases
                        for a = 1, #aliases do
                            if paddedHay:find(" " .. aliases[a] .. " ", 1, true) then
                                return true
                            end
                        end
                    end
                end
            end
        end
    end
    return false
end

local CATEGORY_SORT_ORDER = {
    DUNGEONS = 1,
    RAIDS = 2,
    QUESTS = 3,
    PVP = 4,
    CUSTOM = 5,
}

local CANONICAL_SEARCH_ORDER = { "DUNGEONS", "RAIDS", "PVP", "QUESTS", "CUSTOM" }

local function EnsureCategoryActivityIndex(catId)
    local opts = GetBrowseActivityOptions(catId)
    local idxCache = LFGFrameTab._browseActIdxCache
    if not idxCache then
        idxCache = {}
        LFGFrameTab._browseActIdxCache = idxCache
    end
    local idx = idxCache[catId]
    if idx and idx.optsRef == opts then
        return idx
    end
    local byId = {}
    local textOpts = {}
    local aliasTargets = {}
    local combinedList = {}
    for oi = 1, #opts do
        local opt = opts[oi]
        if opt.officialId then
            byId[opt.officialId] = opt
        end
        local lblF = opt.labelFolded
        if lblF == nil then
            lblF = FoldLfgLookupText(opt.labelLower or "")
            opt.labelFolded = lblF
        end
        local shortF = opt.shortFolded
        if shortF == nil then
            shortF = FoldLfgLookupText(opt.shortLower or "")
            opt.shortFolded = shortF
        end
        if #lblF >= 4 or #shortF >= 4 then
            textOpts[#textOpts + 1] = opt
        end
        combinedList[oi] = (lblF ~= "" and shortF ~= "") and (lblF .. " " .. shortF) or (lblF ~= "" and lblF or shortF)
    end
    for ri = 1, #ACTIVITY_ALIAS_RULES do
        local keys = ACTIVITY_ALIAS_RULES[ri].keys
        for oi = 1, #opts do
            local combined = combinedList[oi]
            if combined ~= "" then
                local hit = false
                for ki = 1, #keys do
                    if combined:find(keys[ki], 1, true) then
                        hit = true
                        break
                    end
                end
                if hit then
                    aliasTargets[ri] = opts[oi]
                    break
                end
            end
        end
    end
    idx = {
        optsRef = opts,
        catOrd = CATEGORY_SORT_ORDER[catId] or 6,
        byOfficialId = byId,
        textOpts = textOpts,
        aliasTargets = aliasTargets,
    }
    idxCache[catId] = idx
    return idx
end

local function ResolveCanonicalActivityBucket(item)
    if not item then
        return "misc:other", L["Custom"], 999, 999, 6
    end
    if item._canonicalBucketKey and item._canonicalActivityLabel then
        return item._canonicalBucketKey, item._canonicalActivityLabel, item._canonicalMinLvl or 999, item._canonicalMaxLvl or 999, item._canonicalCatOrder or 6
    end

    local prefCat = item.categoryKind
    local firstAid = (type(item.activityIds) == "table" and #item.activityIds > 0) and item.activityIds[1] or item.activityId
    local catsToCheck = LFGFrameTab._canonCatsScratch
    if not catsToCheck then
        catsToCheck = {}
        LFGFrameTab._canonCatsScratch = catsToCheck
    else
        wipe(catsToCheck)
    end
    if prefCat and CATEGORY_SORT_ORDER[prefCat] then
        catsToCheck[1] = prefCat
        for i = 1, #CANONICAL_SEARCH_ORDER do
            if CANONICAL_SEARCH_ORDER[i] ~= prefCat then
                catsToCheck[#catsToCheck + 1] = CANONICAL_SEARCH_ORDER[i]
            end
        end
    else
        for i = 1, #CANONICAL_SEARCH_ORDER do
            catsToCheck[i] = CANONICAL_SEARCH_ORDER[i]
        end
    end

    local catIndices = LFGFrameTab._canonIdxScratch
    if not catIndices then
        catIndices = {}
        LFGFrameTab._canonIdxScratch = catIndices
    else
        wipe(catIndices)
    end
    for ci = 1, #catsToCheck do
        catIndices[ci] = EnsureCategoryActivityIndex(catsToCheck[ci])
    end

    local matchedKey, matchedLabel, minL, maxL, catOrd
    if firstAid then
        for ci = 1, #catIndices do
            local idxObj = catIndices[ci]
            local opt = idxObj.byOfficialId[firstAid]
            if opt then
                matchedKey = opt.key
                matchedLabel = opt.label
                minL = opt.minLvl
                maxL = opt.maxLvl
                catOrd = idxObj.catOrd
                break
            end
        end
    end

    if matchedKey then
        if minL and minL > 0 and minL < 900 and (not item.minActLvl or item.minActLvl <= 0) then
            item.minActLvl = minL
        end
        if maxL and maxL > 0 and maxL < 900 and (not item.maxActLvl or item.maxActLvl <= 0) then
            item.maxActLvl = maxL
        end
        local rMin = minL or 999
        local rMax = maxL or 999
        local rOrd = catOrd or 6
        item._canonicalBucketKey = matchedKey
        item._canonicalActivityLabel = matchedLabel
        item._canonicalMinLvl = rMin
        item._canonicalMaxLvl = rMax
        item._canonicalCatOrder = rOrd
        return matchedKey, matchedLabel, rMin, rMax, rOrd
    end

    local memo = LFGFrameTab._canonicalBucketMemo
    if not memo then
        memo = { map = {}, count = 0 }
        LFGFrameTab._canonicalBucketMemo = memo
    elseif memo.count > 300 then
        wipe(memo.map)
        memo.count = 0
    end
    local memoKey = tostring(prefCat or "") .. "|" .. tostring(firstAid or 0) .. "|" .. tostring(item.sourceType or "") .. "|"
        .. tostring(item.activity or "") .. "|" .. tostring(item.activityAllNames or "") .. "|" .. tostring(item.note or "")
    local cached = memo.map[memoKey]
    if cached then
        local cMin, cMax = cached[3], cached[4]
        if cMin and cMin > 0 and cMax < 900 and (not item.minActLvl or item.minActLvl <= 0) then
            item.minActLvl = cMin
        end
        if cMax and cMax > 0 and cMax < 900 and (not item.maxActLvl or item.maxActLvl <= 0) then
            item.maxActLvl = cMax
        end
        item._canonicalBucketKey = cached[1]
        item._canonicalActivityLabel = cached[2]
        item._canonicalMinLvl = cMin
        item._canonicalMaxLvl = cMax
        item._canonicalCatOrder = cached[5]
        return cached[1], cached[2], cMin, cMax, cached[5]
    end

    if not matchedKey then
        local hay = FoldLfgLookupText((item.activity or "") .. " " .. (item.activityAllNames or "") .. " " .. (item.note or ""))
        if hay ~= "" then
            local paddedHay = " " .. hay:gsub("[%p%c]", " ") .. " "
            for ri = 1, #ACTIVITY_ALIAS_RULES do
                local rule = ACTIVITY_ALIAS_RULES[ri]
                local hitAlias = false
                for ai = 1, #rule.aliases do
                    if paddedHay:find(" " .. rule.aliases[ai] .. " ", 1, true) then
                        hitAlias = true
                        break
                    end
                end
                if hitAlias then
                    for ci = 1, #catIndices do
                        local idxObj = catIndices[ci]
                        local opt = idxObj.aliasTargets[ri]
                        if opt then
                            matchedKey = opt.key
                            matchedLabel = opt.label
                            minL = opt.minLvl
                            maxL = opt.maxLvl
                            catOrd = idxObj.catOrd
                            break
                        end
                    end
                end
                if matchedKey then break end
            end
        end

        if not matchedKey and hay ~= "" then
            for ci = 1, #catIndices do
                local idxObj = catIndices[ci]
                local textOpts = idxObj.textOpts
                for oi = 1, #textOpts do
                    local opt = textOpts[oi]
                    local lblF = opt.labelFolded or ""
                    local shortF = opt.shortFolded or ""
                    if (#lblF >= 4 and hay:find(lblF, 1, true)) or (#shortF >= 4 and hay:find(shortF, 1, true)) then
                        matchedKey = opt.key
                        matchedLabel = opt.label
                        minL = opt.minLvl
                        maxL = opt.maxLvl
                        catOrd = idxObj.catOrd
                        break
                    end
                end
                if matchedKey then break end
            end
        end
    end

    if not matchedKey then
        local rawAct = (type(item.activity) == "string" and item.activity ~= "") and item.activity or GetCategoryLabel(prefCat or "CUSTOM")
        local cleanFallback = rawAct:gsub("^%[[^%]]+%]%s*", "")
        if cleanFallback == "" then cleanFallback = rawAct end
        if #cleanFallback > 42 then cleanFallback = cleanFallback:sub(1, 39) .. "..." end
        local foldedFb = FoldLfgLookupText(cleanFallback)
        if item.sourceType == "PUBLIC_CHAT" then
            matchedKey = "cat:" .. tostring(prefCat or "CHAT") .. ":other"
            matchedLabel = L["Public LFG & Zone Chat"]
        else
            matchedKey = "misc:" .. (foldedFb ~= "" and foldedFb or tostring(prefCat or "custom"))
            matchedLabel = cleanFallback
        end
        minL = item.minActLvl or item.level or 999
        maxL = item.maxActLvl or item.level or 999
        catOrd = CATEGORY_SORT_ORDER[prefCat] or 6
    end

    if minL and minL > 0 and minL < 900 and (not item.minActLvl or item.minActLvl <= 0) then
        item.minActLvl = minL
    end
    if maxL and maxL > 0 and maxL < 900 and (not item.maxActLvl or item.maxActLvl <= 0) then
        item.maxActLvl = maxL
    end
    local rMin = minL or 999
    local rMax = maxL or 999
    local rOrd = catOrd or 6
    memo.map[memoKey] = { matchedKey, matchedLabel, rMin, rMax, rOrd }
    memo.count = memo.count + 1
    item._canonicalBucketKey = matchedKey
    item._canonicalActivityLabel = matchedLabel
    item._canonicalMinLvl = rMin
    item._canonicalMaxLvl = rMax
    item._canonicalCatOrder = rOrd
    return matchedKey, matchedLabel, rMin, rMax, rOrd
end

function LFGFrameTab:ResolveItemCanonicalBucket(item)
    if not item then return nil, nil end
    return ResolveCanonicalActivityBucket(item)
end

function LFGFrameTab:GetWatchedActivitiesCount()
    local w = ns.db and ns.db.settings and ns.db.settings.lfgWatchedActivities
    if type(w) ~= "table" then return 0 end
    local cnt = 0
    for _, v in pairs(w) do
        if v then cnt = cnt + 1 end
    end
    return cnt
end

function LFGFrameTab:IsActivityWatched(bucketKey, fallbackLabel)
    local w = ns.db and ns.db.settings and ns.db.settings.lfgWatchedActivities
    if type(w) ~= "table" then return false end
    if bucketKey and w[bucketKey] then
        return true
    end
    if type(fallbackLabel) == "string" and fallbackLabel ~= "" then
        local folded = FoldLfgLookupText(fallbackLabel)
        for _, v in pairs(w) do
            if type(v) == "string" and FoldLfgLookupText(v) == folded then
                return true
            end
        end
    end
    return false
end

function LFGFrameTab:ToggleActivityWatched(bucketKey, label)
    local key = bucketKey or (type(label) == "string" and label ~= "" and ("lbl:" .. FoldLfgLookupText(label)) or nil)
    if not key or key == "" then return false end
    local s = ns.db and ns.db.settings
    if not s then return false end
    if type(s.lfgWatchedActivities) ~= "table" then
        s.lfgWatchedActivities = {}
    end
    local disp = (type(label) == "string" and label ~= "") and label or key
    if s.lfgWatchedActivities[key] then
        s.lfgWatchedActivities[key] = nil
        ns:Print("%s", string.format(L["LFG Watcher stopped for %s."], disp))
        self:RefreshData()
        ns:Emit("LFG_BROWSE_STATE_CHANGED")
        return false
    end
    s.lfgWatchedActivities[key] = disp
    s.lfgWatchersEnabled = true
    ns:Print("%s", string.format(L["LFG Watcher active in Official Chat for %s."], disp))
    self:RefreshData()
    ns:Emit("LFG_BROWSE_STATE_CHANGED")
    return true
end

function LFGFrameTab:ConfirmClearWatchedActivities()
    if self:GetWatchedActivitiesCount() == 0 then
        return
    end
    local function doClear()
        local s = ns.db and ns.db.settings
        if s and type(s.lfgWatchedActivities) == "table" then
            wipe(s.lfgWatchedActivities)
        end
        LFGFrameTab:RefreshData()
        ns:Emit("LFG_BROWSE_STATE_CHANGED")
        ns:Print("%s", L["Cleared all watched LFG dungeons and raids."])
    end
    if ns.UI and ns.UI.OpenConfirmModal then
        ns.UI:OpenConfirmModal({
            title = L["Clear All Watchers"],
            message = L["Remove all watched dungeons and raids from your Official Chat LFG alerts?"],
            confirmText = L["Clear"],
            confirmVariant = "danger",
            onConfirm = doClear,
        })
    else
        doClear()
    end
end

function LFGFrameTab:ApplyIdealActivitiesForCategory(catId, clearIfEmpty)
    wipe(self.browseActivityFilter)
    if not catId or catId == "ALL" then return 0 end
    local opts = GetBrowseActivityOptions(catId)
    local cnt = 0
    for i = 1, #opts do
        local opt = opts[i]
        if opt.hasKnownRange and opt.isSuitable then
            self.browseActivityFilter[opt.key] = opt
            cnt = cnt + 1
        end
    end
    if cnt == 0 and not clearIfEmpty then
        wipe(self.browseActivityFilter)
    end
    return cnt
end

function LFGFrameTab:SaveBrowseFilters()
    local s = ns.db and ns.db.settings
    if type(s) ~= "table" then return end
    s.lfgBrowseCategory = self.categoryFilter or "ALL"
    s.lfgBrowseSource = self.sourceFilter or "ALL"
    s.lfgBrowseRole = self.roleFilter or "ALL"
    s.lfgBrowseRoleV2 = self.roleFilter or "ALL"
    s.lfgBrowseSuitableLevel = (self.suitableLevelOnly ~= false)
    s.lfgBrowseSelectedActivities = type(s.lfgBrowseSelectedActivities) == "table" and s.lfgBrowseSelectedActivities or {}
    local cat = self.categoryFilter
    if cat and cat ~= "ALL" then
        local keys = {}
        local hasAny = false
        for k, v in pairs(self.browseActivityFilter or {}) do
            if v then
                keys[k] = true
                hasAny = true
            end
        end
        s.lfgBrowseSelectedActivities[cat] = hasAny and keys or false
    end
end

local function RestoreCategoryActivitySelection(tab, catId, s)
    if not (tab and catId and catId ~= "ALL") then
        return
    end
    local cfg = s or (ns.db and ns.db.settings)
    local savedMap = (type(cfg) == "table" and type(cfg.lfgBrowseSelectedActivities) == "table") and cfg.lfgBrowseSelectedActivities[catId] or nil
    if type(savedMap) == "table" then
        local opts = GetBrowseActivityOptions(catId)
        local legacyAliases = {}
        for _, act in ipairs(CURATED_ACTIVITIES[catId] or {}) do
            if savedMap[act.id] then
                legacyAliases[CanonicalBrowseActivityKey(act.labelKey)] = true
                legacyAliases[CanonicalBrowseActivityKey(L[act.labelKey] or act.labelKey)] = true
            end
        end
        for i = 1, #opts do
            local opt = opts[i]
            local matched = (savedMap[opt.key] == true)
            if (not matched) and next(legacyAliases) ~= nil then
                local cLbl = CanonicalBrowseActivityKey(opt.label)
                local cShort = CanonicalBrowseActivityKey(opt.shortLower)
                if (cLbl ~= "" and legacyAliases[cLbl]) or (cShort ~= "" and legacyAliases[cShort]) then
                    matched = true
                end
            end
            if matched and ((not tab.suitableLevelOnly) or (opt.hasKnownRange and opt.isSuitable) or opt.isFavorite) then
                tab.browseActivityFilter[opt.key] = opt
            end
        end
    elseif savedMap == nil and tab.suitableLevelOnly then
        tab:ApplyIdealActivitiesForCategory(catId, true)
    end
end

function LFGFrameTab:LoadSavedBrowseFilters(force)
    if self._filtersLoadedFromDb and not force then return end
    self._filtersLoadedFromDb = true
    local s = ns.db and ns.db.settings
    if type(s) ~= "table" then return end
    if type(s.lfgBrowseCategory) == "string" and s.lfgBrowseCategory ~= "" then
        self.categoryFilter = s.lfgBrowseCategory
    end
    if type(s.lfgBrowseSource) == "string" and s.lfgBrowseSource ~= "" then
        self.sourceFilter = s.lfgBrowseSource
    else
        self.sourceFilter = "ALL"
    end
    if type(s.lfgBrowseRoleV2) == "string" and s.lfgBrowseRoleV2 ~= "" then
        self.roleFilter = s.lfgBrowseRoleV2
    else
        self.roleFilter = "ALL"
    end
    self.suitableLevelOnly = (s.lfgBrowseSuitableLevel ~= false)
    wipe(self.browseActivityFilter)
    local cat = self.categoryFilter
    if cat and cat ~= "ALL" then
        RestoreCategoryActivitySelection(self, cat, s)
    end
end

function LFGFrameTab:GetSelectedOfficialActivityIds()
    local ids = {}
    for _, entry in pairs(self.browseActivityFilter or {}) do
        if entry and entry.officialId then
            ids[#ids + 1] = entry.officialId
        end
    end
    return ids
end

function LFGFrameTab:HandleOwnListingRemoved()
    self._syncedActiveListingSig = nil
    if self._autoFilteredByActiveListing then
        self._autoFilteredByActiveListing = false
        if self.suitableLevelOnly then
            self:ApplyIdealActivitiesForCategory(self.categoryFilter, true)
        else
            wipe(self.browseActivityFilter)
        end
        self:SaveBrowseFilters()
    end
    self.selectedKey = nil
    self.selectedItem = nil
    if ns.Clan and ns.Clan.ScanOfficialLfgResults then
        ns.Clan:ScanOfficialLfgResults(true)
    end
    self:RefreshData()
end

function LFGFrameTab:SyncBrowseFilterToActiveListing(forceOverride, preferredIds, preferredCat)
    local ids = {}
    local seen = {}
    local activeCat = preferredCat

    if type(preferredIds) == "table" and #preferredIds > 0 then
        for i = 1, #preferredIds do
            local nid = Safe.Number(preferredIds[i])
            if nid and nid > 0 and not seen[nid] then
                seen[nid] = true
                ids[#ids + 1] = nid
            end
        end
    else
        if C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true and C_LFGList.GetActiveEntryInfo then
            local aInfo = Safe.Call(C_LFGList.GetActiveEntryInfo)
            if type(aInfo) == "table" then
                if type(aInfo.activityIDs) == "table" then
                    for i = 1, #aInfo.activityIDs do
                        local nid = Safe.Number(aInfo.activityIDs[i])
                        if nid and nid > 0 and not seen[nid] then
                            seen[nid] = true
                            ids[#ids + 1] = nid
                        end
                    end
                else
                    local sid = Safe.Number(aInfo.activityID)
                    if sid and sid > 0 then
                        seen[sid] = true
                        ids[1] = sid
                    end
                end
            end
        end

        local selfItem = (#ids == 0 and self.GetSelfActiveListing) and self:GetSelfActiveListing() or nil
        if #ids == 0 and selfItem then
            if type(selfItem.activityIds) == "table" then
                for i = 1, #selfItem.activityIds do
                    local nid = Safe.Number(selfItem.activityIds[i])
                    if nid and nid > 0 and not seen[nid] then
                        seen[nid] = true
                        ids[#ids + 1] = nid
                    end
                end
            end
            activeCat = activeCat or selfItem.categoryKind
        end
    end

    if #ids == 0 then
        self._syncedActiveListingSig = nil
        self._autoFilteredByActiveListing = false
        return false, nil, nil
    end

    table.sort(ids)
    if not activeCat then
        for _, catDef in ipairs(LISTING_CATEGORIES) do
            local opts = GetBrowseActivityOptions(catDef.id)
            for i = 1, #opts do
                if opts[i].officialId == ids[1] then
                    activeCat = catDef.id
                    break
                end
            end
            if activeCat then break end
        end
    end
    if (not activeCat or activeCat == "ALL") and C_LFGList and C_LFGList.GetActivityInfoTable then
        local aTbl = Safe.Call(C_LFGList.GetActivityInfoTable, ids[1])
        local cId = type(aTbl) == "table" and Safe.Number(aTbl.categoryID) or nil
        if cId then
            if cId == 2 then activeCat = "DUNGEONS"
            elseif cId == 114 or cId == 3 then activeCat = "RAIDS"
            elseif cId == 116 or cId == 1 then activeCat = "QUESTS"
            elseif cId == 118 or cId == 7 or cId == 8 or cId == 9 then activeCat = "PVP"
            elseif cId == 120 or cId == 6 then activeCat = "CUSTOM"
            end
        end
    end
    activeCat = activeCat or "DUNGEONS"

    local idParts = {}
    for i = 1, #ids do
        idParts[i] = tostring(ids[i])
    end
    local sig = activeCat .. ":" .. table.concat(idParts, ",")
    if not forceOverride and self._syncedActiveListingSig == sig then
        return false, activeCat, ids
    end

    self._syncedActiveListingSig = sig
    self._autoFilteredByActiveListing = true
    self.categoryFilter = activeCat
    wipe(self.browseActivityFilter)
    local catOpts = GetBrowseActivityOptions(activeCat)
    for i = 1, #catOpts do
        local o = catOpts[i]
        if o.officialId and seen[o.officialId] then
            self.browseActivityFilter[o.key] = o
        end
    end
    if next(self.browseActivityFilter) == nil and C_LFGList and C_LFGList.GetActivityInfoTable then
        for i = 1, #ids do
            local aid = ids[i]
            local aTbl = Safe.Call(C_LFGList.GetActivityInfoTable, aid)
            local lbl = type(aTbl) == "table" and (Safe.String(aTbl.fullName) or Safe.String(aTbl.shortName)) or ("#" .. tostring(aid))
            local key = "off_" .. tostring(aid)
            local shortLbl = (type(aTbl) == "table" and Safe.String(aTbl.shortName)) or lbl
            self.browseActivityFilter[key] = {
                key = key,
                officialId = aid,
                label = lbl,
                labelLower = lbl:lower(),
                shortLower = shortLbl:lower(),
                isSuitable = true,
                hasKnownRange = false,
            }
        end
    end
    self._hasSearchedThisSession = true
    return true, activeCat, ids
end

function LFGFrameTab:TriggerOfficialBrowseSearch(forceIgnoreCooldown)
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false
    end
    if not (ns.Clan and ns.Clan.SearchOfficialLfg) then
        return false
    end
    local ids = self:GetSelectedOfficialActivityIds()
    return ns.Clan:SearchOfficialLfg(self.categoryFilter, ids, forceIgnoreCooldown)
end

function LFGFrameTab:GetBrowseActivityDropdownLabel()
    local sel = self.browseActivityFilter
    if type(sel) ~= "table" or next(sel) == nil then
        if not self.categoryFilter or self.categoryFilter == "ALL" then
            return L["All Activities"]
        end
        local catLbl = GetCategoryLabel(self.categoryFilter)
        return L["All in %s"]:format(catLbl)
    end
    local names = {}
    local allSuitable = true
    for _, entry in pairs(sel) do
        if entry and entry.label then
            names[#names + 1] = entry.label
            if not (entry.hasKnownRange and entry.isSuitable) then
                allSuitable = false
            end
        end
    end
    if #names == 0 then
        if not self.categoryFilter or self.categoryFilter == "ALL" then
            return L["All Activities"]
        end
        local catLbl = GetCategoryLabel(self.categoryFilter)
        return L["All in %s"]:format(catLbl)
    end
    if #names == 1 then
        return names[1]
    end
    local opts = GetBrowseActivityOptions(self.categoryFilter)
    local suitableCnt = opts and opts._suitableCount or 0
    if self.suitableLevelOnly and allSuitable and suitableCnt > 0 and #names == suitableCnt then
        return L["Ideal (%d)"]:format(#names)
    end
    return names[1] .. " (+" .. tostring(#names - 1) .. ")"
end

function LFGFrameTab:GetBrowseSourceFilterLabel(srcId)
    local key = srcId or self.sourceFilter or "ALL"
    for _, opt in ipairs(SOURCE_FILTERS) do
        if opt.id == key then
            return L[opt.labelKey]
        end
    end
    return L["All"]
end

function LFGFrameTab:GetBrowseCategoryFilterLabel(catId, shortMode)
    return GetCategoryLabel(catId or self.categoryFilter or "ALL", shortMode)
end

local function HasAtlas(name)
    return ns.Theme and ns.Theme.HasAtlas and ns.Theme:HasAtlas(name)
end

local function IterVarargChildren(fn, ...)
    local n = select("#", ...)
    for i = 1, n do
        local ch = select(i, ...)
        if ch then
            fn(ch)
        end
    end
end

local function ForEachChildNode(node, fn)
    if not node or not node.GetChildren or not fn then
        return
    end
    if Compat and Compat.ForEachChild then
        Compat.ForEachChild(node, fn)
    else
        IterVarargChildren(fn, node:GetChildren())
    end
end

local function MaxHierarchyLevel(root, depth)
    local maxLvl = 0
    if not root or (depth or 0) <= 0 then
        return maxLvl
    end
    if root.IsForbidden then
        local okF, forb = pcall(root.IsForbidden, root)
        if not okF or forb then
            return maxLvl
        end
    end
    if root.GetFrameLevel then
        local okL, lvl = pcall(root.GetFrameLevel, root)
        lvl = (okL and type(lvl) == "number") and lvl or 0
        if lvl > maxLvl then
            maxLvl = lvl
        end
    end
    local nextDepth = (depth or 1) - 1
    if nextDepth > 0 and root.GetChildren then
        ForEachChildNode(root, function(child)
            local childMax = MaxHierarchyLevel(child, nextDepth)
            if childMax > maxLvl then
                maxLvl = childMax
            end
        end)
    end
    return maxLvl
end

local function IsCombatLocked()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function GetNativeLfgSubFrames()
    local subs = {
        _G.LFGListingFrame,
        _G.LFGBrowseFrame,
        _G.LFGWhoListFrame,
    }
    local tab4 = _G.LFGParentFrameTab4
    if tab4 and tab4.subFrame then
        subs[#subs + 1] = tab4.subFrame
    end
    return subs
end

local function IsSafeUiObj(obj, allowProtected)
    if not obj then return false end
    if obj.IsForbidden then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if not okF or forb then return false end
    end
    if not allowProtected and obj.IsProtected then
        local okP, prot = pcall(obj.IsProtected, obj)
        if not okP or prot then return false end
    end
    return true
end

local function HideNativeLfgSubFrames()
    local combatNow = IsCombatLocked()
    if (not combatNow) and _G.LFGParentFrame and ns.UI and ns.UI.HideEmbeddedHostSubframes then
        ns.UI:HideEmbeddedHostSubframes(_G.LFGParentFrame)
    end
    LFGFrameTab._alphaHiddenNativeLfg = LFGFrameTab._alphaHiddenNativeLfg or {}
    for _, sub in ipairs(GetNativeLfgSubFrames()) do
        if sub then
            if combatNow then
                if IsSafeUiObj(sub, true) and sub.SetAlpha then
                    if LFGFrameTab._alphaHiddenNativeLfg[sub] == nil then
                        LFGFrameTab._alphaHiddenNativeLfg[sub] = (sub.GetAlpha and sub:GetAlpha()) or 1
                    end
                    if (sub:GetAlpha() or 1) > 0 then
                        pcall(sub.SetAlpha, sub, 0)
                    end
                end
            elseif sub.Hide then
                local canTouch = true
                if sub.IsForbidden then
                    local okF, forb = pcall(sub.IsForbidden, sub)
                    if not okF or forb then canTouch = false end
                end
                if canTouch and sub.IsProtected then
                    local okP, prot = pcall(sub.IsProtected, sub)
                    if not okP or prot then canTouch = false end
                end
                if canTouch then
                    pcall(sub.Hide, sub)
                end
            end
        end
    end
end

local function RestoreAlphaHiddenNativeLfgSubFrames()
    if type(LFGFrameTab._alphaHiddenNativeLfg) ~= "table" then
        return
    end
    for sub, origAlpha in pairs(LFGFrameTab._alphaHiddenNativeLfg) do
        if sub and IsSafeUiObj(sub, true) and sub.SetAlpha then
            pcall(sub.SetAlpha, sub, origAlpha or 1)
        end
        LFGFrameTab._alphaHiddenNativeLfg[sub] = nil
    end
end

local function StyleNativeButton(btn, isActive)
    if not btn then return end
    btn._scActiveState = (isActive == true)
    if btn._scNativeBtnShim then
        if Theme and Theme.SetButtonActive then
            Theme:SetButtonActive(btn, btn._scActiveState, "default")
        elseif Theme and Theme.StyleButton then
            Theme:StyleButton(btn, btn._scActiveState and "primary" or "default")
        end
        return
    end
    if btn.UnlockHighlight then
        btn:UnlockHighlight()
    end
    local fs = (btn.GetFontString and btn:GetFontString()) or btn.Text
    if fs and fs.SetTextColor then
        if isActive then
            fs:SetTextColor(1.0, 0.94, 0.58)
        else
            fs:SetTextColor(1.0, 0.82, 0.0)
        end
    end
    if btn._scActiveBg then
        btn._scActiveBg:SetShown(isActive == true)
    end
    if btn._scActiveRule then
        btn._scActiveRule:SetShown(isActive == true)
    end
end

local function CreateNativeButton(parent, name, width, height, text)
    local btn = Theme:CreateButton(parent, width, height, text or "", "default")
    btn._scNativeBtnShim = true
    btn._scActiveState = false
    btn.SetText = function(selfBtn, newText)
        Theme:SetButtonText(selfBtn, newText or "")
    end
    btn.GetText = function(selfBtn)
        return (selfBtn.label and selfBtn.label.GetText and selfBtn.label:GetText()) or ""
    end
    btn.GetFontString = function(selfBtn)
        return selfBtn.label
    end
    return btn
end

local function AutoFitNativeButton(btn, minW, pad, maxW)
    if not btn then return 0 end
    if btn._scNativeBtnShim and Theme and Theme.AutoFitButton then
        return Theme:AutoFitButton(btn, minW or 40, pad or 18, maxW)
    end
    local fs = (btn.GetFontString and btn:GetFontString()) or btn.Text
    local textW = 0
    if fs then
        textW = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth() or 0
    end
    local w = math.max(minW or 40, math.ceil(textW + (pad or 18)))
    if maxW then
        w = math.min(maxW, w)
    end
    btn:SetWidth(w)
    return w
end

local function UpdateSideTabBadge(tab, count, tone)
    if not tab then return end
    local showBadges = not (ns.db and ns.db.settings and ns.db.settings.addonMsgTabBadges == false)
    local n = math.floor(tonumber(count) or 0)
    local toneSig
    if type(tone) == "table" then
        toneSig = table.concat(tone, ",")
    else
        toneSig = tostring(tone or "")
    end
    local badgeSig = (showBadges and "1:" or "0:") .. tostring(n) .. ":" .. toneSig
    if tab._scSideBadgeSig == badgeSig and tab.scUnreadBadge then
        return
    end
    tab._scSideBadgeSig = badgeSig
    if not showBadges or n <= 0 then
        if tab.scUnreadBadge then
            if tab.scUnreadBadge.SetCount then
                tab.scUnreadBadge:SetCount(0)
            else
                tab.scUnreadBadge:Hide()
            end
        end
        return
    end
    if not tab.scUnreadBadge then
        if Theme and Theme.CreateCounterBadge then
            local b = Theme:CreateCounterBadge(tab, {
                height = 22,
                maxNum = 99,
                haloAlpha = 0.42,
                minFontSize = 14,
                maxFontSize = 17,
                fontScaleOffset = 0,
            })
            b:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 2)
            b:SetFrameLevel((tab:GetFrameLevel() or 60) + 6)
            tab.scUnreadBadge = b
        else
            local b = CreateFrame("Frame", nil, tab, "BackdropTemplate")
            b:SetSize(22, 22)
            b:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 2)
            b:SetFrameLevel((tab:GetFrameLevel() or 60) + 6)
            b:EnableMouse(false)
            if b.SetBackdrop then
                b:SetBackdrop({
                    bgFile = "Interface\\Buttons\\WHITE8X8",
                    edgeFile = "Interface\\Buttons\\WHITE8X8",
                    edgeSize = 1,
                })
                b:SetBackdropColor(0.84, 0.14, 0.18, 1.0)
                b:SetBackdropBorderColor(0.08, 0.08, 0.10, 1.0)
            end
            local txt = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            if Theme and Theme.ApplyReadableCounterFont then
                Theme:ApplyReadableCounterFont(txt, 14, 17, 0, true)
            end
            txt:SetPoint("CENTER", 0, 0)
            txt:SetTextColor(1, 1, 1)
            b.text = txt
            tab.scUnreadBadge = b
        end
    end
    tab.scUnreadBadge:SetFrameLevel((tab:GetFrameLevel() or 60) + 6)
    if type(tone) == "table" and #tone >= 2 and tab.scUnreadBadge.SetCountMulti then
        tab.scUnreadBadge:SetCountMulti(n, tone, false)
    elseif tab.scUnreadBadge.SetCount then
        local singleTone = (type(tone) == "table" and tone[1]) or tone or "whisper"
        tab.scUnreadBadge:SetCount(n, singleTone)
    else
        local lbl = n > 99 and "99+" or tostring(n)
        if Theme and Theme.ApplyReadableCounterFont then
            Theme:ApplyReadableCounterFont(tab.scUnreadBadge.text, 14, 17, 0, true)
        end
        tab.scUnreadBadge.text:SetText(lbl)
        local bw = (n > 99 and 36) or (n > 9 and 30) or 22
        tab.scUnreadBadge:SetSize(bw, 22)
        tab.scUnreadBadge:Show()
    end
end

local function UpdateSideTabVisual(tab, isSelected)
    if not tab then return end
    if tab.selectedTex then
        tab.selectedTex:SetShown(isSelected == true)
    end
    if tab.SetChecked then
        pcall(tab.SetChecked, tab, isSelected == true)
    end
end

local function CreateRightSideTab(parent, name, lastNative, tooltipTitle, tooltipDesc, onClickFn, winSettingKey)
    if not parent then return nil end

    local tab = CreateFrame("CheckButton", name, parent)
    local w, h = 55, 60
    if lastNative and lastNative.GetSize then
        local tw, th = lastNative:GetSize()
        if tw and tw >= 24 and tw <= 84 and th and th >= 24 and th <= 96 then
            w, h = tw, th
        end
    end
    tab:SetSize(w, h)
    tab:EnableMouse(true)
    if tab.SetEnabled then
        pcall(tab.SetEnabled, tab, true)
    end
    if tab.SetHitRectInsets then
        tab:SetHitRectInsets(0, 0, 0, 0)
    end
    local lastLvl = (lastNative and lastNative.GetFrameLevel and lastNative:GetFrameLevel()) or 20
    tab:SetFrameLevel(math.min(9500, math.max(600, lastLvl + 35)))

    local useCommon = (w >= 44) and HasAtlas("common-sidetab")
    tab._useCommonSideTab = useCommon

    if useCommon then
        local bg = tab:CreateTexture(nil, "BACKGROUND")
        bg:SetAtlas("common-sidetab", true)
        bg:SetPoint("CENTER")
        tab.bgTex = bg

        if bg.GetSize then
            local bgW, bgH = bg:GetSize()
            if bgW and bgW > w and bgW <= 84 then w = bgW end
            if bgH and bgH > h and bgH <= 96 then h = bgH end
        end
        tab:SetSize(w, h)

        local icon = tab:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture(ICON_TEX)
        icon:SetSize(30, 30)
        icon:SetPoint("CENTER", -3, 0)
        icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
        if HasAtlas("common-sidetab-mask") then
            local mask = tab:CreateMaskTexture()
            mask:SetAtlas("common-sidetab-mask", true)
            mask:SetPoint("CENTER")
            icon:AddMaskTexture(mask)
            tab.maskTex = mask
        end
        tab.iconTex = icon

        local hl = tab:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAtlas("common-sidetab-hover", true)
        hl:SetBlendMode("ADD")
        hl:SetPoint("CENTER")

        local selectedTex = tab:CreateTexture(nil, "OVERLAY")
        if HasAtlas("common-sidetab-selected") then
            selectedTex:SetAtlas("common-sidetab-selected", true)
        else
            selectedTex:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        end
        selectedTex:SetBlendMode("ADD")
        selectedTex:SetPoint("CENTER")
        selectedTex:Hide()
        tab.selectedTex = selectedTex
    else
        local bg = tab:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
        bg:SetSize(64, 64)
        bg:SetPoint("TOPLEFT", -3, 11)
        tab.bgTex = bg

        local icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ICON_TEX)
        icon:SetPoint("TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", -2, 2)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tab.iconTex = icon

        local hl = tab:CreateTexture(nil, "HIGHLIGHT")
        hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        hl:SetBlendMode("ADD")
        hl:SetAllPoints()

        local selectedTex = tab:CreateTexture(nil, "OVERLAY")
        selectedTex:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        selectedTex:SetBlendMode("ADD")
        selectedTex:SetAllPoints()
        selectedTex:Hide()
        tab.selectedTex = selectedTex
    end

    local winKey = (winSettingKey == "embedLfgWindow" and "I")
        or (winSettingKey == "embedSocialWindow" and "O")
        or (winSettingKey == "embedGuildWindow" and "J")
        or (winSettingKey == "embedCharacterWindow" and "C")
        or nil

    tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tab:SetScript("OnClick", function(selfBtn, mouseBtn)
        if mouseBtn == "RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle("SocialCentral")
                if winSettingKey == "embedLfgWindow" then
                    local canManageLfg = (not Compat.CanManageGroupListing) or Compat.CanManageGroupListing()
                    root:CreateButton(L["Browse Groups"], function()
                        LFGFrameTab.viewMode = "browse"
                        LFGFrameTab:ShowSubPanel()
                    end)
                    root:CreateButton(L["List Group"], function()
                        LFGFrameTab.viewMode = "categories"
                        LFGFrameTab:ShowSubPanel()
                    end)
                    local bcBtn = root:CreateButton(canManageLfg and L["Broadcast Current Group"] or L["Broadcast Current Group (Leader Only)"], function()
                        if IsCombatLocked() then
                            ns:Print("%s", L["Unavailable during combat."])
                            return
                        end
                        local okPost, reason = false, nil
                        if ns.Clan and ns.Clan.PostSmartGroupFormation then
                            okPost, reason = ns.Clan:PostSmartGroupFormation()
                        end
                        if okPost == false and reason == "not_leader" then
                            return
                        end
                        if not okPost and reason == "needs_activity" then
                            LFGFrameTab.viewMode = "categories"
                            LFGFrameTab:ShowSubPanel()
                            ns:Print("%s", L["Select the dungeon or activity you want to broadcast to Guild & Allies."])
                            return
                        end
                        LFGFrameTab.viewMode = "browse"
                        LFGFrameTab.sourceFilter = "ALL"
                        LFGFrameTab:ShowSubPanel()
                    end)
                    if bcBtn and bcBtn.SetEnabled and not canManageLfg then
                        pcall(bcBtn.SetEnabled, bcBtn, false)
                    end
                    root:CreateButton(L["Trusted Network"], function()
                        LFGFrameTab.viewMode = "browse"
                        LFGFrameTab.sourceFilter = "TRUSTED"
                        LFGFrameTab:ShowSubPanel()
                    end)
                    if LFGFrameTab.HasSelfActiveListing and LFGFrameTab:HasSelfActiveListing() then
                        root:CreateButton(L["Unlist"], function()
                            if ns.Clan and ns.Clan.ClearMyLFG then
                                ns.Clan:ClearMyLFG()
                            end
                            LFGFrameTab:RefreshData()
                        end)
                    end
                    root:CreateButton(L["Reset Instances"], function()
                        if ns.UI and ns.UI.ConfirmResetInstances then
                            ns.UI:ConfirmResetInstances()
                        elseif ns.Group and ns.Group.ResetDungeonInstances then
                            ns.Group:ResetDungeonInstances()
                        end
                    end)
                    root:CreateDivider()
                end
                if winKey and root.CreateCheckbox then
                    root:CreateCheckbox(L["Open this window directly on SocialCentral tab"], function()
                        local tbl = ns.db and ns.db.settings and ns.db.settings.shortcutAutoOpenAddon
                        return type(tbl) == "table" and tbl[winKey] == true
                    end, function()
                        local tbl = ns.db and ns.db.settings and ns.db.settings.shortcutAutoOpenAddon
                        local nextVal = not (type(tbl) == "table" and tbl[winKey] == true)
                        LFGFrameTab:SetShortcutAutoOpenPreference(winKey, nextVal)
                    end)
                end
                if winSettingKey then
                    root:CreateButton(L["Disable in this window"], function()
                        if ns.db and ns.db.settings then
                            ns.db.settings[winSettingKey] = false
                        end
                        if winSettingKey == "embedLfgWindow" and LFGFrameTab.HideSubPanel then
                            LFGFrameTab:HideSubPanel(false)
                            local listingTab = (_G.LFGParentFrame and _G.LFGParentFrame.ListingTab) or _G.LFGParentFrameTab1
                            if listingTab and listingTab.Click then
                                pcall(listingTab.Click, listingTab)
                            end
                        elseif winSettingKey == "embedSocialWindow" and ns.UI and ns.UI.CloseEmbeddedIfHost then
                            ns.UI:CloseEmbeddedIfHost(parent)
                            if LFGFrameTab.EnsureSocialSideTab then
                                LFGFrameTab:EnsureSocialSideTab()
                            end
                            if _G.FriendsFrameTab1 and _G.FriendsFrameTab1.Click then
                                pcall(_G.FriendsFrameTab1.Click, _G.FriendsFrameTab1)
                            end
                        elseif winSettingKey == "embedGuildWindow" and ns.UI and ns.UI.CloseEmbeddedIfHost then
                            ns.UI:CloseEmbeddedIfHost(parent)
                            if LFGFrameTab.EnsureGuildSideTab then
                                LFGFrameTab:EnsureGuildSideTab()
                            end
                        elseif winSettingKey == "embedCharacterWindow" and ns.UI and ns.UI.CloseEmbeddedIfHost then
                            ns.UI:CloseEmbeddedIfHost(parent)
                            if LFGFrameTab.charTab then
                                LFGFrameTab.charTab:Hide()
                            end
                            ns:Emit("ALTS_UPDATED")
                        end
                        if LFGFrameTab.SyncAllEmbeddedTabStates then
                            LFGFrameTab:SyncAllEmbeddedTabStates()
                        end
                        ns:Emit("SETTINGS_UPDATED")
                        ns:Emit("CLAN_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                        if ns.UI and ns.UI.QueueRefresh then ns.UI:QueueRefresh(false) end
                        if ns.BuildSettingsLink then
                            ns:Print("%s %s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("overview", "windows"))
                        else
                            ns:Print("%s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."])
                        end
                        if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                            local disabledSetting = winSettingKey
                            ns.Theme:NotifyElementHiddenByChromie({
                                key = "hidden_embed_" .. tostring(disabledSetting),
                                title = L["Window Integration"],
                                silentRepeatNotice = true,
                                howText = L["To show the SocialCentral side tab in this Blizzard window again anytime, open Settings -> Summary & Windows (or type /sc)."],
                                settingsTab = "overview",
                                settingsSection = "windows",
                                isStillHidden = function()
                                    return ns.db and ns.db.settings and ns.db.settings[disabledSetting] == false
                                end,
                                onReenable = function()
                                    if ns.db and ns.db.settings then ns.db.settings[disabledSetting] = true end
                                    if LFGFrameTab.SyncAllEmbeddedTabStates then LFGFrameTab:SyncAllEmbeddedTabStates() end
                                    ns:Emit("SETTINGS_UPDATED")
                                    ns:Emit("CLAN_UPDATED")
                                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                                    if ns.UI and ns.UI.QueueRefresh then ns.UI:QueueRefresh(false) end
                                end,
                            })
                        end
                    end)
                end
                root:CreateButton(L["Settings"], function()
                    if ns.Settings and ns.Settings.Open then ns.Settings:Open("overview", "windows") end
                end)
            end)
            return
        end
        if onClickFn then
            if ns.UI and ns.UI.MarkMapHostInteracted and parent then
                ns.UI:MarkMapHostInteracted(parent)
            end
            onClickFn(selfBtn, mouseBtn)
        end
    end)
    tab:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tooltipTitle, 0.35, 0.72, 1.0)
        if tooltipDesc and tooltipDesc ~= "" then
            GameTooltip:AddLine(tooltipDesc, 0.85, 0.88, 0.92, true)
        end
        GameTooltip:AddLine(L["Right-click: quick options"], 0.65, 0.72, 0.80, true)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return tab
end

local function DiscoverRightSideTabs(parentFrame, excludeTab, namedKeys)
    local found = {}
    if not parentFrame then return found end
    local seen = {}
    local pRight = parentFrame.GetRight and parentFrame:GetRight()

    local function IsExcludedChromeOrAddon(tab)
        if not tab or tab == excludeTab or tab == LFGFrameTab.subPanel then
            return true
        end
        local name = tab.GetName and tab:GetName() or ""
        if name ~= "" and (name:find("SocialCentral", 1, true) or name:find("Close", 1, true)) then
            return true
        end
        return false
    end

    local function IsOnRightEdge(tab)
        if not pRight then
            return true
        end
        local tLeft = tab.GetLeft and tab:GetLeft()
        local tW = (tab.GetWidth and tab:GetWidth()) or 0
        local tH = (tab.GetHeight and tab:GetHeight()) or 0
        return tLeft ~= nil
            and tLeft >= (pRight - 38)
            and tW >= 20 and tW <= 84
            and (tH == 0 or (tH >= 24 and tH <= 96))
    end

    local function AddFound(tab, requireRightEdge)
        if not tab or seen[tab] or not IsSafeUiObj(tab) or IsExcludedChromeOrAddon(tab) then
            return
        end
        if not (tab.IsShown and tab:IsShown()) then
            return
        end
        if requireRightEdge and not IsOnRightEdge(tab) then
            return
        end
        seen[tab] = true
        found[#found + 1] = tab
    end

    if namedKeys then
        for _, key in ipairs(namedKeys) do
            AddFound(parentFrame[key], true)
        end
    end

    if not LFGFrameTab._hostPoolKeys then
        LFGFrameTab._hostPoolKeys = { "TabPool", "tabPool", "socialTabPool" }
        LFGFrameTab._hostListKeys = { "SideTabs", "Tabs" }
    end
    for _, poolKey in ipairs(LFGFrameTab._hostPoolKeys) do
        local pool = parentFrame[poolKey]
        if pool and pool.EnumerateActive then
            for tab in pool:EnumerateActive() do
                AddFound(tab, false)
            end
        end
    end

    for _, listKey in ipairs(LFGFrameTab._hostListKeys) do
        local tbl = parentFrame[listKey]
        if type(tbl) == "table" then
            for _, tab in ipairs(tbl) do
                AddFound(tab, listKey == "Tabs")
            end
        end
    end

    if parentFrame.ModeTabs and type(parentFrame.ModeTabs.Tabs) == "table" then
        for _, tab in ipairs(parentFrame.ModeTabs.Tabs) do
            AddFound(tab, false)
        end
    end

    local pName = parentFrame.GetName and parentFrame:GetName() or ""
    local globalPrefixes = { pName .. "Tab", pName .. "SideTab" }
    if parentFrame == _G.CharacterFrame then
        globalPrefixes[#globalPrefixes + 1] = "CharacterFrameTab"
        globalPrefixes[#globalPrefixes + 1] = "CharacterFrameSideTab"
    elseif parentFrame == _G.SocialUIFrame or parentFrame == _G.FriendsFrame then
        globalPrefixes[#globalPrefixes + 1] = "FriendsFrameTab"
        globalPrefixes[#globalPrefixes + 1] = "FriendsTabHeaderTab"
    elseif parentFrame == _G.LFGParentFrame then
        globalPrefixes[#globalPrefixes + 1] = "LFGParentFrameTab"
    end
    for _, prefix in ipairs(globalPrefixes) do
        if prefix ~= "Tab" and prefix ~= "SideTab" then
            for idx = 1, 8 do
                local gTab = _G[prefix .. idx]
                if gTab then
                    AddFound(gTab, true)
                end
            end
        end
    end

    local function ScanRightEdgeChildren(node, depth)
        if not node or depth <= 0 or not IsSafeUiObj(node) or not node.GetChildren then
            return
        end
        local function VisitRightChild(child)
            if IsSafeUiObj(child) and not IsExcludedChromeOrAddon(child) and (not child.IsShown or child:IsShown()) then
                local hasScript = child.HasScript and (child:HasScript("OnClick") or child:HasScript("OnMouseUp") or child:HasScript("OnMouseDown"))
                if hasScript and IsOnRightEdge(child) then
                    AddFound(child, false)
                end
                ScanRightEdgeChildren(child, depth - 1)
            end
        end
        if Compat and Compat.ForEachChild then
            Compat.ForEachChild(node, VisitRightChild)
        else
            local function LoopChildren(n, ...)
                for i = 1, n do
                    VisitRightChild(select(i, ...))
                end
            end
            LoopChildren(select("#", node:GetChildren()), node:GetChildren())
        end
    end
    ScanRightEdgeChildren(parentFrame, 3)

    -- Prune nested sub-controls whose parent/ancestor is already a discovered outer tab
    -- so lastNative is always a real outer side-tab button.
    local filtered = {}
    for _, cand in ipairs(found) do
        local isNestedChild = false
        local anc = cand.GetParent and cand:GetParent() or nil
        local hops = 0
        while anc and anc ~= parentFrame and hops < 4 do
            if seen[anc] then
                isNestedChild = true
                break
            end
            anc = anc.GetParent and anc:GetParent() or nil
            hops = hops + 1
        end
        if not isNestedChild then
            filtered[#filtered + 1] = cand
        end
    end

    table.sort(filtered, function(a, b)
        return ((a.GetTop and a:GetTop()) or 0) > ((b.GetTop and b:GetTop()) or 0)
    end)
    return filtered
end

local function MeasureTabGap(nativeTabs, fallbackGap, isCommonTab)
    local minAllowed = isCommonTab and -16 or -36
    if #nativeTabs >= 2 then
        for i = #nativeTabs - 1, 1, -1 do
            local b1 = nativeTabs[i].GetBottom and nativeTabs[i]:GetBottom()
            local t2 = nativeTabs[i + 1].GetTop and nativeTabs[i + 1]:GetTop()
            if b1 and t2 then
                local measured = t2 - b1
                if measured <= 2 and measured >= minAllowed then
                    return math.min(0, measured)
                end
            end
        end
    end
    return fallbackGap or -2
end

local SIDE_TAB_STRATA_RANK = {
    BACKGROUND = 1,
    LOW = 2,
    MEDIUM = 3,
    HIGH = 4,
}

local function ResolveSideTabStrata(parentFrame, nativeTabs)
    local best = "MEDIUM"
    local bestRank = 0
    local function Consider(obj)
        if not obj or not obj.GetFrameStrata then return end
        local ok, s = pcall(obj.GetFrameStrata, obj)
        if ok and type(s) == "string" then
            local r = SIDE_TAB_STRATA_RANK[s]
            if r and r > bestRank then
                bestRank = r
                best = s
            end
        end
    end
    Consider(parentFrame)
    if type(nativeTabs) == "table" then
        for _, nt in ipairs(nativeTabs) do
            Consider(nt)
        end
    end
    return best
end

local function IsAddonSideTabFrame(obj, excludeTab)
    if not obj then return false end
    if obj == excludeTab
        or obj == LFGFrameTab.sideTab
        or obj == LFGFrameTab.socialTab
        or obj == LFGFrameTab.guildTab
        or obj == LFGFrameTab.charTab
        or obj == LFGFrameTab.mapSideTab
    then
        return true
    end
    local name = obj.GetName and obj:GetName() or ""
    if name ~= "" and name:find("SocialCentral", 1, true) and name:find("SideTab", 1, true) then
        return true
    end
    return false
end

local function ComputeSideTabTargetLevel(parentFrame, tab, nativeTabs, minBaseLevel)
    local maxOtherLvl = (parentFrame and parentFrame.GetFrameLevel and parentFrame:GetFrameLevel()) or 1
    local function ConsiderLevel(lvl)
        if type(lvl) == "number" and lvl > maxOtherLvl then
            maxOtherLvl = lvl
        end
    end
    if parentFrame then
        for _, chromePart in pairs({
            parentFrame.NineSlice,
            parentFrame.BorderFrame,
            parentFrame.TitleContainer,
            parentFrame.PortraitContainer,
            parentFrame.PortraitOverlay,
        }) do
            if chromePart and IsSafeUiObj(chromePart) then
                ConsiderLevel(MaxHierarchyLevel(chromePart, 2))
            end
        end
        if type(nativeTabs) == "table" then
            for _, nt in ipairs(nativeTabs) do
                if nt and not IsAddonSideTabFrame(nt, tab) and IsSafeUiObj(nt) then
                    ConsiderLevel(MaxHierarchyLevel(nt, 3))
                end
            end
        end
        local pRight = parentFrame.GetRight and parentFrame:GetRight() or nil
        if parentFrame.GetChildren then
            ForEachChildNode(parentFrame, function(child)
                if child and not IsAddonSideTabFrame(child, tab) and IsSafeUiObj(child) and (not child.IsShown or child:IsShown()) then
                    local cLeft = child.GetLeft and child:GetLeft()
                    if pRight and cLeft and cLeft >= (pRight - 42) then
                        ConsiderLevel(MaxHierarchyLevel(child, 3))
                    elseif child.GetFrameLevel then
                        ConsiderLevel(child:GetFrameLevel() or 0)
                    end
                end
            end)
        end
    end
    return math.min(9500, math.max(minBaseLevel or 600, maxOtherLvl + 35))
end

local function SyncRightSideTabHitboxAndLayer(parentFrame, tab, nativeTabs, minBaseLevel)
    if not parentFrame or not tab then return end
    local lastNative = type(nativeTabs) == "table" and nativeTabs[#nativeTabs] or nil
    local w, h = tab:GetWidth() or 55, tab:GetHeight() or 60
    if lastNative and lastNative.GetSize then
        local tw, th = lastNative:GetSize()
        if tw and tw >= 24 and tw <= 84 and th and th >= 24 and th <= 96 then
            w, h = tw, th
        end
    end
    if tab._useCommonSideTab and tab.bgTex and tab.bgTex.GetSize then
        local bgW, bgH = tab.bgTex:GetSize()
        if bgW and bgW > w and bgW <= 84 then w = bgW end
        if bgH and bgH > h and bgH <= 96 then h = bgH end
    end
    if w >= 24 and h >= 24 then
        local rw = math.floor(w + 0.5)
        local rh = math.floor(h + 0.5)
        if math.abs((tab:GetWidth() or 0) - rw) >= 1 or math.abs((tab:GetHeight() or 0) - rh) >= 1 then
            tab:SetSize(rw, rh)
        end
    end
    if tab.IsMouseEnabled and not tab:IsMouseEnabled() then
        tab:EnableMouse(true)
    elseif not tab._scMouseHitInit then
        tab._scMouseHitInit = true
        tab:EnableMouse(true)
    end
    if tab.SetEnabled and tab.IsEnabled and not tab:IsEnabled() then
        pcall(tab.SetEnabled, tab, true)
    end
    if tab.SetHitRectInsets and not tab._scHitRectInit then
        tab._scHitRectInit = true
        tab:SetHitRectInsets(0, 0, 0, 0)
    end
    local desiredStrata = ResolveSideTabStrata(parentFrame, nativeTabs)
    if tab.SetFrameStrata and tab.GetFrameStrata and tab:GetFrameStrata() ~= desiredStrata then
        pcall(tab.SetFrameStrata, tab, desiredStrata)
    end
    if tab.SetFrameLevel then
        local desiredLvl = ComputeSideTabTargetLevel(parentFrame, tab, nativeTabs, minBaseLevel)
        if (tab:GetFrameLevel() or 0) ~= desiredLvl then
            pcall(tab.SetFrameLevel, tab, desiredLvl)
        end
    end
    if tab.scUnreadBadge then
        if tab.scUnreadBadge.EnableMouse and (not tab.scUnreadBadge.IsMouseEnabled or tab.scUnreadBadge:IsMouseEnabled()) then
            tab.scUnreadBadge:EnableMouse(false)
        end
        if tab.scUnreadBadge.SetFrameLevel then
            local badgeLvl = math.min(9600, (tab:GetFrameLevel() or 600) + 6)
            if (tab.scUnreadBadge:GetFrameLevel() or 0) ~= badgeLvl then
                tab.scUnreadBadge:SetFrameLevel(badgeLvl)
            end
        end
    end
end

local function DiscoverNativeSideTabs(parentFrame)
    return DiscoverRightSideTabs(parentFrame, LFGFrameTab.sideTab, { "ListingTab", "BrowsingTab", "WhoListingTab" })
end

local function IsAnyNativeSubFrameShown()
    for _, sub in ipairs(GetNativeLfgSubFrames()) do
        if sub and sub.IsShown and sub:IsShown() then
            return true
        end
    end
    return false
end

local NATIVE_TAB_SELECTED_FIELDS = {
    "CheckedTexture",
    "SelectedTexture",
    "ActiveTexture",
    "SelectionTexture",
    "SelectedOverlay",
    "ActiveOverlay",
    "Selected",
    "TabSelected",
    "BorderSelected",
    "SelectedGlow",
    "HighlightSelected",
    "Check",
}

-- Dim only selection/checked textures visually (never logical SetChecked(false)) so 2nd-press shortcut toggles close Blizzard windows cleanly.
local function DimNativeTabSelectionVisual(nt, shouldDim)
    if not nt or not IsSafeUiObj(nt) then return end
    if not shouldDim then
        if type(nt._scDimmedTexAlphas) == "table" then
            for tex, origAlpha in pairs(nt._scDimmedTexAlphas) do
                if tex and IsSafeUiObj(tex) and tex.SetAlpha then
                    pcall(tex.SetAlpha, tex, origAlpha or 1)
                end
                nt._scDimmedTexAlphas[tex] = nil
            end
        end
        nt._scWasDisabledByBlizz = nil
        ForEachChildNode(nt, function(sub)
            if IsSafeUiObj(sub) then
                sub._scWasDisabledByBlizz = nil
            end
        end)
        nt._scSelectionDimmed = nil
        return
    end

    if nt.IsEnabled and nt.SetEnabled then
        local okE, isEnabled = pcall(nt.IsEnabled, nt)
        if okE and not isEnabled then
            nt._scWasDisabledByBlizz = true
            pcall(nt.SetEnabled, nt, true)
        end
    end
    ForEachChildNode(nt, function(sub)
        if IsSafeUiObj(sub) and sub.IsEnabled and sub.SetEnabled then
            local okSE, subEn = pcall(sub.IsEnabled, sub)
            if okSE and not subEn then
                sub._scWasDisabledByBlizz = true
                pcall(sub.SetEnabled, sub, true)
            end
        end
    end)

    local neverDim = {
        [nt.Icon or false] = true,
        [nt.icon or false] = true,
        [nt.IconTexture or false] = true,
        [nt.Portrait or false] = true,
        [nt.NormalTexture or false] = true,
        [nt.PushedTexture or false] = true,
        [nt.HighlightTexture or false] = true,
        [nt.DisabledTexture or false] = true,
        [nt.Background or false] = true,
        [nt.Bg or false] = true,
        [nt.bgTex or false] = true,
    }
    for _, getterName in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        if nt[getterName] then
            local okG, tex = pcall(nt[getterName], nt)
            if okG and tex then
                neverDim[tex] = true
            end
        end
    end

    nt._scDimmedTexAlphas = nt._scDimmedTexAlphas or {}
    local saved = nt._scDimmedTexAlphas

    local function DimTex(tex, allowNeverDimBypass)
        if not tex or not IsSafeUiObj(tex) or not tex.SetAlpha then return end
        if not allowNeverDimBypass and neverDim[tex] then return end
        if tex.GetObjectType and tex:GetObjectType() ~= "Texture" then return end
        if not allowNeverDimBypass and tex.IsShown then
            local okS, shown = pcall(tex.IsShown, tex)
            if okS and not shown then return end
        end
        if saved[tex] == nil then
            local curA = 1
            if tex.GetAlpha then
                local okA, a = pcall(tex.GetAlpha, tex)
                if okA and type(a) == "number" then
                    curA = a
                end
            end
            if curA <= 0.01 then
                return
            end
            saved[tex] = curA
        end
        pcall(tex.SetAlpha, tex, 0)
    end

    if nt.GetCheckedTexture then
        local okC, checkedTex = pcall(nt.GetCheckedTexture, nt)
        if okC and checkedTex then
            DimTex(checkedTex, true)
        end
    end
    for _, field in ipairs(NATIVE_TAB_SELECTED_FIELDS) do
        if nt[field] then
            DimTex(nt[field], false)
        end
    end
    if nt.GetRegions then
        local function ScanNtRegions(...)
            local n = select("#", ...)
            for ri = 1, n do
                local reg = select(ri, ...)
                if reg and not neverDim[reg] and reg.GetObjectType and reg:GetObjectType() == "Texture" then
                    local matched = false
                    if reg.GetAtlas then
                        local okAt, atlas = pcall(reg.GetAtlas, reg)
                        if okAt and type(atlas) == "string" and atlas ~= "" then
                            local low = atlas:lower()
                            if not low:find("hover", 1, true)
                                and not low:find("mask", 1, true)
                                and not low:find("inactive", 1, true)
                                and not low:find("deselect", 1, true)
                                and (low:find("selected", 1, true) or low:find("checked", 1, true) or low:find("active", 1, true))
                            then
                                matched = true
                            end
                        end
                    end
                    if not matched and reg.GetTexture then
                        local okTx, texPath = pcall(reg.GetTexture, reg)
                        if okTx and type(texPath) == "string" and texPath ~= "" then
                            local low = texPath:lower()
                            if not low:find("hover", 1, true)
                                and not low:find("mask", 1, true)
                                and not low:find("inactive", 1, true)
                                and (low:find("checkbuttonhilight", 1, true) or low:find("selected", 1, true) or low:find("active", 1, true))
                            then
                                matched = true
                            end
                        end
                    end
                    if matched then
                        DimTex(reg, false)
                    end
                end
            end
        end
        ScanNtRegions(nt:GetRegions())
    end
    nt._scSelectionDimmed = true
end

local function SyncHostNativeTabs(parentFrame, scTab, isEmbeddedActive, namedKeys)
    if not parentFrame then return end
    if IsCombatLocked() then
        return
    end
    if isEmbeddedActive then
        local nativeTabs = DiscoverRightSideTabs(parentFrame, scTab, namedKeys)
        parentFrame._scDimmedNativeTabs = parentFrame._scDimmedNativeTabs or {}
        for _, nt in ipairs(nativeTabs) do
            if IsSafeUiObj(nt) then
                DimNativeTabSelectionVisual(nt, true)
                parentFrame._scDimmedNativeTabs[nt] = true
            end
        end
    else
        if type(parentFrame._scDimmedNativeTabs) == "table" and next(parentFrame._scDimmedNativeTabs) ~= nil then
            for nt in pairs(parentFrame._scDimmedNativeTabs) do
                if IsSafeUiObj(nt) then
                    DimNativeTabSelectionVisual(nt, false)
                end
                parentFrame._scDimmedNativeTabs[nt] = nil
            end
        end
    end
end

local function EnsureClickedNativeTabRemainsChecked(parentFrame, clickedTab, excludeScTab, namedKeys)
    if IsCombatLocked() then
        return
    end
    if not (clickedTab and IsSafeUiObj(clickedTab) and clickedTab.GetChecked and clickedTab.SetChecked) then
        return
    end
    local okC, isChecked = pcall(clickedTab.GetChecked, clickedTab)
    if not okC or isChecked then
        return
    end
    local anyOtherChecked = false
    for _, nt in ipairs(DiscoverRightSideTabs(parentFrame, excludeScTab, namedKeys)) do
        if nt ~= clickedTab and IsSafeUiObj(nt) and nt.GetChecked then
            local okO, otherChecked = pcall(nt.GetChecked, nt)
            if okO and otherChecked then
                anyOtherChecked = true
                break
            end
        end
    end
    if not anyOtherChecked then
        pcall(clickedTab.SetChecked, clickedTab, true)
    end
end

local function HookNativeHostTab(parentFrame, nt, excludeScTab, namedKeys, isLfgHost)
    if not parentFrame or not nt then
        return
    end
    local function HookOne(ctrl)
        if not ctrl or ctrl == excludeScTab or not IsSafeUiObj(ctrl) or ctrl._scNativeHostHooked then
            return
        end
        ctrl._scNativeHostHooked = true
        if ctrl.HasScript and ctrl:HasScript("OnMouseDown") then
            ctrl:HookScript("OnMouseDown", function(_, mouseBtn)
                if mouseBtn and mouseBtn ~= "LeftButton" then
                    return
                end
                LFGFrameTab:MarkHostUserNativeTabClick(parentFrame)
                parentFrame._scLastNativeTab = nt
                if parentFrame == _G.CharacterFrame and ns.UI and ns.UI.ReleaseAlphaHiddenCharacterSubframesForTabClick then
                    ns.UI:ReleaseAlphaHiddenCharacterSubframesForTabClick()
                end
                if isLfgHost and LFGFrameTab.active then
                    LFGFrameTab:HideSubPanel(false)
                end
                if ns.UI and ns.UI.CloseEmbeddedIfHost then
                    ns.UI:CloseEmbeddedIfHost(parentFrame)
                end
                SyncHostNativeTabs(parentFrame, excludeScTab, false, namedKeys)
            end)
        end
        if ctrl.HasScript and ctrl:HasScript("OnClick") then
            ctrl:HookScript("OnClick", function(clickedTab)
                LFGFrameTab:MarkHostUserNativeTabClick(parentFrame)
                parentFrame._scLastNativeTab = nt
                if isLfgHost and LFGFrameTab.active then
                    LFGFrameTab:HideSubPanel(false)
                    local seq = LFGFrameTab._transitionSeq
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0, function()
                            if LFGFrameTab._transitionSeq == seq and not LFGFrameTab.active and _G.LFGParentFrame and _G.LFGParentFrame:IsShown() and not IsAnyNativeSubFrameShown() then
                                LFGFrameTab:HideSubPanel(true)
                            end
                        end)
                    end
                end
                if ns.UI and ns.UI.CloseEmbeddedIfHost then
                    ns.UI:CloseEmbeddedIfHost(parentFrame)
                end
                if not (isLfgHost and LFGFrameTab.active) and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parentFrame)) then
                    EnsureClickedNativeTabRemainsChecked(parentFrame, clickedTab, excludeScTab, namedKeys)
                end
            end)
        end
        if ctrl.HasScript and ctrl:HasScript("OnMouseUp") then
            ctrl:HookScript("OnMouseUp", function(clickedTab, mouseBtn)
                if mouseBtn and mouseBtn ~= "LeftButton" then
                    return
                end
                if isLfgHost and LFGFrameTab.active and IsAnyNativeSubFrameShown() then
                    LFGFrameTab:HideSubPanel(false)
                end
                if ns.UI and ns.UI.CloseEmbeddedIfHost then
                    ns.UI:CloseEmbeddedIfHost(parentFrame)
                end
                if not (isLfgHost and LFGFrameTab.active) and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parentFrame)) then
                    EnsureClickedNativeTabRemainsChecked(parentFrame, clickedTab, excludeScTab, namedKeys)
                end
            end)
        end
    end

    HookOne(nt)
    ForEachChildNode(nt, function(sub)
        if sub ~= excludeScTab and sub.HasScript and (sub:HasScript("OnClick") or sub:HasScript("OnMouseDown") or sub:HasScript("OnMouseUp")) then
            HookOne(sub)
        end
    end)
end

local function SetNativeTabsCheckedFalse()
    local parentFrame = _G.LFGParentFrame
    if not parentFrame then return end
    SyncHostNativeTabs(parentFrame, LFGFrameTab.sideTab, true, { "ListingTab", "BrowsingTab", "WhoListingTab" })
end

local function ElevateTree(root, targetLevel, depth)
    if not root or (depth or 0) <= 0 or not IsSafeUiObj(root) then return end
    local capped = math.min(9600, targetLevel or 1)
    if root.SetFrameLevel and root.GetFrameLevel then
        local cur = root:GetFrameLevel() or 1
        if cur < capped then
            pcall(root.SetFrameLevel, root, capped)
        end
    end
    local nextDepth = (depth or 1) - 1
    if nextDepth > 0 and root.GetChildren then
        ForEachChildNode(root, function(child)
            ElevateTree(child, capped + 1, nextDepth)
        end)
    end
end

local function CollectLfgCloseButtonCandidates(parent)
    local found = {}
    local seen = {}
    local function Add(btn)
        if btn and not seen[btn] then
            seen[btn] = true
            found[#found + 1] = btn
        end
    end
    Add(parent.CloseButton)
    if parent.TitleContainer then
        Add(parent.TitleContainer.CloseButton)
    end
    Add(_G.LFGParentFrameCloseButton)
    Add(_G.LFGParentFrameTitleContainerCloseButton)

    local hRight = parent.GetRight and parent:GetRight() or nil
    local hTop = parent.GetTop and parent:GetTop() or nil
    local function ScanForClose(node, depth)
        if not node or (depth or 0) <= 0 or not node.GetChildren then return end
        ForEachChildNode(node, function(ch)
            if ch ~= LFGFrameTab.subPanel and ch ~= _G.SocialCentralLFGSubPanel then
                local isForb = false
                if ch.IsForbidden then
                    local okF, fVal = pcall(ch.IsForbidden, ch)
                    isForb = (not okF) or (fVal == true)
                end
                if not isForb then
                    local cName = ch.GetName and ch:GetName() or ""
                    local oType = ch.GetObjectType and ch:GetObjectType() or ""
                    if oType == "Button" then
                        if cName:find("Close") then
                            Add(ch)
                        elseif hRight and hTop and ch.GetRight and ch.GetTop and ch.GetWidth and ch.GetHeight then
                            local cr, ct = ch:GetRight(), ch:GetTop()
                            local cw, chH = ch:GetWidth() or 0, ch:GetHeight() or 0
                            if cr and ct and cr >= (hRight - 42) and ct >= (hTop - 42) and cw > 10 and cw <= 44 and chH > 10 and chH <= 44 then
                                Add(ch)
                            end
                        end
                    end
                    ScanForClose(ch, depth - 1)
                end
            end
        end)
    end
    ScanForClose(parent, 3)
    return found
end

local function DisableFrameMouseTree(root, depth)
    if not root or (depth or 0) <= 0 then return end
    if root.EnableMouse then
        pcall(root.EnableMouse, root, false)
    end
    if root.EnableMouseWheel then
        pcall(root.EnableMouseWheel, root, false)
    end
    if (depth or 0) > 1 and root.GetChildren then
        ForEachChildNode(root, function(ch)
            DisableFrameMouseTree(ch, depth - 1)
        end)
    end
end

local function SyncSubPanelTemplateChrome(panel, useLfgHost)
    if not panel then return end
    local pName = panel.GetName and panel:GetName() or nil
    for _, dup in pairs({
        panel.PortraitContainer,
        panel.PortraitOverlay,
        panel.TitleContainer,
        panel.CloseButton,
        pName and _G[pName .. "PortraitContainer"] or nil,
        pName and _G[pName .. "PortraitFrame"] or nil,
        pName and _G[pName .. "Portrait"] or nil,
        pName and _G[pName .. "TitleContainer"] or nil,
        pName and _G[pName .. "TitleText"] or nil,
    }) do
        if dup and dup.Hide then
            pcall(dup.Hide, dup)
        end
    end

    for _, chromePart in pairs({
        panel.NineSlice,
        panel.Bg,
        panel.TopTileStreaks,
        panel.TitleBg,
    }) do
        if chromePart then
            if useLfgHost then
                if chromePart.Show then
                    pcall(chromePart.Show, chromePart)
                end
                if chromePart == panel.NineSlice then
                    DisableFrameMouseTree(chromePart, 3)
                end
            elseif chromePart.Hide then
                pcall(chromePart.Hide, chromePart)
            end
        end
    end
end

local function ElevateLfgParentControls()
    local parent = _G.LFGParentFrame
    local panel = LFGFrameTab.subPanel
    if not parent or not panel then return end
    if not (LFGFrameTab.active and panel:GetParent() == parent) then return end
    local minControlLevel = math.min(9200, math.max(
        MaxHierarchyLevel(panel, 4) + 20,
        (panel:GetFrameLevel() or 6) + 30
    ))
    local chromeFrames = {
        parent.NineSlice,
        parent.BorderFrame,
        parent.TitleContainer,
        parent.PortraitContainer,
        parent.PortraitOverlay,
        _G.LFGParentFramePortraitFrame,
    }
    for _, f in pairs(chromeFrames) do
        if f then
            local targetL = (f == parent.NineSlice or f == parent.BorderFrame) and (minControlLevel + 2) or (minControlLevel + 8)
            ElevateTree(f, targetL, 4)
        end
    end
    for _, closeBtn in ipairs(CollectLfgCloseButtonCandidates(parent)) do
        ElevateTree(closeBtn, minControlLevel + 28, 2)
        if closeBtn.IsProtected then
            local okP, prot = pcall(closeBtn.IsProtected, closeBtn)
            if okP and not prot and closeBtn.Show then
                pcall(closeBtn.Show, closeBtn)
            end
        end
    end
    for _, tab in ipairs(DiscoverNativeSideTabs(parent)) do
        ElevateTree(tab, minControlLevel + 10, 2)
    end
    if LFGFrameTab.sideTab then
        ElevateTree(LFGFrameTab.sideTab, minControlLevel + 35, 2)
        if LFGFrameTab.sideTab.SetHitRectInsets then
            LFGFrameTab.sideTab:SetHitRectInsets(0, 0, 0, 0)
        end
    end
end

function LFGFrameTab:UpdateTabSelectionVisual()
    UpdateSideTabVisual(self.sideTab, self.active == true)
end

local lfgArtCache = nil

local function ApplyTexSpec(tex, spec, fallbackAtlas, fallbackTex, l, r, t, b)
    if not tex then return end
    if spec and spec.atlas and HasAtlas(spec.atlas) then
        tex:SetAtlas(spec.atlas, false)
        tex:SetTexCoord(0, 1, 0, 1)
        return true
    elseif spec and spec.texture then
        tex:SetTexture(spec.texture)
        if spec.texCoord then
            tex:SetTexCoord(unpack(spec.texCoord))
        else
            tex:SetTexCoord(0, 1, 0, 1)
        end
        return true
    elseif fallbackAtlas and HasAtlas(fallbackAtlas) then
        tex:SetAtlas(fallbackAtlas, false)
        tex:SetTexCoord(0, 1, 0, 1)
        return true
    elseif fallbackTex then
        tex:SetTexture(fallbackTex)
        tex:SetTexCoord(l or 0, r or 1, t or 0, b or 1)
        return true
    end
    return false
end

local lfgLastArtHarvestAt = 0

local function HarvestLfgListingArt(forceRefresh)
    if lfgArtCache and next(lfgArtCache.banners) ~= nil then
        if not forceRefresh or next(lfgArtCache.roles) ~= nil then
            return lfgArtCache
        end
    end
    local nowClock = GetTime and GetTime() or 0
    if lfgArtCache and next(lfgArtCache.roles) ~= nil and lfgLastArtHarvestAt > 0 and (nowClock - lfgLastArtHarvestAt) < 15.0 then
        return lfgArtCache
    end
    lfgLastArtHarvestAt = nowClock
    local cache = lfgArtCache or { roles = {}, banners = {} }
    if forceRefresh and next(cache.banners) == nil then
        cache.banners = {}
    end
    lfgArtCache = cache

    local listing = _G.LFGListingFrame
    if not listing or not listing.GetChildren then
        return cache
    end

    local function isNonForbiddenUiObj(obj)
        if not obj then return false end
        if obj.IsForbidden then
            local okF, forb = pcall(obj.IsForbidden, obj)
            if not okF or forb then return false end
        end
        return true
    end

    local function captureTexture(region)
        if not isNonForbiddenUiObj(region) or not region.GetObjectType or region:GetObjectType() ~= "Texture" then
            return nil
        end
        local okAtlas, atlas = pcall(region.GetAtlas, region)
        if okAtlas and type(atlas) == "string" and atlas ~= "" and HasAtlas(atlas) then
            return { atlas = atlas }
        end
        local okTex, texPath = pcall(region.GetTexture, region)
        if okTex and texPath and texPath ~= "" then
            local okCoords, coords = pcall(function() return { region:GetTexCoord() } end)
            return {
                texture = texPath,
                texCoord = (okCoords and coords and #coords >= 4) and coords or nil,
            }
        end
        return nil
    end

    local function classifyBannerText(textStr)
        if textStr:find("masmor") or textStr:find("dungeon") or textStr:find("mazmor") then
            return "DUNGEONS"
        elseif textStr:find("raid") or textStr:find("raide") or textStr:find("banda") then
            return "RAIDS"
        elseif textStr:find("miss") or textStr:find("quest") or textStr:find("misi") then
            return "QUESTS"
        elseif textStr:find("campo") or textStr:find("battle") or textStr:find("pvp") then
            return "PVP"
        elseif textStr:find("person") or textStr:find("custom") then
            return "CUSTOM"
        end
        return nil
    end

    local function scanContainer(root, depth)
        if not isNonForbiddenUiObj(root) or (depth or 0) <= 0 or not root.GetChildren then return end
        local function visitChild(child)
            if isNonForbiddenUiObj(child) then
            local objType = child.GetObjectType and child:GetObjectType()
            local w = (child.GetWidth and child:GetWidth()) or 0
            local h = (child.GetHeight and child:GetHeight()) or 0

            -- Discover explicit Role circle textures cleanly (Forever uses Button or CheckButton)
            if (objType == "Button" or objType == "CheckButton") and w >= 32 and w <= 96 and h >= 32 and h <= 96 then
                local childName = (child.GetName and child:GetName()) or ""
                local lowName = childName:lower()
                local roleKey = nil
                if lowName:find("tank") or child == (root.TankButton) or child == (listing.TankButton) then
                    roleKey = "TANK"
                elseif lowName:find("heal") or child == (root.HealerButton) or child == (listing.HealerButton) then
                    roleKey = "HEALER"
                elseif lowName:find("dps") or lowName:find("damage") or child == (root.DPSButton) or child == (listing.DPSButton) then
                    roleKey = "DPS"
                elseif lowName:find("guide") or lowName:find("newplayer") or child == (root.NewPlayerFriendlyButton) or child == (root.GuideButton) or child == (listing.NewPlayerFriendlyButton) then
                    roleKey = "GUIDE"
                end
                    if roleKey and not cache.roles[roleKey] and child.GetRegions then
                        local info = {}
                        local function ScanRoleRegions(...)
                            local n = select("#", ...)
                            for ri = 1, n do
                                local reg = select(ri, ...)
                                local spec = captureTexture(reg)
                                if spec then
                                    local hint = ((spec.atlas or tostring(spec.texture or ""))):lower()
                                    if hint:find("murloc") or hint:find("newcomer") or hint:find("baby") then
                                        info.badge = spec
                                    elseif hint:find("background") or hint:find("swirl") or hint:find("glow") then
                                        info.swirl = info.swirl or spec
                                    elseif (hint:find("role") or hint:find("shield") or hint:find("sword") or hint:find("heal") or hint:find("flag") or hint:find("guide") or hint:find("newplayer"))
                                        and not hint:find("eye")
                                    then
                                        info.icon = info.icon or spec
                                    end
                                end
                            end
                        end
                        ScanRoleRegions(child:GetRegions())
                    for _, iconField in pairs({ child.Icon, child.RoleIcon, child.Texture }) do
                        if iconField then
                            local iconSpec = captureTexture(iconField)
                            if iconSpec then
                                local hint = ((iconSpec.atlas or tostring(iconSpec.texture or ""))):lower()
                                if not hint:find("eye") then
                                    info.icon = iconSpec
                                    break
                                end
                            end
                        end
                    end
                    if child.Background or child.Swirl then
                        info.swirl = captureTexture(child.Background or child.Swirl) or info.swirl
                    end
                    cache.roles[roleKey] = info
                end
            end

            -- Discover illustrated category banners inside CategorySelection / ScrollBox (including nested child frames)
            if (objType == "Button" or objType == "CheckButton" or (child.Label or child.Name or child.Text or child.Cover or child.Background)) and child.GetRegions then
                local textStr = ""
                for _, labelField in pairs({ child.Label, child.Name, child.Text, child.Title }) do
                    if labelField and labelField.GetText then
                        local okT, rawTxt = pcall(labelField.GetText, labelField)
                        local txt = okT and Safe.String(rawTxt) or nil
                        if txt and txt ~= "" then
                            textStr = textStr .. " " .. txt:lower()
                        end
                    end
                end
                local candidateTextures = {}
                local function collectRegions(frm, rDepth)
                    if not isNonForbiddenUiObj(frm) or (rDepth or 0) <= 0 then return end
                    if frm.GetRegions then
                        local function ScanFrmRegions(okR, ...)
                            if not okR then return end
                            local n = select("#", ...)
                            for ri = 1, n do
                                local reg = select(ri, ...)
                                if isNonForbiddenUiObj(reg) then
                                    if reg.GetObjectType and reg:GetObjectType() == "FontString" then
                                        local okT, rawTxt = pcall(reg.GetText, reg)
                                        local txt = okT and Safe.String(rawTxt) or nil
                                        if txt and txt ~= "" then
                                            textStr = textStr .. " " .. txt:lower()
                                        end
                                    else
                                        candidateTextures[#candidateTextures + 1] = reg
                                    end
                                end
                            end
                        end
                        ScanFrmRegions(pcall(frm.GetRegions, frm))
                    end
                    for _, texField in pairs({ frm.Background, frm.Cover, frm.Icon, frm.Texture, frm.Art, frm.Image, frm.Bg }) do
                        if texField then
                            candidateTextures[#candidateTextures + 1] = texField
                        end
                    end
                    if (rDepth or 0) > 1 and frm.GetChildren then
                        local nextDepth = rDepth - 1
                        local function ScanFrmKids(okSC, ...)
                            if not okSC then return end
                            local n = select("#", ...)
                            for ki = 1, n do
                                collectRegions(select(ki, ...), nextDepth)
                            end
                        end
                        ScanFrmKids(pcall(frm.GetChildren, frm))
                    end
                end
                collectRegions(child, 2)

                local catKey = classifyBannerText(textStr)
                if catKey then
                    local bestBg = nil
                    local bestScore = -1
                    for _, reg in ipairs(candidateTextures) do
                        local spec = captureTexture(reg)
                        if spec then
                            local hint = ((spec.atlas or tostring(spec.texture or ""))):lower()
                            local isNoise = hint:find("highlight")
                                or hint:find("hover")
                                or hint:find("check")
                                or hint:find("border")
                                or hint:find("nine")
                                or hint:find("arrow")
                                or hint:find("mask")
                                or hint:find("shadow")
                                or hint:find("common-button-list", 1, true)
                                or hint:find("white8x8", 1, true)
                                or hint:find("solid", 1, true)
                                or hint:find("backdrop", 1, true)
                                or hint:find("uipanel", 1, true)
                                or hint:find("scroll", 1, true)
                                or hint:find("thumb", 1, true)
                            if not isNoise then
                                local rw = (reg.GetWidth and reg:GetWidth()) or 0
                                local rh = (reg.GetHeight and reg:GetHeight()) or 0
                                local score = (rw * rh)
                                if hint:find("groupfinder-button", 1, true)
                                    or hint:find("groupfinder-background", 1, true)
                                    or hint:find("ui-lfg-background", 1, true)
                                    or hint:find("dungeon")
                                    or hint:find("quest")
                                    or hint:find("battle")
                                    or hint:find("pvp")
                                    or hint:find("custom")
                                    or hint:find("raid")
                                then
                                    score = score + 100000
                                end
                                if score > bestScore then
                                    bestScore = score
                                    bestBg = spec
                                end
                            end
                        end
                    end
                    if bestBg and not cache.banners[catKey] then
                        cache.banners[catKey] = bestBg
                    end
                end
            end

            scanContainer(child, (depth or 1) - 1)
            end
        end
        local function iterChildren(...)
            local n = select("#", ...)
            for i = 1, n do
                visitChild(select(i, ...))
            end
        end
        local function callIter()
            iterChildren(root:GetChildren())
        end
        pcall(callIter)
    end

    pcall(scanContainer, listing, 5)
    return cache
end

function LFGFrameTab:PushSoloRolesToOfficial()
    if IsCombatLocked() then return end
    if (Compat.IsInGroup and Compat.IsInGroup()) or not (C_LFGListRoles and C_LFGListRoles.SetRoles) then
        return
    end
    if self.HasAnySelectedRole and self:HasAnySelectedRole() then
        pcall(C_LFGListRoles.SetRoles, {
            tank = self.roles.TANK == true,
            healer = self.roles.HEALER == true,
            dps = self.roles.DPS == true,
        })
    end
end

function LFGFrameTab:ApplyRecommendedRoles(preserveGuide)
    local rec = (ns.Clan and ns.Clan.GetRecommendedRolesForCharacter) and ns.Clan:GetRecommendedRolesForCharacter() or nil
    if rec and type(rec.recommended) == "table" then
        self.roles.TANK = rec.recommended.TANK == true
        self.roles.HEALER = rec.recommended.HEALER == true
        self.roles.DPS = rec.recommended.DPS == true
        if not preserveGuide then
            self.roles.GUIDE = false
        end
        self._roleRecCache = rec
        self:PushSoloRolesToOfficial()
        return rec
    end
    local roleId = "DPS"
    if ns.Clan and ns.Clan.GetMySpecAndRole then
        local ok, detected = pcall(ns.Clan.GetMySpecAndRole, ns.Clan)
        if ok and (detected == "TANK" or detected == "HEALER" or detected == "DPS") then
            roleId = detected
        end
    end
    self.roles.TANK = (roleId == "TANK")
    self.roles.HEALER = (roleId == "HEALER")
    self.roles.DPS = (roleId == "DPS")
    if not preserveGuide then
        self.roles.GUIDE = false
    end
    self:PushSoloRolesToOfficial()
    return nil
end

local function ReadOfficialSoloRoles()
    if (Compat.IsInGroup and Compat.IsInGroup()) or not C_LFGListRoles then
        return nil
    end
    local fn = C_LFGListRoles.GetRoles or C_LFGListRoles.GetSavedRoles
    if not fn then return nil end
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
    else
        return nil
    end
    if isT or isH or isD then
        return { TANK = (isT == true), HEALER = (isH == true), DPS = (isD == true) }
    end
    return nil
end

function LFGFrameTab:SyncRolesFromOfficial()
    local offRoles = ReadOfficialSoloRoles()
    if not offRoles then
        return false
    end
    if self.roles.TANK == offRoles.TANK and self.roles.HEALER == offRoles.HEALER and self.roles.DPS == offRoles.DPS then
        return false
    end
    self.roles.TANK = offRoles.TANK
    self.roles.HEALER = offRoles.HEALER
    self.roles.DPS = offRoles.DPS
    return true
end

function LFGFrameTab:InitDefaultRoles()
    if self.rolesInitialized then return end
    self.rolesInitialized = true
    local offRoles = ReadOfficialSoloRoles()
    if offRoles then
        self.roles.TANK = offRoles.TANK
        self.roles.HEALER = offRoles.HEALER
        self.roles.DPS = offRoles.DPS
        self.roles.GUIDE = false
        return
    end
    self:ApplyRecommendedRoles(false)
end

function LFGFrameTab:HasAnySelectedRole()
    return self.roles.TANK == true or self.roles.HEALER == true or self.roles.DPS == true or self.roles.GUIDE == true
end

function LFGFrameTab:GetPrimaryListingRole()
    local r = self.roles
    local combatCount = (r.TANK and 1 or 0) + (r.HEALER and 1 or 0) + (r.DPS and 1 or 0)
    if combatCount == 1 then
        if r.TANK then return "TANK" end
        if r.HEALER then return "HEALER" end
        if r.DPS then return "DPS" end
    end
    return "ANY"
end

function LFGFrameTab:GetSelectedRolesNoteTag()
    local parts = {}
    local r = self.roles
    local combatCount = (r.TANK and 1 or 0) + (r.HEALER and 1 or 0) + (r.DPS and 1 or 0)
    if combatCount > 1 then
        if r.TANK then parts[#parts + 1] = L["Tank"] end
        if r.HEALER then parts[#parts + 1] = L["Healer"] end
        if r.DPS then parts[#parts + 1] = L["DPS"] end
    end
    if r.GUIDE then
        parts[#parts + 1] = L["Dungeon Guide"]
    end
    if #parts == 0 then
        return ""
    end
    return "[" .. table.concat(parts, "/") .. "]"
end

local function NormalizeActivityKey(text)
    return CanonicalBrowseActivityKey(text)
end

local function ResolveActivityDisplayName(act)
    if type(act) ~= "table" then return "" end
    return act.summaryLabel or act.directLabel or (act.labelKey and L[act.labelKey]) or ""
end

function LFGFrameTab:GetFilteredCategoryActivities(catId, showAll)
    local targetCat = catId or self.activeCategory or "DUNGEONS"
    local source = CURATED_ACTIVITIES[targetCat] or CURATED_ACTIVITIES.DUNGEONS
    local merged = {}
    local seenNorm = {}
    local offNormMap = {}

    if targetCat == "QUESTS" and ns.Clan and ns.Clan.GetActiveGroupQuests then
        local gQuests = ns.Clan:GetActiveGroupQuests()
        for i = 1, #gQuests do
            local q = gQuests[i]
            local grpTag = (q.suggestedGroup and q.suggestedGroup >= 2)
                and L["[Quest · Group %d]"]:format(q.suggestedGroup)
                or (q.tagName and q.tagName ~= "" and ("[" .. q.tagName .. "]") or L["[Group Quest]"])
            local zonePart = (q.zone and q.zone ~= "") and (" — " .. q.zone) or ""
            merged[#merged + 1] = {
                id = "qlog_" .. tostring((q.questID and q.questID > 0) and q.questID or i),
                directLabel = grpTag .. " " .. q.title .. zonePart,
                summaryLabel = q.title,
                minLvl = (q.level and q.level > 0) and q.level or 1,
                maxLvl = (q.level and q.level > 0) and q.level or 60,
                isQuestEntry = true,
                questTitle = q.title,
                suggestedGroup = q.suggestedGroup or 0,
                zone = q.zone or "",
            }
        end
    end

    if ns.Clan and ns.Clan.GetOfficialActivitiesForKind then
        local offList = ns.Clan:GetOfficialActivitiesForKind(targetCat)
        local seenOffId = {}
        for i = 1, #offList do
            local o = offList[i]
            local oid = o and o.officialId
            if oid and not seenOffId[oid] then
                seenOffId[oid] = true
                local nFull = NormalizeActivityKey(o.label)
                local nShort = NormalizeActivityKey(o.shortLabel)
                local baseKey = (nShort ~= "" and nShort) or nFull
                if baseKey ~= "" then
                    MarkSeenCanonicalActivity(seenNorm, baseKey)
                    offNormMap[baseKey] = oid
                end
                if nFull ~= "" then
                    MarkSeenCanonicalActivity(seenNorm, nFull)
                    offNormMap[nFull] = oid
                end
                local minL = o.minLvl or 1
                local maxL = o.maxLvl or 60
                if (minL <= 1 and maxL >= 60) and ns.Clan.ResolveActivityLevelRange then
                    local rMin, rMax = ns.Clan:ResolveActivityLevelRange(nil, o.label, targetCat)
                    if rMin and rMax then
                        minL, maxL = rMin, rMax
                    end
                end
                merged[#merged + 1] = {
                    id = "off_" .. tostring(oid),
                    officialId = oid,
                    directLabel = o.label,
                    summaryLabel = o.shortLabel or o.label,
                    engLabel = o.label,
                    minLvl = minL or 1,
                    maxLvl = maxL or 60,
                    isOfficialActivity = true,
                }
            end
        end
    end

    for i = 1, #source do
        local act = source[i]
        local locLabel = (act.labelKey and L[act.labelKey]) or ""
        local nLoc = NormalizeActivityKey(locLabel)
        local nEng = NormalizeActivityKey(act.labelKey or "")
        local matchedOfficial = seenNorm[nLoc] or seenNorm[nEng]
        if not matchedOfficial and nLoc ~= "" then
            for seenKey, _ in pairs(offNormMap) do
                if (nLoc ~= "" and seenKey == nLoc) or (nEng ~= "" and seenKey == nEng) then
                    matchedOfficial = true
                    break
                end
            end
        end
        if not matchedOfficial then
            MarkSeenCanonicalActivity(seenNorm, nLoc)
            MarkSeenCanonicalActivity(seenNorm, nEng)
            merged[#merged + 1] = act
        end
    end

    if showAll then
        return merged
    end

    local out = {}
    local lvl = ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player")) or 60
    if lvl <= 0 then lvl = 60 end
    for i = 1, #merged do
        local act = merged[i]
        if act.isQuestEntry then
            out[#out + 1] = act
        end
    end
    local baseCount = #out
    for i = 1, #merged do
        local act = merged[i]
        if not act.isQuestEntry and lvl >= (act.minLvl or 1) and lvl <= (act.maxLvl or 60) then
            out[#out + 1] = act
        end
    end
    if #out == baseCount and targetCat == "DUNGEONS" then
        -- Include upcoming entry dungeons (+4 levels, e.g. RFC/Hall of Thanes at Lv 12) before showing Lv 60 raids.
        for i = 1, #merged do
            local act = merged[i]
            if not act.isQuestEntry and (lvl + 4) >= (act.minLvl or 1) and lvl <= (act.maxLvl or 60) then
                out[#out + 1] = act
            end
        end
    end
    if #out == baseCount then
        return merged
    end
    return out
end

function LFGFrameTab:HasAnySelectedActivity()
    local items = self:GetFilteredCategoryActivities(self.activeCategory, self.showAllLevels)
    local count = 0
    for i = 1, #items do
        if self.selectedActivities[items[i].id] then
            count = count + 1
        end
    end
    if count > 0 then
        return true, count
    end
    for _, v in pairs(self.selectedActivities) do
        if v then
            count = count + 1
        end
    end
    return count > 0, count
end

function LFGFrameTab:CollectSelectedActivitiesMeta()
    local names = {}
    local officialIds = {}
    local seenIds = {}
    local selectedItems = {}
    local maxCap = (_G.Constants and _G.Constants.LFGConstsExposed and _G.Constants.LFGConstsExposed.GROUP_FINDER_MAX_ACTIVITY_CAPACITY) or 16

    local function PushAct(act)
        local disp = ResolveActivityDisplayName(act)
        if disp ~= "" then
            names[#names + 1] = disp
        end
        local oid = ns.Safe and ns.Safe.Number(act.officialId) or nil
        if oid and oid > 0 and not seenIds[oid] and #officialIds < maxCap then
            seenIds[oid] = true
            officialIds[#officialIds + 1] = oid
        end
        selectedItems[#selectedItems + 1] = {
            officialId = oid,
            label = disp,
            summaryLabel = act.summaryLabel,
            engLabel = act.engLabel or act.labelKey,
            zone = act.zone,
        }
    end

    local activeItems = self:GetFilteredCategoryActivities(self.activeCategory, true)
    for i = 1, #activeItems do
        local act = activeItems[i]
        if self.selectedActivities[act.id] then
            PushAct(act)
        end
    end
    if #names == 0 then
        for _, cat in ipairs(LISTING_CATEGORIES) do
            local list = CURATED_ACTIVITIES[cat.id] or {}
            for i = 1, #list do
                if self.selectedActivities[list[i].id] then
                    PushAct(list[i])
                end
            end
        end
    end
    return {
        names = names,
        officialIds = officialIds,
        selectedItems = selectedItems,
    }
end

function LFGFrameTab:GetSelectedActivitiesSummary()
    local meta = self:CollectSelectedActivitiesMeta()
    local names = meta.names
    if #names == 0 then
        return GetCategoryLabel(self.activeCategory or "DUNGEONS")
    end
    if #names <= 2 then
        local txt = table.concat(names, ", ")
        if #txt <= 72 then return txt end
    end
    local extra = #names - 1
    local head = names[1]
    if #head > 54 then
        head = head:sub(1, 51) .. "..."
    end
    if extra > 0 then
        return head .. " (+" .. tostring(extra) .. ")"
    end
    return head
end

function LFGFrameTab:GetSelfActiveListing()
    if not (ns.Clan and ns.Clan.GetClanLFGList) then
        return nil
    end
    local ok, items = pcall(ns.Clan.GetClanLFGList, ns.Clan, nil, false, "ALL")
    if ok and type(items) == "table" then
        for i = 1, #items do
            if items[i] and items[i].isSelf then
                return items[i]
            end
        end
    end
    return nil
end

function LFGFrameTab:HasSelfActiveListing()
    return self:GetSelfActiveListing() ~= nil
end

function LFGFrameTab:StartEditListing(item)
    local target = item or self:GetSelfActiveListing()
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    local activeEntry = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true and C_LFGList.GetActiveEntryInfo)
        and Safe.Call(C_LFGList.GetActiveEntryInfo)
        or nil

    if type(activeEntry) == "table" and ((not target) or target.isOfficial == true) then
        self:SwitchToOfficialListingTab(nil)
        return
    end

    if not target and type(activeEntry) ~= "table" then
        self.listingMode = inGroup and "LFM" or "LFG"
        self.viewMode = "categories"
        self:RefreshData()
        return
    end
    self.listingMode = (target and target.mode == "LFM") and "LFM" or (inGroup and "LFM" or "LFG")

    local syncedRolesFromOfficial = false
    local offRoles = ReadOfficialSoloRoles()
    if offRoles then
        self.roles.TANK = offRoles.TANK
        self.roles.HEALER = offRoles.HEALER
        self.roles.DPS = offRoles.DPS
        syncedRolesFromOfficial = true
    end
    if not syncedRolesFromOfficial then
        if target and type(target.soloRoles) == "table" and (target.soloRoles.TANK or target.soloRoles.HEALER or target.soloRoles.DPS) then
            self.roles.TANK = (target.soloRoles.TANK == true)
            self.roles.HEALER = (target.soloRoles.HEALER == true)
            self.roles.DPS = (target.soloRoles.DPS == true)
        elseif target and (target.role == "TANK" or target.role == "HEALER" or target.role == "DPS") then
            self.roles.TANK = (target.role == "TANK")
            self.roles.HEALER = (target.role == "HEALER")
            self.roles.DPS = (target.role == "DPS")
        else
            self:InitDefaultRoles()
        end
    end
    if type(activeEntry) == "table" and Safe.Value(activeEntry.newPlayerFriendly) ~= nil then
        self.roles.GUIDE = (Safe.Value(activeEntry.newPlayerFriendly) == true)
    elseif target and Safe.Value(target.newPlayerFriendly) ~= nil then
        self.roles.GUIDE = (Safe.Value(target.newPlayerFriendly) == true)
    end

    local officialIdSet = {}
    if target and type(target.activityIds) == "table" then
        for i = 1, #target.activityIds do
            local nid = Safe.Number(target.activityIds[i])
            if nid then officialIdSet[nid] = true end
        end
    end
    if type(activeEntry) == "table" and type(activeEntry.activityIDs) == "table" then
        for i = 1, #activeEntry.activityIDs do
            local nid = Safe.Number(activeEntry.activityIDs[i])
            if nid then officialIdSet[nid] = true end
        end
    end

    local catId = target and target.categoryKind
    local actHay = ((target and (target.activityAllNames or target.activity) or "") .. " " .. (target and target.note or "")):lower()
    if (not catId or catId == "ALL" or not CURATED_ACTIVITIES[catId]) and next(officialIdSet) ~= nil then
        local firstAid = next(officialIdSet)
        if firstAid then
            for _, cat in ipairs(LISTING_CATEGORIES) do
                if ns.Clan and ns.Clan.GetOfficialActivitiesForKind then
                    local offCat = ns.Clan:GetOfficialActivitiesForKind(cat.id)
                    for i = 1, #offCat do
                        if offCat[i].officialId == firstAid then
                            catId = cat.id
                            break
                        end
                    end
                end
                if catId then break end
            end
        end
    end
    if not catId or catId == "ALL" or not CURATED_ACTIVITIES[catId] then
        if target and target.isDungeon then
            catId = "DUNGEONS"
        else
            catId = nil
            for _, cat in ipairs(LISTING_CATEGORIES) do
                for _, act in ipairs(CURATED_ACTIVITIES[cat.id] or {}) do
                    local lbl = act.labelKey and L[act.labelKey] and L[act.labelKey]:lower()
                    local eng = act.labelKey and act.labelKey:lower() or ""
                    if (lbl and actHay:find(lbl, 1, true)) or (eng ~= "" and actHay:find(eng, 1, true)) then
                        catId = cat.id
                        break
                    end
                end
                if catId then break end
            end
            catId = catId or "DUNGEONS"
        end
    end
    self.activeCategory = catId
    wipe(self.selectedActivities)
    local allItems = self:GetFilteredCategoryActivities(catId, true)
    local matchedAny = false
    if next(officialIdSet) ~= nil then
        for i = 1, #allItems do
            local act = allItems[i]
            if act.officialId and officialIdSet[act.officialId] then
                self.selectedActivities[act.id] = true
                matchedAny = true
            end
        end
    end
    if not matchedAny then
        for i = 1, #allItems do
            local act = allItems[i]
            local lbl = ResolveActivityDisplayName(act):lower()
            local eng = (act.engLabel or act.labelKey or ""):lower()
            if (lbl ~= "" and actHay:find(lbl, 1, true)) or (eng ~= "" and actHay:find(eng, 1, true)) then
                self.selectedActivities[act.id] = true
                matchedAny = true
            end
        end
    end
    if not matchedAny and allItems[1] and target and target.sourceType == "TAG" then
        self.selectedActivities[allItems[1].id] = true
    end

    local rawNote = (target and target.note) or (type(activeEntry) == "table" and Safe.String(activeEntry.comment)) or ""
    if rawNote == "" and target and target.sourceType == "TAG" and target.activity and target.activity ~= L["LFG (Looking for Group)"] then
        rawNote = target.activity
    end
    self.commentText = rawNote
    if self.controls and self.controls.commentBox and self.controls.commentBox.SetText then
        self.controls.commentBox:SetText(rawNote)
    end
    self._editingListing = true
    self.viewMode = "activities"
    self:RefreshData()
end

function LFGFrameTab:UpdateRoleControls()
    local c = self.controls
    if not (c and c.roleButtons) then return end
    local rec = (ns.Clan and ns.Clan.GetRecommendedRolesForCharacter) and ns.Clan:GetRecommendedRolesForCharacter() or self._roleRecCache
    self._roleRecCache = rec
    for _, rb in ipairs(c.roleButtons) do
        local active = self.roles[rb.roleId] == true
        local capable = (rb.roleId == "GUIDE") or (not rec) or (not rec.capable) or (rec.capable[rb.roleId] == true)
        if rb.check then
            rb.check:SetChecked(active)
        end
        if rb.swirl then
            rb.swirl:SetAlpha(active and 1.0 or (capable and 0.25 or 0.08))
        end
        if rb.ringGlow then
            rb.ringGlow:SetShown(active)
        end
        if rb.icon then
            rb.icon:SetDesaturated((not active) and (not capable))
            local tc = rb.iconTint
            local inactiveAlpha = capable and 0.90 or 0.38
            if tc then
                rb.icon:SetVertexColor(tc[1], tc[2], tc[3], active and 1.0 or inactiveAlpha)
            else
                rb.icon:SetVertexColor(1.0, 1.0, 1.0, active and 1.0 or inactiveAlpha)
            end
        end
    end
    local partyInfo = (ns.LFG and ns.LFG.GetPartyMissingRolesSummary) and ns.LFG:GetPartyMissingRolesSummary() or nil
    local inOpenParty = (partyInfo ~= nil and partyInfo.inParty == true)
    if c.roleSuggestLbl then
        if inOpenParty then
            local pTxt = "|cff45d472" .. L["Party %d/5"]:format(partyInfo.total) .. ":|r |cffffd24d" .. L["Need: %s"]:format(partyInfo.shortLabel) .. "|r"
            c.roleSuggestLbl:SetText(pTxt)
            if c.roleSuggestBar then
                c.roleSuggestBar._fullSuggestText = pTxt
            end
        elseif rec then
            local fullTxt = "|cff3fb950" .. L["Suggested for %s"]:format(rec.whoDesc or "") .. ":|r |cffffd24d" .. (rec.rolesLabel or L["DPS"]) .. "|r"
            local isNarrow = c.roleSuggestBar and (c.roleSuggestBar:GetWidth() or 280) < 310
            local dispTxt = isNarrow and ("|cff3fb950" .. L["Suggested"] .. ":|r |cffffd24d" .. (rec.rolesLabel or L["DPS"]) .. "|r") or fullTxt
            c.roleSuggestLbl:SetText(dispTxt)
            if c.roleSuggestBar then
                c.roleSuggestBar._fullSuggestText = fullTxt
            end
        end
    end
    if c.autoRoleBtn then
        c.autoRoleBtn._scPartyRecruitMode = inOpenParty
        c.autoRoleBtn:SetText(inOpenParty and L["Recruit"] or L["Auto-Select"])
        AutoFitNativeButton(c.autoRoleBtn, 74, 12, 128)
        StyleNativeButton(c.autoRoleBtn, inOpenParty)
    end
end

function LFGFrameTab:OpenBrowseView(skipActiveSync)
    self:ResetStableBrowseOrder()
    self:LoadSavedBrowseFilters(false)
    if skipActiveSync then
        self._skipNextActiveSync = true
    else
        self:SyncBrowseFilterToActiveListing(false)
    end
    self._hasSearchedThisSession = true
    self.viewMode = "browse"
    self:TriggerOfficialBrowseSearch(skipActiveSync == true)
    self:RefreshData(false)
end

function LFGFrameTab:ResetAllBrowseFiltersAndSearch()
    self:ResetStableBrowseOrder()
    self.sourceFilter = "ALL"
    self.categoryFilter = "ALL"
    self.roleFilter = "ALL"
    self.suitableLevelOnly = false
    self.query = ""
    self.browseActivityFilter = {}
    if self.controls and self.controls.searchBox and self.controls.searchBox.SetText then
        self.controls.searchBox:SetText("")
    end
    if ns.LFG and ns.LFG.ResetAdvancedFilters then
        ns.LFG:ResetAdvancedFilters()
    end
    self:SaveBrowseFilters()
    self._hasSearchedThisSession = true
    self:TriggerOfficialBrowseSearch(true)
    self:RefreshData(false)
end

local function FormatLeaderOnlyMessage(leaderName)
    if leaderName and leaderName ~= "" then
        return L["Only the party leader (%s) can list or broadcast this group."]:format(leaderName)
    end
    return L["Only the party leader can list or broadcast this group."]
end

local function UpdateLeaderRestrictionTexts(c)
    if not c then return end
    local leaderName = Compat.GetGroupLeaderName and Compat.GetGroupLeaderName()
    if c.leaderNoticeBody then
        if leaderName and leaderName ~= "" then
            c.leaderNoticeBody:SetText(L["You are currently in a party led by %s. By Blizzard rules, only the party leader can create, edit, or advertise group listings and invite members.\n\nWhat you can do right now:\n• Click 'Browse Groups' below to view active Guild, Allies & Friends groups (read-only and whisper).\n• Ask the leader to broadcast the group or promote you, or leave the party to list solo."]:format(leaderName))
        else
            c.leaderNoticeBody:SetText(L["You are currently in a party and another player is the leader. By Blizzard rules, only the group leader can create, edit, or advertise group listings and invite members.\n\nWhat you can do right now:\n• Click 'Browse Groups' below to view active Guild, Allies & Friends groups (read-only and whisper).\n• Ask the leader to broadcast the group or promote you, or leave the party to list solo."])
        end
    end
    if c.leaderBrowseLabel then
        if leaderName and leaderName ~= "" then
            c.leaderBrowseLabel:SetText(L["Browse only (Leader: %s)"]:format(leaderName))
        else
            c.leaderBrowseLabel:SetText(L["Browse only — leader manages group"])
        end
    end
end

local function ApplySubPanelChromeLayout(c, useLfgHost, topOffset, hdrHeight)
    if not (c and c.artFrame) then return end
    local p = Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    local pKey = (p and p.key) or "blizzard"
    local chromeSig = pKey .. ":" .. (useLfgHost and "H:" or "S:") .. tostring(topOffset or 0) .. ":" .. tostring(hdrHeight or 0)
    if c.artFrame._scChromeSig == chromeSig then
        return
    end
    c.artFrame._scChromeSig = chromeSig
    local bgLeft = useLfgHost and 4 or 3
    local bgRight = useLfgHost and -4 or -3
    local bgTop = useLfgHost and -21 or -2
    local bgBottom = useLfgHost and 4 or 3
    local leftPad = useLfgHost and 5 or 3
    local rightPad = useLfgHost and -5 or -3
    local topPad = useLfgHost and -22 or -2
    local insideLeft = useLfgHost and 6 or 3
    local insideRight = useLfgHost and -6 or -3
    local footerTop = 28
    local artParent = LFGFrameTab.subPanel or c.artFrame

    if c.solidOpaqueBg then
        local wBg = (p and p.windowBg) or { 0.08, 0.075, 0.07, 1.0 }
        c.solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        c.solidOpaqueBg:ClearAllPoints()
        c.solidOpaqueBg:SetPoint("TOPLEFT", artParent, "TOPLEFT", bgLeft, bgTop)
        c.solidOpaqueBg:SetPoint("BOTTOMRIGHT", artParent, "BOTTOMRIGHT", bgRight, bgBottom)
    end
    if c.headerBg then
        c.headerBg:ClearAllPoints()
        c.headerBg:SetPoint("TOPLEFT", c.artFrame, "TOPLEFT", leftPad, topPad)
        c.headerBg:SetPoint("TOPRIGHT", c.artFrame, "TOPRIGHT", rightPad, topPad)
        if hdrHeight then
            c.headerBg:SetHeight(hdrHeight)
        end
        if isBlizz and HasAtlas("groupfinder-Stat-StoneBG") then
            c.headerBg:SetAtlas("groupfinder-Stat-StoneBG", false)
            c.headerBg:SetVertexColor(1, 1, 1, 1)
        else
            c.headerBg:SetTexture(WHITE8X8)
            local hb = (p and p.headerBg) or { 0.12, 0.13, 0.16, 1.0 }
            c.headerBg:SetVertexColor(hb[1], hb[2], hb[3], 1.0)
        end
    end
    if c.headerSep then
        c.headerSep:ClearAllPoints()
        c.headerSep:SetPoint("TOPLEFT", c.artFrame, "TOPLEFT", leftPad, topOffset)
        c.headerSep:SetPoint("TOPRIGHT", c.artFrame, "TOPRIGHT", rightPad, topOffset)
        if isBlizz then
            c.headerSep:SetVertexColor(0.45, 0.35, 0.18, 0.85)
        else
            local br = (p and p.surfaceBorder) or { 0.22, 0.30, 0.42, 0.85 }
            c.headerSep:SetVertexColor(br[1], br[2], br[3], 0.85)
        end
    end
    if c.bgArt then
        c.bgArt:ClearAllPoints()
        c.bgArt:SetPoint("TOPLEFT", c.artFrame, "TOPLEFT", leftPad, topOffset)
        c.bgArt:SetPoint("BOTTOMRIGHT", c.artFrame, "BOTTOMRIGHT", rightPad, footerTop)
        if isBlizz and HasAtlas("groupfinder-background") then
            c.bgArt:SetAtlas("groupfinder-background", false)
            c.bgArt:SetVertexColor(1, 1, 1, 1)
        else
            c.bgArt:SetTexture(WHITE8X8)
            local ib = (p and p.insetBg) or { 0.05, 0.06, 0.08, 1.0 }
            c.bgArt:SetVertexColor(ib[1], ib[2], ib[3], 1.0)
        end
    end
    if c.insideFrame then
        c.insideFrame:ClearAllPoints()
        c.insideFrame:SetPoint("TOPLEFT", c.artFrame, "TOPLEFT", insideLeft, topOffset)
        c.insideFrame:SetPoint("BOTTOMRIGHT", c.artFrame, "BOTTOMRIGHT", insideRight, footerTop)
        c.insideFrame:SetShown(isBlizz and HasAtlas("common-insideframe"))
    end
end

local function SyncActionButtonsVisibility(c, isBrowse, isCats, isActs, hasListing, canManage, isNonLeaderMember, selfSelected, hasLastDraft)
    if not LFGFrameTab._actionBtnKeys then
        LFGFrameTab._actionBtnKeys = {
            "sendMsgBtn",
            "inviteBtn",
            "listGroupBtn",
            "browseGroupsBtn",
            "repostLastBtn",
            "backBtn",
            "listSelfBtn",
            "unlistBtn",
            "listHelpBtn",
        }
    end
    local keys = LFGFrameTab._actionBtnKeys
    for i = 1, #keys do
        local btn = c[keys[i]]
        if btn and btn.Hide then
            btn:Hide()
        end
    end

    if isBrowse then
        if c.sendMsgBtn then c.sendMsgBtn:Show() end
        if c.inviteBtn then c.inviteBtn:Show() end
        if c.listGroupBtn and not selfSelected then
            c.listGroupBtn:Show()
        end
        return
    end

    if isCats then
        if c.browseGroupsBtn then
            c.browseGroupsBtn:Show()
            StyleNativeButton(c.browseGroupsBtn, isNonLeaderMember == true)
        end
        if hasListing and canManage then
            if c.listGroupBtn then c.listGroupBtn:Show() end
            if c.unlistBtn then c.unlistBtn:Show() end
        elseif (not hasListing) and canManage and hasLastDraft and c.repostLastBtn then
            c.repostLastBtn:Show()
        end
        return
    end

    if isActs and c.backBtn then
        c.backBtn:Show()
    end
    if c.listSelfBtn then
        c.listSelfBtn:Show()
    end
    if c.unlistBtn and hasListing and canManage then
        c.unlistBtn:Show()
    end
    if c.listHelpBtn and c.body then
        c.listHelpBtn:ClearAllPoints()
        if c.listSelfBtn then
            c.listHelpBtn:SetPoint("RIGHT", c.listSelfBtn, "LEFT", -4, 0)
        end
        c.listHelpBtn:Show()
    end
end

function LFGFrameTab:UpdateViewLayout()
    local c = self.controls
    if not c then return end
    local canManage = (not Compat.CanManageGroupListing) or Compat.CanManageGroupListing()
    local isNonLeaderMember = not canManage
    local mode = self.viewMode or "categories"
    if isNonLeaderMember and mode == "activities" then
        self.viewMode = "categories"
        mode = "categories"
    end
    local isBrowse = (mode == "browse")
    local isCats = (mode == "categories")
    local isActs = (mode == "activities")

    local useLfgHost = (self.subPanel ~= nil) and (_G.LFGParentFrame ~= nil) and (self.subPanel:GetParent() == _G.LFGParentFrame)
    local hdrHeight = 58
    local topOffset = -80
    local listTop = -81
    if isBrowse then
        local baseBrowseHdr = isNonLeaderMember and 109 or 84
        hdrHeight = useLfgHost and baseBrowseHdr or (baseBrowseHdr + 20)
        topOffset = isNonLeaderMember and -131 or -106
        listTop = -81
    elseif isNonLeaderMember then
        hdrHeight = 16
        topOffset = -22
        listTop = -24
    else
        hdrHeight = 80
        topOffset = -102
        listTop = -104
    end

    ApplySubPanelChromeLayout(c, useLfgHost, topOffset, hdrHeight)

    if c.browseHeader then
        c.browseHeader:SetShown(isBrowse)
        local hdrSig = (useLfgHost and "H:" or "S:") .. tostring(self.categoryFilter or "ALL")
        if c.browseHeader._scHdrAnchorSig ~= hdrSig then
            c.browseHeader._scHdrAnchorSig = hdrSig
            local catDropW = 158
            if useLfgHost then
                local catTxt = GetCategoryLabel(self.categoryFilter, true)
                local catFs = c.catDropdown and (c.catDropdown.Text or c.catDropdown._label or (c.catDropdown.GetFontString and c.catDropdown:GetFontString()))
                local measuredCat = (catFs and catFs.GetUnboundedStringWidth) and math.ceil(catFs:GetUnboundedStringWidth()) or (#catTxt * 6)
                catDropW = math.min(118, math.max(90, measuredCat + 34))
            end
            if c.catDropdown then
                c.catDropdown:SetWidth(catDropW)
                c.catDropdown:ClearAllPoints()
                c.catDropdown:SetPoint("TOPLEFT", c.browseHeader, "TOPLEFT", useLfgHost and 60 or 10, -23)
            end
            if c.searchBox and c.drawerToggleBtn then
                c.searchBox:ClearAllPoints()
                c.searchBox:SetPoint("TOPLEFT", c.browseHeader, "TOPLEFT", useLfgHost and 60 or 10, -51)
                c.searchBox:SetPoint("RIGHT", c.drawerToggleBtn, "LEFT", -6, 0)
            end
        end
    end
    if c.activityDropdown and isBrowse then
        c.activityDropdown:Show()
    end
    if c.roleHeader then
        local showRoleHdr = (not isBrowse) and canManage
        c.roleHeader:SetShown(showRoleHdr)
        if showRoleHdr and c.roleHeader._scRoleHost ~= useLfgHost then
            c.roleHeader._scRoleHost = useLfgHost
            if c.roleButtons then
                for _, rb in ipairs(c.roleButtons) do
                    if rb and rb.button and rb.def then
                        rb.button:ClearAllPoints()
                        rb.button:SetPoint("TOPLEFT", c.roleHeader, "TOPLEFT", useLfgHost and rb.def.x or rb.def.standaloneX, -20)
                    end
                end
            end
            if c.roleDivider then
                c.roleDivider:ClearAllPoints()
                c.roleDivider:SetPoint("TOPLEFT", c.roleHeader, "TOPLEFT", useLfgHost and 220 or 180, -22)
            end
            if c.roleSuggestBar then
                c.roleSuggestBar:ClearAllPoints()
                c.roleSuggestBar:SetPoint("TOPLEFT", c.roleHeader, "TOPLEFT", useLfgHost and 52 or 10, -75)
                c.roleSuggestBar:SetPoint("TOPRIGHT", c.roleHeader, "TOPRIGHT", -8, -75)
            end
        end
    end
    if c.categoryView then
        c.categoryView:SetShown(isCats)
        if isCats and c.body and c.categoryView._scCatTop ~= listTop then
            c.categoryView._scCatTop = listTop
            c.categoryView:ClearAllPoints()
            c.categoryView:SetPoint("TOPLEFT", c.body, "TOPLEFT", 10, listTop)
            c.categoryView:SetPoint("BOTTOMRIGHT", c.body, "BOTTOMRIGHT", -10, 35)
        end
    end
    if c.activityView then c.activityView:SetShown(isActs) end
    if isNonLeaderMember then
        UpdateLeaderRestrictionTexts(c)
    end
    local selfListing = self:GetSelfActiveListing()
    local hasListing = (selfListing ~= nil)
    local hasOfficial = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
        or (selfListing ~= nil and selfListing.isOfficial == true)
    if isCats then
        if c.officialListCtaBtn then
            c.officialListCtaBtn:SetShown(canManage)
            if c.officialListCtaBtn.SetEnabled then
                c.officialListCtaBtn:SetEnabled(canManage and not IsCombatLocked())
            end
            if c.officialListCtaBtn.SetHeroState then
                c.officialListCtaBtn:SetHeroState(hasOfficial, hasListing, selfListing, useLfgHost)
            end
        end
        if c.officialListHelpBtn then
            c.officialListHelpBtn:SetShown(canManage)
        end
        if c.categoryGuideLbl then
            c.categoryGuideLbl:SetShown(canManage)
            if canManage then
                c.categoryGuideLbl:ClearAllPoints()
                c.categoryGuideLbl:SetPoint("TOPLEFT", c.categoryView, "TOPLEFT", 8, -62)
                c.categoryGuideLbl:SetPoint("TOPRIGHT", c.categoryView, "TOPRIGHT", -8, -62)
                if hasListing then
                    c.categoryGuideLbl:SetText("|cff3fb950" .. L["Your listing is active — edit, delete, or pick a category below."] .. "|r")
                else
                    c.categoryGuideLbl:SetText("|cffffd24d" .. L["Or create a PRIVATE listing (Guild, Allies & Friends)"] .. "|r")
                end
            end
        end
        if c.categorySectionRule then
            c.categorySectionRule:SetShown(canManage)
        end
        local availCatH = 340
        if c.categoryView and c.categoryView.GetHeight then
            local hVal = c.categoryView:GetHeight() or 0
            if hVal > 120 then
                availCatH = hVal
            end
        end
        local lblH = (c.categoryGuideLbl and c.categoryGuideLbl.GetStringHeight and c.categoryGuideLbl:GetStringHeight()) or 14
        local bannersTopOffset = canManage and math.floor(-72 - math.max(14, lblH)) or -8
        local bannerH = (availCatH + bannersTopOffset >= 262) and 40 or 35
        local bannerStep = bannerH + ((availCatH + bannersTopOffset >= 262) and 4 or 3)
        local lastBanner = nil
        if c.categoryButtons then
            for idx, catBtn in ipairs(c.categoryButtons) do
                if catBtn then
                    if catBtn.SetShown then
                        catBtn:SetShown(canManage)
                    end
                    if canManage then
                        catBtn:ClearAllPoints()
                        catBtn:SetPoint("TOPLEFT", c.categoryView, "TOPLEFT", 6, bannersTopOffset - ((idx - 1) * bannerStep))
                        catBtn:SetPoint("TOPRIGHT", c.categoryView, "TOPRIGHT", -6, bannersTopOffset - ((idx - 1) * bannerStep))
                        catBtn:SetHeight(bannerH)
                        if catBtn.subtitleFs then
                            catBtn.subtitleFs:SetShown(bannerH >= 37)
                        end
                        lastBanner = catBtn
                    end
                end
            end
        end
        if c.leaderNoticePanel then
            c.leaderNoticePanel:SetShown(isNonLeaderMember)
        end
        if c.categoryPulseCard and c.categoryView then
            local anchorBottomFrame = canManage and lastBanner or c.leaderNoticePanel
            local usedY = canManage and (-bannersTopOffset + (5 * bannerStep) + 8) or 236
            local remainH = availCatH - usedY
            local showPulse = (anchorBottomFrame ~= nil) and (remainH >= 36)
            c.categoryPulseCard:SetShown(showPulse)
            if showPulse then
                c.categoryPulseCard:ClearAllPoints()
                c.categoryPulseCard:SetPoint("TOPLEFT", anchorBottomFrame, "BOTTOMLEFT", canManage and 0 or -6, -7)
                c.categoryPulseCard:SetPoint("TOPRIGHT", anchorBottomFrame, "BOTTOMRIGHT", canManage and 0 or 6, -7)
                c.categoryPulseCard:SetPoint("BOTTOMLEFT", c.categoryView, "BOTTOMLEFT", 6, 4)
                c.categoryPulseCard:SetPoint("BOTTOMRIGHT", c.categoryView, "BOTTOMRIGHT", -6, 4)
                if c.categoryPulseCard.pulseSub then
                    c.categoryPulseCard.pulseSub:SetShown(remainH >= 48)
                end
            end
        end
    else
        if c.officialListCtaBtn and c.officialListCtaBtn:IsShown() then c.officialListCtaBtn:Hide() end
        if c.officialListHelpBtn and c.officialListHelpBtn:IsShown() then c.officialListHelpBtn:Hide() end
        if c.categoryGuideLbl and c.categoryGuideLbl:IsShown() then c.categoryGuideLbl:Hide() end
        if c.categorySectionRule and c.categorySectionRule:IsShown() then c.categorySectionRule:Hide() end
        if c.leaderNoticePanel and c.leaderNoticePanel:IsShown() then c.leaderNoticePanel:Hide() end
        if c.categoryPulseCard and c.categoryPulseCard:IsShown() then c.categoryPulseCard:Hide() end
    end
    if c.browseModeBar then
        c.browseModeBar:SetShown(isBrowse)
        if isBrowse and c.body then
            if c.browseModeBar._scAnchoredTop ~= listTop then
                c.browseModeBar._scAnchoredTop = listTop
                c.browseModeBar:ClearAllPoints()
                c.browseModeBar:SetPoint("TOPLEFT", c.body, "TOPLEFT", 12, listTop)
                c.browseModeBar:SetPoint("TOPRIGHT", c.body, "TOPRIGHT", -12, listTop)
            end
            local barW = math.max(240, (c.browseModeBar:GetWidth() or 314) - 13)
            local usableW = barW
            local fitLabelFull, fitIsActive, smartMode, partyInfo = "", false, nil, nil
            if c.browseModeBar.fitBtn then
                partyInfo = (ns.LFG and ns.LFG.GetPartyMissingRolesSummary) and ns.LFG:GetPartyMissingRolesSummary() or nil
                smartMode = (ns.LFG and ns.LFG.GetSmartQuickMode) and ns.LFG:GetSmartQuickMode() or nil
                if partyInfo and partyInfo.inParty then
                    c.browseModeBar.fitBtn._scSmartPresetMode = "FILL_PARTY"
                    fitLabelFull = L["Need: %s"]:format(partyInfo.shortLabel)
                    fitIsActive = (smartMode == "FILL_PARTY")
                else
                    c.browseModeBar.fitBtn._scSmartPresetMode = "MY_FIT"
                    fitLabelFull = L["Need My Role"]
                    fitIsActive = (smartMode == "MY_FIT")
                end
            end
            local tCnt = 0
            local trustLabelFull = L["Guild & Friends"]
            if c.browseModeBar.trustedBtn then
                local bd = (ns.Clan and ns.Clan.GetTrustedLFGBreakdown) and ns.Clan:GetTrustedLFGBreakdown() or nil
                tCnt = (bd and bd.total) or 0
                trustLabelFull = tCnt > 0 and (L["Guild & Friends"] .. " (" .. tostring(tCnt) .. ")") or L["Guild & Friends"]
            end
            local rCnt = tonumber(self._activeFilterReasonsCount) or 0
            local nTot = tonumber(self._lastBrowseRowCount) or 0
            local pKeyMode = (Theme and Theme.GetThemeName and Theme:GetThemeName()) or "blizzard"
            local modeBarSig = pKeyMode .. "|" .. tostring(math.floor(usableW)) .. "|" .. tostring(fitLabelFull) .. "|"
                .. (fitIsActive and "1" or "0") .. "|" .. tostring(tCnt) .. "|" .. tostring(self.sourceFilter) .. "|"
                .. tostring(rCnt) .. "|" .. tostring(nTot)
            if c.browseModeBar._scLayoutSig ~= modeBarSig then
                c.browseModeBar._scLayoutSig = modeBarSig
                if c.browseModeBar.fitBtn then
                    c.browseModeBar.fitBtn:SetText(fitLabelFull)
                    StyleNativeButton(c.browseModeBar.fitBtn, fitIsActive)
                end
                if c.browseModeBar.trustedBtn then
                    c.browseModeBar.trustedBtn:SetText(trustLabelFull)
                    StyleNativeButton(c.browseModeBar.trustedBtn, self.sourceFilter == "TRUSTED")
                end
                if c.browseModeBar.clearBtn then
                    if rCnt > 0 then
                        c.browseModeBar.clearBtn:SetText(L["Clear"] .. " (" .. tostring(rCnt) .. ")")
                        StyleNativeButton(c.browseModeBar.clearBtn, true)
                    else
                        c.browseModeBar.clearBtn:SetText(nTot > 0 and (L["All"] .. " (" .. tostring(nTot) .. ")") or L["All"])
                        StyleNativeButton(c.browseModeBar.clearBtn, false)
                    end
                end
                if c.browseModeCatBtn then
                    c.browseModeCatBtn:SetText(L["+ Post"])
                end
                local function PillDesiredW(btn, fallbackW)
                    if not btn then return fallbackW end
                    local fs = (btn.GetFontString and btn:GetFontString()) or btn.Text
                    local tw = (fs and fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or (fs and fs.GetStringWidth and fs:GetStringWidth()) or fallbackW
                    return math.max(40, math.ceil(tw + 14))
                end
                local fitW = PillDesiredW(c.browseModeBar.fitBtn, 78)
                local trustW = PillDesiredW(c.browseModeBar.trustedBtn, 92)
                local clearW = PillDesiredW(c.browseModeBar.clearBtn, 48)
                local catW = PillDesiredW(c.browseModeCatBtn, 58)
                if (fitW + trustW + clearW + catW) > usableW and c.browseModeBar.trustedBtn then
                    local compactTrust = (tCnt > 0) and (L["Social"] .. " (" .. tostring(tCnt) .. ")") or L["Social"]
                    c.browseModeBar.trustedBtn:SetText(compactTrust)
                    trustW = PillDesiredW(c.browseModeBar.trustedBtn, 62)
                    if (fitW + trustW + clearW + catW) > usableW and tCnt > 0 then
                        c.browseModeBar.trustedBtn:SetText(L["Social"])
                        trustW = PillDesiredW(c.browseModeBar.trustedBtn, 52)
                    end
                end
                if (fitW + trustW + clearW + catW) > usableW and c.browseModeBar.clearBtn then
                    c.browseModeBar.clearBtn:SetText((rCnt > 0) and L["Clear"] or L["All"])
                    clearW = PillDesiredW(c.browseModeBar.clearBtn, 44)
                end
                local totDes = fitW + trustW + clearW + catW
                if totDes > usableW and totDes > 0 then
                    local scaleR = usableW / totDes
                    fitW = math.max(48, math.floor(fitW * scaleR))
                    trustW = math.max(48, math.floor(trustW * scaleR))
                    catW = math.max(48, math.floor(catW * scaleR))
                    clearW = math.max(40, usableW - fitW - trustW - catW)
                elseif totDes < usableW then
                    clearW = clearW + (usableW - totDes)
                end
                if c.browseModeBar.fitBtn then c.browseModeBar.fitBtn:SetWidth(fitW) end
                if c.browseModeBar.trustedBtn then c.browseModeBar.trustedBtn:SetWidth(trustW) end
                if c.browseModeBar.clearBtn then c.browseModeBar.clearBtn:SetWidth(clearW) end
                if c.browseModeCatBtn then c.browseModeCatBtn:SetWidth(catW) end
            end
        end
    end
    if c.leaderBrowseBar then
        local showLbb = isBrowse and isNonLeaderMember
        c.leaderBrowseBar:SetShown(showLbb)
        if showLbb and c.body and c.leaderBrowseBar._scAnchoredTop ~= (listTop - 25) then
            c.leaderBrowseBar._scAnchoredTop = listTop - 25
            c.leaderBrowseBar:ClearAllPoints()
            c.leaderBrowseBar:SetPoint("TOPLEFT", c.body, "TOPLEFT", 12, listTop - 25)
            c.leaderBrowseBar:SetPoint("TOPRIGHT", c.body, "TOPRIGHT", -12, listTop - 25)
        end
    end
    if self.list and self.list.container then
        self.list.container:SetShown(isBrowse)
    end

    if isBrowse and self.list and self.list.container and c.body then
        local browseOffset = isNonLeaderMember and (listTop - 50) or (listTop - 25)
        if self.list.container._scBrowseOffset ~= browseOffset then
            self.list.container._scBrowseOffset = browseOffset
            self.list.container:ClearAllPoints()
            self.list.container:SetPoint("TOPLEFT", c.body, "TOPLEFT", 12, browseOffset)
            self.list.container:SetPoint("BOTTOMRIGHT", c.body, "BOTTOMRIGHT", -12, 32)
        end
    end

    if ns.LFG then
        if not isBrowse then
            if ns.LFG.HideSideDrawer then ns.LFG:HideSideDrawer() end
        else
            local wantDrawer = self.active and self.subPanel and self.subPanel:IsShown()
                and (not IsCombatLocked())
                and ((not ns.db) or (not ns.db.settings) or (ns.db.settings.lfgSideDrawerOpen ~= false))
            if wantDrawer and ns.LFG.ShowSideDrawer and (not (ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown())) then
                ns.LFG:ShowSideDrawer(self)
            elseif ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown() then
                if ns.LFG.PositionSideDrawer then ns.LFG:PositionSideDrawer(self) end
            end
        end
    end

    local selfSelected = isBrowse and (self.selectedItem ~= nil) and (self.selectedItem.isSelf == true)
    local hasLastDraft = self.GetLastLfgDraft and (self:GetLastLfgDraft() ~= nil) or false
    SyncActionButtonsVisibility(c, isBrowse, isCats, isActs, hasListing, canManage, isNonLeaderMember, selfSelected, hasLastDraft)

    self:UpdateRoleControls()
    self:UpdateBottomButtons(hasListing)
end

local function ResolveLfgInviteTarget(item)
    if Compat.CanInviteToGroup and not Compat.CanInviteToGroup() then
        return false, nil, nil, false, nil
    end
    if not item or item.isSelf then
        return false, nil, nil, false, nil
    end
    local targetName = item.displayName or item.lookupKey
    if not targetName or targetName == "" then
        return false, nil, nil, false, nil
    end
    local rKey = item.lookupKey or targetName
    local bInfo = (ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(rKey) or nil
    local bnetAccId = item.bnetAccountID or (bInfo and bInfo.bnetAccountID)
    local bnetName = item.bnetName or (bInfo and bInfo.bnetName)
    local isCrossFac = (item.sameFaction == false) or (bInfo and bInfo.sameFaction == false)
    local isMe = (Compat.IsMe and Compat.IsMe(targetName, item.guid)) == true
    local inGroup = (Compat.IsInMyGroup and Compat.IsInMyGroup(targetName, item.guid)) == true
    local canInvite = (not isMe)
        and (not inGroup)
        and (not isCrossFac)
        and (item.online ~= false)
        and (item.hasCharacterName ~= false)
    return canInvite, targetName, bnetAccId, isCrossFac, bnetName
end

function LFGFrameTab:UpdateBottomButtons(hasSelfListingOverride)
    local c = self.controls
    if not c then return end
    local combat = IsCombatLocked()
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    local canManage = (not Compat.CanManageGroupListing) or Compat.CanManageGroupListing()
    local canInviteGroup = (not Compat.CanInviteToGroup) or Compat.CanInviteToGroup()
    local leaderName = (not canManage or not canInviteGroup) and Compat.GetGroupLeaderName and Compat.GetGroupLeaderName() or nil
    local sel = self.selectedItem
    local selfSelected = (self.viewMode == "browse") and (sel ~= nil) and (sel.isSelf == true)
    local hasListing
    if hasSelfListingOverride ~= nil then
        hasListing = hasSelfListingOverride
    else
        hasListing = self:HasSelfActiveListing()
    end

    local bodyW = (c.body and c.body.GetWidth and c.body:GetWidth()) or 350
    local narrowBottom = (bodyW > 0 and bodyW < 420)
    if c.sendMsgBtn then
        if selfSelected then
            c.sendMsgBtn:SetText(L["Edit Listing"])
            AutoFitNativeButton(c.sendMsgBtn, narrowBottom and 78 or 96, narrowBottom and 12 or 16, narrowBottom and 116 or 152)
            if c.sendMsgBtn.SetEnabled then
                c.sendMsgBtn:SetEnabled(not combat)
            end
        else
            c.sendMsgBtn:SetText(L["Send Message"])
            AutoFitNativeButton(c.sendMsgBtn, narrowBottom and 78 or 96, narrowBottom and 12 or 16, narrowBottom and 116 or 152)
            local canAct = (sel ~= nil) and (sel.isSelf ~= true) and (sel.secretLeaderName == nil) and (sel.isUnknownLeader ~= true) and not combat
            if c.sendMsgBtn.SetEnabled then
                c.sendMsgBtn:SetEnabled(canAct)
            end
        end
    end

    if c.inviteBtn then
        if selfSelected then
            c.inviteBtn:SetText(L["Delete Listing"])
            AutoFitNativeButton(c.inviteBtn, narrowBottom and 76 or 90, narrowBottom and 12 or 14, narrowBottom and 114 or 140)
            c.inviteBtn._scNonLeaderInvite = false
            c.inviteBtn._scLeaderName = nil
            if c.inviteBtn.SetEnabled then
                c.inviteBtn:SetEnabled(not combat)
            end
        else
            local isGroupLfm = (sel ~= nil) and (sel.isSelf ~= true) and (sel.mode ~= "LFG" or sel.sourceType == "EVENT")
            local canAct = (sel ~= nil) and (sel.isSelf ~= true) and (sel.secretLeaderName == nil) and (sel.isUnknownLeader ~= true) and not combat
            if isGroupLfm then
                local wasAsked = (ns.LFG and ns.LFG.IsAsked and ns.LFG:IsAsked(sel)) == true
                c.inviteBtn:SetText(wasAsked and L["Asked"] or L["Ask to Join"])
                AutoFitNativeButton(c.inviteBtn, narrowBottom and 76 or 90, narrowBottom and 12 or 14, narrowBottom and 112 or 124)
                c.inviteBtn._scNonLeaderInvite = false
                c.inviteBtn._scLeaderName = nil
                if c.inviteBtn.SetEnabled then
                    c.inviteBtn:SetEnabled(canAct)
                end
            else
                c.inviteBtn:SetText(L["Invite"])
                AutoFitNativeButton(c.inviteBtn, narrowBottom and 66 or 78, narrowBottom and 12 or 14, narrowBottom and 84 or 112)
                local canInviteSel = canAct and canInviteGroup and ResolveLfgInviteTarget(sel)
                c.inviteBtn._scNonLeaderInvite = not canInviteGroup
                c.inviteBtn._scLeaderName = leaderName
                if c.inviteBtn.SetEnabled then
                    c.inviteBtn:SetEnabled(canInviteSel)
                end
            end
        end
    end

    if c.backBtn then
        local backCap = (narrowBottom and hasListing) and 72 or (narrowBottom and 82 or 124)
        AutoFitNativeButton(c.backBtn, narrowBottom and 60 or 92, narrowBottom and 10 or 18, backCap)
    end
    if c.browseGroupsBtn then
        AutoFitNativeButton(c.browseGroupsBtn, narrowBottom and 88 or 108, narrowBottom and 14 or 20, narrowBottom and 118 or 152)
    end
    if c.repostLastBtn then
        local draft = self.GetLastLfgDraft and self:GetLastLfgDraft() or nil
        if draft and type(draft.summary) == "string" and draft.summary ~= "" then
            local shortAct = draft.summary
            if #shortAct > 15 then
                shortAct = ((Compat.TruncateUtf8 and Compat.TruncateUtf8(shortAct, 14)) or shortAct:sub(1, 14)) .. "..."
            end
            c.repostLastBtn:SetText(L["Repeat: %s"]:format(shortAct))
        else
            c.repostLastBtn:SetText(L["Repeat Last"])
        end
        AutoFitNativeButton(c.repostLastBtn, narrowBottom and 96 or 118, narrowBottom and 14 or 18, narrowBottom and 170 or 220)
        StyleNativeButton(c.repostLastBtn, false)
        if c.repostLastBtn.SetEnabled then
            c.repostLastBtn:SetEnabled(canManage and not combat)
        end
    end
    if c.listGroupBtn then
        local ctaLabel = hasListing and L["Edit Listing"] or (inGroup and L["List Group"] or L["List Self"])
        c.listGroupBtn:SetText(ctaLabel)
        AutoFitNativeButton(c.listGroupBtn, narrowBottom and 72 or 88, narrowBottom and 10 or 16, narrowBottom and 96 or 134)
        c.listGroupBtn:ClearAllPoints()
        if self.viewMode == "categories" then
            if hasListing and canManage and c.browseGroupsBtn then
                c.listGroupBtn:SetPoint("LEFT", c.browseGroupsBtn, "RIGHT", 6, 0)
            else
                c.listGroupBtn:SetPoint("BOTTOMRIGHT", c.body, "BOTTOMRIGHT", -10, 5)
            end
        else
            local leftW = (c.sendMsgBtn and c.sendMsgBtn:IsShown()) and (c.sendMsgBtn:GetWidth() or 90) or 0
            local rightW = (c.inviteBtn and c.inviteBtn:IsShown()) and (c.inviteBtn:GetWidth() or 78) or 0
            if leftW > 0 and rightW > 0 and bodyW > 200 then
                local gapLeft = 10 + leftW
                local gapRight = bodyW - 10 - rightW
                local midW = c.listGroupBtn:GetWidth() or 88
                local availGap = gapRight - gapLeft - 8
                if availGap > 40 and midW > availGap and c.listGroupBtn.SetWidth then
                    c.listGroupBtn:SetWidth(availGap)
                    midW = availGap
                end
                local offsetFromCenter = ((gapLeft + gapRight) * 0.5) - (bodyW * 0.5)
                c.listGroupBtn:SetPoint("BOTTOM", c.body, "BOTTOM", math.floor(offsetFromCenter + 0.5), 5)
            else
                c.listGroupBtn:SetPoint("BOTTOM", c.body, "BOTTOM", 0, 5)
            end
        end
        c.listGroupBtn._scNonLeader = not canManage
        c.listGroupBtn._scLeaderName = leaderName
        if c.listGroupBtn.SetEnabled then
            c.listGroupBtn:SetEnabled(canManage and not combat)
        end
    end

    local hasRole = self:HasAnySelectedRole()
    local hasAct = self:HasAnySelectedActivity()
    local isOfficialBroadcast = (self.broadcastMode == "OFFICIAL")
    local canList = canManage and (self.viewMode == "activities") and (isOfficialBroadcast or (hasRole and hasAct)) and not combat
    if c.listSelfBtn then
        local postLabel
        if isOfficialBroadcast then
            postLabel = L["Open Official Tab"]
        elseif hasListing then
            postLabel = L["Update Listing"]
        elseif self.listingMode == "LFM" then
            postLabel = L["List Group"]
        else
            postLabel = L["List Self"]
        end
        c.listSelfBtn:SetText(postLabel)
        local listSelfCap = (narrowBottom and hasListing) and 118 or (narrowBottom and 126 or 158)
        AutoFitNativeButton(c.listSelfBtn, narrowBottom and 78 or 100, narrowBottom and 10 or 18, listSelfCap)
        c.listSelfBtn._scNonLeader = not canManage
        c.listSelfBtn._scLeaderName = leaderName
        c.listSelfBtn._scNeedsSelection = (not isOfficialBroadcast) and canManage and (self.viewMode == "activities") and (not hasRole or not hasAct)
        if c.listSelfBtn.SetEnabled then
            c.listSelfBtn:SetEnabled(canList)
        end
    end
    if c.unlistBtn then
        c.unlistBtn:SetText(L["Delete Listing"])
        local unlistCap = (narrowBottom and hasListing) and 106 or (narrowBottom and 112 or 132)
        AutoFitNativeButton(c.unlistBtn, narrowBottom and 68 or 86, narrowBottom and 10 or 16, unlistCap)
        c.unlistBtn:ClearAllPoints()
        if self.viewMode == "categories" then
            c.unlistBtn:SetPoint("BOTTOMRIGHT", c.body, "BOTTOMRIGHT", -10, 5)
        elseif c.listHelpBtn and c.listSelfBtn then
            c.unlistBtn:SetPoint("RIGHT", c.listHelpBtn, "LEFT", -4, 0)
        else
            c.unlistBtn:SetPoint("BOTTOM", c.body, "BOTTOM", -8, 5)
        end
        if c.unlistBtn.SetEnabled then
            c.unlistBtn:SetEnabled(canManage and hasListing and not combat)
        end
    end
end

local function EnsureStandaloneLfgHost()
    if LFGFrameTab.standaloneHost then
        return LFGFrameTab.standaloneHost
    end
    local w, h = 700, 526
    local lfgHost = _G.LFGParentFrame
    if lfgHost and lfgHost.GetWidth and lfgHost.GetHeight then
        local lw, lh = lfgHost:GetWidth() or 0, lfgHost:GetHeight() or 0
        if lw >= 560 and lh >= 400 then
            w, h = lw, math.max(526, lh + 24)
        end
    end
    local host = CreateFrame("Frame", "SocialCentralLFGStandaloneHost", UIParent, "BackdropTemplate")
    host:SetSize(w, h)
    host:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    host:SetFrameStrata("DIALOG")
    host:SetFrameLevel(520)
    if host.SetToplevel then
        host:SetToplevel(true)
    end
    host:EnableMouse(true)
    if host.SetClampedToScreen then
        host:SetClampedToScreen(true)
    end

    local sBg = host:CreateTexture(nil, "BACKGROUND", nil, -8)
    sBg:SetAllPoints(host)
    sBg:SetTexture(WHITE8X8)
    sBg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
    host._solidOpaqueBg = sBg
    host._scNoBlizzHeader = true

    Theme:ApplyBackdrop(host, "window")
    if Theme.MakeMovable then
        Theme:MakeMovable(host, { key = "standalone_lfg" })
    end
    host:Hide()
    if type(UISpecialFrames) == "table" then
        local exists = false
        for _, nm in ipairs(UISpecialFrames) do
            if nm == "SocialCentralLFGStandaloneHost" then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(UISpecialFrames, "SocialCentralLFGStandaloneHost")
        end
    end
    if ns.UI and ns.UI.HookMapHost then
        ns.UI:HookMapHost(host)
    end

    local headerBar = CreateFrame("Frame", nil, host)
    headerBar:SetPoint("TOPLEFT", host, "TOPLEFT", 2, -2)
    headerBar:SetPoint("TOPRIGHT", host, "TOPRIGHT", -2, -2)
    headerBar:SetHeight(24)
    local hBg = headerBar:CreateTexture(nil, "BACKGROUND", nil, -6)
    hBg:SetAllPoints()
    hBg:SetTexture(WHITE8X8)
    hBg:SetVertexColor(0.14, 0.11, 0.08, 1.0)
    headerBar._bg = hBg
    if Theme.HasAtlas and Theme:HasAtlas("groupfinder-Stat-StoneBG") then
        local hStone = headerBar:CreateTexture(nil, "BACKGROUND", nil, -5)
        hStone:SetAllPoints()
        hStone:SetAtlas("groupfinder-Stat-StoneBG", false)
        hStone:SetAlpha(0.85)
        hStone:SetShown(Theme.IsBlizzard and Theme:IsBlizzard() or false)
        headerBar._stoneBg = hStone
    end
    local hLine = headerBar:CreateTexture(nil, "ARTWORK", nil, 1)
    hLine:SetHeight(1)
    hLine:SetPoint("BOTTOMLEFT", headerBar, "BOTTOMLEFT", 0, 0)
    hLine:SetPoint("BOTTOMRIGHT", headerBar, "BOTTOMRIGHT", 0, 0)
    hLine:SetTexture(WHITE8X8)
    hLine:SetVertexColor(0.65, 0.50, 0.22, 0.85)
    headerBar._line = hLine
    host.headerBar = headerBar

    local hIcon = Theme:CreateOfficialPortrait(headerBar, ICON_TEX, 22)
    hIcon:SetPoint("LEFT", headerBar, "LEFT", 6, 0)

    local closeBtn = Theme:CreateCloseButton(host, {
        size = 20,
        levelOffset = 100,
        onClick = function() host:Hide() end,
    })
    closeBtn:SetPoint("TOPRIGHT", host, "TOPRIGHT", -5, -4)
    closeBtn:SetFrameLevel(host:GetFrameLevel() + 100)
    host.closeBtn = closeBtn

    local helpBtn = Theme:CreateHelpButton(
        headerBar,
        L["Help: Integrated Clan & Allies LFG"],
        L["Searches groups across Blizzard's Official Group Finder, Global Chat, Guild, Allied Guilds, Friends, and Watchlist inside one unified window."],
        L["Use Category, Activities, and Filters » to open the SocialCentral Filter Center side panel, or click any row's right button to Ask to Join or Invite."],
        16,
        { target = headerBar }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    host.helpBtn = helpBtn

    local hTitle = headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hTitle:SetPoint("LEFT", hIcon, "RIGHT", 6, 0)
    hTitle:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
    hTitle:SetJustifyH("LEFT")
    hTitle:SetWordWrap(false)
    hTitle:SetText(L["Clans & Allies LFG (Standalone Window)"])
    host.titleText = hTitle
    if Theme.AttachDragHandle then
        Theme:AttachDragHandle(headerBar, host)
    end

    host:HookScript("OnHide", function()
        if ns.UI and ns.UI._StopCombatOverlayTracker then
            ns.UI:_StopCombatOverlayTracker(host)
        end
        host._combatOverlay = nil
        host._combatLfgHost = nil
        host._scLocked = false
        if host.headerBar then host.headerBar:Show() end
        if host.closeBtn then host.closeBtn:Show() end
        RestoreAlphaHiddenNativeLfgSubFrames()
        if ns.LFG and ns.LFG.HideSideDrawer then
            ns.LFG:HideSideDrawer()
        end
        if LFGFrameTab.subPanel and LFGFrameTab.subPanel:GetParent() == host then
            LFGFrameTab.subPanel:Hide()
            LFGFrameTab.active = false
            LFGFrameTab:UpdateTabSelectionVisual()
            LFGFrameTab:SyncAllEmbeddedTabStates()
            if ns.RequestIdleGcStep then
                ns:RequestIdleGcStep(120, 0.8)
            end
        end
    end)

    LFGFrameTab.standaloneHost = host
    return host
end

local function BuildLfgGuideSteps(viewMode, isNonLeaderMember)
    if viewMode == "browse" then
        return {
            {
                title = L["1-Click Smart Pills & Filters"],
                text = L["Use Need My Role (or Need: missing party roles), Guild & Friends, and All/Clear right above the list, or filter by Category, Activity, and keyword."],
                target = function()
                    local c = LFGFrameTab.controls
                    return (c and c.browseModeBar and c.browseModeBar:IsVisible() and c.browseModeBar)
                        or (c and c.browseHeader and c.browseHeader:IsVisible() and c.browseHeader)
                        or (c and c.body)
                end,
            },
            {
                title = L["2-Mode Filter Center"],
                text = L["Click Filters » / Panel » beside Search to open Official Blizzard vs Guild & Addon filters, saved Presets, Favorites, and Whisper Templates."],
                target = function()
                    local c = LFGFrameTab.controls
                    return (c and c.drawerToggleBtn and c.drawerToggleBtn:IsVisible() and c.drawerToggleBtn)
                        or (c and c.browseHeader and c.browseHeader:IsVisible() and c.browseHeader)
                        or (c and c.body)
                end,
            },
            {
                title = L["1-Click Ask to Join & Invite"],
                text = L["Click Ask to Join (/w) or Invite directly on any group card, or click + Post in the quick bar to publish your own listing."],
                target = function()
                    local l = LFGFrameTab.list
                    return (l and l.container and l.container:IsVisible() and l.container)
                        or (LFGFrameTab.controls and LFGFrameTab.controls.body)
                end,
            },
        }
    end
    if isNonLeaderMember then
        return {
            {
                title = L["Member Mode (Leader Only Listing)"],
                text = L["When you are in another player's party, Blizzard only lets the party leader create or manage listings. You can browse active groups and whisper below."],
                target = function()
                    local c = LFGFrameTab.controls
                    return (c and c.leaderNoticePanel and c.leaderNoticePanel:IsVisible() and c.leaderNoticePanel)
                        or (c and c.body)
                end,
            },
            {
                title = L["Browse Guild, Allies & Public Groups"],
                text = L["Click Browse Groups below to inspect active groups, check missing roles, or whisper leaders cleanly."],
                target = function()
                    local c = LFGFrameTab.controls
                    return (c and c.browseGroupsBtn and c.browseGroupsBtn:IsVisible() and c.browseGroupsBtn)
                        or (c and c.categoryPulseCard and c.categoryPulseCard:IsVisible() and c.categoryPulseCard)
                        or (c and c.body)
                end,
            },
        }
    end
    return {
        {
            title = L["Choose Roles & Auto-Select"],
            text = L["Select Tank, Healer, DPS, or Guide at the top, or click Auto-Select to match your specialization (or Recruit in an open party)."],
            target = function()
                local c = LFGFrameTab.controls
                return (c and c.roleSuggestBar and c.roleSuggestBar:IsVisible() and c.roleSuggestBar)
                    or (c and c.roleHeader and c.roleHeader:IsVisible() and c.roleHeader)
                    or (c and c.body)
            end,
        },
        {
            title = L["List in Official LFG (+ Guild & Allies)"],
            text = L["Use the top crimson card to publish on Blizzard's Official Tab 1 — SocialCentral mirrors it to your Guild, Allies & Friends automatically."],
            target = function()
                local c = LFGFrameTab.controls
                return (c and c.officialListCtaBtn and c.officialListCtaBtn:IsVisible() and c.officialListCtaBtn)
                    or (c and c.body)
            end,
        },
        {
            title = L["Private Categories (Guild, Allies & Friends)"],
            text = L["Left-click any category to create a private listing, or Right-click to browse groups for that category immediately."],
            target = function()
                local c = LFGFrameTab.controls
                local b1 = c and c.categoryButtons and c.categoryButtons[1]
                return (b1 and b1:IsVisible() and b1)
                    or (c and c.categoryView and c.categoryView:IsVisible() and c.categoryView)
                    or (c and c.body)
            end,
        },
        {
            title = L["1-Click Automation & Browse Groups"],
            text = L["Use Browse Groups (with 1-click Need My Role / Guild & Friends smart pills) or Repeat Last to republish your previous private listing immediately."],
            target = function()
                local c = LFGFrameTab.controls
                return (c and c.browseGroupsBtn and c.browseGroupsBtn:IsVisible() and c.browseGroupsBtn)
                    or (c and c.repostLastBtn and c.repostLastBtn:IsVisible() and c.repostLastBtn)
                    or (c and c.categoryPulseCard and c.categoryPulseCard:IsVisible() and c.categoryPulseCard)
                    or (c and c.body)
            end,
        },
    }
end

function LFGFrameTab:EnsureStandaloneLfgHost()
    return EnsureStandaloneLfgHost()
end

function LFGFrameTab:ShowSubPanel(customHost)
    if type(customHost) == "boolean" then
        customHost = nil
    end
    if (not customHost) and ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
        return
    end
    local lfgHost = _G.LFGParentFrame
    local useLfgHost = (not customHost) and lfgHost and lfgHost.IsShown and lfgHost:IsShown()
    local combatOverlayLfg = false
    if useLfgHost and IsCombatLocked() then
        local existingParent = self.subPanel and self.subPanel.GetParent and self.subPanel:GetParent() or nil
        if existingParent ~= lfgHost then
            combatOverlayLfg = true
        end
    end
    local targetHost = (useLfgHost and not combatOverlayLfg) and lfgHost or (customHost or EnsureStandaloneLfgHost())
    if not targetHost then return end

    local wasActive = (self.active == true)
    self._transitionSeq = (self._transitionSeq or 0) + 1
    local seq = self._transitionSeq

    if useLfgHost and ns.UI and ns.UI.CloseEmbeddedIfHost then
        ns.UI:CloseEmbeddedIfHost(lfgHost)
    end
    self:InitDefaultRoles()
    if self._officialTab1Visited then
        self._officialTab1Visited = nil
        self:SyncRolesFromOfficial()
    end
    if ns.Clan and ns.Clan.SyncOfficialActiveLfg then
        ns.Clan:SyncOfficialActiveLfg()
    end
    self:LoadSavedBrowseFilters(false)
    if (not self._skipNextActiveSync) and self:SyncBrowseFilterToActiveListing(false) then
        self:SaveBrowseFilters()
    end
    self._skipNextActiveSync = nil
    if not self.subPanel then
        self:BuildSubPanel(targetHost)
    end
    if not self.subPanel then return end

    local refreshedArt = HarvestLfgListingArt(true)

    if useLfgHost and not combatOverlayLfg then
        if self.standaloneHost then
            if ns.UI and ns.UI._StopCombatOverlayTracker then
                ns.UI:_StopCombatOverlayTracker(self.standaloneHost)
            end
            self.standaloneHost._combatOverlay = nil
            self.standaloneHost._combatLfgHost = nil
            self.standaloneHost._scLocked = false
            if self.standaloneHost:IsShown() then
                self.standaloneHost:Hide()
            end
        end
        if self.subPanel:GetParent() ~= lfgHost then
            self.subPanel:SetParent(lfgHost)
        end
        SyncSubPanelTemplateChrome(self.subPanel, true)
        self.subPanel:ClearAllPoints()
        self.subPanel:SetAllPoints(lfgHost)
        local subLvl = math.max(520, ((lfgHost.GetFrameLevel and lfgHost:GetFrameLevel()) or 1) + 5)
        self.subPanel:SetFrameLevel(subLvl)
        if self.controls and self.controls.artFrame then
            self.controls.artFrame:SetFrameLevel(subLvl + 1)
        end
        local nineLvl = (self.subPanel.NineSlice and MaxHierarchyLevel(self.subPanel.NineSlice, 3)) or subLvl
        if self.controls and self.controls.body then
            self.controls.body:SetFrameLevel(math.min(4500, math.max(subLvl + 4, nineLvl + 2)))
            if Theme and Theme.SyncSubtreeLayers then
                Theme:SyncSubtreeLayers(self.controls.body, 10)
            end
        end
        HideNativeLfgSubFrames()
        SetNativeTabsCheckedFalse()
    else
        SyncSubPanelTemplateChrome(self.subPanel, false)
        local p = Theme:GetPalette()
        if targetHost._solidOpaqueBg then
            local wBg = p.windowBg or { 0.08, 0.075, 0.07, 1.0 }
            targetHost._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        end
        if combatOverlayLfg then
            targetHost:SetAlpha(1)
            targetHost._combatOverlay = true
            targetHost._combatLfgHost = lfgHost
            targetHost._scLocked = true
            Theme:ApplyBackdrop(targetHost, "none", p)
            if targetHost.headerBar then targetHost.headerBar:Hide() end
            if targetHost.closeBtn then targetHost.closeBtn:Hide() end
            local hStrata = lfgHost.GetFrameStrata and lfgHost:GetFrameStrata() or "MEDIUM"
            local overlayStrata = (hStrata == "BACKGROUND" or hStrata == "LOW" or hStrata == "MEDIUM") and "HIGH" or hStrata
            targetHost._scCombatOverlayStrata = overlayStrata
            targetHost:SetFrameStrata(overlayStrata)
            targetHost:SetFrameLevel(120)
            if targetHost.SetToplevel then
                targetHost:SetToplevel(false)
            end
            if ns.UI and ns.UI._SyncCombatOverlayRect then
                ns.UI:_SyncCombatOverlayRect(targetHost, lfgHost, 4, 4, 21, 4)
            end
            HideNativeLfgSubFrames()
            if not IsCombatLocked() then
                SetNativeTabsCheckedFalse()
            end
        else
            if ns.UI and ns.UI._StopCombatOverlayTracker then
                ns.UI:_StopCombatOverlayTracker(targetHost)
            end
            targetHost._combatOverlay = nil
            targetHost._combatLfgHost = nil
            targetHost._scLocked = false
            Theme:ApplyBackdrop(targetHost, "window", p)
            if targetHost.headerBar then
                targetHost.headerBar:Show()
                if targetHost.headerBar._stoneBg then
                    targetHost.headerBar._stoneBg:SetShown(p and p.key == "blizzard")
                end
                if targetHost.headerBar._bg then
                    if p and p.key == "blizzard" then
                        targetHost.headerBar._bg:SetVertexColor(0.18, 0.14, 0.09, 1.0)
                    elseif p and p.key == "native" then
                        targetHost.headerBar._bg:SetVertexColor(0.13, 0.11, 0.09, 1.0)
                    else
                        targetHost.headerBar._bg:SetVertexColor(0.12, 0.13, 0.16, 1.0)
                    end
                end
            end
            if targetHost.closeBtn then
                targetHost.closeBtn:Show()
                Theme:StyleButton(targetHost.closeBtn, "default")
            end
            targetHost:SetAlpha(1)
            if targetHost == LFGFrameTab.standaloneHost then
                targetHost:SetFrameStrata("DIALOG")
                if targetHost.SetToplevel then
                    targetHost:SetToplevel(true)
                end
                if ns.UI and ns.UI.MarkMapHostInteracted then
                    ns.UI:MarkMapHostInteracted(targetHost)
                end
            end
        end
        if self.subPanel._titleLabel then
            self.subPanel._titleLabel:Hide()
        end
        targetHost:Show()
        if targetHost.Raise then
            targetHost:Raise()
        end
        if combatOverlayLfg and ns.UI and ns.UI._AttachCombatOverlayTracker then
            ns.UI:_AttachCombatOverlayTracker(targetHost, lfgHost, 4, 4, 21, 4)
        end
        if not combatOverlayLfg and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if targetHost and targetHost:IsShown() and targetHost.Raise then
                    targetHost:Raise()
                end
            end)
        end
        if self.subPanel:GetParent() ~= targetHost then
            self.subPanel:SetParent(targetHost)
        end
        self.subPanel:ClearAllPoints()
        local topHostOffset = (targetHost.headerBar and targetHost.headerBar:IsShown()) and -26 or -2
        self.subPanel:SetPoint("TOPLEFT", targetHost, "TOPLEFT", 2, topHostOffset)
        self.subPanel:SetPoint("BOTTOMRIGHT", targetHost, "BOTTOMRIGHT", -2, 2)
        local subLvl = (targetHost:GetFrameLevel() or 520) + 10
        self.subPanel:SetFrameLevel(subLvl)
        if self.controls and self.controls.artFrame then
            self.controls.artFrame:SetFrameLevel(subLvl + 1)
        end
        if self.controls and self.controls.body then
            self.controls.body:SetFrameLevel(subLvl + 4)
            if Theme and Theme.SyncSubtreeLayers then
                Theme:SyncSubtreeLayers(self.controls.body, 10)
            end
        end
        if targetHost.headerBar and targetHost.headerBar:IsShown() then
            targetHost.headerBar:SetFrameLevel(subLvl + 50)
        end
        if targetHost.closeBtn and targetHost.closeBtn:IsShown() then
            targetHost.closeBtn:SetFrameLevel(subLvl + 90)
        end
    end

    if self.controls and self.controls.categoryButtons then
        for _, catBtn in ipairs(self.controls.categoryButtons) do
            if catBtn and catBtn.ApplyBannerArt then
                catBtn:ApplyBannerArt(refreshedArt)
            end
        end
    end

    if useLfgHost then
        local titleStr = (_G.LOOKING_FOR_GROUP or L["Looking for Group"])
        if lfgHost.SetTitle then
            pcall(lfgHost.SetTitle, lfgHost, titleStr)
        elseif _G.LFGParentFrameTitleText then
            pcall(_G.LFGParentFrameTitleText.SetText, _G.LFGParentFrameTitleText, titleStr)
        end
        local nativeTitleFs = (lfgHost.TitleContainer and lfgHost.TitleContainer.TitleText)
            or _G.LFGParentFrameTitleText
            or (lfgHost.GetTitleText and lfgHost:GetTitleText())
        local nativeInContainer = nativeTitleFs and nativeTitleFs.GetParent and lfgHost.TitleContainer
            and (nativeTitleFs:GetParent() == lfgHost.TitleContainer)
        if self.subPanel._titleLabel then
            self.subPanel._titleLabel:SetText(titleStr)
            self.subPanel._titleLabel:SetShown(not nativeInContainer)
        end
    end

    self.active = true
    self._hasSearchedThisSession = true
    if ns.Clan and ns.Clan.MarkLfgUiActive then
        ns.Clan:MarkLfgUiActive()
    end
    self.subPanel:Show()
    if ns.Clan and ns.Clan.ScanOfficialLfgResults then
        ns.Clan:ScanOfficialLfgResults(true)
    end
    local hasFreshOfficial = false
    if ns.Clan and type(ns.Clan.officialLfgCache) == "table" then
        local nowSec = time()
        for _, rec in pairs(ns.Clan.officialLfgCache) do
            if type(rec) == "table" and (nowSec - (rec.updatedAt or 0)) <= 15 then
                local isOwn = Compat and Compat.IsMe and Compat.IsMe(rec.displayName or rec.lookupKey)
                if not isOwn then
                    hasFreshOfficial = true
                    break
                end
            end
        end
    end
    if not hasFreshOfficial then
        self:TriggerOfficialBrowseSearch(false)
    end
    if self._hasSearchedThisSession and ns.Clan and ns.Clan.RequestExternalLFGCatchup then
        ns.Clan:RequestExternalLFGCatchup()
    end
    if useLfgHost and not combatOverlayLfg then
        SyncSubPanelTemplateChrome(self.subPanel, true)
        ElevateLfgParentControls()
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if LFGFrameTab._transitionSeq ~= seq or not LFGFrameTab.active then
                    return
                end
                if not (_G.LFGParentFrame and _G.LFGParentFrame:IsShown() and LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown()) then
                    return
                end
                if LFGFrameTab.subPanel:GetParent() ~= _G.LFGParentFrame then
                    return
                end
                SyncSubPanelTemplateChrome(LFGFrameTab.subPanel, true)
                HideNativeLfgSubFrames()
                SetNativeTabsCheckedFalse()
                ElevateLfgParentControls()
                LFGFrameTab:UpdateViewLayout()
                LFGFrameTab:UpdateTabSelectionVisual()
                LFGFrameTab:SyncAllEmbeddedTabStates()
            end)
        end
    elseif combatOverlayLfg then
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if LFGFrameTab._transitionSeq ~= seq or not LFGFrameTab.active then
                    return
                end
                if not (_G.LFGParentFrame and _G.LFGParentFrame:IsShown() and LFGFrameTab.standaloneHost and LFGFrameTab.standaloneHost:IsShown()) then
                    return
                end
                HideNativeLfgSubFrames()
                LFGFrameTab:UpdateViewLayout()
                LFGFrameTab:UpdateTabSelectionVisual()
                LFGFrameTab:SyncAllEmbeddedTabStates()
            end)
        end
    end
    self:UpdateTabSelectionVisual()
    self:UpdateViewLayout()
    self:RefreshData()
    self:SyncAllEmbeddedTabStates()
    if Theme and Theme.PromptWindowTutorial then
        local function TriggerLfgPrompt()
            if LFGFrameTab.active ~= true or not (LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsVisible()) then
                return
            end
            local isNonLeader = (Compat.IsInGroup and Compat.IsInGroup())
                and (Compat.CanManageGroupListing and not Compat.CanManageGroupListing())
            local tourSteps = BuildLfgGuideSteps(LFGFrameTab.viewMode, isNonLeader)
            Theme:PromptWindowTutorial({
                tutorialKey = "winPrompt_lfg",
                title = L["Group Finder (LFG)"],
                guideSpec = {
                    key = "lfg_tab",
                    title = L["Group Finder (LFG)"],
                    defaultTarget = useLfgHost and LFGFrameTab.subPanel or (LFGFrameTab.standaloneHost or LFGFrameTab.subPanel),
                    isAnchorVisible = function() return LFGFrameTab.active == true and LFGFrameTab.subPanel ~= nil and LFGFrameTab.subPanel:IsVisible() == true end,
                    steps = tourSteps,
                },
                isWindowVisible = function() return LFGFrameTab.active == true and LFGFrameTab.subPanel ~= nil and LFGFrameTab.subPanel:IsVisible() == true end,
            })
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(useLfgHost and 0 or 0.05, TriggerLfgPrompt)
        else
            TriggerLfgPrompt()
        end
    end
end

function LFGFrameTab:HideSubPanel(restoreNative)
    self._transitionSeq = (self._transitionSeq or 0) + 1
    self.active = false
    if ns.LFG and ns.LFG.HideSideDrawer then
        ns.LFG:HideSideDrawer()
    end
    if self.subPanel then
        self.subPanel:Hide()
    end
    if not restoreNative and self.standaloneHost then
        if ns.UI and ns.UI._StopCombatOverlayTracker then
            ns.UI:_StopCombatOverlayTracker(self.standaloneHost)
        end
        self.standaloneHost._combatOverlay = nil
        self.standaloneHost._combatLfgHost = nil
        self.standaloneHost._scLocked = false
        if self.standaloneHost:IsShown() then
            self.standaloneHost:Hide()
        end
    end
    self:UpdateTabSelectionVisual()

    local lfgHost = _G.LFGParentFrame
    if lfgHost and not self.active and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(lfgHost)) then
        if ns.UI and ns.UI.RestoreEmbeddedHostUI then
            ns.UI:RestoreEmbeddedHostUI(lfgHost)
        end
        RestoreAlphaHiddenNativeLfgSubFrames()
        if not IsCombatLocked() then
            local selectedTab = lfgHost.selectedTab or 1
            local subs = GetNativeLfgSubFrames()
            local shownOne = false
            for i, sub in ipairs(subs) do
                if sub and IsSafeUiObj(sub) and sub.SetShown then
                    local shouldShow = (i == selectedTab)
                    pcall(sub.SetShown, sub, shouldShow)
                    if shouldShow then
                        shownOne = true
                    end
                end
            end
            if not shownOne and _G.LFGListingFrame and IsSafeUiObj(_G.LFGListingFrame) and _G.LFGListingFrame.Show then
                pcall(_G.LFGListingFrame.Show, _G.LFGListingFrame)
            end
            if (restoreNative or lfgHost:IsShown()) and lfgHost.UpdateTabs then
                pcall(lfgHost.UpdateTabs, lfgHost)
            end
        end
    end
    self:SyncAllEmbeddedTabStates()
    self:TrimBrowseCaches(true)
    if ns.Clan and ns.Clan.TrimBrowseUiMemory and not (ns.SocialPanels and ns.SocialPanels._browseViewActive) then
        ns.Clan:TrimBrowseUiMemory()
    end
    if ns.RequestIdleGcStep then
        ns:RequestIdleGcStep(120, 0.8)
    end
end

function LFGFrameTab:HandleOfficialActiveEntryUpdate(created)
    local isActive = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo))) == true
    local wasActive = (self._hadOfficialActiveEntry == true)
    self._hadOfficialActiveEntry = isActive
    if not isActive then
        return false
    end
    if IsCombatLocked() then
        return false
    end
    if ns.db and ns.db.settings and ns.db.settings.lfgAutoOpenOnList == false then
        return false
    end
    if Compat.IsWindowIntegrationEnabled and not Compat.IsWindowIntegrationEnabled("I") then
        return false
    end
    local lfgHost = _G.LFGParentFrame
    if not (lfgHost and lfgHost.IsShown and lfgHost:IsShown()) then
        return false
    end
    local now = (GetTime and GetTime()) or 0
    local listingTabShown = (_G.LFGListingFrame and _G.LFGListingFrame.IsShown and _G.LFGListingFrame:IsShown()) == true
    local wasListingTabRecent = listingTabShown or ((now - (self._lastListingTabShownAt or 0)) <= 2.5)
    local shouldAutoOpen = (created == true) or (not wasActive) or wasListingTabRecent
    if not shouldAutoOpen then
        return false
    end

    self._suppressNativeTakeoverUntil = now + 1.4
    self._autoOpenOnListSeq = (self._autoOpenOnListSeq or 0) + 1
    local seq = self._autoOpenOnListSeq
    local function RunAutoOpen()
        if LFGFrameTab._autoOpenOnListSeq ~= seq or IsCombatLocked() then
            return
        end
        local host = _G.LFGParentFrame
        if not (host and host.IsShown and host:IsShown()) then
            return
        end
        if not (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true) then
            return
        end
        if ns.Clan and ns.Clan.SyncOfficialActiveLfg then
            ns.Clan:SyncOfficialActiveLfg()
        end
        LFGFrameTab:LoadSavedBrowseFilters(false)
        LFGFrameTab:SyncBrowseFilterToActiveListing(true)
        LFGFrameTab:SaveBrowseFilters()
        if ns.LFG and ns.LFG.GetListingType and ns.LFG.SetListingType then
            local inGrp = (Compat.IsInGroup and Compat.IsInGroup()) == true
            local curType = ns.LFG:GetListingType()
            if (not inGrp) and curType == "SOLO" then
                ns.LFG:SetListingType("ALL")
            elseif inGrp and curType == "GROUPS" then
                ns.LFG:SetListingType("ALL")
            end
        end
        LFGFrameTab.viewMode = "browse"
        LFGFrameTab._hasSearchedThisSession = true
        LFGFrameTab._suppressNativeTakeoverUntil = ((GetTime and GetTime()) or 0) + 1.25
        LFGFrameTab:ShowSubPanel()
        LFGFrameTab:TriggerOfficialBrowseSearch(true)
        ns:Emit("LFG_BROWSE_STATE_CHANGED")
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(0.06, RunAutoOpen)
    else
        RunAutoOpen()
    end
    return true
end

function LFGFrameTab:SwitchToOfficialListingTab(preferredSyncMode)
    if IsCombatLocked() then
        ns:Print("%s", L["Unavailable during combat."])
        return false
    end
    if preferredSyncMode == "GUILD_ALLIES" or preferredSyncMode == "GUILD_ONLY" or preferredSyncMode == "OFF" then
        if ns.Clan and ns.Clan.SetOfficialLfgSyncMode then
            ns.Clan:SetOfficialLfgSyncMode(preferredSyncMode)
        elseif ns.db and ns.db.settings then
            ns.db.settings.officialLfgSyncMode = preferredSyncMode
        end
    end
    self:PushSoloRolesToOfficial()
    self._officialRedirectTipUntil = (GetTime and GetTime() or 0) + 14
    self._officialTab1Visited = true

    local lfgHost = _G.LFGParentFrame
    if lfgHost and lfgHost.IsShown and lfgHost:IsShown() then
        self._transitionSeq = (self._transitionSeq or 0) + 1
        self.active = false
        if ns.LFG and ns.LFG.HideSideDrawer then
            ns.LFG:HideSideDrawer()
        end
        if self.subPanel then
            self.subPanel:Hide()
        end
        if self.standaloneHost and self.standaloneHost:IsShown() then
            self.standaloneHost:Hide()
        end
        SyncHostNativeTabs(lfgHost, self.sideTab, false, { "ListingTab", "BrowsingTab", "WhoListingTab" })
        local listingTab = lfgHost.ListingTab or _G.LFGParentFrameTab1
        if listingTab and listingTab.Click then
            pcall(listingTab.Click, listingTab)
        end
        if not (_G.LFGListingFrame and _G.LFGListingFrame.IsShown and _G.LFGListingFrame:IsShown()) then
            lfgHost.selectedTab = 1
            local subs = GetNativeLfgSubFrames()
            for i, sub in ipairs(subs) do
                if sub and IsSafeUiObj(sub) and sub.SetShown then
                    pcall(sub.SetShown, sub, i == 1)
                end
            end
            if lfgHost.UpdateTabs then
                pcall(lfgHost.UpdateTabs, lfgHost)
            end
        end
        self:UpdateTabSelectionVisual()
        self:SyncAllEmbeddedTabStates()
        self:UpdateNativeBridgeBar()
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                    LFGFrameTab:UpdateTabSelectionVisual()
                    LFGFrameTab:SyncAllEmbeddedTabStates()
                    LFGFrameTab:UpdateNativeBridgeBar()
                end
            end)
        end
        ns:Print("%s", L["Official LFG tab opened: select your activities and click Blizzard's List button — SocialCentral will mirror it automatically."])
        return true
    end

    ns:Print("%s", L["Press 'I' to open Blizzard's Group Finder (Listing tab) — SocialCentral will mirror your Official listing automatically."])
    return false
end

function LFGFrameTab:ToggleSubPanel()
    if self.active and self.subPanel and self.subPanel:IsShown() then
        self:HideSubPanel(true)
    else
        self:ShowSubPanel()
    end
end

function LFGFrameTab:RefreshTheme()
    local p = Theme:GetPalette()
    if self.standaloneHost then
        if self.standaloneHost._solidOpaqueBg then
            local wBg = p.windowBg or { 0.08, 0.075, 0.07, 1.0 }
            self.standaloneHost._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        end
        Theme:ApplyBackdrop(self.standaloneHost, "window", p)
        if self.standaloneHost.headerBar then
            if self.standaloneHost.headerBar._stoneBg then
                self.standaloneHost.headerBar._stoneBg:SetShown(Theme.IsBlizzard and Theme:IsBlizzard(p) or false)
            end
            if self.standaloneHost.headerBar._bg then
                local hBg = p.headerBg or { 0.12, 0.13, 0.16, 1.0 }
                self.standaloneHost.headerBar._bg:SetVertexColor(hBg[1], hBg[2], hBg[3], 1.0)
            end
            if self.standaloneHost.headerBar._line then
                local isBlizz = Theme and Theme.IsBlizzard and Theme:IsBlizzard(p)
                local ln = isBlizz and { 0.65, 0.50, 0.22, 0.85 } or (p.windowBorder or { 0.30, 0.34, 0.42, 0.85 })
                self.standaloneHost.headerBar._line:SetVertexColor(ln[1], ln[2], ln[3], ln[4] or 0.85)
            end
        end
        if self.standaloneHost.closeBtn then
            Theme:StyleButton(self.standaloneHost.closeBtn, "default")
        end
        if self.standaloneHost.helpBtn and self.standaloneHost.helpBtn.RefreshTheme then
            self.standaloneHost.helpBtn:RefreshTheme()
        end
    end
    local panel = self.subPanel
    if not panel then
        if self.nativeBridgeBar then
            local wBg = p.windowBg or { 0.08, 0.075, 0.07, 1.0 }
            if self.nativeBridgeBar._solidOpaqueBg then
                self.nativeBridgeBar._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
            end
            Theme:ApplyBackdrop(self.nativeBridgeBar, "surface", p)
            if self.nativeBridgeBar.helpBtn and self.nativeBridgeBar.helpBtn.RefreshTheme then
                self.nativeBridgeBar.helpBtn:RefreshTheme()
            end
        end
        return
    end

    if panel._solidOpaqueBg then
        local wBg = p.windowBg or { 0.08, 0.075, 0.07, 1.0 }
        panel._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        panel._solidOpaqueBg:Show()
    end
    if panel._useBackdropFallback then
        Theme:ApplyBackdrop(panel, "window", p)
    end

    local c = self.controls
    if c.artFrame then
        c.artFrame._scChromeSig = nil
    end
    if c.leaderNoticePanel and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(c.leaderNoticePanel, "surface", p)
    end
    if c.leaderBrowseBar and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(c.leaderBrowseBar, "inset", p)
        if c.leaderBrowseBar.SetBackdropBorderColor then
            c.leaderBrowseBar:SetBackdropBorderColor(0.76, 0.58, 0.22, 0.45)
        end
    end
    local isBlizz = Theme and Theme.IsBlizzard and Theme:IsBlizzard(p)
    if c.roleSuggestBar then
        c.roleSuggestBar:SetBackdrop({
            bgFile = WHITE8X8,
            edgeFile = isBlizz and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE8X8,
            tile = isBlizz,
            tileEdge = isBlizz,
            tileSize = 12,
            edgeSize = isBlizz and 8 or 1,
            insets = isBlizz and { left = 2, right = 2, top = 2, bottom = 2 } or { left = 1, right = 1, top = 1, bottom = 1 },
        })
        local bgCol = (p and p.inputBg) or { 0.06, 0.055, 0.05 }
        local brCol = (p and p.surfaceBorder) or { 0.48, 0.38, 0.20 }
        c.roleSuggestBar:SetBackdropColor(bgCol[1], bgCol[2], bgCol[3], 0.94)
        c.roleSuggestBar:SetBackdropBorderColor(brCol[1], brCol[2], brCol[3], 0.78)
    end
    if c.actHeaderBar then
        c.actHeaderBar:SetBackdrop({
            bgFile = WHITE8X8,
            edgeFile = isBlizz and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE8X8,
            tile = isBlizz,
            tileEdge = isBlizz,
            tileSize = 12,
            edgeSize = isBlizz and 8 or 1,
            insets = isBlizz and { left = 2, right = 2, top = 2, bottom = 2 } or { left = 1, right = 1, top = 1, bottom = 1 },
        })
        local bgCol = (p and p.inputBg) or { 0.07, 0.065, 0.06 }
        local brCol = (p and p.surfaceBorder) or { 0.50, 0.40, 0.22 }
        c.actHeaderBar:SetBackdropColor(bgCol[1], bgCol[2], bgCol[3], 0.94)
        c.actHeaderBar:SetBackdropBorderColor(brCol[1], brCol[2], brCol[3], 0.65)
    end
    if c.browseModeBar then
        local bgCol = (p and p.headerBg) or (p and p.inputBg) or { 0.08, 0.075, 0.07 }
        local brCol = (p and p.surfaceBorder) or { 0.48, 0.38, 0.22 }
        c.browseModeBar:SetBackdropColor(bgCol[1], bgCol[2], bgCol[3], isBlizz and 0.42 or 0.96)
        c.browseModeBar:SetBackdropBorderColor(brCol[1], brCol[2], brCol[3], isBlizz and 0.32 or 0.55)
    end
    if c.categoryPulseCard then
        c.categoryPulseCard:SetBackdrop({
            bgFile = WHITE8X8,
            edgeFile = isBlizz and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE8X8,
            edgeSize = isBlizz and 12 or 1,
            insets = isBlizz and { left = 3, right = 3, top = 3, bottom = 3 } or { left = 1, right = 1, top = 1, bottom = 1 },
        })
        local bgCol = (p and p.surfaceBg) or { 0.065, 0.06, 0.055 }
        local brCol = (p and p.surfaceBorder) or { 0.46, 0.38, 0.25 }
        c.categoryPulseCard:SetBackdropColor(bgCol[1], bgCol[2], bgCol[3], 0.96)
        c.categoryPulseCard:SetBackdropBorderColor(brCol[1], brCol[2], brCol[3], 0.88)
    end
    if c.officialListCtaBtn then
        c.officialListCtaBtn:SetBackdrop({
            edgeFile = isBlizz and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE8X8,
            edgeSize = isBlizz and 12 or 1,
            insets = isBlizz and { left = 2, right = 2, top = 2, bottom = 2 } or { left = 1, right = 1, top = 1, bottom = 1 },
        })
        if c.officialListCtaBtn._hasOfficial then
            c.officialListCtaBtn:SetBackdropBorderColor(0.28, 0.78, 0.44, 0.96)
        else
            local brC = isBlizz and { 0.84, 0.44, 0.20 } or (p and p.accentBorder or { 0.84, 0.44, 0.20 })
            c.officialListCtaBtn:SetBackdropBorderColor(brC[1], brC[2], brC[3], 0.96)
        end
    end
    for _, catBtn in ipairs(c.categoryButtons or {}) do
        if catBtn and catBtn.SetBackdrop then
            catBtn:SetBackdrop({
                edgeFile = isBlizz and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE8X8,
                edgeSize = isBlizz and 12 or 1,
                insets = isBlizz and { left = 2, right = 2, top = 2, bottom = 2 } or { left = 1, right = 1, top = 1, bottom = 1 },
            })
            local brC = isBlizz and { 0.58, 0.48, 0.34 } or (p and p.surfaceBorder or { 0.36, 0.40, 0.48 })
            catBtn._idleBorder = { brC[1], brC[2], brC[3], 0.92 }
            catBtn:SetBackdropBorderColor(brC[1], brC[2], brC[3], 0.92)
        end
    end
    for _, btn in ipairs({
        c.drawerToggleBtn, c.autoRoleBtn, c.autoNoteBtn, c.sendMsgBtn, c.inviteBtn,
        c.listGroupBtn, c.browseGroupsBtn, c.repostLastBtn, c.backBtn, c.listSelfBtn, c.unlistBtn,
        c.browseModeBar and c.browseModeBar.fitBtn,
        c.browseModeBar and c.browseModeBar.trustedBtn,
        c.browseModeCatBtn,
        c.browseModeBar and c.browseModeBar.clearBtn,
        self._emptyCard and self._emptyCard.resetBtn,
        self._emptyCard and self._emptyCard.watchBtn,
    }) do
        if btn then
            StyleNativeButton(btn, btn._scActiveState == true)
        end
    end
    if c.commentBackdrop and Theme.ApplyInputBackdrop then
        Theme:ApplyInputBackdrop(c.commentBackdrop)
    end
    if c.searchBox and Theme.StyleEditBox and not c.searchBox._isNativeSearchBox then
        Theme:StyleEditBox(c.searchBox)
    end
    if self.activityList and self.activityList.RefreshTheme then
        self.activityList:RefreshTheme()
        Theme:ApplyBackdrop(self.activityList.container, "none")
    end
    if self.list and self.list.RefreshTheme then
        self.list:RefreshTheme()
        Theme:ApplyBackdrop(self.list.container, "none")
    end
    if self.nativeBridgeBar then
        local wBg = p.windowBg or { 0.08, 0.075, 0.07, 1.0 }
        if self.nativeBridgeBar._solidOpaqueBg then
            self.nativeBridgeBar._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        end
        Theme:ApplyBackdrop(self.nativeBridgeBar, "surface", p)
        if self.nativeBridgeBar.helpBtn and self.nativeBridgeBar.helpBtn.RefreshTheme then
            self.nativeBridgeBar.helpBtn:RefreshTheme()
        end
        for _, nb in ipairs({
            self.nativeBridgeBar.viewBtn,
            self.nativeBridgeBar.shareGchatBtn,
            self.nativeBridgeBar.privateListBtn,
            self.nativeBridgeBar.postGroupBtn,
            self.nativeBridgeBar.delistOfficialBtn,
        }) do
            if nb then StyleNativeButton(nb, nb._scActiveState == true) end
        end
    end
    local wm = self._whisperTemplateModal
    if wm and wm:IsShown() then
        local wBg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
        if wm._solidOpaqueBg then wm._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0) end
        Theme:ApplyBackdrop(wm, "window", p)
        if wm.titleFs and p then
            local gc = p.textGold or p.accent or { 1.0, 0.82, 0.25 }
            wm.titleFs:SetTextColor(gc[1], gc[2], gc[3])
        end
        if wm.previewBox then Theme:ApplyBackdrop(wm.previewBox, "surface", p) end
        if wm.invitePreviewBox then Theme:ApplyBackdrop(wm.invitePreviewBox, "surface", p) end
        if wm.inputBox and Theme.StyleEditBox then Theme:StyleEditBox(wm.inputBox) end
        if wm.inviteBox and Theme.StyleEditBox then Theme:StyleEditBox(wm.inviteBox) end
        if wm.helpBtn and wm.helpBtn.RefreshTheme then wm.helpBtn:RefreshTheme() end
        Theme:StyleButton(wm.closeBtn, "default")
        Theme:StyleButton(wm.saveBtn, "primary")
        Theme:StyleButton(wm.cancelBtn, "default")
        Theme:StyleButton(wm.resetBtn, "default")
        for _, b in ipairs(wm.presetBtns or {}) do Theme:StyleButton(b, "default") end
    end
    if self.UpdateQuickMicroBarVisuals then
        self:UpdateQuickMicroBarVisuals()
    end
    self:UpdateViewLayout()
end

local function FormatLfgTemplateText(templateText, activityName, allowDefaultWhenAutoOff, itemOrIds)
    if ns.LFG and ns.LFG.FormatApplyMessage then
        local stub = type(itemOrIds) == "table" and itemOrIds or { activity = activityName }
        return ns.LFG:FormatApplyMessage(stub, templateText, allowDefaultWhenAutoOff)
    end
    local roleId = (LFGFrameTab.GetPrimaryListingRole and LFGFrameTab:GetPrimaryListingRole()) or "DPS"
    local baseRole = (roleId == "TANK" and L["Tank"]) or (roleId == "HEALER" and L["Healer"]) or L["DPS"]
    local roleEn = (roleId == "TANK" and "Tank") or (roleId == "HEALER" and "Healer") or "DPS"
    local needIlvl = type(templateText) == "string" and templateText:find("{ilvl}", 1, true) ~= nil
    local ilvlPart = ""
    if needIlvl then
        local sum = ns.Clan and ns.Clan.GetPlayerGameSummary and ns.Clan:GetPlayerGameSummary() or nil
        local ilvlVal = (sum and (sum.avgItemLevel or 0) > 0) and tostring(sum.avgItemLevel) or ""
        ilvlPart = (ilvlVal ~= "") and ("iLvl " .. ilvlVal) or ""
    end
    local lvlNum = (UnitLevel and ns.Safe and ns.Safe.Number(ns.Safe.Call(UnitLevel, "player"))) or 0
    local lvlStr = (lvlNum > 0) and tostring(lvlNum) or "60"
    local rawClassLoc, rawClassFile
    if UnitClass and ns.Safe then
        rawClassLoc, rawClassFile = ns.Safe.Call(UnitClass, "player")
    end
    local classLoc = (ns.Safe and ns.Safe.String(rawClassLoc)) or ""
    local classFile = (ns.Safe and ns.Safe.String(rawClassFile)) or nil
    local classEn = (Compat and Compat.EnglishClassName and Compat.EnglishClassName(classFile)) or classLoc
    if classLoc == "" then classLoc = classEn end
    local actStr = (type(activityName) == "string" and activityName ~= "") and activityName or L["Dungeon"]
    local actEn = actStr
    local loc = ns.activeLocale or (GetLocale and GetLocale()) or "enUS"
    local isEn = (loc ~= "ptBR" and loc ~= "ptPT" and loc ~= "esES" and loc ~= "esMX")

    if type(templateText) == "string" and templateText:match("%S") then
        local function SubFallback(useEng)
            local msg = templateText
            msg = msg:gsub("{level}", function() return lvlStr end)
            msg = msg:gsub("{class}", function() return useEng and classEn or classLoc end)
            msg = msg:gsub("{class_en}", function() return classEn end)
            msg = msg:gsub("{role}", function() return useEng and roleEn or baseRole end)
            msg = msg:gsub("{role_en}", function() return roleEn end)
            msg = msg:gsub("{ilvl}", function() return ilvlPart end)
            msg = msg:gsub("{activity}", function() return useEng and actEn or actStr end)
            msg = msg:gsub("{spec}", function() return useEng and roleEn or baseRole end)
            msg = msg:gsub("{spec_en}", function() return roleEn end)
            msg = msg:gsub("{activity_en}", function() return actEn end)
            msg = msg:gsub("{dungeon}", function() return useEng and actEn or actStr end)
            msg = msg:gsub("{dungeon_en}", function() return actEn end)
            return msg:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
        end
        local locMsg = SubFallback(false)
        if locMsg ~= "" then
            if isEn or templateText:find("//", 1, true) then
                return locMsg
            end
            local engMsg = SubFallback(true)
            if engMsg ~= "" and engMsg ~= locMsg then
                return engMsg .. " // " .. locMsg
            end
            return locMsg
        end
    end

    local roleFullLoc = baseRole
    local roleFullEn = roleEn
    if lvlNum > 0 and classLoc ~= "" then
        if activityName and activityName ~= "" then
            local locOut = string.format(L["Hi! Lv %d %s (%s) available for %s"], lvlNum, classLoc, roleFullLoc, activityName)
            if isEn then return locOut end
            local engOut = string.format("Hi! Lv %d %s (%s) available for %s", lvlNum, classEn, roleFullEn, actEn)
            return (engOut ~= locOut) and (engOut .. " // " .. locOut) or engOut
        end
        local locOut = string.format(L["Hi! Lv %d %s (%s) available!"], lvlNum, classLoc, roleFullLoc)
        if isEn then return locOut end
        local engOut = string.format("Hi! Lv %d %s (%s) available!", lvlNum, classEn, roleFullEn)
        return (engOut ~= locOut) and (engOut .. " // " .. locOut) or engOut
    end
    if activityName and activityName ~= "" then
        local locOut = string.format(L["Hi! Available (%s) for %s"], roleFullLoc, activityName)
        if isEn then return locOut end
        local engOut = string.format("Hi! Available (%s) for %s", roleFullEn, actEn)
        return (engOut ~= locOut) and (engOut .. " // " .. locOut) or engOut
    end
    if not allowDefaultWhenAutoOff then return nil end
    if isEn then return "Hi! Available!" end
    return "Hi! Available! // " .. L["Hi! Available!"]
end

local function BuildLfgApplyDraft(item)
    if ns.LFG and ns.LFG.FormatApplyMessage then
        return ns.LFG:FormatApplyMessage(item, nil, false)
    end
    if ns.db and ns.db.settings and ns.db.settings.lfgAutoApplyDraft == false then
        return nil
    end
    local tmpl = ns.db and ns.db.settings and ns.db.settings.lfgWhisperTemplate or ""
    local act = item and (item._canonicalActivityLabel or (item.activity and item.activity ~= "" and item.activity)) or nil
    return FormatLfgTemplateText(tmpl, act, false, item)
end

function LFGFrameTab:FormatApplyDraftPreview(tmplOverride, sampleActivity)
    local rawTmpl = tmplOverride
    if rawTmpl == nil then
        rawTmpl = ns.db and ns.db.settings and ns.db.settings.lfgWhisperTemplate or ""
    end
    return FormatLfgTemplateText(rawTmpl, sampleActivity or L["The Deadmines"], true, {
        activity = sampleActivity or L["The Deadmines"],
        activityIds = { 796 },
    }) or ""
end

function LFGFrameTab:OpenWhisperTemplateModal()
    if IsCombatLocked() then
        ns:Print("%s", L["Unavailable during combat."])
        return
    end
    local m = self._whisperTemplateModal
    if not m then
        m = CreateFrame("Frame", "SocialCentralLFGWhisperTemplateModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(512, 466)
        m:SetPoint("CENTER")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        if Theme.MakeMovable then
            Theme:MakeMovable(m, { clampToScreen = true })
        end
        if _G.UISpecialFrames then
            local found = false
            for _, n in ipairs(_G.UISpecialFrames) do
                if n == "SocialCentralLFGWhisperTemplateModal" then found = true break end
            end
            if not found then
                table.insert(_G.UISpecialFrames, "SocialCentralLFGWhisperTemplateModal")
            end
        end

        local bg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints(m)
        bg:SetTexture(WHITE8X8)
        bg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
        m._solidOpaqueBg = bg

        local titleFs = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        titleFs:SetPoint("TOPLEFT", 16, -14)
        titleFs:SetPoint("RIGHT", m, "RIGHT", -40, 0)
        titleFs:SetJustifyH("LEFT")
        titleFs:SetText(L["Apply & Invite Whisper Templates (/w)"])
        m.titleFs = titleFs

        local closeBtn = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeBtn:SetPoint("TOPRIGHT", -10, -10)
        m.closeBtn = closeBtn

        local helpBtn = Theme:CreateHelpButton(
            m,
            L["Help: Apply & Invite Whisper Templates (/w)"],
            L["Customizes both messages used across Group Finder (I) and Main Window -> Group -> Find Groups: your Apply message when contacting leaders and the optional Invite whisper sent when inviting solo players."],
            L["Available tokens: {level}, {class}, {class_en}, {role}, {role_en}, {spec}, {spec_en}, {ilvl}, {quests}, {need}, {activity}/{dungeon}, and {activity_en}/{dungeon_en}. Default Apply automatically sends both English and your game language separated by // so group leaders always understand."],
            16,
            { target = m }
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
        m.helpBtn = helpBtn

        local hintFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hintFs:SetPoint("TOPLEFT", 16, -42)
        hintFs:SetPoint("TOPRIGHT", -16, -42)
        hintFs:SetJustifyH("LEFT")
        hintFs:SetWordWrap(true)
        hintFs:SetTextColor(0.84, 0.88, 0.94)
        hintFs:SetText(L["Variables: {level}, {class}, {class_en}, {role}, {role_en}, {spec}, {spec_en}, {ilvl}, {quests}, {need}, {activity}, {activity_en}, {dungeon}, {dungeon_en}"])
        m.hintFs = hintFs

        local applySecLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        applySecLbl:SetPoint("TOPLEFT", 16, -74)
        applySecLbl:SetText(L["Apply to Group Whisper:"])
        m.applySecLbl = applySecLbl

        local inputBox = Theme:CreateEditBox(m, {
            height = 26,
            maxLetters = 160,
            clearButton = true,
            placeholder = L["Leave blank to use the built-in Level/Class/Role draft..."],
        })
        inputBox:SetPoint("TOPLEFT", 16, -92)
        inputBox:SetPoint("TOPRIGHT", -16, -92)
        inputBox:SetScript("OnEscapePressed", function() m:Hide() end)
        m.inputBox = inputBox

        local function RefreshPreview()
            local preview = LFGFrameTab:FormatApplyDraftPreview(m.inputBox:GetText() or "", L["The Deadmines"])
            m.previewText:SetText(preview)
            if m.invitePreviewText then
                local invPrev = (ns.LFG and ns.LFG.FormatInviteMessage)
                    and ns.LFG:FormatInviteMessage({ activity = L["The Deadmines"], activityIds = { 796 } }, m.inviteBox:GetText() or "", true)
                    or (m.inviteBox:GetText() or "")
                m.invitePreviewText:SetText(invPrev)
            end
        end
        inputBox:HookScript("OnTextChanged", RefreshPreview)

        local presetLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        presetLbl:SetPoint("TOPLEFT", inputBox, "BOTTOMLEFT", 0, -8)
        presetLbl:SetTextColor(0.75, 0.80, 0.88)
        presetLbl:SetText(L["Quick Presets:"])

        local presets = {
            { lbl = L["Standard"], tmpl = "" },
            { lbl = L["Spec + EN"], tmpl = "{level} {spec} {class} ({role}) for {activity_en}" },
            { lbl = L["With Gear / iLvl"], tmpl = "Hi! {level} {spec} {class} ({role} {ilvl}) for {activity}" },
        }
        m.presetBtns = {}
        local prevPreset = nil
        for _, pr in ipairs(presets) do
            local b = Theme:CreateButton(m, 120, 22, pr.lbl, "default")
            Theme:AutoFitButton(b, 86, 14, 146)
            if not prevPreset then
                b:SetPoint("TOPLEFT", presetLbl, "BOTTOMLEFT", 0, -5)
            else
                b:SetPoint("LEFT", prevPreset, "RIGHT", 6, 0)
            end
            b:SetScript("OnClick", function()
                m.inputBox:SetText(pr.tmpl)
                RefreshPreview()
            end)
            m.presetBtns[#m.presetBtns + 1] = b
            prevPreset = b
        end

        local previewBox = CreateFrame("Frame", nil, m, "BackdropTemplate")
        previewBox:SetPoint("TOPLEFT", m.presetBtns[1], "BOTTOMLEFT", 0, -8)
        previewBox:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        previewBox:SetHeight(64)
        m.previewBox = previewBox

        local previewTitle = previewBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        previewTitle:SetPoint("TOPLEFT", 10, -6)
        previewTitle:SetText(L["Apply Live Preview:"])
        m.previewTitle = previewTitle

        local previewText = previewBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        previewText:SetPoint("TOPLEFT", previewTitle, "BOTTOMLEFT", 0, -3)
        previewText:SetPoint("BOTTOMRIGHT", -10, 5)
        previewText:SetJustifyH("LEFT")
        previewText:SetJustifyV("TOP")
        previewText:SetWordWrap(true)
        previewText:SetTextColor(0.95, 0.85, 0.45)
        m.previewText = previewText

        local autoCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        autoCb:SetSize(22, 22)
        autoCb:SetPoint("TOPLEFT", previewBox, "BOTTOMLEFT", -2, -6)
        autoCb:SetScript("OnClick", function(selfCheck)
            m._pendingAutoApply = (selfCheck:GetChecked() == true)
        end)
        m.autoCb = autoCb

        local autoLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        autoLbl:SetPoint("LEFT", autoCb, "RIGHT", 4, 0)
        autoLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        autoLbl:SetJustifyH("LEFT")
        autoLbl:SetText(L["Pre-fill Apply draft automatically in Group Finder & Find Groups"])

        local invCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        invCb:SetSize(22, 22)
        invCb:SetPoint("TOPLEFT", autoCb, "BOTTOMLEFT", 0, -4)
        invCb:SetScript("OnClick", function(selfCheck)
            m._pendingAutoInvite = (selfCheck:GetChecked() == true)
        end)
        m.invCb = invCb

        local invLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        invLbl:SetPoint("LEFT", invCb, "RIGHT", 4, 0)
        invLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        invLbl:SetJustifyH("LEFT")
        invLbl:SetText(L["Auto-whisper when inviting solo LFG players:"])

        local inviteBox = Theme:CreateEditBox(m, {
            height = 24,
            maxLetters = 160,
            clearButton = true,
            placeholder = L["e.g. Hi! Inviting you to our {activity_en} group!"],
        })
        inviteBox:SetPoint("TOPLEFT", invCb, "BOTTOMLEFT", 2, -4)
        inviteBox:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        inviteBox:SetScript("OnEscapePressed", function() m:Hide() end)
        inviteBox:HookScript("OnTextChanged", RefreshPreview)
        m.inviteBox = inviteBox

        local invitePreviewBox = CreateFrame("Frame", nil, m, "BackdropTemplate")
        invitePreviewBox:SetPoint("TOPLEFT", inviteBox, "BOTTOMLEFT", 0, -6)
        invitePreviewBox:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        invitePreviewBox:SetHeight(44)
        m.invitePreviewBox = invitePreviewBox

        local invitePreviewText = invitePreviewBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        invitePreviewText:SetPoint("TOPLEFT", invitePreviewBox, "TOPLEFT", 10, -7)
        invitePreviewText:SetPoint("BOTTOMRIGHT", invitePreviewBox, "BOTTOMRIGHT", -10, 6)
        invitePreviewText:SetJustifyH("LEFT")
        invitePreviewText:SetJustifyV("TOP")
        invitePreviewText:SetWordWrap(true)
        invitePreviewText:SetTextColor(0.55, 0.90, 0.65)
        m.invitePreviewText = invitePreviewText

        local saveBtn = Theme:CreateButton(m, 110, 24, L["Save"], "primary")
        Theme:AutoFitButton(saveBtn, 96, 20, 140)
        saveBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        saveBtn:SetScript("OnClick", function()
            if ns.db and ns.db.settings then
                local clean = (m.inputBox:GetText() or ""):gsub("[|\r\n]", " "):match("^%s*(.-)%s*$") or ""
                local cleanInv = (m.inviteBox:GetText() or ""):gsub("[|\r\n]", " "):match("^%s*(.-)%s*$") or ""
                ns.db.settings.lfgWhisperTemplate = clean
                if m._pendingAutoApply ~= nil then
                    ns.db.settings.lfgAutoApplyDraft = (m._pendingAutoApply == true)
                else
                    ns.db.settings.lfgAutoApplyDraft = (m.autoCb:GetChecked() == true)
                end
                if m._pendingAutoInvite ~= nil then
                    ns.db.settings.lfgInviteAutoWhisper = (m._pendingAutoInvite == true)
                else
                    ns.db.settings.lfgInviteAutoWhisper = (m.invCb:GetChecked() == true)
                end
                if cleanInv ~= "" then
                    ns.db.settings.lfgInviteWhisperTemplate = cleanInv
                else
                    ns.db.settings.lfgInviteWhisperTemplate = "Hi! Inviting you to our {activity_en} group!"
                end
            end
            m:Hide()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            ns:Print("%s", L["Saved LFG Whisper Templates."])
        end)
        m.saveBtn = saveBtn

        local cancelBtn = Theme:CreateButton(m, 96, 24, L["Cancel"], "default")
        Theme:AutoFitButton(cancelBtn, 86, 18, 128)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)
        cancelBtn:SetScript("OnClick", function() m:Hide() end)
        m.cancelBtn = cancelBtn

        local resetBtn = Theme:CreateButton(m, 116, 24, L["Reset Default"], "default")
        Theme:AutoFitButton(resetBtn, 96, 18, 196)
        resetBtn:SetPoint("BOTTOMLEFT", 14, 14)
        resetBtn:SetScript("OnClick", function()
            m.inputBox:SetText("")
            m.inviteBox:SetText("Hi! Inviting you to our {activity_en} group!")
            RefreshPreview()
        end)
        m.resetBtn = resetBtn

        local needBtnW = (m.saveBtn:GetWidth() or 110) + (m.cancelBtn:GetWidth() or 96) + (resetBtn:GetWidth() or 116) + 52
        local needPresetW = 96
        for _, pb in ipairs(m.presetBtns or {}) do
            needPresetW = needPresetW + (pb:GetWidth() or 90) + 6
        end
        m:SetWidth(math.max(512, math.ceil(math.max(needBtnW, needPresetW))))

        self._whisperTemplateModal = m
    end

    m._pendingAutoApply = nil
    m._pendingAutoInvite = nil

    if Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(m, 860)
    else
        m:SetParent(UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetFrameLevel(860)
        m:SetToplevel(true)
    end
    local p = Theme:GetPalette()
    if m._solidOpaqueBg then
        local wBg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
        m._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
    end
    Theme:ApplyBackdrop(m, "window", p)
    if m.previewBox then
        Theme:ApplyBackdrop(m.previewBox, "surface", p)
    end
    if m.invitePreviewBox then
        Theme:ApplyBackdrop(m.invitePreviewBox, "surface", p)
    end
    if m.inputBox and Theme.StyleEditBox then
        Theme:StyleEditBox(m.inputBox)
    end
    if m.inviteBox and Theme.StyleEditBox then
        Theme:StyleEditBox(m.inviteBox)
    end
    if m.previewTitle then
        local c = p and (p.textGold or p.accent) or { 1.0, 0.82, 0.25 }
        m.previewTitle:SetTextColor(c[1], c[2], c[3])
    end
    if m.applySecLbl then
        local c = p and (p.textGold or p.accent) or { 1.0, 0.82, 0.25 }
        m.applySecLbl:SetTextColor(c[1], c[2], c[3])
    end
    Theme:StyleButton(m.closeBtn, "default")
    Theme:StyleButton(m.saveBtn, "primary")
    Theme:StyleButton(m.cancelBtn, "default")
    Theme:StyleButton(m.resetBtn, "default")
    for _, b in ipairs(m.presetBtns or {}) do
        Theme:StyleButton(b, "default")
    end

    local s = ns.db and ns.db.settings
    m.autoCb:SetChecked(not s or s.lfgAutoApplyDraft ~= false)
    m.invCb:SetChecked(not s or s.lfgInviteAutoWhisper ~= false)
    m.inputBox:SetText((s and type(s.lfgWhisperTemplate) == "string") and s.lfgWhisperTemplate or "")
    m.inviteBox:SetText((s and type(s.lfgInviteWhisperTemplate) == "string" and s.lfgInviteWhisperTemplate ~= "") and s.lfgInviteWhisperTemplate or "Hi! Inviting you to our {activity_en} group!")
    m.previewText:SetText(self:FormatApplyDraftPreview(m.inputBox:GetText() or "", L["The Deadmines"]))
    if m.invitePreviewText then
        local invPrev = (ns.LFG and ns.LFG.FormatInviteMessage)
            and ns.LFG:FormatInviteMessage({ activity = L["The Deadmines"], activityIds = { 796 } }, m.inviteBox:GetText() or "", true)
            or (m.inviteBox:GetText() or "")
        m.invitePreviewText:SetText(invPrev)
    end
    m:Show()
    if m.Raise then m:Raise() end
end

local function OpenPlayerWhisper(item)
    if not item or item.isSelf then return end
    local targetName = item.displayName or item.lookupKey
    if not targetName or targetName == "" then return end
    local draft = BuildLfgApplyDraft(item)
    if item.mode ~= "LFG" and item.sourceType ~= "EVENT" and ns.LFG and ns.LFG.MarkAsked then
        ns.LFG:MarkAsked(item)
    end
    local rKey = item.lookupKey or targetName
    local bInfo = ns.Social and ns.Social.GetBNetLinkInfo and ns.Social:GetBNetLinkInfo(rKey)
    local isCrossFac = (item.sameFaction == false) or (bInfo and bInfo.sameFaction == false)
    local bnetName = item.bnetName or (bInfo and bInfo.bnetName)
    local bnetAccId = item.bnetAccountID or (bInfo and bInfo.bnetAccountID)
    local addonAllowed = (not Compat or not Compat.IsOfficialChatMode or not Compat.IsOfficialChatMode())
        and (not Compat or not Compat.IsModuleEnabled or Compat.IsModuleEnabled("chat"))
    local scConfirmed = addonAllowed and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(rKey, bnetAccId)
    if scConfirmed and ns.Chat and ns.Chat.OpenPreferredConversation then
        ns.Chat:OpenPreferredConversation({
            targetName = targetName,
            lookupKey = rKey,
            bnetAccountID = bnetAccId,
            bnetName = bnetName,
            classFile = item.classFile,
            draftText = draft,
            isCrossFaction = isCrossFac,
            autoProbe = true,
            scConfirmed = true,
        })
    elseif isCrossFac and bnetName and Compat.BNetWhisper then
        Compat.BNetWhisper(bnetName, targetName, draft)
    elseif Compat.Whisper then
        Compat.Whisper(targetName, draft)
    end
end

function LFGFrameTab:QuickApplyToPlayer(targetName, lookupKey, activity)
    if not targetName or targetName == "" then return end
    if (not lookupKey or lookupKey == "") and Compat.ParseCharacterFields then
        lookupKey = Compat.ParseCharacterFields(targetName)
    end
    local matchedItem = nil
    if lookupKey and ns.Clan and ns.Clan.GetClanLFGList then
        for _, it in ipairs(ns.Clan:GetClanLFGList(nil, false, "ALL") or {}) do
            if it and not it.isSelf and it.lookupKey == lookupKey then
                matchedItem = it
                break
            end
        end
    end
    OpenPlayerWhisper(matchedItem or {
        lookupKey = lookupKey or targetName:lower(),
        displayName = targetName,
        activity = activity,
    })
end

local function AddDropdownMenuChoice(root, label, isSelectedFn, onSelectFn)
    if root.CreateRadio then
        root:CreateRadio(label, isSelectedFn, function()
            onSelectFn()
        end)
    else
        local prefix = isSelectedFn() and "|cff00ff00* |r" or "  "
        root:CreateButton(prefix .. label, function()
            onSelectFn()
        end)
    end
end

local function CreateNativeDropdown(parent, name, width, height, getTextFn, buildMenuFn)
    local ok, dd = pcall(CreateFrame, "DropdownButton", name, parent, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetSize(width, height or 24)
        local initTxt = getTextFn()
        if dd.SetDefaultText then
            pcall(dd.SetDefaultText, dd, initTxt)
        end
        if dd.SetSelectionText then
            pcall(dd.SetSelectionText, dd, function()
                return getTextFn()
            end)
        end
        pcall(dd.SetupMenu, dd, function(_, root)
            buildMenuFn(root)
        end)
        dd._scLastLabelText = initTxt
        function dd:RefreshDropdownLabel()
            local txt = getTextFn()
            if self._scLastLabelText == txt then
                return
            end
            self._scLastLabelText = txt
            if self.SetDefaultText then
                pcall(self.SetDefaultText, self, txt)
            end
            -- Never invoke GenerateMenu() during label sync: rebuilding Blizzard Menu trees & closures on every data refresh causes multi-MB heap growth.
            if self.OverrideText then
                pcall(self.OverrideText, self, txt)
            elseif self.Text and self.Text.SetText then
                self.Text:SetText(txt)
            end
        end
        return dd
    end

    local btn = CreateFrame("Button", name, parent, "BackdropTemplate")
    btn:SetSize(width, height or 22)
    Theme:ApplyBackdrop(btn, "inset")
    local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", btn, "LEFT", 8, 0)
    lbl:SetPoint("RIGHT", btn, "RIGHT", -22, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    btn._label = lbl

    local arrow = btn:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", btn, "RIGHT", -3, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arrow:SetTexCoord(0.18, 0.82, 0.18, 0.82)

    btn:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                buildMenuFn(root)
            end)
        end
    end)
    function btn:RefreshDropdownLabel()
        local txt = getTextFn()
        if self._scLastLabelText == txt then
            return
        end
        self._scLastLabelText = txt
        self._label:SetText(txt)
    end
    btn:RefreshDropdownLabel()
    return btn
end

local function OpenBulletinHeaderMenu(anchor, headerItem)
    if not (MenuUtil and MenuUtil.CreateContextMenu and headerItem) then return end
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        local lbl = headerItem.bucketLabel or L["Dungeon"]
        root:CreateTitle(lbl)
        if not headerItem.isSectionHeader then
            local isW = LFGFrameTab:IsActivityWatched(headerItem.bucketKey, lbl)
            root:CreateButton(isW and ("|cff3fb950[x]|r " .. L["Watch This Dungeon in Official Chat"]) or L["Watch This Dungeon in Official Chat"], function()
                LFGFrameTab:ToggleActivityWatched(headerItem.bucketKey, lbl)
            end)
            root:CreateButton(L["Filter Only This Activity"], function()
                LFGFrameTab._hasSearchedThisSession = true
                local applied = false
                for _, catId in ipairs(CANONICAL_SEARCH_ORDER) do
                    local opts = GetBrowseActivityOptions(catId)
                    for i = 1, #opts do
                        if opts[i].key == headerItem.bucketKey then
                            LFGFrameTab.categoryFilter = catId
                            wipe(LFGFrameTab.browseActivityFilter)
                            LFGFrameTab.browseActivityFilter[opts[i].key] = opts[i]
                            applied = true
                            break
                        end
                    end
                    if applied then break end
                end
                if not applied then
                    LFGFrameTab.query = lbl
                    if LFGFrameTab.controls and LFGFrameTab.controls.searchBox then
                        LFGFrameTab.controls.searchBox:SetText(lbl)
                    end
                end
                LFGFrameTab.collapsedBuckets[headerItem.bucketKey] = nil
                LFGFrameTab:SaveBrowseFilters()
                LFGFrameTab:TriggerOfficialBrowseSearch(true)
                LFGFrameTab:RefreshData()
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end)
        end
        root:CreateButton(headerItem.isCollapsed and L["Expand Section"] or L["Collapse Section"], function()
            LFGFrameTab.collapsedBuckets[headerItem.bucketKey] = not LFGFrameTab.collapsedBuckets[headerItem.bucketKey]
            LFGFrameTab:RefreshData()
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
        end)
        root:CreateDivider()
        root:CreateButton(L["Expand All Sections"], function()
            wipe(LFGFrameTab.collapsedBuckets)
            LFGFrameTab:RefreshData()
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
        end)
        root:CreateButton(L["Collapse All Sections"], function()
            local rowsSrc = nil
            if LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() and LFGFrameTab.list and type(LFGFrameTab.list.items) == "table" then
                rowsSrc = LFGFrameTab.list.items
            elseif LFGFrameTab.GetSharedBrowseData then
                rowsSrc = LFGFrameTab:GetSharedBrowseData()
            end
            if type(rowsSrc) == "table" then
                for _, rowItem in ipairs(rowsSrc) do
                    if rowItem and rowItem._isBulletinHeader and rowItem.bucketKey then
                        LFGFrameTab.collapsedBuckets[rowItem.bucketKey] = true
                    end
                end
            end
            LFGFrameTab:RefreshData()
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
        end)
        if LFGFrameTab:GetWatchedActivitiesCount() > 0 then
            root:CreateDivider()
            root:CreateButton(L["Clear All Watchers"], function()
                LFGFrameTab:ConfirmClearWatchedActivities()
            end)
        end
    end)
end

local function OpenLfgRowContextMenu(anchor, item)
    if not (MenuUtil and MenuUtil.CreateContextMenu and item) then return end
    if item._isBulletinHeader then
        OpenBulletinHeaderMenu(anchor, item)
        return
    end
    local targetName = item.displayName or item.lookupKey
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        if item.isSelf then
            root:CreateTitle((targetName or L["You"]) .. " (" .. L["You"] .. ")")
            root:CreateButton(L["Edit Listing"], function()
                LFGFrameTab:StartEditListing(item)
            end)
            root:CreateButton(L["Delete Listing"], function()
                if ns.Clan and ns.Clan.ClearMyLFG then
                    ns.Clan:ClearMyLFG(true)
                    ns:Print("%s", L["Your listing has been removed."])
                end
                LFGFrameTab:HandleOwnListingRemoved()
            end)
            return
        end
        if item.secretLeaderName ~= nil or item.isUnknownLeader == true then
            root:CreateTitle(item.activity or L["Official LFG"])
            root:CreateButton(L["Native LFG"], function()
                if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                    if LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() then
                        LFGFrameTab:HideSubPanel(false)
                    end
                    local browseTab = _G.LFGParentFrame.BrowsingTab or _G.LFGParentFrameTab2
                    if browseTab and browseTab.Click then
                        pcall(browseTab.Click, browseTab)
                    elseif _G.LFGParentFrame.UpdateTabs then
                        _G.LFGParentFrame.selectedTab = 2
                        pcall(_G.LFGParentFrame.UpdateTabs, _G.LFGParentFrame)
                    end
                elseif LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() then
                    LFGFrameTab:HideSubPanel(true)
                else
                    ns:Print("%s", L["Press I to open Blizzard's Group Finder and apply directly on the official Browse tab."])
                end
            end)
            return
        end
        root:CreateTitle(targetName or L["Clan & Allied LFG"])
        if targetName then
            local canInviteLfg, invTarget, invBnetId = ResolveLfgInviteTarget(item)
            root:CreateButton(L["Whisper"], function()
                OpenPlayerWhisper(item)
            end)
            root:CreateButton(L["Quick Apply (/w)"], function()
                if item.mode ~= "LFG" and ns.LFG and ns.LFG.ExecuteRowAction then
                    ns.LFG:ExecuteRowAction(item, true)
                    LFGFrameTab:RefreshData()
                    return
                end
                OpenPlayerWhisper(item)
            end)
            if canInviteLfg then
                root:CreateButton(L["Invite to Group"], function()
                    if ns.LFG and ns.LFG.ExecuteRowAction and item.mode == "LFG" then
                        ns.LFG:ExecuteRowAction(item, true)
                    elseif Compat.Invite then
                        Compat.Invite(invTarget, invBnetId)
                    end
                end)
            end
            local bKey, bLbl = ResolveCanonicalActivityBucket(item)
            if bKey and bLbl then
                local isW = LFGFrameTab:IsActivityWatched(bKey, bLbl)
                root:CreateButton(isW and ("|cff3fb950[x]|r " .. L["Watch This Dungeon in Official Chat"]) or L["Watch This Dungeon in Official Chat"], function()
                    LFGFrameTab:ToggleActivityWatched(bKey, bLbl)
                end)
            end
            root:CreateButton(L["Edit Apply Whisper Template (/w)..."], function()
                LFGFrameTab:OpenWhisperTemplateModal()
            end)
            local isTracked = ns.Spotter and ns.Spotter.IsPlayerTracked and ns.Spotter:IsPlayerTracked(targetName, item.guid)
            if isTracked and ns.Spotter and ns.Spotter.UntrackPlayer then
                root:CreateButton(L["Untrack from Radar"], function()
                    ns.Spotter:UntrackPlayer(targetName, item.guid)
                end)
            else
                root:CreateButton(L["Track on Radar"], function()
                    if ns.Spotter and ns.Spotter.TrackPlayer then
                        local hintStance = item.isWatchlist and "WATCHLIST"
                            or (item.isFriend and "FRIEND")
                            or (item.isAllied and "ALLY")
                            or (item.isClan and "SAME")
                            or "WATCHLIST"
                        ns.Spotter:TrackPlayer(targetName, item.guild, item.classFile, item.level, item.guid, hintStance)
                    end
                end)
            end
            local lkOrName = item.lookupKey or targetName
            if ns.SocialPanels and ns.SocialPanels.PopulatePlayerQuickMenu then
                root:CreateDivider()
                ns.SocialPanels:PopulatePlayerQuickMenu(root, {
                    displayName = targetName,
                    lookupKey = lkOrName,
                    guild = item.guild,
                    faction = item.faction,
                    watchlistNote = item.activity or L["Clans & Allies LFG"],
                    includeFavorite = true,
                    includeWatchlist = true,
                    includeCard = true,
                    includeFlags = true,
                    includeIgnore = true,
                    includeDiplomacy = true,
                })
            else
                if not item.isWatchlist and ns.Watchlist and ns.Watchlist.Add then
                    root:CreateButton(L["Add to Watchlist"], function()
                        ns.Watchlist:Add(targetName, item.activity or L["Clans & Allies LFG"])
                    end)
                end
                root:CreateDivider()
                if ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
                    root:CreateButton(L["Edit Social Card"], function()
                        ns.SocialPanels:OpenSocialMetaModal(targetName, lkOrName)
                    end)
                end
                if Store and Store.SetSocialFlag then
                    local curMeta = Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lkOrName)
                    local goodLbl = (curMeta and curMeta.flag == "GOOD") and ("|cff3fb950[x]|r " .. L["Good Partner (+)"]) or L["Good Partner (+)"]
                    root:CreateButton(goodLbl, function()
                        Store:SetSocialFlag(lkOrName, "GOOD")
                    end)
                end
                if ns.SocialPanels and ns.SocialPanels.AppendAvoidMenuItems then
                    ns.SocialPanels:AppendAvoidMenuItems(root, lkOrName, targetName)
                elseif Store and Store.SetSocialFlag then
                    local curMeta = Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lkOrName)
                    local avoidLbl = (curMeta and curMeta.flag == "AVOID") and ("|cffff4d4d[x]|r " .. L["Flag: Avoid"]) or L["Flag: Avoid"]
                    root:CreateButton(avoidLbl, function()
                        Store:SetSocialFlag(lkOrName, "AVOID")
                    end)
                end
            end
            if item.isOfficial or item.sourceType == "OFFICIAL_LFG" then
                root:CreateDivider()
                root:CreateButton(L["Native LFG"], function()
                    if LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() then
                        LFGFrameTab:HideSubPanel(true)
                    elseif _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                        if ns.UI and ns.UI.CloseEmbeddedIfHost then ns.UI:CloseEmbeddedIfHost(_G.LFGParentFrame) end
                    else
                        ns:Print("%s", L["Press I to open Blizzard's Group Finder and apply directly on the official Browse tab."])
                    end
                end)
            end
        end
    end)
end

local function SyncRowSelectionVisuals()
    local list = LFGFrameTab.list
    if not (list and list.rows) then return end
    local selKey = LFGFrameTab.selectedKey
    for _, row in ipairs(list.rows) do
        if row and row.SelectedTex and row:IsShown() then
            if row._item and row._item._isBulletinHeader then
                row.SelectedTex:Hide()
            else
                local rowKey = GetItemIdentityKey(row._item)
                row.SelectedTex:SetShown(selKey ~= nil and rowKey == selKey)
            end
        end
    end
    LFGFrameTab:UpdateBottomButtons()
end

local function IsItemFullForBrowse(item, roleFilter)
    if not item or item.isSelf then
        return false
    end
    if item.mode ~= "LFM" or item.sourceType == "EVENT" then
        return false
    end
    local rf = roleFilter or "ALL"
    if rf == "ANY" then rf = "ALL" end
    if item.maxMembers and item.maxMembers > 0 and item.numMembers and item.numMembers >= item.maxMembers then
        return true
    end
    if (not item.maxMembers) and item.categoryKind == "DUNGEONS" and (item.numMembers or 0) >= 5 then
        return true
    end
    if item.needT == nil and item.needH == nil and item.needD == nil then
        return false
    end
    local nT = math.max(0, item.needT or 0)
    local nH = math.max(0, item.needH or 0)
    local nD = math.max(0, item.needD or 0)
    if nT == 0 and nH == 0 and nD == 0 then
        return true
    end
    if rf == "TANK" and nT == 0 then
        return true
    elseif rf == "HEALER" and nH == 0 then
        return true
    elseif rf == "DPS" and nD == 0 then
        return true
    elseif rf == "MINE" then
        local rec = (ns.Clan and ns.Clan.GetRecommendedRolesForCharacter) and ns.Clan:GetRecommendedRolesForCharacter() or nil
        local r = rec and rec.recommended
        if r then
            local canFit = (r.TANK == true and nT > 0) or (r.HEALER == true and nH > 0) or (r.DPS == true and nD > 0)
            if not canFit then
                return true
            end
        end
    end
    return false
end

local function CompareBulletinBuckets(a, b)
    local aSelf, bSelf = (a.selfHere == true), (b.selfHere == true)
    if aSelf ~= bSelf then return aSelf end
    local pinnedBucketOrder = LFGFrameTab._activeBulletinPinnedBuckets
    if type(pinnedBucketOrder) == "table" then
        local pa = pinnedBucketOrder[a.bucketKey]
        local pb = pinnedBucketOrder[b.bucketKey]
        if (pa ~= nil) ~= (pb ~= nil) then
            return pa ~= nil
        end
        if pa ~= nil and pb ~= nil and pa ~= pb then
            return pa < pb
        end
    end
    local aWatch, bWatch = (a.isWatched == true), (b.isWatched == true)
    if aWatch ~= bWatch then return aWatch end
    if a.catOrder ~= b.catOrder then return a.catOrder < b.catOrder end
    if a.minLvl ~= b.minLvl then return a.minLvl < b.minLvl end
    return tostring(a.bucketLabel or "") < tostring(b.bucketLabel or "")
end

local function BuildBulletinBoardRows(filteredRows, collapsedBuckets, pendingItem, separateSoloSection, pinnedBucketOrder)
    local pools = LFGFrameTab._bullPools
    if not pools then
        pools = {
            bucketsByKey = {},
            bucketList = {},
            soloPlayers = {},
            bucketSlotPool = {},
            headerSlotPool = {},
            out = {},
        }
        LFGFrameTab._bullPools = pools
    end
    local bucketsByKey = pools.bucketsByKey
    local bucketList = pools.bucketList
    local soloPlayers = pools.soloPlayers
    local bucketSlotPool = pools.bucketSlotPool
    local headerSlotPool = pools.headerSlotPool
    local out = pools.out
    wipe(bucketsByKey)
    wipe(bucketList)
    wipe(soloPlayers)
    wipe(out)
    local bPoolIdx = 0
    local hPoolIdx = 0
    local collapsed = type(collapsedBuckets) == "table" and collapsedBuckets or {}
    for _, item in ipairs(filteredRows) do
        if separateSoloSection and item.mode == "LFG" and item.sourceType ~= "EVENT" then
            soloPlayers[#soloPlayers + 1] = item
            if pendingItem and item == pendingItem then
                collapsed["__sec_players"] = nil
            end
        else
            local bKey, bLabel, bMin, bMax, bCatOrd = ResolveCanonicalActivityBucket(item)
            if pendingItem and item == pendingItem and bKey then
                collapsed[bKey] = nil
            end
            local b = bucketsByKey[bKey]
            if not b then
                bPoolIdx = bPoolIdx + 1
                b = bucketSlotPool[bPoolIdx]
                if not b then
                    b = { items = {} }
                    bucketSlotPool[bPoolIdx] = b
                else
                    wipe(b.items)
                end
                b.bucketKey = bKey
                b.bucketLabel = bLabel or L["Custom"]
                b.minLvl = bMin or 999
                b.maxLvl = bMax or 999
                b.catOrder = bCatOrd or 6
                b.trustedCount = 0
                b.watchCount = 0
                b.clanCount = 0
                b.allyCount = 0
                b.enemyCount = 0
                b.avoidCount = 0
                b.needT = 0
                b.needH = 0
                b.needD = 0
                b.selfHere = false
                b.lockoutInfo = nil
                b.isWatched = LFGFrameTab:IsActivityWatched(bKey, bLabel)
                bucketsByKey[bKey] = b
                bucketList[#bucketList + 1] = b
            end
            b.items[#b.items + 1] = item
            if item.isSelf == true then
                b.selfHere = true
            end
            if not b.lockoutInfo and item._lockoutInfo then
                b.lockoutInfo = item._lockoutInfo
            end
            if item.isTrusted or item.sourceType == "CLAN" or item.sourceType == "ALLY" or item.sourceType == "FRIEND" or item.sourceType == "EVENT" or item._isGoodFlag then
                b.trustedCount = b.trustedCount + 1
            end
            if item.isWatchlist or item.hasFriendOrWatchlistSignup then
                b.watchCount = b.watchCount + 1
            end
            if item.isClan then
                b.clanCount = b.clanCount + 1
            end
            if item.isAllied then
                b.allyCount = b.allyCount + 1
            end
            if item.isEnemyGuild then
                b.enemyCount = b.enemyCount + 1
            end
            local itemAvoidMeta = (item._isAvoidFlag == nil and not item.hasAvoidSignup and Store)
                and ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(item.lookupKey or item.displayName))
                    or (Store.GetSocialMeta and Store:GetSocialMeta(item.lookupKey or item.displayName))) or nil
            if item._isAvoidFlag or item.hasAvoidSignup or (itemAvoidMeta and itemAvoidMeta.flag == "AVOID") then
                b.avoidCount = b.avoidCount + 1
            end
            if item.mode == "LFM" and item.sourceType ~= "EVENT" then
                b.needT = b.needT + math.max(0, item.needT or 0)
                b.needH = b.needH + math.max(0, item.needH or 0)
                b.needD = b.needD + math.max(0, item.needD or 0)
            end
        end
    end

    LFGFrameTab._activeBulletinPinnedBuckets = pinnedBucketOrder
    table.sort(bucketList, CompareBulletinBuckets)
    LFGFrameTab._activeBulletinPinnedBuckets = nil

    for bi = 1, #bucketList do
        local b = bucketList[bi]
        local isCollapsed = (collapsed[b.bucketKey] == true)
        hPoolIdx = hPoolIdx + 1
        local hdr = headerSlotPool[hPoolIdx]
        if not hdr then
            hdr = {}
            headerSlotPool[hPoolIdx] = hdr
        end
        hdr._isBulletinHeader = true
        hdr.isSectionHeader = nil
        hdr.sectionKind = nil
        hdr.bucketKey = b.bucketKey
        hdr.bucketLabel = b.bucketLabel
        hdr.minLvl = b.minLvl
        hdr.maxLvl = b.maxLvl
        hdr.catOrder = b.catOrder
        hdr.groupCount = #b.items
        hdr.trustedCount = b.trustedCount
        hdr.watchCount = b.watchCount
        hdr.clanCount = b.clanCount
        hdr.allyCount = b.allyCount
        hdr.enemyCount = b.enemyCount
        hdr.avoidCount = b.avoidCount
        hdr.needT = b.needT
        hdr.needH = b.needH
        hdr.needD = b.needD
        hdr.isWatched = b.isWatched
        hdr.isCollapsed = isCollapsed
        hdr._lockoutInfo = b.lockoutInfo
        out[#out + 1] = hdr
        if not isCollapsed then
            for ii = 1, #b.items do
                out[#out + 1] = b.items[ii]
            end
        end
    end
    if separateSoloSection and #soloPlayers > 0 then
        local isCol = (collapsed["__sec_players"] == true)
        hPoolIdx = hPoolIdx + 1
        local pHdr = headerSlotPool[hPoolIdx]
        if not pHdr then
            pHdr = {}
            headerSlotPool[hPoolIdx] = pHdr
        end
        pHdr._isBulletinHeader = true
        pHdr.isSectionHeader = true
        pHdr.sectionKind = "PLAYERS"
        pHdr.bucketKey = "__sec_players"
        pHdr.bucketLabel = L["Players Looking"]
        pHdr.groupCount = #soloPlayers
        pHdr.isCollapsed = isCol
        pHdr.trustedCount = nil
        pHdr.watchCount = nil
        pHdr.clanCount = nil
        pHdr.allyCount = nil
        pHdr.enemyCount = nil
        pHdr.avoidCount = nil
        pHdr.needT = nil
        pHdr.needH = nil
        pHdr.needD = nil
        pHdr.isWatched = nil
        pHdr._lockoutInfo = nil
        out[#out + 1] = pHdr
        if not isCol then
            for si = 1, #soloPlayers do
                out[#out + 1] = soloPlayers[si]
            end
        end
    end
    return out
end

local function BuildGroupedTypeSectionRows(filteredRows, collapsedBuckets, pendingItem)
    local pools = LFGFrameTab._secGrpPools
    if not pools then
        pools = {
            groupItems = {},
            playerItems = {},
            out = {},
            groupHeader = { _isBulletinHeader = true, isSectionHeader = true, sectionKind = "GROUPS", bucketKey = "__sec_groups" },
            playerHeader = { _isBulletinHeader = true, isSectionHeader = true, sectionKind = "PLAYERS", bucketKey = "__sec_players" },
        }
        LFGFrameTab._secGrpPools = pools
    end
    local groupItems = pools.groupItems
    local playerItems = pools.playerItems
    local out = pools.out
    wipe(groupItems)
    wipe(playerItems)
    wipe(out)
    local needT, needH, needD = 0, 0, 0
    local collapsed = type(collapsedBuckets) == "table" and collapsedBuckets or {}
    for _, item in ipairs(filteredRows) do
        if item.mode == "LFG" and item.sourceType ~= "EVENT" then
            playerItems[#playerItems + 1] = item
            if pendingItem and item == pendingItem then
                collapsed["__sec_players"] = nil
            end
        else
            groupItems[#groupItems + 1] = item
            needT = needT + math.max(0, item.needT or 0)
            needH = needH + math.max(0, item.needH or 0)
            needD = needD + math.max(0, item.needD or 0)
            if pendingItem and item == pendingItem then
                collapsed["__sec_groups"] = nil
            end
        end
    end
    if #groupItems == 0 then
        return playerItems
    end
    if #playerItems == 0 then
        return groupItems
    end
    if #groupItems > 0 then
        local isCol = (collapsed["__sec_groups"] == true)
        local gHdr = pools.groupHeader
        gHdr.bucketLabel = L["Groups"]
        gHdr.groupCount = #groupItems
        gHdr.needT = needT
        gHdr.needH = needH
        gHdr.needD = needD
        gHdr.isCollapsed = isCol
        out[#out + 1] = gHdr
        if not isCol then
            for i = 1, #groupItems do out[#out + 1] = groupItems[i] end
        end
    end
    if #playerItems > 0 then
        local isCol = (collapsed["__sec_players"] == true)
        local pHdr = pools.playerHeader
        pHdr.bucketLabel = L["Players Looking"]
        pHdr.groupCount = #playerItems
        pHdr.isCollapsed = isCol
        out[#out + 1] = pHdr
        if not isCol then
            for i = 1, #playerItems do out[#out + 1] = playerItems[i] end
        end
    end
    return out
end

local function AppendLfgMembersTooltip(tooltip, it)
    if not (tooltip and type(it) == "table") then return end
    if it.guildMemberNames and it.guildMemberNames ~= "" then
        tooltip:AddLine(L["Guild in group"] .. ": " .. it.guildMemberNames, 1.0, 0.82, 0.25, true)
    elseif (it.numGuildMates or 0) > 0 then
        tooltip:AddLine(L["Guild in group"] .. ": " .. tostring(it.numGuildMates), 1.0, 0.82, 0.25)
    end
    if it.alliedMemberNames and it.alliedMemberNames ~= "" then
        tooltip:AddLine(L["Allies in group"] .. ": " .. it.alliedMemberNames, 0.30, 0.92, 0.52, true)
    end
    if it.friendMemberNames and it.friendMemberNames ~= "" then
        tooltip:AddLine(L["Friends in group"] .. ": " .. it.friendMemberNames, 0.45, 0.82, 1.0, true)
    elseif ((it.numBNetFriends or 0) + (it.numCharFriends or 0)) > 0 then
        tooltip:AddLine(L["Friends in group"] .. ": " .. tostring((it.numBNetFriends or 0) + (it.numCharFriends or 0)), 0.45, 0.82, 1.0)
    end
    local wNames = (it.watchlistMemberNames and it.watchlistMemberNames ~= "") and it.watchlistMemberNames or it.friendOrWatchlistNames
    if wNames and wNames ~= "" then
        tooltip:AddLine(L["In group"] .. ": " .. wNames, 1.0, 0.72, 0.30, true)
    end
    if it.hasGoodPartnerSignup and it.goodPartnerNames and it.goodPartnerNames ~= "" then
        tooltip:AddLine(L["Good Partner (+)"] .. ": " .. it.goodPartnerNames, 0.25, 0.92, 0.50, true)
    end
    if it.hasAvoidSignup and it.avoidSignupNames and it.avoidSignupNames ~= "" then
        tooltip:AddLine(L["Avoid in group"] .. ": " .. it.avoidSignupNames, 1.0, 0.35, 0.35, true)
        if Store and Store.GetResolvedSocialMeta then
            for nm in tostring(it.avoidSignupNames):gmatch("[^,]+") do
                local trimmed = nm:match("^%s*(.-)%s*$")
                if trimmed and trimmed ~= "" then
                    local am = Store:GetResolvedSocialMeta(trimmed)
                    if am and am.flag == "AVOID" and type(am.note) == "string" and am.note ~= "" then
                        tooltip:AddLine("  " .. trimmed .. " — " .. L["Reason:"] .. " " .. am.note, 1.0, 0.72, 0.46, true)
                    end
                end
            end
        end
    end
    if it.enemyGuildNames and it.enemyGuildNames ~= "" then
        tooltip:AddLine(L["Enemy guild in group"] .. ": " .. it.enemyGuildNames, 1.0, 0.32, 0.32, true)
    end
    if it.newPlayerFriendly then
        tooltip:AddLine(L["New Player Friendly"], 0.28, 0.95, 0.42)
    end
    local membersList = (ns.Clan and ns.Clan.GetOfficialGroupMembersForTooltip)
        and ns.Clan:GetOfficialGroupMembersForTooltip(it)
        or it.members
    if type(membersList) == "table" and #membersList > 0 then
        tooltip:AddLine(" ")
        tooltip:AddLine(L["Group Members"] .. ":", 0.86, 0.78, 0.52)
        for mi = 1, math.min(#membersList, 12) do
            local m = membersList[mi]
            if type(m) == "table" and m.name then
                local hex = (Compat.ClassHex and m.classFile and Compat.ClassHex(m.classFile)) or "|cffe8ecf2"
                local leadStr = m.isLeader and "|cffffd200*|r " or ""
                local lvlStr = (m.level and m.level > 0) and (" " .. L["Lv %d"]:format(m.level)) or ""
                local rTag = ""
                if m.role == "TANK" then rTag = " [T]"
                elseif m.role == "HEALER" then rTag = " [H]"
                elseif m.role == "DAMAGER" or m.role == "DPS" then rTag = " [D]" end
                local sTag = m.tag and (" |cffffd24d[" .. m.tag .. "]|r") or ""
                tooltip:AddLine(string.format("  %s%s%s|r|cff9aa6b8%s%s|r%s", leadStr, hex, m.name, lvlStr, rTag, sTag), 0.92, 0.94, 0.98)
            end
        end
    end
end

local ROLE_ATLAS_CANDIDATES = {
    TANK = { "groupfinder-icon-role-large-tank", "groupfinder-icon-role-styled-tank" },
    HEALER = { "groupfinder-icon-role-large-heal", "groupfinder-icon-role-large-healer", "groupfinder-icon-role-styled-healer" },
    DPS = { "groupfinder-icon-role-large-dps", "groupfinder-icon-role-styled-dps" },
}

local function SetRoleSlotTexture(tex, roleId, fallbackTex)
    if not tex then return end
    local candidates = ROLE_ATLAS_CANDIDATES[roleId]
    if candidates then
        for _, atlasName in ipairs(candidates) do
            if HasAtlas(atlasName) then
                tex:SetAtlas(atlasName, false)
                tex:SetTexCoord(0, 1, 0, 1)
                return
            end
        end
    end
    tex:SetTexture(fallbackTex or "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
    if roleId == "TANK" then
        tex:SetTexCoord(2 / 64, 17 / 64, 24 / 64, 39 / 64)
    elseif roleId == "HEALER" then
        tex:SetTexCoord(22 / 64, 37 / 64, 3 / 64, 18 / 64)
    else
        tex:SetTexCoord(22 / 64, 37 / 64, 24 / 64, 39 / 64)
    end
end

local function CreateLfgRow(parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(74)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local cardBg = row:CreateTexture(nil, "BACKGROUND", nil, 0)
    cardBg:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -2)
    cardBg:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    cardBg:SetColorTexture(0.08, 0.085, 0.10, 0.92)
    cardBg:Hide()
    row.cardBg = cardBg

    local cardGlow = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    cardGlow:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -3)
    cardGlow:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, 2)
    cardGlow:Hide()
    row.cardGlow = cardGlow

    local topRim = row:CreateTexture(nil, "ARTWORK", nil, 1)
    topRim:SetHeight(1)
    topRim:SetPoint("TOPLEFT", row, "TOPLEFT", 5, -3)
    topRim:SetPoint("TOPRIGHT", row, "TOPRIGHT", -5, -3)
    topRim:SetColorTexture(0.85, 0.70, 0.36, 0.20)
    row.topRim = topRim

    if HasAtlas("groupfinder-highlightbar") then
        local bgTex = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        bgTex:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -2)
        bgTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 0)
        bgTex:SetAtlas("groupfinder-highlightbar", false)
        row.nativeBgTex = bgTex
    elseif HasAtlas("common-button-list-large") then
        local bgTex = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        bgTex:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -2)
        bgTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 0)
        bgTex:SetAtlas("common-button-list-large", false)
        row.nativeBgTex = bgTex
    end

    row.SelfTex = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    row.SelfTex:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -3)
    row.SelfTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    if HasAtlas("groupfinder-highlightbar-green") then
        row.SelfTex:SetAtlas("groupfinder-highlightbar-green", false)
        row.SelfTex:SetAlpha(0.32)
    else
        row.SelfTex:SetColorTexture(0.18, 0.72, 0.36, 0.14)
    end
    row.SelfTex:Hide()

    local headerMarble = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    headerMarble:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -3)
    headerMarble:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    headerMarble:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
    headerMarble:SetTexCoord(0.06, 0.94, 0.22, 0.58)
    headerMarble:SetVertexColor(0.36, 0.28, 0.18, 0.55)
    headerMarble:Hide()
    row.headerMarble = headerMarble

    row.headerAccentTex = row:CreateTexture(nil, "BACKGROUND", nil, 3)
    row.headerAccentTex:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -3)
    row.headerAccentTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    row.headerAccentTex:SetColorTexture(0.20, 0.15, 0.08, 0.92)
    row.headerAccentTex:Hide()

    row.relStripe = row:CreateTexture(nil, "OVERLAY", nil, 3)
    row.relStripe:SetWidth(3)
    row.relStripe:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -4)
    row.relStripe:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 4, 3)
    row.relStripe:Hide()

    row.SelectedTex = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.SelectedTex:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -3)
    row.SelectedTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    if HasAtlas("groupfinder-highlightbar-yellow") then
        row.SelectedTex:SetAtlas("groupfinder-highlightbar-yellow", false)
        row.SelectedTex:SetBlendMode("ADD")
    else
        row.SelectedTex:SetColorTexture(1.0, 0.82, 0.15, 0.28)
    end
    row.SelectedTex:Hide()

    if row.SelectedTex then
        row.SelectedTex:SetDrawLayer("OVERLAY", 2)
    end
    row.zebraTex = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.zebraTex:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -2)
    row.zebraTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    row.zebraTex:SetColorTexture(0.12, 0.13, 0.16, 0.24)
    row.zebraTex:Hide()

    local bottomRule = row:CreateTexture(nil, "ARTWORK", nil, 0)
    bottomRule:SetHeight(1)
    bottomRule:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 5, 1)
    bottomRule:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -5, 1)
    bottomRule:SetColorTexture(0.45, 0.40, 0.32, 0.22)

    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -3)
    row.hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 1)
    if HasAtlas("groupfinder-highlightbar-blue") then
        row.hl:SetAtlas("groupfinder-highlightbar-blue", false)
        row.hl:SetBlendMode("ADD")
    else
        row.hl:SetColorTexture(0.35, 0.72, 1.0, 0.22)
    end

    row.partyIcon = row:CreateTexture(nil, "ARTWORK")
    row.partyIcon:SetSize(16, 16)
    row.partyIcon:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -28)
    if HasAtlas("groupfinder-icon-leader") then
        row.partyIcon:SetAtlas("groupfinder-icon-leader", false)
    else
        row.partyIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    end

    row.nameFs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.nameFs:SetPoint("TOPLEFT", row, "TOPLEFT", 30, -29)
    row.nameFs:SetJustifyH("LEFT")
    row.nameFs:SetWordWrap(false)

    row.levelFs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.levelFs:SetPoint("LEFT", row.nameFs, "RIGHT", 5, 0)
    row.levelFs:SetJustifyH("LEFT")
    row.levelFs:SetWordWrap(false)
    row.levelFs:SetTextColor(0.86, 0.90, 0.95, 1)

    row.classIcon = row:CreateTexture(nil, "ARTWORK")
    row.classIcon:SetSize(16, 16)
    row.classIcon:SetPoint("LEFT", row.levelFs, "RIGHT", 4, 0)
    row.classIcon:Hide()

    row.infoBadges = {}
    for bi = 1, 6 do
        local bf = CreateFrame("Frame", nil, row)
        bf:SetSize(14, 14)
        bf:SetFrameLevel((row:GetFrameLevel() or 2) + 2)
        bf:EnableMouse(true)
        if bf.SetMouseClickEnabled then
            pcall(bf.SetMouseClickEnabled, bf, false)
        else
            bf:SetScript("OnMouseUp", function(_, btn)
                local onClick = row:GetScript("OnClick")
                if onClick then onClick(row, btn) end
            end)
        end
        local bTex = bf:CreateTexture(nil, "ARTWORK", nil, 4)
        bTex:SetAllPoints(bf)
        bf.tex = bTex
        bf:SetScript("OnEnter", function(selfBadge)
            if not selfBadge._tipTitle then return end
            GameTooltip:SetOwner(selfBadge, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            local tc = selfBadge._tipColor or { 1.0, 0.82, 0.25 }
            GameTooltip:SetText(selfBadge._tipTitle, tc[1], tc[2], tc[3])
            if selfBadge._tipDesc and selfBadge._tipDesc ~= "" then
                GameTooltip:AddLine(selfBadge._tipDesc, 0.90, 0.92, 0.96, true)
            end
            GameTooltip:Show()
        end)
        bf:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        bf:Hide()
        row.infoBadges[bi] = bf
    end

    row.badgeFs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.badgeFs:SetPoint("LEFT", row.classIcon, "RIGHT", 4, 0)
    row.badgeFs:SetPoint("RIGHT", row, "RIGHT", -110, 0)
    row.badgeFs:SetJustifyH("LEFT")
    row.badgeFs:SetWordWrap(false)

    -- Rightmost 1-click row action button (Ask-to-Join + green check / Invite / Delist)
    row.actionBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    row.actionBtn:SetSize(32, 32)
    row.actionBtn:SetFrameLevel((row:GetFrameLevel() or 2) + 3)
    row.actionBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(row.actionBtn, "inset")
    end
    local actHl = row.actionBtn:CreateTexture(nil, "HIGHLIGHT")
    actHl:SetAllPoints()
    actHl:SetColorTexture(1.0, 0.85, 0.25, 0.24)
    local actIcon = row.actionBtn:CreateTexture(nil, "ARTWORK")
    actIcon:SetSize(22, 22)
    actIcon:SetPoint("CENTER")
    row.actionBtn.Icon = actIcon
    row.actionBtn:SetScript("OnMouseDown", function(selfBtn)
        if selfBtn.Icon then selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", -1, -1) end
    end)
    row.actionBtn:SetScript("OnMouseUp", function(selfBtn)
        if selfBtn.Icon then selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", 0, 0) end
    end)
    row.actionBtn:HookScript("OnLeave", function(selfBtn)
        if selfBtn.Icon then selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", 0, 0) end
    end)
    row.actionBtn:HookScript("OnHide", function(selfBtn)
        if selfBtn.Icon then selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", 0, 0) end
    end)
    local actCheck = row.actionBtn:CreateTexture(nil, "OVERLAY")
    actCheck:SetSize(14, 14)
    actCheck:SetPoint("BOTTOMRIGHT", row.actionBtn, "BOTTOMRIGHT", 2, -2)
    if HasAtlas("groupfinder-icon-greencheckmark") then
        actCheck:SetAtlas("groupfinder-icon-greencheckmark", false)
    else
        actCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    end
    actCheck:Hide()
    row.actionBtn.Check = actCheck
    row.actionBtn:SetScript("OnClick", function(selfBtn)
        local r = selfBtn:GetParent()
        local it = r and r._item
        if not it or it._isBulletinHeader then return end
        if it.secretLeaderName ~= nil or it.isUnknownLeader == true then
            if LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() then
                LFGFrameTab:HideSubPanel(true)
            elseif _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                if ns.UI and ns.UI.CloseEmbeddedIfHost then ns.UI:CloseEmbeddedIfHost(_G.LFGParentFrame) end
            else
                ns:Print("%s", L["Press I to open Blizzard's Group Finder and apply directly on the official Browse tab."])
            end
            return
        end
        if ns.LFG and ns.LFG.ExecuteRowAction then
            ns.LFG:ExecuteRowAction(it, true)
            LFGFrameTab:RefreshData()
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
        end
    end)
    row.actionBtn:SetScript("OnEnter", function(selfBtn)
        local r = selfBtn:GetParent()
        local it = r and r._item
        if not it then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        if it.isSelf then
            GameTooltip:SetText(L["Delist Listing"], 1.0, 0.35, 0.35)
        elseif it.secretLeaderName ~= nil or it.isUnknownLeader == true then
            GameTooltip:SetText(L["Open Official LFG Window"], 1.0, 0.82, 0.25)
        elseif it.mode == "LFG" and it.sourceType ~= "EVENT" then
            GameTooltip:SetText(L["Invite to Group"], 0.35, 0.92, 0.50)
            if ns.db and ns.db.settings and ns.db.settings.lfgInviteAutoWhisper ~= false then
                GameTooltip:AddLine(L["Invites and sends your invite whisper template."], 0.85, 0.90, 0.95, true)
            end
        elseif ns.LFG and ns.LFG.IsAsked and ns.LFG:IsAsked(it) then
            GameTooltip:SetText(L["Asked to Join"], 0.35, 0.92, 0.50)
            GameTooltip:AddLine(L["You already whispered this group in this session. Click to message again."], 0.85, 0.90, 0.95, true)
        else
            GameTooltip:SetText(L["Ask to Join (/w)"], 1.0, 0.85, 0.25)
            GameTooltip:AddLine(L["Sends or prepares your Apply Whisper Template right now."], 0.85, 0.90, 0.95, true)
        end
        GameTooltip:Show()
    end)
    row.actionBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Right-aligned native Role Slot Pool (Line 1, crisp 20x20 grid left of actionBtn)
    row.roleIcons = {}
    for ri = 5, 1, -1 do
        local ico = row:CreateTexture(nil, "ARTWORK")
        ico:SetSize(20, 20)
        ico:SetPoint("CENTER", row.actionBtn, "LEFT", -14 - ((5 - ri) * 21), 20)
        row.roleIcons[ri] = ico
    end
    row.tankIcon = row.roleIcons[1]
    row.healerIcon = row.roleIcons[2]
    row.dpsIcon = row.roleIcons[5]

    -- Right-aligned Member Class Icons (Line 3 right side, left of actionBtn)
    row.memberClassIcons = {}
    local prevClsIcon = nil
    for ci = 1, 5 do
        local cIco = row:CreateTexture(nil, "ARTWORK")
        cIco:SetSize(17, 17)
        if not prevClsIcon then
            cIco:SetPoint("RIGHT", row.actionBtn, "LEFT", -6, -19)
        else
            cIco:SetPoint("RIGHT", prevClsIcon, "LEFT", -2, 0)
        end
        cIco:Hide()
        row.memberClassIcons[ci] = cIco
        prevClsIcon = cIco
    end

    row.activityFs = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.activityFs:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -7)
    row.activityFs:SetPoint("RIGHT", row.actionBtn, "LEFT", -8, 0)
    row.activityFs:SetJustifyH("LEFT")
    row.activityFs:SetWordWrap(false)

    row.metaFs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.metaFs:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -50)
    row.metaFs:SetPoint("RIGHT", row.actionBtn, "LEFT", -8, 0)
    row.metaFs:SetJustifyH("LEFT")
    row.metaFs:SetWordWrap(false)
    row._scCustomBackdrop = true

    row:SetScript("OnClick", function(selfRow, btn)
        local it = selfRow._item
        if not it then return end
        if it._isBulletinHeader then
            if btn == "RightButton" then
                OpenBulletinHeaderMenu(selfRow, it)
            else
                LFGFrameTab.collapsedBuckets[it.bucketKey] = not LFGFrameTab.collapsedBuckets[it.bucketKey]
                LFGFrameTab:RefreshData(true)
                LFGFrameTab._lastDirectRefreshAt = (GetTime and GetTime()) or 0
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
            return
        end
        LFGFrameTab.selectedKey = GetItemIdentityKey(it)
        LFGFrameTab.selectedItem = it
        SyncRowSelectionVisuals()
        LFGFrameTab:UpdateBottomButtons()
        if btn == "RightButton" then
            OpenLfgRowContextMenu(selfRow, it)
        end
    end)

    row:SetScript("OnDoubleClick", function(selfRow, btn)
        if btn ~= "LeftButton" then return end
        local it = selfRow._item
        if not it or it._isBulletinHeader then return end
        if it.isSelf then
            LFGFrameTab:StartEditListing(it)
            return
        end
        if it.secretLeaderName ~= nil or it.isUnknownLeader == true then
            if LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() then
                LFGFrameTab:HideSubPanel(true)
            elseif _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                if ns.UI and ns.UI.CloseEmbeddedIfHost then ns.UI:CloseEmbeddedIfHost(_G.LFGParentFrame) end
            else
                ns:Print("%s", L["Press I to open Blizzard's Group Finder and apply directly on the official Browse tab."])
            end
            return
        end
        OpenPlayerWhisper(it)
    end)

    row:SetScript("OnEnter", function(selfRow)
        local it = selfRow._item
        if not it then return end
        if it._isBulletinHeader then
            GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            local lvlSpan = (it.minLvl and it.minLvl < 900 and it.maxLvl and it.maxLvl < 900)
                and string.format(" [%d-%d]", it.minLvl, it.maxLvl) or ""
            GameTooltip:AddLine((it.bucketLabel or L["Dungeon"]) .. lvlSpan, 1.0, 0.82, 0.25)
            local gLbl = (it.groupCount == 1) and L["%d group"]:format(1) or L["%d groups"]:format(it.groupCount or 0)
            GameTooltip:AddLine(gLbl, 0.35, 0.90, 0.55)
            if (it.needT or 0) > 0 or (it.needH or 0) > 0 or (it.needD or 0) > 0 then
                GameTooltip:AddLine(string.format("%s: %d %s · %d %s · %d %s", L["Open Slots"], it.needT or 0, L["Tank"], it.needH or 0, L["Healer"], it.needD or 0, L["DPS"]), 0.85, 0.90, 0.96)
            end
            if it.isWatched then
                GameTooltip:AddLine(L["Watched in Official Chat — matching groups print clickable alerts directly in chat."], 0.35, 0.92, 0.55, true)
            end
            if it._lockoutInfo then
                local lk = it._lockoutInfo
                local prog = (lk.numEncounters and lk.numEncounters > 0) and string.format("%d/%d", lk.encounterProgress or 0, lk.numEncounters) or L["Saved"]
                local resetStr = (Compat.FormatDurationShort and Compat.FormatDurationShort(lk.reset or 0)) or L["Saved"]
                GameTooltip:AddLine(string.format(L["Saved Lockout: %s (%s · %s)"], lk.name or "?", prog, resetStr), 1.0, 0.62, 0.24, true)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Click: Expand / Collapse  |  Right-click: Watch in Chat"], 0.65, 0.72, 0.80, true)
            GameTooltip:Show()
            return
        end
        GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        if it.secretLeaderName ~= nil then
            GameTooltip:AddLine(it.secretLeaderName, 1, 1, 1)
        else
            local cHex = (Compat.ClassHex and it.classFile and Compat.ClassHex(it.classFile)) or "|cffffd200"
            local lvlSuffix = (it.level and it.level > 0) and (" |cffb8c0cc" .. L["Lv %d"]:format(it.level) .. "|r") or ""
            GameTooltip:AddLine(cHex .. (it.displayName or "?") .. "|r" .. lvlSuffix, 1, 1, 1)
        end
        if it.guild and it.guild ~= "" then
            GameTooltip:AddLine("<" .. it.guild .. ">", 0.55, 0.85, 1.0)
        end
        local tags = {}
        local tipMeta = Store and ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(it.lookupKey or it.displayName))
            or (Store.GetSocialMeta and Store:GetSocialMeta(it.lookupKey or it.displayName))) or nil
        if (tipMeta and tipMeta.flag == "AVOID") or it._isAvoidFlag or it.hasAvoidSignup then
            tags[#tags + 1] = L["AVOID"]
        end
        if it.isEnemyGuild then tags[#tags + 1] = L["Enemy Guild"] end
        if it.isWatchlist or it.hasFriendOrWatchlistSignup then tags[#tags + 1] = L["WATCHLIST"] end
        if it.isFriend then tags[#tags + 1] = L["FRIEND"] end
        if it.isAllied then tags[#tags + 1] = L["Allied Guild"] elseif it.isClan then tags[#tags + 1] = L["Guild Member"] end
        if it.sourceType == "PUBLIC_CHAT" then tags[#tags + 1] = L["Global Chat"] end
        if it.hasAddon then tags[#tags + 1] = "SocialCentral [SC]" end
        if #tags > 0 then
            GameTooltip:AddLine(table.concat(tags, " · "), 1.0, 0.82, 0.25, true)
        end
        if tipMeta and tipMeta.flag == "AVOID" then
            local blkTip = Store and Store.GetBlockDetails and Store:GetBlockDetails(it.lookupKey or it.displayName, L, it.displayName) or nil
            local avReason = (blkTip and blkTip.reasonAndNote and blkTip.reasonAndNote ~= "") and blkTip.reasonAndNote
                or ((tipMeta.note and tipMeta.note ~= "") and tipMeta.note or nil)
            if avReason then
                GameTooltip:AddLine("|cffff4d4d[!] " .. L["AVOID"] .. "|r — " .. L["Reason:"] .. " " .. avReason, 1.0, 0.78, 0.50, true)
            end
            if blkTip and blkTip.dateWithRelText and blkTip.dateWithRelText ~= "" then
                GameTooltip:AddLine(L["Blocked on:"] .. " " .. blkTip.dateWithRelText, 0.90, 0.74, 0.74, true)
            end
        elseif it.hasAvoidSignup and it.avoidSignupNames and it.avoidSignupNames ~= "" and Store and Store.GetResolvedSocialMeta then
            for nm in tostring(it.avoidSignupNames):gmatch("[^,]+") do
                local trimmed = nm:match("^%s*(.-)%s*$")
                if trimmed and trimmed ~= "" then
                    local am = Store:GetResolvedSocialMeta(trimmed)
                    if am and am.flag == "AVOID" and type(am.note) == "string" and am.note ~= "" then
                        GameTooltip:AddLine("|cffff4d4d[!] " .. trimmed .. "|r — " .. L["Reason:"] .. " " .. am.note, 1.0, 0.78, 0.50, true)
                    end
                end
            end
        end
        if it.activityAllNames and it.activityAllNames ~= "" and it.activityAllNames ~= it.activity then
            GameTooltip:AddLine(it.activityAllNames, 0.35, 0.90, 0.55, true)
        elseif it.activity and it.activity ~= "" then
            GameTooltip:AddLine(it.activity, 0.35, 0.90, 0.55, true)
        end
        if it.numMembers and it.numMembers > 0 then
            local mTxt = (it.maxMembers and it.maxMembers > 0)
                and string.format(L["Members: %d/%d"], it.numMembers, it.maxMembers)
                or string.format(L["Members: %d"], it.numMembers)
            if it.needT ~= nil or it.needH ~= nil or it.needD ~= nil then
                local needParts = {}
                if (it.needT or 0) > 0 then needParts[#needParts + 1] = string.format("%d %s", it.needT, L["Tank"]) end
                if (it.needH or 0) > 0 then needParts[#needParts + 1] = string.format("%d %s", it.needH, L["Healer"]) end
                if (it.needD or 0) > 0 then needParts[#needParts + 1] = string.format("%d %s", it.needD, L["DPS"]) end
                if #needParts > 0 then
                    mTxt = mTxt .. "  ·  " .. table.concat(needParts, ", ")
                end
            end
            GameTooltip:AddLine(mTxt, 0.85, 0.90, 0.98)
        end
        if it.note and it.note ~= "" then
            GameTooltip:AddLine(it.note, 0.85, 0.85, 0.85, true)
        end
        if it.voiceChat and it.voiceChat ~= "" then
            GameTooltip:AddLine(string.format("%s: %s", _G.VOICE_CHAT or L["Voice Chat"], it.voiceChat), 0.85, 0.88, 0.94, true)
        end
        if it.ilvl and it.ilvl > 0 then
            GameTooltip:AddLine(L["Item Level: %d"]:format(it.ilvl), 1.0, 0.85, 0.35)
        end
        if it.area and it.area ~= "" and it.mode == "LFG" then
            GameTooltip:AddLine(L["Location"] .. ": " .. it.area, 0.72, 0.84, 0.96)
        end
        if it.playstyleLabel and it.playstyleLabel ~= "" then
            GameTooltip:AddLine(L["Playstyle"] .. ": " .. it.playstyleLabel, 0.78, 0.84, 0.90)
        end
        AppendLfgMembersTooltip(GameTooltip, it)
        if it._idealLevel then
            GameTooltip:AddLine(L["Suitable for your level"], 0.25, 0.92, 0.50)
        end
        if it._lockoutInfo then
            local lk = it._lockoutInfo
            local prog = (lk.numEncounters and lk.numEncounters > 0) and string.format("%d/%d", lk.encounterProgress or 0, lk.numEncounters) or L["Saved"]
            local resetStr = (Compat.FormatDurationShort and Compat.FormatDurationShort(lk.reset or 0)) or ""
            GameTooltip:AddLine(string.format(L["Saved Lockout: %s (%s · %s)"], lk.name or "?", prog, resetStr), 1.0, 0.62, 0.24, true)
        end
        if it.isCompanion then
            local runs = it.companionRuns or 1
            GameTooltip:AddLine((runs == 1) and L["Recent companion (1 run)"] or L["Recent companion (%d runs)"]:format(runs), 0.43, 0.76, 0.90, true)
        end
        GameTooltip:AddLine(L["Double-click: Whisper  |  Right-click: More actions"], 0.60, 0.66, 0.74)
        GameTooltip:Show()
    end)

    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
        if LFGFrameTab._deferredBrowseRefresh then
            LFGFrameTab:ScheduleDeferredBrowseFlush(0.25)
        end
        if ns.SocialPanels and ns.SocialPanels._scheduleBrowseFlushFn then
            ns.SocialPanels._scheduleBrowseFlushFn()
        end
    end)

    return row
end

local TC_FULL = { 0, 1, 0, 1 }
local TC_FRIEND = { 0.12, 0.88, 0.12, 0.88 }
local TC_FLAG = { 0.15, 0.85, 0.10, 0.90 }
local TINT_CLAN = { 1.0, 0.82, 0.25 }
local TINT_ALLY = { 0.30, 0.92, 0.52 }
local TINT_FRIEND = { 0.45, 0.82, 1.0 }
local TINT_WATCH = { 1.0, 0.72, 0.25 }
local TINT_GOOD = { 0.25, 0.95, 0.50 }
local TINT_AVOID = { 1.0, 0.30, 0.30 }
local TINT_AVOID_TIP = { 1.0, 0.35, 0.35 }
local TINT_GUIDE = { 0.28, 0.95, 0.42 }
local TINT_WHITE = { 1.0, 1.0, 1.0 }
local TINT_SC_TIP = { 0.35, 0.90, 0.55 }

local lfgBadgePool = { {}, {}, {}, {}, {}, {} }
local lfgSoloListScratch = {}
local lfgRaidSlots = { "TANK", "HEALER", "DPS" }
local lfgSlotRoles = { "TANK", "HEALER", "DPS", "DPS", "DPS" }
local lfgSlotFilledScratch = { false, false, false, false, false }
local lfgFillPriorityOrder = { 3, 4, 5, 1, 2 }

local function PushBadgeSpec(count, atlas, tex, tc, tint, title, desc, tipColor)
    if count >= 6 then return count end
    local idx = count + 1
    local slot = lfgBadgePool[idx]
    slot.atlas = atlas
    slot.tex = tex
    slot.tc = tc
    slot.tint = tint
    slot.title = title
    slot.desc = desc
    slot.tipColor = tipColor
    return idx
end

local function BuildLfgRowBadgeSpecs(item, sMeta)
    local cnt = 0
    local gGuildDesc = (item.guild and item.guild ~= "") and ("<" .. item.guild .. ">") or ""
    if (sMeta and sMeta.flag == "AVOID") or item._isAvoidFlag or item.hasAvoidSignup then
        local avDesc = (item.avoidSignupNames and item.avoidSignupNames ~= "") and item.avoidSignupNames
            or (item.displayName or "")
        local avNote = (sMeta and sMeta.flag == "AVOID" and type(sMeta.note) == "string" and sMeta.note ~= "") and sMeta.note or nil
        if (not avNote) and item.avoidSignupNames and item.avoidSignupNames ~= "" and Store and Store.GetResolvedSocialMeta then
            local firstAv = item.avoidSignupNames:match("^%s*([^,]+)")
            local fm = firstAv and Store:GetResolvedSocialMeta(firstAv:match("^%s*(.-)%s*$")) or nil
            if fm and fm.flag == "AVOID" and type(fm.note) == "string" and fm.note ~= "" then
                avNote = fm.note
            end
        end
        if avNote then
            avDesc = (avDesc ~= "" and (avDesc .. " — ") or "") .. L["Reason:"] .. " " .. avNote
        end
        cnt = PushBadgeSpec(cnt, nil, "Interface\\TARGETINGFRAME\\UI-TargetingFrame-Skull", TC_FULL, TINT_AVOID, L["Avoid Warning"], avDesc, TINT_AVOID_TIP)
    end
    if item.isEnemyGuild then
        local egDesc = (item.enemyGuildNames and item.enemyGuildNames ~= "") and item.enemyGuildNames or gGuildDesc
        cnt = PushBadgeSpec(cnt, nil, "Interface\\GossipFrame\\BattleMasterGossipIcon", TC_FULL, TINT_AVOID, L["Enemy Guild"], egDesc, TINT_AVOID_TIP)
    end
    if item.isWatchlist or item.hasFriendOrWatchlistSignup then
        local rawW = (item.watchlistMemberNames and item.watchlistMemberNames ~= "") and item.watchlistMemberNames or item.friendOrWatchlistNames
        local wDesc = (rawW and rawW ~= "") and (L["In group"] .. ": " .. rawW) or ""
        cnt = PushBadgeSpec(cnt, nil, "Interface\\AddOns\\SocialCentral\\Media\\bell-on", TC_FULL, TINT_WATCH, L["WATCHLIST"], wDesc, TINT_WATCH)
    end
    if item.isClan then
        local gDesc = (item.guildMemberNames and item.guildMemberNames ~= "") and item.guildMemberNames
            or ((item.numGuildMates or 0) > 0 and (L["Guild in group"] .. ": " .. tostring(item.numGuildMates)) or gGuildDesc)
        cnt = PushBadgeSpec(cnt, nil, "Interface\\Icons\\INV_Shirt_GuildTabard_01", TC_FRIEND, TINT_CLAN, L["Guild Member"], gDesc, TINT_CLAN)
    end
    if item.isAllied then
        local aDesc = (item.alliedMemberNames and item.alliedMemberNames ~= "") and item.alliedMemberNames or gGuildDesc
        cnt = PushBadgeSpec(cnt, nil, "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", TC_FRIEND, TINT_ALLY, L["Allied Guild"], aDesc, TINT_ALLY)
    end
    if item.isFriend then
        local totalFriends = (item.numBNetFriends or 0) + (item.numCharFriends or 0)
        local fDesc = (item.friendMemberNames and item.friendMemberNames ~= "") and item.friendMemberNames
            or (totalFriends > 0 and (L["Friends in group"] .. ": " .. tostring(totalFriends)) or "")
        cnt = PushBadgeSpec(cnt, nil, "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", TC_FRIEND, TINT_FRIEND, L["FRIEND"], fDesc, TINT_FRIEND)
    end
    if (sMeta and sMeta.flag == "GOOD") or item.hasGoodPartnerSignup or item.isCompanion then
        local runs = item.companionRuns or 1
        local gpDesc = (item.goodPartnerNames and item.goodPartnerNames ~= "") and item.goodPartnerNames
            or (item.isCompanion and ((runs == 1) and L["Recent companion (1 run)"] or L["Recent companion (%d runs)"]:format(runs)) or "")
        cnt = PushBadgeSpec(cnt, nil, "Interface\\Buttons\\UI-CheckBox-Check", TC_FULL, TINT_GOOD, L["Good Partner (+)"], gpDesc, TINT_GOOD)
    end
    if item.newPlayerFriendly and cnt < 6 then
        local npAtlas = HasAtlas("groupfinder-icon-role-large-newplayer") and "groupfinder-icon-role-large-newplayer"
            or (HasAtlas("groupfinder-icon-role-large-guide") and "groupfinder-icon-role-large-guide")
            or (HasAtlas("communities-chat-icon-flag") and "communities-chat-icon-flag")
            or nil
        cnt = PushBadgeSpec(cnt, npAtlas, "Interface\\WorldStateFrame\\AllianceFlag", TC_FLAG, TINT_GUIDE, L["New Player Friendly"], L["Dungeon Guide"], TINT_GUIDE)
    end
    if item.hasAddon and cnt < 6 then
        cnt = PushBadgeSpec(cnt, nil, "Interface\\AddOns\\SocialCentral\\Media\\icon", TC_FULL, TINT_WHITE, L["Uses SocialCentral [SC]"], "", TINT_SC_TIP)
    end
    return lfgBadgePool, cnt
end

local function UpdateLfgRow(row, item, idx, palette)
    row._item = item
    row._scCustomBackdrop = true
    local isBlizzTheme = Theme and Theme.IsBlizzard and Theme:IsBlizzard()
    local pKey = (palette and palette.key) or (isBlizzTheme and "blizzard" or "dark")
    local rowW = (row.GetWidth and row:GetWidth()) or 0
    if rowW < 180 then rowW = 314 end
    local idxMod = (idx or 0) % 2
    local nowEpoch = time()
    local sMetaFast = (item and not item._isBulletinHeader and Store)
        and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(item.lookupKey or item.displayName) or Store:GetSocialMeta(item.lookupKey or item.displayName))
        or nil
    local selKeyFast = LFGFrameTab.selectedKey
    local isSelFast = (item and not item._isBulletinHeader and selKeyFast ~= nil) and (GetItemIdentityKey(item) == selKeyFast) or false

    if item and not item._isBulletinHeader then
        local isSoloFast = (item.mode == "LFG" and item.sourceType ~= "EVENT")
        local isAskedFast = (not item.isSelf) and (not isSoloFast) and (item.secretLeaderName == nil) and (item.isUnknownLeader ~= true)
            and ((ns.LFG and ns.LFG.IsAsked and ns.LFG:IsAsked(item)) == true)
        local dispTsFast = item.listedAt or item.updatedAt
        local ageSecFast = (dispTsFast and dispTsFast > 0 and item.sourceType ~= "EVENT") and math.max(0, nowEpoch - dispTsFast) or -1
        local ageBucketFast = (ageSecFast < 0) and -1 or ((ageSecFast < 90) and 0 or ((ageSecFast < 3600) and math.floor(ageSecFast / 60) or 999))
        local showClsFast = (not ns.db or not ns.db.settings or ns.db.settings.lfgShowClassIconsOnRows ~= false)
        local rawKwFast = (item.sourceType == "PUBLIC_CHAT" and ns.db and ns.db.settings and ns.db.settings.clanLfgAlertFilter) or ""
        local sFlagFast = sMetaFast and sMetaFast.flag or ""
        local relMaskFast = (item.isClan and 1 or 0) + (item.isAllied and 2 or 0) + (item.isFriend and 4 or 0)
            + ((item.isWatchlist or item.hasFriendOrWatchlistSignup) and 8 or 0)
            + (item.hasAddon and 16 or 0) + (item.isCompanion and 32 or 0) + (item.isEnemyGuild and 64 or 0)
        local dynSig = tostring(item._scMatchKind or "") .. ":" .. (item._scQuestMatch and "1" or "0") .. ":"
            .. (item._idealLevel and "1" or "0") .. ":" .. tostring(item._displayActivity or "") .. ":"
            .. tostring(item._lockoutInfo and item._lockoutInfo.encounterProgress or "") .. ":"
            .. tostring(item.numMembers or 0) .. ":" .. tostring(item.filledT or 0) .. ":" .. tostring(item.filledH or 0) .. ":" .. tostring(item.filledD or 0) .. ":"
            .. tostring(item.needT or "") .. ":" .. tostring(item.needH or "") .. ":" .. tostring(item.needD or "") .. ":"
            .. tostring(relMaskFast) .. ":" .. tostring(item.displayName or "") .. ":" .. tostring(item.activity or "") .. ":" .. tostring(item.note or "")
        if row._scLastRowItem == item
            and row._scLastRowPalette == pKey
            and row._scLastRowIdxMod == idxMod
            and row._scLastRowW == rowW
            and row._scLastRowListedAt == (dispTsFast or 0)
            and row._scLastRowAgeBucket == ageBucketFast
            and row._scLastRowAsked == isAskedFast
            and row._scLastRowShowCls == showClsFast
            and row._scLastRowSFlag == sFlagFast
            and row._scLastRowKw == rawKwFast
            and row._scLastRowDynSig == dynSig
        then
            if row.SelectedTex then
                row.SelectedTex:SetShown(isSelFast)
            end
            return
        end
        row._scLastRowItem = item
        row._scLastRowPalette = pKey
        row._scLastRowIdxMod = idxMod
        row._scLastRowW = rowW
        row._scLastRowListedAt = dispTsFast or 0
        row._scLastRowAgeBucket = ageBucketFast
        row._scLastRowAsked = isAskedFast
        row._scLastRowShowCls = showClsFast
        row._scLastRowSFlag = sFlagFast
        row._scLastRowKw = rawKwFast
        row._scLastRowDynSig = dynSig
    else
        row._scLastRowItem = nil
    end

    if row.nativeBgTex then
        Theme:ApplyBackdrop(row, "none", palette)
    else
        Theme:ApplyBackdrop(row, "row", palette)
    end
    if row.zebraTex then
        if item and item._isBulletinHeader then
            row.zebraTex:Hide()
        else
            if row._scZebraTheme ~= isBlizzTheme then
                row._scZebraTheme = isBlizzTheme
                if isBlizzTheme then
                    row.zebraTex:SetColorTexture(0.10, 0.09, 0.08, 0.10)
                else
                    row.zebraTex:SetColorTexture(0.12, 0.13, 0.16, 0.24)
                end
            end
            row.zebraTex:SetShown(idxMod == 1)
        end
    end
    if item and item._isBulletinHeader then
        local isPlayersHdr = (item.isSectionHeader == true and item.sectionKind == "PLAYERS")
        if row.cardBg then row.cardBg:Hide() end
        if row.cardGlow then row.cardGlow:Hide() end
        if row.nativeBgTex then row.nativeBgTex:Hide() end
        if row.headerMarble then
            if isPlayersHdr then
                row.headerMarble:SetVertexColor(0.14, 0.28, 0.44, 0.62)
            else
                row.headerMarble:SetVertexColor(0.42, 0.30, 0.14, 0.62)
            end
            row.headerMarble:Show()
        end
        if row.headerAccentTex then
            local hdrGradSig = (isPlayersHdr and "P:" or (isBlizzTheme and "B:" or "D:")) .. tostring(palette and palette.key or "")
            if row._scHdrGradSig ~= hdrGradSig then
                row._scHdrGradSig = hdrGradSig
                if Theme and Theme.ApplySafeGradient then
                    if isPlayersHdr then
                        Theme:ApplySafeGradient(row.headerAccentTex, "HORIZONTAL", 0.08, 0.18, 0.30, 0.92, 0.06, 0.11, 0.18, 0.55)
                    elseif isBlizzTheme then
                        Theme:ApplySafeGradient(row.headerAccentTex, "HORIZONTAL", 0.24, 0.16, 0.07, 0.92, 0.11, 0.08, 0.05, 0.55)
                    else
                        Theme:ApplySafeGradient(row.headerAccentTex, "HORIZONTAL", 0.14, 0.18, 0.26, 0.94, 0.08, 0.10, 0.14, 0.60)
                    end
                else
                    if isBlizzTheme then
                        row.headerAccentTex:SetColorTexture(0.20, 0.15, 0.08, 0.92)
                    else
                        row.headerAccentTex:SetColorTexture(0.12, 0.16, 0.22, 0.94)
                    end
                end
            end
            row.headerAccentTex:Show()
        end
        if row.topRim then
            if isBlizzTheme then
                row.topRim:Hide()
            else
                if isPlayersHdr then
                    row.topRim:SetColorTexture(0.42, 0.78, 0.98, 0.36)
                else
                    row.topRim:SetColorTexture(1.0, 0.84, 0.38, 0.34)
                end
                row.topRim:Show()
            end
        end
        if row.relStripe then
            if (item.avoidCount or 0) > 0 or (item.enemyCount or 0) > 0 then
                row.relStripe:SetColorTexture(0.95, 0.25, 0.25, 0.95)
            elseif (item.watchCount or 0) > 0 then
                row.relStripe:SetColorTexture(1.0, 0.70, 0.24, 0.95)
            elseif (item.clanCount or 0) > 0 then
                row.relStripe:SetColorTexture(1.0, 0.82, 0.25, 0.92)
            elseif (item.allyCount or 0) > 0 then
                row.relStripe:SetColorTexture(0.28, 0.90, 0.50, 0.92)
            elseif isPlayersHdr then
                row.relStripe:SetColorTexture(0.36, 0.74, 0.96, 0.92)
            else
                row.relStripe:SetColorTexture(0.88, 0.68, 0.26, 0.90)
            end
            row.relStripe:Show()
        end
        if row.SelfTex then
            row.SelfTex:Hide()
        end
        if row.SelectedTex then
            row.SelectedTex:Hide()
        end
        if row.actionBtn then
            row.actionBtn:Hide()
        end
        if row.memberClassIcons then
            for ci = 1, 5 do
                if row.memberClassIcons[ci] then row.memberClassIcons[ci]:Hide() end
            end
        end
        local needHeaderLayout = (row._scBadgeAnchorSig ~= "HEADER")
        row._lastLeaderMode = "HEADER"
        row._scBadgeAnchorSig = "HEADER"
        row.partyIcon:Hide()
        row.classIcon:Hide()
        row.levelFs:SetText("")
        if row.metaFs then row.metaFs:SetText("") end
        for ri = 1, 5 do
            if row.roleIcons[ri] then
                row.roleIcons[ri]:Hide()
            end
        end
        for bi = 1, 6 do
            if row.infoBadges[bi] then
                row.infoBadges[bi]._tipTitle = nil
                row.infoBadges[bi]:Hide()
            end
        end

        if needHeaderLayout then
            row.badgeFs:ClearAllPoints()
            row.badgeFs:SetFontObject(GameFontHighlightSmall)
            row.badgeFs:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -14)
            row.badgeFs:SetWidth(112)
            row.badgeFs:SetJustifyH("RIGHT")
        end
        local cnt = item.groupCount or 0
        local isPlayersSec = (item.isSectionHeader == true and item.sectionKind == "PLAYERS")
        local cntText
        if isPlayersSec then
            cntText = (cnt == 1) and L["%d player"]:format(cnt) or L["%d players"]:format(cnt)
        else
            cntText = (cnt == 1) and L["%d group"]:format(cnt) or L["%d groups"]:format(cnt)
        end
        row.badgeFs:SetText((isPlayersSec and "|cff6ec1e4" or "|cff3fb950") .. cntText .. "|r")

        if needHeaderLayout then
            row.nameFs:ClearAllPoints()
            row.nameFs:SetFontObject(GameFontNormal)
            row.nameFs:SetWidth(0)
            row.nameFs:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -14)
            row.nameFs:SetPoint("RIGHT", row.badgeFs, "LEFT", -6, 0)
        end
        if isPlayersSec then
            row.nameFs:SetTextColor(0.43, 0.76, 0.90, 1)
        else
            row.nameFs:SetTextColor(1.0, 0.85, 0.30, 1)
        end
        local arrowStr = item.isCollapsed and "|cffffd24d> |r" or "|cffffd24dv |r"
        local lvlSpan = (item.minLvl and item.minLvl < 900 and item.maxLvl and item.maxLvl < 900)
            and (" |cff9da7b5[" .. tostring(item.minLvl) .. "-" .. tostring(item.maxLvl) .. "]|r") or ""
        local watchTag = item.isWatched and (" |cff3fb950[" .. L["Watched"] .. "]|r") or ""
        local lockTag = item._lockoutInfo and (" |cffff9b3d[" .. L["Saved"] .. "]|r") or ""
        row.nameFs:SetText(arrowStr .. (item.bucketLabel or L["Dungeon"]) .. lvlSpan .. watchTag .. lockTag)

        if needHeaderLayout then
            row.activityFs:ClearAllPoints()
            row.activityFs:SetFontObject(GameFontHighlightSmall)
            row.activityFs:SetPoint("TOPLEFT", row, "TOPLEFT", 22, -40)
            row.activityFs:SetPoint("RIGHT", row, "RIGHT", -10, 0)
            row.activityFs:SetJustifyH("LEFT")
        end
        if item.isSectionHeader then
            if isPlayersSec then
                row.activityFs:SetText("|cff90b4d8" .. L["Individual players looking for a group"] .. "|r")
            elseif (item.needT or 0) > 0 or (item.needH or 0) > 0 or (item.needD or 0) > 0 then
                row.activityFs:SetText(string.format("|cffb8c0cc%s: %dT · %dH · %dD|r", L["Open Slots"], item.needT or 0, item.needH or 0, item.needD or 0))
            else
                row.activityFs:SetText("|cffb8c0cc" .. L["Formed groups looking for members"] .. "|r")
            end
            return
        end
        local metaParts = LFGFrameTab._rowMetaPartsScratch
        if not metaParts then
            metaParts = {}
            LFGFrameTab._rowMetaPartsScratch = metaParts
        else
            wipe(metaParts)
        end
        if (item.avoidCount or 0) > 0 then
            metaParts[#metaParts + 1] = "|cffff4d4d" .. L["AVOID"] .. ": " .. tostring(item.avoidCount) .. "|r"
        end
        if (item.enemyCount or 0) > 0 then
            metaParts[#metaParts + 1] = "|cffff5555" .. L["Enemy"] .. ": " .. tostring(item.enemyCount) .. "|r"
        end
        if (item.watchCount or 0) > 0 then
            metaParts[#metaParts + 1] = "|cffffb347" .. L["Watchlist"] .. ": " .. tostring(item.watchCount) .. "|r"
        end
        if (item.clanCount or 0) > 0 then
            metaParts[#metaParts + 1] = "|cffffd24d" .. L["Guild"] .. ": " .. tostring(item.clanCount) .. "|r"
        end
        if (item.allyCount or 0) > 0 then
            metaParts[#metaParts + 1] = "|cff4de680" .. L["Ally"] .. ": " .. tostring(item.allyCount) .. "|r"
        end
        if (item.trustedCount or 0) > 0 and (item.watchCount or 0) == 0 and (item.clanCount or 0) == 0 and (item.allyCount or 0) == 0 then
            metaParts[#metaParts + 1] = "|cff72c6ff" .. L["Trusted: %d"]:format(item.trustedCount) .. "|r"
        end
        if (item.needT or 0) > 0 or (item.needH or 0) > 0 or (item.needD or 0) > 0 then
            metaParts[#metaParts + 1] = string.format("%s: %dT · %dH · %dD", L["Open Slots"], item.needT or 0, item.needH or 0, item.needD or 0)
        end
        if #metaParts == 0 then
            metaParts[1] = item.isCollapsed and L["Click to show groups · Right-click to Watch"] or L["Click to collapse · Right-click to Watch"]
        end
        row.activityFs:SetText("|cffb8c0cc" .. table.concat(metaParts, "  ·  ") .. "|r")
        return
    end

    if row.headerMarble then
        row.headerMarble:Hide()
    end
    if row.headerAccentTex then
        row.headerAccentTex:Hide()
    end
    if row.topRim then
        if isBlizzTheme then
            row.topRim:Hide()
        else
            row.topRim:SetColorTexture(0.82, 0.68, 0.36, 0.18)
            row.topRim:Show()
        end
    end
    if row.SelfTex then
        row.SelfTex:SetShown(item.isSelf == true)
    end

    local isLeaderOrGroup = (item.mode == "LFM" or item.sourceType == "EVENT")
    if row._lastLeaderMode ~= isLeaderOrGroup then
        row._lastLeaderMode = isLeaderOrGroup
        row.partyIcon:SetShown(isLeaderOrGroup)
        row.nameFs:ClearAllPoints()
        row.nameFs:SetFontObject(GameFontHighlight)
        if isLeaderOrGroup then
            row.nameFs:SetPoint("TOPLEFT", row, "TOPLEFT", 30, -29)
        else
            row.nameFs:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -29)
        end
    end

    -- Configure right-side Role Icons + Action Button cleanly for Line 1 activity width.
    local isSoloLfg = (item.mode == "LFG" and item.sourceType ~= "EVENT")
    local isRaidLike = (item.categoryKind == "RAIDS")
        or ((item.maxMembers or 0) > 5)
        or (item.categoryKind == "PVP")
    local anchorRoleIcon = row.roleIcons[isRaidLike and 3 or 1]

    if row.actionBtn then
        row.actionBtn:Show()
        if Theme and Theme.ApplyBackdrop then
            if isBlizzTheme then
                row.actionBtn._scBackdropSig = nil
            else
                Theme:ApplyBackdrop(row.actionBtn, "inset", palette)
            end
        end
        local actKind
        local wasAsked = false
        if item.isSelf then
            actKind = "SELF"
        elseif item.secretLeaderName ~= nil or item.isUnknownLeader == true then
            actKind = "SECRET"
        elseif isSoloLfg then
            actKind = "SOLO"
        else
            wasAsked = (ns.LFG and ns.LFG.IsAsked and ns.LFG:IsAsked(item)) == true
            actKind = wasAsked and "ASKED" or "IDLE"
        end
        local actSig = actKind .. ":" .. tostring(palette and palette.key or "dark")
        if row.actionBtn._scActionSig ~= actSig then
            row.actionBtn._scActionSig = actSig
            if isBlizzTheme and row.actionBtn.SetBackdrop then
                row.actionBtn:SetBackdrop({
                    bgFile = WHITE8X8,
                    edgeFile = WHITE8X8,
                    edgeSize = 1,
                    insets = { left = 1, right = 1, top = 1, bottom = 1 },
                })
                row.actionBtn:SetBackdropColor(0.08, 0.07, 0.06, 0.52)
                row.actionBtn._scBackdropSig = nil
            end
            if actKind == "SELF" then
                row.actionBtn.Icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
                row.actionBtn.Icon:SetTexCoord(0.14, 0.86, 0.14, 0.86)
                row.actionBtn.Icon:SetVertexColor(1.0, 0.35, 0.35, 1.0)
                if row.actionBtn.SetBackdropBorderColor then
                    row.actionBtn:SetBackdropBorderColor(0.95, 0.28, 0.28, isBlizzTheme and 0.65 or 0.92)
                end
                row.actionBtn.Check:Hide()
            elseif actKind == "SECRET" then
                row.actionBtn.Icon:SetTexture("Interface\\GossipFrame\\BattleMasterGossipIcon")
                row.actionBtn.Icon:SetTexCoord(0.10, 0.90, 0.10, 0.90)
                row.actionBtn.Icon:SetVertexColor(0.95, 0.82, 0.35, 1.0)
                if row.actionBtn.SetBackdropBorderColor then
                    row.actionBtn:SetBackdropBorderColor(0.90, 0.72, 0.25, isBlizzTheme and 0.55 or 0.85)
                end
                row.actionBtn.Check:Hide()
            elseif actKind == "SOLO" then
                row.actionBtn.Icon:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
                row.actionBtn.Icon:SetTexCoord(0.12, 0.88, 0.12, 0.88)
                row.actionBtn.Icon:SetVertexColor(0.35, 0.95, 0.45, 1.0)
                if row.actionBtn.SetBackdropBorderColor then
                    row.actionBtn:SetBackdropBorderColor(0.28, 0.88, 0.45, isBlizzTheme and 0.60 or 0.90)
                end
                row.actionBtn.Check:Hide()
            else
                row.actionBtn.Icon:SetTexture("Interface\\GossipFrame\\PetitionGossipIcon")
                row.actionBtn.Icon:SetTexCoord(0.10, 0.90, 0.10, 0.90)
                row.actionBtn.Icon:SetVertexColor(wasAsked and 0.45 or 1.0, wasAsked and 0.95 or 0.86, wasAsked and 0.55 or 0.40, 1.0)
                if row.actionBtn.SetBackdropBorderColor then
                    if wasAsked then
                        row.actionBtn:SetBackdropBorderColor(0.28, 0.92, 0.48, isBlizzTheme and 0.78 or 0.95)
                    else
                        row.actionBtn:SetBackdropBorderColor(0.76, 0.60, 0.24, isBlizzTheme and 0.32 or 0.85)
                    end
                end
                row.actionBtn.Check:SetShown(wasAsked)
            end
        end
    end

    local showClassIcons = (not ns.db or not ns.db.settings or ns.db.settings.lfgShowClassIconsOnRows ~= false)
        and (not isSoloLfg)
        and type(item.memberClasses) == "table"
        and #item.memberClasses > 0
    local firstClassAnchor = nil
    local firstClassSlot = 0
    if row.memberClassIcons then
        for ci = 1, 5 do
            local cTex = row.memberClassIcons[ci]
            local cf = showClassIcons and item.memberClasses[ci] or nil
            if cTex and cf and cf ~= "" then
                if cTex._scClassTag ~= cf then
                    cTex._scClassTag = cf
                    local cSlug = cf:lower()
                    local cAtlas = "groupfinder-icon-class-" .. cSlug
                    if HasAtlas(cAtlas) then
                        cTex:SetAtlas(cAtlas, false)
                        cTex:SetTexCoord(0, 1, 0, 1)
                    elseif _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[cf] then
                        local tc = _G.CLASS_ICON_TCOORDS[cf]
                        cTex:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                        cTex:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
                    end
                end
                cTex:Show()
                firstClassAnchor = cTex
                firstClassSlot = ci
            elseif cTex then
                cTex:Hide()
            end
        end
    end

    if isSoloLfg then
        local soloList = lfgSoloListScratch
        wipe(soloList)
        if type(item.soloRoles) == "table" and (item.soloRoles.TANK or item.soloRoles.HEALER or item.soloRoles.DPS) then
            if item.soloRoles.TANK then soloList[#soloList + 1] = "TANK" end
            if item.soloRoles.HEALER then soloList[#soloList + 1] = "HEALER" end
            if item.soloRoles.DPS then soloList[#soloList + 1] = "DPS" end
        elseif item.role == "TANK" or item.role == "HEALER" or item.role == "DPS" then
            soloList[1] = item.role
        else
            soloList[1] = "TANK"
            soloList[2] = "HEALER"
            soloList[3] = "DPS"
        end
        local soloCount = #soloList
        local startSlot = 6 - soloCount
        for ri = 1, startSlot - 1 do
            if row.roleIcons[ri] then row.roleIcons[ri]:Hide() end
        end
        for offset = 1, soloCount do
            local ico = row.roleIcons[startSlot + offset - 1]
            ico:SetSize(20, 20)
            SetRoleSlotTexture(ico, soloList[offset])
            ico:SetDesaturated(false)
            ico:SetAlpha(1.0)
            ico:Show()
        end
        anchorRoleIcon = row.roleIcons[startSlot] or row.roleIcons[5]
    elseif isRaidLike then
        for ri = 1, 2 do
            if row.roleIcons[ri] then row.roleIcons[ri]:Hide() end
        end
        for offset = 1, 3 do
            local ico = row.roleIcons[2 + offset]
            local rType = lfgRaidSlots[offset]
            ico:SetSize(20, 20)
            SetRoleSlotTexture(ico, rType)
            local openSlot = true
            if item.needT ~= nil or item.needH ~= nil or item.needD ~= nil then
                if rType == "TANK" then openSlot = (item.needT or 0) > 0
                elseif rType == "HEALER" then openSlot = (item.needH or 0) > 0
                else openSlot = (item.needD or 0) > 0 end
            else
                local role = item.role or "ANY"
                openSlot = (role == "ANY" or role == "" or role == rType)
            end
            ico:SetDesaturated(not openSlot)
            ico:SetAlpha(openSlot and 1.0 or 0.28)
            ico:Show()
        end
    else
        local slotFilled = lfgSlotFilledScratch
        for s = 1, 5 do
            slotFilled[s] = false
        end
        local totalNum = item.numMembers or 0
        if totalNum >= 5 or (item.needT == 0 and item.needH == 0 and item.needD == 0) then
            for s = 1, 5 do slotFilled[s] = true end
        elseif item.filledT ~= nil or item.filledH ~= nil or item.filledD ~= nil or item.filledNoRole ~= nil then
            local curT = item.filledT or 0
            local curH = item.filledH or 0
            local rawD = item.filledD or 0
            local curD = math.min(3, rawD)
            local curNo = item.filledNoRole or 0
            if curT >= 1 then slotFilled[1] = true end
            if curH >= 1 then slotFilled[2] = true end
            for d = 1, curD do
                slotFilled[2 + d] = true
            end
            local overflow = math.max(0, curT - 1) + math.max(0, curH - 1) + math.max(0, rawD - 3)
            local remNo = curNo + overflow
            for oi = 1, #lfgFillPriorityOrder do
                if remNo <= 0 then break end
                local orderIdx = lfgFillPriorityOrder[oi]
                if not slotFilled[orderIdx] then
                    slotFilled[orderIdx] = true
                    remNo = remNo - 1
                end
            end
        elseif item.needT ~= nil or item.needH ~= nil or item.needD ~= nil then
            slotFilled[1] = (item.needT or 0) <= 0
            slotFilled[2] = (item.needH or 0) <= 0
            local filledD = math.max(0, 3 - math.max(0, math.min(3, item.needD or 0)))
            for d = 1, filledD do
                slotFilled[2 + d] = true
            end
        elseif totalNum > 0 then
            local rem = math.min(5, totalNum)
            for oi = 1, #lfgFillPriorityOrder do
                if rem <= 0 then break end
                local orderIdx = lfgFillPriorityOrder[oi]
                slotFilled[orderIdx] = true
                rem = rem - 1
            end
        end

        for s = 1, 5 do
            local ico = row.roleIcons[s]
            local isFilled = slotFilled[s] == true
            if isFilled then
                ico:SetSize(20, 20)
                SetRoleSlotTexture(ico, lfgSlotRoles[s])
                ico:SetDesaturated(false)
                ico:SetAlpha(1.0)
            elseif HasAtlas("groupfinder-icon-emptyslot") then
                ico:SetAtlas("groupfinder-icon-emptyslot", false)
                ico:SetTexCoord(0, 1, 0, 1)
                ico:SetSize(13, 13)
                ico:SetDesaturated(false)
                ico:SetAlpha(0.78)
            else
                ico:SetSize(18, 18)
                SetRoleSlotTexture(ico, lfgSlotRoles[s])
                ico:SetDesaturated(true)
                ico:SetAlpha(0.24)
            end
            ico:Show()
        end
    end

    local sMeta = sMetaFast

    if item.secretLeaderName ~= nil then
        local cc = item.classFile and (_G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[item.classFile])
        if cc then
            row.nameFs:SetTextColor(cc.r or 1, cc.g or 0.82, cc.b or 0, 1)
        else
            row.nameFs:SetTextColor(1, 0.82, 0, 1)
        end
        row.nameFs:SetText(item.secretLeaderName)
    else
        row.nameFs:SetTextColor(1, 1, 1, 1)
        local classHex = Compat.ClassHex and Compat.ClassHex(item.classFile) or "|cffffd200"
        local dispLeader = item.displayName or "?"
        if dispLeader == L["Official LFG"] or (item.isUnknownLeader and dispLeader == "?") then
            local locClass = item.classFile and _G.LOCALIZED_CLASS_NAMES_MALE and _G.LOCALIZED_CLASS_NAMES_MALE[item.classFile]
            dispLeader = (locClass and locClass ~= "") and (locClass .. " (" .. L["Leader"] .. ")") or L["Leader"]
        end
        local keyTag = (item.keyLvl and item.keyLvl > 0) and (" |cffd2a8ff+" .. item.keyLvl .. "|r") or ""
        local selfTag = item.isSelf and (" |cff3fb950(" .. L["You"] .. ")|r") or ""
        row.nameFs:SetText(string.format("%s%s|r%s%s", classHex, dispLeader, keyTag, selfTag))
    end

    local lvlPart = (item.level and item.level > 0) and L["Lv %d"]:format(item.level) or ""
    if item._idealLevel and lvlPart ~= "" then
        lvlPart = "|cff3fb950" .. lvlPart .. "|r"
    end

    local isNarrow = (rowW < 380)
    row.levelFs:SetText((rowW < 250) and "" or lvlPart)

    local classSlug = type(item.classFile) == "string" and item.classFile:lower() or nil
    local classAtlas = classSlug and ("groupfinder-icon-class-" .. classSlug) or nil
    local hasClassIcon = (rowW >= 220) and (classAtlas and HasAtlas(classAtlas)) and true or false
    if row.classIcon then
        local cSize = isNarrow and 14 or 18
        if row._scClassIconSize ~= cSize then
            row._scClassIconSize = cSize
            row.classIcon:SetSize(cSize, cSize)
        end
    end
    local badgeSpecs, numBadges = BuildLfgRowBadgeSpecs(item, sMeta)

    local maxInlineBadges = isNarrow and math.min(numBadges, 3) or math.min(numBadges, 6)
    local leftStart = isLeaderOrGroup and 30 or 11
    local showLevelInline = (rowW >= 250 and lvlPart ~= "")
    local lvlW = showLevelInline and ((row.levelFs:GetStringWidth() or 36) + 7) or 0
    local clsW = hasClassIcon and (isNarrow and 18 or 20) or 0
    local badgesW = (maxInlineBadges > 0) and (maxInlineBadges * 16 + 6) or 0
    local hasInlineTag = (item.isEnemyGuild or item._lockoutInfo or item._scQuestMatch or item._scMatchKind or item._idealLevel or item.newPlayerFriendly)
    local extraTagW = hasInlineTag and 54 or 0
    local line2RightReserve = 42 -- actionBtn 32 + 10 margin; roleIcons sit safely above on Line 1!
    local maxNameW = math.max(64, math.min(240, rowW - leftStart - line2RightReserve - lvlW - clsW - badgesW - extraTagW - 6))
    if item.secretLeaderName ~= nil then
        row._scNameWidthSig = nil
        row.nameFs:SetWidth(0)
        local nameStrW = (row.nameFs.GetUnboundedStringWidth and row.nameFs:GetUnboundedStringWidth())
            or row.nameFs:GetStringWidth()
            or 64
        row.nameFs:SetWidth(math.min(maxNameW, math.max(38, nameStrW)))
    else
        local nameWidthSig = tostring(row.nameFs:GetText() or "") .. ":" .. tostring(maxNameW)
        if row._scNameWidthSig ~= nameWidthSig then
            row._scNameWidthSig = nameWidthSig
            row.nameFs:SetWidth(0)
            local nameStrW = (row.nameFs.GetUnboundedStringWidth and row.nameFs:GetUnboundedStringWidth())
                or row.nameFs:GetStringWidth()
                or 64
            row._scCachedNameWidth = math.min(maxNameW, math.max(38, nameStrW))
            row.nameFs:SetWidth(row._scCachedNameWidth)
        elseif row._scCachedNameWidth then
            row.nameFs:SetWidth(row._scCachedNameWidth)
        end
    end

    local lastAnchor = showLevelInline and row.levelFs or row.nameFs
    local rowAnchorSig = (isNarrow and "NARROW:" or "WIDE:")
        .. (showLevelInline and "L:" or "N:")
        .. (hasClassIcon and "C:" or "0:")
        .. tostring(maxInlineBadges) .. ":" .. (isRaidLike and "3:" or "1:") .. tostring(firstClassSlot)
    local needAnchorReset = (row._scBadgeAnchorSig ~= rowAnchorSig)
    row._scBadgeAnchorSig = rowAnchorSig

    if hasClassIcon then
        if row._lastClassAtlas ~= classAtlas then
            row._lastClassAtlas = classAtlas
            row.classIcon:SetAtlas(classAtlas, false)
        end
        if needAnchorReset then
            row.classIcon:ClearAllPoints()
            row.classIcon:SetPoint("LEFT", lastAnchor, "RIGHT", 4, 0)
        end
        row.classIcon:Show()
        lastAnchor = row.classIcon
    else
        row.classIcon:Hide()
    end

    for bi = 1, 6 do
        local bf = row.infoBadges[bi]
        local sp = (bi <= maxInlineBadges) and badgeSpecs[bi] or nil
        if bf and sp then
            if needAnchorReset then
                bf:ClearAllPoints()
                bf:SetPoint("LEFT", lastAnchor, "RIGHT", (bi == 1) and 4 or 2, 0)
            end
            if sp.atlas and HasAtlas(sp.atlas) then
                bf.tex:SetTexCoord(0, 1, 0, 1)
                bf.tex:SetAtlas(sp.atlas, false)
            else
                bf.tex:SetTexture(sp.tex)
                bf.tex:SetTexCoord(sp.tc[1], sp.tc[2], sp.tc[3], sp.tc[4])
            end
            bf.tex:SetVertexColor(sp.tint[1], sp.tint[2], sp.tint[3], 1.0)
            bf._tipTitle = sp.title
            bf._tipDesc = sp.desc
            bf._tipColor = sp.tipColor
            bf:Show()
            lastAnchor = bf
        elseif bf then
            bf._tipTitle = nil
            bf:Hide()
        end
    end

    if needAnchorReset then
        row.badgeFs:ClearAllPoints()
        row.badgeFs:SetFontObject(GameFontHighlightSmall)
        row.badgeFs:SetWidth(0)
        row.badgeFs:SetJustifyH("LEFT")
        row.badgeFs:SetPoint("LEFT", lastAnchor, "RIGHT", 4, 0)
        row.badgeFs:SetPoint("RIGHT", row.actionBtn, "LEFT", -8, 0)
        row.activityFs:ClearAllPoints()
        row.activityFs:SetFontObject(GameFontNormal)
        row.activityFs:SetJustifyH("LEFT")
        row.activityFs:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -7)
        row.activityFs:SetPoint("RIGHT", anchorRoleIcon, "LEFT", -8, 0)
        if row.metaFs then
            row.metaFs:SetJustifyH("LEFT")
            row._scMetaRightPad = nil
        end
    end

    local isAvoidRow = (sMeta and sMeta.flag == "AVOID") or item._isAvoidFlag or item.hasAvoidSignup
    local isGoodRow = (sMeta and sMeta.flag == "GOOD") or item._isGoodFlag or item.hasGoodPartnerSignup
    local isWatchRow = item.isWatchlist or item.hasFriendOrWatchlistSignup
    local glowKey = "PUB"
    local glowR, glowG, glowB, glowA = 0.24, 0.18, 0.10, isBlizzTheme and 0.06 or 0.14
    local showRelStripe = true
    if row.relStripe then
        if isAvoidRow then
            glowKey = "AVOID"
            row.relStripe:SetColorTexture(0.98, 0.24, 0.24, 0.96)
            glowR, glowG, glowB, glowA = 0.56, 0.10, 0.10, isBlizzTheme and 0.18 or 0.30
        elseif item.isEnemyGuild then
            glowKey = "ENEMY"
            row.relStripe:SetColorTexture(0.92, 0.30, 0.22, 0.94)
            glowR, glowG, glowB, glowA = 0.50, 0.14, 0.10, isBlizzTheme and 0.16 or 0.26
        elseif item.isSelf then
            glowKey = "SELF"
            row.relStripe:SetColorTexture(0.24, 0.92, 0.50, 0.96)
            glowR, glowG, glowB, glowA = 0.10, 0.42, 0.22, isBlizzTheme and 0.18 or 0.28
        elseif isWatchRow then
            glowKey = "WATCH"
            row.relStripe:SetColorTexture(1.0, 0.70, 0.24, 0.95)
            glowR, glowG, glowB, glowA = 0.44, 0.28, 0.08, isBlizzTheme and 0.14 or 0.24
        elseif isGoodRow then
            glowKey = "GOOD"
            row.relStripe:SetColorTexture(0.25, 0.90, 0.45, 0.92)
            glowR, glowG, glowB, glowA = 0.10, 0.38, 0.20, isBlizzTheme and 0.12 or 0.22
        elseif item.isClan then
            glowKey = "CLAN"
            row.relStripe:SetColorTexture(1.0, 0.82, 0.25, 0.92)
            glowR, glowG, glowB, glowA = 0.42, 0.32, 0.08, isBlizzTheme and 0.14 or 0.24
        elseif item.isAllied then
            glowKey = "ALLY"
            row.relStripe:SetColorTexture(0.28, 0.90, 0.50, 0.92)
            glowR, glowG, glowB, glowA = 0.10, 0.38, 0.22, isBlizzTheme and 0.14 or 0.22
        elseif item.isFriend then
            glowKey = "FRIEND"
            row.relStripe:SetColorTexture(0.38, 0.78, 1.0, 0.90)
            glowR, glowG, glowB, glowA = 0.12, 0.28, 0.46, isBlizzTheme and 0.14 or 0.24
        else
            showRelStripe = not isBlizzTheme
            if showRelStripe then
                row.relStripe:SetColorTexture(0.56, 0.46, 0.28, 0.72)
            end
        end
        row.relStripe:SetWidth(isBlizzTheme and 2 or 3)
        row.relStripe:SetShown(showRelStripe)
    end
    if row.cardGlow then
        if isBlizzTheme and glowKey == "PUB" then
            row.cardGlow:Hide()
        else
            local gSig = glowKey .. ":" .. tostring(palette and palette.key or "")
            if row._scGlowSig ~= gSig then
                row._scGlowSig = gSig
                if Theme and Theme.ApplySafeGradient then
                    Theme:ApplySafeGradient(row.cardGlow, "HORIZONTAL", glowR, glowG, glowB, glowA, glowR, glowG, glowB, 0.0)
                else
                    row.cardGlow:SetColorTexture(glowR, glowG, glowB, glowA * 0.5)
                end
            end
            row.cardGlow:Show()
        end
    end

    local badges = ""
    if item.isEnemyGuild then
        badges = badges .. "|cffff5555[" .. L["Enemy"] .. "]|r "
    end
    if item._lockoutInfo then
        local lk = item._lockoutInfo
        local lockProg = (lk.numEncounters and lk.numEncounters > 0)
            and string.format("%s %d/%d", L["LOCKED"], lk.encounterProgress or 0, lk.numEncounters)
            or L["LOCKED"]
        badges = badges .. "|cffff9b3d[" .. lockProg .. "]|r "
    end
    if item.sourceType == "PUBLIC_CHAT" then
        local rawKw = ns.db and ns.db.settings and ns.db.settings.clanLfgAlertFilter
        if type(rawKw) == "string" and rawKw ~= "" then
            local kwCache = LFGFrameTab._rowAlertKwCache
            if (not kwCache) or kwCache.raw ~= rawKw then
                local parsed = {}
                for kw in rawKw:gmatch("([^,]+)") do
                    local trimmed = kw:match("^%s*(.-)%s*$"):lower()
                    if trimmed ~= "" then
                        parsed[#parsed + 1] = trimmed
                    end
                end
                kwCache = { raw = rawKw, list = parsed }
                LFGFrameTab._rowAlertKwCache = kwCache
            end
            if #kwCache.list > 0 then
                local haystack = ((item.activity or "") .. " " .. (item.note or "")):lower()
                for ki = 1, #kwCache.list do
                    if haystack:find(kwCache.list[ki], 1, true) then
                        badges = badges .. "|cff3fb950[" .. L["MATCH"] .. "]|r "
                        break
                    end
                end
            end
        end
    end
    if item._scQuestMatch then
        badges = badges .. "|cff72c6ff[" .. L["Your Quest"] .. "]|r "
    end
    if item._scMatchKind == "ROLE_MATCH" then
        badges = badges .. "|cff3fb950[" .. L["Role Match"] .. "]|r"
    elseif item._scMatchKind == "FILLS_PARTY" then
        badges = badges .. "|cff3fb950[" .. L["Fits Party"] .. "]|r"
    end
    row.badgeFs:SetText(badges)

    local actTxt = item._displayActivity or item.activity or L["Dungeon"]
    local modeTag = ""
    if isSoloLfg then
        modeTag = "|cff58a6ff[" .. L["Looking"] .. "]|r"
    elseif item.numMembers and item.numMembers > 0 then
        local capStr = (item.maxMembers and item.maxMembers > 0)
            and string.format("%d/%d", item.numMembers, item.maxMembers)
            or tostring(item.numMembers)
        modeTag = isBlizzTheme and ("|cffb8c0cc" .. capStr .. "|r") or ("|cff3fb950[" .. L["LFM"] .. " " .. capStr .. "]|r")
    elseif not isBlizzTheme then
        modeTag = "|cff3fb950[" .. L["LFM"] .. "]|r"
    end
    if row.cardBg then
        row.cardBg:SetShown(not isBlizzTheme)
    end
    if row.nativeBgTex then
        row.nativeBgTex:SetShown(isBlizzTheme)
        if isBlizzTheme then
            row.nativeBgTex:SetAlpha(((idx or 0) % 2 == 1) and 0.46 or 0.32)
        end
    end

    local narrowLvlPart = (rowW < 250 and lvlPart ~= "") and ("  |cff9da7b5·|r " .. lvlPart) or ""
    local areaPart = (isSoloLfg and item.area and item.area ~= "") and ("  |cff90b4d8(" .. item.area .. ")|r") or ""
    row.activityFs:SetText("|cfff5ebd8" .. actTxt .. "|r" .. narrowLvlPart .. areaPart)
    if row.metaFs then
        local metaSegs = LFGFrameTab._rowMetaSegsScratch
        if not metaSegs then
            metaSegs = {}
            LFGFrameTab._rowMetaSegsScratch = metaSegs
        else
            wipe(metaSegs)
        end
        local cleanMode = (type(modeTag) == "string") and modeTag:match("^%s*(.-)%s*$") or ""
        if cleanMode ~= "" then
            metaSegs[#metaSegs + 1] = cleanMode
        end
        local dispTs = item.listedAt or item.updatedAt
        if dispTs and dispTs > 0 and item.sourceType ~= "EVENT" then
            local ageSec = math.max(0, nowEpoch - dispTs)
            if ageSec < 90 then
                metaSegs[#metaSegs + 1] = "|cff45d472" .. L["now"] .. "|r"
            elseif ageSec < 600 then
                metaSegs[#metaSegs + 1] = "|cff9da7b5" .. tostring(math.floor(ageSec / 60)) .. "m|r"
            elseif ageSec < 3600 then
                metaSegs[#metaSegs + 1] = "|cffffb347" .. tostring(math.floor(ageSec / 60)) .. "m|r"
            end
        end
        if item.playstyleLabel and item.playstyleLabel ~= "" then
            metaSegs[#metaSegs + 1] = "|cff4de680" .. item.playstyleLabel .. "|r"
        end
        if item.note and item.note ~= "" then
            metaSegs[#metaSegs + 1] = "|cffc4ccd8" .. item.note .. "|r"
        end
        if item.hasFriendOrWatchlistSignup and item.friendOrWatchlistNames and item.friendOrWatchlistNames ~= "" then
            metaSegs[#metaSegs + 1] = "|cffffa633(" .. L["In group"] .. ": " .. item.friendOrWatchlistNames .. ")|r"
        end
        row.metaFs:SetText(table.concat(metaSegs, "  |cff6e7681·|r  "))

        local shownCls = 0
        if row.memberClassIcons then
            for ci = 1, 5 do
                if row.memberClassIcons[ci] and row.memberClassIcons[ci]:IsShown() then
                    shownCls = shownCls + 1
                end
            end
        end
        local metaRightPad = 8 + (shownCls > 0 and (shownCls * 19 + 8) or 0)
        if row._scMetaRightPad ~= metaRightPad then
            row._scMetaRightPad = metaRightPad
            row.metaFs:ClearAllPoints()
            row.metaFs:SetPoint("TOPLEFT", row, "TOPLEFT", 11, -50)
            row.metaFs:SetPoint("RIGHT", row.actionBtn, "LEFT", -metaRightPad, 0)
        end
    end
    if row.SelectedTex then
        row.SelectedTex:SetShown(isSelFast)
    end
end

LFGFrameTab.CreateSharedLfgRow = CreateLfgRow
LFGFrameTab.UpdateSharedLfgRow = UpdateLfgRow

local ROLE_CIRCLE_DEFS = {
    { id = "TANK",   labelKey = "Tank",          x = 52,  standaloneX = 12,  glass = { 0.08, 0.24, 0.50 }, glow = { 0.16, 0.48, 0.98 }, badge = false },
    { id = "HEALER", labelKey = "Healer",        x = 108, standaloneX = 68,  glass = { 0.07, 0.34, 0.26 }, glow = { 0.18, 0.88, 0.42 }, badge = false },
    { id = "DPS",    labelKey = "DPS",           x = 164, standaloneX = 124, glass = { 0.42, 0.10, 0.10 }, glow = { 0.92, 0.22, 0.18 }, badge = false },
    { id = "GUIDE",  labelKey = "Dungeon Guide", x = 232, standaloneX = 192, glass = { 0.09, 0.22, 0.18 }, glow = { 0.20, 0.82, 0.46 }, badge = true  },
}

local function CreateRoleCircleButton(parent, def, artInfo)
    local roleArt = artInfo and artInfo.roles and artInfo.roles[def.id]
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(52, 52)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", def.x, -20)

    -- Soft radial swirl aura matching selected role color
    local swirl = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
    swirl:SetSize(72, 72)
    swirl:SetPoint("CENTER", btn, "CENTER", 0, 0)
    if roleArt and roleArt.swirl then
        ApplyTexSpec(swirl, roleArt.swirl, nil, nil)
    else
        swirl:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        swirl:SetVertexColor(def.glow[1], def.glow[2], def.glow[3], 0.38)
    end
    swirl:SetBlendMode("ADD")
    local swirlMask = btn:CreateMaskTexture()
    swirlMask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    swirlMask:SetSize(66, 66)
    swirlMask:SetPoint("CENTER", btn, "CENTER", 0, 0)
    swirl:AddMaskTexture(swirlMask)
    btn.swirl = swirl

    -- Colored glass dome interior masked cleanly with Blizzard portrait alpha mask
    local disc = btn:CreateTexture(nil, "BORDER", nil, 1)
    disc:SetSize(44, 44)
    disc:SetPoint("CENTER", btn, "CENTER", 0, 0)
    disc:SetTexture(WHITE8X8)
    disc:SetVertexColor(def.glass[1], def.glass[2], def.glass[3], 0.96)
    local mask = btn:CreateMaskTexture()
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(44, 44)
    mask:SetPoint("CENTER", btn, "CENTER", 0, 0)
    disc:AddMaskTexture(mask)

    -- Active colored perimeter ring
    local ringGlow = btn:CreateTexture(nil, "BORDER", nil, 2)
    ringGlow:SetSize(54, 54)
    ringGlow:SetPoint("CENTER", btn, "CENTER", 0, 0)
    ringGlow:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    ringGlow:SetVertexColor(def.glow[1], def.glow[2], def.glow[3], 0.85)
    ringGlow:Hide()
    btn.ringGlow = ringGlow

    -- Metallic bezel ring around circular slot
    local ring = btn:CreateTexture(nil, "ARTWORK", nil, 1)
    ring:SetSize(52, 52)
    ring:SetPoint("CENTER", btn, "CENTER", 0, 0)
    if HasAtlas("Artifacts-PerkRing-Final") then
        ring:SetAtlas("Artifacts-PerkRing-Final", false)
    elseif HasAtlas("common-ring-gold") then
        ring:SetAtlas("common-ring-gold", false)
    else
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ring:SetSize(84, 84)
        ring:ClearAllPoints()
        ring:SetPoint("TOPLEFT", btn, "TOPLEFT", -1, 1)
    end
    ring:SetVertexColor(0.88, 0.80, 0.66, 1.0)

    -- Center Role Icon (Large bold Shield / Cross / Sword / Green Flag matching Forever 16001)
    local icon = btn:CreateTexture(nil, "ARTWORK", nil, 3)
    if def.id == "GUIDE" then
        icon:SetSize(34, 34)
    else
        icon:SetSize(40, 40)
    end
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    local iconTint = nil
    if roleArt and roleArt.icon and def.id ~= "GUIDE" then
        ApplyTexSpec(icon, roleArt.icon, nil, nil)
    elseif def.id == "GUIDE" then
        if roleArt and roleArt.icon then
            ApplyTexSpec(icon, roleArt.icon, nil, nil)
        elseif HasAtlas("groupfinder-icon-role-large-newplayer") then
            icon:SetAtlas("groupfinder-icon-role-large-newplayer", false)
        elseif HasAtlas("groupfinder-icon-role-large-guide") then
            icon:SetAtlas("groupfinder-icon-role-large-guide", false)
        elseif HasAtlas("communities-chat-icon-flag") then
            icon:SetAtlas("communities-chat-icon-flag", false)
            iconTint = { 0.28, 0.92, 0.38 }
            icon:SetVertexColor(0.28, 0.92, 0.38, 1.0)
        else
            icon:SetTexture("Interface\\WorldStateFrame\\AllianceFlag")
            icon:SetTexCoord(0.15, 0.85, 0.10, 0.90)
            iconTint = { 0.28, 0.95, 0.40 }
            icon:SetVertexColor(0.28, 0.95, 0.40, 1.0)
        end
    else
        SetRoleSlotTexture(icon, def.id, "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
    end
    btn.icon = icon

    -- Small top-right newcomer murloc badge on Dungeon Guide circle
    if def.badge then
        local badge = btn:CreateTexture(nil, "OVERLAY", nil, 4)
        badge:SetSize(18, 18)
        badge:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 4, 3)
        if roleArt and roleArt.badge then
            ApplyTexSpec(badge, roleArt.badge, nil, nil)
        elseif HasAtlas("newplayerchat-chaticon-newcomer") then
            badge:SetAtlas("newplayerchat-chaticon-newcomer", false)
        else
            badge:SetTexture("Interface\\Icons\\INV_Misc_Head_Murloc_01")
            badge:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        btn.badge = badge
    end

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(50, 50)
    hl:SetPoint("CENTER", btn, "CENTER", 0, 0)
    hl:SetTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    hl:SetVertexColor(1.0, 0.85, 0.35, 0.45)
    hl:SetBlendMode("ADD")

    -- Bottom-left dark bordered checkbutton matching Forever's LFGListingFrame
    local checkBg = btn:CreateTexture(nil, "OVERLAY", nil, 1)
    checkBg:SetSize(14, 14)
    checkBg:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", -2, -1)
    checkBg:SetTexture(WHITE8X8)
    checkBg:SetVertexColor(0.06, 0.05, 0.04, 0.95)

    local check = CreateFrame("CheckButton", nil, btn, "UICheckButtonTemplate")
    check:SetSize(20, 20)
    check:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", -5, -4)
    check:SetFrameLevel(btn:GetFrameLevel() + 3)

    local function toggleRole()
        LFGFrameTab.roles[def.id] = not (LFGFrameTab.roles[def.id] == true)
        if def.id ~= "GUIDE" then
            LFGFrameTab:PushSoloRolesToOfficial()
        end
        LFGFrameTab:UpdateViewLayout()
    end

    btn:SetScript("OnClick", toggleRole)
    check:SetScript("OnClick", toggleRole)
    btn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText(L[def.labelKey], 1.0, 0.82, 0.0)
        if def.id == "GUIDE" then
            GameTooltip:AddLine(L["Indicates that you are willing to guide new players through the group activity."], 0.9, 0.9, 0.9, true)
        elseif ns.Clan and ns.Clan.GetRecommendedRolesForCharacter then
            local rec = ns.Clan:GetRecommendedRolesForCharacter()
            if rec and rec.recommended and rec.recommended[def.id] then
                GameTooltip:AddLine("|cff3fb950" .. L["Suggested for %s"]:format(rec.whoDesc or "") .. "|r", 0.35, 0.92, 0.55, true)
            elseif rec and rec.capable and not rec.capable[def.id] then
                GameTooltip:AddLine(rec.classLoc or "", 0.65, 0.68, 0.74, true)
            end
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return {
        roleId = def.id,
        def = def,
        button = btn,
        check = check,
        swirl = swirl,
        ringGlow = ringGlow,
        icon = icon,
        iconTint = iconTint,
    }
end

local BANNER_ATLAS_CANDIDATES = {
    DUNGEONS = { "groupfinder-button-dungeons", "groupfinder-background-dungeons", "lfg-button-dungeons" },
    RAIDS = { "groupfinder-button-raids", "groupfinder-background-raids", "groupfinder-button-scenarios", "groupfinder-button-dungeons" },
    QUESTS = { "groupfinder-button-questing", "groupfinder-background-questing", "groupfinder-button-quests" },
    PVP = { "groupfinder-button-battlegrounds", "groupfinder-background-battlegrounds", "groupfinder-button-pvp" },
    CUSTOM = { "groupfinder-button-custom", "groupfinder-background-custom" },
}

local function CreateCategoryBannerButton(parent, catDef, index, artInfo)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetHeight(41)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -92 - ((index - 1) * 45))
    btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -6, -92 - ((index - 1) * 45))

    local accentCol = catDef.accent or { 0.85, 0.68, 0.25 }
    local gl = catDef.gradLeft or { 0.12, 0.11, 0.10, 0.90 }
    local gr = catDef.gradRight or { 0.20, 0.18, 0.15, 0.36 }

    -- Solid opaque dark obsidian base so banners are never washed out or transparent
    local frameBg = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
    frameBg:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    frameBg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    frameBg:SetTexture(WHITE8X8)
    frameBg:SetVertexColor(0.06, 0.055, 0.055, 1.0)

    -- Textured Warcraft stone marble backdrop underneath category art
    local marbleTex = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
    marbleTex:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
    marbleTex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
    marbleTex:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
    local mOffset = ((index - 1) * 0.13) % 0.45
    marbleTex:SetTexCoord(0.05, 0.95, 0.10 + mOffset, 0.45 + mOffset)
    marbleTex:SetVertexColor(catDef.tint[1] * 0.72, catDef.tint[2] * 0.72, catDef.tint[3] * 0.72, 0.68)

    -- Illustrated category art background (drawn cleanly ABOVE marbleTex)
    local artTex = btn:CreateTexture(nil, "BACKGROUND", nil, 2)
    artTex:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
    artTex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)

    function btn:ApplyBannerArt(latestArt)
        local harvested = latestArt and latestArt.banners and latestArt.banners[catDef.id]
        if harvested then
            ApplyTexSpec(artTex, harvested, nil, nil)
            if catDef.id == "RAIDS" then
                artTex:SetVertexColor(0.96, 0.58, 0.48, 0.92)
            else
                artTex:SetVertexColor(0.92, 0.94, 0.98, 0.88)
            end
            return
        end
        local candidates = BANNER_ATLAS_CANDIDATES[catDef.id]
        if candidates then
            for _, aName in ipairs(candidates) do
                if HasAtlas(aName) then
                    artTex:SetAtlas(aName, false)
                    artTex:SetTexCoord(0, 1, 0, 1)
                    if catDef.id == "RAIDS" and aName ~= "groupfinder-button-raids" then
                        artTex:SetVertexColor(0.94, 0.56, 0.48, 0.90)
                    else
                        artTex:SetVertexColor(0.96, 0.96, 0.98, 0.90)
                    end
                    return
                end
            end
        end
        if catDef.id == "RAIDS" and catDef.fallbackTex then
            artTex:SetTexture(catDef.fallbackTex)
            artTex:SetTexCoord(0.12, 0.96, 0.22, 0.70)
            artTex:SetVertexColor(0.96, 0.56, 0.46, 0.88)
        elseif HasAtlas("groupfinder-background") then
            artTex:SetAtlas("groupfinder-background", false)
            artTex:SetTexCoord(0.05, 0.95, 0.15 + ((index - 1) * 0.12) % 0.4, 0.45 + ((index - 1) * 0.12) % 0.4)
            artTex:SetVertexColor(math.min(1, catDef.tint[1] * 1.25), math.min(1, catDef.tint[2] * 1.25), math.min(1, catDef.tint[3] * 1.25), 0.78)
        else
            artTex:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
            artTex:SetTexCoord(0.12, 0.92, 0.20 + mOffset, 0.55 + mOffset)
            artTex:SetVertexColor(catDef.tint[1], catDef.tint[2], catDef.tint[3], 0.86)
        end
    end
    btn:ApplyBannerArt(artInfo)

    -- Rich thematic left-to-right gradient scrim so text stays crystal clear while right glows
    local scrim = btn:CreateTexture(nil, "ARTWORK", nil, 1)
    scrim:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
    scrim:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
    if Theme and Theme.ApplySafeGradient then
        Theme:ApplySafeGradient(scrim, "HORIZONTAL", gl[1], gl[2], gl[3], gl[4], gr[1], gr[2], gr[3], gr[4])
    else
        scrim:SetTexture(WHITE8X8)
        scrim:SetVertexColor(gl[1], gl[2], gl[3], 0.62)
    end

    -- Soft atmospheric thematic watermark crest on the right edge
    if catDef.iconTex then
        local crestTex = btn:CreateTexture(nil, "ARTWORK", nil, 2)
        crestTex:SetSize(42, 42)
        crestTex:SetPoint("RIGHT", btn, "RIGHT", -18, 0)
        crestTex:SetTexture(catDef.iconTex)
        crestTex:SetTexCoord(0.10, 0.90, 0.10, 0.90)
        crestTex:SetVertexColor(accentCol[1], accentCol[2], accentCol[3], (catDef.id == "RAIDS") and 0.14 or 0.22)
        btn.crestTex = crestTex
    end

    -- Crisp semantic 3px vertical accent strip on the left
    local accentBar = btn:CreateTexture(nil, "OVERLAY", nil, 2)
    accentBar:SetWidth(3)
    accentBar:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -4)
    accentBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 3, 4)
    accentBar:SetColorTexture(accentCol[1], accentCol[2], accentCol[3], 0.90)
    btn.accentBar = accentBar

    local topRim = btn:CreateTexture(nil, "OVERLAY", nil, 1)
    topRim:SetHeight(1)
    topRim:SetPoint("TOPLEFT", btn, "TOPLEFT", 5, -3)
    topRim:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -5, -3)
    topRim:SetColorTexture(1.0, 0.88, 0.52, 0.26)

    -- Hollow metallic bezel border around the button (leaves artwork 100% visible)
    btn:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    btn:SetBackdropBorderColor(0.58, 0.48, 0.34, 0.92)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")
    hl:SetAlpha(0.55)

    -- Framed 26x26 category icon medallion on the left
    local iconRing = btn:CreateTexture(nil, "OVERLAY", nil, 1)
    iconRing:SetSize(28, 28)
    iconRing:SetPoint("LEFT", btn, "LEFT", 10, 0)
    iconRing:SetColorTexture(accentCol[1], accentCol[2], accentCol[3], 0.62)

    local iconBg = btn:CreateTexture(nil, "OVERLAY", nil, 2)
    iconBg:SetSize(26, 26)
    iconBg:SetPoint("CENTER", iconRing, "CENTER", 0, 0)
    iconBg:SetColorTexture(0.05, 0.05, 0.06, 0.96)

    local iconTex = btn:CreateTexture(nil, "OVERLAY", nil, 3)
    iconTex:SetSize(24, 24)
    iconTex:SetPoint("CENTER", iconRing, "CENTER", 0, 0)
    iconTex:SetTexture(catDef.iconTex or "Interface\\Icons\\INV_Misc_GroupLooking")
    iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.iconTex = iconTex

    local arrowFs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrowFs:SetPoint("RIGHT", btn, "RIGHT", -10, 0)
    arrowFs:SetText("|cffffd24d>|r")
    arrowFs:SetShadowOffset(1, -1)
    arrowFs:SetShadowColor(0, 0, 0, 0.95)
    btn.arrowFs = arrowFs

    local countFs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countFs:SetPoint("RIGHT", arrowFs, "LEFT", -6, 0)
    countFs:SetJustifyH("RIGHT")
    countFs:SetWordWrap(false)
    countFs:SetShadowOffset(1, -1)
    countFs:SetShadowColor(0, 0, 0, 0.95)
    btn.countFs = countFs
    btn._catId = catDef.id

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", iconBg, "TOPRIGHT", 9, 0)
    label:SetPoint("RIGHT", countFs, "LEFT", -6, 0)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetText(L[catDef.labelKey])
    label:SetTextColor(1.0, 0.85, 0.20)
    label:SetShadowOffset(1, -1)
    label:SetShadowColor(0, 0, 0, 0.95)
    btn.label = label

    local subtitleFs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitleFs:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -1)
    subtitleFs:SetPoint("RIGHT", countFs, "LEFT", -6, 0)
    subtitleFs:SetJustifyH("LEFT")
    subtitleFs:SetWordWrap(false)
    subtitleFs:SetText(catDef.subtitleKey and L[catDef.subtitleKey] or "")
    subtitleFs:SetTextColor(0.80, 0.78, 0.72)
    subtitleFs:SetShadowOffset(1, -1)
    subtitleFs:SetShadowColor(0, 0, 0, 0.90)
    btn.subtitleFs = subtitleFs

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:HookScript("OnEnter", function(selfBtn)
        selfBtn:SetBackdropBorderColor(accentCol[1], accentCol[2], accentCol[3], 0.98)
        if selfBtn.accentBar then
            selfBtn.accentBar:SetColorTexture(accentCol[1], accentCol[2], accentCol[3], 1.0)
        end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText(L[catDef.labelKey], 1.0, 0.85, 0.20)
        if catDef.subtitleKey then
            GameTooltip:AddLine(L[catDef.subtitleKey], 0.88, 0.88, 0.88, true)
        end
        if catDef.id == "QUESTS" and ns.Clan and ns.Clan.GetActiveGroupQuests then
            local gqs = ns.Clan:GetActiveGroupQuests()
            if type(gqs) == "table" and #gqs > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["Group Quests (%d)"]:format(#gqs) .. ":", 0.45, 0.82, 1.0)
                for qi = 1, math.min(#gqs, 5) do
                    local qTitle = type(gqs[qi]) == "table" and gqs[qi].title or nil
                    if qTitle and qTitle ~= "" then
                        GameTooltip:AddLine("  • " .. qTitle, 0.88, 0.94, 1.0)
                    end
                end
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Left-click: Create private listing · Right-click: Browse category"], 0.55, 0.85, 1.0, true)
        GameTooltip:Show()
    end)
    btn:HookScript("OnLeave", function(selfBtn)
        local ib = selfBtn._idleBorder or { 0.58, 0.48, 0.34, 0.92 }
        selfBtn:SetBackdropBorderColor(ib[1], ib[2], ib[3], ib[4] or 0.92)
        if selfBtn.accentBar then
            selfBtn.accentBar:SetColorTexture(accentCol[1], accentCol[2], accentCol[3], 0.90)
        end
        GameTooltip:Hide()
    end)

    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            LFGFrameTab.categoryFilter = catDef.id
            LFGFrameTab.sourceFilter = "ALL"
            wipe(LFGFrameTab.browseActivityFilter)
            LFGFrameTab:SaveBrowseFilters()
            LFGFrameTab:OpenBrowseView(true)
            return
        end
        local inGroup = Compat.IsInGroup and Compat.IsInGroup()
        LFGFrameTab.activeCategory = catDef.id
        LFGFrameTab.listingMode = inGroup and "LFM" or "LFG"
        if not LFGFrameTab:HasAnySelectedActivity() and LFGFrameTab.browseActivityFilter and next(LFGFrameTab.browseActivityFilter) ~= nil then
            local opts = LFGFrameTab:GetFilteredCategoryActivities(catDef.id, LFGFrameTab.showAllLevels)
            for i = 1, #opts do
                local opt = opts[i]
                local lbl = ResolveActivityDisplayName(opt):lower()
                for _, fOpt in pairs(LFGFrameTab.browseActivityFilter) do
                    if (opt.officialId and fOpt and fOpt.officialId == opt.officialId)
                        or (fOpt and fOpt.labelLower and lbl == fOpt.labelLower)
                    then
                        LFGFrameTab.selectedActivities[opt.id] = true
                        break
                    end
                end
            end
        end
        LFGFrameTab.viewMode = "activities"
        LFGFrameTab:RefreshData()
    end)

    return btn
end

local function CreateActivityRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(24)

    local zebraBg = row:CreateTexture(nil, "BACKGROUND", nil, 0)
    zebraBg:SetAllPoints()
    zebraBg:SetColorTexture(0.14, 0.13, 0.11, 0.22)
    zebraBg:Hide()
    row.zebraBg = zebraBg

    local selectedBg = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    selectedBg:SetAllPoints()
    selectedBg:SetColorTexture(0.14, 0.48, 0.26, 0.22)
    selectedBg:Hide()
    row.selectedBg = selectedBg

    local selectedStripe = row:CreateTexture(nil, "OVERLAY", nil, 2)
    selectedStripe:SetWidth(3)
    selectedStripe:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -2)
    selectedStripe:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 1, 2)
    selectedStripe:SetColorTexture(0.24, 0.90, 0.48, 0.96)
    selectedStripe:Hide()
    row.selectedStripe = selectedStripe

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1.0, 0.82, 0.25, 0.14)

    local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    check:SetSize(20, 20)
    check:SetPoint("LEFT", row, "LEFT", 5, 0)
    row.check = check

    local lvlLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lvlLabel:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    lvlLabel:SetJustifyH("RIGHT")
    lvlLabel:SetTextColor(1.0, 0.82, 0.0)
    row.lvlLabel = lvlLabel

    local nameLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    nameLabel:SetPoint("LEFT", check, "RIGHT", 4, 0)
    nameLabel:SetPoint("RIGHT", lvlLabel, "LEFT", -6, 0)
    nameLabel:SetJustifyH("LEFT")
    nameLabel:SetWordWrap(false)
    nameLabel:SetTextColor(1.0, 0.82, 0.0)
    row.nameLabel = nameLabel

    local function toggleAct()
        local act = row._act
        if not act then return end
        local nextVal = not (LFGFrameTab.selectedActivities[act.id] == true)
        LFGFrameTab.selectedActivities[act.id] = nextVal or nil
        LFGFrameTab:RefreshData()
    end

    row:SetScript("OnClick", toggleAct)
    check:SetScript("OnClick", toggleAct)
    row:SetScript("OnEnter", function(selfRow)
        local act = selfRow._act
        if not act then return end
        GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
        GameTooltip:SetText(selfRow._tipTitle or (act.directLabel or (act.labelKey and L[act.labelKey]) or ""), 1.0, 0.85, 0.20)
        if selfRow._tipLevels then
            GameTooltip:AddLine(L["Level Range"] .. ": " .. selfRow._tipLevels, 0.85, 0.88, 0.92)
        end
        if (selfRow._tipLiveCount or 0) > 0 then
            local gLbl = (selfRow._tipLiveCount == 1) and L["%d group"]:format(selfRow._tipLiveCount) or L["%d groups"]:format(selfRow._tipLiveCount)
            GameTooltip:AddLine(L["Live Finder"] .. ": " .. gLbl, 0.30, 0.92, 0.50)
        end
        if selfRow._tipLocked then
            GameTooltip:AddLine(L["Saved"] .. " (" .. L["Lockout active"] .. ")", 1.0, 0.60, 0.24)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function UpdateActivityRow(row, act, idx)
    row._act = act
    local isChecked = (LFGFrameTab.selectedActivities[act.id] == true)
    row.check:SetChecked(isChecked)
    if row.zebraBg then
        row.zebraBg:SetShown((idx or 0) % 2 == 1)
    end
    if row.selectedBg then
        row.selectedBg:SetShown(isChecked)
    end
    if row.selectedStripe then
        row.selectedStripe:SetShown(isChecked)
    end
    local actTitle
    if act.isQuestEntry then
        actTitle = act.directLabel or ""
        row.nameLabel:SetTextColor(0.45, 0.88, 1.0)
    elseif act.directLabel then
        actTitle = act.directLabel
        row.nameLabel:SetTextColor(1.0, 0.82, 0.0)
    else
        actTitle = (act.labelKey and L[act.labelKey]) or ""
        row.nameLabel:SetTextColor(1.0, 0.82, 0.0)
    end
    row._tipTitle = actTitle
    row._tipLocked = false
    local locks = LFGFrameTab._cachedActivityLockouts
    if locks and #locks > 0 then
        local lk = GetActivityLockout({
            activity = actTitle,
            activityIds = act.officialId and { act.officialId } or nil,
        }, locks)
        if lk then
            row._tipLocked = true
            actTitle = actTitle .. " |cffff9b3d[" .. L["Saved"] .. "]|r"
        end
    end
    row.nameLabel:SetText(actTitle)

    local minL = tonumber(act.minLvl) or 1
    local maxL = tonumber(act.maxLvl) or 60
    local myLvl = (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if myLvl <= 0 then myLvl = 60 end
    local lvlHex
    if myLvl >= minL and myLvl <= maxL then
        lvlHex = "|cff4dea80"
    elseif minL > myLvl then
        lvlHex = "|cffff993d"
    else
        lvlHex = "|cff949eab"
    end
    local lvlSpan = tostring(minL) .. "-" .. tostring(maxL)
    row._tipLevels = lvlSpan

    local cntMap = LFGFrameTab._cachedActivityGroupCounts
    local liveCnt = 0
    if cntMap then
        if act.officialId and cntMap.byId and cntMap.byId[act.officialId] then
            liveCnt = cntMap.byId[act.officialId]
        elseif cntMap.byName then
            local keyLow = (row._tipTitle or ""):lower()
            if keyLow ~= "" and cntMap.byName[keyLow] then
                liveCnt = cntMap.byName[keyLow]
            end
        end
    end
    row._tipLiveCount = liveCnt
    if liveCnt > 0 then
        local gLbl = (liveCnt == 1) and L["%d group"]:format(liveCnt) or L["%d groups"]:format(liveCnt)
        row.lvlLabel:SetText("|cff3fb950" .. gLbl .. "|r |cff6e7681·|r " .. lvlHex .. "(" .. lvlSpan .. ")|r")
    else
        row.lvlLabel:SetText(lvlHex .. "(" .. lvlSpan .. ")|r")
    end
end

function LFGFrameTab:GetLastLfgDraft()
    local d = type(SocialCentralCharDB) == "table" and SocialCentralCharDB.lfgLastDraft or nil
    if type(d) == "table" and type(d.activities) == "table" and next(d.activities) ~= nil and type(d.category) == "string" then
        return d
    end
    return nil
end

function LFGFrameTab:SaveLastLfgDraft(rawComment, summary)
    if type(SocialCentralCharDB) ~= "table" then
        SocialCentralCharDB = {}
    end
    local actsCopy = {}
    for k, v in pairs(self.selectedActivities or {}) do
        if v == true then
            actsCopy[k] = true
        end
    end
    if next(actsCopy) == nil then return end
    SocialCentralCharDB.lfgLastDraft = {
        category = self.activeCategory or "DUNGEONS",
        activities = actsCopy,
        note = type(rawComment) == "string" and rawComment or "",
        playstyle = self.playstyle or "NONE",
        broadcast = (self.broadcastMode ~= "OFFICIAL") and (self.broadcastMode or "ALL") or "ALL",
        summary = type(summary) == "string" and summary or "",
    }
end

function LFGFrameTab:RepostLastListing()
    local d = self:GetLastLfgDraft()
    if not d then return false end
    if IsCombatLocked() then
        ns:Print(L["Looking for Group (I)"] .. ": " .. L["Unavailable during combat."])
        return false
    end
    self.activeCategory = d.category or "DUNGEONS"
    wipe(self.selectedActivities)
    for k, v in pairs(d.activities or {}) do
        if v == true then
            self.selectedActivities[k] = true
        end
    end
    local inGroup = Compat.IsInGroup and Compat.IsInGroup()
    self.listingMode = inGroup and "LFM" or "LFG"
    self.playstyle = d.playstyle or "NONE"
    self.broadcastMode = d.broadcast or "ALL"
    self.commentText = d.note or ""
    if self.controls and self.controls.commentBox and self.controls.commentBox.SetText then
        self.controls.commentBox:SetText(self.commentText)
    end
    if not self:HasAnySelectedRole() then
        self:ApplyRecommendedRoles(true)
        self:UpdateRoleControls()
    end
    self:SubmitListing()
    return true
end

function LFGFrameTab:SubmitListing()
    if IsCombatLocked() then
        ns:Print(L["Looking for Group (I)"] .. ": " .. L["Unavailable during combat."])
        return
    end
    if Compat.IsInGroup and Compat.IsInGroup() and Compat.CanManageGroupListing and not Compat.CanManageGroupListing() then
        local leaderName = Compat.GetGroupLeaderName and Compat.GetGroupLeaderName()
        ns:Print("%s", FormatLeaderOnlyMessage(leaderName))
        self.viewMode = "categories"
        self:RefreshData()
        return
    end
    if self.broadcastMode == "OFFICIAL" then
        local actHint = self:GetSelectedActivitiesSummary()
        self._pendingOfficialRedirectActivity = (type(actHint) == "string" and actHint ~= "" and actHint ~= L["Select Activity"]) and actHint or nil
        self:SwitchToOfficialListingTab("GUILD_ALLIES")
        return
    end
    if not (self:HasAnySelectedRole() and self:HasAnySelectedActivity()) then
        return
    end

    local mode = (self.listingMode == "LFM") and "LFM" or "LFG"
    local role = self:GetPrimaryListingRole()
    local actMeta = self:CollectSelectedActivitiesMeta()
    local activity = self:GetSelectedActivitiesSummary()
    local noteParts = {}

    if self.playstyle == "NORMAL" or self.playstyle == "FAST" or self.playstyle == "FULL" then
        noteParts[#noteParts + 1] = GetPlaystyleLabel(self.playstyle)
    end
    local roleTag = self:GetSelectedRolesNoteTag()
    if roleTag ~= "" then
        noteParts[#noteParts + 1] = roleTag
    end
    if mode == "LFM" and Compat.IsInGroup and Compat.IsInGroup() and not (Compat.IsInRaid and Compat.IsInRaid()) and ns.Group and ns.Group.GetSummaryCounts then
        local gCounts = ns.Group:GetSummaryCounts()
        if gCounts and (gCounts.total or 0) >= 1 and (gCounts.total or 0) < 5 then
            noteParts[#noteParts + 1] = ("[%d/5]"):format(gCounts.total)
        end
    end
    local rawComment = (self.controls.commentBox and self.controls.commentBox:GetText()) or self.commentText or ""
    rawComment = rawComment:match("^%s*(.-)%s*$")
    if rawComment ~= "" then
        noteParts[#noteParts + 1] = rawComment
    end
    if self.broadcastMode == "CLAN" then
        noteParts[#noteParts + 1] = "[" .. L["Same Clan"] .. "]"
    end

    local note = table.concat(noteParts, " "):gsub("[|\r\n]", " ")
    if #note > 76 then
        local cut = (Compat.TruncateUtf8 and Compat.TruncateUtf8(note, 73)) or note:sub(1, 73)
        note = cut .. "..."
    end

    local postOk, postRes = false, nil
    if ns.Clan and ns.Clan.PostLFG then
        postOk, postRes = ns.Clan:PostLFG(mode, role, activity, 0, note, self.broadcastMode == "CLAN", self.activeCategory == "DUNGEONS")
    end
    if postOk and type(postRes) == "table" then
        postRes.isOfficial = nil
        postRes.activityIds = (#actMeta.officialIds > 0) and actMeta.officialIds or nil
        postRes.activityAllNames = (#actMeta.names > 0) and table.concat(actMeta.names, ", ") or activity
        postRes.categoryKind = self.activeCategory
        postRes.newPlayerFriendly = (self.roles.GUIDE == true)
        postRes.soloRoles = (mode == "LFG") and {
            TANK = self.roles.TANK == true,
            HEALER = self.roles.HEALER == true,
            DPS = self.roles.DPS == true,
        } or nil
    end

    self._editingListing = nil
    self._hasSearchedThisSession = true
    if postOk and type(postRes) == "table" then
        self.pendingSelectKey = "LFG:" .. tostring(postRes.lookupKey or postRes.displayName or "")
    end

    if self.broadcastMode == "GCHAT" and ns.Clan and ns.Clan.OpenGuildChatLFG then
        ns.Clan:OpenGuildChatLFG(mode, role, activity, 0, note)
    end

    if postOk then
        self:SaveLastLfgDraft(rawComment, activity)
        ns:Print(L["Your private listing (%s) is now active in SocialCentral."]:format(activity))
    end

    if type(actMeta.officialIds) == "table" and #actMeta.officialIds > 0 then
        self:SyncBrowseFilterToActiveListing(true, actMeta.officialIds, self.activeCategory)
        self:SaveBrowseFilters()
    else
        self._syncedActiveListingSig = nil
        self._autoFilteredByActiveListing = false
        self.categoryFilter = self.activeCategory or "ALL"
        wipe(self.browseActivityFilter)
        self:SaveBrowseFilters()
    end
    self._hasSearchedThisSession = true
    self.viewMode = "browse"
    self:RefreshData()
end

function LFGFrameTab:ComputeBrowseRows(isPassive)
    if self.LoadSavedBrowseFilters and not self._filtersLoadedFromDb then
        self:LoadSavedBrowseFilters(false)
    end
    self.dungeonsOnly = (self.categoryFilter == "DUNGEONS")
    if not self._hasSearchedThisSession then
        self.selectedKey = nil
        self.selectedItem = nil
        return {}, L["Select a filter above or click Refresh to search active groups in this session."], nil
    end

    local sCfg = ns.db and ns.db.settings
    local advRoleActive = (ns.LFG ~= nil) and (
        (ns.LFG.GetRoleState and (ns.LFG:GetRoleState("TANK") ~= 0 or ns.LFG:GetRoleState("HEALER") ~= 0 or ns.LFG:GetRoleState("DPS") ~= 0))
        or (ns.LFG.GetListingType and ns.LFG:GetListingType() == "SOLO")
    )
    local effectiveRoleFilter = advRoleActive and "ALL" or self.roleFilter
    local rawRows = (ns.Clan and ns.Clan.GetClanLFGList)
        and ns.Clan:GetClanLFGList(self.query, self.dungeonsOnly, self.sourceFilter, effectiveRoleFilter)
        or {}

    local hideAvoidEnemy = sCfg and sCfg.lfgHideAvoidEnemy == true
    local hideSavedLockouts = sCfg and sCfg.lfgHideSavedLockouts == true
    local hideFullGroups = (not sCfg) or sCfg.lfgHideFullGroups ~= false
    local useTypeSections = (not sCfg) or sCfg.lfgSplitGroupsAndPlayers ~= false
    local useBulletin = (not sCfg) or sCfg.lfgBulletinMode ~= false
    local activeLockouts = (ns.Clan and ns.Clan.GetSavedLockouts) and ns.Clan:GetSavedLockouts(true) or {}
    local hasActiveLockouts = (type(activeLockouts) == "table" and #activeLockouts > 0)
    local activeQuestSet = nil
    if ns.Clan and ns.Clan.GetActiveGroupQuests then
        local gqList = ns.Clan:GetActiveGroupQuests()
        if type(gqList) == "table" and #gqList > 0 then
            if self._cachedGqListRef == gqList and self._cachedActiveQuestSet then
                activeQuestSet = self._cachedActiveQuestSet
            else
                activeQuestSet = {}
                for qi = 1, #gqList do
                    local qTitle = type(gqList[qi]) == "table" and gqList[qi].title or nil
                    if type(qTitle) == "string" and #qTitle >= 4 then
                        activeQuestSet[qTitle:lower()] = true
                    end
                end
                self._cachedGqListRef = gqList
                self._cachedActiveQuestSet = activeQuestSet
            end
        end
    end
    local myCharLvl = (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if myCharLvl <= 0 then myCharLvl = 60 end
    local advFilterSnap = (ns.LFG and ns.LFG.GetFilterSnapshot) and ns.LFG:GetFilterSnapshot() or nil
    local hasFavActivities = (ns.LFG and ns.LFG.HasAnyFavoriteActivities and ns.LFG:HasAnyFavoriteActivities()) == true
    local hasSelectedActs = (type(self.browseActivityFilter) == "table" and next(self.browseActivityFilter) ~= nil)
    local partyMissing = (ns.LFG and ns.LFG.GetPartyMissingRolesSummary) and ns.LFG:GetPartyMissingRolesSummary() or nil
    local myDesiredRoles = (ns.LFG and ns.LFG.GetMyDesiredRoles) and ns.LFG:GetMyDesiredRoles() or nil

    local rows = self._browseRowsBuf
    if not rows then
        rows = {}
        self._browseRowsBuf = rows
    else
        wipe(rows)
    end
    local foundSelected = nil
    local foundPendingItem = nil
    local foundPendingIdx = nil
    local pendingTarget = self.pendingSelectKey
    self.pendingSelectKey = nil
    for _, item in ipairs(rawRows) do
        local suppressed = false
        local lkKey = item.lookupKey or item.displayName
        local sMeta = Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lkKey) or (Store.GetSocialMeta and Store:GetSocialMeta(lkKey)))
        item._isGoodFlag = (sMeta and sMeta.flag == "GOOD") == true
        item._isAvoidFlag = (sMeta and sMeta.flag == "AVOID") == true
        if hideAvoidEnemy and not item.isSelf then
            if item._isAvoidFlag or item.hasAvoidSignup == true or item.isEnemyGuild == true then
                suppressed = true
            end
        end
        item._lockoutInfo = hasActiveLockouts and GetActivityLockout(item, activeLockouts) or nil
        if not suppressed and hideSavedLockouts and not item.isSelf and item._lockoutInfo ~= nil then
            suppressed = true
        end
        if not suppressed and hideFullGroups and IsItemFullForBrowse(item, effectiveRoleFilter) then
            suppressed = true
        end
        local suitOk, knownRange = CheckActivityLevelSuitability(item, myCharLvl)
        item._idealLevel = (knownRange and suitOk) == true
        if not suppressed and self.suitableLevelOnly and knownRange and not suitOk and not item.isSelf and not hasSelectedActs then
            local isFavItem = false
            if hasFavActivities and ns.LFG and ns.LFG.IsFavoriteActivity then
                local bKey, bLbl = ResolveCanonicalActivityBucket(item)
                local firstActId = (type(item.activityIds) == "table" and item.activityIds[1]) or item.activityId
                isFavItem = ns.LFG:IsFavoriteActivity(bKey or bLbl, firstActId) == true
            end
            if not isFavItem then
                suppressed = true
            end
        end
        if (not suppressed) and ns.LFG and ns.LFG.MatchesAdvancedFilters and not ns.LFG:MatchesAdvancedFilters(item, advFilterSnap) then
            suppressed = true
        end
        if (not suppressed) and MatchesCategoryFilter(item, self.categoryFilter) and MatchesBrowseActivityFilter(item) then
            item._displayActivity = nil
            if hasSelectedActs and type(item.activityIds) == "table" and #item.activityIds > 1 then
                for _, entry in pairs(self.browseActivityFilter) do
                    if entry and entry.officialId then
                        local matched = false
                        for ai = 1, #item.activityIds do
                            if item.activityIds[ai] == entry.officialId then
                                matched = true
                                break
                            end
                        end
                        if matched then
                            item._displayActivity = (entry.label or item.activity or "") .. " (+" .. tostring(#item.activityIds - 1) .. ")"
                            break
                        end
                    end
                end
            end
            if ns.LFG and ns.LFG.EvaluateSmartItemMatch then
                local mKind, qMatch, sScore = ns.LFG:EvaluateSmartItemMatch(item, activeQuestSet, partyMissing, myDesiredRoles)
                item._scMatchKind = mKind
                item._scQuestMatch = qMatch
                item._scSmartScore = sScore
            else
                item._scMatchKind = nil
                item._scQuestMatch = false
                item._scSmartScore = 0
            end
            rows[#rows + 1] = item
            local idKey = GetItemIdentityKey(item)
            if pendingTarget and not foundPendingItem and (item.lookupKey == pendingTarget or idKey == pendingTarget) then
                self.selectedKey = idKey
                foundPendingItem = item
                foundPendingIdx = #rows
                foundSelected = item
            elseif self.selectedKey and idKey == self.selectedKey then
                foundSelected = item
            end
        end
    end

    if #rows > 0 and ns.LFG then
        if isPassive and type(self._browseStableOrder) == "table" and next(self._browseStableOrder) ~= nil and ns.LFG.SortRowsStable then
            ns.LFG:SortRowsStable(rows, self._browseStableOrder, GetItemIdentityKey)
        elseif ns.LFG.SortRows then
            ns.LFG:SortRows(rows)
        end
    end

    if (useBulletin or useTypeSections) and #rows > 0 then
        if useBulletin then
            local pinnedBuckets = isPassive and self._browseBulletinBucketOrder or nil
            rows = BuildBulletinBoardRows(rows, self.collapsedBuckets, foundPendingItem, useTypeSections, pinnedBuckets)
        else
            rows = BuildGroupedTypeSectionRows(rows, self.collapsedBuckets, foundPendingItem)
        end
        if foundPendingItem then
            foundPendingIdx = nil
            for ri = 1, #rows do
                if rows[ri] == foundPendingItem then
                    foundPendingIdx = ri
                    break
                end
            end
        end
    end

    if #rows > 0 then
        local orderMap = self._browseStableOrder
        if not orderMap then
            orderMap = {}
            self._browseStableOrder = orderMap
        else
            wipe(orderMap)
        end
        local bucketMap = self._browseBulletinBucketOrder
        if not bucketMap then
            bucketMap = {}
            self._browseBulletinBucketOrder = bucketMap
        else
            wipe(bucketMap)
        end
        local bSlot = 0
        local rSlot = 0
        for ri = 1, #rows do
            local rItem = rows[ri]
            if rItem then
                if rItem._isBulletinHeader then
                    if not rItem.isSectionHeader and rItem.bucketKey then
                        bSlot = bSlot + 1
                        bucketMap[rItem.bucketKey] = bSlot
                    end
                else
                    rSlot = rSlot + 1
                    orderMap[GetItemIdentityKey(rItem)] = rSlot
                end
            end
        end
    elseif (not isPassive) and not (ns.Clan and (ns.Clan._officialSearchPendingUntil or 0) > GetTime()) then
        self._browseStableOrder = nil
        self._browseBulletinBucketOrder = nil
    end
    if self.selectedKey then
        if foundSelected then
            self.selectedItem = foundSelected
        else
            self.selectedKey = nil
            self.selectedItem = nil
        end
    end

    local isSearchingOfficial = ns.Clan and (ns.Clan._officialSearchPendingUntil or 0) > GetTime()
    local hiddenByFilters = (#rows == 0 and #rawRows > 0) and #rawRows or 0
    local reasons = self._browseReasonsBuf
    if not reasons then
        reasons = {}
        self._browseReasonsBuf = reasons
    else
        wipe(reasons)
    end
    if self.sourceFilter and self.sourceFilter ~= "ALL" then
        local srcLbl = self.sourceFilter
        for _, opt in ipairs(SOURCE_FILTERS) do
            if opt.id == self.sourceFilter then
                srcLbl = L[opt.labelKey]
                break
            end
        end
        reasons[#reasons + 1] = srcLbl
    end
    local advCount = (ns.LFG and ns.LFG.CountActiveAdvancedFilters) and ns.LFG:CountActiveAdvancedFilters() or 0
    if advCount > 0 then
        reasons[#reasons + 1] = (advCount == 1) and L["%d filter"]:format(advCount) or L["%d filters"]:format(advCount)
    end
    if self.suitableLevelOnly then
        reasons[#reasons + 1] = L["My Level"]
    end
    if type(self.browseActivityFilter) == "table" and next(self.browseActivityFilter) ~= nil then
        reasons[#reasons + 1] = L["Selected activities"]
    elseif self.categoryFilter and self.categoryFilter ~= "ALL" then
        reasons[#reasons + 1] = GetCategoryLabel(self.categoryFilter, false)
    end
    if type(self.query) == "string" and self.query ~= "" then
        reasons[#reasons + 1] = "\"" .. self.query .. "\""
    end
    self._activeFilterReasonsCount = #reasons
    self._activeFilterSummaryText = (#reasons > 0) and table.concat(reasons, " · ") or ""

    local watchTarget = nil
    if #rows == 0 then
        local firstActEntry = nil
        local actCnt = 0
        for _, entry in pairs(self.browseActivityFilter or {}) do
            if entry and entry.label and entry.label ~= "" then
                actCnt = actCnt + 1
                if not firstActEntry then firstActEntry = entry end
            end
        end
        if actCnt == 1 and firstActEntry then
            watchTarget = {
                key = firstActEntry.key or ("lbl:" .. FoldLfgLookupText(firstActEntry.label)),
                label = firstActEntry.label,
            }
        elseif type(self.query) == "string" and #self.query >= 3 then
            watchTarget = {
                key = "lbl:" .. FoldLfgLookupText(self.query),
                label = self.query,
            }
        end
    end
    self._emptyWatchTarget = watchTarget

    local totalAvailable = hiddenByFilters
    local needGlobalCountFetch = (#rows == 0 and #reasons > 0)
        and ((self.query ~= nil and self.query ~= "") or (self.sourceFilter ~= nil and self.sourceFilter ~= "ALL") or self.dungeonsOnly == true)
    if needGlobalCountFetch and (#rawRows == 0 or self.sourceFilter ~= "ALL" or self.dungeonsOnly == true or (self.query ~= nil and self.query ~= ""))
        and ns.Clan and ns.Clan.GetClanLFGList
    then
        local allUnfiltered = ns.Clan:GetClanLFGList(nil, false, "ALL", "ALL") or {}
        if #allUnfiltered > totalAvailable then
            totalAvailable = #allUnfiltered
        end
    end
    self._emptyHasActiveFilters = (#rows == 0 and #reasons > 0 and (totalAvailable > 0 or not isSearchingOfficial))

    local emptyMsg
    if totalAvailable > 0 and #rows == 0 and #reasons > 0 then
        local hiddenTxt = (totalAvailable == 1)
            and L["1 active listing is hidden by your current filters (%s)."]:format(table.concat(reasons, " · "))
            or L["%d active listings are hidden by your current filters (%s)."]:format(totalAvailable, table.concat(reasons, " · "))
        emptyMsg = "|cffffd24d" .. hiddenTxt .. "|r"
    elseif isSearchingOfficial and #rows == 0 then
        emptyMsg = L["Searching official Blizzard, guild & public groups..."]
    elseif #rows == 0 and #reasons > 0 then
        emptyMsg = "|cffffd24d" .. L["No groups found matching your active filters (%s)."]:format(table.concat(reasons, " · ")) .. "|r"
    elseif self.sourceFilter == "OFFICIAL" then
        emptyMsg = L["No official Blizzard Group Finder listings detected yet."]
    elseif self.sourceFilter == "FRIENDS" then
        emptyMsg = L["No groups from Friends or Watchlist right now."]
    elseif self.sourceFilter == "ALLY" then
        emptyMsg = L["No Allied Clan groups detected yet."]
    elseif self.sourceFilter == "TRUSTED" then
        emptyMsg = L["No groups from Guild, Allies, Friends, or Recent Companions right now."]
    elseif self.sourceFilter == "SC_USERS" then
        emptyMsg = L["No active SocialCentral [SC] group listings detected right now."]
    elseif self.categoryFilter == "ALL" and (not self.query or self.query == "") then
        emptyMsg = L["Select a category or filter above to browse groups from everyone, Friends, Guild, and Allies — or click 'List Group' below to post."]
    elseif #rows == 0 and myCharLvl > 0 and myCharLvl < 13 and self.categoryFilter == "DUNGEONS" then
        emptyMsg = L["Your character is Lv %d — first dungeons (Ragefire Chasm / Hall of Thanes) start at Lv 13.\n\nSwitch Category to 'All Categories' or 'Quests & Zones', uncheck 'My Level', or use '/LookingForGroup' to see all groups now."]:format(myCharLvl)
    else
        emptyMsg = L["No groups found matching your filters yet. Try loosening role/level filters or click Refresh."]
    end

    return rows, emptyMsg, foundPendingIdx
end

function LFGFrameTab:GetSharedBrowseData(isPassive)
    local rows, emptyMsg = self:ComputeBrowseRows(isPassive == true)
    return rows, emptyMsg
end

function LFGFrameTab:UpdateQuickMicroBarVisuals()
    local c = self.controls
    if not c then return end
    if c.drawerToggleBtn then
        local isOpen = (ns.LFG and ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown()) == true
        local advCnt = (ns.LFG and ns.LFG.CountActiveAdvancedFilters) and ns.LFG:CountActiveAdvancedFilters() or 0
        local pKey = (Theme and Theme.GetThemeName and Theme:GetThemeName()) or "blizzard"
        local microSig = (isOpen and "1" or "0") .. ":" .. tostring(advCnt) .. ":" .. pKey
        if c.drawerToggleBtn._scMicroSig == microSig then
            return
        end
        c.drawerToggleBtn._scMicroSig = microSig
        local dLbl
        if isOpen then
            dLbl = "|cff3fb950« " .. L["Close"] .. "|r"
        elseif advCnt > 0 then
            dLbl = L["Panel"] .. " (" .. advCnt .. ") »"
        else
            dLbl = L["Filters »"]
        end
        if c.drawerToggleBtn.SetText then c.drawerToggleBtn:SetText(dLbl) end
        AutoFitNativeButton(c.drawerToggleBtn, 84, 10, 106)
        StyleNativeButton(c.drawerToggleBtn, isOpen or advCnt > 0)
    end
end

function LFGFrameTab:RefreshData(isPassive, resetOrder)
    if not (self.active and self.subPanel and self.subPanel:IsShown()) then
        return
    end
    local c = self.controls
    local mode = self.viewMode or "categories"

    if mode == "categories" then
        self:UpdateViewLayout()
        local allRows = (ns.Clan and ns.Clan.GetClanLFGList) and ns.Clan:GetClanLFGList(nil, false, "ALL", "ALL") or {}
        local gQuests = (ns.Clan and ns.Clan.GetActiveGroupQuests) and ns.Clan:GetActiveGroupQuests() or {}
        if c and c.categoryButtons then
            for _, catBtn in ipairs(c.categoryButtons) do
                if catBtn and catBtn.countFs and catBtn._catId then
                    local cnt = 0
                    for ri = 1, #allRows do
                        if MatchesCategoryFilter(allRows[ri], catBtn._catId) then
                            cnt = cnt + 1
                        end
                    end
                    local parts = self._catPartsBuf
                    if not parts then
                        parts = {}
                        self._catPartsBuf = parts
                    else
                        wipe(parts)
                    end
                    if catBtn._catId == "QUESTS" and #gQuests > 0 then
                        parts[#parts + 1] = "|cff72c6ff" .. L["Group Quests (%d)"]:format(#gQuests) .. "|r"
                    end
                    if cnt > 0 then
                        local gLbl = (cnt == 1) and L["%d group"]:format(cnt) or L["%d groups"]:format(cnt)
                        parts[#parts + 1] = "|cff3fb950" .. gLbl .. "|r"
                    end
                    catBtn.countFs:SetText(table.concat(parts, "  ·  "))
                end
            end
        end
        if c and c.categoryPulseCard and c.categoryPulseCard.pulseTitle and c.categoryPulseCard.pulseSub then
            local selfItem = self:GetSelfActiveListing()
            local totalGroups = #allRows
            local questCnt = #gQuests
            local headParts = self._catHeadPartsBuf
            if not headParts then
                headParts = {}
                self._catHeadPartsBuf = headParts
            else
                wipe(headParts)
            end
            if totalGroups > 0 then
                local gLbl = (totalGroups == 1) and L["%d group"]:format(totalGroups) or L["%d groups"]:format(totalGroups)
                headParts[#headParts + 1] = "|cff3fb950" .. gLbl .. "|r"
            end
            if questCnt > 0 then
                headParts[#headParts + 1] = "|cff72c6ff" .. L["Group Quests (%d)"]:format(questCnt) .. "|r"
            end
            if #headParts > 0 then
                c.categoryPulseCard.pulseTitle:SetText("|cffffd24d" .. L["Live Finder"] .. ":|r " .. table.concat(headParts, "  ·  "))
            else
                c.categoryPulseCard.pulseTitle:SetText("|cffffd24d" .. L["Live Finder"] .. ":|r |cffb8bcc4" .. L["No active listings right now"] .. "|r")
            end
            local instSt = (ns.Group and ns.Group.GetHourlyInstanceStatus) and ns.Group:GetHourlyInstanceStatus() or nil
            local usedCap = (instSt and instSt.used) or 0
            local maxCap = (instSt and instSt.max) or 5
            if usedCap >= (maxCap - 1) then
                local isLockedCap = (usedCap >= maxCap)
                local capHex = isLockedCap and "|cffff5555" or "|cffffb347"
                local cdStr = ""
                if (instSt.nextSlotSecs or 0) > 0 and ns.Clan and ns.Clan.FormatResetDuration then
                    cdStr = " (" .. ns.Clan:FormatResetDuration(instSt.nextSlotSecs) .. ")"
                end
                c.categoryPulseCard.pulseSub:SetText(capHex .. L["Instance Limit (1h)"] .. ": " .. tostring(usedCap) .. "/" .. tostring(maxCap) .. cdStr .. "|r")
                if c.categoryPulseCard.pulseAccent then
                    if isLockedCap then
                        c.categoryPulseCard.pulseAccent:SetColorTexture(0.96, 0.28, 0.28, 0.95)
                    else
                        c.categoryPulseCard.pulseAccent:SetColorTexture(1.0, 0.72, 0.24, 0.92)
                    end
                end
            else
                if c.categoryPulseCard.pulseAccent then
                    c.categoryPulseCard.pulseAccent:SetColorTexture(0.32, 0.72, 0.96, 0.85)
                end
                local sug = (not selfItem and ns.Clan and ns.Clan.GetSuggestedContextActivity) and ns.Clan:GetSuggestedContextActivity() or nil
                c.categoryPulseCard._suggestedContext = sug
                if selfItem then
                    local actDesc = selfItem.activity or L["Active Listing"]
                    c.categoryPulseCard.pulseSub:SetText("|cff45d472" .. L["Your listing is active"] .. ":|r " .. tostring(actDesc))
                elseif sug and sug.activityName then
                    c.categoryPulseCard.pulseSub:SetText("|cff72c6ff" .. L["Suggested"] .. ":|r " .. tostring(sug.activityName) .. " |cff9aa6b8(" .. L["Right-click to prepare listing"] .. ")|r")
                elseif totalGroups > 0 or questCnt > 0 then
                    c.categoryPulseCard.pulseSub:SetText(L["Click to browse active groups, or pick a category above to form your own."])
                else
                    c.categoryPulseCard.pulseSub:SetText(L["Pick any category above to invite Guild & Allies, or open Browse Groups below."])
                end
            end
        end
        self:SyncAllEmbeddedTabStates()
        return
    elseif mode == "activities" then
        self._cachedActivityLockouts = (ns.Clan and ns.Clan.GetSavedLockouts) and ns.Clan:GetSavedLockouts(true) or {}
        local actCounts = { byId = {}, byName = {} }
        local liveList = (ns.Clan and ns.Clan.GetClanLFGList) and ns.Clan:GetClanLFGList(nil, false, "ALL", "ALL") or {}
        for li = 1, #liveList do
            local lr = liveList[li]
            if lr then
                if type(lr.activityIds) == "table" then
                    for ai = 1, #lr.activityIds do
                        local aid = lr.activityIds[ai]
                        if aid then
                            actCounts.byId[aid] = (actCounts.byId[aid] or 0) + 1
                        end
                    end
                elseif lr.activityId then
                    actCounts.byId[lr.activityId] = (actCounts.byId[lr.activityId] or 0) + 1
                end
                if type(lr.activity) == "string" and lr.activity ~= "" then
                    local low = lr.activity:lower()
                    actCounts.byName[low] = (actCounts.byName[low] or 0) + 1
                end
            end
        end
        self._cachedActivityGroupCounts = actCounts

        if c.actHeaderBar then
            local catDef = nil
            for _, cd in ipairs(LISTING_CATEGORIES) do
                if cd.id == self.activeCategory then
                    catDef = cd
                    break
                end
            end
            if catDef then
                local ac = catDef.accent or { 0.85, 0.68, 0.25 }
                if c.actHeaderBar.accentBar then
                    c.actHeaderBar.accentBar:SetColorTexture(ac[1], ac[2], ac[3], 0.94)
                end
                if c.actHeaderBar.catIcon and catDef.iconTex then
                    c.actHeaderBar.catIcon:SetTexture(catDef.iconTex)
                end
            end
        end
        if c.modeDropdown and c.modeDropdown.RefreshDropdownLabel then
            c.modeDropdown:RefreshDropdownLabel()
        end
        if c.playstyleDropdown and c.playstyleDropdown.RefreshDropdownLabel then
            c.playstyleDropdown:RefreshDropdownLabel()
        end
        if c.broadcastDropdown and c.broadcastDropdown.RefreshDropdownLabel then
            c.broadcastDropdown:RefreshDropdownLabel()
        end
        if c.allLevelsCheck then
            c.allLevelsCheck:SetChecked(self.showAllLevels == true)
        end
        if c.masterCatLabel then
            local _, selCount = self:HasAnySelectedActivity()
            local baseLbl = GetCategoryLabel(self.activeCategory)
            c.masterCatLabel:SetText((selCount and selCount > 0) and (baseLbl .. " |cff3fb950(" .. tostring(selCount) .. ")|r") or baseLbl)
        end

        local items = self:GetFilteredCategoryActivities(self.activeCategory, self.showAllLevels)
        local allChecked = (#items > 0)
        for i = 1, #items do
            if not self.selectedActivities[items[i].id] then
                allChecked = false
                break
            end
        end
        if c.masterCatCheck then
            c.masterCatCheck:SetChecked(allChecked)
        end
        if self.activityList and self.activityList.SetData then
            self.activityList:SetData(items, nil, false)
        end
        self:UpdateViewLayout()
        self:SyncAllEmbeddedTabStates()
        return
    end

    local hasActiveForSync = (not isPassive)
        or (self._hadOfficialActiveEntry == true)
        or (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
    if hasActiveForSync and (not self._skipNextActiveSync) and self:SyncBrowseFilterToActiveListing(false) then
        self._lastBrowseDataSig = nil
        self:SaveBrowseFilters()
        self:TriggerOfficialBrowseSearch(false)
    end
    self._skipNextActiveSync = nil
    self.dungeonsOnly = (self.categoryFilter == "DUNGEONS")
    if c.catDropdown and c.catDropdown.RefreshDropdownLabel then
        c.catDropdown:RefreshDropdownLabel()
    end
    if c.activityDropdown and c.activityDropdown.RefreshDropdownLabel then
        c.activityDropdown:RefreshDropdownLabel()
    end
    if c.browseQuickBtn and c.browseQuickBtn.RefreshTheme then
        c.browseQuickBtn:RefreshTheme()
    end
    if c.textSizeBtn and Theme and Theme.StyleButton then
        local tBtnPal = (Theme.GetThemeName and Theme:GetThemeName()) or "blizzard"
        if c.textSizeBtn._scStyledPalette ~= tBtnPal then
            c.textSizeBtn._scStyledPalette = tBtnPal
            Theme:StyleButton(c.textSizeBtn, "default")
            if Theme.AutoFitButton then
                Theme:AutoFitButton(c.textSizeBtn, 24, 8, 34)
            end
            c.textSizeBtn:SetHeight(20)
        end
    end
    if self.UpdateQuickMicroBarVisuals then
        self:UpdateQuickMicroBarVisuals()
    end
    if c.searchBox and c.searchBox.HasFocus and not c.searchBox:HasFocus() then
        local qTxt = self.query or ""
        if (c.searchBox:GetText() or "") ~= qTxt then
            c.searchBox:SetText(qTxt)
        end
    end

    if not (self.list and self.list.SetData) then return end
    local nowMono = (GetTime and GetTime()) or 0
    if not isPassive then
        self._lastDirectRefreshAt = nowMono
        if resetOrder == true then
            self:ResetStableBrowseOrder()
        end
    end

    local sCfgR = ns.db and ns.db.settings
    local browseSig = nil
    if self._hasSearchedThisSession then
        local pendOff = (ns.Clan and (ns.Clan._officialSearchPendingUntil or 0) > nowMono) and "1" or "0"
        local inGrpR = (Compat.IsInGroup and Compat.IsInGroup()) and "1" or "0"
        local myLvlR = (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
        browseSig = tostring(ns.Clan and ns.Clan._lfgListRev or 0) .. "|"
            .. tostring(ns.LFG and ns.LFG._filterStateRev or 0) .. "|"
            .. tostring(self.categoryFilter or "") .. "|" .. tostring(self.sourceFilter or "") .. "|"
            .. tostring(self.roleFilter or "") .. "|" .. tostring(self.query or "") .. "|"
            .. (self.suitableLevelOnly and "1" or "0") .. "|" .. tostring(self._syncedActiveListingSig or "") .. "|"
            .. tostring(self.selectedKey or "") .. "|" .. pendOff .. "|" .. inGrpR .. "|" .. tostring(myLvlR) .. "|"
            .. ((sCfgR and sCfgR.lfgHideAvoidEnemy) and "1" or "0") .. ((sCfgR and sCfgR.lfgHideSavedLockouts) and "1" or "0")
            .. ((not sCfgR or sCfgR.lfgHideFullGroups ~= false) and "1" or "0")
            .. ((not sCfgR or sCfgR.lfgSplitGroupsAndPlayers ~= false) and "1" or "0")
            .. ((not sCfgR or sCfgR.lfgBulletinMode ~= false) and "1" or "0")
            .. ((not sCfgR or sCfgR.lfgShowClassIconsOnRows ~= false) and "1" or "0")
            .. ((not sCfgR or sCfgR.lfgShowPlayerRoles ~= false) and "1" or "0") .. "|"
            .. tostring(ns.Clan and ns.Clan._savedLockoutsCache or "") .. "|"
            .. tostring(ns.Clan and ns.Clan._activeGroupQuestsCache or "")
        if isPassive and self._lastBrowseDataSig == browseSig then
            self:UpdateViewLayout()
            if (nowMono - (self._lastBrowseRenderAt or 0)) >= 20.0 then
                self._lastBrowseRenderAt = nowMono
                if self.list and self.list.Render then
                    self.list:Render()
                end
            end
            self:SyncAllEmbeddedTabStates()
            return
        end
    end

    local rows, emptyMsg, foundPendingIdx = self:ComputeBrowseRows(isPassive == true)
    self._lastBrowseDataSig = browseSig
    self._lastBrowseRenderAt = nowMono
    local activeRowCount = 0
    for ri = 1, #rows do
        if rows[ri] and not rows[ri].isSectionHeader then
            activeRowCount = activeRowCount + 1
        end
    end
    self._lastBrowseRowCount = activeRowCount
    self:UpdateViewLayout()
    if foundPendingIdx and self.list then
        self.list.offset = math.max(0, foundPendingIdx - 1) * (self.list.rowHeight or 74)
    end
    self.list:SetData(rows, emptyMsg, false)
    SyncRowSelectionVisuals()
    if ns.LFG and ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown() and ns.LFG.RefreshSideDrawer then
        ns.LFG:RefreshSideDrawer(self)
    end
    self:SyncAllEmbeddedTabStates()
end

local function PopulateWatchedActivitiesSubmenu(watchSub)
    if not watchSub then return end
    if watchSub.SetScrollMode then
        watchSub:SetScrollMode(220)
    end
    if watchSub.CreateTitle then
        watchSub:CreateTitle(L["LFG Watchers in Official Chat"])
    end
    local primary = {}
    local others = {}
    local seen = {}
    local cats = { "DUNGEONS", "RAIDS" }
    for ci = 1, #cats do
        local opts = GetBrowseActivityOptions(cats[ci])
        for oi = 1, #opts do
            local opt = opts[oi]
            if opt and opt.key and not seen[opt.key] then
                seen[opt.key] = true
                local isW = LFGFrameTab:IsActivityWatched(opt.key, opt.label)
                if isW or opt.isSuitable then
                    primary[#primary + 1] = opt
                else
                    others[#others + 1] = opt
                end
            end
        end
    end

    local function addWatcherChoice(menuParent, opt)
        local key = opt.key
        local lbl = opt.label
        local lvlTxt = (opt.hasKnownRange and opt.minLvl and opt.maxLvl)
            and string.format(" |cff9da7b5[%d-%d]|r", opt.minLvl, opt.maxLvl)
            or ""
        if menuParent.CreateCheckbox then
            menuParent:CreateCheckbox(lbl .. lvlTxt, function()
                return LFGFrameTab:IsActivityWatched(key, lbl)
            end, function()
                LFGFrameTab:ToggleActivityWatched(key, lbl)
            end)
        else
            menuParent:CreateButton(lbl .. lvlTxt, function()
                LFGFrameTab:ToggleActivityWatched(key, lbl)
            end)
        end
    end

    for i = 1, #primary do
        addWatcherChoice(watchSub, primary[i])
    end
    if #others > 0 then
        local allSub = watchSub:CreateButton(L["All Dungeons & Raids"])
        if allSub and allSub.SetScrollMode then
            allSub:SetScrollMode(220)
        end
        for i = 1, #others do
            addWatcherChoice(allSub, others[i])
        end
    end
    if watchSub.CreateDivider then watchSub:CreateDivider() end
    watchSub:CreateButton(L["Clear All Watchers"], function()
        LFGFrameTab:ConfirmClearWatchedActivities()
    end)
end

local function GetLfgQuickStatusState()
    local s = ns.db and ns.db.settings
    if s and s.embedLfgWindow == false then return "off" end
    if s and s.embedLfgMirrorBar == false then return "partial" end
    return "active"
end

local function GetLfgQuickTooltipLines()
    local s = ns.db and ns.db.settings
    local mirrorOn = not s or s.embedLfgMirrorBar ~= false
    local bullOn = (not s) or s.lfgBulletinMode ~= false
    local watchOn = not s or s.lfgWatchersEnabled ~= false
    local watchCnt = LFGFrameTab:GetWatchedActivitiesCount()
    return {
        { left = L["Tab 1 Mirror Bar"], right = mirrorOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
        { left = L["Bulletin Board Mode"], right = bullOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
        { left = L["LFG Watchers in Official Chat"], right = watchOn and ("|cff3fb950" .. L["On"] .. " (" .. tostring(watchCnt) .. ")|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
        L["Right-click or click to configure SocialCentral LFG features or disable Group Finder (I) integration."],
    }
end

local function BuildLfgQuickOptionsMenu(root, includeMirrorOption)
    if root.CreateTitle then
        root:CreateTitle("SocialCentral — " .. L["Group Finder (I)"])
    end
    if root.CreateCheckbox then
        root:CreateCheckbox(L["Group by Dungeon (Bulletin Board)"], function()
            local s = ns.db and ns.db.settings
            return (not s) or s.lfgBulletinMode ~= false
        end, function()
            if ns.db and ns.db.settings then
                LFGFrameTab._hasSearchedThisSession = true
                ns.db.settings.lfgBulletinMode = not (ns.db.settings.lfgBulletinMode ~= false)
                LFGFrameTab:RefreshData()
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
        end)
        root:CreateCheckbox(L["Hide Full Groups"], function()
            local s = ns.db and ns.db.settings
            return (not s) or s.lfgHideFullGroups ~= false
        end, function()
            if ns.db and ns.db.settings then
                LFGFrameTab._hasSearchedThisSession = true
                ns.db.settings.lfgHideFullGroups = not (ns.db.settings.lfgHideFullGroups ~= false)
                LFGFrameTab:RefreshData()
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
        end)
        root:CreateCheckbox(L["Hide Saved Lockouts"], function()
            local s = ns.db and ns.db.settings
            return s and s.lfgHideSavedLockouts == true
        end, function()
            if ns.db and ns.db.settings then
                LFGFrameTab._hasSearchedThisSession = true
                ns.db.settings.lfgHideSavedLockouts = not (ns.db.settings.lfgHideSavedLockouts == true)
                LFGFrameTab:RefreshData()
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
        end)
        root:CreateCheckbox(L["Hide Avoid / Enemy"], function()
            local s = ns.db and ns.db.settings
            return s and s.lfgHideAvoidEnemy == true
        end, function()
            if ns.db and ns.db.settings then
                LFGFrameTab._hasSearchedThisSession = true
                ns.db.settings.lfgHideAvoidEnemy = not (ns.db.settings.lfgHideAvoidEnemy == true)
                LFGFrameTab:RefreshData()
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
        end)
        root:CreateCheckbox(L["LFG Watchers in Official Chat"], function()
            local s = ns.db and ns.db.settings
            return (not s) or s.lfgWatchersEnabled ~= false
        end, function()
            if ns.db and ns.db.settings then
                ns.db.settings.lfgWatchersEnabled = not (ns.db.settings.lfgWatchersEnabled ~= false)
                if ns.Clan and ns.Clan.SyncOfficialLfgEvents then
                    ns.Clan:SyncOfficialLfgEvents()
                end
                LFGFrameTab:RefreshData()
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
        end)
    end
    local watchSub = root:CreateButton(L["Watched Dungeons (%d)"]:format(LFGFrameTab:GetWatchedActivitiesCount()))
    PopulateWatchedActivitiesSubmenu(watchSub)
    root:CreateButton(L["Edit Apply Whisper Template (/w)..."], function()
        LFGFrameTab:OpenWhisperTemplateModal()
    end)
    if includeMirrorOption and root.CreateCheckbox then
        if root.CreateDivider then root:CreateDivider() end
        root:CreateCheckbox(L["Show Official Tab 1 Mirror Bar"], function()
            local s = ns.db and ns.db.settings
            return not s or s.embedLfgMirrorBar ~= false
        end, function()
            if ns.db and ns.db.settings then
                ns.db.settings.embedLfgMirrorBar = not (ns.db.settings.embedLfgMirrorBar ~= false)
            end
            LFGFrameTab:UpdateNativeBridgeBar()
            LFGFrameTab:RefreshData()
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end)
    end
    if root.CreateDivider then root:CreateDivider() end
    root:CreateButton(L["Disable in this window"], function()
        if ns.db and ns.db.settings then
            ns.db.settings.embedLfgWindow = false
        end
        LFGFrameTab:HideSubPanel(false)
        LFGFrameTab:UpdateNativeBridgeBar()
        ns:Emit("SETTINGS_UPDATED")
        ns:Emit("CLAN_UPDATED")
        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        if ns.BuildSettingsLink then
            ns:Print("%s %s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("overview", "windows"))
        else
            ns:Print("%s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."])
        end
        if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
            ns.Theme:NotifyElementHiddenByChromie({
                key = "hidden_embed_lfg",
                title = L["Group Finder (I)"],
                silentRepeatNotice = true,
                howText = L["To show SocialCentral inside Group Finder (I) again anytime, open Settings -> Summary & Windows (or type /sc)."],
                settingsTab = "overview",
                settingsSection = "windows",
                isStillHidden = function()
                    return ns.db and ns.db.settings and ns.db.settings.embedLfgWindow == false
                end,
                onReenable = function()
                    if ns.db and ns.db.settings then ns.db.settings.embedLfgWindow = true end
                    LFGFrameTab:UpdateNativeBridgeBar()
                    if LFGFrameTab.SyncAllEmbeddedTabStates then LFGFrameTab:SyncAllEmbeddedTabStates() end
                    ns:Emit("SETTINGS_UPDATED")
                    ns:Emit("CLAN_UPDATED")
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                end,
            })
        end
    end)
    root:CreateButton(L["Settings"], function()
        if ns.Settings and ns.Settings.Open then ns.Settings:Open("overview", "windows") end
    end)
end

function LFGFrameTab:PopulateCategoryMenu(root, onChanged)
    if not root then return end
    if root.CreateTitle then
        root:CreateTitle(L["Category"])
    end
    for _, opt in ipairs(CATEGORY_OPTIONS) do
        AddDropdownMenuChoice(root, L[opt.labelKey], function()
            return LFGFrameTab.categoryFilter == opt.id
        end, function()
            LFGFrameTab._hasSearchedThisSession = true
            LFGFrameTab.categoryFilter = opt.id
            wipe(LFGFrameTab.browseActivityFilter)
            if opt.id ~= "ALL" then
                RestoreCategoryActivitySelection(LFGFrameTab, opt.id)
            end
            LFGFrameTab:SaveBrowseFilters()
            LFGFrameTab:TriggerOfficialBrowseSearch(true)
            LFGFrameTab:RefreshData(false, true)
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
            if onChanged then onChanged() end
        end)
    end
end

function LFGFrameTab:PopulateActivityMenu(root, onChanged)
    if not root then return end
    local opts = GetBrowseActivityOptions(LFGFrameTab.categoryFilter)
    local visActCount = 0
    for i = 1, #opts do
        local opt = opts[i]
        local isFav = (opt.isFavorite == true) or (ns.LFG and ns.LFG.IsFavoriteActivity and ns.LFG:IsFavoriteActivity(opt.key, opt.officialId)) == true
        if not LFGFrameTab.suitableLevelOnly or opt.isSuitable or isFav then
            visActCount = visActCount + 1
        end
    end
    if root.SetScrollMode and visActCount > 9 then
        root:SetScrollMode(225)
    end
    local function FireChange()
        LFGFrameTab:SaveBrowseFilters()
        LFGFrameTab:TriggerOfficialBrowseSearch(true)
        LFGFrameTab:RefreshData(false, true)
        ns:Emit("LFG_BROWSE_STATE_CHANGED")
        if onChanged then onChanged() end
    end
    local catLbl = GetCategoryLabel(LFGFrameTab.categoryFilter)
    if root.CreateTitle then
        root:CreateTitle(catLbl)
    end
    local hasOfficialActive = C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true
    if hasOfficialActive or LFGFrameTab:HasSelfActiveListing() then
        root:CreateButton(L["My Active Listing"], function()
            LFGFrameTab._hasSearchedThisSession = true
            LFGFrameTab:SyncBrowseFilterToActiveListing(true)
            FireChange()
        end)
    end
    local myLvl = (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
    if myLvl > 0 and LFGFrameTab.categoryFilter ~= "ALL" then
        root:CreateButton(L["Select Ideal for Lv %d"]:format(myLvl), function()
            LFGFrameTab._hasSearchedThisSession = true
            LFGFrameTab.suitableLevelOnly = true
            LFGFrameTab:ApplyIdealActivitiesForCategory(LFGFrameTab.categoryFilter, true)
            FireChange()
        end)
    end
    root:CreateButton(L["Clear Activity Filter (All)"], function()
        LFGFrameTab._hasSearchedThisSession = true
        wipe(LFGFrameTab.browseActivityFilter)
        FireChange()
    end)
    if root.CreateCheckbox then
        root:CreateCheckbox(L["Show All Levels"], function()
            return LFGFrameTab.suitableLevelOnly == false
        end, function()
            LFGFrameTab._hasSearchedThisSession = true
            LFGFrameTab.suitableLevelOnly = not (LFGFrameTab.suitableLevelOnly == true)
            if not LFGFrameTab.suitableLevelOnly then
                wipe(LFGFrameTab.browseActivityFilter)
            else
                LFGFrameTab:ApplyIdealActivitiesForCategory(LFGFrameTab.categoryFilter, true)
            end
            FireChange()
        end)
    end
    local watchSub = root:CreateButton(L["Watched Dungeons (%d)"]:format(LFGFrameTab:GetWatchedActivitiesCount()))
    PopulateWatchedActivitiesSubmenu(watchSub)
    if #opts > 0 then
        local favSub = root:CreateButton(STAR_TEX .. " " .. L["Favorite Activities"])
        if favSub then
            if favSub.SetScrollMode and #opts > 9 then favSub:SetScrollMode(220) end
            if favSub.CreateTitle then favSub:CreateTitle(catLbl) end
            for fi = 1, #opts do
                local fOpt = opts[fi]
                if favSub.CreateCheckbox then
                    favSub:CreateCheckbox(fOpt.label, function()
                        return (ns.LFG and ns.LFG.IsFavoriteActivity and ns.LFG:IsFavoriteActivity(fOpt.key, fOpt.officialId)) == true
                    end, function()
                        if ns.LFG and ns.LFG.ToggleFavoriteActivity then
                            ns.LFG:ToggleFavoriteActivity(fOpt.key, fOpt.officialId)
                            LFGFrameTab:InvalidateBrowseActivityCache()
                            FireChange()
                        end
                    end)
                else
                    AddDropdownMenuChoice(favSub, fOpt.label, function()
                        return (ns.LFG and ns.LFG.IsFavoriteActivity and ns.LFG:IsFavoriteActivity(fOpt.key, fOpt.officialId)) == true
                    end, function()
                        if ns.LFG and ns.LFG.ToggleFavoriteActivity then
                            ns.LFG:ToggleFavoriteActivity(fOpt.key, fOpt.officialId)
                            LFGFrameTab:InvalidateBrowseActivityCache()
                            FireChange()
                        end
                    end)
                end
            end
        end
    end
    if root.CreateDivider then root:CreateDivider() end
    for i = 1, #opts do
        local opt = opts[i]
        local isFav = (opt.isFavorite == true) or (ns.LFG and ns.LFG.IsFavoriteActivity and ns.LFG:IsFavoriteActivity(opt.key, opt.officialId)) == true
        if not LFGFrameTab.suitableLevelOnly or opt.isSuitable or isFav then
            local lvlTxt = (opt.hasKnownRange and opt.minLvl and opt.maxLvl)
                and string.format(" [%d-%d]", opt.minLvl, opt.maxLvl)
                or ""
            local itemLbl = (opt.hasKnownRange and opt.isSuitable)
                and ("|cff3fb950" .. opt.label .. lvlTxt .. "|r")
                or (opt.label .. "|cff9da7b5" .. lvlTxt .. "|r")
            if isFav then
                itemLbl = STAR_TEX .. " " .. itemLbl
            end
            if LFGFrameTab:IsActivityWatched(opt.key, opt.label) then
                itemLbl = itemLbl .. " |cff3fb950[" .. L["Watched"] .. "]|r"
            end
            local key = opt.key
            if root.CreateCheckbox then
                root:CreateCheckbox(itemLbl, function()
                    return LFGFrameTab.browseActivityFilter[key] ~= nil
                end, function()
                    LFGFrameTab._hasSearchedThisSession = true
                    if LFGFrameTab.browseActivityFilter[key] then
                        LFGFrameTab.browseActivityFilter[key] = nil
                    else
                        LFGFrameTab.browseActivityFilter[key] = opt
                    end
                    FireChange()
                end)
            else
                AddDropdownMenuChoice(root, itemLbl, function()
                    return LFGFrameTab.browseActivityFilter[key] ~= nil
                end, function()
                    LFGFrameTab._hasSearchedThisSession = true
                    if LFGFrameTab.browseActivityFilter[key] then
                        LFGFrameTab.browseActivityFilter[key] = nil
                    else
                        LFGFrameTab.browseActivityFilter[key] = opt
                    end
                    FireChange()
                end)
            end
        end
    end
end

function LFGFrameTab:GetCategoryLabel(catId, compact)
    return GetCategoryLabel(catId, compact)
end

function LFGFrameTab:GetBrowseFilterDropdownLabel()
    return GetSourceFilterDropdownLabel(self.sourceFilter)
end

function LFGFrameTab:PopulateBrowseFilterMenu(root, onChanged)
    if not root then return end
    local function EmitAndRefresh(triggerOfficial)
        LFGFrameTab._hasSearchedThisSession = true
        LFGFrameTab:SaveBrowseFilters()
        if triggerOfficial then
            LFGFrameTab:TriggerOfficialBrowseSearch(true)
        end
        LFGFrameTab:RefreshData(false, true)
        ns:Emit("LFG_BROWSE_STATE_CHANGED")
        if onChanged then onChanged() end
    end
    if root.CreateTitle then
        root:CreateTitle(L["Clans & Allies LFG"])
    end
    local showGuildOpts = (not ns.Compat or not ns.Compat.ShouldShowGuildFeatures) or ns.Compat.ShouldShowGuildFeatures()
    for _, opt in ipairs(SOURCE_FILTERS) do
        if (opt.id ~= "CLAN" and opt.id ~= "ALLY") or showGuildOpts then
            AddDropdownMenuChoice(root, L[opt.dropdownKey], function()
                return LFGFrameTab.sourceFilter == opt.id
            end, function()
                LFGFrameTab.sourceFilter = opt.id
                EmitAndRefresh(true)
            end)
        end
    end
    if root.CreateDivider then root:CreateDivider() end
    if root.CreateCheckbox then
        root:CreateCheckbox(L["Group by Dungeon (Bulletin Board)"], function()
            local s = ns.db and ns.db.settings
            return (not s) or s.lfgBulletinMode ~= false
        end, function()
            if ns.db and ns.db.settings then
                ns.db.settings.lfgBulletinMode = not (ns.db.settings.lfgBulletinMode ~= false)
                EmitAndRefresh(false)
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            end
        end)
        root:CreateCheckbox(L["Hide Full Groups"], function()
            local s = ns.db and ns.db.settings
            return (not s) or s.lfgHideFullGroups ~= false
        end, function()
            if ns.db and ns.db.settings then
                ns.db.settings.lfgHideFullGroups = not (ns.db.settings.lfgHideFullGroups ~= false)
                EmitAndRefresh(false)
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            end
        end)
        root:CreateCheckbox(L["Hide Saved Lockouts"], function()
            return ns.db and ns.db.settings and ns.db.settings.lfgHideSavedLockouts == true
        end, function()
            if ns.db and ns.db.settings then
                ns.db.settings.lfgHideSavedLockouts = not (ns.db.settings.lfgHideSavedLockouts == true)
                EmitAndRefresh(false)
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            end
        end)
        root:CreateCheckbox(L["Suitable for My Level"], function()
            return LFGFrameTab.suitableLevelOnly == true
        end, function()
            LFGFrameTab.suitableLevelOnly = not (LFGFrameTab.suitableLevelOnly == true)
            if LFGFrameTab.suitableLevelOnly then
                if LFGFrameTab.categoryFilter ~= "ALL" and next(LFGFrameTab.browseActivityFilter) == nil then
                    LFGFrameTab:ApplyIdealActivitiesForCategory(LFGFrameTab.categoryFilter, true)
                end
            else
                wipe(LFGFrameTab.browseActivityFilter)
            end
            EmitAndRefresh(false)
        end)
        root:CreateCheckbox(L["Hide Avoid / Enemy"], function()
            return ns.db and ns.db.settings and ns.db.settings.lfgHideAvoidEnemy == true
        end, function()
            if ns.db and ns.db.settings then
                ns.db.settings.lfgHideAvoidEnemy = not (ns.db.settings.lfgHideAvoidEnemy == true)
                EmitAndRefresh(false)
            end
        end)
    end
    root:CreateButton(L["Edit Apply Whisper Template (/w)..."], function()
        LFGFrameTab:OpenWhisperTemplateModal()
    end)
    root:CreateButton(L["List Group"], function()
        if onChanged then
            LFGFrameTab:OpenOfficialModule("lfg")
        else
            LFGFrameTab.viewMode = "categories"
            LFGFrameTab:RefreshData()
        end
    end)
    local canManageMenu = (not Compat.CanManageGroupListing) or Compat.CanManageGroupListing()
    local bcMenuBtn = root:CreateButton(canManageMenu and L["Broadcast Current Group"] or L["Broadcast Current Group (Leader Only)"], function()
        if ns.Clan and ns.Clan.PostSmartGroupFormation then
            local okPost, reason = ns.Clan:PostSmartGroupFormation()
            if not okPost and reason == "needs_activity" then
                if onChanged then
                    LFGFrameTab:OpenOfficialModule("lfg")
                else
                    LFGFrameTab.viewMode = "categories"
                    LFGFrameTab:RefreshData()
                end
                ns:Print("%s", L["Select the dungeon or activity you want to broadcast to Guild & Allies."])
            end
        end
    end)
    if bcMenuBtn and bcMenuBtn.SetEnabled and not canManageMenu then
        pcall(bcMenuBtn.SetEnabled, bcMenuBtn, false)
    end
    root:CreateButton(L["Reset Instances"], function()
        if ns.UI and ns.UI.ConfirmResetInstances then
            ns.UI:ConfirmResetInstances()
        elseif ns.Group and ns.Group.ResetDungeonInstances then
            ns.Group:ResetDungeonInstances()
        end
    end)
    if LFGFrameTab.query and LFGFrameTab.query ~= "" then
        root:CreateButton(L["Clear Keyword Filter"], function()
            LFGFrameTab.query = ""
            if LFGFrameTab.controls and LFGFrameTab.controls.searchBox then
                LFGFrameTab.controls.searchBox:SetText("")
            end
            EmitAndRefresh(false)
        end)
    end
    if ns.LFG and ns.LFG.PopulateAdvancedFiltersMenu then
        if root.CreateDivider then root:CreateDivider() end
        ns.LFG:PopulateAdvancedFiltersMenu(root, function()
            EmitAndRefresh(true)
        end)
        if root.CreateDivider then root:CreateDivider() end
    end
    root:CreateButton(L["My Group"], function()
        LFGFrameTab:OpenOfficialModule("group")
    end)
end

local function CreateBrowseHeaderControls(selfObj, body)
    local browseHeader = CreateFrame("Frame", nil, body)
    browseHeader:SetAllPoints(body)
    browseHeader:Hide()
    selfObj.controls.browseHeader = browseHeader

    local catDropdown = CreateNativeDropdown(
        browseHeader,
        "SocialCentralLFGCategoryDropdown",
        106,
        24,
        function()
            return GetCategoryLabel(LFGFrameTab.categoryFilter, true)
        end,
        function(root)
            LFGFrameTab:PopulateCategoryMenu(root)
        end
    )
    catDropdown:SetPoint("TOPLEFT", browseHeader, "TOPLEFT", 60, -23)
    catDropdown:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Category Filter"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Filter listed groups by Dungeons, Raids, Quests, PvP, or Custom."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    catDropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
    selfObj.controls.catDropdown = catDropdown

    local helpBtn = Theme:CreateHelpButton(
        browseHeader,
        L["Help: Integrated Clan & Allies LFG"],
        L["Compact minimalist Group Finder displaying Official, Guild, Allied, Friend, and Public chat groups, with 1-click Smart Pills (Need My Role / Need: ... and Guild & Friends) and automatic role detection on applicant whispers."],
        L["Use Need My Role (or Need: missing party roles), Guild & Friends, All/Clear, or + Post in the quick bar above the list; open Filters » / Panel » for deep Official/Guild filters, or click Ask to Join (/w) / Invite on any card."],
        16,
        { target = browseHeader, steps = BuildLfgGuideSteps("browse", false) }
    )
    helpBtn:SetPoint("TOPRIGHT", browseHeader, "TOPRIGHT", -10, -27)
    selfObj.controls.browseHelpBtn = helpBtn

    local browseQuickBtn = Theme.CreateOfficialQuickButton and Theme:CreateOfficialQuickButton(browseHeader, {
        name = "SocialCentralLFGBrowseQuickBtn",
        size = 18,
        title = L["Group Finder (I)"],
        tooltipAnchor = "ANCHOR_RIGHT",
        getStatusState = GetLfgQuickStatusState,
        getTooltipLines = GetLfgQuickTooltipLines,
        buildMenu = function(root)
            BuildLfgQuickOptionsMenu(root, true)
        end,
    })
    if browseQuickBtn then
        browseQuickBtn:SetPoint("RIGHT", helpBtn, "LEFT", -3, 0)
        selfObj.controls.browseQuickBtn = browseQuickBtn
    end

    local refreshBtn = CreateFrame("Button", "SocialCentralLFGRefreshButton", browseHeader)
    refreshBtn:SetSize(24, 24)
    refreshBtn:SetPoint("RIGHT", browseQuickBtn or helpBtn, "LEFT", -3, 0)
    refreshBtn:SetNormalTexture("Interface\\Buttons\\UI-SquareButton-Up")
    refreshBtn:SetPushedTexture("Interface\\Buttons\\UI-SquareButton-Down")
    refreshBtn:SetDisabledTexture("Interface\\Buttons\\UI-SquareButton-Disabled")
    local refHl = refreshBtn:CreateTexture(nil, "HIGHLIGHT")
    refHl:SetAllPoints()
    refHl:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    refHl:SetBlendMode("ADD")
    local refIcon = refreshBtn:CreateTexture(nil, "ARTWORK", nil, 5)
    refIcon:SetSize(16, 16)
    refIcon:SetPoint("CENTER", refreshBtn, "CENTER", 0, 0)
    refIcon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    refIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    refreshBtn.Icon = refIcon
    refreshBtn:SetScript("OnMouseDown", function(selfBtn)
        selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", -1, -1)
    end)
    refreshBtn:SetScript("OnMouseUp", function(selfBtn)
        selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", 0, 0)
    end)
    refreshBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Refresh"], 1, 1, 1)
        GameTooltip:Show()
    end)
    refreshBtn:SetScript("OnLeave", function(selfBtn)
        selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", 0, 0)
        GameTooltip:Hide()
    end)
    refreshBtn:HookScript("OnHide", function(selfBtn)
        selfBtn.Icon:SetPoint("CENTER", selfBtn, "CENTER", 0, 0)
    end)
    refreshBtn:SetScript("OnClick", function()
        LFGFrameTab._hasSearchedThisSession = true
        LFGFrameTab:ResetStableBrowseOrder()
        if ns.Social and ns.Social.RequestRosters then
            ns.Social:RequestRosters(false)
        end
        if ns.Clan and ns.Clan.RequestExternalLFGCatchup then
            ns.Clan:RequestExternalLFGCatchup()
        end
        LFGFrameTab:TriggerOfficialBrowseSearch(true)
        LFGFrameTab:RefreshData(false, true)
    end)
    selfObj.controls.refreshBtn = refreshBtn

    local textSizeBtn = Theme.CreateHeaderTextSizeButton and Theme:CreateHeaderTextSizeButton(browseHeader, {
        minWidth = 24,
        height = 20,
        maxWidth = 34,
        tooltipAnchor = "ANCHOR_RIGHT",
    }) or nil
    if textSizeBtn then
        textSizeBtn:SetPoint("RIGHT", refreshBtn, "LEFT", -3, 0)
        selfObj.controls.textSizeBtn = textSizeBtn
    end

    local activityDropdown = CreateNativeDropdown(
        browseHeader,
        "SocialCentralLFGBrowseActivityDropdown",
        120,
        24,
        function()
            return LFGFrameTab:GetBrowseActivityDropdownLabel()
        end,
        function(root)
            LFGFrameTab:PopulateActivityMenu(root)
        end
    )
    activityDropdown:SetPoint("LEFT", catDropdown, "RIGHT", 3, 0)
    activityDropdown:SetPoint("RIGHT", textSizeBtn or refreshBtn, "LEFT", -3, 0)
    activityDropdown:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Activity Filter"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Pick one or more specific dungeons, raids, or activities to focus your search."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    activityDropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
    selfObj.controls.activityDropdown = activityDropdown

    local drawerToggleBtn = CreateNativeButton(browseHeader, nil, 96, 24, L["Filters »"])
    AutoFitNativeButton(drawerToggleBtn, 86, 16, 132)
    drawerToggleBtn:SetPoint("TOPRIGHT", browseHeader, "TOPRIGHT", -10, -51)
    drawerToggleBtn:SetScript("OnClick", function()
        if ns.LFG and ns.LFG.ToggleSideDrawer then
            ns.LFG:ToggleSideDrawer(LFGFrameTab)
        end
    end)
    drawerToggleBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["SocialCentral Filter Center"], 1, 0.82, 0)
        GameTooltip:AddLine(L["Opens or closes SocialCentral's 2-mode side panel (Official Search vs Guild & Addon). Automatically closes on other Blizzard tabs."], 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    drawerToggleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    selfObj.controls.drawerToggleBtn = drawerToggleBtn

    local searchBox = Theme:CreateEditBox(browseHeader, {
        height = 24,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search dungeon, raid, or player..."],
    })
    searchBox:SetPoint("TOPLEFT", browseHeader, "TOPLEFT", 62, -51)
    searchBox:SetPoint("RIGHT", drawerToggleBtn, "LEFT", -6, 0)
    searchBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    searchBox:HookScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        if LFGFrameTab.query == txt then return end
        LFGFrameTab.query = txt
        if txt ~= "" then
            LFGFrameTab._hasSearchedThisSession = true
        end
        LFGFrameTab._searchToken = (LFGFrameTab._searchToken or 0) + 1
        local tok = LFGFrameTab._searchToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.18, function()
                if LFGFrameTab._searchToken == tok then
                    LFGFrameTab:RefreshData(false, true)
                    ns:Emit("LFG_BROWSE_STATE_CHANGED")
                end
            end)
        else
            LFGFrameTab:RefreshData(false, true)
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
        end
    end)
    selfObj.controls.searchBox = searchBox

    local browseModeBar = CreateFrame("Frame", nil, browseHeader, "BackdropTemplate")
    browseModeBar:SetHeight(23)
    browseModeBar:SetPoint("TOPLEFT", browseHeader, "TOPLEFT", 12, -80)
    browseModeBar:SetPoint("TOPRIGHT", browseHeader, "TOPRIGHT", -12, -80)
    browseModeBar:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = WHITE8X8,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    browseModeBar:SetBackdropColor(0.08, 0.075, 0.07, 0.42)
    browseModeBar:SetBackdropBorderColor(0.48, 0.38, 0.22, 0.32)
    selfObj.controls.browseModeBar = browseModeBar

    local smartFitBtn = CreateNativeButton(browseModeBar, nil, 88, 19, L["Need My Role"])
    smartFitBtn:SetPoint("LEFT", browseModeBar, "LEFT", 2, 0)
    smartFitBtn:SetScript("OnClick", function(selfBtn)
        if ns.LFG and ns.LFG.ApplySmartOneClickPreset then
            ns.LFG:ApplySmartOneClickPreset(selfBtn._scSmartPresetMode or "MY_FIT")
        end
    end)
    smartFitBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        if selfBtn._scSmartPresetMode == "FILL_PARTY" then
            GameTooltip:SetText(L["Find Missing Party Roles"], 1.0, 0.85, 0.20)
            GameTooltip:AddLine(L["1-click smart search: shows solo players offering the exact roles missing in your party."], 0.88, 0.90, 0.94, true)
        else
            GameTooltip:SetText(L["Need My Role"], 1.0, 0.85, 0.20)
            GameTooltip:AddLine(L["1-click smart search: shows open groups at your level looking for your role."], 0.88, 0.90, 0.94, true)
        end
        GameTooltip:Show()
    end)
    smartFitBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    browseModeBar.fitBtn = smartFitBtn

    local smartTrustedBtn = CreateNativeButton(browseModeBar, nil, 96, 19, L["Guild & Friends"])
    smartTrustedBtn:SetPoint("LEFT", smartFitBtn, "RIGHT", 3, 0)
    smartTrustedBtn:SetScript("OnClick", function()
        if ns.LFG and ns.LFG.ApplySmartOneClickPreset then
            ns.LFG:ApplySmartOneClickPreset("TRUSTED")
        end
    end)
    smartTrustedBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Guild & Friends"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["1-click toggle between Trusted Network (Guild, Allies & Friends) and All Groups."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    smartTrustedBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    browseModeBar.trustedBtn = smartTrustedBtn

    local browseModeCatBtn = CreateNativeButton(browseModeBar, nil, 78, 19, L["+ Post"])
    browseModeCatBtn:SetPoint("RIGHT", browseModeBar, "RIGHT", -2, 0)
    StyleNativeButton(browseModeCatBtn, false)
    browseModeCatBtn:SetScript("OnClick", function()
        if ns.LFG and ns.LFG.HideSideDrawer then
            ns.LFG:HideSideDrawer()
        end
        LFGFrameTab.viewMode = "categories"
        LFGFrameTab:RefreshData()
    end)
    browseModeCatBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Categories & Post"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Switch to Categories & Post to publish an Official or private Guild & Allies group listing."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    browseModeCatBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    selfObj.controls.browseModeCatBtn = browseModeCatBtn

    local smartClearBtn = CreateNativeButton(browseModeBar, nil, 62, 19, L["All"])
    smartClearBtn:SetPoint("LEFT", smartTrustedBtn, "RIGHT", 3, 0)
    smartClearBtn:SetPoint("RIGHT", browseModeCatBtn, "LEFT", -3, 0)
    smartClearBtn:SetScript("OnClick", function()
        LFGFrameTab:ResetAllBrowseFiltersAndSearch()
    end)
    smartClearBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        local tip = LFGFrameTab._activeFilterSummaryText
        if tip and tip ~= "" then
            GameTooltip:SetText(L["Active Filters"], 1.0, 0.82, 0.20)
            GameTooltip:AddLine(tip, 0.92, 0.92, 0.92, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Click to reset all filters and show every active group."], 0.55, 0.85, 1.0, true)
        else
            GameTooltip:SetText(L["All Groups"], 1.0, 0.85, 0.20)
            GameTooltip:AddLine(L["Shows all active Official, Guild, Allied & Public groups with zero restrictions."], 0.88, 0.90, 0.94, true)
        end
        GameTooltip:Show()
    end)
    smartClearBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    browseModeBar.clearBtn = smartClearBtn

    selfObj:UpdateQuickMicroBarVisuals()
end

local function CreateLeaderNoticePanel(categoryView, controls)
    local box = CreateFrame("Frame", nil, categoryView, "BackdropTemplate")
    box:SetPoint("TOPLEFT", categoryView, "TOPLEFT", 12, -16)
    box:SetPoint("TOPRIGHT", categoryView, "TOPRIGHT", -12, -16)
    box:SetHeight(212)
    Theme:ApplyBackdrop(box, "surface")
    box:Hide()

    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -14)
    icon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local noticeHelpBtn = Theme.CreateHelpButton and Theme:CreateHelpButton(
        box,
        L["Only the group leader can manage group listings."],
        L["In a party or raid, Blizzard only lets the group leader publish or edit Group Finder listings."],
        L["You can switch to Browse anytime to find groups, whisper players, or ask the leader to publish."],
        18,
        { target = box }
    ) or nil
    if noticeHelpBtn then
        noticeHelpBtn:SetPoint("TOPRIGHT", box, "TOPRIGHT", -10, -12)
        controls.leaderNoticeHelpBtn = noticeHelpBtn
    end

    local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetPoint("RIGHT", noticeHelpBtn or box, noticeHelpBtn and "LEFT" or "RIGHT", noticeHelpBtn and -6 or -14, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(true)
    title:SetTextColor(1.0, 0.82, 0.20)
    title:SetText(L["Only the group leader can manage group listings."])

    local noticeRule = box:CreateTexture(nil, "ARTWORK", nil, 1)
    noticeRule:SetHeight(1)
    noticeRule:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -8)
    noticeRule:SetPoint("TOPRIGHT", box, "TOPRIGHT", -14, -46)
    noticeRule:SetColorTexture(0.85, 0.65, 0.22, 0.35)

    local desc = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", noticeRule, "BOTTOMLEFT", 0, -10)
    desc:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -14, 12)
    desc:SetJustifyH("LEFT")
    desc:SetJustifyV("TOP")
    desc:SetWordWrap(true)
    desc:SetTextColor(0.92, 0.90, 0.84)

    controls.leaderNoticePanel = box
    controls.leaderNoticeTitle = title
    controls.leaderNoticeBody = desc
end

local function CreateLeaderBrowseBar(body, controls)
    local bar = CreateFrame("Frame", nil, body, "BackdropTemplate")
    bar:SetHeight(22)
    Theme:ApplyBackdrop(bar, "inset")
    if bar.SetBackdropBorderColor then
        bar:SetBackdropBorderColor(0.76, 0.58, 0.22, 0.45)
    end
    bar:EnableMouse(true)
    bar:Hide()

    local ico = bar:CreateTexture(nil, "ARTWORK")
    ico:SetSize(15, 15)
    ico:SetPoint("LEFT", bar, "LEFT", 6, 0)
    ico:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local lbl = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", ico, "RIGHT", 5, 0)
    lbl:SetPoint("RIGHT", bar, "RIGHT", -6, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    lbl:SetTextColor(1.0, 0.85, 0.35)

    bar:SetScript("OnEnter", function(selfBar)
        local leaderName = Compat.GetGroupLeaderName and Compat.GetGroupLeaderName()
        GameTooltip:SetOwner(selfBar, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Only the group leader can manage group listings."], 1.0, 0.82, 0.20, true)
        GameTooltip:AddLine(" ")
        if leaderName and leaderName ~= "" then
            GameTooltip:AddLine(L["Member mode (Leader: %s) — Only the leader can list or invite; you can browse and whisper."]:format(leaderName), 0.90, 0.92, 0.96, true)
        else
            GameTooltip:AddLine(L["Member mode — Only the leader can list or invite; you can browse and whisper."], 0.90, 0.92, 0.96, true)
        end
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    controls.leaderBrowseBar = bar
    controls.leaderBrowseLabel = lbl
end

local function AttachNonLeaderButtonTooltip(btn, titleText, normalHint, mode)
    if not btn then return end
    btn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local blocked = (mode == "invite") and selfBtn._scNonLeaderInvite or selfBtn._scNonLeader
        local needsSel = (mode == "listing") and (selfBtn._scNeedsSelection == true)
        if not blocked and not needsSel and not normalHint then
            return
        end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(titleText, 1.0, 0.82, 0.0)
        if normalHint and normalHint ~= "" then
            GameTooltip:AddLine(normalHint, 0.88, 0.90, 0.94, true)
        end
        if blocked then
            GameTooltip:AddLine(" ")
            if mode == "invite" then
                GameTooltip:AddLine(L["Only the group leader can invite players into this party."], 1.0, 0.45, 0.35, true)
            else
                GameTooltip:AddLine(FormatLeaderOnlyMessage(selfBtn._scLeaderName), 1.0, 0.45, 0.35, true)
            end
        elseif needsSel then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Select at least one role above and one activity in the list to publish."], 1.0, 0.65, 0.25, true)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

local function BuildSubPanelChromeArt(controls, panel, useLfgHost)
    local opaqueBg = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    opaqueBg:SetTexture(WHITE8X8)
    opaqueBg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
    panel._solidOpaqueBg = opaqueBg
    controls.solidOpaqueBg = opaqueBg

    local artFrame = CreateFrame("Frame", nil, panel)
    artFrame:SetAllPoints(panel)
    artFrame:SetFrameLevel((panel:GetFrameLevel() or 2) + 1)
    controls.artFrame = artFrame

    local bgArt = artFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    if HasAtlas("groupfinder-background") then
        bgArt:SetAtlas("groupfinder-background", false)
    else
        bgArt:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
        bgArt:SetVertexColor(0.22, 0.21, 0.19, 1.0)
    end
    controls.bgArt = bgArt

    local headerBg = artFrame:CreateTexture(nil, "BACKGROUND", nil, 2)
    headerBg:SetHeight(75)
    if HasAtlas("groupfinder-Stat-StoneBG") then
        headerBg:SetAtlas("groupfinder-Stat-StoneBG", false)
    else
        headerBg:SetTexture(WHITE8X8)
        headerBg:SetVertexColor(0.14, 0.13, 0.11, 1.0)
    end
    controls.headerBg = headerBg

    local headerSep = artFrame:CreateTexture(nil, "ARTWORK", nil, 2)
    headerSep:SetHeight(1)
    headerSep:SetTexture(WHITE8X8)
    headerSep:SetVertexColor(0.45, 0.35, 0.18, 0.85)
    controls.headerSep = headerSep

    local insideFrame = artFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    if HasAtlas("common-insideframe") then
        insideFrame:SetAtlas("common-insideframe", false)
    else
        insideFrame:Hide()
    end
    controls.insideFrame = insideFrame

    ApplySubPanelChromeLayout(controls, useLfgHost, -98, 76)
end

local function BuildSubPanelUnsafe(self, parent, panel, useLfgHost, artInfo)
    panel:ClearAllPoints()
    panel:SetAllPoints(parent)
    panel:SetFrameLevel(math.max(2, ((parent.GetFrameLevel and parent:GetFrameLevel()) or 1) + 5))
    panel:EnableMouse(true)
    if panel.SetClipsChildren then
        panel:SetClipsChildren(false)
    end
    if useLfgHost and not panel.NineSlice and not panel.TitleBg then
        panel._useBackdropFallback = true
    end
    SyncSubPanelTemplateChrome(panel, useLfgHost)

    panel:HookScript("OnHide", function()
        if ns.LFG and ns.LFG.HideSideDrawer then
            ns.LFG:HideSideDrawer()
        end
    end)
    BuildSubPanelChromeArt(self.controls, panel, useLfgHost)

    -- Interactive controls container cleanly inside LFGParentFrame chrome
    local nineLvl = (panel.NineSlice and MaxHierarchyLevel(panel.NineSlice, 3)) or (panel:GetFrameLevel() or 2)
    local body = CreateFrame("Frame", nil, panel)
    body:SetAllPoints(panel)
    body:SetFrameLevel(math.max((panel:GetFrameLevel() or 2) + 4, nineLvl + 2))
    self.controls.body = body

    local titleLabel = body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleLabel:SetPoint("TOPLEFT", body, "TOPLEFT", 42, -3)
    titleLabel:SetPoint("BOTTOMRIGHT", body, "TOPRIGHT", -34, -20)
    titleLabel:SetJustifyH("CENTER")
    titleLabel:SetJustifyV("MIDDLE")
    titleLabel:SetWordWrap(false)
    titleLabel:SetTextColor(1.0, 0.82, 0.0)
    titleLabel:Hide()
    panel._titleLabel = titleLabel

    -- 1) Browse Header Strip: Category + Filter + Search + Quick Source Bar + Dynamic Activity Sub-Filter
    CreateBrowseHeaderControls(self, body)

    -- 2) Native Forever 4-Role Circle Header Strip (y = -21..-96) matching LFGListingFrame
    local roleHeader = CreateFrame("Frame", nil, body)
    roleHeader:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    roleHeader:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    roleHeader:SetHeight(102)
    roleHeader:Hide()
    self.controls.roleHeader = roleHeader

    local divider = roleHeader:CreateTexture(nil, "ARTWORK", nil, 2)
    divider:SetSize(2, 48)
    divider:SetPoint("TOPLEFT", roleHeader, "TOPLEFT", 220, -22)
    divider:SetColorTexture(0.58, 0.44, 0.22, 0.45)
    self.controls.roleDivider = divider

    local roleButtons = {}
    for _, def in ipairs(ROLE_CIRCLE_DEFS) do
        roleButtons[#roleButtons + 1] = CreateRoleCircleButton(roleHeader, def, artInfo)
    end
    self.controls.roleButtons = roleButtons

    local roleHelpBtn = Theme:CreateHelpButton(
        roleHeader,
        L["Help: Quick LFG Post"],
        L["Pick your roles (or Auto-Select), use the top Official card (+ Guild & Allies mirror), pick a private category, monitor Live Finder counts, or republish your previous private listing in 1 click via Repeat Last."],
        L["Left-click any category to pick dungeons/notes, Right-click a category to browse matching groups immediately, or click Repeat Last at bottom-right."],
        16
    )
    roleHelpBtn:SetPoint("TOPRIGHT", roleHeader, "TOPRIGHT", -12, -37)
    self.controls.roleHelpBtn = roleHelpBtn

    local roleSuggestBar = CreateFrame("Frame", nil, roleHeader, "BackdropTemplate")
    roleSuggestBar:SetHeight(22)
    roleSuggestBar:SetPoint("TOPLEFT", roleHeader, "TOPLEFT", 52, -75)
    roleSuggestBar:SetPoint("TOPRIGHT", roleHeader, "TOPRIGHT", -8, -75)
    roleSuggestBar:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileEdge = true,
        tileSize = 12,
        edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    roleSuggestBar:SetBackdropColor(0.06, 0.055, 0.05, 0.94)
    roleSuggestBar:SetBackdropBorderColor(0.56, 0.45, 0.24, 0.85)
    roleSuggestBar:EnableMouse(true)
    roleSuggestBar:SetScript("OnEnter", function(selfBar)
        local txt = selfBar._fullSuggestText
        if txt and txt ~= "" then
            GameTooltip:SetOwner(selfBar, "ANCHOR_BOTTOM")
            GameTooltip:SetText(txt, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    roleSuggestBar:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    self.controls.roleSuggestBar = roleSuggestBar

    local roleSuggestTopRim = roleSuggestBar:CreateTexture(nil, "ARTWORK", nil, 1)
    roleSuggestTopRim:SetHeight(1)
    roleSuggestTopRim:SetPoint("TOPLEFT", roleSuggestBar, "TOPLEFT", 1, -1)
    roleSuggestTopRim:SetPoint("TOPRIGHT", roleSuggestBar, "TOPRIGHT", -1, -1)
    roleSuggestTopRim:SetColorTexture(1.0, 0.86, 0.45, 0.16)

    local autoRoleBtn = CreateNativeButton(roleSuggestBar, nil, 84, 18, L["Auto-Select"])
    AutoFitNativeButton(autoRoleBtn, 74, 12, 128)
    autoRoleBtn:SetPoint("RIGHT", roleSuggestBar, "RIGHT", -2, 0)
    autoRoleBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    autoRoleBtn:SetScript("OnClick", function(selfBtn, button)
        if button ~= "RightButton" and selfBtn._scPartyRecruitMode and ns.LFG and ns.LFG.ApplySmartOneClickPreset then
            LFGFrameTab.viewMode = "browse"
            ns.LFG:ApplySmartOneClickPreset("FILL_PARTY")
            return
        end
        LFGFrameTab:ApplyRecommendedRoles(true)
        LFGFrameTab:UpdateViewLayout()
    end)
    autoRoleBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        if selfBtn._scPartyRecruitMode then
            GameTooltip:SetText(L["Recruit Missing Roles"], 1.0, 0.85, 0.20)
            GameTooltip:AddLine(L["Opens Browse filtered to solo players matching the roles still missing in your group."], 0.88, 0.90, 0.94, true)
            GameTooltip:AddLine(L["Right-click: auto-select your personal role."], 0.55, 0.85, 1.0, true)
        else
            GameTooltip:SetText(L["Auto-Select Role"], 1.0, 0.85, 0.20)
            GameTooltip:AddLine(L["Automatically selects the recommended group role(s) for your class and specialization."], 0.88, 0.90, 0.94, true)
        end
        GameTooltip:Show()
    end)
    autoRoleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.autoRoleBtn = autoRoleBtn

    local roleSuggestLbl = roleSuggestBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    roleSuggestLbl:SetPoint("LEFT", roleSuggestBar, "LEFT", 7, 0)
    roleSuggestLbl:SetPoint("RIGHT", autoRoleBtn, "LEFT", -6, 0)
    roleSuggestLbl:SetHeight(14)
    roleSuggestLbl:SetJustifyH("LEFT")
    roleSuggestLbl:SetWordWrap(false)
    self.controls.roleSuggestLbl = roleSuggestLbl

    -- 3) View A: Official Hero Card + Private Category Banners + Live Finder Pulse
    local categoryView = CreateFrame("Frame", nil, body)
    categoryView:SetPoint("TOPLEFT", body, "TOPLEFT", 10, -104)
    categoryView:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -10, 35)
    categoryView:Hide()
    self.controls.categoryView = categoryView

    local officialListCtaBtn = CreateFrame("Button", nil, categoryView, "BackdropTemplate")
    officialListCtaBtn:SetHeight(54)
    officialListCtaBtn:SetPoint("TOPLEFT", categoryView, "TOPLEFT", 6, -4)
    officialListCtaBtn:SetPoint("TOPRIGHT", categoryView, "TOPRIGHT", -6, -4)

    local heroBg = officialListCtaBtn:CreateTexture(nil, "BACKGROUND", nil, -2)
    heroBg:SetPoint("TOPLEFT", officialListCtaBtn, "TOPLEFT", 2, -2)
    heroBg:SetPoint("BOTTOMRIGHT", officialListCtaBtn, "BOTTOMRIGHT", -2, 2)
    heroBg:SetTexture(WHITE8X8)
    heroBg:SetVertexColor(0.08, 0.04, 0.04, 1.0)
    officialListCtaBtn.heroBg = heroBg

    local heroMarble = officialListCtaBtn:CreateTexture(nil, "BACKGROUND", nil, 0)
    heroMarble:SetPoint("TOPLEFT", officialListCtaBtn, "TOPLEFT", 3, -3)
    heroMarble:SetPoint("BOTTOMRIGHT", officialListCtaBtn, "BOTTOMRIGHT", -3, 3)
    heroMarble:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
    heroMarble:SetTexCoord(0.08, 0.92, 0.18, 0.56)
    heroMarble:SetVertexColor(0.56, 0.22, 0.14, 0.55)

    local heroGrad = officialListCtaBtn:CreateTexture(nil, "ARTWORK", nil, 1)
    heroGrad:SetPoint("TOPLEFT", officialListCtaBtn, "TOPLEFT", 3, -3)
    heroGrad:SetPoint("BOTTOMRIGHT", officialListCtaBtn, "BOTTOMRIGHT", -3, 3)
    if Theme and Theme.ApplySafeGradient then
        Theme:ApplySafeGradient(heroGrad, "HORIZONTAL", 0.36, 0.08, 0.04, 0.88, 0.16, 0.06, 0.04, 0.42)
    else
        heroGrad:SetTexture(WHITE8X8)
        heroGrad:SetVertexColor(0.28, 0.08, 0.05, 0.65)
    end
    officialListCtaBtn.heroGrad = heroGrad

    local heroAccent = officialListCtaBtn:CreateTexture(nil, "OVERLAY", nil, 2)
    heroAccent:SetWidth(3)
    heroAccent:SetPoint("TOPLEFT", officialListCtaBtn, "TOPLEFT", 3, -4)
    heroAccent:SetPoint("BOTTOMLEFT", officialListCtaBtn, "BOTTOMLEFT", 3, 4)
    heroAccent:SetColorTexture(0.98, 0.42, 0.18, 0.96)
    officialListCtaBtn.heroAccent = heroAccent

    local heroTopRim = officialListCtaBtn:CreateTexture(nil, "OVERLAY", nil, 1)
    heroTopRim:SetHeight(1)
    heroTopRim:SetPoint("TOPLEFT", officialListCtaBtn, "TOPLEFT", 5, -3)
    heroTopRim:SetPoint("TOPRIGHT", officialListCtaBtn, "TOPRIGHT", -5, -3)
    heroTopRim:SetColorTexture(1.0, 0.80, 0.42, 0.36)

    officialListCtaBtn:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    officialListCtaBtn:SetBackdropBorderColor(0.84, 0.44, 0.20, 0.96)

    local heroHl = officialListCtaBtn:CreateTexture(nil, "HIGHLIGHT")
    heroHl:SetPoint("TOPLEFT", officialListCtaBtn, "TOPLEFT", 3, -3)
    heroHl:SetPoint("BOTTOMRIGHT", officialListCtaBtn, "BOTTOMRIGHT", -3, 3)
    heroHl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    heroHl:SetBlendMode("ADD")
    heroHl:SetAlpha(0.55)

    local heroIconRing = officialListCtaBtn:CreateTexture(nil, "OVERLAY", nil, 1)
    heroIconRing:SetSize(34, 34)
    heroIconRing:SetPoint("LEFT", officialListCtaBtn, "LEFT", 10, 0)
    heroIconRing:SetColorTexture(0.95, 0.62, 0.24, 0.68)

    local heroIconBg = officialListCtaBtn:CreateTexture(nil, "OVERLAY", nil, 2)
    heroIconBg:SetSize(32, 32)
    heroIconBg:SetPoint("CENTER", heroIconRing, "CENTER", 0, 0)
    heroIconBg:SetColorTexture(0.06, 0.05, 0.05, 0.96)

    local heroIcon = officialListCtaBtn:CreateTexture(nil, "OVERLAY", nil, 3)
    heroIcon:SetSize(30, 30)
    heroIcon:SetPoint("CENTER", heroIconRing, "CENTER", 0, 0)
    heroIcon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
    heroIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local officialListHelpBtn = Theme:CreateHelpButton(
        officialListCtaBtn,
        L["Help: Official LFG + SocialCentral Mirror"],
        L["Blizzard restricts public Group Finder creation to the native Official tab (Tab 1). Clicking here switches you there with your roles ready."],
        L["Once you click Blizzard's List button on Tab 1, SocialCentral automatically mirrors your Official listing to Guild, Allies & Friends."],
        15,
        { target = officialListCtaBtn }
    )
    officialListHelpBtn:SetPoint("TOPRIGHT", officialListCtaBtn, "TOPRIGHT", -7, -6)
    officialListHelpBtn:SetFrameLevel(math.max(6, (officialListCtaBtn:GetFrameLevel() or 2) + 4))
    self.controls.officialListHelpBtn = officialListHelpBtn

    local heroChevron = officialListCtaBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heroChevron:SetPoint("BOTTOMRIGHT", officialListCtaBtn, "BOTTOMRIGHT", -10, 7)
    heroChevron:SetText("|cffffd24d>|r")
    heroChevron:SetShadowOffset(1, -1)
    heroChevron:SetShadowColor(0, 0, 0, 0.95)

    local heroTitle = officialListCtaBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heroTitle:SetPoint("TOPLEFT", heroIconRing, "TOPRIGHT", 9, 1)
    heroTitle:SetPoint("RIGHT", officialListHelpBtn, "LEFT", -6, 0)
    heroTitle:SetJustifyH("LEFT")
    heroTitle:SetWordWrap(false)
    heroTitle:SetText(L["List in Official LFG (+ Guild & Allies)"])
    heroTitle:SetTextColor(1.0, 0.88, 0.34)
    heroTitle:SetShadowOffset(1, -1)
    heroTitle:SetShadowColor(0, 0, 0, 0.95)
    officialListCtaBtn.heroTitle = heroTitle

    local heroSub = officialListCtaBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heroSub:SetPoint("TOPLEFT", heroTitle, "BOTTOMLEFT", 0, -2)
    heroSub:SetPoint("RIGHT", heroChevron, "LEFT", -6, 0)
    heroSub:SetJustifyH("LEFT")
    heroSub:SetWordWrap(true)
    heroSub:SetText(L["Public Blizzard Tab 1 listing — mirrored to Guild & Allies automatically."])
    heroSub:SetTextColor(0.88, 0.85, 0.78)
    heroSub:SetShadowOffset(1, -1)
    heroSub:SetShadowColor(0, 0, 0, 0.92)
    officialListCtaBtn.heroSub = heroSub

    officialListCtaBtn:HookScript("OnEnter", function(selfBtn)
        selfBtn:SetBackdropBorderColor(1.0, 0.68, 0.28, 1.0)
    end)
    officialListCtaBtn:HookScript("OnLeave", function(selfBtn)
        local isLive = selfBtn._hasOfficial == true
        if isLive then
            selfBtn:SetBackdropBorderColor(0.28, 0.78, 0.44, 0.96)
        else
            selfBtn:SetBackdropBorderColor(0.84, 0.44, 0.20, 0.96)
        end
    end)
    officialListCtaBtn:SetScript("OnClick", function()
        if _G.LFGParentFrame and _G.LFGParentFrame.IsShown and _G.LFGParentFrame:IsShown() then
            LFGFrameTab:SwitchToOfficialListingTab("GUILD_ALLIES")
            return
        end
        LFGFrameTab.activeCategory = "DUNGEONS"
        LFGFrameTab.viewMode = "activities"
        LFGFrameTab:RefreshData()
        ns:Print("%s", L["Choose an activity below to create a private listing — or press 'I' -> Tab 1 to list publicly in Blizzard Official LFG."])
    end)
    function officialListCtaBtn:SetHeroState(hasOfficial, hasAnyListing, activeItem, isDockedHost)
        self._hasOfficial = (hasOfficial == true)
        local actName = (type(activeItem) == "table" and type(activeItem.activity) == "string" and activeItem.activity ~= "") and activeItem.activity or nil
        if hasOfficial then
            self:SetBackdropBorderColor(0.28, 0.78, 0.44, 0.96)
            if self.heroAccent then self.heroAccent:SetColorTexture(0.26, 0.86, 0.48, 0.96) end
            if self.heroSub then
                if actName then
                    self.heroSub:SetText("|cff45d472" .. L["Live on Official LFG"] .. ":|r |cfff5ebd8" .. actName .. "|r")
                else
                    self.heroSub:SetText("|cff45d472" .. L["Your Official listing is live — click to review or update on Tab 1."] .. "|r")
                end
            end
        elseif hasAnyListing then
            self:SetBackdropBorderColor(0.84, 0.56, 0.22, 0.96)
            if self.heroAccent then self.heroAccent:SetColorTexture(0.98, 0.64, 0.20, 0.96) end
            if self.heroSub then
                if actName then
                    self.heroSub:SetText("|cffffd24d" .. L["Private active"] .. ":|r |cfff5ebd8" .. actName .. "|r")
                else
                    self.heroSub:SetText(L["Private listing active below — or switch to Blizzard Tab 1 to list publicly."])
                end
            end
        else
            self:SetBackdropBorderColor(0.84, 0.44, 0.20, 0.96)
            if self.heroAccent then self.heroAccent:SetColorTexture(0.98, 0.42, 0.18, 0.96) end
            if self.heroSub then
                if isDockedHost == false then
                    self.heroSub:SetText(L["Choose dungeons directly, or press I -> Tab 1 to list publicly."])
                else
                    self.heroSub:SetText(L["Public Blizzard Tab 1 listing — mirrored to Guild & Allies automatically."])
                end
            end
        end
    end
    self.controls.officialListCtaBtn = officialListCtaBtn

    local categoryGuideLbl = categoryView:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    categoryGuideLbl:SetPoint("TOPLEFT", categoryView, "TOPLEFT", 8, -64)
    categoryGuideLbl:SetPoint("TOPRIGHT", categoryView, "TOPRIGHT", -8, -64)
    categoryGuideLbl:SetJustifyH("LEFT")
    categoryGuideLbl:SetWordWrap(true)
    categoryGuideLbl:SetShadowOffset(1, -1)
    categoryGuideLbl:SetShadowColor(0, 0, 0, 0.92)
    self.controls.categoryGuideLbl = categoryGuideLbl

    local categorySectionRule = categoryView:CreateTexture(nil, "ARTWORK", nil, 1)
    categorySectionRule:SetHeight(1)
    categorySectionRule:SetPoint("TOPLEFT", categoryGuideLbl, "BOTTOMLEFT", 0, -4)
    categorySectionRule:SetPoint("TOPRIGHT", categoryGuideLbl, "BOTTOMRIGHT", 0, -4)
    categorySectionRule:SetColorTexture(0.76, 0.58, 0.28, 0.40)
    self.controls.categorySectionRule = categorySectionRule

    local categoryButtons = {}
    for idx, catDef in ipairs(LISTING_CATEGORIES) do
        categoryButtons[#categoryButtons + 1] = CreateCategoryBannerButton(categoryView, catDef, idx, artInfo)
    end
    self.controls.categoryButtons = categoryButtons

    local categoryPulseCard = CreateFrame("Button", nil, categoryView, "BackdropTemplate")
    categoryPulseCard:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    categoryPulseCard:SetBackdropColor(0.065, 0.06, 0.055, 0.96)
    categoryPulseCard:SetBackdropBorderColor(0.46, 0.38, 0.25, 0.88)

    local pulseAccent = categoryPulseCard:CreateTexture(nil, "OVERLAY", nil, 2)
    pulseAccent:SetWidth(3)
    pulseAccent:SetPoint("TOPLEFT", categoryPulseCard, "TOPLEFT", 3, -4)
    pulseAccent:SetPoint("BOTTOMLEFT", categoryPulseCard, "BOTTOMLEFT", 3, 4)
    pulseAccent:SetColorTexture(0.32, 0.72, 0.96, 0.85)
    categoryPulseCard.pulseAccent = pulseAccent

    local pulseTopRim = categoryPulseCard:CreateTexture(nil, "OVERLAY", nil, 1)
    pulseTopRim:SetHeight(1)
    pulseTopRim:SetPoint("TOPLEFT", categoryPulseCard, "TOPLEFT", 5, -3)
    pulseTopRim:SetPoint("TOPRIGHT", categoryPulseCard, "TOPRIGHT", -5, -3)
    pulseTopRim:SetColorTexture(0.45, 0.76, 0.98, 0.20)

    local pulseHl = categoryPulseCard:CreateTexture(nil, "HIGHLIGHT")
    pulseHl:SetPoint("TOPLEFT", categoryPulseCard, "TOPLEFT", 3, -3)
    pulseHl:SetPoint("BOTTOMRIGHT", categoryPulseCard, "BOTTOMRIGHT", -3, 3)
    pulseHl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    pulseHl:SetBlendMode("ADD")
    pulseHl:SetAlpha(0.38)

    local pulseIconRing = categoryPulseCard:CreateTexture(nil, "OVERLAY", nil, 1)
    pulseIconRing:SetSize(26, 26)
    pulseIconRing:SetPoint("LEFT", categoryPulseCard, "LEFT", 10, 0)
    pulseIconRing:SetColorTexture(0.32, 0.72, 0.96, 0.50)

    local pulseIconBg = categoryPulseCard:CreateTexture(nil, "OVERLAY", nil, 2)
    pulseIconBg:SetSize(24, 24)
    pulseIconBg:SetPoint("CENTER", pulseIconRing, "CENTER", 0, 0)
    pulseIconBg:SetColorTexture(0.05, 0.05, 0.06, 0.96)

    local pulseIcon = categoryPulseCard:CreateTexture(nil, "OVERLAY", nil, 3)
    pulseIcon:SetSize(22, 22)
    pulseIcon:SetPoint("CENTER", pulseIconRing, "CENTER", 0, 0)
    pulseIcon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
    pulseIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local pulseActionFs = categoryPulseCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pulseActionFs:SetPoint("RIGHT", categoryPulseCard, "RIGHT", -10, 0)
    pulseActionFs:SetText("|cffffd24d" .. L["Browse"] .. " >|r")
    pulseActionFs:SetShadowOffset(1, -1)
    pulseActionFs:SetShadowColor(0, 0, 0, 0.92)

    local pulseTitle = categoryPulseCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pulseTitle:SetPoint("TOPLEFT", pulseIconRing, "TOPRIGHT", 8, 1)
    pulseTitle:SetPoint("RIGHT", pulseActionFs, "LEFT", -6, 0)
    pulseTitle:SetJustifyH("LEFT")
    pulseTitle:SetWordWrap(false)
    pulseTitle:SetShadowOffset(1, -1)
    pulseTitle:SetShadowColor(0, 0, 0, 0.95)
    categoryPulseCard.pulseTitle = pulseTitle

    local pulseSub = categoryPulseCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pulseSub:SetPoint("TOPLEFT", pulseTitle, "BOTTOMLEFT", 0, -2)
    pulseSub:SetPoint("RIGHT", pulseActionFs, "LEFT", -6, 0)
    pulseSub:SetJustifyH("LEFT")
    pulseSub:SetWordWrap(true)
    pulseSub:SetTextColor(0.76, 0.75, 0.72)
    pulseSub:SetShadowOffset(1, -1)
    pulseSub:SetShadowColor(0, 0, 0, 0.90)
    categoryPulseCard.pulseSub = pulseSub

    categoryPulseCard:HookScript("OnEnter", function(selfBtn)
        selfBtn:SetBackdropBorderColor(0.45, 0.76, 0.98, 0.94)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Live Finder"], 1.0, 0.84, 0.22)
        local sug = selfBtn._suggestedContext
        if sug and sug.activityName then
            local srcLbl = (sug.reason == "quest") and (sug.detail or L["Group Quest"]) or (sug.detail or L["Zone"])
            GameTooltip:AddLine(L["Suggested"] .. ": " .. tostring(sug.activityName) .. " (" .. tostring(srcLbl) .. ")", 0.45, 0.85, 1.0, true)
            GameTooltip:AddLine(L["Left-click: browse active groups · Right-click: prepare listing for %s."]:format(tostring(sug.activityName)), 0.88, 0.90, 0.94, true)
        else
            GameTooltip:AddLine(L["Click to browse active Official, Guild, Allied, and Public groups."], 0.88, 0.90, 0.94, true)
        end
        GameTooltip:Show()
    end)
    categoryPulseCard:HookScript("OnLeave", function(selfBtn)
        selfBtn:SetBackdropBorderColor(0.46, 0.38, 0.25, 0.88)
        if GameTooltip then GameTooltip:Hide() end
    end)
    categoryPulseCard:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    categoryPulseCard:SetScript("OnClick", function(selfBtn, button)
        local sug = selfBtn._suggestedContext
        if button == "RightButton" and sug and sug.category then
            LFGFrameTab.activeCategory = sug.category
            wipe(LFGFrameTab.selectedActivities)
            for _, opt in ipairs(GetBrowseActivityOptions(sug.category) or {}) do
                if opt and (opt.label == sug.activityName or opt.englishName == sug.englishName) then
                    LFGFrameTab.selectedActivities[opt.key] = true
                    break
                end
            end
            LFGFrameTab.viewMode = "activities"
            LFGFrameTab:RefreshData()
            return
        end
        LFGFrameTab:OpenBrowseView()
    end)
    self.controls.categoryPulseCard = categoryPulseCard
    CreateLeaderNoticePanel(categoryView, self.controls)
    CreateLeaderBrowseBar(body, self.controls)

    -- 4) View B: Activity Checklist, Playstyle, Notes & Broadcast View
    local activityView = CreateFrame("Frame", nil, body)
    activityView:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -104)
    activityView:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -12, 35)
    activityView:Hide()
    self.controls.activityView = activityView

    local playstyleDropdown = CreateNativeDropdown(
        activityView,
        "SocialCentralLFGPlaystyleDropdown",
        148,
        24,
        function()
            return GetPlaystyleLabel(LFGFrameTab.playstyle)
        end,
        function(root)
            for _, opt in ipairs(PLAYSTYLE_OPTIONS) do
                AddDropdownMenuChoice(root, L[opt.labelKey], function()
                    return LFGFrameTab.playstyle == opt.id
                end, function()
                    LFGFrameTab.playstyle = opt.id
                    LFGFrameTab:RefreshData()
                end)
            end
        end
    )
    playstyleDropdown:SetPoint("TOPLEFT", activityView, "TOPLEFT", 6, -8)
    playstyleDropdown:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Playstyle"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Optionally tag your group as Relaxed, Fast Clear, Full Clear, or Learning."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    playstyleDropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.playstyleDropdown = playstyleDropdown

    local allLevelsCheck = CreateFrame("CheckButton", nil, activityView, "UICheckButtonTemplate")
    allLevelsCheck:SetSize(22, 22)
    allLevelsCheck:SetPoint("TOPRIGHT", activityView, "TOPRIGHT", -4, -9)
    allLevelsCheck:SetScript("OnClick", function(selfCheck)
        LFGFrameTab.showAllLevels = (selfCheck:GetChecked() == true)
        LFGFrameTab:RefreshData()
    end)
    allLevelsCheck:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["All Level Ranges"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Show activities outside your current character's recommended level range."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    allLevelsCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.allLevelsCheck = allLevelsCheck

    local allLevelsLbl = activityView:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    allLevelsLbl:SetPoint("LEFT", playstyleDropdown, "RIGHT", 4, 0)
    allLevelsLbl:SetPoint("RIGHT", allLevelsCheck, "LEFT", -2, 0)
    allLevelsLbl:SetJustifyH("RIGHT")
    allLevelsLbl:SetWordWrap(false)
    allLevelsLbl:SetText(L["All Level Ranges"])
    allLevelsLbl:SetTextColor(1.0, 0.82, 0.0)

    local actHeaderBar = CreateFrame("Frame", nil, activityView, "BackdropTemplate")
    actHeaderBar:SetHeight(26)
    actHeaderBar:SetPoint("TOPLEFT", activityView, "TOPLEFT", 4, -36)
    actHeaderBar:SetPoint("TOPRIGHT", activityView, "TOPRIGHT", -4, -36)
    actHeaderBar:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileEdge = true,
        tileSize = 12,
        edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    actHeaderBar:SetBackdropColor(0.07, 0.065, 0.06, 0.94)
    actHeaderBar:SetBackdropBorderColor(0.56, 0.45, 0.24, 0.85)

    local actAccentBar = actHeaderBar:CreateTexture(nil, "OVERLAY", nil, 2)
    actAccentBar:SetWidth(3)
    actAccentBar:SetPoint("TOPLEFT", actHeaderBar, "TOPLEFT", 1, -1)
    actAccentBar:SetPoint("BOTTOMLEFT", actHeaderBar, "BOTTOMLEFT", 1, 1)
    actAccentBar:SetColorTexture(0.32, 0.68, 1.00, 0.92)
    actHeaderBar.accentBar = actAccentBar

    local actCatIcon = actHeaderBar:CreateTexture(nil, "ARTWORK", nil, 2)
    actCatIcon:SetSize(16, 16)
    actCatIcon:SetPoint("LEFT", actHeaderBar, "LEFT", 7, 0)
    actCatIcon:SetTexture("Interface\\Icons\\Ability_DualWield")
    actCatIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    actHeaderBar.catIcon = actCatIcon
    self.controls.actHeaderBar = actHeaderBar

    local masterCatCheck = CreateFrame("CheckButton", nil, actHeaderBar, "UICheckButtonTemplate")
    masterCatCheck:SetSize(20, 20)
    masterCatCheck:SetPoint("LEFT", actCatIcon, "RIGHT", 4, 0)
    masterCatCheck:SetScript("OnClick", function(selfCheck)
        local targetState = (selfCheck:GetChecked() == true) and true or nil
        local items = LFGFrameTab:GetFilteredCategoryActivities(LFGFrameTab.activeCategory, LFGFrameTab.showAllLevels)
        for i = 1, #items do
            LFGFrameTab.selectedActivities[items[i].id] = targetState
        end
        LFGFrameTab:RefreshData()
    end)
    masterCatCheck:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Select All / None"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Quickly check or uncheck all visible activities in this category."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    masterCatCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.masterCatCheck = masterCatCheck

    local modeDropdown = CreateNativeDropdown(
        actHeaderBar,
        "SocialCentralLFGModeDropdown",
        130,
        22,
        function()
            return GetListingModeLabel(LFGFrameTab.listingMode)
        end,
        function(root)
            for _, opt in ipairs(LISTING_MODES) do
                AddDropdownMenuChoice(root, L[opt.labelKey], function()
                    return LFGFrameTab.listingMode == opt.id
                end, function()
                    LFGFrameTab.listingMode = opt.id
                    LFGFrameTab:RefreshData()
                end)
            end
        end
    )
    modeDropdown:SetPoint("RIGHT", actHeaderBar, "RIGHT", -3, 0)
    modeDropdown:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Listing Mode"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Choose Looking for Group (solo) or Recruiting for Group (LFM)."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    modeDropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.modeDropdown = modeDropdown

    local masterCatLabel = actHeaderBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    masterCatLabel:SetPoint("LEFT", masterCatCheck, "RIGHT", 4, 0)
    masterCatLabel:SetPoint("RIGHT", modeDropdown, "LEFT", -6, 0)
    masterCatLabel:SetJustifyH("LEFT")
    masterCatLabel:SetWordWrap(false)
    masterCatLabel:SetText(L["Dungeons"])
    masterCatLabel:SetTextColor(1.0, 0.82, 0.0)
    self.controls.masterCatLabel = masterCatLabel

    local actList = Theme:CreateScrollList(activityView, 24, CreateActivityRow, UpdateActivityRow)
    actList.container:SetPoint("TOPLEFT", activityView, "TOPLEFT", 6, -66)
    actList.container:SetPoint("BOTTOMRIGHT", activityView, "BOTTOMRIGHT", -6, 98)
    Theme:ApplyBackdrop(actList.container, "none")
    local origActRender = actList.Render
    local function ShowButtonChild(ch)
        if ch ~= actList.viewport and ch ~= actList.track and ch.GetObjectType and ch:GetObjectType() == "Button" then
            ch:SetShown(actList._needsScroll)
        end
    end
    function actList:Render()
        if origActRender then
            origActRender(self)
        end
        local needsScroll = (self.thumb and self.thumb.IsShown and self.thumb:IsShown()) == true
        self._needsScroll = needsScroll
        if self.track and self.track.SetShown then
            self.track:SetShown(needsScroll)
        end
        if Compat.ForEachChild then
            Compat.ForEachChild(self.container, ShowButtonChild)
        end
    end
    self.activityList = actList

    local commentBackdrop = CreateFrame("Frame", nil, activityView, "BackdropTemplate")
    commentBackdrop:SetPoint("BOTTOMLEFT", activityView, "BOTTOMLEFT", 6, 34)
    commentBackdrop:SetPoint("BOTTOMRIGHT", activityView, "BOTTOMRIGHT", -6, 34)
    commentBackdrop:SetHeight(56)
    if Theme.ApplyInputBackdrop then
        Theme:ApplyInputBackdrop(commentBackdrop)
    else
        commentBackdrop:SetBackdrop({
            bgFile = WHITE8X8,
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        commentBackdrop:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
        commentBackdrop:SetBackdropBorderColor(0.45, 0.42, 0.36, 0.9)
    end
    self.controls.commentBackdrop = commentBackdrop

    local commentBox = CreateFrame("EditBox", nil, commentBackdrop)
    commentBox:SetPoint("TOPLEFT", commentBackdrop, "TOPLEFT", 8, -6)
    commentBox:SetPoint("BOTTOMRIGHT", commentBackdrop, "BOTTOMRIGHT", -8, 21)
    commentBox:SetMultiLine(true)
    commentBox:SetAutoFocus(false)
    commentBox:SetMaxLetters(76)
    commentBox:SetFontObject(ChatFontNormal)
    commentBox:SetTextColor(1.0, 1.0, 1.0)
    local commentPlaceholder = commentBackdrop:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    commentPlaceholder:SetPoint("TOPLEFT", commentBox, "TOPLEFT", 1, -1)
    commentPlaceholder:SetPoint("TOPRIGHT", commentBox, "TOPRIGHT", -1, -1)
    commentPlaceholder:SetJustifyH("LEFT")
    commentPlaceholder:SetText(L["More details about the group (optional)"])

    local autoNoteBtn = CreateNativeButton(commentBackdrop, nil, 56, 18, L["Auto"])
    AutoFitNativeButton(autoNoteBtn, 46, 12, 76)
    autoNoteBtn:SetPoint("BOTTOMLEFT", commentBackdrop, "BOTTOMLEFT", 6, 4)
    autoNoteBtn:SetScript("OnClick", function()
        if ns.LFG and ns.LFG.BuildSmartListingNote then
            local smartTxt = ns.LFG:BuildSmartListingNote()
            if smartTxt and smartTxt ~= "" then
                commentBox:SetText(smartTxt)
                commentBox:ClearFocus()
            end
        end
    end)
    autoNoteBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Auto-Fill Smart Note"], 1.0, 0.85, 0.20)
        local preview = (ns.LFG and ns.LFG.BuildSmartListingNote) and ns.LFG:BuildSmartListingNote() or ""
        if preview ~= "" then
            GameTooltip:AddLine(preview, 0.45, 0.92, 0.55, true)
        end
        GameTooltip:AddLine(L["Automatically fills your live party missing roles or your level, spec & role."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    autoNoteBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.autoNoteBtn = autoNoteBtn

    local commentCounter = commentBackdrop:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    commentCounter:SetPoint("BOTTOMRIGHT", commentBackdrop, "BOTTOMRIGHT", -7, 5)
    commentCounter:SetText("0/76")
    commentBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        LFGFrameTab.commentText = txt
        commentPlaceholder:SetShown(txt == "")
        local n = #txt
        commentCounter:SetText(tostring(n) .. "/76")
        if n >= 70 then
            commentCounter:SetTextColor(1.0, 0.36, 0.32)
        elseif n > 44 then
            commentCounter:SetTextColor(1.0, 0.78, 0.24)
        else
            commentCounter:SetTextColor(0.62, 0.64, 0.68)
        end
    end)
    commentBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    commentBox:SetScript("OnEnterPressed", function(selfBox)
        if IsShiftKeyDown and IsShiftKeyDown() then
            if selfBox.Insert then selfBox:Insert("\n") end
            return
        end
        selfBox:ClearFocus()
    end)
    self.controls.commentBox = commentBox

    local broadcastDropdown = CreateNativeDropdown(
        activityView,
        "SocialCentralLFGBroadcastDropdown",
        162,
        24,
        function()
            return GetBroadcastLabel(LFGFrameTab.broadcastMode)
        end,
        function(root)
            local showGuildOpts = (not ns.Compat or not ns.Compat.ShouldShowGuildFeatures) or ns.Compat.ShouldShowGuildFeatures()
            for _, opt in ipairs(BROADCAST_OPTIONS) do
                if (opt.id ~= "CLAN" and opt.id ~= "GCHAT") or showGuildOpts then
                    AddDropdownMenuChoice(root, L[opt.labelKey], function()
                        return LFGFrameTab.broadcastMode == opt.id
                    end, function()
                        LFGFrameTab.broadcastMode = opt.id
                        LFGFrameTab:RefreshData()
                    end)
                end
            end
        end
    )
    broadcastDropdown:SetPoint("BOTTOMRIGHT", activityView, "BOTTOMRIGHT", -6, 4)
    broadcastDropdown:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Broadcast Destination"], 1.0, 0.85, 0.20)
        GameTooltip:AddLine(L["Choose where your listing goes: Private Guild & Allies, Guild Chat (/g), or Blizzard's Official Group Finder."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    broadcastDropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.controls.broadcastDropdown = broadcastDropdown

    local broadcastLbl = activityView:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    broadcastLbl:SetPoint("LEFT", activityView, "BOTTOMLEFT", 6, 16)
    broadcastLbl:SetPoint("RIGHT", broadcastDropdown, "LEFT", -6, 0)
    broadcastLbl:SetJustifyH("RIGHT")
    broadcastLbl:SetWordWrap(false)
    broadcastLbl:SetText(L["Broadcast to"])
    broadcastLbl:SetTextColor(1.0, 0.82, 0.0)

    -- 5) View C: Scrollable Native Browse List over groupfinder-background cliff illustration
    local list = Theme:CreateScrollList(body, 74, CreateLfgRow, UpdateLfgRow)
    list.container:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -81)
    list.container:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -12, 32)
    list.container:Hide()
    if list.container and list.container.HookScript then
        list.container:HookScript("OnLeave", function()
            if LFGFrameTab._deferredBrowseRefresh then
                LFGFrameTab:ScheduleDeferredBrowseFlush(0.25)
            end
        end)
    end
    if list.viewport and list.viewport.SetClipsChildren then
        list.viewport:SetClipsChildren(true)
    end
    Theme:ApplyBackdrop(list.container, "none")

    if list.emptyLabel then
        local emptyCard = CreateFrame("Frame", nil, list.viewport, "BackdropTemplate")
        emptyCard:SetPoint("TOPLEFT", list.viewport, "TOPLEFT", 10, -18)
        emptyCard:SetWidth(308)
        emptyCard:SetHeight(84)
        emptyCard:SetFrameLevel(math.max(2, (list.viewport:GetFrameLevel() or 2) + 2))
        emptyCard:Hide()
        list._emptyCard = emptyCard

        local emptyAccent = emptyCard:CreateTexture(nil, "OVERLAY", nil, 2)
        emptyAccent:SetWidth(3)
        emptyAccent:SetPoint("TOPLEFT", emptyCard, "TOPLEFT", 4, -5)
        emptyAccent:SetPoint("BOTTOMLEFT", emptyCard, "BOTTOMLEFT", 4, 5)
        emptyAccent:SetColorTexture(0.85, 0.66, 0.24, 0.85)
        emptyCard.accent = emptyAccent

        list.emptyLabel:SetParent(emptyCard)
        list.emptyLabel:ClearAllPoints()
        list.emptyLabel:SetPoint("TOPLEFT", emptyCard, "TOPLEFT", 15, -12)
        list.emptyLabel:SetPoint("TOPRIGHT", emptyCard, "TOPRIGHT", -14, -12)
        list.emptyLabel:SetFontObject(GameFontNormal)
        list.emptyLabel:SetJustifyH("LEFT")
        list.emptyLabel:SetWordWrap(true)

        local emptyResetBtn = CreateNativeButton(emptyCard, nil, 186, 22, L["Reset Filters & Show All"])
        AutoFitNativeButton(emptyResetBtn, 160, 18, 250)
        emptyResetBtn:SetPoint("TOPLEFT", list.emptyLabel, "BOTTOMLEFT", 0, -10)
        StyleNativeButton(emptyResetBtn, true)
        emptyResetBtn:SetScript("OnClick", function()
            LFGFrameTab:ResetAllBrowseFiltersAndSearch()
        end)
        emptyResetBtn:Hide()
        emptyCard.resetBtn = emptyResetBtn

        local emptyWatchBtn = CreateNativeButton(emptyCard, nil, 200, 22, L["Watch This Dungeon in Official Chat"])
        AutoFitNativeButton(emptyWatchBtn, 160, 18, 260)
        emptyWatchBtn:SetPoint("TOPLEFT", emptyResetBtn, "BOTTOMLEFT", 0, -6)
        StyleNativeButton(emptyWatchBtn, false)
        emptyWatchBtn:SetScript("OnClick", function()
            local wt = LFGFrameTab._emptyWatchTarget
            if wt and wt.key and LFGFrameTab.ToggleActivityWatched then
                LFGFrameTab:ToggleActivityWatched(wt.key, wt.label)
            end
        end)
        emptyWatchBtn:SetScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(L["LFG Watcher Alert"], 1.0, 0.85, 0.20)
            GameTooltip:AddLine(L["Notifies you automatically the instant a matching group appears in Official LFG, Guild, or public chat."], 0.88, 0.90, 0.94, true)
            GameTooltip:Show()
        end)
        emptyWatchBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        emptyWatchBtn:Hide()
        emptyCard.watchBtn = emptyWatchBtn
    end

    local origListRefreshTheme = list.RefreshTheme
    function list:RefreshTheme()
        if origListRefreshTheme then
            origListRefreshTheme(self)
        end
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(self.container, "none")
        if self._emptyCard then
            Theme:ApplyBackdrop(self._emptyCard, "surface", p)
            if self._emptyCard.accent then
                local ac = (p and p.accent) or { 0.85, 0.66, 0.24 }
                self._emptyCard.accent:SetColorTexture(ac[1], ac[2], ac[3], 0.85)
            end
        end
        if self.emptyLabel then
            local tp = (p and p.textPrimary) or { 0.94, 0.90, 0.80 }
            self.emptyLabel:SetTextColor(tp[1], tp[2], tp[3])
        end
    end

    local origListRender = list.Render
    local function ShowListButtonChild(ch)
        if ch ~= list.viewport and ch ~= list.track and ch.GetObjectType and ch:GetObjectType() == "Button" then
            ch:SetShown(list._needsScroll)
        end
    end
    function list:Render()
        if origListRender then
            origListRender(self)
        end
        local p = Theme:GetPalette()
        if self._emptyCard and self.emptyLabel then
            local showEmpty = self.emptyLabel:IsShown() == true
            self._emptyCard:SetShown(showEmpty)
            if showEmpty then
                Theme:ApplyBackdrop(self._emptyCard, "surface", p)
                local rawVw = math.floor((self.viewport and self.viewport:GetWidth() or 308) - 20)
                local vw = math.max(220, math.min(540, rawVw))
                self._emptyCard:SetWidth(vw)
                local txtH = math.max(24, math.ceil(self.emptyLabel:GetStringHeight() or 28))
                local showReset = (LFGFrameTab._emptyHasActiveFilters == true)
                if self._emptyCard.resetBtn then
                    self._emptyCard.resetBtn:SetShown(showReset)
                end
                local wt = LFGFrameTab._emptyWatchTarget
                local showWatch = (wt ~= nil and type(wt.label) == "string" and wt.label ~= "")
                if self._emptyCard.watchBtn then
                    self._emptyCard.watchBtn:SetShown(showWatch)
                    if showWatch then
                        local isW = LFGFrameTab.IsActivityWatched and LFGFrameTab:IsActivityWatched(wt.key, wt.label)
                        local wSig = tostring(wt.key) .. ":" .. tostring(wt.label) .. ":" .. tostring(isW == true) .. ":" .. tostring(showReset) .. ":" .. tostring(vw) .. ":" .. tostring(p and p.key or "")
                        if self._emptyCard._lastWatchSig ~= wSig then
                            self._emptyCard._lastWatchSig = wSig
                            local shortName = wt.label
                            if #shortName > 22 then
                                shortName = ((Compat.TruncateUtf8 and Compat.TruncateUtf8(shortName, 21)) or shortName:sub(1, 21)) .. "..."
                            end
                            self._emptyCard.watchBtn:SetText(isW and ("|cff3fb950" .. L["Watching: %s"]:format(shortName) .. "|r") or L["Watch: %s"]:format(shortName))
                            AutoFitNativeButton(self._emptyCard.watchBtn, 160, 18, math.max(180, vw - 30))
                            StyleNativeButton(self._emptyCard.watchBtn, isW == true)
                            self._emptyCard.watchBtn:ClearAllPoints()
                            if showReset and self._emptyCard.resetBtn then
                                self._emptyCard.watchBtn:SetPoint("TOPLEFT", self._emptyCard.resetBtn, "BOTTOMLEFT", 0, -6)
                            else
                                self._emptyCard.watchBtn:SetPoint("TOPLEFT", self.emptyLabel, "BOTTOMLEFT", 0, -10)
                            end
                        end
                    end
                end
                local extraH = 24
                if showReset then extraH = extraH + 32 end
                if showWatch then extraH = extraH + (showReset and 28 or 32) end
                self._emptyCard:SetHeight(txtH + extraH)
            end
        end
        if self.emptyLabel then
            local tp = (p and p.textPrimary) or { 0.94, 0.90, 0.80 }
            self.emptyLabel:SetTextColor(tp[1], tp[2], tp[3])
        end
        local needsScroll = (self.thumb and self.thumb.IsShown and self.thumb:IsShown()) == true
        self._needsScroll = needsScroll
        if self.track and self.track.SetShown then
            self.track:SetShown(needsScroll)
        end
        if Compat.ForEachChild then
            Compat.ForEachChild(self.container, ShowListButtonChild)
        end
    end
    self.list = list

    -- 6) Unified Native Bottom Action Bar shared cleanly across Categories / Activities / Browse
    local sendMsgBtn = CreateNativeButton(body, nil, 136, 21, L["Send Message"])
    AutoFitNativeButton(sendMsgBtn, 96, 16, 156)
    sendMsgBtn:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 10, 5)
    sendMsgBtn:SetScript("OnClick", function()
        local sel = LFGFrameTab.selectedItem
        if not sel then return end
        if sel.isSelf then
            LFGFrameTab:StartEditListing(sel)
            return
        end
        OpenPlayerWhisper(sel)
    end)
    sendMsgBtn:Hide()
    self.controls.sendMsgBtn = sendMsgBtn

    local inviteBtn = CreateNativeButton(body, nil, 96, 21, L["Invite"])
    AutoFitNativeButton(inviteBtn, 78, 14, 112)
    inviteBtn:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -10, 5)
    inviteBtn:SetScript("OnClick", function()
        local sel = LFGFrameTab.selectedItem
        if sel and sel.isSelf then
            if ns.Clan and ns.Clan.ClearMyLFG then
                ns.Clan:ClearMyLFG(true)
            end
            ns:Print("%s", L["Your listing has been removed."])
            LFGFrameTab:HandleOwnListingRemoved()
            if C_Timer and C_Timer.After and C_LFGList and C_LFGList.HasActiveEntryInfo then
                C_Timer.After(0.75, function()
                    if Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true and not IsCombatLocked() then
                        ns:Print("%s", L["Click Blizzard's Remove button on the Official Listing tab to end your public listing."])
                        LFGFrameTab:SwitchToOfficialListingTab(nil)
                    end
                end)
            end
            return
        end
        if sel and ns.LFG and ns.LFG.ExecuteRowAction and sel.isSelf ~= true then
            ns.LFG:ExecuteRowAction(sel, true)
            LFGFrameTab:RefreshData()
            return
        end
        local canInviteLfg, invTarget, invBnetId = ResolveLfgInviteTarget(sel)
        if canInviteLfg and Compat.Invite then
            Compat.Invite(invTarget, invBnetId)
        end
    end)
    AttachNonLeaderButtonTooltip(inviteBtn, L["Invite"], nil, "invite")
    inviteBtn:Hide()
    self.controls.inviteBtn = inviteBtn

    local listGroupBtn = CreateNativeButton(body, nil, 102, 21, L["List Self"])
    AutoFitNativeButton(listGroupBtn, 86, 14, 134)
    listGroupBtn:SetPoint("BOTTOM", body, "BOTTOM", 12, 5)
    listGroupBtn:SetScript("OnClick", function()
        local selfListing = LFGFrameTab:GetSelfActiveListing()
        if selfListing then
            LFGFrameTab:StartEditListing(selfListing)
        else
            local inGroup = Compat.IsInGroup and Compat.IsInGroup()
            LFGFrameTab.listingMode = inGroup and "LFM" or "LFG"
            LFGFrameTab.viewMode = "categories"
            LFGFrameTab:RefreshData()
        end
    end)
    AttachNonLeaderButtonTooltip(listGroupBtn, L["List Self"], nil, "listing")
    listGroupBtn:Hide()
    self.controls.listGroupBtn = listGroupBtn

    local browseGroupsBtn = CreateNativeButton(body, nil, 124, 21, L["Browse Groups"])
    AutoFitNativeButton(browseGroupsBtn, 108, 20, 152)
    browseGroupsBtn:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 10, 5)
    browseGroupsBtn:SetScript("OnClick", function()
        LFGFrameTab:OpenBrowseView()
    end)
    browseGroupsBtn:Hide()
    self.controls.browseGroupsBtn = browseGroupsBtn

    local repostLastBtn = CreateNativeButton(body, nil, 134, 21, L["Repeat Last"])
    AutoFitNativeButton(repostLastBtn, 118, 18, 220)
    repostLastBtn:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -10, 5)
    repostLastBtn:SetScript("OnClick", function()
        LFGFrameTab:RepostLastListing()
    end)
    repostLastBtn:SetScript("OnEnter", function(selfBtn)
        local d = LFGFrameTab:GetLastLfgDraft()
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Repeat Last Listing"], 1.0, 0.85, 0.20)
        if d then
            if d.summary and d.summary ~= "" then
                GameTooltip:AddLine(d.summary, 0.45, 0.92, 0.55, true)
            end
            if d.note and d.note ~= "" then
                GameTooltip:AddLine("\"" .. d.note .. "\"", 0.88, 0.90, 0.94, true)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["1-click republishes your previous private Guild, Allies & Friends listing immediately."], 0.55, 0.85, 1.0, true)
        GameTooltip:Show()
    end)
    repostLastBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    repostLastBtn:Hide()
    self.controls.repostLastBtn = repostLastBtn

    local backBtn = CreateNativeButton(body, nil, 106, 21, L["Back"])
    AutoFitNativeButton(backBtn, 92, 18, 124)
    backBtn:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 10, 5)
    backBtn:SetScript("OnClick", function()
        LFGFrameTab.viewMode = "categories"
        LFGFrameTab:RefreshData()
    end)
    backBtn:Hide()
    self.controls.backBtn = backBtn

    local listSelfBtn = CreateNativeButton(body, nil, 114, 21, L["List Self"])
    AutoFitNativeButton(listSelfBtn, 100, 18, 146)
    listSelfBtn:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -10, 5)
    listSelfBtn:SetScript("OnClick", function()
        LFGFrameTab:SubmitListing()
    end)
    AttachNonLeaderButtonTooltip(listSelfBtn, L["List Self"], nil, "listing")
    listSelfBtn:Hide()
    self.controls.listSelfBtn = listSelfBtn

    local unlistBtn = CreateNativeButton(body, nil, 90, 21, L["Delete Listing"])
    AutoFitNativeButton(unlistBtn, 86, 16, 132)
    unlistBtn:SetPoint("BOTTOM", body, "BOTTOM", -8, 5)
    unlistBtn:SetScript("OnClick", function()
        if ns.Clan and ns.Clan.ClearMyLFG then
            ns.Clan:ClearMyLFG(true)
        end
        ns:Print("%s", L["Your listing has been removed."])
        LFGFrameTab:HandleOwnListingRemoved()
        if C_Timer and C_Timer.After and C_LFGList and C_LFGList.HasActiveEntryInfo then
            C_Timer.After(0.75, function()
                if Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true and not IsCombatLocked() then
                    ns:Print("%s", L["Click Blizzard's Remove button on the Official Listing tab to end your public listing."])
                    LFGFrameTab:SwitchToOfficialListingTab(nil)
                end
            end)
        end
    end)
    unlistBtn:Hide()
    self.controls.unlistBtn = unlistBtn

    local listHelpBtn = Theme:CreateHelpButton(
        body,
        L["Help: Quick LFG Post"],
        L["Creates or edits a customizable private listing with Playstyle, level visibility, smart Auto note generation, and Broadcast destination controls."],
        L["Check one or more activities (or check all in header), click Auto to fill your live group/spec note, pick Broadcast destination (Guild & Allies, Guild Chat /g, or Official LFG), and click List Self."]
    )
    listHelpBtn:SetPoint("RIGHT", listSelfBtn, "LEFT", -6, 0)
    listHelpBtn:Hide()
    self.controls.listHelpBtn = listHelpBtn
end

function LFGFrameTab:BuildSubPanel(hostFrame)
    local parent = hostFrame or _G.LFGParentFrame or EnsureStandaloneLfgHost()
    if (self.subPanel and self.subPanel._scBuiltOk) or not parent then
        return self.subPanel
    end
    local artInfo = HarvestLfgListingArt(true)
    local useLfgHost = (_G.LFGParentFrame ~= nil and parent == _G.LFGParentFrame)
    local ThemeRef = ns.Theme
    local built = ThemeRef and ThemeRef.BuildAtomicFrame and ThemeRef:BuildAtomicFrame("SocialCentralLFGSubPanel", function()
        local okTpl, p = pcall(CreateFrame, "Frame", "SocialCentralLFGSubPanel", parent, "PortraitFrameTemplateNoCloseButton")
        if not okTpl or not p then
            p = CreateFrame("Frame", "SocialCentralLFGSubPanel", parent)
        end
        return p
    end, function(candidate)
        BuildSubPanelUnsafe(self, parent, candidate, useLfgHost, artInfo)
    end, function()
        self.subPanel = nil
        wipe(self.controls)
    end)
    if built then
        self.subPanel = built
        self:UpdateViewLayout()
        self:RefreshTheme()
    end
    return built
end

function LFGFrameTab:EnsureNativeBridgeBar()
    local parent = _G.LFGParentFrame
    if not parent then return nil end
    if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
        if self.nativeBridgeBar then
            self.nativeBridgeBar:Hide()
        end
        return nil
    end
    if self.nativeBridgeBar then
        return self.nativeBridgeBar
    end

    local bar = CreateFrame("Frame", "SocialCentralLFGNativeBridgeBar", parent, "BackdropTemplate")
    bar:SetHeight(54)
    bar:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 6, -2)
    bar:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", -6, -2)
    bar:SetFrameLevel(math.max(10, ((parent.GetFrameLevel and parent:GetFrameLevel()) or 1) + 4))
    bar:EnableMouse(true)

    local solidBg = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints(bar)
    solidBg:SetTexture(WHITE8X8)
    local initPal = Theme:GetPalette()
    local initBg = (initPal and initPal.windowBg) or { 0.08, 0.075, 0.07 }
    solidBg:SetVertexColor(initBg[1], initBg[2], initBg[3], 1.0)
    bar._solidOpaqueBg = solidBg
    bar._scNoBlizzHeader = true
    Theme:ApplyBackdrop(bar, "surface", initPal)

    local barAccent = bar:CreateTexture(nil, "OVERLAY", nil, 2)
    barAccent:SetWidth(3)
    barAccent:SetPoint("TOPLEFT", bar, "TOPLEFT", 3, -4)
    barAccent:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 3, 4)
    barAccent:SetColorTexture(0.95, 0.62, 0.22, 0.92)
    bar._accentBar = barAccent

    local barTopRim = bar:CreateTexture(nil, "OVERLAY", nil, 1)
    barTopRim:SetHeight(1)
    barTopRim:SetPoint("TOPLEFT", bar, "TOPLEFT", 5, -3)
    barTopRim:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -5, -3)
    barTopRim:SetColorTexture(1.0, 0.84, 0.40, 0.30)
    bar._topRim = barTopRim

    local barLogo = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    barLogo:SetSize(14, 14)
    barLogo:SetPoint("TOPLEFT", bar, "TOPLEFT", 10, -5)
    barLogo:SetTexture(ICON_TEX)

    local helpBtn = Theme:CreateHelpButton(
        bar,
        L["Help: Official LFG + SocialCentral Mirror"],
        L["Auto-Mirror captures listings created on Tab 1 and broadcasts them to Guild, Allies, and Friends, while showing live applicants and one-click Guild Chat / Delist controls."],
        L["Toggle Auto-Mirror on Tab 1, Share to pre-fill Guild Chat (/g), View Groups to inspect Guild, Allied & Public groups, or Delist directly from Tab 2 when your party fills."],
        16,
        { target = bar }
    )
    helpBtn:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -7, -5)
    bar.helpBtn = helpBtn

    local quickBtn = Theme.CreateOfficialQuickButton and Theme:CreateOfficialQuickButton(bar, {
        name = "SocialCentralLFGMirrorQuickBtn",
        size = 18,
        title = L["Group Finder (I)"],
        tooltipAnchor = "ANCHOR_RIGHT",
        getStatusState = GetLfgQuickStatusState,
        getTooltipLines = GetLfgQuickTooltipLines,
        buildMenu = function(root)
            BuildLfgQuickOptionsMenu(root, true)
        end,
    })
    if quickBtn then
        quickBtn:SetPoint("RIGHT", helpBtn, "LEFT", -4, 0)
        bar.quickBtn = quickBtn
    end

    local statusLbl = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusLbl:SetPoint("LEFT", barLogo, "RIGHT", 6, 0)
    statusLbl:SetPoint("RIGHT", quickBtn or helpBtn, "LEFT", -6, 0)
    statusLbl:SetJustifyH("LEFT")
    statusLbl:SetWordWrap(false)
    bar.statusLbl = statusLbl

    local rowRule = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    rowRule:SetHeight(1)
    rowRule:SetPoint("TOPLEFT", bar, "TOPLEFT", 8, -23)
    rowRule:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -8, -23)
    rowRule:SetColorTexture(0.68, 0.56, 0.28, 0.25)
    bar._rowRule = rowRule

    local mirrorDropdown = CreateNativeDropdown(
        bar,
        "SocialCentralOfficialMirrorDropdown",
        136,
        22,
        function()
            local m = (ns.Clan and ns.Clan.GetOfficialLfgSyncMode) and ns.Clan:GetOfficialLfgSyncMode() or "GUILD_ALLIES"
            return GetOfficialMirrorLabel(m)
        end,
        function(root)
            local showGuildOpts = (not ns.Compat or not ns.Compat.ShouldShowGuildFeatures) or ns.Compat.ShouldShowGuildFeatures()
            for _, opt in ipairs(OFFICIAL_MIRROR_OPTIONS) do
                if opt.id ~= "GUILD_ONLY" or showGuildOpts then
                    AddDropdownMenuChoice(root, L[opt.fullKey or opt.labelKey], function()
                        local cur = (ns.Clan and ns.Clan.GetOfficialLfgSyncMode) and ns.Clan:GetOfficialLfgSyncMode() or "GUILD_ALLIES"
                        return cur == opt.id
                    end, function()
                        if ns.Clan and ns.Clan.SetOfficialLfgSyncMode then
                            ns.Clan:SetOfficialLfgSyncMode(opt.id)
                        end
                        LFGFrameTab:UpdateNativeBridgeBar()
                    end)
                end
            end
        end
    )
    mirrorDropdown:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 6, 5)
    bar.mirrorDropdown = mirrorDropdown

    local viewBtn = CreateNativeButton(bar, nil, 100, 20, L["View Groups (%d)"]:format(0))
    AutoFitNativeButton(viewBtn, 96, 16, 152)
    viewBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -6, 5)
    viewBtn:SetScript("OnClick", function()
        if IsCombatLocked() then
            ns:Print("%s", L["Unavailable during combat."])
            return
        end
        if LFGFrameTab.active then
            LFGFrameTab:HideSubPanel(true)
            return
        end
        if ns.Clan and ns.Clan.RequestClanSync and IsInGuild and IsInGuild() then
            ns.Clan:RequestClanSync()
        end
        LFGFrameTab.viewMode = "browse"
        LFGFrameTab:ShowSubPanel()
    end)
    bar.viewBtn = viewBtn

    local shareGchatBtn = CreateNativeButton(bar, nil, 76, 20, L["Chat (/g)"])
    shareGchatBtn:SetPoint("LEFT", mirrorDropdown, "RIGHT", 4, 0)
    shareGchatBtn:SetPoint("RIGHT", viewBtn, "LEFT", -4, 0)
    shareGchatBtn:SetScript("OnClick", function()
        if ns.Clan and ns.Clan.ShareActiveOfficialToGuildChat then
            ns.Clan:ShareActiveOfficialToGuildChat()
        end
    end)
    shareGchatBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Share in Guild Chat (/g)"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Pre-fills Guild Chat (/g) with your active Official LFG activity and details."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    shareGchatBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    shareGchatBtn:Hide()
    bar.shareGchatBtn = shareGchatBtn

    local privateListBtn = CreateNativeButton(bar, nil, 72, 20, L["Private"])
    privateListBtn:SetPoint("LEFT", mirrorDropdown, "RIGHT", 4, 0)
    privateListBtn:SetPoint("RIGHT", viewBtn, "LEFT", -4, 0)
    privateListBtn:SetScript("OnClick", function()
        if IsCombatLocked() then
            ns:Print("%s", L["Unavailable during combat."])
            return
        end
        local inGroup = Compat.IsInGroup and Compat.IsInGroup()
        LFGFrameTab.listingMode = inGroup and "LFM" or "LFG"
        if LFGFrameTab.broadcastMode == "OFFICIAL" then
            LFGFrameTab.broadcastMode = "ALL"
        end
        LFGFrameTab.viewMode = "categories"
        LFGFrameTab:ShowSubPanel()
    end)
    privateListBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Private [SC]"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Create a private group listing visible only to your Guild, Allied Guilds & Friends (hidden from public LFG)."], 0.88, 0.90, 0.94, true)
        if selfBtn._scNonLeader then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(FormatLeaderOnlyMessage(selfBtn._scLeaderName), 1.0, 0.45, 0.35, true)
        end
        GameTooltip:Show()
    end)
    privateListBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.privateListBtn = privateListBtn

    local postGroupBtn = CreateNativeButton(bar, nil, 136, 20, L["List Official"])
    AutoFitNativeButton(postGroupBtn, 118, 16, 175)
    postGroupBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -8, 5)
    postGroupBtn:SetScript("OnClick", function()
        if IsCombatLocked() then
            ns:Print("%s", L["Unavailable during combat."])
            return
        end
        LFGFrameTab:SwitchToOfficialListingTab(nil)
    end)
    postGroupBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["List Official"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Switches to Blizzard's Official Listing tab so you can publish your group cleanly while SocialCentral mirrors it to Guild & Allies."], 0.88, 0.90, 0.94, true)
        if selfBtn._scNonLeader then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(FormatLeaderOnlyMessage(selfBtn._scLeaderName), 1.0, 0.45, 0.35, true)
        end
        GameTooltip:Show()
    end)
    postGroupBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    bar.postGroupBtn = postGroupBtn

    local delistOfficialBtn = CreateNativeButton(bar, nil, 76, 20, L["Delist"])
    AutoFitNativeButton(delistOfficialBtn, 68, 12, 110)
    delistOfficialBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -8, 5)
    delistOfficialBtn:SetScript("OnClick", function()
        if IsCombatLocked() then
            ns:Print("%s", L["Unavailable during combat."])
            return
        end
        if ns.Clan and ns.Clan.ClearMyLFG then
            ns.Clan:ClearMyLFG(true)
        end
        LFGFrameTab:HandleOwnListingRemoved()
    end)
    delistOfficialBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Delist Listing"], 1.0, 0.45, 0.40)
        GameTooltip:AddLine(L["Immediately removes your active Official Group Finder listing and SocialCentral mirrors."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    delistOfficialBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    delistOfficialBtn:Hide()
    bar.delistOfficialBtn = delistOfficialBtn

    bar:SetScript("OnEnter", function(selfBar)
        local bd = (ns.Clan and ns.Clan.GetTrustedLFGBreakdown and ns.Clan:GetTrustedLFGBreakdown()) or { total = 0, clan = 0, ally = 0, friends = 0, sc = 0 }
        local offCnt = (ns.Clan and ns.Clan.GetOfficialLfgCount) and ns.Clan:GetOfficialLfgCount() or 0
        GameTooltip:SetOwner(selfBar, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Clans & Allies LFG"], 0.35, 0.72, 1.0)
        GameTooltip:AddDoubleLine(L["Official Blizzard"], tostring(offCnt), 0.78, 0.84, 0.92, 0.45, 0.85, 1.0)
        GameTooltip:AddDoubleLine(L["Guild"], tostring(bd.clan or 0), 0.78, 0.84, 0.92, 1.0, 0.82, 0.25)
        GameTooltip:AddDoubleLine(L["Allied Clans"], tostring(bd.ally or 0), 0.78, 0.84, 0.92, 0.25, 0.88, 0.48)
        GameTooltip:AddDoubleLine(L["Friends / Watchlist"], tostring(bd.friends or 0), 0.78, 0.84, 0.92, 0.35, 0.78, 1.0)
        GameTooltip:AddDoubleLine(L["SocialCentral [SC]"], tostring(bd.sc or 0), 0.78, 0.84, 0.92, 0.25, 0.88, 0.48)
        local apps = (ns.Clan and ns.Clan.GetOfficialApplicantsSummary) and ns.Clan:GetOfficialApplicantsSummary() or nil
        if type(apps) == "table" and #apps > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Applicants (%d)"]:format(#apps), 0.35, 0.92, 0.55)
            for ai = 1, math.min(#apps, 6) do
                local a = apps[ai]
                local hex = (Compat.ClassHex and a.classFile and Compat.ClassHex(a.classFile)) or "|cffe8ecf2"
                local rTags = {}
                if a.tank then rTags[#rTags + 1] = "T" end
                if a.healer then rTags[#rTags + 1] = "H" end
                if a.dps then rTags[#rTags + 1] = "D" end
                local roleTxt = (#rTags > 0) and (" [" .. table.concat(rTags, "/") .. "]") or ""
                local lvlTxt = (a.level and a.level > 0) and (" " .. L["Lv %d"]:format(a.level)) or ""
                local badge = a.isAvoid and " |cffff4d4d[" .. L["AVOID"] .. "]|r"
                    or (a.isFriend and " |cff55ccff[" .. L["Friend"] .. "]|r")
                    or (a.isClan and " |cffffd24d[" .. L["Guild"] .. "]|r")
                    or (a.isAllied and " |cff3fb950[" .. L["Ally"] .. "]|r")
                    or (a.isGood and " |cff3fb950[+]|r") or ""
                if a.isAvoid and Store and Store.GetResolvedSocialMeta then
                    local am = Store:GetResolvedSocialMeta(a.lookupKey or a.displayName)
                    if am and am.flag == "AVOID" and type(am.note) == "string" and am.note ~= "" then
                        local sn = (Compat and Compat.TruncateUtf8 and #am.note > 44) and (Compat.TruncateUtf8(am.note, 41) .. "...") or am.note
                        badge = badge .. " |cffff9b42(" .. sn .. ")|r"
                    end
                end
                GameTooltip:AddLine("  " .. hex .. tostring(a.displayName or "?") .. "|r|cff9aa6b8" .. lvlTxt .. roleTxt .. "|r" .. badge, 0.92, 0.94, 0.98)
            end
        end
        if ns.Group and ns.Group.AppendInstanceHistoryTooltip then
            ns.Group:AppendInstanceHistoryTooltip(GameTooltip)
        end
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    function bar:RefreshThemeVisuals(p)
        local pal = p or Theme:GetPalette()
        local wBg = (pal and pal.windowBg) or { 0.08, 0.075, 0.07 }
        if self._solidOpaqueBg then
            self._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        end
        Theme:ApplyBackdrop(self, "surface", pal)
        local acc = (pal and (pal.accent or pal.accentBorder)) or { 0.95, 0.62, 0.22 }
        if self._accentBar then
            self._accentBar:SetColorTexture(acc[1], acc[2], acc[3], 0.90)
        end
        local br = (pal and (pal.surfaceBorder or pal.accentBorder)) or { 0.72, 0.58, 0.30 }
        if self._topRim then
            self._topRim:SetColorTexture(br[1], br[2], br[3], 0.32)
        end
        if self._rowRule then
            self._rowRule:SetColorTexture(br[1], br[2], br[3], 0.26)
        end
        if self.statusLbl and pal and pal.text then
            self.statusLbl:SetTextColor(pal.text[1], pal.text[2], pal.text[3])
        end
        if self.helpBtn and self.helpBtn.RefreshTheme then
            self.helpBtn:RefreshTheme()
        end
        if self.quickBtn and self.quickBtn.RefreshTheme then
            self.quickBtn:RefreshTheme()
        end
        for _, btn in ipairs({ self.viewBtn, self.shareGchatBtn, self.privateListBtn, self.postGroupBtn, self.delistOfficialBtn }) do
            if btn then
                StyleNativeButton(btn, btn._scIsActive == true)
            end
        end
    end
    bar:RefreshThemeVisuals(initPal)
    if (not self._scBridgeThemeListenerAdded) and Theme and Theme.RegisterListener then
        self._scBridgeThemeListenerAdded = true
        Theme:RegisterListener(function()
            if LFGFrameTab.nativeBridgeBar then
                LFGFrameTab.nativeBridgeBar:RefreshThemeVisuals(Theme:GetPalette())
            end
        end)
    end

    self.nativeBridgeBar = bar
    return bar
end

function LFGFrameTab:UpdateNativeBridgeBar()
    local s = ns.db and ns.db.settings
    if (ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I"))
        or (s and s.embedLfgMirrorBar == false)
    then
        if self.nativeBridgeBar then
            self.nativeBridgeBar:Hide()
        end
        return
    end
    local parent = _G.LFGParentFrame
    if self.active == true
        or not (parent and parent.IsShown and parent:IsShown())
        or (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent))
    then
        if self.nativeBridgeBar then
            self.nativeBridgeBar:Hide()
        end
        return
    end
    local bar = self:EnsureNativeBridgeBar()
    if not bar then return end
    bar:Show()

    local bd = (ns.Clan and ns.Clan.GetTrustedLFGBreakdown and ns.Clan:GetTrustedLFGBreakdown()) or { total = 0 }
    local offCnt = (ns.Clan and ns.Clan.GetOfficialLfgCount) and ns.Clan:GetOfficialLfgCount() or 0
    local instStat = (ns.Group and ns.Group.GetHourlyInstanceStatus and ns.Group:GetHourlyInstanceStatus()) or { used = 0, max = 5 }
    local tot = bd.total or 0
    local dispCnt = math.max(tot, offCnt)
    local usedH = instStat.used or 0
    local maxH = instStat.max or 5
    local canManage = (not Compat.CanManageGroupListing) or Compat.CanManageGroupListing()
    local combat = IsCombatLocked()
    local isOfficialListingTab = (_G.LFGListingFrame and _G.LFGListingFrame.IsShown and _G.LFGListingFrame:IsShown()) == true
    local hasOfficialActive = C_LFGList and C_LFGList.HasActiveEntryInfo and (Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo)) == true)
    local applicantCount = 0
    if hasOfficialActive and C_LFGList and C_LFGList.GetApplicants then
        local appTbl = Safe.Call(C_LFGList.GetApplicants)
        if type(appTbl) == "table" then
            applicantCount = #appTbl
        end
    end
    local inGuild = IsInGuild and IsInGuild()
    local redirectTipActive = (GetTime and GetTime() or 0) < (self._officialRedirectTipUntil or 0)
    if not redirectTipActive then
        self._pendingOfficialRedirectActivity = nil
    end
    local barWNow = math.floor((bar.GetWidth and bar:GetWidth()) or 326)
    local pKeyBridge = (Theme and Theme.GetThemeName and Theme:GetThemeName()) or "blizzard"
    local bridgeSig = pKeyBridge .. "|" .. tostring(barWNow) .. "|" .. (isOfficialListingTab and "1" or "0") .. "|"
        .. (redirectTipActive and tostring(self._pendingOfficialRedirectActivity or "1") or "0") .. "|"
        .. (hasOfficialActive and "1" or "0") .. "|" .. tostring(applicantCount) .. "|"
        .. tostring(tot) .. "|" .. tostring(offCnt) .. "|" .. tostring(usedH) .. "|" .. tostring(maxH) .. "|"
        .. (canManage and "1" or "0") .. "|" .. (combat and "1" or "0") .. "|" .. (inGuild and "1" or "0")
    if bar._scBridgeSig == bridgeSig then
        return
    end
    bar._scBridgeSig = bridgeSig
    if bar.quickBtn and bar.quickBtn.RefreshTheme then
        bar.quickBtn:RefreshTheme()
    end

    if isOfficialListingTab then
        local wantBarH = redirectTipActive and 64 or 54
        if math.abs((bar:GetHeight() or 54) - wantBarH) >= 1 then
            bar:SetHeight(wantBarH)
        end
        if bar._rowRule then
            bar._rowRule:ClearAllPoints()
            bar._rowRule:SetPoint("TOPLEFT", bar, "TOPLEFT", 8, redirectTipActive and -33 or -23)
            bar._rowRule:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -8, redirectTipActive and -33 or -23)
        end
        if bar.statusLbl then
            bar.statusLbl:ClearAllPoints()
            local rightAnchor = bar.quickBtn or bar.helpBtn
            if redirectTipActive then
                bar.statusLbl:SetPoint("TOPLEFT", bar, "TOPLEFT", 30, -5)
                if rightAnchor then
                    bar.statusLbl:SetPoint("TOPRIGHT", rightAnchor, "TOPLEFT", -6, 0)
                else
                    bar.statusLbl:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -6, -5)
                end
            else
                bar.statusLbl:SetPoint("TOPLEFT", bar, "TOPLEFT", 30, -6)
                if rightAnchor then
                    bar.statusLbl:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
                else
                    bar.statusLbl:SetPoint("RIGHT", bar, "TOPRIGHT", -6, -6)
                end
            end
            if bar.statusLbl.SetWordWrap then bar.statusLbl:SetWordWrap(redirectTipActive == true) end
        end
        if redirectTipActive then
            local redAct = self._pendingOfficialRedirectActivity
            if redAct and redAct ~= "" then
                bar.statusLbl:SetText("|cffffd24d" .. L["Tab 1 ready — pick %s & click List!"]:format(redAct) .. "|r")
            else
                bar.statusLbl:SetText("|cffffd24d" .. L["Select roles & dungeons above, then click Blizzard's List button!"] .. "|r")
            end
        else
            local grpPart = (offCnt > 0)
                and (L["Off: %d · SC: %d"]:format(offCnt, tot))
                or ((tot == 1) and L["SC: 1 group"] or L["SC: %d groups"]:format(tot))
            local instPart = L["Inst: %d/%d"]:format(usedH, maxH)
            local lfgColor = (dispCnt > 0) and "|cff4be878" or "|cffdce2ec"
            local instColor = (usedH >= maxH) and "|cffff5555" or ((usedH == maxH - 1) and "|cffffb833" or "|cff9eb2c8")
            local appBadge = (hasOfficialActive and applicantCount > 0)
                and ("|cff4be878" .. L["%d Appl"]:format(applicantCount) .. "|r |cff6e7681·|r ")
                or ""
            bar.statusLbl:SetText(appBadge .. lfgColor .. grpPart .. "|r |cff6e7681·|r " .. instColor .. instPart .. "|r")
        end
        bar.viewBtn:SetText(L["View Groups (%d)"]:format(dispCnt))
        StyleNativeButton(bar.viewBtn, dispCnt > 0)
        local barW = (bar.GetWidth and bar:GetWidth()) or 326
        AutoFitNativeButton(bar.viewBtn, 74, 10, barW < 360 and 112 or 124)
        local vbW = (bar.viewBtn.GetWidth and bar.viewBtn:GetWidth()) or 94
        local ddW = math.max(92, math.min(110, barW - 16 - vbW - 82))
        bar.viewBtn:ClearAllPoints()
        bar.viewBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -6, 5)

        if bar.mirrorDropdown then
            bar.mirrorDropdown:Show()
            bar.mirrorDropdown:SetWidth(ddW)
            if bar.mirrorDropdown.RefreshDropdownLabel then
                bar.mirrorDropdown:RefreshDropdownLabel()
            end
        end
        if bar.postGroupBtn then
            bar.postGroupBtn:Hide()
        end
        if bar.delistOfficialBtn then
            bar.delistOfficialBtn:Hide()
        end
        if hasOfficialActive and inGuild then
            if bar.shareGchatBtn then
                bar.shareGchatBtn:ClearAllPoints()
                bar.shareGchatBtn:SetPoint("LEFT", bar.mirrorDropdown, "RIGHT", 4, 0)
                bar.shareGchatBtn:SetPoint("RIGHT", bar.viewBtn, "LEFT", -4, 0)
                bar.shareGchatBtn:Show()
                if bar.shareGchatBtn.SetEnabled then
                    bar.shareGchatBtn:SetEnabled(not combat)
                end
            end
            if bar.privateListBtn then bar.privateListBtn:Hide() end
        else
            if bar.shareGchatBtn then bar.shareGchatBtn:Hide() end
            if bar.privateListBtn then
                bar.privateListBtn:Show()
                bar.privateListBtn._scNonLeader = not canManage
                bar.privateListBtn._scLeaderName = (not canManage and Compat.GetGroupLeaderName) and Compat.GetGroupLeaderName() or nil
                if bar.privateListBtn.SetEnabled then
                    bar.privateListBtn:SetEnabled(canManage and not combat)
                end
            end
        end
    else
        if math.abs((bar:GetHeight() or 54) - 54) >= 1 then
            bar:SetHeight(54)
        end
        if bar._rowRule then
            bar._rowRule:ClearAllPoints()
            bar._rowRule:SetPoint("TOPLEFT", bar, "TOPLEFT", 8, -23)
            bar._rowRule:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -8, -23)
        end
        if bar.statusLbl then
            bar.statusLbl:ClearAllPoints()
            bar.statusLbl:SetPoint("TOPLEFT", bar, "TOPLEFT", 30, -6)
            bar.statusLbl:SetPoint("RIGHT", bar.quickBtn or bar.helpBtn, "LEFT", -6, 0)
            if bar.statusLbl.SetWordWrap then bar.statusLbl:SetWordWrap(false) end
        end
        local lfgPart = (offCnt > 0)
            and L["Off: %d · SC: %d"]:format(offCnt, tot)
            or L["SC: %d"]:format(tot)
        local instPart = L["Inst: %d/%d"]:format(usedH, maxH)
        local lfgColor = (dispCnt > 0) and "|cff4be878" or "|cffdce2ec"
        local instColor = (usedH >= maxH) and "|cffff5555" or ((usedH == maxH - 1) and "|cffffb833" or "|cff9eb2c8")
        if hasOfficialActive then
            local appTxt = (applicantCount > 0) and (" · " .. L["%d Appl"]:format(applicantCount)) or ""
            bar.statusLbl:SetText("|cff4be878" .. L["Listing Active"] .. appTxt .. "|r |cff6e7681·|r " .. lfgColor .. lfgPart .. "|r")
        else
            bar.statusLbl:SetText(lfgColor .. lfgPart .. "|r |cff6e7681·|r " .. instColor .. instPart .. "|r")
        end

        if bar.mirrorDropdown then bar.mirrorDropdown:Hide() end
        if bar.privateListBtn then bar.privateListBtn:Hide() end

        local barW = (bar.GetWidth and bar:GetWidth()) or 326
        if hasOfficialActive and canManage then
            if bar.postGroupBtn then bar.postGroupBtn:Hide() end
            if bar.delistOfficialBtn then
                bar.delistOfficialBtn:Show()
                bar.delistOfficialBtn:ClearAllPoints()
                bar.delistOfficialBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -8, 5)
                AutoFitNativeButton(bar.delistOfficialBtn, 68, 12, 108)
                if bar.delistOfficialBtn.SetEnabled then
                    bar.delistOfficialBtn:SetEnabled(not combat)
                end
            end
            local dlW = (bar.delistOfficialBtn and bar.delistOfficialBtn:GetWidth()) or 76
            if inGuild and bar.shareGchatBtn then
                bar.viewBtn:SetText(L["View Groups (%d)"]:format(dispCnt))
                StyleNativeButton(bar.viewBtn, dispCnt > 0)
                AutoFitNativeButton(bar.viewBtn, 92, 10, math.max(96, barW - dlW - 96))
                bar.viewBtn:ClearAllPoints()
                bar.viewBtn:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 8, 5)

                bar.shareGchatBtn:ClearAllPoints()
                bar.shareGchatBtn:SetPoint("LEFT", bar.viewBtn, "RIGHT", 4, 0)
                bar.shareGchatBtn:SetPoint("RIGHT", bar.delistOfficialBtn, "LEFT", -4, 0)
                bar.shareGchatBtn:Show()
                if bar.shareGchatBtn.SetEnabled then
                    bar.shareGchatBtn:SetEnabled(not combat)
                end
            else
                if bar.shareGchatBtn then bar.shareGchatBtn:Hide() end
                bar.viewBtn:SetText(L["View Groups (%d)"]:format(dispCnt))
                StyleNativeButton(bar.viewBtn, dispCnt > 0)
                AutoFitNativeButton(bar.viewBtn, 96, 12, math.max(110, barW - dlW - 22))
                bar.viewBtn:ClearAllPoints()
                bar.viewBtn:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 8, 5)
            end
        else
            if bar.delistOfficialBtn then bar.delistOfficialBtn:Hide() end
            if bar.shareGchatBtn then bar.shareGchatBtn:Hide() end
            local halfCap = math.max(96, math.floor((barW - 22) * 0.5))
            bar.viewBtn:SetText(L["View Groups (%d)"]:format(dispCnt))
            StyleNativeButton(bar.viewBtn, dispCnt > 0)
            AutoFitNativeButton(bar.viewBtn, 96, 12, halfCap)
            bar.viewBtn:ClearAllPoints()
            bar.viewBtn:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 8, 5)

            if bar.postGroupBtn then
                bar.postGroupBtn:Show()
                bar.postGroupBtn:SetText(L["List Official"])
                bar.postGroupBtn:ClearAllPoints()
                bar.postGroupBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -8, 5)
                bar.postGroupBtn._scNonLeader = not canManage
                bar.postGroupBtn._scLeaderName = (not canManage and Compat.GetGroupLeaderName) and Compat.GetGroupLeaderName() or nil
                if bar.postGroupBtn.SetEnabled then
                    bar.postGroupBtn:SetEnabled(canManage and not combat)
                end
                AutoFitNativeButton(bar.postGroupBtn, 96, 12, halfCap)
            end
        end
    end
end

function LFGFrameTab:EnsureSideTab()
    local parent = _G.LFGParentFrame
    if not parent then return end
    if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
        if self.active then
            self:HideSubPanel(false)
        end
        if ns.UI and ns.UI.CloseEmbeddedIfHost then
            ns.UI:CloseEmbeddedIfHost(parent)
        end
        if self.sideTab then
            self.sideTab:Hide()
        end
        if self.nativeBridgeBar then
            self.nativeBridgeBar:Hide()
        end
        return
    end

    local nativeTabs = DiscoverNativeSideTabs(parent)
    if #nativeTabs == 0 then return end

    local lastNative = nativeTabs[#nativeTabs]
    if not self.sideTab then
        self.sideTab = CreateRightSideTab(
            parent,
            "SocialCentralLFGSideTab",
            lastNative,
            L["Clans & Allies LFG"],
            L["Same Clan, Allied Guilds, Friends & Watchlist"],
            function()
                LFGFrameTab:ToggleSubPanel()
            end,
            "embedLfgWindow"
        )
        self.sideTab:SetScript("OnEnter", function(selfBtn)
            local bd = (ns.Clan and ns.Clan.GetTrustedLFGBreakdown and ns.Clan:GetTrustedLFGBreakdown()) or { total = 0, clan = 0, ally = 0, friends = 0, sc = 0 }
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            GameTooltip:AddLine(L["Clans & Allies LFG"], 0.35, 0.72, 1.0)
            GameTooltip:AddLine(L["Same Clan, Allied Guilds, Friends & Watchlist"], 0.85, 0.88, 0.92, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(L["Guild"], tostring(bd.clan or 0), 0.78, 0.84, 0.92, 1.0, 0.82, 0.25)
            GameTooltip:AddDoubleLine(L["Allied Clans"], tostring(bd.ally or 0), 0.78, 0.84, 0.92, 0.25, 0.88, 0.48)
            GameTooltip:AddDoubleLine(L["Friends / Watchlist"], tostring(bd.friends or 0), 0.78, 0.84, 0.92, 0.35, 0.78, 1.0)
            GameTooltip:AddDoubleLine(L["Recent Companions"], tostring(bd.companions or 0), 0.78, 0.84, 0.92, 0.62, 0.84, 1.0)
            GameTooltip:AddDoubleLine(L["SocialCentral [SC]"], tostring(bd.sc or 0), 0.78, 0.84, 0.92, 0.25, 0.88, 0.48)
            if ns.Group and ns.Group.AppendInstanceHistoryTooltip then
                ns.Group:AppendInstanceHistoryTooltip(GameTooltip)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Right-click: quick options"], 0.65, 0.72, 0.80, true)
            GameTooltip:Show()
        end)
    end

    local gapY = MeasureTabGap(nativeTabs, -2, self.sideTab._useCommonSideTab)
    self.sideTab:ClearAllPoints()
    self.sideTab:SetPoint("TOPLEFT", lastNative, "BOTTOMLEFT", 0, gapY)
    SyncRightSideTabHitboxAndLayer(parent, self.sideTab, nativeTabs, 600)
    self.sideTab:Show()
    ElevateLfgParentControls()
    self:UpdateTabSelectionVisual()
    self:SyncAllEmbeddedTabStates()

    for _, nTab in ipairs(nativeTabs) do
        nTab._scHookedClick = true
        HookNativeHostTab(parent, nTab, self.sideTab, { "ListingTab", "BrowsingTab", "WhoListingTab" }, true)
    end
    for _, key in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab", "Tab1", "Tab2", "Tab3" }) do
        if parent[key] then
            parent[key]._scHookedClick = true
            HookNativeHostTab(parent, parent[key], self.sideTab, { "ListingTab", "BrowsingTab", "WhoListingTab" }, true)
        end
    end
end

function LFGFrameTab:GetSocialCandidateHosts()
    local hosts = {}
    local seen = {}
    for _, f in pairs({ _G.SocialUIFrame, _G.FriendsFrame }) do
        if f and not seen[f] then
            seen[f] = true
            hosts[#hosts + 1] = f
        end
    end
    return hosts
end

function LFGFrameTab:GetPrimarySocialHost()
    local hosts = self:GetSocialCandidateHosts()
    for _, f in ipairs(hosts) do
        if f.IsShown and f:IsShown() then
            return f
        end
    end
    return hosts[1]
end

function LFGFrameTab:GetGuildCandidateHosts()
    local hosts = {}
    local seen = {}
    for _, f in pairs({ _G.CommunitiesFrame, _G.GuildFrame }) do
        if f and not seen[f] then
            seen[f] = true
            hosts[#hosts + 1] = f
        end
    end
    return hosts
end

function LFGFrameTab:GetPrimaryGuildHost()
    local hosts = self:GetGuildCandidateHosts()
    for _, f in ipairs(hosts) do
        if f.IsShown and f:IsShown() then
            return f
        end
    end
    return hosts[1]
end

function LFGFrameTab:MarkHostOpening(parentFrame, winKey)
    if not parentFrame then return 0 end
    local st = self._hostOpenState[parentFrame]
    if not st then
        st = {}
        self._hostOpenState[parentFrame] = st
    end
    local now = (GetTime and GetTime()) or 0
    st.openSeq = (st.openSeq or 0) + 1
    st.openGraceUntil = now + 0.10
    st.userNativeTabAt = nil
    st.handledOpenSeq = nil
    st.winKey = winKey
    return st.openSeq
end

function LFGFrameTab:MarkHostUserNativeTabClick(parentFrame)
    if not parentFrame then return end
    local st = self._hostOpenState[parentFrame]
    if not st then
        st = {}
        self._hostOpenState[parentFrame] = st
    end
    st.userNativeTabAt = (GetTime and GetTime()) or 0
    st.openGraceUntil = 0
    if parentFrame == _G.LFGParentFrame then
        self._suppressNativeTakeoverUntil = 0
    end
end

function LFGFrameTab:IsHostInOpenGrace(parentFrame)
    if not parentFrame then return false end
    local st = self._hostOpenState[parentFrame]
    if not st then return false end
    local now = (GetTime and GetTime()) or 0
    if st.userNativeTabAt and (now - st.userNativeTabAt) <= 0.35 then
        return false
    end
    return (st.openGraceUntil or 0) > now
end

function LFGFrameTab:OnHostHidden(parentFrame)
    if not parentFrame then return end
    local st = self._hostOpenState[parentFrame]
    if st then
        st.openGraceUntil = 0
        st.userNativeTabAt = nil
        st.handledOpenSeq = nil
    end
end

function LFGFrameTab:ScheduleShortcutOpenChecks(winKey, parentFrame, ensureTabFn, openSeq)
    if not parentFrame or not winKey then return end
    if not self:IsShortcutEligible(winKey) then
        if ensureTabFn then
            ensureTabFn()
        end
        return
    end
    local seq = openSeq or ((self._hostOpenState[parentFrame] and self._hostOpenState[parentFrame].openSeq) or 0)
    local function RunPass(isSettlePass)
        local combatNow = IsCombatLocked()
        local allowCombatOverlayKey = (winKey == "O" or winKey == "J" or winKey == "C" or winKey == "I")
        if (combatNow and not allowCombatOverlayKey) or not (parentFrame and parentFrame.IsShown and parentFrame:IsShown()) then
            return
        end
        local st = self._hostOpenState[parentFrame]
        if st and seq > 0 and st.openSeq and st.openSeq ~= seq then
            return
        end
        if ensureTabFn then
            ensureTabFn()
        end
        if st and st.userNativeTabAt then
            return
        end
        if not isSettlePass or not (st and st.handledOpenSeq == seq) then
            self:HandleOfficialShortcutOpen(winKey, parentFrame, seq)
            return
        end
        local s = ns.db and ns.db.settings
        local autoOpen = s and type(s.shortcutAutoOpenAddon) == "table" and s.shortcutAutoOpenAddon[winKey] == true
        if autoOpen and self:IsShortcutEligible(winKey) then
            local alreadyActive = (winKey == "I" and self.active == true)
                or (winKey ~= "I" and ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parentFrame))
            if not alreadyActive then
                self:HandleOfficialShortcutOpen(winKey, parentFrame, seq)
            elseif winKey ~= "I" and ns.UI and ns.UI.HideEmbeddedHostSubframes then
                ns.UI:HideEmbeddedHostSubframes(parentFrame)
            end
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() RunPass(false) end)
        C_Timer.After(0.05, function() RunPass(true) end)
    else
        RunPass(false)
    end
end

function LFGFrameTab:SetShortcutAutoOpenPreference(winKey, enabled, skipSettingsRefresh)
    if not (winKey and ns.db and ns.db.settings) then
        return false
    end
    local s = ns.db.settings
    if type(s.shortcutAutoOpenAddon) ~= "table" then
        s.shortcutAutoOpenAddon = { O = false, I = false, J = false, C = false }
    end
    if type(s.shortcutPromptAnswered) ~= "table" then
        s.shortcutPromptAnswered = { O = false, I = false, J = false, C = false }
    end
    s.shortcutAutoOpenAddon[winKey] = (enabled == true)
    s.shortcutPromptAnswered[winKey] = true
    if type(SocialCentralDB) == "table" then
        if type(SocialCentralDB.accountTutorials) ~= "table" then
            SocialCentralDB.accountTutorials = {}
        end
        if type(SocialCentralDB.accountTutorials.shortcutPromptAnswered) ~= "table" then
            SocialCentralDB.accountTutorials.shortcutPromptAnswered = {}
        end
        SocialCentralDB.accountTutorials.shortcutPromptAnswered[winKey] = true
    end
    if self._shortcutPromptDismissed then
        self._shortcutPromptDismissed[winKey] = nil
    end
    if Theme and Theme.DismissNpcGuideSilently then
        Theme:DismissNpcGuideSilently("shortcut_prompt_" .. tostring(winKey))
    end
    ns:Emit("SETTINGS_UPDATED")
    if not skipSettingsRefresh and ns.Settings and ns.Settings.Refresh then
        ns.Settings:Refresh()
    end
    return true
end

function LFGFrameTab:AttachHooks()
    local parent = _G.LFGParentFrame
    if not parent or self._attachedLfgHosts[parent] then return end
    self._attachedLfgHosts[parent] = true
    self.hooked = true

    parent:HookScript("OnShow", function()
        if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
            if LFGFrameTab.active then LFGFrameTab:HideSubPanel(false) end
            if ns.UI and ns.UI.CloseEmbeddedIfHost then ns.UI:CloseEmbeddedIfHost(parent) end
            if LFGFrameTab.sideTab then LFGFrameTab.sideTab:Hide() end
            if LFGFrameTab.nativeBridgeBar then LFGFrameTab.nativeBridgeBar:Hide() end
            return
        end
        local openSeq = LFGFrameTab:MarkHostOpening(parent, "I")
        if LFGFrameTab.standaloneHost and LFGFrameTab.standaloneHost:IsShown() then
            LFGFrameTab.standaloneHost:Hide()
        end
        if not LFGFrameTab.active and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
            if ns.UI and ns.UI.CloseEmbeddedIfHost then
                ns.UI:CloseEmbeddedIfHost(parent)
            end
            if not IsAnyNativeSubFrameShown() and ns.UI and ns.UI.RestoreEmbeddedHostUI then
                ns.UI:RestoreEmbeddedHostUI(parent)
            end
        elseif LFGFrameTab.active and IsAnyNativeSubFrameShown() then
            if LFGFrameTab:IsHostInOpenGrace(parent) then
                HideNativeLfgSubFrames()
                SetNativeTabsCheckedFalse()
            else
                LFGFrameTab:HideSubPanel(false)
            end
        end
        LFGFrameTab:ScheduleShortcutOpenChecks("I", parent, function()
            LFGFrameTab:EnsureSideTab()
        end, openSeq)
    end)

    parent:HookScript("OnHide", function()
        LFGFrameTab:OnHostHidden(parent)
        LFGFrameTab:HideSubPanel(false)
        if ns.RequestIdleGcStep then
            ns:RequestIdleGcStep(120, 0.8)
        end
    end)

    if hooksecurefunc and type(parent.UpdateTabs) == "function" and not parent._scHookedUpdateTabs then
        parent._scHookedUpdateTabs = true
        hooksecurefunc(parent, "UpdateTabs", function()
            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
                if not LFGFrameTab.active and not (LFGFrameTab.sideTab and LFGFrameTab.sideTab:IsShown()) and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                    return
                end
            end
            LFGFrameTab:EnsureSideTab()
            if LFGFrameTab.active then
                local now = (GetTime and GetTime()) or 0
                local suppress = (now < (LFGFrameTab._suppressNativeTakeoverUntil or 0))
                    or LFGFrameTab:IsHostInOpenGrace(parent)
                if IsAnyNativeSubFrameShown() and not (LFGFrameTab.standaloneHost and LFGFrameTab.standaloneHost._combatOverlay and LFGFrameTab.standaloneHost:IsShown()) and not (LFGFrameTab._alphaHiddenNativeLfg and next(LFGFrameTab._alphaHiddenNativeLfg) ~= nil) then
                    if suppress then
                        HideNativeLfgSubFrames()
                        SetNativeTabsCheckedFalse()
                        ElevateLfgParentControls()
                        LFGFrameTab:UpdateTabSelectionVisual()
                    else
                        LFGFrameTab:HideSubPanel(false)
                    end
                else
                    SetNativeTabsCheckedFalse()
                    LFGFrameTab:UpdateTabSelectionVisual()
                end
            elseif ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) then
                SetNativeTabsCheckedFalse()
                LFGFrameTab:SyncAllEmbeddedTabStates()
            end
        end)
    end

    if _G.LFGBrowseFrame and _G.LFGBrowseFrame.HookScript and not _G.LFGBrowseFrame._scTakeoverHooked then
        _G.LFGBrowseFrame._scTakeoverHooked = true
        _G.LFGBrowseFrame:HookScript("OnShow", function()
            local now = (GetTime and GetTime()) or 0
            if LFGFrameTab.active and (now < (LFGFrameTab._suppressNativeTakeoverUntil or 0) or LFGFrameTab:IsHostInOpenGrace(parent)) then
                local seq = LFGFrameTab._transitionSeq
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function()
                        if LFGFrameTab._transitionSeq == seq and LFGFrameTab.active and _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                            HideNativeLfgSubFrames()
                            SetNativeTabsCheckedFalse()
                            ElevateLfgParentControls()
                            LFGFrameTab:UpdateTabSelectionVisual()
                            LFGFrameTab:RefreshData(true)
                        end
                    end)
                end
            elseif C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                        LFGFrameTab:UpdateNativeBridgeBar()
                    end
                end)
            end
        end)
    end

    if _G.LFGWhoListFrame and _G.LFGWhoListFrame.HookScript and not _G.LFGWhoListFrame._scBridgeHooked then
        _G.LFGWhoListFrame._scBridgeHooked = true
        _G.LFGWhoListFrame:HookScript("OnShow", function()
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                        LFGFrameTab:UpdateNativeBridgeBar()
                    end
                end)
            end
        end)
    end

    if _G.LFGListingFrame and _G.LFGListingFrame.HookScript and not _G.LFGListingFrame._scArtHooked then
        _G.LFGListingFrame._scArtHooked = true
        _G.LFGListingFrame:HookScript("OnShow", function()
            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
                if LFGFrameTab.nativeBridgeBar then
                    LFGFrameTab.nativeBridgeBar:Hide()
                end
                return
            end
            LFGFrameTab._lastListingTabShownAt = (GetTime and GetTime()) or 0
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
                        LFGFrameTab:UpdateNativeBridgeBar()
                    end
                    local refreshedArt = HarvestLfgListingArt(true)
                    if LFGFrameTab.controls and LFGFrameTab.controls.categoryButtons then
                        for _, catBtn in ipairs(LFGFrameTab.controls.categoryButtons) do
                            if catBtn and catBtn.ApplyBannerArt then
                                catBtn:ApplyBannerArt(refreshedArt)
                            end
                        end
                    end
                end)
            end
        end)
        _G.LFGListingFrame:HookScript("OnHide", function()
            LFGFrameTab._lastListingTabShownAt = (GetTime and GetTime()) or 0
        end)
    end

    if parent.IsShown and parent:IsShown() then
        local openSeq = self:MarkHostOpening(parent, "I")
        self:EnsureSideTab()
        self:ScheduleShortcutOpenChecks("I", parent, function()
            LFGFrameTab:EnsureSideTab()
        end, openSeq)
    end
end

-- ============================================================================
-- Official Game Window Transition #2: SocialUIFrame / FriendsFrame ('O')
-- ============================================================================
function LFGFrameTab:EnsureSocialSideTab(targetParent)
    local targets = targetParent and { targetParent } or self:GetSocialCandidateHosts()
    if #targets == 0 then return end
    local enabled = not (ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("O"))
    for _, parent in ipairs(targets) do
        local hostTab = self._socialTabsByHost[parent]
        if not enabled then
            if ns.UI then ns.UI:CloseEmbeddedIfHost(parent) end
            if hostTab then hostTab:Hide() end
        else
            local nativeTabs = DiscoverRightSideTabs(parent, hostTab)
            local lastNative = nativeTabs[#nativeTabs]

            if not hostTab then
                local tabName = (parent == _G.SocialUIFrame or not _G.SocialUIFrame)
                    and "SocialCentralSocialSideTab"
                    or "SocialCentralFriendsSideTab"
                if _G[tabName] and _G[tabName] ~= hostTab then
                    tabName = tabName .. "Alt"
                end
                hostTab = CreateRightSideTab(
                    parent,
                    tabName,
                    lastNative,
                    L["SocialCentral: Watchlist, Social & Nearby"],
                    L["View Watchlist (/who), Social folders, Battle.net/Guild friends, and Nearby players right inside Blizzard's Social window."],
                    function()
                        local targetTab
                        for _, cand in ipairs({ "watchlist", "social", "nearby" }) do
                            if not ns.Compat or not ns.Compat.IsModuleEnabled or ns.Compat.IsModuleEnabled(cand) then
                                targetTab = cand
                                break
                            end
                        end
                        targetTab = targetTab or "social"
                        if ns.UI then
                            ns.UI:OpenEmbedded(parent, { "watchlist", "social", "nearby" }, targetTab)
                        end
                    end,
                    "embedSocialWindow"
                )
                hostTab:SetScript("OnEnter", function(selfBtn)
                    GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(L["SocialCentral: Watchlist, Social & Nearby"], 0.35, 0.72, 1.0)
                    GameTooltip:AddLine(L["View Watchlist (/who), Social folders, Battle.net/Guild friends, and Nearby players right inside Blizzard's Social window."], 0.85, 0.88, 0.92, true)
                    if ns.Watchlist and ns.Watchlist.GetStats then
                        local on = ns.Watchlist:GetStats()
                        local socOnline = ns.Social and ns.Social.GetCount and ns.Social:GetCount("all") or 0
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddDoubleLine(L["Watchlist"] .. " (" .. L["Online"] .. ")", tostring(on or 0), 0.78, 0.84, 0.92, 0.40, 0.92, 0.55)
                        GameTooltip:AddDoubleLine(L["Social"] .. " (" .. L["Online"] .. ")", tostring(socOnline or 0), 0.78, 0.84, 0.92, 0.58, 0.88, 0.98)
                    end
                    GameTooltip:Show()
                end)
                self._socialTabsByHost[parent] = hostTab
            end

            hostTab:ClearAllPoints()
            if lastNative then
                local gapY = MeasureTabGap(nativeTabs, -2, hostTab._useCommonSideTab)
                hostTab:SetPoint("TOPLEFT", lastNative, "BOTTOMLEFT", 0, gapY)
                for _, nt in ipairs(nativeTabs) do
                    nt._scSocialCloseHooked = true
                    HookNativeHostTab(parent, nt, hostTab, nil, false)
                end
            else
                hostTab:SetPoint("TOPLEFT", parent, "TOPRIGHT", -2, -240)
            end
            for _, tabName in ipairs({
                "FriendsFrameTab1",
                "FriendsFrameTab2",
                "FriendsFrameTab3",
                "FriendsFrameTab4",
                "FriendsTabHeaderTab1",
                "FriendsTabHeaderTab2",
                "FriendsTabHeaderTab3",
            }) do
                local nTab = _G[tabName]
                if nTab then
                    nTab._scSocialCloseHooked = true
                    HookNativeHostTab(parent, nTab, hostTab, nil, false)
                end
            end
            for _, tabKey in ipairs({ "Tab1", "Tab2", "Tab3", "Tab4" }) do
                local pTab = parent[tabKey]
                if pTab then
                    pTab._scSocialCloseHooked = true
                    HookNativeHostTab(parent, pTab, hostTab, nil, false)
                end
            end
            if parent.ModeTabs and type(parent.ModeTabs.Tabs) == "table" then
                for _, mTab in ipairs(parent.ModeTabs.Tabs) do
                    if mTab then
                        mTab._scSocialCloseHooked = true
                        HookNativeHostTab(parent, mTab, hostTab, nil, false)
                    end
                end
            end
            SyncRightSideTabHitboxAndLayer(parent, hostTab, nativeTabs, 600)
            hostTab:Show()
        end
    end
    local primaryHost = self:GetPrimarySocialHost()
    self.socialTab = (primaryHost and self._socialTabsByHost[primaryHost]) or self.socialTab
    self:SyncAllEmbeddedTabStates()
end

function LFGFrameTab:AttachSocialUI()
    local hosts = self:GetSocialCandidateHosts()
    if #hosts == 0 then return end

    for _, parent in ipairs(hosts) do
        if not self._attachedSocialHosts[parent] then
            self._attachedSocialHosts[parent] = true
            self.socialHooked = true

            parent:HookScript("OnShow", function()
                if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("O") then
                    if ns.UI and ns.UI.CloseEmbeddedIfHost then ns.UI:CloseEmbeddedIfHost(parent) end
                    local sTab = LFGFrameTab._socialTabsByHost and LFGFrameTab._socialTabsByHost[parent]
                    if sTab then sTab:Hide() end
                    return
                end
                local openSeq = LFGFrameTab:MarkHostOpening(parent, "O")
                if not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                    if ns.UI and ns.UI.CloseEmbeddedIfHost then
                        ns.UI:CloseEmbeddedIfHost(parent)
                    end
                end
                LFGFrameTab:ScheduleShortcutOpenChecks("O", parent, function()
                    LFGFrameTab:EnsureSocialSideTab(parent)
                end, openSeq)
            end)

            parent:HookScript("OnHide", function()
                LFGFrameTab:OnHostHidden(parent)
            end)

            if hooksecurefunc then
                for _, methodName in ipairs({ "SelectTab", "SetTab", "OnTabSelected", "ShowTab" }) do
                    if type(parent[methodName]) == "function" then
                        hooksecurefunc(parent, methodName, function()
                            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("O") then
                                local hasTab = (LFGFrameTab._socialTabsByHost and LFGFrameTab._socialTabsByHost[parent] and LFGFrameTab._socialTabsByHost[parent]:IsShown())
                                    or (LFGFrameTab.socialTab and LFGFrameTab.socialTab:IsShown())
                                if not hasTab and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                                    return
                                end
                            end
                            if LFGFrameTab:IsHostInOpenGrace(parent) then
                                if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.HideEmbeddedHostSubframes then
                                    ns.UI:HideEmbeddedHostSubframes(parent)
                                end
                            elseif ns.UI and ns.UI.CloseEmbeddedIfHost then
                                ns.UI:CloseEmbeddedIfHost(parent)
                            end
                            if C_Timer and C_Timer.After then
                                C_Timer.After(0, function()
                                    if parent and parent:IsShown() then
                                        LFGFrameTab:EnsureSocialSideTab(parent)
                                        if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.HideEmbeddedHostSubframes then
                                            ns.UI:HideEmbeddedHostSubframes(parent)
                                        end
                                    end
                                end)
                            end
                        end)
                    end
                end
                for _, resetMethod in ipairs({ "ResetTabs", "UpdateTabs" }) do
                    if type(parent[resetMethod]) == "function" then
                        hooksecurefunc(parent, resetMethod, function()
                            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("O") then
                                local hasTab = (LFGFrameTab._socialTabsByHost and LFGFrameTab._socialTabsByHost[parent] and LFGFrameTab._socialTabsByHost[parent]:IsShown())
                                    or (LFGFrameTab.socialTab and LFGFrameTab.socialTab:IsShown())
                                if not hasTab and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                                    return
                                end
                            end
                            if C_Timer and C_Timer.After then
                                C_Timer.After(0, function()
                                    if parent and parent:IsShown() then
                                        LFGFrameTab:EnsureSocialSideTab(parent)
                                        if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) then
                                            if ns.UI.HideEmbeddedHostSubframes then
                                                ns.UI:HideEmbeddedHostSubframes(parent)
                                            end
                                            LFGFrameTab:SyncAllEmbeddedTabStates()
                                        end
                                    end
                                end)
                            end
                        end)
                    end
                end
            end

            if parent.IsShown and parent:IsShown() then
                local openSeq = self:MarkHostOpening(parent, "O")
                self:EnsureSocialSideTab(parent)
                self:ScheduleShortcutOpenChecks("O", parent, function()
                    LFGFrameTab:EnsureSocialSideTab(parent)
                end, openSeq)
            end
        elseif parent.IsShown and parent:IsShown() then
            self:EnsureSocialSideTab(parent)
        end
    end

    if hooksecurefunc and not self._globalSocialHooksAttached then
        self._globalSocialHooksAttached = true
        if type(_G.FriendsFrame_ShowSubFrame) == "function" then
            hooksecurefunc("FriendsFrame_ShowSubFrame", function()
                if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("O") then
                    return
                end
                local host = LFGFrameTab:GetPrimarySocialHost()
                if host and host.IsShown and host:IsShown() and not LFGFrameTab:IsHostInOpenGrace(host) then
                    if ns.UI and ns.UI.CloseEmbeddedIfHost then
                        ns.UI:CloseEmbeddedIfHost(host)
                    end
                    LFGFrameTab:EnsureSocialSideTab(host)
                end
            end)
        end
        if type(_G.PanelTemplates_SetTab) == "function" then
            hooksecurefunc("PanelTemplates_SetTab", function(targetFrame)
                if targetFrame and (targetFrame == _G.SocialUIFrame or targetFrame == _G.FriendsFrame) then
                    if not LFGFrameTab:IsHostInOpenGrace(targetFrame) then
                        if ns.UI and ns.UI.CloseEmbeddedIfHost then
                            ns.UI:CloseEmbeddedIfHost(targetFrame)
                        end
                    end
                    if targetFrame.IsShown and targetFrame:IsShown() then
                        LFGFrameTab:EnsureSocialSideTab(targetFrame)
                    end
                elseif targetFrame and (targetFrame == _G.CommunitiesFrame or targetFrame == _G.GuildFrame) then
                    if not LFGFrameTab:IsHostInOpenGrace(targetFrame) then
                        if ns.UI and ns.UI.CloseEmbeddedIfHost then
                            ns.UI:CloseEmbeddedIfHost(targetFrame)
                        end
                    end
                    if targetFrame.IsShown and targetFrame:IsShown() then
                        LFGFrameTab:EnsureGuildSideTab(targetFrame)
                    end
                end
            end)
        end
    end
end

-- ============================================================================
-- Official Game Window Transition #3: CommunitiesFrame / GuildFrame ('J')
-- ============================================================================
local COMMUNITIES_NATIVE_TABS = {
    "ChatTab",
    "RosterTab",
    "GuildBenefitsTab",
    "GuildInfoTab",
    "GuildPreferredPlaySettingsTab",
    "PerkRewardsTab",
    "Tab1",
    "Tab2",
    "Tab3",
    "Tab4",
}

function LFGFrameTab:EnsureGuildSideTab(targetParent)
    local targets = targetParent and { targetParent } or self:GetGuildCandidateHosts()
    if #targets == 0 then return end
    local enabled = not (ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("J"))
    for _, parent in ipairs(targets) do
        local hostTab = self._guildTabsByHost[parent]
        if not enabled then
            if ns.UI then ns.UI:CloseEmbeddedIfHost(parent) end
            if hostTab then hostTab:Hide() end
        else
            local nativeTabs = DiscoverRightSideTabs(
                parent,
                hostTab,
                COMMUNITIES_NATIVE_TABS
            )
            local lastNative = nativeTabs[#nativeTabs]

            if not hostTab then
                local tabName = (parent == _G.CommunitiesFrame or not _G.CommunitiesFrame)
                    and "SocialCentralGuildSideTab"
                    or "SocialCentralLegacyGuildSideTab"
                if _G[tabName] and _G[tabName] ~= hostTab then
                    tabName = tabName .. "Alt"
                end
                hostTab = CreateRightSideTab(
                    parent,
                    tabName,
                    lastNative,
                    L["SocialCentral: Clan Hub & Diplomacy"],
                    L["Manage Clan Events, Guild Professions, Recruitment, Wall Notices, and Allied Clan Diplomacy inside the Guild window."],
                    function()
                        if ns.UI then
                            ns.UI:OpenEmbedded(parent, { "clan" }, "clan")
                        end
                    end,
                    "embedGuildWindow"
                )
                self._guildTabsByHost[parent] = hostTab
            end

            hostTab:ClearAllPoints()
            if lastNative then
                local defaultGap = (hostTab:GetWidth() or 32) < 44 and -20 or -2
                local gapY = MeasureTabGap(nativeTabs, defaultGap, hostTab._useCommonSideTab)
                hostTab:SetPoint("TOPLEFT", lastNative, "BOTTOMLEFT", 0, gapY)
                -- Hook every native tab individually as guild-only tabs can appear dynamically when switching clubs.
                for _, nt in ipairs(nativeTabs) do
                    nt._scGuildCloseHooked = true
                    HookNativeHostTab(parent, nt, hostTab, COMMUNITIES_NATIVE_TABS, false)
                end
            else
                hostTab:SetPoint("TOPLEFT", parent, "TOPRIGHT", 0, -240)
            end
            for _, key in ipairs(COMMUNITIES_NATIVE_TABS) do
                local nt = parent[key]
                if nt then
                    nt._scGuildCloseHooked = true
                    HookNativeHostTab(parent, nt, hostTab, COMMUNITIES_NATIVE_TABS, false)
                end
            end
            SyncRightSideTabHitboxAndLayer(parent, hostTab, nativeTabs, 600)
            hostTab:Show()
        end
    end
    local primaryHost = self:GetPrimaryGuildHost()
    self.guildTab = (primaryHost and self._guildTabsByHost[primaryHost]) or self.guildTab
    self:SyncAllEmbeddedTabStates()
end

function LFGFrameTab:AttachCommunitiesUI()
    local hosts = self:GetGuildCandidateHosts()
    if #hosts == 0 then return end

    for _, parent in ipairs(hosts) do
        if not self._attachedGuildHosts[parent] then
            self._attachedGuildHosts[parent] = true
            self.guildHooked = true

            parent:HookScript("OnShow", function()
                if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("J") then
                    if ns.UI and ns.UI.CloseEmbeddedIfHost then ns.UI:CloseEmbeddedIfHost(parent) end
                    local gTab = LFGFrameTab._guildTabsByHost and LFGFrameTab._guildTabsByHost[parent]
                    if gTab then gTab:Hide() end
                    return
                end
                local openSeq = LFGFrameTab:MarkHostOpening(parent, "J")
                if not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                    if ns.UI and ns.UI.CloseEmbeddedIfHost then
                        ns.UI:CloseEmbeddedIfHost(parent)
                    end
                    if ns.UI and ns.UI.RestoreEmbeddedHostUI then
                        ns.UI:RestoreEmbeddedHostUI(parent)
                    end
                end
                LFGFrameTab:ScheduleShortcutOpenChecks("J", parent, function()
                    LFGFrameTab:EnsureGuildSideTab(parent)
                end, openSeq)
            end)

            parent:HookScript("OnHide", function()
                LFGFrameTab:OnHostHidden(parent)
            end)

            if hooksecurefunc then
                for _, methodName in ipairs({ "SetDisplayMode", "SelectTab", "SetTab", "OnTabSelected" }) do
                    if type(parent[methodName]) == "function" then
                        hooksecurefunc(parent, methodName, function()
                            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("J") then
                                local hasTab = (LFGFrameTab._guildTabsByHost and LFGFrameTab._guildTabsByHost[parent] and LFGFrameTab._guildTabsByHost[parent]:IsShown())
                                    or (LFGFrameTab.guildTab and LFGFrameTab.guildTab:IsShown())
                                if not hasTab and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                                    return
                                end
                            end
                            if LFGFrameTab:IsHostInOpenGrace(parent) then
                                if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.HideEmbeddedHostSubframes then
                                    ns.UI:HideEmbeddedHostSubframes(parent)
                                end
                            elseif ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.CloseEmbeddedIfHost then
                                ns.UI:CloseEmbeddedIfHost(parent)
                            end
                            if C_Timer and C_Timer.After then
                                C_Timer.After(0, function()
                                    if parent and parent:IsShown() then
                                        LFGFrameTab:EnsureGuildSideTab(parent)
                                        if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.HideEmbeddedHostSubframes then
                                            ns.UI:HideEmbeddedHostSubframes(parent)
                                        end
                                    end
                                end)
                            end
                        end)
                    end
                end
                if type(parent.OnClubSelected) == "function" then
                    hooksecurefunc(parent, "OnClubSelected", function()
                        if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("J") then
                            local hasTab = (LFGFrameTab._guildTabsByHost and LFGFrameTab._guildTabsByHost[parent] and LFGFrameTab._guildTabsByHost[parent]:IsShown())
                                or (LFGFrameTab.guildTab and LFGFrameTab.guildTab:IsShown())
                            if not hasTab and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                                return
                            end
                        end
                        if C_Timer and C_Timer.After then
                            C_Timer.After(0, function()
                                if parent and parent:IsShown() then
                                    LFGFrameTab:EnsureGuildSideTab(parent)
                                    if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.HideEmbeddedHostSubframes then
                                        ns.UI:HideEmbeddedHostSubframes(parent)
                                    end
                                end
                            end)
                        end
                    end)
                end
                for _, resetMethod in ipairs({ "ResetTabs", "UpdateTabs" }) do
                    if type(parent[resetMethod]) == "function" then
                        hooksecurefunc(parent, resetMethod, function()
                            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("J") then
                                local hasTab = (LFGFrameTab._guildTabsByHost and LFGFrameTab._guildTabsByHost[parent] and LFGFrameTab._guildTabsByHost[parent]:IsShown())
                                    or (LFGFrameTab.guildTab and LFGFrameTab.guildTab:IsShown())
                                if not hasTab and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                                    return
                                end
                            end
                            if C_Timer and C_Timer.After then
                                C_Timer.After(0, function()
                                    if parent and parent:IsShown() then
                                        LFGFrameTab:EnsureGuildSideTab(parent)
                                    end
                                end)
                            end
                        end)
                    end
                end
            end

            if parent.IsShown and parent:IsShown() then
                local openSeq = self:MarkHostOpening(parent, "J")
                self:EnsureGuildSideTab(parent)
                self:ScheduleShortcutOpenChecks("J", parent, function()
                    LFGFrameTab:EnsureGuildSideTab(parent)
                end, openSeq)
            end
        elseif parent.IsShown and parent:IsShown() then
            self:EnsureGuildSideTab(parent)
        end
    end
end

-- ============================================================================
-- Official Game Window Transition #4: CharacterFrame ('C') -> My Alts
-- ============================================================================
local CHARACTER_NATIVE_TABS = {
    "Tab1",
    "Tab2",
    "Tab3",
    "Tab4",
    "Tab5",
    "Tab6",
    "Tab7",
    "Tab8",
}

function LFGFrameTab:EnsureCharacterSideTab()
    local parent = _G.CharacterFrame
    if not parent then return end
    if IsCombatLocked() then
        if ns.RunAfterCombat then
            ns:RunAfterCombat("sc_ensure_char_sidetab", function()
                if _G.CharacterFrame and _G.CharacterFrame.IsShown and _G.CharacterFrame:IsShown() then
                    LFGFrameTab:EnsureCharacterSideTab()
                end
            end)
        end
        return
    end
    if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("C") then
        if ns.UI then ns.UI:CloseEmbeddedIfHost(parent) end
        if self.charTab then self.charTab:Hide() end
        return
    end

    local nativeTabs = DiscoverRightSideTabs(parent, self.charTab, CHARACTER_NATIVE_TABS)
    local lastNative = nativeTabs[#nativeTabs]

    if not self.charTab then
        self.charTab = CreateRightSideTab(
            parent,
            "SocialCentralAltsSideTab",
            lastNative,
            L["SocialCentral: My Alts"],
            L["Inspect your saved characters, combined gold, levels, equipped gear, bags, and bank inside the Character window."],
            function()
                if ns.UI then
                    ns.UI:OpenEmbedded(parent, { "alts" }, "alts")
                end
                LFGFrameTab:SyncAllEmbeddedTabStates()
            end,
            "embedCharacterWindow"
        )
    end

    self.charTab:ClearAllPoints()
    if lastNative then
        local gapY = MeasureTabGap(nativeTabs, -2, self.charTab._useCommonSideTab)
        self.charTab:SetPoint("TOPLEFT", lastNative, "BOTTOMLEFT", 0, gapY)
        for _, nt in ipairs(nativeTabs) do
            nt._scCharCloseHooked = true
            HookNativeHostTab(parent, nt, self.charTab, CHARACTER_NATIVE_TABS, false)
        end
    else
        self.charTab:SetPoint("TOPLEFT", parent, "TOPRIGHT", -2, -260)
    end
    for _, key in ipairs(CHARACTER_NATIVE_TABS) do
        local tabObj = parent[key]
        if tabObj and tabObj ~= self.charTab then
            tabObj._scCharCloseHooked = true
            HookNativeHostTab(parent, tabObj, self.charTab, CHARACTER_NATIVE_TABS, false)
        end
    end
    for _, prefix in ipairs({ "CharacterFrameTab", "CharacterFrameSideTab" }) do
        for idx = 1, 8 do
            local extraTab = _G[prefix .. idx]
            if extraTab then
                extraTab._scCharCloseHooked = true
                HookNativeHostTab(parent, extraTab, self.charTab, CHARACTER_NATIVE_TABS, false)
            end
        end
    end
    SyncRightSideTabHitboxAndLayer(parent, self.charTab, nativeTabs, 600)
    self.charTab:Show()
    self:SyncAllEmbeddedTabStates()
end

function LFGFrameTab:AttachCharacterUI()
    local parent = _G.CharacterFrame
    if not parent or self._attachedCharHosts[parent] then return end
    self._attachedCharHosts[parent] = true
    self.charHooked = true

    local function QueueEnsureCharTab()
        if IsCombatLocked() then return end
        if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("C") then
            if not (LFGFrameTab.charTab and LFGFrameTab.charTab:IsShown()) and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
                return
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if not IsCombatLocked() and parent and parent:IsShown() then
                    LFGFrameTab:EnsureCharacterSideTab()
                end
            end)
        elseif parent and parent:IsShown() then
            LFGFrameTab:EnsureCharacterSideTab()
        end
    end

    parent:HookScript("OnShow", function()
        if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("C") then
            if not IsCombatLocked() and ns.UI and ns.UI.CloseEmbeddedIfHost then
                ns.UI:CloseEmbeddedIfHost(parent)
            end
            if LFGFrameTab.charTab then LFGFrameTab.charTab:Hide() end
            return
        end
        local openSeq = LFGFrameTab:MarkHostOpening(parent, "C")
        if not IsCombatLocked() and not (ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent)) then
            if ns.UI and ns.UI.CloseEmbeddedIfHost then
                ns.UI:CloseEmbeddedIfHost(parent)
            end
            if ns.UI and ns.UI.RestoreEmbeddedHostUI then
                ns.UI:RestoreEmbeddedHostUI(parent)
            end
        end
        if IsCombatLocked() then
            if ns.RunAfterCombat then
                ns:RunAfterCombat("sc_ensure_char_sidetab", function()
                    if parent and parent:IsShown() then
                        LFGFrameTab:EnsureCharacterSideTab()
                    end
                end)
            end
            return
        end
        LFGFrameTab:ScheduleShortcutOpenChecks("C", parent, function()
            LFGFrameTab:EnsureCharacterSideTab()
        end, openSeq)
    end)

    parent:HookScript("OnHide", function()
        LFGFrameTab:OnHostHidden(parent)
    end)

    if hooksecurefunc then
        local function OnNativeCharTabSwitch()
            if LFGFrameTab:IsHostInOpenGrace(parent) then
                if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(parent) and ns.UI.HideEmbeddedHostSubframes then
                    ns.UI:HideEmbeddedHostSubframes(parent)
                end
                QueueEnsureCharTab()
                return
            end
            if ns.UI and ns.UI.ReleaseAlphaHiddenCharacterSubframesForTabClick then
                ns.UI:ReleaseAlphaHiddenCharacterSubframesForTabClick()
            end
            if ns.UI then ns.UI:CloseEmbeddedIfHost(parent) end
            QueueEnsureCharTab()
        end
        for _, methodName in ipairs({ "ShowSubFrame", "SelectTab", "SetTab", "OnTabSelected" }) do
            if type(parent[methodName]) == "function" then
                hooksecurefunc(parent, methodName, OnNativeCharTabSwitch)
            end
        end
        for _, layoutMethod in ipairs({ "UpdateTabLayout", "UpdateTabs", "ResetTabs" }) do
            if type(parent[layoutMethod]) == "function" then
                hooksecurefunc(parent, layoutMethod, QueueEnsureCharTab)
            end
        end
        if type(_G.CharacterFrame_ShowSubFrame) == "function" then
            hooksecurefunc("CharacterFrame_ShowSubFrame", OnNativeCharTabSwitch)
        end
        if type(_G.CharacterFrameTab_OnClick) == "function" then
            hooksecurefunc("CharacterFrameTab_OnClick", OnNativeCharTabSwitch)
        end
        if type(_G.PanelTemplates_SetTab) == "function" then
            hooksecurefunc("PanelTemplates_SetTab", function(targetFrame)
                if targetFrame == parent then
                    OnNativeCharTabSwitch()
                end
            end)
        end
    end

    if parent.IsShown and parent:IsShown() then
        local openSeq = self:MarkHostOpening(parent, "C")
        self:EnsureCharacterSideTab()
        self:ScheduleShortcutOpenChecks("C", parent, function()
            LFGFrameTab:EnsureCharacterSideTab()
        end, openSeq)
    end
end

local function AnchorOfficialChatQuickBtn(btn)
    if not btn then return end
    local cf = _G.ChatFrame1
    if not cf then return end
    local rail = _G.ChatFrame1ButtonFrame
    local chatShortcut = _G.SocialCentralChatShortcutButton
    btn:ClearAllPoints()
    if chatShortcut and chatShortcut.IsShown and chatShortcut:IsShown() then
        local uiTop = (_G.UIParent and _G.UIParent.GetTop and _G.UIParent:GetTop()) or 720
        local csTop = chatShortcut.GetTop and chatShortcut:GetTop() or 0
        if csTop > 0 and (uiTop - csTop) < 34 then
            btn:SetPoint("LEFT", chatShortcut, "RIGHT", 4, 0)
        else
            btn:SetPoint("BOTTOM", chatShortcut, "TOP", 0, 5)
        end
    elseif rail and rail.IsShown and rail:IsShown() then
        btn:SetPoint("BOTTOM", rail, "TOP", 0, 3)
    else
        local leftPos = cf.GetLeft and cf:GetLeft()
        if leftPos and leftPos >= 26 then
            btn:SetPoint("BOTTOMRIGHT", cf, "TOPLEFT", -3, 2)
        elseif _G.ChatFrame1Tab then
            btn:SetPoint("LEFT", _G.ChatFrame1Tab, "RIGHT", 4, 0)
        else
            btn:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", 2, 24)
        end
    end
    local refLvl = (chatShortcut and chatShortcut.IsShown and chatShortcut:IsShown() and chatShortcut.GetFrameLevel and chatShortcut:GetFrameLevel())
        or (rail and rail.IsShown and rail:IsShown() and rail.GetFrameLevel and rail:GetFrameLevel())
        or (cf.GetFrameLevel and cf:GetFrameLevel()) or 1
    btn:SetFrameLevel(math.min(9500, math.max(10, refLvl + 10)))
end

local function GetOfficialChatQuickState()
    local s = ns.db and ns.db.settings
    if s and s.embedOfficialChat == false then
        return "off"
    end
    if s and (
        s.officialChatShortChannels == false
        or s.officialChatSenderTags == false
        or s.officialChatEditHistory == false
        or s.officialChatFastScroll == false
        or s.chatClickableUrls == false
    ) then
        return "partial"
    end
    return "active"
end

function LFGFrameTab:PopulateOfficialChatMenu(root, opts)
    if not root then return end
    local s = ns.db and ns.db.settings
    local function ToggleChatOpt(key, defaultTrue)
        if not (ns.db and ns.db.settings) then return end
        local cur = defaultTrue and (ns.db.settings[key] ~= false) or (ns.db.settings[key] == true)
        ns.db.settings[key] = not cur
        ns:Emit("SETTINGS_UPDATED")
        ns:Emit("CHAT_UPDATED")
        LFGFrameTab:RefreshOfficialChatQuickButton()
        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
    end

    root:CreateTitle("SocialCentral — " .. L["Official Chat"])
    root:CreateCheckbox(L["Enable Official Chat Enhancements (ChatFrame)"], function()
        return not s or s.embedOfficialChat ~= false
    end, function() ToggleChatOpt("embedOfficialChat", true) end)
    root:CreateDivider()
    root:CreateCheckbox(L["Shorten public channel names"], function()
        return not s or s.officialChatShortChannels ~= false
    end, function() ToggleChatOpt("officialChatShortChannels", true) end)
    root:CreateCheckbox(L["Show [Lv], [Main], [+]/[Avoid] tags"], function()
        return not s or s.officialChatSenderTags ~= false
    end, function() ToggleChatOpt("officialChatSenderTags", true) end)
    root:CreateCheckbox(L["Clickable URLs"], function()
        return not s or s.chatClickableUrls ~= false
    end, function() ToggleChatOpt("chatClickableUrls", true) end)
    root:CreateCheckbox(L["Remember typed chat history (EditBox)"], function()
        return not s or s.officialChatEditHistory ~= false
    end, function() ToggleChatOpt("officialChatEditHistory", true) end)
    root:CreateCheckbox(L["Fast scroll (Shift/Ctrl + Wheel)"], function()
        return not s or s.officialChatFastScroll ~= false
    end, function() ToggleChatOpt("officialChatFastScroll", true) end)
    root:CreateCheckbox(L["Hide Account-Ignored chat"], function()
        return not s or s.accountIgnoreHideChat ~= false
    end, function() ToggleChatOpt("accountIgnoreHideChat", true) end)
    root:CreateCheckbox(L["Public Chat Anti-Spam Shield"], function()
        return s and s.chatAntiSpamEnabled == true
    end, function() ToggleChatOpt("chatAntiSpamEnabled", false) end)
    root:CreateCheckbox(L["Identify error origin in chat"], function()
        return not s or s.chatErrorOriginTags ~= false
    end, function() ToggleChatOpt("chatErrorOriginTags", true) end)
    root:CreateCheckbox(L["Mirror Alliance Chat in Official Chat (/ali)"], function()
        return not s or s.clanOfficialGreenWall ~= false
    end, function() ToggleChatOpt("clanOfficialGreenWall", true) end)
    local hideSub = root:CreateButton(L["Hide in Official Chat (Keep in SC)"])
    if hideSub and hideSub.CreateCheckbox then
        hideSub:CreateCheckbox(L["Group (Party / Raid / Instance)"], function()
            return s and s.officialHideGroup == true
        end, function() ToggleChatOpt("officialHideGroup", false) end)
        hideSub:CreateCheckbox(L["Guild & Officer"], function()
            return s and s.officialHideGuild == true
        end, function() ToggleChatOpt("officialHideGuild", false) end)
        hideSub:CreateCheckbox(L["Whispers & Battle.net"], function()
            return s and s.officialHideWhispers == true
        end, function() ToggleChatOpt("officialHideWhispers", false) end)
    end
    root:CreateCheckbox(L["Dock Quick Reply over Official WoW Chat (exact size)"], function()
        return not s or s.quickReplyDockToChat ~= false
    end, function() ToggleChatOpt("quickReplyDockToChat", true) end)
    root:CreateCheckbox(L["Open Quick Reply on ENTER when messages are pending"], function()
        return not s or s.quickReplyEnterOpen ~= false
    end, function() ToggleChatOpt("quickReplyEnterOpen", true) end)

    root:CreateDivider()
    root:CreateButton(L["Copy Official Chat"], function()
        if ns.Chat and ns.Chat.OpenCopyOfficialChat then
            ns.Chat:OpenCopyOfficialChat(50, 1)
        end
    end)
    root:CreateButton(L["Mentions & Keywords Radar..."], function()
        if ns.SocialPanels and ns.SocialPanels.OpenMentionKeywordsModal then
            ns.SocialPanels:OpenMentionKeywordsModal()
        end
    end)
    local filtCnt = (ns.Chat and ns.Chat.GetFilteredChatCount and ns.Chat:GetFilteredChatCount()) or 0
    local filtLbl = (filtCnt > 0) and (L["Filtered Chat Log"] .. " (" .. filtCnt .. ")") or L["Filtered Chat Log"]
    root:CreateButton(filtLbl, function()
        if ns.SocialPanels and ns.SocialPanels.OpenFilteredChatModal then
            ns.SocialPanels:OpenFilteredChatModal()
        end
    end)

    if opts and opts.includeLegacyHide then
        root:CreateDivider()
        root:CreateButton(L["Hide quick [SC] button here"], function()
            if ns.db and ns.db.settings then
                ns.db.settings.officialChatQuickButton = false
            end
            LFGFrameTab:RefreshOfficialChatQuickButton()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            if ns.BuildSettingsLink then
                ns:Print("%s %s", L["Official Chat [SC] button hidden. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("general", "official"))
            else
                ns:Print("%s", L["Official Chat [SC] button hidden. Re-enable anytime in Settings (/sc)."])
            end
            if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                ns.Theme:NotifyElementHiddenByChromie({
                    key = "hidden_official_chat_btn",
                    title = L["Official Chat [SC] Button"],
                    silentRepeatNotice = true,
                    howText = L["To show the quick [SC] button on Official Chat again anytime, open Settings -> General & Tools (or type /sc)."],
                    settingsTab = "general",
                    settingsSection = "official",
                    isStillHidden = function()
                        return ns.db and ns.db.settings and ns.db.settings.officialChatQuickButton == false
                    end,
                    onReenable = function()
                        if ns.db and ns.db.settings then ns.db.settings.officialChatQuickButton = true end
                        LFGFrameTab:RefreshOfficialChatQuickButton()
                        ns:Emit("SETTINGS_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end,
                })
            end
        end)
        root:CreateButton(L["Disable Official Chat Enhancements"], function()
            if ns.db and ns.db.settings then
                ns.db.settings.embedOfficialChat = false
            end
            LFGFrameTab:RefreshOfficialChatQuickButton()
            ns:Emit("SETTINGS_UPDATED")
            ns:Emit("CHAT_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            if ns.BuildSettingsLink then
                ns:Print("%s %s", L["Official Chat enhancements disabled. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("general", "official"))
            else
                ns:Print("%s", L["Official Chat enhancements disabled. Re-enable anytime in Settings (/sc)."])
            end
            if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                ns.Theme:NotifyElementHiddenByChromie({
                    key = "hidden_official_chat_enh",
                    title = L["Official Chat Enhancements"],
                    silentRepeatNotice = true,
                    howText = L["To re-enable Official Chat enhancements anytime, open Settings -> General & Tools (or type /sc)."],
                    settingsTab = "general",
                    settingsSection = "official",
                    isStillHidden = function()
                        return ns.db and ns.db.settings and ns.db.settings.embedOfficialChat == false
                    end,
                    onReenable = function()
                        if ns.db and ns.db.settings then ns.db.settings.embedOfficialChat = true end
                        LFGFrameTab:RefreshOfficialChatQuickButton()
                        ns:Emit("SETTINGS_UPDATED")
                        ns:Emit("CHAT_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end,
                })
            end
        end)
        root:CreateButton(L["Settings"], function()
            if ns.Settings and ns.Settings.Open then ns.Settings:Open("general", "official") end
        end)
    end
end

function LFGFrameTab:RefreshOfficialChatQuickButton()
    local btn = self.officialChatBtn
    local s = ns.db and ns.db.settings
    local cf = _G.ChatFrame1
    local addonOn = (not ns.Compat or not ns.Compat.IsAddonEnabled or ns.Compat.IsAddonEnabled())
        and (not ns.Compat or not ns.Compat.IsAddonModuleLoaded or ns.Compat.IsAddonModuleLoaded("chat"))
    local unifiedActive = (not s or s.officialChatShortcutButton ~= false) and (_G.SocialCentralChatShortcutButton ~= nil)
    local shouldShow = addonOn
        and (not unifiedActive)
        and cf and cf.IsShown and cf:IsShown()
        and (not s or (s.embedOfficialChat ~= false and s.officialChatQuickButton ~= false))
    if not btn then return end
    if shouldShow then
        AnchorOfficialChatQuickBtn(btn)
        if btn.RefreshTheme then btn:RefreshTheme() end
        btn:Show()
    else
        btn:Hide()
    end
end

-- Standardized quick [SC] control button anchored beside ChatFrame1 (never covers chat lines or tabs).
function LFGFrameTab:AttachChatButton()
    if _G.SocialCentralChatButton and _G.SocialCentralChatButton.Hide then
        _G.SocialCentralChatButton:Hide()
    end
    self.chatBtn = nil
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        if self.officialChatBtn then self.officialChatBtn:Hide() end
        return
    end
    local cf = _G.ChatFrame1
    if not cf then return end

    if not self.officialChatBtn and Theme.CreateOfficialQuickButton then
        local btn = Theme:CreateOfficialQuickButton(_G.UIParent, {
            name = "SocialCentralOfficialChatAnchorBtn",
            size = 20,
            title = L["Official Chat"],
            tooltipAnchor = "ANCHOR_RIGHT",
            getStatusState = GetOfficialChatQuickState,
            getTooltipLines = function()
                local s = ns.db and ns.db.settings
                local onLbl = "|cff3fb950" .. L["On"] .. "|r"
                local offLbl = "|cff8b949e" .. L["Off"] .. "|r"
                return {
                    { left = L["Short Channels"], right = (not s or s.officialChatShortChannels ~= false) and onLbl or offLbl },
                    { left = L["Sender Badges"], right = (not s or s.officialChatSenderTags ~= false) and onLbl or offLbl },
                    { left = L["Clickable URLs"], right = (not s or s.chatClickableUrls ~= false) and onLbl or offLbl },
                    { left = L["EditBox History"], right = (not s or s.officialChatEditHistory ~= false) and onLbl or offLbl },
                    { left = L["Fast Scroll"], right = (not s or s.officialChatFastScroll ~= false) and onLbl or offLbl },
                    { left = L["Anti-Spam Shield"], right = (s and s.chatAntiSpamEnabled == true) and onLbl or offLbl },
                }
            end,
            buildMenu = function(root)
                LFGFrameTab:PopulateOfficialChatMenu(root, { includeLegacyHide = true })
            end,
        })
        btn:SetClampedToScreen(true)
        self.officialChatBtn = btn
    end

    if not self.chatHooked then
        self.chatHooked = true
        if cf.HookScript then
            cf:HookScript("OnShow", function() LFGFrameTab:RefreshOfficialChatQuickButton() end)
            cf:HookScript("OnHide", function() LFGFrameTab:RefreshOfficialChatQuickButton() end)
        end
        if _G.ChatFrame1ButtonFrame and _G.ChatFrame1ButtonFrame.HookScript then
            _G.ChatFrame1ButtonFrame:HookScript("OnShow", function() LFGFrameTab:RefreshOfficialChatQuickButton() end)
            _G.ChatFrame1ButtonFrame:HookScript("OnHide", function() LFGFrameTab:RefreshOfficialChatQuickButton() end)
        end
    end
    self:RefreshOfficialChatQuickButton()
end

-- ============================================================================
-- Official Game Window Integration #5B: Official Profession Window -> Recipe Catalog [SC]
-- ============================================================================
local hookedProfHosts = setmetatable({}, { __mode = "k" })

local function ResolveVisibleProfessionHost()
    for _, gName in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
        local f = _G[gName]
        if f and f.IsShown and f:IsShown() then
            return f
        end
    end
    return nil
end

local function AnchorProfessionQuickBtn(btn, host)
    if not (btn and host) then return end
    btn:ClearAllPoints()
    local closeRef = host.CloseButton or (host.TitleContainer and host.TitleContainer.CloseButton) or _G[(host:GetName() or "") .. "CloseButton"]
    if closeRef and closeRef.IsShown and closeRef:IsShown() then
        btn:SetPoint("RIGHT", closeRef, "LEFT", -6, 0)
    else
        btn:SetPoint("TOPRIGHT", host, "TOPRIGHT", -32, -6)
    end
    local strataRef = (closeRef and closeRef.GetFrameStrata and closeRef)
        or (host.TitleContainer and host.TitleContainer.GetFrameStrata and host.TitleContainer)
        or (host.NineSlice and host.NineSlice.GetFrameStrata and host.NineSlice)
        or host
    if strataRef and strataRef.GetFrameStrata then
        local strata = strataRef:GetFrameStrata()
        if strata then btn:SetFrameStrata(strata) end
    end
    local hostLvl = (host.GetFrameLevel and host:GetFrameLevel()) or 1
    local nsLvl = (host.NineSlice and host.NineSlice.GetFrameLevel and host.NineSlice:GetFrameLevel()) or 0
    local tcLvl = (host.TitleContainer and host.TitleContainer.GetFrameLevel and host.TitleContainer:GetFrameLevel()) or 0
    local inLvl = (host.Inset and host.Inset.GetFrameLevel and host.Inset:GetFrameLevel()) or 0
    local crLvl = (closeRef and closeRef.GetFrameLevel and closeRef:GetFrameLevel()) or 0
    local minChrome = (host.NineSlice or host.TitleContainer) and 600 or 20
    local topLvl = math.max(minChrome, hostLvl + 25, nsLvl + 25, tcLvl + 25, inLvl + 25, crLvl + 10)
    btn:SetFrameLevel(math.min(9500, topLvl))
    if btn.Raise then
        btn:Raise()
    end
end

function LFGFrameTab:MarkProfessionPromptAnswered()
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("professionEmbedPromptAnswered", true)
    elseif ns.db and ns.db.settings then
        ns.db.settings.professionEmbedPromptAnswered = true
    end
    if ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("profession_embed_prompt")
    end
end

function LFGFrameTab:MaybeShowProfessionPrompt()
    local s = ns.db and ns.db.settings
    if not s or s.embedProfessionWindow == false then
        return
    end
    local answered = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("professionEmbedPromptAnswered"))
        or (s.professionEmbedPromptAnswered == true)
    if answered then
        return
    end
    if not (ResolveVisibleProfessionHost() and self.profQuickBtn and self.profQuickBtn.IsVisible and self.profQuickBtn:IsVisible()) then
        return
    end
    if not (Theme and Theme.QueueNpcIntervention) then
        return
    end
    local decided = false
    Theme:QueueNpcIntervention({
        key = "profession_embed_prompt",
        title = L["Official Professions (Recipes)"],
        skipLabel = L["Disable in Professions"],
        midActionLabel = L["Catalog Only"],
        doneLabel = L["Keep Recipes + Tooltips"],
        showSkipOnLast = true,
        dropIfHiddenInQueue = true,
        dockPosition = "top",
        isStillValid = function()
            local curS = ns.db and ns.db.settings
            local done = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("professionEmbedPromptAnswered"))
                or (curS and curS.professionEmbedPromptAnswered == true)
            return (not done) and (not curS or curS.embedProfessionWindow ~= false)
        end,
        isAnchorVisible = function()
            return ResolveVisibleProfessionHost() ~= nil
        end,
        steps = {
            {
                title = L["Official Professions (Recipes)"],
                tag = "|cff6b3b09" .. L["Account Catalog & Item Tooltips"] .. "|r",
                text = L["SocialCentral automatically catalogs learned recipes across your alts and can show 'Craftable by' directly inside item tooltips.\n|cff5c4a35Change anytime via the [SC] button here or Settings -> Summary & Windows.|r"],
                dockPosition = "top",
            },
        },
        detailSteps = {
            {
                title = L["Account Recipe Catalog & Tooltips"],
                tag = "|cff1d4ed8" .. L["Passive Tracking"] .. "|r",
                text = L["Opening any profession saves learned recipes for that character automatically. Hovering an item or recipe shows 'Craftable by Alt' or 'Known by Alt' right inside tooltips across your account and Guild."],
                dockPosition = "top",
            },
            {
                title = L["Search & Fine Control"],
                tag = "|cff15803d" .. L["Where to Manage"] .. "|r",
                text = L["Browse all alt recipes in My Alts (C) or online guild crafters in Guild (J). Click the [SC] button on the Profession title bar to toggle tooltips or guild recipe replies independently."],
                dockPosition = "top",
                target = function()
                    return (LFGFrameTab.profQuickBtn and LFGFrameTab.profQuickBtn:IsVisible()) and LFGFrameTab.profQuickBtn or nil
                end,
            },
        },
        onSkip = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.embedProfessionWindow = false
                curS.tooltipRecipeAlts = false
            end
            LFGFrameTab:MarkProfessionPromptAnswered()
            LFGFrameTab:RefreshProfessionQuickButton()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onMidAction = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.embedProfessionWindow = true
                curS.tooltipRecipeAlts = false
            end
            LFGFrameTab:MarkProfessionPromptAnswered()
            LFGFrameTab:RefreshProfessionQuickButton()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onComplete = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.embedProfessionWindow = true
                curS.tooltipRecipeAlts = true
            end
            LFGFrameTab:MarkProfessionPromptAnswered()
            LFGFrameTab:RefreshProfessionQuickButton()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onClose = function()
            if not decided then
                LFGFrameTab:MarkProfessionPromptAnswered()
            end
        end,
    })
end

function LFGFrameTab:RefreshProfessionQuickButton()
    local btn = self.profQuickBtn
    local s = ns.db and ns.db.settings
    local host = ResolveVisibleProfessionHost()
    local addonOn = (not ns.Compat or not ns.Compat.IsAddonEnabled or ns.Compat.IsAddonEnabled())
        and (not ns.Compat or not ns.Compat.IsAddonModuleLoaded or ns.Compat.IsAddonModuleLoaded("alts"))
    local shouldShow = addonOn and (host ~= nil) and (not s or s.embedProfessionWindow ~= false)
    if not btn then
        if shouldShow then
            self:AttachProfessionButton()
        end
        return
    end
    if shouldShow then
        AnchorProfessionQuickBtn(btn, host)
        if btn.RefreshTheme then btn:RefreshTheme() end
        btn:Show()
        self:MaybeShowProfessionPrompt()
    else
        btn:Hide()
        if Theme and Theme.DismissNpcGuideSilently then
            Theme:DismissNpcGuideSilently("profession_embed_prompt")
        end
    end
end

function LFGFrameTab:AttachProfessionButton()
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        if self.profQuickBtn then self.profQuickBtn:Hide() end
        return
    end
    for _, gName in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
        local f = _G[gName]
        if f and f.HookScript and not hookedProfHosts[f] then
            hookedProfHosts[f] = true
            f:HookScript("OnShow", function()
                LFGFrameTab:RefreshProfessionQuickButton()
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function()
                        LFGFrameTab:RefreshProfessionQuickButton()
                    end)
                end
            end)
            f:HookScript("OnHide", function() LFGFrameTab:RefreshProfessionQuickButton() end)
        end
    end

    local host = ResolveVisibleProfessionHost()
    if not self.profQuickBtn and host and Theme.CreateOfficialQuickButton then
        local btn = Theme:CreateOfficialQuickButton(_G.UIParent, {
            name = "SocialCentralProfessionQuickBtn",
            size = 20,
            title = L["Official Professions (Recipes)"],
            tooltipAnchor = "ANCHOR_RIGHT",
            getStatusState = function()
                local s = ns.db and ns.db.settings
                if s and s.embedProfessionWindow == false then
                    return "off"
                end
                if s and s.tooltipRecipeAlts == false then
                    return "partial"
                end
                return "active"
            end,
            getTooltipLines = function()
                local myCnt, uniqCnt, altCnt = 0, 0, 0
                if ns.Alts and ns.Alts.GetRecipeSummaryStats then
                    myCnt, uniqCnt, altCnt = ns.Alts:GetRecipeSummaryStats()
                end
                local s = ns.db and ns.db.settings
                local onLbl = "|cff3fb950" .. L["On"] .. "|r"
                local offLbl = "|cff8b949e" .. L["Off"] .. "|r"
                myCnt = myCnt or 0
                uniqCnt = uniqCnt or 0
                altCnt = altCnt or 0
                local myRecTxt = (myCnt == 1) and L["1 recipe"] or L["%d recipes"]:format(myCnt)
                local uniqRecTxt = (uniqCnt == 1) and L["1 recipe"] or L["%d recipes"]:format(uniqCnt)
                local altCntTxt = (altCnt == 1) and L["1 alt"] or L["%d alts"]:format(altCnt)
                return {
                    { left = L["This Character"], right = myRecTxt },
                    { left = L["Account Catalog"], right = uniqRecTxt .. " (" .. altCntTxt .. ")" },
                    { left = L["Craftable Tooltips"], right = (not s or s.tooltipRecipeAlts ~= false) and onLbl or offLbl },
                    { left = L["Guild Recipe Replies"], right = (not s or s.guildRecipeReply ~= false) and onLbl or offLbl },
                }
            end,
            buildMenu = function(root)
                local s = ns.db and ns.db.settings
                root:CreateTitle("SocialCentral — " .. L["Official Professions (Recipes)"])
                root:CreateCheckbox(L["Show 'Craftable by' in Item Tooltips"], function()
                    return not s or s.tooltipRecipeAlts ~= false
                end, function()
                    if s then s.tooltipRecipeAlts = not (s.tooltipRecipeAlts ~= false) end
                    LFGFrameTab:MarkProfessionPromptAnswered()
                    ns:Emit("SETTINGS_UPDATED")
                    LFGFrameTab:RefreshProfessionQuickButton()
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                end)
                root:CreateCheckbox(L["Answer Guild Recipe Searches"], function()
                    return not s or s.guildRecipeReply ~= false
                end, function()
                    if s then s.guildRecipeReply = not (s.guildRecipeReply ~= false) end
                    ns:Emit("SETTINGS_UPDATED")
                    LFGFrameTab:RefreshProfessionQuickButton()
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                end)

                root:CreateDivider()
                root:CreateButton(L["Search All Alt Recipes (C)..."], function()
                    if ns.NavigateToModule then
                        ns:NavigateToModule("alts", { altSubTab = "items", altBagSource = "recipes", altAllAlts = true })
                    end
                end)
                if not Compat.ShouldShowGuildFeatures or Compat.ShouldShowGuildFeatures() then
                    root:CreateButton(L["Guild Professions & Requests (J)..."], function()
                        if ns.NavigateToModule then
                            ns:NavigateToModule("clan", { clanRightView = "prof" })
                        end
                    end)
                end

                root:CreateDivider()
                root:CreateButton(L["Disable in this window"], function()
                    if s then s.embedProfessionWindow = false end
                    LFGFrameTab:MarkProfessionPromptAnswered()
                    LFGFrameTab:RefreshProfessionQuickButton()
                    ns:Emit("SETTINGS_UPDATED")
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    if ns.BuildSettingsLink then
            ns:Print("%s %s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("overview", "windows"))
        else
            ns:Print("%s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."])
        end
                    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                        ns.Theme:NotifyElementHiddenByChromie({
                            key = "hidden_embed_prof",
                            title = L["Professions"],
                            silentRepeatNotice = true,
                            howText = L["To show the SocialCentral [SC] helper inside your Profession windows again anytime, open Settings -> Summary & Windows (or type /sc)."],
                            settingsTab = "overview",
                            settingsSection = "windows",
                            isStillHidden = function()
                                return ns.db and ns.db.settings and ns.db.settings.embedProfessionWindow == false
                            end,
                            onReenable = function()
                                if ns.db and ns.db.settings then ns.db.settings.embedProfessionWindow = true end
                                LFGFrameTab:RefreshProfessionQuickButton()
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
        btn:SetClampedToScreen(true)
        self.profQuickBtn = btn
    end
    self:RefreshProfessionQuickButton()
end

-- ============================================================================
local function OpenSocialUIModule(targetTab, fallbackToChatFrame, forceKeepOpen)
    if targetTab ~= "chat" and targetTab ~= "rooms" then
        local sf = LFGFrameTab:GetPrimarySocialHost()
        local allowEmbed = not (ns.Compat and ns.Compat.IsWindowIntegrationEnabled) or ns.Compat.IsWindowIntegrationEnabled("O")
        if allowEmbed and sf and sf.IsShown and sf:IsShown() then
            LFGFrameTab:AttachSocialUI()
            LFGFrameTab:EnsureSocialSideTab(sf)
            if ns.UI and ns.UI.OpenEmbedded then
                ns.UI:OpenEmbedded(sf, { "watchlist", "social", "nearby" }, targetTab, forceKeepOpen ~= false)
                return
            end
        end
    end
    if ns.UI and ns.UI.ShowHub then
        ns.UI:ShowHub(targetTab)
    end
end

function LFGFrameTab:SyncAllEmbeddedTabStates(forceGeoSync)
    local nowT = (GetTime and GetTime()) or 0
    local compatFn = ns.Compat and ns.Compat.IsWindowIntegrationEnabled
    local allowI = (not compatFn) or compatFn("I")
    local allowO = (not compatFn) or compatFn("O")
    local allowJ = (not compatFn) or compatFn("J")
    local allowC = (not compatFn) or compatFn("C")
    if self.sideTab then
        local lfgHost = _G.LFGParentFrame
        local shown = lfgHost and lfgHost.IsShown and lfgHost:IsShown()
        if not allowI then
            self.sideTab:Hide()
            if self.nativeBridgeBar then
                self.nativeBridgeBar:Hide()
            end
        end
        local active = allowI and (self.active == true)
        local groupEmbedActive = allowI and ((ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(lfgHost)) == true)
        local anyLfgEmbed = active or groupEmbedActive
        if allowI and (shown or active) then
            UpdateSideTabBadge(self.sideTab, 0, "group")
            if shown then
                self:UpdateNativeBridgeBar()
            end
        end
        if shown or not anyLfgEmbed then
            local sig = (shown and "S:" or "H:") .. (anyLfgEmbed and "A" or "N")
            if not lfgHost or lfgHost._scLastNativeTabSig ~= sig or forceGeoSync then
                if lfgHost then lfgHost._scLastNativeTabSig = sig end
                SyncHostNativeTabs(lfgHost, self.sideTab, anyLfgEmbed, { "ListingTab", "BrowsingTab", "WhoListingTab" })
            end
        end
        if allowI and shown and self.sideTab:IsShown() and (forceGeoSync or not self.sideTab._lastGeoSyncAt or (nowT - self.sideTab._lastGeoSyncAt) >= 1.0) then
            self.sideTab._lastGeoSyncAt = nowT
            SyncRightSideTabHitboxAndLayer(lfgHost, self.sideTab, DiscoverNativeSideTabs(lfgHost), 600)
        end
    end
    local syncedSocial = false
    for socialHost, sTab in pairs(self._socialTabsByHost) do
        if socialHost and sTab then
            syncedSocial = true
            if not allowO then sTab:Hide() end
            local shown = socialHost.IsShown and socialHost:IsShown()
            local active = allowO and ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(socialHost)
            UpdateSideTabVisual(sTab, active)
            UpdateSideTabBadge(sTab, 0, "whisper")
            if shown or not active then
                local sig = (shown and "S:" or "H:") .. (active and "A" or "N")
                if socialHost._scLastNativeTabSig ~= sig or forceGeoSync then
                    socialHost._scLastNativeTabSig = sig
                    SyncHostNativeTabs(socialHost, sTab, active, nil)
                end
            end
            if allowO and shown and sTab:IsShown() and (forceGeoSync or not sTab._lastGeoSyncAt or (nowT - sTab._lastGeoSyncAt) >= 1.0) then
                sTab._lastGeoSyncAt = nowT
                SyncRightSideTabHitboxAndLayer(socialHost, sTab, DiscoverRightSideTabs(socialHost, sTab), 600)
            end
        end
    end
    if not syncedSocial and self.socialTab then
        local socialHost = self:GetPrimarySocialHost()
        if not allowO then self.socialTab:Hide() end
        local shown = socialHost and socialHost.IsShown and socialHost:IsShown()
        local active = allowO and ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(socialHost)
        UpdateSideTabVisual(self.socialTab, active)
        UpdateSideTabBadge(self.socialTab, 0, "whisper")
        if shown or not active then
            local sig = (shown and "S:" or "H:") .. (active and "A" or "N")
            if not socialHost or socialHost._scLastNativeTabSig ~= sig or forceGeoSync then
                if socialHost then socialHost._scLastNativeTabSig = sig end
                SyncHostNativeTabs(socialHost, self.socialTab, active, nil)
            end
        end
    end
    local syncedGuild = false
    local guildUnread = (ns.Clan and ns.Clan.GetNotificationCount and ns.Clan:GetNotificationCount()) or 0
    for guildHost, gTab in pairs(self._guildTabsByHost) do
        if guildHost and gTab then
            syncedGuild = true
            if not allowJ then gTab:Hide() end
            local shown = guildHost.IsShown and guildHost:IsShown()
            local active = allowJ and ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(guildHost)
            UpdateSideTabVisual(gTab, active)
            UpdateSideTabBadge(gTab, active and 0 or guildUnread, "guild")
            if shown or not active then
                local sig = (shown and "S:" or "H:") .. (active and "A" or "N")
                if guildHost._scLastNativeTabSig ~= sig or forceGeoSync then
                    guildHost._scLastNativeTabSig = sig
                    SyncHostNativeTabs(guildHost, gTab, active, COMMUNITIES_NATIVE_TABS)
                end
            end
            if allowJ and shown and gTab:IsShown() and (forceGeoSync or not gTab._lastGeoSyncAt or (nowT - gTab._lastGeoSyncAt) >= 1.0) then
                gTab._lastGeoSyncAt = nowT
                SyncRightSideTabHitboxAndLayer(guildHost, gTab, DiscoverRightSideTabs(guildHost, gTab, COMMUNITIES_NATIVE_TABS), 600)
            end
        end
    end
    if not syncedGuild and self.guildTab then
        local guildHost = self:GetPrimaryGuildHost()
        if not allowJ then self.guildTab:Hide() end
        local shown = guildHost and guildHost.IsShown and guildHost:IsShown()
        local active = allowJ and ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(guildHost)
        UpdateSideTabVisual(self.guildTab, active)
        UpdateSideTabBadge(self.guildTab, active and 0 or guildUnread, "guild")
        if shown or not active then
            local sig = (shown and "S:" or "H:") .. (active and "A" or "N")
            if not guildHost or guildHost._scLastNativeTabSig ~= sig or forceGeoSync then
                if guildHost then guildHost._scLastNativeTabSig = sig end
                SyncHostNativeTabs(guildHost, self.guildTab, active, COMMUNITIES_NATIVE_TABS)
            end
        end
    end
    if self.charTab then
        local charHost = _G.CharacterFrame
        if not allowC then self.charTab:Hide() end
        local shown = charHost and charHost.IsShown and charHost:IsShown()
        local active = allowC and ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(charHost)
        UpdateSideTabVisual(self.charTab, active)
        if shown or not active then
            local sig = (shown and "S:" or "H:") .. (active and "A" or "N")
            if not charHost or charHost._scLastNativeTabSig ~= sig or forceGeoSync then
                if charHost then charHost._scLastNativeTabSig = sig end
                SyncHostNativeTabs(charHost, self.charTab, active, CHARACTER_NATIVE_TABS)
            end
        end
        if allowC and shown and self.charTab:IsShown() and (forceGeoSync or not self.charTab._lastGeoSyncAt or (nowT - self.charTab._lastGeoSyncAt) >= 1.0) then
            self.charTab._lastGeoSyncAt = nowT
            SyncRightSideTabHitboxAndLayer(charHost, self.charTab, DiscoverRightSideTabs(charHost, self.charTab, CHARACTER_NATIVE_TABS), 600)
        end
    end
end

function LFGFrameTab:GetShortcutWindowMeta(winKey)
    if winKey == "O" then
        return { key = "O", name = L["Social & Friends"] }
    elseif winKey == "I" then
        return { key = "I", name = L["Group Finder"] }
    elseif winKey == "J" then
        return { key = "J", name = L["Guild & Communities"] }
    elseif winKey == "C" then
        return { key = "C", name = L["Character & My Alts"] }
    end
    return nil
end

function LFGFrameTab:IsShortcutEligible(winKey)
    if not self:GetShortcutWindowMeta(winKey) then
        return false
    end
    if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled(winKey) then
        return false
    end
    if winKey == "O" and ns.Compat and ns.Compat.IsModuleEnabled then
        for _, cand in ipairs({ "watchlist", "social", "nearby" }) do
            if ns.Compat.IsModuleEnabled(cand) then
                return true
            end
        end
        return false
    end
    return true
end

function LFGFrameTab:ActivateAddonTabForShortcut(winKey, hostFrame)
    if not self:IsShortcutEligible(winKey) then
        return false
    end
    if IsCombatLocked() and winKey ~= "O" and winKey ~= "J" and winKey ~= "C" and winKey ~= "I" then
        return false
    end
    if not (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) then
        return false
    end
    if ns.UI and ns.UI.MarkMapHostInteracted then
        ns.UI:MarkMapHostInteracted(hostFrame)
    end
    if winKey == "I" then
        if self.active then
            return true
        end
        if ns.Clan and ns.Clan.RequestClanSync and IsInGuild and IsInGuild() then
            ns.Clan:RequestClanSync()
        end
        self._suppressNativeTakeoverUntil = ((GetTime and GetTime()) or 0) + 0.50
        self.viewMode = "browse"
        self:ShowSubPanel()
        return true
    elseif winKey == "O" then
        if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(hostFrame) then
            return true
        end
        local targetTab
        for _, cand in ipairs({ "watchlist", "social", "nearby" }) do
            if not ns.Compat or not ns.Compat.IsModuleEnabled or ns.Compat.IsModuleEnabled(cand) then
                targetTab = cand
                break
            end
        end
        if targetTab and ns.UI and ns.UI.OpenEmbedded then
            return ns.UI:OpenEmbedded(hostFrame, { "watchlist", "social", "nearby" }, targetTab, true) == true
        end
    elseif winKey == "J" then
        if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(hostFrame) then
            return true
        end
        if ns.UI and ns.UI.OpenEmbedded then
            return ns.UI:OpenEmbedded(hostFrame, { "clan" }, "clan", true) == true
        end
    elseif winKey == "C" then
        if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(hostFrame) then
            return true
        end
        if ns.UI and ns.UI.OpenEmbedded then
            return ns.UI:OpenEmbedded(hostFrame, { "alts" }, "alts", true) == true
        end
    end
    return false
end

function LFGFrameTab:ApplyShortcutAutoOpenChoice(winKey, openAddonDirectly, applyAll, hostFrame)
    if not (ns.db and ns.db.settings) then
        return
    end
    local s = ns.db.settings
    if type(s.shortcutAutoOpenAddon) ~= "table" then
        s.shortcutAutoOpenAddon = {}
    end
    if type(s.shortcutPromptAnswered) ~= "table" then
        s.shortcutPromptAnswered = {}
    end
    self._shortcutPromptDismissed = self._shortcutPromptDismissed or {}

    local function IsSettingEnabledForKey(k)
        if k == "O" then return s.embedSocialWindow ~= false end
        if k == "I" then return s.embedLfgWindow ~= false end
        if k == "J" then return s.embedGuildWindow ~= false end
        if k == "C" then return s.embedCharacterWindow ~= false end
        return false
    end

    local targets = {}
    if applyAll then
        for _, k in ipairs({ "O", "I", "J", "C" }) do
            if IsSettingEnabledForKey(k) or k == winKey then
                targets[#targets + 1] = k
            end
        end
    elseif winKey then
        targets[#targets + 1] = winKey
    end

    local openFlag = (openAddonDirectly == true)
    if type(SocialCentralDB) == "table" then
        if type(SocialCentralDB.accountTutorials) ~= "table" then
            SocialCentralDB.accountTutorials = {}
        end
        if type(SocialCentralDB.accountTutorials.shortcutPromptAnswered) ~= "table" then
            SocialCentralDB.accountTutorials.shortcutPromptAnswered = {}
        end
    end
    for _, k in ipairs(targets) do
        s.shortcutAutoOpenAddon[k] = openFlag
        s.shortcutPromptAnswered[k] = true
        if type(SocialCentralDB) == "table" and type(SocialCentralDB.accountTutorials) == "table" and type(SocialCentralDB.accountTutorials.shortcutPromptAnswered) == "table" then
            SocialCentralDB.accountTutorials.shortcutPromptAnswered[k] = true
        end
        self._shortcutPromptDismissed[k] = nil
    end

    local meta = self:GetShortcutWindowMeta(winKey)
    local winLabel = (meta and (meta.name .. " (" .. meta.key .. ")")) or tostring(winKey or "?")
    if applyAll then
        if openFlag then
            ns:Print(L["Saved for all enabled shortcuts (%s): windows will open directly on the SocialCentral tab."]:format(table.concat(targets, ", ")))
        else
            ns:Print(L["Saved for all enabled shortcuts (%s): windows will keep opening on Blizzard's default tab."]:format(table.concat(targets, ", ")))
        end
    else
        if openFlag then
            ns:Print(L["Saved for %s: shortcut will open directly on the SocialCentral tab."]:format(winLabel))
        else
            ns:Print(L["Saved for %s: shortcut will keep opening on Blizzard's default tab."]:format(winLabel))
        end
    end

    ns:Emit("SETTINGS_UPDATED")
    if ns.Settings and ns.Settings.Refresh then
        ns.Settings:Refresh()
    end

    if openFlag and winKey and hostFrame and hostFrame.IsShown and hostFrame:IsShown() and not IsCombatLocked() then
        self:ActivateAddonTabForShortcut(winKey, hostFrame)
    end
end

function LFGFrameTab:ResolveShortcutPromptSideTab(winKey, hostFrame)
    if winKey == "I" then
        return (self.sideTab and self.sideTab:IsShown()) and self.sideTab or hostFrame
    elseif winKey == "O" then
        local t = (hostFrame and self._socialTabsByHost and self._socialTabsByHost[hostFrame]) or self.socialTab
        return (t and t:IsShown()) and t or hostFrame
    elseif winKey == "J" then
        local t = (hostFrame and self._guildTabsByHost and self._guildTabsByHost[hostFrame]) or self.guildTab
        return (t and t:IsShown()) and t or hostFrame
    elseif winKey == "C" then
        return (self.charTab and self.charTab:IsShown()) and self.charTab or hostFrame
    end
    return hostFrame
end

function LFGFrameTab:ShowShortcutAutoOpenPrompt(winKey, hostFrame)
    if IsCombatLocked() then
        return
    end
    local meta = self:GetShortcutWindowMeta(winKey)
    if not meta or not (Theme and (Theme.QueueNpcIntervention or Theme.ShowNpcGuide)) then
        return
    end
    local promptKey = "shortcut_prompt_" .. tostring(winKey)
    if hostFrame and hostFrame.HookScript and not hostFrame._scShortcutPromptHideHooked then
        hostFrame._scShortcutPromptHideHooked = true
        local hRef = hostFrame
        local wkRef = winKey
        hostFrame:HookScript("OnHide", function()
            if Theme and Theme.DismissNpcGuideSilently then
                Theme:DismissNpcGuideSilently("shortcut_prompt_" .. tostring(wkRef))
            end
            if LFGFrameTab._shortcutPromptHost == hRef then
                LFGFrameTab._shortcutPromptHost = nil
            end
        end)
    end
    self._shortcutPromptHost = hostFrame
    local eligibleKeys = {}
    for _, k in ipairs({ "O", "I", "J", "C" }) do
        if self:IsShortcutEligible(k) or k == winKey then
            eligibleKeys[#eligibleKeys + 1] = k
        end
    end
    local decided = false
    local spec = {
        key = promptKey,
        title = string.format(L["Shortcut Behavior — %s (%s)"], meta.name, meta.key),
        skipLabel = L["Keep Blizzard Official Tab"],
        midActionLabel = string.format(L["SC Tab (All: %s)"], table.concat(eligibleKeys, ", ")),
        doneLabel = string.format(L["SC Tab (%s)"], meta.key),
        showSkipOnLast = true,
        dropIfHiddenInQueue = true,
        defaultTarget = function()
            if not (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) then
                return nil
            end
            return LFGFrameTab:ResolveShortcutPromptSideTab(winKey, hostFrame)
        end,
        isStillValid = function()
            local curS = ns.db and ns.db.settings
            local acctTut = (type(SocialCentralDB) == "table" and type(SocialCentralDB.accountTutorials) == "table") and SocialCentralDB.accountTutorials.shortcutPromptAnswered or nil
            local ans = (acctTut and acctTut[winKey] == true)
                or (curS and type(curS.shortcutPromptAnswered) == "table" and curS.shortcutPromptAnswered[winKey] == true)
            local dis = LFGFrameTab._shortcutPromptDismissed and LFGFrameTab._shortcutPromptDismissed[winKey] == true
            return (not ans) and (not dis)
        end,
        isAnchorVisible = function()
            return (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) == true
        end,
        steps = {
            {
                title = string.format(L["Shortcut Behavior — %s (%s)"], meta.name, meta.key),
                tag = "|cff6b3b09" .. L["1-Key Window Shortcut"] .. "|r",
                text = string.format(
                    L["You opened %s (%s) with SocialCentral integration enabled.\nWould you like this shortcut to open directly on the SocialCentral tab instead of Blizzard's default tab?"],
                    meta.name,
                    meta.key
                ) .. "\n|cff5c4a35" .. L["You can change this anytime in Settings -> Summary & Windows."] .. "|r",
                target = function()
                    if not (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) then
                        return nil
                    end
                    return LFGFrameTab:ResolveShortcutPromptSideTab(winKey, hostFrame)
                end,
            },
        },
        detailSteps = {
            {
                title = L["Blizzard Tabs vs SC Side-Tab"],
                tag = "|cff1d4ed8" .. L["Non-Intrusive Integration"] .. "|r",
                text = L["Keeping Blizzard's tab never blocks SocialCentral — the SC side-tab stays docked on the right border for 1-click access. Enabling direct open jumps straight to SocialCentral, while Blizzard's native tabs remain clickable at any time."],
                target = function()
                    if not (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) then
                        return nil
                    end
                    return LFGFrameTab:ResolveShortcutPromptSideTab(winKey, hostFrame)
                end,
            },
            {
                title = L["Integrated Windows (O, I, J, C)"],
                tag = "|cff15803d" .. L["What Each Shortcut Opens"] .. "|r",
                text = L["O opens Social, Watchlist & Nearby · I opens Group Finder (Guild/Allies/Chat) · J opens Guild Hub, Events & Diplomacy · C opens My Alts & Vault. Automatic switching is paused during combat for safety."],
                target = function()
                    if not (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) then
                        return nil
                    end
                    return LFGFrameTab:ResolveShortcutPromptSideTab(winKey, hostFrame)
                end,
            },
        },
        onSkip = function()
            decided = true
            LFGFrameTab:ApplyShortcutAutoOpenChoice(winKey, false, false, hostFrame)
        end,
        onMidAction = function()
            decided = true
            if Theme and Theme.DismissNpcGuideSilently then
                Theme:DismissNpcGuideSilently(promptKey)
            end
            LFGFrameTab:ApplyShortcutAutoOpenChoice(winKey, true, true, hostFrame)
        end,
        onComplete = function()
            decided = true
            LFGFrameTab:ApplyShortcutAutoOpenChoice(winKey, true, false, hostFrame)
        end,
        onClose = function()
            if not decided then
                LFGFrameTab._shortcutPromptDismissed = LFGFrameTab._shortcutPromptDismissed or {}
                LFGFrameTab._shortcutPromptDismissed[winKey] = true
                local curS = ns.db and ns.db.settings
                if curS then
                    if type(curS.shortcutPromptAnswered) ~= "table" then
                        curS.shortcutPromptAnswered = { O = false, I = false, J = false, C = false }
                    end
                    curS.shortcutPromptAnswered[winKey] = true
                end
                if type(SocialCentralDB) == "table" then
                    if type(SocialCentralDB.accountTutorials) ~= "table" then
                        SocialCentralDB.accountTutorials = {}
                    end
                    if type(SocialCentralDB.accountTutorials.shortcutPromptAnswered) ~= "table" then
                        SocialCentralDB.accountTutorials.shortcutPromptAnswered = {}
                    end
                    SocialCentralDB.accountTutorials.shortcutPromptAnswered[winKey] = true
                end
            end
        end,
    }
    if Theme.QueueNpcIntervention then
        Theme:QueueNpcIntervention(spec)
    else
        Theme:ShowNpcGuide(spec)
    end
end

function LFGFrameTab:HandleOfficialShortcutOpen(winKey, hostFrame, openSeq)
    if not (hostFrame and hostFrame.IsShown and hostFrame:IsShown()) then
        return
    end
    local combatNow = IsCombatLocked()
    if combatNow and winKey ~= "O" and winKey ~= "J" and winKey ~= "C" then
        return
    end
    if not self:IsShortcutEligible(winKey) then
        return
    end
    if winKey == "I" and self.active then
        return
    end
    if ns.UI and ns.UI.IsEmbeddedFor and ns.UI:IsEmbeddedFor(hostFrame) then
        return
    end
    if winKey == "C" and _G.PaperDollFrame and _G.PaperDollFrame.IsShown and not _G.PaperDollFrame:IsShown() then
        return
    end
    if winKey == "I" and _G.LFGWhoListFrame and _G.LFGWhoListFrame.IsShown and _G.LFGWhoListFrame:IsShown() then
        return
    end

    local st = self._hostOpenState[hostFrame]
    if st and openSeq then
        st.handledOpenSeq = openSeq
    end

    local s = ns.db and ns.db.settings
    local acctTut = (type(SocialCentralDB) == "table" and type(SocialCentralDB.accountTutorials) == "table") and SocialCentralDB.accountTutorials.shortcutPromptAnswered or nil
    local answered = (acctTut and acctTut[winKey] == true)
        or (s and type(s.shortcutPromptAnswered) == "table" and s.shortcutPromptAnswered[winKey] == true)
    local autoOpen = s and type(s.shortcutAutoOpenAddon) == "table" and s.shortcutAutoOpenAddon[winKey] == true
    if autoOpen then
        if s and not answered then
            if type(s.shortcutPromptAnswered) ~= "table" then
                s.shortcutPromptAnswered = { O = false, I = false, J = false, C = false }
            end
            s.shortcutPromptAnswered[winKey] = true
            if type(SocialCentralDB) == "table" then
                if type(SocialCentralDB.accountTutorials) ~= "table" then
                    SocialCentralDB.accountTutorials = {}
                end
                if type(SocialCentralDB.accountTutorials.shortcutPromptAnswered) ~= "table" then
                    SocialCentralDB.accountTutorials.shortcutPromptAnswered = {}
                end
                SocialCentralDB.accountTutorials.shortcutPromptAnswered[winKey] = true
            end
        end
        self:ActivateAddonTabForShortcut(winKey, hostFrame)
        return
    end
    if combatNow or answered then
        return
    end

    if self._shortcutPromptDismissed and self._shortcutPromptDismissed[winKey] then
        return
    end
    self:ShowShortcutAutoOpenPrompt(winKey, hostFrame)
end

function LFGFrameTab:OpenOfficialModule(moduleId, forceKeepOpen)
    local mod = (moduleId or ""):lower()

    local modAllowed = (not ns.Compat or not ns.Compat.IsModuleEnabled or ns.Compat.IsModuleEnabled(mod))
        or (ns.Compat and ns.Compat.IsHubTabEnabled and ns.Compat.IsHubTabEnabled(mod))
    if not modAllowed then
        if (mod == "chat" or mod == "rooms") and ns.Compat and ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode() then
            ns:Print("%s %s", L["SocialCentral Chat is switched to Official WoW Chat mode in Settings -> General."], ns.BuildSettingsLink and ns:BuildSettingsLink("general", "theme") or "")
            return
        end
        if mod == "clan" or mod == "diplomacy" then
            if ns.Compat.ShouldShowGuildFeatures and not ns.Compat.ShouldShowGuildFeatures() then
                ns:Print("%s", L["Your character is not currently in a guild."])
                return
            end
        end
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        else
            ns:Print("%s", L["This module is disabled in Settings."])
        end
        return
    end
    if IsCombatLocked() then
        if mod == "lfg" then
            LFGFrameTab:ShowSubPanel(EnsureStandaloneLfgHost())
            return
        end
        if ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub(mod == "diplomacy" and "clan" or mod)
            return
        end
        ns:Print("%s", L["Unavailable during combat."])
        return
    end
    if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled(mod) then
        if mod == "lfg" then
            if ns.BuildSettingsLink then
                ns:Print("%s %s", L["Group Finder (I) integration is disabled in Settings."], ns:BuildSettingsLink("overview", "windows"))
            else
                ns:Print("%s", L["Group Finder (I) integration is disabled in Settings."])
            end
            return
        elseif mod == "buffs" or (mod == "alts" and not (ns.Compat.IsHubTabEnabled and ns.Compat.IsHubTabEnabled("alts"))) then
            if ns.PrintDisabledModuleNotice then
                ns:PrintDisabledModuleNotice("overview", "windows")
            else
                ns:Print("%s", L["This module is disabled in Settings."])
            end
            return
        end
        if ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub(mod == "diplomacy" and "clan" or mod)
            return
        end
    end

    if mod == "lfg" then
        if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
            LFGFrameTab:AttachHooks()
            LFGFrameTab:EnsureSideTab()
            LFGFrameTab:ShowSubPanel()
        else
            LFGFrameTab:ShowSubPanel(EnsureStandaloneLfgHost())
        end
        return
    end

    if mod == "group" then
        if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
            if ns.UI and ns.UI.ShowHub then
                ns.UI:ShowHub("group")
            end
            return
        end
        if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
            if LFGFrameTab.HideSubPanel then
                LFGFrameTab:HideSubPanel(false)
            end
            if ns.UI and ns.UI.OpenEmbedded then
                ns.UI:OpenEmbedded(_G.LFGParentFrame, { "group" }, "group")
                return
            end
        end
        if ns.UI and ns.UI.ShowHub then
            if ns.Compat and ns.Compat.IsMainWindowEnabled and not ns.Compat.IsMainWindowEnabled() then
                if ns.PrintDisabledModuleNotice then
                    ns:PrintDisabledModuleNotice("overview", "windows")
                end
                return
            end
            ns.UI:ShowHub("group")
        end
        return
    end

    if mod == "watchlist" or mod == "social" or mod == "nearby" then
        OpenSocialUIModule(mod, false, forceKeepOpen)
        return
    end

    if mod == "clan" or mod == "diplomacy" then
        if mod == "diplomacy" and ns.Clan and ns.Clan.SetPreferredRightView then
            ns.Clan:SetPreferredRightView("diplomacy")
        end
        local cf = LFGFrameTab:GetPrimaryGuildHost()
        if cf and cf:IsShown() then
            LFGFrameTab:AttachCommunitiesUI()
            LFGFrameTab:EnsureGuildSideTab(cf)
            if ns.UI and ns.UI.OpenEmbedded then
                ns.UI:OpenEmbedded(cf, { "clan" }, "clan", forceKeepOpen)
                return
            end
        end
        if ns.UI and ns.UI.ShowHub then
            if ns.Compat and ns.Compat.IsMainWindowEnabled and not ns.Compat.IsMainWindowEnabled() then
                if ns.PrintDisabledModuleNotice then
                    ns:PrintDisabledModuleNotice("overview", "windows")
                end
                return
            end
            ns.UI:ShowHub("clan")
        end
        return
    end

    if mod == "alts" then
        if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
            LFGFrameTab:AttachCharacterUI()
            LFGFrameTab:EnsureCharacterSideTab()
            if ns.UI and ns.UI.OpenEmbedded then
                ns.UI:OpenEmbedded(_G.CharacterFrame, { "alts" }, "alts", forceKeepOpen)
                return
            end
        end
        if ns.UI and ns.UI.ShowHub then
            if ns.Compat and ns.Compat.IsMainWindowEnabled and not ns.Compat.IsMainWindowEnabled() then
                if ns.PrintDisabledModuleNotice then
                    ns:PrintDisabledModuleNotice("overview", "windows")
                end
                return
            end
            ns.UI:ShowHub("alts")
        end
        return
    end

    if mod == "chat" or mod == "rooms" then
        if ns.Compat and ns.Compat.IsMainWindowEnabled and not ns.Compat.IsMainWindowEnabled() then
            if ns.QuickReply and ns.QuickReply.OpenLatest and not (ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode()) then
                ns.QuickReply:OpenLatest(false, true, false)
            elseif ns.PrintDisabledModuleNotice then
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub("chat")
        end
        return
    end

    if ns.Compat and ns.Compat.IsMainWindowEnabled and not ns.Compat.IsMainWindowEnabled() then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        end
        return
    end
    if ns.UI and ns.UI.ShowHub then
        ns.UI:ShowHub(moduleId)
    end
end

function LFGFrameTab:HideAllIntegrations()
    if self.active and self.HideSubPanel then
        pcall(self.HideSubPanel, self)
    end
    if ns.UI and ns.UI.CloseEmbeddedIfHost then
        pcall(ns.UI.CloseEmbeddedIfHost, ns.UI, nil)
    end
    if self.sideTab then self.sideTab:Hide() end
    if self.socialTab then self.socialTab:Hide() end
    if self.guildTab then self.guildTab:Hide() end
    if self.charTab then self.charTab:Hide() end
    if self.nativeBridgeBar then self.nativeBridgeBar:Hide() end
    if self.officialChatBtn then self.officialChatBtn:Hide() end
    if self.profQuickBtn then self.profQuickBtn:Hide() end
    for _, sTab in pairs(self._socialTabsByHost or {}) do
        if sTab then sTab:Hide() end
    end
    for _, gTab in pairs(self._guildTabsByHost or {}) do
        if gTab then gTab:Hide() end
    end
    self:SyncAllEmbeddedTabStates(true)
end

function LFGFrameTab:Init()
    Theme:RegisterListener(function()
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return
        end
        LFGFrameTab:RefreshTheme()
    end)

    local refreshQueued = false
    local refreshQueuedPassive = false
    local refreshToken = 0
    local syncEmbeddedQueued = false
    local function IsAnyEmbeddedHostShown()
        local lfgHost = _G.LFGParentFrame
        local charHost = _G.CharacterFrame
        if (lfgHost and lfgHost.IsShown and lfgHost:IsShown())
            or (charHost and charHost.IsShown and charHost:IsShown())
        then
            return true
        end
        for _, socialHost in ipairs(LFGFrameTab:GetSocialCandidateHosts()) do
            if socialHost.IsShown and socialHost:IsShown() then
                return true
            end
        end
        for _, guildHost in ipairs(LFGFrameTab:GetGuildCandidateHosts()) do
            if guildHost.IsShown and guildHost:IsShown() then
                return true
            end
        end
        return false
    end
    local function RunCoalescedRefresh(expectedToken, wasPassive)
        if expectedToken ~= nil and expectedToken ~= refreshToken then
            return
        end
        refreshQueued = false
        refreshQueuedPassive = false
        if _G.LFGParentFrame and _G.LFGParentFrame:IsShown() then
            LFGFrameTab:UpdateNativeBridgeBar()
        end
        if LFGFrameTab.active and LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown() then
            if wasPassive and LFGFrameTab.viewMode == "browse" and LFGFrameTab:IsBrowseHoverFrozen() then
                LFGFrameTab._deferredBrowseRefresh = true
                if not (LFGFrameTab.list and LFGFrameTab.list.container and LFGFrameTab.list.container:IsMouseOver()) then
                    LFGFrameTab:ScheduleDeferredBrowseFlush(0.8)
                end
            else
                LFGFrameTab._deferredBrowseRefresh = false
                LFGFrameTab:RefreshData(wasPassive == true)
            end
        elseif IsAnyEmbeddedHostShown() then
            LFGFrameTab:SyncAllEmbeddedTabStates()
        end
    end
    local function QueueRefresh(delaySec, isPassive)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return
        end
        if C_Timer and C_Timer.After then
            if refreshQueued then
                if isPassive or not refreshQueuedPassive then
                    return
                end
            end
            refreshQueued = true
            refreshQueuedPassive = (isPassive == true)
            refreshToken = refreshToken + 1
            local tok = refreshToken
            local passiveSnap = refreshQueuedPassive
            C_Timer.After(delaySec or 0.08, function()
                RunCoalescedRefresh(tok, passiveSnap)
            end)
        else
            RunCoalescedRefresh(nil, isPassive == true)
        end
    end
    local function RefreshIfOpen()
        QueueRefresh(0.08, false)
    end
    local function RefreshBackgroundIfOpen()
        if not (LFGFrameTab.active and LFGFrameTab.subPanel and LFGFrameTab.subPanel:IsShown()) then
            return
        end
        local delaySec = 0.35
        if LFGFrameTab.viewMode == "browse" then
            local noQuery = (not LFGFrameTab.query or LFGFrameTab.query == "")
            local noActs = (type(LFGFrameTab.browseActivityFilter) ~= "table" or next(LFGFrameTab.browseActivityFilter) == nil)
            delaySec = (noQuery and noActs) and 2.8 or 1.8
        end
        QueueRefresh(delaySec, true)
    end
    local function RefreshBrowseIfChanged()
        local nowT = (GetTime and GetTime()) or 0
        if (nowT - (LFGFrameTab._lastDirectRefreshAt or 0)) < 0.05 then
            return
        end
        QueueRefresh(0.06, false)
    end

    local function RefreshGroupIfOpen()
        if LFGFrameTab.viewMode == "browse" then
            RefreshBackgroundIfOpen()
        else
            RefreshIfOpen()
        end
    end

    self._hadOfficialActiveEntry = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo))) == true
    ns:On("CLAN_UPDATED", RefreshBackgroundIfOpen)
    ns:On("CLAN_DIPLOMACY_UPDATED", RefreshBackgroundIfOpen)
    ns:On("LFG_BROWSE_STATE_CHANGED", RefreshBrowseIfChanged)
    ns:On("SOCIAL_UPDATED", RefreshBackgroundIfOpen)
    ns:On("WATCHLIST_UPDATED", RefreshBackgroundIfOpen)
    ns:On("GROUP_UPDATED", RefreshGroupIfOpen)
    ns.RegisterEvent(self, "GROUP_ROSTER_UPDATE", RefreshBackgroundIfOpen)
    ns.RegisterEvent(self, "PARTY_LEADER_CHANGED", RefreshIfOpen)
    ns.RegisterEvent(self, "LFG_LIST_ACTIVE_ENTRY_UPDATE", function(_, _, created)
        if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
            return
        end
        RefreshIfOpen()
        LFGFrameTab:HandleOfficialActiveEntryUpdate(created)
    end)
    local function SyncEmbeddedIfAnyHostShown()
        if IsAnyEmbeddedHostShown() then
            if C_Timer and C_Timer.After then
                if syncEmbeddedQueued then return end
                syncEmbeddedQueued = true
                C_Timer.After(0.25, function()
                    syncEmbeddedQueued = false
                    if IsAnyEmbeddedHostShown() then
                        LFGFrameTab:SyncAllEmbeddedTabStates()
                    end
                end)
            else
                LFGFrameTab:SyncAllEmbeddedTabStates()
            end
        end
    end
    local lastChatSyncAt = 0
    local function SyncEmbeddedOnChatThrottled()
        local nowT = (GetTime and GetTime()) or 0
        if (nowT - lastChatSyncAt) < 2.0 then
            return
        end
        lastChatSyncAt = nowT
        SyncEmbeddedIfAnyHostShown()
    end

    ns:On("CHAT_UPDATED", SyncEmbeddedOnChatThrottled)
    ns:On("CLAN_UPDATED", SyncEmbeddedIfAnyHostShown)
    ns:On("GROUP_UPDATED", SyncEmbeddedIfAnyHostShown)
    ns:On("SOCIAL_UPDATED", SyncEmbeddedIfAnyHostShown)
    ns:On("WATCHLIST_UPDATED", SyncEmbeddedIfAnyHostShown)
    ns:On("ADDON_MESSAGE_NOTIFY", SyncEmbeddedIfAnyHostShown)

    local tryAttachPending = false
    local function TryAttachAll()
        tryAttachPending = false
        if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
            LFGFrameTab:HideAllIntegrations()
            return
        end
        if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
            if ns.RunAfterCombat then
                ns:RunAfterCombat("lfg_try_attach_all", TryAttachAll, false)
            end
            return
        end
        LFGFrameTab:AttachHooks()
        LFGFrameTab:AttachSocialUI()
        LFGFrameTab:AttachCommunitiesUI()
        LFGFrameTab:AttachCharacterUI()
        LFGFrameTab:AttachChatButton()
        LFGFrameTab:AttachProfessionButton()
        if _G.LFGParentFrame and _G.LFGParentFrame.IsShown and _G.LFGParentFrame:IsShown() then
            LFGFrameTab:EnsureSideTab()
        end
        for _, socialHost in ipairs(LFGFrameTab:GetSocialCandidateHosts()) do
            if socialHost.IsShown and socialHost:IsShown() then
                LFGFrameTab:EnsureSocialSideTab(socialHost)
            end
        end
        for _, guildHost in ipairs(LFGFrameTab:GetGuildCandidateHosts()) do
            if guildHost.IsShown and guildHost:IsShown() then
                LFGFrameTab:EnsureGuildSideTab(guildHost)
            end
        end
        if _G.CharacterFrame and _G.CharacterFrame:IsShown() then
            LFGFrameTab:EnsureCharacterSideTab()
        end
    end
    local function QueueTryAttachAll()
        if tryAttachPending then return end
        tryAttachPending = true
        if C_Timer and C_Timer.After then
            C_Timer.After(0, TryAttachAll)
        else
            TryAttachAll()
        end
    end

    ns:On("SETTINGS_UPDATED", function()
        local curS = ns.db and ns.db.settings
        if curS and type(curS.shortcutPromptAnswered) == "table" and Theme and Theme.DismissNpcGuideSilently then
            for _, wk in ipairs({ "O", "I", "J", "C" }) do
                if curS.shortcutPromptAnswered[wk] == true then
                    Theme:DismissNpcGuideSilently("shortcut_prompt_" .. wk)
                end
            end
        end
        if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
            LFGFrameTab:HideAllIntegrations()
            return
        end
        QueueTryAttachAll()
        SyncEmbeddedIfAnyHostShown()
    end)

    ns.RegisterEvent(self, "PLAYER_GUILD_UPDATE", function(_, _, unit)
        local cleanUnit = (unit ~= nil and Safe and Safe.String) and Safe.String(unit) or nil
        if unit == nil or cleanUnit == "player" then
            QueueTryAttachAll()
            SyncEmbeddedIfAnyHostShown()
        end
    end)

    ns.RegisterEvent(self, "ADDON_LOADED", function(_, _, loadedName)
        if loadedName == "Blizzard_GroupFinder_VanillaStyle"
            or loadedName == "Blizzard_SocialUI"
            or loadedName == "Blizzard_FriendsFrame"
            or loadedName == "Blizzard_Communities"
            or loadedName == "Blizzard_GuildUI"
            or loadedName == "Blizzard_CharacterFrame"
            or loadedName == "Blizzard_UIPanels_Game"
            or loadedName == "Blizzard_WorldMap"
            or loadedName == "Blizzard_TradeSkillUI"
            or loadedName == "Blizzard_Professions"
            or loadedName == "Blizzard_CraftUI"
        then
            if not IsCombatLocked() then
                TryAttachAll()
            else
                QueueTryAttachAll()
            end
        end
    end)

    for _, profEv in ipairs({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do
        ns.RegisterEvent(self, profEv, function()
            if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                if LFGFrameTab.profQuickBtn then LFGFrameTab.profQuickBtn:Hide() end
                return
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, function() LFGFrameTab:AttachProfessionButton() end)
            else
                LFGFrameTab:AttachProfessionButton()
            end
        end)
    end

    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        local sh = LFGFrameTab.standaloneHost
        local lfgHost = _G.LFGParentFrame
        if LFGFrameTab.active and sh and sh._combatOverlay and sh:IsShown() and lfgHost and lfgHost.IsShown and lfgHost:IsShown() then
            LFGFrameTab:ShowSubPanel()
        end
        if ns.UI and ns.UI.SyncWorldMapHostCoexistence and (_G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown()) then
            ns.UI:SyncWorldMapHostCoexistence()
        end
    end)

    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        LFGFrameTab._hadOfficialActiveEntry = (C_LFGList and C_LFGList.HasActiveEntryInfo and Safe.Value(Safe.Call(C_LFGList.HasActiveEntryInfo))) == true
        LFGFrameTab:SyncAllEmbeddedTabStates()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, TryAttachAll)
        else
            TryAttachAll()
        end
    end)

    for _, fnName in ipairs({
        "LFGVanilla_ShowFrame", "LFGVanilla_ToggleFrame", "ToggleLFGParentFrame",
        "ToggleFriendsFrame", "ToggleCommunitiesFrame", "ToggleGuildFrame",
        "ToggleCharacter", "ToggleWorldMap",
    }) do
        if hooksecurefunc and type(_G[fnName]) == "function" then
            hooksecurefunc(fnName, QueueTryAttachAll)
        end
    end

    TryAttachAll()
end
