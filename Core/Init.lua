local ADDON_NAME, ns = ...

local L = ns.L
ns.name = ADDON_NAME
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "0.2.68"
if ns.version == "" or ns.version:find("^@") then ns.version = "0.2.68" end
ns.sessionStartedAt = ns.sessionStartedAt or time()
ns.RELEASE_REPO = "raphaelredes/SocialCentral-Releases"
ns.RELEASE_URL = "https://github.com/" .. ns.RELEASE_REPO .. "/releases/latest"

ns.modules = {}
ns.listeners = {}
SocialCentralModuleBridge = { ns = ns }

local lastPrintText = nil
local lastPrintAt = 0

function ns:Print(fmt, ...)
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() and not ns._allowPrintWhileDisabled then
        return
    end
    local text = select("#", ...) > 0 and fmt:format(...) or tostring(fmt)
    if text:sub(1, 2) ~= "  " then
        local now = (GetTime and GetTime()) or 0
        if lastPrintText == text and (now - lastPrintAt) < 3.0 then
            return
        end
        lastPrintText = text
        lastPrintAt = now
    end
    local scTabSep = (not ns.db or not ns.db.settings or ns.db.settings.separateScChatTab ~= false)
    if scTabSep then
        if ns.Chat and ns.Chat.RecordScChannelMessage then
            ns.Chat:RecordScChannelMessage(text)
        else
            ns._pendingScPrintLines = ns._pendingScPrintLines or {}
            if #ns._pendingScPrintLines < 40 then
                ns._pendingScPrintLines[#ns._pendingScPrintLines + 1] = { text = text, ts = time() }
            end
        end
    end
    local hideOfficialEcho = scTabSep
        and ns.Compat and ns.Compat.HasChosenChatUiMode and ns.Compat:HasChosenChatUiMode()
        and ns.Compat.IsAddonChatMode and ns.Compat:IsAddonChatMode()
    if (not hideOfficialEcho) and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff58a6ffSocialCentral|r: " .. text)
    end
end

-- Simple pub/sub so providers notify UI without tight coupling.
function ns:On(eventName, callback)
    if not ns.listeners[eventName] then ns.listeners[eventName] = {} end
    table.insert(ns.listeners[eventName], callback)
end

function ns:Emit(eventName, ...)
    local list = ns.listeners[eventName]
    if not list then return end
    for _, cb in ipairs(list) do
        local ok, err = pcall(cb, ...)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

-- Safe Blizzard event dispatcher: pcall on RegisterEvent prevents fatal errors
-- if a future patch removes or renames an optional event.
local eventFrame = CreateFrame("Frame")
ns._eventFrame = eventFrame
local eventHandlers = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = eventHandlers[event]
    if not list then return end
    for owner, fn in pairs(list) do
        local ok, err = pcall(fn, owner, event, ...)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end)

function ns.RegisterEvent(owner, event, fn)
    if not eventHandlers[event] then
        local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
        if not ok then return false end
        eventHandlers[event] = {}
    end
    eventHandlers[event][owner] = fn
    return true
end

function ns.UnregisterEvent(owner, event)
    local list = eventHandlers[event]
    if not list then return end
    list[owner] = nil
    if next(list) == nil then
        eventHandlers[event] = nil
        pcall(eventFrame.UnregisterEvent, eventFrame, event)
    end
end

local DEFAULTS = {
    settings = {
        addonEnabled = true,        -- master in-game enable/disable switch (false disables all SocialCentral UI & official-window hooks silently)
        theme = "blizzard",         -- "blizzard" (default) | "dark" (modern optional) | "native"
        themeChosen = false,        -- first-run visual design picker completed
        welcomeMenuShown = false,   -- first-load summarized feature activation menu completed
        language = "auto",          -- "auto" | "enUS" | "ptBR" | "esES"
        whoMode = "silent_ui",      -- "silent_ui" | "chat_filter"
        whoCooldown = 6,            -- seconds between /who hardware-event requests
        nearbyRetentionMin = 15,    -- minutes to keep passive nearby sightings
        sortBy = "status",          -- "status" | "name" | "recent"
        socialSortBy = "smart",     -- "smart" | "name" | "level" | "lastSeen"
        socialShowOffline = true,   -- show offline Character/BNet friends in Social directory
        watchlistShowOffline = true, -- show offline players in Watchlist directory
        watchlistIncludeGameFriends = true, -- passively include in-game WoW Character Friends & Favorites in Watchlist (zero /who)
        watchlistPresenceMode = "smart", -- "smart" (addon + gentle 2-pass offline-error verify) | "addon_only" | "off" (passive + manual /who)
        watchlistFalseProbeFixedV1 = false, -- one-time cleanup of stale single-pass probe/enrich flags
        watchlistFalseProbeFixedV2 = false, -- one-time cleanup of stale silent-timeout probe false-positives
        chatShowOffline = true,      -- show offline direct threads in Conversations directory
        compactListRows = false,     -- compact 1-line rows in Watchlist/Social/Nearby/Guild lists
        friendOnlineAlertMode = "all", -- "all" | "favorites" | "off"
        friendOnlineAlertToast = true,       -- show compact floating toast when friends come online
        friendOnlineAlertChat = false,       -- optional extra chat summary line on friend login
        friendOnlineAlertSound = true,       -- subtle audio chime when friend online toast fires
        friendOfflineAlertToast = true,      -- show compact floating toast when friends log off / disconnect
        friendOfflineAlertChat = false,      -- optional extra chat summary line on friend logoff
        friendAlertAllMigrated = false,      -- one-time default upgrade from v0.2.9 favorites-only mode
        hideBlizzardBNetToasts = false,      -- opt-in: hide Blizzard's native Battle.net friend/game toast popups (BNToastFrame)
        blizzardBNetToastPromptAnswered = false, -- one-time Chromie prompt when Blizzard's native Battle.net popup appears
        blizzardBNetToastSavedCVars = nil,   -- snapshot of user's original showToast* CVars restored when disabling suppression
        alerts = {
            chat = true,
            toast = true,
            sound = false,
        },
        minimap = {
            hide = false,
            angle = 215,
            anglesByRes = {},
            lock = false,
        },
        minimapLeftClickAction = "quick_reply", -- "quick_reply" (Left: Toggle Quick Reply, Shift+Left: Toggle Main Hub) | "smart" (Left: Main Hub, Shift+Left: Quick Reply) | "menu"
        minimapQuickReplyDefaultV1Migrated = false, -- one-time upgrade setting Quick Reply as default Minimap Left-Click action
        streamerMode = false,       -- opt-in privacy mode masking BattleTags/Real IDs & sensitive message previews
        chatModifierQuickActions = true, -- Alt+Click player names to Invite, Ctrl+Click for Social Card
        versionCheck = true,        -- passive DBM-style peer version check (rate-limited)
        clanSync = false,           -- opt-in for clan guild addon messages (status/events/signups/lfg)
        guildChatFinder = false,    -- opt-in passive /g LFM line detector (read-only, zero auto-reply)
        clanLfgAlertEnabled = true,  -- alert when a guild/allied/official peer looks for a dungeon/group
        clanLfgAlertDungeonsOnly = true, -- notify specifically for Dungeon / M+ group searches
        clanLfgAlertNearLevel = true, -- filter group alerts to ±5 levels around the player
        clanLfgAlertFilter = "",     -- optional comma-separated dungeon keywords
        clanLfgAlertSound = true,    -- sound chime when a Clan Dungeon LFG alert triggers
        clanEventAlertEnabled = false, -- opt-in alert when a guildmate posts a new Guild Event
        clanSignupAlertEnabled = true, -- alert event creator when guildmates sign up or decline
        clanEventReminders = true,   -- show 15m and 5m notifications before confirmed Guild/Calendar events
        autoStatusInstance = false, -- opt-in contextual activity tag out-of-combat
        chatSound = true,           -- master chime toggle for direct/room conversations
        chatSoundCooldown = 6,      -- minimum seconds between message notification sounds (default 6s, anti-spam floor >= 3s)
        chatSoundCooldownDefault6Migrated = false, -- one-time upgrade from initial 3s default to 6s default
        chatSoundWhispers = true,   -- chime on Character & Battle.net whispers
        chatSoundRooms = true,      -- chime on Addon Private Chat Room messages & invites
        chatSoundAlliance = true,   -- chime on Alliance chat addon messages
        chatSoundGuild = false,     -- Guild / Officer chat sound muted by default
        chatSoundGroup = false,     -- Party / Raid / Instance chat sound muted by default
        chatMirrorChannels = true,  -- mirror native WoW Guild/Party/Raid channels inside Conversations
        chatChannelUnread = false,  -- opt-in: allow mirrored WoW channels to increment unread badges
        chatMutedThreads = {},      -- per-conversation mute map [threadKey] = true
        chatMutedThreadRules = {},  -- optional expiry rules for timed/instance tab mutes [threadKey] = { untilTs | untilLeaveInstance }
        chatHistoryLimit = 200,     -- local lines kept per character conversation thread (0 to 500)
        guildChatHistorySave = true, -- persist Guild & Officer chat history locally across /reload and logins (toggleable)
        guildChatHistoryLimit = 200, -- saved Guild & Officer lines retained per channel (50 to 300, default 200)
        generalChatHistorySave = true, -- persist General, Private Rooms, Alliance & Mentions history across /reload and logins
        groupChatHistorySave = true, -- persist Party, Raid & Instance chat history across /reload and logins
        generalChatHistoryLimit = 150, -- saved lines per General, Room, Group, Alliance & Mentions thread (50 to 200, default 150)
        historyLimitsExpandedV2Migrated = true, -- legacy flag kept for backward compatibility
        volatileMemCapsV1Migrated = false, -- one-time hard memory cap & volatile retention migration
        addonDirectChat = true,     -- enable verified 1-on-1 SocialCentral direct chat & peer handshake
        loginPriorityPresenceCheck = true, -- prioritize checking online status of current character's most-interacted players on login
        chatDirectOfficialSend = true, -- send official /w, Battle.net, and guild/group replies in 1 click from Conversations (hardware-event only)
        chatGroupReconnectSync = true, -- auto-sync missed group chat messages after disconnect/reconnect (0ms idle CPU)
        mentionAlertsEnabled = true, -- Mentions & Custom Keyword Radar in chat
        mentionSound = true,        -- play subtle chime on mention/keyword match
        mentionNicknames = "",      -- comma-separated personal nicknames / alt names
        mentionKeywords = "",       -- comma-separated custom keywords to watch in chat
        mentionWatchGuild = true,   -- monitor Guild & Officer chat for mentions/keywords
        mentionWatchGroup = true,   -- monitor Party, Raid & Instance chat for mentions/keywords
        mentionWatchSayYell = true, -- monitor Say & Yell for mentions/keywords
        mentionWatchPublic = true,  -- monitor Public channels (Trade/General/World/LFG) for mentions/keywords
        accountIgnoreHideChat = true, -- hide official WoW chat messages from Account-Ignored players
        chatAntiSpamEnabled = false, -- opt-in public chat Anti-Spam Shield (RMT/gold-sellers/boost spam)
        chatAntiSpamBlockFlood = true, -- block repeated identical public messages by strangers within 45s
        chatAntiSpamKeywords = "",  -- optional comma-separated custom blocked words for Anti-Spam Shield
        chatClickableUrls = true,   -- make Discord & web URLs clickable to open the Copy Link dialog
        chatShareLocation = true,   -- allow 1-click sharing of current zone/coordinates in verified 1-on-1 Addon chat
        chatKeepArchivedMuted = true, -- keep archived conversations archived & quiet when new messages arrive
        chatTypingIndicator = true, -- show subtle 'Typing...' indicator in verified 1-on-1 SC chats & Private Rooms (throttled, disabled in combat)
        chatRichFormatting = true,  -- render *bold*, ~strike~, `code`, and ||spoiler|| formatting cleanly inside SocialCentral chat
        chatRoomShareHistoryOnJoin = true, -- share last few Private Room messages automatically when hosting a newcomer
        chatScheduledSound = true,  -- play subtle chime when a scheduled message or Personal Note reminder becomes due
        chatScheduledToast = true,  -- show popup toast alert when a Personal Note reminder or scheduled message becomes due
        embedOfficialChat = true,   -- master toggle for Official Chat (ChatFrame) enhancements & quick [SC] button
        chatUiMode = nil,           -- nil (prompt once) | "addon" (SocialCentral chat replaces Official Chat) | "official" (Official WoW Chat only)
        officialChatQuickButton = true, -- show standardized quick [SC] control button beside Official Chat
        officialChatShortcutButton = true, -- show SocialCentral shortcut & unread badge button beside Official Chat (mirrors Minimap button)
        chatButtonLock = false,     -- lock Official Chat SocialCentral shortcut button against dragging
        chatButtonCustomPos = nil,  -- legacy flat position (auto-migrated into chatButtonPositionsByRes)
        chatButtonPositionsByRes = {}, -- per-resolution saved positions for Official Chat SocialCentral button
        officialChatShortChannels = true, -- shorten verbose public channel labels in official chat
        officialChatSenderTags = true, -- append cached [Lv], [Main], [+]/[Avoid] tags in official chat
        officialChatEditHistory = true, -- preserve typed EditBox lines across reloads (never saves BattleTags)
        officialChatFastScroll = true, -- Shift+Wheel top/bottom & Ctrl+Wheel fast page scroll in official chat
        chatErrorOriginTags = true, -- append correlated [Origin: Addon] tags to leaked yellow system errors in Official Chat
        hideAddonChatErrors = false, -- suppress third-party addon yellow system errors in Official & General chat (still logged under Addons)
        separateAddonChatTab = false, -- separate other-addon notices & addon-triggered errors into a dedicated 'Addons' tab
        separateWorldChatTab = true, -- separate world logs (crafting, XP/skills, progress, system) into a dedicated 'World' tab
        worldTabFilter = "all",     -- active category filter inside the 'World' tab: "all" | "loot" | "craft" | "progress" | "system"
        separateLootChatTab = true, -- separate all loot pickups, rolls, guild loot, money & currency into an exclusive 'Loot' tab
        lootTabFilter = "all",      -- active category filter inside the 'Loot' tab: "all" | "pickups" | "rolls" | "money"
        separateScChatTab = true,   -- separate SocialCentral notices, alerts, and command output into an icon-only [SC] tab
        worldChatBubblesStyled = true, -- apply SocialCentral Chat rounded bubble design & palette to overhead world speech bubbles
        worldChatBubblesClassColors = true, -- softly tint overhead world speech bubbles by speaker class & channel accent
        monsterFleeBubble = true,   -- hide repetitive NPC flee-in-fear chat spam and show an urgent badge on enemy nameplates (V)
        monsterFleeFloatingText = true, -- also float rising 'Fleeing!' combat-text above fleeing enemies like damage numbers
        playerAfkBanner = true,     -- hide self 'You are now AFK / LDT' system chat notices and show a clear movable banner above your character
        embedLfgMirrorBar = true,   -- show bottom SocialCentral mirror bar on Group Finder (I) Official Tab 1
        embedMailPicker = true,     -- show Alts quick-picker & [SC] toggle inside Blizzard SendMailFrame
        embedProfessionWindow = true, -- passively catalog learned recipes & show [SC] toggle on official Profession windows
        tooltipRecipeAlts = true,   -- show Craftable by Alt / Recipe known / Guild crafter inside item tooltips
        guildRecipeReply = true,    -- answer on-demand CRQ recipe queries from guildmates when Clan Sync is on
        addonMsgToast = false,      -- opt-in floating toast pill for text addon messages (Minimap Previews handle chats cleanly without duplicating)
        toastDuration = 6,          -- seconds each notification toast stays visible before disappearing (default 6s)
        toastTutorialShown = false, -- one-time account-wide tutorial shown when first notification toast appears
        tutorialDismissAll = false, -- disable automatic first-time Chromie prompts across all areas (manual [?] still works)
        guideAskTipDismissed = false, -- allow user to opt out of Encyclopedia open spotlight on future visits
        lootRollPromptAnswered = false, -- whether player answered first-roll activation prompt
        lootRollHelperEnabled = false, -- show SocialCentral Group Loot Roll mini-window with live picks & gear comparison
        lootRollHideOfficial = true, -- hide Blizzard's default GroupLootFrame bars when SocialCentral's roll window is active
        lootRollWinnerBanner = false, -- retired top-of-screen winner banner (winners appear on roll card, notification popup & local chat)
        lootRollWinnerSound = true, -- play subtle celebratory chime when a group loot roll winner is announced
        lootRollWinnerToast = true, -- show epic celebration splash at top of screen when you win a group drop
        lootRollWinnerChatAnnounce = true, -- print local clickable winner summary to main chat when a group drop is won
        lootRollResultsButtonMode = "when_enabled", -- "when_enabled" | "always" | "hidden" fixed floating Roll Results button
        lootRollResultsButtonLock = false, -- lock fixed floating Roll Results button position against accidental drag
        lootRollCardLock = false, -- lock active Group Loot Roll card position against accidental drag
        lootRollDisplayMode = "tabbed", -- "tabbed" | "stacked" active Group Loot Roll layout
        lootRollAutoHideWithQuickBar = false, -- hide standalone floating dice button when Quick Access Bar already shows Roll Results
        lootRollShowTooltipsCompare = true, -- automatically attach equipped comparison tooltips when hovering roll items
        lootRollTrackChatRolls = true, -- track group/raid /roll (1-100) rounds inside the Roll Results window
        lootTrackerPromptAnswered = false, -- one-time Chromie prompt introducing Group Loot & Key Item Tracker
        lootTrackerEnabled = false, -- opt-in: track who picked up each drop, quest piece, chest item & dungeon key in group
        lootTrackerFixedHud = true, -- keep compact Group Loot Tracker window fixed on screen in groups & dungeons (never closes on ESC)
        lootTrackerCompactMode = true, -- start Group Loot Tracker in compact mini-HUD mode (expandable to full list anytime)
        lootTrackerCollapsed = false, -- shade Group Loot Tracker into a minimal header bar showing title and drop count
        lootTrackerAlertSplitToast = true, -- alert via compact toast when split combinable pieces drop for different players
        lootTrackerAutoOpenOnSplit = false, -- automatically open Group Loot Tracker window when a split conflict occurs
        lootTrackerImportantOnlyDefault = true, -- default filter to Quest Pieces, Keys, Split Sets & Uncommon+ drops
        lootTrackerWindowLock = false, -- lock movable Group Loot Tracker window against accidental drags
        toastBelowChatMigrated = false, -- one-time migration placing default toast position directly below ChatFrame1
        addonMsgChatEcho = true,    -- echo clickable [SC] summary line to Blizzard chat windows for incoming addon messages
        addonMsgChatEchoSent = true, -- echo sent [SC] addon messages into Blizzard chat windows immediately
        addonChatFrames = { [1] = true }, -- [chatFrameIndex 1..10] Blizzard chat tabs showing [SC] addon chat (1 = General)
        addonMsgTaskbarFlash = true, -- pulse game taskbar icon on incoming addon messages
        addonMsgMinimapBadge = true, -- display compact unread counter badge on Minimap button
        minimapBadgeStyle = "fusion", -- "fusion" (multi-color circle under SC icon + hover split) | "separate" (orbital numbers around SC icon)
        addonMsgTabBadges = true,   -- display compact unread badges on Social (O) & Guild (J) side-tabs
        msgPreviewEnabled = true,       -- show compact animated message preview capsule beside Minimap or Official Chat
        msgPreviewAnchor = "minimap",   -- "minimap" (beside Minimap) | "chat_side" (beside Official Chat) | "chat_top" (above Official Chat)
        msgPreviewPromptAnswered = true, -- never hijack first whisper with a blocking setup dialog (setup still available manually)
        msgPreviewWhispers = true,      -- show minimap previews for Character Whispers & Direct Addon chat
        msgPreviewBNet = true,          -- show minimap previews for Battle.net friends messages
        msgPreviewGroup = false,        -- show minimap previews for Party / Raid / Instance messages
        msgPreviewGuild = false,        -- show minimap previews for Guild / Officer messages
        msgPreviewRooms = true,         -- show minimap previews for SocialCentral Private Rooms & Alliance chat
        msgPreviewSilenceDungeons = true, -- auto-hide minimap previews inside Dungeons / Scenarios
        msgPreviewSilenceRaids = true,  -- auto-hide minimap previews inside Raids
        msgPreviewSilencePvP = true,    -- auto-hide minimap previews inside Battlegrounds & Arenas
        msgPreviewSilenceCombat = true, -- retract & hold message previews and popups while actively in combat
        msgPreviewDuration = 6,         -- seconds to display preview before retracting back into SC icon (default 6s)
        quickReplyEnabled = true,       -- clicking Minimap icon with pending message notifications opens compact Quick Reply popup
        quickReplyDockToChat = true,    -- snap Quick Reply directly over Blizzard ChatFrame1 matching its exact size & position
        quickReplyPreSnapLayout = nil,  -- saved pre-snap Quick Reply position & size so 'Snap back to Official Chat' can toggle/revert back cleanly
        quickReplyLocked = false,       -- lock Quick Reply window position against accidental drags (user-toggleable via header padlock or Settings)
        quickReplyLockMode = nil,       -- "unlocked" | "pos_locked" (lock move, allow resize) | "full_locked"
        chatQuickRepliesByContext = {}, -- per-context quick replies (local, defense, party, raid, guild)
        quickReplyHotkeys = {},         -- user-configured keyboard shortcuts to send a quick phrase to a chosen chat
        abilityChatMacros = {},         -- user-configured spell+chat macros (1-click drag to action bar, combat-safe)
        quickReplyEnterOpen = true,     -- press ENTER when pending notifications/drafts exist to open Quick Reply over Blizzard chat
        quickReplyAutoClose = false,    -- stay always visible by default; opt-in auto-close on inactivity while preserving typed draft
        quickReplyAutoCloseDelay = 10,  -- seconds before Quick Reply auto-closes when auto-close is enabled (default 10s)
        quickReplyIdleFade = true,      -- fade Official WoW chat background to transparent after inactivity while staying visible
        quickReplyFadeDelay = 5,        -- seconds of inactivity before Official WoW chat becomes transparent (0 = always transparent, default 5s)
        quickReplyActiveAlpha = 35,     -- 0..100 background & frame opacity (%) when Official WoW SC Chat is active (default 35% translucent WoW scrim)
        quickReplyInactiveAlpha = -1,   -- -1 = match Blizzard Official Chat opacity (~16%-25%), or 0..100 custom opacity (%) when idle
        quickReplyModernIdleFade = true, -- fade Inline Modern & Speech Bubbles smoothly over time after inactivity while staying visible
        quickReplyModernFadeDelay = 15, -- seconds of inactivity before Inline Modern & Speech Bubbles fade to idle opacity (default 15s)
        quickReplyModernActiveAlpha = 100, -- 0..100 uniform opacity (%) when Inline Modern / Speech Bubbles is active (default 100% clear visibility)
        quickReplyModernInactiveAlpha = 50, -- 0..100 uniform idle opacity (%) for Inline Modern / Speech Bubbles after fade delay (default 50%)
        quickReplyFade15Migrated = false, -- one-time upgrade tightening default idle fade from 30s to 15s
        quickReplyFadeInCombat = false, -- opt-in: hide Quick Reply and pass clicks through during combat (off by default)
        quickReplyAlwaysShowV1Migrated = false, -- one-time upgrade enabling always-open Quick Reply + 15s idle transparency
        quickReplyDungeonAutoMode = true, -- auto-open persistent Quick Reply (over Official Chat or dragged spot) in Dungeons & Raids
        quickReplySlashOpen = true, -- auto-open/switch Quick Reply when typing /p, /g, /o, /ra, /i, /al, /r, /w (+ Space)
        quickReplyCtrlWCloseTab = true, -- close active unpinned Quick Reply tab with Ctrl+W when CTRL-W has no external keybind
        quickReplyShowPingsBar = false, -- minimalist default: hide bottom 1-click Quick Replies strip (1-click '...' icon inside input stays active)
        chatVisualStyle = "official",   -- "official" (Blizzard Official inline minimalist) | "compact" (Inline Modern) | "bubbles" (Classic Speech Bubbles)
        chatDesignRememberChoice = false, -- remember chosen SC Chat design and skip asking again when switching back from Official Chat
        chatOfficialMinimalV1Migrated = false, -- one-time upgrade introducing the Official WoW minimalist chat design
        chatOfficialTranslucentV2Migrated = false, -- legacy migration flag preserved for saved-profile compatibility
        chatTransparencyDefaultsV3Migrated = false, -- legacy migration flag preserved for saved-profile compatibility
        chatTransparencySplitV4Migrated = false, -- one-time upgrade keeping Official WoW glass transparency (35%/Blizzard/5s) while giving Modern/Bubbles 100%/50%/15s defaults
        uiFontSize = 0,                 -- SocialCentral window text size (0 = Auto sync with Official Chat; 11..22 = explicit pt)
        quickReplyFontSize = 0,         -- chat viewport font size override (0 = inherit ChatFontNormal default; 11..16 = explicit pt)
        chatHubFontSize = 0,            -- Conversations hub chat viewport font size override (0 = inherit ChatFontNormal; 11..16 = explicit pt)
        quickReplyTutorialShown = false, -- one-time account-wide Quick Reply walkthrough tutorial shown on first view
        officialHideGroup = false,      -- opt-in: hide Party/Raid/Instance chat in Blizzard Official Chat while keeping in SocialCentral
        officialHideGuild = false,      -- opt-in: hide Guild/Officer chat in Blizzard Official Chat while keeping in SocialCentral
        officialHideWhispers = false,   -- opt-in: hide Whispers & Battle.net in Blizzard Official Chat while keeping in SocialCentral
        quickReplyNotifyWhisper = true, -- include Whispers & SocialCentral Direct Chat in Quick Reply notifications
        quickReplyNotifyBNet = true,    -- include Battle.net messages in Quick Reply notifications
        quickReplyNotifyParty = true,   -- include Party / Instance chat in Quick Reply notifications
        quickReplyNotifyRaid = true,    -- include Raid chat in Quick Reply & orange Raid Minimap notifications
        quickReplyNotifyRaidMigrated = false, -- one-time upgrade enabling Raid Minimap & Quick Reply notifications
        quickReplyNotifyGuild = false,  -- include Guild / Officer chat in Quick Reply notifications
        quickReplyNotifySay = false,    -- opt-in: include Say & Yell in Quick Reply unread notifications / Enter shortcut
        quickReplyRecordSay = true,     -- record nearby Say & Yell session logs in Quick Reply tabs & Quick History
        generalCleanDefaultV1 = false, -- one-time upgrade setting General to clean player chat (Say/Yell + Public channels)
        generalFeedFilters = {          -- per-category display/capture toggles for General (ch:general) right-click menu
            loot = false,
            achievement = false,
            monster = false,
            system = false,
            otherAddons = false,
            addonErrors = false,
            public = true,
            sayYell = true,
        },
        slashHelpWindowEnabled = true, -- open Commands & Addons Guide window on /ajuda (/help) instead of chat spam
        otherAddonChatPromptAnswered = false, -- one-time Chromie prompt when another addon posts an info notice in SC Chat
        worldBubblesPromptAnswered = false, -- one-time Chromie customization for styled overhead speech bubbles
        flightTimesPromptAnswered = false, -- one-time Chromie customization for Flight Map & Timer Bar
        mailPickerPromptAnswered = false, -- one-time Chromie customization for Mailbox Alts picker
        professionEmbedPromptAnswered = false, -- one-time Chromie customization for Professions [SC] & recipe tooltips
        dungeonChatAutoPromptAnswered = false, -- one-time Chromie customization for SC Chat auto-open & combat visibility in dungeons/raids
        quickReplyFadePromptAnswered = false, -- one-time Chromie customization for SC Chat idle transparency vs always-opaque vs auto-close
        antiSpamPromptAnswered = false, -- one-time Chromie prompt when first public spam/RMT/flood line is spotted
        mentionsPromptAnswered = false, -- one-time Chromie customization when first mention/keyword matches
        errorOriginPromptAnswered = false, -- one-time Chromie customization when [Origin: Addon] decorates a chat error
        guildSyncPromptAnswered = false, -- one-time Chromie prompt inside Guild tab to enable opt-in Guild Sync & LFG alerts
        socialMemoryPromptAnswered = false, -- one-time Chromie customization when first Trade or Duel is recorded
        earlyLeaverPromptAnswered = false, -- one-time Chromie customization when first early dungeon/raid leaver alert triggers
        msgPreviewMaxVisible = 3,       -- max simultaneous minimap preview rows (1..3); extras wait in FIFO queue
        msgPreviewDefault6Migrated = false, -- one-time upgrade from initial 5s default to 6s default
        spotterEnabled = true,      -- lightweight event-driven radar (0ms idle CPU)
        spotterNotifyEnemy = true,  -- chat + banner notification when Enemy Clan player appears
        spotterNotifyAlly = true,   -- chat + banner notification when Ally Clan player appears
        spotterNotifySameClan = false, -- default off to keep screen uncluttered (user can opt back in)
        spotterNotifyWatchlist = true, -- directional radar notification when a Watchlist player appears nearby
        spotterNotifyFriends = true,   -- directional radar notification when a Friend appears nearby
        spotterNotifyBlocked = true,   -- alert when a Blocked/Ignore or Avoid-flagged player appears nearby
        spotterIgnoreGroup = true,     -- ignore current party/raid members from automatic radar popups
        spotterSound = true,        -- subtle chime when an Enemy/Ally/Watchlist player appears
        spotterAutoShowHUD = true,  -- auto-open floating HUD pill on flagged sighting (out of combat)
        spotterFadeDelay = 5,       -- seconds without HUD interaction before Target Radar turns semi-transparent (default 5s)
        spotterToastDuration = 10,  -- seconds each Target Radar target toast stays visible before auto-dismissing (default 10s)
        spotterReAlertCooldownMin = 5, -- minutes before re-showing/re-alerting a target after closing Target Radar HUD (1..30)
        spotterPromptAnswered = true, -- keep HUD clutter-free without unsolicited confirmation popups
        spotterLockHUD = false,     -- lock target HUD position against accidental dragging
        spotterPvpDetectEnabled = true,   -- auto-detect opposite-faction players in PvP / RP-PvP open-world zones (100% volatile)
        spotterPvpHideInSanctuary = true, -- auto-suppress PvP detection inside Sanctuary zones
        spotterPvpEnemySound = false,     -- keep common opposite-faction enemies silent by default
        spotterPvpKosSound = true,        -- play alert chime for manual Priority (KoS) & High-Risk enemies
        utilityAlertsEnabled = true,       -- compact Radar-style pill for crafting CDs, leftover quest items & expiring buffs
        utilityCraftAlertsEnabled = true,  -- alert when profession or item crafting cooldowns are ready
        utilityCraftScope = "pool",        -- "pool" | "char" | "all"
        utilityCraftEarlyWarnMin = 0,      -- minutes before craft cooldown finishes to alert (0 = ready only)
        utilityQuestItemAlertsEnabled = true, -- alert out of combat about items from completed/abandoned quests
        utilityQuestStarterAlertsEnabled = true, -- alert out of combat about bag items that start an unaccepted quest
        utilityBagQuestHintsEnabled = true, -- master toggle for direct non-Chromie bag markers on quest starters & leftover items
        utilityBagQuestHintsShowInPill = false, -- optional mirror to also list quest items inside the floating Utility Alerts pill
        utilityBuffAlertsEnabled = true,   -- alert before tracked personal buffs (e.g. Cozy Sleeping Bag) expire
        utilityWellFedAlertsEnabled = true, -- alert before Well Fed (+5% XP) expires
        utilityWeaponEnchantAlertsEnabled = true, -- alert before temporary weapon enchants expire
        utilityElixirAlertsEnabled = true, -- glow elixirs/flasks at <= 2m on BuffFrame & highlight expired elixirs on action bars for 5m
        utilityBuffGlowEnabled = true,     -- show eye-catching pulsing glow directly on expiring buff/weapon-enchant icons
        utilityBuffShowInPill = false,     -- optional mirror to also list expiring buffs/weapon enchants inside the Utility Alerts pill
        utilityDurabilityAlertsEnabled = true, -- alert when equipped gear durability is low (<= 25% / <= 10%)
        utilityDurabilityGlowEnabled = true,   -- direct glow + arrow alert on Durability/Character button
        utilityDurabilityShowInPill = false,   -- optional mirror of low-durability warning inside the Utility Alerts pill
        utilityBagSpaceAlertsEnabled = true, -- alert when normal bags are almost full (<= 2 free slots)
        utilityBagSpaceGlowEnabled = true,   -- direct glow + arrow alert on the main Backpack button
        utilityBagSpaceShowInPill = false,   -- optional mirror of bag-space / junk discard alert inside the Utility Alerts pill
        utilityBagSpaceShowJunk = true,    -- highlight cheapest gray junk item to discard when bags are full/low
        utilityTalentGlowEnabled = true,   -- subtle golden glow + arrow alert on Talents button when points are unspent
        utilityTrackingGlowEnabled = true, -- subtle amber glow + arrow alert on minimap Tracking button when a favorite is off
        utilityCraftBagGlowEnabled = true, -- emerald-gold glow on ready cooldown items inside open bags
        utilityTargetThreatEnabled = true, -- centered color-coded aggro % badge inside enemy TargetFrame health bar
        utilityBuffWarnMin = 5,            -- minutes before buff expires to alert (default 5m)
        utilityBuffAlertBoxDurationSec = 10, -- seconds before expiring-buff arrow/[X] callout box auto-hides (0 = stay visible; glow continues)
        utilityAlertsSound = true,         -- subtle chime on new utility alert (under anti-spam cooldown)
        utilityAlertsLockHUD = false,      -- lock utility alerts pill position
        utilityAlertsHideInCombat = true,  -- hide utility alerts pill completely during combat, restore after
        utilityAlertsFadeDelay = 5,        -- seconds idle before utility alerts pill turns semi-transparent
        spotterNameplateArrow = true, -- show animated red arrow above focused/selected target nameplate when visible
        spotterNameplateBadges = true, -- show lightweight stance tags above visible tracked player nameplates
        spotterNameplateTargetHighlight = true, -- highlight selected target overhead name & info cleanly above nameplate
        altsWorldScope = "pool", -- "pool" | "all" | "world:<PvP|PvE|RP-PvE|RP-PvP|RP>" | "pool:<realmPool>"
        spotterPlateTutorialShown = false, -- show one-time nameplate tutorial (Shift+V / V) on first radar sighting
        spotterRadarTutorialShown = false, -- show one-time target radar proximity tutorial on first radar tracking
        spotterV2Migrated = false,  -- one-time migration from legacy deactivated spotter defaults
        gatherHighlightEnabled = false, -- opt-in: highlight nearby herbs, ore veins, fish & treasures via official Soft-Target + plate sparkles
        gatherHighlightEnhanceRange = true, -- use official Soft-Target interact icons/cone & restore original CVars on disable
        gatherHighlightOutline = true, -- enable official outline highlight on nearby objects when gather highlight is on
        gatherHighlightNameplateGlow = true, -- show animated high-contrast sparkle halo & label over targeted collectible node
        gatherHighlightFloatBeacon = true, -- show non-blocking top indicator capsule when a collectible is detected in front
        gatherHighlightQuickButton = true, -- show compact movable toggle button to switch Collectibles Highlight ON/OFF in 1 click
        gatherHighlightQuickButtonLock = false, -- lock position of the floating Collectibles Highlight button
        quickBarEnabled = true, -- show customizable floating Quick Access Bar (5-10 buttons, Horizontal/Vertical)
        quickBarOrientation = "horizontal", -- "horizontal" | "vertical"
        quickBarLocked = false, -- lock Quick Access Bar position
        quickBarButtons = { "hub", "quick_reply", "gather_sparkles", "radar", "loot_rolls", "dnd", "settings" },
        gatherHighlightSound = false, -- optional subtle chime when spotting a collectible node
        gatherHighlightPromptAnswered = false, -- true once user answered the Minimap tracking prompt or toggled manually
        gatherHighlightTutorialShown = false, -- one-time Chromie explanation of Collectibles Highlight & native Interact Key
        gatherInteractTipExplained = false, -- one-time Chromie bubble triggered when Blizzard's yellow Interact Key tip appears
        gatherHighlightSavedCVars = nil, -- snapshot of original user CVars restored automatically when feature is turned off
        keepTrackingEnabled = true,    -- Keep Tracking: maintain chosen spell minimap tracking automatically
        keepTrackingAutoMode = true,   -- true: auto-reapply tracking | false: show 1-click button
        keepTrackingAnnounce = true,   -- print chat notice when Keep Tracking re-applies a tracking spell
        keepTrackingButtonLock = false, -- lock movable Keep Tracking 1-click button position
        embedSocialWindow = true,   -- integrate SocialCentral side-tab inside Social / Friends (O)
        embedLfgWindow = true,      -- integrate Clans & Allies LFG tab inside Group Finder (I)
        embedGuildWindow = true,    -- integrate Guild Hub & Diplomacy side-tab inside Communities / Guild (J)
        embedCharacterWindow = true, -- integrate My Alts side-tab inside Character window (C)
        shortcutAutoOpenAddon = {
            O = false, -- Social / Friends (O)
            I = false, -- Group Finder (I)
            J = false, -- Guild / Communities (J)
            C = false, -- Character / My Alts (C)
        },
        shortcutPromptAnswered = {
            O = false,
            I = false,
            J = false,
            C = false,
        },
        hideGuildFeaturesWhenNoGuild = true, -- automatically hide guild tabs/options when current character has no guild
        moduleMainWindowEnabled = true, -- master toggle for standalone Main Window (/sc hub, Minimap)
        moduleWatchlistEnabled = true, -- master toggle for Watchlist module
        moduleNearbyEnabled = true,    -- master toggle for Friendly Nearby passive module
        moduleChatEnabled = true,      -- master toggle for Conversations & Addon Chat module
        moduleGroupEnabled = true,     -- master toggle for Group & Recent Companions module
        doNotDisturb = false,          -- non-destructive master pause for all popups & alert chimes
        autoSilenceInInstances = false, -- automatically pause social popups/chimes inside dungeons, raids & BGs
        focusAllowFavorites = true,    -- allow Favorite (★) players through Focus Mode & Do Not Disturb
        syncGameDnd = true,            -- automatically treat WoW /dnd (Busy) status as Focus Mode
        dndUntil = 0,                  -- epoch timestamp when timed Do Not Disturb auto-clears (0 = no timer)
        dndUntilLeaveInstance = false, -- auto-clear Do Not Disturb upon leaving the current instance
        dndUntilLeaveGroup = false,    -- auto-clear Do Not Disturb upon leaving the current party/raid group
        focusUpgradeV1Migrated = false, -- one-time upgrade to single-surface notifications & combat hold defaults
        spotterScoutAlert = true,   -- notify on shared Scout sighting alerts from guildmates
        flightMapTimesEnabled = true, -- show estimated & recorded durations in Flight Map tooltip
        flightTimerBarEnabled = true, -- show live flight arrival countdown bar at the top of the screen
        tooltipItemAlts = true,     -- show alt bag/bank/equipped item counts inside item tooltips
        tooltipPlayerNotes = true,  -- show Social Card notes, red flags & companion context inside player tooltips
        globalChatLfgScan = true,   -- passively index dungeon/raid LFG posts from public chat channels
        lfgAutoApplyDraft = true,   -- pre-fill your Level, Class & Role when whispering LFG posts
        lfgAntiSpam = true,         -- filter WTS/GDKP/boost spam from public LFG channels
        lfgHideAvoidEnemy = false,  -- hide LFG posts from Avoid-flagged or Enemy Guild leaders
        lfgBulletinMode = true,     -- group LFG browse results under collapsible canonical Dungeon/Raid headers
        lfgSideDrawerOpen = false,  -- keep Browse clean & minimalist; Filter Center opens on demand via Filters »
        lfgAutoOpenOnList = true,   -- automatically switch to SocialCentral Group Finder right after creating/updating an Official LFG listing
        lfgSplitGroupsAndPlayers = true, -- organize browse rows into collapsible Groups (LFM) and Players Looking (LFG) sections
        lfgHideSavedLockouts = false, -- hide dungeons/raids where the active character is already saved
        lfgHideFullGroups = true,   -- hide groups that are already 5/5 or have 0 open slots for your filtered role
        lfgWatchersEnabled = true,  -- print clickable Official Chat alerts when watched dungeons/keywords appear
        lfgApplicantToasts = true,  -- show 1-click Invite toasts when players whisper in response to your active LFG listing
        lfgWatchedActivities = {},  -- [canonicalKey] = displayLabel for active Dungeon/Raid Watchers
        lfgWhisperTemplate = "",    -- optional custom LFG apply whisper template ({level}, {class}, {role}, {spec}, {ilvl}, {activity}, {activity_en})
        lfgInviteAutoWhisper = true, -- automatically whisper solo LFG players when clicking Invite (+)
        lfgInviteWhisperTemplate = "Hi! Inviting you to our {activity_en} group!", -- customizable invite whisper template ({activity_en}, {activity})
        lfgShowClassIconsOnRows = true, -- show up to 5 member class icons inline on LFG group rows
        lfgBrowseCategory = "ALL",  -- last chosen Browse category ("ALL" | "DUNGEONS" | "RAIDS" | "QUESTS" | "PVP" | "CUSTOM")
        lfgBrowseSource = "ALL",    -- last chosen Browse source filter
        lfgBrowseRole = "ALL",      -- last chosen Browse role filter ("ALL" by default; Tri-State Filter Center manages roles)
        lfgBrowseSuitableLevel = true, -- filter activities & groups to character level by default
        lfgBrowseSelectedActivities = {}, -- [catId] = { [actKey] = true } persisted checked activities
        officialLfgSyncMode = "GUILD_ALLIES", -- "GUILD_ALLIES" | "GUILD_ONLY" | "OFF"
        groupAvoidAlert = true,     -- warn in chat and toast if an Avoided player enters your party or raid
        groupLeaverAlert = true,    -- warn with 1-click Avoid if someone leaves an active dungeon/raid before final or all bosses die
        groupAutoAvoidLeaver = false, -- opt-in: automatically flag verified mid-run leavers on your Avoid list
        dungeonRunLogEnabled = true, -- passively record started dungeon/raid groups, teammates & run duration (zero CLEU)
        dungeonLogPromptShown = false, -- one-time account-wide reminder after finishing the first dungeon or raid
        clanAutoCloseFullLfg = true, -- auto-close own Guild Dungeon LFM when party reaches 5 members
        clanRosterHistoryLimit = 60, -- max guild roster join/leave/rank entries retained (25..200)
        socialGroupByFolder = true,  -- organize O -> Social into collapsible colored folder sections
        socialCollapsedSections = {}, -- persisted [tabId] = { [sectionKey] = bool } collapse state (section keys only, zero personal data)
        socialOfficialPopupAlerts = true, -- show warning banner on official Invite, Trade & Duel popups from Ignored/Avoid players
        clanOfficialGreenWall = true, -- mirror Alliance Guild chat into Blizzard Official Chat (ChatFrame1)
        groupReadyCheckAudit = true,  -- show missing Raid/Dungeon buff audit alert on Blizzard Ready Check
        groupRaidGridScale = "normal", -- "compact" | "normal" | "large" inside Group tab G1-G8 raid grid
        groupRaidGridShowAll = false, -- always show all 8 subgroup boxes (G1-G8) in Group tab raid grid
        partyFrameScale = 1.0,        -- safe out-of-combat proportional scale (0.70..2.00) for official Party frames (1.0 = untouched)
        raidFrameScale = 1.0,         -- safe out-of-combat proportional scale (0.70..2.00) for official Raid frames (1.0 = untouched)
        groupFrameHoverSizer = true,  -- minimalist - / + hover pill above Party/Raid frames & solo preview (out of combat)
        autoCollapseQuestTracker = true, -- auto-collapse Blizzard Quest Tracker inside dungeons/raids (restores on exit)
        quickBarIdleFade = true,      -- smoothly fade Quick Access Bar when idle (1.0 on hover/drag/menu)
        skillComboIdleFade = true,    -- smoothly fade Skill Combo Bar out of combat (1.0 in combat/hover)
        lootTrackerIdleFade = true,   -- smoothly fade Who Has What mini-window when idle in compact/collapsed mode
        socialMemoryEnabled = true,   -- passively remember shared dungeons, trades, duels & first-met milestones per player
        tradeHistoryEnabled = true,   -- automatically log completed player-to-player trades (items, enchants & gold)
        tooltipSocialHistory = true,  -- show 1-line shared history summary in player hover tooltips
        skillComboEnabled = true,     -- multi-ability (2 to 8) smart combiner & WoW Forever class combo assistant
        skillComboDragDropEnabled = true, -- hold modifier key + drag ability over another ability on bars to combine
        skillComboModifier = "ALT",   -- "ALT" | "CTRL" | "ALT_SHIFT" | "CTRL_ALT"
        skillComboAutoSuggest = true, -- Chromie proactively suggests researched WoW Forever combos as new spells are trained
        skillComboBarEnabled = true,  -- show movable floating Skill Combo Bar with dual icons & cooldowns
        skillComboBarOrientation = "horizontal", -- "horizontal" | "vertical"
        skillComboBarLocked = false,  -- lock Skill Combo Bar position against accidental drags
        skillComboShowActionBarBadges = true, -- show passive corner badge on official action slots linked to a Combo
        skillComboIntroAck = false,   -- one-time Skill Combo Chromie intro flag
        talentGuideEnabled = true,    -- Chromie Talent Guide & non-invasive highlights inside official Talents window
        talentGuideAutoLevel10 = true, -- automatically greet with Chromie at level 10 when unlocking talents
        talentGuideShowGlow = true,   -- highlight recommended next talent inside Blizzard's official Talents window
        talentGuideIntroAck = false,  -- one-time Talent Guide intro flag
    },
    window = {
        point = nil,
        width = 790,
        height = 520,
    },
    windowPositions = {},            -- legacy fallback [windowKey] = { dx, dy }
    utilityAlerts = { dismissedCraft = {}, ignoredQuestItems = {} }, -- utility pill dedup & whitelisted quest items
    windowPositionsByRes = {},       -- [resKey] = { [windowKey] = { anchor, dx, dy, width, height } } per-resolution saved positions & sizes
    accountTutorials = {},           -- [tutorialKey] = true account-wide one-time tutorial completion flags (never repeated on alts)
    accountIgnores = {},             -- [lookupKey] = { name, reason, note, addedAt, expiresAt, hideChat } unlimited account-wide ignores (zero BattleTag/Real ID)
    watchlist = {},                -- [scopeKey] = { [id] = entry }
    pvpKoS = {},                   -- [scopeKey] = { [lookupKey] = { n, c, l, z, t, note } } capped at 60 per world+faction (zero BattleTag/Real ID)
    watchlistExcluded = {},        -- [scopeKey] = { [lookupKey] = true } per-character opt-out from passive Friend/Favorite Watchlist sync
    alts = {},                     -- [charKey] = snapshot
    itemCatalog = {},              -- [itemID] = "name\ticon\tquality\tclassID\tsubClassID" shared across all alts
    flightTimes = {},              -- [srcNodeID][dstNodeID] = recorded base flight seconds (account-wide, zero personal data)
    recipeCatalog = {},            -- [recipeKey] = "name\tprofCode\tprofDisplay\titemID\tspellID\tquality\ticon\treagents" shared across alts
    guildRecipes = {},             -- [guildScopeKey] = bounded observed guildmate recipe matches (character names only)
    clan = {},                     -- [guildScopeKey] = { myTag, myNote, myProf1, myProf2, myCraftNote, peers, events }
    socialMeta = {},               -- [scopeKey] = { [lookupKey] = { folder, mainName, note, flag, favorite } }
    friendPresence = {},           -- [scopeKey] = { [lookupKey] = { lastSeen, lastArea, lastClass, lastLevel, favorite } } (strictly zero BattleTag/Real ID)
    mySocialProfile = {
        enabled = false,
        role = "DPS",
        availability = "OPEN",
        langs = "PT/EN",
        hours = "",
        bio = "",
    },
    socialProfiles = {},           -- [scopeKey] = { [lookupKey] = { role, availability, langs, hours, bio, updatedAt } }
    recentCompanions = {},         -- [scopeKey] = { [lookupKey] = { name, classFile, level, zone, role, lastSeen } }
    socialMemory = {},             -- [scopeKey] = { [lookupKey] = { k, n, c, fAt, fZ, fKind, lAt, lZ, lSum, runs, trades, duels, duelsW, duelsL, events } }
    socialMemorySeededScopes = {}, -- [scopeKey] = true one-time dungeonHistory backfill flag per scope
    tradeHistory = {},             -- [scopeKey] = { [i] = { id, ts, z, p, pk, pc, me, mc, mg, mr, g, r } }
    locationShareAllow = {},       -- [scopeKey] = { [lookupKey] = true } permanently approved live map-tracking peers (char keys only, zero BattleTag/Real ID)
    chatHistory = {},              -- [scopeKey] = { [threadKey] = { ... } }
    chatEditHistory = {},          -- bounded persistent official EditBox typed lines (never stores BattleTags/Real IDs)
    chatRooms = {},                -- [scopeKey] = { [roomId] = { id, name, owner, scope, members } }
    chatFolders = {},              -- [scopeKey] = { [i] = { id, name, threads, kinds } }
    chatScheduled = {},            -- [scopeKey] = { [i] = { id, threadKey, text, dueAt, triggerType, repeatRule, ... } } (never stores BattleTags/Real IDs)
    mailOutbox = {},               -- [scopeKey] = { [i] = { id, targetDisplay, targetLookupKey, threadKey, subject, body, createdAt } } (same-faction in-game chars only; zero BattleTags/Real IDs)
    chatStarred = {},              -- [scopeKey] = { [i] = { id, threadKey, threadTitle, refId, sender, text, ts, starredAt } }
    chatArchived = {},             -- [scopeKey] = { [threadKey] = true }
    chatThreadTtl = {},            -- [scopeKey] = { [threadKey] = "24h" | "7d" | "30d" | "session" }
    addonPeers = {},               -- [scopeKey] = { [lookupKey] = { displayName, version, lastSeenAt } } (strictly WoW char names, zero Real ID)
    worldBuffsDrops = {},          -- [realmPool] = { [buffId] = timestamp }
    worldBuffsHistory = {},        -- [realmPool] = { [buffId] = { [hour0..23] = count } }
    worldBuffsPersonal = {},       -- [charKey] = { saygeAt = ts, saygePlayed = playedSec }
    instanceRuns = {},             -- [i] = { sig, name, instType, enteredAt, charName, classFile }
    dungeonHistory = {},           -- [i] = { id, z, t, st, en, dur, bk, bn, er, ch, cl, rl, m = { ... } } (capped at 80 runs)
    lootRollHistory = {},          -- [i] = { id, rollID, ts, zone, charName, ... } persistent group loot roll results (capped at 80)
    lfgPresets = {},               -- [i] = { name, state } account-wide saved LFG filter presets (max 20)
}

local function DeepCopyValue(val)
    if type(val) ~= "table" then
        return val
    end
    local copy = {}
    for k, v in pairs(val) do
        copy[k] = DeepCopyValue(v)
    end
    return copy
end

local USER_MAP_SETTING_KEYS = {
    chatMutedThreads = true,
    chatMutedThreadRules = true,
    lfgWatchedActivities = true,
    lfgBrowseSelectedActivities = true,
    chatQuickReplies = true,
    chatQuickRepliesByContext = true,
    quickReplyHotkeys = true,
    abilityChatMacros = true,
    chatButtonPositionsByRes = true,
    quickBarButtons = true,
    addonChatFrames = true,
    socialCollapsedSections = true,
}

local function ApplyDefaults(target, defaults, shallowMapKeys)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if shallowMapKeys and shallowMapKeys[k] then
                if target[k] == nil then
                    target[k] = DeepCopyValue(v)
                end
            else
                if type(target[k]) ~= "table" then target[k] = {} end
                ApplyDefaults(target[k], v)
            end
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

local function SafeCallModule(fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    local ok, err = pcall(fn, ...)
    if not ok and geterrorhandler then
        geterrorhandler()(err)
    end
    return ok
end

local function SyncRuntimeProfileVisuals()
    for _, ev in ipairs({ "SETTINGS_UPDATED", "CLAN_UPDATED", "CHAT_UPDATED", "WATCHLIST_UPDATED", "NEARBY_UPDATED", "SOCIAL_UPDATED" }) do
        ns:Emit(ev)
    end
    if ns.Theme and ns.Theme.NotifyChanged then
        SafeCallModule(ns.Theme.NotifyChanged, ns.Theme)
    end
    if ns.Minimap and ns.Minimap.Update then
        SafeCallModule(ns.Minimap.Update, ns.Minimap)
    end
    if ns.MinimapBtn and ns.MinimapBtn.ApplyExclusiveChatMode then
        SafeCallModule(ns.MinimapBtn.ApplyExclusiveChatMode, ns.MinimapBtn)
    end
    if ns.QuickReply and ns.QuickReply.SyncEnterBinding then
        SafeCallModule(ns.QuickReply.SyncEnterBinding, ns.QuickReply)
    end
    if ns.QuickReply and ns.QuickReply.SyncQuickReplyHotkeys then
        SafeCallModule(ns.QuickReply.SyncQuickReplyHotkeys, ns.QuickReply)
    end
    if ns.QuickReply and ns.QuickReply.SyncInstanceAutoMode then
        SafeCallModule(ns.QuickReply.SyncInstanceAutoMode, ns.QuickReply, false)
    end
    if ns.WorldChatBubbles and ns.WorldChatBubbles.RefreshAll then
        SafeCallModule(ns.WorldChatBubbles.RefreshAll, ns.WorldChatBubbles, true)
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.RefreshOfficialChatQuickButton then
        SafeCallModule(ns.LFGFrameTab.RefreshOfficialChatQuickButton, ns.LFGFrameTab)
    end
    if ns.RefreshOfficialChatConfigToggle then
        SafeCallModule(ns.RefreshOfficialChatConfigToggle, ns)
    end
    if ns.Theme and ns.Theme.SyncOfficialFontScale then
        SafeCallModule(ns.Theme.SyncOfficialFontScale, ns.Theme, true)
    end
    if ns.Group and ns.Group.ApplyOfficialFrameScales then
        SafeCallModule(ns.Group.ApplyOfficialFrameScales, ns.Group, true)
    end
    if ns.Group and ns.Group.SyncQuestTrackerAutoCollapse then
        SafeCallModule(ns.Group.SyncQuestTrackerAutoCollapse, ns.Group, true)
    end
    if ns.QuickBar and ns.QuickBar.WakeIdleFade then
        SafeCallModule(ns.QuickBar.WakeIdleFade, ns.QuickBar)
    end
    if ns.SkillComboUI and ns.SkillComboUI.WakeIdleFade then
        SafeCallModule(ns.SkillComboUI.WakeIdleFade, ns.SkillComboUI)
    end
    if ns.LootTrackerUI and ns.LootTrackerUI.WakeIdleFade then
        SafeCallModule(ns.LootTrackerUI.WakeIdleFade, ns.LootTrackerUI)
    end
    if ns.SocialPanels and ns.SocialPanels.SyncGroupFrameHoverSizer then
        SafeCallModule(ns.SocialPanels.SyncGroupFrameHoverSizer, ns.SocialPanels)
    end
    if ns.QuickReply then
        if ns.QuickReply.ApplyLockState then SafeCallModule(ns.QuickReply.ApplyLockState, ns.QuickReply) end
        if ns.QuickReply.ApplyChatFontSize then SafeCallModule(ns.QuickReply.ApplyChatFontSize, ns.QuickReply) end
        if ns.QuickReply.SyncDockGeometry then SafeCallModule(ns.QuickReply.SyncDockGeometry, ns.QuickReply) end
        if ns.QuickReply.ApplyCombatFadeStep then SafeCallModule(ns.QuickReply.ApplyCombatFadeStep, ns.QuickReply, 0, true) end
        if ns.QuickReply.Refresh and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() then
            SafeCallModule(ns.QuickReply.Refresh, ns.QuickReply)
        end
    end
    if ns.Settings and ns.Settings.Refresh then
        SafeCallModule(ns.Settings.Refresh, ns.Settings)
    end
    if ns.UI and ns.UI.QueueRefresh then
        ns.UI:QueueRefresh(false)
    end
end

function ns:BuildSettingsLink(tabId, sectionKey, labelText)
    local tab = (type(tabId) == "string" and tabId ~= "") and tabId or "overview"
    local sec = (type(sectionKey) == "string" and sectionKey ~= "") and sectionKey or ""
    local lbl = (type(labelText) == "string" and labelText ~= "") and labelText or L["Settings"]
    local payload = (sec ~= "") and (tab .. ":" .. sec) or tab
    return "|Haddon:SCentral:cfg:" .. payload .. "|h|cff58a6ff[" .. lbl .. "]|r|h"
end

function ns:PrintDisabledModuleNotice(tabId, sectionKey)
    local link = self:BuildSettingsLink(tabId or "overview", sectionKey or "windows")
    self:Print("%s %s", L["This module is disabled in Settings."], link)
end

local boot = {}

SocialCentralGuideBridge = SocialCentralGuideBridge or { ns = ns }

function ns:OpenChromieGuide(topicOrQuery)
    local bridge = SocialCentralGuideBridge
    if type(bridge) ~= "table" then
        bridge = { ns = self }
        SocialCentralGuideBridge = bridge
    end
    bridge.ns = self
    local argStr = (type(topicOrQuery) == "string") and topicOrQuery:match("^%s*(.-)%s*$") or nil
    if argStr == "" then
        argStr = nil
    end

    if type(bridge.ui) == "table" and type(bridge.ui.Open) == "function" then
        bridge.pendingTopic = nil
        return bridge.ui:Open(argStr)
    end

    if self.Compat and self.Compat.DoesAddonModuleExist and not self.Compat.DoesAddonModuleExist("guide") then
        self:Print("|cffffb833%s|r", L["Chromie's Encyclopedia module is not installed in AddOns."])
        return nil
    end

    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        bridge.pendingTopic = argStr
        if not self._guideCombatWaitFrame then
            local wf = CreateFrame("Frame")
            wf:RegisterEvent("PLAYER_REGEN_ENABLED")
            wf:SetScript("OnEvent", function(selfFrm)
                selfFrm:UnregisterEvent("PLAYER_REGEN_ENABLED")
                local pending = bridge and bridge.pendingTopic
                if bridge then
                    bridge.pendingTopic = nil
                end
                if ns and ns.OpenChromieGuide then
                    ns:OpenChromieGuide(pending)
                end
            end)
            self._guideCombatWaitFrame = wf
        else
            self._guideCombatWaitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
        self:Print("|cffffd200%s|r", L["Chromie's Encyclopedia will open as soon as combat ends!"])
        return nil
    end

    if self.Compat and self.Compat.IsAddonModuleEnabledInList and not self.Compat.IsAddonModuleEnabledInList("guide") then
        local function EnableAndTryLoad()
            if self.Compat.SetAddonModuleEnabledInList then
                self.Compat.SetAddonModuleEnabledInList("guide", true)
            end
            local loader = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
            local okCall, loaded = false, false
            if loader then
                okCall, loaded = pcall(loader, "SocialCentral_Guide")
            end
            if okCall and loaded and type(bridge.ui) == "table" and type(bridge.ui.Open) == "function" then
                bridge.pendingTopic = nil
                bridge.ui:Open(argStr)
            else
                self:Print("|cff3fb950%s|r", L["Chromie's Encyclopedia enabled! Type /reload if it needs a quick UI reload to activate."])
            end
        end
        if self.UI and self.UI.OpenConfirmModal then
            self.UI:OpenConfirmModal({
                title = L["Enable Chromie's Encyclopedia"],
                message = L["The optional Chromie module is currently disabled in your AddOns list. Enable it now?"],
                confirmText = L["Enable"],
                onConfirm = EnableAndTryLoad,
            })
        else
            EnableAndTryLoad()
        end
        return nil
    end

    bridge.pendingTopic = argStr
    local loader = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    local loaded = false
    if loader then
        local okCall, resLoaded = pcall(loader, "SocialCentral_Guide")
        if okCall then
            loaded = (resLoaded == true)
        end
    end
    if loaded and type(bridge.ui) == "table" and type(bridge.ui.Open) == "function" then
        bridge.pendingTopic = nil
        return bridge.ui:Open(argStr)
    end
    self:Print("|cffffb833%s|r", L["Could not load Chromie's Encyclopedia. Check 'SocialCentral: Chromie' in Esc -> AddOns."])
    return nil
end

-- Single source of truth for every /sc chat shortcut (powers /sc help and chat '/' autocomplete).
-- Keep this list updated whenever a new /sc command is added in HandleSlash (enforced by verify-compliance.py).
ns.SLASH_COMMAND_CATALOG = {
    { cmd = "/sc", sub = "", aliases = { "/socialcentral" }, descKey = "SocialCentral menu & commands", tag = "Addon", takesArgs = true, hideInScSub = true, helpCmd = "/sc", helpDescKey = "Settings" },
    { cmd = "/sc hub", sub = "hub", aliases = { "window" }, descKey = "Unified Hub (/sc hub)", mod = "mainwindow", helpCmd = "/sc hub" },
    { cmd = "/sc history", sub = "history", aliases = { "memory", "memoria" }, descKey = "Shared History & Trades", takesArgs = true, playerArgs = true, helpCmd = "/sc history [name]" },
    { cmd = "/sc trades", sub = "trades", aliases = { "trade", "trocas", "troca" }, descKey = "Trade History", takesArgs = true, playerArgs = true, helpCmd = "/sc trades [query]" },
    { cmd = "/sc chat", sub = "chat", aliases = {}, descKey = "Open Conversations", mod = "chat", helpCmd = "/sc chat" },
    { cmd = "/sc quickreply", sub = "quickreply", aliases = { "qr" }, descKey = "Quick Reply", mod = "chat", helpCmd = "/sc qr" },
    { cmd = "/sc schedule", sub = "schedule", aliases = { "agendar", "reminder", "lembrete" }, descKey = "Schedule Message or Reminder", takesArgs = true, mod = "chat", helpCmd = "/sc schedule [text]" },
    { cmd = "/sc lfg", sub = "lfg", aliases = {}, descKey = "Looking for Group (I)", mod = "lfg", helpCmd = "/sc lfg" },
    { cmd = "/sc clan", sub = "clan", aliases = {}, descKey = "Open Clan", mod = "clan", helpCmd = "/sc clan" },
    { cmd = "/sc group", sub = "group", aliases = { "instance" }, descKey = "Open Group", mod = "group", helpCmd = "/sc group" },
    { cmd = "/sc runs", sub = "runs", aliases = { "dungeons", "masmorras", "historico" }, descKey = "Dungeon & Raid Log", mod = "group", helpCmd = "/sc runs" },
    { cmd = "/sc raidframes", sub = "raidframes", aliases = { "frames", "quadros", "raidgrid" }, descKey = "Group & Raid Frames Size", mod = "group", helpCmd = "/sc raidframes" },
    { cmd = "/sc social", sub = "social", aliases = {}, descKey = "Social", helpCmd = "/sc social" },
    { cmd = "/sc watchlist", sub = "watchlist", aliases = {}, descKey = "Watchlist", mod = "watchlist", helpCmd = "/sc watchlist" },
    { cmd = "/sc nearby", sub = "nearby", aliases = {}, descKey = "Nearby", mod = "nearby", helpCmd = "/sc nearby" },
    { cmd = "/sc alts", sub = "alts", aliases = {}, descKey = "Alts", mod = "alts", helpCmd = "/sc alts" },
    { cmd = "/sc rooms", sub = "rooms", aliases = {}, descKey = "Private Rooms", mod = "chat", helpCmd = "/sc rooms" },
    { cmd = "/sc recipes", sub = "recipes", aliases = { "recipe", "crafts", "receitas", "receita" }, descKey = "Search Alt & Guild Recipes", takesArgs = true, mod = "alts", helpCmd = "/sc recipes [item]" },
    { cmd = "/sc radar", sub = "radar", aliases = { "spotter", "targets" }, descKey = "Target Radar", mod = "radar", helpCmd = "/sc radar" },
    { cmd = "/sc tracking", sub = "tracking", aliases = { "keeptracking", "rastreamento", "rastrear", "ktr" }, descKey = "Keep Tracking", takesArgs = true, mod = "keeptracking", helpCmd = "/sc tracking [status|config]" },
    { cmd = "/sc mentions", sub = "mentions", aliases = { "keywords" }, descKey = "Mentions & Keywords Radar", takesArgs = true, mod = "chat", helpCmd = "/sc mentions [config|test]" },
    { cmd = "/sc rolls", sub = "rolls", aliases = { "rollresults", "lootresults" }, descKey = "Open Loot Roll Results", helpCmd = "/sc rolls" },
    { cmd = "/sc roll", sub = "roll", aliases = { "lootroll", "needroll" }, descKey = "Group Loot Roll", takesArgs = true, helpCmd = "/sc roll preview [winner|prompt|clear]", helpDescKey = "Test Group Loot Roll" },
    { cmd = "/sc drops", sub = "drops", aliases = { "saques", "loottracker", "quempegou", "heldloot", "pecas", "keyitems" }, descKey = "Group Loot Tracker", takesArgs = true, mod = "loottracker", helpCmd = "/sc drops [on|off|clear|config]" },
    { cmd = "/sc copychat", sub = "copychat", aliases = { "copy" }, descKey = "Copy Official Chat", takesArgs = true, helpCmd = "/sc copychat [N]" },
    { cmd = "/sc spam", sub = "spam", aliases = { "filtered" }, descKey = "Filtered Chat Log", mod = "chat", helpCmd = "/sc spam" },
    { cmd = "/sc bar", sub = "bar", aliases = { "quickbar", "barra" }, descKey = "Quick Access Bar", takesArgs = true, helpCmd = "/sc bar [config|rotate]" },
    { cmd = "/sc combo", sub = "combo", aliases = { "combos", "combinar", "fusao", "macro" }, descKey = "Skill Combiner & Class Advisor", takesArgs = true, helpCmd = "/sc combo [suggest|bar]" },
    { cmd = "/sc talents", sub = "talents", aliases = { "talent", "talentos", "talento", "spec", "build" }, descKey = "Chromie's Talent Guide", takesArgs = true, helpCmd = "/sc talents [intro|menu]" },
    { cmd = "/sc add", sub = "add", aliases = {}, descKey = "Add to Watchlist", takesArgs = true, requiredArgs = true, playerArgs = true, mod = "watchlist", helpCmd = "/sc add <name>" },
    { cmd = "/sc check", sub = "check", aliases = { "who" }, descKey = "Check Watchlist character", takesArgs = true, playerArgs = true, mod = "watchlist", helpCmd = "/sc check [name]" },
    { cmd = "/sc ignore", sub = "ignore", aliases = { "block" }, descKey = "Account Ignore", takesArgs = true, playerArgs = true, helpCmd = "/sc ignore [name]" },
    { cmd = "/sc avoid", sub = "avoid", aliases = { "evitar" }, descKey = "Avoid List", takesArgs = true, playerArgs = true, helpCmd = "/sc avoid [name]" },
    { cmd = "/sc fav", sub = "fav", aliases = { "favorite", "favorito" }, descKey = "Favorites", takesArgs = true, playerArgs = true, helpCmd = "/sc fav [name]" },
    { cmd = "/sc diplomacy", sub = "diplomacy", aliases = {}, descKey = "Guild Diplomacy Registry", takesArgs = true, helpCmd = "/sc diplomacy [guild]" },
    { cmd = "/sc export", sub = "export", aliases = { "backup" }, descKey = "Export / Import Social Data", helpCmd = "/sc export | import" },
    { cmd = "/sc import", sub = "import", aliases = {}, descKey = "Export / Import Social Data" },
    { cmd = "/sc text", sub = "text", aliases = { "texto", "font", "fontsize", "fonte" }, descKey = "Window Text Size", takesArgs = true, helpCmd = "/sc text [auto|+| -|11..22]" },
    { cmd = "/sc config", sub = "config", aliases = { "settings" }, descKey = "Settings", helpCmd = "/sc config" },
    { cmd = "/sc on", sub = "on", aliases = { "enable", "ativar" }, descKey = "Enable SocialCentral in-game", helpCmd = "/sc on" },
    { cmd = "/sc off", sub = "off", aliases = { "disable", "desativar" }, descKey = "Disable SocialCentral in-game", helpCmd = "/sc off" },
    { cmd = "/sc update", sub = "update", aliases = { "version" }, descKey = "Update", helpCmd = "/sc update" },
    { cmd = "/sc resetpos", sub = "resetpos", aliases = { "reset" }, descKey = "Reset Window Positions", helpCmd = "/sc resetpos" },
    { cmd = "/sc al", sub = "al", aliases = { "alliance", "ali", "ally", "alianca", "aliança", "alianza" }, descKey = "Alliance / Clan Chat", takesArgs = true, mod = "clan", helpCmd = "/al <msg>" },
    { cmd = "/sc toast", sub = "toast", aliases = { "test", "notify" }, descKey = "Test Notification Toast", takesArgs = true, lowPriority = true, helpCmd = "/sc toast [invite|friend|watchlist|avoid|queue|clear]" },
    { cmd = "/sc preview", sub = "preview", aliases = { "msgpreview" }, descKey = "Test Minimap Preview", takesArgs = true, mod = "chat", lowPriority = true, helpCmd = "/sc preview [whisper|bnet|group|guild|room|queue|setup|clear]" },
    { cmd = "/sc demo", sub = "demo", aliases = { "showcase", "cleardemo" }, descKey = "Populate or clear hypothetical demo data across all windows", takesArgs = true, lowPriority = true, helpCmd = "/sc demo [clear]" },
    { cmd = "/sc commands", sub = "commands", aliases = { "comandos", "ajuda" }, descKey = "Commands & Addons Guide", helpCmd = "/sc commands" },
    { cmd = "/sc mem", sub = "mem", aliases = { "ram", "memclean" }, descKey = "Memory Status & Cleanup", takesArgs = true, helpCmd = "/sc mem [clean]" },
    { cmd = "/sc ask", sub = "ask", aliases = { "guide", "guia", "chromie", "crona", "cromi", "encyclopedia", "enciclopedia" }, descKey = "Ask Chromie (Encyclopedia)", takesArgs = true, helpCmd = "/sc ask [question]" },
    { cmd = "/sc help", sub = "help", aliases = { "?" }, descKey = "Help", helpCmd = "/sc help" },
}

local function HandleSlash(raw)
    local msg = (raw or ""):match("^%s*(.-)%s*$")
    local cmd, rest = msg:match("^(%S+)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()

    if cmd == "on" or cmd == "enable" or cmd == "ativar" then
        if ns.Compat and ns.Compat.SetAddonEnabled then
            ns.Compat.SetAddonEnabled(true)
        elseif ns.db and ns.db.settings then
            ns.db.settings.addonEnabled = true
            ns:Emit("SETTINGS_UPDATED")
        end
        ns:Print("|cff3fb950%s|r", L["SocialCentral enabled! All selected modules and windows are active again."])
        return
    elseif cmd == "off" or cmd == "disable" or cmd == "desativar" then
        if ns.Compat and ns.Compat.SetAddonEnabled then
            ns.Compat.SetAddonEnabled(false)
        elseif ns.db and ns.db.settings then
            ns.db.settings.addonEnabled = false
            ns:Emit("SETTINGS_UPDATED")
        end
        ns._allowPrintWhileDisabled = true
        ns:Print("|cffff9b3d%s|r", L["SocialCentral disabled inside the game. Official windows and chat are untouched. Type /sc on or use Esc -> Options -> AddOns -> SocialCentral anytime to re-enable."])
        ns._allowPrintWhileDisabled = nil
        return
    end

    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        if cmd == "config" or cmd == "settings" or cmd == "" then
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("overview")
            end
        else
            ns._allowPrintWhileDisabled = true
            ns:Print("|cffff9b3d%s|r", L["SocialCentral is currently disabled in-game. Type /sc on or open Esc -> Options -> AddOns -> SocialCentral to re-enable."])
            ns._allowPrintWhileDisabled = nil
        end
        return
    end

    if cmd == "add" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("watchlist") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        local addTarget = (rest ~= "") and rest or nil
        if (not addTarget) and UnitExists and UnitIsPlayer and UnitExists("target") and UnitIsPlayer("target") then
            local resolved = ns.Compat and ns.Compat.ResolveUnitFullName and ns.Compat.ResolveUnitFullName("target", nil, nil, true)
            addTarget = (resolved and resolved.fullName) or (UnitName and ns.Safe and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
        end
        if addTarget and addTarget ~= "" then
            if ns.Watchlist and ns.Watchlist.Add then
                ns.Watchlist:Add(addTarget)
            end
        else
            ns:Print("%s: |cffffd200/sc add <%s>|r", L["Add to Watchlist"], L["Name"])
        end
    elseif (cmd == "check" or cmd == "who") and rest ~= "" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("watchlist") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        if ns.Watchlist and ns.Watchlist.AddAndCheck then
            ns.Watchlist:AddAndCheck(rest)
        end
    elseif cmd == "check" or cmd == "who" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("watchlist") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        if ns.Watchlist and ns.Watchlist.CheckNext then
            ns.Watchlist:CheckNext()
        end
    elseif cmd == "update" or cmd == "version" then
        if ns.UI and ns.UI.OpenUpdateModal then
            ns.UI:OpenUpdateModal()
        end
    elseif cmd == "chat" or cmd == "rooms" then
        if cmd == "rooms" and ns.UI and ns.UI.SetChatNavigation then
            ns.UI:SetChatNavigation({ chatFilter = "rooms" })
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule(cmd)
        elseif ns.UI and ns.UI.OpenTab then
            ns.UI:OpenTab("chat")
        end
    elseif cmd == "group" or cmd == "instance" then
        if ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule("group")
        elseif ns.UI and ns.UI.OpenTab then
            ns.UI:OpenTab("group")
        end
    elseif cmd == "watchlist" or cmd == "social" or cmd == "nearby" or cmd == "alts" then
        if ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule(cmd)
        elseif ns.UI and ns.UI.OpenTab then
            ns.UI:OpenTab(cmd)
        end
    elseif cmd == "recipes" or cmd == "recipe" or cmd == "crafts" or cmd == "receitas" or cmd == "receita" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("alts") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        ns:NavigateToModule("alts", {
            altSubTab = "items",
            altBagSource = "recipes",
            altAllAlts = true,
            altSearch = rest or "",
        })
    elseif cmd == "al" or cmd == "alliance" or cmd == "ali" or cmd == "ally" or cmd == "alianca" or cmd == "aliança" or cmd == "alianza" then
        if ns.Compat and ns.Compat.IsModuleEnabled and (not ns.Compat.IsModuleEnabled("clan") or not ns.Compat.IsModuleEnabled("chat")) then
            if ns.Compat.IsModuleEnabled("clan") and ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode() then
                ns:Print("%s %s", L["SocialCentral Chat is switched to Official WoW Chat mode in Settings -> General."], ns.BuildSettingsLink and ns:BuildSettingsLink("general", "theme") or "")
            else
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if rest and rest ~= "" then
            if ns.Chat and ns.Chat.SendAllianceMessage then
                ns.Chat:SendAllianceMessage(rest)
            end
        else
            if ns.Chat and ns.Chat.EnsureStaticChannelThread then
                ns.Chat:EnsureStaticChannelThread("ch:alliance")
            end
            local qrEnabled = (not ns.db or not ns.db.settings or ns.db.settings.quickReplyEnabled ~= false)
            if qrEnabled and ns.QuickReply and ns.QuickReply.OpenThread and ns.QuickReply:OpenThread("ch:alliance", true) then
                return
            end
            if ns.Chat and ns.Chat.SetActiveThread then
                ns.Chat:SetActiveThread("ch:alliance")
            end
            if ns.UI and ns.UI.ShowHub then
                if ns.UI.SetChatNavigation then
                    ns.UI:SetChatNavigation({ chatThreadKey = "ch:alliance" })
                end
                ns.UI:ShowHub("chat")
            elseif ns.UI and ns.UI.OpenTab then
                ns.UI:OpenTab("chat")
            end
        end
    elseif cmd == "clan" or cmd == "lfg" or cmd == "diplomacy" then
        if cmd == "diplomacy" and rest ~= "" and ns.UI and ns.UI.OpenDiplomacyModal then
            ns.UI:OpenDiplomacyModal(rest)
            return
        end
        if ns.Clan and ns.Clan.SetPreferredRightView and cmd == "diplomacy" then
            ns.Clan:SetPreferredRightView("diplomacy")
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule(cmd)
        elseif ns.UI and ns.UI.OpenTab then
            ns.UI:OpenTab("clan")
        end
    elseif cmd == "hub" or cmd == "window" then
        if ns.Compat and ns.Compat.IsMainWindowEnabled and not ns.Compat.IsMainWindowEnabled() then
            ns:PrintDisabledModuleNotice("overview", "windows")
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("overview", "windows")
            end
            return
        end
        if ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub()
        elseif ns.UI and ns.UI.Toggle then
            ns.UI:Toggle()
        end
    elseif cmd == "radar" or cmd == "spotter" or cmd == "targets" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("radar") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        if ns.SpotterHUD and ns.SpotterHUD.Toggle then
            ns.SpotterHUD:Toggle()
        end
    elseif cmd == "toast" or cmd == "test" or cmd == "notify" then
        if rest == "radar" or rest == "hud" or rest == "spotter" then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("radar") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            if ns.SpotterHUD and ns.SpotterHUD.Toggle then
                ns.SpotterHUD:Toggle()
            end
        elseif ns.NotificationToast and ns.NotificationToast.ShowTestNotification then
            ns.NotificationToast:ShowTestNotification(rest)
        end
    elseif cmd == "preview" or cmd == "msgpreview" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("chat") then
            if ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode() then
                ns:Print("%s %s", L["SocialCentral Chat is switched to Official WoW Chat mode in Settings -> General."], ns.BuildSettingsLink and ns:BuildSettingsLink("general", "theme") or "")
            else
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if ns.MinimapPreview and ns.MinimapPreview.ShowTestPreview then
            ns.MinimapPreview:ShowTestPreview(rest)
        end
    elseif cmd == "mentions" or cmd == "keywords" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("chat") then
            if ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode() then
                ns:Print("%s %s", L["SocialCentral Chat is switched to Official WoW Chat mode in Settings -> General."], ns.BuildSettingsLink and ns:BuildSettingsLink("general", "theme") or "")
            else
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if rest == "config" or rest == "edit" then
            if ns.SocialPanels and ns.SocialPanels.OpenMentionKeywordsModal then
                ns.SocialPanels:OpenMentionKeywordsModal()
            end
        elseif rest == "test" then
            if ns.Chat and ns.Chat.TriggerTestMention then
                ns.Chat:TriggerTestMention()
            end
        else
            ns:NavigateToModule("chat", { threadKey = "mentions:radar" })
        end
    elseif cmd == "rolls" or cmd == "rollresults" or cmd == "lootresults" then
        if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
            ns.LootRollUI:OpenResultsWindow()
        elseif ns.LootRoll and ns.LootRoll.RunPreviewSimulation then
            ns.LootRoll:RunPreviewSimulation("")
        end
    elseif cmd == "roll" or cmd == "lootroll" or cmd == "needroll" then
        local sub, subRest = "", ""
        if type(rest) == "string" then
            local s0, r0 = rest:match("^%s*(%S*)%s*(.-)%s*$")
            sub = (s0 or ""):lower()
            subRest = r0 or ""
        end
        if sub == "" or sub == "results" or sub == "history" or sub == "res" then
            if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
                ns.LootRollUI:OpenResultsWindow()
            end
        elseif sub == "button" or sub == "btn" then
            if ns.LootRollUI and ns.LootRollUI.ToggleResultsButtonVisibility then
                ns.LootRollUI:ToggleResultsButtonVisibility()
            end
        elseif sub == "preview" or sub == "test" or sub == "sim" then
            if ns.LootRoll and ns.LootRoll.RunPreviewSimulation then
                ns.LootRoll:RunPreviewSimulation(subRest)
            end
        elseif ns.LootRoll and ns.LootRoll.RunPreviewSimulation then
            ns.LootRoll:RunPreviewSimulation(rest)
        end
    elseif cmd == "drops" or cmd == "saques" or cmd == "loottracker" or cmd == "quempegou" or cmd == "heldloot" or cmd == "pecas" or cmd == "keyitems" then
        if ns.Compat and ns.Compat.IsAddonModuleLoaded and not ns.Compat.IsAddonModuleLoaded("loottracker") then
            ns:PrintDisabledModuleNotice("general", "loottracker")
            return
        end
        local sub = type(rest) == "string" and rest:lower():match("^%s*(%S*)") or ""
        if sub == "clear" or sub == "limpar" then
            if ns.LootTracker and ns.LootTracker.ClearSession then
                ns.LootTracker:ClearSession()
                ns:Print("%s", L["Group Loot Tracker cleared."])
            end
        elseif sub == "config" or sub == "options" or sub == "settings" then
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("general", "loottracker")
            end
        elseif sub == "on" or sub == "enable" or sub == "ativar" then
            if ns.LootTracker and ns.LootTracker.SetEnabled then
                ns.LootTracker:SetEnabled(true, true)
            end
            if ns.LootTrackerUI and ns.LootTrackerUI.OpenWindow then
                ns.LootTrackerUI:OpenWindow()
            end
        elseif sub == "off" or sub == "disable" or sub == "desativar" then
            if ns.LootTracker and ns.LootTracker.SetEnabled then
                ns.LootTracker:SetEnabled(false, true)
            end
            if ns.LootTrackerUI and ns.LootTrackerUI.CloseWindow then
                ns.LootTrackerUI:CloseWindow()
            end
        elseif ns.LootTrackerUI and ns.LootTrackerUI.ToggleWindow then
            ns.LootTrackerUI:ToggleWindow()
        end
    elseif cmd == "tracking" or cmd == "keeptracking" or cmd == "rastreamento" or cmd == "rastrear" or cmd == "ktr" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("keeptracking") then
            ns:PrintDisabledModuleNotice("radar", "keepTracking")
            return
        end
        local sub = type(rest) == "string" and rest:lower():match("^%s*(%S*)") or ""
        if sub == "status" then
            if ns.KeepTracking and ns.KeepTracking.PrintStatus then
                ns.KeepTracking:PrintStatus()
            end
        elseif sub == "config" or sub == "options" or sub == "settings" then
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("radar", "keepTracking")
            end
        elseif sub == "help" or sub == "?" then
            ns:Print("/sc tracking [status|config]")
        elseif ns.KeepTracking and ns.KeepTracking.TogglePicker then
            ns.KeepTracking:TogglePicker()
        end
    elseif cmd == "ignore" or cmd == "block" then
        if ns.SocialPanels and ns.SocialPanels.OpenAccountIgnoreModal then
            local targetName = (rest and rest ~= "") and rest or nil
            if not targetName and UnitExists and UnitIsPlayer and UnitExists("target") and UnitIsPlayer("target") then
                local resolved = ns.Compat and ns.Compat.ResolveUnitFullName and ns.Compat.ResolveUnitFullName("target", nil, nil, true)
                targetName = (resolved and resolved.fullName) or (UnitName and ns.Safe and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
            end
            ns.SocialPanels:OpenAccountIgnoreModal(targetName, targetName)
        end
    elseif cmd == "avoid" or cmd == "evitar" then
        local sub = type(rest) == "string" and rest:lower():match("^%s*(.-)%s*$") or ""
        if sub == "list" or sub == "lista" then
            if ns.NavigateToModule then
                ns:NavigateToModule("social", { socialFilter = "avoid" })
            end
        elseif ns.SocialPanels and ns.SocialPanels.OpenAddAvoidModal then
            local targetName = (rest and rest ~= "") and rest or nil
            if not targetName and UnitExists and UnitIsPlayer and UnitExists("target") and UnitIsPlayer("target") then
                local resolved = ns.Compat and ns.Compat.ResolveUnitFullName and ns.Compat.ResolveUnitFullName("target", nil, nil, true)
                targetName = (resolved and resolved.fullName) or (UnitName and ns.Safe and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
            end
            ns.SocialPanels:OpenAddAvoidModal(targetName, targetName)
        end
    elseif cmd == "fav" or cmd == "favorite" or cmd == "favorito" then
        local sub = type(rest) == "string" and rest:lower():match("^%s*(.-)%s*$") or ""
        if sub == "" or sub == "list" or sub == "lista" then
            if sub == "" and UnitExists and UnitIsPlayer and UnitExists("target") and UnitIsPlayer("target") then
                local resolved = ns.Compat and ns.Compat.ResolveUnitFullName and ns.Compat.ResolveUnitFullName("target", nil, nil, true)
                local targetName = (resolved and resolved.fullName) or (UnitName and ns.Safe and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
                if targetName and targetName ~= "" and not (ns.Compat and ns.Compat.IsMe and ns.Compat.IsMe(targetName)) and ns.Store and ns.Store.ToggleSocialFavorite then
                    local nowFav = ns.Store:ToggleSocialFavorite(targetName)
                    ns:Print("%s", nowFav and L["%s added to Favorites."]:format(targetName) or L["%s removed from Favorites."]:format(targetName))
                    return
                end
            end
            if ns.NavigateToModule then
                ns:NavigateToModule("social", { socialFilter = "fav" })
            end
        elseif ns.Store and ns.Store.ToggleSocialFavorite then
            local parsed = ns.Compat and ns.Compat.ParseCharacterName and ns.Compat.ParseCharacterName(rest)
            local disp = (parsed and parsed.displayName) or rest
            if disp and disp ~= "" and not (ns.Compat and ns.Compat.IsMe and ns.Compat.IsMe(disp)) then
                local nowFav = ns.Store:ToggleSocialFavorite(disp)
                ns:Print("%s", nowFav and L["%s added to Favorites."]:format(disp) or L["%s removed from Favorites."]:format(disp))
            end
        end
    elseif cmd == "spam" or cmd == "filtered" then
        if ns.SocialPanels and ns.SocialPanels.OpenFilteredChatModal then
            ns.SocialPanels:OpenFilteredChatModal()
        end
    elseif cmd == "export" or cmd == "import" or cmd == "backup" then
        if ns.SocialPanels and ns.SocialPanels.OpenSocialExportImportModal then
            ns.SocialPanels:OpenSocialExportImportModal(cmd == "import")
        end
    elseif cmd == "copychat" or cmd == "copy" then
        if ns.Chat and ns.Chat.OpenCopyOfficialChat then
            ns.Chat:OpenCopyOfficialChat(tonumber(rest))
        end
    elseif cmd == "runs" or cmd == "dungeons" or cmd == "masmorras" or cmd == "historico" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("group") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        if ns.UI and ns.UI.OpenGroupRunsView then
            ns.UI:OpenGroupRunsView()
        elseif ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub("group")
        end
    elseif cmd == "raidframes" or cmd == "frames" or cmd == "quadros" or cmd == "raidgrid" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("group") then
            ns:PrintDisabledModuleNotice("overview", "windows")
            return
        end
        if ns.SocialPanels and ns.SocialPanels.OpenGroupFramesSizerModal then
            ns.SocialPanels:OpenGroupFramesSizerModal()
        elseif ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub("group")
        end
    elseif cmd == "history" or cmd == "memory" or cmd == "memoria" or cmd == "trades" or cmd == "trade" or cmd == "trocas" or cmd == "troca" then
        if ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
            local targetArg = (type(rest) == "string" and rest ~= "") and rest or nil
            if cmd == "trades" or cmd == "trade" or cmd == "trocas" or cmd == "troca" then
                ns.SocialMemoryUI:Open({ tab = "trades", query = targetArg })
            elseif targetArg then
                ns.SocialMemoryUI:Open({ queryOrPlayer = targetArg })
            else
                ns.SocialMemoryUI:Open({ tab = "all" })
            end
        end
    elseif cmd == "quickreply" or cmd == "qr" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("chat") then
            if ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode() then
                ns:Print("%s %s", L["SocialCentral Chat is switched to Official WoW Chat mode in Settings -> General."], ns.BuildSettingsLink and ns:BuildSettingsLink("general", "theme") or "")
            else
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if ns.QuickReply and ns.QuickReply.OpenPreviewOrLatest then
            ns.QuickReply:OpenPreviewOrLatest()
        end
    elseif cmd == "schedule" or cmd == "agendar" or cmd == "reminder" or cmd == "lembrete" then
        if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("chat") then
            if ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode() then
                ns:Print("%s %s", L["SocialCentral Chat is switched to Official WoW Chat mode in Settings -> General."], ns.BuildSettingsLink and ns:BuildSettingsLink("general", "theme") or "")
            else
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if ns.SocialPanels and ns.SocialPanels.OpenScheduleMessageModal then
            local tKey = (ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() and ns.QuickReply.activeKey)
                or (ns.Chat and ns.Chat.activeThreadKey)
                or "notes:self"
            if tKey == "mentions:radar" or tKey == "ch:world" or tKey == "ch:loot" or tKey == "ch:sc" or tKey == "ch:addons" then
                tKey = "notes:self"
            end
            ns.SocialPanels:OpenScheduleMessageModal(tKey, (rest and rest ~= "") and rest or nil)
        elseif ns.UI and ns.UI.ShowHub then
            ns.UI:ShowHub("chat")
        end
    elseif cmd == "bar" or cmd == "quickbar" or cmd == "barra" then
        if ns.QuickBar then
            local sub = type(rest) == "string" and rest:lower():match("^%s*(%S*)") or ""
            if sub == "config" or sub == "custom" or sub == "edit" then
                ns.QuickBar:OpenCustomizeModal()
            elseif sub == "rotate" or sub == "flip" or sub == "v" or sub == "h" then
                ns.QuickBar:ToggleOrientation()
            else
                local curOn = not (ns.db and ns.db.settings and ns.db.settings.quickBarEnabled == false)
                ns.QuickBar:SetEnabled(not curOn)
            end
        end
    elseif cmd == "combo" or cmd == "combos" or cmd == "combinar" or cmd == "fusao" or cmd == "macro" then
        local sub = type(rest) == "string" and rest:lower():match("^%s*(%S*)") or ""
        if sub == "bar" or sub == "barra" then
            local s = ns.db and ns.db.settings
            if s then
                s.skillComboBarEnabled = (s.skillComboBarEnabled == false)
                ns:Emit("SETTINGS_UPDATED")
            end
        elseif sub == "suggest" or sub == "sugestoes" or sub == "dicas" or sub == "chromie" or sub == "crona" then
            if ns.SkillComboUI and ns.SkillComboUI.OpenManager then
                ns.SkillComboUI:OpenManager({ tab = "suggest" })
            end
        elseif ns.SkillComboUI and ns.SkillComboUI.OpenManager then
            ns.SkillComboUI:OpenManager({ tab = "combine", fresh = true })
        end
    elseif cmd == "talents" or cmd == "talent" or cmd == "talentos" or cmd == "talento" or cmd == "spec" or cmd == "build" then
        local sub = type(rest) == "string" and rest:lower():match("^%s*(%S*)") or ""
        if sub == "intro" or sub == "help" or sub == "ajuda" or sub == "classes" then
            if ns.TalentGuideUI and ns.TalentGuideUI.ShowLevel10Welcome then
                ns.TalentGuideUI:ShowLevel10Welcome(true)
            end
        elseif sub == "menu" or sub == "key" or sub == "atalho" then
            if ns.TalentGuideUI and ns.TalentGuideUI.ShowOpenMenuGuide then
                ns.TalentGuideUI:ShowOpenMenuGuide(true)
            end
        elseif ns.TalentGuideUI and ns.TalentGuideUI.OpenRolePickerModal then
            ns.TalentGuideUI:OpenRolePickerModal()
        end
    elseif cmd == "resetpos" or cmd == "reset" then
        if ns.Theme and ns.Theme.ResetAllWindowPositions then
            ns.Theme:ResetAllWindowPositions()
        end
    elseif cmd == "demo" or cmd == "showcase" or cmd == "cleardemo" then
        local sub = (cmd == "cleardemo") and "clear" or (type(rest) == "string" and rest:lower():match("^%s*(%S*)") or "")
        if not (ns.DemoShowcase and ns.DemoShowcase.Enable) then
            ns:Print("|cffffb833%s|r", L["Restart World of Warcraft completely to load Demo Mode."])
            return
        end
        if sub == "clear" or sub == "off" or sub == "hide" or sub == "reset" or sub == "stop" or sub == "limpar" then
            ns.DemoShowcase:Clear()
        elseif sub == "toggle" then
            ns.DemoShowcase:Toggle()
        else
            ns.DemoShowcase:Enable()
        end
    elseif cmd == "text" or cmd == "texto" or cmd == "font" or cmd == "fontsize" or cmd == "fonte" then
        local arg = (type(rest) == "string") and rest:lower():match("^%s*(%S*)") or ""
        local Theme = ns.Theme
        if arg == "" then
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("general", "textSize")
            elseif ns.UI and ns.UI.ShowHub then
                ns.UI:ShowHub()
            end
            if Theme and Theme.GetUiFontSize and Theme.GetEffectiveUiBaseFontSize then
                local curUi = Theme:GetUiFontSize()
                local effUi = Theme:GetEffectiveUiBaseFontSize()
                local summary = (curUi > 0) and (tostring(curUi) .. "pt") or (L["Auto (Chat)"] .. " · " .. tostring(effUi) .. "pt")
                ns:Print("%s: |cffffd200%s|r  (/sc text auto | + | - | 11..22)", L["Window Text Size"], summary)
            end
        elseif Theme and Theme.SetUiFontSize and Theme.StepUiFontSize then
            local changedVal
            if arg == "auto" or arg == "default" or arg == "reset" or arg == "padrao" or arg == "padrão" or arg == "0" then
                changedVal = Theme:SetUiFontSize(0)
            elseif arg == "+" or arg == "up" or arg == "larger" or arg == "maior" or arg == "bigger" then
                changedVal = Theme:StepUiFontSize(1)
            elseif arg == "-" or arg == "down" or arg == "smaller" or arg == "menor" then
                changedVal = Theme:StepUiFontSize(-1)
            else
                local num = tonumber(arg)
                if num then
                    changedVal = Theme:SetUiFontSize(num)
                else
                    ns:Print("%s: /sc text [auto | + | - | 11..22]", L["Window Text Size"])
                    return
                end
            end
            local effUi = Theme.GetEffectiveUiBaseFontSize and Theme:GetEffectiveUiBaseFontSize() or 14
            local summary = ((changedVal or 0) > 0) and (tostring(changedVal) .. "pt") or (L["Auto (Chat)"] .. " · " .. tostring(effUi) .. "pt")
            ns:Print("%s: |cff3fb950%s|r", L["Window Text Size"], summary)
        end
    elseif cmd == "config" or cmd == "settings" then
        if ns.Settings and ns.Settings.Toggle then
            ns.Settings:Toggle()
        elseif ns.Settings and ns.Settings.Open then
            ns.Settings:Open()
        end
    elseif cmd == "commands" or cmd == "comandos" or cmd == "ajuda" then
        if ns.UI and ns.UI.OpenCommandsModal then
            ns.UI:OpenCommandsModal("official")
        end
    elseif cmd == "mem" or cmd == "ram" or cmd == "memclean" then
        local argLow = (type(rest) == "string") and rest:lower():match("^%s*(.-)%s*$") or ""
        local forceClean = (cmd == "memclean" or argLow == "clean" or argLow == "limpar" or argLow == "trim" or argLow == "gc")
        if forceClean and ns.RunMemoryMaintenance then
            ns:RunMemoryMaintenance(240, false, true)
        end
        local estKB = (ns.EstimateAddonMemoryKB and ns:EstimateAddonMemoryKB()) or 0
        local realMB = nil
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if (not inCombatNow) and _G.UpdateAddOnMemoryUsage and _G.GetAddOnMemoryUsage then
            pcall(_G.UpdateAddOnMemoryUsage)
            local okM, kb = pcall(_G.GetAddOnMemoryUsage, "SocialCentral")
            if okM and type(kb) == "number" and kb >= 0 then
                realMB = kb / 1024
            end
        end
        local chatKB = (ns.Chat and ns.Chat._savedTextBytes and (ns.Chat._savedTextBytes / 1024)) or 0
        if realMB then
            ns:Print(L["Memory: %.1f MB total  ·  Data: %.2f MB (Chat: %.2f MB)%s"], realMB, estKB / 1024, chatKB / 1024, forceClean and ("  ·  " .. L["Cleaned"]) or "")
        else
            ns:Print(L["Memory Data: %.2f MB (Chat: %.2f MB)%s"], estKB / 1024, chatKB / 1024, forceClean and ("  ·  " .. L["Cleaned"]) or "")
        end
    elseif cmd == "ask" or cmd == "guide" or cmd == "guia" or cmd == "chromie" or cmd == "crona" or cmd == "cromi" or cmd == "encyclopedia" or cmd == "enciclopedia" then
        local q = (type(rest) == "string") and rest:match("^%s*(.-)%s*$") or nil
        if q == "" then
            q = nil
        end
        if ns.OpenChromieGuide then
            ns:OpenChromieGuide(q)
        end
    elseif cmd == "help" or cmd == "?" then
        local cleanRest = (type(rest) == "string") and rest:lower():match("^%s*(.-)%s*$") or ""
        if cleanRest == "" and (not ns.db or not ns.db.settings or ns.db.settings.slashHelpWindowEnabled ~= false) and ns.UI and ns.UI.OpenCommandsModal then
            ns.UI:OpenCommandsModal("addons", "SocialCentral")
            return
        end
        local function ModOn(m)
            return not (ns.Compat and ns.Compat.IsModuleEnabled) or ns.Compat.IsModuleEnabled(m)
        end
        ns:Print("|cff58a6ffSocialCentral|r v%s", ns.version or "0.0.0")
        for _, entry in ipairs(ns.SLASH_COMMAND_CATALOG or {}) do
            if entry.helpCmd and (not entry.mod or ModOn(entry.mod)) then
                local lblKey = entry.helpDescKey or entry.descKey
                ns:Print("  |cffffd200%s|r — %s", entry.helpCmd, (lblKey and L[lblKey]) or entry.cmd)
            end
        end
    else
        if ns.Settings and ns.Settings.Toggle then
            ns.Settings:Toggle()
        elseif ns.Settings and ns.Settings.Open then
            ns.Settings:Open()
        elseif ns.UI and ns.UI.Toggle then
            ns.UI:Toggle()
        end
    end
end

local ACCOUNT_TUTORIAL_KEYS = {
    "toastTutorialShown",
    "spotterPlateTutorialShown",
    "spotterRadarTutorialShown",
    "gatherHighlightTutorialShown",
    "gatherHighlightPromptAnswered",
    "gatherInteractTipExplained",
    "gatherSparkleTradeoffShown",
    "gatherClassicSparkleNoticeAck",
    "gatherSparkleBtnIntroAck",
    "gatherSoftDetectIntroAck",
    "quickBarIntroAck",
    "quickReplyTutorialShown",
    "msgPreviewPromptAnswered",
    "otherAddonChatPromptAnswered",
    "worldBubblesPromptAnswered",
    "flightTimesPromptAnswered",
    "mailPickerPromptAnswered",
    "professionEmbedPromptAnswered",
    "dungeonChatAutoPromptAnswered",
    "quickReplyFadePromptAnswered",
    "antiSpamPromptAnswered",
    "mentionsPromptAnswered",
    "errorOriginPromptAnswered",
    "guildSyncPromptAnswered",
    "socialMemoryPromptAnswered",
    "earlyLeaverPromptAnswered",
    "blizzardBNetToastPromptAnswered",
    "lootRollPromptAnswered",
    "lootTrackerPromptAnswered",
    "tabPrompt_watchlist",
    "tabPrompt_social",
    "tabPrompt_chat",
    "tabPrompt_clan",
    "tabPrompt_group",
    "tabPrompt_nearby",
    "tabPrompt_alts",
    "winPrompt_combatLog",
    "winPrompt_qrConfig",
    "winPrompt_settings",
    "winPrompt_lfg",
    "welcomeMenuShown",
    "themeChosen",
    "dungeonLogPromptShown",
    "skillComboIntroAck",
    "talentGuideIntroAck",
    "talentGuideCelebrateShown",
    "guideAskTipDismissed",
    "utilityAlertsTutorialShown",
    "utilityBuffTutorialShown",
    "utilityBuffGlowTutorialShown",
    "utilityWeaponEnchantTutorialShown",
    "utilityCraftTutorialShown",
    "utilityQuestItemTutorialShown",
    "utilityQuestStarterTutorialShown",
    "bagQuestHintsTutorialShown",
    "utilityDurabilityTutorialShown",
    "utilityBagSpaceTutorialShown",
    "keepTrackingBtnTutorialShown",
    "keepTrackingPickerTutorialShown",
}

local function SyncAccountWideTutorialFlags()
    if type(SocialCentralDB) ~= "table" then return end
    if type(SocialCentralDB.accountTutorials) ~= "table" then
        SocialCentralDB.accountTutorials = {}
    end
    local acctTut = SocialCentralDB.accountTutorials
    local acctSet = ns._accountSettings or (type(SocialCentralDB.settings) == "table" and SocialCentralDB.settings) or nil
    local charSet = (type(SocialCentralCharDB) == "table" and type(SocialCentralCharDB.settings) == "table") and SocialCentralCharDB.settings or nil
    local liveSet = (ns.db and type(ns.db.settings) == "table") and ns.db.settings or nil

    for i = 1, #ACCOUNT_TUTORIAL_KEYS do
        local k = ACCOUNT_TUTORIAL_KEYS[i]
        local done = (acctTut[k] == true)
            or (acctSet and acctSet[k] == true)
            or (charSet and charSet[k] == true)
            or (liveSet and liveSet[k] == true)
        if done then
            acctTut[k] = true
            if acctSet then acctSet[k] = true end
            if charSet then charSet[k] = true end
            if liveSet then liveSet[k] = true end
        end
    end

    if type(acctTut.shortcutPromptAnswered) ~= "table" then
        acctTut.shortcutPromptAnswered = {}
    end
    for _, wk in ipairs({ "O", "I", "J", "C" }) do
        local wDone = (acctTut.shortcutPromptAnswered[wk] == true)
            or (acctSet and type(acctSet.shortcutPromptAnswered) == "table" and acctSet.shortcutPromptAnswered[wk] == true)
            or (charSet and type(charSet.shortcutPromptAnswered) == "table" and charSet.shortcutPromptAnswered[wk] == true)
            or (liveSet and type(liveSet.shortcutPromptAnswered) == "table" and liveSet.shortcutPromptAnswered[wk] == true)
        if wDone then
            acctTut.shortcutPromptAnswered[wk] = true
            if acctSet then
                if type(acctSet.shortcutPromptAnswered) ~= "table" then acctSet.shortcutPromptAnswered = {} end
                acctSet.shortcutPromptAnswered[wk] = true
            end
            if charSet then
                if type(charSet.shortcutPromptAnswered) ~= "table" then charSet.shortcutPromptAnswered = {} end
                charSet.shortcutPromptAnswered[wk] = true
            end
            if liveSet then
                if type(liveSet.shortcutPromptAnswered) ~= "table" then liveSet.shortcutPromptAnswered = {} end
                liveSet.shortcutPromptAnswered[wk] = true
            end
        end
    end
end

function ns:IsAccountTutorialShown(key)
    if not key then return false end
    if SocialCentralDB and type(SocialCentralDB.accountTutorials) == "table" and SocialCentralDB.accountTutorials[key] == true then
        return true
    end
    if ns._accountSettings and ns._accountSettings[key] == true then
        return true
    end
    if ns.db and ns.db.settings and ns.db.settings[key] == true then
        return true
    end
    return false
end

function ns:SetAccountTutorialShown(key, shown)
    if not key then return end
    local val = (shown ~= false) and true or false
    if SocialCentralDB then
        if type(SocialCentralDB.accountTutorials) ~= "table" then
            SocialCentralDB.accountTutorials = {}
        end
        SocialCentralDB.accountTutorials[key] = val
    end
    if ns._accountSettings then
        ns._accountSettings[key] = val
    end
    if SocialCentralCharDB and type(SocialCentralCharDB.settings) == "table" then
        SocialCentralCharDB.settings[key] = val
    end
    if ns.db and ns.db.settings then
        ns.db.settings[key] = val
    end
end

local function MigrateMinimapQuickReplyDefault(s)
    if type(s) ~= "table" or s.minimapQuickReplyDefaultV1Migrated == true then
        return
    end
    if not s.minimapLeftClickAction or s.minimapLeftClickAction == "smart" or s.minimapLeftClickAction == "hub" then
        s.minimapLeftClickAction = "quick_reply"
    end
    s.minimapQuickReplyDefaultV1Migrated = true
end

ns.RegisterEvent(boot, "ADDON_LOADED", function(_, _, loaded)
    if loaded ~= ADDON_NAME then return end
    SocialCentralDB = SocialCentralDB or {}
    SocialCentralCharDB = SocialCentralCharDB or {}
    if type(SocialCentralCharDB.lfg) ~= "table" then
        SocialCentralCharDB.lfg = {}
    end
    if type(SocialCentralCharDB.skillCombos) ~= "table" then
        SocialCentralCharDB.skillCombos = {}
    end
    if type(SocialCentralCharDB.skillComboDismissed) ~= "table" then
        SocialCentralCharDB.skillComboDismissed = {}
    end
    if type(SocialCentralCharDB.keepTracking) ~= "table" then
        SocialCentralCharDB.keepTracking = { kept = {}, seeded = false }
    end
    if type(SocialCentralCharDB.lootTrackerSession) ~= "table" then
        SocialCentralCharDB.lootTrackerSession = { startedAt = time(), zone = "", groupSig = "SOLO", items = {}, byKey = {} }
    end
    if type(SocialCentralCharDB.utilityAlerts) ~= "table" then
        SocialCentralCharDB.utilityAlerts = { acceptedItemQuests = {} }
    elseif type(SocialCentralCharDB.utilityAlerts.acceptedItemQuests) ~= "table" then
        SocialCentralCharDB.utilityAlerts.acceptedItemQuests = {}
    end
    ApplyDefaults(SocialCentralDB, DEFAULTS)
    if SocialCentralDB.settings and SocialCentralDB.settings.spotterV2Migrated ~= true then
        -- One-time upgrade from previously deactivated 0.2.7 Target Radar defaults; user toggles persist afterwards.
        SocialCentralDB.settings.spotterEnabled = true
        SocialCentralDB.settings.spotterAutoShowHUD = true
        SocialCentralDB.settings.spotterPromptAnswered = true
        SocialCentralDB.settings.spotterV2Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.friendAlertAllMigrated ~= true then
        -- Upgrade v0.2.9 default "favorites" -> "all" once so login toasts appear unless user mutes/disables manually.
        if SocialCentralDB.settings.friendOnlineAlertMode == "favorites" then
            SocialCentralDB.settings.friendOnlineAlertMode = "all"
        end
        if SocialCentralDB.settings.friendOnlineAlertToast == nil then
            SocialCentralDB.settings.friendOnlineAlertToast = true
        end
        if type(SocialCentralDB.settings.alerts) == "table" and SocialCentralDB.settings.alerts.toast == nil then
            SocialCentralDB.settings.alerts.toast = true
        end
        SocialCentralDB.settings.friendAlertAllMigrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.msgPreviewDefault6Migrated ~= true then
        if SocialCentralDB.settings.msgPreviewDuration == 5 then
            SocialCentralDB.settings.msgPreviewDuration = 6
        end
        SocialCentralDB.settings.msgPreviewDefault6Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.chatSoundCooldownDefault6Migrated ~= true then
        if SocialCentralDB.settings.chatSoundCooldown == 3 then
            SocialCentralDB.settings.chatSoundCooldown = 6
        end
        SocialCentralDB.settings.chatSoundCooldownDefault6Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.toastBelowChatMigrated ~= true then
        if type(SocialCentralDB.windowPositions) == "table" then
            SocialCentralDB.windowPositions["notification_toast"] = nil
        end
        SocialCentralDB.settings.toastBelowChatMigrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.focusUpgradeV1Migrated ~= true then
        if SocialCentralDB.settings.addonMsgToast == true then
            SocialCentralDB.settings.addonMsgToast = false
        end
        if SocialCentralDB.settings.msgPreviewSilenceCombat == false then
            SocialCentralDB.settings.msgPreviewSilenceCombat = true
        end
        SocialCentralDB.settings.msgPreviewPromptAnswered = true
        SocialCentralDB.settings.focusUpgradeV1Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.quickReplyNotifyRaidMigrated ~= true then
        if SocialCentralDB.settings.quickReplyNotifyRaid == false then
            SocialCentralDB.settings.quickReplyNotifyRaid = true
        end
        SocialCentralDB.settings.quickReplyNotifyRaidMigrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.quickReplyAlwaysShowV1Migrated ~= true then
        SocialCentralDB.settings.quickReplyAutoClose = false
        SocialCentralDB.settings.quickReplyIdleFade = true
        if tonumber(SocialCentralDB.settings.quickReplyFadeDelay) == nil then
            SocialCentralDB.settings.quickReplyFadeDelay = 15
        end
        SocialCentralDB.settings.quickReplyFadeInCombat = false
        SocialCentralDB.settings.quickReplyAlwaysShowV1Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.quickReplyFade15Migrated ~= true then
        if tonumber(SocialCentralDB.settings.quickReplyFadeDelay) == 30 then
            SocialCentralDB.settings.quickReplyFadeDelay = 15
        end
        SocialCentralDB.settings.quickReplyFade15Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.chatOfficialMinimalV1Migrated ~= true then
        if SocialCentralDB.settings.chatVisualStyle == nil then
            SocialCentralDB.settings.chatVisualStyle = "official"
        end
        SocialCentralDB.settings.quickReplyShowPingsBar = false
        SocialCentralDB.settings.chatOfficialMinimalV1Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.chatOfficialTranslucentV2Migrated ~= true then
        SocialCentralDB.settings.chatOfficialTranslucentV2Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.chatTransparencyDefaultsV3Migrated ~= true then
        SocialCentralDB.settings.chatTransparencyDefaultsV3Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.chatTransparencySplitV4Migrated ~= true then
        if SocialCentralDB.settings.quickReplyModernIdleFade == nil then
            SocialCentralDB.settings.quickReplyModernIdleFade = true
        end
        if tonumber(SocialCentralDB.settings.quickReplyModernActiveAlpha) == nil then
            SocialCentralDB.settings.quickReplyModernActiveAlpha = 100
        end
        if tonumber(SocialCentralDB.settings.quickReplyModernInactiveAlpha) == nil then
            SocialCentralDB.settings.quickReplyModernInactiveAlpha = 50
        end
        if tonumber(SocialCentralDB.settings.quickReplyModernFadeDelay) == nil then
            SocialCentralDB.settings.quickReplyModernFadeDelay = 15
        end
        if tonumber(SocialCentralDB.settings.quickReplyActiveAlpha) == 100 then
            SocialCentralDB.settings.quickReplyActiveAlpha = 35
        end
        if tonumber(SocialCentralDB.settings.quickReplyInactiveAlpha) == 50 then
            SocialCentralDB.settings.quickReplyInactiveAlpha = -1
        end
        if tonumber(SocialCentralDB.settings.quickReplyFadeDelay) == 15 then
            SocialCentralDB.settings.quickReplyFadeDelay = 5
        end
        SocialCentralDB.settings.chatTransparencySplitV4Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.lfgFilterCenterRoleResetV1 ~= true then
        if SocialCentralDB.settings.lfgBrowseRole == "MINE" then
            SocialCentralDB.settings.lfgBrowseRole = "ALL"
        end
        if SocialCentralDB.settings.lfgBrowseRoleV2 == "MINE" then
            SocialCentralDB.settings.lfgBrowseRoleV2 = "ALL"
        end
        if SocialCentralCharDB and type(SocialCentralCharDB.settings) == "table" then
            if SocialCentralCharDB.settings.lfgBrowseRole == "MINE" then
                SocialCentralCharDB.settings.lfgBrowseRole = "ALL"
            end
            if SocialCentralCharDB.settings.lfgBrowseRoleV2 == "MINE" then
                SocialCentralCharDB.settings.lfgBrowseRoleV2 = "ALL"
            end
        end
        SocialCentralDB.settings.lfgFilterCenterRoleResetV1 = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.volatileMemCapsV1Migrated ~= true then
        local st = SocialCentralDB.settings
        if tonumber(st.chatHistoryLimit) and (st.chatHistoryLimit > 500 or st.chatHistoryLimit == 300) then
            st.chatHistoryLimit = (st.chatHistoryLimit > 500) and 500 or 200
        end
        if tonumber(st.guildChatHistoryLimit) and st.guildChatHistoryLimit >= 300 then
            st.guildChatHistoryLimit = (st.guildChatHistoryLimit > 300) and 300 or 200
        end
        if tonumber(st.generalChatHistoryLimit) and st.generalChatHistoryLimit > 200 then
            st.generalChatHistoryLimit = 150
        end
        if tonumber(st.clanRosterHistoryLimit) and (st.clanRosterHistoryLimit > 200 or st.clanRosterHistoryLimit == 150) then
            st.clanRosterHistoryLimit = (st.clanRosterHistoryLimit > 200) and 200 or 60
        end
        st.historyLimitsExpandedV2Migrated = true
        st.volatileMemCapsV1Migrated = true
    end
    if SocialCentralDB.settings and SocialCentralDB.settings.lootRollHideOfficialV1Migrated ~= true then
        SocialCentralDB.settings.lootRollHideOfficial = true
        SocialCentralDB.settings.lootRollWinnerBanner = false
        SocialCentralDB.settings.lootRollHideOfficialV1Migrated = true
    end
    MigrateMinimapQuickReplyDefault(SocialCentralDB.settings)
    ns._accountSettings = SocialCentralDB.settings
    if SocialCentralCharDB.useCharProfile == true then
        if type(SocialCentralCharDB.settings) ~= "table" then
            SocialCentralCharDB.settings = DeepCopyValue(ns._accountSettings or DEFAULTS.settings)
        else
            ApplyDefaults(SocialCentralCharDB.settings, ns._accountSettings or DEFAULTS.settings, USER_MAP_SETTING_KEYS)
            if SocialCentralCharDB.settings.msgPreviewDefault6Migrated ~= true then
                if SocialCentralCharDB.settings.msgPreviewDuration == 5 then
                    SocialCentralCharDB.settings.msgPreviewDuration = 6
                end
                SocialCentralCharDB.settings.msgPreviewDefault6Migrated = true
            end
            if SocialCentralCharDB.settings.chatSoundCooldownDefault6Migrated ~= true then
                if SocialCentralCharDB.settings.chatSoundCooldown == 3 then
                    SocialCentralCharDB.settings.chatSoundCooldown = 6
                end
                SocialCentralCharDB.settings.chatSoundCooldownDefault6Migrated = true
            end
            if SocialCentralCharDB.settings.focusUpgradeV1Migrated ~= true then
                if SocialCentralCharDB.settings.addonMsgToast == true then
                    SocialCentralCharDB.settings.addonMsgToast = false
                end
                if SocialCentralCharDB.settings.msgPreviewSilenceCombat == false then
                    SocialCentralCharDB.settings.msgPreviewSilenceCombat = true
                end
                SocialCentralCharDB.settings.msgPreviewPromptAnswered = true
                SocialCentralCharDB.settings.focusUpgradeV1Migrated = true
            end
            if SocialCentralCharDB.settings.quickReplyNotifyRaidMigrated ~= true then
                if SocialCentralCharDB.settings.quickReplyNotifyRaid == false then
                    SocialCentralCharDB.settings.quickReplyNotifyRaid = true
                end
                SocialCentralCharDB.settings.quickReplyNotifyRaidMigrated = true
            end
            if SocialCentralCharDB.settings.quickReplyAlwaysShowV1Migrated ~= true then
                SocialCentralCharDB.settings.quickReplyAutoClose = false
                SocialCentralCharDB.settings.quickReplyIdleFade = true
                if tonumber(SocialCentralCharDB.settings.quickReplyFadeDelay) == nil then
                    SocialCentralCharDB.settings.quickReplyFadeDelay = 15
                end
                SocialCentralCharDB.settings.quickReplyFadeInCombat = false
                SocialCentralCharDB.settings.quickReplyAlwaysShowV1Migrated = true
            end
            if SocialCentralCharDB.settings.quickReplyFade15Migrated ~= true then
                if tonumber(SocialCentralCharDB.settings.quickReplyFadeDelay) == 30 then
                    SocialCentralCharDB.settings.quickReplyFadeDelay = 15
                end
                SocialCentralCharDB.settings.quickReplyFade15Migrated = true
            end
            if SocialCentralCharDB.settings.chatOfficialMinimalV1Migrated ~= true then
                if SocialCentralCharDB.settings.chatVisualStyle == nil then
                    SocialCentralCharDB.settings.chatVisualStyle = "official"
                end
                SocialCentralCharDB.settings.quickReplyShowPingsBar = false
                SocialCentralCharDB.settings.chatOfficialMinimalV1Migrated = true
            end
            if SocialCentralCharDB.settings.chatOfficialTranslucentV2Migrated ~= true then
                SocialCentralCharDB.settings.chatOfficialTranslucentV2Migrated = true
            end
            if SocialCentralCharDB.settings.chatTransparencyDefaultsV3Migrated ~= true then
                SocialCentralCharDB.settings.chatTransparencyDefaultsV3Migrated = true
            end
            if SocialCentralCharDB.settings.chatTransparencySplitV4Migrated ~= true then
                if SocialCentralCharDB.settings.quickReplyModernIdleFade == nil then
                    SocialCentralCharDB.settings.quickReplyModernIdleFade = true
                end
                if tonumber(SocialCentralCharDB.settings.quickReplyModernActiveAlpha) == nil then
                    SocialCentralCharDB.settings.quickReplyModernActiveAlpha = 100
                end
                if tonumber(SocialCentralCharDB.settings.quickReplyModernInactiveAlpha) == nil then
                    SocialCentralCharDB.settings.quickReplyModernInactiveAlpha = 50
                end
                if tonumber(SocialCentralCharDB.settings.quickReplyModernFadeDelay) == nil then
                    SocialCentralCharDB.settings.quickReplyModernFadeDelay = 15
                end
                if tonumber(SocialCentralCharDB.settings.quickReplyActiveAlpha) == 100 then
                    SocialCentralCharDB.settings.quickReplyActiveAlpha = 35
                end
                if tonumber(SocialCentralCharDB.settings.quickReplyInactiveAlpha) == 50 then
                    SocialCentralCharDB.settings.quickReplyInactiveAlpha = -1
                end
                if tonumber(SocialCentralCharDB.settings.quickReplyFadeDelay) == 15 then
                    SocialCentralCharDB.settings.quickReplyFadeDelay = 5
                end
                SocialCentralCharDB.settings.chatTransparencySplitV4Migrated = true
            end
            if SocialCentralCharDB.settings.lfgFilterCenterRoleResetV1 ~= true then
                if SocialCentralCharDB.settings.lfgBrowseRole == "MINE" then
                    SocialCentralCharDB.settings.lfgBrowseRole = "ALL"
                end
                if SocialCentralCharDB.settings.lfgBrowseRoleV2 == "MINE" then
                    SocialCentralCharDB.settings.lfgBrowseRoleV2 = "ALL"
                end
                SocialCentralCharDB.settings.lfgFilterCenterRoleResetV1 = true
            end
            if SocialCentralCharDB.settings.volatileMemCapsV1Migrated ~= true then
                local cst = SocialCentralCharDB.settings
                if tonumber(cst.chatHistoryLimit) and (cst.chatHistoryLimit > 500 or cst.chatHistoryLimit == 300) then
                    cst.chatHistoryLimit = (cst.chatHistoryLimit > 500) and 500 or 200
                end
                if tonumber(cst.guildChatHistoryLimit) and cst.guildChatHistoryLimit >= 300 then
                    cst.guildChatHistoryLimit = (cst.guildChatHistoryLimit > 300) and 300 or 200
                end
                if tonumber(cst.generalChatHistoryLimit) and cst.generalChatHistoryLimit > 200 then
                    cst.generalChatHistoryLimit = 150
                end
                if tonumber(cst.clanRosterHistoryLimit) and (cst.clanRosterHistoryLimit > 200 or cst.clanRosterHistoryLimit == 150) then
                    cst.clanRosterHistoryLimit = (cst.clanRosterHistoryLimit > 200) and 200 or 60
                end
                cst.historyLimitsExpandedV2Migrated = true
                cst.volatileMemCapsV1Migrated = true
            end
            if SocialCentralCharDB.settings.lootRollHideOfficialV1Migrated ~= true then
                SocialCentralCharDB.settings.lootRollHideOfficial = true
                SocialCentralCharDB.settings.lootRollWinnerBanner = false
                SocialCentralCharDB.settings.lootRollHideOfficialV1Migrated = true
            end
            MigrateMinimapQuickReplyDefault(SocialCentralCharDB.settings)
        end
        SocialCentralDB.settings = SocialCentralCharDB.settings
    end
    ns.db = SocialCentralDB
    ns.charDb = SocialCentralCharDB
    SyncAccountWideTutorialFlags()
    ns.UnregisterEvent(boot, "ADDON_LOADED")
end)

function ns:IsCharProfileEnabled()
    return (SocialCentralCharDB and SocialCentralCharDB.useCharProfile == true) or false
end

function ns:SetCharProfileEnabled(enabled)
    SocialCentralCharDB = SocialCentralCharDB or {}
    local useChar = enabled and true or false
    SocialCentralCharDB.useCharProfile = useChar
    if useChar then
        if type(SocialCentralCharDB.settings) ~= "table" or next(SocialCentralCharDB.settings) == nil then
            SocialCentralCharDB.settings = DeepCopyValue(ns._accountSettings or DEFAULTS.settings)
        else
            ApplyDefaults(SocialCentralCharDB.settings, ns._accountSettings or DEFAULTS.settings, USER_MAP_SETTING_KEYS)
        end
        if ns.db then
            ns.db.settings = SocialCentralCharDB.settings
        end
    else
        if ns.db and ns._accountSettings then
            ns.db.settings = ns._accountSettings
        end
    end
    SyncRuntimeProfileVisuals()
end

function ns:CopyAccountSettingsToChar()
    if not ns:IsCharProfileEnabled() then
        return false
    end
    SocialCentralCharDB = SocialCentralCharDB or {}
    local src = ns._accountSettings or DEFAULTS.settings
    SocialCentralCharDB.settings = DeepCopyValue(src)
    ApplyDefaults(SocialCentralCharDB.settings, DEFAULTS.settings, USER_MAP_SETTING_KEYS)
    if ns.db then
        ns.db.settings = SocialCentralCharDB.settings
    end
    SyncAccountWideTutorialFlags()
    SyncRuntimeProfileVisuals()
    return true
end

function ns:ResetCurrentSettingsToDefaults()
    if ns.db and ns.db.settings and ns.db.settings.hideBlizzardBNetToasts == true and ns.Social and ns.Social.SetHideBlizzardBNetToasts then
        pcall(ns.Social.SetHideBlizzardBNetToasts, ns.Social, false, false)
    end
    local fresh = DeepCopyValue(DEFAULTS.settings)
    -- Keep one-time legacy migrations marked complete so user choices after a reset are never reverted on reload.
    fresh.spotterV2Migrated = true
    fresh.friendAlertAllMigrated = true
    fresh.msgPreviewDefault6Migrated = true
    fresh.chatSoundCooldownDefault6Migrated = true
    fresh.toastBelowChatMigrated = true
    fresh.focusUpgradeV1Migrated = true
    fresh.quickReplyNotifyRaidMigrated = true
    fresh.quickReplyAlwaysShowV1Migrated = true
    fresh.quickReplyFade15Migrated = true
    fresh.lfgFilterCenterRoleResetV1 = true
    fresh.historyLimitsExpandedV2Migrated = true
    fresh.lootRollHideOfficialV1Migrated = true
    fresh.minimapQuickReplyDefaultV1Migrated = true
    fresh.chatOfficialMinimalV1Migrated = true
    fresh.chatOfficialTranslucentV2Migrated = true
    fresh.chatTransparencyDefaultsV3Migrated = true
    fresh.chatTransparencySplitV4Migrated = true
    fresh.welcomeMenuShown = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("welcomeMenuShown")) and true or false
    if SocialCentralDB and type(SocialCentralDB.settings) == "table" then
        SocialCentralDB.settings.tutorialDismissAll = false
    end
    if SocialCentralCharDB and type(SocialCentralCharDB.settings) == "table" then
        SocialCentralCharDB.settings.tutorialDismissAll = false
    end
    if type(ns._accountSettings) == "table" then
        ns._accountSettings.tutorialDismissAll = false
    end
    if ns:IsCharProfileEnabled() then
        SocialCentralCharDB = SocialCentralCharDB or {}
        SocialCentralCharDB.settings = fresh
        if SocialCentralDB then
            SocialCentralDB.settings = SocialCentralCharDB.settings
        end
        if ns.db then
            ns.db.settings = SocialCentralCharDB.settings
        end
    else
        if SocialCentralDB then
            SocialCentralDB.settings = fresh
        end
        ns._accountSettings = fresh
        if ns.db then
            ns.db.settings = fresh
        end
    end
    SyncAccountWideTutorialFlags()
    SyncRuntimeProfileVisuals()
    return true
end

ns.RegisterEvent(boot, "PLAYER_LOGOUT", function()
    if ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive() then
        pcall(ns.DemoShowcase.Clear, ns.DemoShowcase, true)
    end
    SyncAccountWideTutorialFlags()
    if ns._accountSettings and SocialCentralDB then
        SocialCentralDB.settings = ns._accountSettings
    end
end)

ns.RegisterEvent(boot, "PLAYER_LOGIN", function()
    if ns.Store and ns.Store.NormalizeLegacyRealmScopes then
        pcall(ns.Store.NormalizeLegacyRealmScopes, ns.Store)
    end
    if ns.Store and ns.Store.MigrateLegacyFavorites then
        pcall(ns.Store.MigrateLegacyFavorites, ns.Store)
    end
    for _, mod in ipairs(ns.modules) do
        if type(mod.Init) == "function" then
            local ok, err = pcall(mod.Init, mod)
            if not ok and geterrorhandler then geterrorhandler()(err) end
        end
    end

    SLASH_SOCIALCENTRAL1 = "/sc"
    SLASH_SOCIALCENTRAL2 = "/socialcentral"
    SlashCmdList.SOCIALCENTRAL = HandleSlash

    SLASH_SOCIALCENTRAL_AL1 = "/al"
    SLASH_SOCIALCENTRAL_AL2 = "/ali"
    SLASH_SOCIALCENTRAL_AL3 = "/ally"
    SLASH_SOCIALCENTRAL_AL4 = "/alianca"
    SLASH_SOCIALCENTRAL_AL5 = "/aliança"
    SLASH_SOCIALCENTRAL_AL6 = "/alianza"
    SlashCmdList.SOCIALCENTRAL_AL = function(msg)
        local text = msg and msg:match("^%s*(.-)%s*$") or ""
        HandleSlash("al " .. text)
    end

    SLASH_SOCIALCENTRAL_SCHED1 = "/schedule"
    SLASH_SOCIALCENTRAL_SCHED2 = "/agendar"
    SLASH_SOCIALCENTRAL_SCHED3 = "/reminder"
    SLASH_SOCIALCENTRAL_SCHED4 = "/lembrete"
    SlashCmdList.SOCIALCENTRAL_SCHED = function(msg)
        local text = msg and msg:match("^%s*(.-)%s*$") or ""
        HandleSlash("schedule " .. text)
    end

    SLASH_SOCIALCENTRAL_LEAVEGROUP1 = "/leaveparty"
    SLASH_SOCIALCENTRAL_LEAVEGROUP2 = "/leavegroup"
    SLASH_SOCIALCENTRAL_LEAVEGROUP3 = "/sairgrupo"
    SLASH_SOCIALCENTRAL_LEAVEGROUP4 = "/salirgrupo"
    SlashCmdList.SOCIALCENTRAL_LEAVEGROUP = function()
        if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
            return
        end
        if ns.Compat and ns.Compat.IsInGroup and not ns.Compat.IsInGroup() then
            ns:Print("%s", L["You are not in a group."])
            return
        end
        if ns.Compat and ns.Compat.LeaveGroup then
            ns.Compat.LeaveGroup()
        end
    end

    if not (_G.hash_SlashCmdList and _G.hash_SlashCmdList["/COMANDOS"]) then
        SLASH_SOCIALCENTRAL_COMMANDS1 = "/comandos"
        SlashCmdList.SOCIALCENTRAL_COMMANDS = function()
            HandleSlash("commands")
        end
    end

    if not (_G.hash_SlashCmdList and _G.hash_SlashCmdList["/RL"]) then
        SLASH_SOCIALCENTRAL_RL1 = "/rl"
        SlashCmdList.SOCIALCENTRAL_RL = function()
            if _G.ReloadUI then
                _G.ReloadUI()
            elseif _G.C_UI and _G.C_UI.Reload then
                _G.C_UI.Reload()
            end
        end
    end

    if ns.Settings and ns.Settings.Register then
        pcall(ns.Settings.Register, ns.Settings)
    end
    if ns.Minimap and ns.Minimap.Update then
        pcall(ns.Minimap.Update, ns.Minimap)
    end

    if ns.SetupOfficialChatConfigToggle then
        ns:SetupOfficialChatConfigToggle()
    end
    if ns.Compat and ns.Compat.InitFocusWatcher then
        pcall(ns.Compat.InitFocusWatcher)
    end
    ns._bootScopeKey = ns.Compat and ns.Compat.ScopeKey and ns.Compat.ScopeKey() or nil

    ns.UnregisterEvent(boot, "PLAYER_LOGIN")
end)

local officialChatToggleHooked = false
local officialChatConfigBtn = nil
local officialChatToggleWatcher = false

local function IsOfficialChatConfigToggleAllowed()
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return false
    end
    if ns.Compat and ns.Compat.IsAddonModuleLoaded and not ns.Compat.IsAddonModuleLoaded("chat") then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and (s.embedOfficialChat == false or s.moduleChatEnabled == false) then
        return false
    end
    return true
end

local function RefreshOfficialChatToggleState()
    local btn = officialChatConfigBtn
    local cfg = _G.ChatConfigFrame
    if not IsOfficialChatConfigToggleAllowed() then
        if btn then btn:Hide() end
        return
    end
    if not (btn and cfg and cfg:IsShown()) then
        if btn then btn:Hide() end
        return
    end
    local chatFrame = cfg.chatFrame or _G.SELECTED_CHAT_FRAME or _G.DEFAULT_CHAT_FRAME
    local chatID = (chatFrame and chatFrame.GetID and tonumber(chatFrame:GetID())) or 1
    if chatID < 1 or chatID > 10 then
        btn:Hide()
        return
    end
    btn._scChatID = chatID
    local tabLabel = (chatFrame and chatFrame.name and chatFrame.name ~= "") and tostring(chatFrame.name)
        or (GetChatWindowInfo and select(1, GetChatWindowInfo(chatID)))
        or tostring(chatID)
    local framesTbl = ns.db and ns.db.settings and ns.db.settings.addonChatFrames
    local checked
    if type(framesTbl) ~= "table" then
        checked = (chatID == 1)
    else
        checked = (framesTbl[chatID] == true)
    end
    btn:SetChecked(checked and true or false)
    if btn.Text then
        btn.Text:SetText(string.format(L["[SC] Addon Chat (%s)"], tabLabel))
    end
    btn:Show()
end

function ns:RefreshOfficialChatConfigToggle()
    RefreshOfficialChatToggleState()
end

function ns:SetupOfficialChatConfigToggle()
    if not officialChatToggleWatcher then
        officialChatToggleWatcher = true
        ns:On("SETTINGS_UPDATED", function()
            if IsOfficialChatConfigToggleAllowed() and not officialChatToggleHooked then
                ns:SetupOfficialChatConfigToggle()
            else
                RefreshOfficialChatToggleState()
            end
        end)
    end
    if not IsOfficialChatConfigToggleAllowed() then
        if officialChatConfigBtn then
            officialChatConfigBtn:Hide()
        end
        return false
    end
    if officialChatToggleHooked then
        RefreshOfficialChatToggleState()
        return true
    end
    local cfg = _G.ChatConfigFrame
    if not cfg then
        if not self._scWaitingBlizzChatConfig then
            self._scWaitingBlizzChatConfig = true
            local waitHost = {}
            ns.RegisterEvent(waitHost, "ADDON_LOADED", function(_, _, loaded)
                if loaded == "Blizzard_ChatConfig" or _G.ChatConfigFrame then
                    ns.UnregisterEvent(waitHost, "ADDON_LOADED")
                    ns:SetupOfficialChatConfigToggle()
                end
            end)
        end
        return false
    end

    officialChatToggleHooked = true
    -- Standalone non-secure CheckButton attached cleanly onto ChatConfigFrame (never mutates Blizzard's CHAT_CONFIG_CHAT_LEFT secure arrays).
    if not officialChatConfigBtn and not (InCombatLockdown and InCombatLockdown()) then
        local btn = CreateFrame("CheckButton", "SocialCentralOfficialChatTabToggle", cfg, "UICheckButtonTemplate")
        btn:SetSize(22, 22)
        if _G.ChatConfigFrameDefaultButton then
            btn:SetPoint("LEFT", _G.ChatConfigFrameDefaultButton, "RIGHT", 16, 0)
        else
            btn:SetPoint("BOTTOM", cfg, "BOTTOM", -40, 14)
        end
        local txt = btn.Text or _G[btn:GetName() .. "Text"]
        if txt then
            btn.Text = txt
            txt:SetFontObject(GameFontNormalSmall)
            txt:SetTextColor(0.35, 0.78, 1.0)
            txt:ClearAllPoints()
            txt:SetPoint("LEFT", btn, "RIGHT", 3, 0)
            txt:SetText(L["[SC] Addon Chat"])
        end
        btn:SetScript("OnClick", function(self)
            local cid = self._scChatID or 1
            if ns.db and ns.db.settings then
                if type(ns.db.settings.addonChatFrames) ~= "table" then
                    ns.db.settings.addonChatFrames = { [1] = true }
                end
                ns.db.settings.addonChatFrames[cid] = self:GetChecked() and true or false
                ns:Emit("SETTINGS_UPDATED")
            end
        end)
        btn:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["SocialCentral Addon Chat Display"], 0.35, 0.78, 1.0)
            GameTooltip:AddLine(L["Show direct & room [SC] addon messages inside this Blizzard chat tab immediately as they arrive or are sent."], 0.85, 0.88, 0.92, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        officialChatConfigBtn = btn
    end

    if cfg.HookScript then
        cfg:HookScript("OnShow", RefreshOfficialChatToggleState)
    end
    if type(_G.ChatConfig_UpdateCheckboxes) == "function" then
        hooksecurefunc("ChatConfig_UpdateCheckboxes", RefreshOfficialChatToggleState)
    end
    RefreshOfficialChatToggleState()
    return true
end

local lastIdleGcAt = 0
local lastFullCacheTrimAt = 0
local idleGcQueued = false
local idleMaintTimerStarted = false
local idleGcBurstRemaining = 0
local idleGcBurstPending = false

local function RunIdleGcBurstSlice()
    idleGcBurstPending = false
    if idleGcBurstRemaining <= 0 then
        return
    end
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        idleGcBurstRemaining = 0
        return
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        idleGcBurstRemaining = 0
        return
    end
    if type(collectgarbage) == "function" then
        local slice = math.max(20, math.min(60, idleGcBurstRemaining))
        idleGcBurstRemaining = math.max(0, idleGcBurstRemaining - slice)
        lastIdleGcAt = (GetTime and GetTime()) or lastIdleGcAt
        pcall(collectgarbage, "step", slice)
    else
        idleGcBurstRemaining = 0
        return
    end
    if idleGcBurstRemaining > 0 and C_Timer and C_Timer.After then
        idleGcBurstPending = true
        C_Timer.After(0.6, RunIdleGcBurstSlice)
    end
end

-- Hard structural memory budget (zero global collectgarbage("count") polling).
local EST_DATA_SOFT_KB = 6144   -- >= 6 MB estimated addon data triggers aggressive cache/history eviction
local EST_DATA_HARD_KB = 8192   -- >= 8 MB triggers aggressive eviction + gentle sliced GC burst

function ns:EstimateAddonMemoryKB()
    local bytes = 0
    if ns.Chat then
        bytes = bytes + (tonumber(ns.Chat._savedTextBytes) or 0)
        if type(ns.Chat.threads) == "table" then
            for _, t in pairs(ns.Chat.threads) do
                if type(t) == "table" then
                    bytes = bytes + 512
                    if type(t.messages) == "table" then
                        bytes = bytes + (#t.messages * 900)
                    end
                end
            end
        end
        bytes = bytes + ((tonumber(ns.Chat._combatLogCount) or 0) * 600)
        bytes = bytes + ((tonumber(ns.Chat._worldLogCount) or 0) * 600)
        bytes = bytes + ((tonumber(ns.Chat._addonLogCount) or 0) * 600)
        if type(ns.Chat.filteredChatLog) == "table" then
            bytes = bytes + (#ns.Chat.filteredChatLog * 700)
        end
    end
    local db = SocialCentralDB
    if type(db) == "table" then
        if type(db.dungeonHistory) == "table" then
            bytes = bytes + (#db.dungeonHistory * 14000)
        end
        if type(db.lootRollHistory) == "table" then
            bytes = bytes + (#db.lootRollHistory * 3200)
        end
        if type(db.itemCatalog) == "table" then
            local ic = 0
            for _ in pairs(db.itemCatalog) do ic = ic + 1 end
            bytes = bytes + (ic * 160)
        end
        if type(db.recipeCatalog) == "table" then
            local rc = 0
            for _ in pairs(db.recipeCatalog) do rc = rc + 1 end
            bytes = bytes + (rc * 220)
        end
        if type(db.socialMemory) == "table" then
            for _, sc in pairs(db.socialMemory) do
                if type(sc) == "table" then
                    for _, rec in pairs(sc) do
                        if type(rec) == "table" then
                            bytes = bytes + 600 + ((type(rec.events) == "table" and #rec.events or 0) * 480)
                        end
                    end
                end
            end
        end
        if type(db.tradeHistory) == "table" then
            for _, sc in pairs(db.tradeHistory) do
                if type(sc) == "table" then
                    bytes = bytes + (#sc * 1800)
                end
            end
        end
        if type(db.clan) == "table" then
            for _, bkt in pairs(db.clan) do
                if type(bkt) == "table" then
                    if type(bkt.rosterHistory) == "table" then
                        bytes = bytes + (#bkt.rosterHistory * 600)
                    end
                    if type(bkt.rosterSnapshot) == "table" and type(bkt.rosterSnapshot.packed) == "string" then
                        bytes = bytes + #bkt.rosterSnapshot.packed + 64
                    end
                end
            end
        end
        if type(db.pvpKoS) == "table" then
            for _, sc in pairs(db.pvpKoS) do
                if type(sc) == "table" then
                    for _ in pairs(sc) do
                        bytes = bytes + 240
                    end
                end
            end
        end
    end
    local cdb = SocialCentralCharDB
    if type(cdb) == "table" and type(cdb.chatRollSessions) == "table" then
        bytes = bytes + (#cdb.chatRollSessions * 8000)
    end
    return math.floor(bytes / 1024)
end

function ns:RunMemoryMaintenance(stepBudget, skipCacheTrim, hardTrim)
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        return false
    end
    local monoNow = (GetTime and GetTime()) or 0
    local shouldTrim = hardTrim or ((not skipCacheTrim) and (lastFullCacheTrimAt == 0 or (monoNow - lastFullCacheTrimAt) >= 20.0))
    local estKB = 0
    local effectiveHard = (hardTrim == true)
    if shouldTrim then
        lastFullCacheTrimAt = monoNow
        estKB = self:EstimateAddonMemoryKB()
        if estKB >= EST_DATA_SOFT_KB then
            effectiveHard = true
        end
        if ns.Compat and ns.Compat.TrimMemoryCaches then
            pcall(ns.Compat.TrimMemoryCaches, effectiveHard)
        end
        if ns.Store and ns.Store.TrimRuntimeCaches then
            pcall(ns.Store.TrimRuntimeCaches, ns.Store, effectiveHard)
        end
        if ns.Chat and ns.Chat.TrimRuntimeMemory then
            pcall(ns.Chat.TrimRuntimeMemory, ns.Chat, effectiveHard)
        end
        if ns.Spotter and ns.Spotter.TrimRuntimeCaches then
            pcall(ns.Spotter.TrimRuntimeCaches, ns.Spotter, effectiveHard)
        end
        if ns.Clan and ns.Clan.TrimRuntimeCaches then
            pcall(ns.Clan.TrimRuntimeCaches, ns.Clan, effectiveHard)
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.TrimBrowseCaches then
            pcall(ns.LFGFrameTab.TrimBrowseCaches, ns.LFGFrameTab, effectiveHard)
        end
        if ns.Alts and ns.Alts.TrimRuntimeCaches then
            pcall(ns.Alts.TrimRuntimeCaches, ns.Alts, effectiveHard)
        end
        if ns.Nearby and ns.Nearby.TrimRuntimeCaches then
            pcall(ns.Nearby.TrimRuntimeCaches, ns.Nearby, effectiveHard)
        end
        if ns.WorldChatBubbles and ns.WorldChatBubbles.TrimRuntimeCaches then
            pcall(ns.WorldChatBubbles.TrimRuntimeCaches, ns.WorldChatBubbles, effectiveHard)
        end
        if ns.Group and ns.Group.TrimRuntimeCaches then
            pcall(ns.Group.TrimRuntimeCaches, ns.Group, effectiveHard)
        end
        if ns.LootRoll and ns.LootRoll.TrimRuntimeCaches then
            pcall(ns.LootRoll.TrimRuntimeCaches, ns.LootRoll, effectiveHard)
        end
        if ns.LootTracker and ns.LootTracker.TrimRuntimeCaches then
            pcall(ns.LootTracker.TrimRuntimeCaches, ns.LootTracker, effectiveHard)
        end
        if ns.SocialMemory and ns.SocialMemory.TrimRuntimeCaches then
            pcall(ns.SocialMemory.TrimRuntimeCaches, ns.SocialMemory, effectiveHard)
        end
        if ns.UtilityAlerts and ns.UtilityAlerts.TrimRuntimeCaches then
            pcall(ns.UtilityAlerts.TrimRuntimeCaches, ns.UtilityAlerts, effectiveHard)
        end
        if ns.Social and ns.Social.TrimRuntimeCaches then
            pcall(ns.Social.TrimRuntimeCaches, ns.Social, effectiveHard)
        end
        if ns.SkillCombo and ns.SkillCombo.TrimRuntimeCaches then
            pcall(ns.SkillCombo.TrimRuntimeCaches, ns.SkillCombo, effectiveHard)
        end
        if ns.Theme and ns.Theme.TrimRuntimeCaches then
            pcall(ns.Theme.TrimRuntimeCaches, ns.Theme, effectiveHard)
        end
        if ns.QuickReply and ns.QuickReply.TrimRuntimeCaches then
            pcall(ns.QuickReply.TrimRuntimeCaches, ns.QuickReply, effectiveHard)
        end
        if ns.SocialPanels and ns.SocialPanels.TrimRuntimeCaches then
            pcall(ns.SocialPanels.TrimRuntimeCaches, ns.SocialPanels, effectiveHard)
        end
    end
    local budget = tonumber(stepBudget) or 0
    if budget <= 0 and estKB >= EST_DATA_HARD_KB then
        budget = 80
    end
    if budget > 0 and type(collectgarbage) == "function" and (lastIdleGcAt == 0 or (monoNow - lastIdleGcAt) >= 8.0) then
        lastIdleGcAt = monoNow
        local clampedTotal = math.min(240, budget)
        local firstSlice = math.max(20, math.min(60, clampedTotal))
        pcall(collectgarbage, "step", firstSlice)
        local rem = clampedTotal - firstSlice
        if rem > 0 and C_Timer and C_Timer.After then
            idleGcBurstRemaining = math.max(idleGcBurstRemaining, rem)
            if not idleGcBurstPending then
                idleGcBurstPending = true
                C_Timer.After(0.6, RunIdleGcBurstSlice)
            end
        end
    end
    return true
end

ns._runIdleGcFn = ns._runIdleGcFn or function()
    idleGcQueued = false
    ns:RunMemoryMaintenance(ns._queuedGcSteps or 0, ns._queuedGcSkipTrim == true)
end

function ns:RequestIdleGcStep(steps, delay, skipTrim)
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return
    end
    if not (C_Timer and C_Timer.After) then
        return
    end
    local now = (GetTime and GetTime()) or 0
    if lastIdleGcAt > 0 and (now - lastIdleGcAt) < 8.0 and skipTrim == true then
        return
    end
    local clamped = math.max(0, math.min(240, tonumber(steps) or 0))
    if idleGcQueued then
        if clamped > (ns._queuedGcSteps or 0) then
            ns._queuedGcSteps = clamped
        end
        if skipTrim == false then
            ns._queuedGcSkipTrim = false
        end
        return
    end
    idleGcQueued = true
    ns._queuedGcSteps = clamped
    ns._queuedGcSkipTrim = (skipTrim == true)
    C_Timer.After(tonumber(delay) or 1.2, ns._runIdleGcFn)
end

ns._memMaintHost = ns._memMaintHost or {}
ns.RegisterEvent(ns._memMaintHost, "PLAYER_REGEN_ENABLED", function()
    ns:RequestIdleGcStep(50, 2.5)
end)
ns.RegisterEvent(ns._memMaintHost, "ZONE_CHANGED_NEW_AREA", function()
    ns:RequestIdleGcStep(50, 2.0)
end)
ns.RegisterEvent(ns._memMaintHost, "PLAYER_CONTROL_GAINED", function()
    ns:RequestIdleGcStep(40, 2.0)
end)

ns.RegisterEvent(boot, "PLAYER_ENTERING_WORLD", function()
    ns.UnregisterEvent(boot, "PLAYER_ENTERING_WORLD")
    if not idleMaintTimerStarted and C_Timer and C_Timer.NewTicker then
        idleMaintTimerStarted = true
        if C_Timer.After then
            C_Timer.After(4.0, function()
                ns:RunMemoryMaintenance(240, false, false)
            end)
        end
        ns._idleMaintTicker = C_Timer.NewTicker(25.0, function()
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                return
            end
            local monoNow = (GetTime and GetTime()) or 0
            if lastFullCacheTrimAt > 0 and (monoNow - lastFullCacheTrimAt) < 22.0 then
                return
            end
            ns:RunMemoryMaintenance(0, false)
        end)
    end
    if ns.Compat and ns.Compat.InvalidateRealmCache then
        ns.Compat.InvalidateRealmCache()
    end
    if ns.Store and ns.Store.InvalidateScopeCaches then
        ns.Store:InvalidateScopeCaches()
    end
    local liveScope = ns.Compat and ns.Compat.ScopeKey and ns.Compat.ScopeKey() or nil
    if liveScope and liveScope ~= "" and liveScope ~= ns._bootScopeKey then
        ns._bootScopeKey = liveScope
        if ns.Store and ns.Store.NormalizeLegacyRealmScopes then
            pcall(ns.Store.NormalizeLegacyRealmScopes, ns.Store)
        end
        if ns.Chat and ns.Chat.LoadSavedHistory then
            local okHist, errHist = pcall(ns.Chat.LoadSavedHistory, ns.Chat)
            if not okHist and geterrorhandler then geterrorhandler()(errHist) end
        end
        if ns.Watchlist and ns.Watchlist.NormalizeStoredEntries then
            pcall(ns.Watchlist.NormalizeStoredEntries, ns.Watchlist)
        end
        if ns.db and ns.db.settings and not ns.db.settings.watchlistFalseProbeFixedV1 then
            ns.db.settings.watchlistFalseProbeFixedV1 = true
            local wlTbl = ns.Store and ns.Store.GetWatchlistTable and ns.Store:GetWatchlistTable()
            if type(wlTbl) == "table" then
                local nowCutoff = time() - 360
                for _, entry in pairs(wlTbl) do
                    if type(entry) == "table" and not entry.isSessionBNet then
                        entry._needsWhoEnrich = nil
                        local lastChk = tonumber(entry.lastCheckedAt) or tonumber(entry.checkedAt) or 0
                        if entry.source == "probe" and entry.status == "online" and lastChk <= nowCutoff then
                            entry.status = "unknown"
                            entry._expiredOnline = nil
                            entry._staleSettled = nil
                            entry.source = nil
                        end
                    end
                end
            end
        end
        if ns.db and ns.db.settings and not ns.db.settings.watchlistFalseProbeFixedV2 then
            ns.db.settings.watchlistFalseProbeFixedV2 = true
            local wlTbl = ns.Store and ns.Store.GetWatchlistTable and ns.Store:GetWatchlistTable()
            if type(wlTbl) == "table" then
                local nowCutoff = time() - 360
                for _, entry in pairs(wlTbl) do
                    if type(entry) == "table" and not entry.isSessionBNet then
                        entry._needsWhoEnrich = nil
                        local lastChk = tonumber(entry.lastCheckedAt) or tonumber(entry.checkedAt) or 0
                        if entry.source == "probe" and entry.status == "online" and lastChk <= nowCutoff then
                            entry.status = "unknown"
                            entry._expiredOnline = nil
                            entry._staleSettled = nil
                            entry.source = nil
                        end
                    end
                end
            end
        end
        for _, ev in ipairs({ "WATCHLIST_UPDATED", "CHAT_UPDATED", "SOCIAL_UPDATED", "CLAN_UPDATED" }) do
            ns:Emit(ev)
        end
    end
    if ns.Compat and ns.Compat.SyncRosterForeverNames then
        ns.Compat.SyncRosterForeverNames(false, true)
    end
    if not (ns.Compat and ns.Compat.IsAddonEnabled) or ns.Compat.IsAddonEnabled() then
        if ns.Theme and ns.Theme.RunFirstLoadOnboarding then
            ns.Theme:RunFirstLoadOnboarding()
        elseif ns.db and ns.db.settings and not ns.db.settings.themeChosen then
            local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
            if not inCombat and ns.Theme and ns.Theme.ShowThemeWelcomePicker then
                ns.Theme:ShowThemeWelcomePicker()
            end
        end
    end
end)

-- Addon Compartment integration (WoW: Forever / modern minimap menu).
function SocialCentral_OnAddonCompartmentClick(_, mouseInput)
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        if ns.Settings and ns.Settings.Open then
            ns.Settings:Open("overview")
        end
        return
    end
    local btnName = type(mouseInput) == "table" and mouseInput.buttonName or mouseInput
    if btnName == "RightButton" then
        if ns.Settings and ns.Settings.Toggle then
            ns.Settings:Toggle()
        elseif ns.Settings and ns.Settings.Open then
            ns.Settings:Open()
        end
        return
    end
    if ns.Minimap and ns.Minimap.PerformSmartLeftClick then
        ns.Minimap:PerformSmartLeftClick()
    elseif (not ns.Compat or not ns.Compat.IsMainWindowEnabled or ns.Compat.IsMainWindowEnabled()) and ns.UI and ns.UI.ShowHub then
        ns.UI:ShowHub()
    elseif ns.Settings and ns.Settings.Toggle then
        ns.Settings:Toggle()
    end
end

function SocialCentral_OnAddonCompartmentEnter(_, owner)
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
        GameTooltip:SetText("|cff58a6ffSocial|rCentral |cffff9b3d(" .. (L["Disabled"] or "Disabled") .. ")|r")
        GameTooltip:AddLine(L["SocialCentral is currently disabled inside the game. Click to open Settings and re-enable."], 0.85, 0.88, 0.92, true)
        GameTooltip:Show()
        return
    end
    if ns.Minimap and ns.Minimap.PopulateSummaryTooltip then
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
        ns.Minimap:PopulateSummaryTooltip(GameTooltip)
        GameTooltip:Show()
        return
    end
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("|cff58a6ffSocial|rCentral")
    GameTooltip:AddLine(L["Click to open SocialCentral."], 0.85, 0.88, 0.92, true)
    GameTooltip:Show()
end

function SocialCentral_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

local navRegenHost = {}
local pendingNavigation = nil
local pendingCombatTasks = {}
local pendingCombatTaskSeq = 0

--- Run a non-protected UI/UX callback right away outside combat, or defer silently once until combat ends.
function ns:RunAfterCombat(actionId, fn, noticeText)
    if type(fn) ~= "function" then return false end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if not inCombat then
        local ok, err = pcall(fn)
        if not ok and geterrorhandler then geterrorhandler()(err) end
        return ok
    end
    local key
    if actionId ~= nil and actionId ~= "" then
        key = tostring(actionId)
    else
        pendingCombatTaskSeq = pendingCombatTaskSeq + 1
        key = "task_" .. tostring(pendingCombatTaskSeq)
    end
    local alreadyQueued = (pendingCombatTasks[key] ~= nil)
    pendingCombatTasks[key] = fn
    if (not alreadyQueued) and type(noticeText) == "string" and noticeText ~= "" then
        ns:Print("%s", noticeText)
    end
    return false
end

local lodLoadedFlags = {}

--- Load an internal LoadOnDemand companion addon pack safely, initializing newly registered modules once.
function ns:IsLoDPackLoaded(folder)
    if type(folder) ~= "string" or folder == "" then
        return false
    end
    if lodLoadedFlags[folder] then
        return true
    end
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local okL, loaded = pcall(C_AddOns.IsAddOnLoaded, folder)
        if okL and loaded == true then
            lodLoadedFlags[folder] = true
            return true
        end
    end
    return false
end

function ns:LoadOnDemandModule(folder, callback, opts)
    if type(folder) ~= "string" or folder == "" then
        return false
    end
    opts = opts or {}
    if self:IsLoDPackLoaded(folder) then
        if type(callback) == "function" then
            local okCb, errCb = pcall(callback)
            if not okCb and geterrorhandler then geterrorhandler()(errCb) end
        end
        return true
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        local notice = (not opts.silent) and (L["Will open right after combat ends."]) or nil
        self:RunAfterCombat("lod:" .. folder .. (opts.queueKey or ""), function()
            ns:LoadOnDemandModule(folder, callback, opts)
        end, notice)
        return false
    end
    if not (C_AddOns and C_AddOns.LoadAddOn) then
        return false
    end
    local prevModCount = #ns.modules
    local okCall, loaded, reason = pcall(C_AddOns.LoadAddOn, folder)
    if (not okCall or not loaded) and reason == "DISABLED" and opts.autoEnable ~= false and C_AddOns.EnableAddOn then
        local rawP = nil
        if UnitName and ns.Safe and ns.Safe.String and ns.Safe.Call then
            rawP = ns.Safe.String(ns.Safe.Call(UnitName, "player"))
        elseif UnitName then
            local nm = UnitName("player")
            if (not issecretvalue or not issecretvalue(nm)) and type(nm) == "string" then
                rawP = nm
            end
        end
        if type(rawP) == "string" and rawP ~= "" then
            pcall(C_AddOns.EnableAddOn, folder, rawP)
        end
        pcall(C_AddOns.EnableAddOn, folder)
        okCall, loaded, reason = pcall(C_AddOns.LoadAddOn, folder)
    end
    if not okCall or not loaded then
        return false, reason
    end
    lodLoadedFlags[folder] = true
    for i = prevModCount + 1, #ns.modules do
        local mod = ns.modules[i]
        if type(mod) == "table" and type(mod.Init) == "function" then
            local okInit, errInit = pcall(mod.Init, mod)
            if not okInit and geterrorhandler then geterrorhandler()(errInit) end
        end
    end
    if type(callback) == "function" then
        local okCb, errCb = pcall(callback)
        if not okCb and geterrorhandler then geterrorhandler()(errCb) end
    end
    return true
end

--- Navigate to a SocialCentral module safely, deferring official Blizzard frame opens if currently in combat.
function ns:NavigateToModule(modName, opts)
    opts = opts or {}
    if (modName == "chat" or modName == "rooms") and ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("chat") then
        ns:PrintDisabledModuleNotice("overview", "windows")
        return false
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat and modName == "settings" then
        local alreadySame = (pendingNavigation and pendingNavigation.mod == modName)
        pendingNavigation = { mod = modName, opts = opts }
        if not alreadySame then
            ns:Print("%s", L["Will open right after combat ends."])
        end
        return false
    end

    if not inCombat then
        pendingNavigation = nil
    end
    if (opts.socialFilter or opts.socialSearch or opts.watchlistSearch ~= nil) and ns.UI and ns.UI.SetSocialNavigation then
        ns.UI:SetSocialNavigation(opts)
    end
    if (opts.chatFilter or opts.chatThreadKey or opts.threadKey) and ns.UI and ns.UI.SetChatNavigation then
        ns.UI:SetChatNavigation({
            chatFilter = opts.chatFilter,
            chatThreadKey = opts.chatThreadKey or opts.threadKey,
            focusInput = opts.focusInput == true,
        })
    end
    if (opts.altSubTab or opts.altBagSource or opts.altSearch ~= nil or opts.altAllAlts ~= nil or opts.altViewMode) and ns.UI and ns.UI.SetAltsNavigation then
        ns.UI:SetAltsNavigation(opts)
    end
    if opts.clanProfQuery ~= nil and ns.UI and ns.UI.SetClanProfessionQuery then
        ns.UI:SetClanProfessionQuery(opts.clanProfQuery)
    end
    if (opts.clanRightView == "browse" or opts.clanRightView == "lfg") and modName == "lfg" and ns.LFGFrameTab then
        ns.LFGFrameTab.viewMode = "browse"
        if opts.lfgSelectKey and opts.lfgSelectKey ~= "" then
            ns.LFGFrameTab._filtersLoadedFromDb = true
            ns.LFGFrameTab.pendingSelectKey = opts.lfgSelectKey
            ns.LFGFrameTab.sourceFilter = "ALL"
            ns.LFGFrameTab.categoryFilter = "ALL"
            ns.LFGFrameTab.suitableLevelOnly = false
            ns.LFGFrameTab.query = ""
            if type(ns.LFGFrameTab.browseActivityFilter) == "table" then
                wipe(ns.LFGFrameTab.browseActivityFilter)
            end
            if ns.LFG and ns.LFG.ResetAdvancedFilters then
                ns.LFG:ResetAdvancedFilters(true)
            end
        end
    elseif opts.clanRightView and ns.Clan and ns.Clan.SetPreferredRightView then
        ns.Clan:SetPreferredRightView(opts.clanRightView)
    end
    if opts.pendingRoomId and not opts.threadKey and ns.Chat and ns.Chat.SetActiveThread and ns.Chat.GetRoom and ns.Chat:GetRoom(opts.pendingRoomId) then
        ns.Chat:SetActiveThread("room:" .. tostring(opts.pendingRoomId))
    end
    if opts.threadKey and ns.Chat and ns.Chat.SetActiveThread then
        if opts.focusInput then
            ns.Chat.focusInputPending = true
        end
        ns.Chat:SetActiveThread(opts.threadKey)
    elseif (opts.targetName or opts.bnetAccountID) and ns.Chat and ns.Chat.OpenDirectConversation then
        ns.Chat.focusInputPending = true
        ns.Chat:OpenDirectConversation({
            targetName = opts.targetName,
            bnetAccountID = opts.bnetAccountID,
            bnetName = opts.bnetName,
            draftText = opts.draftText,
        })
    end

    if (modName == "clan" or modName == "lfg") and ns.Clan and ns.Clan.ClearNotificationCount then
        ns.Clan:ClearNotificationCount()
    end

    local hubMod = (modName == "diplomacy") and "clan" or modName
    if (modName == "lfg" or not inCombat) and ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
        ns.LFGFrameTab:OpenOfficialModule(modName, true)
    elseif ns.UI and ns.UI.ShowHub and inCombat then
        ns.UI:ShowHub(hubMod)
    elseif ns.UI and ns.UI.OpenTab then
        ns.UI:OpenTab(hubMod)
    end
    return true
end

ns.RegisterEvent(navRegenHost, "PLAYER_REGEN_ENABLED", function()
    if pendingNavigation then
        local job = pendingNavigation
        pendingNavigation = nil
        ns:NavigateToModule(job.mod, job.opts)
    end
    if next(pendingCombatTasks) ~= nil then
        local queued = {}
        for k, fn in pairs(pendingCombatTasks) do
            queued[k] = fn
            pendingCombatTasks[k] = nil
        end
        local doneKeys = {}
        for k, fn in pairs(queued) do
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                for rk, rfn in pairs(queued) do
                    if not doneKeys[rk] and pendingCombatTasks[rk] == nil then
                        pendingCombatTasks[rk] = rfn
                    end
                end
                break
            end
            doneKeys[k] = true
            local ok, err = pcall(fn)
            if not ok and geterrorhandler then geterrorhandler()(err) end
        end
    end
end)

if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link, text, button)
        if ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(link) then return end
        if type(link) ~= "string" then return end
        local addonOn = (not ns.Compat or not ns.Compat.IsAddonEnabled) or ns.Compat.IsAddonEnabled()
        if not addonOn then
            if link:find("addon:SCentral:cfg:", 1, true) then
                local payload = link:match("addon:SCentral:cfg:([^|]+)") or ""
                local tabId, secKey = payload:match("^([^:]+):?(.*)$")
                tabId = (tabId and tabId ~= "") and tabId or "overview"
                secKey = (secKey and secKey ~= "") and secKey or nil
                ns:RunAfterCombat("open_cfg_" .. tabId, function()
                    if ns.Settings and ns.Settings.Open then
                        ns.Settings:Open(tabId, secKey)
                    end
                end, L["Will finish right after combat ends."])
            end
            return
        end
        if link:sub(1, 16) == "censoredmessage:" then
            if ns.Chat and ns.Chat.HandleCensoredMessageHyperlink then
                ns.Chat:HandleCensoredMessageHyperlink(link, text, button, true)
            end
            return
        end
        if link:sub(1, 7) == "player:" then
            local s = ns.db and ns.db.settings
            if s and s.chatModifierQuickActions == false then return end
            if button ~= "LeftButton" then return end
            local isAlt = IsAltKeyDown and IsAltKeyDown()
            local isCtrl = IsControlKeyDown and IsControlKeyDown()
            local isShift = IsShiftKeyDown and IsShiftKeyDown()
            if isShift then return end
            local rawTarget = link:match("^player:([^:]+)")
            if not rawTarget or rawTarget == "" then return end
            if isAlt and not isCtrl then
                if InCombatLockdown and InCombatLockdown() then
                    ns:Print("%s", L["Unavailable during combat."])
                    return
                end
                if ns.Compat and ns.Compat.Invite then
                    ns.Compat.Invite(rawTarget)
                end
                if _G.ChatEdit_GetActiveWindow and _G.ChatEdit_DeactivateChat then
                    local eb = _G.ChatEdit_GetActiveWindow()
                    if eb and eb.GetText then
                        local ebTxt = eb:GetText() or ""
                        if ebTxt == "" or ebTxt:match("^/[wW]%s+%S+%s*$") then
                            eb:SetText("")
                            pcall(_G.ChatEdit_DeactivateChat, eb)
                        end
                    end
                end
            elseif isCtrl and not isAlt then
                local parsed = ns.Compat and ns.Compat.ParseCharacterName and ns.Compat.ParseCharacterName(rawTarget)
                local disp = (parsed and parsed.displayName) or rawTarget
                local lk = (parsed and parsed.lookupKey) or disp:lower()
                if ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
                    ns.SocialPanels:OpenSocialMetaModal(disp, lk, { displayName = disp, lookupKey = lk })
                end
            end
            return
        end
        if link:find("addon:SCentral:update", 1, true) then
            if ns.UI and ns.UI.OpenUpdateModal then
                ns.UI:OpenUpdateModal()
            end
        elseif link:find("addon:SCentral:cfg:", 1, true) then
            local payload = link:match("addon:SCentral:cfg:([^|]+)") or ""
            local tabId, secKey = payload:match("^([^:]+):?(.*)$")
            tabId = (tabId and tabId ~= "") and tabId or "overview"
            secKey = (secKey and secKey ~= "") and secKey or nil
            ns:RunAfterCombat("open_cfg_" .. tabId, function()
                if ns.Settings and ns.Settings.Open then
                    ns.Settings:Open(tabId, secKey)
                end
            end, L["Will finish right after combat ends."])
        elseif link:find("addon:SCentral:blizzsocial", 1, true) then
            ns:RunAfterCombat("open_blizz_social", function()
                if ns.Theme and ns.Theme.OpenBlizzardSocialOptions then
                    ns.Theme:OpenBlizzardSocialOptions()
                end
            end, L["Will finish right after combat ends."])
        elseif link:find("addon:SCentral:tab:", 1, true) then
            local targetTab = link:match("addon:SCentral:tab:([^|]+)")
            if targetTab and targetTab ~= "" then
                if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled(targetTab) then
                    ns:PrintDisabledModuleNotice("overview", "windows")
                    return
                end
                ns:NavigateToModule(targetTab)
            end
        elseif link:find("addon:SCentral:lfgapply:", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("lfg") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            local payload = link:match("addon:SCentral:lfgapply:([^|]+)")
            if payload and payload ~= "" then
                local who, act = payload:match("^([^:]+):(.*)$")
                who = who or payload
                if ns.LFGFrameTab and ns.LFGFrameTab.QuickApplyToPlayer then
                    ns.LFGFrameTab:QuickApplyToPlayer(who, nil, (act and act ~= "") and act or nil)
                elseif ns.Compat and ns.Compat.Whisper then
                    ns.Compat.Whisper(who)
                end
            end
        elseif link:find("addon:SCentral:clanlfg", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("lfg") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            local lfgKey = link:match("addon:SCentral:clanlfg:([^|]+)")
            ns:NavigateToModule("lfg", { clanRightView = "browse", lfgSelectKey = lfgKey })
        elseif link:find("addon:SCentral:clanevt:", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("clan") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            local eventId = link:match("addon:SCentral:clanevt:([^|]+)")
            ns:NavigateToModule("clan", { clanRightView = "events", eventId = eventId })
        elseif link:find("addon:SCentral:diplomacy", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("clan") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            ns:NavigateToModule("diplomacy", { clanRightView = "diplomacy" })
        elseif link:find("addon:SCentral:spotter", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("radar") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            if ns.SpotterHUD and ns.SpotterHUD.Show then
                ns.SpotterHUD:Show(true)
            end
        elseif link:find("addon:SCentral:target:", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("radar") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            local targetKey = link:match("addon:SCentral:target:([^|]+)")
            if targetKey and targetKey ~= "" and ns.Spotter and ns.Spotter.FocusTarget then
                ns.Spotter:FocusTarget(targetKey)
            end
        elseif link:find("addon:SCentral:thread:", 1, true) then
            local threadKey = link:match("addon:SCentral:thread:([^|]+)")
            if threadKey and threadKey ~= "" then
                ns:NavigateToModule("chat", { threadKey = threadKey })
            end
        elseif link:find("addon:SCentral:social:", 1, true) then
            local who = link:match("addon:SCentral:social:([^|]+)")
            ns:NavigateToModule("social", { socialSearch = who or "" })
        elseif link:find("addon:SCentral:wldisambig:", 1, true) then
            local entryId = link:match("addon:SCentral:wldisambig:([^|]+)")
            if entryId and ns.UI and ns.UI.OpenWatchlistDisambiguation then
                ns:RunAfterCombat("watchlist_disambig", function()
                    ns:NavigateToModule("watchlist")
                    ns.UI:OpenWatchlistDisambiguation(entryId)
                end, L["Will finish right after combat ends."])
            end
        elseif link:find("addon:SCentral:delnote:", 1, true) then
            local noteId = link:match("addon:SCentral:delnote:([^|]+)")
            if noteId and noteId ~= "" and ns.Chat and ns.Chat.DeletePersonalNote then
                ns.Chat:DeletePersonalNote(noteId)
            end
        elseif link:find("addon:SCentral:notetag:", 1, true) then
            local tagName = link:match("addon:SCentral:notetag:([^|]+)")
            if ns.SocialPanels and ns.SocialPanels.SetNotesTagFilter then
                ns.SocialPanels:SetNotesTagFilter(tagName)
            end
            ns:NavigateToModule("chat", { threadKey = "notes:self" })
        elseif link:find("addon:SCentral:spoiler:", 1, true) then
            local spId = link:match("addon:SCentral:spoiler:([^|]+)")
            if spId and spId ~= "" and ns.Chat and ns.Chat.RevealSpoiler then
                ns.Chat:RevealSpoiler(spId)
            end
        elseif link:find("addon:SCentral:chk:", 1, true) then
            local tKey, msgIdxStr, itemIdxStr = link:match("addon:SCentral:chk:(.+):(%d+):(%d+)")
            if tKey and msgIdxStr and itemIdxStr and ns.Chat and ns.Chat.ToggleChecklistItem then
                ns.Chat:ToggleChecklistItem(tKey, tonumber(msgIdxStr), tonumber(itemIdxStr))
            end
        elseif link:find("addon:SCentral:poll:", 1, true) then
            local tKey, msgIdxStr, optIdxStr = link:match("addon:SCentral:poll:(.+):(%d+):(%d+)")
            if tKey and msgIdxStr and optIdxStr and ns.Chat and ns.Chat.VoteRoomPoll then
                ns.Chat:VoteRoomPoll(tKey, tonumber(msgIdxStr), tonumber(optIdxStr))
            end
        elseif link:find("addon:SCentral:sched:", 1, true) then
            local schedId = link:match("addon:SCentral:sched:([^|]+)")
            if schedId and schedId ~= "" and ns.Chat and ns.Chat.DispatchDueScheduledMessage then
                ns.Chat:DispatchDueScheduledMessage(schedId, true)
            end
        elseif link:find("addon:SCentral:url:", 1, true) then
            local encoded = link:match("addon:SCentral:url:([^|]+)")
            if encoded and encoded ~= "" and ns.UI and ns.UI.OpenCopyModal then
                local decoded = (ns.Chat and ns.Chat.DecodeUrlLink) and ns.Chat:DecodeUrlLink(encoded) or encoded
                ns.UI:OpenCopyModal(decoded, L["Copy Link"], L["Press Ctrl+C to copy this link to your clipboard."])
            end
        elseif link:find("addon:SCentral:mentions", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("chat") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            ns:NavigateToModule("chat", { threadKey = "mentions:radar" })
        elseif link:find("addon:SCentral:whisper:", 1, true) then
            local target = link:match("addon:SCentral:whisper:([^|]+)")
            if target and target ~= "" and ns.Compat and ns.Compat.Whisper then
                ns.Compat.Whisper(target)
            end
        elseif link:find("addon:SCentral:lootroll:", 1, true) then
            local rollResultId = link:match("addon:SCentral:lootroll:([^|]+)")
            if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
                ns.LootRollUI:OpenResultsWindow(rollResultId ~= "" and rollResultId or nil)
            end
        elseif link:find("addon:SCentral:buffaudit", 1, true) then
            if ns.Compat and ns.Compat.IsModuleEnabled and not ns.Compat.IsModuleEnabled("group") then
                ns:PrintDisabledModuleNotice("overview", "windows")
                return
            end
            if ns.Group and ns.Group.OpenMissingBuffsDraft then
                ns.Group:OpenMissingBuffsDraft()
            end
        elseif link:find("addon:SCentral:avoidleaver:", 1, true) then
            local rawPayload = link:match("addon:SCentral:avoidleaver:([^|]+)")
            if rawPayload and rawPayload ~= "" then
                local cleanTarget = rawPayload:gsub("%%(%x%x)", function(hex)
                    return string.char(tonumber(hex, 16) or 32)
                end)
                if ns.SocialPanels and ns.SocialPanels.OpenAvoidReasonPopup then
                    local lkLower = (ns.Compat and ns.Compat.ParseCharacterFields and select(1, ns.Compat.ParseCharacterFields(cleanTarget))) or cleanTarget:lower()
                    local detail = (ns.Group and ns.Group._earlyLeaverDetails and ns.Group._earlyLeaverDetails[lkLower]) or nil
                    local dispName = (detail and detail.name) or cleanTarget
                    local defNote = (detail and detail.note) or L["Left dungeon/raid before completion"]
                    ns.SocialPanels:OpenAvoidReasonPopup(lkLower, dispName, {
                        defaultNote = defNote,
                        onDone = function()
                            if ns.NotificationToast and ns.NotificationToast.DismissById then
                                ns.NotificationToast:DismissById("leaver:" .. lkLower)
                            end
                        end,
                    })
                elseif ns.Group and ns.Group.AddLeaverToAvoidList then
                    ns.Group:AddLeaverToAvoidList(cleanTarget)
                elseif ns.Store and ns.Store.FlagPlayerAvoid then
                    ns.Store:FlagPlayerAvoid(cleanTarget, L["Left dungeon/raid before completion"])
                    ns:Print("|cffff4d4d[!] %s|r", L["%s added to your Avoid list."]:format(cleanTarget))
                end
            end
        elseif link:find("addon:SCentral:room:", 1, true) then
            local roomId = link:match("addon:SCentral:room:([^|]+)")
            if roomId and roomId ~= "" then
                local room = ns.Chat and ns.Chat.GetRoom and ns.Chat:GetRoom(roomId)
                if room and room.joined then
                    ns:NavigateToModule("chat", { threadKey = "room:" .. roomId })
                else
                    ns:NavigateToModule("chat", { pendingRoomId = roomId })
                end
            end
        else
            local who = link:match("addon:SCentral:w:([^|]+)")
            if who and who ~= "" then
                local lookup = ns.Compat and ns.Compat.ParseCharacterFields and ns.Compat.ParseCharacterFields(who)
                    or (ns.Compat and ns.Compat.LowerUtf8 and ns.Compat.LowerUtf8(who))
                    or who:lower()
                local bInfo = ns.Social and ns.Social.GetBNetLinkInfo and lookup and ns.Social:GetBNetLinkInfo(lookup)
                local bnetAccId = bInfo and bInfo.bnetAccountID or nil
                local bnetName = bInfo and bInfo.bnetName or nil
                local myFac = ns.Compat and ns.Compat.PlayerFaction and ns.Compat.PlayerFaction() or nil
                local tgtFac = ns.Compat and ns.Compat.ResolveCharacterFaction and ns.Compat.ResolveCharacterFaction(who, nil, bnetAccId) or nil
                local isOppFaction = (myFac and tgtFac and tgtFac ~= myFac) and true or false
                local addonAllowed = (not ns.Compat or not ns.Compat.IsOfficialChatMode or not ns.Compat.IsOfficialChatMode())
                    and (not ns.Compat or not ns.Compat.IsModuleEnabled or ns.Compat.IsModuleEnabled("chat"))
                local scConfirmed = addonAllowed and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(who, bnetAccId)
                if scConfirmed and ns.Chat and ns.Chat.OpenPreferredConversation then
                    ns.Chat:OpenPreferredConversation({
                        targetName = who,
                        lookupKey = lookup,
                        bnetAccountID = bnetAccId,
                        bnetName = bnetName,
                        isCrossFaction = isOppFaction,
                        scConfirmed = true,
                    })
                elseif isOppFaction and bnetName and ns.Compat and ns.Compat.BNetWhisper then
                    ns.Compat.BNetWhisper(bnetName, who)
                elseif (not isOppFaction) and ns.Compat and ns.Compat.Whisper then
                    ns.Compat.Whisper(who)
                end
            end
        end
    end)
end
