local _, ns = ...

local L = ns.L
local Safe = ns.Safe
local Compat = ns.Compat
local Store = ns.Store
local Theme = ns.Theme

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"

local UI = {}
ns.UI = UI
UI._BTN_COLORS = {
    watchAdd = { 0.45, 0.95, 0.55 },
    watchGroup = { 0.96, 0.76, 0.22 },
    sortActive = { 0.35, 0.78, 1.0 },
    socialBlock = { 1.0, 0.45, 0.45 },
}
function UI._SocialAddTooltipFn(selfBtn)
    if selfBtn._scIsBlockedView then
        return "+ " .. L["Block"], L["Right-click for quick Add menu (Avoid, Block, Favorites, Watchlist, Guild Diplomacy)."]
    elseif selfBtn._scIsAvoidView then
        return "+ " .. L["Add to Avoid List"], L["Right-click for quick Add menu (Avoid, Block, Favorites, Watchlist, Guild Diplomacy)."]
    elseif selfBtn._scIsFavView then
        return "+ " .. L["Favorite"], L["Right-click for quick Add menu (Avoid, Block, Favorites, Watchlist, Guild Diplomacy)."]
    end
    return "+ " .. L["Friend"], L["Right-click for quick Add menu (Avoid, Block, Favorites, Watchlist, Guild Diplomacy)."]
end

local frame
local searchBox
local addBox
local scrollList
local clanPanel
local groupPanel
local chatPanel
local altsPanel
local modalFrame
local disambigModalFrame
local watchSuggestFrame
local eventModalFrame
local clanInfoModalFrame
local diplomacyModalFrame
local clanRightViewFilterDip = "all"
local ticker
local ReflowWatchBar
local ReflowFilterBar
local ReflowClanPanel

local activeTab = "watchlist"
local embeddedState = {
    active = false,
    host = nil,
    allowedSet = nil,
    _seq = 0,
}
local embedContainers = {}

local function ResolveSinglePanelEmbedKey(hostFrame)
    if not hostFrame then
        return nil
    end
    if (_G.CommunitiesFrame and hostFrame == _G.CommunitiesFrame) or (_G.GuildFrame and hostFrame == _G.GuildFrame) then
        return "clan"
    elseif _G.CharacterFrame and hostFrame == _G.CharacterFrame then
        return "alts"
    elseif _G.LFGParentFrame and hostFrame == _G.LFGParentFrame then
        return "group"
    end
    return nil
end

local function IsAnyEmbedContainer(child)
    if not child then return false end
    for _, c in pairs(embedContainers) do
        if c == child then
            return true
        end
    end
    return false
end

local function IsSingleEmbedActive(tabKey)
    local c = tabKey and embedContainers[tabKey]
    return (c and c._active and c:IsShown()) and true or false
end

function UI._AttachUpdateButtonTooltip(btn)
    if not btn then return end
    btn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local rv = ns.Clan and ns.Clan.latestRemoteVersion
        GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOM")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Update Available"], 1.0, 0.78, 0.20)
        if rv then
            GameTooltip:AddLine(L["Version v%s is available (you have v%s). Click to update!"]:format(rv, ns.version or "0.0.0"), 0.92, 0.94, 0.98, true)
        end
        GameTooltip:Show()
    end)
    btn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end
local socialFilter = "all"
local socialFolderFilter = "all"
UI._expandedSocialKey = nil
local collapsedSocialFolders = { social = {}, watchlist = {} }

function UI._GetCollapsedSectionMap(tabKey)
    local tk = (tabKey == "watchlist") and "watchlist" or "social"
    local s = ns.db and ns.db.settings
    if s then
        if type(s.socialCollapsedSections) ~= "table" then
            s.socialCollapsedSections = {}
        end
        if type(s.socialCollapsedSections[tk]) ~= "table" then
            s.socialCollapsedSections[tk] = {}
        end
        return s.socialCollapsedSections[tk]
    end
    return collapsedSocialFolders[tk]
end

function UI._GetDefaultSectionCollapsed(tabKey, folderKey, onlineCount)
    if tabKey == "watchlist" then
        if folderKey == "__offline" then
            return true
        end
        if folderKey == "__guild" then
            return (onlineCount or 0) <= 0
        end
        return false
    end
    if folderKey == "__offline" then
        return socialFilter ~= "offline"
    end
    if folderKey == "__bnet_app" then
        return socialFilter ~= "bnet"
    end
    if folderKey == "__guild" then
        return (onlineCount or 0) <= 0
    end
    if type(folderKey) == "string" and folderKey:sub(1, 2) == "f:" then
        return (onlineCount or 0) <= 0
    end
    return false
end

function UI._GetSocialItemExpandKey(item)
    if not item or item._isSocialFolderHeader or item._isSocialDetailRow then
        return nil
    end
    local key = item.lookupKey or item.bnetAccountID or item.displayName or item.bnetName
    if key == nil or key == "" then
        return nil
    end
    return tostring(key)
end
local watchlistGroupFilter = "all"
local clanEventFilter = "all"
local clanRightView = "peers"
local clanLfgDungeonsOnly = false
local clanLfgSourceFilter = "ALL" -- "ALL" | "CLAN" | "ALLY" | "FRIENDS"
local clanLfgQuery = ""
local clanPeerQuery = ""
local clanPeerStatusFilter = "all"
local clanPeerRankFilter = nil
local clanPeerClassFilter = nil
local clanPeerSortBy = "level_desc"
local clanProfQuery = ""
local clanProfFilter = "ALL"
local clanProfSourceFilter = "ALL"
local clanProfCounts = {}
local searchQuery = ""
local pendingAltsNav = nil

local tabButtons = {}
local tabOrder = {}
local clanRightViewButtons = {}
local themeTargets = {}

function UI:GetFrame()
    return frame
end

function UI:SetSocialNavigation(opts)
    if type(opts) ~= "table" then return end
    if opts.socialFilter and opts.socialFilter ~= "" then
        socialFilter = opts.socialFilter
    end
    local q = opts.socialSearch ~= nil and opts.socialSearch or opts.watchlistSearch
    if q ~= nil then
        local clean = Compat.CleanInput(q) or ""
        searchQuery = clean
        if searchBox and searchBox.SetText then
            searchBox:SetText(clean)
        end
    end
    self:QueueRefresh(true)
end

function UI:SetAltsNavigation(opts)
    if type(opts) ~= "table" then return end
    pendingAltsNav = opts
    if altsPanel and altsPanel.ApplyNavigation then
        altsPanel:ApplyNavigation(opts)
        pendingAltsNav = nil
    end
    self:QueueRefresh(true)
end

local function QueueUnreadChatNavIfNeeded(wasWindowShown, prevActiveTab)
    if UI._pendingChatNav or not (ns.Chat and ns.Chat.GetUnreadSummary) then
        return
    end
    if Compat and Compat.IsOfficialChatMode and Compat.IsOfficialChatMode() then
        return
    end
    local curKey = ns.Chat.activeThreadKey
    local curThread = curKey and ns.Chat.threads and ns.Chat.threads[curKey]
    local curHasUnread = curThread and ((curThread.unread or 0) > 0)
    local shouldRoute = (not wasWindowShown)
        or (not curThread)
        or (curKey == "notes:self")
        or (prevActiveTab ~= "chat" and not curHasUnread)
    if not shouldRoute then
        return
    end
    local summary = ns.Chat:GetUnreadSummary()
    local topUnread = summary and summary.senders and summary.senders[1]
    if topUnread and topUnread.key and ns.Chat.threads and ns.Chat.threads[topUnread.key] then
        UI._pendingChatNav = { chatFilter = "all", chatThreadKey = topUnread.key }
    end
end

local function ApplyPendingChatNav()
    if not (activeTab == "chat" and chatPanel and UI._pendingChatNav and chatPanel.ApplyNavigation) then
        return
    end
    local nav = UI._pendingChatNav
    UI._pendingChatNav = nil
    chatPanel:ApplyNavigation(nav)
end

function UI:SetChatNavigation(opts)
    if type(opts) ~= "table" then return end
    UI._pendingChatNav = opts
    if chatPanel and chatPanel.ApplyNavigation and frame and frame:IsShown() and activeTab == "chat" then
        chatPanel:ApplyNavigation(opts)
        UI._pendingChatNav = nil
    end
    self:QueueRefresh(true)
end

function UI:SetClanProfessionQuery(q)
    local clean = Compat.CleanInput(q or "") or ""
    clanProfQuery = clean
    clanRightView = "prof"
    if clanPanel and clanPanel.profSearch and clanPanel.profSearch.SetText then
        clanPanel.profSearch:SetText(clean)
    end
    self:QueueRefresh(true)
end

function UI:IsMainVisible()
    return (frame and frame:IsShown()) and true or false
end

function UI:IsChatTabVisible()
    return (frame and frame:IsShown() and activeTab == "chat") and true or false
end

function UI:IsChatThreadVisible(threadKey)
    if not (frame and frame:IsShown() and activeTab == "chat") then
        return false
    end
    if not threadKey then
        return true
    end
    return (ns.Chat and ns.Chat.activeThreadKey == threadKey) and true or false
end

function UI:OpenUpdateModal()
    if Theme and Theme.ShowUpdatePopup then
        Theme:ShowUpdatePopup(ns.version, ns.Clan and ns.Clan.latestRemoteVersion, ns.RELEASE_URL)
    end
end

local function SafeTextMatches(query, ...)
    if not query or query == "" then
        return true
    end
    local lowerFn = (Compat and Compat.LowerUtf8) or function(s) return tostring(s or ""):lower() end
    local q = lowerFn(query)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and v ~= "" and lowerFn(v):find(q, 1, true) then
            return true
        end
    end
    return false
end

local function IsTabAllowed(tabId)
    if not (embeddedState.active and embeddedState.allowedSet) then
        if Compat and Compat.IsHubTabEnabled then
            return Compat.IsHubTabEnabled(tabId)
        end
        if Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled(tabId) then
            return false
        end
        return true
    end
    if Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled(tabId) then
        return false
    end
    return embeddedState.allowedSet[tabId] == true
end

UI._HUB_FALLBACK_ORDER = { "watchlist", "social", "clan", "nearby", "alts", "group", "chat" }

local function PickFirstAllowedTab()
    for _, id in ipairs(UI._HUB_FALLBACK_ORDER) do
        if IsTabAllowed(id) then
            return id
        end
    end
    return nil
end

local function IsSingleTabEmbedded()
    if not (embeddedState.active and embeddedState.allowedSet) then
        return false
    end
    local count = 0
    for _, v in pairs(embeddedState.allowedSet) do
        if v == true then
            count = count + 1
            if count > 1 then
                return false
            end
        end
    end
    return count == 1
end

local function GetStandaloneResizeBounds()
    local uw = (UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1400
    local uh = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 1000
    local minW = math.min(760, math.max(580, math.floor(uw - 24)))
    local minH = math.min(460, math.max(380, math.floor(uh - 24)))
    local maxW = math.max(minW, math.min(1400, math.floor(uw - 24)))
    local maxH = math.max(minH, math.min(1000, math.floor(uh - 24)))
    return minW, minH, maxW, maxH
end

local function GetResponsiveDefaultMainSize()
    local minW, minH, maxW, maxH = GetStandaloneResizeBounds()
    return math.max(minW, math.min(maxW, 790)), math.max(minH, math.min(maxH, 520))
end

local function ApplyStandaloneResizeBounds(targetFrame)
    if not targetFrame then
        return 760, 460, 1400, 1000
    end
    local minW, minH, maxW, maxH = GetStandaloneResizeBounds()
    if targetFrame.SetResizeBounds then
        targetFrame:SetResizeBounds(minW, minH, maxW, maxH)
    elseif targetFrame.SetMinResize then
        targetFrame:SetMinResize(minW, minH)
        targetFrame:SetMaxResize(maxW, maxH)
    end
    return minW, minH, maxW, maxH
end

local function SaveGeometry()
    if embeddedState.active or not frame or frame:GetParent() ~= UIParent then
        return
    end
    if not (ns.db and ns.db.window) then
        return
    end
    local savedCenter = Theme and Theme.GetSavedWindowPosition and Theme:GetSavedWindowPosition("main")
    if type(savedCenter) == "table" and savedCenter.dx ~= nil and savedCenter.dy ~= nil then
        ns.db.window.point = "CENTER"
        ns.db.window.relativePoint = "CENTER"
        ns.db.window.x = math.floor((tonumber(savedCenter.dx) or 0) + 0.5)
        ns.db.window.y = math.floor((tonumber(savedCenter.dy) or 0) + 0.5)
    else
        local point, _, relPoint, x, y = frame:GetPoint(1)
        if point then
            ns.db.window.point = point
            ns.db.window.relativePoint = relPoint
            ns.db.window.x = math.floor((x or 0) + 0.5)
            ns.db.window.y = math.floor((y or 0) + 0.5)
        end
    end
    local minW, minH, maxW, maxH = GetStandaloneResizeBounds()
    local defW, defH = GetResponsiveDefaultMainSize()
    local curW = math.floor((frame:GetWidth() or defW) + 0.5)
    local curH = math.floor((frame:GetHeight() or defH) + 0.5)
    local clampedW = math.max(minW, math.min(maxW, curW))
    local clampedH = math.max(minH, math.min(maxH, curH))
    ns.db.window.width = clampedW
    ns.db.window.height = clampedH
    if Theme and Theme.SaveWindowSize then
        Theme:SaveWindowSize("main", clampedW, clampedH)
    end
end

local function ClearSearchFilter()
    searchQuery = ""
    if searchBox and searchBox.GetText and searchBox:GetText() ~= "" then
        searchBox:SetText("")
    end
end

local function AddHelp(parent, anchorTo, title, whatText, howText, point, relPoint, xOff, yOff, opts)
    if not (Theme and Theme.CreateHelpButton) then
        return nil
    end
    local btn = Theme:CreateHelpButton(parent, title, whatText, howText, 18, opts)
    btn:SetPoint(point or "LEFT", anchorTo, relPoint or "RIGHT", xOff or 6, yOff or 0)
    return btn
end

local function UpdateWhoButtons()
    if not frame or not frame:IsShown() then
        return
    end
    if (not embeddedState.active) and Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
        frame:Hide()
        return
    end
    local vBtn = frame.verifyBtn
    if vBtn then
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local cd = ns.Watchlist and ns.Watchlist.GetCooldownRemaining and ns.Watchlist:GetCooldownRemaining() or 0
        local busy = ns.Watchlist and ns.Watchlist.IsBusy and ns.Watchlist:IsBusy()
        local canClick = (not inCombat) and (not busy) and (cd <= 0)
        if vBtn.SetEnabled then
            vBtn:SetEnabled(canClick)
        end
        if vBtn.ico then
            vBtn.ico:SetDesaturated(not canClick)
            vBtn.ico:SetAlpha(canClick and 1.0 or 0.45)
        end
    end
    if ReflowWatchBar then
        ReflowWatchBar()
    end
end

local function EnsureModal()
    if modalFrame then
        if Theme and Theme.PrepareTopOverlayModal then
            Theme:PrepareTopOverlayModal(modalFrame, 880, { aboveShownModals = true })
        else
            modalFrame:SetParent(UIParent)
            modalFrame:SetFrameStrata("FULLSCREEN_DIALOG")
            modalFrame:SetFrameLevel(820)
            if modalFrame.SetToplevel then modalFrame:SetToplevel(true) end
        end
        modalFrame:SetSize(418, 162)
        if modalFrame._multiEdit then
            modalFrame._multiEdit:ClearFocus()
        end
        if modalFrame._multiWrap then
            modalFrame._multiWrap:Hide()
        end
        if modalFrame.btnSelectAll then
            modalFrame.btnSelectAll:Hide()
        end
        if modalFrame.input then
            modalFrame.input:Show()
            modalFrame.input:SetMaxLetters(120)
            modalFrame.input:ClearAllPoints()
            modalFrame.input:SetPoint("TOPLEFT", modalFrame, "TOPLEFT", 16, -56)
            modalFrame.input:SetPoint("TOPRIGHT", modalFrame, "TOPRIGHT", -16, -56)
        end
        if modalFrame.btnSave then
            modalFrame.btnSave:Show()
            Theme:SetButtonText(modalFrame.btnSave, L["Save"])
            Theme:AutoFitButton(modalFrame.btnSave, 88, 20)
        end
        if modalFrame.btnCancel then
            modalFrame.btnCancel:ClearAllPoints()
            modalFrame.btnCancel:SetPoint("RIGHT", modalFrame.btnSave, "LEFT", -8, 0)
            Theme:SetButtonText(modalFrame.btnCancel, L["Cancel"])
            Theme:AutoFitButton(modalFrame.btnCancel, 88, 20)
        end
        Theme:ApplyBackdrop(modalFrame, "window")
        if Theme.StyleEditBox and modalFrame.input then
            Theme:StyleEditBox(modalFrame.input)
        end
        Theme:StyleButton(modalFrame.topCloseBtn, "default")
        if modalFrame.helpBtn and modalFrame.helpBtn.RefreshTheme then
            modalFrame.helpBtn:RefreshTheme()
        end
        Theme:StyleButton(modalFrame.btnSave, "primary")
        Theme:StyleButton(modalFrame.btnCancel, "default")
        if modalFrame.btnSelectAll then
            Theme:StyleButton(modalFrame.btnSelectAll, "default")
        end
        if Theme and Theme.SyncSubtreeLayers then
            Theme:SyncSubtreeLayers(modalFrame, 8)
        end
        return modalFrame
    end

    local m = CreateFrame("Frame", "SocialCentralModal", UIParent, "BackdropTemplate")
    m._scBlizzHeaderH = 34
    m:SetSize(418, 162)
    m:SetPoint("CENTER")
    if Theme and Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(m, 880, { aboveShownModals = true })
    else
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetFrameLevel(820)
        if m.SetToplevel then m:SetToplevel(true) end
    end
    if m.SetClipsChildren then m:SetClipsChildren(false) end
    m:EnableMouse(true)
    Theme:MakeMovable(m, { key = "modal_generic" })
    m:Hide()
    if type(UISpecialFrames) == "table" then
        local exists = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "SocialCentralModal" then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(UISpecialFrames, "SocialCentralModal")
        end
    end

    local topCloseBtn = Theme:CreateCloseButton(m, {
        size = 22,
        onClick = function()
            if m.input then m.input:ClearFocus() end
            if m._multiEdit then m._multiEdit:ClearFocus() end
            m:Hide()
        end,
    })
    topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
    m.topCloseBtn = topCloseBtn

    m.helpBtn = AddHelp(
        m,
        topCloseBtn,
        L["Help: Quick Input"],
        L["Lets you view, edit, or copy text directly from SocialCentral."],
        L["Type or press Ctrl+C in the field below, then use the button at the bottom right."],
        "RIGHT",
        "LEFT",
        -4,
        0,
        { target = m }
    )

    m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    m.title:SetPoint("TOPLEFT", 16, -14)
    m.title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)
    m.title:SetJustifyH("LEFT")
    m.title:SetWordWrap(true)
    if Theme.DecorateSectionHeader then
        Theme:DecorateSectionHeader(m, m.title, 332)
    end

    local input = Theme:CreateEditBox(m, { height = 24, maxLetters = 120 })
    input:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -56)
    input:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, -56)
    m.input = input

    local btnSave = Theme:CreateButton(m, 92, 24, L["Save"], "primary")
    Theme:AutoFitButton(btnSave, 88, 20)
    btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
    m.btnSave = btnSave

    local btnCancel = Theme:CreateButton(m, 92, 24, L["Cancel"], "default")
    Theme:AutoFitButton(btnCancel, 88, 20)
    btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
    m.btnCancel = btnCancel
    btnCancel:SetScript("OnClick", function()
        if m.input then m.input:ClearFocus() end
        if m._multiEdit then m._multiEdit:ClearFocus() end
        m:Hide()
    end)

    input:SetScript("OnEscapePressed", function()
        input:ClearFocus()
        m:Hide()
    end)

    Theme:ApplyBackdrop(m, "window")
    Theme:StyleButton(topCloseBtn, "default")
    Theme:StyleButton(btnSave, "primary")
    Theme:StyleButton(btnCancel, "default")

    modalFrame = m
    return m
end

local function OpenNoteModal(entry)
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Watchlist Character Note"],
            L["Saves a private local note for this player inside your SocialCentral Watchlist so you always remember why you added them."],
            L["Type any reminder (role, craft, trade, run notes) and click Save."],
            { target = m }
        )
    end
    m.title:SetText(L["Enter a character note for %s:"]:format(entry.displayName or ""))
    m.input:SetText(entry.note or "")
    m.btnSave:Show()
    Theme:SetButtonText(m.btnSave, L["Save"])

    local function Commit()
        if ns.Watchlist then
            ns.Watchlist:SetNote(entry.id, m.input:GetText() or "")
        end
        m.input:ClearFocus()
        m:Hide()
    end

    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

local function OpenGroupModal(entry)
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Watchlist Group Tag"],
            L["Assigns a custom category tag so you can organize and filter Watchlist players by team, raid, or activity."],
            L["Enter a tag name like Raid, Dungeons, or Crafters and click Save. Clear the field to remove the tag."],
            { target = m }
        )
    end
    m.title:SetText(L["Enter a group tag for %s (e.g. Raid, M+, Friends):"]:format(entry.displayName or ""))
    m.input:SetText(entry.group or "")
    m.btnSave:Show()
    Theme:SetButtonText(m.btnSave, L["Save"])

    local function Commit()
        if ns.Watchlist then
            ns.Watchlist:SetGroup(entry.id, m.input:GetText() or "")
        end
        m.input:ClearFocus()
        m:Hide()
    end

    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

local function OpenCopyModal(name, customTitle, noteText)
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Copy Text"],
            L["Highlights text or a safe game command so you can copy it cleanly without WoW blocking addon actions."],
            L["Press Ctrl+C while the text is selected, then paste it into chat or outside the game with Ctrl+V."],
            { target = m }
        )
    end
    local rawText = tostring(name or "")
    local hasNote = (type(noteText) == "string" and noteText ~= "")
    local isMulti = (rawText:find("\n", 1, true) ~= nil) or (#rawText > 160)
    local head = customTitle or (L["Copy Name"] .. " (Ctrl+C)")
    if hasNote then
        m.title:SetText(head .. "\n|cffc6ceda" .. noteText .. "|r")
    else
        m.title:SetText(head)
    end

    m.btnSave:Hide()
    if m.btnCancel then
        m.btnCancel:ClearAllPoints()
        m.btnCancel:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 14)
        Theme:SetButtonText(m.btnCancel, L["Close"])
        Theme:AutoFitButton(m.btnCancel, 88, 20)
    end

    if isMulti then
        if not m._multiWrap then
            local wrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
            wrap:EnableMouse(true)
            local sf = CreateFrame("ScrollFrame", "SocialCentralCopyModalScroll", wrap, "UIPanelScrollFrameTemplate")
            sf:SetPoint("TOPLEFT", 6, -6)
            sf:SetPoint("BOTTOMRIGHT", -26, 6)

            local eb = CreateFrame("EditBox", nil, sf)
            eb:SetMultiLine(true)
            eb:SetMaxLetters(0)
            eb:SetAutoFocus(false)
            eb:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
            eb:SetWidth(452)
            eb:SetScript("OnEscapePressed", function(selfBox)
                selfBox:ClearFocus()
                m:Hide()
            end)
            eb:SetScript("OnTextChanged", function()
                if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
            end)
            sf:SetScrollChild(eb)

            wrap:SetScript("OnMouseDown", function()
                if eb and eb.SetFocus then eb:SetFocus() end
            end)
            sf:SetScript("OnMouseDown", function()
                if eb and eb.SetFocus then eb:SetFocus() end
            end)

            local btnSel = Theme:CreateButton(m, 118, 24, L["Select All Text"], "default")
            Theme:AutoFitButton(btnSel, 102, 18, 175)
            btnSel:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 14)
            btnSel:SetScript("OnClick", function()
                if eb then
                    eb:SetFocus()
                    eb:HighlightText()
                end
            end)

            m._multiWrap = wrap
            m._multiScroll = sf
            m._multiEdit = eb
            m.btnSelectAll = btnSel
        end

        m:SetSize(520, hasNote and 356 or 334)
        local topOff = hasNote and -84 or -50
        m._multiWrap:ClearAllPoints()
        m._multiWrap:SetPoint("TOPLEFT", m, "TOPLEFT", 16, topOff)
        m._multiWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 48)
        Theme:ApplyBackdrop(m._multiWrap, "inset")
        if Theme.StyleScrollFrame and m._multiScroll then
            Theme:StyleScrollFrame(m._multiScroll)
        end
        Theme:StyleButton(m.btnSelectAll, "default")
        m.input:Hide()
        m._multiWrap:Show()
        m.btnSelectAll:Show()
        m._multiEdit:SetText(rawText)
        if m._multiScroll and m._multiScroll.UpdateScrollChildRect then
            m._multiScroll:UpdateScrollChildRect()
        end
        if m._multiScroll and m._multiScroll.SetVerticalScroll then
            m._multiScroll:SetVerticalScroll(0)
        end
        if Theme and Theme.SyncSubtreeLayers then
            Theme:SyncSubtreeLayers(m, 8)
        end
        m:Show()
        if m.Raise then m:Raise() end
        m._multiEdit:SetFocus()
        m._multiEdit:HighlightText()
        return
    end

    if hasNote then
        m:SetSize(418, 196)
        m.input:ClearAllPoints()
        m.input:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -92)
        m.input:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, -92)
    else
        m:SetSize(418, 162)
    end
    m.input:SetMaxLetters(0)
    m.input:SetText(rawText)
    m.input:SetScript("OnEnterPressed", function()
        m.input:ClearFocus()
        m:Hide()
    end)
    if Theme and Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(m, 8)
    end
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

function UI:OpenCopyModal(text, customTitle, noteText)
    OpenCopyModal(text, customTitle, noteText)
end

function UI:OpenConfirmModal(opts)
    if type(opts) ~= "table" or type(opts.onConfirm) ~= "function" then return end
    local m = UI._confirmModal
    if not m then
        m = CreateFrame("Frame", "SocialCentralConfirmModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:SetSize(400, 168)
        m:SetPoint("CENTER")
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetFrameLevel(840)
        if m.SetToplevel then m:SetToplevel(true) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_confirm_action" })
        m:Hide()
        if type(UISpecialFrames) == "table" then
            table.insert(UISpecialFrames, "SocialCentralConfirmModal")
        end

        m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        m.title:SetPoint("TOPLEFT", 16, -14)
        m.title:SetPoint("TOPRIGHT", -42, -14)
        m.title:SetJustifyH("LEFT")
        m.title:SetWordWrap(false)

        local topCloseBtn = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Confirm Action"],
            L["Asks for confirmation before applying a destructive or permanent SocialCentral change."],
            L["Click the action button to confirm, or Cancel / X / Esc to close without making changes."],
            "RIGHT",
            "LEFT",
            -6,
            0,
            { target = m }
        )
        if m.helpBtn then
            m.title:ClearAllPoints()
            m.title:SetPoint("TOPLEFT", 16, -14)
            m.title:SetPoint("TOPRIGHT", m.helpBtn, "TOPLEFT", -6, -4)
        end

        m.desc = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        m.desc:SetPoint("TOPLEFT", 16, -46)
        m.desc:SetPoint("TOPRIGHT", -16, -46)
        m.desc:SetJustifyH("LEFT")
        m.desc:SetWordWrap(true)

        m.btnConfirm = Theme:CreateButton(m, 108, 24, L["Remove"], "danger")
        Theme:AutoFitButton(m.btnConfirm, 96, 16, 150)
        m.btnConfirm:SetPoint("BOTTOMRIGHT", -16, 14)

        m.btnCancel = Theme:CreateButton(m, 92, 24, L["Cancel"], "default")
        Theme:AutoFitButton(m.btnCancel, 84, 14, 136)
        m.btnCancel:SetPoint("RIGHT", m.btnConfirm, "LEFT", -8, 0)
        m.btnCancel:SetScript("OnClick", function() m:Hide() end)

        UI._confirmModal = m
    end

    if Theme and Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(m, 885, { aboveShownModals = true })
    else
        m:SetParent(UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetFrameLevel(840)
    end
    Theme:ApplyBackdrop(m, "window")
    if m.title then
        local pal = Theme.GetPalette and Theme:GetPalette() or nil
        if pal then
            local gc = pal.textGold or pal.accent or { 1.0, 0.85, 0.30 }
            m.title:SetTextColor(gc[1], gc[2], gc[3])
        end
    end
    Theme:StyleButton(m.topCloseBtn, "default")
    if m.helpBtn and Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            opts.helpTitle or L["Help: Confirm Action"],
            opts.helpWhat or L["Asks for confirmation before applying a destructive or permanent SocialCentral change."],
            opts.helpHow or L["Click the action button to confirm, or Cancel / X / Esc to close without making changes."],
            { target = m }
        )
    end
    Theme:StyleButton(m.btnCancel, "default")
    Theme:SetButtonText(m.btnCancel, L["Cancel"])
    Theme:AutoFitButton(m.btnCancel, 84, 18)

    local variant = opts.confirmVariant or "danger"
    local confirmLabel = opts.confirmText or L["Remove"]
    Theme:SetButtonText(m.btnConfirm, confirmLabel)
    Theme:AutoFitButton(m.btnConfirm, 96, 20)
    Theme:StyleButton(m.btnConfirm, variant)
    if Theme and Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(m, 8)
    end

    m.title:SetText(opts.title or L["Confirm Action"])
    m.desc:SetText(opts.message or "")
    local descHeight = (m.desc.GetStringHeight and m.desc:GetStringHeight()) or 28
    m:SetHeight(math.max(152, math.min(260, math.floor(descHeight + 104))))

    local fn = opts.onConfirm
    m.btnConfirm:SetScript("OnClick", function()
        m:Hide()
        fn()
    end)
    m:Show()
    if m.Raise then m:Raise() end
end

function UI:ConfirmResetInstances()
    UI:OpenConfirmModal({
        title = L["Reset Instances"],
        message = L["Are you sure you want to reset all dungeon instances now?"],
        confirmText = L["Reset"],
        confirmVariant = "danger",
        onConfirm = function()
            if ns.Group and ns.Group.ResetDungeonInstances then
                ns.Group:ResetDungeonInstances()
            end
        end,
    })
end

local function PrepareTopOverlayModal(m, minLevel)
    if Theme and Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(m, minLevel)
        return
    end
    if not m then return end
    if m.GetParent and m:GetParent() ~= UIParent then
        m:SetParent(UIParent)
    end
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(math.max(minLevel or 840, 820))
    if m.SetToplevel then m:SetToplevel(true) end
    if m.SetClampedToScreen then m:SetClampedToScreen(true) end
    m:EnableMouse(true)
    if not m._solidOpaqueBg and m.CreateTexture then
        local bg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints(m)
        bg:SetTexture(WHITE8X8)
        m._solidOpaqueBg = bg
    end
    if m._solidOpaqueBg then
        local pal = Theme and Theme.GetPalette and Theme:GetPalette()
        local wBg = (pal and pal.windowBg) or { 0.08, 0.075, 0.07, 1.0 }
        m._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
    end
    if m.topCloseBtn and m.topCloseBtn.SetFrameLevel then
        m.topCloseBtn:SetFrameLevel((m:GetFrameLevel() or 840) + 12)
    end
    if m.topClose and m.topClose.SetFrameLevel then
        m.topClose:SetFrameLevel((m:GetFrameLevel() or 840) + 12)
    end
end

function UI:OpenWatchlistDisambiguation(entryId)
    if not (ns.Watchlist and entryId) then return end
    local entry = ns.Watchlist:GetEntry(entryId)
    if not entry or type(entry.ambiguousChoices) ~= "table" or #entry.ambiguousChoices == 0 then
        return
    end

    if not disambigModalFrame then
        local m = CreateFrame("Frame", "SocialCentralDisambigModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 44
        m:SetSize(456, 270)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_disambig" })
        if type(UISpecialFrames) == "table" then
            table.insert(UISpecialFrames, "SocialCentralDisambigModal")
        end

        m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        m.title:SetPoint("TOPLEFT", 16, -14)
        m.title:SetPoint("TOPRIGHT", -42, -14)
        m.title:SetJustifyH("LEFT")
        m.title:SetWordWrap(true)

        local topClose = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        topClose:SetPoint("TOPRIGHT", -8, -8)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m,
            topClose,
            L["Help: Select Character Match"],
            L["Displays characters sharing the same first name so you can link your Watchlist entry to the exact FirstName Surname."],
            L["Click the matching character from the list (use guild, friend, level, and zone details) or X to cancel."],
            "RIGHT",
            "LEFT",
            -6,
            0,
            { target = m }
        )
        if m.helpBtn then
            m.title:ClearAllPoints()
            m.title:SetPoint("TOPLEFT", 16, -12)
            m.title:SetPoint("TOPRIGHT", m.helpBtn, "TOPLEFT", -8, -2)
        end

        local hdrRule = m:CreateTexture(nil, "ARTWORK", nil, 1)
        hdrRule:SetHeight(1)
        hdrRule:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -48)
        hdrRule:SetPoint("TOPRIGHT", m, "TOPRIGHT", -14, -48)
        hdrRule:SetColorTexture(0.68, 0.56, 0.28, 0.30)
        m._scDecoratedRules = { hdrRule }

        m.rows = {}
        for i = 1, 8 do
            local rb = Theme:CreateButton(m, 424, 24, "", "default")
            rb:SetPoint("TOPLEFT", 16, -56 - (i - 1) * 28)
            rb:SetPoint("TOPRIGHT", -16, -56 - (i - 1) * 28)
            rb:SetScript("OnClick", function(selfBtn)
                if selfBtn._choice and m._entryId and ns.Watchlist and ns.Watchlist.ResolveDisambiguation then
                    ns.Watchlist:ResolveDisambiguation(m._entryId, selfBtn._choice.fullName, selfBtn._choice)
                end
                m:Hide()
            end)
            rb:Hide()
            m.rows[i] = rb
        end

        disambigModalFrame = m
    end

    local m = disambigModalFrame
    PrepareTopOverlayModal(m, 845)
    m._entryId = entry.id or entryId
    Theme:ApplyBackdrop(m, "window")
    Theme:StyleButton(m.topClose, "default")
    m.topClose:SetFrameLevel((m:GetFrameLevel() or 125) + 12)
    if Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(m, 8)
    end
    m.title:SetText(L["Multiple characters match '%s'; select the exact FirstName Surname:"]:format(entry.displayName or entry.firstName or "?"))

    local dirByLookup = ns.Store and ns.Store.socialDirectoryByLookup
    local choices = {}
    for _, c in ipairs(entry.ambiguousChoices) do
        local dirRow = c.lookupKey and dirByLookup and dirByLookup[c.lookupKey]
        local isGuild = (dirRow and dirRow.sources and dirRow.sources.guild == true) or (Compat.IsGuildMember and Compat.IsGuildMember(c.fullName))
        local isFriend = dirRow and dirRow.sources and (dirRow.sources.friend == true or dirRow.sources.bnet == true)
        choices[#choices + 1] = {
            data = c,
            isGuild = isGuild == true,
            isFriend = isFriend == true,
        }
    end
    table.sort(choices, function(a, b)
        local ag, bg = (a.isGuild == true), (b.isGuild == true)
        if ag ~= bg then return ag end
        local af, bf = (a.isFriend == true), (b.isFriend == true)
        if af ~= bf then return af end
        local al, bl = (a.data and a.data.level or 0), (b.data and b.data.level or 0)
        if al ~= bl then return al > bl end
        return tostring(a.fullName or "") < tostring(b.fullName or "")
    end)

    local shown = math.min(#choices, 8)
    for i = 1, 8 do
        local rb = m.rows[i]
        if i <= shown then
            local rec = choices[i]
            local c = rec.data
            rb._choice = c
            local hex = Compat.ClassHex(c.classFile)
            local details = {}
            if rec.isGuild then details[#details + 1] = "|cff40d973[" .. L["Guild"] .. "]|r" end
            if rec.isFriend then details[#details + 1] = "|cff59c7ff[" .. L["Friend"] .. "]|r" end
            if c.level and c.level > 0 then details[#details + 1] = L["Lv %d"]:format(c.level) end
            if c.guild and c.guild ~= "" then details[#details + 1] = "<" .. c.guild .. ">" end
            if c.area and c.area ~= "" then details[#details + 1] = c.area end
            local suffix = (#details > 0) and ("  |cff9da7b5" .. table.concat(details, " · ") .. "|r") or ""
            Theme:StyleButton(rb, "default")
            Theme:SetButtonText(rb, hex .. (c.fullName or "?") .. "|r" .. suffix)
            rb:Show()
        else
            rb._choice = nil
            rb:Hide()
        end
    end
    m:SetHeight(72 + shown * 28)
    m:Show()
    if m.Raise then m:Raise() end
end

local function OpenAddFriendModal()
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Add Friend"],
            L["Adds a same-faction character to your WoW Friends list or sends a Battle.net friend request when you type a BattleTag (Name#1234) or email."],
            L["Enter a character name (including two-word names) or a BattleTag and click Add. Unavailable during combat."],
            { target = m }
        )
    end
    m.title:SetText(L["Add Friend (Character Name or BattleTag#1234):"])
    local prefill = ""
    if UnitExists and UnitIsPlayer and UnitIsFriend and ns.Safe
        and ns.Safe.Bool(ns.Safe.Call(UnitExists, "target")) == true
        and ns.Safe.Bool(ns.Safe.Call(UnitIsPlayer, "target")) == true
        and ns.Safe.Bool(ns.Safe.Call(UnitIsFriend, "player", "target")) == true
    then
        local guid = ns.Safe.String(ns.Safe.Call(UnitGUID, "target"))
        local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("target", guid, nil, true)
        local cand = (resolved and resolved.fullName) or ns.Safe.String(ns.Safe.Call(UnitName, "target"))
        if cand and not Compat.IsMe(cand, guid) then
            prefill = cand
        end
    end
    m.input:SetMaxLetters(64)
    m.input:SetText(prefill)
    Theme:SetButtonText(m.btnSave, L["Add"])
    Theme:AutoFitButton(m.btnSave, 88, 20)

    local function Commit()
        local raw = Compat.Trim(m.input:GetText() or "")
        if raw ~= "" then
            local isBNetTag = (raw:find("#", 1, true) ~= nil) or (raw:find("@", 1, true) ~= nil)
            local ok = false
            if isBNetTag and Compat.SendBNetFriendInvite then
                ok = Compat.SendBNetFriendInvite(raw, "")
                if ok then
                    ns:Print("%s", L["Battle.net friend request sent."])
                end
            elseif Compat.AddCharacterFriend then
                ok = Compat.AddCharacterFriend(raw)
            end
            if not ok then
                ns:Print("%s", L["Cannot modify friends while in combat."])
            end
        end
        m.input:ClearFocus()
        m:Hide()
    end
    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    if prefill ~= "" then
        m.input:HighlightText()
    end
end

local function OpenNativeFriendNoteModal(item)
    if not item then return end
    local isChar = item.sources and item.sources.friend == true
    local isBNet = item.sources and item.sources.bnet == true and item.bnetAccountID ~= nil
    if not isChar and not isBNet then return end

    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Blizzard Friend Note"],
            L["Updates the official note stored on your WoW or Battle.net Friends list for this contact."],
            L["Type the new note and click Save. Unavailable while you are in combat."],
            { target = m }
        )
    end
    local rawCharName = item.displayName or item.bnetName or "?"
    local isStreamer = Compat and Compat.IsStreamerMode and Compat.IsStreamerMode()
    local shownCharTitle = (isStreamer and (item.hasCharacterName == false or rawCharName:find("#", 1, true)) and Compat.MaskStreamerBNetName)
        and Compat.MaskStreamerBNetName(rawCharName)
        or rawCharName
    local shownBNetTitle = (isStreamer and Compat.MaskStreamerBNetName)
        and Compat.MaskStreamerBNetName(item.bnetName or rawCharName)
        or (item.bnetName or rawCharName)
    if isChar then
        m.title:SetText(L["Edit Blizzard Friend Note for %s:"]:format(shownCharTitle))
        m.input:SetMaxLetters(48)
        m.input:SetText(item.friendNote or "")
    else
        m.title:SetText(L["Edit Battle.net Note for %s:"]:format(shownBNetTitle))
        m.input:SetMaxLetters(120)
        m.input:SetText(item.bnetNote or "")
    end

    local function Commit()
        local nextNote = m.input:GetText() or ""
        local ok = false
        if isChar and Compat.SetCharacterFriendNote then
            ok = Compat.SetCharacterFriendNote(rawCharName, nextNote)
        elseif isBNet and Compat.SetBNetFriendNote then
            ok = Compat.SetBNetFriendNote(item.bnetAccountID, nextNote)
        end
        if not ok then
            ns:Print("%s", L["Cannot update Blizzard friend note while in combat."])
        end
        m.input:ClearFocus()
        m:Hide()
    end
    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

local function OpenRemoveFriendConfirmModal(item, mode)
    if not item then return end
    local removeBNet = (mode == "bnet")
        or ((mode == nil) and (not (item.sources and item.sources.friend)) and (item.sources and item.sources.bnet and item.bnetAccountID ~= nil))
    if removeBNet then
        if not (item.sources and item.sources.bnet and item.bnetAccountID ~= nil) then return end
    else
        if not (item.sources and item.sources.friend) then return end
    end
    local targetName = removeBNet and (item.bnetName or item.displayName or "Battle.net") or (item.displayName or item.name)
    if not targetName or targetName == "" then return end
    local shownName = targetName
    if removeBNet and Compat and Compat.IsStreamerMode and Compat.IsStreamerMode() and Compat.MaskStreamerBNetName then
        shownName = Compat.MaskStreamerBNetName(targetName)
    end

    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            removeBNet and L["Help: Remove Battle.net Friend"] or L["Help: Remove WoW Friend"],
            removeBNet
                and L["Asks for confirmation before removing this contact from your Battle.net Friends list."]
                or L["Asks for confirmation before removing this character from your official WoW Friends list."],
            L["Click Remove to confirm or Cancel to keep this friend. Local SocialCentral notes/aliases stay safe unless you remove them too."],
            { target = m }
        )
    end
    m:SetHeight(148)
    m.title:SetText(
        removeBNet
            and L["Remove %s from your Battle.net Friends list?"]:format(shownName)
            or L["Remove %s from your WoW Character Friends list?"]:format(shownName)
    )
    m.input:ClearFocus()
    m.input:Hide()
    Theme:SetButtonText(m.btnSave, L["Remove"])
    Theme:AutoFitButton(m.btnSave, 92, 20)
    Theme:StyleButton(m.btnSave, "danger")

    m.btnSave:SetScript("OnClick", function()
        local ok = false
        if removeBNet and Compat.RemoveBNetFriend then
            ok = Compat.RemoveBNetFriend(item.bnetAccountID)
            if ok and ns.Social and ns.Social.QueueScan then
                ns.Social:QueueScan(0.5)
            end
        elseif Compat.RemoveCharacterFriend then
            ok = Compat.RemoveCharacterFriend(targetName)
        end
        if not ok then
            ns:Print("%s", L["Cannot modify friends while in combat."])
        end
        m:Hide()
    end)
    m:Show()
    if m.Raise then m:Raise() end
end

local TAG_LABELS = {
    NONE = L["No Status"],
    LFG = L["LFG (Looking for Group)"],
    MPLUS = L["Dungeons"],
    RAID = L["Raid Ready"],
    PVP = L["PvP / Arena"],
    LEVELING = L["Leveling / Questing"],
    CRAFTING = L["Crafting / Professions"],
    BUSY = L["Busy"],
}

local CAT_LABELS = {
    DUNGEON = L["Dungeons"],
    QUEST = L["Group Quest"],
    RAID = L["Raid"],
    BOSS = L["World Boss"],
    PVP = L["PvP"],
    GUILD = L["Guild Event"],
}

local ROLE_LABELS = {
    TANK = L["Tank"],
    HEALER = L["Healer"],
    DPS = L["DPS"],
    MAYBE = L["Maybe"],
    DECLINE = L["Leave / Decline"],
}

local function OpenClanNoteModal(currentTag, currentNote)
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Clan Status Note"],
            L["Adds an optional short note next to your current Guild Hub status (such as Looking for Tank or Crafting Enchants)."],
            L["Write a brief message and click Save to share it with online guildmates using Guild Sync."],
            { target = m }
        )
    end
    Theme:ApplyBackdrop(m, "window")
    m.title:SetText(L["Set Clan Status Note (optional):"])
    m.input:SetText(currentNote or "")
    m.btnSave:Show()
    Theme:SetButtonText(m.btnSave, L["Save"])

    local function Commit()
        if ns.Clan then
            ns.Clan:SetMyStatus(currentTag or "LFG", m.input:GetText() or "")
        end
        m.input:ClearFocus()
        m:Hide()
    end

    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

local function FlowButtonGroup(container, btnList, gapX, gapY, startY)
    return Theme:FlowButtonGroup(container, btnList, gapX, gapY, startY)
end

local function FlowClanCtxToolbar(container, btnList, gapX, gapY, splitRightFrom)
    if not container or not btnList or #btnList == 0 then
        return 24
    end
    local avail = math.floor((container:GetWidth() or 0) + 0.5)
    if avail <= 20 then
        avail = 320
    end
    local vis = {}
    local totalW = 0
    for i, b in ipairs(btnList) do
        if b and b:IsShown() then
            local bw = math.floor((b._scAutoFitW or b:GetWidth() or 60) + 0.5)
            local helpExtra = b._pairedHelp and (math.floor((b._pairedHelp:GetWidth() or 18) + 0.5) + 4) or 0
            local uw = bw + helpExtra
            vis[#vis + 1] = { btn = b, uw = uw, origIdx = i }
            totalW = totalW + uw + ((#vis > 1) and (gapX or 4) or 0)
        end
    end
    if #vis > 0 and splitRightFrom and (totalW + 12) <= avail then
        local prevL, prevR
        for _, entry in ipairs(vis) do
            local b = entry.btn
            if entry.origIdx < splitRightFrom then
                b:ClearAllPoints()
                if not prevL then
                    b:SetPoint("LEFT", container, "LEFT", 0, 0)
                else
                    b:SetPoint("LEFT", prevL, "RIGHT", gapX or 4, 0)
                end
                if b._pairedHelp then
                    b._pairedHelp:ClearAllPoints()
                    b._pairedHelp:SetPoint("LEFT", b, "RIGHT", 4, 0)
                    prevL = b._pairedHelp
                else
                    prevL = b
                end
            end
        end
        for j = #vis, 1, -1 do
            local entry = vis[j]
            if entry.origIdx >= splitRightFrom then
                local b = entry.btn
                b:ClearAllPoints()
                if b._pairedHelp then
                    b._pairedHelp:ClearAllPoints()
                    if not prevR then
                        b._pairedHelp:SetPoint("RIGHT", container, "RIGHT", 0, 0)
                    else
                        b._pairedHelp:SetPoint("RIGHT", prevR, "LEFT", -(gapX or 4), 0)
                    end
                    b:SetPoint("RIGHT", b._pairedHelp, "LEFT", -4, 0)
                else
                    if not prevR then
                        b:SetPoint("RIGHT", container, "RIGHT", 0, 0)
                    else
                        b:SetPoint("RIGHT", prevR, "LEFT", -(gapX or 4), 0)
                    end
                end
                prevR = b
            end
        end
        return 24
    end
    return FlowButtonGroup(container, btnList, gapX, gapY, 0)
end

local function OpenMotdModal()
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Guild Message of the Day"],
            L["Updates your Guild's official Message of the Day shown whenever guild members log in."],
            L["Edit the announcement text below and click Save (requires guild MOTD permission)."],
            { target = m }
        )
    end
    Theme:ApplyBackdrop(m, "window")
    m.title:SetText(L["Edit Guild Message of the Day (MOTD):"])
    local info = ns.Store and ns.Store.guildInfo
    m.input:SetText((info and info.motd) or "")
    m.btnSave:Show()
    Theme:SetButtonText(m.btnSave, L["Save"])

    local function Commit()
        if ns.Clan then
            ns.Clan:SetGuildMOTD(m.input:GetText() or "")
        end
        m.input:ClearFocus()
        m:Hide()
    end

    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

local function OpenGuildInviteModal()
    if ns.Clan and ns.Clan.CanInviteToGuild and not ns.Clan:CanInviteToGuild() then
        ns:Print(L["Your guild rank does not have permission to invite members."])
        return
    end
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Safe Guild Invite"],
            L["Prepares a safe /ginvite chat command (pre-filled from your current target if friendly and not in your guild)."],
            L["Confirm the player name and click Generate /ginvite, then press Ctrl+C and paste into WoW chat."],
            { target = m }
        )
    end
    Theme:ApplyBackdrop(m, "window")
    m.title:SetText(L["Invite to Guild (Safe /ginvite Command):"])
    local prefill = ""
    if UnitExists and UnitIsPlayer and UnitIsFriend
        and Safe.Value(Safe.Call(UnitExists, "target")) == true
        and Safe.Value(Safe.Call(UnitIsPlayer, "target")) == true
        and Safe.Value(Safe.Call(UnitIsFriend, "player", "target")) == true
        and not (UnitIsUnit and Safe.Value(Safe.Call(UnitIsUnit, "player", "target")) == true)
    then
        local tGuid = Safe.String(Safe.Call(UnitGUID, "target"))
        local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("target", tGuid, nil, true)
        local tName = (resolved and resolved.fullName) or Safe.String(Safe.Call(UnitName, "target"))
        if tName and tName ~= "" and not (Compat.IsGuildMember and Compat.IsGuildMember(tName, tGuid, tName)) then
            prefill = tName
        end
    end
    m.input:SetText(prefill)
    m.btnSave:Show()
    Theme:SetButtonText(m.btnSave, L["Generate /ginvite"])
    Theme:AutoFitButton(m.btnSave, 112, 20)

    local function Commit()
        local raw = Compat.CleanInput(m.input:GetText() or "")
        if not raw or raw == "" then return end
        local clean = (Compat.FormatForeverTarget and Compat.FormatForeverTarget(raw)) or raw
        if not clean or clean == "" then return end
        local slashTarget = clean:gsub("%s+", "-")
        m.input:ClearFocus()
        m:Hide()
        OpenCopyModal(
            "/ginvite " .. slashTarget,
            L["Guild Invite Command (Ctrl+C)"],
            L["Blizzard blocks addons from sending guild invites directly. Copy the command below (Ctrl+C), paste it in chat (Ctrl+V), and press Enter."]
        )
    end

    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    if prefill ~= "" then
        m.input:HighlightText()
    end
end

local function OpenPublicNoteModal(memberItem)
    if not memberItem or not memberItem.lookupKey then return end
    local m = EnsureModal()
    if Theme.SetHelpButtonInfo then
        Theme:SetHelpButtonInfo(
            m.helpBtn,
            L["Help: Guild Public Note"],
            L["Edits this member's official Guild Public Note (visible to the entire guild, up to 31 characters)."],
            L["Enter the note and click Save (requires guild permission to edit public notes)."],
            { target = m }
        )
    end
    Theme:ApplyBackdrop(m, "window")
    m.title:SetText(L["Edit Guild Public Note (%s):"]:format(memberItem.displayName or "?"))
    m.input:SetMaxLetters(31)
    m.input:SetText(memberItem.note or "")
    m.btnSave:Show()
    Theme:SetButtonText(m.btnSave, L["Save"])

    local function Commit()
        if ns.Clan and ns.Clan.SetMemberPublicNote then
            ns.Clan:SetMemberPublicNote(memberItem.lookupKey, m.input:GetText() or "")
        end
        m.input:ClearFocus()
        m:Hide()
    end

    m.btnSave:SetScript("OnClick", Commit)
    m.input:SetScript("OnEnterPressed", Commit)
    m:Show()
    if m.Raise then m:Raise() end
    m.input:SetFocus()
    m.input:HighlightText()
end

local function ReflowEventModal()
    if not eventModalFrame or not eventModalFrame._catHolder then return end
    local m = eventModalFrame
    local catsH = FlowButtonGroup(m._catHolder, m._catBtnOrder or {}, 5, 4, 0)
    m._catHolder:SetHeight(math.max(22, catsH))
    local presH = m._presetHolder and FlowButtonGroup(m._presetHolder, m._presetBtns or {}, 5, 4, 0) or 22
    if m._presetHolder then
        m._presetHolder:SetHeight(math.max(22, presH))
    end
end

local function OpenEventModal(prefillTitle, prefillWhen, prefillCat)
    if not eventModalFrame then
        local m = CreateFrame("Frame", "SocialCentralEventModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(536, 472)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_event" })
        table.insert(UISpecialFrames, "SocialCentralEventModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Create Clan Event Call"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.titleInput then m.titleInput:ClearFocus() end
                if m.whenInput then m.whenInput:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Create Clan Event Call"],
            L["Schedules a Guild or Allied Clan event with presets, role slots (Tank/Healer/DPS), and optional in-game Blizzard Guild Calendar sync."],
            L["Pick a category or quick preset, enter title & date/time, set slot caps or Alliance sharing, and click Publish Event."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)

        local catLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        catLbl:SetPoint("TOPLEFT", 16, -42)
        catLbl:SetPoint("TOPRIGHT", -16, -42)
        catLbl:SetJustifyH("LEFT")
        catLbl:SetText(L["Category:"])

        local catHolder = CreateFrame("Frame", nil, m)
        catHolder:SetPoint("TOPLEFT", catLbl, "BOTTOMLEFT", 0, -4)
        catHolder:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        catHolder:SetHeight(24)
        m._catHolder = catHolder

        m._cat = "DUNGEON"
        m._catBtns = {}
        m._catBtnOrder = {}
        local cats = { "DUNGEON", "QUEST", "RAID", "BOSS", "PVP", "GUILD" }
        for _, cId in ipairs(cats) do
            local btn = Theme:CreateButton(catHolder, 72, 22, CAT_LABELS[cId] or cId, "default")
            Theme:AutoFitButton(btn, 58, 12, 130)
            btn:SetScript("OnClick", function()
                m._cat = cId
                for _, item in ipairs(m._catBtns) do
                    Theme:SetButtonActive(item.btn, m._cat == item.id, "default")
                end
            end)
            table.insert(m._catBtns, { id = cId, btn = btn })
            table.insert(m._catBtnOrder, btn)
        end

        local presetLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        presetLbl:SetPoint("TOPLEFT", catHolder, "BOTTOMLEFT", 0, -8)
        presetLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        presetLbl:SetJustifyH("LEFT")
        presetLbl:SetText(L["Quick Activity Presets (from Game / Dungeon):"])

        local presetHolder = CreateFrame("Frame", nil, m)
        presetHolder:SetPoint("TOPLEFT", presetLbl, "BOTTOMLEFT", 0, -4)
        presetHolder:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        presetHolder:SetHeight(24)
        m._presetHolder = presetHolder
        m._presetBtns = {}

        local titleLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        titleLbl:SetPoint("TOPLEFT", presetHolder, "BOTTOMLEFT", 0, -8)
        titleLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        titleLbl:SetJustifyH("LEFT")
        titleLbl:SetWordWrap(false)
        titleLbl:SetText(L["Event Title (e.g. Blackrock Depths, Molten Core):"])

        local titleInput = Theme:CreateEditBox(m, { height = 24, maxLetters = 40 })
        titleInput:SetPoint("TOPLEFT", titleLbl, "BOTTOMLEFT", 0, -4)
        titleInput:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        m.titleInput = titleInput

        local whenLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        whenLbl:SetPoint("TOPLEFT", titleInput, "BOTTOMLEFT", 0, -8)
        whenLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        whenLbl:SetJustifyH("LEFT")
        whenLbl:SetWordWrap(false)
        whenLbl:SetText(L["When (e.g. Now, Today 21:00):"])

        local whenInput = Theme:CreateEditBox(m, { width = 148, height = 24, maxLetters = 24 })
        whenInput:SetPoint("TOPLEFT", whenLbl, "BOTTOMLEFT", 0, -4)
        m.whenInput = whenInput

        m._timeBtns = {}
        local prevTB = whenInput
        for _, tm in ipairs({
            { label = L["Now"], val = L["Now"], h = 20 },
            { label = "20:00", val = "20:00", h = 20 },
            { label = "21:00", val = "21:00", h = 21 },
            { label = "22:00", val = "22:00", h = 22 },
            { label = L["Tomorrow"], val = L["Tomorrow 20:00"], h = 20 },
        }) do
            local tb = Theme:CreateButton(m, 50, 22, tm.label, "default")
            Theme:AutoFitButton(tb, 44, 16, 150)
            tb:SetPoint("LEFT", prevTB, "RIGHT", 4, 0)
            tb:SetScript("OnClick", function()
                whenInput:SetText(tm.val)
                m._calHour = tm.h
            end)
            table.insert(m._timeBtns, tb)
            prevTB = tb
        end

        local slotsLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slotsLbl:SetPoint("TOPLEFT", whenInput, "BOTTOMLEFT", 0, -10)
        slotsLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        slotsLbl:SetJustifyH("LEFT")
        slotsLbl:SetWordWrap(false)
        slotsLbl:SetText(L["Role Slots & Min Level (optional):"])

        local slotsRow = CreateFrame("Frame", nil, m)
        slotsRow:SetPoint("TOPLEFT", slotsLbl, "BOTTOMLEFT", 0, -4)
        slotsRow:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        slotsRow:SetHeight(24)

        local function MakeSmallNumInput(anchorTo, lblText)
            local l = slotsRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            if anchorTo then
                l:SetPoint("LEFT", anchorTo, "RIGHT", 12, 0)
            else
                l:SetPoint("LEFT", slotsRow, "LEFT", 0, 0)
            end
            l:SetText(lblText)
            local box = Theme:CreateEditBox(slotsRow, { width = 38, height = 22, numeric = true, maxLetters = 2 })
            box:SetJustifyH("CENTER")
            box:SetPoint("LEFT", l, "RIGHT", 5, 0)
            box:SetScript("OnEscapePressed", function() m:Hide() end)
            return box
        end

        m.tankIn = MakeSmallNumInput(nil, "T:")
        m.healIn = MakeSmallNumInput(m.tankIn, "H:")
        m.dpsIn = MakeSmallNumInput(m.healIn, "D:")
        m.lvlIn = MakeSmallNumInput(m.dpsIn, L["Min Lv:"])

        local roleLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        roleLbl:SetPoint("TOPLEFT", slotsRow, "BOTTOMLEFT", 0, -10)
        roleLbl:SetText(L["My Role:"])
        m._myRole = "DPS"
        m._roleBtns = {}
        local prevRB = roleLbl
        for _, rId in ipairs({ "TANK", "HEALER", "DPS" }) do
            local rb = Theme:CreateButton(m, 64, 20, ROLE_LABELS[rId] or rId, "default")
            Theme:AutoFitButton(rb, 54, 12, 92)
            rb:SetPoint("LEFT", prevRB, "RIGHT", 6, 0)
            rb:SetScript("OnClick", function()
                m._myRole = rId
                for _, item in ipairs(m._roleBtns) do
                    Theme:SetButtonActive(item.btn, m._myRole == item.id, "default")
                end
            end)
            table.insert(m._roleBtns, { id = rId, btn = rb })
            prevRB = rb
        end

        local calCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        calCb:SetSize(22, 22)
        calCb:SetPoint("TOPLEFT", roleLbl, "BOTTOMLEFT", -2, -8)
        local calLbl = calCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        calLbl:SetPoint("LEFT", calCb, "RIGHT", 4, 0)
        calLbl:SetText(L["Also post to WoW Guild Calendar (Officers)"])
        calCb._label = calLbl
        m.calCheck = calCb
        AddHelp(m, calLbl, L["Help: WoW Guild Calendar"], L["Attempts to register a guild signup event in Blizzard's native in-game Calendar if your guild rank allows it."], L["All SocialCentral Clan events sync safely in the addon even without officer calendar permission."])

        local gchatCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        gchatCb:SetSize(22, 22)
        gchatCb:SetPoint("TOPLEFT", calCb, "BOTTOMLEFT", 0, -2)
        local gchatLbl = gchatCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        gchatLbl:SetPoint("LEFT", gchatCb, "RIGHT", 4, 0)
        gchatLbl:SetText(L["Also pre-fill Guild Chat (/g) on Save"])
        gchatCb._label = gchatLbl
        m.gchatCheck = gchatCb

        local allyCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        allyCb:SetSize(22, 22)
        allyCb:SetPoint("TOPLEFT", gchatCb, "BOTTOMLEFT", 0, -2)
        local allyLbl = allyCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        allyLbl:SetPoint("LEFT", allyCb, "RIGHT", 4, 0)
        allyLbl:SetText(L["Also share with mutually authorized Allied Guilds"])
        allyCb._label = allyLbl
        m.allyShareCheck = allyCb
        m.allyShareLbl = allyLbl
        AddHelp(
            m,
            allyLbl,
            L["Help: Shared Allied Guild Events"],
            L["Shares this Event Call and its Tank/Healer/DPS signups with Allied Guilds that have mutually authorized event sharing."],
            L["Requires both your guild leadership (or delegated Alliance Manager) and the Allied Guild's leadership to enable event sharing in Diplomacy."]
        )

        local syncTip = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        syncTip:SetPoint("BOTTOMLEFT", 16, 18)
        syncTip:SetJustifyH("LEFT")
        syncTip:SetWordWrap(true)
        m.syncTip = syncTip

        local btnSave = Theme:CreateButton(m, 96, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 90, 20)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 96, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 90, 20)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        m.btnCancel = btnCancel
        syncTip:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)

        btnCancel:SetScript("OnClick", function()
            titleInput:ClearFocus()
            whenInput:ClearFocus()
            m:Hide()
        end)
        titleInput:SetScript("OnEscapePressed", function() m:Hide() end)
        whenInput:SetScript("OnEscapePressed", function() m:Hide() end)

        local function SubmitEvent()
            if ns.Clan then
                local titleStr = titleInput:GetText() or ""
                local whenStr = whenInput:GetText() or ""
                local allowAllies = (not m.allyShareCheck or m.allyShareCheck:GetChecked()) and true or false
                local ok, createdEvt = ns.Clan:CreateEventCall(
                    m._cat,
                    titleStr,
                    whenStr,
                    m.tankIn:GetText(),
                    m.healIn:GetText(),
                    m.dpsIn:GetText(),
                    m.lvlIn:GetText(),
                    m._myRole,
                    allowAllies
                )
                if ok then
                    if m.calCheck and m.calCheck:GetChecked() then
                        local dayOff, calH, calM = 0, (m._calHour or 20), 0
                        if ns.Clan.ParseEventWhenDateTime then
                            local parsedOff, parsedH, parsedM = ns.Clan:ParseEventWhenDateTime(whenStr)
                            dayOff = parsedOff or 0
                            calH = parsedH or calH
                            calM = parsedM or 0
                        else
                            calH = tonumber(whenStr:match("^(%d+)%s*:")) or calH
                        end
                        local calOk, calErr = ns.Clan:PublishGameCalendarEvent(m._cat, titleStr, whenStr, dayOff, calH, calM)
                        if calOk then
                            ns:Print(L["Posted event to both SocialCentral Clan and WoW Guild Calendar."])
                        elseif calErr then
                            ns:Print(calErr)
                        end
                    end
                    local shareGchat = m.gchatCheck and m.gchatCheck:GetChecked()
                    titleInput:ClearFocus()
                    whenInput:ClearFocus()
                    m:Hide()
                    if shareGchat and createdEvt and ns.Clan.ShareEventToGuildChat then
                        ns.Clan:ShareEventToGuildChat(createdEvt)
                    end
                end
            end
        end
        btnSave:SetScript("OnClick", SubmitEvent)
        whenInput:SetScript("OnEnterPressed", SubmitEvent)

        eventModalFrame = m
    end

    -- Refresh dynamic Quick Presets from live Game Summary (reusing pooled buttons)
    eventModalFrame._presetPool = eventModalFrame._presetPool or {}
    for _, b in ipairs(eventModalFrame._presetPool) do
        b:Hide()
    end
    wipe(eventModalFrame._presetBtns)
    if ns.Clan then
        local presets = ns.Clan:GetDungeonQuickPresets()
        for idx = 1, math.min(5, #presets) do
            local pr = presets[idx]
            local pb = eventModalFrame._presetPool[idx]
            if not pb then
                pb = Theme:CreateButton(eventModalFrame._presetHolder, 90, 20, pr.label, "default")
                eventModalFrame._presetPool[idx] = pb
            else
                Theme:SetButtonText(pb, pr.label)
                Theme:StyleButton(pb, "default")
                pb:Show()
            end
            Theme:AutoFitButton(pb, 60, 12, 170)
            pb:SetScript("OnClick", function()
                eventModalFrame._cat = pr.category or "DUNGEON"
                eventModalFrame.titleInput:SetText(pr.label)
                if pr.category == "DUNGEON" then
                    if eventModalFrame.tankIn:GetText() == "" then eventModalFrame.tankIn:SetText("1") end
                    if eventModalFrame.healIn:GetText() == "" then eventModalFrame.healIn:SetText("1") end
                    if eventModalFrame.dpsIn:GetText() == "" then eventModalFrame.dpsIn:SetText("3") end
                elseif pr.category == "QUEST" then
                    local sg = tonumber(pr.suggestedGroup) or 0
                    if sg >= 2 and eventModalFrame.dpsIn:GetText() == "" then
                        eventModalFrame.dpsIn:SetText(tostring(sg))
                    end
                elseif pr.category == "RAID" then
                    if eventModalFrame.tankIn:GetText() == "" then eventModalFrame.tankIn:SetText("2") end
                    if eventModalFrame.healIn:GetText() == "" then eventModalFrame.healIn:SetText("4") end
                    if eventModalFrame.dpsIn:GetText() == "" then eventModalFrame.dpsIn:SetText("14") end
                end
                for _, item in ipairs(eventModalFrame._catBtns) do
                    Theme:SetButtonActive(item.btn, eventModalFrame._cat == item.id, "default")
                end
            end)
            table.insert(eventModalFrame._presetBtns, pb)
        end
    end

    PrepareTopOverlayModal(eventModalFrame, 840)
    local evPal = Theme:GetPalette()
    Theme:ApplyBackdrop(eventModalFrame, "window", evPal)
    if eventModalFrame.title and evPal then
        local tg = evPal.textGold or evPal.accent or { 1.0, 0.85, 0.30 }
        eventModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    Theme:StyleButton(eventModalFrame.topCloseBtn, "default")
    if eventModalFrame.helpBtn and eventModalFrame.helpBtn.RefreshTheme then
        eventModalFrame.helpBtn:RefreshTheme()
    end
    Theme:StyleButton(eventModalFrame.btnSave, "primary")
    Theme:StyleButton(eventModalFrame.btnCancel, "default")
    for _, pb in ipairs(eventModalFrame._presetBtns or {}) do
        Theme:StyleButton(pb, "default")
    end
    if type(prefillCat) == "string" and CAT_LABELS[prefillCat] then
        eventModalFrame._cat = prefillCat
    end
    for _, item in ipairs(eventModalFrame._catBtns) do
        Theme:StyleButton(item.btn, "default")
        Theme:SetButtonActive(item.btn, eventModalFrame._cat == item.id, "default")
    end
    for _, tb in ipairs(eventModalFrame._timeBtns or {}) do
        Theme:StyleButton(tb, "default")
    end

    local defaultRole = ns.Clan and ns.Clan:GetMySpecAndRole() or "DPS"
    eventModalFrame._myRole = defaultRole
    for _, item in ipairs(eventModalFrame._roleBtns or {}) do
        Theme:StyleButton(item.btn, "default")
        Theme:SetButtonActive(item.btn, eventModalFrame._myRole == item.id, "default")
    end

    local sum = ns.Clan and ns.Clan:GetPlayerGameSummary()
    eventModalFrame.calCheck:SetChecked(false)
    eventModalFrame.calCheck:SetEnabled((sum and sum.canEditCalendar) and true or false)
    if eventModalFrame.gchatCheck then
        eventModalFrame.gchatCheck:SetChecked(false)
    end
    local mutualList = (ns.Clan and ns.Clan.GetMutuallyAuthorizedAlliedGuilds) and ns.Clan:GetMutuallyAuthorizedAlliedGuilds() or {}
    if eventModalFrame.allyShareCheck then
        eventModalFrame.allyShareCheck:SetChecked(true)
    end
    if Theme.StyleCheckbox then
        Theme:StyleCheckbox(eventModalFrame.calCheck, eventModalFrame.calCheck._label)
        Theme:StyleCheckbox(eventModalFrame.gchatCheck, eventModalFrame.gchatCheck and eventModalFrame.gchatCheck._label)
        Theme:StyleCheckbox(eventModalFrame.allyShareCheck, eventModalFrame.allyShareLbl)
    end
    if eventModalFrame.allyShareLbl then
        eventModalFrame.allyShareLbl:SetText((#mutualList == 1)
            and L["Also share with mutually authorized Allied Guilds (1 active)"]
            or string.format(L["Also share with mutually authorized Allied Guilds (%d active)"], #mutualList))
    end
    if eventModalFrame.syncTip then
        local syncOn = ns.db and ns.db.settings and ns.db.settings.clanSync == true
        eventModalFrame.syncTip:SetText(syncOn
            and ("|cff3fb950" .. L["Guild Sync is ON — shares automatically with [SC] peers."] .. "|r")
            or ("|cffffd24d" .. L["Guild Sync is OFF — saved locally (use '/g' below to announce to everyone)."] .. "|r"))
    end
    eventModalFrame._calHour = 20
    eventModalFrame.titleInput:SetText(type(prefillTitle) == "string" and prefillTitle or "")
    eventModalFrame.whenInput:SetText((type(prefillWhen) == "string" and prefillWhen ~= "") and prefillWhen or L["Now"])
    eventModalFrame.tankIn:SetText("")
    eventModalFrame.healIn:SetText("")
    eventModalFrame.dpsIn:SetText("")
    eventModalFrame.lvlIn:SetText("")
    eventModalFrame:Show()
    if eventModalFrame.Raise then eventModalFrame:Raise() end
    ReflowEventModal()
    eventModalFrame.titleInput:SetFocus()
end

local function OpenClanInfoModal()
    if not clanInfoModalFrame then
        local m = CreateFrame("Frame", "SocialCentralClanInfoModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(590, 424)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_clan_info" })
        table.insert(UISpecialFrames, "SocialCentralClanInfoModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Clan Management & Info"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.sumIn then m.sumIn:ClearFocus() end
                if m.schIn then m.schIn:ClearFocus() end
                if m.rulIn then m.rulIn:ClearFocus() end
                if m.conIn then m.conIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Clan Management & Info"],
            L["Stores your guild's shared identity card — focus, raid schedule, loot & comms rules, contacts, and who can edit or announce diplomacy."],
            L["Fill out your guild details and click Save to sync them with guildmates who have Guild Sync active."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)

        local metaLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        metaLbl:SetPoint("TOPLEFT", 16, -40)
        metaLbl:SetPoint("TOPRIGHT", -16, -40)
        metaLbl:SetJustifyH("LEFT")
        metaLbl:SetWordWrap(false)
        m.metaLbl = metaLbl

        local sumLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sumLbl:SetPoint("TOPLEFT", 16, -64)
        sumLbl:SetText(L["Clan Focus / Summary:"])
        local sumIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 160, placeholder = L["e.g. Progression Guild · Dungeons & Raids nightly"] })
        sumIn:SetPoint("TOPLEFT", 16, -82)
        sumIn:SetPoint("TOPRIGHT", -16, -82)
        m.sumIn = sumIn

        local schLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        schLbl:SetPoint("TOPLEFT", 16, -118)
        schLbl:SetText(L["Event Schedule / Core Hours:"])
        local schIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 120, placeholder = L["e.g. Tue/Thu/Sun 20:30 Server Time"] })
        schIn:SetPoint("TOPLEFT", 16, -136)
        schIn:SetPoint("TOPRIGHT", -16, -136)
        m.schIn = schIn

        local rulLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rulLbl:SetPoint("TOPLEFT", 16, -172)
        rulLbl:SetText(L["Clan Rules / Loot & Comms:"])
        local rulIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 160, placeholder = L["e.g. Respect everyone · Discord required for raids"] })
        rulIn:SetPoint("TOPLEFT", 16, -190)
        rulIn:SetPoint("TOPRIGHT", -16, -190)
        m.rulIn = rulIn

        local conLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        conLbl:SetPoint("TOPLEFT", 16, -226)
        conLbl:SetText(L["Officers / Recruitment Contacts:"])
        local conIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 120, placeholder = L["e.g. GM / Raid Lead / Class Officers"] })
        conIn:SetPoint("TOPLEFT", 16, -244)
        conIn:SetPoint("TOPRIGHT", -16, -244)
        m.conIn = conIn

        local editModeLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        editModeLbl:SetPoint("TOPLEFT", 16, -284)
        editModeLbl:SetText(L["Who can edit & broadcast Clan Info / Diplomacy:"])

        m._editMode = "OFFICERS"
        m._modeBtns = {}
        local btnLeader = Theme:CreateButton(m, 140, 22, L["Guild Leader Only"], "default")
        local wLeader = Theme:AutoFitButton(btnLeader, 114, 14, 202)
        btnLeader:SetPoint("TOPLEFT", 16, -304)
        btnLeader:SetScript("OnClick", function()
            if not m._isLeader then return end
            m._editMode = "LEADER"
            Theme:SetButtonActive(btnLeader, true, "default")
            Theme:SetButtonActive(m._btnOff, false, "default")
            Theme:SetButtonActive(m._btnAll, false, "default")
        end)

        local btnOff = Theme:CreateButton(m, 140, 22, L["Officers Only"], "default")
        local wOff = Theme:AutoFitButton(btnOff, 110, 14, 175)
        btnOff:SetPoint("LEFT", btnLeader, "RIGHT", 8, 0)
        btnOff:SetScript("OnClick", function()
            if not m._isLeader then return end
            m._editMode = "OFFICERS"
            Theme:SetButtonActive(btnLeader, false, "default")
            Theme:SetButtonActive(btnOff, true, "default")
            Theme:SetButtonActive(m._btnAll, false, "default")
        end)

        local btnAll = Theme:CreateButton(m, 154, 22, L["All Guild Members"], "default")
        local wAll = Theme:AutoFitButton(btnAll, 120, 14, 185)
        btnAll:SetPoint("LEFT", btnOff, "RIGHT", 8, 0)
        btnAll:SetScript("OnClick", function()
            if not m._isLeader then return end
            m._editMode = "ALL"
            Theme:SetButtonActive(btnLeader, false, "default")
            Theme:SetButtonActive(btnOff, false, "default")
            Theme:SetButtonActive(btnAll, true, "default")
        end)
        m:SetWidth(math.max(590, math.ceil(wLeader + wOff + wAll + 52)))
        m._btnLeader = btnLeader
        m._btnOff = btnOff
        m._btnAll = btnAll

        local permNote = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        permNote:SetPoint("TOPLEFT", 16, -334)
        permNote:SetPoint("TOPRIGHT", -16, -334)
        permNote:SetJustifyH("LEFT")
        permNote:SetWordWrap(true)
        permNote:SetText(L["All Clan Info & Diplomacy data stays strictly isolated inside your active guild bucket."])
        m.permNote = permNote

        local btnCancel = Theme:CreateButton(m, 88, 26, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 80, 14, 130)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 14)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnSync = Theme:CreateButton(m, 116, 26, L["Sync Intel"], "default")
        Theme:AutoFitButton(btnSync, 96, 14, 150)
        btnSync:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSync:SetScript("OnClick", function()
            if ns.Clan then
                ns.Clan:RequestIntelSync()
                ns.Clan:BroadcastFullIntel()
            end
        end)
        m.btnSync = btnSync

        local btnSave = Theme:CreateButton(m, 126, 26, L["Save & Broadcast"], "primary")
        Theme:AutoFitButton(btnSave, 110, 16, 175)
        btnSave:SetPoint("RIGHT", btnSync, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if not ns.Clan then return end
            if ns.Clan:SaveClanInfo(m.sumIn:GetText(), m.schIn:GetText(), m.rulIn:GetText(), m.conIn:GetText(), m._editMode) then
                m:Hide()
            end
        end)
        m.btnSave = btnSave

        local btnRecruit = Theme:CreateButton(m, 128, 26, L["Recruitment..."], "default")
        Theme:AutoFitButton(btnRecruit, 108, 14, 168)
        btnRecruit:SetPoint("BOTTOMLEFT", 16, 14)
        btnRecruit:SetScript("OnClick", function()
            m:Hide()
            if UI.OpenGuildRecruitmentModal then
                UI:OpenGuildRecruitmentModal()
            end
        end)
        m.btnRecruit = btnRecruit

        clanInfoModalFrame = m
    end

    local info = ns.Clan and ns.Clan:GetClanInfo() or {}
    local pol = ns.Clan and ns.Clan.GetGuildHierarchyPolicy and ns.Clan:GetGuildHierarchyPolicy() or {}
    local canEdit, isOfficer = false, false
    if ns.Clan and ns.Clan.CanEditClanManagement then
        canEdit, isOfficer = ns.Clan:CanEditClanManagement()
    end
    local isLeader = (ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()) == true
    clanInfoModalFrame._isOfficer = isOfficer
    clanInfoModalFrame._isLeader = isLeader
    local curInfoMode = pol.infoMode or ((info.editMode == "ALL") and "ALL" or "OFFICERS")
    clanInfoModalFrame._editMode = curInfoMode

    PrepareTopOverlayModal(clanInfoModalFrame, 840)
    local ciPal = Theme:GetPalette()
    Theme:ApplyBackdrop(clanInfoModalFrame, "window", ciPal)
    if clanInfoModalFrame.title and ciPal then
        local tg = ciPal.textGold or ciPal.accent or { 1.0, 0.85, 0.30 }
        clanInfoModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    Theme:StyleButton(clanInfoModalFrame.topCloseBtn, "default")
    if clanInfoModalFrame.helpBtn and clanInfoModalFrame.helpBtn.RefreshTheme then
        clanInfoModalFrame.helpBtn:RefreshTheme()
    end
    Theme:StyleButton(clanInfoModalFrame.btnCancel, "default")
    Theme:StyleButton(clanInfoModalFrame.btnSync, "default")
    Theme:StyleButton(clanInfoModalFrame.btnSave, "primary")
    if clanInfoModalFrame.btnRecruit then Theme:StyleButton(clanInfoModalFrame.btnRecruit, "default") end

    local updater = (info.updatedBy and info.updatedBy ~= "") and info.updatedBy or "-"
    local age = (info.updatedAt and info.updatedAt > 0) and Compat.FormatRelativeTime(info.updatedAt, L) or "-"
    local dipAuth = (ns.Clan and ns.Clan.GetDiplomacyAuthoritySummary and ns.Clan:GetDiplomacyAuthoritySummary()) or L["Guild Leader Only"]
    clanInfoModalFrame.metaLbl:SetText(string.format("|cff3fb950[%s]|r  ·  %s: %s (%s)  ·  %s", L["Guild-Isolated Scope"], L["Updated by"], updater, age, L["Diplomacy: %s"]:format(dipAuth)))

    clanInfoModalFrame.sumIn:SetText(info.summary or "")
    clanInfoModalFrame.schIn:SetText(info.schedule or "")
    clanInfoModalFrame.rulIn:SetText(info.rules or "")
    clanInfoModalFrame.conIn:SetText(info.contacts or "")

    for _, box in ipairs({ clanInfoModalFrame.sumIn, clanInfoModalFrame.schIn, clanInfoModalFrame.rulIn, clanInfoModalFrame.conIn }) do
        box:SetEnabled(canEdit)
        box:UpdatePlaceholder()
    end

    Theme:SetButtonActive(clanInfoModalFrame._btnLeader, curInfoMode == "LEADER", "default")
    Theme:SetButtonActive(clanInfoModalFrame._btnOff, curInfoMode == "OFFICERS" or curInfoMode == "RANK", "default")
    Theme:SetButtonActive(clanInfoModalFrame._btnAll, curInfoMode == "ALL", "default")
    clanInfoModalFrame._btnLeader:SetEnabled(isLeader)
    clanInfoModalFrame._btnOff:SetEnabled(isLeader)
    clanInfoModalFrame._btnAll:SetEnabled(isLeader)
    clanInfoModalFrame.btnSave:SetEnabled(canEdit)
    clanInfoModalFrame:Show()
    if clanInfoModalFrame.Raise then clanInfoModalFrame:Raise() end
end

local function OpenDiplomacyModal(prefillGuild, prefillStance, prefillFaction)
    if not diplomacyModalFrame then
        local m = CreateFrame("Frame", "SocialCentralDiplomacyModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(486, 326)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_diplomacy" })
        table.insert(UISpecialFrames, "SocialCentralDiplomacyModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Guild Diplomacy Registry"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.guildIn then m.guildIn:ClearFocus() end
                if m.reasonIn then m.reasonIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Guild Diplomacy Registry"],
            L["Marks another guild as Ally, Neutral, or Enemy so Spotter HUD alerts, Target Radar, and optional shared Allied Calendars know how to react."],
            L["Type the exact guild name (or click + Target Guild / Recent), choose Ally/Neutral/Enemy, add a reason, and click Save or Remove."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)

        local guildLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        guildLbl:SetPoint("TOPLEFT", 16, -46)
        guildLbl:SetText(L["Target Guild Name:"])

        local guildIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 48, placeholder = L["Exact guild name (e.g. Blackhand Clan)"] })
        guildIn:SetPoint("TOPLEFT", 16, -64)
        guildIn:SetPoint("RIGHT", -136, 0)
        m.guildIn = guildIn

        local recentGuildBtn = Theme:CreateButton(m, 68, 24, L["Recent"], "default")
        Theme:AutoFitButton(recentGuildBtn, 58, 12, 82)
        recentGuildBtn:SetPoint("TOPRIGHT", -16, -64)
        recentGuildBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            local list = (ns.SocialPanels and ns.SocialPanels.GetRecentGuildSuggestions) and ns.SocialPanels:GetRecentGuildSuggestions(14) or {}
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Recent"])
                if #list == 0 then
                    root:CreateButton(L["None"], function() end)
                    return
                end
                for _, item in ipairs(list) do
                    local gName = item.guild
                    local stTag = item.stance == "ENEMY" and (" |cfff54747[" .. L["ENEMY"] .. "]|r")
                        or (item.stance == "ALLY" and (" |cff40d973[" .. L["ALLY"] .. "]|r") or "")
                    local srcTag = item.source and (" |cff9da7b5(" .. item.source .. ")|r") or ""
                    root:CreateButton("<" .. gName .. ">" .. stTag .. srcTag, function()
                        m.guildIn:SetText(gName)
                        if item.faction then m._prefillFaction = item.faction end
                    end)
                end
            end)
        end)
        m.recentGuildBtn = recentGuildBtn

        local tgtGuildBtn = Theme:CreateButton(m, 92, 24, L["+ Target Guild"], "default")
        Theme:AutoFitButton(tgtGuildBtn, 82, 12, 136)
        tgtGuildBtn:SetPoint("RIGHT", recentGuildBtn, "LEFT", -4, 0)
        guildIn:SetPoint("RIGHT", tgtGuildBtn, "LEFT", -6, 0)
        tgtGuildBtn:SetScript("OnClick", function()
            local ok, gName = pcall(GetGuildInfo, "target")
            local clean = ok and Safe.String(gName) or nil
            if clean and clean ~= "" then
                guildIn:SetText(clean)
            else
                ns:Print(L["Selected target has no readable guild."])
            end
        end)
        m.tgtGuildBtn = tgtGuildBtn

        guildIn:ClearAllPoints()
        guildIn:SetPoint("TOPLEFT", 16, -64)
        guildIn:SetPoint("RIGHT", tgtGuildBtn, "LEFT", -6, 0)

        local stanceLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        stanceLbl:SetPoint("TOPLEFT", 16, -104)
        stanceLbl:SetText(L["Diplomatic Stance:"])

        m._stance = "ENEMY"
        m._stanceBtns = {}
        local prevS
        for _, def in ipairs({
            { id = "ENEMY", label = L["Enemy Clan"] },
            { id = "ALLY", label = L["Ally Clan"] },
            { id = "NEUTRAL", label = L["Neutral (Clear)"] },
        }) do
            local sb = Theme:CreateButton(m, 112, 22, def.label, def.id == "ENEMY" and "danger" or "default")
            Theme:AutoFitButton(sb, 96, 14, 150)
            if not prevS then
                sb:SetPoint("TOPLEFT", 16, -124)
            else
                sb:SetPoint("LEFT", prevS, "RIGHT", 8, 0)
            end
            sb:SetScript("OnClick", function()
                m._stance = def.id
                for _, item in ipairs(m._stanceBtns) do
                    Theme:SetButtonActive(item.btn, m._stance == item.id, item.id == "ENEMY" and "danger" or "default")
                end
                if m.shareEventsCheck then
                    local canToggleShare = (m._stance == "ALLY") and (m._canShareEvents == true)
                    m.shareEventsCheck:SetEnabled(canToggleShare)
                    if m.shareEventsLbl then
                        m.shareEventsLbl:SetAlpha(canToggleShare and 1.0 or 0.45)
                    end
                end
                if m.btnSave then
                    m.btnSave:SetEnabled((m._canDip == true) or (m._canShareOnly == true and m._stance == "ALLY"))
                end
            end)
            table.insert(m._stanceBtns, { id = def.id, btn = sb })
            prevS = sb
        end

        local reasonLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        reasonLbl:SetPoint("TOPLEFT", 16, -162)
        reasonLbl:SetText(L["Reason / Notes (shared securely within your clan):"])

        local reasonIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 90, placeholder = L["e.g. KoS griefing / Raiding coalition / Trade partner"] })
        reasonIn:SetPoint("TOPLEFT", 16, -180)
        reasonIn:SetPoint("TOPRIGHT", -16, -180)
        m.reasonIn = reasonIn

        local shareCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        shareCb:SetSize(22, 22)
        shareCb:SetPoint("TOPLEFT", 14, -210)
        local shareLbl = shareCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        shareLbl:SetPoint("LEFT", shareCb, "RIGHT", 4, 0)
        shareLbl:SetWidth(392)
        shareLbl:SetJustifyH("LEFT")
        shareLbl:SetWordWrap(true)
        shareLbl:SetText(L["Authorize shared Calendar & Events with this Allied Guild (requires both guilds)"])
        m.shareEventsCheck = shareCb
        shareCb._label = shareLbl
        m.shareEventsLbl = shareLbl
        AddHelp(
            m,
            shareLbl,
            L["Help: Allied Event Sharing Authorization"],
            L["Authorizes your guild to exchange Event Calls and calendar signups with this Allied Guild."],
            L["Sharing only becomes active after leadership or an appointed manager in BOTH guilds enables this authorization."]
        )

        local tipFs = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tipFs:SetPoint("TOPLEFT", shareCb, "BOTTOMLEFT", 2, -10)
        tipFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        tipFs:SetJustifyH("LEFT")
        tipFs:SetWordWrap(true)
        tipFs:SetText(L["Players from Enemy or Ally clans appearing on your screen will trigger Spotter alerts & Target Radar."])
        m.tipFs = tipFs

        local btnCancel = Theme:CreateButton(m, 88, 26, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 80, 14, 130)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 14)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnRemove = Theme:CreateButton(m, 92, 26, L["Remove"], "danger")
        Theme:AutoFitButton(btnRemove, 82, 14, 124)
        btnRemove:SetPoint("BOTTOMLEFT", 16, 14)
        btnRemove:Hide()
        btnRemove:SetScript("OnClick", function()
            local remKey = m._editingDipKey or m.guildIn:GetText()
            local remName = m._editingDipName or remKey
            if not remKey or remKey == "" then return end
            UI:OpenConfirmModal({
                title = L["Remove Diplomacy Entry"],
                message = L["Are you sure you want to remove <%s> from Guild Diplomacy?"]:format(remName or "?"),
                confirmText = L["Remove"],
                onConfirm = function()
                    if ns.Clan and ns.Clan.RemoveGuildDiplomacy then
                        ns.Clan:RemoveGuildDiplomacy(remKey)
                    end
                    m:Hide()
                end,
            })
        end)
        m.btnRemove = btnRemove

        local btnSave = Theme:CreateButton(m, 122, 26, L["Save & Broadcast"], "primary")
        Theme:AutoFitButton(btnSave, 108, 16, 175)
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        local function CommitDip()
            local allowEvtShare = (m._stance == "ALLY" and m.shareEventsCheck and m.shareEventsCheck:GetChecked()) and true or false
            if ns.Clan and ns.Clan:SetGuildStance(m.guildIn:GetText(), m._stance, m.reasonIn:GetText(), m._prefillFaction, allowEvtShare) then
                m:Hide()
            end
        end
        btnSave:SetScript("OnClick", CommitDip)
        reasonIn:SetScript("OnEnterPressed", CommitDip)
        m.btnSave = btnSave

        diplomacyModalFrame = m
    end

    local canDip, authSummary = true, L["Guild Leader Only"]
    if ns.Clan and ns.Clan.CanManageDiplomacy then
        canDip, authSummary = ns.Clan:CanManageDiplomacy()
    end
    local canShare, shareSummary = canDip, authSummary
    if ns.Clan and ns.Clan.CanManageAlliedEventSharing then
        canShare, shareSummary = ns.Clan:CanManageAlliedEventSharing()
    end

    diplomacyModalFrame._prefillFaction = prefillFaction
    diplomacyModalFrame._stance = (prefillStance == "ALLY" or prefillStance == "NEUTRAL") and prefillStance or "ENEMY"
    local existingEntry = nil
    if prefillGuild and ns.Clan and ns.Clan.LookupGuildStance then
        local _, entry = ns.Clan:LookupGuildStance(prefillGuild)
        existingEntry = entry
    end
    local canShareOnly = (not canDip) and (canShare == true) and (existingEntry ~= nil and existingEntry.stance == "ALLY")
    diplomacyModalFrame._canDip = (canDip == true)
    diplomacyModalFrame._canShareOnly = canShareOnly
    diplomacyModalFrame._canShareEvents = (canDip == true) or (canShare == true)

    PrepareTopOverlayModal(diplomacyModalFrame, 840)
    local dipPal = Theme:GetPalette()
    Theme:ApplyBackdrop(diplomacyModalFrame, "window", dipPal)
    if diplomacyModalFrame.title and dipPal then
        local tg = dipPal.textGold or dipPal.accent or { 1.0, 0.85, 0.30 }
        diplomacyModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    Theme:StyleButton(diplomacyModalFrame.topCloseBtn, "default")
    if diplomacyModalFrame.helpBtn and diplomacyModalFrame.helpBtn.RefreshTheme then
        diplomacyModalFrame.helpBtn:RefreshTheme()
    end
    Theme:StyleButton(diplomacyModalFrame.btnCancel, "default")
    Theme:StyleButton(diplomacyModalFrame.btnSave, "primary")
    Theme:StyleButton(diplomacyModalFrame.tgtGuildBtn, "default")
    if diplomacyModalFrame.recentGuildBtn then Theme:StyleButton(diplomacyModalFrame.recentGuildBtn, "default") end
    if diplomacyModalFrame.btnRemove then Theme:StyleButton(diplomacyModalFrame.btnRemove, "danger") end
    for _, item in ipairs(diplomacyModalFrame._stanceBtns) do
        Theme:SetButtonActive(item.btn, diplomacyModalFrame._stance == item.id, item.id == "ENEMY" and "danger" or "default")
        if item.btn.SetEnabled then item.btn:SetEnabled(canDip) end
    end
    diplomacyModalFrame.guildIn:SetText(prefillGuild or "")
    local existingReason = (existingEntry and existingEntry.reason) or ""
    diplomacyModalFrame.reasonIn:SetText(existingReason)
    diplomacyModalFrame._editingDipKey = (existingEntry and existingEntry.key) or nil
    diplomacyModalFrame._editingDipName = (existingEntry and existingEntry.name) or nil
    if diplomacyModalFrame.btnRemove then
        diplomacyModalFrame.btnRemove:SetShown(canDip and existingEntry ~= nil and (existingEntry.stance == "ALLY" or existingEntry.stance == "ENEMY"))
    end
    diplomacyModalFrame.guildIn:SetEnabled(canDip)
    diplomacyModalFrame.reasonIn:SetEnabled(canDip)
    diplomacyModalFrame.tgtGuildBtn:SetEnabled(canDip)
    if diplomacyModalFrame.recentGuildBtn then diplomacyModalFrame.recentGuildBtn:SetEnabled(canDip) end
    if diplomacyModalFrame.shareEventsCheck then
        diplomacyModalFrame.shareEventsCheck:SetChecked((existingEntry and existingEntry.shareEvents == true) and true or false)
        local shareEnabled = (diplomacyModalFrame._stance == "ALLY") and (diplomacyModalFrame._canShareEvents == true)
        diplomacyModalFrame.shareEventsCheck:SetEnabled(shareEnabled)
        if Theme.StyleCheckbox then
            Theme:StyleCheckbox(diplomacyModalFrame.shareEventsCheck, diplomacyModalFrame.shareEventsLbl)
        end
        if diplomacyModalFrame.shareEventsLbl then
            diplomacyModalFrame.shareEventsLbl:SetAlpha(shareEnabled and 1.0 or 0.45)
        end
    end
    diplomacyModalFrame.btnSave:SetEnabled(canDip or (canShareOnly and diplomacyModalFrame._stance == "ALLY"))
    if canDip then
        diplomacyModalFrame.tipFs:SetText("|cff3fb950" .. L["Diplomacy Authority: %s"]:format(authSummary) .. "|r  ·  " .. L["Players from Enemy or Ally clans appearing on your screen will trigger Spotter alerts & Target Radar."])
    elseif canShareOnly then
        diplomacyModalFrame.tipFs:SetText("|cff58a6ff" .. L["Authorized to toggle shared Allied Events only (%s)."]:format(shareSummary) .. "|r")
    else
        diplomacyModalFrame.tipFs:SetText("|cffff6666" .. L["Only guild leaders (%s) can define Allied or Enemy guilds."]:format(authSummary) .. "|r")
    end
    diplomacyModalFrame:Show()
    if diplomacyModalFrame.Raise then diplomacyModalFrame:Raise() end
    if canDip then
        if not prefillGuild or prefillGuild == "" then
            diplomacyModalFrame.guildIn:SetFocus()
        else
            diplomacyModalFrame.reasonIn:SetFocus()
        end
    end
end

function UI:OpenClanInfoModal()
    OpenClanInfoModal()
end

function UI:OpenDiplomacyModal(prefillGuild, prefillStance, prefillFaction)
    OpenDiplomacyModal(prefillGuild, prefillStance, prefillFaction)
end

UI._modals = UI._modals or {}

function UI:OpenClanAbsenceModal()
    local f = UI._modals.clanAbsence
    if not f then
        local m = CreateFrame("Frame", "SocialCentralClanAbsenceModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(380, 210)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_clan_absence" })
        table.insert(UISpecialFrames, "SocialCentralClanAbsenceModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Guild Absence / Vacation"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Guild Absence / Vacation"],
            L["Lets guild officers and members know when you will be away and your expected return date so you are not marked inactive."],
            L["Enter your return date and optional reason, then click Save (synced across Guild Hub). Use Clear when you are back."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local dateLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dateLbl:SetPoint("TOPLEFT", 16, -46)
        dateLbl:SetText(L["Return Date (e.g. 15/12):"])
        local dateIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 18, placeholder = L["e.g. 15/12 or Next Week"] })
        dateIn:SetPoint("TOPLEFT", 16, -64)
        dateIn:SetPoint("TOPRIGHT", -16, -64)
        m.dateIn = dateIn

        local reasonLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        reasonLbl:SetPoint("TOPLEFT", 16, -98)
        reasonLbl:SetText(L["Reason (optional):"])
        local reasonIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 48, placeholder = L["e.g. Traveling, Work, Exam week"] })
        reasonIn:SetPoint("TOPLEFT", 16, -116)
        reasonIn:SetPoint("TOPRIGHT", -16, -116)
        m.reasonIn = reasonIn

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 76, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnClear = Theme:CreateButton(m, 96, 24, L["Clear"], "danger")
        Theme:AutoFitButton(btnClear, 84, 14, 136)
        btnClear:SetPoint("BOTTOMLEFT", 16, 12)
        btnClear:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.ClearMyAbsence then
                ns.Clan:ClearMyAbsence()
            end
            m:Hide()
        end)
        m.btnClear = btnClear

        local btnSave = Theme:CreateButton(m, 110, 24, L["Save"], "primary")
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SetMyAbsence then
                ns.Clan:SetMyAbsence(m.dateIn:GetText(), m.reasonIn:GetText())
            end
            m:Hide()
        end)
        m.btnSave = btnSave

        UI._modals.clanAbsence = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnClear, "danger")
    Theme:StyleButton(f.btnSave, "primary")

    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local selfKey = resolvedSelf and resolvedSelf.lookupKey or nil
    local curAbs = (selfKey and ns.Clan and ns.Clan.GetMemberAbsence) and ns.Clan:GetMemberAbsence(selfKey) or nil
    f.dateIn:SetText(curAbs and curAbs.untilDate or "")
    f.reasonIn:SetText(curAbs and curAbs.reason or "")
    f.btnClear:SetShown(curAbs ~= nil)
    f:Show()
    f:Raise()
end

function UI:OpenCreateGuildPollModal(onCreated)
    local f = UI._modals.guildPollCreate
    if not f then
        local m = CreateFrame("Frame", "SocialCentralCreatePollModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(410, 290)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_create_poll" })
        table.insert(UISpecialFrames, "SocialCentralCreatePollModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Create Guild Poll"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Create Guild Poll"],
            L["Creates an interactive multi-choice vote synced with online guildmates using Guild Sync."],
            L["Write a question, fill between 2 and 5 answer options, and click Create Poll to publish it."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local qLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        qLbl:SetPoint("TOPLEFT", 16, -44)
        qLbl:SetText(L["Question / Title:"])
        local qIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 48, placeholder = L["e.g. Next Raid Night or Loot Rule?"] })
        qIn:SetPoint("TOPLEFT", 16, -62)
        qIn:SetPoint("TOPRIGHT", -16, -62)
        m.qIn = qIn

        local oLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        oLbl:SetPoint("TOPLEFT", 16, -94)
        oLbl:SetText(L["Options (2 to 5 choices):"])
        m.optInputs = {}
        for i = 1, 5 do
            local oy = -112 - ((i - 1) * 27)
            local ob = Theme:CreateEditBox(m, { height = 22, maxLetters = 24, placeholder = L["Option %d"]:format(i) })
            ob:SetPoint("TOPLEFT", 16, oy)
            ob:SetPoint("TOPRIGHT", -16, oy)
            m.optInputs[i] = ob
        end

        local btnCancel = Theme:CreateButton(m, 84, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 78, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnSave = Theme:CreateButton(m, 124, 24, L["Create Poll"], "primary")
        Theme:AutoFitButton(btnSave, 112, 16, 175)
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            local opts = {}
            for _, ob in ipairs(m.optInputs) do
                local val = Compat.Trim and Compat.Trim(ob:GetText() or "") or (ob:GetText() or "")
                if val ~= "" then opts[#opts + 1] = val end
            end
            if ns.Clan and ns.Clan.CreatePoll and ns.Clan:CreatePoll(m.qIn:GetText(), opts) then
                m:Hide()
                if type(m._onCreated) == "function" then m._onCreated() end
            end
        end)
        m.btnSave = btnSave

        UI._modals.guildPollCreate = m
        f = m
    end
    f._onCreated = onCreated
    PrepareTopOverlayModal(f, 855)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnSave, "primary")
    f.qIn:SetText("")
    for _, ob in ipairs(f.optInputs) do ob:SetText("") end
    f:Show()
    f:Raise()
    f.qIn:SetFocus()
end

function UI:OpenGuildPollsModal()
    local f = UI._modals.guildPolls
    if not f then
        local m = CreateFrame("Frame", "SocialCentralGuildPollsModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(450, 380)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_guild_polls" })
        table.insert(UISpecialFrames, "SocialCentralGuildPollsModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Guild Polls & Voting"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Guild Polls & Voting"],
            L["Displays active and closed guild polls so members can cast or change their vote directly in-game."],
            L["Click any option button to vote; officers can also start New Poll or Close / Delete finished votes."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local scroll = Theme:CreateScrollList(m, 118, function(rowParent, _, rowHeight)
            local row = CreateFrame("Frame", nil, rowParent, "BackdropTemplate")
            row:SetHeight(rowHeight)
            row.titleLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.titleLbl:SetPoint("TOPLEFT", 8, -6)
            row.titleLbl:SetPoint("TOPRIGHT", -64, -6)
            row.titleLbl:SetJustifyH("LEFT")
            row.titleLbl:SetWordWrap(false)

            row.metaLbl = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.metaLbl:SetPoint("TOPRIGHT", -8, -7)
            row.metaLbl:SetJustifyH("RIGHT")

            row.optBtns = {}
            for oi = 1, 5 do
                local ob = Theme:CreateButton(row, 180, 18, "", "default")
                ob:SetPoint("TOPLEFT", 8 + ((oi % 2 == 1) and 0 or 196), -26 - (math.floor((oi - 1) / 2) * 21))
                ob._pollOptIdx = oi
                ob:SetScript("OnClick", function(selfBtn)
                    if selfBtn._pollId and selfBtn._pollOptIdx and ns.Clan and ns.Clan.VotePoll then
                        ns.Clan:VotePoll(selfBtn._pollId, selfBtn._pollOptIdx)
                        UI:OpenGuildPollsModal()
                    end
                end)
                ob:Hide()
                row.optBtns[oi] = ob
            end
            row.delBtn = Theme:CreateButton(row, 62, 18, L["Close"], "danger")
            Theme:AutoFitButton(row.delBtn, 58, 12, 104)
            row.delBtn:SetPoint("BOTTOMRIGHT", -8, 6)
            row.delBtn:SetScript("OnClick", function(selfBtn)
                if selfBtn._pollId and ns.Clan and ns.Clan.CloseOrDeletePoll then
                    ns.Clan:CloseOrDeletePoll(selfBtn._pollId, selfBtn._pollClosed == true)
                    UI:OpenGuildPollsModal()
                end
            end)
            row.delBtn:Hide()
            return row
        end, function(row, item, _, pal)
            Theme:ApplyBackdrop(row, "inset", pal)
            row.titleLbl:SetText((item.closed and "|cff8b949e[" .. L["Closed"] .. "]|r " or "|cffffd24d") .. (item.title or "?") .. "|r")
            local voteCnt = item.totalVotes or 0
            row.metaLbl:SetText((voteCnt == 1) and L["1 vote"] or L["%d votes"]:format(voteCnt))
            for oi, ob in ipairs(row.optBtns) do
                local optTxt = item.options and item.options[oi]
                if optTxt then
                    local cnt = (item.counts and item.counts[oi]) or 0
                    local pct = ((item.totalVotes or 0) > 0) and math.floor((cnt / item.totalVotes) * 100 + 0.5) or 0
                    local mark = (item.myVote == oi) and "|cff3fb950[x]|r " or ""
                    Theme:StyleButton(ob, (item.myVote == oi) and "primary" or "default")
                    Theme:SetButtonText(ob, ("%s%s (%d%%)"):format(mark, optTxt, pct))
                    ob:SetEnabled(not item.closed)
                    ob._pollId = item.id
                    ob:Show()
                else
                    ob._pollId = nil
                    ob:Hide()
                end
            end
            local canManage = ns.Clan and ns.Clan.CanManagePolls and ns.Clan:CanManagePolls()
            row.delBtn:SetShown(canManage == true)
            if canManage then
                row.delBtn._pollId = item.id
                row.delBtn._pollClosed = (item.closed == true)
                Theme:StyleButton(row.delBtn, "danger")
                Theme:SetButtonText(row.delBtn, item.closed and L["Delete"] or L["Close"])
            else
                row.delBtn._pollId = nil
                row.delBtn._pollClosed = nil
            end
        end)
        scroll.container:SetPoint("TOPLEFT", 12, -40)
        scroll.container:SetPoint("BOTTOMRIGHT", -12, 44)
        m.scroll = scroll

        local btnNew = Theme:CreateButton(m, 130, 24, "+ " .. L["New Poll"], "primary")
        Theme:AutoFitButton(btnNew, 116, 16, 185)
        btnNew:SetPoint("BOTTOMLEFT", 12, 10)
        btnNew:SetScript("OnClick", function()
            UI:OpenCreateGuildPollModal(function()
                if UI._modals.guildPolls and UI._modals.guildPolls:IsShown() then
                    UI:OpenGuildPollsModal()
                end
            end)
        end)
        m.btnNew = btnNew

        local btnClose = Theme:CreateButton(m, 84, 24, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 76, 14, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -12, 10)
        btnClose:SetScript("OnClick", function() m:Hide() end)
        m.btnClose = btnClose

        UI._modals.guildPolls = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    Theme:StyleButton(f.btnNew, "primary")
    Theme:StyleButton(f.btnClose, "default")
    f.scroll:RefreshTheme()
    local canCreate = ns.Clan and ns.Clan.CanManagePolls and ns.Clan:CanManagePolls()
    f.btnNew:SetShown(canCreate == true)
    local polls = (ns.Clan and ns.Clan.GetPollsList) and ns.Clan:GetPollsList() or {}
    f.scroll:SetData(polls, L["No active Guild Polls yet."], false)
    f:Show()
    f:Raise()
end

function UI:OpenGuildRecruitmentModal()
    local f = UI._modals.guildRecruit
    if not f then
        local m = CreateFrame("Frame", "SocialCentralGuildRecruitModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(440, 310)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_guild_recruit" })
        table.insert(UISpecialFrames, "SocialCentralGuildRecruitModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Guild Recruitment Card"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Guild Recruitment Card"],
            L["Configures your guild's recruitment pitch, needed classes/roles, schedule, and minimum level — plus a quick /2 and /4 ad formatter."],
            L["Officers can toggle recruitment active, edit details and Save; anyone can click Copy /2 /4 Ad to copy a clean formatted post."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local recCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        recCb:SetSize(22, 22)
        recCb:SetPoint("TOPLEFT", 14, -42)
        local recLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        recLbl:SetPoint("LEFT", recCb, "RIGHT", 6, 0)
        recLbl:SetText(L["Guild is actively recruiting"])
        m.recCb = recCb
        m._recLbl = recLbl

        local rLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rLbl:SetPoint("TOPLEFT", 16, -74)
        rLbl:SetText(L["Needed Roles / Classes:"])
        local rIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 28, placeholder = L["e.g. Healers, Warlocks, Tanks"] })
        rIn:SetPoint("TOPLEFT", 16, -92)
        rIn:SetPoint("TOPRIGHT", -16, -92)
        m.rIn = rIn

        local sLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sLbl:SetPoint("TOPLEFT", 16, -124)
        sLbl:SetText(L["Raid / Activity Schedule:"])
        local sIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 36, placeholder = L["e.g. Tue/Thu 20:30 BRT"] })
        sIn:SetPoint("TOPLEFT", 16, -142)
        sIn:SetPoint("TOPRIGHT", -110, -142)
        m.sIn = sIn

        local lvLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lvLbl:SetPoint("TOPLEFT", sIn, "TOPRIGHT", 10, 18)
        lvLbl:SetText(L["Min Lv:"])
        local lvIn = Theme:CreateEditBox(m, { width = 56, height = 22, numeric = true, maxLetters = 2 })
        lvIn:SetPoint("TOPLEFT", sIn, "TOPRIGHT", 10, 0)
        m.lvIn = lvIn

        local pLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pLbl:SetPoint("TOPLEFT", 16, -174)
        pLbl:SetText(L["Recruitment Pitch:"])
        local pIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 90, placeholder = L["e.g. Friendly PvE/PvP guild clearing MC & BWL!"] })
        pIn:SetPoint("TOPLEFT", 16, -192)
        pIn:SetPoint("TOPRIGHT", -16, -192)
        m.pIn = pIn

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 76, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnCopy = Theme:CreateButton(m, 140, 24, L["Copy /2 /4 Ad"], "default")
        Theme:AutoFitButton(btnCopy, 118, 14, 175)
        btnCopy:SetPoint("BOTTOMLEFT", 16, 12)
        btnCopy:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.FormatGuildRecruitmentAd and UI.OpenCopyModal then
                UI:OpenCopyModal(ns.Clan:FormatGuildRecruitmentAd(), L["Copy Recruitment Ad"], L["Press Ctrl+C to copy and paste into Trade (/2) or World chat."])
            end
        end)
        m.btnCopy = btnCopy

        local btnSave = Theme:CreateButton(m, 118, 24, L["Save"], "primary")
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SaveGuildRecruitment then
                ns.Clan:SaveGuildRecruitment(m.recCb:GetChecked(), m.rIn:GetText(), m.sIn:GetText(), m.lvIn:GetText(), m.pIn:GetText())
            end
            m:Hide()
        end)
        m.btnSave = btnSave

        UI._modals.guildRecruit = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnCopy, "default")
    Theme:StyleButton(f.btnSave, "primary")

    local rec = (ns.Clan and ns.Clan.GetGuildRecruitment) and ns.Clan:GetGuildRecruitment() or {}
    local canEdit = (ns.Clan and ns.Clan.CanManagePolls and ns.Clan:CanManagePolls()) == true
    f.recCb:SetChecked(rec.recruiting == true)
    f.recCb:SetEnabled(canEdit)
    f.rIn:SetText(rec.roles or "")
    f.rIn:SetEnabled(canEdit)
    f.sIn:SetText(rec.schedule or "")
    f.sIn:SetEnabled(canEdit)
    f.lvIn:SetText(tostring(rec.minLevel or 1))
    f.lvIn:SetEnabled(canEdit)
    f.pIn:SetText(rec.pitch or "")
    f.pIn:SetEnabled(canEdit)
    f.btnSave:SetEnabled(canEdit)
    f:Show()
    f:Raise()
end

function UI:OpenMySocialProfileModal()
    local f = UI._modals.mySocialProfile
    if not f then
        local m = CreateFrame("Frame", "SocialCentralMyProfileModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(478, 286)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_my_social_profile" })
        table.insert(UISpecialFrames, "SocialCentralMyProfileModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["My Social Profile (Opt-In)"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: My Social Profile"],
            L["Shares an optional voluntary badge (main role, play status, languages, schedule, short bio) shown in tooltips for friends and guildmates."],
            L["Check the share option to opt in, fill what you want others to see, and click Save. Uncheck anytime to stay private."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local enCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        enCb:SetSize(22, 22)
        enCb:SetPoint("TOPLEFT", 14, -42)
        local enLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        enLbl:SetPoint("LEFT", enCb, "RIGHT", 6, 0)
        enLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        enLbl:SetJustifyH("LEFT")
        enLbl:SetWordWrap(false)
        enLbl:SetText(L["Share my voluntary Social Profile in tooltips"])
        m.enCb = enCb
        m._enLbl = enLbl

        local roleLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        roleLbl:SetPoint("TOPLEFT", 16, -74)
        roleLbl:SetText(L["Main Role:"])
        m._role = "DPS"
        m._roleBtns = {}
        local prevR = roleLbl
        for _, rId in ipairs({ "TANK", "HEALER", "DPS" }) do
            local rb = Theme:CreateButton(m, 76, 22, ROLE_LABELS[rId] or rId, "default")
            Theme:AutoFitButton(rb, 66, 12, 108)
            rb:SetPoint("LEFT", prevR, "RIGHT", 8, 0)
            rb:SetScript("OnClick", function()
                m._role = rId
                for _, item in ipairs(m._roleBtns) do
                    Theme:SetButtonActive(item.btn, m._role == item.id, "default")
                end
            end)
            m._roleBtns[#m._roleBtns + 1] = { id = rId, btn = rb }
            prevR = rb
        end

        local avLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        avLbl:SetPoint("TOPLEFT", 16, -106)
        avLbl:SetText(L["Status:"])
        m._avail = "OPEN"
        m._availBtns = {}
        local prevA = avLbl
        for _, av in ipairs({
            { id = "OPEN", label = L["Open to Groups"] },
            { id = "QUEST", label = L["Questing"] },
            { id = "BUSY", label = L["Busy"] },
        }) do
            local ab = Theme:CreateButton(m, 96, 22, av.label, "default")
            Theme:AutoFitButton(ab, 66, 12, 168)
            ab:SetPoint("LEFT", prevA, "RIGHT", 6, 0)
            ab:SetScript("OnClick", function()
                m._avail = av.id
                for _, item in ipairs(m._availBtns) do
                    Theme:SetButtonActive(item.btn, m._avail == item.id, "default")
                end
            end)
            m._availBtns[#m._availBtns + 1] = { id = av.id, btn = ab }
            prevA = ab
        end

        local langLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        langLbl:SetPoint("TOPLEFT", 16, -138)
        langLbl:SetText(L["Languages & Play Hours:"])
        local langIn = Theme:CreateEditBox(m, { width = 120, height = 22, maxLetters = 18, placeholder = "PT / EN" })
        langIn:SetPoint("TOPLEFT", 16, -156)
        m.langIn = langIn

        local hrsIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 28, placeholder = L["e.g. Weeknights 20:00-23:00"] })
        hrsIn:SetPoint("LEFT", langIn, "RIGHT", 8, 0)
        hrsIn:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        m.hrsIn = hrsIn

        local bioLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bioLbl:SetPoint("TOPLEFT", 16, -188)
        bioLbl:SetText(L["Short Bio (optional):"])
        local bioIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 70, placeholder = L["e.g. Chill dungeon tank, Discord ready"] })
        bioIn:SetPoint("TOPLEFT", 16, -206)
        bioIn:SetPoint("TOPRIGHT", -16, -206)
        m.bioIn = bioIn

        local footRule = m:CreateTexture(nil, "ARTWORK", nil, 1)
        footRule:SetHeight(1)
        footRule:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 14, 44)
        footRule:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 44)
        footRule:SetColorTexture(0.68, 0.56, 0.28, 0.26)

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 76, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnSave = Theme:CreateButton(m, 118, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 96, 16, 150)
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SaveMySocialProfile then
                ns.Clan:SaveMySocialProfile({
                    enabled = m.enCb:GetChecked(),
                    role = m._role,
                    availability = m._avail,
                    langs = m.langIn:GetText(),
                    hours = m.hrsIn:GetText(),
                    bio = m.bioIn:GetText(),
                })
            end
            m:Hide()
        end)
        m.btnSave = btnSave

        UI._modals.mySocialProfile = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnSave, "primary")

    local prof = (ns.Clan and ns.Clan.GetMySocialProfile) and ns.Clan:GetMySocialProfile() or {}
    f.enCb:SetChecked(prof.enabled == true)
    f._role = prof.role or "DPS"
    f._avail = prof.availability or "OPEN"
    for _, item in ipairs(f._roleBtns) do
        Theme:SetButtonActive(item.btn, f._role == item.id, "default")
    end
    for _, item in ipairs(f._availBtns) do
        Theme:SetButtonActive(item.btn, f._avail == item.id, "default")
    end
    f.langIn:SetText(prof.langs or "PT/EN")
    f.hrsIn:SetText(prof.hours or "")
    f.bioIn:SetText(prof.bio or "")
    f:Show()
    f:Raise()
end

local allianceModalFrame

local function OpenAllianceManagementModal()
    if not allianceModalFrame then
        local m = CreateFrame("Frame", "SocialCentralAllianceModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(520, 440)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_alliance_mgmt" })
        table.insert(UISpecialFrames, "SocialCentralAllianceModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Alliance Management & Whitelist"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.nameIn then m.nameIn:ClearFocus() end
                if m.tokenIn then m.tokenIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        local helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Cross-Guild Alliance"],
            L["Configure private cross-guild communication, shared Alliance chat, and member permissions."],
            L["Only Guild Leaders and appointed Alliance Managers can access this configuration. Toggle access for guild members individually or enable for all."],
            "RIGHT",
            "LEFT",
            -6,
            0,
            { target = title }
        )
        m.helpBtn = helpBtn
        if helpBtn then
            title:ClearAllPoints()
            title:SetPoint("TOPLEFT", 16, -14)
            title:SetPoint("TOPRIGHT", helpBtn, "TOPLEFT", -6, -4)
        end

        -- Checkbox: Enable Alliance
        local chkEnabled = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        chkEnabled:SetSize(22, 22)
        chkEnabled:SetPoint("TOPLEFT", 16, -42)
        local chkLabel = chkEnabled:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        chkLabel:SetPoint("LEFT", chkEnabled, "RIGHT", 4, 0)
        chkLabel:SetText(L["Enable Cross-Guild Alliance"])
        chkEnabled._label = chkLabel
        m.chkEnabled = chkEnabled

        -- Alliance Name input
        local nameLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("TOPLEFT", 16, -70)
        nameLbl:SetText(L["Alliance Name:"])
        local nameIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 40, placeholder = L["e.g. Frost Wolf Coalition"] })
        nameIn:SetPoint("TOPLEFT", 16, -86)
        nameIn:SetPoint("TOPRIGHT", -16, -86)
        m.nameIn = nameIn

        -- Alliance Token input
        local tokenLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tokenLbl:SetPoint("TOPLEFT", 16, -114)
        tokenLbl:SetText(L["Alliance Key / Token:"])
        local tokenIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 32, placeholder = L["e.g. FWC-SECRET-TOKEN"] })
        tokenIn:SetPoint("TOPLEFT", 16, -130)
        tokenIn:SetPoint("TOPRIGHT", -16, -130)
        m.tokenIn = tokenIn

        -- Access Mode buttons
        local modeLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        modeLbl:SetPoint("TOPLEFT", 16, -158)
        modeLbl:SetText(L["Access Mode:"])

        m._accessMode = "WHITELIST"
        local btnModeWl = Theme:CreateButton(m, 140, 22, L["Whitelist Only"], "default")
        btnModeWl:SetPoint("TOPLEFT", 16, -174)
        Theme:AutoFitButton(btnModeWl, 110, 14, 180)

        local btnModeAll = Theme:CreateButton(m, 140, 22, L["All Guild Members"], "default")
        btnModeAll:SetPoint("LEFT", btnModeWl, "RIGHT", 8, 0)
        Theme:AutoFitButton(btnModeAll, 110, 14, 180)

        btnModeWl:SetScript("OnClick", function()
            m._accessMode = "WHITELIST"
            Theme:SetButtonActive(btnModeWl, true, "default")
            Theme:SetButtonActive(btnModeAll, false, "default")
            m:RefreshMembers()
        end)
        btnModeAll:SetScript("OnClick", function()
            m._accessMode = "ALL"
            Theme:SetButtonActive(btnModeWl, false, "default")
            Theme:SetButtonActive(btnModeAll, true, "default")
            m:RefreshMembers()
        end)
        m.btnModeWl = btnModeWl
        m.btnModeAll = btnModeAll

        -- Member whitelist section
        local wlTitle = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        wlTitle:SetPoint("TOPLEFT", 16, -202)
        wlTitle:SetText(L["Guild Member Authorization:"])

        local memberHolder = CreateFrame("Frame", nil, m, "BackdropTemplate")
        memberHolder:SetPoint("TOPLEFT", 16, -218)
        memberHolder:SetPoint("BOTTOMRIGHT", -16, 44)
        Theme:ApplyBackdrop(memberHolder, "inset")
        m.memberHolder = memberHolder

        local function CreateMemberRow(parent, _, rHeight)
            local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
            row:SetHeight(rHeight)

            row.nameFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.nameFs:SetPoint("LEFT", 8, 0)
            row.nameFs:SetWidth(132)
            row.nameFs:SetJustifyH("LEFT")
            row.nameFs:SetWordWrap(false)

            row.metaFs = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.metaFs:SetPoint("LEFT", row.nameFs, "RIGHT", 6, 0)
            row.metaFs:SetJustifyH("LEFT")
            row.metaFs:SetWordWrap(false)

            row.btnToggle = Theme:CreateButton(row, 86, 20, L["Alliance Access"], "default")
            Theme:AutoFitButton(row.btnToggle, 70, 12, 134)
            row.btnToggle:SetPoint("RIGHT", -6, 0)
            row.btnToggle:SetScript("OnClick", function()
                local it = row.item
                if it and ns.Clan then
                    ns.Clan:SetMemberAllianceAccess(it.lookupKey, not it.authorized, it.isManager)
                    m:RefreshMembers()
                end
            end)

            row.btnMgr = Theme:CreateButton(row, 76, 20, L["Manager"], "default")
            Theme:AutoFitButton(row.btnMgr, 60, 12, 90)
            row.btnMgr:SetPoint("RIGHT", row.btnToggle, "LEFT", -6, 0)
            row.metaFs:SetPoint("RIGHT", row.btnMgr, "LEFT", -6, 0)
            row.btnMgr:SetScript("OnClick", function()
                local it = row.item
                local canMgr = ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
                if it and ns.Clan and canMgr then
                    ns.Clan:SetMemberAllianceAccess(it.lookupKey, it.authorized, not it.isManager)
                    m:RefreshMembers()
                end
            end)

            return row
        end

        local function UpdateMemberRow(row, item)
            row.item = item
            local cR, cG, cB = 1, 1, 1
            if item.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.classFile] then
                local cc = RAID_CLASS_COLORS[item.classFile]
                cR, cG, cB = cc.r, cc.g, cc.b
            end
            row.nameFs:SetTextColor(cR, cG, cB)
            row.nameFs:SetText(item.displayName or "?")

            local rankTag = (item.rank and item.rank ~= "") and (" · " .. item.rank) or ""
            local lvlTag = item.level and item.level > 0 and L["Lv %d"]:format(item.level) or ""
            row.metaFs:SetText(lvlTag .. rankTag)

            local isAuth = (m._accessMode == "ALL") or item.authorized
            if isAuth then
                Theme:SetButtonText(row.btnToggle, "|cff3fb950" .. L["Alliance Access"] .. "|r")
                Theme:SetButtonActive(row.btnToggle, true, "default")
            else
                Theme:SetButtonText(row.btnToggle, "|cff8b949e" .. L["Alliance Access"] .. "|r")
                Theme:SetButtonActive(row.btnToggle, false, "default")
            end
            row.btnToggle:SetEnabled(m._accessMode == "WHITELIST")

            local isGM = ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
            row.btnMgr:SetShown(isGM == true)
            row.metaFs:ClearAllPoints()
            row.metaFs:SetPoint("LEFT", row.nameFs, "RIGHT", 6, 0)
            row.metaFs:SetPoint("RIGHT", isGM and row.btnMgr or row.btnToggle, "LEFT", -6, 0)
            if item.isManager then
                Theme:SetButtonText(row.btnMgr, "|cff58a6ff" .. L["Manager"] .. "|r")
                Theme:SetButtonActive(row.btnMgr, true, "default")
            else
                Theme:SetButtonText(row.btnMgr, "|cff8b949e" .. L["Manager"] .. "|r")
                Theme:SetButtonActive(row.btnMgr, false, "default")
            end
        end

        local memberScroll = Theme:CreateScrollList(memberHolder, 26, CreateMemberRow, UpdateMemberRow)
        memberScroll.container:SetAllPoints()
        m.memberScroll = memberScroll

        function m:RefreshMembers()
            if ns.Clan and ns.Clan.GetGuildMembersWithAllianceStatus then
                local list = ns.Clan:GetGuildMembersWithAllianceStatus()
                memberScroll:SetData(list)
            end
        end

        -- Bottom Buttons
        local btnClose = Theme:CreateButton(m, 88, 26, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 80, 14, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 10)
        btnClose:SetScript("OnClick", function()
            if m.nameIn then m.nameIn:ClearFocus() end
            if m.tokenIn then m.tokenIn:ClearFocus() end
            m:Hide()
        end)
        m.btnClose = btnClose

        local btnSave = Theme:CreateButton(m, 140, 26, L["Save Configuration"], "primary")
        Theme:AutoFitButton(btnSave, 110, 16, 180)
        btnSave:SetPoint("RIGHT", btnClose, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if not ns.Clan then return end
            local isEnabled = m.chkEnabled:GetChecked() and true or false
            local aName = m.nameIn:GetText() or ""
            local aToken = m.tokenIn:GetText() or ""
            if ns.Clan:SaveAllianceConfig(isEnabled, aName, aToken, m._accessMode) then
                m:Hide()
            end
        end)
        m.btnSave = btnSave

        allianceModalFrame = m
    end

    PrepareTopOverlayModal(allianceModalFrame, 840)
    local alPal = Theme:GetPalette()
    Theme:ApplyBackdrop(allianceModalFrame, "window", alPal)
    if allianceModalFrame.title and alPal then
        local tg = alPal.textGold or alPal.accent or { 1.0, 0.85, 0.30 }
        allianceModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    if allianceModalFrame.memberHolder then
        Theme:ApplyBackdrop(allianceModalFrame.memberHolder, "inset", alPal)
    end
    if allianceModalFrame.memberScroll and allianceModalFrame.memberScroll.RefreshTheme then
        allianceModalFrame.memberScroll:RefreshTheme()
    end
    Theme:StyleButton(allianceModalFrame.topCloseBtn, "default")
    if allianceModalFrame.helpBtn and allianceModalFrame.helpBtn.RefreshTheme then
        allianceModalFrame.helpBtn:RefreshTheme()
    end
    if allianceModalFrame.helpBtn and Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(allianceModalFrame, 8)
    end
    Theme:StyleButton(allianceModalFrame.btnClose, "default")
    Theme:StyleButton(allianceModalFrame.btnSave, "primary")

    local cfg = ns.Clan and ns.Clan.GetAllianceConfig and ns.Clan:GetAllianceConfig() or {}
    allianceModalFrame.chkEnabled:SetChecked(cfg.enabled == true)
    if Theme.StyleCheckbox then
        Theme:StyleCheckbox(allianceModalFrame.chkEnabled, allianceModalFrame.chkEnabled._label)
    end
    allianceModalFrame.nameIn:SetText(cfg.name or "")
    allianceModalFrame.tokenIn:SetText(cfg.token or "")
    allianceModalFrame._accessMode = (cfg.accessMode == "ALL") and "ALL" or "WHITELIST"

    Theme:SetButtonActive(allianceModalFrame.btnModeWl, allianceModalFrame._accessMode == "WHITELIST", "default")
    Theme:SetButtonActive(allianceModalFrame.btnModeAll, allianceModalFrame._accessMode == "ALL", "default")

    allianceModalFrame:RefreshMembers()
    allianceModalFrame:Show()
    if allianceModalFrame.Raise then allianceModalFrame:Raise() end
end

function UI:OpenAllianceManagementModal()
    OpenAllianceManagementModal()
end

local BELL_ON_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bell-on"
local BELL_OFF_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bell-off"

local function GetRowNotifyBellState(tab, item)
    if not item or (tab ~= "watchlist" and tab ~= "social") then
        return false, false, nil
    end
    local settings = ns.db and ns.db.settings
    local lookupKey = (tab == "watchlist") and (item.id or item.lookupKey) or item.lookupKey
    local isMuted = ns.Store and ns.Store.IsPlayerNotifyMuted
        and ns.Store:IsPlayerNotifyMuted(lookupKey, (tab == "watchlist") and item or nil, item.bnetAccountID)
        or false

    if tab == "watchlist" then
        local alerts = settings and settings.alerts
        local globalActive = (not alerts) or (alerts.toast ~= false or alerts.chat == true)
        if not globalActive then
            return true, false, L["Watchlist login alerts are disabled globally in Settings."], false
        elseif isMuted then
            return true, false, L["Login alerts muted for this player. Click to enable."], true
        end
        return true, true, L["Login alerts active for this player. Click to mute."], true
    end

    local isFriend = item.sources and (item.sources.friend == true or item.sources.bnet == true)
    local isWatched = lookupKey and ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(lookupKey)
    local isGuildOnly = (not isFriend) and (not isWatched) and (item.sources and item.sources.guild == true)

    if isGuildOnly then
        local guildOn = lookupKey and ns.Store and ns.Store.IsGuildLoginNotifyEnabled and ns.Store:IsGuildLoginNotifyEnabled(lookupKey)
        local alertMode = (settings and settings.friendOnlineAlertMode) or "all"
        local globalActive = (not settings) or (settings.friendOnlineAlertToast ~= false or settings.friendOnlineAlertChat == true)
        if alertMode == "off" or not globalActive then
            return true, false, L["Friend/Guild login alerts are disabled globally in Settings."], false
        elseif guildOn and not isMuted then
            return true, true, L["Login alerts active for this guildmate. Click to mute."], true
        end
        return true, false, L["Guildmate login alerts are off by default. Click the bell to enable notifications for this player."], false
    end

    local alertMode = (settings and settings.friendOnlineAlertMode) or "all"
    local globalActive = (not settings) or (settings.friendOnlineAlertToast ~= false or settings.friendOnlineAlertChat == true)
    if isWatched and settings and settings.alerts and (settings.alerts.toast ~= false or settings.alerts.chat == true) then
        globalActive = true
    end

    if alertMode == "off" or not globalActive then
        return true, false, L["Friend online alerts are disabled globally in Settings."], false
    elseif isMuted then
        return true, false, L["Login alerts muted for this player. Click to enable."], true
    elseif alertMode == "favorites" then
        local isFav = (lookupKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(lookupKey)) == true
        if not isFav then
            return true, false, L["Favorites Only mode active in Settings. Click the bell to favorite and enable alerts for this player."], false
        end
    end
    return true, true, L["Login alerts active for this player. Click to mute."], false
end

local function ToggleRowNotifyBell(tab, item)
    if not item or not ns.Store then return end
    local settings = ns.db and ns.db.settings
    local lookupKey = (tab == "watchlist") and (item.id or item.lookupKey) or item.lookupKey
    local isMuted = ns.Store.IsPlayerNotifyMuted
        and ns.Store:IsPlayerNotifyMuted(lookupKey, (tab == "watchlist") and item or nil, item.bnetAccountID)
        or false

    local safePersistKey = (item.hasCharacterName ~= false and not item.isSessionBNet) and (lookupKey or item.displayName) or nil
    if tab == "watchlist" then
        local nextMuted = not isMuted
        if ns.Store.SetPlayerNotifyMuted then
            ns.Store:SetPlayerNotifyMuted(safePersistKey, nextMuted, item.bnetAccountID)
        end
        if type(item) == "table" then
            item.notifyMuted = nextMuted and true or nil
        end
        UI:QueueRefresh(true)
        return
    end

    local isFriend = item.sources and (item.sources.friend == true or item.sources.bnet == true)
    local isWatched = lookupKey and ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(lookupKey)
    local isGuildOnly = (not isFriend) and (not isWatched) and (item.sources and item.sources.guild == true)

    if isGuildOnly and lookupKey then
        local curGuildOn = ns.Store.IsGuildLoginNotifyEnabled and ns.Store:IsGuildLoginNotifyEnabled(lookupKey)
        if ns.Store.SetGuildLoginNotifyEnabled then
            ns.Store:SetGuildLoginNotifyEnabled(lookupKey, not curGuildOn)
        end
        UI:QueueRefresh(true)
        return
    end

    local alertMode = (settings and settings.friendOnlineAlertMode) or "all"
    if alertMode == "favorites" then
        local isFav = (lookupKey ~= nil and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(lookupKey)) == true
        if not isFav and not isMuted then
            if lookupKey and item.hasCharacterName ~= false and ns.Store.ToggleSocialFavorite then
                ns.Store:ToggleSocialFavorite(lookupKey)
                UI:QueueRefresh(true)
                return
            end
        end
    end

    if ns.Store.SetPlayerNotifyMuted then
        ns.Store:SetPlayerNotifyMuted(safePersistKey, not isMuted, item.bnetAccountID)
    end
    UI:QueueRefresh(true)
end

local function OpenRowMenu(row, item, tabOverride)
    if not (MenuUtil and MenuUtil.CreateContextMenu and item) then
        return
    end
    local tab = tabOverride or item._tab or activeTab
    local targetName = item.displayName or item.name or item.bnetName
    local charKey = (item.hasCharacterName ~= false and not item.isSessionBNet) and (item.lookupKey or item.id) or nil
    local isFav = (charKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(charKey)) == true
    local menuTitle = targetName or ""
    if Compat and Compat.IsStreamerMode and Compat.IsStreamerMode()
        and (item.bnetAccountID ~= nil or menuTitle:find("#", 1, true))
        and (menuTitle == item.bnetName or item.hasCharacterName == false or item.isSessionBNet)
        and Compat.MaskStreamerBNetName
    then
        menuTitle = Compat.MaskStreamerBNetName(menuTitle)
    end

    MenuUtil.CreateContextMenu(row, function(_, root)
        root:CreateTitle(menuTitle)
        if tab == "watchlist" then
            local isManualWatch = (not item.isNativeFriendSync and not item.isFavoriteSync)
                or (ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(item.id) == true)
            if not item.isSessionBNet then
                if type(item.ambiguousChoices) == "table" and #item.ambiguousChoices > 1 then
                    root:CreateButton(L["Choose Exact Character..."], function()
                        UI:OpenWatchlistDisambiguation(item.id)
                    end)
                elseif type(item.observedCandidate) == "string" and item.observedCandidate ~= "" then
                    root:CreateButton(L["Confirm: %s"]:format(item.observedCandidate), function()
                        if ns.Watchlist and ns.Watchlist.ResolveDisambiguation then
                            ns.Watchlist:ResolveDisambiguation(item.id, item.observedCandidate)
                        end
                    end)
                end
                root:CreateButton(L["Check"], function()
                    if ns.Watchlist then
                        ns.Watchlist:CheckEntry(item.id, false, true)
                    end
                end)
            end
            root:CreateButton(item.favorite and L["Unfavorite"] or L["Favorite"], function()
                if ns.Watchlist then
                    ns.Watchlist:ToggleFavorite(item.id)
                end
            end)
            root:CreateButton(L["Set Group Tag"], function()
                OpenGroupModal(item)
            end)
            root:CreateButton(L["Edit Note"], function()
                OpenNoteModal(item)
            end)
            if not item.isSessionBNet then
                if isManualWatch then
                    root:CreateButton(
                        (item.watchAllAlts == true and "|cff3fb950[x]|r " or "") .. L["Track all Battle.net / linked alts"],
                        function()
                            if ns.Watchlist and ns.Watchlist.ToggleWatchAllAlts then
                                ns.Watchlist:ToggleWatchAllAlts(item.id)
                            end
                        end
                    )
                    if not (item.isGameFriend == true or (charKey and Compat and Compat.IsCharacterFriend and Compat.IsCharacterFriend(targetName or charKey, item.guid))) then
                        root:CreateButton(L["Pin to Character Friends"], function()
                            if ns.Watchlist then
                                ns.Watchlist:PinToFriends(item.id)
                            end
                        end)
                    end
                else
                    root:CreateButton(L["Save to Manual Watchlist"], function()
                        if ns.Watchlist and ns.Watchlist.Add then
                            ns.Watchlist:Add(item.displayName or item.id)
                        end
                    end)
                    if not (item.isNativeFriendSync == true or item.isGameFriend == true) and Compat and Compat.AddCharacterFriend then
                        root:CreateButton("+ " .. L["Add Character Friend"], function()
                            if not Compat.AddCharacterFriend(targetName or item.displayName) then
                                ns:Print("%s", L["Cannot modify friends while in combat."])
                            end
                        end)
                    end
                end
            end
            local _, bellActive = GetRowNotifyBellState("watchlist", item)
            root:CreateButton(bellActive and L["Mute Login Alerts"] or L["Enable Login Alerts"], function()
                ToggleRowNotifyBell("watchlist", item)
            end)
        elseif tab == "social" or tab == "nearby" or tab == "clan" then
            if charKey and item.hasCharacterName ~= false and item.samePool ~= false and item.sameFaction ~= false
                and not (Compat.IsMe and Compat.IsMe(targetName, item.guid))
                and ns.Watchlist and ns.Watchlist.CheckCharacter
            then
                root:CreateButton(L["Check"], function()
                    if ns.Watchlist and ns.Watchlist.CheckCharacter then
                        ns.Watchlist:CheckCharacter(targetName, false)
                    end
                end)
            end
            if charKey and not (Compat.IsMe and Compat.IsMe(targetName, item.guid)) then
                local starMark = Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or ""
                root:CreateButton(isFav and (starMark .. L["Unfavorite"]) or L["Favorite"], function()
                    if charKey and ns.Store and ns.Store.ToggleSocialFavorite then
                        ns.Store:ToggleSocialFavorite(charKey)
                    end
                    UI:QueueRefresh(false)
                end)
            end
            if tab == "social" and (charKey or (item.sources and item.sources.bnet and item.bnetAccountID)) then
                local _, bellActive = GetRowNotifyBellState("social", item)
                root:CreateButton(bellActive and L["Mute Login Alerts"] or L["Enable Login Alerts"], function()
                    ToggleRowNotifyBell("social", item)
                end)
            end

            local isBNetRow = (tab == "social") and item.sources and item.sources.bnet == true and item.bnetAccountID ~= nil
            if isBNetRow and ns.Watchlist then
                local bWatched, bWlKey, bWlEntry
                if ns.Watchlist.IsBNetAccountWatched then
                    bWatched, bWlKey, bWlEntry = ns.Watchlist:IsBNetAccountWatched(item.bnetAccountID)
                end
                if bWatched and bWlKey then
                    root:CreateButton(L["Remove from Watchlist"], function()
                        UI:OpenConfirmModal({
                            title = L["Remove from Watchlist"],
                            message = L["Are you sure you want to remove %s from your Watchlist?"]:format((bWlEntry and bWlEntry.displayName) or item.bnetName or targetName or "?"),
                            confirmText = L["Remove"],
                            onConfirm = function()
                                if ns.Watchlist then
                                    ns.Watchlist:Remove(bWlKey)
                                    UI:QueueRefresh(false)
                                end
                            end,
                        })
                    end)
                else
                    root:CreateButton(L["Watch Battle.net Account (All Alts)"], function()
                        if ns.Watchlist and ns.Watchlist.AddBNetAccount then
                            ns.Watchlist:AddBNetAccount(item)
                            UI:QueueRefresh(false)
                        end
                    end)
                end
            elseif (charKey or tab == "nearby") and not (Compat.IsMe and Compat.IsMe(targetName, item.guid)) then
                local wlLookup = charKey or targetName
                local isWatched = ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(wlLookup)
                if isWatched then
                    root:CreateButton(L["Remove from Watchlist"], function()
                        UI:OpenConfirmModal({
                            title = L["Remove from Watchlist"],
                            message = L["Are you sure you want to remove %s from your Watchlist?"]:format(targetName or wlLookup or "?"),
                            confirmText = L["Remove"],
                            onConfirm = function()
                                if ns.Watchlist then
                                    ns.Watchlist:Remove(wlLookup)
                                    UI:QueueRefresh(false)
                                end
                            end,
                        })
                    end)
                else
                    root:CreateButton(L["Add to Watchlist"], function()
                        if ns.Watchlist then
                            ns.Watchlist:Add(targetName or wlLookup)
                            UI:QueueRefresh(false)
                        end
                    end)
                end
            end

            if tab == "social" and charKey and not (item.sources and item.sources.friend) and item.samePool ~= false and item.sameFaction ~= false then
                root:CreateButton("+ " .. L["Add Character Friend"], function()
                    if Compat.AddCharacterFriend then
                        if not Compat.AddCharacterFriend(targetName) then
                            ns:Print("%s", L["Cannot modify friends while in combat."])
                        end
                    end
                end)
            end
        end

        local isSelfRow = (item.isSelf == true) or (item.isMe == true) or (Compat.IsMe and targetName and Compat.IsMe(targetName, item.guid))
        local bnetInfoPre = (charKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(charKey) or nil
        local dirRowPre = (charKey and ns.Store and ns.Store.socialDirectoryByLookup) and ns.Store.socialDirectoryByLookup[charKey] or nil
        local isCrossFaction = (item.sameFaction == false) or (dirRowPre and dirRowPre.sameFaction == false) or (bnetInfoPre and bnetInfoPre.sameFaction == false)
        if targetName and tab ~= "alts" and not isSelfRow then
            root:CreateDivider()
            if charKey then
                local curMeta = ns.Store and (ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(charKey) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(charKey)))
                local goodLabel = (curMeta and curMeta.flag == "GOOD") and ("|cff3fb950[x]|r " .. L["Good Partner (+)"]) or L["Good Partner (+)"]
                root:CreateButton(goodLabel, function()
                    if ns.Store and ns.Store.SetSocialFlag then
                        ns.Store:SetSocialFlag(charKey, "GOOD")
                        UI:QueueRefresh(false)
                    end
                end)
                if ns.SocialPanels and ns.SocialPanels.AppendAvoidMenuItems then
                    ns.SocialPanels:AppendAvoidMenuItems(root, charKey, targetName, function()
                        UI:QueueRefresh(false)
                    end)
                else
                    local avoidLabel = (curMeta and curMeta.flag == "AVOID") and ("|cffff4d4d[x]|r " .. L["Flag: Avoid"]) or L["Flag: Avoid"]
                    root:CreateButton(avoidLabel, function()
                        if ns.SocialPanels and ns.SocialPanels.ConfirmToggleOrRemoveAvoid then
                            ns.SocialPanels:ConfirmToggleOrRemoveAvoid(charKey, targetName, function()
                                UI:QueueRefresh(false)
                            end)
                        elseif ns.Store and ns.Store.SetSocialFlag then
                            ns.Store:SetSocialFlag(charKey, "AVOID")
                            UI:QueueRefresh(false)
                        end
                    end)
                end
                local isAcctIgn = ns.Store and ns.Store.IsAccountIgnored and ns.Store:IsAccountIgnored(charKey)
                local ignLabel = isAcctIgn and ("|cffff4d4d[x]|r " .. L["Edit Account Ignore..."]) or L["Account Ignore..."]
                root:CreateButton(ignLabel, function()
                    if ns.SocialPanels and ns.SocialPanels.OpenAccountIgnoreModal then
                        ns.SocialPanels:OpenAccountIgnoreModal(targetName, charKey)
                    end
                end)
                if isAcctIgn then
                    root:CreateButton("|cff3fb950" .. L["Unblock"] .. "|r", function()
                        if UI.OpenConfirmModal then
                            UI:OpenConfirmModal({
                                title = L["Unblock"],
                                message = L["Are you sure you want to remove '%s' from your Account Ignore list?"]:format(targetName or charKey),
                                confirmText = L["Unblock"],
                                confirmVariant = "danger",
                                onConfirm = function()
                                    if ns.Store and ns.Store.RemoveAccountIgnore then
                                        ns.Store:RemoveAccountIgnore(charKey, true)
                                    end
                                end,
                            })
                        elseif ns.Store and ns.Store.RemoveAccountIgnore then
                            ns.Store:RemoveAccountIgnore(charKey, true)
                        end
                    end)
                end
            end

            if charKey or (item.sources and item.sources.bnet and item.bnetAccountID) then
                root:CreateButton(L["Edit Social Card"], function()
                    if ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
                        ns.SocialPanels:OpenSocialMetaModal(targetName, charKey, item)
                    end
                end)
            end
            if charKey and item.hasCharacterName ~= false and not item.isSessionBNet and ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
                root:CreateButton(L["Shared History & Trades..."], function()
                    ns.SocialMemoryUI:Open({ playerKey = charKey, displayName = targetName })
                end)
            end

            if tab == "social" and ((item.sources and item.sources.friend) or (item.sources and item.sources.bnet and item.bnetAccountID)) then
                local noteLbl = (item.sources and item.sources.friend) and L["Edit Blizzard Friend Note"] or L["Edit Battle.net Note"]
                root:CreateButton(noteLbl, function()
                    OpenNativeFriendNoteModal(item)
                end)
            end

            root:CreateDivider()
            local bnetInfo = bnetInfoPre
            local bnetAccId = item.bnetAccountID or (bnetInfo and bnetInfo.bnetAccountID)
            local bnetName = item.bnetName or (bnetInfo and bnetInfo.bnetName)
            local chatModOn = (Compat.IsModuleEnabled and Compat.IsModuleEnabled("chat"))
                or ((not embeddedState.active) and Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
            local scConfirmed = chatModOn and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(charKey or targetName, bnetAccId)
            if scConfirmed and (charKey or (item.sources and item.sources.bnet and bnetAccId)) then
                root:CreateButton(L["Open in SocialCentral Chat"], function()
                    if ns.Chat and ns.Chat.OpenPreferredConversation then
                        ns.Chat:OpenPreferredConversation({
                            targetName = item.hasCharacterName ~= false and targetName or nil,
                            lookupKey = charKey or targetName,
                            bnetAccountID = bnetAccId,
                            bnetName = bnetName,
                            classFile = item.classFile,
                            isCrossFaction = isCrossFaction,
                            online = item.online,
                            autoProbe = item.online ~= false,
                            scConfirmed = true,
                        })
                    elseif ns.Chat and ns.Chat.OpenDirectConversation then
                        ns.Chat:OpenDirectConversation({
                            targetName = item.hasCharacterName ~= false and targetName or nil,
                            bnetAccountID = bnetAccId,
                            bnetName = bnetName,
                            classFile = item.classFile,
                            autoProbe = item.online ~= false,
                        })
                        UI:ShowHub("chat")
                    end
                end)
                if item.online ~= false and ns.Chat and ns.Chat.SendLocationPing and ns.Chat.OpenDirectConversation then
                    root:CreateButton(L["Share Location"], function()
                        local tKey = ns.Chat:OpenDirectConversation({
                            targetName = item.hasCharacterName ~= false and targetName or nil,
                            bnetAccountID = bnetAccId,
                            bnetName = bnetName,
                            classFile = item.classFile,
                            autoProbe = false,
                        })
                        if tKey then
                            ns.Chat:SendLocationPing(tKey)
                        end
                    end)
                end
            end
            local whisperLabel = (isCrossFaction and bnetName) and L["Battle.net Whisper"] or L["WoW Whisper (/w)"]
            root:CreateButton(whisperLabel, function()
                if isCrossFaction and bnetName then
                    Compat.BNetWhisper(bnetName, item.hasCharacterName ~= false and targetName or nil)
                elseif tab == "social" and ((item.samePool == false or item.hasCharacterName == false or item.bnetState == "bnet_app" or item.bnetState == "wow_other") and bnetName) then
                    Compat.BNetWhisper(bnetName, item.hasCharacterName ~= false and targetName or nil)
                elseif tab == "social" and not item.online and bnetName then
                    Compat.BNetWhisper(bnetName, item.hasCharacterName ~= false and targetName or nil)
                else
                    Compat.Whisper(targetName)
                end
            end)
            local inGroupNow = (Compat.IsInMyGroup and Compat.IsInMyGroup(targetName, item.guid)) == true
            local canInvite = (item.online ~= false or tab == "watchlist")
                and (not isCrossFaction)
                and (not inGroupNow)
                and (item.samePool ~= false)
                and (item.hasCharacterName ~= false)
                and (not item.bnetState or item.bnetState == "wow_forever" or (item.sources and (item.sources.friend or item.sources.guild)))
            if canInvite then
                root:CreateButton(L["Invite"], function()
                    Compat.Invite(targetName, bnetAccId)
                end)
            end
        end

        if targetName and not isSelfRow and (not isCrossFaction) and item.sameFaction ~= false and item.hasCharacterName ~= false and item.samePool ~= false and ns.Spotter and ns.Spotter.TrackPlayer then
            if tab == "watchlist" or tab == "social" or tab == "nearby" or tab == "clan" then
                local isTracked = ns.Spotter.IsPlayerTracked and ns.Spotter:IsPlayerTracked(targetName, item.guid)
                if isTracked and ns.Spotter.UntrackPlayer then
                    root:CreateButton(L["Untrack from Radar"], function()
                        ns.Spotter:UntrackPlayer(targetName, item.guid)
                        UI:QueueRefresh(false)
                    end)
                else
                    root:CreateButton(L["Track on Radar"], function()
                        local stanceHint = (tab == "watchlist" or item.isWatchlist) and "WATCHLIST"
                            or ((item.sources and (item.sources.friend or item.sources.bnet)) or item.isFriend) and "FRIEND"
                            or (item.isAllied and "ALLY")
                            or (item.isClan and "SAME")
                            or nil
                        ns.Spotter:TrackPlayer(targetName, item.guild, item.classFile, item.level, item.guid, stanceHint)
                        UI:QueueRefresh(false)
                    end)
                end
            end
        end

        root:CreateButton(L["Copy Name"], function()
            OpenCopyModal(targetName)
        end)

        if (not isSelfRow) and item.guild and item.guild ~= "" and ns.SocialPanels and ns.SocialPanels.AppendGuildDiplomacyMenu then
            ns.SocialPanels:AppendGuildDiplomacyMenu(root, item.guild, item.faction)
        end

        if item._isGuildRosterRow and charKey and targetName and not Compat.IsMe(targetName, item.guid) and ns.Clan and ns.Clan.GetSelfGuildRank then
            local selfRank = ns.Clan:GetSelfGuildRank()
            local canPromote = selfRank.canPromote and item.rankIndex and item.rankIndex > 1
            local canDemote = selfRank.canDemote and item.rankIndex and item.rankIndex > 0
            local canNote = selfRank.canEditPublicNote
            local canAssign = (selfRank.isGuildLeader or selfRank.canPromote or selfRank.canDemote) and C_GuildInfo and C_GuildInfo.SetGuildRankOrder
            local canAllyAccess = (ns.Clan.CanManageAlliance and ns.Clan:CanManageAlliance()) and ns.Clan.SetMemberAllianceAccess ~= nil
            local canAllyMgr = selfRank.isGuildLeader and ns.Clan.SetMemberAllianceAccess ~= nil
            if canPromote or canDemote or canNote or canAssign or canAllyAccess or canAllyMgr then
                root:CreateDivider()
                local curRankStr = (item.rankName and item.rankName ~= "") and (" (" .. item.rankName .. ")") or ""
                root:CreateTitle(L["Guild Hierarchy"] .. curRankStr)
                if canPromote then
                    root:CreateButton(L["Promote in Guild"], function()
                        ns.Clan:PromoteMember(charKey, targetName, item.guid)
                    end)
                end
                if canDemote then
                    root:CreateButton(L["Demote in Guild"], function()
                        ns.Clan:DemoteMember(charKey, targetName, item.guid)
                    end)
                end
                if canAssign then
                    local ranks = ns.Clan.GetGuildRanks and ns.Clan:GetGuildRanks() or {}
                    if #ranks > 1 then
                        local assignBtn = root:CreateButton(L["Assign Game Rank"])
                        if assignBtn and assignBtn.CreateButton then
                            for _, rk in ipairs(ranks) do
                                if rk.rankIndex >= 1 then
                                    local rIdx = rk.rankIndex
                                    local rLabel = string.format("#%d %s", rIdx, rk.name)
                                    assignBtn:CreateRadio(rLabel, function()
                                        return item.rankIndex == rIdx
                                    end, function()
                                        ns.Clan:SetMemberRank(charKey, item.guid, rIdx)
                                    end)
                                end
                            end
                        end
                    end
                end
                if canNote then
                    root:CreateButton(L["Edit Public Note"], function()
                        OpenPublicNoteModal(item)
                    end)
                end
                if canAllyAccess or canAllyMgr then
                    local allyCfg = ns.Clan.GetAllianceConfig and ns.Clan:GetAllianceConfig() or {}
                    local curAuth = (allyCfg.whitelist and allyCfg.whitelist[charKey] == true) == true
                    local curMgr = (allyCfg.managers and allyCfg.managers[charKey] == true) == true
                    if canAllyAccess then
                        root:CreateButton((curAuth and "|cff3fb950[x]|r " or "") .. L["Alliance Access"], function()
                            ns.Clan:SetMemberAllianceAccess(charKey, not curAuth, curMgr)
                            UI:QueueRefresh(false)
                        end)
                    end
                    if canAllyMgr then
                        root:CreateButton((curMgr and "|cff58a6ff[x]|r " or "") .. L["Manager"], function()
                            ns.Clan:SetMemberAllianceAccess(charKey, curAuth or true, not curMgr)
                            UI:QueueRefresh(false)
                        end)
                    end
                    root:CreateButton(L["Alliance Management & Whitelist"] .. "...", function()
                        OpenAllianceManagementModal()
                    end)
                end
            end
        end

        if tab == "watchlist" then
            local isCharFriend = (item.isNativeFriendSync == true)
                or (item.isGameFriend == true)
                or (charKey ~= nil and Compat and Compat.IsCharacterFriend and Compat.IsCharacterFriend(targetName or charKey, item.guid) == true)
            local removeTargetId = item.id or charKey or targetName
            if removeTargetId or isCharFriend then
                root:CreateDivider()
            end
            if removeTargetId then
                root:CreateButton(L["Remove from Watchlist"], function()
                    UI:OpenConfirmModal({
                        title = L["Remove from Watchlist"],
                        message = L["Are you sure you want to remove %s from your Watchlist?"]:format(item.displayName or item.name or item.id or "?"),
                        confirmText = L["Remove"],
                        onConfirm = function()
                            if ns.Watchlist then
                                ns.Watchlist:Remove(removeTargetId)
                            end
                        end,
                    })
                end)
            end
            if isCharFriend then
                root:CreateButton("|cffff5555" .. L["Remove Friend"] .. "|r", function()
                    OpenRemoveFriendConfirmModal(item, "char")
                end)
            end
        elseif tab == "social" and item.sources and (item.sources.friend or (item.sources.bnet and item.bnetAccountID ~= nil)) then
            root:CreateDivider()
            if item.sources.friend then
                root:CreateButton("|cffff5555" .. L["Remove Friend"] .. "|r", function()
                    OpenRemoveFriendConfirmModal(item, "char")
                end)
            end
            if item.sources.bnet and item.bnetAccountID ~= nil then
                root:CreateButton("|cffff5555" .. L["Remove Battle.net Friend"] .. "|r", function()
                    OpenRemoveFriendConfirmModal(item, "bnet")
                end)
            end
        end
    end)
end

function UI._ComputeRowRightReserve(row, showAct, showInv, showWhisp, showMeta, showBell)
    local edgePad = row._lastEdgePad or 8
    local whispGap = row._lastWhispGap or 4
    local showRem = (row.btnRemove and row.btnRemove:IsShown()) == true
    local bellShown = (showBell == nil) and ((row.btnNotifyBell and row.btnNotifyBell:IsShown()) == true) or (showBell == true)
    local hasButtons = bellShown or showRem or showAct or showInv or showWhisp
    local reserve = hasButtons and edgePad or 10
    local prevBtn = false
    if bellShown and row.btnNotifyBell then
        reserve = reserve + math.ceil(row.btnNotifyBell:GetWidth() or 15)
        prevBtn = true
    end
    if showRem and row.btnRemove then
        if prevBtn then reserve = reserve + whispGap end
        reserve = reserve + math.ceil(row.btnRemove:GetWidth() or 24)
        prevBtn = true
    end
    if showAct and row.btnAction then
        if prevBtn then reserve = reserve + whispGap end
        reserve = reserve + math.ceil(row.btnAction:GetWidth() or 70)
        prevBtn = true
    end
    if showInv and row.btnInvite then
        if prevBtn then reserve = reserve + whispGap end
        reserve = reserve + math.ceil(row.btnInvite:GetWidth() or 24)
        prevBtn = true
    end
    if showWhisp and row.btnWhisper then
        if prevBtn then reserve = reserve + whispGap end
        reserve = reserve + math.ceil(row.btnWhisper:GetWidth() or 24)
    end
    if showMeta and row.metaRight then
        reserve = reserve + (hasButtons and 6 or 0) + math.ceil(row.metaRight:GetWidth() or 0) + 8
    elseif hasButtons then
        reserve = reserve + 8
    end
    return math.max(10, reserve)
end

function UI._ApplyRowTextAnchors(row, textLeftX, rightReservePx, isCompactMode, subRightReservePx)
    if row.nameText then
        row.nameText:ClearAllPoints()
        if isCompactMode then
            row.nameText:SetPoint("LEFT", row, "LEFT", textLeftX, 0)
        else
            row.nameText:SetPoint("TOPLEFT", row, "TOPLEFT", textLeftX, -6)
        end
        row.nameText:SetPoint("RIGHT", row, "RIGHT", -rightReservePx, 0)
        row.nameText:Show()
    end
    if row.subText then
        row.subText:ClearAllPoints()
        row.subText:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", textLeftX, 6)
        row.subText:SetPoint("RIGHT", row, "RIGHT", -(subRightReservePx or rightReservePx), 0)
        row.subText:SetShown(not isCompactMode)
    end
end

local function CreateListRow(parent, _, rowHeight)
    local row = CreateFrame("Button", nil, parent)
    row._scLiteFlatBg = true
    row:SetHeight(rowHeight)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.statusBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
    local isBlizzRow = Theme and Theme.IsBlizzard and Theme:IsBlizzard()
    row.statusBar:SetWidth(isBlizzRow and 2 or 3)
    row.statusBar:SetPoint("TOPLEFT", row, "TOPLEFT", isBlizzRow and 3 or 2, isBlizzRow and -6 or -4)
    row.statusBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", isBlizzRow and 3 or 2, isBlizzRow and 6 or 4)
    row.statusBar:SetColorTexture(0.35, 0.75, 1.0, 0.75)

    row._rowSep = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    row._rowSep:SetHeight(1)
    row._rowSep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 0)
    row._rowSep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 0)
    row._rowSep:SetColorTexture(0.45, 0.38, 0.25, isBlizzRow and 0.22 or 0.08)
    row._scRowSep = row._rowSep

    row.dotBg = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.dotBg:SetSize(11, 11)
    row.dotBg:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
    row.dotBg:SetVertexColor(0.05, 0.05, 0.06, 0.95)
    row.dotBg:Hide()

    row.dot = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.dot:SetSize(8, 8)
    row.dot:SetPoint("LEFT", 9, 0)
    row.dot:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
    row.dot._scKeepTexture = true

    row.btnNotifyBell = CreateFrame("Button", nil, row)
    row.btnNotifyBell:SetSize(15, 15)
    row.btnNotifyBell:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.btnNotifyBell:SetHitRectInsets(-4, -4, -4, -4)
    row.btnNotifyBell.tex = row.btnNotifyBell:CreateTexture(nil, "ARTWORK")
    row.btnNotifyBell.tex:SetAllPoints()
    row.btnNotifyBell:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    row.btnNotifyBell:SetScript("OnClick", function()
        if not row._item then return end
        local tab = row._item._tab or activeTab
        ToggleRowNotifyBell(tab, row._item)
    end)
    row.btnNotifyBell:SetScript("OnEnter", function(selfBell)
        row:_syncHover(true)
        Theme:ApplyBackdrop(row, "surface", Theme:GetPalette())
        if not row._item or not GameTooltip then return end
        local tab = row._item._tab or activeTab
        local shown, active, tipText = GetRowNotifyBellState(tab, row._item)
        if not shown then return end
        GameTooltip:SetOwner(selfBell, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:SetText(active and L["Login Alerts Active"] or L["Login Alerts Muted"], 1, 1, 1)
        if tipText then
            GameTooltip:AddLine(tipText, 0.85, 0.88, 0.92, true)
        end
        GameTooltip:Show()
    end)
    row.btnNotifyBell:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
        if not (row:IsMouseOver()
            or (row.btnWhisper and row.btnWhisper:IsShown() and row.btnWhisper:IsMouseOver())
            or (row.btnInvite and row.btnInvite:IsShown() and row.btnInvite:IsMouseOver()))
        then
            row:_syncHover(false)
            if row._isExpandedSocial == true then
                Theme:ApplyBackdrop(row, "surface", Theme:GetPalette())
            else
                Theme:ApplyBackdrop(row, (row._dataIdx and row._dataIdx % 2 == 1) and "row" or "rowAlt", Theme:GetPalette())
            end
        end
    end)
    row.btnNotifyBell:Hide()

    row.classIcon = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.classIcon:SetSize(20, 20)
    row.classIcon:SetPoint("LEFT", row.dot, "RIGHT", 6, 0)
    row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    row.classIcon:Hide()

    row.nameText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
    row.nameText:SetPoint("TOPLEFT", 26, -5)
    row.nameText:SetJustifyH("LEFT")
    row.nameText:SetWordWrap(false)

    row.subText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    row.subText:SetPoint("BOTTOMLEFT", 26, 5)
    row.subText:SetJustifyH("LEFT")
    row.subText:SetWordWrap(false)

    row.metaRight = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    row.metaRight:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.metaRight:SetJustifyH("RIGHT")
    row.metaRight:SetWordWrap(false)
    row.metaRight:Hide()

    function row:_syncHover(hovered)
        local isHov = (hovered == true)
        local wantWhisper = (self._alwaysShowWhisper == true) or ((self._hasHoverWhisper == true) and isHov)
        local wantInvite = (self._alwaysShowInvite == true) or ((self._hasHoverInvite == true) and isHov)
        local wantBell = (self._alwaysShowBell == true) or ((self._hasHoverBell == true) and isHov)
        local hasBtns = (self._hasHoverWhisper == true) or (self._hasHoverInvite == true) or (self._hasHoverBell == true)
        if self.btnWhisper then
            self.btnWhisper:SetShown(wantWhisper)
        end
        if self.btnInvite then
            self.btnInvite:SetShown(wantInvite)
        end
        if self.btnNotifyBell then
            self.btnNotifyBell:SetShown(wantBell)
            if wantBell then
                self.btnNotifyBell:SetAlpha(isHov and 1.0 or (self._bellRestAlpha or 0.90))
            end
        end
        local showMeta = (self._hasMetaRight == true) and (not (hasBtns and isHov))
        if self.metaRight then
            self.metaRight:SetShown(showMeta)
        end
        if self._item and not self._item._isSocialFolderHeader and not self._item._isSocialDetailRow then
            local showAct = (self.btnAction and self.btnAction:IsShown()) == true
            local hoverRightReserve = UI._ComputeRowRightReserve(self, showAct, wantInvite and self.btnInvite ~= nil, wantWhisper and self.btnWhisper ~= nil, showMeta and self.metaRight ~= nil, wantBell and self.btnNotifyBell ~= nil)
            local hoverBtnReserve = UI._ComputeRowRightReserve(self, showAct, wantInvite and self.btnInvite ~= nil, wantWhisper and self.btnWhisper ~= nil, false, wantBell and self.btnNotifyBell ~= nil)
            if self._lastHoverRightReserve ~= hoverRightReserve or self._lastHoverBtnReserve ~= hoverBtnReserve then
                self._lastHoverRightReserve = hoverRightReserve
                self._lastHoverBtnReserve = hoverBtnReserve
                local textLeftX = self._lastTextLeftX or (24 + (self._lastClassIconShown and 25 or 0))
                UI._ApplyRowTextAnchors(self, textLeftX, hoverRightReserve, self._lastCompactMode == true, hoverBtnReserve)
            end
        end
    end

    row.btnRemove = Theme:CreateButton(row, 24, 22, "X", "danger")
    row.btnRemove:SetPoint("RIGHT", -8, 0)

    row.btnInvite = Theme:CreateButton(row, 24, 22, "", "default")
    row.btnInvite.ico = (row.btnInvite._textLayer or row.btnInvite):CreateTexture(nil, "OVERLAY", nil, 2)
    row.btnInvite.ico:SetSize(18, 18)
    row.btnInvite.ico:SetPoint("CENTER")
    row.btnInvite.ico:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
    row.btnInvite.ico:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    row.btnInvite.ico:SetVertexColor(0.45, 0.95, 0.55)
    row.btnInvite.ico:Hide()
    row.btnInvite:HookScript("OnEnter", function(selfBtn)
        row:_syncHover(true)
        Theme:ApplyBackdrop(row, "surface", Theme:GetPalette())
        if GameTooltip and selfBtn._scCompactIcon then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(L["Invite to Group"], 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    row.btnInvite:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
        if not (row:IsMouseOver()
            or (row.btnWhisper and row.btnWhisper:IsShown() and row.btnWhisper:IsMouseOver())
            or (row.btnNotifyBell and row.btnNotifyBell:IsShown() and row.btnNotifyBell:IsMouseOver()))
        then
            row:_syncHover(false)
            if row._isExpandedSocial == true then
                Theme:ApplyBackdrop(row, "surface", Theme:GetPalette())
            else
                Theme:ApplyBackdrop(row, (row._dataIdx and row._dataIdx % 2 == 1) and "row" or "rowAlt", Theme:GetPalette())
            end
        end
    end)

    row.btnWhisper = Theme:CreateButton(row, 24, 22, "", "default")
    row.btnWhisper.ico = (row.btnWhisper._textLayer or row.btnWhisper):CreateTexture(nil, "OVERLAY", nil, 2)
    row.btnWhisper.ico:SetSize(17, 17)
    row.btnWhisper.ico:SetPoint("CENTER")
    row.btnWhisper.ico:SetTexture("Interface\\Icons\\INV_Letter_15")
    row.btnWhisper.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.btnWhisper.ico:Hide()
    row.btnWhisper:HookScript("OnEnter", function(selfBtn)
        row:_syncHover(true)
        Theme:ApplyBackdrop(row, "surface", Theme:GetPalette())
        if GameTooltip then
            if selfBtn._hasSocialCentral then
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(L["Chat in SocialCentral"], 0.25, 0.78, 1.0, true)
                GameTooltip:AddLine(L["Player has SocialCentral installed. Click to open direct conversation."], 0.80, 0.86, 0.94, true)
                GameTooltip:Show()
            elseif selfBtn._scCompactIcon then
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(L["Whisper"], 1.0, 0.85, 0.25, true)
                GameTooltip:Show()
            end
        end
    end)
    row.btnWhisper:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
        if not (row:IsMouseOver()
            or (row.btnInvite and row.btnInvite:IsShown() and row.btnInvite:IsMouseOver())
            or (row.btnNotifyBell and row.btnNotifyBell:IsShown() and row.btnNotifyBell:IsMouseOver()))
        then
            row:_syncHover(false)
            if row._isExpandedSocial == true then
                Theme:ApplyBackdrop(row, "surface", Theme:GetPalette())
            else
                Theme:ApplyBackdrop(row, (row._dataIdx and row._dataIdx % 2 == 1) and "row" or "rowAlt", Theme:GetPalette())
            end
        end
    end)
    Theme:AutoFitButton(row.btnWhisper, 72, 18)

    row.btnAction = Theme:CreateButton(row, 86, 22, L["Check"], "primary")
    Theme:AutoFitButton(row.btnAction, 70, 18)

    row.btnRemove:SetScript("OnClick", function()
        if not row._item then return end
        local targetItem = row._item
        local tab = targetItem._tab or activeTab
        if tab == "social" and socialFilter == "blocked" then
            local rk = targetItem.lookupKey or targetItem.displayName
            if rk and ns.SocialPanels and ns.SocialPanels.ConfirmRemoveAccountIgnore then
                ns.SocialPanels:ConfirmRemoveAccountIgnore(rk, targetItem.displayName or rk)
            end
        elseif tab == "social" and socialFilter == "avoid" then
            local rk = targetItem.lookupKey or targetItem.displayName
            if rk and ns.SocialPanels and ns.SocialPanels.ConfirmToggleOrRemoveAvoid then
                ns.SocialPanels:ConfirmToggleOrRemoveAvoid(rk, targetItem.displayName or rk)
            end
        elseif tab ~= "alts" and ns.Watchlist then
            UI:OpenConfirmModal({
                title = L["Remove from Watchlist"],
                message = L["Are you sure you want to remove %s from your Watchlist?"]:format(targetItem.displayName or targetItem.name or targetItem.id or "?"),
                confirmText = L["Remove"],
                onConfirm = function()
                    if ns.Watchlist then
                        ns.Watchlist:Remove(targetItem.id)
                    end
                end,
            })
        end
    end)

    row.btnWhisper:SetScript("OnClick", function()
        local item = row._item
        if not item then return end
        local tab = item._tab or activeTab
        local targetDisp = (tab == "watchlist" and item.activeAltName) or item.displayName
        local targetKey = (tab == "watchlist" and item.activeAltLookup) or item.lookupKey or item.id or targetDisp
        local bnetInfo = (targetKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(targetKey) or nil
        if (not bnetInfo) and tab == "watchlist" and item.id and ns.Social and ns.Social.GetBNetLinkInfo then
            bnetInfo = ns.Social:GetBNetLinkInfo(item.id)
        end
        local dirRow = (targetKey and ns.Store and ns.Store.socialDirectoryByLookup) and ns.Store.socialDirectoryByLookup[targetKey] or nil
        local bnetAccId = item.bnetAccountID or (bnetInfo and bnetInfo.bnetAccountID)
        local bnetName = item.bnetName or (bnetInfo and bnetInfo.bnetName)
        local isCrossFaction = (item.sameFaction == false) or (dirRow and dirRow.sameFaction == false) or (bnetInfo and bnetInfo.sameFaction == false)
        local preferBNetOfficial = ((tab == "social" or (tab == "watchlist" and item.isSessionBNet))
            and (item.samePool == false or item.hasCharacterName == false or item.isSessionBNet or item.bnetState == "bnet_app" or item.bnetState == "wow_other")) == true
        local safeTarget = (item.hasCharacterName ~= false and not item.isSessionBNet) and targetDisp or nil
        if ns.Chat and ns.Chat.OpenPreferredConversation then
            ns.Chat:OpenPreferredConversation({
                targetName = safeTarget,
                lookupKey = targetKey,
                bnetAccountID = bnetAccId,
                bnetName = bnetName,
                classFile = item.activeAltClass or item.classFile,
                isCrossFaction = isCrossFaction,
                preferBNetOfficial = preferBNetOfficial,
                online = item.online,
                autoProbe = item.online ~= false,
            })
        elseif (preferBNetOfficial or isCrossFaction) and bnetName then
            Compat.BNetWhisper(bnetName, safeTarget)
        else
            Compat.Whisper(targetDisp)
        end
    end)

    row.btnInvite:SetScript("OnClick", function()
        local item = row._item
        if not item then return end
        local tab = item._tab or activeTab
        local targetKey = (tab == "watchlist" and item.activeAltLookup) or item.lookupKey or item.id or item.displayName
        local bInfo = (targetKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(targetKey) or nil
        local bnetAccId = item.bnetAccountID or (bInfo and bInfo.bnetAccountID)
        local target = (tab == "watchlist" and item.activeAltName) or item.displayName or item.name or item.id
        if target then
            Compat.Invite(target, bnetAccId)
        end
    end)

    row.btnAction:SetScript("OnClick", function()
        local item = row._item
        if not item then return end
        local tab = item._tab or activeTab
        if tab == "watchlist" and ns.Watchlist then
            if type(item.ambiguousChoices) == "table" and #item.ambiguousChoices > 1 then
                UI:OpenWatchlistDisambiguation(item.id)
            elseif type(item.observedCandidate) == "string" and item.observedCandidate ~= "" then
                ns.Watchlist:ResolveDisambiguation(item.id, item.observedCandidate)
            else
                ns.Watchlist:CheckEntry(item.id, false, true)
            end
        elseif tab == "social" and socialFilter == "avoid" then
            if ns.SocialPanels and ns.SocialPanels.OpenAddAvoidModal then
                ns.SocialPanels:OpenAddAvoidModal(item.displayName or item.lookupKey, item.lookupKey or item.displayName)
            end
        elseif tab == "social" and socialFilter == "blocked" then
            if ns.SocialPanels and ns.SocialPanels.OpenAccountIgnoreModal then
                ns.SocialPanels:OpenAccountIgnoreModal(item.displayName or item.lookupKey, item.lookupKey or item.displayName)
            end
        elseif (tab == "social" or tab == "nearby") and ns.Watchlist then
            local wlKey = item.lookupKey or item.displayName
            if tab == "nearby" and wlKey and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(wlKey) then
                UI:OpenConfirmModal({
                    title = L["Remove from Watchlist"],
                    message = L["Are you sure you want to remove %s from your Watchlist?"]:format(item.displayName or wlKey or "?"),
                    confirmText = L["Remove"],
                    onConfirm = function()
                        if ns.Watchlist then ns.Watchlist:Remove(wlKey) end
                    end,
                })
            elseif item.sources and item.sources.bnet and item.bnetAccountID and ns.Watchlist.AddBNetAccount then
                ns.Watchlist:AddBNetAccount(item)
            else
                ns.Watchlist:Add(item.displayName or item.lookupKey)
            end
        end
    end)

    row:SetScript("OnClick", function(self, mouseButton)
        if not self._item then return end
        if self._item._isSocialFolderHeader then
            local fk = self._item.folderKey
            if fk then
                local tabMap = UI._GetCollapsedSectionMap(activeTab)
                tabMap[fk] = not (self._item.isCollapsed == true)
            end
            UI:Refresh(false)
            return
        end
        if self._item._isSocialDetailRow then
            if mouseButton == "RightButton" and self._item.parentItem then
                OpenRowMenu(self, self._item.parentItem)
            end
            return
        end
        local tab = self._item._tab or activeTab
        if tab == "social" and mouseButton == "LeftButton" then
            local eKey = UI._GetSocialItemExpandKey(self._item)
            if eKey then
                if UI._expandedSocialKey == eKey then
                    UI._expandedSocialKey = nil
                else
                    UI._expandedSocialKey = eKey
                end
                UI:Refresh(false)
                return
            end
        end
        if mouseButton == "RightButton" or mouseButton == "LeftButton" then
            OpenRowMenu(self, self._item)
        end
    end)

    row:SetScript("OnEnter", function(self)
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(self, "surface", p)
        if self._syncHover then self:_syncHover(true) end
        if self._item and self._item._isSocialDetailRow then
            return
        end
        if self._item and self._item._isSocialFolderHeader then
            local fOn = self._item.onlineCount or 0
            local fTot = self._item.totalCount or 0
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(self._item.folderLabel or L["Social Folders"], 1.0, 0.84, 0.28)
            GameTooltip:AddLine((fOn == 1) and string.format(L["1 online / %d total"], fTot) or string.format(L["%d online / %d total"], fOn, fTot), 0.72, 0.88, 1.0)
            GameTooltip:AddLine(L["Click: Expand / Collapse"], 0.45, 0.85, 1.0)
            GameTooltip:Show()
            return
        end
        if self._item then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            local item = self._item
            local tab = item._tab or activeTab
            local titleName = (tab == "watchlist" and item.activeAltName) or item.fullName or item.displayName or item.name or item.bnetName or ""
            if Compat and Compat.IsStreamerMode and Compat.IsStreamerMode() and (item.bnetAccountID ~= nil or titleName:find("#", 1, true)) and (titleName == item.bnetName or item.hasCharacterName == false) then
                titleName = Compat.MaskStreamerBNetName(titleName)
            end
            local tipClass = (tab == "watchlist" and item.activeAltClass) or item.classFile
            local tipLvl = (tab == "watchlist" and item.activeAltLevel) or item.level
            local tipHex = (tipClass and Compat.ClassHex and Compat.ClassHex(tipClass)) or "|cffffffff"
            local tipLvlTxt = (tipLvl and tipLvl > 0) and ("  |cff9da7b5" .. L["Lv %d"]:format(tipLvl) .. "|r") or ""
            GameTooltip:AddLine(tipHex .. titleName .. "|r" .. tipLvlTxt, 1, 1, 1)
            if tab == "watchlist" then
                local stLabel = (item.status == "online") and ("|cff3fb950" .. L["Online"] .. "|r")
                    or ((item.status == "offline") and ("|cff9da7b5" .. L["Offline"] .. "|r") or ("|cffffb833" .. L["Unchecked"] .. "|r"))
                local stampW = item.lastSeen or item.lastChecked
                if stampW then
                    stLabel = stLabel .. "  |cff9da7b5(" .. Compat.FormatRelativeTime(stampW, L) .. ")|r"
                end
                GameTooltip:AddLine(stLabel, 1, 1, 1)
                if type(item.group) == "string" and item.group ~= "" then
                    GameTooltip:AddDoubleLine(L["Group"], item.group, 0.68, 0.78, 0.90, 0.54, 0.72, 0.98)
                end
            elseif tab == "nearby" then
                if item.source and item.source ~= "" then
                    GameTooltip:AddDoubleLine(L["Nearby"], tostring(item.source), 0.50, 0.78, 0.96, 0.85, 0.92, 1.0)
                end
                if item.lastSeen then
                    GameTooltip:AddDoubleLine(L["Recent"], Compat.FormatRelativeTime(item.lastSeen, L), 0.68, 0.78, 0.90, 0.82, 0.86, 0.92)
                end
            end
            local rowKey = item.lookupKey or item.id
            local bnetInfo = (rowKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(rowKey) or nil
            local bnetDisplay = (item.bnetName and item.bnetName ~= "" and item.bnetName) or (bnetInfo and bnetInfo.bnetName)
            if Compat and Compat.IsStreamerMode and Compat.IsStreamerMode() and bnetDisplay and bnetDisplay ~= "" then
                bnetDisplay = Compat.MaskStreamerBNetName(bnetDisplay)
            end
            if bnetDisplay and bnetDisplay ~= "" and bnetDisplay ~= titleName then
                GameTooltip:AddDoubleLine(L["Battle.net"], bnetDisplay, 0.50, 0.78, 0.98, 0.72, 0.88, 1.0)
            end
            local fac = (item.faction and item.faction ~= "" and item.faction) or (bnetInfo and bnetInfo.faction)
            local sameFac = (item.sameFaction ~= false) and not (bnetInfo and bnetInfo.sameFaction == false)
            if fac and not sameFac then
                local facLoc = (fac == "Alliance") and L["Alliance"] or L["Horde"]
                local rC, gC, bC = (fac == "Alliance") and 0.30 or 1.0, (fac == "Alliance") and 0.62 or 0.30, (fac == "Alliance") and 1.0 or 0.30
                GameTooltip:AddDoubleLine(L["Faction"], facLoc, 0.72, 0.78, 0.86, rC, gC, bC)
            end
            if tab == "watchlist" and bnetInfo then
                if bnetInfo.activeDisplayName and bnetInfo.activeLookupKey ~= rowKey then
                    GameTooltip:AddDoubleLine(L["Online"], bnetInfo.activeDisplayName, 0.28, 0.92, 0.52, 1.0, 0.85, 0.35)
                end
                if bnetInfo.otherChars and #bnetInfo.otherChars > 0 then
                    GameTooltip:AddDoubleLine(L["Alts"], table.concat(bnetInfo.otherChars, ", "), 0.68, 0.78, 0.90, 0.85, 0.92, 1.0)
                end
            end
            if tab == "social" then
                if not item.online then
                    local offStr = item.lastSeen and (L["Offline"] .. " (" .. Compat.FormatRelativeTime(item.lastSeen, L) .. ")") or L["Offline"]
                    GameTooltip:AddLine(offStr, 0.62, 0.66, 0.72)
                elseif item.bnetState == "bnet_app" or item.bnetState == "wow_other" then
                    local statusLbl = item.richPresence or item.clientProgram or L["Battle.net"]
                    GameTooltip:AddLine(statusLbl, 0.44, 0.72, 0.96, true)
                elseif item.dnd then
                    GameTooltip:AddLine(L["Busy"] .. " [DND]", 0.94, 0.40, 0.40)
                elseif item.afk then
                    GameTooltip:AddLine("[AFK]", 0.96, 0.76, 0.22)
                end
                if item.customMessage and item.customMessage ~= "" then
                    GameTooltip:AddLine("\"" .. item.customMessage .. "\"", 0.72, 0.80, 0.92, true)
                end
            end
            if item.area and item.area ~= "" and item.area ~= item.richPresence then
                GameTooltip:AddLine(item.area, 0.78, 0.84, 0.92)
            end
            if item.guild and item.guild ~= "" then
                GameTooltip:AddLine("<" .. item.guild .. ">", 0.35, 0.88, 0.50)
            end
            if tab == "social" and item.lookupKey and ns.Store then
                local meta = (ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(item.lookupKey))
                    or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(item.lookupKey))
                local blockInfo = ns.Store.GetBlockDetails and ns.Store:GetBlockDetails(item.lookupKey, L, item.displayName) or nil
                if meta and meta.folder and meta.folder ~= "" then
                    GameTooltip:AddDoubleLine(L["Social Folder"], meta.folder, 0.68, 0.78, 0.90, 0.96, 0.80, 0.36)
                end
                if meta and meta.flag == "GOOD" then
                    GameTooltip:AddLine(L["Good Partner (+)"], 0.35, 0.92, 0.50)
                elseif blockInfo and blockInfo.isAccountIgnored then
                    GameTooltip:AddLine("|cffff4d4d[!] " .. L["ACCOUNT IGNORED"] .. "|r", 1.0, 0.35, 0.35)
                elseif meta and meta.flag == "AVOID" then
                    GameTooltip:AddLine(L["Flag: Avoid"], 1.0, 0.40, 0.40)
                end
                if blockInfo then
                    if blockInfo.reasonAndNote and blockInfo.reasonAndNote ~= "" then
                        GameTooltip:AddLine(L["Reason:"] .. " " .. blockInfo.reasonAndNote, 1.0, 0.82, 0.56, true)
                    end
                    if blockInfo.dateWithRelText and blockInfo.dateWithRelText ~= "" then
                        GameTooltip:AddLine(L["Blocked on:"] .. " " .. blockInfo.dateWithRelText, 0.90, 0.74, 0.74, true)
                    end
                end
                if meta and meta.mainName and meta.mainName ~= "" then
                    GameTooltip:AddDoubleLine(L["Main"], meta.mainName, 0.68, 0.78, 0.90, 0.85, 0.92, 1.0)
                end
                local alts = ns.Store.GetLinkedAltsForCharacter and ns.Store:GetLinkedAltsForCharacter(item.lookupKey)
                if alts and #alts > 0 then
                    GameTooltip:AddDoubleLine(L["Linked Alts"], table.concat(alts, ", "), 0.68, 0.78, 0.90, 0.78, 0.86, 0.96)
                end
                if meta and meta.note and meta.note ~= "" and (not blockInfo or blockInfo.noteText ~= meta.note) then
                    GameTooltip:AddLine(L["Social Note:"] .. " " .. meta.note, 0.95, 0.85, 0.45, true)
                end
                if item.friendNote and item.friendNote ~= "" then
                    GameTooltip:AddLine(L["Friend Note"] .. ": " .. item.friendNote, 0.58, 0.82, 0.98, true)
                end
                if item.bnetNote and item.bnetNote ~= "" then
                    GameTooltip:AddLine(L["Battle.net Note"] .. ": " .. item.bnetNote, 0.50, 0.78, 0.98, true)
                end
                if item.guildNote and item.guildNote ~= "" then
                    GameTooltip:AddLine(L["Guild Note"] .. ": " .. item.guildNote, 0.45, 0.88, 0.58, true)
                end
                local comp = ns.Store.GetRecentCompanion and ns.Store:GetRecentCompanion(item.lookupKey)
                if comp then
                    local runsTxt = (comp.runs and comp.runs > 1) and (" (" .. tostring(comp.runs) .. "x)") or ""
                    GameTooltip:AddLine(L["Recent companion: %s (%s)"]:format((comp.zone and comp.zone ~= "") and comp.zone or L["Group"], Compat.FormatRelativeTime(comp.lastSeen, L)) .. runsTxt, 0.62, 0.85, 0.96, true)
                end
            elseif item.note and item.note ~= "" then
                GameTooltip:AddLine(item.note, 0.95, 0.85, 0.45, true)
            end
            if tab == "alts" then
                local curAltKey = (Store and Store.GetCurrentAltKey and Store:GetCurrentAltKey()) or Compat.CharacterKey()
                if item.key == curAltKey then
                    GameTooltip:AddLine(L["Current Character"] .. " — " .. L["Active on this WoW Forever account."], 0.39, 0.89, 0.60, true)
                elseif item.deleted then
                    GameTooltip:AddLine(L["Deleted Character"] .. " — " .. L["No longer found on this account (excluded from gold and mail)."], 0.96, 0.36, 0.36, true)
                else
                    GameTooltip:AddLine(L["Alt"] .. " — " .. L["Saved character on this WoW Forever account."], 0.62, 0.66, 0.71, true)
                end
            end
            if item.truncatedWarning then
                GameTooltip:AddLine(L["50+ matches found for '%s'; add surname for accuracy."]:format(item.displayName or item.firstName or ""), 1, 0.45, 0.25, true)
            end
            if tab == "social" then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["Click: Quick Inspect  |  Right-click: Actions Menu"], 0.45, 0.85, 1.0)
            elseif tab == "watchlist" or tab == "nearby" then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["Click / Right-click: Actions Menu"], 0.45, 0.85, 1.0)
            end
            if _G.FriendsTooltip and _G.FriendsTooltip.IsShown and _G.FriendsTooltip:IsShown() and _G.FriendsTooltip.Hide then
                pcall(_G.FriendsTooltip.Hide, _G.FriendsTooltip)
            end
            GameTooltip:Show()
        end
    end)

    row:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if (self.btnWhisper and self.btnWhisper:IsShown() and self.btnWhisper:IsMouseOver())
            or (self.btnInvite and self.btnInvite:IsShown() and self.btnInvite:IsMouseOver())
            or (self.btnNotifyBell and self.btnNotifyBell:IsShown() and self.btnNotifyBell:IsMouseOver())
        then
            return
        end
        if self._syncHover then self:_syncHover(false) end
        local p = Theme:GetPalette()
        if self._item and (self._item._isSocialDetailRow or (self._isExpandedSocial == true)) then
            Theme:ApplyBackdrop(self, "surface", p)
            return
        end
        Theme:ApplyBackdrop(self, (self._dataIdx and self._dataIdx % 2 == 1) and "row" or "rowAlt", p)
    end)

    function row:RefreshTheme()
        Theme:StyleButton(self.btnRemove, "danger")
        Theme:StyleButton(self.btnInvite, "default")
        Theme:StyleButton(self.btnWhisper, "default")
        Theme:StyleButton(self.btnAction, self._actionVariant or "primary")
        if self.detailBox then
            Theme:StyleButton(self.detailBox.btnBell, "default")
            Theme:StyleButton(self.detailBox.btnMeta, "default")
            if self.detailBox.btnHist then
                Theme:StyleButton(self.detailBox.btnHist, "default")
            end
            Theme:StyleButton(self.detailBox.btnWatch, "default")
            Theme:StyleButton(self.detailBox.btnMore, "default")
        end
    end

    return row
end

local sublinePartsScratch = {}
local sublineTagsScratch = {}

local function FormatWatchlistSubline(item)
    local parts = sublinePartsScratch
    wipe(parts)
    if item.isSessionBNet then
        parts[#parts + 1] = "Battle.net"
        if item.richPresence and item.richPresence ~= "" then
            parts[#parts + 1] = item.richPresence
        elseif item.online then
            parts[#parts + 1] = L["Online"]
        else
            parts[#parts + 1] = L["Offline"]
        end
        parts[#parts + 1] = L["Session (auto-saves on WoW login)"]
        return table.concat(parts, " · ")
    end
    local lfgInfo = (ns.Clan and ns.Clan.GetActiveLfgForPlayer) and ns.Clan:GetActiveLfgForPlayer(item.activeAltLookup or item.lookupKey or item.id) or nil
    if lfgInfo then
        parts[#parts + 1] = "|cff3fb950[" .. tostring(lfgInfo.mode or "LFG") .. ": " .. tostring(lfgInfo.activity or L["Group"]) .. "]|r"
    end
    if item.status == "unknown" then
        parts[#parts + 1] = "|cffffb833" .. L["Unchecked"] .. "|r"
    end

    if item.activeAltName and item.displayName and item.activeAltName ~= item.displayName then
        parts[#parts + 1] = "|cff70b5f9" .. L["Account: %s"]:format(item.displayName) .. "|r"
    end
    if item.area and item.area ~= "" then
        parts[#parts + 1] = item.area
    end
    if item.guild and item.guild ~= "" then
        parts[#parts + 1] = "<" .. item.guild .. ">"
    end
    if item.note and item.note ~= "" then
        parts[#parts + 1] = item.note
    end
    if (not item.surname or item.surname == "") and type(item.observedCandidate) == "string" and item.observedCandidate ~= "" then
        parts[#parts + 1] = "|cffffd24d" .. L["Confirm: %s"]:format(item.observedCandidate) .. "|r"
    end
    if item.status ~= "online" and item.id and ns.Social and ns.Social.GetBNetLinkInfo then
        local bnetInfo = ns.Social:GetBNetLinkInfo(item.id)
        if bnetInfo and bnetInfo.activeDisplayName and bnetInfo.activeLookupKey ~= item.id then
            parts[#parts + 1] = "|cff00b4ff" .. L["Online"] .. ": " .. bnetInfo.activeDisplayName .. "|r"
        end
    end
    local stamp = item.lastSeen or item.lastChecked
    if item.status == "offline" then
        local tStr = stamp and (" (" .. Compat.FormatRelativeTime(stamp, L) .. ")") or ""
        table.insert(parts, 1, "|cff9da7b5" .. L["Offline"] .. tStr .. "|r")
    else
        if item.status == "online" and #parts == 0 then
            parts[1] = "|cff3fb950" .. L["Online"] .. "|r"
        end
        if stamp then
            parts[#parts + 1] = Compat.FormatRelativeTime(stamp, L)
        end
    end
    return table.concat(parts, " · ")
end

local function FormatSocialSubline(item)
    local parts = sublinePartsScratch
    wipe(parts)
    local lfgInfo = (ns.Clan and ns.Clan.GetActiveLfgForPlayer) and ns.Clan:GetActiveLfgForPlayer(item.lookupKey or item.id) or nil
    if lfgInfo then
        parts[#parts + 1] = "|cff3fb950[" .. tostring(lfgInfo.mode or "LFG") .. ": " .. tostring(lfgInfo.activity or L["Group"]) .. "]|r"
    end
    local meta = (item.lookupKey and ns.Store)
        and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(item.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(item.lookupKey)))
        or nil
    if not item.online then
        local seenStr = item.lastSeen and (L["Offline"] .. " (" .. Compat.FormatRelativeTime(item.lastSeen, L) .. ")") or L["Offline"]
        parts[#parts + 1] = seenStr
    elseif item.bnetState == "bnet_app" or item.bnetState == "wow_other" then
        local appInfo = item.richPresence or item.clientProgram or item.area
        if appInfo and appInfo ~= "" then
            parts[#parts + 1] = appInfo
        end
    elseif item.area and item.area ~= "" then
        parts[#parts + 1] = item.area
    end
    if item.guild and item.guild ~= "" then
        parts[#parts + 1] = "<" .. item.guild .. ">"
    end
    local showFolderInline = (activeTab ~= "social")
        or (socialFolderFilter ~= "all")
        or (socialFilter ~= "all")
        or (ns.db and ns.db.settings and ns.db.settings.socialGroupByFolder == false)
    if showFolderInline and meta and meta.folder and meta.folder ~= "" then
        parts[#parts + 1] = "|cffd8b467" .. meta.folder .. "|r"
    end
    local comp = (item.lookupKey and ns.Store and ns.Store.GetRecentCompanion) and ns.Store:GetRecentCompanion(item.lookupKey) or nil
    if comp then
        local runsSuffix = (comp.runs and comp.runs > 1) and (" " .. tostring(comp.runs) .. "x") or ""
        parts[#parts + 1] = "[" .. L["Group"] .. runsSuffix .. "]"
    end
    if #parts == 0 and item.bnetName and item.bnetName ~= item.displayName then
        local bnDisp = (Compat and Compat.IsStreamerMode and Compat.IsStreamerMode() and Compat.MaskStreamerBNetName)
            and Compat.MaskStreamerBNetName(item.bnetName)
            or item.bnetName
        parts[#parts + 1] = bnDisp
    end
    return table.concat(parts, " · ")
end

function UI._EnsureSocialDetailBox(row)
    if row.detailBox then
        return row.detailBox
    end
    local box = CreateFrame("Frame", nil, row)
    box:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -2)
    box:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 2)
    box:Hide()

    local topSep = box:CreateTexture(nil, "ARTWORK", nil, 1)
    topSep:SetHeight(1)
    topSep:SetPoint("TOPLEFT", box, "TOPLEFT", -8, 1)
    topSep:SetPoint("TOPRIGHT", box, "TOPRIGHT", 2, 1)
    topSep:SetColorTexture(0.90, 0.74, 0.36, 0.24)
    box._topSep = topSep

    local noteText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    noteText:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -3)
    noteText:SetPoint("TOPRIGHT", box, "TOPRIGHT", -2, -3)
    noteText:SetJustifyH("LEFT")
    noteText:SetWordWrap(false)
    box.noteText = noteText

    local btnMore = Theme:CreateButton(box, 24, 22, "", "default")
    btnMore:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 2)
    Theme:ConfigureIconButton(btnMore, 24, 22, "Interface\\Buttons\\UI-OptionsButton", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        color = { 0.92, 0.85, 0.72 },
        title = L["Actions"],
        desc = L["Open player menu (Favorite, Whisper, Invite, Folder, Watchlist, Ignore)."],
    })
    btnMore:SetScript("OnClick", function(selfBtn)
        local pItem = box._parentItem
        if pItem then
            OpenRowMenu(selfBtn, pItem)
        end
    end)
    box.btnMore = btnMore

    local btnWatch = Theme:CreateButton(box, 24, 22, "", "default")
    btnWatch:SetPoint("RIGHT", btnMore, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnWatch, 24, 22, "Interface\\Icons\\INV_Misc_Spyglass_03", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        title = "+ " .. L["Watchlist"],
        desc = L["Track login alerts, zone updates, and status via safe /who."],
    })
    btnWatch:SetScript("OnClick", function()
        local pItem = box._parentItem
        if not (pItem and ns.Watchlist) then return end
        local isBNetAcc = (pItem.bnetAccountID ~= nil) and (pItem.hasCharacterName == false)
        if isBNetAcc and ns.Watchlist.AddBNetAccount then
            if ns.Watchlist.IsBNetAccountWatched and ns.Watchlist:IsBNetAccountWatched(pItem.bnetAccountID) then
                UI:OpenConfirmModal({
                    title = L["Remove from Watchlist"],
                    message = L["Are you sure you want to remove %s from your Watchlist?"]:format(pItem.bnetName or pItem.displayName or "?"),
                    confirmText = L["Remove"],
                    onConfirm = function()
                        if ns.Watchlist and ns.Watchlist.RemoveBNetAccount then
                            ns.Watchlist:RemoveBNetAccount(pItem.bnetAccountID)
                            UI:Refresh(false)
                        end
                    end,
                })
                return
            end
            ns.Watchlist:AddBNetAccount(pItem)
            UI:Refresh(false)
            return
        end
        local key = pItem.lookupKey or pItem.displayName
        if ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(key) then
            UI:OpenConfirmModal({
                title = L["Remove from Watchlist"],
                message = L["Are you sure you want to remove %s from your Watchlist?"]:format(pItem.displayName or key or "?"),
                confirmText = L["Remove"],
                onConfirm = function()
                    if ns.Watchlist then
                        ns.Watchlist:Remove(key)
                        UI:Refresh(false)
                    end
                end,
            })
            return
        end
        ns.Watchlist:Add(pItem.displayName or key)
        UI:Refresh(false)
    end)
    box.btnWatch = btnWatch

    local btnMeta = Theme:CreateButton(box, 24, 22, "", "default")
    btnMeta:SetPoint("RIGHT", btnWatch, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnMeta, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        color = { 1.0, 0.85, 0.35 },
        title = L["Folder / Note"],
        desc = L["Open Social Card, folders, alts, and friend notes."],
    })
    btnMeta:SetScript("OnClick", function()
        local pItem = box._parentItem
        if pItem and ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
            local safeMetaKey = (pItem.hasCharacterName ~= false and not pItem.isSessionBNet) and (pItem.lookupKey or pItem.displayName) or nil
            ns.SocialPanels:OpenSocialMetaModal(pItem.displayName or pItem.bnetName, safeMetaKey, pItem)
        end
    end)
    box.btnMeta = btnMeta

    local btnHist = Theme:CreateButton(box, 24, 22, "", "default")
    btnHist:SetPoint("RIGHT", btnMeta, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnHist, 24, 22, "Interface\\Icons\\INV_Misc_PocketWatch_01", {
        size = 15,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        color = { 0.45, 0.80, 1.0 },
        title = L["Shared History & Trades"],
        desc = L["Open your timeline of dungeons, trades, and duels with this player."],
    })
    btnHist:SetScript("OnClick", function()
        local pItem = box._parentItem
        if pItem and ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
            local key = (pItem.hasCharacterName ~= false and not pItem.isSessionBNet) and (pItem.lookupKey or pItem.displayName) or nil
            ns.SocialMemoryUI:Open({ playerKey = key, displayName = pItem.displayName or pItem.bnetName })
        end
    end)
    box.btnHist = btnHist

    local btnBell = Theme:CreateButton(box, 24, 22, "", "default")
    btnBell:SetPoint("RIGHT", btnHist, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnBell, 24, 22, BELL_ON_TEX, {
        size = 15,
        title = L["Alerts"],
    })
    btnBell:SetScript("OnClick", function()
        local pItem = box._parentItem
        if pItem then
            ToggleRowNotifyBell("social", pItem)
        end
    end)
    box.btnBell = btnBell

    local btnAvoid = Theme:CreateButton(box, 24, 22, "", "default")
    btnAvoid:SetPoint("RIGHT", btnBell, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnAvoid, 24, 22, "Interface\\RAIDFRAME\\ReadyCheck-NotReady", {
        size = 15,
        toggle = true,
        activeColor = { 0.98, 0.28, 0.28 },
        title = L["Flag: Avoid"],
        desc = L["Click to flag this player as Avoid (opens a quick reason box at your cursor) or remove from Avoid List."],
    })
    btnAvoid:SetScript("OnClick", function()
        local pItem = box._parentItem
        local key = pItem and (pItem.lookupKey or pItem.displayName)
        if not key then return end
        if ns.SocialPanels and ns.SocialPanels.ConfirmToggleOrRemoveAvoid then
            ns.SocialPanels:ConfirmToggleOrRemoveAvoid(key, pItem.displayName or key, function()
                UI:Refresh(false)
            end)
        elseif ns.Store and ns.Store.SetSocialFlag then
            ns.Store:SetSocialFlag(key, "AVOID")
            UI:Refresh(false)
        end
    end)
    box.btnAvoid = btnAvoid

    local btnGood = Theme:CreateButton(box, 24, 22, "", "default")
    btnGood:SetPoint("RIGHT", btnAvoid, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnGood, 24, 22, "Interface\\RAIDFRAME\\ReadyCheck-Ready", {
        size = 15,
        toggle = true,
        activeColor = { 0.25, 0.92, 0.45 },
        title = L["Good Partner (+)"],
    })
    btnGood:SetScript("OnClick", function()
        local pItem = box._parentItem
        local key = pItem and (pItem.lookupKey or pItem.displayName)
        if key and ns.Store and ns.Store.SetSocialFlag then
            ns.Store:SetSocialFlag(key, "GOOD")
            UI:Refresh(false)
        end
    end)
    box.btnGood = btnGood

    local btnFav = Theme:CreateButton(box, 24, 22, "", "default")
    btnFav:SetPoint("RIGHT", btnGood, "LEFT", -4, 0)
    Theme:ConfigureIconButton(btnFav, 24, 22, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1", {
        size = 15,
        toggle = true,
        activeColor = { 0.98, 0.80, 0.20 },
        title = L["Favorite"],
    })
    btnFav:SetScript("OnClick", function()
        local pItem = box._parentItem
        local key = pItem and (pItem.lookupKey or pItem.displayName)
        if key and ns.Store and ns.Store.ToggleSocialFavorite then
            ns.Store:ToggleSocialFavorite(key)
            UI:Refresh(false)
        end
    end)
    box.btnFav = btnFav

    local srcText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    srcText:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 2, 5)
    srcText:SetPoint("RIGHT", btnFav, "LEFT", -6, 0)
    srcText:SetJustifyH("LEFT")
    srcText:SetWordWrap(false)
    box.srcText = srcText

    row.detailBox = box
    return box
end

function UI._RenderSocialDetailRow(row, item, palette)
    local pItem = item.parentItem
    local box = UI._EnsureSocialDetailBox(row)
    box._parentItem = pItem
    row._isExpandedSocial = false
    row._lastLeftAnchor = "__detail"
    row._lastRightReserve = nil
    row._lastHoverRightReserve = nil
    row._prevTextLeftX = nil

    if row.btnNotifyBell then row.btnNotifyBell:Hide() end
    if row.metaRight then row.metaRight:SetText(""); row.metaRight:Hide() end
    if row.classIcon then row.classIcon:Hide() end
    if row.dotBg then row.dotBg:Hide() end
    if row.dot then row.dot:Hide() end
    if row.nameText then row.nameText:SetText(""); row.nameText:Hide() end
    if row.subText then row.subText:SetText(""); row.subText:Hide() end
    if row.statusBar then
        row.statusBar:SetColorTexture(0.90, 0.74, 0.36, 0.90)
        row.statusBar:SetAlpha(1.0)
    end
    Theme:ApplyBackdrop(row, "surface", palette)

    if not pItem then
        box:Hide()
        return
    end

    local meta = (pItem.lookupKey and ns.Store)
        and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(pItem.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(pItem.lookupKey)))
        or nil
    local noteStr = (meta and meta.note and meta.note ~= "") and meta.note
        or pItem.friendNote or pItem.bnetNote or pItem.guildNote or pItem.note
    local secondaryNote = (noteStr and noteStr ~= "" and pItem.friendNote and pItem.friendNote ~= "" and pItem.friendNote ~= noteStr) and pItem.friendNote
        or (noteStr and noteStr ~= "" and pItem.guildNote and pItem.guildNote ~= "" and pItem.guildNote ~= noteStr and pItem.guildNote)
        or (noteStr and noteStr ~= "" and pItem.bnetNote and pItem.bnetNote ~= "" and pItem.bnetNote ~= noteStr and pItem.bnetNote)
        or nil
    if noteStr and noteStr ~= "" then
        local extraNote = secondaryNote and ("  |cff9da7b5·|r  |cffc4ccd8" .. secondaryNote .. "|r") or ""
        box.noteText:SetText("|cffffd24d" .. L["Note"] .. ":|r " .. noteStr .. extraNote)
    else
        box.noteText:SetText("|cff8b949e" .. L["No personal note."] .. "|r")
    end

    local srcParts = sublineTagsScratch
    wipe(srcParts)
    if pItem.bnetName and pItem.bnetName ~= "" then
        local bnDisp = (Compat and Compat.IsStreamerMode and Compat.IsStreamerMode())
            and Compat.MaskStreamerBNetName(pItem.bnetName)
            or pItem.bnetName
        srcParts[#srcParts + 1] = "|cff70b5f9" .. bnDisp .. "|r"
    elseif pItem.sources and pItem.sources.friend then
        srcParts[#srcParts + 1] = L["Friends"]
    end
    if pItem.guild and pItem.guild ~= "" then
        srcParts[#srcParts + 1] = "|cff4ee07a<" .. pItem.guild .. ">|r"
    end
    if meta and meta.mainName and meta.mainName ~= "" then
        srcParts[#srcParts + 1] = "|cffd2a8ff" .. L["Main"] .. ": " .. meta.mainName .. "|r"
    end
    local linkedAlts = pItem.lookupKey and ns.Store and ns.Store.GetLinkedAltsForCharacter and ns.Store:GetLinkedAltsForCharacter(pItem.lookupKey)
    if linkedAlts and #linkedAlts > 0 then
        srcParts[#srcParts + 1] = "|cff9da7b5" .. L["Alts"] .. ": " .. tostring(#linkedAlts) .. "|r"
    end
    box.srcText:SetText(table.concat(srcParts, " · "))

    local showBell, bellActive, bellTip = GetRowNotifyBellState("social", pItem)
    box.btnBell:SetShown(showBell == true)
    if showBell then
        Theme:ConfigureIconButton(box.btnBell, 24, 22, bellActive and BELL_ON_TEX or BELL_OFF_TEX, {
            size = 15,
            title = bellActive and L["Login Alerts Active"] or L["Login Alerts Muted"],
            desc = bellTip,
        })
        Theme:SetButtonActive(box.btnBell, bellActive == true, "default")
    end

    Theme:ConfigureIconButton(box.btnMeta, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        color = { 1.0, 0.85, 0.35 },
        title = L["Folder / Note"],
        desc = L["Open Social Card, folders, alts, and friend notes."],
    })

    local watchKey = pItem.lookupKey or pItem.displayName
    local isBNetAccOnly = (pItem.bnetAccountID ~= nil) and (pItem.hasCharacterName == false) and ns.Watchlist and ns.Watchlist.AddBNetAccount ~= nil
    local canWatch = isBNetAccOnly or (pItem.hasCharacterName ~= false and watchKey ~= nil and watchKey ~= "")
    local isWatched = false
    if canWatch and ns.Watchlist then
        if isBNetAccOnly and ns.Watchlist.IsBNetAccountWatched then
            isWatched = ns.Watchlist:IsBNetAccountWatched(pItem.bnetAccountID) == true
        elseif ns.Watchlist.IsWatched and watchKey then
            isWatched = ns.Watchlist:IsWatched(watchKey) == true
        end
    end
    box.btnWatch:SetShown(canWatch and ns.Watchlist ~= nil)
    if box.btnWatch:IsShown() then
        box.btnWatch:SetEnabled(true)
        Theme:ConfigureIconButton(
            box.btnWatch,
            24,
            22,
            isWatched and "Interface\\RAIDFRAME\\ReadyCheck-Ready" or "Interface\\Icons\\INV_Misc_Spyglass_03",
            {
                size = 16,
                texCoord = (not isWatched) and { 0.08, 0.92, 0.08, 0.92 } or nil,
                title = isWatched and L["Remove from Watchlist"] or ("+ " .. L["Watchlist"]),
                desc = isWatched and L["Click to remove from Watchlist."] or L["Track login alerts, zone updates, and status via safe /who."],
            }
        )
        Theme:SetButtonActive(box.btnWatch, isWatched == true, "default")
    end

    local canEditCharMeta = (pItem.hasCharacterName ~= false and not pItem.isSessionBNet)
        and (watchKey ~= nil and watchKey ~= "")
        and not (pItem.isSelf == true or pItem.isMe == true or (Compat.IsMe and Compat.IsMe(pItem.displayName, pItem.guid)))
    if box.btnAvoid then
        box.btnAvoid:SetShown(canEditCharMeta)
        if canEditCharMeta then
            local isA = (meta and meta.flag == "AVOID") == true
            Theme:SetIconToggle(box.btnAvoid, isA, { 0.98, 0.28, 0.28 })
        end
    end
    if box.btnGood then
        box.btnGood:SetShown(canEditCharMeta)
        if canEditCharMeta then
            local isG = (meta and meta.flag == "GOOD") == true
            Theme:SetIconToggle(box.btnGood, isG, { 0.25, 0.92, 0.45 })
        end
    end
    if box.btnFav then
        box.btnFav:SetShown(canEditCharMeta and pItem.samePool ~= false)
        if box.btnFav:IsShown() then
            local isF = (ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(watchKey)) == true
            Theme:SetIconToggle(box.btnFav, isF, { 0.98, 0.80, 0.20 })
        end
    end

    local isCompactDetail = (ns.db and ns.db.settings and ns.db.settings.compactListRows == true)
    box.btnMore:ClearAllPoints()
    if isCompactDetail then
        box.btnMore:SetPoint("RIGHT", box, "RIGHT", 0, 0)
    else
        box.btnMore:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 2)
    end
    local prevBtn = box.btnMore
    if box.btnWatch:IsShown() then
        box.btnWatch:ClearAllPoints()
        box.btnWatch:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
        prevBtn = box.btnWatch
    end
    box.btnMeta:ClearAllPoints()
    box.btnMeta:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
    prevBtn = box.btnMeta
    if box.btnHist then
        local rowW = (row.GetWidth and row:GetWidth()) or 0
        local showHist = canEditCharMeta and (pItem.samePool ~= false) and ns.SocialMemoryUI ~= nil and (rowW <= 0 or rowW >= 360)
        box.btnHist:SetShown(showHist)
        if showHist then
            box.btnHist:ClearAllPoints()
            box.btnHist:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
            prevBtn = box.btnHist
        end
    end
    if box.btnBell:IsShown() then
        box.btnBell:ClearAllPoints()
        box.btnBell:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
        prevBtn = box.btnBell
    end
    if box.btnAvoid and box.btnAvoid:IsShown() then
        box.btnAvoid:ClearAllPoints()
        box.btnAvoid:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
        prevBtn = box.btnAvoid
    end
    if box.btnGood and box.btnGood:IsShown() then
        box.btnGood:ClearAllPoints()
        box.btnGood:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
        prevBtn = box.btnGood
    end
    if box.btnFav and box.btnFav:IsShown() then
        box.btnFav:ClearAllPoints()
        box.btnFav:SetPoint("RIGHT", prevBtn, "LEFT", -4, 0)
        prevBtn = box.btnFav
    end
    box.srcText:ClearAllPoints()
    if isCompactDetail then
        box.noteText:Hide()
        local compactLine = table.concat(srcParts, " · ")
        if noteStr and noteStr ~= "" then
            local noteTag = "|cffffd24d" .. noteStr .. "|r"
            compactLine = (compactLine ~= "") and (noteTag .. " · " .. compactLine) or noteTag
        elseif compactLine == "" then
            compactLine = "|cff8b949e" .. L["No personal note."] .. "|r"
        end
        box.srcText:SetText(compactLine)
        box.srcText:SetPoint("LEFT", box, "LEFT", 2, 0)
        box.srcText:SetPoint("RIGHT", prevBtn, "LEFT", -6, 0)
    else
        box.noteText:Show()
        box.srcText:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 2, 5)
        box.srcText:SetPoint("RIGHT", prevBtn, "LEFT", -6, 0)
    end
    box:Show()
end

local function SyncRowActionStyle(row, btn, fullLabel, isIconMode, minWhispW, minInvW, btnPad, maxRowBtnW)
    if not btn then return end
    btn._scCompactIcon = isIconMode == true
    if isIconMode then
        btn._scAutoFit = false
        btn:SetSize(24, 22)
        Theme:SetButtonText(btn, "")
        if btn.ico then btn.ico:Show() end
    else
        if btn.ico then btn.ico:Hide() end
        Theme:SetButtonText(btn, fullLabel)
        Theme:AutoFitButton(btn, (btn == row.btnWhisper) and minWhispW or minInvW, btnPad, maxRowBtnW)
    end
end

local function ApplyWhisperButtonPreference(row, btn, isScConfirmed, isCompact, minWhispW, minInvW, btnPad, maxRowBtnW)
    if not btn then return end
    btn._hasSocialCentral = isScConfirmed == true
    if btn.ico then
        if isScConfirmed then
            btn.ico:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\icon.tga")
            btn.ico:SetTexCoord(0, 1, 0, 1)
        else
            btn.ico:SetTexture("Interface\\Icons\\INV_Letter_15")
            btn.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end
    Theme:StyleButton(btn, isScConfirmed and "primary" or "default")
    SyncRowActionStyle(row, btn, isScConfirmed and L["Chat"] or L["Whisper"], isCompact, minWhispW, minInvW, btnPad, maxRowBtnW)
end

local function UpdateListRow(row, item, idx, palette)
    row._item = item
    row._dataIdx = idx
    row.subText:SetTextColor(palette.textMuted[1], palette.textMuted[2], palette.textMuted[3])

    local tab = item._tab or activeTab

    row.btnRemove:Hide()
    row.btnInvite:Hide()
    row.btnWhisper:Hide()
    row.btnAction:Hide()
    if row.btnAction._scIconOpts ~= nil then
        Theme:ClearButtonIcon(row.btnAction)
    end

    row._hasHoverWhisper = false
    row._hasHoverInvite = false
    row._hasHoverBell = false
    row._alwaysShowWhisper = false
    row._alwaysShowInvite = false
    row._alwaysShowBell = false
    row._bellRestAlpha = 1.0
    row._hasMetaRight = false
    row._baseRightAnchor = nil
    row._activeRightTarget = nil
    row._isExpandedSocial = false
    if row._folderTint then
        row._folderTint:Hide()
    end
    if row._folderBottomRule then
        row._folderBottomRule:Hide()
    end
    if row.detailBox then
        row.detailBox:Hide()
    end
    if row.nameText then
        row.nameText:Show()
    end

    if item._isSocialDetailRow then
        return UI._RenderSocialDetailRow(row, item, palette)
    end

    if item._isSocialFolderHeader then
        if row.btnNotifyBell then row.btnNotifyBell:Hide() end
        row._lastCompactMode = nil
        if row.classIcon then
            row.classIcon:SetDesaturated(false)
            row.classIcon:SetAlpha(1.0)
            row.classIcon:Hide()
        end
        if row.dotBg then row.dotBg:Hide() end
        if row.dot then row.dot:Hide() end
        if not row._folderTint then
            local ft = row:CreateTexture(nil, "BACKGROUND", nil, 1)
            ft:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -2)
            ft:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -2, 2)
            row._folderTint = ft
        end
        if not row._folderBottomRule then
            local fr = row:CreateTexture(nil, "ARTWORK", nil, 1)
            fr:SetHeight(1)
            fr:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 14, 1)
            fr:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -12, 1)
            row._folderBottomRule = fr
        end
        local folderHex = "|cffffd24d"
        if item.folderKey == "__fav" then
            row._folderTint:SetColorTexture(0.95, 0.74, 0.22, 0.055)
            row._folderBottomRule:SetColorTexture(0.95, 0.74, 0.22, 0.30)
            if row.statusBar then row.statusBar:SetColorTexture(1.0, 0.78, 0.24, 0.95) end
        elseif item.folderKey == "__wow" or item.folderKey == "__online" then
            folderHex = "|cff4ce07a"
            row._folderTint:SetColorTexture(0.18, 0.78, 0.42, 0.05)
            row._folderBottomRule:SetColorTexture(0.28, 0.88, 0.48, 0.28)
            if row.statusBar then row.statusBar:SetColorTexture(0.28, 0.88, 0.48, 0.95) end
        elseif item.folderKey == "__bnet_app" then
            folderHex = "|cff58b8ff"
            row._folderTint:SetColorTexture(0.18, 0.56, 0.92, 0.05)
            row._folderBottomRule:SetColorTexture(0.32, 0.74, 0.98, 0.28)
            if row.statusBar then row.statusBar:SetColorTexture(0.32, 0.74, 0.98, 0.92) end
        elseif item.folderKey == "__guild" then
            folderHex = "|cff63e29a"
            row._folderTint:SetColorTexture(0.16, 0.68, 0.40, 0.045)
            row._folderBottomRule:SetColorTexture(0.25, 0.82, 0.45, 0.26)
            if row.statusBar then row.statusBar:SetColorTexture(0.25, 0.82, 0.45, 0.92) end
        elseif item.folderKey == "__offline" then
            folderHex = "|cff9da7b5"
            row._folderTint:SetColorTexture(0.32, 0.36, 0.44, 0.045)
            row._folderBottomRule:SetColorTexture(0.45, 0.50, 0.58, 0.24)
            if row.statusBar then row.statusBar:SetColorTexture(0.45, 0.50, 0.58, 0.70) end
        else
            folderHex = "|cffe8c474"
            row._folderTint:SetColorTexture(0.84, 0.66, 0.28, 0.045)
            row._folderBottomRule:SetColorTexture(0.92, 0.74, 0.36, 0.28)
            if row.statusBar then row.statusBar:SetColorTexture(0.92, 0.74, 0.36, 0.92) end
        end
        row._folderTint:Show()
        row._folderBottomRule:Show()
        if row.statusBar then
            row.statusBar:SetAlpha(1.0)
        end
        local cntStr
        if item.folderKey == "__wow" or item.folderKey == "__online" then
            cntStr = string.format("|cff4ce07a%d|r", item.totalCount or 0)
        elseif item.folderKey == "__bnet_app" then
            cntStr = string.format("|cff58b8ff%d|r", item.totalCount or 0)
        elseif item.folderKey == "__offline" then
            cntStr = string.format("|cff9da7b5%d|r", item.totalCount or 0)
        else
            local onC = item.onlineCount or 0
            local totC = item.totalCount or 0
            cntStr = string.format("%s%d|r |cff8b949e/ %d|r", (onC > 0) and "|cff4ce07a" or "|cff9da7b5", onC, totC)
        end
        if row.metaRight then
            row._hasMetaRight = true
            row.metaRight:SetWidth(0)
            row.metaRight:SetText(cntStr)
            row.metaRight:SetWidth(math.min(90, math.max(16, math.ceil((row.metaRight:GetStringWidth() or 0) + 4))))
            row.metaRight:ClearAllPoints()
            row.metaRight:SetPoint("RIGHT", row, "RIGHT", -12, 0)
            row.metaRight:Show()
        end
        if row._lastLeftAnchor ~= "__folder" then
            row._lastLeftAnchor = "__folder"
            row._lastBellShown = false
            row._lastClassIconShown = false
            row._lastRightReserve = nil
            row._lastHoverRightReserve = nil
            row._lastHoverBtnReserve = nil
            row._prevTextLeftX = nil
            row.nameText:ClearAllPoints()
            row.nameText:SetPoint("LEFT", row, "LEFT", 14, 0)
            row.nameText:SetPoint("RIGHT", row.metaRight or row, row.metaRight and "LEFT" or "RIGHT", -10, 0)
            row.subText:ClearAllPoints()
            row.subText:SetPoint("BOTTOMLEFT", 14, 4)
            row.subText:SetPoint("RIGHT", row, "RIGHT", -12, 0)
        end
        local arrow = item.isCollapsed and "|cffffd24d+|r  " or "|cff8b949e-|r  "
        row.nameText:SetAlpha(1.0)
        row.nameText:SetText(arrow .. folderHex .. (item.folderLabel or "") .. "|r")
        row.subText:SetAlpha(1.0)
        row.subText:SetText("")
        row.subText:Hide()
        return
    end

    local isCompactRows = (ns.db and ns.db.settings and ns.db.settings.compactListRows == true)
    local metaRightText = ""
    local persistentActionBtn = nil

    if row.SetClipsChildren then
        row:SetClipsChildren(true)
    end
    local rowW = row:GetWidth() or (frame and frame:GetWidth()) or 760
    local compactRow = rowW > 0 and rowW < 520

    if row.dot then row.dot:Show() end
    local effClass = (tab == "watchlist" and item.activeAltClass) or item.classFile
    local effLevel = (tab == "watchlist" and item.activeAltLevel) or item.level
    local hex = effClass and Compat.ClassHex(effClass) or ((palette.key == "blizzard" and item.status ~= "offline") and "|cffffd100" or Compat.ClassHex(nil))
    local levelStr = effLevel and effLevel > 0 and (" |cff9da7b5" .. L["Lv %d"]:format(effLevel) .. "|r") or ""

    local rawShowBell, bellActive, _, bellNotable = GetRowNotifyBellState(tab, item)
    local isManageSoc = (tab == "social" and (socialFilter == "avoid" or socialFilter == "blocked"))
    local bellAtRest = false
    local bellOnHover = false
    if rawShowBell and not isManageSoc then
        if tab == "watchlist" then
            bellAtRest = true
            bellOnHover = true
            row._bellRestAlpha = bellActive and 0.74 or 1.0
        elseif tab == "social" and not compactRow then
            bellAtRest = (bellNotable == true)
            bellOnHover = true
            row._bellRestAlpha = bellActive and 0.78 or 1.0
        end
    end
    row._alwaysShowBell = bellAtRest
    row._hasHoverBell = bellOnHover and (not bellAtRest)
    if (bellAtRest or bellOnHover) and row.btnNotifyBell then
        row.btnNotifyBell.tex:SetTexture(bellActive and BELL_ON_TEX or BELL_OFF_TEX)
        row.btnNotifyBell:ClearAllPoints()
        row.btnNotifyBell:SetPoint("RIGHT", row, "RIGHT", compactRow and -5 or -8, 0)
        row.btnNotifyBell:SetAlpha(row._bellRestAlpha or 1.0)
        row.btnNotifyBell:SetShown(bellAtRest)
    elseif row.btnNotifyBell then
        row.btnNotifyBell:Hide()
    end

    local isRowOffline = (tab == "watchlist" and item.status == "offline") or (tab == "social" and item.online ~= true)
    local classCoords = effClass and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[effClass]
    local showClassIcon = classCoords ~= nil
    local showBNetAvatar = (not showClassIcon)
        and (tab == "social" or (tab == "watchlist" and (item.isSessionBNet or item.bnetAccountID ~= nil)))
        and ((item.sources and item.sources.bnet == true) or item.isSessionBNet == true or item.bnetAccountID ~= nil)
    local showAnyAvatar = showClassIcon or showBNetAvatar
    local isSocialAvatar = (tab == "social" or tab == "watchlist" or tab == "nearby") and (not isCompactRows) and showAnyAvatar
    local leftGeomSig = (isSocialAvatar and "A:" or "S:") .. (showAnyAvatar and "C" or "N")
    local geomChanged = (row._scLeftGeomSig ~= leftGeomSig)
    if geomChanged then
        row._scLeftGeomSig = leftGeomSig
    end
    if row.classIcon then
        if showClassIcon then
            if row._scAvatarMode ~= "class" then
                row._scAvatarMode = "class"
                row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            end
            row.classIcon:SetTexCoord(classCoords[1] + 0.025, classCoords[2] - 0.025, classCoords[3] + 0.025, classCoords[4] - 0.025)
            row.classIcon:SetDesaturated(isRowOffline)
            row.classIcon:SetAlpha(isRowOffline and 0.48 or 1.0)
            if geomChanged then
                row.classIcon:SetSize(isSocialAvatar and 24 or 20, isSocialAvatar and 24 or 20)
                row.classIcon:ClearAllPoints()
                row.classIcon:SetPoint("LEFT", row, "LEFT", isSocialAvatar and 10 or 23, 0)
            end
            row.classIcon:Show()
        elseif showBNetAvatar then
            if row._scAvatarMode ~= "bnet" then
                row._scAvatarMode = "bnet"
                row.classIcon:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-BattleNet")
            end
            row.classIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.classIcon:SetDesaturated(isRowOffline)
            row.classIcon:SetAlpha(isRowOffline and 0.48 or 0.96)
            if geomChanged then
                row.classIcon:SetSize(isSocialAvatar and 24 or 20, isSocialAvatar and 24 or 20)
                row.classIcon:ClearAllPoints()
                row.classIcon:SetPoint("LEFT", row, "LEFT", isSocialAvatar and 10 or 23, 0)
            end
            row.classIcon:Show()
        else
            if geomChanged then
                row.classIcon:SetSize(20, 20)
            end
            row.classIcon:SetDesaturated(false)
            row.classIcon:SetAlpha(1.0)
            row.classIcon:Hide()
        end
    end
    if row.dot and geomChanged then
        row.dot:ClearAllPoints()
        if isSocialAvatar and row.classIcon then
            row.dot:SetDrawLayer("OVERLAY", 3)
            row.dot:SetSize(9, 9)
            row.dot:SetPoint("LEFT", row, "LEFT", 27, -9)
            if row.dotBg then
                row.dotBg:ClearAllPoints()
                row.dotBg:SetPoint("CENTER", row.dot, "CENTER", 0, 0)
                row.dotBg:Show()
            end
        else
            row.dot:SetDrawLayer("ARTWORK", 2)
            row.dot:SetSize(8, 8)
            row.dot:SetPoint("LEFT", row, "LEFT", 9, 0)
            if row.dotBg then
                row.dotBg:Hide()
            end
        end
    end
    row.nameText:SetAlpha(isRowOffline and 0.66 or 1.0)
    row.subText:SetAlpha(isRowOffline and 0.60 or 0.94)
    local btnPad = compactRow and 12 or 20
    local btnGap = compactRow and -4 or -6
    local minInvW = compactRow and 24 or 72
    local minWhispW = compactRow and 24 or 80
    local minActW = compactRow and 56 or 72
    local minWatchAddW = compactRow and 74 or 90
    local maxRowBtnW = compactRow and 106 or 155

    local hasRowBellRight = (bellAtRest or bellOnHover) and (row.btnNotifyBell ~= nil)
    local rowRightRef = hasRowBellRight and row.btnNotifyBell or row
    local rowRightRel = hasRowBellRight and "LEFT" or "RIGHT"
    local rowRightGap = hasRowBellRight and -5 or (compactRow and -5 or -8)

    local leftMostAnchor
    local itemKey = item.lookupKey or item.id
    local scBadge = (itemKey and ns.Chat and ((ns.Chat.GetLookupKeyAddonBadge and ns.Chat:GetLookupKeyAddonBadge(itemKey)) or (ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(itemKey) and (" " .. (Compat.AddonIconMarkup and Compat.AddonIconMarkup(true, 13) or "|cff3fb950[SC]|r"))))) or ""
    local chatModAllowed = (Compat.IsModuleEnabled and Compat.IsModuleEnabled("chat"))
        or ((not embeddedState.active) and Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
    local scConfirmed = chatModAllowed and (itemKey or item.bnetAccountID) and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(itemKey or item.displayName, item.bnetAccountID)
    if tab == "watchlist" then
        Theme:ApplyStatusColor(row.dot, item.status or "unknown")
        if row.statusBar then
            Theme:ApplyStatusColor(row.statusBar, item.status or "unknown")
            row.statusBar:SetAlpha((item.status == "online") and 0.90 or ((item.status == "unknown") and 0.45 or 0.25))
        end
        local activeWlKey = item.activeAltLookup or item.id
        local activeWlName = item.activeAltName or item.displayName
        local bnetInfo = (activeWlKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(activeWlKey) or nil
        if (not bnetInfo) and item.id and ns.Social and ns.Social.GetBNetLinkInfo then
            bnetInfo = ns.Social:GetBNetLinkInfo(item.id)
        end
        local bnetBadge = (item.isSessionBNet or (bnetInfo and bnetInfo.isBNet)) and (" " .. (Compat.BNetIconMarkup and Compat.BNetIconMarkup(14) or "|cff00b4ff[BNet]|r")) or ""
        local altsBadge = (item.watchAllAlts == true) and (" |cff70b5f9[" .. (compactRow and "Alts" or L["All Alts"]) .. "]|r") or ""
        local isFav = (item.favorite == true) or (itemKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(itemKey) == true)
        local star = isFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(13) or "|cffffd24d* |r") or ""
        local grp = (type(item.group) == "string" and item.group ~= "") and (" |cff8ab4f8[" .. item.group .. "]|r") or ""
        local friendBadge = (item.isNativeFriendSync == true) and (" |cff58b8ff[" .. L["Friend"] .. "]|r") or ""
        local hasAmbig = (not item.isSessionBNet) and type(item.ambiguousChoices) == "table" and #item.ambiguousChoices > 1
        local hasObsCand = (not item.isSessionBNet) and (not hasAmbig) and (not item.surname or item.surname == "") and type(item.observedCandidate) == "string" and item.observedCandidate ~= ""
        local warn = hasAmbig and (" |cffff9b3d[?" .. tostring(#item.ambiguousChoices) .. "]|r")
            or (item.truncatedWarning and " |cffff9b3d[!50+]|r" or "")
        local fac = (bnetInfo and bnetInfo.faction)
            or (not item.isSessionBNet and Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(activeWlName or item.displayName, item.guid, item.bnetAccountID))
            or (not item.isSessionBNet and ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(activeWlName or item.displayName, item.guid, item.bnetAccountID))
        local facIco = (Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
        local wMeta = (itemKey and not item.isSessionBNet and ns.Store) and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(itemKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(itemKey))) or nil
        local wNick = (wMeta and wMeta.nickname and wMeta.nickname ~= "") and (" |cffffd24d(" .. wMeta.nickname .. ")|r") or ""
        local watchSub = FormatWatchlistSubline(item)
        local compactSuffix = (isCompactRows and watchSub ~= "") and (" |cff9da7b5· " .. watchSub .. "|r") or ""
        local shownWlName = activeWlName or ""
        if item.isSessionBNet and Compat and Compat.IsStreamerMode and Compat.IsStreamerMode() and Compat.MaskStreamerBNetName then
            shownWlName = Compat.MaskStreamerBNetName(shownWlName)
        end
        local altTitleSuffix = (item.activeAltName and item.displayName and item.activeAltName ~= item.displayName) and (" |cff9da7b5(" .. item.displayName .. ")|r") or ""
        row.nameText:SetText(star .. facIco .. hex .. shownWlName .. "|r" .. altTitleSuffix .. wNick .. levelStr .. compactSuffix)
        row.subText:SetText(watchSub)
        metaRightText = grp .. friendBadge .. scBadge .. altsBadge .. bnetBadge .. warn

        row.btnRemove:Hide()
        row.btnAction:Hide()
        if item.status == "online" then
            local dirRow = (activeWlKey and ns.Store and ns.Store.socialDirectoryByLookup) and ns.Store.socialDirectoryByLookup[activeWlKey] or nil
            local isSelfWatch = (not item.isSessionBNet) and (Compat.IsMe and Compat.IsMe(activeWlName, item.guid)) == true
            local inGroupWatch = (not item.isSessionBNet) and (Compat.IsInMyGroup and Compat.IsInMyGroup(activeWlName, item.guid)) == true
            local canInviteWatch = (not item.isSessionBNet) and (not isSelfWatch) and (not inGroupWatch) and not ((dirRow and dirRow.sameFaction == false) or (bnetInfo and bnetInfo.sameFaction == false))
            ApplyWhisperButtonPreference(row, row.btnWhisper, scConfirmed, true, minWhispW, minInvW, btnPad, maxRowBtnW)
            row._hasHoverWhisper = true
            row.btnWhisper:ClearAllPoints()
            if canInviteWatch then
                SyncRowActionStyle(row, row.btnInvite, L["Invite"], true, minWhispW, minInvW, btnPad, maxRowBtnW)
                row._hasHoverInvite = true
                row.btnInvite:ClearAllPoints()
                row.btnInvite:SetPoint("RIGHT", rowRightRef, rowRightRel, rowRightGap, 0)
                row.btnWhisper:SetPoint("RIGHT", row.btnInvite, "LEFT", btnGap, 0)
            else
                row.btnInvite:Hide()
                row.btnWhisper:SetPoint("RIGHT", rowRightRef, rowRightRel, rowRightGap, 0)
            end
        else
            row.btnInvite:Hide()
            row.btnWhisper:Hide()
        end
        if hasAmbig or hasObsCand then
            row._actionVariant = "primary"
            if row.btnAction._scVariant ~= "primary" or row.btnAction._scThemeKey ~= palette.key then
                Theme:StyleButton(row.btnAction, "primary")
            end
            Theme:SetButtonText(row.btnAction, L["Choose"])
            Theme:SetButtonActive(row.btnAction, false, "primary")
            row.btnAction:SetEnabled(true)
            Theme:AutoFitButton(row.btnAction, compactRow and 62 or 76, btnPad, maxRowBtnW)
            row.btnAction:ClearAllPoints()
            row.btnAction:SetPoint("RIGHT", rowRightRef, rowRightRel, rowRightGap, 0)
            row.btnAction:Show()
            row._hasHoverWhisper = false
            row._hasHoverInvite = false
            persistentActionBtn = row.btnAction
        elseif not item.isSessionBNet and (item.status == "unknown" or item.status == "offline") then
            local wlId = item.id
            local isGuildTrackedOff = (item.status == "offline")
                and wlId and ns.Store and ns.Store.guildOfflineByLookup and ns.Store.guildOfflineByLookup[wlId] == true
            local wlDirRow = (item.status == "offline")
                and wlId and ns.Store and ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[wlId] or nil
            local isFriendTrackedOff = (item.isNativeFriendSync == true) or (wlDirRow ~= nil and wlDirRow.sources ~= nil and wlDirRow.sources.friend == true and wlDirRow.friendOnline ~= true)
            local isGroupTrackedOff = (item.status == "offline")
                and Compat.GetMyGroupMemberConnection and Compat.GetMyGroupMemberConnection(item.displayName, item.guid) == false
            local isAutoTrackedOffline = isGuildTrackedOff or isFriendTrackedOff or isGroupTrackedOff
            if not isAutoTrackedOffline then
                row._actionVariant = "default"
                if row.btnAction._scVariant ~= "default" or row.btnAction._scThemeKey ~= palette.key then
                    Theme:StyleButton(row.btnAction, "default")
                end
                row.btnAction:SetEnabled(true)
                Theme:SetButtonActive(row.btnAction, false, "default")
                Theme:ConfigureIconButton(row.btnAction, 24, 22, "Interface\\Buttons\\UI-RefreshButton", {
                    size = 17,
                    texCoord = { 0.08, 0.92, 0.08, 0.92 },
                    title = L["Check"],
                    desc = L["Track login alerts, zone updates, and status via safe /who."],
                })
                row.btnAction:ClearAllPoints()
                row.btnAction:SetPoint("RIGHT", rowRightRef, rowRightRel, rowRightGap, 0)
                row.btnAction:Show()
                persistentActionBtn = row.btnAction
            end
        end
        leftMostAnchor = persistentActionBtn

    elseif tab == "social" then
        local dotState = "online"
        if not item.online then
            dotState = "offline"
        elseif item.dnd then
            dotState = "busy"
        elseif item.afk then
            dotState = "away"
        elseif item.bnetState == "bnet_app" or item.bnetState == "wow_other" then
            dotState = "app"
        end
        Theme:ApplyStatusColor(row.dot, dotState)
        if row.statusBar then
            Theme:ApplyStatusColor(row.statusBar, dotState)
            row.statusBar:SetAlpha(item.online and 0.90 or 0.22)
        end

        local meta = (item.lookupKey and ns.Store)
            and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(item.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(item.lookupKey)))
            or nil
        local isFav = (item.lookupKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(item.lookupKey)) == true
        local star = isFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(13) or "|cffffd24d* |r") or ""
        local acctIgn = (item.isAccountIgnored and {
            reason = item.ignoreReason,
            note = item.ignoreNote,
            expiresAt = item.ignoreExpiresAt,
            hideChat = item.ignoreHideChat,
        }) or (item.lookupKey and ns.Store and ns.Store.GetAccountIgnore and ns.Store:GetAccountIgnore(item.lookupKey)) or nil
        local flagBadge = ""
        if acctIgn then
            flagBadge = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("BLOCK", 13) or ("|cffff4d4d[" .. L["Blocked"] .. "]|r"))
        elseif meta and meta.flag == "GOOD" then
            flagBadge = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("GOOD", 13) or "|cff3fb950[+]|r")
        elseif meta and meta.flag == "AVOID" then
            flagBadge = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("AVOID", 13) or "|cffff4d4d[!]|r")
        end

        local flags = ""
        if item.online then
            if (not showBNetAvatar) and (item.bnetState == "bnet_app" or item.bnetState == "wow_other") then
                flags = flags .. " " .. (Compat.BNetIconMarkup and Compat.BNetIconMarkup(13) or ("|cff70b5f9[" .. (item.clientProgram or "BNet") .. "]|r"))
            elseif (not showBNetAvatar) and item.sources and item.sources.bnet == true then
                flags = flags .. " " .. (Compat.BNetIconMarkup and Compat.BNetIconMarkup(13) or "|cff00b4ff[BNet]|r")
            end
            if item.afk then flags = flags .. " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("AFK", 13) or "|cffffd24d[AFK]|r") end
            if item.dnd then flags = flags .. " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("DND", 13) or "|cffff6b6b[DND]|r") end
        end

        local fac = item.faction
            or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(item.lookupKey or item.displayName, item.guid, item.bnetAccountID))
            or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(item.lookupKey or item.displayName, item.guid, item.bnetAccountID))
        local facIco = (Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
        local nameColor = item.online and hex or "|cff8b949e"
        local displayTitle = item.displayName or item.bnetName or ""
        local shownSocialTitle = displayTitle
        if Compat and Compat.IsStreamerMode and Compat.IsStreamerMode()
            and (item.hasCharacterName == false or displayTitle == item.bnetName or displayTitle:find("#", 1, true))
            and Compat.MaskStreamerBNetName
        then
            shownSocialTitle = Compat.MaskStreamerBNetName(displayTitle)
        end
        local sNick = (meta and meta.nickname and meta.nickname ~= "") and (" |cffffd24d(" .. meta.nickname .. ")|r") or ""
        local socialSub
        if item.isAccountIgnored and acctIgn then
            local bInfo = (item.lookupKey and ns.Store and ns.Store.GetBlockDetails)
                and ns.Store:GetBlockDetails(item.lookupKey, L, displayTitle)
                or nil
            local rTxt = (bInfo and bInfo.reasonAndNote and bInfo.reasonAndNote ~= "") and bInfo.reasonAndNote
                or ((ns.Store and ns.Store.FormatIgnoreReason) and ns.Store:FormatIgnoreReason(acctIgn.reason, L))
                or ""
            local dTxt = (bInfo and bInfo.shortDateText and bInfo.shortDateText ~= "") and (" · " .. bInfo.shortDateText) or ""
            local remStr = (ns.Store and ns.Store.FormatIgnoreRemaining) and ns.Store:FormatIgnoreRemaining(acctIgn.expiresAt, L) or L["Permanent"]
            local chatTag = (acctIgn.hideChat ~= false) and L["Chat hidden"] or L["Chat visible"]
            socialSub = rTxt .. dTxt .. " · " .. remStr .. " · " .. chatTag
        elseif socialFilter == "avoid" and meta and meta.flag == "AVOID" then
            local bInfo = (item.lookupKey and ns.Store and ns.Store.GetBlockDetails)
                and ns.Store:GetBlockDetails(item.lookupKey, L, displayTitle)
                or nil
            local baseSub = FormatSocialSubline(item)
            local noteStr = (bInfo and bInfo.reasonAndNote and bInfo.reasonAndNote ~= "") and bInfo.reasonAndNote
                or ((meta.note and meta.note ~= "") and meta.note or L["Flag: Avoid"])
            local dTxt = (bInfo and bInfo.shortDateText and bInfo.shortDateText ~= "") and (" · " .. bInfo.shortDateText) or ""
            local notePart = "|cffff9b42" .. noteStr .. "|r" .. dTxt
            socialSub = (baseSub ~= "") and (notePart .. " · " .. baseSub) or notePart
        elseif meta and meta.flag == "AVOID" and meta.note and meta.note ~= "" then
            local baseSub = FormatSocialSubline(item)
            local shortNote = (Compat and Compat.TruncateUtf8 and #meta.note > 64)
                and (Compat.TruncateUtf8(meta.note, 61) .. "...")
                or meta.note
            local notePart = "|cffff9b42" .. L["Reason:"] .. " " .. shortNote .. "|r"
            socialSub = (baseSub ~= "") and (notePart .. " · " .. baseSub) or notePart
        else
            socialSub = FormatSocialSubline(item)
        end
        local eKey = UI._GetSocialItemExpandKey(item)
        local isExpandedSoc = (UI._expandedSocialKey and eKey and UI._expandedSocialKey == eKey) and true or false
        local compactSuffix = (isCompactRows and socialSub ~= "") and (" |cff9da7b5· " .. socialSub .. "|r") or ""
        row.nameText:SetText(star .. facIco .. nameColor .. shownSocialTitle .. "|r" .. sNick .. levelStr .. compactSuffix)
        row.subText:SetText(socialSub)
        metaRightText = flagBadge .. flags .. scBadge

        if isExpandedSoc then
            row._isExpandedSocial = true
            Theme:ApplyBackdrop(row, "surface", palette)
            if row.statusBar then
                row.statusBar:SetColorTexture(0.90, 0.74, 0.36, 0.95)
                row.statusBar:SetAlpha(1.0)
            end
        end

        row.btnAction:Hide()
        row.btnRemove:Hide()
        local isManageBlockView = (socialFilter == "avoid" or socialFilter == "blocked")
        if isManageBlockView then
            row.btnWhisper:Hide()
            row.btnInvite:Hide()
            if row.btnRemove._scThemeKey ~= palette.key then
                Theme:StyleButton(row.btnRemove, "danger")
            end
            row.btnRemove:SetSize(24, 22)
            row.btnRemove:ClearAllPoints()
            row.btnRemove:SetPoint("RIGHT", compactRow and -5 or -8, 0)
            row.btnRemove:Show()

            row._actionVariant = "default"
            if row.btnAction._scVariant ~= "default" or row.btnAction._scThemeKey ~= palette.key then
                Theme:StyleButton(row.btnAction, "default")
            end
            row.btnAction:SetEnabled(true)
            Theme:SetButtonActive(row.btnAction, false, "default")
            if compactRow then
                Theme:ConfigureIconButton(row.btnAction, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
                    size = 15,
                    texCoord = { 0.08, 0.92, 0.08, 0.92 },
                    title = (socialFilter == "blocked") and L["Edit Account Ignore..."] or L["Edit Note"],
                })
            else
                Theme:SetButtonText(row.btnAction, L["Edit"])
                Theme:AutoFitButton(row.btnAction, 52, 12, 82)
            end
            row.btnAction:ClearAllPoints()
            row.btnAction:SetPoint("RIGHT", row.btnRemove, "LEFT", -4, 0)
            row.btnAction:Show()
            persistentActionBtn = row.btnAction
        else
            local dirRow = (item.lookupKey and ns.Store and ns.Store.socialDirectoryByLookup) and ns.Store.socialDirectoryByLookup[item.lookupKey] or nil
            local bnetInfo = (item.lookupKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(item.lookupKey) or nil
            local isCrossFacSoc = (item.sameFaction == false) or (dirRow and dirRow.sameFaction == false) or (bnetInfo and bnetInfo.sameFaction == false)
            local isSelfSoc = (item.isSelf == true) or (item.isMe == true) or (Compat.IsMe and Compat.IsMe(displayTitle, item.guid)) == true
            local inGroupSoc = (Compat.IsInMyGroup and Compat.IsInMyGroup(displayTitle, item.guid)) == true
            local canInviteNow = item.online == true
                and (not isSelfSoc)
                and (not inGroupSoc)
                and item.hasCharacterName ~= false
                and item.samePool ~= false
                and (not isCrossFacSoc)
                and (not item.bnetState or item.bnetState == "wow_forever" or (item.sources and (item.sources.friend or item.sources.guild)))
            local canWhisperNow = item.online == true and (not isSelfSoc)

            if canInviteNow then
                SyncRowActionStyle(row, row.btnInvite, L["Invite"], true, minWhispW, minInvW, btnPad, maxRowBtnW)
                ApplyWhisperButtonPreference(row, row.btnWhisper, scConfirmed, true, minWhispW, minInvW, btnPad, maxRowBtnW)
                row.btnInvite:ClearAllPoints()
                row.btnInvite:SetPoint("RIGHT", rowRightRef, rowRightRel, rowRightGap, 0)
                row.btnWhisper:ClearAllPoints()
                row.btnWhisper:SetPoint("RIGHT", row.btnInvite, "LEFT", -4, 0)
                row._hasHoverInvite = true
                row._hasHoverWhisper = true
                row.btnInvite:Hide()
                row.btnWhisper:Hide()
            elseif canWhisperNow then
                ApplyWhisperButtonPreference(row, row.btnWhisper, scConfirmed, true, minWhispW, minInvW, btnPad, maxRowBtnW)
                row.btnWhisper:ClearAllPoints()
                row.btnWhisper:SetPoint("RIGHT", rowRightRef, rowRightRel, rowRightGap, 0)
                row._hasHoverWhisper = true
                row.btnWhisper:Hide()
            end
        end
        leftMostAnchor = persistentActionBtn

    elseif tab == "nearby" then
        Theme:ApplyStatusColor(row.dot, "nearby")
        if row.statusBar then
            Theme:ApplyStatusColor(row.statusBar, "nearby")
            row.statusBar:SetAlpha(0.90)
        end
        local isFav = (itemKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(itemKey)) == true
        local star = isFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(13) or "") or ""
        local fac = item.faction
            or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(item.lookupKey or item.displayName, item.guid))
            or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(item.lookupKey or item.displayName, item.guid))
        local facIco = (Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
        local srcLower = type(item.source) == "string" and item.source:lower() or ""
        local srcIconKind = (srcLower == "group" or srcLower == "party" or srcLower == "raid") and "GROUP"
            or ((srcLower == "chat" or srcLower == "whisper" or srcLower == "guild") and "CHAT"
            or (srcLower == "target" and "GOOD" or "WATCH"))
        local srcTag = item.source and (" " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup(srcIconKind, 13) or ("|cff6ec1e4[" .. item.source .. "]|r"))) or ""
        local srcLabelShort = ""
        if not compactRow and item.source and item.source ~= "" then
            srcLabelShort = " |cff7cc4ff" .. tostring(item.source) .. "|r"
        end
        local nearMeta = (itemKey and ns.Store)
            and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(itemKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(itemKey)))
            or nil
        local nearFlag = ""
        if nearMeta and nearMeta.flag == "GOOD" then
            nearFlag = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("GOOD", 13) or "|cff3fb950[+]|r")
        elseif nearMeta and nearMeta.flag == "AVOID" then
            nearFlag = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("AVOID", 13) or "|cffff4d4d[!]|r")
        end
        local subParts = {}
        if item.guild and item.guild ~= "" then table.insert(subParts, "<" .. item.guild .. ">") end
        if item.area and item.area ~= "" then table.insert(subParts, item.area) end
        table.insert(subParts, L["Recent"] .. ": " .. Compat.FormatRelativeTime(item.lastSeen, L))
        local nearSub = table.concat(subParts, "  ·  ")
        local compactSuffix = (isCompactRows and nearSub ~= "") and ("  |cff9da7b5·  " .. nearSub .. "|r") or ""
        row.nameText:SetText(star .. facIco .. hex .. (item.displayName or "") .. "|r" .. levelStr .. compactSuffix)
        row.subText:SetText(nearSub)
        metaRightText = nearFlag .. srcTag .. srcLabelShort .. scBadge

        local isWatched = ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(item.lookupKey or item.displayName)
        row.btnAction:Show()
        row.btnAction:ClearAllPoints()
        row.btnAction:SetPoint("RIGHT", compactRow and -5 or -8, 0)
        row._actionVariant = "default"
        Theme:StyleButton(row.btnAction, "default")
        row.btnAction:SetEnabled(true)
        Theme:SetButtonActive(row.btnAction, isWatched == true, "default")
        Theme:ConfigureIconButton(
            row.btnAction,
            24,
            22,
            isWatched and "Interface\\RAIDFRAME\\ReadyCheck-Ready" or "Interface\\Icons\\INV_Misc_Spyglass_03",
            {
                size = 15,
                title = isWatched and L["Remove from Watchlist"] or ("+ " .. L["Watchlist"]),
                desc = isWatched and L["Click to remove from Watchlist."] or L["Track login alerts, zone updates, and status via safe /who."],
            }
        )
        local isSelfNearby = (Compat.IsMe and Compat.IsMe(item.displayName, item.guid)) == true
        if not isSelfNearby then
            ApplyWhisperButtonPreference(row, row.btnWhisper, scConfirmed, true, minWhispW, minInvW, btnPad, maxRowBtnW)
            row._hasHoverWhisper = true
            row.btnWhisper:ClearAllPoints()
            row.btnWhisper:SetPoint("RIGHT", row.btnAction, "LEFT", -4, 0)
            local inGroupNearby = (Compat.IsInMyGroup and Compat.IsInMyGroup(item.displayName, item.guid)) == true
            local dirNear = (itemKey and ns.Store and ns.Store.socialDirectoryByLookup) and ns.Store.socialDirectoryByLookup[itemKey] or nil
            local sameFacNear = not ((item.sameFaction == false) or (dirNear and dirNear.sameFaction == false))
            if (not inGroupNearby) and sameFacNear then
                SyncRowActionStyle(row, row.btnInvite, L["Invite"], true, minWhispW, minInvW, btnPad, maxRowBtnW)
                row._hasHoverInvite = true
                row.btnInvite:ClearAllPoints()
                row.btnInvite:SetPoint("RIGHT", row.btnWhisper, "LEFT", -4, 0)
            end
        end
        persistentActionBtn = row.btnAction
        leftMostAnchor = row.btnAction

    elseif tab == "alts" then
        local curKey = (Store and Store.GetCurrentAltKey and Store:GetCurrentAltKey()) or Compat.CharacterKey()
        local isCurrent = (item.key == curKey)
        Theme:ApplyStatusColor(row.dot, isCurrent and "online" or (item.deleted and "busy" or "offline"))
        if row.statusBar then
            Theme:ApplyStatusColor(row.statusBar, isCurrent and "online" or (item.deleted and "busy" or "offline"))
            row.statusBar:SetAlpha(isCurrent and 0.92 or (item.deleted and 0.72 or 0.28))
        end
        local fac = item.faction or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(item.fullName or item.name or item.key))
        local facIco = (Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
        local shownName = item.fullName or item.name or ""
        local delBadge = (item.deleted == true) and (" |cfff54747[" .. L["Deleted"] .. "]|r") or ""
        local roleBadge = isCurrent and (" " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("GOOD", 13) or ("|cff63e29a[" .. L["Current Character"] .. "]|r"))) or ""
        local parts = {}
        if item.deleted then table.insert(parts, "|cfff54747" .. L["No longer exists on account"] .. "|r") end
        if item.zone and item.zone ~= "" then table.insert(parts, item.zone) end
        if item.guild and item.guild ~= "" then table.insert(parts, "<" .. item.guild .. ">") end
        table.insert(parts, Compat.FormatMoney(item.money))
        if item.itemLevel and item.itemLevel > 0 then
            table.insert(parts, "iLvl " .. item.itemLevel)
        end
        if (not item.deleted) and (tonumber(item.level) or 0) < 60 and item.rested and item.rested > 0 then
            table.insert(parts, L["Rested"] .. ": " .. tostring(math.floor(item.rested)) .. " XP")
        end
        table.insert(parts, Compat.FormatRelativeTime(item.lastActive, L))
        local altSub = table.concat(parts, "  ·  ")
        local compactSuffix = (isCompactRows and altSub ~= "") and ("  |cff9da7b5·  " .. altSub .. "|r") or ""
        local nameHex = item.deleted and "|cff8d98a6" or hex
        row.nameText:SetText(facIco .. nameHex .. shownName .. "|r" .. delBadge .. levelStr .. compactSuffix)
        row.subText:SetText(altSub)
        metaRightText = roleBadge

        row.btnAction:Hide()
        row.btnRemove:Hide()
        leftMostAnchor = nil
    end

    local cleanMeta = Compat.Trim and Compat.Trim(metaRightText) or metaRightText
    if row.metaRight then
        if cleanMeta and cleanMeta ~= "" then
            row._hasMetaRight = true
            row.metaRight:SetWidth(0)
            row.metaRight:SetText(cleanMeta)
            local maxMetaW = compactRow and 108 or 185
            row.metaRight:SetWidth(math.min(maxMetaW, math.max(12, math.ceil((row.metaRight:GetStringWidth() or 0) + 2))))
            row.metaRight:ClearAllPoints()
            if persistentActionBtn or (row._alwaysShowBell == true) then
                local restRightPx = UI._ComputeRowRightReserve(row, (row.btnAction and row.btnAction:IsShown()) == true, (row._alwaysShowInvite == true) and (row.btnInvite ~= nil), (row._alwaysShowWhisper == true) and (row.btnWhisper ~= nil), false, row._alwaysShowBell == true)
                if isCompactRows then
                    row.metaRight:SetPoint("RIGHT", row, "RIGHT", -(restRightPx - 2), 0)
                else
                    row.metaRight:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(restRightPx + 2), -7)
                end
            else
                if isCompactRows then
                    row.metaRight:SetPoint("RIGHT", row, "RIGHT", -10, 0)
                else
                    row.metaRight:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -7)
                end
            end
        else
            row._hasMetaRight = false
            row.metaRight:SetText("")
            row.metaRight:Hide()
        end
    end

    row._lastEdgePad = compactRow and 5 or 8
    row._lastWhispGap = (tab == "social") and 4 or (compactRow and 4 or 6)
    local bellKey = (row._alwaysShowBell == true)
    local rightReservePx = UI._ComputeRowRightReserve(
        row,
        (row.btnAction and row.btnAction:IsShown()) == true,
        (row._alwaysShowInvite == true) and (row.btnInvite ~= nil),
        (row._alwaysShowWhisper == true) and (row.btnWhisper ~= nil),
        (row._hasMetaRight == true) and (row.metaRight ~= nil),
        bellKey
    )
    local subRightReservePx = isCompactRows and rightReservePx or UI._ComputeRowRightReserve(
        row,
        (row.btnAction and row.btnAction:IsShown()) == true,
        (row._alwaysShowInvite == true) and (row.btnInvite ~= nil),
        (row._alwaysShowWhisper == true) and (row.btnWhisper ~= nil),
        false,
        bellKey
    )
    local classKey = showAnyAvatar == true
    if row.subText then
        row.subText:SetShown(not isCompactRows)
    end
    local avatarKey = isSocialAvatar == true
    local textLeftX
    if avatarKey then
        textLeftX = 42
    else
        textLeftX = 24 + (classKey and 25 or 0)
    end
    row._lastTextLeftX = textLeftX
    if row._lastLeftAnchor ~= "__row" or row._lastRightReserve ~= rightReservePx or row._lastHoverRightReserve ~= rightReservePx or row._lastHoverBtnReserve ~= subRightReservePx or row._prevTextLeftX ~= textLeftX or row._lastBellShown ~= bellKey or row._lastClassIconShown ~= classKey or row._lastCompactMode ~= isCompactRows or row._lastAvatarSocialMode ~= avatarKey then
        row._lastLeftAnchor = "__row"
        row._lastRightReserve = rightReservePx
        row._lastHoverRightReserve = rightReservePx
        row._lastHoverBtnReserve = subRightReservePx
        row._prevTextLeftX = textLeftX
        row._lastBellShown = bellKey
        row._lastClassIconShown = classKey
        row._lastCompactMode = isCompactRows
        row._lastAvatarSocialMode = avatarKey
        UI._ApplyRowTextAnchors(row, textLeftX, rightReservePx, isCompactRows, subRightReservePx)
    end
    row._activeRightTarget = nil
    if row._syncHover then
        row:_syncHover(row:IsMouseOver() == true)
    end
end

function UI._BuildGroupedSectionRows(items, tabKey, isOnlineFn, classifyFn)
    local collapsedMap = UI._GetCollapsedSectionMap(tabKey)
    local customOrder = {}
    local buckets = {}
    local function addToBucket(fKey, fLabel, it, isCustom)
        local b = buckets[fKey]
        if not b then
            b = { folderKey = fKey, folderLabel = fLabel, items = {}, onlineCount = 0, isCustom = isCustom }
            buckets[fKey] = b
            if isCustom then
                customOrder[#customOrder + 1] = b
            end
        end
        b.items[#b.items + 1] = it
        if isOnlineFn(it) then
            b.onlineCount = b.onlineCount + 1
        end
    end

    for _, it in ipairs(items) do
        local fKey, fLabel, isCustom = classifyFn(it)
        addToBucket(fKey, fLabel, it, isCustom)
    end

    table.sort(customOrder, function(a, b)
        return tostring(a.folderLabel or ""):lower() < tostring(b.folderLabel or ""):lower()
    end)

    local ordered = {}
    if buckets["__fav"] then ordered[#ordered + 1] = buckets["__fav"] end
    for i = 1, #customOrder do ordered[#ordered + 1] = customOrder[i] end
    if buckets["__wow"] then ordered[#ordered + 1] = buckets["__wow"] end
    if buckets["__online"] then ordered[#ordered + 1] = buckets["__online"] end
    if buckets["__guild"] then ordered[#ordered + 1] = buckets["__guild"] end
    if buckets["__bnet_app"] then ordered[#ordered + 1] = buckets["__bnet_app"] end
    if buckets["__offline"] then ordered[#ordered + 1] = buckets["__offline"] end

    local forceExpand = (searchQuery ~= nil and searchQuery ~= "")
    local grouped = {}
    for _, b in ipairs(ordered) do
        local storedPref = collapsedMap[b.folderKey]
        local isColl
        if forceExpand then
            isColl = false
        elseif storedPref ~= nil then
            isColl = (storedPref == true)
        else
            isColl = UI._GetDefaultSectionCollapsed(tabKey, b.folderKey, b.onlineCount)
        end
        grouped[#grouped + 1] = {
            _isSocialFolderHeader = true,
            folderKey = b.folderKey,
            folderLabel = b.folderLabel,
            totalCount = #b.items,
            onlineCount = b.onlineCount,
            isCollapsed = isColl,
        }
        if not isColl then
            for ii = 1, #b.items do
                grouped[#grouped + 1] = b.items[ii]
            end
        end
    end
    return grouped
end

local function BuildFilteredRows()
    local out = {}
    if activeTab == "watchlist" and ns.Watchlist then
        local sortBy = ns.db and ns.db.settings and ns.db.settings.sortBy or "status"
        local showWatchOffline = not (ns.db and ns.db.settings and ns.db.settings.watchlistShowOffline == false)
        for _, entry in ipairs(ns.Watchlist:GetEntries(watchlistGroupFilter, sortBy)) do
            if showWatchOffline or entry.status ~= "offline" then
                local wKey = entry.id or entry.lookupKey
                local wMeta = (wKey and ns.Store)
                    and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(wKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(wKey)))
                    or nil
                if SafeTextMatches(searchQuery, entry.displayName, entry.area, entry.guild, entry.note, entry.group, wMeta and wMeta.nickname) then
                    table.insert(out, entry)
                end
            end
        end
    elseif activeTab == "social" and ns.Social then
        local showOffline = not (ns.db and ns.db.settings and ns.db.settings.socialShowOffline == false)
        local sortMode = (ns.db and ns.db.settings and ns.db.settings.socialSortBy) or "smart"
        local items = ns.Social.GetDirectoryList and ns.Social:GetDirectoryList({
            sourceFilter = socialFilter,
            folderFilter = socialFolderFilter,
            showOffline = showOffline,
            sortBy = sortMode,
        }) or ns.Social:GetList(socialFilter)

        for _, item in ipairs(items) do
            local meta = (item.lookupKey and ns.Store)
                and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(item.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(item.lookupKey)))
                or nil
            if SafeTextMatches(
                searchQuery,
                item.displayName,
                item.area,
                item.note,
                item.friendNote,
                item.bnetNote,
                item.guildNote,
                item.guild,
                item.bnetName,
                item.richPresence,
                item.customMessage,
                meta and meta.folder,
                meta and meta.mainName,
                meta and meta.nickname,
                meta and meta.note
            ) then
                table.insert(out, item)
            end
        end
    elseif activeTab == "nearby" and ns.Nearby then
        for _, item in ipairs(ns.Nearby:GetList()) do
            if SafeTextMatches(searchQuery, item.displayName, item.guild, item.area, item.source) then
                table.insert(out, item)
            end
        end
    elseif activeTab == "alts" and ns.Store then
        for _, alt in ipairs(ns.Store:GetAltsList(nil, true)) do
            if SafeTextMatches(searchQuery, alt.fullName, alt.surname, alt.name, alt.zone, alt.guild, alt.faction) then
                table.insert(out, alt)
            end
        end
    end

    local function InjectExpandedDetail(rows)
        if activeTab ~= "social" or not UI._expandedSocialKey or type(rows) ~= "table" or #rows == 0 then
            return rows
        end
        local res = {}
        for i = 1, #rows do
            local it = rows[i]
            res[#res + 1] = it
            if it and not it._isSocialFolderHeader and not it._isSocialDetailRow then
                local k = UI._GetSocialItemExpandKey(it)
                if k and k == UI._expandedSocialKey then
                    res[#res + 1] = {
                        _isSocialDetailRow = true,
                        _tab = "social",
                        parentItem = it,
                    }
                end
            end
        end
        return res
    end

    if activeTab == "social" and #out > 0 and socialFolderFilter == "all" and socialFilter ~= "blocked" and socialFilter ~= "avoid"
        and (not ns.db or not ns.db.settings or ns.db.settings.socialGroupByFolder ~= false) then
        local grouped = UI._BuildGroupedSectionRows(out, "social", function(it)
            return it.online == true
        end, function(it)
            local meta = (it.lookupKey and ns.Store)
                and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(it.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(it.lookupKey)))
                or nil
            local isFav = (it.lookupKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(it.lookupKey)) == true
            local isFriendOrBNet = it.sources and (it.sources.friend == true or it.sources.bnet == true)
            local isGuild = it.sources and it.sources.guild == true
            if isFav then
                return "__fav", L["Favorites"], false
            elseif meta and type(meta.folder) == "string" and meta.folder ~= "" then
                return "f:" .. meta.folder:lower(), meta.folder, true
            elseif it.online == true and (it.bnetState == "bnet_app" or it.bnetState == "wow_other") then
                return "__bnet_app", L["Battle.net & Other Games"], false
            elseif it.online == true and isFriendOrBNet then
                return "__wow", L["Online in WoW"], false
            elseif isGuild and not isFriendOrBNet then
                return "__guild", L["Guild"], false
            elseif it.online == true then
                return "__wow", L["Online in WoW"], false
            end
            return "__offline", L["Offline"], false
        end)
        return InjectExpandedDetail(grouped)
    elseif activeTab == "watchlist" and #out > 0 and watchlistGroupFilter == "all" then
        local inGuild = (Compat.ShouldShowGuildFeatures and Compat.ShouldShowGuildFeatures())
            or (Compat.IsInGuild and Compat.IsInGuild())
        local demoActive = ns.DemoShowcase and ns.DemoShowcase.IsActive and ns.DemoShowcase:IsActive()
        local myGuildName = inGuild and ((Compat.GuildName and Compat.GuildName()) or (ns.Store and ns.Store.guildInfo and ns.Store.guildInfo.name) or (GetGuildInfo and Safe.String(Safe.Call(GetGuildInfo, "player")))) or nil
        local myGuildLower = (type(myGuildName) == "string" and myGuildName ~= "") and ((Compat.LowerUtf8 and Compat.LowerUtf8(myGuildName)) or myGuildName:lower()) or ""
        return UI._BuildGroupedSectionRows(out, "watchlist", function(it)
            return it.status == "online"
        end, function(it)
            local wKey = it.id or it.lookupKey
            local isFav = (it.favorite == true) or (wKey ~= nil and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(wKey) == true)
            local itemGuildLow = (type(it.guild) == "string" and it.guild ~= "") and ((Compat.LowerUtf8 and Compat.LowerUtf8(it.guild)) or it.guild:lower()) or ""
            local isGuild = inGuild and it.sameFaction ~= false and (
                ((not demoActive) and Compat.IsGuildMember and Compat.IsGuildMember(nil, it.guid, it.displayName))
                or (myGuildLower ~= "" and itemGuildLow == myGuildLower)
            )
            if isFav then
                return "__fav", L["Favorites"], false
            elseif type(it.group) == "string" and it.group ~= "" then
                return "g:" .. it.group:lower(), it.group, true
            elseif it.status == "online" then
                return "__online", L["Online"], false
            elseif isGuild then
                return "__guild", L["Guild"], false
            end
            return "__offline", L["Offline"], false
        end)
    end

    return InjectExpandedDetail(out)
end

local function OpenEventMenu(anchor, evt)
    if not (MenuUtil and MenuUtil.CreateContextMenu and evt and ns.Clan) then
        return
    end
    local sum = ns.Clan:GetSignupSummary(evt)
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        if root.SetScrollMode then
            root:SetScrollMode(320)
        end
        root:CreateTitle(evt.title or L["Guild Event"])
        for _, roleId in ipairs({ "TANK", "HEALER", "DPS", "MAYBE", "DECLINE" }) do
            local rId = roleId
            root:CreateButton(ROLE_LABELS[rId] or rId, function()
                ns.Clan:SignupEvent(evt.id, rId)
            end)
        end
        if sum and sum.signups and #sum.signups > 0 then
            local firstUninvited = nil
            local uninvitedCount = 0
            local otherSignups = {}
            for _, s in ipairs(sum.signups) do
                if s.name and not Compat.IsMe(s.name) then
                    otherSignups[#otherSignups + 1] = s
                    if (s.role == "TANK" or s.role == "HEALER" or s.role == "DPS") and not (Compat.IsInMyGroup and Compat.IsInMyGroup(s.name)) then
                        uninvitedCount = uninvitedCount + 1
                        if not firstUninvited then
                            firstUninvited = s
                        end
                    end
                end
            end
            if #otherSignups > 0 then
                root:CreateDivider()
                root:CreateTitle(L["Invite Applicant"])
                if firstUninvited and uninvitedCount > 0 then
                    local nextLbl = (uninvitedCount == 1)
                        and L["Invite Next Applicant (%s · 1 left)"]:format(firstUninvited.name)
                        or L["Invite Next Applicant (%s · %d left)"]:format(firstUninvited.name, uninvitedCount)
                    root:CreateButton(nextLbl, function()
                        if Compat.Invite then
                            Compat.Invite(firstUninvited.name)
                        end
                    end)
                end
                local targetMenu = root
                if #otherSignups > 6 then
                    targetMenu = root:CreateButton(L["Invite Applicant"] .. " (" .. tostring(#otherSignups) .. ")")
                    if targetMenu and targetMenu.SetScrollMode then
                        targetMenu:SetScrollMode(300)
                    end
                end
                if targetMenu then
                    for _, s in ipairs(otherSignups) do
                        local target = s.name
                        if not (Compat.IsInMyGroup and Compat.IsInMyGroup(target)) then
                            targetMenu:CreateButton(L["Invite %s (%s)"]:format(target, ROLE_LABELS[s.role] or s.role), function()
                                Compat.Invite(target)
                            end)
                        end
                        targetMenu:CreateButton(L["Whisper %s"]:format(target), function()
                            Compat.Whisper(target)
                        end)
                    end
                end
            end
        end
        local myParsed = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
        local isCreator = (myParsed and evt.creatorKey and myParsed.lookupKey == evt.creatorKey)
            or (myParsed and evt.creator and (myParsed.displayName == evt.creator or myParsed.firstName:lower() == evt.creator:lower()))
        local canManage = (isCreator or ((not evt.isAlliedEvent) and ns.Clan and ns.Clan.CanModerateEvents and ns.Clan:CanModerateEvents())) == true

        root:CreateDivider()
        if canManage then
            root:CreateButton(evt.isOpen == false and L["Reopen Event"] or L["Close Event"], function()
                ns.Clan:ToggleEventOpen(evt.id)
            end)
            if not evt.isAlliedEvent and ns.Clan and ns.Clan.SetEventAlliedSharing then
                local isShared = evt.shareAllies ~= false
                root:CreateButton(isShared and L["Stop Sharing with Allied Guilds"] or L["Share with Authorized Allied Guilds"], function()
                    ns.Clan:SetEventAlliedSharing(evt.id, not isShared)
                end)
            end
            root:CreateButton(L["Reannounce Event"], function()
                ns.Clan:ReannounceEvent(evt.id)
            end)
        end
        root:CreateButton(L["Share in Guild Chat (/g)"], function()
            if ns.Clan and ns.Clan.ShareEventToGuildChat then
                ns.Clan:ShareEventToGuildChat(evt)
            end
        end)
        if not Compat.IsInGroup or not Compat.IsInGroup() or (Compat.CanManageGroupListing and Compat.CanManageGroupListing()) then
            root:CreateButton(L["Broadcast in LFG Finder (I)"], function()
                local role = (ns.Clan and ns.Clan.GetMySpecAndRole and ns.Clan:GetMySpecAndRole()) or "DPS"
                local isDng = evt.category == "DUNGEON"
                if ns.Clan and ns.Clan.PostLFG then
                    ns.Clan:PostLFG("LFM", role, evt.title or L["Guild Event"], 0, evt.whenText or L["Now"], false, isDng)
                end
                if ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
                    ns.LFGFrameTab.viewMode = "browse"
                    ns.LFGFrameTab._hasSearchedThisSession = true
                    ns.LFGFrameTab:OpenOfficialModule("lfg")
                end
            end)
        end
        root:CreateButton(L["Copy Name"], function()
            OpenCopyModal(evt.title or "")
        end)
        if canManage then
            root:CreateButton(L["Cancel / Remove Event"], function()
                UI:OpenConfirmModal({
                    title = L["Cancel / Remove Event"],
                    message = L["Are you sure you want to cancel and remove the event '%s'?"]:format(evt.title or "?"),
                    confirmText = L["Remove"],
                    onConfirm = function()
                        if ns.Clan then ns.Clan:RemoveEvent(evt.id) end
                    end,
                })
            end)
        end
    end)
end

local function CreateEventRow(parent, _, rowHeight)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(rowHeight)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.evtBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.evtBar:SetWidth(3)
    row.evtBar:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -4)
    row.evtBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 4)
    row.evtBar:SetColorTexture(0.95, 0.76, 0.24, 0.85)

    row.titleText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.titleText:SetPoint("TOPLEFT", 10, -7)
    row.titleText:SetJustifyH("LEFT")
    row.titleText:SetWordWrap(false)

    row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.subText:SetPoint("BOTTOMLEFT", 10, 7)
    row.subText:SetJustifyH("LEFT")
    row.subText:SetWordWrap(false)

    row.btnDel = Theme:CreateButton(row, 20, 20, "X", "danger")
    row.btnDel:SetPoint("RIGHT", -6, 0)

    row.btnDps = Theme:CreateButton(row, 24, 22, "", "default")
    Theme:ConfigureIconButton(row.btnDps, 24, 22, "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES", {
        size = 18,
        texCoord = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
        keepColorWhenInactive = true,
        title = L["Damage (DPS)"],
    })
    row.btnDps:SetPoint("RIGHT", row.btnDel, "LEFT", -4, 0)

    row.btnHeal = Theme:CreateButton(row, 24, 22, "", "default")
    Theme:ConfigureIconButton(row.btnHeal, 24, 22, "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES", {
        size = 18,
        texCoord = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
        keepColorWhenInactive = true,
        title = L["Healer"],
    })
    row.btnHeal:SetPoint("RIGHT", row.btnDps, "LEFT", -4, 0)

    row.btnTank = Theme:CreateButton(row, 24, 22, "", "default")
    Theme:ConfigureIconButton(row.btnTank, 24, 22, "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES", {
        size = 18,
        texCoord = { 0 / 64, 19 / 64, 22 / 64, 41 / 64 },
        keepColorWhenInactive = true,
        title = L["Tank"],
    })
    row.btnTank:SetPoint("RIGHT", row.btnHeal, "LEFT", -4, 0)

    row.titleText:SetPoint("RIGHT", row.btnTank, "LEFT", -6, 0)
    row.subText:SetPoint("RIGHT", row.btnTank, "LEFT", -6, 0)

    row.btnTank:SetScript("OnClick", function()
        if row._evt and ns.Clan then
            local role = (row._myRole == "TANK") and "DECLINE" or "TANK"
            ns.Clan:SignupEvent(row._evt.id, role)
        end
    end)
    row.btnHeal:SetScript("OnClick", function()
        if row._evt and ns.Clan then
            local role = (row._myRole == "HEALER") and "DECLINE" or "HEALER"
            ns.Clan:SignupEvent(row._evt.id, role)
        end
    end)
    row.btnDps:SetScript("OnClick", function()
        if row._evt and ns.Clan then
            local role = (row._myRole == "DPS") and "DECLINE" or "DPS"
            ns.Clan:SignupEvent(row._evt.id, role)
        end
    end)
    row.btnDel:SetScript("OnClick", function()
        if row._evt and ns.Clan then
            local evt = row._evt
            UI:OpenConfirmModal({
                title = L["Cancel / Remove Event"],
                message = L["Are you sure you want to cancel and remove the event '%s'?"]:format(evt.title or "?"),
                confirmText = L["Remove"],
                onConfirm = function()
                    if ns.Clan then ns.Clan:RemoveEvent(evt.id) end
                end,
            })
        end
    end)

    row.btnTank:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["Tank"], 1, 1, 1)
            local isSigned = row._myRole == "TANK"
            GameTooltip:AddLine(isSigned and L["Click to cancel signup."] or L["Click to sign up as Tank."], 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end
    end)
    row.btnTank:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    row.btnHeal:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["Healer"], 1, 1, 1)
            local isSigned = row._myRole == "HEALER"
            GameTooltip:AddLine(isSigned and L["Click to cancel signup."] or L["Click to sign up as Healer."], 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end
    end)
    row.btnHeal:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    row.btnDps:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["DPS"], 1, 1, 1)
            local isSigned = row._myRole == "DPS"
            GameTooltip:AddLine(isSigned and L["Click to cancel signup."] or L["Click to sign up as DPS."], 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end
    end)
    row.btnDps:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    row.btnDel:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["Cancel / Remove Event"], 1, 0.35, 0.35)
            GameTooltip:Show()
        end
    end)
    row.btnDel:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    row:SetScript("OnClick", function(self, mouseButton)
        local evt = self._evt
        if not evt then return end
        if evt._isMotdSuggestion then
            if mouseButton == "LeftButton" then
                OpenEventModal(evt.title, evt.whenText, evt.category)
            end
            return
        end
        local isCal = evt._isCalendarEvent or (clanEventFilter == "calendar")
        if isCal then
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(self, function(_, root)
                    root:CreateTitle(evt.title or L["Calendar"])
                    root:CreateButton(L["Promote to Shared Event Call (+ Signups)"], function()
                        local nowTm = date("*t", time())
                        local mo = evt.month or (nowTm and nowTm.month) or 1
                        local whenPrefill = string.format("%02d/%02d %02d:%02d", evt.monthDay or 1, mo, evt.hour or 20, evt.minute or 0)
                        OpenEventModal(evt.title, whenPrefill, evt.isGuild and "GUILD" or "RAID")
                    end)
                    root:CreateButton(L["WoW Calendar"], function()
                        OpenCopyModal(
                            "/calendar",
                            L["Copy /calendar Command (Ctrl+C)"],
                            L["Blizzard protects direct opening of the Calendar panel from addons. Copy '/calendar' below or click the Calendar icon on your Minimap."]
                        )
                    end)
                end)
            elseif mouseButton == "LeftButton" then
                OpenCopyModal(
                    "/calendar",
                    L["Copy /calendar Command (Ctrl+C)"],
                    L["Blizzard protects direct opening of the Calendar panel from addons. Copy '/calendar' below or click the Calendar icon on your Minimap."]
                )
            end
        elseif mouseButton == "RightButton" then
            OpenEventMenu(self, evt)
        end
    end)

    row:SetScript("OnEnter", function(self)
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(self, "surface", p)
        if self._syncHover then self:_syncHover(true) end
        if self._evt and self._evt._isMotdSuggestion then
            local ev = self._evt
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["MOTD"] .. ": " .. (ev.title or ""), 1.0, 0.85, 0.25, true)
            if ev.motd and ev.motd ~= "" then
                GameTooltip:AddLine(ev.motd, 0.88, 0.90, 0.94, true)
            end
            GameTooltip:AddLine(L["Detected from Guild MOTD — Click to create Event Call"], 0.45, 0.85, 0.55, true)
            GameTooltip:Show()
            return
        end
        if self._evt and (self._evt._isCalendarEvent or (clanEventFilter == "calendar")) then
            local ev = self._evt
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(ev.title or "", 1.0, 0.85, 0.25, true)
            if ev.month then
                GameTooltip:AddLine(string.format("%02d/%02d  ·  %02d:%02d", ev.monthDay or 0, ev.month or 0, ev.hour or 0, ev.minute or 0), 0.78, 0.86, 0.96)
            else
                GameTooltip:AddLine(string.format("%02d  ·  %02d:%02d", ev.monthDay or 0, ev.hour or 0, ev.minute or 0), 0.78, 0.86, 0.96)
            end
            if ev.invitedBy and ev.invitedBy ~= "" then
                GameTooltip:AddLine(L["Host"] .. ": " .. ev.invitedBy, 0.85, 0.88, 0.94)
            end
            GameTooltip:AddLine(L["Click to promote to Shared Event Call or open WoW Calendar"], 0.45, 0.85, 0.55, true)
            GameTooltip:Show()
            return
        end
        if self._evt and ns.Clan then
            local evt = self._evt
            local sum = ns.Clan:GetSignupSummary(evt)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine((CAT_LABELS[evt.category] or evt.category) .. ": " .. (evt.title or ""), 0.35, 0.72, 1.0, true)
            GameTooltip:AddLine((evt.whenText or L["Now"]) .. "  ·  " .. (evt.creator or ""), 0.90, 0.85, 0.55)
            if evt.isAlliedEvent then
                GameTooltip:AddLine(string.format(L["Origin Guild: <%s>"], evt.originGuild or L["Allied Clans"]), 0.25, 0.85, 0.45)
            else
                local mutualAllies = ns.Clan.GetMutuallyAuthorizedAlliedGuilds and ns.Clan:GetMutuallyAuthorizedAlliedGuilds() or {}
                if evt.shareAllies == false then
                    GameTooltip:AddLine(L["Guild-internal event (Allied sharing disabled)"], 0.65, 0.68, 0.75)
                elseif #mutualAllies > 0 then
                    GameTooltip:AddLine(L["Shared with mutually authorized Allied Guilds"], 0.25, 0.85, 0.45)
                end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Signed Up (%d)"]:format(#sum.signups), 1, 1, 1)
            local myGuildName = (ns.Store and ns.Store.guildInfo and ns.Store.guildInfo.name) or ""
            for _, s in ipairs(sum.signups) do
                local r, g, b = Compat.ClassColor(s.classFile)
                local dispName = s.name or ""
                if s.guild and s.guild ~= "" and (evt.isAlliedEvent or (myGuildName ~= "" and s.guild ~= myGuildName)) then
                    dispName = dispName .. " <" .. s.guild .. ">"
                end
                GameTooltip:AddDoubleLine(dispName, ROLE_LABELS[s.role] or s.role, r, g, b, 0.78, 0.84, 0.92)
            end
            GameTooltip:Show()
        end
    end)

    row:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if (self.btnWhisper and self.btnWhisper:IsShown() and self.btnWhisper:IsMouseOver())
            or (self.btnInvite and self.btnInvite:IsShown() and self.btnInvite:IsMouseOver())
            or (self.btnNotifyBell and self.btnNotifyBell:IsShown() and self.btnNotifyBell:IsMouseOver())
        then
            return
        end
        if self._syncHover then self:_syncHover(false) end
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(self, (self._dataIdx and self._dataIdx % 2 == 1) and "row" or "rowAlt", p)
    end)

    function row:RefreshTheme()
        Theme:StyleButton(self.btnDel, "danger")
        Theme:StyleButton(self.btnDps, "default")
        Theme:StyleButton(self.btnHeal, "default")
        Theme:StyleButton(self.btnTank, "default")
    end

    return row
end

local function FormatEventSlotStr(prefix, cur, need)
    if need and need > 0 then
        return string.format("%s:%d/%d", prefix, cur or 0, need)
    end
    return string.format("%s:%d", prefix, cur or 0)
end

local function UpdateEventRow(row, evt, idx, palette)
    row._evt = evt
    row._dataIdx = idx
    row.subText:SetTextColor(palette.textMuted[1], palette.textMuted[2], palette.textMuted[3])

    local isMotd = evt._isMotdSuggestion == true
    local isCal = evt._isCalendarEvent or (clanEventFilter == "calendar")
    local barKey = isMotd and "motd" or (isCal and "cal" or (evt.isAlliedEvent and "allied" or ((evt.isOpen == false) and "closed" or "own")))
    if row.evtBar and row._lastBarColorKey ~= barKey then
        row._lastBarColorKey = barKey
        if barKey == "allied" then
            row.evtBar:SetColorTexture(0.25, 0.85, 0.45, 0.92)
        elseif barKey == "cal" then
            row.evtBar:SetColorTexture(0.35, 0.75, 1.0, 0.88)
        elseif barKey == "closed" then
            row.evtBar:SetColorTexture(0.96, 0.28, 0.28, 0.82)
        else
            row.evtBar:SetColorTexture(0.95, 0.76, 0.24, 0.85)
        end
    end
    local calKey = isMotd and "motd" or (isCal and "cal" or "evt")
    if isMotd then
        if row._lastCalMode ~= calKey then
            row._lastCalMode = calKey
            row._lastCanManage = nil
            row.btnTank:Hide()
            row.btnHeal:Hide()
            row.btnDps:Hide()
            row.btnDel:Hide()
            row.titleText:ClearAllPoints()
            row.titleText:SetPoint("TOPLEFT", 10, -7)
            row.titleText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
            row.subText:ClearAllPoints()
            row.subText:SetPoint("BOTTOMLEFT", 10, 7)
            row.subText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        end
        row.titleText:SetText("|cfff2c94c[" .. L["MOTD"] .. "]|r " .. (evt.title or ""))
        row.subText:SetText("|cff58a6ff" .. L["Detected from Guild MOTD — Click to create Event Call"] .. "|r")
        return
    end
    if isCal then
        if row._lastCalMode ~= calKey then
            row._lastCalMode = calKey
            row._lastCanManage = nil
            row.btnTank:Hide()
            row.btnHeal:Hide()
            row.btnDps:Hide()
            row.btnDel:Hide()
            row.titleText:ClearAllPoints()
            row.titleText:SetPoint("TOPLEFT", 10, -7)
            row.titleText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
            row.subText:ClearAllPoints()
            row.subText:SetPoint("BOTTOMLEFT", 10, 7)
            row.subText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        end

        local tag = evt.isGuild and ("|cfff2c94c[" .. L["Calendar"] .. "]|r ") or "|cff9da7b5[Event]|r "
        row.titleText:SetText(tag .. (evt.title or ""))
        local dayLabel = (evt.dayDelta == 0) and L["Today"] or ((evt.dayDelta == 1) and L["Tomorrow"] or string.format(L["Day %d"], evt.monthDay or 0))
        local parts = { string.format("%s %02d:%02d", dayLabel, evt.hour or 0, evt.minute or 0) }
        if evt.invitedBy and evt.invitedBy ~= "" then
            table.insert(parts, evt.invitedBy)
        end
        row.subText:SetText(table.concat(parts, "  ·  "))
        return
    end

    if row._lastCalMode ~= calKey then
        row._lastCalMode = calKey
        row.btnTank:Show()
        row.btnHeal:Show()
        row.btnDps:Show()
        row.titleText:ClearAllPoints()
        row.titleText:SetPoint("TOPLEFT", 10, -7)
        row.titleText:SetPoint("RIGHT", row.btnTank, "LEFT", -6, 0)
        row.subText:ClearAllPoints()
        row.subText:SetPoint("BOTTOMLEFT", 10, 7)
        row.subText:SetPoint("RIGHT", row.btnTank, "LEFT", -6, 0)
    end

    local catLabel = CAT_LABELS[evt.category] or evt.category or ""
    local closedTag = (evt.isOpen == false) and ("|cffff6b6b[" .. L["Closed"] .. "]|r ") or ""
    local allyPrefix = evt.isAlliedEvent and ("|cff40d973[" .. string.format(L["ALLY: %s"], evt.originGuild or L["Ally Clan"]) .. "]|r ") or ""
    local sharedBadge = ""
    if not evt.isAlliedEvent and evt.shareAllies ~= false and ns.Clan and ns.Clan.GetMutuallyAuthorizedAlliedGuilds then
        local mutualAllies = ns.Clan:GetMutuallyAuthorizedAlliedGuilds()
        if mutualAllies and #mutualAllies > 0 then
            sharedBadge = "  |cff40d973[" .. L["+Allies"] .. "]|r"
        end
    end
    row.titleText:SetText(closedTag .. allyPrefix .. "|cff58a6ff[" .. catLabel .. "]|r " .. (evt.title or "") .. sharedBadge)

    local sum = ns.Clan and ns.Clan:GetSignupSummary(evt) or { TANK = 0, HEALER = 0, DPS = 0 }
    local slots = string.format(
        "%s %s %s",
        FormatEventSlotStr("T", sum.TANK, evt.needT),
        FormatEventSlotStr("H", sum.HEALER, evt.needH),
        FormatEventSlotStr("D", sum.DPS, evt.needD)
    )
    local lvlPart = (evt.minLvl and evt.minLvl > 0) and ("  ·  Lv" .. evt.minLvl .. "+") or ""
    row.subText:SetText(string.format("%s  ·  %s  ·  %s%s", evt.whenText or L["Now"], evt.creator or "", slots, lvlPart))

    local myParsed = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    if not myParsed then
        local myName = ns.Safe and ns.Safe.String(ns.Safe.Call(UnitName, "player"))
        myParsed = myName and Compat.ParseCharacterName(myName)
    end
    local mySignup = myParsed and evt.signups and evt.signups[myParsed.lookupKey]
    local myRole = mySignup and mySignup.role or nil
    row._myRole = myRole

    local isCreator = (myParsed and evt.creatorKey and myParsed.lookupKey == evt.creatorKey)
        or (myParsed and evt.creator and (myParsed.displayName == evt.creator or myParsed.firstName:lower() == evt.creator:lower()))
    local canManage = (isCreator or ((not evt.isAlliedEvent) and ns.Clan and ns.Clan.CanModerateEvents and ns.Clan:CanModerateEvents())) == true

    if row._lastCanManage ~= canManage then
        row._lastCanManage = canManage
        if canManage then
            row.btnDel:Show()
            row.btnDps:ClearAllPoints()
            row.btnDps:SetPoint("RIGHT", row.btnDel, "LEFT", -4, 0)
        else
            row.btnDel:Hide()
            row.btnDps:ClearAllPoints()
            row.btnDps:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        end
    end

    Theme:SetButtonActive(row.btnTank, myRole == "TANK", myRole == "TANK" and "primary" or "default")
    Theme:SetButtonActive(row.btnHeal, myRole == "HEALER", myRole == "HEALER" and "primary" or "default")
    Theme:SetButtonActive(row.btnDps, myRole == "DPS", myRole == "DPS" and "primary" or "default")
end

local function FormatClanProfParts(item)
    local pMap = (ns.SocialPanels and ns.SocialPanels.PROF_LABELS) or {}
    local pList = {}
    if item.prof1 and item.prof1 ~= "" and item.prof1 ~= "NONE" then
        local lbl = pMap[item.prof1] or item.prof1
        if item.prof1Rank and item.prof1Rank ~= "" then
            lbl = lbl .. " (" .. item.prof1Rank .. ")"
        end
        table.insert(pList, lbl)
    end
    if item.prof2 and item.prof2 ~= "" and item.prof2 ~= "NONE" then
        local lbl = pMap[item.prof2] or item.prof2
        if item.prof2Rank and item.prof2Rank ~= "" then
            lbl = lbl .. " (" .. item.prof2Rank .. ")"
        end
        table.insert(pList, lbl)
    end
    return pList
end

local PEER_CLASS_TEX = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"

local UpdateClanPanel

local function ShortClassLabel(locClass)
    if type(locClass) ~= "string" or locClass == "" then
        return ""
    end
    local out = {}
    for ch in locClass:gmatch("[\1-\127\194-\244][\128-\191]*") do
        out[#out + 1] = ch
        if #out >= 3 then break end
    end
    return table.concat(out)
end

local function CreatePeerRow(parent, _, rowHeight)
    local row = CreateFrame("Button", nil, parent)
    row._scLiteFlatBg = true
    row:SetHeight(rowHeight)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.statusBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
    local isBlizzPeer = Theme and Theme.IsBlizzard and Theme:IsBlizzard()
    row.statusBar:SetWidth(isBlizzPeer and 2 or 3)
    row.statusBar:SetPoint("TOPLEFT", row, "TOPLEFT", isBlizzPeer and 3 or 2, isBlizzPeer and -6 or -4)
    row.statusBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", isBlizzPeer and 3 or 2, isBlizzPeer and 6 or 4)
    row.statusBar:SetColorTexture(0.35, 0.75, 1.0, 0.80)

    row._rowSep = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    row._rowSep:SetHeight(1)
    row._rowSep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 0)
    row._rowSep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 0)
    row._rowSep:SetColorTexture(0.45, 0.38, 0.25, isBlizzPeer and 0.22 or 0.08)
    row._scRowSep = row._rowSep

    row.dotBg = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.dotBg:SetSize(11, 11)
    row.dotBg:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
    row.dotBg:SetVertexColor(0.05, 0.05, 0.06, 0.95)
    row.dotBg:Hide()

    row.dot = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.dot:SetSize(8, 8)
    row.dot:SetPoint("LEFT", 9, 0)
    row.dot:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
    row.dot._scKeepTexture = true

    row.classIcon = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.classIcon:SetSize(24, 24)
    row.classIcon:SetPoint("LEFT", row, "LEFT", 10, 0)
    row.classIcon:SetTexture(PEER_CLASS_TEX)
    row.classIcon:Hide()

    row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.rightText:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.rightText:SetJustifyH("RIGHT")
    row.rightText:SetWordWrap(false)

    row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.nameText:SetPoint("TOPLEFT", 23, -5)
    row.nameText:SetJustifyH("LEFT")
    row.nameText:SetWordWrap(false)

    row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.subText:SetPoint("BOTTOMLEFT", 23, 5)
    row.subText:SetJustifyH("LEFT")
    row.subText:SetWordWrap(false)

    row.nameText:SetPoint("RIGHT", -10, 0)
    row.subText:SetPoint("RIGHT", -10, 0)

    row:SetScript("OnClick", function(self, mouseButton)
        if (mouseButton == "RightButton" or mouseButton == "LeftButton") and self._item then
            local view = self._item._clanView or clanRightView
            if view == "diplomacy" then
                if MenuUtil and MenuUtil.CreateContextMenu then
                    local entry = self._item
                    local canDip, authSummary = false, L["Guild Leader Only"]
                    if ns.Clan and ns.Clan.CanManageDiplomacy then
                        canDip, authSummary = ns.Clan:CanManageDiplomacy()
                    end
                    local canShare, shareSummary = canDip, authSummary
                    if ns.Clan and ns.Clan.CanManageAlliedEventSharing then
                        canShare, shareSummary = ns.Clan:CanManageAlliedEventSharing()
                    end
                    MenuUtil.CreateContextMenu(self, function(_, root)
                        root:CreateTitle(entry.name or "?")
                        if entry.stance == "ALLY" and canShare then
                            local st = (ns.Clan and ns.Clan.GetAlliedEventShareState) and ns.Clan:GetAlliedEventShareState(entry.name) or { myApproved = false }
                            root:CreateButton(st.myApproved and L["Revoke Shared Events with Ally"] or L["Authorize Shared Events with Ally"], function()
                                if ns.Clan and ns.Clan.SetAlliedEventSharing then
                                    ns.Clan:SetAlliedEventSharing(entry.name, not st.myApproved)
                                end
                            end)
                            root:CreateButton(L["Send / Refresh Authorization Handshake"], function()
                                if ns.Clan and ns.Clan.SendAlliedEventHandshake then
                                    ns.Clan:SendAlliedEventHandshake(entry.name, true)
                                end
                            end)
                            root:CreateDivider()
                        end
                        if canDip then
                            root:CreateButton(L["Edit Diplomacy Entry"], function()
                                OpenDiplomacyModal(entry.name, entry.stance, entry.faction)
                            end)
                            root:CreateButton(L["Mark Ally"], function()
                                if ns.Clan then ns.Clan:SetGuildStance(entry.name, "ALLY", entry.reason or "", entry.faction) end
                            end)
                            root:CreateButton(L["Mark Enemy"], function()
                                if ns.Clan then ns.Clan:SetGuildStance(entry.name, "ENEMY", entry.reason or "", entry.faction) end
                            end)
                            root:CreateButton(L["Remove Diplomacy Entry"], function()
                                UI:OpenConfirmModal({
                                    title = L["Remove Diplomacy Entry"],
                                    message = L["Are you sure you want to remove <%s> from Guild Diplomacy?"]:format(entry.name or entry.key or "?"),
                                    confirmText = L["Remove"],
                                    onConfirm = function()
                                        if ns.Clan then ns.Clan:RemoveGuildDiplomacy(entry.key) end
                                    end,
                                })
                            end)
                        elseif canShare and entry.stance == "ALLY" then
                            root:CreateTitle("|cff58a6ff" .. L["Authorized to toggle shared Allied Events only (%s)."]:format(shareSummary) .. "|r")
                        else
                            root:CreateTitle("|cff8b949e" .. L["View Only (Leadership Controlled)"] .. "|r")
                            root:CreateTitle("|cff9da7b5" .. L["Diplomacy Authority: %s"]:format(authSummary) .. "|r")
                        end
                        root:CreateDivider()
                        root:CreateButton(L["Sync Intel"], function()
                            if ns.Clan then ns.Clan:BroadcastFullIntel() end
                        end)
                        root:CreateButton(L["Hierarchy & Ranks"], function()
                            clanRightView = "hierarchy"
                            UpdateClanPanel()
                        end)
                    end)
                end
                return
            elseif view == "hierarchy" then
                if MenuUtil and MenuUtil.CreateContextMenu then
                    local rankItem = self._item
                    local isGM = ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
                    MenuUtil.CreateContextMenu(self, function(_, root)
                        root:CreateTitle(string.format("#%d %s", rankItem.rankIndex or 0, rankItem.name or "?"))
                        if isGM and ns.Clan and ns.Clan.SaveGuildHierarchyPolicy then
                            local rIdx = rankItem.rankIndex or 0
                            root:CreateButton(L["Allow Diplomacy up to this Rank"], function()
                                if rIdx == 0 then
                                    ns.Clan:SaveGuildHierarchyPolicy({ diplomacyMode = "LEADER", diplomacyMaxRank = 0 })
                                else
                                    ns.Clan:SaveGuildHierarchyPolicy({ diplomacyMode = "RANK", diplomacyMaxRank = rIdx })
                                end
                            end)
                            root:CreateButton(L["Allow Guild Info Edit up to this Rank"], function()
                                if rIdx == 0 then
                                    ns.Clan:SaveGuildHierarchyPolicy({ infoMode = "LEADER", infoMaxRank = 0 })
                                else
                                    ns.Clan:SaveGuildHierarchyPolicy({ infoMode = "RANK", infoMaxRank = rIdx })
                                end
                            end)
                            root:CreateButton(L["Allow Event Moderation up to this Rank"], function()
                                if rIdx == 0 then
                                    ns.Clan:SaveGuildHierarchyPolicy({ eventModMode = "LEADER", eventModMaxRank = 0 })
                                else
                                    ns.Clan:SaveGuildHierarchyPolicy({ eventModMode = "RANK", eventModMaxRank = rIdx })
                                end
                            end)
                            root:CreateButton(L["Allow Alliance Chat up to this Rank"], function()
                                ns.Clan:SaveGuildHierarchyPolicy({ allianceMinRank = rIdx })
                            end)
                            root:CreateDivider()
                        end
                        root:CreateButton(L["Filter Roster by this Rank"], function()
                            clanPeerRankFilter = rankItem.rankIndex
                            clanPeerQuery = ""
                            if clanPanel and clanPanel.peerSearch and clanPanel.peerSearch.SetText then
                                clanPanel.peerSearch:SetText("")
                            end
                            clanRightView = "peers"
                            UpdateClanPanel()
                        end)
                    end)
                end
                return
            elseif view == "prof" then
                if MenuUtil and MenuUtil.CreateContextMenu then
                    local entry = self._item
                    MenuUtil.CreateContextMenu(self, function(_, root)
                        local pList = FormatClanProfParts(entry)
                        root:CreateTitle((entry.displayName or "?") .. (#pList > 0 and (" — " .. table.concat(pList, " / ")) or ""))
                        if entry.isSelf then
                            root:CreateButton(L["Edit My Professions & Craft Note"], function()
                                if ns.SocialPanels and ns.SocialPanels.OpenProfessionModal then
                                    ns.SocialPanels:OpenProfessionModal()
                                end
                            end)
                        elseif (not entry.isAlt) and (not entry.isMe) and entry.displayName and not (Compat.IsMe and Compat.IsMe(entry.displayName)) then
                            local qWant = (entry.matchedRecipe and entry.matchedRecipe ~= "") and entry.matchedRecipe or (ns.Clan and ns.Clan._lastProfQuery)
                            local craftTopic = (qWant and qWant ~= "") and qWant or ((#pList > 0) and table.concat(pList, " / ") or L["Profession"])
                            local draftMsg = string.format(L["Hi! Could you craft %s for me?"], craftTopic)
                            root:CreateButton(L["Request Craft (/w)"], function()
                                Compat.Whisper(entry.displayName, draftMsg)
                            end)
                            local chatModOn = (Compat.IsModuleEnabled and Compat.IsModuleEnabled("chat"))
                                or ((not embeddedState.active) and Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
                            local profConfirmed = chatModOn and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(entry.lookupKey or entry.displayName, entry.bnetAccountID)
                            if profConfirmed then
                                root:CreateButton(L["Open in SocialCentral Chat"], function()
                                    if ns.Chat and ns.Chat.OpenPreferredConversation then
                                        ns.Chat:OpenPreferredConversation({
                                            targetName = entry.displayName,
                                            lookupKey = entry.lookupKey or entry.displayName,
                                            bnetAccountID = entry.bnetAccountID,
                                            classFile = entry.classFile,
                                            draftText = draftMsg,
                                            autoProbe = true,
                                            scConfirmed = true,
                                        })
                                    elseif ns.Chat and ns.Chat.OpenDirectConversation then
                                        ns.Chat:OpenDirectConversation({
                                            targetName = entry.displayName,
                                            classFile = entry.classFile,
                                            draftText = draftMsg,
                                            autoProbe = true,
                                        })
                                        UI:ShowHub("chat")
                                    end
                                end)
                            end
                            if entry.online ~= false and not (Compat.IsInMyGroup and Compat.IsInMyGroup(entry.displayName)) then
                                root:CreateButton(L["Invite"], function()
                                    Compat.Invite(entry.displayName, entry.bnetAccountID)
                                end)
                            end
                            local isWatched = ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(entry.lookupKey or entry.displayName)
                            if isWatched then
                                root:CreateButton(L["Remove from Watchlist"], function()
                                    local wlKey = entry.lookupKey or entry.displayName
                                    UI:OpenConfirmModal({
                                        title = L["Remove from Watchlist"],
                                        message = L["Are you sure you want to remove %s from your Watchlist?"]:format(entry.displayName or wlKey or "?"),
                                        confirmText = L["Remove"],
                                        onConfirm = function()
                                            if ns.Watchlist then ns.Watchlist:Remove(wlKey) end
                                        end,
                                    })
                                end)
                            else
                                root:CreateButton(L["Add to Watchlist"], function()
                                    if ns.Watchlist then ns.Watchlist:Add(entry.displayName or entry.lookupKey) end
                                end)
                            end
                        end
                        if entry.displayName then
                            root:CreateButton(L["Copy Name"], function()
                                OpenCopyModal(entry.displayName)
                            end)
                        end
                    end)
                end
                return
            elseif view == "locks" then
                if MenuUtil and MenuUtil.CreateContextMenu then
                    local entry = self._item
                    MenuUtil.CreateContextMenu(self, function(_, root)
                        root:CreateTitle(entry.instanceName or entry.title or L["Locks"])
                        root:CreateButton(L["Refresh Lockouts"], function()
                            if ns.Clan and ns.Clan.RequestLockoutsRefresh then
                                ns.Clan:RequestLockoutsRefresh(true)
                            end
                            UpdateClanPanel()
                        end)
                        if entry.instanceName and entry.instanceName ~= "" then
                            root:CreateButton(L["Copy Name"], function()
                                OpenCopyModal(entry.instanceName)
                            end)
                        end
                    end)
                end
                return
            elseif self._item.displayName then
                self._item._isGuildRosterRow = (view == "peers")
                OpenRowMenu(self, self._item, (view == "peers") and "clan" or "social")
            end
        end
    end)

    row:SetScript("OnEnter", function(self)
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(self, "surface", p)
        if self._syncHover then self:_syncHover(true) end
        if self._item then
            local item = self._item
            local view = item._clanView or clanRightView
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            if view == "locks" then
                GameTooltip:AddLine(item.title or "", 1.0, 0.85, 0.25, true)
                GameTooltip:AddLine(item.detail or "", 0.80, 0.86, 0.94, true)
                if item._isInstanceCapRow and ns.Group and ns.Group.AppendInstanceHistoryTooltip then
                    ns.Group:AppendInstanceHistoryTooltip(GameTooltip)
                end
                GameTooltip:Show()
                return
            elseif view == "diplomacy" then
                local stLbl = item.stance == "ENEMY" and L["Enemy Clan"] or (item.stance == "ALLY" and L["Ally Clan"] or L["Neutral"])
                GameTooltip:AddLine("<" .. (item.name or "?") .. ">  [" .. stLbl .. "]", 1.0, 0.85, 0.25, true)
                if item.reason and item.reason ~= "" then
                    GameTooltip:AddLine(item.reason, 0.92, 0.94, 0.96, true)
                end
                GameTooltip:AddLine(string.format("%s: %s (%s)", L["Updated by"], item.addedBy or "?", Compat.FormatRelativeTime(item.updatedAt, L)), 0.65, 0.72, 0.82, true)
                GameTooltip:AddLine(L["Right-click to edit stance or remove."], 0.55, 0.82, 0.62, true)
                GameTooltip:Show()
                return
            elseif view == "hierarchy" then
                GameTooltip:AddLine(string.format("#%d  %s", item.rankIndex or 0, item.name or "?"), 1.0, 0.85, 0.25, true)
                GameTooltip:AddLine(string.format("%s: %d/%d %s", L["Members"], item.onlineMembers or 0, item.totalMembers or 0, L["Online"]:lower()), 0.82, 0.90, 0.96)
                if item.permSummary and item.permSummary ~= "" then
                    GameTooltip:AddLine(item.permSummary, 0.55, 0.86, 0.65, true)
                end
                if item.nativeSummary and item.nativeSummary ~= "" then
                    GameTooltip:AddLine(L["Native Rank"] .. ": " .. item.nativeSummary, 0.92, 0.84, 0.45, true)
                end
                GameTooltip:Show()
                return
            end
            GameTooltip:AddLine((item.displayName or "") .. (item.version and ("  (v" .. item.version .. ")") or ""), 1, 1, 1)
            if view == "lfg" then
                local modeStr = (item.mode or "LFG") .. ((item.role and item.role ~= "ANY") and (" · " .. (ROLE_LABELS[item.role] or item.role)) or "")
                GameTooltip:AddLine(modeStr .. " — " .. (item.activity or ""), 0.35, 0.88, 0.55, true)
                if item.note and item.note ~= "" then
                    GameTooltip:AddLine(item.note, 0.90, 0.92, 0.96, true)
                end
            elseif view == "prof" then
                local srcMap = {
                    SELF = L["Current Character (Auto-Detected)"],
                    SC = L["SocialCentral Guild Sync"],
                    NOTE = L["Guild Public Note"],
                    CHAT = L["Guild Chat"],
                    ALT = L["My Alt"],
                }
                if item.sourceTag and srcMap[item.sourceTag] then
                    GameTooltip:AddLine(L["Source"] .. ": " .. srcMap[item.sourceTag], 0.58, 0.78, 0.98)
                end
                local pNames = FormatClanProfParts(item)
                if #pNames > 0 then
                    GameTooltip:AddLine(table.concat(pNames, "  ·  "), 0.35, 0.88, 0.50, true)
                end
                if item.secSummary and item.secSummary ~= "" then
                    GameTooltip:AddLine(L["Secondary"] .. ": " .. item.secSummary, 0.72, 0.84, 0.78, true)
                end
                if item.matchedRecipe and item.matchedRecipe ~= "" then
                    GameTooltip:AddLine(L["Recipe"] .. ": " .. item.matchedRecipe, 0.35, 0.94, 0.56, true)
                end
                if item.matchedRecipeReagents and item.matchedRecipeReagents ~= "" then
                    GameTooltip:AddLine(L["Materials"] .. ": " .. item.matchedRecipeReagents, 0.95, 0.85, 0.45, true)
                end
                if item.recipeCount and item.recipeCount > 0 then
                    GameTooltip:AddLine(L["Cataloged Recipes"] .. ": " .. tostring(item.recipeCount), 0.70, 0.85, 0.98)
                end
                if item.craftNote and item.craftNote ~= "" then
                    GameTooltip:AddLine(L["Craft Note"] .. ": " .. item.craftNote, 0.95, 0.85, 0.45, true)
                end
                if item.guildNote and item.guildNote ~= "" then
                    GameTooltip:AddLine(L["Guild Note"] .. ": " .. item.guildNote, 0.75, 0.82, 0.92, true)
                end
                if item.area and item.area ~= "" then
                    GameTooltip:AddLine(item.area, 0.78, 0.84, 0.92)
                end
                GameTooltip:AddLine(item.isSelf and L["Click to edit your professions or publish Guild Note."] or L["Click to whisper craft request, invite, or copy name."], 0.45, 0.85, 0.55, true)
            elseif view == "gchat" then
                GameTooltip:AddLine(item.text or "", 0.55, 0.85, 1.0, true)
            else
                if item.rankName and item.rankName ~= "" then
                    GameTooltip:AddLine(L["Rank"] .. ": " .. item.rankName, 0.90, 0.82, 0.48)
                end
                local tagLabel = TAG_LABELS[item.tag or "NONE"] or item.tag or ""
                GameTooltip:AddLine(tagLabel .. ((item.note and item.note ~= "") and (" — " .. item.note) or ""), 0.55, 0.85, 1.0, true)
                if item.area and item.area ~= "" then
                    GameTooltip:AddLine(item.area, 0.78, 0.84, 0.92)
                end
                local abs = (item.lookupKey and ns.Clan and ns.Clan.GetMemberAbsence) and ns.Clan:GetMemberAbsence(item.lookupKey) or nil
                if abs then
                    GameTooltip:AddLine(("|cffffb833%s: %s|r%s"):format(L["Absent until"], abs.untilDate, (abs.reason and abs.reason ~= "") and (" — " .. abs.reason) or ""), 1.0, 0.75, 0.30, true)
                end
            end
            GameTooltip:Show()
        end
    end)

    row:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if (self.btnWhisper and self.btnWhisper:IsShown() and self.btnWhisper:IsMouseOver())
            or (self.btnInvite and self.btnInvite:IsShown() and self.btnInvite:IsMouseOver())
            or (self.btnNotifyBell and self.btnNotifyBell:IsShown() and self.btnNotifyBell:IsMouseOver())
        then
            return
        end
        if self._syncHover then self:_syncHover(false) end
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(self, (self._dataIdx and self._dataIdx % 2 == 1) and "row" or "rowAlt", p)
    end)

    function row:RefreshTheme()
    end

    return row
end

local function SyncPeerRowLayout(row, hasIcon, rightTxt, isCompact)
    local leftX = hasIcon and 42 or 24
    local hasRight = type(rightTxt) == "string" and rightTxt ~= ""
    if row.rightText then
        if hasRight then
            row.rightText:SetText(rightTxt)
            row.rightText:Show()
        else
            row.rightText:SetText("")
            row.rightText:Hide()
        end
    end
    if row._lastPeerLeft ~= leftX or row._lastPeerHasRight ~= hasRight or row._lastPeerCompact ~= (isCompact == true) then
        row._lastPeerLeft = leftX
        row._lastPeerHasRight = hasRight
        row._lastPeerCompact = (isCompact == true)
        if row.dot then
            row.dot:ClearAllPoints()
            if hasIcon and row.classIcon then
                row.classIcon:SetSize(24, 24)
                row.classIcon:ClearAllPoints()
                row.classIcon:SetPoint("LEFT", row, "LEFT", 10, 0)
                row.dot:SetDrawLayer("OVERLAY", 3)
                row.dot:SetSize(9, 9)
                row.dot:SetPoint("LEFT", row, "LEFT", 27, -9)
                if row.dotBg then
                    row.dotBg:ClearAllPoints()
                    row.dotBg:SetPoint("CENTER", row.dot, "CENTER", 0, 0)
                    row.dotBg:Show()
                end
            else
                row.dot:SetDrawLayer("ARTWORK", 2)
                row.dot:SetSize(8, 8)
                row.dot:SetPoint("LEFT", row, "LEFT", 9, 0)
                if row.dotBg then
                    row.dotBg:Hide()
                end
            end
        end
        row.nameText:ClearAllPoints()
        if isCompact then
            row.nameText:SetPoint("LEFT", row, "LEFT", leftX, 0)
        else
            row.nameText:SetPoint("TOPLEFT", leftX, -5)
        end
        row.subText:ClearAllPoints()
        row.subText:SetPoint("BOTTOMLEFT", leftX, 5)
        if hasRight and row.rightText then
            row.nameText:SetPoint("RIGHT", row.rightText, "LEFT", -8, 0)
            row.subText:SetPoint("RIGHT", row.rightText, "LEFT", -8, 0)
        else
            row.nameText:SetPoint("RIGHT", row, "RIGHT", -10, 0)
            row.subText:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        end
    end
    if row.subText then
        row.subText:SetShown(not (isCompact == true))
    end
end

local function SetPeerClassIcon(row, classFile)
    if not row.classIcon then return false end
    local coords = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
    if coords then
        row.classIcon:SetTexture(PEER_CLASS_TEX)
        row.classIcon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
        row.classIcon:Show()
        return true
    end
    row.classIcon:Hide()
    return false
end

local function UpdatePeerRow(row, item, idx, palette)
    row._item = item
    row._dataIdx = idx
    row.subText:SetTextColor(palette.textMuted[1], palette.textMuted[2], palette.textMuted[3])

    row.nameText:SetAlpha(1.0)
    row.subText:SetAlpha(1.0)
    if row.classIcon then
        row.classIcon:SetDesaturated(false)
        row.classIcon:SetAlpha(1.0)
    end

    local view = item._clanView or clanRightView
    if view == "locks" then
        Theme:ApplyStatusColor(row.dot, item.statusColor or "unknown")
        if row.statusBar then
            Theme:ApplyStatusColor(row.statusBar, item.statusColor or "unknown")
            row.statusBar:SetAlpha(0.85)
        end
        SetPeerClassIcon(row, nil)
        SyncPeerRowLayout(row, false, nil)
        row.nameText:SetText(item.title or "")
        row.subText:SetText(item.detail or "")
        return
    elseif view == "diplomacy" then
        local tagHex, stanceLbl
        if item.stance == "ENEMY" then
            row.dot:SetVertexColor(0.96, 0.28, 0.28, 1)
            if row.statusBar then row.statusBar:SetColorTexture(0.96, 0.28, 0.28, 0.90) end
            tagHex = "|cfff54747"
            stanceLbl = L["ENEMY"]
        elseif item.stance == "ALLY" then
            row.dot:SetVertexColor(0.25, 0.85, 0.45, 1)
            if row.statusBar then row.statusBar:SetColorTexture(0.25, 0.85, 0.45, 0.90) end
            tagHex = "|cff40d973"
            stanceLbl = L["ALLY"]
        else
            row.dot:SetVertexColor(0.66, 0.70, 0.78, 1)
            if row.statusBar then row.statusBar:SetColorTexture(0.66, 0.70, 0.78, 0.45) end
            tagHex = "|cffb0b8c4"
            stanceLbl = L["NEUTRAL"]
        end
        SetPeerClassIcon(row, nil)
        local timeTxt = "|cff8b949e" .. Compat.FormatRelativeTime(item.updatedAt, L) .. "|r"
        SyncPeerRowLayout(row, false, timeTxt)
        local facStr = (item.faction and item.faction ~= "") and ("  |cff8b949e(" .. item.faction .. ")|r") or ""
        local evtShareBadge = ""
        local peerByStr = ""
        if item.stance == "ALLY" and ns.Clan and ns.Clan.GetAlliedEventShareState then
            local st = ns.Clan:GetAlliedEventShareState(item.name)
            if st.mutual then
                evtShareBadge = "  |cff40d973[" .. L["Events: Mutual"] .. "]|r"
            elseif st.myApproved and not st.peerApproved then
                evtShareBadge = "  |cffffd24d[" .. L["Events: Awaiting Ally"] .. "]|r"
            elseif not st.myApproved and st.peerApproved then
                evtShareBadge = "  |cff58a6ff[" .. L["Events: Ally Requested!"] .. "]|r"
            else
                evtShareBadge = "  |cff8b949e[" .. L["Events: Internal Only"] .. "]|r"
            end
            if st.peerApproved and st.peerApprovedBy and st.peerApprovedBy ~= "" then
                peerByStr = "  ·  " .. string.format(L["Ally auth: %s"], st.peerApprovedBy)
            end
        end
        row.nameText:SetText(string.format("%s[%s]|r  |cffffffff<%s>|r%s%s", tagHex, stanceLbl, item.name or "?", facStr, evtShareBadge))
        local reasonText = (item.reason and item.reason ~= "") and item.reason or L["No note"]
        row.subText:SetText(string.format("%s  ·  %s: %s%s", reasonText, L["Updated by"], item.addedBy or "?", peerByStr))
        return
    elseif view == "hierarchy" then
        local rIdx = item.rankIndex or 0
        if rIdx == 0 then
            row.dot:SetVertexColor(1.0, 0.82, 0.18, 1.0)
            if row.statusBar then row.statusBar:SetColorTexture(1.0, 0.82, 0.18, 0.95) end
        elseif item.hasAddonAuthority then
            row.dot:SetVertexColor(0.35, 0.75, 1.0, 1.0)
            if row.statusBar then row.statusBar:SetColorTexture(0.35, 0.75, 1.0, 0.90) end
        elseif (item.onlineMembers or 0) > 0 then
            row.dot:SetVertexColor(0.25, 0.85, 0.45, 1.0)
            if row.statusBar then row.statusBar:SetColorTexture(0.25, 0.85, 0.45, 0.80) end
        else
            row.dot:SetVertexColor(0.55, 0.60, 0.68, 1.0)
            if row.statusBar then row.statusBar:SetColorTexture(0.55, 0.60, 0.68, 0.35) end
        end
        SetPeerClassIcon(row, nil)
        local countTxt = string.format("|cff9da7b5%d/%d %s|r", item.onlineMembers or 0, item.totalMembers or 0, L["Online"]:lower())
        SyncPeerRowLayout(row, false, countTxt)
        local selfTag = item.isMyRank and ("  |cff58a6ff[" .. L["You"] .. "]|r") or ""
        local nameColor = (rIdx == 0) and "|cffffd200" or (item.hasAddonAuthority and "|cff6ec1e4" or "|cffffffff")
        row.nameText:SetText(string.format("|cff9da7b5#%d|r %s%s|r%s%s", rIdx, nameColor, item.name or "?", selfTag, item.badgeText or ""))
        row.subText:SetText(item.subSummary or L["No permissions listed (Member rank)"])
        return
    end

    local isOnline = (view == "gchat") or (item.online == true)
    local peerDotState = (view == "gchat" or item.isAlt) and "nearby" or (isOnline and "online" or "offline")
    Theme:ApplyStatusColor(row.dot, peerDotState)
    if row.statusBar then
        Theme:ApplyStatusColor(row.statusBar, peerDotState)
        row.statusBar:SetAlpha((isOnline or view == "gchat" or item.isAlt) and 0.90 or 0.25)
    end

    local hasClassIcon = SetPeerClassIcon(row, item.classFile)

    local hex = item.classFile and Compat.ClassHex(item.classFile) or ((palette.key == "blizzard" and isOnline) and "|cffffd100" or Compat.ClassHex(nil))
    local scIconStr = Compat.AddonIconMarkup and Compat.AddonIconMarkup(true, 13) or "|cff3fb950[SC]|r"
    local scTag = (item.hasAddon and (" " .. scIconStr))
        or (item.lookupKey and ns.Chat and ns.Chat.GetLookupKeyAddonBadge and ns.Chat:GetLookupKeyAddonBadge(item.lookupKey))
        or ((item.lookupKey and ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(item.lookupKey)) and (" " .. scIconStr))
        or ""

    local favPeerKey = item.lookupKey or item.displayName
    local isPeerFav = (not item.isAlt) and favPeerKey and ns.Store and ns.Store.IsSocialFavorite and ns.Store:IsSocialFavorite(favPeerKey) == true
    local peerStar = isPeerFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(13) or "") or ""

    if view == "lfg" then
        SyncPeerRowLayout(row, hasClassIcon, "|cff8b949e" .. Compat.FormatRelativeTime(item.listedAt or item.updatedAt, L) .. "|r")
        local modeCol = (item.mode == "LFM") and "|cff58a6ff[LFM]|r" or "|cff3fb950[LFG]|r"
        local roleTag = (item.role and item.role ~= "ANY") and (" [" .. (ROLE_LABELS[item.role] or item.role) .. "]") or ""
        local keyTag = (item.keyLvl and item.keyLvl > 0) and (" |cfff2c94c+" .. item.keyLvl .. "|r") or ""
        local dngBadge = item.isDungeon and " |cff6ec1e4[" .. L["Dungeon"] .. "]|r" or ""
        local srcBadge = ""
        if item.isAllied then
            local gShort = (item.guild and item.guild ~= "") and (" " .. item.guild) or ""
            srcBadge = srcBadge .. " |cff40d973[" .. L["ALLY"] .. gShort .. "]|r"
        end
        if item.isWatchlist or item.hasFriendOrWatchlistSignup then
            srcBadge = srcBadge .. " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("WATCH", 13) or ("|cffffa633[" .. L["WATCHLIST"] .. "]|r"))
        elseif item.isFriend then
            srcBadge = srcBadge .. " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("FRIEND", 13) or ("|cff59c7ff[" .. L["FRIEND"] .. "]|r"))
        end
        row.nameText:SetText(modeCol .. " " .. peerStar .. hex .. (item.displayName or "") .. "|r" .. scTag .. roleTag .. keyTag .. dngBadge .. srcBadge)

        local subParts = sublinePartsScratch
        wipe(subParts)
        if item.activity and item.activity ~= "" then subParts[#subParts + 1] = item.activity end
        if item.ilvl and item.ilvl > 0 then subParts[#subParts + 1] = "iLvl " .. item.ilvl end
        if item.note and item.note ~= "" then subParts[#subParts + 1] = item.note end
        if item.hasFriendOrWatchlistSignup and item.friendOrWatchlistNames and item.friendOrWatchlistNames ~= "" then
            subParts[#subParts + 1] = L["In group"] .. ": " .. item.friendOrWatchlistNames
        end
        row.subText:SetText(table.concat(subParts, "  ·  "))
        return
    elseif view == "prof" then
        local rightArea = (item.area and item.area ~= "") and ("|cff9da7b5" .. item.area .. "|r") or nil
        SyncPeerRowLayout(row, hasClassIcon, rightArea)
        local pList = FormatClanProfParts(item)
        local srcBadge = ""
        if item.isAlt then
            srcBadge = " |cffffd24d[" .. L["Alt"] .. "]|r"
        elseif item.sourceTag == "NOTE" then
            srcBadge = " |cff58a6ff[" .. L["Note"] .. "]|r"
        elseif item.sourceTag == "CHAT" then
            srcBadge = " |cffb589ff[/g]|r"
        elseif item.sourceTag == "SC" and scTag == "" then
            srcBadge = " " .. scIconStr
        end
        local lvlStr = (item.level and item.level > 0) and (" |cff9da7b5[" .. item.level .. "]|r") or ""
        local profTxt = (#pList > 0) and ("  |cff3fb950[" .. table.concat(pList, " / ") .. "]|r") or ""
        row.nameText:SetText(peerStar .. hex .. (item.displayName or "") .. "|r" .. lvlStr .. scTag .. srcBadge .. profTxt)
        local subParts = sublinePartsScratch
        wipe(subParts)
        if item.matchedRecipe and item.matchedRecipe ~= "" then
            subParts[#subParts + 1] = "|cff3fb950[" .. L["Crafts"] .. ": " .. item.matchedRecipe .. "]|r"
        elseif item.recipeCount and item.recipeCount > 0 then
            subParts[#subParts + 1] = "|cff58a6ff" .. ((item.recipeCount == 1) and L["1 recipe"] or L["%d recipes"]:format(item.recipeCount)) .. "|r"
        end
        if item.craftNote and item.craftNote ~= "" then subParts[#subParts + 1] = item.craftNote end
        if item.secSummary and item.secSummary ~= "" then subParts[#subParts + 1] = item.secSummary end
        if item.guildNote and item.guildNote ~= "" and item.guildNote ~= item.craftNote then
            subParts[#subParts + 1] = item.guildNote
        end
        if not rightArea and item.isGuild and not item.isAlt then
            subParts[#subParts + 1] = item.online and L["Online"] or L["Offline"]
        end
        if item.updatedAt then
            subParts[#subParts + 1] = Compat.FormatRelativeTime(item.updatedAt, L)
        end
        row.subText:SetText(table.concat(subParts, "  ·  "))
        return
    elseif view == "gchat" then
        SyncPeerRowLayout(row, hasClassIcon, "|cff8b949e" .. Compat.FormatRelativeTime(item.ts, L) .. "|r")
        row.nameText:SetText(peerStar .. hex .. (item.displayName or "") .. "|r  |cff58a6ff[/g LFM]|r")
        row.subText:SetText(item.text or "")
        return
    end

    local areaStr = (isOnline and item.area and item.area ~= "") and ("|cff9da7b5" .. item.area .. "|r")
        or (not isOnline and ("|cff6e7681" .. L["Offline"] .. "|r") or nil)
    local isCompactPeer = (ns.db and ns.db.settings and ns.db.settings.compactListRows == true)
    SyncPeerRowLayout(row, hasClassIcon, areaStr, isCompactPeer)

    local nameCol = isOnline and hex or "|cff8b949e"
    local lvlStr = (item.level and item.level > 0) and (" |cff9da7b5" .. L["Lv %d"]:format(item.level) .. "|r") or ""
    local ver = ""
    if item.version and item.version ~= "" then
        local cmp = (Compat.CompareSemVer and ns.version) and Compat.CompareSemVer(item.version, ns.version) or 0
        if cmp > 0 then
            ver = " |cffffb833[SC v" .. item.version .. "!]|r"
        elseif cmp < 0 then
            ver = " |cff8b949e[SC]|r"
        else
            ver = " " .. scIconStr
        end
    elseif item.hasAddon then
        ver = " " .. scIconStr
    else
        ver = scTag
    end
    row.nameText:SetText(peerStar .. nameCol .. (item.displayName or "") .. "|r" .. lvlStr .. ver)

    local sub = sublinePartsScratch
    wipe(sub)
    if item.rankName and item.rankName ~= "" then
        local rColor = (item.rankIndex == 0) and "|cffffd200" or ((item.rankIndex and item.rankIndex <= 2) and "|cff6ec1e4" or "|cff9da7b5")
        sub[#sub + 1] = rColor .. "<" .. item.rankName .. ">|r"
    end
    if item.tag and item.tag ~= "NONE" then
        sub[#sub + 1] = "|cff58a6ff[" .. (TAG_LABELS[item.tag] or item.tag) .. "]|r"
    end
    local pMeta = (item.lookupKey and ns.Store)
        and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(item.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(item.lookupKey)))
        or nil
    local pMain = (pMeta and pMeta.mainName and pMeta.mainName ~= "") and pMeta.mainName
        or (Compat.ExtractMainFromGuildNote and Compat.ExtractMainFromGuildNote(item.note))
        or nil
    if pMain and pMain ~= "" and pMain:lower() ~= tostring(item.displayName or ""):lower() then
        sub[#sub + 1] = "|cff6ec1e4[" .. L["Main"] .. ": " .. pMain .. "]|r"
    end
    local lfgInfo = (item.tag ~= "LFG") and (ns.Clan and ns.Clan.GetActiveLfgForPlayer) and ns.Clan:GetActiveLfgForPlayer(item.lookupKey or item.displayName) or nil
    if lfgInfo then
        sub[#sub + 1] = "|cff3fb950[" .. tostring(lfgInfo.mode or "LFG") .. ": " .. tostring(lfgInfo.activity or L["Group"]) .. "]|r"
    end
    local abs = (item.lookupKey and ns.Clan and ns.Clan.GetMemberAbsence) and ns.Clan:GetMemberAbsence(item.lookupKey) or nil
    if abs then
        sub[#sub + 1] = "|cffffb833[" .. L["Absent"] .. ": " .. tostring(abs.untilDate) .. "]|r"
    end
    if item.note and item.note ~= "" then
        sub[#sub + 1] = item.note
    end
    if #sub == 0 then
        sub[#sub + 1] = isOnline and L["Online"] or Compat.FormatRelativeTime(item.updatedAt, L)
    end
    local peerSub = table.concat(sub, "  ·  ")
    if isCompactPeer and peerSub ~= "" then
        row.nameText:SetText(peerStar .. nameCol .. (item.displayName or "") .. "|r" .. lvlStr .. "  |cff9da7b5·  " .. peerSub .. "|r")
    end
    if row.classIcon then
        row.classIcon:SetDesaturated(not isOnline)
        row.classIcon:SetAlpha(isOnline and 1.0 or 0.48)
    end
    row.nameText:SetAlpha(isOnline and 1.0 or 0.66)
    row.subText:SetAlpha(isOnline and 0.94 or 0.60)
    row.subText:SetText(peerSub)
end

do
    UpdateClanPanel = function()
    if not clanPanel then
        return
    end
    if not clanPanel:IsShown() then
        clanPanel._dirty = true
        return
    end
    clanPanel._dirty = nil
    local prefView = ns.Clan and ns.Clan.ConsumePreferredRightView and ns.Clan:ConsumePreferredRightView()
    if prefView and (prefView == "peers" or prefView == "events" or prefView == "diplomacy" or prefView == "prof" or prefView == "locks" or prefView == "lfg" or prefView == "hierarchy") then
        clanRightView = prefView
    end

    local p = Theme:GetPalette()
    local curThemeKey = (p and p.key) or "blizzard"
    if clanPanel.peersScroll and clanPanel.peersScroll.SetRowHeight then
        local wantPeerH = ((ns.db and ns.db.settings and ns.db.settings.compactListRows == true) and clanRightView == "peers") and 28 or 42
        if clanPanel.peersScroll.rowHeight ~= wantPeerH then
            clanPanel.peersScroll:SetRowHeight(wantPeerH)
        end
    end
    if clanPanel._lastPanelFrameTheme ~= curThemeKey then
        clanPanel._lastPanelFrameTheme = curThemeKey
        Theme:ApplyBackdrop(clanPanel.sidebar, "none", p)
        Theme:ApplyBackdrop(clanPanel.mainCard, "none", p)
        Theme:ApplyBackdrop(clanPanel.bottomBar, "none", p)
        if clanPanel.guildHeroBar then
            Theme:ApplyBackdrop(clanPanel.guildHeroBar, "none", p)
        end
        local ruleCol = p.surfaceBorder or p.windowBorder or { 0.40, 0.36, 0.28 }
        if clanPanel._sidebarEdge then
            clanPanel._sidebarEdge:SetColorTexture(ruleCol[1], ruleCol[2], ruleCol[3], 0.45)
        end
        if clanPanel._bottomRule then
            clanPanel._bottomRule:SetColorTexture(ruleCol[1], ruleCol[2], ruleCol[3], 0.45)
        end
        if clanPanel._heroBottomSep then
            clanPanel._heroBottomSep:SetColorTexture(ruleCol[1], ruleCol[2], ruleCol[3], 0.40)
        end
        if clanPanel._sidebarDiv then
            clanPanel._sidebarDiv:SetColorTexture(ruleCol[1], ruleCol[2], ruleCol[3], 0.55)
        end
    end

    local info = ns.Store and ns.Store.guildInfo or {}
    local inGuild = (info.inGuild == true)
    local gameSum = ns.Clan and ns.Clan.GetPlayerGameSummary and ns.Clan:GetPlayerGameSummary() or {}
    if inGuild then
        clanPanel.guildName:SetText(info.name or L["Guild"])
        clanPanel.guildCounts:SetText("")
        local motd = (info.motd and info.motd ~= "") and info.motd or "-"
        clanPanel.guildMotd:SetText("|cffd8be74" .. L["MOTD"] .. ":|r " .. motd)
    else
        clanPanel.guildName:SetText(L["No guild"])
        local offParts = {}
        if gameSum.level and gameSum.level > 0 then
            table.insert(offParts, "Lv" .. gameSum.level)
        end
        if gameSum.avgItemLevel and gameSum.avgItemLevel > 0 then
            table.insert(offParts, "iLvl " .. gameSum.avgItemLevel)
        end
        if gameSum.zoneName and gameSum.zoneName ~= "" then
            table.insert(offParts, gameSum.zoneName)
        end
        clanPanel.guildCounts:SetText(table.concat(offParts, " · "))
        clanPanel.guildMotd:SetText("")
    end

    local canEditMotd = inGuild and gameSum.canEditMOTD == true
    if clanPanel.motdEditBtn and clanPanel.motdEditBtn:IsShown() ~= canEditMotd then
        clanPanel.motdEditBtn:SetShown(canEditMotd)
    end
    if clanPanel.guildName and clanPanel.guildHead then
        local motdAncSig = (canEditMotd and clanPanel.motdEditBtn) and "1" or "0"
        if clanPanel._lastMotdAncSig ~= motdAncSig then
            clanPanel._lastMotdAncSig = motdAncSig
            clanPanel.guildName:ClearAllPoints()
            clanPanel.guildName:SetPoint("LEFT", clanPanel.guildHead, "LEFT", 2, 0)
            if canEditMotd and clanPanel.motdEditBtn then
                clanPanel.guildName:SetPoint("RIGHT", clanPanel.motdEditBtn, "LEFT", -4, 0)
            else
                clanPanel.guildName:SetPoint("RIGHT", clanPanel.guildHead, "RIGHT", -2, 0)
            end
        end
    end

    local syncEnabled = ns.db and ns.db.settings and ns.db.settings.clanSync

    local bucket = ns.Store and ns.Store:GetClanScopeData() or { myTag = "NONE", myNote = "" }
    local tagName = TAG_LABELS[bucket.myTag or "NONE"] or L["No Status"]
    local statusBtnSig = curThemeKey .. ":" .. tostring(tagName)
    if clanPanel._lastStatusBtnSig ~= statusBtnSig then
        clanPanel._lastStatusBtnSig = statusBtnSig
        Theme:SetButtonText(clanPanel.statusBtn, L["My Status: %s"]:format(tagName) .. "  v")
        Theme:AutoFitButton(clanPanel.statusBtn, 124, 16, 220)
    end

    local activeNav = clanRightView
    if activeNav == "locks" then activeNav = "prof" end
    if activeNav == "lfg" then activeNav = "peers" end
    local canDip, dipAuthSummary = false, L["Guild Leader Only"]
    if inGuild and ns.Clan and ns.Clan.CanManageDiplomacy then
        canDip, dipAuthSummary = ns.Clan:CanManageDiplomacy()
    end
    local isGM = inGuild and ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
    local canAlly = inGuild and ns.Clan and ns.Clan.CanManageAlliance and ns.Clan:CanManageAlliance()

    local isLocksMode = (clanRightView == "locks")
    local clanCtrlSig = table.concat({
        curThemeKey,
        inGuild and "1" or "0",
        tostring(activeNav),
        gameSum.canInviteGuild and "1" or "0",
        canDip and "1" or "0",
        canAlly and "1" or "0",
        isLocksMode and "1" or "0",
        tostring((info and info.myRankName) or ""),
    }, ":")

    if clanPanel._lastClanCtrlSig ~= clanCtrlSig then
        clanPanel._lastClanCtrlSig = clanCtrlSig
        for id, b in pairs(clanRightViewButtons) do
            local allowNav = inGuild or (id == "prof")
            Theme:SetButtonActive(b, allowNav and (activeNav == id), "nav")
            if b.SetEnabled then
                b:SetEnabled(allowNav)
            end
            Theme:StyleButton(b, "nav")
        end

        for _, gBtn in pairs({
            clanPanel.statusBtn,
            clanPanel.clanInfoBtn,
            clanPanel.guildInviteBtn,
            clanPanel.historyBtn,
            clanPanel.pollsBtn,
            clanPanel.clanFilterBtn,
            clanPanel.evtFilterBtn,
            clanPanel.evtAllyBtn,
            clanPanel.newEventBtn,
            clanPanel.dipFilterBtn,
            clanPanel.dipAddBtn,
            clanPanel.dipAllyBtn,
            clanPanel.dipAuthBtn,
            clanPanel.hierDipBtn,
            clanPanel.hierRulesBtn,
            clanPanel.hierAllyBtn,
            clanPanel.profViewBtn,
            clanPanel.profBtn,
            clanPanel.openLfgFinderBtn,
        }) do
            if gBtn and gBtn.SetEnabled then
                local canUse = inGuild
                if gBtn == clanPanel.guildInviteBtn then
                    canUse = inGuild and (gameSum.canInviteGuild == true)
                    gBtn._scInGuild = inGuild
                    gBtn._scCanInvite = canUse
                    gBtn._scRankLabel = (info and info.myRankName and info.myRankName ~= "") and info.myRankName or L["Member"]
                elseif gBtn == clanPanel.dipAddBtn then
                    canUse = inGuild and (canDip == true)
                elseif gBtn == clanPanel.dipAllyBtn then
                    canUse = canAlly == true
                elseif gBtn == clanPanel.hierAllyBtn then
                    canUse = canAlly == true
                elseif gBtn == clanPanel.profViewBtn or gBtn == clanPanel.profBtn then
                    canUse = true
                end
                gBtn:SetEnabled(canUse)
                Theme:StyleButton(gBtn, gBtn._scVariant or "default")
            end
        end
        for _, gBox in ipairs({ clanPanel.peerSearch, clanPanel.profSearch }) do
            if gBox and gBox.SetEnabled then
                local allowBox = inGuild or (gBox == clanPanel.profSearch)
                gBox:SetEnabled(allowBox)
                if not allowBox and gBox.ClearFocus then
                    gBox:ClearFocus()
                end
                if gBox.SetAlpha then
                    gBox:SetAlpha(allowBox and 1.0 or 0.55)
                end
            end
        end
    end

    if clanPanel.peersToolBar then
        clanPanel.peersToolBar:SetShown(clanRightView == "peers" or clanRightView == "lfg")
    end
    if clanPanel.eventsToolBar then
        clanPanel.eventsToolBar:SetShown(clanRightView == "events")
        if clanPanel.evtFilterBtn then
            Theme:SetIconToggle(clanPanel.evtFilterBtn, clanEventFilter ~= "all", { 0.96, 0.76, 0.22 })
        end
        if clanPanel.evtAllyBtn and ns.Clan then
            local mutAllies = (ns.Clan.GetMutuallyAuthorizedAlliedGuilds and ns.Clan:GetMutuallyAuthorizedAlliedGuilds()) or {}
            Theme:SetIconToggle(clanPanel.evtAllyBtn, #mutAllies > 0, { 0.28, 0.88, 0.45 })
        end
    end
    if clanPanel.profToolBar then
        local isProfMode = (clanRightView == "prof")
        clanPanel.profToolBar:SetShown(isProfMode or isLocksMode)
        if clanPanel.profViewBtn then
            local profViewSig = curThemeKey .. ":" .. (isLocksMode and "1" or "0")
            if (isProfMode or isLocksMode) and clanPanel._lastProfViewSig ~= profViewSig then
                clanPanel._lastProfViewSig = profViewSig
                local pvTex = isLocksMode and "Interface\\Icons\\INV_Misc_PocketWatch_01" or "Interface\\Icons\\Trade_BlackSmithing"
                Theme:ConfigureIconButton(clanPanel.profViewBtn, 24, 22, pvTex, {
                    size = 17,
                    toggle = true,
                    active = isLocksMode,
                    activeColor = { 0.96, 0.76, 0.22 },
                    tooltipFn = function()
                        return (clanRightView == "locks" and L["Locks"] or L["Professions"]), L["Switch between 'Locks' and 'Professions' in the selector or click 'Refresh' to request updated raid lockout timers from the server."]
                    end,
                })
            end
        end
        if clanPanel.profFilterBtn then
            clanPanel.profFilterBtn:SetShown(isProfMode)
            if isProfMode then
                Theme:SetIconToggle(clanPanel.profFilterBtn, clanProfFilter ~= "ALL", { 0.96, 0.76, 0.22 })
            end
        end
        if clanPanel.profSourceBtn then
            clanPanel.profSourceBtn:SetShown(isProfMode)
            if isProfMode then
                Theme:SetIconToggle(clanPanel.profSourceBtn, clanProfSourceFilter ~= "ALL", { 0.35, 0.78, 1.0 })
            end
        end
        if clanPanel.profBtn then
            clanPanel.profBtn:SetShown(isProfMode)
        end
        if clanPanel.profAskGuildBtn then
            clanPanel.profAskGuildBtn:SetShown(isProfMode)
        end
        if clanPanel.locksRefreshBtn then
            clanPanel.locksRefreshBtn:SetShown(isLocksMode)
        end
    end
    if clanPanel.dipToolBar then
        clanPanel.dipToolBar:SetShown(clanRightView == "diplomacy")
        if clanRightView == "diplomacy" then
            if clanPanel.dipFilterBtn then
                local dfSig = curThemeKey .. ":" .. tostring(clanRightViewFilterDip)
                if clanPanel._lastDipFilterSig ~= dfSig then
                    clanPanel._lastDipFilterSig = dfSig
                    local dipCol = clanRightViewFilterDip == "ENEMY" and { 0.96, 0.35, 0.35 } or { 0.28, 0.88, 0.45 }
                    Theme:SetIconToggle(clanPanel.dipFilterBtn, clanRightViewFilterDip ~= "all", dipCol)
                end
            end
            if clanPanel.dipAuthBtn then
                local daSig = curThemeKey .. ":" .. (isGM and "1:" or "0:") .. tostring(dipAuthSummary)
                if clanPanel._lastDipAuthSig ~= daSig then
                    clanPanel._lastDipAuthSig = daSig
                    Theme:SetButtonText(clanPanel.dipAuthBtn, L["Diplomacy: %s"]:format(dipAuthSummary))
                    Theme:SetButtonActive(clanPanel.dipAuthBtn, isGM == true, "default")
                    Theme:AutoFitButton(clanPanel.dipAuthBtn, 120, 14, 235)
                end
            end
        end
    end
    if clanPanel.hierToolBar then
        clanPanel.hierToolBar:SetShown(clanRightView == "hierarchy")
        if clanRightView == "hierarchy" then
            local hierSig = curThemeKey .. ":" .. tostring(dipAuthSummary)
            if clanPanel._lastHierToolbarSig ~= hierSig then
                clanPanel._lastHierToolbarSig = hierSig
                if clanPanel.hierDipBtn then
                    Theme:SetButtonText(clanPanel.hierDipBtn, L["Diplomacy: %s"]:format(dipAuthSummary) .. "  v")
                    Theme:AutoFitButton(clanPanel.hierDipBtn, 130, 14, 240)
                end
                if clanPanel.hierRulesBtn then
                    Theme:SetButtonText(clanPanel.hierRulesBtn, L["Hierarchy Rules"] .. "  v")
                    Theme:AutoFitButton(clanPanel.hierRulesBtn, 110, 14, 190)
                end
                if clanPanel.hierAllyBtn then
                    Theme:AutoFitButton(clanPanel.hierAllyBtn, 72, 12, 130)
                end
            end
        end
    end

    if clanPanel.radarBtn then
        local eCount, aCount, sCount, totalCount = 0, 0, 0, 0
        if ns.Spotter and ns.Spotter.GetCounts then
            eCount, aCount, sCount, totalCount = ns.Spotter:GetCounts()
        end
        local spotEnabled = (ns.db and ns.db.settings and ns.db.settings.spotterEnabled == true) or (totalCount > 0)
        clanPanel.radarBtn:SetShown(spotEnabled)
        if spotEnabled then
            local radarSig = curThemeKey .. ":" .. (totalCount > 0 and ((eCount > 0 and "D:" or "P:") .. tostring(totalCount)) or "I")
            if clanPanel._lastRadarSig ~= radarSig then
                clanPanel._lastRadarSig = radarSig
                if totalCount > 0 then
                    Theme:SetButtonText(clanPanel.radarBtn, string.format("%s (%d)", L["Target Radar"], totalCount))
                    Theme:SetButtonActive(clanPanel.radarBtn, true, eCount > 0 and "danger" or "primary")
                else
                    Theme:SetButtonText(clanPanel.radarBtn, L["Target Radar"])
                    Theme:SetButtonActive(clanPanel.radarBtn, false, "default")
                end
                Theme:AutoFitButton(clanPanel.radarBtn, 96, 20, 165)
            end
        end
    end

    local peers = {}
    local scUsers, onlineTotal, totalPeersCount = 0, 0, 0
    local classCounts = {}
    if inGuild and ns.Clan then
        if ns.Clan.GetGuildRosterQuickStats then
            scUsers, onlineTotal, totalPeersCount = ns.Clan:GetGuildRosterQuickStats(classCounts)
        end
        if clanRightView == "peers" or clanRightView == "lfg" then
            local peerOpts = {
                statusFilter = clanPeerStatusFilter,
                rankFilter = clanPeerRankFilter,
                classFilter = clanPeerClassFilter,
                sortBy = clanPeerSortBy,
            }
            if clanPeerQuery ~= "" or clanPeerStatusFilter ~= "all" or clanPeerRankFilter ~= nil or clanPeerClassFilter ~= nil or clanPeerSortBy ~= "level_desc" then
                peers = ns.Clan:GetMergedGuildMembers(clanPeerQuery, peerOpts)
            else
                peers = ns.Clan:GetMergedGuildMembers("", { sortBy = "level_desc" })
            end
        else
            onlineTotal = info.onlineCount or onlineTotal
        end
    end
    if clanPanel.clanFilterBtn then
        local activeFilters = 0
        if clanPeerStatusFilter ~= "all" then activeFilters = activeFilters + 1 end
        if clanPeerRankFilter ~= nil then activeFilters = activeFilters + 1 end
        if clanPeerClassFilter ~= nil then activeFilters = activeFilters + 1 end
        if clanPeerSortBy ~= "level_desc" then activeFilters = activeFilters + 1 end
        clanPanel.clanFilterBtn._scActiveFilterCount = activeFilters
        Theme:SetIconToggle(clanPanel.clanFilterBtn, activeFilters > 0, { 0.96, 0.76, 0.22 })
    end

    if clanPanel.heroSummaryLbl and clanPanel.heroDetailLbl then
        if inGuild then
            local openEvents = ns.Clan and ns.Clan.GetEventsList and #(ns.Clan:GetEventsList("open")) or 0
            local calEvts = ns.Clan and ns.Clan.GetUpcomingCalendarEvents and #(ns.Clan:GetUpcomingCalendarEvents()) or 0
            local totalEvtHero = openEvents + calEvts
            local allies = ns.Clan and ns.Clan.GetDiplomacyList and #(ns.Clan:GetDiplomacyList("ALLY")) or 0
            local enemies = ns.Clan and ns.Clan.GetDiplomacyList and #(ns.Clan:GetDiplomacyList("ENEMY")) or 0
            local allyCfg = ns.Clan and ns.Clan.GetAllianceConfig and ns.Clan:GetAllianceConfig() or nil

            local sumParts = {
                ("|cff3fb950%s: %d/%d|r"):format(L["Online"], info.onlineCount or onlineTotal, info.totalCount or totalPeersCount),
                ("|cff58a6ffSC: %d|r"):format(scUsers),
                ("|cffffd200%s: %d|r"):format(L["Events"], totalEvtHero),
                ("|cff40d973%d %s|r / |cfff54747%d %s|r"):format(allies, L["ALLY"]:lower(), enemies, L["ENEMY"]:lower()),
            }
            if allyCfg and allyCfg.enabled and allyCfg.name and allyCfg.name ~= "" then
                table.insert(sumParts, ("|cff6ec1e4[%s: %s]|r"):format(L["Alliance"], allyCfg.name))
            end
            local remoteVer = ns.Clan and ns.Clan.latestRemoteVersion
            if remoteVer and Compat.CompareSemVer(remoteVer, ns.version or "0.0.0") > 0 then
                table.insert(sumParts, ("|cffffb833[%s v%s]|r"):format(L["Update Available"], remoteVer))
            end
            clanPanel.heroSummaryLbl:SetText(table.concat(sumParts, "  ·  "))
            if clanPanel.heroRankLbl then
                local selfRank = ns.Clan and ns.Clan.GetSelfGuildRank and ns.Clan:GetSelfGuildRank()
                if selfRank and selfRank.rankName and selfRank.rankName ~= "" then
                    local rCol = selfRank.isGuildLeader and "|cffffd200" or (selfRank.isOfficer and "|cff6ec1e4" or "|cff9da7b5")
                    clanPanel.heroRankLbl:SetText(rCol .. selfRank.rankName .. "|r")
                else
                    clanPanel.heroRankLbl:SetText("")
                end
            end

            local clsParts = {}
            for cf, cnt in pairs(classCounts) do
                local locClass = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cf]) or cf
                local cHex = Compat.ClassHex(cf)
                table.insert(clsParts, {
                    n = cnt,
                    fullTxt = ("%s%s (%d)|r"):format(cHex, locClass, cnt),
                    shortTxt = ("%s%s (%d)|r"):format(cHex, ShortClassLabel(locClass), cnt),
                })
            end
            table.sort(clsParts, function(a, b)
                if a.n ~= b.n then return a.n > b.n end
                return tostring(a.fullTxt or "") < tostring(b.fullTxt or "")
            end)
            clanPanel._onlineClassSummary = clsParts

            local cInfo = ns.Clan and ns.Clan.GetClanInfo and ns.Clan:GetClanInfo() or {}
            local detailParts = {}
            if cInfo.summary and cInfo.summary ~= "" then
                table.insert(detailParts, "|cffffd200" .. L["Focus"] .. ":|r " .. cInfo.summary)
            end
            if cInfo.schedule and cInfo.schedule ~= "" then
                table.insert(detailParts, cInfo.schedule)
            end
            if #detailParts == 0 then
                local fullCls, shortCls = {}, {}
                for i = 1, #clsParts do
                    fullCls[#fullCls + 1] = clsParts[i].fullTxt
                    shortCls[#shortCls + 1] = clsParts[i].shortTxt
                end
                if #fullCls > 0 then
                    clanPanel.heroDetailLbl:SetText(table.concat(fullCls, " · "))
                    local heroBar = clanPanel.heroDetailLbl:GetParent()
                    local availW = (heroBar and heroBar:GetWidth() or 0) - 18
                    if availW > 80 and (clanPanel.heroDetailLbl:GetStringWidth() or 0) > availW then
                        clanPanel.heroDetailLbl:SetText(table.concat(shortCls, " · "))
                    end
                else
                    clanPanel.heroDetailLbl:SetText("|cff8b949e" .. L["Click 'Guild Info' to configure shared guild focus and schedule."] .. "|r")
                end
            else
                clanPanel.heroDetailLbl:SetText(table.concat(detailParts, "  ·  "))
            end
        else
            clanPanel._onlineClassSummary = nil
            clanPanel.heroSummaryLbl:SetText("|cff8b949e" .. L["No guild"] .. "|r")
            clanPanel.heroDetailLbl:SetText("|cff8b949e" .. L["You are not in a guild. Guild features are disabled until you join a guild."] .. "|r")
            if clanPanel.heroRankLbl then
                clanPanel.heroRankLbl:SetText("")
            end
        end
    end

    local locked = ns.Clan and ns.Clan:IsMessagingLocked()
    local modeTag = syncEnabled and (locked and L["Locked"] or "SCentral1") or L["Local only"]
    clanPanel.syncStatus:SetText(string.format("[%s · %d]", modeTag, totalPeersCount))
    clanPanel.syncStatus:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])

    if ReflowClanPanel then
        ReflowClanPanel()
    end

    local isEvents = inGuild and (clanRightView == "events")
    clanPanel.eventsScroll.container:SetShown(isEvents)
    clanPanel.peersScroll.container:SetShown(not isEvents)

    if not inGuild and clanRightView ~= "prof" and clanRightView ~= "locks" then
        clanPanel.peersScroll:SetData({}, L["You are not in a guild. Guild features are disabled until you join a guild."], false)
        return
    end
    if UI and UI.MaybeShowGuildSyncPrompt then
        UI:MaybeShowGuildSyncPrompt(clanPanel)
    end

    if isEvents then
        if clanEventFilter == "calendar" then
            local calRows = {}
            if ns.Clan then
                ns.Clan:RefreshGameCalendar(false)
                calRows = ns.Clan:GetCombinedEventsList("calendar") or {}
            end
            clanPanel.eventsScroll:SetData(calRows, L["No upcoming guild calendar events found in the next 14 days."], false)
        else
            local events = ns.Clan and (ns.Clan.GetCombinedEventsList and ns.Clan:GetCombinedEventsList(clanEventFilter) or ns.Clan:GetEventsList(clanEventFilter)) or {}
            clanPanel.eventsScroll:SetData(events, L["No Clan event calls yet. Click '+ Event Call' to create one!"], false)
        end
    elseif clanRightView == "lfg" then
        if clanPanel._deferredClanLfgRefresh and clanPanel.peersScroll and clanPanel.peersScroll.container and clanPanel.peersScroll.container.IsMouseOver and clanPanel.peersScroll.container:IsMouseOver() then
            return
        end
        clanPanel._deferredClanLfgRefresh = false
        local lfgList = (ns.Clan and ns.Clan:GetClanLFGList(clanLfgQuery, clanLfgDungeonsOnly, clanLfgSourceFilter)) or {}
        clanPanel.peersScroll:SetData(lfgList, L["No active Clan LFG posts yet. Click '+ Clan LFG' or 'Share Queue/Key' to post!"], false)
    elseif clanRightView == "prof" then
        local profList = {}
        if ns.Clan and ns.Clan.GetProfessionsList then
            local rawList, counts = ns.Clan:GetProfessionsList(clanProfQuery, clanProfFilter, clanProfSourceFilter)
            clanProfCounts = counts or {}
            profList = rawList or {}
        end
        clanPanel.peersScroll:SetData(profList, L["No matching crafters found. Adjust filters or click '+ Prof' to set your own!"], false)
    elseif clanRightView == "locks" then
        local lockRows = {}
        local qLock = (type(clanProfQuery) == "string" and clanProfQuery ~= "") and clanProfQuery:lower() or nil
        local function LockMatchesQuery(...)
            if not qLock then return true end
            for i = 1, select("#", ...) do
                local v = select(i, ...)
                if type(v) == "string" and v:lower():find(qLock, 1, true) then
                    return true
                end
            end
            return false
        end
        if ns.Clan then
            if ns.Clan.RequestLockoutsRefresh then
                ns.Clan:RequestLockoutsRefresh(false)
            end
            local instStat = (ns.Group and ns.Group.GetHourlyInstanceStatus) and ns.Group:GetHourlyInstanceStatus() or nil
            if instStat then
                local usedH = instStat.used or 0
                local maxH = instStat.max or 5
                local title = "|cffffd200[" .. L["Instance Limit (1h): %d/%d"]:format(usedH, maxH) .. "]|r"
                local detail
                if usedH >= maxH and (instStat.nextSlotSecs or 0) > 0 and ns.Clan.FormatResetDuration then
                    detail = L["Next slot frees in %s"]:format(ns.Clan:FormatResetDuration(instStat.nextSlotSecs))
                else
                    detail = L["Available now (max 5 dungeons per hour)"]
                end
                if instStat.lastRun and instStat.lastRun.name and instStat.lastRun.name ~= "" then
                    detail = detail .. "  ·  " .. instStat.lastRun.name
                end
                if LockMatchesQuery(title, detail) then
                    table.insert(lockRows, {
                        _clanView = "locks",
                        _isInstanceCapRow = true,
                        statusColor = (usedH >= maxH) and "offline" or ((usedH >= maxH - 1) and "nearby" or "online"),
                        title = title,
                        detail = detail,
                    })
                end
            end
            if gameSum.premadeTitle and gameSum.premadeTitle ~= "" then
                local title = "|cff58a6ff[" .. L["Premade Group"] .. "]|r " .. gameSum.premadeTitle
                local detail = string.format(L["Applicants: %d"], gameSum.premadeApplicants or 0)
                if LockMatchesQuery(gameSum.premadeTitle, detail) then
                    table.insert(lockRows, {
                        _clanView = "locks",
                        statusColor = "online",
                        title = title,
                        detail = detail,
                    })
                end
            elseif gameSum.lfgQueued then
                local title = "|cff3fb950[" .. L["Dungeon Finder Queue"] .. "]|r " .. (gameSum.role or "DPS")
                local detail = L["Currently queued in official Group Finder"]
                if LockMatchesQuery(title, detail) then
                    table.insert(lockRows, {
                        _clanView = "locks",
                        statusColor = "online",
                        title = title,
                        detail = detail,
                    })
                end
            end
            local allLocks = (ns.Clan.GetAllLockouts and ns.Clan:GetAllLockouts()) or ns.Clan:GetSavedLockouts()
            for _, lk in ipairs(allLocks) do
                local resetTxt = (ns.Clan.FormatResetDuration and ns.Clan:FormatResetDuration(lk.reset or 0))
                    or (math.max(1, math.floor((lk.reset or 0) / 3600)) .. "h")
                local statusStr = lk.locked and L["Locked"] or L["Unlocked"]
                if lk.extended then statusStr = statusStr .. " (" .. L["Extended"] .. ")" end
                local cHex = Compat.ClassHex(lk.classFile)
                local whoBadge = lk.isAlt
                    and ("|cffffd24d[" .. L["Alt"] .. ":|r " .. cHex .. (lk.charName or "?") .. "|r|cffffd24d]|r ")
                    or (cHex .. (lk.charName or "") .. "|r  ")
                local typeBadge = lk.isRaid and ("|cffff8040[" .. L["Raid"] .. "]|r ") or ""
                local diffStr = (lk.difficultyName and lk.difficultyName ~= "") and (" |cff9da7b5[" .. lk.difficultyName .. "]|r") or ""
                local bossPart = ((lk.numEncounters or 0) > 0) and string.format("  ·  %d/%d %s", lk.encounterProgress or 0, lk.numEncounters or 0, L["Bosses"]) or ""
                local title = whoBadge .. typeBadge .. (lk.name or "?") .. diffStr
                local detail = string.format("%s%s  ·  %s %s", statusStr, bossPart, L["Resets in"], resetTxt)
                if LockMatchesQuery(lk.name, lk.charName, lk.difficultyName, statusStr) then
                    table.insert(lockRows, {
                        _clanView = "locks",
                        statusColor = lk.isAlt and "nearby" or (lk.locked and "offline" or "online"),
                        instanceName = lk.name,
                        charName = lk.charName,
                        title = title,
                        detail = detail,
                    })
                end
            end
        end
        clanPanel.peersScroll:SetData(lockRows, L["No active dungeon/raid lockouts or queues found."], false)
    elseif clanRightView == "diplomacy" then
        local allDipRows = (ns.Clan and ns.Clan:GetDiplomacyList(clanRightViewFilterDip)) or {}
        local qDip = Compat.Trim and Compat.Trim(UI._clanDipQuery or "") or ""
        local dipRows = allDipRows
        if qDip ~= "" then
            dipRows = {}
            for _, entry in ipairs(allDipRows) do
                if SafeTextMatches(qDip, entry.name, entry.reason, entry.addedBy, entry.faction, entry.stance) then
                    dipRows[#dipRows + 1] = entry
                end
            end
        end
        local dipEmpty = (qDip ~= "") and L["No entries match your filter."] or L["No guild diplomacy entries yet. Click '+ Add Guild' to tag Allies or Enemies cleanly."]
        clanPanel.peersScroll:SetData(dipRows, dipEmpty, false)
    elseif clanRightView == "hierarchy" then
        local rankRows = {}
        local rawRanks = (ns.Clan and ns.Clan.GetGuildRanks and ns.Clan:GetGuildRanks()) or {}
        local pol = (ns.Clan and ns.Clan.GetGuildHierarchyPolicy and ns.Clan:GetGuildHierarchyPolicy()) or {}
        local selfRank = (ns.Clan and ns.Clan.GetSelfGuildRank and ns.Clan:GetSelfGuildRank()) or {}
        local allyCfg = (ns.Clan and ns.Clan.GetAllianceConfig and ns.Clan:GetAllianceConfig()) or {}

        local function RankMatchesRule(rIdx, rName, mode, maxR)
            if rIdx == 0 then return true end
            if mode == "ALL" then return true end
            if mode == "RANK" then return rIdx <= (tonumber(maxR) or 0) end
            if mode == "OFFICERS" then
                if selfRank.rankIndex == rIdx then
                    return selfRank.isOfficer == true
                end
                local ln = type(rName) == "string" and rName:lower() or ""
                if ln:find("officer", 1, true) or ln:find("oficial", 1, true) or ln:find("leader", 1, true) or ln:find("lider", 1, true) then
                    return true
                end
                return rIdx <= 1
            end
            return false
        end

        for _, rk in ipairs(rawRanks) do
            local rIdx = rk.rankIndex or 0
            local hasDip = RankMatchesRule(rIdx, rk.name, pol.diplomacyMode, pol.diplomacyMaxRank)
            local hasInfo = RankMatchesRule(rIdx, rk.name, pol.infoMode, pol.infoMaxRank)
            local hasEvt = RankMatchesRule(rIdx, rk.name, pol.eventModMode, pol.eventModMaxRank)
            local hasAlly = (allyCfg.accessMode == "ALL") or (pol.allianceMinRank and pol.allianceMinRank >= 0 and rIdx <= pol.allianceMinRank) or (rIdx == 0)

            local badges = {}
            if rIdx == 0 then badges[#badges + 1] = "|cffffd200[" .. L["LEADER"] .. "]|r" end
            if hasDip then badges[#badges + 1] = "|cfff54747[" .. L["Diplomacy"] .. "]|r" end
            if hasInfo then badges[#badges + 1] = "|cff58a6ff[" .. L["Info"] .. "]|r" end
            if hasEvt then badges[#badges + 1] = "|cff40d973[" .. L["Events"] .. "]|r" end
            if hasAlly then badges[#badges + 1] = "|cff6ec1e4[" .. L["Alliance"] .. "]|r" end

            local isMeRank = (selfRank.rankIndex ~= nil and selfRank.rankIndex == rIdx)
            local nativeList = {}
            if isMeRank then
                if selfRank.canEditMOTD then nativeList[#nativeList + 1] = L["Edit MOTD"] end
                if selfRank.canEditGuildInfo then nativeList[#nativeList + 1] = L["Can Edit Guild Info"] end
                if selfRank.canEditOfficerNote then nativeList[#nativeList + 1] = L["Officer Notes"] end
                if selfRank.canInvite then nativeList[#nativeList + 1] = L["Can Invite"] end
                if selfRank.canPromote then nativeList[#nativeList + 1] = L["Can Promote"] end
                if selfRank.canDemote then nativeList[#nativeList + 1] = L["Can Demote"] end
                if selfRank.canEditCalendar then nativeList[#nativeList + 1] = L["Calendar Events"] end
            end

            local permSummary = (#badges > 0) and table.concat(badges, " ") or ""
            local nativeSummary = (#nativeList > 0) and table.concat(nativeList, " · ") or ""
            local subSummary = (nativeSummary ~= "") and (L["Native Rank"] .. ": " .. nativeSummary)
                or ((rIdx == 0) and L["Guild Leader"] or ((hasDip or hasInfo or hasEvt) and L["Leader & Game Officers"] or L["No permissions listed (Member rank)"]))

            table.insert(rankRows, {
                _clanView = "hierarchy",
                rankIndex = rIdx,
                rankOrder = rk.rankOrder,
                name = rk.name,
                totalMembers = rk.totalMembers or 0,
                onlineMembers = rk.onlineMembers or 0,
                isMyRank = isMeRank,
                hasAddonAuthority = (rIdx == 0) or hasDip or hasInfo or hasEvt,
                badgeText = (permSummary ~= "") and ("  " .. permSummary) or "",
                permSummary = permSummary,
                nativeSummary = nativeSummary,
                subSummary = subSummary,
            })
        end
        clanPanel.peersScroll:SetData(rankRows, L["Guild roster not loaded yet."], false)
    else
        clanPanel.peersScroll:SetData(peers, L["No online Guild members seen yet. Open Guild Roster or enable Clan Sync."], false)
    end
    end
end

function UI:MarkGuildSyncPromptAnswered()
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("guildSyncPromptAnswered", true)
    elseif ns.db and ns.db.settings then
        ns.db.settings.guildSyncPromptAnswered = true
    end
    if Theme and Theme.DismissNpcGuideSilently then
        Theme:DismissNpcGuideSilently("guild_sync_prompt")
    elseif ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("guild_sync_prompt")
    end
end

function UI:MaybeShowGuildSyncPrompt(panel)
    if not (IsInGuild and IsInGuild()) then
        return
    end
    if not (panel and panel.IsVisible and panel:IsVisible()) then
        return
    end
    local s = ns.db and ns.db.settings
    if not s then
        return
    end
    local answered = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("guildSyncPromptAnswered"))
        or (s.guildSyncPromptAnswered == true)
    if answered then
        return
    end
    if s.clanSync == true or s.guildChatFinder == true then
        self:MarkGuildSyncPromptAnswered()
        return
    end
    local themeRef = Theme or ns.Theme
    if not (themeRef and themeRef.QueueNpcIntervention) then
        return
    end
    if not panel._scGuildPromptHideHooked and panel.HookScript then
        panel._scGuildPromptHideHooked = true
        panel:HookScript("OnHide", function()
            local t = Theme or ns.Theme
            if t and t.DismissNpcGuideSilently then
                t:DismissNpcGuideSilently("guild_sync_prompt")
            end
        end)
    end
    local decided = false
    themeRef:QueueNpcIntervention({
        key = "guild_sync_prompt",
        title = L["Guild Sync & Group Alerts"],
        skipLabel = L["Keep Off"],
        midActionLabel = L["LFG Alerts Only"],
        doneLabel = L["Enable Sync + LFG"],
        showSkipOnLast = true,
        dropIfHiddenInQueue = true,
        defaultTarget = function()
            if not (panel and panel.IsVisible and panel:IsVisible()) then
                return nil
            end
            return (panel.statusBtn and panel.statusBtn.IsVisible and panel.statusBtn:IsVisible()) and panel.statusBtn or panel
        end,
        isStillValid = function()
            if not (IsInGuild and IsInGuild()) then
                return false
            end
            local curS = ns.db and ns.db.settings
            local done = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("guildSyncPromptAnswered"))
                or (curS and curS.guildSyncPromptAnswered == true)
            return (not done) and (curS ~= nil and curS.clanSync ~= true and curS.guildChatFinder ~= true)
        end,
        isAnchorVisible = function()
            return (IsInGuild and IsInGuild()) == true and (panel and panel.IsVisible and panel:IsVisible()) == true
        end,
        steps = {
            {
                title = L["Guild Addon Sync (Opt-In)"],
                tag = "|cff3fb950" .. L["Guild Sync & Group Alerts"] .. "|r",
                text = L["SocialCentral can share Guild status tags, events, and LFG calls with guildmates who use the addon, or passively watch Guild chat for LFM calls.\n|cff5c4a35Change anytime in My Status menu or Settings -> General & Tools.|r"],
                target = function()
                    if not (panel and panel.IsVisible and panel:IsVisible()) then
                        return nil
                    end
                    return (panel.statusBtn and panel.statusBtn.IsVisible and panel.statusBtn:IsVisible()) and panel.statusBtn or panel
                end,
            },
        },
        detailSteps = {
            {
                title = L["Full Guild Sync (Opt-In Only)"],
                tag = "|cff1d4ed8" .. L["Shared Guild Features"] .. "|r",
                text = L["Exclusively inside your Guild: shares live Status tags (LFM, Busy, Away), the Guild Events board with RSVPs, online guild recipe searches, and internal group calls."],
                target = function()
                    if not (panel and panel.IsVisible and panel:IsVisible()) then
                        return nil
                    end
                    return (panel.statusBtn and panel.statusBtn.IsVisible and panel.statusBtn:IsVisible()) and panel.statusBtn or panel
                end,
            },
            {
                title = L["LFG Alerts Only Mode"],
                tag = "|cff15803d" .. L["Zero Outgoing Traffic"] .. "|r",
                text = L["Prefer to only watch? Choose LFG Alerts Only to passively highlight LFM/LFG calls in normal Guild chat without sending any addon sync messages at all."],
                target = function()
                    if not (panel and panel.IsVisible and panel:IsVisible()) then
                        return nil
                    end
                    return (panel.statusBtn and panel.statusBtn.IsVisible and panel.statusBtn:IsVisible()) and panel.statusBtn or panel
                end,
            },
        },
        onSkip = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.clanSync = false
                curS.guildChatFinder = false
            end
            UI:MarkGuildSyncPromptAnswered()
            ns:Emit("SETTINGS_UPDATED")
            ns:Emit("CLAN_UPDATED")
        end,
        onMidAction = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.clanSync = false
                curS.guildChatFinder = true
            end
            UI:MarkGuildSyncPromptAnswered()
            ns:Emit("SETTINGS_UPDATED")
            ns:Emit("CLAN_UPDATED")
            UpdateClanPanel()
        end,
        onComplete = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.clanSync = true
                curS.guildChatFinder = true
            end
            UI:MarkGuildSyncPromptAnswered()
            if ns.Clan and ns.Clan.RequestClanSync and IsInGuild and IsInGuild() then
                ns.Clan:RequestClanSync()
            end
            ns:Emit("SETTINGS_UPDATED")
            ns:Emit("CLAN_UPDATED")
            UpdateClanPanel()
        end,
        onClose = function()
            if not decided then
                UI:MarkGuildSyncPromptAnswered()
            end
        end,
    })
end

local function SyncSubtreeChildren(visitFn, baseLvl, depth, ...)
    local n = select("#", ...)
    for i = 1, n do
        local child = select(i, ...)
        if child
            and not (child.IsForbidden and child:IsForbidden())
            and not child._scSkipLayerSync
            and not child._scIsInternalBtnLayer
            and not child._scIsInputBackdrop
        then
            if child.SetFrameLevel then
                local desired = math.min(9980, baseLvl + (child._scLevelOffset or 1))
                if (child:GetFrameLevel() or 0) ~= desired then
                    child:SetFrameLevel(desired)
                end
            end
            visitFn(child, depth)
        end
    end
end

local function SyncSubtreeButtonLayers(root, depth)
    depth = depth or 12
    if not root or depth <= 0
        or (root.IsForbidden and root:IsForbidden())
        or root._scSkipLayerSync
        or root._scIsInternalBtnLayer
        or root._scIsInputBackdrop
    then
        return
    end
    local baseLvl = math.max(1, math.min(9980, (root.GetFrameLevel and root:GetFrameLevel()) or 1))
    if (root._textLayer or root._blizzTabFrame) and Theme and Theme.SyncButtonLayers then
        Theme:SyncButtonLayers(root)
    end
    if root.clearBtn and root.clearBtn.SetFrameLevel then
        root.clearBtn._scLevelOffset = 4
        root.clearBtn:SetFrameLevel(math.min(9985, baseLvl + 4))
    end
    if root._scClearBtn and root._scClearBtn.SetFrameLevel then
        root._scClearBtn._scLevelOffset = 4
        root._scClearBtn:SetFrameLevel(math.min(9985, baseLvl + 4))
    end
    if root._scBg and root._scBg.SetFrameLevel then
        root._scBg:SetFrameLevel(math.max(0, baseLvl - 1))
    end
    if depth > 1 and root.GetChildren then
        SyncSubtreeChildren(SyncSubtreeButtonLayers, baseLvl, depth - 1, root:GetChildren())
    end
end

function UI:SyncFrameSectionLayers(targetContainer)
    if targetContainer then
        if targetContainer.header then
            SyncSubtreeButtonLayers(targetContainer.header, 12)
        end
        if targetContainer.content then
            SyncSubtreeButtonLayers(targetContainer.content, 12)
        end
        if not targetContainer.header and not targetContainer.content then
            SyncSubtreeButtonLayers(targetContainer, 12)
        end
        return
    end
    if not frame then
        return
    end
    local sections = { frame.header, frame.tabBar, frame.filterBar, frame.socialChipsBar, frame.watchBar, frame.content }
    for i = 1, #sections do
        local sec = sections[i]
        if sec and (not sec.IsShown or sec:IsShown()) then
            SyncSubtreeButtonLayers(sec, 12)
        end
    end
end

local function SyncClanCtxToolbarLayout(mainCard, guildHeroBar, ctxBar, activeBar)
    if not (mainCard and guildHeroBar and ctxBar) then
        return
    end
    local cardLvl = (mainCard.GetFrameLevel and mainCard:GetFrameLevel()) or 2
    ctxBar._scLevelOffset = 4
    if ctxBar._scAnchorHero ~= guildHeroBar then
        ctxBar._scAnchorHero = guildHeroBar
        ctxBar:ClearAllPoints()
        ctxBar:SetPoint("TOPLEFT", guildHeroBar, "BOTTOMLEFT", 2, -6)
        ctxBar:SetPoint("TOPRIGHT", guildHeroBar, "BOTTOMRIGHT", -2, -6)
    end
    if not ctxBar:IsShown() then
        ctxBar:Show()
    end
    if (ctxBar:GetFrameLevel() or 0) ~= (cardLvl + 4) then
        ctxBar:SetFrameLevel(cardLvl + 4)
    end
    if activeBar then
        activeBar._scLevelOffset = 2
        if activeBar._scAttachedCtx ~= ctxBar then
            activeBar._scAttachedCtx = ctxBar
            activeBar:ClearAllPoints()
            activeBar:SetAllPoints(ctxBar)
        end
        if (activeBar:GetFrameLevel() or 0) ~= (cardLvl + 6) then
            activeBar:SetFrameLevel(cardLvl + 6)
        end
        if not activeBar:IsShown() then
            activeBar:Show()
        end
        SyncSubtreeButtonLayers(activeBar, 6)
    end
end

local function CreateClanPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()

    -- 1. Top Native Stone Header Strip (aligns inside CommunitiesFrame _embeddedHeaderStone)
    local topHeader = CreateFrame("Frame", nil, panel)
    topHeader:SetHeight(26)

    local statusBtn = Theme:CreateButton(topHeader, 152, 22, L["My Status"] .. "  v", "default")
    Theme:AutoFitButton(statusBtn, 124, 16, 220)
    statusBtn:SetPoint("LEFT", 0, 0)
    themeTargets[#themeTargets + 1] = { btn = statusBtn, variant = "default" }
    statusBtn:SetScript("OnClick", function(self)
        if not ns.Clan then return end
        local bucket = ns.Store and ns.Store:GetClanScopeData() or { myTag = "NONE", myNote = "" }
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                local addChoice = root.CreateRadio or root.CreateCheckbox
                root:CreateTitle(L["Select Status Tag"])
                for _, item in ipairs(ns.Clan.STATUS_TAGS) do
                    local tagId = item.id
                    addChoice(root, TAG_LABELS[tagId] or tagId, function()
                        return bucket.myTag == tagId
                    end, function()
                        ns.Clan:SetMyStatus(tagId, bucket.myNote or "")
                    end)
                end
                root:CreateDivider()
                root:CreateButton(L["Clear Note / Custom Note"], function()
                    OpenClanNoteModal(bucket.myTag ~= "NONE" and bucket.myTag or "LFG", bucket.myNote or "")
                end)
                root:CreateButton(L["Guild Absence / Vacation..."], function()
                    UI:OpenClanAbsenceModal()
                end)
                root:CreateDivider()
                root:CreateCheckbox(L["Clan Sync"], function()
                    return ns.db and ns.db.settings and ns.db.settings.clanSync == true
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.clanSync = not ns.db.settings.clanSync
                        if UI.MarkGuildSyncPromptAnswered then
                            UI:MarkGuildSyncPromptAnswered()
                        end
                        UpdateClanPanel()
                    end
                end)
                root:CreateButton(L["Sync"], function()
                    if ns.Clan then
                        ns.Clan:RequestClanSync()
                        if ns.Clan.RequestAlliedEventsSync then
                            ns.Clan:RequestAlliedEventsSync()
                        end
                        if ns.Clan.RequestIntelSync and C_Timer and C_Timer.After then
                            C_Timer.After(5.2, function()
                                if ns.Clan and ns.db and ns.db.settings and ns.db.settings.clanSync
                                    and (not ns.Clan.isStoppedThisSession)
                                    and not (ns.Clan.IsMessagingLocked and ns.Clan:IsMessagingLocked())
                                then
                                    ns.Clan:RequestIntelSync()
                                end
                            end)
                        end
                        ns.Clan:RefreshGameCalendar(true)
                    end
                end)
                if ns.Clan and ns.Clan.CanManageAlliance and ns.Clan:CanManageAlliance() then
                    root:CreateButton(L["Alliance"], OpenAllianceManagementModal)
                end
            end)
        else
            OpenClanNoteModal(bucket.myTag, bucket.myNote)
        end
    end)

    statusBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOMLEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["My Status"], 1, 0.85, 0.25)
        GameTooltip:AddLine(L["Broadcasts your current activity tag (LFG, M+, Raid, PvP, etc.), optional short note, and Clan Sync toggle safely to guildmates using SocialCentral."], 0.86, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    statusBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local guildCounts = topHeader:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    guildCounts:SetJustifyH("RIGHT")
    guildCounts:SetWordWrap(false)
    guildCounts:SetPoint("RIGHT", -24, 0)
    guildCounts:SetPoint("LEFT", statusBtn, "RIGHT", 8, 0)

    -- 2. Bottom Minimalist Utility Bar (MOTD left, compact action buttons right, 1px top hairline rule)
    local bottomBar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    bottomBar:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 2, 2)
    bottomBar:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
    bottomBar:SetHeight(24)

    local bottomRule = bottomBar:CreateTexture(nil, "ARTWORK", nil, 1)
    bottomRule:SetHeight(1)
    bottomRule:SetPoint("TOPLEFT", bottomBar, "TOPLEFT", 2, 0)
    bottomRule:SetPoint("TOPRIGHT", bottomBar, "TOPRIGHT", -2, 0)
    bottomRule:SetColorTexture(0.45, 0.40, 0.30, 0.45)
    panel._bottomRule = bottomRule

    local radarBtn = Theme:CreateButton(bottomBar, 110, 20, L["Target Radar"], "default")
    Theme:AutoFitButton(radarBtn, 96, 20, 165)
    radarBtn:SetScript("OnClick", function()
        if ns.SpotterHUD and ns.SpotterHUD.Toggle then
            ns.SpotterHUD:Toggle()
        end
    end)
    radarBtn:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["Target Radar"], 1, 1, 1)
            local eCount, aCount, sCount, totalCount, _, wCount, fCount, bCount = 0, 0, 0, 0, 0, 0, 0, 0
            if ns.Spotter and ns.Spotter.GetCounts then
                eCount, aCount, sCount, totalCount, _, wCount, fCount, bCount = ns.Spotter:GetCounts()
            end
            if totalCount > 0 then
                GameTooltip:AddLine(string.format("|cfff54747%s: %d|r  |cff40d973%s: %d|r  |cff59c7ff%s: %d|r  |cffffa633%s: %d|r  |cffe0388f%s: %d|r  |cfffacc3d%s: %d|r",
                    L["ENEMY"], eCount, L["ALLY"], aCount, L["FRIEND"], fCount or 0, L["WATCHLIST"], wCount or 0, L["BLOCKED"], bCount or 0, L["Clan"], sCount), 1, 1, 1, true)
            else
                GameTooltip:AddLine(L["No targets currently detected."], 0.7, 0.7, 0.7)
            end
            GameTooltip:AddLine(L["Click this button or type '/sc radar' to show or hide the floating radar."], 0.6, 0.8, 1.0, true)
            GameTooltip:Show()
        end
    end)
    radarBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = radarBtn, variant = "default" }

    local clanInfoBtn = Theme:CreateButton(bottomBar, 102, 20, L["Clan Info"], "default")
    Theme:AutoFitButton(clanInfoBtn, 90, 20, 168)
    clanInfoBtn:SetScript("OnClick", function()
        OpenClanInfoModal()
    end)
    clanInfoBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Clan Info"], 1, 0.85, 0.25)
        GameTooltip:AddLine(L["Click 'Clan Info' to view or edit your guild's shared management card and configure whether Officers or All Members can edit it."], 0.86, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    clanInfoBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = clanInfoBtn, variant = "default" }

    local syncStatus = bottomBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    syncStatus:SetPoint("LEFT", bottomBar, "LEFT", 6, -1)
    syncStatus:SetJustifyH("LEFT")
    syncStatus:SetWordWrap(false)

    local guildMotd = bottomBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    guildMotd:SetPoint("LEFT", syncStatus, "RIGHT", 8, 0)
    guildMotd:SetJustifyH("LEFT")
    guildMotd:SetWordWrap(false)

    local motdHover = CreateFrame("Frame", nil, bottomBar)
    motdHover:SetPoint("TOPLEFT", guildMotd, "TOPLEFT", 0, 2)
    motdHover:SetPoint("BOTTOMRIGHT", guildMotd, "BOTTOMRIGHT", 0, -2)
    motdHover:EnableMouse(true)
    motdHover:SetScript("OnEnter", function(selfFrm)
        local txt = guildMotd:GetText()
        if GameTooltip and txt and txt ~= "" then
            GameTooltip:SetOwner(selfFrm, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(txt, 1, 0.92, 0.65, true)
            GameTooltip:Show()
        end
    end)
    motdHover:SetScript("OnLeave", function(selfFrm)
        if GameTooltip and GameTooltip:IsOwned(selfFrm) then GameTooltip:Hide() end
    end)

    -- 3. Left Clean Navigation Rail (1px vertical edge instead of nested box border)
    local sidebar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    sidebar:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -30)
    sidebar:SetPoint("BOTTOMLEFT", bottomBar, "TOPLEFT", 0, 4)
    sidebar:SetWidth(160)

    local sidebarEdge = sidebar:CreateTexture(nil, "ARTWORK", nil, 1)
    sidebarEdge:SetWidth(1)
    sidebarEdge:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, -2)
    sidebarEdge:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 2)
    sidebarEdge:SetColorTexture(0.45, 0.40, 0.30, 0.45)
    panel._sidebarEdge = sidebarEdge

    local guildHead = CreateFrame("Frame", nil, sidebar)
    guildHead:SetPoint("TOPLEFT", 6, -4)
    guildHead:SetPoint("TOPRIGHT", -6, -4)
    guildHead:SetHeight(22)

    local guildName = guildHead:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    guildName:SetPoint("LEFT", 2, 0)
    guildName:SetPoint("RIGHT", guildHead, "RIGHT", -2, 0)
    guildName:SetJustifyH("LEFT")
    guildName:SetWordWrap(false)

    local motdEditBtn = Theme:CreateButton(guildHead, 22, 20, "", "default")
    Theme:ConfigureIconButton(motdEditBtn, 22, 20, "Interface\\Icons\\INV_Misc_Note_01", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        color = { 1.0, 0.85, 0.35 },
        title = L["Edit MOTD"],
    })
    motdEditBtn:SetPoint("RIGHT", 0, 0)
    motdEditBtn:SetScript("OnClick", OpenMotdModal)
    themeTargets[#themeTargets + 1] = { btn = motdEditBtn, variant = "default" }
    motdEditBtn:Hide()

    local sidebarDiv = sidebar:CreateTexture(nil, "ARTWORK")
    sidebarDiv:SetHeight(1)
    sidebarDiv:SetPoint("TOPLEFT", guildHead, "BOTTOMLEFT", 0, -4)
    sidebarDiv:SetPoint("TOPRIGHT", guildHead, "BOTTOMRIGHT", 0, -4)
    sidebarDiv:SetTexture("Interface\\Buttons\\WHITE8X8")
    sidebarDiv:SetVertexColor(0.35, 0.30, 0.22, 0.65)
    panel._sidebarDiv = sidebarDiv

    local navDefs = {
        { id = "peers", label = L["Roster"], icon = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon" },
        { id = "events", label = L["Events & Calendar"], icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
        { id = "diplomacy", label = L["Diplomacy"], icon = "Interface\\Icons\\Ability_DualWield" },
        { id = "prof", label = L["Professions & Locks"], icon = "Interface\\Icons\\Trade_BlackSmithing" },
        { id = "hierarchy", label = L["Hierarchy"], icon = "Interface\\Icons\\INV_Crown_01" },
    }
    local prevNav = sidebarDiv
    for _, nd in ipairs(navDefs) do
        local nb = Theme:CreateButton(sidebar, 158, 28, nd.label, "nav")
        if nd.icon and (nb._textLayer or nb).CreateTexture then
            local navIco = (nb._textLayer or nb):CreateTexture(nil, "OVERLAY", nil, 2)
            navIco:SetSize(14, 14)
            navIco:SetPoint("LEFT", nb, "LEFT", 9, 0)
            navIco:SetTexture(nd.icon)
            if not nd.icon:find("UI-Toast", 1, true) then
                navIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            nb._scNavIcon = navIco
            Theme:StyleButton(nb, "nav")
        end
        nb:SetPoint("TOPLEFT", prevNav, "BOTTOMLEFT", 0, (prevNav == sidebarDiv) and -8 or -4)
        nb:SetPoint("TOPRIGHT", prevNav, "BOTTOMRIGHT", 0, (prevNav == sidebarDiv) and -8 or -4)
        nb:SetScript("OnClick", function()
            clanRightView = nd.id
            UpdateClanPanel()
        end)
        clanRightViewButtons[nd.id] = nb
        themeTargets[#themeTargets + 1] = { btn = nb, variant = "nav" }
        prevNav = nb
    end

    local openLfgFinderBtn = Theme:CreateButton(sidebar, 178, 26, "+ " .. L["Clans & Allies LFG"], "primary")
    openLfgFinderBtn:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 8, 8)
    openLfgFinderBtn:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -8, 8)
    openLfgFinderBtn:SetScript("OnClick", function()
        if ns.LFGFrameTab then
            ns.LFGFrameTab.viewMode = "browse"
            ns.LFGFrameTab.sourceFilter = "TRUSTED"
            ns.LFGFrameTab._hasSearchedThisSession = true
            if ns.LFGFrameTab.SaveBrowseFilters then
                ns.LFGFrameTab:SaveBrowseFilters()
            end
        end
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombat and ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule("lfg")
        else
            UI:OpenGroupBrowseView()
        end
    end)
    openLfgFinderBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Clans & Allies LFG"], 1, 0.9, 0.55, true)
        GameTooltip:AddLine(L["Opens the Group Finder filtered to guildmates and allied guilds."], 0.85, 0.88, 0.94, true)
        GameTooltip:Show()
    end)
    openLfgFinderBtn:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = openLfgFinderBtn, variant = "primary" }

    -- 4. Right Main Content Area (flat borderless host; inner scroll lists frame themselves)
    local mainCard = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    mainCard:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 6, 0)
    mainCard:SetPoint("BOTTOMRIGHT", bottomBar, "TOPRIGHT", 0, 4)

    -- 4.0) Compact Guild Overview Strip (flat layout with 1px hairline bottom rule)
    local guildHeroBar = CreateFrame("Frame", nil, mainCard, "BackdropTemplate")
    guildHeroBar:SetPoint("TOPLEFT", 2, -2)
    guildHeroBar:SetPoint("TOPRIGHT", -2, -2)
    guildHeroBar:SetHeight(36)

    local heroRankLbl = guildHeroBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heroRankLbl:SetPoint("TOPRIGHT", -4, -4)
    heroRankLbl:SetJustifyH("RIGHT")
    heroRankLbl:SetWordWrap(false)

    local heroSummaryLbl = guildHeroBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heroSummaryLbl:SetPoint("TOPLEFT", 4, -4)
    heroSummaryLbl:SetPoint("RIGHT", heroRankLbl, "LEFT", -8, 0)
    heroSummaryLbl:SetJustifyH("LEFT")
    heroSummaryLbl:SetWordWrap(false)

    local heroBottomSep = guildHeroBar:CreateTexture(nil, "ARTWORK", nil, 1)
    heroBottomSep:SetHeight(1)
    heroBottomSep:SetPoint("BOTTOMLEFT", guildHeroBar, "BOTTOMLEFT", 2, 0)
    heroBottomSep:SetPoint("BOTTOMRIGHT", guildHeroBar, "BOTTOMRIGHT", -2, 0)
    heroBottomSep:SetColorTexture(0.45, 0.40, 0.30, 0.40)
    panel._heroBottomSep = heroBottomSep

    local heroDetailLbl = guildHeroBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    heroDetailLbl:SetPoint("BOTTOMLEFT", 4, 5)
    heroDetailLbl:SetPoint("BOTTOMRIGHT", -4, 5)
    heroDetailLbl:SetJustifyH("LEFT")
    heroDetailLbl:SetWordWrap(false)

    guildHeroBar:EnableMouse(true)
    guildHeroBar:SetScript("OnEnter", function(selfHero)
        local gInfo = ns.Store and ns.Store.guildInfo or {}
        if not (gInfo.inGuild and GameTooltip) then return end
        local cInfo = ns.Clan and ns.Clan.GetClanInfo and ns.Clan:GetClanInfo() or {}
        GameTooltip:SetOwner(selfHero, "ANCHOR_BOTTOM")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("<" .. (gInfo.name or L["Guild"]) .. ">", 1.0, 0.82, 0.0)
        if gInfo.motd and gInfo.motd ~= "" then
            GameTooltip:AddLine(L["MOTD"] .. ": " .. gInfo.motd, 0.90, 0.92, 0.95, true)
        end
        if cInfo.summary and cInfo.summary ~= "" then
            GameTooltip:AddDoubleLine(L["Focus"], cInfo.summary, 0.72, 0.78, 0.86, 1, 1, 1)
        end
        if cInfo.schedule and cInfo.schedule ~= "" then
            GameTooltip:AddDoubleLine(L["Schedule"], cInfo.schedule, 0.72, 0.78, 0.86, 0.65, 0.90, 1.0)
        end
        if cInfo.contacts and cInfo.contacts ~= "" then
            GameTooltip:AddDoubleLine(L["Contacts"], cInfo.contacts, 0.72, 0.78, 0.86, 0.45, 0.90, 0.55)
        end
        if cInfo.rules and cInfo.rules ~= "" then
            GameTooltip:AddLine(cInfo.rules, 0.80, 0.84, 0.90, true)
        end
        if clanPanel and clanPanel._onlineClassSummary and #clanPanel._onlineClassSummary > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Classes Online"], 1.0, 0.82, 0.0)
            local clsLine = {}
            for _, entry in ipairs(clanPanel._onlineClassSummary) do
                clsLine[#clsLine + 1] = entry.fullTxt
            end
            GameTooltip:AddLine(table.concat(clsLine, " · "), 0.90, 0.92, 0.95, true)
        end
        GameTooltip:Show()
    end)
    guildHeroBar:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local ctxBar = CreateFrame("Frame", nil, mainCard)
    ctxBar:SetPoint("TOPLEFT", guildHeroBar, "BOTTOMLEFT", 2, -6)
    ctxBar:SetPoint("TOPRIGHT", guildHeroBar, "BOTTOMRIGHT", -2, -6)
    ctxBar:SetHeight(24)

    -- 4a) Roster contextual toolbar (Search + Guild Invite + Sync)
    local peersToolBar = CreateFrame("Frame", nil, ctxBar)
    peersToolBar:SetAllPoints()

    local peerSearch = Theme:CreateEditBox(peersToolBar, {
        width = 136,
        height = 22,
        placeholder = L["Search guild members..."],
        clearButton = true,
        searchIcon = true,
    })
    peerSearch:SetPoint("LEFT", 0, 0)
    peerSearch:HookScript("OnTextChanged", function(selfBox)
        local q = selfBox:GetText() or ""
        if q == clanPeerQuery then return end
        clanPeerQuery = q
        if C_Timer and C_Timer.After then
            local seq = (selfBox._scSearchSeq or 0) + 1
            selfBox._scSearchSeq = seq
            C_Timer.After(0.10, function()
                if selfBox._scSearchSeq == seq then
                    UpdateClanPanel()
                end
            end)
        else
            UpdateClanPanel()
        end
    end)

    local peersHelp = AddHelp(
        topHeader,
        topHeader,
        L["Help: Clan Game Info"],
        L["Centralizes Online Guild Roster (Rank/Zone/Note + Favorite/Good/Avoid filters), Events, searchable Guild Diplomacy (Allies & Enemies), Guild Crafters, and Saved Lockouts."],
        L["Type a name, class, rank, or zone to filter the roster, right-click members for Watchlist/Favorites/Avoid/Alliance controls, or switch views in the sidebar."],
        "RIGHT",
        "RIGHT",
        -2,
        0,
        {
            target = function() return clanPanel and clanPanel.ctxBar or peersToolBar end,
            steps = {
                {
                    title = L["Guild Hub Navigation"],
                    tag = "1/4 · " .. L["Guild"],
                    text = L["Sidebar switches Roster, Events, Diplomacy, Professions/Locks & Hierarchy."],
                    target = function() return sidebar end,
                },
                {
                    title = L["Help: Clan Game Info"],
                    tag = "2/4 · " .. L["Roster & Status"],
                    text = L["Filter roster by status, Favorites/Good/Avoid, search Diplomacy guilds, or set Alliance & status tags."],
                    target = function() return clanPanel and clanPanel.ctxBar or peersToolBar end,
                },
                {
                    title = L["Help: Guild Hierarchy & Permissions"],
                    tag = "3/4 · " .. L["Diplomacy"] .. " & " .. L["Professions"],
                    text = L["Configure Allied/Enemy guilds, rank delegation, crafter recipe searches, and dungeon/raid lockouts."],
                    target = function() return clanPanel and clanPanel.guildHeroBar or topHeader end,
                },
                {
                    title = L["Spotter Radar & Guild Info"],
                    tag = "4/4 · " .. L["Radar & Info"],
                    text = L["Toggle Target Radar, edit shared Guild card, and check sync status."],
                    target = function() return bottomBar end,
                },
            },
        }
    )
    if peersHelp then
        guildCounts:ClearAllPoints()
        guildCounts:SetPoint("RIGHT", peersHelp, "LEFT", -6, 0)
        guildCounts:SetPoint("LEFT", statusBtn, "RIGHT", 8, 0)
    end
    if frame then
        frame._scTabHelpBtns = frame._scTabHelpBtns or {}
        frame._scTabHelpBtns.clan = peersHelp
    end

    local guildInviteBtn = Theme:CreateButton(peersToolBar, 26, 22, "", "primary")
    Theme:ConfigureIconButton(guildInviteBtn, 26, 22, "Interface\\PaperDollInfoFrame\\Character-Plus", {
        size = 16,
        color = { 0.45, 0.95, 0.55 },
    })
    guildInviteBtn:SetPoint("RIGHT", peersToolBar, "RIGHT", 0, 0)
    if guildInviteBtn.SetMotionScriptsWhileDisabled then
        guildInviteBtn:SetMotionScriptsWhileDisabled(true)
    end
    guildInviteBtn:SetScript("OnClick", function()
        OpenGuildInviteModal()
    end)
    guildInviteBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Guild Invite"], 1, 0.85, 0.25)
        if not selfBtn._scInGuild then
            GameTooltip:AddLine(L["You must be in a guild to invite members."], 0.9, 0.45, 0.45, true)
        elseif selfBtn._scCanInvite then
            GameTooltip:AddLine(L["Generates a safe /ginvite command to copy into chat (Blizzard restricts addons from sending guild invites directly)."], 0.9, 0.92, 0.95, true)
        else
            GameTooltip:AddLine(L["No permission to invite (%s). Only authorized guild ranks can invite new members."]:format(selfBtn._scRankLabel or L["Member"]), 0.95, 0.45, 0.45, true)
        end
        GameTooltip:Show()
    end)
    guildInviteBtn:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = guildInviteBtn, variant = "primary" }

    local historyBtn = Theme:CreateButton(peersToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(historyBtn, 24, 22, "Interface\\Icons\\INV_Misc_PocketWatch_01", {
        size = 16,
        title = L["Guild Roster History"],
        desc = L["Shows recent guild joins, leaves, and rank changes observed on your character."],
    })
    historyBtn:SetScript("OnClick", function()
        if UI.OpenGuildRosterHistoryModal then
            UI:OpenGuildRosterHistoryModal()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = historyBtn, variant = "default" }
    historyBtn:ClearAllPoints()
    historyBtn:SetPoint("RIGHT", guildInviteBtn, "LEFT", -4, 0)

    local clanFilterBtn = Theme:CreateButton(peersToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(clanFilterBtn, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
        size = 16,
        toggle = true,
        active = false,
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function(selfBtn)
            local n = selfBtn and selfBtn._scActiveFilterCount or 0
            local ttl = L["Filters"] .. (n > 0 and (" (" .. tostring(n) .. ")") or "")
            return ttl, L["Presence / Status"] .. " · " .. L["Rank"] .. " · " .. L["Class"]
        end,
    })
    clanFilterBtn:SetPoint("RIGHT", historyBtn, "LEFT", -4, 0)
    clanFilterBtn:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu and ns.Clan) then return end
        local ranks = ns.Clan.GetGuildRanks and ns.Clan:GetGuildRanks() or {}
        local classes = ns.Clan.GetGuildPresentClasses and ns.Clan:GetGuildPresentClasses() or {}
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["Presence / Status"])
            for _, opt in ipairs({
                { id = "all", label = L["All"] },
                { id = "online", label = L["Online Only"] },
                { id = "offline", label = L["Offline Only"] },
                { id = "fav", label = L["Favorites"] },
                { id = "good", label = L["Good Partner (+)"] },
                { id = "avoid", label = L["Avoid List"] },
                { id = "inactive30", label = L["Inactive > 30d"] },
                { id = "inactive60", label = L["Inactive > 60d"] },
                { id = "inactive90", label = L["Inactive > 90d"] },
                { id = "sc", label = L["Has Addon [SC]"] },
                { id = "lfg", label = L["Active Status (LFG)"] },
            }) do
                local sid = opt.id
                root:CreateRadio(opt.label, function()
                    return clanPeerStatusFilter == sid
                end, function()
                    clanPeerStatusFilter = sid
                    UpdateClanPanel()
                end)
            end

            root:CreateDivider()
            local rankSub = root:CreateButton(L["Rank"])
            if rankSub and rankSub.CreateRadio then
                rankSub:CreateRadio(L["All Ranks"], function()
                    return clanPeerRankFilter == nil
                end, function()
                    clanPeerRankFilter = nil
                    UpdateClanPanel()
                end)
                for _, rk in ipairs(ranks) do
                    local rIdx = rk.rankIndex
                    local rLabel = string.format("#%d %s (%d)", rIdx, rk.name, rk.totalMembers or 0)
                    rankSub:CreateRadio(rLabel, function()
                        return clanPeerRankFilter == rIdx
                    end, function()
                        clanPeerRankFilter = rIdx
                        UpdateClanPanel()
                    end)
                end
            end

            if #classes > 0 then
                local clsSub = root:CreateButton(L["Class"])
                if clsSub and clsSub.CreateRadio then
                    clsSub:CreateRadio(L["All Classes"], function()
                        return clanPeerClassFilter == nil
                    end, function()
                        clanPeerClassFilter = nil
                        UpdateClanPanel()
                    end)
                    for _, cl in ipairs(classes) do
                        local cid = cl.id
                        clsSub:CreateRadio(Compat.ClassHex(cid) .. cl.label .. "|r", function()
                            return clanPeerClassFilter == cid
                        end, function()
                            clanPeerClassFilter = cid
                            UpdateClanPanel()
                        end)
                    end
                end
            end

            local sortSub = root:CreateButton(L["Sort Order"])
            if sortSub and sortSub.CreateRadio then
                for _, sopt in ipairs({
                    { id = "level_desc", label = L["Sort: Level (High-Low)"] },
                    { id = "rank", label = L["Sort: Rank"] },
                    { id = "name", label = L["Sort: Name"] },
                    { id = "zone", label = L["Sort: Zone"] },
                }) do
                    local sId = sopt.id
                    sortSub:CreateRadio(sopt.label, function()
                        return clanPeerSortBy == sId
                    end, function()
                        clanPeerSortBy = sId
                        UpdateClanPanel()
                    end)
                end
            end

            if clanPeerStatusFilter ~= "all" or clanPeerRankFilter ~= nil or clanPeerClassFilter ~= nil or clanPeerSortBy ~= "level_desc" or clanPeerQuery ~= "" then
                root:CreateDivider()
                root:CreateButton(L["Clear Filters"], function()
                    clanPeerStatusFilter = "all"
                    clanPeerRankFilter = nil
                    clanPeerClassFilter = nil
                    clanPeerSortBy = "level_desc"
                    clanPeerQuery = ""
                    if clanPanel and clanPanel.peerSearch and clanPanel.peerSearch.SetText then
                        clanPanel.peerSearch:SetText("")
                    end
                    UpdateClanPanel()
                end)
            end
            root:CreateDivider()
            root:CreateButton(L["Export Roster (CSV)..."], function()
                if UI.OpenGuildRosterCsvExport then
                    UI:OpenGuildRosterCsvExport()
                end
            end)
        end)
    end)
    themeTargets[#themeTargets + 1] = { btn = clanFilterBtn, variant = "default" }

    -- 4b) Events contextual toolbar (1 filter dropdown + 1 primary button)
    local eventsToolBar = CreateFrame("Frame", nil, ctxBar)
    eventsToolBar:SetAllPoints()
    eventsToolBar:Hide()

    local evtFilterBtn = Theme:CreateButton(eventsToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(evtFilterBtn, 24, 22, "Interface\\Icons\\INV_Misc_PocketWatch_01", {
        size = 14,
        toggle = true,
        active = (clanEventFilter ~= "all"),
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local evtLabels = {
                all = L["All"],
                guild = L["My Guild Only"],
                allied = L["Allied Guilds Only"],
                open = L["Open Only"],
                need_tank = L["Need T"],
                need_heal = L["Need H"],
                calendar = L["Calendar"],
            }
            return L["Filters"] .. ": " .. (evtLabels[clanEventFilter] or L["All"])
        end,
    })
    evtFilterBtn:SetScript("OnClick", function(self)
        local evtFilters = {
            { id = "all", label = L["All"] },
            { id = "guild", label = L["My Guild Only"] },
            { id = "allied", label = L["Allied Guilds Only"] },
            { id = "open", label = L["Open Only"] },
            { id = "need_tank", label = L["Need T"] },
            { id = "need_heal", label = L["Need H"] },
            { id = "calendar", label = L["Calendar"] },
        }
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                for _, ef in ipairs(evtFilters) do
                    root:CreateRadio(ef.label, function()
                        return clanEventFilter == ef.id
                    end, function()
                        clanEventFilter = ef.id
                        UpdateClanPanel()
                    end)
                end
                root:CreateDivider()
                root:CreateButton(L["WoW Calendar"], function()
                    OpenCopyModal(
                        "/calendar",
                        L["Copy /calendar Command (Ctrl+C)"],
                        L["Blizzard protects direct opening of the Calendar panel from addons. Copy '/calendar' below or click the Calendar icon on your Minimap."]
                    )
                end)
            end)
        else
            local nextIdx = 1
            for i, ef in ipairs(evtFilters) do
                if ef.id == clanEventFilter then nextIdx = (i % #evtFilters) + 1; break end
            end
            clanEventFilter = evtFilters[nextIdx].id
            UpdateClanPanel()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = evtFilterBtn, variant = "default" }

    local evtAllyBtn = Theme:CreateButton(eventsToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(evtAllyBtn, 24, 22, "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", {
        size = 16,
        toggle = true,
        active = false,
        activeColor = { 0.28, 0.88, 0.45 },
        tooltipFn = function()
            local allAllies = (ns.Clan and ns.Clan.GetDiplomacyList and ns.Clan:GetDiplomacyList("ALLY")) or {}
            local mutAllies = (ns.Clan and ns.Clan.GetMutuallyAuthorizedAlliedGuilds and ns.Clan:GetMutuallyAuthorizedAlliedGuilds()) or {}
            return L["Allies (%d/%d)"]:format(#mutAllies, #allAllies), L["Allied Guild Shared Events"]
        end,
    })
    evtAllyBtn:SetScript("OnClick", function(self)
        if not (MenuUtil and MenuUtil.CreateContextMenu and ns.Clan) then
            clanRightView = "diplomacy"
            UpdateClanPanel()
            return
        end
        local allies = (ns.Clan.GetDiplomacyList and ns.Clan:GetDiplomacyList("ALLY")) or {}
        local canShare, authSum = false, L["Guild Leader Only"]
        if ns.Clan.CanManageAlliedEventSharing then
            canShare, authSum = ns.Clan:CanManageAlliedEventSharing()
        end
        MenuUtil.CreateContextMenu(self, function(_, root)
            if root.SetScrollMode then
                root:SetScrollMode(280)
            end
            root:CreateTitle(L["Allied Guild Shared Events"])
            root:CreateTitle("|cff9da7b5" .. L["Requires approval in BOTH guilds (%s)"]:format(authSum) .. "|r")
            root:CreateDivider()
            if #allies == 0 then
                root:CreateTitle("|cff8b949e" .. L["No Allied Guilds registered yet."] .. "|r")
            else
                for _, ally in ipairs(allies) do
                    local aName = ally.name or ally.key or "?"
                    local st = ns.Clan:GetAlliedEventShareState(aName)
                    local statusTag = st.mutual and ("|cff40d973[" .. L["Mutual"] .. "]|r")
                        or (st.myApproved and ("|cffffd24d[" .. L["Awaiting Ally"] .. "]|r")
                        or (st.peerApproved and ("|cff58a6ff[" .. L["Ally Requested"] .. "]|r")
                        or ("|cff8b949e[" .. L["Off"] .. "]|r")))
                    local rowLabel = "<" .. aName .. ">  " .. statusTag
                    if canShare then
                        root:CreateCheckbox(rowLabel, function()
                            return ns.Clan:GetAlliedEventShareState(aName).myApproved == true
                        end, function()
                            local cur = ns.Clan:GetAlliedEventShareState(aName).myApproved == true
                            ns.Clan:SetAlliedEventSharing(aName, not cur)
                        end)
                    else
                        root:CreateTitle(rowLabel)
                    end
                end
            end
            root:CreateDivider()
            root:CreateButton(L["Sync Allied Events Now"], function()
                if ns.Clan and ns.Clan.RequestAlliedEventsSync then
                    ns.Clan:RequestAlliedEventsSync()
                end
                UpdateClanPanel()
            end)
            root:CreateButton(L["Open Guild Diplomacy"], function()
                clanRightView = "diplomacy"
                UpdateClanPanel()
            end)
            root:CreateButton(L["Hierarchy & Ranks"], function()
                clanRightView = "hierarchy"
                UpdateClanPanel()
            end)
        end)
    end)
    themeTargets[#themeTargets + 1] = { btn = evtAllyBtn, variant = "default" }

    local newEventBtn = Theme:CreateButton(eventsToolBar, 26, 22, "", "primary")
    Theme:ConfigureIconButton(newEventBtn, 26, 22, "Interface\\PaperDollInfoFrame\\Character-Plus", {
        size = 14,
        color = { 0.45, 0.95, 0.55 },
        title = L["+ Event Call"],
        desc = L["Creates guild-wide group calls for Dungeons, M+, Raids, World Bosses, or PvP where guildmates sign up as Tank, Healer, DPS, or Maybe."],
    })
    newEventBtn:SetScript("OnClick", function() OpenEventModal() end)
    themeTargets[#themeTargets + 1] = { btn = newEventBtn, variant = "primary" }

    local pollsBtn = Theme:CreateButton(eventsToolBar, 26, 22, "", "default")
    Theme:ConfigureIconButton(pollsBtn, 26, 22, "Interface\\Icons\\INV_Misc_Note_06", {
        size = 14,
        title = L["Guild Polls & Voting"],
        desc = L["Vote on active Guild Polls or create a new poll for your guildmates."],
    })
    pollsBtn:SetScript("OnClick", function() UI:OpenGuildPollsModal() end)
    themeTargets[#themeTargets + 1] = { btn = pollsBtn, variant = "default" }

    -- 4c) Diplomacy contextual toolbar (1 filter/sync dropdown + 1 primary button)
    local dipToolBar = CreateFrame("Frame", nil, ctxBar)
    dipToolBar:SetAllPoints()
    dipToolBar:Hide()

    local dipFilterBtn = Theme:CreateButton(dipToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(dipFilterBtn, 24, 22, "Interface\\Icons\\Ability_DualWield", {
        size = 14,
        toggle = true,
        active = (clanRightViewFilterDip ~= "all"),
        activeColor = { 0.28, 0.88, 0.45 },
        tooltipFn = function()
            local fltLbl = clanRightViewFilterDip == "ENEMY" and L["Filter: Enemy"]
                or (clanRightViewFilterDip == "ALLY" and L["Filter: Ally"] or L["Filter: All"])
            local aCnt = (ns.Clan and ns.Clan.GetDiplomacyList) and #(ns.Clan:GetDiplomacyList("ALLY") or {}) or 0
            local eCnt = (ns.Clan and ns.Clan.GetDiplomacyList) and #(ns.Clan:GetDiplomacyList("ENEMY") or {}) or 0
            return fltLbl, string.format("|cff40d973%s: %d|r  ·  |cfff54747%s: %d|r", L["ALLY"], aCnt, L["ENEMY"], eCnt)
        end,
    })
    dipFilterBtn:SetScript("OnClick", function(self)
        local aCnt = (ns.Clan and ns.Clan.GetDiplomacyList) and #(ns.Clan:GetDiplomacyList("ALLY") or {}) or 0
        local eCnt = (ns.Clan and ns.Clan.GetDiplomacyList) and #(ns.Clan:GetDiplomacyList("ENEMY") or {}) or 0
        local opts = {
            { id = "all", label = L["Filter: All"] .. " (" .. tostring(aCnt + eCnt) .. ")" },
            { id = "ENEMY", label = L["Filter: Enemy"] .. " (" .. tostring(eCnt) .. ")" },
            { id = "ALLY", label = L["Filter: Ally"] .. " (" .. tostring(aCnt) .. ")" },
        }
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                for _, o in ipairs(opts) do
                    root:CreateRadio(o.label, function()
                        return clanRightViewFilterDip == o.id
                    end, function()
                        clanRightViewFilterDip = o.id
                        UpdateClanPanel()
                    end)
                end
                if ns.Clan and ns.Clan.CanManageAlliance and ns.Clan:CanManageAlliance() then
                    root:CreateDivider()
                    root:CreateButton(L["Alliance"], OpenAllianceManagementModal)
                end
            end)
        else
            if clanRightViewFilterDip == "all" then
                clanRightViewFilterDip = "ENEMY"
            elseif clanRightViewFilterDip == "ENEMY" then
                clanRightViewFilterDip = "ALLY"
            else
                clanRightViewFilterDip = "all"
            end
            UpdateClanPanel()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = dipFilterBtn, variant = "default" }

    local dipAddBtn = Theme:CreateButton(dipToolBar, 26, 22, "", "primary")
    Theme:ConfigureIconButton(dipAddBtn, 26, 22, "Interface\\PaperDollInfoFrame\\Character-Plus", {
        size = 16,
        color = { 0.45, 0.95, 0.55 },
    })
    dipAddBtn:SetScript("OnClick", function()
        OpenDiplomacyModal()
    end)
    dipAddBtn:HookScript("OnEnter", function(selfBtn)
        if GameTooltip then
            local canDip, authSummary = false, L["Guild Leader Only"]
            if ns.Clan and ns.Clan.CanManageDiplomacy then
                canDip, authSummary = ns.Clan:CanManageDiplomacy()
            end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Guild Diplomacy Registry"], 1.0, 0.85, 0.25)
            if canDip then
                GameTooltip:AddLine(L["Diplomacy Authority: %s"]:format(authSummary), 0.35, 0.88, 0.50, true)
            else
                GameTooltip:AddLine(L["Only guild leaders (%s) can define Allied or Enemy guilds."]:format(authSummary), 1.0, 0.42, 0.42, true)
            end
            GameTooltip:Show()
        end
    end)
    dipAddBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = dipAddBtn, variant = "primary" }

    local dipAllyBtn = Theme:CreateButton(dipToolBar, 86, 22, L["Alliance"], "default")
    Theme:AutoFitButton(dipAllyBtn, 72, 12, 126)
    dipAllyBtn:SetScript("OnClick", OpenAllianceManagementModal)
    themeTargets[#themeTargets + 1] = { btn = dipAllyBtn, variant = "default" }

    local dipAuthBtn = Theme:CreateButton(dipToolBar, 148, 22, L["Guild Leader Only"], "default")
    Theme:AutoFitButton(dipAuthBtn, 120, 14, 235)
    dipAuthBtn:SetScript("OnClick", function()
        clanRightView = "hierarchy"
        UpdateClanPanel()
    end)
    dipAuthBtn:HookScript("OnEnter", function(selfBtn)
        if GameTooltip then
            local _, authSummary = false, L["Guild Leader Only"]
            if ns.Clan and ns.Clan.CanManageDiplomacy then
                _, authSummary = ns.Clan:CanManageDiplomacy()
            end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Diplomacy Authority: %s"]:format(authSummary), 1.0, 0.85, 0.25, true)
            GameTooltip:AddLine(L["Click to open Guild Hierarchy & Permissions."], 0.65, 0.82, 1.0, true)
            GameTooltip:Show()
        end
    end)
    dipAuthBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = dipAuthBtn, variant = "default" }

    local dipSearch = Theme:CreateEditBox(dipToolBar, {
        width = 128,
        height = 22,
        placeholder = L["Search guild or reason..."],
        clearButton = true,
        searchIcon = true,
    })
    dipSearch:HookScript("OnTextChanged", function(selfBox)
        local q = selfBox:GetText() or ""
        if q == (UI._clanDipQuery or "") then return end
        UI._clanDipQuery = q
        if C_Timer and C_Timer.After then
            local seq = (selfBox._scSearchSeq or 0) + 1
            selfBox._scSearchSeq = seq
            C_Timer.After(0.10, function()
                if selfBox._scSearchSeq == seq then
                    UpdateClanPanel()
                end
            end)
        else
            UpdateClanPanel()
        end
    end)
    dipSearch:SetScript("OnEnterPressed", function(selfBox) selfBox:ClearFocus() end)

    -- 4c-2) Hierarchy & Ranks contextual toolbar
    local hierToolBar = CreateFrame("Frame", nil, ctxBar)
    hierToolBar:SetAllPoints()
    hierToolBar:Hide()

    local function BuildRuleSubmenu(parentMenu, titleText, currentMode, currentMaxRank, onSelectMode, onSelectRank, includeAllOption)
        local ranks = (ns.Clan and ns.Clan.GetGuildRanks and ns.Clan:GetGuildRanks()) or {}
        local sub = parentMenu:CreateButton(titleText)
        if not (sub and sub.CreateRadio) then return end
        sub:CreateRadio(L["Guild Leader Only"], function()
            return currentMode == "LEADER"
        end, function()
            onSelectMode("LEADER", 0)
        end)
        sub:CreateRadio(L["Leader & Game Officers"], function()
            return currentMode == "OFFICERS"
        end, function()
            onSelectMode("OFFICERS", 1)
        end)
        if includeAllOption then
            sub:CreateRadio(L["All Guild Members"], function()
                return currentMode == "ALL"
            end, function()
                onSelectMode("ALL", 9)
            end)
        end
        if #ranks > 1 then
            sub:CreateDivider()
            sub:CreateTitle(L["Or allow up to Game Rank:"])
            for _, rk in ipairs(ranks) do
                if rk.rankIndex >= 1 then
                    local rIdx = rk.rankIndex
                    sub:CreateRadio(string.format("#%d %s", rIdx, rk.name), function()
                        return currentMode == "RANK" and currentMaxRank == rIdx
                    end, function()
                        onSelectRank(rIdx)
                    end)
                end
            end
        end
    end

    local hierDipBtn = Theme:CreateButton(hierToolBar, 152, 22, L["Guild Leader Only"] .. "  v", "default")
    Theme:AutoFitButton(hierDipBtn, 130, 14, 240)
    hierDipBtn:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu and ns.Clan) then return end
        local isGM = ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
        local pol = ns.Clan:GetGuildHierarchyPolicy()
        local ranks = ns.Clan.GetGuildRanks and ns.Clan:GetGuildRanks() or {}
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["Who can define Allied / Enemy guilds (Diplomacy):"])
            if not isGM then
                root:CreateTitle("|cffff6666" .. L["Only the Guild Leader can configure Guild Hierarchy & Rank Permissions."] .. "|r")
                return
            end
            root:CreateRadio(L["Guild Leader Only"], function()
                return pol.diplomacyMode == "LEADER"
            end, function()
                ns.Clan:SaveGuildHierarchyPolicy({ diplomacyMode = "LEADER", diplomacyMaxRank = 0 })
            end)
            root:CreateRadio(L["Leader & Game Officers"], function()
                return pol.diplomacyMode == "OFFICERS"
            end, function()
                ns.Clan:SaveGuildHierarchyPolicy({ diplomacyMode = "OFFICERS", diplomacyMaxRank = 1 })
            end)
            if #ranks > 1 then
                root:CreateDivider()
                root:CreateTitle(L["Or allow up to Game Rank:"])
                for _, rk in ipairs(ranks) do
                    if rk.rankIndex >= 1 then
                        local rIdx = rk.rankIndex
                        root:CreateRadio(string.format("#%d %s", rIdx, rk.name), function()
                            return pol.diplomacyMode == "RANK" and pol.diplomacyMaxRank == rIdx
                        end, function()
                            ns.Clan:SaveGuildHierarchyPolicy({ diplomacyMode = "RANK", diplomacyMaxRank = rIdx })
                        end)
                    end
                end
            end
        end)
    end)
    themeTargets[#themeTargets + 1] = { btn = hierDipBtn, variant = "default" }

    local hierRulesBtn = Theme:CreateButton(hierToolBar, 132, 22, L["Hierarchy Rules"] .. "  v", "primary")
    Theme:AutoFitButton(hierRulesBtn, 110, 14, 190)
    hierRulesBtn:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu and ns.Clan) then return end
        local isGM = ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
        local pol = ns.Clan:GetGuildHierarchyPolicy()
        local ranks = ns.Clan.GetGuildRanks and ns.Clan:GetGuildRanks() or {}
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["Hierarchy Rules"])
            if not isGM then
                root:CreateTitle("|cffff6666" .. L["Only the Guild Leader can configure Guild Hierarchy & Rank Permissions."] .. "|r")
            else
                BuildRuleSubmenu(root, L["Who can edit Guild Info & Schedule:"], pol.infoMode, pol.infoMaxRank, function(mode, maxR)
                    ns.Clan:SaveGuildHierarchyPolicy({ infoMode = mode, infoMaxRank = maxR })
                end, function(rIdx)
                    ns.Clan:SaveGuildHierarchyPolicy({ infoMode = "RANK", infoMaxRank = rIdx })
                end, true)

                BuildRuleSubmenu(root, L["Who can moderate / close any Event Call:"], pol.eventModMode, pol.eventModMaxRank, function(mode, maxR)
                    ns.Clan:SaveGuildHierarchyPolicy({ eventModMode = mode, eventModMaxRank = maxR })
                end, function(rIdx)
                    ns.Clan:SaveGuildHierarchyPolicy({ eventModMode = "RANK", eventModMaxRank = rIdx })
                end, false)

                local allySub = root:CreateButton(L["Auto-allow Alliance Chat up to Rank:"])
                if allySub and allySub.CreateRadio then
                    allySub:CreateRadio(L["Manual Whitelist / Mode Only"], function()
                        return (pol.allianceMinRank or -1) < 0
                    end, function()
                        ns.Clan:SaveGuildHierarchyPolicy({ allianceMinRank = -1 })
                    end)
                    for _, rk in ipairs(ranks) do
                        local rIdx = rk.rankIndex
                        allySub:CreateRadio(string.format("#%d %s", rIdx, rk.name), function()
                            return pol.allianceMinRank == rIdx
                        end, function()
                            ns.Clan:SaveGuildHierarchyPolicy({ allianceMinRank = rIdx })
                        end)
                    end
                end
            end
        end)
    end)
    themeTargets[#themeTargets + 1] = { btn = hierRulesBtn, variant = "primary" }

    local hierAllyBtn = Theme:CreateButton(hierToolBar, 88, 22, L["Alliance"], "default")
    Theme:AutoFitButton(hierAllyBtn, 72, 12, 130)
    hierAllyBtn:SetScript("OnClick", OpenAllianceManagementModal)
    themeTargets[#themeTargets + 1] = { btn = hierAllyBtn, variant = "default" }

    -- 4d) Professions & Lockouts contextual toolbar (View + Profession Filter + Source Filter + My Profs + Refresh + Search)
    local profToolBar = CreateFrame("Frame", nil, ctxBar)
    profToolBar:SetAllPoints()
    profToolBar:Hide()

    local profViewBtn = Theme:CreateButton(profToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(profViewBtn, 24, 22, "Interface\\Icons\\Trade_BlackSmithing", {
        size = 14,
        toggle = true,
        active = false,
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            return (clanRightView == "locks" and L["Locks"] or L["Professions"]), L["Switch between 'Locks' and 'Professions' in the selector or click 'Refresh' to request updated raid lockout timers from the server."]
        end,
    })
    profViewBtn:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateRadio(L["Professions"], function()
                    return clanRightView == "prof"
                end, function()
                    clanRightView = "prof"
                    UpdateClanPanel()
                end)
                root:CreateRadio(L["Locks"], function()
                    return clanRightView == "locks"
                end, function()
                    clanRightView = "locks"
                    if ns.Clan and ns.Clan.RequestLockoutsRefresh then
                        ns.Clan:RequestLockoutsRefresh(false)
                    end
                    UpdateClanPanel()
                end)
            end)
        else
            clanRightView = (clanRightView == "locks") and "prof" or "locks"
            if clanRightView == "locks" and ns.Clan and ns.Clan.RequestLockoutsRefresh then
                ns.Clan:RequestLockoutsRefresh(false)
            end
            UpdateClanPanel()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = profViewBtn, variant = "default" }

    local profFilterBtn = Theme:CreateButton(profToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(profFilterBtn, 24, 22, "Interface\\Icons\\Trade_BlackSmithing", {
        size = 14,
        toggle = true,
        active = (clanProfFilter ~= "ALL"),
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local pMap = (ns.SocialPanels and ns.SocialPanels.PROF_LABELS) or {}
            local pfLbl = (clanProfFilter ~= "ALL") and (pMap[clanProfFilter] or clanProfFilter) or L["All Professions"]
            return L["Filter by Profession"] .. ": " .. pfLbl
        end,
    })
    profFilterBtn:SetScript("OnClick", function(self)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then
            clanProfFilter = "ALL"
            UpdateClanPanel()
            return
        end
        local pMap = (ns.SocialPanels and ns.SocialPanels.PROF_LABELS) or {}
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(L["Filter by Profession"])
            root:CreateRadio(L["All Professions"], function()
                return clanProfFilter == "ALL"
            end, function()
                clanProfFilter = "ALL"
                UpdateClanPanel()
            end)
            local activeProfs, otherProfs = {}, {}
            for _, item in ipairs((ns.Clan and ns.Clan.PROFESSIONS) or {}) do
                if item.id ~= "NONE" then
                    local cnt = clanProfCounts[item.id] or 0
                    if cnt > 0 then
                        activeProfs[#activeProfs + 1] = { id = item.id, count = cnt, label = pMap[item.id] or L[item.labelKey or item.id] }
                    else
                        otherProfs[#otherProfs + 1] = { id = item.id, label = pMap[item.id] or L[item.labelKey or item.id] }
                    end
                end
            end
            if #activeProfs > 0 then
                table.sort(activeProfs, function(a, b) return (a.label or "") < (b.label or "") end)
                root:CreateDivider()
                for _, entry in ipairs(activeProfs) do
                    local pid = entry.id
                    root:CreateRadio(("%s (%d)"):format(entry.label or pid, entry.count), function()
                        return clanProfFilter == pid
                    end, function()
                        clanProfFilter = pid
                        UpdateClanPanel()
                    end)
                end
            end
            if #otherProfs > 0 then
                table.sort(otherProfs, function(a, b) return (a.label or "") < (b.label or "") end)
                root:CreateDivider()
                for _, entry in ipairs(otherProfs) do
                    local pid = entry.id
                    root:CreateRadio(entry.label or pid, function()
                        return clanProfFilter == pid
                    end, function()
                        clanProfFilter = pid
                        UpdateClanPanel()
                    end)
                end
            end
        end)
    end)
    themeTargets[#themeTargets + 1] = { btn = profFilterBtn, variant = "default" }

    local profSourceBtn = Theme:CreateButton(profToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(profSourceBtn, 24, 22, "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", {
        size = 15,
        toggle = true,
        active = (clanProfSourceFilter ~= "ALL"),
        activeColor = { 0.35, 0.78, 1.0 },
        tooltipFn = function()
            local srcLabels = {
                ALL = L["All"],
                ONLINE = L["Online Only"],
                GUILD = L["Guild"],
                ALTS = L["My Alts"],
                SYNC = L["SC Sync Only"],
            }
            return L["Source Filter"] .. ": " .. (srcLabels[clanProfSourceFilter] or L["All"])
        end,
    })
    profSourceBtn:SetScript("OnClick", function(self)
        local sourceOpts = {
            { id = "ALL", label = L["All"] },
            { id = "ONLINE", label = L["Online Only"] },
            { id = "GUILD", label = L["Guild"] },
            { id = "ALTS", label = L["My Alts"] },
            { id = "SYNC", label = L["SC Sync Only"] },
        }
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateTitle(L["Source Filter"])
                for _, opt in ipairs(sourceOpts) do
                    local sid = opt.id
                    root:CreateRadio(opt.label, function()
                        return clanProfSourceFilter == sid
                    end, function()
                        clanProfSourceFilter = sid
                        UpdateClanPanel()
                    end)
                end
            end)
        else
            local nextMap = { ALL = "ONLINE", ONLINE = "GUILD", GUILD = "ALTS", ALTS = "SYNC", SYNC = "ALL" }
            clanProfSourceFilter = nextMap[clanProfSourceFilter] or "ALL"
            UpdateClanPanel()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = profSourceBtn, variant = "default" }

    local profBtn = Theme:CreateButton(profToolBar, 26, 22, "", "primary")
    Theme:ConfigureIconButton(profBtn, 26, 22, "Interface\\PaperDollInfoFrame\\Character-Plus", {
        size = 14,
        color = { 0.45, 0.95, 0.55 },
        title = "+ " .. L["Prof"],
        desc = L["Lists your auto-detected professions & skill ranks, your Alts, guildmates using SocialCentral, and guildmates whose Guild Public Note or guild chat lists crafts."],
    })
    profBtn:SetScript("OnClick", function()
        if ns.SocialPanels and ns.SocialPanels.OpenProfessionModal then
            ns.SocialPanels:OpenProfessionModal()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = profBtn, variant = "primary" }

    local profSearch
    local profAskBtn = Theme:CreateButton(profToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(profAskBtn, 24, 22, "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", {
        size = 14,
    })
    profAskBtn:SetScript("OnClick", function()
        if clanProfQuery == "" then
            ns:Print("%s", L["Type an item or recipe name in the search box first, then click 'Ask Guild'."])
            if profSearch and profSearch.SetFocus then pcall(profSearch.SetFocus, profSearch) end
            return
        end
        if ns.Clan and ns.Clan.RequestGuildRecipeSearch then
            local okSent = ns.Clan:RequestGuildRecipeSearch(clanProfQuery)
            if okSent then
                ns:Print(L["Asking online guildmates who can craft '%s'..."], clanProfQuery)
            end
        end
    end)
    profAskBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Ask Guild"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Sends a lightweight recipe lookup to online guildmates using SocialCentral so crafters who know your typed item appear here and in tooltips."], 0.85, 0.88, 0.92, true)
        GameTooltip:Show()
    end)
    profAskBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = profAskBtn, variant = "default" }

    local locksRefreshBtn = Theme:CreateButton(profToolBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(locksRefreshBtn, 24, 22, "Interface\\Buttons\\UI-RefreshButton", {
        size = 16,
    })
    locksRefreshBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    locksRefreshBtn:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            UI:ConfirmResetInstances()
            return
        end
        if ns.Clan and ns.Clan.RequestLockoutsRefresh then
            ns.Clan:RequestLockoutsRefresh(true)
        end
        UpdateClanPanel()
    end)
    locksRefreshBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Locks"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Left-click: Refresh raid lockouts from server"], 0.85, 0.88, 0.92, true)
        GameTooltip:AddLine(L["Right-click: Reset Dungeon Instances"], 0.40, 0.92, 0.55, true)
        GameTooltip:Show()
    end)
    locksRefreshBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = locksRefreshBtn, variant = "default" }
    locksRefreshBtn:Hide()

    profSearch = Theme:CreateEditBox(profToolBar, {
        width = 148,
        height = 22,
        placeholder = L["Search recipes or professions..."],
        clearButton = true,
        searchIcon = true,
    })
    profSearch:HookScript("OnTextChanged", function(selfBox)
        local q = selfBox:GetText() or ""
        if q == clanProfQuery then return end
        clanProfQuery = q
        if C_Timer and C_Timer.After then
            local seq = (selfBox._scSearchSeq or 0) + 1
            selfBox._scSearchSeq = seq
            C_Timer.After(0.10, function()
                if selfBox._scSearchSeq == seq then
                    UpdateClanPanel()
                end
            end)
        else
            UpdateClanPanel()
        end
    end)
    profSearch:SetScript("OnEnterPressed", function(selfBox)
        selfBox:ClearFocus()
        if clanRightView == "prof" and clanProfQuery ~= "" and ns.Clan and ns.Clan.RequestGuildRecipeSearch and ns.db and ns.db.settings and ns.db.settings.clanSync then
            local okSent = ns.Clan:RequestGuildRecipeSearch(clanProfQuery)
            if okSent then
                ns:Print(L["Asking online guildmates who can craft '%s'..."], clanProfQuery)
            end
        end
    end)

    -- Shared full-size right scroll lists
    local listHolder = CreateFrame("Frame", nil, mainCard)
    listHolder:SetPoint("TOPLEFT", ctxBar, "BOTTOMLEFT", -2, -4)
    listHolder:SetPoint("BOTTOMRIGHT", mainCard, "BOTTOMRIGHT", -2, 2)

    local peersScroll = Theme:CreateScrollList(listHolder, 42, CreatePeerRow, UpdatePeerRow)
    peersScroll.container:SetAllPoints()
    if peersScroll.container and peersScroll.container.HookScript then
        peersScroll.container:HookScript("OnLeave", function()
            if panel._deferredClanLfgRefresh and clanRightView == "lfg" and UI and UI.QueueRefresh then
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.25, function()
                        if panel._deferredClanLfgRefresh and clanRightView == "lfg" and not (peersScroll.container:IsMouseOver()) then
                            panel._deferredClanLfgRefresh = false
                            UI:QueueRefresh(false, "clan")
                        end
                    end)
                else
                    panel._deferredClanLfgRefresh = false
                    UI:QueueRefresh(false, "clan")
                end
            end
        end)
    end

    local eventsScroll = Theme:CreateScrollList(listHolder, 54, CreateEventRow, UpdateEventRow)
    eventsScroll.container:SetAllPoints()
    eventsScroll.container:Hide()

    local evtItems = { evtFilterBtn, evtAllyBtn, newEventBtn, pollsBtn }
    local profItems = { profSearch, profViewBtn, profFilterBtn, profSourceBtn, profBtn, profAskBtn, locksRefreshBtn }
    local dipItems = { dipSearch, dipFilterBtn, dipAddBtn, dipAllyBtn, dipAuthBtn }
    local hierItems = { hierDipBtn, hierRulesBtn, hierAllyBtn }

    ReflowClanPanel = function()
        if not panel or not topHeader then return end
        local clanContainer = embedContainers.clan
        local isGuildEmbedded = IsSingleEmbedActive("clan") and clanContainer ~= nil and panel:GetParent() == clanContainer.content
        local isEmbedded = isGuildEmbedded or (embeddedState.active == true)
        local pw = math.floor((panel:GetWidth() or 700) + 0.5)
        if pw <= 40 then pw = 700 end
        local leftPad = isEmbedded and 58 or 2
        local activeContainer = isGuildEmbedded and clanContainer or frame
        local isCompactHdr = pw < 540
        local hdrGap = isCompactHdr and 4 or 6
        local rClear = 6
        if activeContainer then
            local sBtn = (activeContainer.settingsCompactBtn and activeContainer.settingsCompactBtn:IsShown() and activeContainer.settingsCompactBtn)
                or (not isCompactHdr and activeContainer.settingsBtn)
                or activeContainer.settingsCompactBtn
            local sW = (sBtn and sBtn.GetWidth and sBtn:GetWidth()) or (isCompactHdr and 22 or 100)
            rClear = rClear + math.floor(sW + 0.5) + hdrGap
            if activeContainer.textSizeBtn and activeContainer.textSizeBtn:IsShown() then
                local tsW = activeContainer.textSizeBtn:GetWidth() or (isCompactHdr and 26 or 30)
                rClear = rClear + math.floor(tsW + 0.5) + hdrGap
            end
            if activeContainer.updateBtn and activeContainer.updateBtn:IsShown() then
                local uW = activeContainer.updateBtn:GetWidth() or (isCompactHdr and 22 or 90)
                rClear = rClear + math.floor(uW + 0.5) + hdrGap
            end
            if activeContainer.quickBtn and activeContainer.quickBtn:IsShown() then
                local qW = activeContainer.quickBtn:GetWidth() or 18
                rClear = rClear + math.floor(qW + 0.5) + hdrGap
            end
            if (not isGuildEmbedded) and activeContainer.headerHelp and activeContainer.headerHelp:IsShown() then
                local hW = activeContainer.headerHelp:GetWidth() or 18
                rClear = rClear + math.floor(hW + 0.5) + hdrGap
            end
        else
            rClear = isCompactHdr and 56 or 146
        end
        local rightPad = isEmbedded and (-math.ceil(rClear)) or -2

        local activeToolBar = peersToolBar
        if clanRightView == "events" then
            activeToolBar = eventsToolBar
        elseif clanRightView == "prof" or clanRightView == "locks" then
            activeToolBar = profToolBar
        elseif clanRightView == "diplomacy" then
            activeToolBar = dipToolBar
        elseif clanRightView == "hierarchy" then
            activeToolBar = hierToolBar
        end
        SyncClanCtxToolbarLayout(mainCard, guildHeroBar, ctxBar, activeToolBar)

        local radarVis = (radarBtn and radarBtn:IsShown()) and 1 or 0
        local infoVis = (clanInfoBtn and clanInfoBtn:IsShown()) and 1 or 0
        local radarW = radarBtn and math.floor((radarBtn._scAutoFitW or radarBtn:GetWidth() or 0) + 0.5) or 0
        local fltW = clanFilterBtn and math.floor((clanFilterBtn._scAutoFitW or clanFilterBtn:GetWidth() or 84) + 0.5) or 84
        local clanSig = pw .. ":" .. (isEmbedded and 1 or 0) .. ":" .. leftPad .. ":" .. rightPad
            .. ":" .. tostring(clanRightView) .. ":" .. radarVis .. ":" .. infoVis .. ":" .. radarW .. ":" .. fltW
        if panel._scClanReflowSig == clanSig then
            return
        end
        panel._scClanReflowSig = clanSig

        topHeader:ClearAllPoints()
        topHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", leftPad, -2)
        topHeader:SetPoint("TOPRIGHT", panel, "TOPRIGHT", rightPad, -2)

        local sbTargetW = (pw > 0 and pw < 560) and 112 or ((pw >= 680) and 174 or 154)
        if math.abs((sidebar:GetWidth() or 0) - sbTargetW) >= 1 then
            sidebar:SetWidth(sbTargetW)
        end
        if openLfgFinderBtn and openLfgFinderBtn.label then
            local maxBtnTxtW = sbTargetW - 28
            local lfgTxt = "+ " .. L["Clans & Allies LFG"]
            Theme:SetButtonText(openLfgFinderBtn, lfgTxt)
            local measured = (openLfgFinderBtn.label.GetUnboundedStringWidth and openLfgFinderBtn.label:GetUnboundedStringWidth())
                or openLfgFinderBtn.label:GetStringWidth() or 0
            if measured > maxBtnTxtW then
                lfgTxt = "+ " .. L["LFG"] .. " (" .. L["Guild"] .. ")"
                Theme:SetButtonText(openLfgFinderBtn, lfgTxt)
                measured = (openLfgFinderBtn.label.GetUnboundedStringWidth and openLfgFinderBtn.label:GetUnboundedStringWidth())
                    or openLfgFinderBtn.label:GetStringWidth() or 0
                if measured > maxBtnTxtW then
                    Theme:SetButtonText(openLfgFinderBtn, "+ " .. L["LFG"])
                end
            end
        end

        -- Layout bottom bar right-to-left (skip hidden buttons cleanly)
        local cursor = bottomBar
        local function ChainLeft(btn)
            if not (btn and btn:IsShown()) then
                return
            end
            btn:ClearAllPoints()
            btn:SetPoint("RIGHT", cursor, (cursor == bottomBar) and "RIGHT" or "LEFT", -6, -1)
            cursor = btn
        end
        ChainLeft(radarBtn)
        ChainLeft(clanInfoBtn)
        guildMotd:ClearAllPoints()
        guildMotd:SetPoint("LEFT", syncStatus, "RIGHT", 8, 0)
        guildMotd:SetPoint("RIGHT", cursor, (cursor == bottomBar) and "RIGHT" or "LEFT", -10, 0)

        -- Reflow active contextual toolbar
        local ctxW = math.floor((ctxBar:GetWidth() or 0) + 0.5)
        if ctxW <= 20 then
            ctxW = math.max(380, pw - sbTargetW - 24)
        end
        local rightReserved = math.floor((guildInviteBtn._scAutoFitW or guildInviteBtn:GetWidth() or 26) + 0.5)
            + math.floor((historyBtn._scAutoFitW or historyBtn:GetWidth() or 24) + 0.5)
            + fltW
            + 20
        if peerSearch and peerSearch.SetWidth then
            local psw = math.floor(math.max(96, math.min(260, ctxW - rightReserved)) + 0.5)
            if math.abs((peerSearch:GetWidth() or 0) - psw) >= 1 then
                peerSearch:SetWidth(psw)
            end
        end
        local ctxH = 24
        if clanRightView == "events" then
            ctxH = FlowClanCtxToolbar(eventsToolBar, evtItems, 4, 3, 3)
        elseif clanRightView == "prof" or clanRightView == "locks" then
            if profSearch and profSearch.SetWidth then
                local prw = math.max(96, math.min(200, math.floor(ctxW * 0.32)))
                if math.abs((profSearch:GetWidth() or 0) - prw) >= 1 then
                    profSearch:SetWidth(prw)
                end
            end
            ctxH = FlowClanCtxToolbar(profToolBar, profItems, 4, 3, 2)
        elseif clanRightView == "diplomacy" then
            if dipSearch and dipSearch.SetWidth then
                local drw = math.max(96, math.min(200, math.floor(ctxW * 0.30)))
                if math.abs((dipSearch:GetWidth() or 0) - drw) >= 1 then
                    dipSearch:SetWidth(drw)
                end
            end
            ctxH = FlowClanCtxToolbar(dipToolBar, dipItems, 4, 3, 2)
        elseif clanRightView == "hierarchy" then
            ctxH = FlowButtonGroup(hierToolBar, hierItems, 4, 3, 0)
        end
        local targetCtxH = math.max(24, ctxH)
        if math.abs((ctxBar:GetHeight() or 0) - targetCtxH) >= 1 then
            ctxBar:SetHeight(targetCtxH)
        end
        if listHolder._scAnchorCtx ~= ctxBar then
            listHolder._scAnchorCtx = ctxBar
            listHolder:ClearAllPoints()
            listHolder:SetPoint("TOPLEFT", ctxBar, "BOTTOMLEFT", -2, -4)
            listHolder:SetPoint("BOTTOMRIGHT", mainCard, "BOTTOMRIGHT", -2, 2)
        end
    end
    panel:SetScript("OnSizeChanged", function()
        if ReflowClanPanel then ReflowClanPanel() end
    end)

    panel.sidebar = sidebar
    panel.mainCard = mainCard
    panel.guildHeroBar = guildHeroBar
    panel.heroSummaryLbl = heroSummaryLbl
    panel.heroRankLbl = heroRankLbl
    panel.heroDetailLbl = heroDetailLbl
    panel.bottomBar = bottomBar
    panel.guildHead = guildHead
    panel.guildName = guildName
    panel.guildCounts = guildCounts
    panel.guildMotd = guildMotd
    panel.motdEditBtn = motdEditBtn
    panel.statusBtn = statusBtn
    panel.clanInfoBtn = clanInfoBtn
    panel.radarBtn = radarBtn
    panel.syncStatus = syncStatus
    panel.eventsScroll = eventsScroll
    panel.peerSearch = peerSearch
    panel.clanFilterBtn = clanFilterBtn
    panel.guildInviteBtn = guildInviteBtn
    panel.newEventBtn = newEventBtn
    panel.dipFilterBtn = dipFilterBtn
    panel.dipAddBtn = dipAddBtn
    panel.dipAllyBtn = dipAllyBtn
    panel.dipAuthBtn = dipAuthBtn
    panel.dipSearch = dipSearch
    panel.hierToolBar = hierToolBar
    panel.hierDipBtn = hierDipBtn
    panel.hierRulesBtn = hierRulesBtn
    panel.hierAllyBtn = hierAllyBtn
    panel.profBtn = profBtn
    panel.profAskGuildBtn = profAskBtn
    panel.profFilterBtn = profFilterBtn
    panel.profSourceBtn = profSourceBtn
    panel.locksRefreshBtn = locksRefreshBtn
    panel.profSearch = profSearch
    if clanProfQuery ~= "" and profSearch and profSearch.SetText then
        profSearch:SetText(clanProfQuery)
    end
    panel.openLfgFinderBtn = openLfgFinderBtn
    panel.peersScroll = peersScroll
    panel.ctxBar = ctxBar
    panel.historyBtn = historyBtn
    panel.pollsBtn = pollsBtn
    panel.peersToolBar = peersToolBar
    panel.eventsToolBar = eventsToolBar
    panel.evtFilterBtn = evtFilterBtn
    panel.evtAllyBtn = evtAllyBtn
    panel.profToolBar = profToolBar
    panel.profViewBtn = profViewBtn
    panel.dipToolBar = dipToolBar
    panel:HookScript("OnShow", function(self)
        if self._dirty then
            UpdateClanPanel()
        end
    end)
    panel:Hide()
    return panel
end

local SORT_MODES = {
    { id = "status", label = L["Sort: Status"] },
    { id = "name", label = L["Sort: Name"] },
    { id = "recent", label = L["Sort: Recent"] },
}

local function GetSortLabel(mode)
    for _, entry in ipairs(SORT_MODES) do
        if entry.id == mode then
            return entry.label
        end
    end
    return L["Sort: Status"]
end

UI._THEME_ORDER = { "blizzard", "dark", "native" }
UI._THEME_LABELS = {
    blizzard = L["Blizzard Official"],
    dark = L["Modern Theme"],
    native = L["Classic Gold"],
}

local function ReflowTabStrip()
    if not frame or not frame.tabBar or #tabOrder == 0 then
        return
    end
    local isBlizz = Theme:IsBlizzard()
    local measuredAvail = math.floor((frame.tabBar:GetWidth() or 0) + 0.5)
    local targetAvail = embeddedState.active and frame.tabBar._scTargetAvailW or nil
    local standaloneAvail = math.floor(((frame:GetWidth() or 790) - (isBlizz and 78 or 24)) + 0.5)
    local avail
    if targetAvail and targetAvail > 0 then
        avail = (measuredAvail > 0) and math.min(measuredAvail, targetAvail) or targetAvail
    elseif not embeddedState.active then
        avail = math.max(measuredAvail, standaloneAvail)
    else
        avail = measuredAvail
    end
    if avail <= 0 then
        avail = standaloneAvail
    end
    local visibleTabs = {}
    local sigParts = { tostring(avail), isBlizz and "B" or "M", Theme:GetThemeName() }
    for _, info in ipairs(tabOrder) do
        local allowed = IsTabAllowed(info.id)
        if info.btn:IsShown() ~= allowed then
            info.btn:SetShown(allowed)
        end
        if allowed then
            visibleTabs[#visibleTabs + 1] = info
            sigParts[#sigParts + 1] = info.id .. "=" .. tostring(info.btn._scFullText or info.baseLabel or "")
        end
    end
    if #visibleTabs == 0 then
        return
    end
    local stripSig = table.concat(sigParts, "|")
    if frame.tabBar._scLastStripSig ~= stripSig then
        frame.tabBar._scLastStripSig = stripSig
        local pad = isBlizz and 18 or 16
        local gap = 3
        local minW = (avail < 260) and 38 or 46
        local widths = {}
        local function MeasureAll(p)
            local sum = 0
            for i, info in ipairs(visibleTabs) do
                local w = math.floor((Theme:AutoFitButton(info.btn, minW, p, 240) or minW) + 0.5)
                widths[i] = w
                sum = sum + w
            end
            return sum + gap * math.max(0, #visibleTabs - 1)
        end
        local total = MeasureAll(pad)
        if total > avail and avail > 80 then
            pad = isBlizz and 16 or 14
            gap = 2
            total = MeasureAll(pad)
        end
        if total > avail and avail > 80 then
            local excess = total - avail
            local trimmable = 0
            for i = 1, #widths do
                trimmable = trimmable + math.max(0, widths[i] - minW)
            end
            if trimmable > 0 then
                local ratio = math.min(1, excess / trimmable)
                for i, info in ipairs(visibleTabs) do
                    local cut = math.ceil(math.max(0, widths[i] - minW) * ratio)
                    local nw = math.max(minW, widths[i] - cut)
                    info.btn._scAutoFitW = nw
                    if math.abs((info.btn:GetWidth() or 0) - nw) >= 1 then
                        info.btn:SetWidth(nw)
                    end
                    info.btn._scTruncated = nw < widths[i]
                end
            end
        else
            for _, info in ipairs(visibleTabs) do
                info.btn._scTruncated = false
            end
        end
        local prev
        local usedTabW = 0
        for _, info in ipairs(visibleTabs) do
            info.btn:ClearAllPoints()
            if not prev then
                if isBlizz then
                    info.btn:SetPoint("BOTTOMLEFT", frame.tabBar, "BOTTOMLEFT", 0, 0)
                else
                    info.btn:SetPoint("LEFT", frame.tabBar, "LEFT", 0, 0)
                end
            else
                if isBlizz then
                    info.btn:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", gap, 0)
                else
                    info.btn:SetPoint("LEFT", prev, "RIGHT", gap, 0)
                end
                usedTabW = usedTabW + gap
            end
            usedTabW = usedTabW + (info.btn:GetWidth() or info.btn._scAutoFitW or 64)
            if info.btn.SetClipsChildren and not info.btn._scClipsInit then
                info.btn._scClipsInit = true
                info.btn:SetClipsChildren(true)
            end
            prev = info.btn
        end
        frame.tabBar._scLastRightTab = prev
        frame.tabBar._scLastUsedW = usedTabW
        frame.tabBar._scLastAvailW = avail
    end
    if frame._embedSummaryText then
        local lastTab = frame.tabBar._scLastRightTab
        local availW = frame.tabBar._scLastAvailW or avail
        local usedW = frame.tabBar._scLastUsedW or availW
        local showEmbSum = (embeddedState.active == true) and (not IsSingleTabEmbedded()) and lastTab and ((availW - usedW) >= 72)
        frame._embedSummaryText:SetShown(showEmbSum == true)
        if showEmbSum then
            frame._embedSummaryText:ClearAllPoints()
            frame._embedSummaryText:SetPoint("LEFT", lastTab, "RIGHT", 8, 0)
            frame._embedSummaryText:SetPoint("RIGHT", frame.tabBar, "RIGHT", -4, 0)
        end
    end
    for _, info in ipairs(visibleTabs) do
        if info.btn._scThemeKey ~= Theme:GetThemeName() then
            Theme:StyleButton(info.btn, "tab")
        end
        if info.id then
            Theme:SetButtonActive(info.btn, info.id == activeTab, "tab")
        end
    end
end

local function DisableChromeMouseRecursive(root, skipObj, depth)
    if not root or (depth or 0) <= 0 or root == skipObj or (frame and (root == frame.closeBtn or root == frame.blizzCloseBtn)) then
        return
    end
    if root.IsForbidden then
        local okF, forb = pcall(root.IsForbidden, root)
        if not okF or forb then return end
    end
    if root.EnableMouse then
        pcall(root.EnableMouse, root, false)
    end
    if root.SetMouseClickEnabled then
        pcall(root.SetMouseClickEnabled, root, false)
    end
    if root.SetMouseMotionEnabled then
        pcall(root.SetMouseMotionEnabled, root, false)
    end
    if frame and frame._scBeginDrag and Theme and Theme.AttachDragHandle then
        pcall(Theme.AttachDragHandle, Theme, root, frame)
    end
    if root.GetChildren then
        local function VisitDisableChildren(...)
            local n = select("#", ...)
            local nextDepth = (depth or 1) - 1
            for i = 1, n do
                DisableChromeMouseRecursive(select(i, ...), skipObj, nextDepth)
            end
        end
        VisitDisableChildren(root:GetChildren())
    end
end

local function MaxHierarchyFrameLevel(root, depth, skipA, skipB)
    local maxLevel = 0
    if not root or (depth or 0) <= 0 or root == skipA or root == skipB then
        return maxLevel
    end
    if root.IsForbidden then
        local okF, forb = pcall(root.IsForbidden, root)
        if not okF or forb then
            return maxLevel
        end
    end
    if root.GetFrameLevel then
        local okL, lvl = pcall(root.GetFrameLevel, root)
        lvl = (okL and type(lvl) == "number") and lvl or 0
        if lvl > maxLevel then
            maxLevel = lvl
        end
    end
    if root.GetChildren then
        local nextDepth = (depth or 1) - 1
        local function VisitMaxChildren(okC, ...)
            if not okC then return end
            local n = select("#", ...)
            for i = 1, n do
                local childMax = MaxHierarchyFrameLevel(select(i, ...), nextDepth, skipA, skipB)
                if childMax > maxLevel then
                    maxLevel = childMax
                end
            end
        end
        VisitMaxChildren(pcall(root.GetChildren, root))
    end
    return maxLevel
end

local function RaiseWindowCloseButton(btn)
    if not btn or not frame then
        return
    end
    local strata = frame:GetFrameStrata() or "MEDIUM"
    if btn.GetFrameStrata and btn:GetFrameStrata() ~= strata then
        btn:SetFrameStrata(strata)
    end
    -- ButtonFrameTemplate.NineSlice renders at hardcoded XML frameLevel 500+,
    -- so elevate the active close button strictly above every chrome descendant
    -- WITHOUT feeding the close button's own level back into MaxHierarchyFrameLevel.
    local baseLvl = math.max(1, math.min(4500, frame:GetFrameLevel() or 1))
    local blizzCloseRef = frame.blizzChrome and frame.blizzChrome.CloseButton or nil
    local chromeMax = frame.blizzChrome and MaxHierarchyFrameLevel(frame.blizzChrome, 3, btn, blizzCloseRef) or baseLvl
    chromeMax = math.min(baseLvl + 40, chromeMax)
    local topLevel = math.max(
        baseLvl + 60,
        frame.header and ((frame.header:GetFrameLevel() or 0) + 12) or 0,
        frame.blizzTitleDrag and ((frame.blizzTitleDrag:GetFrameLevel() or 0) + 4) or 0,
        frame.grip and ((frame.grip:GetFrameLevel() or 0) + 10) or 0,
        chromeMax + 40
    )
    btn:SetFrameLevel(math.min(9600, topLevel))
end

local function SetupFallbackCloseButton(btn)
    if not btn then return end
    btn:SetSize(22, 22)
    btn:SetHitRectInsets(-5, -5, -5, -5)
    if not btn._fallbackBuilt then
        btn._fallbackBuilt = true
        btn._bg = btn:CreateTexture(nil, "BACKGROUND")
        btn._bg:SetAllPoints()
        btn._bg:SetColorTexture(0.55, 0.10, 0.10, 1.0)
        btn._fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        btn._fs:SetPoint("CENTER", 0, 0)
        btn._fs:SetText("X")
        btn._fs:SetTextColor(1.0, 0.86, 0.30, 1.0)
    end
end

local function ConfigureBlizzCloseButton(btn)
    if not btn or not frame then
        return
    end
    btn:SetScript("OnClick", function() frame:Hide() end)
    btn:SetHitRectInsets(-5, -5, -5, -5)
    RaiseWindowCloseButton(btn)
    btn:Show()
end

local EMBED_HOST_SPECS = {
    clan = {
        frameName = "SocialCentralGuildEmbeddedFrame",
        pad = { 4, 4, 21, 4 },
        contentTop = -6,
        minEmbedLevel = 520,
        hideHookKey = "_scGuildEmbedHideHooked",
        getPanel = function()
            if not clanPanel and frame and frame.content then
                clanPanel = CreateClanPanel(frame.content)
            end
            return clanPanel
        end,
        updatePanel = function() UpdateClanPanel() end,
        reflowPanel = function() if ReflowClanPanel then ReflowClanPanel() end end,
        onHideModals = function(standaloneActive)
            if not standaloneActive then
                if eventModalFrame then eventModalFrame:Hide() end
                if clanInfoModalFrame then clanInfoModalFrame:Hide() end
                if diplomacyModalFrame then diplomacyModalFrame:Hide() end
                if allianceModalFrame then allianceModalFrame:Hide() end
            end
        end,
    },
    alts = {
        frameName = "SocialCentralAltsEmbeddedFrame",
        pad = { 4, 4, 21, 4 },
        contentTop = -6,
        minEmbedLevel = 520,
        hideHookKey = "_scAltsEmbedHideHooked",
        getPanel = function()
            if not altsPanel and ns.SocialPanels and ns.SocialPanels.CreateAltsPanel and frame and frame.content then
                altsPanel = ns.SocialPanels:CreateAltsPanel(frame.content)
                if altsPanel then altsPanel:Hide() end
            end
            if altsPanel and pendingAltsNav and altsPanel.ApplyNavigation then
                altsPanel:ApplyNavigation(pendingAltsNav)
                pendingAltsNav = nil
            end
            return altsPanel
        end,
        updatePanel = function()
            if altsPanel and altsPanel.Refresh then altsPanel:Refresh(false) end
        end,
        reflowPanel = function()
            if altsPanel and altsPanel.Relayout then
                altsPanel:Relayout()
            elseif altsPanel and altsPanel.Refresh then
                altsPanel:Refresh(false)
            end
        end,
        onHideModals = function(standaloneActive)
            if not standaloneActive and _G.SocialCentralRemoveAltModal and _G.SocialCentralRemoveAltModal.IsShown and _G.SocialCentralRemoveAltModal:IsShown() then
                _G.SocialCentralRemoveAltModal:Hide()
            end
        end,
    },
    group = {
        frameName = "SocialCentralGroupEmbeddedFrame",
        pad = { 6, 6, 56, 6 },
        contentTop = -32,
        minEmbedLevel = 520,
        hideHookKey = "_scGroupEmbedHideHooked",
        getPanel = function()
            if not groupPanel and ns.SocialPanels and ns.SocialPanels.CreateGroupPanel and frame and frame.content then
                groupPanel = ns.SocialPanels:CreateGroupPanel(frame.content)
                if groupPanel then groupPanel:Hide() end
            end
            return groupPanel
        end,
        updatePanel = function(isPassive)
            if groupPanel and groupPanel.Refresh then groupPanel:Refresh(false, isPassive == true) end
        end,
        reflowPanel = function(isPassive)
            if isPassive then return end
            if groupPanel and groupPanel.browseView and groupPanel.browseView:IsShown() and groupPanel.browseView.Refresh then
                groupPanel.browseView:Refresh(false)
            end
        end,
    },
}

function UI:OpenGuildRosterHistoryModal()
    local m = UI._rosterHistoryModal
    if not m then
        m = CreateFrame("Frame", "SocialCentralRosterHistoryModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(540, 420)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if Theme and Theme.MakeMovable then
            Theme:MakeMovable(m, { key = "rosterHistoryModal" })
        else
            m:SetMovable(true)
            m:SetClampedToScreen(true)
            m:RegisterForDrag("LeftButton")
        end
        if UISpecialFrames then
            local exists = false
            for _, fn in ipairs(UISpecialFrames) do
                if fn == "SocialCentralRosterHistoryModal" then exists = true; break end
            end
            if not exists then table.insert(UISpecialFrames, "SocialCentralRosterHistoryModal") end
        end
        Theme:ApplyBackdrop(m, "window")
        if Theme and Theme.RestoreWindowPosition then
            Theme:RestoreWindowPosition(m, "rosterHistoryModal")
        end

        m._filter = "ALL"
        m._query = ""

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText(L["Guild Roster History"])
        m.title = title

        local closeBtn = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        m.closeBtn = closeBtn

        m.helpBtn = AddHelp(
            m,
            closeBtn,
            L["Help: Guild Roster History"],
            L["Tracks guild members who joined, left, or changed ranks with timestamps and levels so officers can review recent roster activity."],
            L["Filter by Joins, Leaves, or Ranks, search by player name, adjust history retention (Keep:), or copy the filtered log."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeBtn, "LEFT", -8, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local summary = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        summary:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
        summary:SetPoint("RIGHT", m.helpBtn or closeBtn, "LEFT", -8, 0)
        summary:SetJustifyH("LEFT")
        summary:SetWordWrap(false)
        m.summary = summary

        local bar = CreateFrame("Frame", nil, m)
        bar:SetPoint("TOPLEFT", 12, -52)
        bar:SetPoint("TOPRIGHT", -12, -52)
        bar:SetHeight(24)

        local clearBtn = Theme:CreateButton(bar, 24, 22, "", "danger")
        Theme:ConfigureIconButton(clearBtn, 24, 22, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
            size = 17,
            color = { 1.0, 0.45, 0.45 },
            title = L["Clear History"],
            desc = L["Shows recent guild joins, leaves, and rank changes observed on your character."],
        })
        clearBtn:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
        clearBtn:SetScript("OnClick", function()
            local list = ns.Clan and ns.Clan.GetRosterHistory and ns.Clan:GetRosterHistory() or {}
            if #list == 0 then return end
            UI:OpenConfirmModal({
                title = L["Clear History"],
                message = (#list == 1)
                    and L["Are you sure you want to clear this 1 saved guild roster history entry?"]
                    or L["Are you sure you want to clear all %d saved guild roster history entries?"]:format(#list),
                confirmText = L["Clear"],
                confirmVariant = "danger",
                onConfirm = function()
                    if ns.Clan and ns.Clan.ClearRosterHistory then
                        ns.Clan:ClearRosterHistory()
                    end
                    if m.Refresh then m:Refresh(true) end
                end,
            })
        end)
        m.clearBtn = clearBtn

        local copyBtn = Theme:CreateButton(bar, 24, 22, "", "default")
        Theme:ConfigureIconButton(copyBtn, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
            size = 14,
            title = L["Copy History"],
            desc = L["Click 'History' to view and optionally copy the recent Guild Roster changelog."],
        })
        copyBtn:SetPoint("RIGHT", clearBtn, "LEFT", -4, 0)
        copyBtn:SetScript("OnClick", function()
            local rows = m._filteredRows or {}
            if #rows == 0 then return end
            local kindMap = {
                JOINED = L["Joined Guild"],
                LEFT = L["Left Guild"],
                PROMOTED = L["Promoted"],
                DEMOTED = L["Demoted"],
                RANK = L["Rank Changed"],
            }
            local lines = {}
            for _, h in ipairs(rows) do
                local stamp = h.ts and date("%Y-%m-%d %H:%M", h.ts) or ""
                local kLbl = kindMap[h.kind] or h.kind or "?"
                local lvlTxt = (h.level and h.level > 0) and (" Lv" .. tostring(h.level)) or ""
                local det = (h.detail and h.detail ~= "") and (" (" .. h.detail .. ")") or ""
                local zTxt = (h.zone and h.zone ~= "") and (" · " .. h.zone) or ""
                lines[#lines + 1] = string.format("[%s] %s: %s%s%s%s", stamp, kLbl, h.name or "?", lvlTxt, det, zTxt)
            end
            UI:OpenCopyModal(table.concat(lines, "\n"), L["Guild Roster History"], L["Shows recent guild joins, leaves, and rank changes observed on your character."])
        end)
        m.copyBtn = copyBtn

        local limitHelp = AddHelp(
            bar,
            bar,
            L["Help: Guild Roster History Limit"],
            L["Controls how many recent guild joins, departures, and rank changes are stored locally (up to 500 lightweight entries, ~60 days retention)."],
            L["Pick a limit from the menu without impacting game performance; older entries are trimmed automatically."],
            "RIGHT",
            "RIGHT",
            -56,
            0
        )
        limitHelp:ClearAllPoints()
        limitHelp:SetPoint("RIGHT", copyBtn, "LEFT", -4, 0)

        local limitBtn = Theme:CreateButton(bar, 86, 22, L["Keep: %d"]:format(50) .. " v", "default")
        Theme:AutoFitButton(limitBtn, 72, 12, 118)
        limitBtn:SetPoint("RIGHT", limitHelp, "LEFT", -3, 0)
        limitBtn:SetScript("OnClick", function(selfBtn)
            local choices = { 25, 50, 100, 200, 500 }
            local curLim = ns.Clan and ns.Clan.GetRosterHistoryLimit and ns.Clan:GetRosterHistoryLimit() or 50
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                    root:CreateTitle(L["History Limit"])
                    for _, n in ipairs(choices) do
                        local val = n
                        root:CreateRadio(L["%d entries"]:format(val), function()
                            return curLim == val
                        end, function()
                            if ns.Clan and ns.Clan.SetRosterHistoryLimit then
                                ns.Clan:SetRosterHistoryLimit(val)
                            end
                            if m.Refresh then m:Refresh(false) end
                        end)
                    end
                end)
            else
                local nextVal = choices[1]
                for idx, n in ipairs(choices) do
                    if n == curLim then nextVal = choices[(idx % #choices) + 1]; break end
                end
                if ns.Clan and ns.Clan.SetRosterHistoryLimit then
                    ns.Clan:SetRosterHistoryLimit(nextVal)
                end
                if m.Refresh then m:Refresh(false) end
            end
        end)
        m.limitBtn = limitBtn

        local filterDefs = {
            { id = "ALL", title = L["All"], tex = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", sz = 15, col = { 0.96, 0.76, 0.22 } },
            { id = "JOINED", title = L["Joined Guild"], tex = "Interface\\PaperDollInfoFrame\\Character-Plus", sz = 14, col = { 0.28, 0.88, 0.45 }, icoCol = { 0.45, 0.95, 0.55 } },
            { id = "LEFT", title = L["Left Guild"], tex = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", sz = 13, col = { 0.96, 0.35, 0.35 }, icoCol = { 1.0, 0.45, 0.45 } },
            { id = "RANK", title = L["Rank Changed"], tex = "Interface\\GroupFrame\\UI-Group-LeaderIcon", sz = 15, col = { 0.40, 0.78, 1.0 } },
        }
        m.filterBtns = {}
        local anchorRight = limitBtn
        for idx = #filterDefs, 1, -1 do
            local def = filterDefs[idx]
            local fBtn = Theme:CreateButton(bar, 24, 22, "", "default")
            fBtn._fId = def.id
            Theme:ConfigureIconButton(fBtn, 24, 22, def.tex, {
                size = def.sz,
                color = def.icoCol,
                toggle = true,
                active = (def.id == "ALL"),
                activeColor = def.col,
                title = def.title,
            })
            fBtn:SetPoint("RIGHT", anchorRight, "LEFT", -3, 0)
            fBtn:SetScript("OnClick", function()
                m._filter = def.id
                if m.Refresh then m:Refresh(true) end
            end)
            m.filterBtns[#m.filterBtns + 1] = fBtn
            anchorRight = fBtn
        end

        local histSearchBox = Theme:CreateEditBox(bar, {
            height = 22,
            placeholder = L["Search..."],
            clearButton = true,
            searchIcon = true,
        })
        histSearchBox:SetPoint("LEFT", bar, "LEFT", 0, 0)
        histSearchBox:SetPoint("RIGHT", anchorRight, "LEFT", -6, 0)
        histSearchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        histSearchBox:HookScript("OnTextChanged", function(self)
            m._query = Compat.Trim(self:GetText() or ""):lower()
            if m.Refresh then m:Refresh(true) end
        end)
        m.searchBox = histSearchBox

        local listHolder = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listHolder:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
        listHolder:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -12, 12)
        Theme:ApplyBackdrop(listHolder, "inset")
        m.listHolder = listHolder

        local scroll = Theme:CreateScrollList(listHolder, 44, function(rowParent, _, rowHeight)
            local row = CreateFrame("Frame", nil, rowParent, "BackdropTemplate")
            row:SetHeight(rowHeight)

            row.stripe = row:CreateTexture(nil, "ARTWORK", nil, 2)
            row.stripe:SetWidth(3)
            row.stripe:SetPoint("TOPLEFT", 2, -4)
            row.stripe:SetPoint("BOTTOMLEFT", 2, 4)

            row.classIco = row:CreateTexture(nil, "ARTWORK", nil, 2)
            row.classIco:SetSize(22, 22)
            row.classIco:SetPoint("LEFT", 10, 0)
            row.classIco:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")

            row.timeTop = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.timeTop:SetPoint("TOPRIGHT", -8, -6)
            row.timeTop:SetJustifyH("RIGHT")

            row.timeBot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.timeBot:SetPoint("BOTTOMRIGHT", -8, 6)
            row.timeBot:SetJustifyH("RIGHT")

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.nameText:SetPoint("TOPLEFT", row.classIco, "TOPRIGHT", 8, 5)
            row.nameText:SetPoint("RIGHT", row.timeTop, "LEFT", -8, 0)
            row.nameText:SetJustifyH("LEFT")
            row.nameText:SetWordWrap(false)

            row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.subText:SetPoint("BOTTOMLEFT", row.classIco, "BOTTOMRIGHT", 8, -4)
            row.subText:SetPoint("RIGHT", row.timeBot, "LEFT", -8, 0)
            row.subText:SetJustifyH("LEFT")
            row.subText:SetWordWrap(false)
            return row
        end, function(row, item, idx, pal)
            if idx % 2 == 0 then
                Theme:ApplyBackdrop(row, "rowAlt", pal)
            else
                Theme:ApplyBackdrop(row, "row", pal)
            end
            local kind = item.kind or "RANK"
            local sr, sg, sb, badgeHex, badgeLbl = 0.40, 0.78, 1.0, "|cff58a6ff", L["Rank Changed"]
            if kind == "JOINED" then
                sr, sg, sb, badgeHex, badgeLbl = 0.25, 0.85, 0.42, "|cff3fb950", L["Joined Guild"]
            elseif kind == "LEFT" then
                sr, sg, sb, badgeHex, badgeLbl = 0.92, 0.32, 0.32, "|cfff54747", L["Left Guild"]
            elseif kind == "PROMOTED" then
                sr, sg, sb, badgeHex, badgeLbl = 0.30, 0.82, 1.0, "|cff58c4ff", L["Promoted"]
            elseif kind == "DEMOTED" then
                sr, sg, sb, badgeHex, badgeLbl = 0.98, 0.62, 0.22, "|cffff9b3d", L["Demoted"]
            end
            row.stripe:SetColorTexture(sr, sg, sb, 0.95)

            local coords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
            if coords then
                row.classIco:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                row.classIco:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
                row.classIco:SetAlpha(1.0)
                row.classIco:Show()
            else
                row.classIco:SetTexture("Interface\\Icons\\INV_Shirt_GuildTabard_01")
                row.classIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.classIco:SetAlpha(0.85)
                row.classIco:Show()
            end

            local nameHex = item.classFile and Compat.ClassHex(item.classFile) or "|cffffffff"
            local lvlPart = (item.level and item.level > 0) and (" |cff9da7b5" .. L["Lv %d"]:format(item.level) .. "|r") or ""
            row.nameText:SetText(nameHex .. tostring(item.name or "?") .. "|r" .. lvlPart)

            local subParts = { badgeHex .. badgeLbl .. "|r" }
            if item.detail and item.detail ~= "" then
                subParts[#subParts + 1] = "|cffe6edf3" .. tostring(item.detail) .. "|r"
            end
            if item.zone and item.zone ~= "" then
                subParts[#subParts + 1] = "|cff9da7b5" .. tostring(item.zone) .. "|r"
            end
            row.subText:SetText(table.concat(subParts, " · "))

            row.timeTop:SetText(item.ts and date("%d/%m %H:%M", item.ts) or "")
            row.timeTop:SetTextColor(0.84, 0.88, 0.94)
            row.timeBot:SetText(item.ts and Compat.FormatRelativeTime(item.ts, L) or "")
        end)
        scroll.container:ClearAllPoints()
        scroll.container:SetPoint("TOPLEFT", listHolder, "TOPLEFT", 4, -4)
        scroll.container:SetPoint("BOTTOMRIGHT", listHolder, "BOTTOMRIGHT", -4, 4)
        m.scroll = scroll

        function m:Refresh(resetScroll)
            local p = Theme:GetPalette()
            Theme:ApplyBackdrop(self, "window", p)
            Theme:ApplyBackdrop(self.listHolder, "inset", p)
            local tc = p.textGold or p.accent or { 1.0, 0.85, 0.25 }
            self.title:SetTextColor(tc[1], tc[2], tc[3])

            local lim = ns.Clan and ns.Clan.GetRosterHistoryLimit and ns.Clan:GetRosterHistoryLimit() or 50
            Theme:SetButtonText(self.limitBtn, L["Keep: %d"]:format(lim) .. " v")
            Theme:AutoFitButton(self.limitBtn, 72, 12, 118)

            for _, fBtn in ipairs(self.filterBtns) do
                Theme:SetIconToggle(fBtn, self._filter == fBtn._fId)
            end

            local all = (ns.Clan and ns.Clan.GetRosterHistory and ns.Clan:GetRosterHistory()) or {}
            local cJoin, cLeft, cRank = 0, 0, 0
            local filtered = {}
            local q = self._query or ""
            for _, h in ipairs(all) do
                local k = h.kind or "RANK"
                if k == "JOINED" then cJoin = cJoin + 1
                elseif k == "LEFT" then cLeft = cLeft + 1
                else cRank = cRank + 1 end

                local matchKind = (self._filter == "ALL")
                    or (self._filter == "JOINED" and k == "JOINED")
                    or (self._filter == "LEFT" and k == "LEFT")
                    or (self._filter == "RANK" and (k == "RANK" or k == "PROMOTED" or k == "DEMOTED"))
                if matchKind then
                    local matchQ = (q == "")
                        or tostring(h.name or ""):lower():find(q, 1, true)
                        or tostring(h.detail or ""):lower():find(q, 1, true)
                        or tostring(h.zone or ""):lower():find(q, 1, true)
                    if matchQ then
                        filtered[#filtered + 1] = h
                    end
                end
            end
            self._filteredRows = filtered
            local joinTxt = (cJoin == 1) and L["1 joined"] or string.format(L["%d joined"], cJoin)
            local leftTxt = (cLeft == 1) and L["1 left"] or string.format(L["%d left"], cLeft)
            local rankTxt = (cRank == 1) and L["1 rank"] or string.format(L["%d rank"], cRank)
            self.summary:SetText(string.format("%s · %s · %s  |cff8b949e(%d / %d)|r",
                joinTxt, leftTxt, rankTxt, #all, lim
            ))
            self.copyBtn:SetEnabled(#filtered > 0)
            self.clearBtn:SetEnabled(#all > 0)
            self.scroll:SetData(filtered, L["No guild roster changes recorded yet this session."], resetScroll)
        end

        ns:On("CLAN_UPDATED", function()
            if m and m:IsShown() then
                m:Refresh(false)
            end
        end)
        UI._rosterHistoryModal = m
    end

    PrepareTopOverlayModal(m, 840)
    Theme:ApplyBackdrop(m, "window")
    if m.listHolder then Theme:ApplyBackdrop(m.listHolder, "inset") end
    if m.closeBtn then Theme:StyleButton(m.closeBtn, "default") end
    if m.clearBtn then Theme:StyleButton(m.clearBtn, "danger") end
    if m.copyBtn then Theme:StyleButton(m.copyBtn, "default") end
    if m.limitBtn then Theme:StyleButton(m.limitBtn, "default") end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    for _, fb in ipairs(m.filterBtns or {}) do
        Theme:StyleButton(fb, "default")
    end
    if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end
    m:Show()
    m:Raise()
    m:Refresh(true)
end

function UI:OpenGuildRosterCsvExport()
    if not (ns.Clan and ns.Clan.GetMergedGuildMembers) then
        return
    end
    local list = ns.Clan:GetMergedGuildMembers(clanPeerQuery or "", {
        statusFilter = clanPeerStatusFilter or "all",
        rankFilter = clanPeerRankFilter,
        classFilter = clanPeerClassFilter,
        sortBy = clanPeerSortBy or "level_desc",
    }) or {}
    local function csvEsc(v)
        local s = tostring(v or ""):gsub('"', '""'):gsub("[\r\n]+", " ")
        return '"' .. s .. '"'
    end
    local lines = { "Name,Level,Class,Rank,Status,Zone,PublicNote,MainCharacter" }
    for _, m in ipairs(list) do
        local pMeta = (m.lookupKey and ns.Store)
            and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(m.lookupKey)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(m.lookupKey)))
            or nil
        local pMain = (pMeta and pMeta.mainName and pMeta.mainName ~= "") and pMeta.mainName
            or (Compat.ExtractMainFromGuildNote and Compat.ExtractMainFromGuildNote(m.note))
            or ""
        local stStr = m.online and "Online" or (m.offlineDays and m.offlineDays > 0 and ("Offline (" .. tostring(math.floor(m.offlineDays)) .. "d)") or "Offline")
        lines[#lines + 1] = table.concat({
            csvEsc(m.displayName or ""),
            tostring(tonumber(m.level) or 0),
            csvEsc(m.classFile or ""),
            csvEsc(m.rankName or ""),
            csvEsc(stStr),
            csvEsc(m.area or ""),
            csvEsc(m.note or ""),
            csvEsc(pMain),
        }, ",")
    end
    self:OpenCopyModal(table.concat(lines, "\n"), L["Export Guild Roster (CSV)"], L["Press Ctrl+C to copy the CSV roster table (filtered to current view)."])
end

local function BuildEmbeddedHostQuickButton(parent, winKey)
    if not (Theme and Theme.CreateOfficialQuickButton and parent) then
        return nil
    end
    local titles = {
        O = L["Social & Friends (O)"],
        J = L["Guild & Communities (J)"],
        C = L["Character & My Alts (C)"],
        I = L["Group Finder (I)"],
    }
    local embedKeys = {
        O = "embedSocialWindow",
        J = "embedGuildWindow",
        C = "embedCharacterWindow",
        I = "embedLfgWindow",
    }
    return Theme:CreateOfficialQuickButton(parent, {
        name = "SocialCentralHostQuickBtn_" .. tostring(winKey),
        size = 18,
        title = titles[winKey] or L["Official Window"],
        tooltipAnchor = "ANCHOR_BOTTOMLEFT",
        getStatusState = function()
            local s = ns.db and ns.db.settings
            local ek = embedKeys[winKey]
            if s and ek and s[ek] == false then return "off" end
            return "active"
        end,
        getTooltipLines = function()
            if winKey == "J" then
                local gwOn = not ns.db or not ns.db.settings or ns.db.settings.clanOfficialGreenWall ~= false
                return {
                    { left = L["GreenWall Official Chat Mirror (/ali)"], right = gwOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
                    L["Configure Guild features, export CSV roster, or disable this embedded tab."],
                }
            elseif winKey == "C" then
                local tipOn = not ns.db or not ns.db.settings or ns.db.settings.tooltipItemAlts ~= false
                return {
                    { left = L["Alt & Recipe Item Tooltips"], right = tipOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
                    L["Configure Alts & Tooltip integration or disable this embedded tab."],
                }
            elseif winKey == "I" then
                local mirrorOn = not ns.db or not ns.db.settings or ns.db.settings.embedLfgMirrorBar ~= false
                local hideFullOn = not ns.db or not ns.db.settings or ns.db.settings.lfgHideFullGroups ~= false
                return {
                    { left = L["Show Official Tab 1 Mirror Bar"], right = mirrorOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
                    { left = L["Hide Full Groups"], right = hideFullOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
                    L["Right-click or click to configure SocialCentral LFG features or disable Group Finder (I) integration."],
                }
            elseif winKey == "M" then
                return {
                    L["Configure Map & Alert integration or open SocialCentral Settings."],
                }
            end
            local grpOn = not ns.db or not ns.db.settings or ns.db.settings.socialGroupByFolder ~= false
            local popOn = not ns.db or not ns.db.settings or ns.db.settings.socialOfficialPopupAlerts ~= false
            return {
                { left = L["Group by Folders (Collapsible)"], right = grpOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
                { left = L["Preventive Popup Alerts"], right = popOn and ("|cff3fb950" .. L["On"] .. "|r") or ("|cff8b949e" .. L["Off"] .. "|r") },
                L["Configure Social directory features, backup notes/ignores, or disable this embedded tab."],
            }
        end,
        buildMenu = function(root)
            root:CreateTitle("SocialCentral — " .. (titles[winKey] or winKey))
            if winKey == "O" then
                if root.CreateCheckbox then
                    root:CreateCheckbox(L["Group by Folders (Collapsible)"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.socialGroupByFolder ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.socialGroupByFolder = not (ns.db.settings.socialGroupByFolder ~= false)
                        end
                        UI:Refresh(true)
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                    root:CreateCheckbox(L["Warn on official Invite, Trade & Duel popups"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.socialOfficialPopupAlerts ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.socialOfficialPopupAlerts = not (ns.db.settings.socialOfficialPopupAlerts ~= false)
                        end
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                end
                root:CreateButton(L["Export / Import Social Data"] .. "...", function()
                    if ns.SocialPanels and ns.SocialPanels.OpenSocialExportImportModal then
                        ns.SocialPanels:OpenSocialExportImportModal(false)
                    end
                end)
            elseif winKey == "J" then
                if root.CreateCheckbox then
                    root:CreateCheckbox(L["Mirror Alliance Chat in Official Chat (/ali)"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.clanOfficialGreenWall ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.clanOfficialGreenWall = not (ns.db.settings.clanOfficialGreenWall ~= false)
                        end
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                end
                root:CreateButton(L["Export Roster (CSV)..."], function()
                    UI:OpenGuildRosterCsvExport()
                end)
            elseif winKey == "C" then
                if root.CreateCheckbox then
                    root:CreateCheckbox(L["Show Alt item counts in item tooltips"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.tooltipItemAlts ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.tooltipItemAlts = not (ns.db.settings.tooltipItemAlts ~= false)
                        end
                        ns:Emit("SETTINGS_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                    root:CreateCheckbox(L["Show 'Craftable by Alt / Guild' and Recipe hints in tooltips"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.tooltipRecipeAlts ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.tooltipRecipeAlts = not (ns.db.settings.tooltipRecipeAlts ~= false)
                        end
                        ns:Emit("SETTINGS_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                end
            elseif winKey == "I" then
                if root.CreateCheckbox then
                    root:CreateCheckbox(L["Show Official Tab 1 Mirror Bar"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.embedLfgMirrorBar ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.embedLfgMirrorBar = not (ns.db.settings.embedLfgMirrorBar ~= false)
                        end
                        if ns.LFGFrameTab and ns.LFGFrameTab.UpdateNativeBridgeBar then
                            ns.LFGFrameTab:UpdateNativeBridgeBar()
                        end
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                    root:CreateCheckbox(L["Hide Full Groups"], function()
                        return not ns.db or not ns.db.settings or ns.db.settings.lfgHideFullGroups ~= false
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.lfgHideFullGroups = not (ns.db.settings.lfgHideFullGroups ~= false)
                        end
                        if ns.LFGFrameTab and ns.LFGFrameTab.RefreshData then
                            ns.LFGFrameTab:RefreshData()
                        end
                        ns:Emit("LFG_BROWSE_STATE_CHANGED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                    root:CreateCheckbox(L["Hide Saved Lockouts"], function()
                        return ns.db and ns.db.settings and ns.db.settings.lfgHideSavedLockouts == true
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.lfgHideSavedLockouts = not (ns.db.settings.lfgHideSavedLockouts == true)
                        end
                        if ns.LFGFrameTab and ns.LFGFrameTab.RefreshData then
                            ns.LFGFrameTab:RefreshData()
                        end
                        ns:Emit("LFG_BROWSE_STATE_CHANGED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end)
                end
            end
            if (winKey == "O" or winKey == "I" or winKey == "J" or winKey == "C") and root.CreateCheckbox then
                root:CreateCheckbox(L["Open this window directly on SocialCentral tab"], function()
                    local tbl = ns.db and ns.db.settings and ns.db.settings.shortcutAutoOpenAddon
                    return type(tbl) == "table" and tbl[winKey] == true
                end, function()
                    local tbl = ns.db and ns.db.settings and ns.db.settings.shortcutAutoOpenAddon
                    local nextVal = not (type(tbl) == "table" and tbl[winKey] == true)
                    if ns.LFGFrameTab and ns.LFGFrameTab.SetShortcutAutoOpenPreference then
                        ns.LFGFrameTab:SetShortcutAutoOpenPreference(winKey, nextVal)
                    elseif ns.db and ns.db.settings then
                        local s = ns.db.settings
                        if type(s.shortcutAutoOpenAddon) ~= "table" then s.shortcutAutoOpenAddon = {} end
                        if type(s.shortcutPromptAnswered) ~= "table" then s.shortcutPromptAnswered = {} end
                        s.shortcutAutoOpenAddon[winKey] = nextVal
                        s.shortcutPromptAnswered[winKey] = true
                        ns:Emit("SETTINGS_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end
                end)
            end
            if root.CreateDivider then root:CreateDivider() end
            local ek = embedKeys[winKey]
            if ek then
                root:CreateButton(L["Disable in this window"], function()
                    if ns.db and ns.db.settings then
                        ns.db.settings[ek] = false
                    end
                    if winKey == "I" and _G.LFGParentFrame then
                        UI:CloseEmbeddedIfHost(_G.LFGParentFrame)
                        if ns.LFGFrameTab and ns.LFGFrameTab.EnsureSideTab then ns.LFGFrameTab:EnsureSideTab() end
                    elseif winKey == "J" then
                        for _, gh in pairs({ _G.CommunitiesFrame, _G.GuildFrame }) do
                            if gh then UI:CloseEmbeddedIfHost(gh) end
                        end
                        if ns.LFGFrameTab and ns.LFGFrameTab.EnsureGuildSideTab then ns.LFGFrameTab:EnsureGuildSideTab() end
                    elseif winKey == "C" and _G.CharacterFrame then
                        UI:CloseEmbeddedIfHost(_G.CharacterFrame)
                        if ns.LFGFrameTab and ns.LFGFrameTab.EnsureCharacterSideTab then ns.LFGFrameTab:EnsureCharacterSideTab() end
                    elseif winKey == "O" then
                        for _, sh in pairs({ _G.SocialUIFrame, _G.FriendsFrame }) do
                            if sh then UI:CloseEmbeddedIfHost(sh) end
                        end
                        if ns.LFGFrameTab and ns.LFGFrameTab.EnsureSocialSideTab then ns.LFGFrameTab:EnsureSocialSideTab() end
                    end
                    ns:Emit("SETTINGS_UPDATED")
                    ns:Emit("SOCIAL_UPDATED")
                    ns:Emit("CLAN_UPDATED")
                    if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
                        ns.LFGFrameTab:SyncAllEmbeddedTabStates()
                    end
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    if ns.BuildSettingsLink then
                        ns:Print("%s %s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."], ns:BuildSettingsLink("overview", "windows"))
                    else
                        ns:Print("%s", L["Disabled in this window. Re-enable anytime in Settings (/sc)."])
                    end
                    if Theme and Theme.NotifyElementHiddenByChromie then
                        local disabledKey = ek
                        local disabledWin = winKey
                        Theme:NotifyElementHiddenByChromie({
                            key = "hidden_embed_" .. tostring(disabledKey),
                            title = L["Window Integration"],
                            silentRepeatNotice = true,
                            howText = L["To show the SocialCentral side tab in this Blizzard window again anytime, open Settings -> Summary & Windows (or type /sc)."],
                            settingsTab = "overview",
                            settingsSection = "windows",
                            isStillHidden = function()
                                return ns.db and ns.db.settings and ns.db.settings[disabledKey] == false
                            end,
                            onReenable = function()
                                if ns.db and ns.db.settings then ns.db.settings[disabledKey] = true end
                                if disabledWin == "I" and ns.LFGFrameTab and ns.LFGFrameTab.EnsureSideTab then ns.LFGFrameTab:EnsureSideTab()
                                elseif disabledWin == "J" and ns.LFGFrameTab and ns.LFGFrameTab.EnsureGuildSideTab then ns.LFGFrameTab:EnsureGuildSideTab()
                                elseif disabledWin == "C" and ns.LFGFrameTab and ns.LFGFrameTab.EnsureCharacterSideTab then ns.LFGFrameTab:EnsureCharacterSideTab()
                                elseif disabledWin == "O" and ns.LFGFrameTab and ns.LFGFrameTab.EnsureSocialSideTab then ns.LFGFrameTab:EnsureSocialSideTab() end
                                if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then ns.LFGFrameTab:SyncAllEmbeddedTabStates() end
                                ns:Emit("SETTINGS_UPDATED")
                                ns:Emit("SOCIAL_UPDATED")
                                ns:Emit("CLAN_UPDATED")
                                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                            end,
                        })
                    end
                end)
            end
            if Theme and Theme.PopulateUiTextSizeMenu and root.CreateButton then
                local textSub = root:CreateButton(L["Window Text Size"])
                if textSub then
                    Theme:PopulateUiTextSizeMenu(textSub, { showHeader = false })
                end
            end
            root:CreateButton(L["Settings"], function()
                if ns.Settings and ns.Settings.Open then ns.Settings:Open("overview", "windows") end
            end)
        end,
    })
end

--- Create a compact 'Aa' quick Window Text Size menu button for Main/Embedded headers.
function UI._BuildHeaderTextSizeButton(parent)
    if not (Theme and Theme.CreateHeaderTextSizeButton and parent) then
        return nil
    end
    return Theme:CreateHeaderTextSizeButton(parent, {
        minWidth = 28,
        height = 22,
        maxWidth = 40,
        tooltipAnchor = "ANCHOR_BOTTOMLEFT",
    })
end

--- Position right-aligned header controls cleanly (Aa -> Update -> Quick -> Help -> Summary) relative to Settings.
function UI._LayoutHeaderRightControls(f, isCompactHdr, hasUpdate, remoteVer, isEmbeddedMode)
    if not f then
        return
    end
    local settingsAnchor = (f.settingsBtn and f.settingsBtn:IsShown() and f.settingsBtn) or f.settingsCompactBtn
    if not settingsAnchor then
        return
    end
    local curThemeKey = (Theme and Theme.GetThemeName and Theme:GetThemeName()) or "dark"
    local singleEmbNow = IsSingleTabEmbedded and IsSingleTabEmbedded() or false
    local showAskNow = (not singleEmbNow) and ((not Theme.IsChromieAddonEnabled) or Theme:IsChromieAddonEnabled())
    local fwSig = hasUpdate and math.floor((f:GetWidth() or 760) + 0.5) or 0
    local hdrSig = (isCompactHdr and "1" or "0")
        .. ":" .. (hasUpdate and "1" or "0")
        .. ":" .. tostring(remoteVer or "")
        .. ":" .. (isEmbeddedMode and "1" or "0")
        .. ":" .. (singleEmbNow and "1" or "0")
        .. ":" .. (showAskNow and "1" or "0")
        .. ":" .. ((f.settingsBtn and f.settingsBtn:IsShown()) and "S1" or "S0")
        .. ":" .. tostring(fwSig)
        .. ":" .. tostring(curThemeKey)
    if f._scLastRightHdrSig == hdrSig then
        return
    end
    f._scLastRightHdrSig = hdrSig
    local gap = isCompactHdr and -4 or -6
    local leftRef = settingsAnchor
    if f.textSizeBtn then
        Theme:StyleButton(f.textSizeBtn, "default")
        f.textSizeBtn._scCenterLabel = true
        local tsH = (isEmbeddedMode and not isCompactHdr) and 24 or 22
        local tsMinW = isCompactHdr and 26 or 30
        if Theme.AutoFitButton then
            Theme:AutoFitButton(f.textSizeBtn, tsMinW, 8, 42)
        else
            f.textSizeBtn:SetWidth(tsMinW)
        end
        f.textSizeBtn:SetHeight(tsH)
        f.textSizeBtn:ClearAllPoints()
        f.textSizeBtn:SetPoint("RIGHT", leftRef, "LEFT", gap, 0)
        f.textSizeBtn:Show()
        leftRef = f.textSizeBtn
    end
    if f.updateBtn then
        Theme:StyleButton(f.updateBtn, "default")
        if hasUpdate and remoteVer then
            local fw = math.floor((f:GetWidth() or 760) + 0.5)
            if isCompactHdr and fw < 420 then
                Theme:SetButtonText(f.updateBtn, "!")
                f.updateBtn:SetSize(22, 22)
            elseif isCompactHdr then
                Theme:SetButtonText(f.updateBtn, "v" .. remoteVer)
                Theme:AutoFitButton(f.updateBtn, 52, 10, 86)
                f.updateBtn:SetHeight(isEmbeddedMode and 24 or 22)
            else
                Theme:SetButtonText(f.updateBtn, L["Update %s"]:format("v" .. remoteVer))
                Theme:AutoFitButton(f.updateBtn, 76, 16, 155)
                f.updateBtn:SetHeight(isEmbeddedMode and 24 or 22)
            end
            Theme:SetButtonActive(f.updateBtn, true, "primary")
            f.updateBtn:ClearAllPoints()
            f.updateBtn:SetPoint("RIGHT", leftRef, "LEFT", gap, 0)
            f.updateBtn:Show()
            leftRef = f.updateBtn
        else
            f.updateBtn:Hide()
        end
    end
    if f.quickBtn then
        if isEmbeddedMode then
            f.quickBtn:ClearAllPoints()
            f.quickBtn:SetPoint("RIGHT", leftRef, "LEFT", gap, 0)
            if f.quickBtn.RefreshTheme then f.quickBtn:RefreshTheme() end
            f.quickBtn:Show()
            leftRef = f.quickBtn
        else
            f.quickBtn:Hide()
        end
    end
    if f.headerHelp then
        f.headerHelp:ClearAllPoints()
        f.headerHelp:SetPoint("RIGHT", leftRef, "LEFT", gap, 0)
        f.headerHelp:SetShown(not IsSingleTabEmbedded())
        if f.headerHelp:IsShown() then
            leftRef = f.headerHelp
        end
    end
    if f.chromieGuideBtn then
        f.chromieGuideBtn:ClearAllPoints()
        f.chromieGuideBtn:SetPoint("RIGHT", leftRef, "LEFT", gap, 0)
        local showAsk = (not IsSingleTabEmbedded()) and ((not Theme.IsChromieAddonEnabled) or Theme:IsChromieAddonEnabled())
        if f.chromieGuideBtn._cIco then
            local showLabel = (not isEmbeddedMode) and (not isCompactHdr)
            if showLabel then
                Theme:SetButtonText(f.chromieGuideBtn, "   " .. L["Ask Chromie"])
                Theme:StyleButton(f.chromieGuideBtn, "default")
                Theme:AutoFitButton(f.chromieGuideBtn, 94, 14, 152)
                f.chromieGuideBtn:SetHeight(22)
                f.chromieGuideBtn._cIco:SetSize(14, 14)
                f.chromieGuideBtn._cIco:ClearAllPoints()
                f.chromieGuideBtn._cIco:SetPoint("LEFT", f.chromieGuideBtn, "LEFT", 6, 0)
            else
                Theme:SetButtonText(f.chromieGuideBtn, "")
                f.chromieGuideBtn._scAutoFit = false
                f.chromieGuideBtn:SetSize(22, isEmbeddedMode and 24 or 22)
                Theme:StyleButton(f.chromieGuideBtn, "default")
                f.chromieGuideBtn._cIco:SetSize(15, 15)
                f.chromieGuideBtn._cIco:ClearAllPoints()
                f.chromieGuideBtn._cIco:SetPoint("CENTER", f.chromieGuideBtn, "CENTER", 0, 0)
            end
        elseif f.chromieGuideBtn.RefreshTheme then
            f.chromieGuideBtn:RefreshTheme()
        end
        f.chromieGuideBtn:SetShown(showAsk)
        if f.chromieGuideBtn:IsShown() then
            leftRef = f.chromieGuideBtn
        end
    end
    if f.summaryText and f == frame then
        f.summaryText:ClearAllPoints()
        if (not isEmbeddedMode) and Theme:IsBlizzard() and f.blizzChrome then
            f.summaryText:SetPoint("LEFT", f.header, "LEFT", 4, 0)
        elseif f.verText then
            f.summaryText:SetPoint("LEFT", f.verText, "RIGHT", 16, 0)
        end
        f.summaryText:SetPoint("RIGHT", leftRef, "LEFT", -8, 0)
    end
end

local function ApplySingleEmbedTheme(tabKey, forceTheme)
    local f = tabKey and embedContainers[tabKey]
    if not f then
        return
    end
    local p = Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    local baseLevel = f:GetFrameLevel() or 520
    local fw = math.floor((f:GetWidth() or 760) + 0.5)
    local isCompact = fw < 540
    local remoteVer = ns.Clan and ns.Clan.latestRemoteVersion
    local hasUpdate = remoteVer and Compat.CompareSemVer(remoteVer, ns.version or "0.0.0") > 0
    local uiFontKey = (Theme.GetUiFontSize and Theme:GetUiFontSize()) or 0
    local themeSig = tostring(p and p.key or "dark") .. ":" .. (isBlizz and "1" or "0") .. ":" .. tostring(fw) .. ":" .. tostring(baseLevel) .. ":" .. (hasUpdate and tostring(remoteVer) or "0") .. ":u" .. tostring(uiFontKey)
    if (not forceTheme) and f._scEmbedThemeSig == themeSig then
        return
    end
    f._scEmbedThemeSig = themeSig

    if f._solidOpaqueBg then
        local wBg = p.windowBg or { 0.075, 0.07, 0.065, 1.0 }
        f._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        f._solidOpaqueBg:Show()
    end
    if f._embeddedArtBg then
        f._embeddedArtBg:SetShown(isBlizz)
    end
    if f._embeddedInsideFrame then
        f._embeddedInsideFrame:SetShown(isBlizz)
    end

    Theme:ApplyBackdrop(f, isBlizz and "none" or "surface", p)
    if f._solidOpaqueBg then
        f._solidOpaqueBg:Show()
    end
    Theme:ApplyBackdrop(f.header, "none", p)
    f.header:SetFrameLevel(baseLevel + 10)
    f.content:SetFrameLevel(baseLevel + 8)

    if f.settingsBtn and f.settingsCompactBtn then
        f.settingsBtn:SetShown(not isCompact)
        f.settingsCompactBtn:SetShown(isCompact)
        Theme:StyleButton(f.settingsBtn, "default")
    end

    UI._LayoutHeaderRightControls(f, isCompact, hasUpdate, remoteVer, true)

    if tabKey == "clan" and clanPanel then
        if clanPanel.eventsScroll then clanPanel.eventsScroll:RefreshTheme() end
        if clanPanel.peersScroll then clanPanel.peersScroll:RefreshTheme() end
    else
        local spec = EMBED_HOST_SPECS[tabKey]
        local panel = spec and spec.getPanel and spec.getPanel()
        if panel and panel.RefreshTheme then
            panel:RefreshTheme()
        end
    end
    UI:SyncFrameSectionLayers(f)
end

local function BuildSingleEmbedContainer(tabKey)
    if embedContainers[tabKey] then
        return embedContainers[tabKey]
    end
    local spec = EMBED_HOST_SPECS[tabKey]
    if not spec then
        return nil
    end

    local f = CreateFrame("Frame", spec.frameName, UIParent, "BackdropTemplate")
    f._tabKey = tabKey
    f._active = false
    f._host = nil
    f:EnableMouse(true)
    if f.EnableMouseWheel then
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel", function() end)
    end
    f:Hide()

    local solidBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints(f)
    solidBg:SetTexture(WHITE8X8)
    solidBg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
    solidBg:Show()
    f._solidOpaqueBg = solidBg

    local embeddedArtBg = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    embeddedArtBg:SetAllPoints(f)
    if Theme:HasAtlas("groupfinder-background") then
        embeddedArtBg:SetAtlas("groupfinder-background", false)
    else
        embeddedArtBg:SetTexture(WHITE8X8)
        embeddedArtBg:SetVertexColor(0.07, 0.065, 0.06, 1.0)
    end
    embeddedArtBg:Hide()
    f._embeddedArtBg = embeddedArtBg

    local embeddedInsideFrame = f:CreateTexture(nil, "ARTWORK", nil, 1)
    embeddedInsideFrame:SetAllPoints(f)
    if Theme:HasAtlas("common-insideframe") then
        embeddedInsideFrame:SetAtlas("common-insideframe", false)
    else
        embeddedInsideFrame:Hide()
    end
    embeddedInsideFrame:Hide()
    f._embeddedInsideFrame = embeddedInsideFrame

    local header = CreateFrame("Frame", nil, f, "BackdropTemplate")
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -4)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -4)
    header:SetHeight(26)
    f.header = header

    local settingsBtn = Theme:CreateButton(header, 90, 24, L["Settings"], "default")
    Theme:AutoFitButton(settingsBtn, 82, 18, 132)
    settingsBtn:SetPoint("RIGHT", header, "RIGHT", -2, 0)
    settingsBtn:SetScript("OnClick", function()
        if ns.Settings then ns.Settings:Open() end
    end)
    f.settingsBtn = settingsBtn

    local settingsCompactBtn = CreateFrame("Button", nil, header)
    settingsCompactBtn:SetSize(22, 22)
    settingsCompactBtn:SetPoint("RIGHT", header, "RIGHT", -2, 0)
    local scIcon = settingsCompactBtn:CreateTexture(nil, "ARTWORK")
    scIcon:SetAllPoints()
    scIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    scIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local scHl = settingsCompactBtn:CreateTexture(nil, "HIGHLIGHT")
    scHl:SetAllPoints()
    scHl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    scHl:SetBlendMode("ADD")
    settingsCompactBtn:SetScript("OnClick", function()
        if ns.Settings then ns.Settings:Open() end
    end)
    settingsCompactBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["Settings"], 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    settingsCompactBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    settingsCompactBtn:Hide()
    f.settingsCompactBtn = settingsCompactBtn

    local textSizeBtn = UI._BuildHeaderTextSizeButton(header)
    if textSizeBtn then
        textSizeBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
        f.textSizeBtn = textSizeBtn
    end

    local updateBtn = Theme:CreateButton(header, 82, 24, L["Update"], "default")
    Theme:AutoFitButton(updateBtn, 76, 16, 145)
    updateBtn:SetPoint("RIGHT", textSizeBtn or settingsBtn, "LEFT", -6, 0)
    updateBtn:SetScript("OnClick", function()
        UI:OpenUpdateModal()
    end)
    UI._AttachUpdateButtonTooltip(updateBtn)
    updateBtn:Hide()
    f.updateBtn = updateBtn

    local hostWinKey = (tabKey == "clan" and "J")
        or (tabKey == "alts" and "C")
        or (tabKey == "group" and "I")
        or "O"
    local quickBtn = BuildEmbeddedHostQuickButton(header, hostWinKey)
    if quickBtn then
        quickBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
        f.quickBtn = quickBtn
    end

    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", f, "TOPLEFT", 6, spec.contentTop or -6)
    content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
    f.content = content

    f:HookScript("OnShow", function(selfFrm)
        if not selfFrm._active or not selfFrm._host then
            selfFrm:Hide()
        end
    end)

    f:HookScript("OnSizeChanged", function()
        if spec.reflowPanel then
            spec.reflowPanel()
        end
    end)

    f:HookScript("OnHide", function()
        local standaloneActive = frame and frame:IsShown() and activeTab == tabKey
        if spec.onHideModals then
            spec.onHideModals(standaloneActive)
        end
        f._embedSeq = (f._embedSeq or 0) + 1
        local seq = f._embedSeq
        local wasEmbedded = f._active
        local prevHost = f._host
        f._active = false
        f._host = nil
        if f:IsShown() then
            f:Hide()
        end
        local panel = spec.getPanel and spec.getPanel()
        if panel and frame and frame.content then
            panel:SetParent(frame.content)
            panel:ClearAllPoints()
            panel:SetAllPoints(frame.content)
            panel:SetShown(standaloneActive and true or false)
            if standaloneActive then
                SyncSubtreeButtonLayers(panel, 12)
            end
        end
        if wasEmbedded then
            if prevHost and UI.RestoreEmbeddedHostUI then
                UI:RestoreEmbeddedHostUI(prevHost)
            end
            local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
            if not inCombatNow and f:GetParent() ~= UIParent then
                f:SetParent(UIParent)
            elseif prevHost and prevHost ~= UIParent and C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if f._embedSeq ~= seq then return end
                    local inCombatTimer = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                    if f and not f._active and not inCombatTimer and f:GetParent() == prevHost then
                        if f:IsShown() then
                            f:Hide()
                        end
                        f:SetParent(UIParent)
                    end
                end)
            end
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
    end)

    embedContainers[tabKey] = f
    return f
end

--- Position the tab strip inside embedded official frames without overlapping header controls.
local function AnchorEmbeddedTabBar(isCompact)
    if not (embeddedState.active and frame and frame.tabBar) then
        return
    end
    local gap = isCompact and 3 or 6
    local rightReserve = isCompact and 8 or 12 -- frame-to-header margin + right inner padding + tabBar clearance
    local function addRightControl(btn, fallbackW, extraGap)
        if btn and btn:IsShown() then
            local bw = math.floor((btn:GetWidth() or fallbackW or 20) + 0.5)
            if bw < 16 then bw = fallbackW or 20 end
            rightReserve = rightReserve + bw + (extraGap or gap)
        end
    end
    local settingsAnchor = (frame.settingsCompactBtn and frame.settingsCompactBtn:IsShown() and frame.settingsCompactBtn)
        or (frame.settingsBtn and frame.settingsBtn:IsShown() and frame.settingsBtn)
        or (isCompact and frame.settingsCompactBtn or frame.settingsBtn)
    addRightControl(settingsAnchor, isCompact and 22 or 96, gap)
    addRightControl(frame.textSizeBtn, isCompact and 24 or 28, gap)
    addRightControl(frame.updateBtn, isCompact and 24 or 110, gap)
    addRightControl(frame.quickBtn, 18, gap)
    addRightControl(frame.headerHelp, 18, gap)
    addRightControl(frame.chromieGuideBtn, 20, gap)

    local fw = math.floor((frame:GetWidth() or (isCompact and 326 or 640)) + 0.5)
    frame.tabBar._scTargetAvailW = math.max(80, fw - 8 - rightReserve)
    frame.tabBar:ClearAllPoints()
    frame.tabBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -5)
    frame.tabBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -rightReserve, -5)
    frame.tabBar:SetHeight(24)
end

function UI:EnsureMainFrameDraggable()
    if not frame then
        return
    end
    if not embeddedState.active then
        frame._scLocked = false
        if UIParent and frame.GetParent and frame:GetParent() ~= UIParent then
            local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
            if not inCombatNow then
                pcall(frame.SetParent, frame, UIParent)
            end
        end
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
    end

    if Theme and Theme.AttachDragHandle then
        local function AttachIf(h)
            if h then
                Theme:AttachDragHandle(h, frame)
            end
        end
        AttachIf(frame.header)
        AttachIf(frame.blizzTitleDrag)
        AttachIf(frame.blizzPortraitDrag)
        AttachIf(frame.tabBar)
        AttachIf(frame.filterBar)
        AttachIf(frame.socialBar)
        AttachIf(frame.watchFilterBar)
        AttachIf(frame.nearbyBar)
        AttachIf(frame.altsBar)
        AttachIf(frame.socialChipsBar)
        AttachIf(frame.watchBar)
        AttachIf(frame.content)
        AttachIf(scrollList and scrollList.container)
        AttachIf(scrollList and scrollList.viewport)
        AttachIf(frame.blizzChrome)
        if frame.blizzChrome then
            AttachIf(frame.blizzChrome.TitleContainer)
            AttachIf(frame.blizzChrome.PortraitContainer)
            AttachIf(frame.blizzChrome.PortraitOverlay)
            AttachIf(frame.blizzChrome.NineSlice)
            AttachIf(frame.blizzChrome.Inset)
        end
        if clanPanel then
            AttachIf(clanPanel)
            AttachIf(clanPanel.sidebar)
            AttachIf(clanPanel.mainCard)
            AttachIf(clanPanel.bottomBar)
            AttachIf(clanPanel.guildHeroBar)
            AttachIf(clanPanel.ctxBar)
        end
        if groupPanel then
            AttachIf(groupPanel)
            AttachIf(groupPanel.topCard)
            AttachIf(groupPanel.compCard)
            AttachIf(groupPanel.listCard)
        end
        if chatPanel then
            AttachIf(chatPanel)
            AttachIf(chatPanel.topBar)
            AttachIf(chatPanel._leftCard or chatPanel.leftCard)
            AttachIf(chatPanel._rightCard or chatPanel.rightCard)
        end
        if altsPanel then
            AttachIf(altsPanel)
            AttachIf(altsPanel._rosterPane or altsPanel.rosterPane)
            AttachIf(altsPanel._inspectorPane or altsPanel.rightPane)
        end
    end

    if not embeddedState.active then
        if frame.header then
            frame.header:EnableMouse(true)
            frame.header:RegisterForDrag("LeftButton")
        end
        local showBlizzChrome = (Theme and Theme.IsBlizzard and Theme:IsBlizzard() and frame.blizzChrome ~= nil) and true or false
        local headerLvl = (frame.header and frame.header.GetFrameLevel and frame.header:GetFrameLevel()) or ((frame:GetFrameLevel() or 600) + 10)
        if frame.blizzTitleDrag then
            frame.blizzTitleDrag._scSkipLayerSync = true
            frame.blizzTitleDrag:SetShown(showBlizzChrome)
            frame.blizzTitleDrag:EnableMouse(showBlizzChrome)
            if showBlizzChrome then
                frame.blizzTitleDrag:RegisterForDrag("LeftButton")
                if (frame.blizzTitleDrag:GetFrameLevel() or 0) < (headerLvl + 14) then
                    frame.blizzTitleDrag:SetFrameLevel(headerLvl + 14)
                end
            end
        end
        if frame.blizzPortraitDrag then
            frame.blizzPortraitDrag._scSkipLayerSync = true
            frame.blizzPortraitDrag:SetShown(showBlizzChrome)
            frame.blizzPortraitDrag:EnableMouse(showBlizzChrome)
            if showBlizzChrome then
                frame.blizzPortraitDrag:RegisterForDrag("LeftButton")
                if (frame.blizzPortraitDrag:GetFrameLevel() or 0) < (headerLvl + 14) then
                    frame.blizzPortraitDrag:SetFrameLevel(headerLvl + 14)
                end
            end
        end
        local activeClose = (showBlizzChrome and frame.blizzChrome and frame.blizzChrome.CloseButton) or frame.closeBtn
        if activeClose then
            RaiseWindowCloseButton(activeClose)
        end
    end
end

local function ApplyTheme()
    if not frame then
        return
    end
    local skipRefresh = (frame._scSkipNextThemeRefresh == true)
    frame._scSkipNextThemeRefresh = nil
    frame._scLastRightHdrSig = nil
    if tabButtons then
        for _, info in pairs(tabButtons) do
            if info and info.btn then
                info.btn._scLastTabActive = nil
            end
        end
    end
    local isEmbedded = embeddedState.active == true
    local p = Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    local baseLevel = math.max(1, math.min(4500, frame:GetFrameLevel() or 1))
    local fw = frame:GetWidth() or 760
    local isCompact = isEmbedded and fw < 540

    local showBlizzChrome = isBlizz and not isEmbedded and frame.blizzChrome ~= nil
    if frame._solidOpaqueBg then
        local wBg = p.windowBg or { 0.075, 0.07, 0.065, 1.0 }
        frame._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        frame._solidOpaqueBg:ClearAllPoints()
        if showBlizzChrome then
            -- Keep opaque interior backing strictly inside ButtonFrameTemplate chrome so Portrait, TitleBar, and top NineSlice border are never covered.
            frame._solidOpaqueBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -24)
            frame._solidOpaqueBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 5)
        else
            frame._solidOpaqueBg:SetAllPoints(frame)
        end
        frame._solidOpaqueBg:Show()
    end

    if frame.blizzChrome then
        frame.blizzChrome:SetFrameLevel(baseLevel + 1)
        frame.blizzChrome:SetShown(showBlizzChrome)
        if showBlizzChrome then
            DisableChromeMouseRecursive(frame.blizzChrome, frame.blizzChrome.CloseButton, 6)
            if frame.blizzChrome.Inset then
                frame.blizzChrome.Inset:SetFrameLevel(baseLevel + 2)
                frame.blizzChrome.Inset:ClearAllPoints()
                frame.blizzChrome.Inset:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -85)
                frame.blizzChrome.Inset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 12)
            end
            if frame.blizzChrome.NineSlice and frame.blizzChrome.NineSlice.SetFrameLevel then
                frame.blizzChrome.NineSlice:SetFrameLevel(baseLevel + 5)
            end
            if frame.blizzChrome.TitleContainer then
                if frame.blizzChrome.TitleContainer.SetFrameLevel then
                    frame.blizzChrome.TitleContainer:SetFrameLevel(baseLevel + 10)
                end
                frame.blizzChrome.TitleContainer:Show()
            end
            if frame.blizzChrome.PortraitContainer then
                if frame.blizzChrome.PortraitContainer.SetFrameLevel then
                    frame.blizzChrome.PortraitContainer:SetFrameLevel(baseLevel + 12)
                end
                frame.blizzChrome.PortraitContainer:Show()
            end
            if frame.blizzChrome.PortraitOverlay and frame.blizzChrome.PortraitOverlay.SetFrameLevel then
                frame.blizzChrome.PortraitOverlay:SetFrameLevel(baseLevel + 13)
            end
        end
    end

    local blizzCloseRef = frame.blizzChrome and frame.blizzChrome.CloseButton or nil
    local chromeTop = showBlizzChrome and math.min(baseLevel + 40, MaxHierarchyFrameLevel(frame.blizzChrome, 3, blizzCloseRef, frame.closeBtn)) or baseLevel
    local interactiveBase = (not isEmbedded) and math.max(baseLevel, chromeTop) or baseLevel

    local singleEmbedded = IsSingleTabEmbedded()
    local showEmbeddedArt = isEmbedded and isBlizz
    local showEmbeddedHeaderBand = showEmbeddedArt and (not singleEmbedded)
    if frame._embeddedArtBg then
        frame._embeddedArtBg:ClearAllPoints()
        frame._embeddedArtBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, showEmbeddedHeaderBand and -34 or 0)
        frame._embeddedArtBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        frame._embeddedArtBg:SetShown(showEmbeddedArt)
    end
    if frame._embeddedHeaderStone then frame._embeddedHeaderStone:SetShown(showEmbeddedHeaderBand) end
    if frame._embeddedHeaderSep then frame._embeddedHeaderSep:SetShown(showEmbeddedHeaderBand) end
    if frame._embeddedInsideFrame then
        frame._embeddedInsideFrame:ClearAllPoints()
        frame._embeddedInsideFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, showEmbeddedHeaderBand and -34 or 0)
        frame._embeddedInsideFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        frame._embeddedInsideFrame:SetShown(showEmbeddedArt)
    end
    if frame._blizzHeaderShelf then
        frame._blizzHeaderShelf:SetShown((not isEmbedded) and isBlizz and frame.blizzChrome ~= nil)
    end
    if frame._tabStripRule then
        frame._tabStripRule:SetShown((not singleEmbedded) and (not showEmbeddedHeaderBand) and (not showBlizzChrome))
        if isBlizz then
            frame._tabStripRule:SetColorTexture(0.76, 0.60, 0.24, 0.42)
        else
            local ac = p.accentBorder or { 0.30, 0.72, 1.0 }
            frame._tabStripRule:SetColorTexture(ac[1], ac[2], ac[3], 0.35)
        end
    end

    local showBlizzDrag = (not isEmbedded) and isBlizz and frame.blizzChrome and true or false
    local frameStrata = frame:GetFrameStrata()
    if frame.blizzTitleDrag then
        frame.blizzTitleDrag:SetFrameStrata(frameStrata)
        frame.blizzTitleDrag:SetFrameLevel(interactiveBase + 24)
        frame.blizzTitleDrag:EnableMouse(showBlizzDrag)
        frame.blizzTitleDrag:SetShown(showBlizzDrag)
    end
    if frame.blizzPortraitDrag then
        frame.blizzPortraitDrag:SetFrameStrata(frameStrata)
        frame.blizzPortraitDrag:SetFrameLevel(interactiveBase + 24)
        frame.blizzPortraitDrag:EnableMouse(showBlizzDrag)
        frame.blizzPortraitDrag:SetShown(showBlizzDrag)
    end

    if isEmbedded then
        frame._scLocked = true
        if frame.blizzChrome and frame.blizzChrome.CloseButton then
            frame.blizzChrome.CloseButton:Hide()
        end
        if frame.closeBtn then
            frame.closeBtn:Hide()
        end
        if frame.grip then
            frame.grip:Hide()
        end
        if frame._resizeEdges then
            for _, edge in ipairs(frame._resizeEdges) do
                edge:Hide()
            end
        end
    else
        frame._scLocked = false
        frame:SetMovable(true)
        if frame.grip then
            frame.grip:Show()
        end
        if frame._resizeEdges then
            for _, edge in ipairs(frame._resizeEdges) do
                edge:Show()
            end
        end
        local blizzClose = (isBlizz and frame.blizzChrome and frame.blizzChrome.CloseButton) or nil
        if blizzClose then
            ConfigureBlizzCloseButton(blizzClose)
            if frame.closeBtn then
                frame.closeBtn:Hide()
            end
        elseif frame.closeBtn then
            frame.closeBtn:SetParent(frame)
            frame.closeBtn:ClearAllPoints()
            if isBlizz and frame.blizzChrome then
                frame.closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 1, 0)
            else
                frame.closeBtn:SetPoint("RIGHT", frame.header, "RIGHT", -6, 0)
            end
            frame.closeBtn:SetHitRectInsets(-5, -5, -5, -5)
            RaiseWindowCloseButton(frame.closeBtn)
            frame.closeBtn:Show()
        end

        local activeClose = blizzClose or frame.closeBtn
        if activeClose and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if frame and frame:IsShown() and not embeddedState.active then
                    local currentP = Theme:GetPalette()
                    local currentBlizz = Theme:IsBlizzard(currentP)
                    local targetBtn = (currentBlizz and frame.blizzChrome and frame.blizzChrome.CloseButton) or frame.closeBtn
                    if targetBtn then
                        RaiseWindowCloseButton(targetBtn)
                    end
                end
            end)
        end
    end

    local showFlatHeader = (not isEmbedded) and not (isBlizz and frame.blizzChrome)
    if isEmbedded then
        Theme:ApplyBackdrop(frame, isBlizz and "none" or "surface", p)
        if frame._solidOpaqueBg then
            frame._solidOpaqueBg:Show()
        end
        Theme:ApplyBackdrop(frame.header, "none", p)
    elseif isBlizz and frame.blizzChrome then
        Theme:ApplyBackdrop(frame, "none", p)
        if frame._solidOpaqueBg then
            frame._solidOpaqueBg:Show()
        end
        Theme:ApplyBackdrop(frame.header, "none", p)
    else
        Theme:ApplyBackdrop(frame, "window", p)
        Theme:ApplyBackdrop(frame.header, "none", p)
    end
    if frame.header then
        if not frame.header._scHdrFill then
            local hfill = frame.header:CreateTexture(nil, "BACKGROUND", nil, 0)
            hfill:SetAllPoints(frame.header)
            frame.header._scHdrFill = hfill
        end
        if not frame.header._scHdrBottomRule then
            local hrule = frame.header:CreateTexture(nil, "ARTWORK", nil, 1)
            hrule:SetHeight(1)
            hrule:SetPoint("BOTTOMLEFT", frame.header, "BOTTOMLEFT", 0, 0)
            hrule:SetPoint("BOTTOMRIGHT", frame.header, "BOTTOMRIGHT", 0, 0)
            frame.header._scHdrBottomRule = hrule
        end
        if showFlatHeader then
            local hb = p.headerBg or p.surfaceBg or { 0.09, 0.11, 0.15, 0.96 }
            frame.header._scHdrFill:SetColorTexture(hb[1], hb[2], hb[3], hb[4] or 0.96)
            frame.header._scHdrFill:Show()
            local sb = p.surfaceBorder or p.windowBorder or { 0.28, 0.34, 0.42 }
            frame.header._scHdrBottomRule:SetColorTexture(sb[1], sb[2], sb[3], 0.65)
            frame.header._scHdrBottomRule:Show()
        else
            frame.header._scHdrFill:Hide()
            frame.header._scHdrBottomRule:Hide()
        end
    end

    if frame.header then
        frame.header:SetFrameLevel(interactiveBase + 10)
        frame.header:EnableMouse(not isEmbedded)
        frame.header:ClearAllPoints()
        if isEmbedded then
            frame.header:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -4)
            frame.header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -4)
            frame.header:SetHeight(26)
        elseif isBlizz and frame.blizzChrome then
            frame.header:SetPoint("TOPLEFT", frame, "TOPLEFT", 66, -24)
            frame.header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -30, -24)
            frame.header:SetHeight(30)
        else
            frame.header:SetPoint("TOPLEFT", 1, -1)
            frame.header:SetPoint("TOPRIGHT", -1, -1)
            frame.header:SetHeight(34)
        end
    end

    if modalFrame and modalFrame.topCloseBtn then
        Theme:StyleButton(modalFrame.topCloseBtn, "default")
    end

    local showHeaderTitle = (not isEmbedded) and not (isBlizz and frame.blizzChrome)
    if frame.headerIcon then frame.headerIcon:SetShown(showHeaderTitle) end
    if frame.titleText then frame.titleText:SetShown(showHeaderTitle) end
    if frame.verText then frame.verText:SetShown(showHeaderTitle) end
    if frame.summaryText then frame.summaryText:SetShown(not isEmbedded) end

    if frame.settingsBtn and frame.settingsCompactBtn then
        frame.settingsBtn:SetShown(not isCompact)
        frame.settingsCompactBtn:SetShown(isCompact)
        frame.settingsBtn:ClearAllPoints()
        frame.settingsCompactBtn:ClearAllPoints()
        if isCompact then
            frame.settingsCompactBtn:SetPoint("RIGHT", frame.header, "RIGHT", -2, 0)
        elseif isEmbedded or (isBlizz and frame.blizzChrome) then
            frame.settingsBtn:SetPoint("RIGHT", frame.header, "RIGHT", -2, 0)
        elseif frame.closeBtn then
            frame.settingsBtn:SetPoint("RIGHT", frame.closeBtn, "LEFT", -6, 0)
        end
    end

    local remoteVer = ns.Clan and ns.Clan.latestRemoteVersion
    local hasUpdate = remoteVer and Compat.CompareSemVer(remoteVer, ns.version or "0.0.0") > 0
    UI._LayoutHeaderRightControls(frame, isCompact, hasUpdate, remoteVer, isEmbedded)

    if frame.tabBar then
        local singleEmbedded = IsSingleTabEmbedded()
        frame.tabBar:SetShown(not singleEmbedded)
        frame.tabBar:SetFrameLevel(interactiveBase + 11)
        if isEmbedded then
            AnchorEmbeddedTabBar(isCompact)
        else
            frame.tabBar._scTargetAvailW = nil
            frame.tabBar._scLastStripSig = nil
            frame.tabBar:ClearAllPoints()
            if isBlizz and frame.blizzChrome then
                frame.tabBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 66, -59)
                frame.tabBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -59)
                frame.tabBar:SetHeight(26)
            else
                frame.tabBar:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 11, -6)
                frame.tabBar:SetPoint("TOPRIGHT", frame.header, "BOTTOMRIGHT", -11, -6)
                frame.tabBar:SetHeight(24)
            end
        end
    end

    if frame.filterBar then
        frame.filterBar:SetFrameLevel(interactiveBase + 8)
        frame.filterBar:ClearAllPoints()
        if isEmbedded then
            if IsSingleTabEmbedded() then
                frame.filterBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -8)
                frame.filterBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -8)
            else
                frame.filterBar:SetPoint("TOPLEFT", frame.tabBar, "BOTTOMLEFT", 0, -8)
                frame.filterBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -39)
            end
        elseif isBlizz and frame.blizzChrome then
            frame.filterBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -93)
            frame.filterBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -93)
        else
            frame.filterBar:SetPoint("TOPLEFT", frame.tabBar, "BOTTOMLEFT", 0, -7)
            frame.filterBar:SetPoint("TOPRIGHT", frame.tabBar, "BOTTOMRIGHT", 0, -7)
        end
    end
    local barRuleCol = p.surfaceBorder or p.windowBorder or { 0.40, 0.36, 0.28 }
    if frame.socialChipsBar then
        frame.socialChipsBar:SetFrameLevel(interactiveBase + 8)
        Theme:ApplyBackdrop(frame.socialChipsBar, "none", p)
        if frame.socialChipsBar._bottomRule then
            frame.socialChipsBar._bottomRule:SetColorTexture(barRuleCol[1], barRuleCol[2], barRuleCol[3], 0.40)
        end
        if frame.socialChipsBar.chips then
            for _, cb in ipairs(frame.socialChipsBar.chips) do
                local isAct = (socialFolderFilter == "all" and socialFilter == cb._chipId)
                Theme:StyleButton(cb, isAct and "primary" or "default")
                Theme:SetButtonActive(cb, isAct, isAct and "primary" or "default")
            end
        end
        if frame.socialChipsBar.folderChipBtn then
            Theme:StyleButton(frame.socialChipsBar.folderChipBtn, "primary")
        end
        if UI._ReflowSocialChipsBar then UI._ReflowSocialChipsBar() end
    end
    if frame.socialBar and frame.socialBar._sepLine then
        frame.socialBar._sepLine:SetColorTexture(barRuleCol[1], barRuleCol[2], barRuleCol[3], 0.42)
    end
    if frame.watchBar then
        frame.watchBar:SetFrameLevel(interactiveBase + 8)
        Theme:ApplyBackdrop(frame.watchBar, "none", p)
        if frame.watchBar._bottomRule then
            frame.watchBar._bottomRule:SetColorTexture(barRuleCol[1], barRuleCol[2], barRuleCol[3], 0.40)
        end
    end
    if frame.content then frame.content:SetFrameLevel(interactiveBase + 8) end
    if frame.grip then frame.grip:SetFrameLevel(interactiveBase + 35) end
    if frame._resizeEdges then
        for _, edge in ipairs(frame._resizeEdges) do
            edge:SetFrameLevel(interactiveBase + 34)
        end
    end

    for _, item in ipairs(themeTargets) do
        Theme:StyleButton(item.btn, item.variant)
    end
    ReflowTabStrip()
    if frame.verText then
        local vc = p.textDim or p.textMuted
        if vc then frame.verText:SetTextColor(vc[1], vc[2], vc[3]) end
    end
    if frame.summaryText then
        local c = (isBlizz and p.textGold) or p.textMuted
        frame.summaryText:SetTextColor(c[1], c[2], c[3])
    end
    if frame._embedSummaryText then
        local c = p.textMuted or { 0.72, 0.76, 0.84 }
        frame._embedSummaryText:SetTextColor(c[1], c[2], c[3])
    end
    if frame.altsGoldText then
        frame.altsGoldText:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    if frame.socialInviteBanner then
        Theme:ApplyBackdrop(frame.socialInviteBanner, "surface", p)
        if frame.socialInviteBanner.text then
            frame.socialInviteBanner.text:SetTextColor(p.text[1], p.text[2], p.text[3])
        end
    end
    if modalFrame and modalFrame:IsShown() then
        Theme:ApplyBackdrop(modalFrame, "window", p)
        if modalFrame.title and p.textGold then
            modalFrame.title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
        end
        if modalFrame.topCloseBtn then Theme:StyleButton(modalFrame.topCloseBtn, "default") end
        if modalFrame.helpBtn and modalFrame.helpBtn.RefreshTheme then modalFrame.helpBtn:RefreshTheme() end
        if modalFrame.input and Theme.StyleEditBox then Theme:StyleEditBox(modalFrame.input) end
        if modalFrame.btnSave then Theme:StyleButton(modalFrame.btnSave, "primary") end
        if modalFrame.btnCancel then Theme:StyleButton(modalFrame.btnCancel, "default") end
    end
    if eventModalFrame and eventModalFrame:IsShown() then
        Theme:ApplyBackdrop(eventModalFrame, "window", p)
        if eventModalFrame.topCloseBtn then Theme:StyleButton(eventModalFrame.topCloseBtn, "default") end
        if eventModalFrame.helpBtn and eventModalFrame.helpBtn.RefreshTheme then eventModalFrame.helpBtn:RefreshTheme() end
        if eventModalFrame.btnSave then Theme:StyleButton(eventModalFrame.btnSave, "primary") end
        if eventModalFrame.btnCancel then Theme:StyleButton(eventModalFrame.btnCancel, "default") end
        for _, item in ipairs(eventModalFrame._catBtns or {}) do
            Theme:StyleButton(item.btn, "default")
            Theme:SetButtonActive(item.btn, eventModalFrame._cat == item.id, "default")
        end
        for _, item in ipairs(eventModalFrame._roleBtns or {}) do
            Theme:StyleButton(item.btn, "default")
            Theme:SetButtonActive(item.btn, eventModalFrame._myRole == item.id, "default")
        end
        for _, tb in ipairs(eventModalFrame._timeBtns or {}) do
            Theme:StyleButton(tb, "default")
        end
        for _, pb in ipairs(eventModalFrame._presetBtns or {}) do
            Theme:StyleButton(pb, "default")
        end
    end
    if clanInfoModalFrame and clanInfoModalFrame:IsShown() then
        Theme:ApplyBackdrop(clanInfoModalFrame, "window", p)
        if clanInfoModalFrame.topCloseBtn then Theme:StyleButton(clanInfoModalFrame.topCloseBtn, "default") end
        if clanInfoModalFrame.helpBtn and clanInfoModalFrame.helpBtn.RefreshTheme then clanInfoModalFrame.helpBtn:RefreshTheme() end
        if clanInfoModalFrame.btnSave then Theme:StyleButton(clanInfoModalFrame.btnSave, "primary") end
        if clanInfoModalFrame.btnSync then Theme:StyleButton(clanInfoModalFrame.btnSync, "default") end
        if clanInfoModalFrame.btnCancel then Theme:StyleButton(clanInfoModalFrame.btnCancel, "default") end
        if clanInfoModalFrame.btnRecruit then Theme:StyleButton(clanInfoModalFrame.btnRecruit, "default") end
    end
    if diplomacyModalFrame and diplomacyModalFrame:IsShown() then
        Theme:ApplyBackdrop(diplomacyModalFrame, "window", p)
        if diplomacyModalFrame.topCloseBtn then Theme:StyleButton(diplomacyModalFrame.topCloseBtn, "default") end
        if diplomacyModalFrame.helpBtn and diplomacyModalFrame.helpBtn.RefreshTheme then diplomacyModalFrame.helpBtn:RefreshTheme() end
        if diplomacyModalFrame.btnSave then Theme:StyleButton(diplomacyModalFrame.btnSave, "primary") end
        if diplomacyModalFrame.btnCancel then Theme:StyleButton(diplomacyModalFrame.btnCancel, "default") end
        if diplomacyModalFrame.tgtGuildBtn then Theme:StyleButton(diplomacyModalFrame.tgtGuildBtn, "default") end
    end
    if allianceModalFrame and allianceModalFrame:IsShown() then
        Theme:ApplyBackdrop(allianceModalFrame, "window", p)
        if allianceModalFrame.memberHolder then Theme:ApplyBackdrop(allianceModalFrame.memberHolder, "inset", p) end
        if allianceModalFrame.topCloseBtn then Theme:StyleButton(allianceModalFrame.topCloseBtn, "default") end
        if allianceModalFrame.helpBtn and allianceModalFrame.helpBtn.RefreshTheme then allianceModalFrame.helpBtn:RefreshTheme() end
        if allianceModalFrame.btnSave then Theme:StyleButton(allianceModalFrame.btnSave, "primary") end
        if allianceModalFrame.btnClose then Theme:StyleButton(allianceModalFrame.btnClose, "default") end
        if allianceModalFrame.memberScroll and allianceModalFrame.memberScroll.RefreshTheme then
            allianceModalFrame.memberScroll:RefreshTheme()
        end
    end
    if disambigModalFrame and disambigModalFrame:IsShown() then
        Theme:ApplyBackdrop(disambigModalFrame, "window", p)
        if disambigModalFrame.title and p.textGold then
            disambigModalFrame.title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
        end
        local dc = disambigModalFrame.topCloseBtn or disambigModalFrame.topClose
        if dc then Theme:StyleButton(dc, "default") end
        if disambigModalFrame.helpBtn and disambigModalFrame.helpBtn.RefreshTheme then disambigModalFrame.helpBtn:RefreshTheme() end
        if disambigModalFrame.btnCancel then Theme:StyleButton(disambigModalFrame.btnCancel, "default") end
        for _, rb in ipairs(disambigModalFrame.rows or {}) do
            Theme:StyleButton(rb, "default")
        end
    end
    if UI._confirmModal and UI._confirmModal:IsShown() then
        Theme:ApplyBackdrop(UI._confirmModal, "window", p)
        if UI._confirmModal.title and p.textGold then
            UI._confirmModal.title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
        end
        if UI._confirmModal.topCloseBtn then Theme:StyleButton(UI._confirmModal.topCloseBtn, "default") end
        if UI._confirmModal.helpBtn and UI._confirmModal.helpBtn.RefreshTheme then UI._confirmModal.helpBtn:RefreshTheme() end
        if UI._confirmModal.btnConfirm then Theme:StyleButton(UI._confirmModal.btnConfirm, UI._confirmModal._confirmVariant or "danger") end
        if UI._confirmModal.btnCancel then Theme:StyleButton(UI._confirmModal.btnCancel, "default") end
    end
    if UI._rosterHistoryModal and UI._rosterHistoryModal:IsShown() then
        local hm = UI._rosterHistoryModal
        Theme:ApplyBackdrop(hm, "window", p)
        if hm.title and p.textGold then
            hm.title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
        end
        if hm.listHolder then Theme:ApplyBackdrop(hm.listHolder, "inset", p) end
        if hm.closeBtn then Theme:StyleButton(hm.closeBtn, "default") end
        if hm.helpBtn and hm.helpBtn.RefreshTheme then hm.helpBtn:RefreshTheme() end
        if hm.clearBtn then Theme:StyleButton(hm.clearBtn, "danger") end
        if hm.copyBtn then Theme:StyleButton(hm.copyBtn, "default") end
        if hm.limitBtn then Theme:StyleButton(hm.limitBtn, "default") end
        if hm.scroll and hm.scroll.RefreshTheme then hm.scroll:RefreshTheme() end
    end
    if UI._modals then
        for _, subM in pairs(UI._modals) do
            if subM and subM:IsShown() then
                Theme:ApplyBackdrop(subM, "window", p)
                if subM._title and p.textGold then
                    subM._title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
                end
                if subM.closeX then Theme:StyleButton(subM.closeX, "default") end
                if subM.helpBtn and subM.helpBtn.RefreshTheme then subM.helpBtn:RefreshTheme() end
                if subM.btnSave then Theme:StyleButton(subM.btnSave, "primary") end
                if subM.btnCancel then Theme:StyleButton(subM.btnCancel, "default") end
                if subM.btnClose then Theme:StyleButton(subM.btnClose, "default") end
                if subM.btnNew then Theme:StyleButton(subM.btnNew, "primary") end
                if subM.btnCopy then Theme:StyleButton(subM.btnCopy, "default") end
                if subM.btnClear then Theme:StyleButton(subM.btnClear, "danger") end
                for _, item in ipairs(subM._roleBtns or {}) do
                    Theme:StyleButton(item.btn, "default")
                    Theme:SetButtonActive(item.btn, subM._role == item.id, "default")
                end
                for _, item in ipairs(subM._availBtns or {}) do
                    Theme:StyleButton(item.btn, "default")
                    Theme:SetButtonActive(item.btn, subM._avail == item.id, "default")
                end
                if subM.recCb then Theme:StyleCheckbox(subM.recCb, subM._recLbl) end
                if subM.enCb then Theme:StyleCheckbox(subM.enCb, subM._enLbl) end
                if subM.scroll and subM.scroll.RefreshTheme then subM.scroll:RefreshTheme() end
            end
        end
    end
    if scrollList then
        scrollList:RefreshTheme()
    end
    if clanPanel then
        if clanPanel.eventsScroll then clanPanel.eventsScroll:RefreshTheme() end
        if clanPanel.peersScroll then clanPanel.peersScroll:RefreshTheme() end
    end
    if groupPanel and groupPanel.RefreshTheme then
        groupPanel:RefreshTheme()
    end
    if chatPanel and chatPanel.RefreshTheme then
        chatPanel:RefreshTheme()
    end
    if altsPanel and altsPanel.RefreshTheme and not (embedContainers.alts and embedContainers.alts:IsShown()) then
        altsPanel:RefreshTheme()
    end
    for tabKey, container in pairs(embedContainers) do
        if container:IsShown() then
            ApplySingleEmbedTheme(tabKey, true)
        end
    end
    if not skipRefresh then
        UI:Refresh()
    end
    local openModals = { modalFrame, eventModalFrame, clanInfoModalFrame, diplomacyModalFrame, allianceModalFrame, disambigModalFrame, UI._confirmModal, UI._rosterHistoryModal }
    if UI._modals then
        for _, subM in pairs(UI._modals) do
            openModals[#openModals + 1] = subM
        end
    end
    for _, shownModal in ipairs(openModals) do
        if shownModal and shownModal:IsShown() then
            if shownModal.topCloseBtn then shownModal.topCloseBtn._scLevelOffset = 12 end
            if shownModal.topClose then shownModal.topClose._scLevelOffset = 12 end
            SyncSubtreeButtonLayers(shownModal, 8)
        end
    end
    UI:SyncFrameSectionLayers()
    UI:EnsureMainFrameDraggable()
end

local function SetupMainFrameResizeHandles(targetFrame)
    if not targetFrame then return end

    local function StopActiveResize(saveResult)
        if targetFrame._scSizeWatch then
            targetFrame._scSizeWatch:SetScript("OnUpdate", nil)
            targetFrame._scSizeWatch:Hide()
        end
        if not targetFrame._scSizing then
            return
        end
        targetFrame._scSizing = false
        pcall(targetFrame.StopMovingOrSizing, targetFrame)
        local minW, minH, maxW, maxH = ApplyStandaloneResizeBounds(targetFrame)
        local curW = math.floor((targetFrame:GetWidth() or 790) + 0.5)
        local curH = math.floor((targetFrame:GetHeight() or 520) + 0.5)
        local clampedW = math.max(minW, math.min(maxW, curW))
        local clampedH = math.max(minH, math.min(maxH, curH))
        if clampedW ~= curW or clampedH ~= curH then
            targetFrame:SetSize(clampedW, clampedH)
        end
        if saveResult then
            if targetFrame._scSavePosition then
                targetFrame._scSavePosition()
            end
            if Theme and Theme.RestoreWindowPosition then
                Theme:RestoreWindowPosition(targetFrame, "main", false)
            end
            SaveGeometry()
        end
        ReflowTabStrip()
        if targetFrame._scReflowResize then
            targetFrame._scReflowResize()
        end
        UI:SyncFrameSectionLayers()
    end

    local function BeginResize(point)
        if embeddedState.active or targetFrame._scLocked or targetFrame._scDragging then
            return
        end
        if UIParent and targetFrame:GetParent() ~= UIParent then
            return
        end
        if targetFrame._scSizing then
            StopActiveResize(false)
        end
        targetFrame:SetResizable(true)
        ApplyStandaloneResizeBounds(targetFrame)
        -- Anchor opposite corner before StartSizing so CENTER anchoring never causes 2x symmetric expansion or edge drift.
        if point == "BOTTOMLEFT" then
            local right, top = targetFrame:GetRight(), targetFrame:GetTop()
            if right and top then
                targetFrame:ClearAllPoints()
                targetFrame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
            end
        else
            local left, top = targetFrame:GetLeft(), targetFrame:GetTop()
            if left and top then
                targetFrame:ClearAllPoints()
                targetFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            end
        end
        if targetFrame.Raise then
            pcall(targetFrame.Raise, targetFrame)
        end
        targetFrame._scSizing = true
        local ok = pcall(targetFrame.StartSizing, targetFrame, point)
        if not ok then
            targetFrame._scSizing = false
            return
        end
        if not targetFrame._scSizeWatch then
            local sw = CreateFrame("Frame", nil, targetFrame)
            sw:Hide()
            sw._scSizeOnUpdateFn = function()
                if not targetFrame._scSizing then
                    targetFrame._scSizeWatch:SetScript("OnUpdate", nil)
                    targetFrame._scSizeWatch:Hide()
                    return
                end
                if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                    StopActiveResize(true)
                end
            end
            targetFrame._scSizeWatch = sw
        end
        targetFrame._scSizeWatch:Show()
        targetFrame._scSizeWatch:SetScript("OnUpdate", targetFrame._scSizeWatch._scSizeOnUpdateFn)
    end

    local grip = CreateFrame("Button", nil, targetFrame)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetHitRectInsets(-6, -4, -6, -4)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" then
            BeginResize("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function(_, btn)
        if btn == "LeftButton" then
            StopActiveResize(true)
        elseif btn == "RightButton" and not embeddedState.active and not targetFrame._scLocked then
            ApplyStandaloneResizeBounds(targetFrame)
            local defW, defH = GetResponsiveDefaultMainSize()
            targetFrame:SetSize(defW, defH)
            if targetFrame._scSavePosition then
                targetFrame._scSavePosition()
            end
            if Theme and Theme.RestoreWindowPosition then
                Theme:RestoreWindowPosition(targetFrame, "main", false)
            end
            SaveGeometry()
            ReflowTabStrip()
            if targetFrame._scReflowResize then
                targetFrame._scReflowResize()
            end
            ns:Print("%s", L["Window size reset to default."])
        end
    end)
    grip:SetScript("OnHide", function()
        StopActiveResize(false)
    end)
    grip:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOPLEFT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Resize Window"], 1, 0.85, 0.25)
            GameTooltip:AddLine(L["Drag corner or border to resize.\nRight-click corner to reset size."], 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end
    end)
    grip:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    targetFrame.grip = grip

    local edges = {}
    local function MakeEdgeHandle(resizePoint, setupFn)
        local edge = CreateFrame("Button", nil, targetFrame)
        edge:EnableMouse(true)
        setupFn(edge)
        local hl = edge:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.95, 0.78, 0.28, 0.32)
        edge:SetScript("OnMouseDown", function(_, btn)
            if btn == "LeftButton" then
                BeginResize(resizePoint)
            end
        end)
        edge:SetScript("OnMouseUp", function(_, btn)
            if btn == "LeftButton" then
                StopActiveResize(true)
            end
        end)
        edge:SetScript("OnHide", function()
            StopActiveResize(false)
        end)
        edges[#edges + 1] = edge
    end

    MakeEdgeHandle("RIGHT", function(e)
        e:SetWidth(7)
        e:SetPoint("TOPRIGHT", targetFrame, "TOPRIGHT", 0, -56)
        e:SetPoint("BOTTOMRIGHT", targetFrame, "BOTTOMRIGHT", 0, 22)
    end)
    MakeEdgeHandle("BOTTOM", function(e)
        e:SetHeight(7)
        e:SetPoint("BOTTOMLEFT", targetFrame, "BOTTOMLEFT", 20, 0)
        e:SetPoint("BOTTOMRIGHT", targetFrame, "BOTTOMRIGHT", -22, 0)
    end)
    MakeEdgeHandle("BOTTOMLEFT", function(e)
        e:SetSize(16, 16)
        e:SetPoint("BOTTOMLEFT", targetFrame, "BOTTOMLEFT", 2, 2)
        e:SetHitRectInsets(-4, -6, -6, -4)
    end)

    targetFrame._resizeEdges = edges
    targetFrame._scStopResize = StopActiveResize
end

local function RestoreStandalonePlacement()
    if not frame then return end
    frame._scLocked = false
    frame._scSizing = false
    frame._scDragging = false
    if frame._scDragWatch then
        frame._scDragWatch:SetScript("OnUpdate", nil)
        frame._scDragWatch:Hide()
    end
    if frame._scSizeWatch then
        frame._scSizeWatch:SetScript("OnUpdate", nil)
        frame._scSizeWatch:Hide()
    end
    if frame:GetParent() ~= UIParent then
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombatNow then
            frame:SetParent(UIParent)
        end
    end
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    local minW, minH, maxW, maxH = ApplyStandaloneResizeBounds(frame)
    local defW, defH = GetResponsiveDefaultMainSize()
    local savedW, savedH
    if Theme and Theme.GetSavedWindowSize then
        savedW, savedH = Theme:GetSavedWindowSize("main")
    end
    local hasResPos = Theme and Theme.HasSavedWindowPosition and Theme:HasSavedWindowPosition("main")
    local targetW = math.max(minW, math.min(maxW, savedW or defW))
    local targetH = math.max(minH, math.min(maxH, savedH or defH))
    frame:SetSize(targetW, targetH)
    local restored = Theme and Theme.RestoreWindowPosition and Theme:RestoreWindowPosition(frame, "main", false)
    if not restored then
        frame:ClearAllPoints()
        local w = ns.db and ns.db.window
        if (not hasResPos) and (not (Theme and Theme.EnsureResolutionPositionsMigrated)) and w and w.point and w.x and w.y then
            frame:SetPoint(w.point, UIParent, w.relativePoint or w.point, w.x, w.y)
            if frame._scSavePosition then
                frame._scSavePosition()
            end
            if Theme and Theme.RestoreWindowPosition then
                Theme:RestoreWindowPosition(frame, "main", false)
            end
        else
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end
    frame:SetAlpha(1)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(600)
    UI:EnsureMainFrameDraggable()
end

function UI._CreateSocialChipsBar(parentFrame, filterBar, themeTargets)
    local bar = CreateFrame("Frame", nil, parentFrame, "BackdropTemplate")
    bar:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -2)
    bar:SetPoint("TOPRIGHT", filterBar, "BOTTOMRIGHT", 0, -2)
    bar:SetHeight(24)
    local bottomRule = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    bottomRule:SetHeight(1)
    bottomRule:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bottomRule:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    bottomRule:SetColorTexture(0.45, 0.40, 0.30, 0.40)
    bar._bottomRule = bottomRule
    bar:Hide()
    parentFrame.socialChipsBar = bar

    local chipDefs = {
        {
            id = "all",
            title = L["All"],
            tex = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
            tc = { 0.08, 0.92, 0.08, 0.92 },
            sz = 15,
            activeColor = { 0.96, 0.76, 0.22 },
            countKey = "dirTotal",
        },
        {
            id = "wow",
            title = L["Online in WoW"],
            tex = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon",
            sz = 15,
            activeColor = { 0.25, 0.90, 0.48 },
            isWoWOnline = true,
            keepColor = true,
        },
        {
            id = "friend",
            title = L["Friends"],
            tex = "Interface\\Icons\\INV_Misc_GroupLooking",
            tc = { 0.08, 0.92, 0.08, 0.92 },
            sz = 15,
            activeColor = { 0.48, 0.85, 1.0 },
            countKey = "friendTotal",
        },
        {
            id = "bnet",
            title = L["Battle.net"],
            tex = "Interface\\ChatFrame\\UI-ChatIcon-BattleNet",
            sz = 15,
            activeColor = { 0.30, 0.78, 1.0 },
            countKey = "bnetTotal",
        },
        {
            id = "guild",
            title = L["Guild"],
            tex = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
            tc = { 0.08, 0.92, 0.08, 0.92 },
            sz = 16,
            activeColor = { 0.28, 0.88, 0.45 },
            countKey = "onlineGuild",
            guildOnly = true,
        },
        {
            id = "fav",
            title = L["Favorites"],
            tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
            sz = 14,
            activeColor = { 0.98, 0.80, 0.20 },
            isFav = true,
        },
        {
            id = "sc",
            title = "[SC]",
            tex = "Interface\\AddOns\\SocialCentral\\Media\\icon",
            sz = 14,
            activeColor = { 0.35, 0.80, 1.0 },
        },
        {
            id = "good",
            title = L["Good Partner (+)"],
            tex = "Interface\\RAIDFRAME\\ReadyCheck-Ready",
            sz = 14,
            activeColor = { 0.35, 0.92, 0.50 },
        },
        {
            id = "avoid",
            title = L["Avoid List"],
            tex = "Interface\\RAIDFRAME\\ReadyCheck-NotReady",
            sz = 14,
            activeColor = { 1.0, 0.35, 0.35 },
            isAvoid = true,
        },
        {
            id = "recent",
            title = L["Recent Companions"],
            tex = "Interface\\Icons\\INV_Misc_PocketWatch_01",
            tc = { 0.08, 0.92, 0.08, 0.92 },
            sz = 14,
            activeColor = { 0.45, 0.80, 1.0 },
        },
        {
            id = "blocked",
            title = L["Account Ignores"],
            tex = "Interface\\TARGETINGFRAME\\UI-TargetingFrame-Skull",
            sz = 14,
            activeColor = { 0.96, 0.35, 0.35 },
            isBlocked = true,
        },
    }
    local chips = {}
    for _, def in ipairs(chipDefs) do
        local btn = Theme:CreateButton(bar, 22, 22, "", "default")
        btn._chipId = def.id
        btn._chipDef = def
        btn._guildOnly = def.guildOnly == true
        Theme:ConfigureIconButton(btn, 22, 22, def.tex, {
            size = def.sz or 14,
            texCoord = def.tc,
            toggle = true,
            quietInactive = true,
            active = (socialFilter == def.id),
            activeColor = def.activeColor,
            keepColorWhenInactive = def.keepColor == true,
            tooltipFn = function()
                local t = def.title
                local d = nil
                if def.isWoWOnline then
                    local st = bar._stats
                    local n = st and math.max(0, (st.onlineTotal or 0) - (st.bnetOnlineApp or 0)) or 0
                    if n > 0 then
                        t = t .. " (" .. tostring(n) .. ")"
                    end
                    d = L["Shows friends and guildmates currently playing World of Warcraft."]
                elseif def.countKey then
                    local n = (bar._stats and bar._stats[def.countKey]) or 0
                    if n > 0 then
                        t = t .. " (" .. tostring(n) .. ")"
                    end
                elseif def.isFav then
                    local favCnt = (ns.Social and ns.Social.GetFavoriteCount) and ns.Social:GetFavoriteCount() or 0
                    d = L["Saved favorites: %d"]:format(favCnt)
                elseif def.isAvoid and ns.Social and ns.Social.GetAvoidCount then
                    local aCnt = ns.Social:GetAvoidCount()
                    if aCnt > 0 then
                        t = t .. " (" .. tostring(aCnt) .. ")"
                    end
                    d = L["Players flagged to Avoid (including early dungeon/raid leavers you added)."]
                elseif def.isBlocked and ns.Store and ns.Store.GetAccountIgnoresCount then
                    local bCnt = ns.Store:GetAccountIgnoresCount()
                    if bCnt > 0 then
                        t = t .. " (" .. tostring(bCnt) .. ")"
                    end
                end
                return t, d
            end,
        })
        themeTargets[#themeTargets + 1] = { btn = btn, variant = "default" }
        btn:SetScript("OnClick", function()
            socialFilter = def.id
            socialFolderFilter = "all"
            UI:Refresh(true)
        end)
        chips[#chips + 1] = btn
    end
    bar.chips = chips

    local offlineBtn = Theme:CreateButton(bar, 22, 22, "", "default")
    Theme:ApplyOnlineOfflineOrb(offlineBtn, true, 22, 22)
    themeTargets[#themeTargets + 1] = { btn = offlineBtn, variant = "default" }
    offlineBtn:SetScript("OnClick", function()
        if ns.db and ns.db.settings then
            ns.db.settings.socialShowOffline = (ns.db.settings.socialShowOffline == false)
        end
        UI:Refresh(true)
    end)
    parentFrame.socialOfflineBtn = offlineBtn

    local folderChipBtn = Theme:CreateButton(bar, 82, 20, "", "primary")
    folderChipBtn:SetScript("OnClick", function()
        socialFolderFilter = "all"
        UI:Refresh(true)
    end)
    folderChipBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        local fLbl = (socialFolderFilter == "__none") and L["Unassigned (No Folder)"] or tostring(socialFolderFilter)
        GameTooltip:AddLine(L["Social Folder"] .. ": " .. fLbl, 1.0, 0.84, 0.28)
        GameTooltip:AddLine(L["Click to clear the active folder filter."], 0.82, 0.88, 0.94, true)
        GameTooltip:Show()
    end)
    folderChipBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    folderChipBtn:Hide()
    bar.folderChipBtn = folderChipBtn
    themeTargets[#themeTargets + 1] = { btn = folderChipBtn, variant = "primary" }

    local summaryText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summaryText:SetJustifyH("RIGHT")
    summaryText:SetWordWrap(false)
    summaryText:Hide()
    bar.summaryText = summaryText

    local sepLine = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    sepLine:SetSize(1, 16)
    sepLine:SetColorTexture(0.68, 0.62, 0.48, 0.38)
    sepLine:Hide()
    bar._sepLine = sepLine

    UI._ReflowSocialChipsBar = function()
        if not bar then return end
        local avail = math.floor((bar:GetWidth() or 0) + 0.5)
        if avail <= 0 then
            avail = math.floor(((parentFrame:GetWidth() or 790) - 34) + 0.5)
        end
        offlineBtn:ClearAllPoints()
        offlineBtn:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
        local rightUsed = math.floor((offlineBtn:GetWidth() or 22) + 0.5) + 6
        local rightAnchor = offlineBtn

        local hasFolderFilter = (socialFolderFilter ~= "all")
        if folderChipBtn then
            if hasFolderFilter then
                local fLbl = (socialFolderFilter == "__none") and L["No Folder"] or tostring(socialFolderFilter)
                if #fLbl > 14 then
                    fLbl = fLbl:sub(1, 13) .. ".."
                end
                Theme:SetButtonText(folderChipBtn, fLbl .. " ×")
                Theme:AutoFitButton(folderChipBtn, 52, 14, 130)
                local fw = math.floor((folderChipBtn:GetWidth() or 64) + 0.5)
                folderChipBtn:ClearAllPoints()
                folderChipBtn:SetPoint("RIGHT", rightAnchor, "LEFT", -4, 0)
                folderChipBtn:Show()
                rightAnchor = folderChipBtn
                rightUsed = rightUsed + fw + 4
            else
                folderChipBtn:Hide()
            end
        end

        local maxLeft = math.max(60, avail - rightUsed)
        local showGuild = (not Compat or not Compat.ShouldShowGuildFeatures) or Compat.ShouldShowGuildFeatures()
        local visCount = 0
        local hasSep = false
        for idx, btn in ipairs(chips) do
            if not (btn._guildOnly and not showGuild) then
                visCount = visCount + 1
                if idx >= 6 then hasSep = true end
            end
        end
        local needNormal = 3 + (visCount * 22) + (math.max(0, visCount - 1) * 2) + (hasSep and 5 or 0)
        local useMini = (needNormal > maxLeft)
        local chipW = useMini and 20 or 22
        local chipGap = useMini and 1 or 2
        local sepGap = useMini and 3 or 5
        local cursorX = useMini and 2 or 3
        local sepPlaced = false
        for idx, btn in ipairs(chips) do
            if btn._guildOnly and not showGuild then
                btn:Hide()
            else
                if math.abs((btn:GetWidth() or 22) - chipW) >= 1 then
                    btn:SetSize(chipW, chipW)
                end
                if (not sepPlaced) and idx >= 6 and bar._sepLine and (cursorX + chipW + sepGap) <= maxLeft then
                    sepPlaced = true
                    bar._sepLine:ClearAllPoints()
                    bar._sepLine:SetPoint("LEFT", bar, "LEFT", cursorX + 1, 0)
                    bar._sepLine:Show()
                    cursorX = cursorX + sepGap
                end
                if (cursorX + chipW) <= maxLeft then
                    btn:ClearAllPoints()
                    btn:SetPoint("LEFT", bar, "LEFT", cursorX, 0)
                    btn:Show()
                    cursorX = cursorX + chipW + chipGap
                else
                    btn:Hide()
                end
            end
        end
        if bar._sepLine and not sepPlaced then
            bar._sepLine:Hide()
        end
        if summaryText then
            local st = bar._stats
            local spareW = maxLeft - cursorX - 10
            if st and spareW >= 120 then
                local wowOn = math.max(0, (st.onlineTotal or 0) - (st.bnetOnlineApp or 0))
                local bnOn = (st.bnetOnlineWoW or 0) + (st.bnetOnlineApp or 0)
                local sumStr = string.format("|cff4ce07a%d|r WoW · |cff58b8ff%d|r BNet · |cff9da7b5%d|r", wowOn, bnOn, st.dirTotal or 0)
                summaryText:SetText(sumStr)
                summaryText:ClearAllPoints()
                summaryText:SetPoint("RIGHT", rightAnchor, "LEFT", -8, 0)
                summaryText:SetPoint("LEFT", bar, "LEFT", cursorX + 6, 0)
                summaryText:Show()
            else
                summaryText:Hide()
            end
        end
    end
    bar:SetScript("OnSizeChanged", function()
        if UI._ReflowSocialChipsBar then UI._ReflowSocialChipsBar() end
    end)
    return bar
end

function UI._BuildMainFrameUnsafe()
    frame = CreateFrame("Frame", "SocialCentralFrame", UIParent, "BackdropTemplate")
    local minW, minH, maxW, maxH = ApplyStandaloneResizeBounds(frame)
    local w = ns.db and ns.db.window or { width = 790, height = 520 }
    local initW = math.max(minW, math.min(maxW, w.width or 790))
    local initH = math.max(minH, math.min(maxH, w.height or 520))
    frame:SetSize(initW, initH)
    frame:SetPoint("CENTER")

    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    if frame.EnableMouseWheel then
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function() end)
    end
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(600)
    if frame.SetToplevel then
        frame:SetToplevel(true)
    end
    frame:Hide()
    table.insert(UISpecialFrames, "SocialCentralFrame")

    -- Mandatory 100% opaque solid background backing on main window
    if not frame._solidOpaqueBg then
        frame._solidOpaqueBg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        frame._solidOpaqueBg:SetAllPoints(frame)
    end
    frame._solidOpaqueBg:SetTexture(WHITE8X8)
    frame._solidOpaqueBg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
    frame._solidOpaqueBg:Show()

    -- WoW Forever native interior textures when embedded inside official windows
    local embeddedArtBg = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    embeddedArtBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -34)
    embeddedArtBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    if Theme:HasAtlas("groupfinder-background") then
        embeddedArtBg:SetAtlas("groupfinder-background", false)
    else
        embeddedArtBg:SetTexture(WHITE8X8)
        embeddedArtBg:SetVertexColor(0.07, 0.065, 0.06, 1.0)
    end
    embeddedArtBg:Hide()
    frame._embeddedArtBg = embeddedArtBg

    local embeddedHeaderStone = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    embeddedHeaderStone:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    embeddedHeaderStone:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    embeddedHeaderStone:SetHeight(36)
    if Theme:HasAtlas("groupfinder-Stat-StoneBG") then
        embeddedHeaderStone:SetAtlas("groupfinder-Stat-StoneBG", false)
    else
        embeddedHeaderStone:SetTexture(WHITE8X8)
        embeddedHeaderStone:SetVertexColor(0.11, 0.10, 0.09, 1.0)
    end
    embeddedHeaderStone:Hide()
    frame._embeddedHeaderStone = embeddedHeaderStone

    local embeddedHeaderSep = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    embeddedHeaderSep:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -34)
    embeddedHeaderSep:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -34)
    if Theme:HasAtlas("Options_HorizontalDivider") then
        embeddedHeaderSep:SetAtlas("Options_HorizontalDivider", false)
        embeddedHeaderSep:SetHeight(4)
        embeddedHeaderSep:SetVertexColor(0.90, 0.78, 0.48, 0.85)
    else
        embeddedHeaderSep:SetHeight(1)
        embeddedHeaderSep:SetTexture(WHITE8X8)
        embeddedHeaderSep:SetVertexColor(0.68, 0.54, 0.24, 0.72)
    end
    embeddedHeaderSep:Hide()
    frame._embeddedHeaderSep = embeddedHeaderSep

    local embeddedInsideFrame = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    embeddedInsideFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -34)
    embeddedInsideFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    if Theme:HasAtlas("common-insideframe") then
        embeddedInsideFrame:SetAtlas("common-insideframe", false)
    else
        embeddedInsideFrame:Hide()
    end
    embeddedInsideFrame:Hide()
    frame._embeddedInsideFrame = embeddedInsideFrame

    local blizzOk, blizzChrome = pcall(CreateFrame, "Frame", "SocialCentralBlizzChrome", frame, "ButtonFrameTemplate")
    if blizzOk and blizzChrome then
        blizzChrome._scSkipLayerSync = true
        blizzChrome:SetAllPoints(frame)
        blizzChrome:SetFrameLevel(math.max(1, (frame:GetFrameLevel() or 600) + 1))
        DisableChromeMouseRecursive(blizzChrome, blizzChrome.CloseButton, 4)
        local pTex = (blizzChrome.PortraitContainer and blizzChrome.PortraitContainer.portrait) or blizzChrome.portrait
        if pTex and SetPortraitToTexture then
            pcall(SetPortraitToTexture, pTex, "Interface\\AddOns\\SocialCentral\\Media\\icon")
        elseif blizzChrome.SetPortraitToAsset then
            pcall(blizzChrome.SetPortraitToAsset, blizzChrome, "Interface\\AddOns\\SocialCentral\\Media\\icon")
        end
        if blizzChrome.Bg and blizzChrome.Bg.SetVertexColor then
            pcall(blizzChrome.Bg.SetVertexColor, blizzChrome.Bg, 0.14, 0.13, 0.12, 1.0)
        end
        if blizzChrome.Inset then
            local marbleBg = blizzChrome.Inset:CreateTexture(nil, "BACKGROUND")
            marbleBg:SetAllPoints()
            if Theme:HasAtlas("groupfinder-background") then
                marbleBg:SetAtlas("groupfinder-background", false)
            else
                marbleBg:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
                marbleBg:SetVertexColor(0.20, 0.19, 0.18, 1.0)
            end
            blizzChrome.marbleBg = marbleBg
        end
        local titleStr = "SocialCentral v" .. (ns.version or "0.0.0")
        local titleWidget = (blizzChrome.TitleContainer and blizzChrome.TitleContainer.TitleText) or blizzChrome.TitleText
        if blizzChrome.SetTitle then
            pcall(blizzChrome.SetTitle, blizzChrome, titleStr)
        elseif titleWidget then
            titleWidget:SetText(titleStr)
        end
        if titleWidget and titleWidget.SetTextColor then
            pcall(titleWidget.SetTextColor, titleWidget, 1.0, 0.82, 0.0)
        end
        if blizzChrome.CloseButton then
            ConfigureBlizzCloseButton(blizzChrome.CloseButton)
        end
        blizzChrome:HookScript("OnShow", function(self)
            if self.CloseButton then
                ConfigureBlizzCloseButton(self.CloseButton)
            elseif frame and frame.closeBtn then
                RaiseWindowCloseButton(frame.closeBtn)
            end
        end)
        blizzChrome:Hide()
        frame.blizzChrome = blizzChrome
    end

    -- Header Bar
    local header = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(34)
    header:EnableMouse(true)
    frame.header = header

    local blizzHeaderShelf = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
    blizzHeaderShelf:SetPoint("TOPLEFT", header, "TOPLEFT", -4, 1)
    blizzHeaderShelf:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 4, -1)
    if Theme:HasAtlas("groupfinder-Stat-StoneBG") then
        blizzHeaderShelf:SetAtlas("groupfinder-Stat-StoneBG", false)
        blizzHeaderShelf:SetAlpha(0.55)
    else
        blizzHeaderShelf:SetColorTexture(0.11, 0.10, 0.08, 0.65)
    end
    blizzHeaderShelf:Hide()
    frame._blizzHeaderShelf = blizzHeaderShelf

    local blizzTitleDrag = CreateFrame("Frame", nil, frame)
    blizzTitleDrag._scSkipLayerSync = true
    blizzTitleDrag:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 2)
    blizzTitleDrag:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, 2)
    blizzTitleDrag:SetHeight(28)
    blizzTitleDrag:EnableMouse(true)
    blizzTitleDrag:Hide()
    frame.blizzTitleDrag = blizzTitleDrag

    local blizzPortraitDrag = CreateFrame("Frame", nil, frame)
    blizzPortraitDrag._scSkipLayerSync = true
    blizzPortraitDrag:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
    blizzPortraitDrag:SetSize(68, 60)
    blizzPortraitDrag:EnableMouse(true)
    blizzPortraitDrag:Hide()
    frame.blizzPortraitDrag = blizzPortraitDrag

    local dragHandles = { header, blizzTitleDrag, blizzPortraitDrag }
    Theme:MakeMovable(frame, {
        key = "main",
        skipAutoRestore = true,
        handles = dragHandles,
        onStop = SaveGeometry,
        onReset = function(win)
            if embeddedState.active or not win then return end
            ApplyStandaloneResizeBounds(win)
            local defW, defH = GetResponsiveDefaultMainSize()
            win:SetSize(defW, defH)
            win:ClearAllPoints()
            win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            if win._scReflowResize then
                win._scReflowResize()
            end
            UI:SyncFrameSectionLayers()
        end,
    })

    local headerIcon = header:CreateTexture(nil, "ARTWORK")
    headerIcon:SetSize(20, 20)
    headerIcon:SetPoint("LEFT", 12, 0)
    headerIcon:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\icon")
    frame.headerIcon = headerIcon

    local title = header:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    title:SetPoint("LEFT", headerIcon, "RIGHT", 7, 0)
    title:SetText("SocialCentral")
    frame.titleText = title

    local verText = header:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    verText:SetPoint("LEFT", title, "RIGHT", 8, -1)
    verText:SetText("v" .. (ns.version or "dev"))
    frame.verText = verText

    local summaryText = header:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    summaryText:SetPoint("LEFT", verText, "RIGHT", 16, 0)
    frame.summaryText = summaryText

    local okClose, closeBtn = pcall(CreateFrame, "Button", "SocialCentralCloseButton", frame, "UIPanelCloseButton")
    if not okClose or not closeBtn then
        closeBtn = CreateFrame("Button", "SocialCentralCloseButton", frame)
        SetupFallbackCloseButton(closeBtn)
    end
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -6, 0)
    closeBtn:SetHitRectInsets(-5, -5, -5, -5)
    closeBtn:SetScript("OnClick", function() frame:Hide() end)
    closeBtn:HookScript("OnShow", function(self)
        RaiseWindowCloseButton(self)
    end)
    RaiseWindowCloseButton(closeBtn)
    frame.closeBtn = closeBtn
    frame.blizzCloseBtn = closeBtn

    local settingsBtn = Theme:CreateButton(header, 90, 22, L["Settings"], "default")
    Theme:AutoFitButton(settingsBtn, 82, 18, 132)
    settingsBtn:SetPoint("RIGHT", header, "RIGHT", -2, 0)
    settingsBtn:SetScript("OnClick", function()
        if ns.Settings then ns.Settings:Open() end
    end)
    frame.settingsBtn = settingsBtn
    themeTargets[#themeTargets + 1] = { btn = settingsBtn, variant = "default" }

    -- Compact Settings gear icon shown on narrow embedded official windows (< 540px)
    local settingsCompactBtn = CreateFrame("Button", "SocialCentralCompactSettingsButton", header)
    settingsCompactBtn:SetSize(22, 22)
    settingsCompactBtn:SetPoint("RIGHT", header, "RIGHT", -2, 0)
    local scIcon = settingsCompactBtn:CreateTexture(nil, "ARTWORK")
    scIcon:SetAllPoints()
    scIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    scIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local scHl = settingsCompactBtn:CreateTexture(nil, "HIGHLIGHT")
    scHl:SetAllPoints()
    scHl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    scHl:SetBlendMode("ADD")
    settingsCompactBtn:SetScript("OnClick", function()
        if ns.Settings then ns.Settings:Open() end
    end)
    settingsCompactBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOMLEFT")
            GameTooltip:SetText(L["Settings"], 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    settingsCompactBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    settingsCompactBtn:Hide()
    frame.settingsCompactBtn = settingsCompactBtn

    local textSizeBtn = UI._BuildHeaderTextSizeButton(header)
    if textSizeBtn then
        textSizeBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
        frame.textSizeBtn = textSizeBtn
        themeTargets[#themeTargets + 1] = { btn = textSizeBtn, variant = "default" }
    end

    local updateBtn = Theme:CreateButton(header, 82, 22, L["Update"], "default")
    Theme:AutoFitButton(updateBtn, 76, 16, 145)
    updateBtn:SetPoint("RIGHT", textSizeBtn or settingsBtn, "LEFT", -6, 0)
    updateBtn:SetScript("OnClick", function()
        UI:OpenUpdateModal()
    end)
    UI._AttachUpdateButtonTooltip(updateBtn)
    updateBtn:Hide()
    frame.updateBtn = updateBtn
    themeTargets[#themeTargets + 1] = { btn = updateBtn, variant = "default" }

    local quickBtn = BuildEmbeddedHostQuickButton(header, "O")
    if quickBtn then
        quickBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
        frame.quickBtn = quickBtn
    end

    local headerHelp = AddHelp(
        header,
        quickBtn or settingsBtn,
        L["Help: SocialCentral Overview"],
        L["Blizzard-safe social center integrating Friends, Guild, Battle.net, Friendly Nearby, Alts Gold, Watchlist (/who), and Clan Hub."],
        L["Use '/sc', '/sc ask' (Chromie's Encyclopedia), or '/sc config', or click '?' / the hourglass button anytime for help."],
        "RIGHT",
        "LEFT",
        -6,
        0,
        {
            key = "overview_header_help",
            guideTopic = "overview",
            target = header,
            moreInfoLabel = L["Explore more window parts >"],
            detailBackLabel = L["< Back to summary"],
            steps = {
                {
                    title = L["Help: SocialCentral Overview"],
                    tag = "1/4 · " .. L["Tabs"],
                    text = L["Switch Watchlist, Social, Chats, Guild, Group, Nearby & Alts here."],
                    target = function() return frame and frame.tabBar end,
                },
                {
                    title = L["Live Search & Filters"],
                    tag = "2/4 · " .. L["Search & Filters"],
                    text = L["Every tab has live search and quick filter buttons right below."],
                    target = function()
                        return frame and ((frame.filterBar and frame.filterBar:IsShown() and frame.filterBar) or frame.content)
                    end,
                },
                {
                    title = L["Themes, Text Size & Embedded Windows"],
                    tag = "3/4 · " .. L["Appearance"],
                    text = L["Also click 'Aa' at the top right (or press A- / A+) anytime to adjust window text size, or use [SC] tabs inside WoW windows."],
                    target = function()
                        return frame and (frame.textSizeBtn or (frame.settingsBtn and frame.settingsBtn:IsShown() and frame.settingsBtn) or frame.settingsCompactBtn or frame.quickBtn or frame.tabBar)
                    end,
                },
                {
                    title = L["Settings & Customization"],
                    tag = "4/4 · " .. L["Settings"],
                    text = L["Click the gear to customize alerts, themes, Radar, and modules — or click Chromie's hourglass icon (/sc ask) to open her searchable encyclopedia anytime!"],
                    target = function()
                        return frame and (frame.chromieGuideBtn or (frame.settingsBtn and frame.settingsBtn:IsShown() and frame.settingsBtn) or frame.settingsCompactBtn)
                    end,
                },
            },
            detailSteps = {
                {
                    title = L["Main Navigation Tabs"],
                    tag = "1/6 · " .. L["Tabs"],
                    text = L["Click any top tab to switch between Watchlist, Social, Conversations, Clan Hub, Group Finder, Nearby, and Alts. Numeric pills highlight live online contacts and unread messages."],
                    target = function() return frame and frame.tabBar end,
                },
                {
                    title = L["Search & Contextual Filter Bar"],
                    tag = "2/6 · " .. L["Search & Filters"],
                    text = L["Type to filter names, guilds, messages, or notes live. Right beside the search box, each tab surfaces 1-click status and category filters tailored to that screen."],
                    target = function()
                        return frame and ((frame.filterBar and frame.filterBar:IsShown() and frame.filterBar) or frame.content)
                    end,
                },
                {
                    title = L["SC Chat Shortcut Button"],
                    tag = "3/6 · " .. L["Quick Reply"],
                    text = L["Open or focus the compact floating SC Chat window anytime from this button without keeping the full panel open."],
                    target = function()
                        return frame and ((frame.quickBtn and frame.quickBtn:IsShown() and frame.quickBtn) or frame.header or frame.tabBar)
                    end,
                },
                {
                    title = L["Window Text Size (Aa)"],
                    tag = "4/6 · " .. L["Appearance"],
                    text = L["Click 'Aa' in the header (or use A- / A+) anytime to adjust text readability across SocialCentral panels independently from WoW UI scale."],
                    target = function()
                        return frame and ((frame.textSizeBtn and frame.textSizeBtn:IsShown() and frame.textSizeBtn) or frame.header or frame.tabBar)
                    end,
                },
                {
                    title = L["Settings & Visual Themes"],
                    tag = "5/6 · " .. L["Settings"],
                    text = L["Click the gear to switch Obsidian, Native, or Classic palettes, configure Proximity Radar, chat channel filters, alert sounds, and toggle optional modules."],
                    target = function()
                        return frame and ((frame.settingsBtn and frame.settingsBtn:IsShown() and frame.settingsBtn) or frame.settingsCompactBtn or frame.header)
                    end,
                },
                {
                    title = L["Window Movement & Embedded [SC] Tabs"],
                    tag = "6/6 · " .. L["Embedded Windows"],
                    text = L["Drag any title bar, header, or background surface to reposition SocialCentral, or open WoW Social (O), Group (I), Guild (J), and Character (C) to use native [SC] side tabs directly."],
                    target = function()
                        return frame and { frame.header, frame.tabBar, frame.content }
                    end,
                },
            },
        }
    )
    frame.headerHelp = headerHelp

    local chromieGuideBtn = Theme:CreateButton(header, 108, 22, "   " .. L["Ask Chromie"], "default")
    Theme:AutoFitButton(chromieGuideBtn, 94, 14, 152)
    chromieGuideBtn:SetHeight(22)
    local chromieIco = (chromieGuideBtn._textLayer or chromieGuideBtn):CreateTexture(nil, "OVERLAY", nil, 2)
    chromieIco:SetSize(14, 14)
    chromieIco:SetPoint("LEFT", chromieGuideBtn, "LEFT", 6, 0)
    chromieIco:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_02")
    chromieIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if (chromieGuideBtn._textLayer or chromieGuideBtn).CreateMaskTexture and chromieIco.AddMaskTexture then
        local cmask = (chromieGuideBtn._textLayer or chromieGuideBtn):CreateMaskTexture()
        cmask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        cmask:SetAllPoints(chromieIco)
        chromieIco:AddMaskTexture(cmask)
    end
    chromieGuideBtn._cIco = chromieIco
    chromieGuideBtn:SetPoint("RIGHT", headerHelp, "LEFT", -6, 0)
    chromieGuideBtn:SetScript("OnClick", function()
        if GameTooltip then GameTooltip:Hide() end
        local curTab = activeTab
        if ns and ns.OpenChromieGuide then
            ns:OpenChromieGuide(curTab or "overview")
        end
    end)
    chromieGuideBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOMLEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Ask Chromie (Encyclopedia)"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Ask Chromie anything about SocialCentral features, shortcuts, or /sc commands — she stays ready without slowing your login."], 0.90, 0.93, 0.96, true)
        GameTooltip:AddLine(L["Shortcut: /sc ask"], 0.45, 0.85, 1.0, true)
        GameTooltip:Show()
    end)
    chromieGuideBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    frame.chromieGuideBtn = chromieGuideBtn
    themeTargets[#themeTargets + 1] = { btn = chromieGuideBtn, variant = "default" }

    summaryText:SetPoint("RIGHT", chromieGuideBtn, "LEFT", -10, 0)
    summaryText:SetJustifyH("LEFT")
    summaryText:SetWordWrap(false)

    -- Tab Strip
    local tabBar = CreateFrame("Frame", nil, frame)
    tabBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 11, -6)
    tabBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -11, -6)
    tabBar:SetHeight(24)
    if tabBar.SetClipsChildren then
        tabBar:SetClipsChildren(true)
    end
    tabBar:SetScript("OnSizeChanged", function()
        ReflowTabStrip()
    end)
    frame.tabBar = tabBar

    local tabStripRule = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    tabStripRule:SetHeight(1)
    tabStripRule:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, -2)
    tabStripRule:SetPoint("TOPRIGHT", tabBar, "BOTTOMRIGHT", 0, -2)
    tabStripRule:SetColorTexture(0.76, 0.60, 0.24, 0.42)
    frame._tabStripRule = tabStripRule

    local embedSummaryText = tabBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    embedSummaryText:SetJustifyH("RIGHT")
    embedSummaryText:SetWordWrap(false)
    embedSummaryText:Hide()
    frame._embedSummaryText = embedSummaryText

    local tabDefs = {
        { id = "watchlist", label = L["Watchlist"], width = 108 },
        { id = "social", label = L["Social"], width = 94 },
        { id = "chat", label = L["Chat"], width = 88 },
        { id = "clan", label = L["Clan"], width = 80 },
        { id = "group", label = L["Group"], width = 90 },
        { id = "nearby", label = L["Nearby"], width = 98 },
        { id = "alts", label = L["Alts"], width = 84 },
    }
    wipe(tabOrder)
    local prevTab
    for _, def in ipairs(tabDefs) do
        local btn = Theme:CreateButton(tabBar, def.width, 24, def.label, "tab")
        if btn.SetClipsChildren then
            btn:SetClipsChildren(true)
        end
        Theme:AutoFitButton(btn, 48, 16, 190)
        if not prevTab then
            btn:SetPoint("LEFT", tabBar, "LEFT", 0, 0)
        else
            btn:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        end
        btn:HookScript("OnEnter", function(self)
            if not GameTooltip then return end
            if def.id == "chat" and ns.Chat and ns.Chat.GetUnreadSummary then
                local summary = ns.Chat:GetUnreadSummary()
                if summary and (summary.totalDirect or 0) > 0 then
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:ClearLines()
                    GameTooltip:AddDoubleLine(L["Unread Messages (Direct)"], tostring(summary.totalDirect), 1.0, 0.42, 0.42, 1.0, 0.85, 0.35)
                    if summary.senders then
                        local shown = 0
                        for _, item in ipairs(summary.senders) do
                            if shown >= 5 then break end
                            GameTooltip:AddDoubleLine("  " .. tostring(item.title or "?"), tostring(item.unread or 0), 0.90, 0.94, 0.98, 1.0, 0.42, 0.42)
                            shown = shown + 1
                        end
                    end
                    if (summary.invites or 0) > 0 then
                        GameTooltip:AddDoubleLine("  " .. L["Room Invite"], tostring(summary.invites), 0.58, 0.88, 0.98, 1.0, 0.85, 0.35)
                    end
                    GameTooltip:Show()
                    return
                end
            end
            local tipTab = tabButtons[def.id]
            if (tipTab and tipTab._tipSummary and tipTab._tipSummary ~= "") or self._scTruncated then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:SetText(self._scFullText or def.label, 1.0, 0.85, 0.25, 1, true)
                if tipTab and tipTab._tipSummary and tipTab._tipSummary ~= "" then
                    GameTooltip:AddLine(tipTab._tipSummary, 0.88, 0.90, 0.94, true)
                end
                GameTooltip:Show()
            end
        end)
        btn:HookScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        btn:SetScript("OnClick", function()
            if Theme:IsBlizzard() and PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then
                pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB)
            end
            local prevTab = activeTab
            if prevTab ~= def.id then
                ClearSearchFilter()
            end
            activeTab = def.id
            if def.id == "chat" then
                QueueUnreadChatNavIfNeeded(true, prevTab)
            end
            local activeContainer = embedContainers[def.id]
            if activeContainer and activeContainer._active and activeContainer._host then
                UI:CloseEmbeddedIfHost(activeContainer._host)
            end
            if UI._TriggerTabRefresh then
                UI._TriggerTabRefresh(def.id)
            end
            UI:Refresh(true)
            if UI._maybePromptTabTutorial then
                UI._maybePromptTabTutorial(def.id)
            end
        end)
        local entry = { id = def.id, btn = btn, baseLabel = def.label }
        tabButtons[def.id] = entry
        tabOrder[#tabOrder + 1] = entry
        themeTargets[#themeTargets + 1] = { btn = btn, variant = "tab" }
        prevTab = btn
    end
    ReflowTabStrip()

    -- Filter / Search Bar
    local filterBar = CreateFrame("Frame", nil, frame)
    filterBar:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, -8)
    filterBar:SetPoint("TOPRIGHT", tabBar, "BOTTOMRIGHT", 0, -8)
    filterBar:SetHeight(26)
    frame.filterBar = filterBar

    searchBox = CreateFrame("EditBox", "SocialCentralSearchBox", filterBar, "SearchBoxTemplate")
    searchBox:SetSize(210, 24)
    searchBox:SetPoint("LEFT", 4, 0)
    searchBox:SetAutoFocus(false)
    if searchBox.Instructions then
        searchBox.Instructions:SetText(L["Search name, zone, guild or note..."])
    end
    Theme:StyleSearchBox(searchBox)
    searchBox:HookScript("OnTextChanged", function(self)
        local q = Compat.CleanInput(self:GetText() or "") or ""
        if q == searchQuery then return end
        searchQuery = q
        if C_Timer and C_Timer.After then
            local seq = (self._scSearchSeq or 0) + 1
            self._scSearchSeq = seq
            C_Timer.After(0.10, function()
                if self._scSearchSeq == seq then
                    UI:Refresh(true)
                end
            end)
        else
            UI:Refresh(true)
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    local socialBar = CreateFrame("Frame", nil, filterBar)
    socialBar:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    socialBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
    socialBar:SetHeight(26)
    frame.socialBar = socialBar

    local socialHelp = AddHelp(
        socialBar,
        socialBar,
        L["Help: Social Filters"],
        L["Unifies Character Friends, Battle.net friends, Guildmates, Favorites, Good Partners, and your Avoid List into smart collapsible sections without spending /who cooldown."],
        L["Use the chips below (Favorites, Avoid List, Account Ignores, Guild, Friends), click any row for 1-click Favorite/Good/Avoid/Watchlist controls or [Edit]/[X], and right-click '+' to quickly add anyone."],
        "RIGHT",
        "RIGHT",
        -2,
        0,
        {
            target = socialBar,
            steps = {
                {
                    title = L["Instant Contact Search"],
                    tag = "1/3 · " .. L["Search"],
                    text = L["Type a character name, guild, zone, folder, or alias to filter instantly."],
                    target = searchBox,
                },
                {
                    title = L["Help: Social Filters"],
                    tag = "2/3 · " .. L["Social Filters"],
                    text = L["Switch chips (In WoW, Friends, Battle.net, Favorites, Avoid List, Ignores), organize Folders in batch, sort, or click/right-click '+' to add Friend, Favorite, Avoid, Block, or Diplomacy."],
                    target = socialBar,
                },
                {
                    title = L["Contact Cards & Actions"],
                    tag = "3/3 · " .. L["Social"],
                    text = L["Click any section header to expand/collapse (saved automatically) · Left-click a friend for Quick Inspect or open Shared History & Trades · Right-click for Notes, Avoid/Good flags, Folders, Watchlist & Invites."],
                    target = function() return frame and (frame.content or (scrollList and scrollList.container)) end,
                },
            },
        }
    )
    frame._scTabHelpBtns = frame._scTabHelpBtns or {}
    frame._scTabHelpBtns.social = socialHelp

    local watchFilterBar = CreateFrame("Frame", nil, filterBar)
    watchFilterBar:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    watchFilterBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
    watchFilterBar:SetHeight(26)
    frame.watchFilterBar = watchFilterBar

    local groupFilterBtn = Theme:CreateButton(watchFilterBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(groupFilterBtn, 24, 22, "Interface\\Icons\\INV_Misc_GroupLooking", {
        size = 16,
        toggle = true,
        active = false,
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local lbl = L["All Groups"]
            if watchlistGroupFilter == "__fav" then
                lbl = L["Favorites"]
            elseif watchlistGroupFilter == "__friends" then
                lbl = L["In-Game Friends"]
            elseif watchlistGroupFilter ~= "all" then
                lbl = watchlistGroupFilter
            end
            return L["Groups"] .. ": " .. lbl, L["Filters your Watchlist by text, Favorites (*), or custom Group tags, and sorts by Online status, Name, or Recent."]
        end,
    })
    groupFilterBtn:SetPoint("LEFT", 0, 0)
    table.insert(themeTargets, { btn = groupFilterBtn, variant = "default" })
    frame.groupFilterBtn = groupFilterBtn

    groupFilterBtn:SetScript("OnClick", function(self)
        local groups = ns.Watchlist and ns.Watchlist:GetGroups() or {}
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                if root.SetScrollMode then
                    root:SetScrollMode(280)
                end
                local addRadio = root.CreateRadio or root.CreateCheckbox
                local addCheck = root.CreateCheckbox or addRadio
                root:CreateTitle(L["Groups"])
                addRadio(root, L["All Groups"], function()
                    return watchlistGroupFilter == "all"
                end, function()
                    watchlistGroupFilter = "all"
                    UI:Refresh(true)
                end)
                addRadio(root, L["Favorites"], function()
                    return watchlistGroupFilter == "__fav"
                end, function()
                    watchlistGroupFilter = "__fav"
                    UI:Refresh(true)
                end)
                addRadio(root, L["In-Game Friends"], function()
                    return watchlistGroupFilter == "__friends"
                end, function()
                    watchlistGroupFilter = "__friends"
                    UI:Refresh(true)
                end)
                if #groups > 0 then
                    root:CreateDivider()
                    for _, grp in ipairs(groups) do
                        local grpName = grp
                        addRadio(root, grpName, function()
                            return watchlistGroupFilter == grpName
                        end, function()
                            watchlistGroupFilter = grpName
                            UI:Refresh(true)
                        end)
                    end
                end
                root:CreateDivider()
                addCheck(root, L["Show In-Game Friends & Favorites in Watchlist"], function()
                    return not ns.db or not ns.db.settings or ns.db.settings.watchlistIncludeGameFriends ~= false
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.watchlistIncludeGameFriends = (ns.db.settings.watchlistIncludeGameFriends == false)
                    end
                    UI:Refresh(true)
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                end)
            end)
        else
            local options = { "all", "__fav", "__friends" }
            for _, grp in ipairs(groups) do
                table.insert(options, grp)
            end
            local nextIdx = 1
            for idx, opt in ipairs(options) do
                if opt == watchlistGroupFilter then
                    nextIdx = (idx % #options) + 1
                    break
                end
            end
            watchlistGroupFilter = options[nextIdx]
            UI:Refresh(true)
        end
    end)

    local sortBtn = Theme:CreateButton(watchFilterBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(sortBtn, 24, 22, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", {
        size = 15,
        toggle = true,
        active = false,
        activeColor = { 0.35, 0.78, 1.0 },
        tooltipFn = function()
            local m = (ns.db and ns.db.settings and ns.db.settings.sortBy) or "status"
            return GetSortLabel(m)
        end,
    })
    sortBtn:SetPoint("LEFT", groupFilterBtn, "RIGHT", 4, 0)
    table.insert(themeTargets, { btn = sortBtn, variant = "default" })
    frame.sortBtn = sortBtn

    sortBtn:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                local addRadio = root.CreateRadio or root.CreateCheckbox
                root:CreateTitle(L["Sort Order"])
                for _, entry in ipairs(SORT_MODES) do
                    local modeId = entry.id
                    addRadio(root, entry.label, function()
                        return ((ns.db and ns.db.settings and ns.db.settings.sortBy) or "status") == modeId
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.sortBy = modeId
                        end
                        UI:Refresh(true)
                    end)
                end
            end)
        else
            local current = (ns.db and ns.db.settings and ns.db.settings.sortBy) or "status"
            local nextMode = SORT_MODES[1].id
            for idx, entry in ipairs(SORT_MODES) do
                if entry.id == current then
                    nextMode = SORT_MODES[(idx % #SORT_MODES) + 1].id
                    break
                end
            end
            if ns.db and ns.db.settings then
                ns.db.settings.sortBy = nextMode
            end
            UI:Refresh(true)
        end
    end)

    frame.watchOfflineBtn = Theme:CreateButton(watchFilterBar, 24, 22, "", "default")
    Theme:ApplyOnlineOfflineOrb(frame.watchOfflineBtn, true, 24, 22)
    frame.watchOfflineBtn:SetPoint("LEFT", sortBtn, "RIGHT", 4, 0)
    table.insert(themeTargets, { btn = frame.watchOfflineBtn, variant = "default" })
    frame.watchOfflineBtn:SetScript("OnClick", function(selfBtn)
        if ns.db and ns.db.settings then
            ns.db.settings.watchlistShowOffline = (ns.db.settings.watchlistShowOffline == false)
        end
        UI:Refresh(true)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            local onEnter = selfBtn:GetScript("OnEnter")
            if onEnter then onEnter(selfBtn) end
        end
    end)
    frame.watchFilterBar = watchFilterBar

    local watchHelp = AddHelp(
        watchFilterBar,
        watchFilterBar,
        L["Help: Manual Watchlist & /who"],
        L["Shows your in-game WoW Character Friends and Favorited contacts automatically alongside manual Watchlist entries, lets you add any character/target or Battle.net friend, and runs safe /who checks outside combat (cooldown >= 5s)."],
        L["Type Name or Name-Surname and click '+ Add', leave empty while targeting a player or click '+ Add' to pick online friends/guildmates, or click Battle.net."],
        "RIGHT",
        "RIGHT",
        -2,
        0,
        {
            target = watchFilterBar,
            steps = {
                {
                    title = L["Tags, Groups & Alert Bells"],
                    tag = "1/3 · " .. L["Filters"],
                    text = L["Filter by In-Game Friends, Favorites (*), or Group tags, toggle showing WoW Friends in this menu, and click any player's bell to toggle login alerts."],
                    target = function() return frame and (frame.watchFilterBar or frame.filterBar) end,
                },
                {
                    title = L["Add Characters or BNet Accounts"],
                    tag = "2/3 · " .. L["Watchlist"],
                    text = L["Type a name, target a player, click '+ Add' for a quick picker, or click Battle.net for the searchable Friend Picker."],
                    target = function() return frame and frame.watchBar end,
                },
                {
                    title = L["Safe Manual /who Verification"],
                    tag = "3/3 · /who",
                    text = L["Click Check out of combat to verify pending players via safe batch /who (shared Guild or name in 1 click)."]
                        .. "\n\n" .. L["SocialCentral also syncs instant status across Battle.net, Guild, Group, and Watchlist peers running the addon without /who or chat spam."],
                    target = function() return frame and frame.verifyBtn end,
                },
            },
        }
    )
    frame._scTabHelpBtns = frame._scTabHelpBtns or {}
    frame._scTabHelpBtns.watchlist = watchHelp

    local altsBar = CreateFrame("Frame", nil, filterBar)
    altsBar:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    altsBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
    altsBar:SetHeight(26)
    frame.altsBar = altsBar

    local altsHelp = AddHelp(
        altsBar,
        altsBar,
        L["Help: Account Alts & Gold"],
        L["Lists your active WoW Forever character ([Current Character]) alongside other characters (Alts) you have logged in on this account, including full FirstName Surname, rested XP, guild, zone, and combined gold. Deleted same-faction characters are tagged [Deleted] and excluded from totals."],
        L["Character names are captured automatically on login. Right-click any alt to inspect it, copy its Web Armory URL, toggle deleted status, or remove offline snapshots."],
        "RIGHT",
        "RIGHT",
        -2,
        0,
        {
            key = "alts_tab_help",
            guideTopic = "alts",
            target = altsBar,
            steps = {
                {
                    title = L["Help: Account Alts & Gold"],
                    tag = "1/4 · " .. L["Alts & Gold"],
                    text = L["Every character you log into automatically snapshots its level, rested XP, zone, guild, and combined gold across your account right here."],
                    target = altsBar,
                },
                {
                    title = L["Account Vault, Recipes & Mail"],
                    tag = "2/4 · " .. L["Vault & Inventory"],
                    text = L["Use the sub-views inside this tab to inspect shared bags, banks, guild vaults, known profession recipes, and incoming cross-character mail without relogging!"],
                    target = function() return frame and frame.content end,
                },
                {
                    title = L["Search & Contextual Filter Bar"],
                    tag = "3/4 · " .. L["Search"],
                    text = L["Type any alt name, item, profession, recipe, or guild in Search above to pinpoint which character holds what you need in seconds."],
                    target = searchBox,
                },
                {
                    title = L["Inspector & Quick Actions"],
                    tag = "4/4 · " .. L["Actions"],
                    text = L["Right-click any alt row to open its equipment/professions snapshot, copy its Armory link, mark/restore deleted characters, or remove stale offline snapshots."],
                    target = function() return frame and frame.content end,
                },
            },
        }
    )

    local altsGoldText = altsBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    altsGoldText:SetPoint("LEFT", altsBar, "LEFT", 0, 0)
    altsGoldText:SetPoint("RIGHT", altsHelp, "LEFT", -8, 0)
    altsGoldText:SetJustifyH("RIGHT")
    altsGoldText:SetWordWrap(false)
    frame.altsGoldText = altsGoldText

    local nearbyBar = CreateFrame("Frame", nil, filterBar)
    nearbyBar:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    nearbyBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
    nearbyBar:SetHeight(26)
    frame.nearbyBar = nearbyBar

    local clearNearbyBtn = Theme:CreateButton(nearbyBar, 24, 22, "", "danger")
    Theme:ConfigureIconButton(clearNearbyBtn, 24, 22, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
        size = 17,
        color = { 1.0, 0.45, 0.45 },
    })
    clearNearbyBtn:SetPoint("RIGHT", nearbyBar, "RIGHT", -26, 0)
    clearNearbyBtn:SetScript("OnClick", function()
        UI:OpenConfirmModal({
            title = L["Clear"],
            message = L["Are you sure you want to clear all passive nearby player sightings?"],
            confirmText = L["Clear"],
            onConfirm = function()
                if ns.Nearby and ns.Nearby.Clear then
                    ns.Nearby:Clear()
                end
            end,
        })
    end)
    clearNearbyBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Clear"], 1, 1, 1)
        GameTooltip:AddLine(L["Clears all passive nearby sightings."], 0.8, 0.85, 0.95, true)
        GameTooltip:Show()
    end)
    clearNearbyBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    frame.clearNearbyBtn = clearNearbyBtn
    themeTargets[#themeTargets + 1] = { btn = clearNearbyBtn, variant = "danger" }

    local nearbyHelp = AddHelp(
        nearbyBar,
        nearbyBar,
        L["Help: Nearby Players"],
        L["Passively records friendly nearby players seen via nameplates, target, mouseover, group, or chat (never hostile PvP tracking)."],
        L["Shows recently seen friendly players in your area. Click '+ Watchlist' or right-click to follow someone permanently."],
        "RIGHT",
        "RIGHT",
        -2,
        0,
        {
            target = nearbyBar,
            steps = {
                {
                    title = L["Help: Nearby Players"],
                    tag = "1/2 · " .. L["Nearby"],
                    text = L["Passively logs friendly players spotted on plates, target, or chat."],
                    target = nearbyBar,
                },
                {
                    title = L["Follow & Clear Sightings"],
                    tag = "2/2 · " .. L["Actions"],
                    text = L["Right-click any player to whisper, invite, or add to Watchlist."],
                    target = function() return frame and (frame.content or (scrollList and scrollList.container)) end,
                },
            },
        }
    )
    frame._scTabHelpBtns = frame._scTabHelpBtns or {}
    frame._scTabHelpBtns.nearby = nearbyHelp

    local socialFilterBtn = Theme:CreateButton(socialBar, 24, 22, "", "default")
    socialFilterBtn:SetPoint("LEFT", socialBar, "LEFT", 0, 0)
    Theme:ConfigureIconButton(socialFilterBtn, 24, 22, "Interface\\Icons\\INV_Misc_Note_06", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        toggle = true,
        active = false,
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local folderText = (socialFolderFilter == "__none" and L["No Folder"]) or (socialFolderFilter ~= "all" and socialFolderFilter or L["All Folders"])
            return L["Social Folders"] .. " · " .. L["Filters"], folderText
        end,
    })
    themeTargets[#themeTargets + 1] = { btn = socialFilterBtn, variant = "default" }
    frame.socialFilterBtn = socialFilterBtn

    local filterDefs = {
        { id = "all", label = L["All"] },
        { id = "wow", label = L["Online in WoW"] },
        { id = "online", label = L["Online Only"] },
        { id = "friend", label = L["Friends"] },
        { id = "bnet", label = L["Battle.net"] },
        { id = "guild", label = L["Guild"] },
        { id = "fav", label = L["Favorites"] },
        { id = "sc", label = "[SC]" },
        { id = "good", label = L["Good Partner (+)"] },
        { id = "avoid", label = L["Avoid List"] },
        { id = "recent", label = L["Recent Companions"] },
        { id = "blocked", label = L["Account Ignores"] },
        { id = "offline", label = L["Offline Only"] },
    }
    socialFilterBtn:SetScript("OnClick", function(self)
        local folders = ns.Store and ns.Store:GetSocialFolders() or {}
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                if root.SetScrollMode then
                    root:SetScrollMode(320)
                end
                local addRadio = root.CreateRadio or root.CreateCheckbox
                local addCheck = root.CreateCheckbox or addRadio
                root:CreateTitle(L["Social Folders"] .. " & " .. L["Filters"])
                addCheck(root, L["Group by Folders (Collapsible)"], function()
                    return not (ns.db and ns.db.settings and ns.db.settings.socialGroupByFolder == false)
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.socialGroupByFolder = (ns.db.settings.socialGroupByFolder == false)
                    end
                    UI:Refresh(true)
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                end)
                addCheck(root, L["Show Offline Friends"], function()
                    return not (ns.db and ns.db.settings and ns.db.settings.socialShowOffline == false)
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.socialShowOffline = (ns.db.settings.socialShowOffline == false)
                    end
                    UI:Refresh(true)
                end)
                addCheck(root, L["Compact"] .. " (1L)", function()
                    return ns.db and ns.db.settings and ns.db.settings.compactListRows == true
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.compactListRows = not (ns.db.settings.compactListRows == true)
                    end
                    UI:Refresh(true)
                    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                end)

                root:CreateDivider()
                local filtersSub = root:CreateButton(L["Filters"])
                if filtersSub then
                    if filtersSub.SetScrollMode then filtersSub:SetScrollMode(280) end
                    local subRadio = filtersSub.CreateRadio or filtersSub.CreateCheckbox
                    local showGuildFilt = (not Compat or not Compat.ShouldShowGuildFeatures) or Compat.ShouldShowGuildFeatures()
                    for _, def in ipairs(filterDefs) do
                        local id = def.id
                        if id ~= "guild" or showGuildFilt then
                            subRadio(filtersSub, def.label, function()
                                return socialFilter == id
                            end, function()
                                socialFilter = id
                                UI:Refresh(true)
                            end)
                        end
                    end
                end

                local foldersSub = root:CreateButton(L["Social Folders"] .. (#folders > 0 and (" (" .. tostring(#folders) .. ")") or ""))
                if foldersSub then
                    if foldersSub.SetScrollMode then foldersSub:SetScrollMode(260) end
                    local subRadio = foldersSub.CreateRadio or foldersSub.CreateCheckbox
                    subRadio(foldersSub, L["All Folders"], function()
                        return socialFolderFilter == "all"
                    end, function()
                        socialFolderFilter = "all"
                        UI:Refresh(true)
                    end)
                    subRadio(foldersSub, L["Unassigned (No Folder)"], function()
                        return socialFolderFilter == "__none"
                    end, function()
                        socialFolderFilter = "__none"
                        UI:Refresh(true)
                    end)
                    if #folders > 0 and foldersSub.CreateDivider then
                        foldersSub:CreateDivider()
                    end
                    for _, fName in ipairs(folders) do
                        local fn = fName
                        subRadio(foldersSub, fn, function()
                            return socialFolderFilter == fn
                        end, function()
                            socialFolderFilter = fn
                            UI:Refresh(true)
                        end)
                    end
                end

                root:CreateDivider()
                root:CreateButton(L["Organize Folders (Batch)..."], function()
                    if ns.SocialPanels and ns.SocialPanels.OpenFolderBatchModal then
                        local initFolder = (socialFolderFilter ~= "all" and socialFolderFilter ~= "__none") and socialFolderFilter or nil
                        ns.SocialPanels:OpenFolderBatchModal(initFolder)
                    end
                end)
                root:CreateButton(L["Add Battle.net Friends to Watchlist"] .. "...", function()
                    if ns.SocialPanels and ns.SocialPanels.OpenBNetWatchlistPickerModal then
                        ns.SocialPanels:OpenBNetWatchlistPickerModal()
                    end
                end)
                root:CreateButton(L["Shared History & Trades..."], function()
                    if ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
                        ns.SocialMemoryUI:Open({ tab = "all" })
                    end
                end)
                root:CreateButton(L["Export / Import Social Data..."], function()
                    if ns.SocialPanels and ns.SocialPanels.OpenSocialExportImportModal then
                        ns.SocialPanels:OpenSocialExportImportModal()
                    end
                end)
            end)
        else
            local nextIdx = 1
            for idx, def in ipairs(filterDefs) do
                if def.id == socialFilter then nextIdx = (idx % #filterDefs) + 1; break end
            end
            socialFilter = filterDefs[nextIdx].id
            UI:Refresh(true)
        end
    end)

    local socialSortDefs = {
        { id = "smart", label = L["Sort: Smart"] },
        { id = "name", label = L["Sort: Name"] },
        { id = "level", label = L["Sort: Level"] },
        { id = "lastSeen", label = L["Sort: Last Seen"] },
    }
    local socialSortBtn = Theme:CreateButton(socialBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(socialSortBtn, 24, 22, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", {
        size = 15,
        toggle = true,
        active = false,
        activeColor = { 0.35, 0.78, 1.0 },
        tooltipFn = function()
            local curMode = (ns.db and ns.db.settings and ns.db.settings.socialSortBy) or "smart"
            for _, def in ipairs(socialSortDefs) do
                if def.id == curMode then
                    return def.label
                end
            end
            return L["Sort: Smart"]
        end,
    })
    themeTargets[#themeTargets + 1] = { btn = socialSortBtn, variant = "default" }
    frame.socialSortBtn = socialSortBtn
    socialSortBtn:SetScript("OnClick", function(self)
        local curMode = (ns.db and ns.db.settings and ns.db.settings.socialSortBy) or "smart"
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                local addRadio = root.CreateRadio or root.CreateCheckbox
                root:CreateTitle(L["Sort Order"])
                for _, def in ipairs(socialSortDefs) do
                    local modeId = def.id
                    addRadio(root, def.label, function()
                        return ((ns.db and ns.db.settings and ns.db.settings.socialSortBy) or "smart") == modeId
                    end, function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.socialSortBy = modeId
                        end
                        UI:Refresh(true)
                    end)
                end
            end)
        else
            local nextMode = socialSortDefs[1].id
            for idx, def in ipairs(socialSortDefs) do
                if def.id == curMode then
                    nextMode = socialSortDefs[(idx % #socialSortDefs) + 1].id
                    break
                end
            end
            if ns.db and ns.db.settings then
                ns.db.settings.socialSortBy = nextMode
            end
            UI:Refresh(true)
        end
    end)

    UI._CreateSocialChipsBar(frame, filterBar, themeTargets)

    local socialSepLine = socialBar:CreateTexture(nil, "ARTWORK", nil, 1)
    socialSepLine:SetSize(1, 16)
    socialSepLine:SetColorTexture(0.68, 0.62, 0.48, 0.35)
    socialBar._sepLine = socialSepLine

    local socialProfileBtn = Theme:CreateButton(socialBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(socialProfileBtn, 24, 22, "Interface\\Icons\\INV_Misc_Note_01", {
        size = 16,
        title = L["My Social Profile"],
        desc = L["Configure your optional Role, Play Hours, Languages & Bio shown in tooltips."],
    })
    themeTargets[#themeTargets + 1] = { btn = socialProfileBtn, variant = "default" }
    frame.socialProfileBtn = socialProfileBtn
    socialProfileBtn:SetScript("OnClick", function()
        UI:OpenMySocialProfileModal()
    end)

    local socialAddBtn = Theme:CreateButton(socialBar, 26, 22, "", "primary")
    socialAddBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Theme:ConfigureIconButton(socialAddBtn, 26, 22, "Interface\\PaperDollInfoFrame\\Character-Plus", {
        size = 16,
        color = { 0.45, 0.95, 0.55 },
        tooltipFn = UI._SocialAddTooltipFn,
    })
    themeTargets[#themeTargets + 1] = { btn = socialAddBtn, variant = "primary" }
    frame.socialAddBtn = socialAddBtn
    socialAddBtn:SetScript("OnClick", function(selfBtn, mouseButton)
        if mouseButton == "RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Add"] .. " / " .. L["Actions"])
                root:CreateButton("+ " .. L["Friend"], function()
                    OpenAddFriendModal()
                end)
                if ns.SocialPanels and ns.SocialPanels.OpenQuickFavoritePicker then
                    root:CreateButton("+ " .. L["Favorites"], function()
                        ns.SocialPanels:OpenQuickFavoritePicker(selfBtn)
                    end)
                end
                if ns.SocialPanels and ns.SocialPanels.OpenAddAvoidModal then
                    root:CreateButton("|cffff4d4d+ " .. L["Add to Avoid List"] .. "|r", function()
                        ns.SocialPanels:OpenAddAvoidModal()
                    end)
                end
                if ns.SocialPanels and ns.SocialPanels.OpenAccountIgnoreModal then
                    root:CreateButton("|cffff5555+ " .. L["Account Ignore..."] .. "|r", function()
                        ns.SocialPanels:OpenAccountIgnoreModal()
                    end)
                end
                root:CreateDivider()
                root:CreateButton("+ " .. L["Add to Watchlist"], function()
                    UI:OpenTab("watchlist")
                end)
                if (not Compat or not Compat.ShouldShowGuildFeatures or Compat.ShouldShowGuildFeatures()) and ns.UI and ns.UI.OpenDiplomacyModal then
                    root:CreateButton("+ " .. L["Guild Diplomacy Registry"], function()
                        OpenDiplomacyModal()
                    end)
                end
            end)
            return
        end
        if socialFilter == "blocked" and ns.SocialPanels and ns.SocialPanels.OpenAccountIgnoreModal then
            ns.SocialPanels:OpenAccountIgnoreModal()
        elseif socialFilter == "avoid" and ns.SocialPanels and ns.SocialPanels.OpenAddAvoidModal then
            ns.SocialPanels:OpenAddAvoidModal()
        elseif socialFilter == "fav" and ns.SocialPanels and ns.SocialPanels.OpenQuickFavoritePicker then
            ns.SocialPanels:OpenQuickFavoritePicker(selfBtn)
        else
            OpenAddFriendModal()
        end
    end)

    if socialHelp then
        socialHelp:Raise()
    end

    ReflowFilterBar = function()
        if not filterBar or not searchBox then
            return
        end
        local avail = math.floor((filterBar:GetWidth() or 0) + 0.5)
        if avail <= 0 then
            avail = math.floor(((frame:GetWidth() or 790) - 34) + 0.5)
        end
        local compact = filterBar._scCompact and (avail < 548) or (avail < 532)
        if filterBar._scCompact == nil then
            compact = (avail < 540)
        end
        filterBar._scCompact = compact

        if activeTab == "social" then
            socialFilterBtn:SetSize(24, 22)
            socialFilterBtn._scAutoFitW = 24
            socialSortBtn:SetSize(24, 22)
            socialSortBtn._scAutoFitW = 24
        elseif activeTab == "watchlist" then
            groupFilterBtn:SetSize(24, 22)
            groupFilterBtn._scAutoFitW = 24
            sortBtn:SetSize(24, 22)
            sortBtn._scAutoFitW = 24
            if frame.watchOfflineBtn then
                frame.watchOfflineBtn:SetSize(24, 22)
                frame.watchOfflineBtn._scAutoFitW = 24
            end
        end

        local sig = avail .. ":" .. tostring(activeTab) .. ":" .. (compact and 1 or 0)
            .. ":" .. math.floor((socialFilterBtn._scAutoFitW or 0) + 0.5)
            .. ":" .. math.floor((socialSortBtn._scAutoFitW or 0) + 0.5)
            .. ":" .. math.floor((socialAddBtn._scAutoFitW or 0) + 0.5)
            .. ":" .. math.floor((groupFilterBtn._scAutoFitW or 0) + 0.5)
            .. ":" .. math.floor((sortBtn._scAutoFitW or 0) + 0.5)
            .. ":" .. math.floor(((frame.watchOfflineBtn and frame.watchOfflineBtn._scAutoFitW) or 0) + 0.5)
            .. ":" .. math.floor((clearNearbyBtn._scAutoFitW or 0) + 0.5)
        if filterBar._scFilterSig == sig then
            if activeTab == "social" and UI._ReflowSocialChipsBar then
                UI._ReflowSocialChipsBar()
            end
            return
        end
        filterBar._scFilterSig = sig

        local subBars = { socialBar, watchFilterBar, altsBar, nearbyBar }

        searchBox:ClearAllPoints()
        if activeTab == "social" then
            if math.abs((searchBox:GetHeight() or 0) - 23) >= 1 then
                searchBox:SetHeight(23)
            end
            local fltW = math.floor((socialFilterBtn._scAutoFitW or socialFilterBtn:GetWidth() or 86) + 0.5)
            local srtW = math.floor((socialSortBtn._scAutoFitW or socialSortBtn:GetWidth() or 76) + 0.5)
            local profW = socialProfileBtn and 24 or 0
            local addW = math.floor((socialAddBtn._scAutoFitW or socialAddBtn:GetWidth() or 26) + 0.5)
            local helpW = socialHelp and 24 or 0
            local rightNeed = fltW + srtW + profW + addW + helpW + 28
            local searchW = math.max(92, avail - rightNeed - 10)
            if math.abs((searchBox:GetWidth() or 0) - searchW) >= 1 then
                searchBox:SetWidth(searchW)
            end
            searchBox:SetPoint("LEFT", filterBar, "LEFT", 0, 0)
            socialBar:ClearAllPoints()
            socialBar:SetPoint("LEFT", searchBox, "RIGHT", 6, 0)
            socialBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
            if math.abs((socialBar:GetHeight() or 0) - 26) >= 1 then
                socialBar:SetHeight(26)
            end

            local rightAnchor = socialBar
            local rightRel = "RIGHT"
            if socialHelp then
                socialHelp:ClearAllPoints()
                socialHelp:SetPoint("RIGHT", socialBar, "RIGHT", 0, 0)
                rightAnchor = socialHelp
                rightRel = "LEFT"
            end
            socialAddBtn:ClearAllPoints()
            socialAddBtn:SetPoint("RIGHT", rightAnchor, rightRel, -4, 0)
            socialProfileBtn:ClearAllPoints()
            socialProfileBtn:SetPoint("RIGHT", socialAddBtn, "LEFT", -4, 0)
            if socialBar._sepLine then
                socialBar._sepLine:ClearAllPoints()
                socialBar._sepLine:SetPoint("RIGHT", socialProfileBtn, "LEFT", -4, 0)
                socialBar._sepLine:Show()
            end
            socialSortBtn:ClearAllPoints()
            socialSortBtn:SetPoint("RIGHT", socialBar._sepLine or socialProfileBtn, "LEFT", -4, 0)
            socialFilterBtn:ClearAllPoints()
            socialFilterBtn:SetPoint("RIGHT", socialSortBtn, "LEFT", -4, 0)

            if math.abs((filterBar:GetHeight() or 0) - 26) >= 1 then
                filterBar:SetHeight(26)
            end
            if UI._ReflowSocialChipsBar then
                UI._ReflowSocialChipsBar()
            end
            return
        elseif activeTab == "watchlist" then
            if math.abs((searchBox:GetHeight() or 0) - 23) >= 1 then
                searchBox:SetHeight(23)
            end
            local grpW = math.floor((groupFilterBtn._scAutoFitW or groupFilterBtn:GetWidth() or 86) + 0.5)
            local srtW = math.floor((sortBtn._scAutoFitW or sortBtn:GetWidth() or 80) + 0.5)
            local offW = frame.watchOfflineBtn and math.floor((frame.watchOfflineBtn._scAutoFitW or frame.watchOfflineBtn:GetWidth() or 70) + 0.5) or 0
            local helpW = watchHelp and 24 or 0
            local rightNeed = grpW + srtW + offW + helpW + 22
            local searchW = compact and math.max(76, avail - rightNeed - 10) or math.max(150, avail - rightNeed - 10)
            if math.abs((searchBox:GetWidth() or 0) - searchW) >= 1 then
                searchBox:SetWidth(searchW)
            end
            searchBox:SetPoint("LEFT", filterBar, "LEFT", 0, 0)
            watchFilterBar:ClearAllPoints()
            watchFilterBar:SetPoint("LEFT", searchBox, "RIGHT", 6, 0)
            watchFilterBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
            if math.abs((watchFilterBar:GetHeight() or 0) - 26) >= 1 then
                watchFilterBar:SetHeight(26)
            end

            local rightAnchor = watchFilterBar
            local rightRel = "RIGHT"
            local rightGap = 0
            if watchHelp then
                watchHelp:ClearAllPoints()
                watchHelp:SetPoint("RIGHT", watchFilterBar, "RIGHT", 0, 0)
                rightAnchor = watchHelp
                rightRel = "LEFT"
                rightGap = -4
            end
            if frame.watchOfflineBtn then
                frame.watchOfflineBtn:ClearAllPoints()
                frame.watchOfflineBtn:SetPoint("RIGHT", rightAnchor, rightRel, rightGap, 0)
                rightAnchor = frame.watchOfflineBtn
                rightRel = "LEFT"
                rightGap = -4
            end
            sortBtn:ClearAllPoints()
            sortBtn:SetPoint("RIGHT", rightAnchor, rightRel, rightGap, 0)
            groupFilterBtn:ClearAllPoints()
            groupFilterBtn:SetPoint("RIGHT", sortBtn, "LEFT", -4, 0)

            if math.abs((filterBar:GetHeight() or 0) - 26) >= 1 then
                filterBar:SetHeight(26)
            end
            return
        elseif activeTab == "nearby" then
            if math.abs((searchBox:GetHeight() or 0) - 23) >= 1 then
                searchBox:SetHeight(23)
            end
            local clrW = math.floor((clearNearbyBtn._scAutoFitW or clearNearbyBtn:GetWidth() or 64) + 0.5)
            local helpW = nearbyHelp and 24 or 0
            local searchW = math.max(110, avail - clrW - helpW - 22)
            if math.abs((searchBox:GetWidth() or 0) - searchW) >= 1 then
                searchBox:SetWidth(searchW)
            end
            searchBox:SetPoint("LEFT", filterBar, "LEFT", 0, 0)
            nearbyBar:ClearAllPoints()
            nearbyBar:SetPoint("LEFT", searchBox, "RIGHT", 6, 0)
            nearbyBar:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
            if math.abs((nearbyBar:GetHeight() or 0) - 26) >= 1 then
                nearbyBar:SetHeight(26)
            end
            if nearbyHelp then
                nearbyHelp:ClearAllPoints()
                nearbyHelp:SetPoint("RIGHT", nearbyBar, "RIGHT", 0, 0)
            end
            if clearNearbyBtn then
                clearNearbyBtn:ClearAllPoints()
                clearNearbyBtn:SetPoint("RIGHT", nearbyHelp or nearbyBar, nearbyHelp and "LEFT" or "RIGHT", -4, 0)
            end
            if math.abs((filterBar:GetHeight() or 0) - 26) >= 1 then
                filterBar:SetHeight(26)
            end
            return
        end

        if compact then
            searchBox:SetPoint("TOPLEFT", filterBar, "TOPLEFT", 2, -2)
            searchBox:SetPoint("TOPRIGHT", filterBar, "TOPRIGHT", -2, -2)
            if math.abs((searchBox:GetHeight() or 0) - 22) >= 1 then
                searchBox:SetHeight(22)
            end

            local rowH = 24
            for _, sb in ipairs(subBars) do
                sb:ClearAllPoints()
                sb:SetPoint("TOPLEFT", filterBar, "TOPLEFT", 2, -28)
                sb:SetPoint("TOPRIGHT", filterBar, "TOPRIGHT", -2, -28)
            end

            if activeTab == "alts" then
                if math.abs((altsBar:GetHeight() or 0) - 24) >= 1 then
                    altsBar:SetHeight(24)
                end
                if altsHelp then
                    altsHelp:ClearAllPoints()
                    altsHelp:SetPoint("RIGHT", altsBar, "RIGHT", -2, 0)
                end
                if altsGoldText then
                    altsGoldText:ClearAllPoints()
                    altsGoldText:SetPoint("LEFT", altsBar, "LEFT", 2, 0)
                    altsGoldText:SetPoint("RIGHT", altsHelp or altsBar, altsHelp and "LEFT" or "RIGHT", -6, 0)
                    altsGoldText:SetJustifyH("LEFT")
                end
            end
            local wantH = 28 + math.max(24, rowH)
            if math.abs((filterBar:GetHeight() or 0) - wantH) >= 1 then
                filterBar:SetHeight(wantH)
            end
        else
            if math.abs((searchBox:GetHeight() or 0) - 24) >= 1 then
                searchBox:SetHeight(24)
            end
            local desiredSearch = math.max(150, math.min(250, math.floor(avail * 0.28)))
            if math.abs((searchBox:GetWidth() or 0) - desiredSearch) >= 1 then
                searchBox:SetWidth(desiredSearch)
            end
            searchBox:SetPoint("LEFT", filterBar, "LEFT", 4, 0)
            for _, sb in ipairs(subBars) do
                sb:ClearAllPoints()
                sb:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
                sb:SetPoint("RIGHT", filterBar, "RIGHT", 0, 0)
                if math.abs((sb:GetHeight() or 0) - 26) >= 1 then
                    sb:SetHeight(26)
                end
            end

            if altsHelp then
                altsHelp:ClearAllPoints()
                altsHelp:SetPoint("RIGHT", altsBar, "RIGHT", -2, 0)
            end
            if altsGoldText then
                altsGoldText:ClearAllPoints()
                altsGoldText:SetPoint("LEFT", altsBar, "LEFT", 0, 0)
                altsGoldText:SetPoint("RIGHT", altsHelp or altsBar, altsHelp and "LEFT" or "RIGHT", -8, 0)
                altsGoldText:SetJustifyH("RIGHT")
            end

            if math.abs((filterBar:GetHeight() or 0) - 26) >= 1 then
                filterBar:SetHeight(26)
            end
        end
    end
    filterBar:SetScript("OnSizeChanged", function()
        ReflowFilterBar()
    end)
    ReflowFilterBar()

    -- Watchlist Input Bar (clean borderless row with subtle 1px bottom rule)
    local watchBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    watchBar:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -4)
    watchBar:SetPoint("TOPRIGHT", filterBar, "BOTTOMRIGHT", 0, -4)
    watchBar:SetHeight(26)
    local watchBottomRule = watchBar:CreateTexture(nil, "ARTWORK", nil, 1)
    watchBottomRule:SetHeight(1)
    watchBottomRule:SetPoint("BOTTOMLEFT", watchBar, "BOTTOMLEFT", 0, 0)
    watchBottomRule:SetPoint("BOTTOMRIGHT", watchBar, "BOTTOMRIGHT", 0, 0)
    watchBottomRule:SetColorTexture(0.45, 0.40, 0.30, 0.40)
    watchBar._bottomRule = watchBottomRule
    frame.watchBar = watchBar

    addBox = Theme:CreateEditBox(watchBar, {
        name = "SocialCentralAddInput",
        width = 210,
        height = 22,
        maxLetters = 64,
        placeholder = L["Character name (Name or Name-Surname)"],
    })
    addBox:SetPoint("LEFT", 0, 0)

    local function HideWatchSuggestions()
        if watchSuggestFrame then
            watchSuggestFrame:Hide()
        end
    end

    local function UpdateWatchSuggestions()
        if not (addBox and addBox:HasFocus() and ns.Watchlist and ns.Watchlist.GetNameSuggestions) then
            HideWatchSuggestions()
            return
        end
        local items = ns.Watchlist:GetNameSuggestions(addBox:GetText() or "", 6)
        if not items or #items == 0 then
            HideWatchSuggestions()
            return
        end
        if not watchSuggestFrame then
            local sf = CreateFrame("Frame", nil, frame, "BackdropTemplate")
            sf:Hide()
            sf:SetFrameStrata("DIALOG")
            sf:SetFrameLevel((frame:GetFrameLevel() or 20) + 65)
            sf:SetClampedToScreen(true)
            sf:EnableMouse(true)
            local sBg = sf:CreateTexture(nil, "BACKGROUND", nil, -8)
            sBg:SetAllPoints(sf)
            sBg:SetTexture(WHITE8X8)
            sBg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
            sf._solidOpaqueBg = sBg
            sf.rows = {}
            for i = 1, 6 do
                local rb = CreateFrame("Button", nil, sf)
                rb:SetHeight(22)
                rb:SetPoint("TOPLEFT", sf, "TOPLEFT", 6, -6 - (i - 1) * 23)
                rb:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -6, -6 - (i - 1) * 23)
                local hl = rb:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 0.85, 0.35, 0.14)
                local lTxt = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                lTxt:SetPoint("LEFT", 6, 0)
                lTxt:SetJustifyH("LEFT")
                lTxt:SetWordWrap(false)
                local rTxt = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                rTxt:SetPoint("RIGHT", -6, 0)
                rTxt:SetJustifyH("RIGHT")
                rTxt:SetWordWrap(false)
                lTxt:SetPoint("RIGHT", rTxt, "LEFT", -8, 0)
                rb.leftText = lTxt
                rb.rightText = rTxt
                rb:SetScript("OnClick", function(selfBtn)
                    local picked = selfBtn._cand
                    if not picked or not ns.Watchlist then return end
                    HideWatchSuggestions()
                    local addedOk
                    if picked._isBNetAccountCandidate and ns.Watchlist.AddBNetAccount then
                        addedOk = ns.Watchlist:AddBNetAccount(picked)
                    else
                        addedOk = ns.Watchlist:Add(picked.displayName)
                    end
                    addBox:SetText("")
                    addBox:ClearFocus()
                    if addedOk and (not picked._isBNetAccountCandidate) and not picked.online and ns.Watchlist.AutoCheckNextFromHardwareClick then
                        ns.Watchlist:AutoCheckNextFromHardwareClick(picked.lookupKey)
                    end
                end)
                rb:Hide()
                sf.rows[i] = rb
            end
            watchSuggestFrame = sf
        end

        local sugPal = Theme:GetPalette()
        if watchSuggestFrame._solidOpaqueBg then
            local wBg = (sugPal and sugPal.windowBg) or { 0.08, 0.075, 0.07, 1.0 }
            watchSuggestFrame._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        end
        Theme:ApplyBackdrop(watchSuggestFrame, "window", sugPal)
        local w = math.max(250, addBox:GetWidth() or 260)
        watchSuggestFrame:SetWidth(w)
        watchSuggestFrame:ClearAllPoints()
        watchSuggestFrame:SetPoint("TOPLEFT", addBox, "BOTTOMLEFT", 0, -2)
        local shown = math.min(#items, 6)
        for i = 1, 6 do
            local rb = watchSuggestFrame.rows[i]
            if i <= shown then
                local c = items[i]
                rb._cand = c
                local hex = Compat.ClassHex(c.classFile)
                local lv = (c.level and c.level > 0) and (" |cff9da7b5" .. L["Lv %d"]:format(c.level) .. "|r") or ""
                rb.leftText:SetText(hex .. (c.displayName or "") .. "|r" .. lv)
                local rParts = {}
                if c.guild and c.guild ~= "" then rParts[#rParts + 1] = "<" .. c.guild .. ">" end
                if c.sourceLabel and c.sourceLabel ~= "" then rParts[#rParts + 1] = c.sourceLabel end
                rb.rightText:SetText("|cff8ab4f8" .. table.concat(rParts, " · ") .. "|r")
                rb:Show()
            else
                rb._cand = nil
                rb:Hide()
            end
        end
        watchSuggestFrame:SetHeight(12 + shown * 23)
        watchSuggestFrame:Show()
    end

    local function SubmitAdd()
        if not ns.Watchlist then return end
        HideWatchSuggestions()
        local raw = addBox:GetText() or ""
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(raw)
        local ok, reasonOrEntry = ns.Watchlist:Add(raw)
        if ok then
            addBox:SetText("")
            addBox:ClearFocus()
            if ns.Watchlist.AutoCheckNextFromHardwareClick then
                ns.Watchlist:AutoCheckNextFromHardwareClick(parsed and parsed.lookupKey or nil)
            end
        elseif reasonOrEntry == "invalid" then
            ns:Print(L["Type a valid character name (at least 2 letters)."])
        elseif reasonOrEntry == "duplicate" and parsed and ns.Watchlist.AutoCheckNextFromHardwareClick then
            ns.Watchlist:AutoCheckNextFromHardwareClick(parsed.lookupKey)
        end
    end

    addBox:SetScript("OnEnterPressed", SubmitAdd)
    addBox:SetScript("OnEscapePressed", function(self)
        HideWatchSuggestions()
        self:ClearFocus()
    end)
    addBox:HookScript("OnTextChanged", function()
        UpdateWatchSuggestions()
    end)
    addBox:HookScript("OnEditFocusLost", function()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.18, function()
                if addBox and not addBox:HasFocus() and not (watchSuggestFrame and watchSuggestFrame:IsMouseOver()) then
                    HideWatchSuggestions()
                end
            end)
        end
    end)
    watchBar:HookScript("OnHide", HideWatchSuggestions)

    local addBtn = Theme:CreateButton(watchBar, 92, 24, "+ " .. L["Add"], "primary")
    Theme:AutoFitButton(addBtn, 86, 20, 140)
    addBtn:SetPoint("LEFT", addBox, "RIGHT", 6, 0)
    addBtn:SetScript("OnClick", function(selfBtn)
        if not ns.Watchlist then return end
        local raw = Compat.Trim(addBox:GetText() or "")
        if raw ~= "" then
            SubmitAdd()
        elseif UnitExists and Safe and Safe.Bool(Safe.Call(UnitExists, "target")) == true then
            ns.Watchlist:AddTarget()
        elseif MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Add to Watchlist"])
                if ns.Social and ns.Social.GetDirectoryList then
                    local onlinePool = ns.Social:GetDirectoryList({ sourceFilter = "wow", sortBy = "smart" }) or {}
                    local addedSug = 0
                    for _, row in ipairs(onlinePool) do
                        if row and row.hasCharacterName ~= false and row.lookupKey and not row.isMe and not (ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(row.lookupKey)) then
                            local disp = row.displayName or row.lookupKey
                            local hex = Compat.ClassHex(row.classFile)
                            root:CreateButton("+ " .. hex .. disp .. "|r", function()
                                ns.Watchlist:Add(disp)
                            end)
                            addedSug = addedSug + 1
                            if addedSug >= 10 then break end
                        end
                    end
                    if addedSug > 0 then
                        root:CreateDivider()
                    end
                end
                if ns.SocialPanels and ns.SocialPanels.OpenBNetWatchlistPickerModal then
                    root:CreateButton(L["Add Battle.net Account to Watchlist"], function()
                        ns.SocialPanels:OpenBNetWatchlistPickerModal()
                    end)
                end
                root:CreateButton(L["Character name (Name or Name-Surname)"], function()
                    if addBox and addBox.SetFocus then addBox:SetFocus() end
                end)
            end)
        else
            SubmitAdd()
        end
    end)
    addBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Add to Watchlist"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Type Name or Name-Surname and click '+ Add' (or leave empty while targeting a player)."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    addBtn:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = addBtn, variant = "primary" }

    frame.bnetAddBtn = Theme:CreateButton(watchBar, 24, 24, "", "default")
    Theme:ConfigureIconButton(frame.bnetAddBtn, 24, 24, "Interface\\ChatFrame\\UI-ChatIcon-BattleNet", {
        size = 18,
        title = L["Add Battle.net Account to Watchlist"],
        desc = L["Open the searchable Battle.net Friend Picker to follow all characters and alts of any Battle.net friend under a single Watchlist entry."],
    })
    frame.bnetAddBtn:SetScript("OnClick", function()
        if ns.SocialPanels and ns.SocialPanels.OpenBNetWatchlistPickerModal then
            ns.SocialPanels:OpenBNetWatchlistPickerModal()
        end
    end)
    themeTargets[#themeTargets + 1] = { btn = frame.bnetAddBtn, variant = "default" }

    frame.verifyBtn = Theme:CreateButton(watchBar, 24, 24, "", "default")
    frame.verifyBtn.ico = (frame.verifyBtn._textLayer or frame.verifyBtn):CreateTexture(nil, "OVERLAY", nil, 2)
    frame.verifyBtn.ico:SetSize(16, 16)
    frame.verifyBtn.ico:SetPoint("CENTER", 0, 0)
    frame.verifyBtn.ico:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    frame.verifyBtn.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.verifyBtn:SetScript("OnClick", function()
        if ns.Watchlist and ns.Watchlist.CheckNext then
            ns.Watchlist:CheckNext()
        end
    end)
    frame.verifyBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:SetText(L["Verify next Watchlist player"], 1, 1, 1)
        GameTooltip:AddLine(L["Runs one safe /who check on unconfirmed Watchlist players (automatically grouping shared Guild or surname targets into 1 query outside combat, >= 5s cooldown)."], 0.85, 0.88, 0.92, true)
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local cd = ns.Watchlist and ns.Watchlist.GetCooldownRemaining and ns.Watchlist:GetCooldownRemaining() or 0
        if inCombat then
            GameTooltip:AddLine(L["In Combat"], 1, 0.35, 0.35)
        elseif cd > 0 then
            GameTooltip:AddLine(L["Wait %ds"]:format(cd), 1, 0.78, 0.25)
        end
        GameTooltip:Show()
    end)
    frame.verifyBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    themeTargets[#themeTargets + 1] = { btn = frame.verifyBtn, variant = "default" }

    ReflowWatchBar = function()
        if not watchBar or not addBox then
            return
        end
        local avail = math.floor((watchBar:GetWidth() or 0) + 0.5)
        if avail <= 0 then
            avail = math.floor(((frame:GetWidth() or 790) - 34) + 0.5)
        end
        local compact = watchBar._scCompact and (avail < 438) or (avail < 424)
        if watchBar._scCompact == nil then
            compact = (avail < 430)
        end
        watchBar._scCompact = compact
        local palKey = (Theme.GetThemeName and Theme:GetThemeName()) or "blizzard"
        local addCfgSig = (compact and "1:" or "0:") .. palKey
        if addBtn._scWatchCfgSig ~= addCfgSig then
            addBtn._scWatchCfgSig = addCfgSig
            if compact then
                Theme:ConfigureIconButton(addBtn, 26, 22, "Interface\\PaperDollInfoFrame\\Character-Plus", {
                    size = 16,
                    color = UI._BTN_COLORS.watchAdd,
                })
            else
                if addBtn.ico then
                    addBtn.ico:Hide()
                end
                if addBtn._scToggleRing then
                    for _, edge in pairs(addBtn._scToggleRing) do
                        edge:Hide()
                    end
                end
                Theme:SetButtonText(addBtn, "+ " .. L["Add"])
                Theme:AutoFitButton(addBtn, 72, 16, 118)
                addBtn:SetHeight(22)
                Theme:StyleButton(addBtn, "primary")
            end
        end
        local addW = math.floor((addBtn._scAutoFitW or addBtn:GetWidth() or 26) + 0.5)
        local sig = avail .. ":" .. (compact and 1 or 0) .. ":" .. addW
        if watchBar._scWatchSig == sig then
            return
        end
        watchBar._scWatchSig = sig

        local rightAnchor = watchBar
        local rightRel = "RIGHT"
        local rightGap = 0
        if frame.verifyBtn then
            local vSz = 22
            if math.abs((frame.verifyBtn:GetWidth() or 0) - vSz) >= 1 then
                frame.verifyBtn:SetSize(vSz, vSz)
            end
            frame.verifyBtn:ClearAllPoints()
            frame.verifyBtn:SetPoint("RIGHT", rightAnchor, rightRel, rightGap, 0)
            rightAnchor = frame.verifyBtn
            rightRel = "LEFT"
            rightGap = -4
        end
        if frame.bnetAddBtn then
            local bSz = 22
            if math.abs((frame.bnetAddBtn:GetWidth() or 0) - bSz) >= 1 then
                frame.bnetAddBtn:SetSize(bSz, bSz)
            end
            frame.bnetAddBtn:ClearAllPoints()
            frame.bnetAddBtn:SetPoint("RIGHT", rightAnchor, rightRel, rightGap, 0)
            rightAnchor = frame.bnetAddBtn
            rightRel = "LEFT"
            rightGap = -4
        end
        addBtn:ClearAllPoints()
        addBtn:SetPoint("RIGHT", rightAnchor, rightRel, rightGap, 0)

        addBox:ClearAllPoints()
        addBox:SetPoint("LEFT", watchBar, "LEFT", 0, 0)
        addBox:SetPoint("RIGHT", addBtn, "LEFT", -6, 0)
        local abH = 22
        if math.abs((addBox:GetHeight() or 0) - abH) >= 1 then
            addBox:SetHeight(abH)
        end
        if math.abs((watchBar:GetHeight() or 0) - 26) >= 1 then
            watchBar:SetHeight(26)
        end
    end
    watchBar:SetScript("OnSizeChanged", function()
        ReflowWatchBar()
    end)
    ReflowWatchBar()

    -- Content Area
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", watchBar, "BOTTOMLEFT", 0, -4)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 16)
    frame.content = content

    local socialInviteBanner = CreateFrame("Frame", nil, content, "BackdropTemplate")
    socialInviteBanner:SetHeight(28)
    socialInviteBanner:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    socialInviteBanner:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 0)
    Theme:ApplyBackdrop(socialInviteBanner, "surface")
    socialInviteBanner:Hide()

    local invDecline = Theme:CreateButton(socialInviteBanner, 24, 20, "", "danger")
    Theme:ConfigureIconButton(invDecline, 24, 20, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
        size = 16,
        color = { 1.0, 0.45, 0.45 },
        title = L["Decline"],
    })
    invDecline:SetPoint("RIGHT", socialInviteBanner, "RIGHT", -6, 0)
    themeTargets[#themeTargets + 1] = { btn = invDecline, variant = "danger" }
    socialInviteBanner.btnDecline = invDecline

    local invAccept = Theme:CreateButton(socialInviteBanner, 24, 20, "", "primary")
    Theme:ConfigureIconButton(invAccept, 24, 20, "Interface\\RAIDFRAME\\ReadyCheck-Ready", {
        size = 16,
        title = L["Accept"],
    })
    invAccept:SetPoint("RIGHT", invDecline, "LEFT", -6, 0)
    themeTargets[#themeTargets + 1] = { btn = invAccept, variant = "primary" }
    socialInviteBanner.btnAccept = invAccept

    local invText = socialInviteBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    invText:SetPoint("LEFT", socialInviteBanner, "LEFT", 8, 0)
    invText:SetPoint("RIGHT", invAccept, "LEFT", -8, 0)
    invText:SetJustifyH("LEFT")
    invText:SetWordWrap(false)
    socialInviteBanner.text = invText

    invAccept:SetScript("OnClick", function()
        if socialInviteBanner._inviteID and Compat.RespondBNetInvite then
            if not Compat.RespondBNetInvite(socialInviteBanner._inviteID, true) then
                ns:Print("%s", L["Cannot modify friends while in combat."])
            elseif ns.Social and ns.Social.QueueScan then
                ns.Social:QueueScan(0.5)
            end
        end
    end)
    invDecline:SetScript("OnClick", function()
        if socialInviteBanner._inviteID and Compat.RespondBNetInvite then
            if not Compat.RespondBNetInvite(socialInviteBanner._inviteID, false) then
                ns:Print("%s", L["Cannot modify friends while in combat."])
            elseif ns.Social and ns.Social.QueueScan then
                ns.Social:QueueScan(0.5)
            end
        end
    end)
    socialInviteBanner:EnableMouse(true)
    socialInviteBanner:SetScript("OnEnter", function(selfBanner)
        if not GameTooltip then return end
        local list = selfBanner._invList
        if type(list) ~= "table" or #list == 0 then return end
        local isStr = Compat and Compat.IsStreamerMode and Compat.IsStreamerMode()
        GameTooltip:SetOwner(selfBanner, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Pending Battle.net Friend Invite"] .. " (" .. tostring(#list) .. ")", 0.44, 0.72, 0.98)
        for idx = 1, math.min(#list, 10) do
            local inv = list[idx]
            local nm = tostring(inv.accountName or "Battle.net")
            if isStr and Compat.MaskStreamerBNetName then
                nm = Compat.MaskStreamerBNetName(nm)
            end
            GameTooltip:AddLine(string.format("%d. %s", idx, nm), 0.90, 0.94, 0.98)
        end
        if #list > 10 then
            GameTooltip:AddLine("+" .. tostring(#list - 10) .. "...", 0.65, 0.70, 0.78)
        end
        GameTooltip:Show()
    end)
    socialInviteBanner:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    frame.socialInviteBanner = socialInviteBanner

    scrollList = Theme:CreateScrollList(content, 40, CreateListRow, UpdateListRow)
    scrollList.container:SetAllPoints()

    -- Resize Handles (corner grip + outer edges)
    frame._scReflowResize = function()
        if ReflowFilterBar then ReflowFilterBar() end
        if UI._ReflowSocialChipsBar then UI._ReflowSocialChipsBar() end
        if ReflowWatchBar then ReflowWatchBar() end
        if ReflowClanPanel then ReflowClanPanel() end
    end
    SetupMainFrameResizeHandles(frame)

    -- Use HookScript so Theme:MakeMovable OnShow/OnHide drag & position hooks stay intact.
    frame:HookScript("OnShow", function()
        if Theme and Theme.SetLastActiveWindow then
            Theme:SetLastActiveWindow((activeTab == "chat") and "hub_chat" or "hub_other")
        end
        if not embeddedState.active and UIParent and frame:GetParent() ~= UIParent then
            RestoreStandalonePlacement()
        end
        frame._scSkipNextThemeRefresh = true
        ApplyTheme()
        if ns.Social then
            ns.Social:RequestRosters(false)
            if ns.Social.EnsureUiPollTicker then
                ns.Social:EnsureUiPollTicker()
            end
        end
        if ns.Nearby and ns.Nearby.SyncActivePolling then
            ns.Nearby:SyncActivePolling()
        end
        if ticker then ticker:Cancel() end
        local tickCount = 0
        local lastWhoState = nil
        local lastWhoCd = -1
        ticker = C_Timer.NewTicker(1, function()
            if frame and frame:IsShown() then
                if activeTab ~= "watchlist" and activeTab ~= "nearby" then
                    lastWhoState = nil
                    lastWhoCd = -1
                    return
                end
                tickCount = tickCount + 1
                if activeTab == "watchlist" then
                    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                    local cd = ns.Watchlist and ns.Watchlist:GetCooldownRemaining() or 0
                    local busy = ns.Watchlist and ns.Watchlist:IsBusy()
                    local whoState = inCombat and "C" or ((busy or cd > 0) and "W" or "R")
                    local whoCd = (whoState == "W") and math.max(1, math.ceil(cd)) or 0
                    if whoState ~= lastWhoState or whoCd ~= lastWhoCd then
                        lastWhoState = whoState
                        lastWhoCd = whoCd
                        UpdateWhoButtons()
                    end
                else
                    lastWhoState = nil
                    lastWhoCd = -1
                end
                if (tickCount % 5 == 0) and scrollList then
                    if activeTab == "watchlist" then
                        if ns.Watchlist and ns.Watchlist.ExpireStaleOnlineEntries and ns.Watchlist:ExpireStaleOnlineEntries(true) then
                            UI:Refresh(false)
                        elseif tickCount % 15 == 0 then
                            scrollList:Render()
                        end
                    elseif tickCount % 15 == 0 and ns.Store and ns.Store.nearby and next(ns.Store.nearby) ~= nil then
                        scrollList:Render()
                    end
                end
            end
        end)
        UI:Refresh(true)
    end)

    frame:HookScript("OnSizeChanged", function()
        if embeddedState.active and frame.tabBar and frame.tabBar:IsShown() then
            AnchorEmbeddedTabBar((frame:GetWidth() or 760) < 540)
        end
        ReflowTabStrip()
        if ReflowFilterBar then ReflowFilterBar() end
        if UI._ReflowSocialChipsBar then UI._ReflowSocialChipsBar() end
        if ReflowWatchBar then ReflowWatchBar() end
        if ReflowClanPanel then ReflowClanPanel() end
        if altsPanel and altsPanel:IsShown() and altsPanel.Relayout then altsPanel:Relayout() end
    end)

    frame:HookScript("OnMouseDown", function()
        if Theme and Theme.SetLastActiveWindow then
            Theme:SetLastActiveWindow((activeTab == "chat") and "hub_chat" or "hub_other")
        end
    end)

    frame:HookScript("OnHide", function()
        if Theme and Theme.GetLastActiveWindow then
            local curWin = Theme:GetLastActiveWindow()
            if curWin == "hub_chat" or curWin == "hub_other" then
                Theme:SetLastActiveWindow("external")
            end
        end
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
        if modalFrame then
            modalFrame:Hide()
        end
        if not IsSingleEmbedActive("clan") then
            if eventModalFrame then
                eventModalFrame:Hide()
            end
            if clanInfoModalFrame then
                clanInfoModalFrame:Hide()
            end
            if diplomacyModalFrame then
                diplomacyModalFrame:Hide()
            end
            if allianceModalFrame then
                allianceModalFrame:Hide()
            end
        end
        if frame._scStopResize then
            frame._scStopResize(true)
        end
        SaveGeometry()
        ClearSearchFilter()
        if ns.RequestIdleGcStep then
            ns:RequestIdleGcStep(120, 0.8)
        end
        local wasEmbedded = embeddedState.active
        local prevHost = embeddedState.host
        embeddedState._seq = (embeddedState._seq or 0) + 1
        local seq = embeddedState._seq
        embeddedState.active = false
        embeddedState.host = nil
        embeddedState.allowedSet = nil
        frame._scLocked = false
        if frame.GetParent and frame:GetParent() == prevHost then
            UI:_StopCombatOverlayTracker(frame)
        end
        if wasEmbedded then
            if frame:IsShown() then
                frame:Hide()
            end
            if prevHost and UI.RestoreEmbeddedHostUI then
                UI:RestoreEmbeddedHostUI(prevHost)
            end
            if prevHost and prevHost ~= UIParent then
                C_Timer.After(0, function()
                    if embeddedState._seq ~= seq then return end
                    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                    if frame and not embeddedState.active and not frame:IsShown() and not inCombatNow and frame:GetParent() == prevHost then
                        frame:SetParent(UIParent)
                        RestoreStandalonePlacement()
                    end
                end)
            end
        end
        embeddedState.combatOverlay = nil
        if frame then
            UI:_StopCombatOverlayTracker(frame)
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
    end)

    if not UI._themeListenerRegistered then
        UI._themeListenerRegistered = true
        Theme:RegisterListener(ApplyTheme)
    end
    ApplyTheme()
    frame._scBuiltOk = true
end

local function BuildMainFrame()
    if frame and frame._scBuiltOk then
        return frame
    end
    local ok = xpcall(UI._BuildMainFrameUnsafe, (geterrorhandler and geterrorhandler()) or print)
    if ok and frame and frame._scBuiltOk then
        return frame
    end
    local aborted = frame
    frame = nil
    searchBox = nil
    addBox = nil
    scrollList = nil
    clanPanel = nil
    groupPanel = nil
    chatPanel = nil
    altsPanel = nil
    wipe(tabButtons)
    wipe(tabOrder)
    if Theme and Theme.QuarantineAbortedFrame then
        Theme:QuarantineAbortedFrame(aborted, "SocialCentralFrame")
    elseif aborted then
        pcall(aborted.Hide, aborted)
    end
    return nil
end

UI._EVENT_DOMAINS = {
    WATCHLIST_UPDATED = { "watchlist" },
    SOCIAL_UPDATED = { "social", "watchlist", "clan", "nearby" },
    NEARBY_UPDATED = { "nearby" },
    ALTS_UPDATED = { "alts" },
    CLAN_UPDATED = { "clan", "social" },
    CLAN_DIPLOMACY_UPDATED = { "clan" },
    CLAN_HIERARCHY_UPDATED = { "clan" },
    CLAN_LFG_ALERT = { "clan" },
    SPOTTER_UPDATED = { "nearby", "clan" },
    GROUP_UPDATED = { "group", "nearby", "clan" },
    CHAT_UPDATED = { "chat" },
    VERSION_UPDATE_FOUND = { "clan", "header" },
    SETTINGS_UPDATED = { "all" },
}

function UI:_MergeRefreshDomains(domains)
    if not self._pendingDomains then
        self._pendingDomains = {}
    end
    if domains == nil or domains == "all" then
        self._pendingDirtyAll = true
        return
    end
    if type(domains) == "string" then
        self._pendingDomains[domains] = true
    elseif type(domains) == "table" then
        for i = 1, #domains do
            local d = domains[i]
            if d == "all" then
                self._pendingDirtyAll = true
            elseif d then
                self._pendingDomains[d] = true
            end
        end
        for k, v in pairs(domains) do
            if type(k) == "string" and v then
                if k == "all" then
                    self._pendingDirtyAll = true
                else
                    self._pendingDomains[k] = true
                end
            end
        end
    else
        self._pendingDirtyAll = true
    end
end

function UI:_DoesDomainSetTouchVisible(dirtyAll, domainSet)
    if dirtyAll then
        return true
    end
    if type(domainSet) ~= "table" then
        return true
    end
    if frame and frame:IsShown() then
        if domainSet[activeTab] or domainSet["header"] then
            return true
        end
    end
    for tabKey, container in pairs(embedContainers) do
        if container and container:IsShown() and container._active and domainSet[tabKey] then
            return true
        end
    end
    return false
end

function UI:_ComputeTabBadgeEntry(tabId, entry, altScope)
    entry = entry or {}
    if tabId == "watchlist" then
        local on, off, unk = 0, 0, 0
        if ns.Watchlist and ns.Watchlist.GetStats then
            on, off, unk = ns.Watchlist:GetStats()
        end
        entry.on = on
        entry.off = off
        entry.unk = unk
        entry.total = on + off + unk
        entry.count = nil
        entry.summary = string.format("%d %s · %d %s · %d %s", on, L["Online"], off, L["Offline"], unk, L["Unchecked"])
    elseif tabId == "social" then
        local stSoc = (ns.Social and ns.Social.GetDirectoryStats) and ns.Social:GetDirectoryStats() or nil
        local socialCount = stSoc and (stSoc.dirTotal or stSoc.onlineTotal or 0)
            or (ns.Social and (ns.Social.GetCount and ns.Social:GetCount("all") or #ns.Social:GetList("all")) or 0)
        entry.stSoc = stSoc
        entry.total = socialCount
        entry.count = nil
        entry.summary = stSoc
            and string.format("%d %s · %s: %d/%d · BNet: %d/%d", stSoc.onlineTotal or 0, L["Online"], L["Friends"], stSoc.friendOnline or 0, stSoc.friendTotal or 0, (stSoc.bnetOnlineWoW or 0) + (stSoc.bnetOnlineApp or 0), stSoc.bnetTotal or 0)
            or tostring(socialCount)
    elseif tabId == "nearby" then
        local nearbyCount = ns.Nearby and (ns.Nearby.GetCount and ns.Nearby:GetCount() or #ns.Nearby:GetList()) or 0
        entry.total = nearbyCount
        entry.count = nil
        entry.summary = string.format("%d %s", nearbyCount, L["Nearby"])
    elseif tabId == "alts" then
        local altsCount = ns.Store and (ns.Store.GetAltsCount and ns.Store:GetAltsCount(altScope) or #ns.Store:GetAltsList(altScope)) or 0
        entry.total = altsCount
        entry.count = nil
        entry.summary = string.format("%d %s · %s", altsCount, L["Alts"], (ns.Store and Compat.FormatMoney(ns.Store:GetTotalAltsGold(altScope, true))) or "0g")
    elseif tabId == "group" then
        local groupCount = ns.Group and ((ns.Group.members and #ns.Group.members) or #ns.Group:GetMembers()) or 0
        entry.total = groupCount
        entry.count = (groupCount > 0) and groupCount or nil
        entry.summary = (groupCount > 0) and string.format("%s: %d", L["Group"], groupCount) or L["You are not in a group."]
    elseif tabId == "chat" then
        local chatUnread = ns.Chat and (ns.Chat.GetUnreadDirectCount and ns.Chat:GetUnreadDirectCount() or ns.Chat:GetTotalUnread()) or 0
        entry.total = chatUnread
        entry.count = (chatUnread > 0) and chatUnread or nil
        entry.summary = (chatUnread > 0) and string.format("%s: %d", L["Unread"], chatUnread) or nil
    elseif tabId == "clan" then
        local clanEvents = ns.Clan and (ns.Clan.GetOpenEventsCount and ns.Clan:GetOpenEventsCount() or #ns.Clan:GetEventsList("open")) or 0
        local clanLfg = ns.Clan and (ns.Clan.GetClanBadgeLFGCount and ns.Clan:GetClanBadgeLFGCount() or #ns.Clan:GetClanLFGList()) or 0
        local clanTotal = (clanEvents + clanLfg) > 0 and (clanEvents + clanLfg) or nil
        local gInfoTab = ns.Store and ns.Store.guildInfo
        entry.clanEvents = clanEvents
        entry.clanLfg = clanLfg
        entry.count = clanTotal
        entry.summary = (gInfoTab and gInfoTab.inGuild)
            and string.format("%d/%d %s · %s: %d", gInfoTab.onlineCount or 0, gInfoTab.totalCount or 0, L["Online"], L["Events"], clanEvents)
            or L["No guild"]
    end
    return entry
end

function UI:_RefreshTabBadgesAndSummaries(dirtyDomains, isFullRefresh, badgeOnlyMode)
    self._tabBadgeCache = self._tabBadgeCache or {}
    local cache = self._tabBadgeCache
    local altScope = (ns.db and ns.db.settings and ns.db.settings.altsWorldScope) or "pool"
    local anyLabelChanged = false
    local prevTab = self._lastRefreshActiveTab

    for id, info in pairs(tabButtons) do
        local needCalc = isFullRefresh
            or (not cache[id])
            or (type(dirtyDomains) == "table" and dirtyDomains[id] == true)
        local entry = cache[id]
        if needCalc then
            entry = self:_ComputeTabBadgeEntry(id, entry, altScope)
            cache[id] = entry
        end
        info._tipSummary = entry.summary
        local cnt = entry.count
        local label
        if cnt then
            if id == "chat" then
                label = string.format("%s |cffff5555(%d)|r", info.baseLabel, cnt)
            else
                label = string.format("%s (%d)", info.baseLabel, cnt)
            end
        else
            label = info.baseLabel
        end
        if info.btn._scFullText ~= label then
            info.btn._scFullText = label
            Theme:SetButtonText(info.btn, label)
            anyLabelChanged = true
        end
        if not badgeOnlyMode then
            local isAct = (activeTab == id)
            if isFullRefresh or prevTab ~= activeTab or info.btn._scLastTabActive ~= isAct then
                info.btn._scLastTabActive = isAct
                Theme:SetButtonActive(info.btn, isAct, "tab")
            end
        end
    end
    return anyLabelChanged, cache
end

function UI:_RefreshDirtyTabBadgesOnly(dirtyDomains)
    if not frame or not frame:IsShown() then
        return
    end
    if type(dirtyDomains) == "table" and dirtyDomains["header"] then
        local fw = frame:GetWidth() or 760
        local isCompactHdr = embeddedState.active and fw < 540
        local remoteVer = ns.Clan and ns.Clan.latestRemoteVersion
        local hasUpdate = remoteVer and Compat.CompareSemVer(remoteVer, ns.version or "0.0.0") > 0
        UI._LayoutHeaderRightControls(frame, isCompactHdr, hasUpdate, remoteVer, embeddedState.active)
    end
    local anyLabelChanged = self:_RefreshTabBadgesAndSummaries(dirtyDomains, false, true)
    if anyLabelChanged then
        if not (embeddedState.active and frame.tabBar and frame.tabBar:IsShown()) then
            ReflowTabStrip()
        elseif frame._embedSummaryText and not frame.tabBar._scLastRightTab then
            ReflowTabStrip()
        end
    end
end

--- Queue a coalesced refresh on the next short tick for burst background events.
function UI:QueueRefresh(resetScroll, domains, isPassive)
    local anyVisible = (frame and frame:IsShown()) and true or false
    if not anyVisible then
        for _, container in pairs(embedContainers) do
            if container:IsShown() then
                anyVisible = true
                break
            end
        end
    end
    if not anyVisible then
        return
    end
    if resetScroll then
        self._pendingResetScroll = true
    end
    if not self._refreshQueued then
        self._pendingPassive = (isPassive == true)
    elseif not isPassive then
        self._pendingPassive = false
    end
    self:_MergeRefreshDomains(domains)
    local touchesVisibleNow = self:_DoesDomainSetTouchVisible(self._pendingDirtyAll, self._pendingDomains)
    local wantMode = touchesVisibleNow and "active" or "badge"
    if self._refreshQueued and not (wantMode == "active" and self._refreshMode == "badge") then
        return
    end
    self._refreshQueued = true
    self._refreshMode = wantMode
    self._refreshTimerSeq = (self._refreshTimerSeq or 0) + 1
    local mySeq = self._refreshTimerSeq
    local delay = 0.25
    if touchesVisibleNow then
        delay = 0.10
        if activeTab == "clan" and clanRightView == "lfg" and not resetScroll and not self._pendingResetScroll then
            if clanPanel and clanPanel.peersScroll and clanPanel.peersScroll.container and clanPanel.peersScroll.container.IsMouseOver and clanPanel.peersScroll.container:IsMouseOver() then
                clanPanel._deferredClanLfgRefresh = true
            end
            delay = 1.4
        elseif activeTab == "group" and groupPanel and groupPanel._view == "browse" and not resetScroll and not self._pendingResetScroll then
            delay = 1.6
        elseif (not self._pendingDirtyAll) and self._pendingDomains and self._pendingDomains["chat"] and activeTab == "chat" then
            local nowMono = (GetTime and GetTime()) or 0
            if self._lastChatBurstFlushAt and (nowMono - self._lastChatBurstFlushAt) < 0.20 then
                delay = 0.15
            end
            self._lastChatBurstFlushAt = nowMono
        end
    end
    local function RunQueuedRefresh()
        if self._refreshTimerSeq ~= mySeq then
            return
        end
        self._refreshQueued = false
        self._refreshMode = nil
        local doReset = self._pendingResetScroll
        local dirtyAll = self._pendingDirtyAll
        local doms = self._pendingDomains
        local wasPassive = (self._pendingPassive == true)
        self._pendingResetScroll = false
        self._pendingDirtyAll = false
        self._pendingPassive = false
        self._pendingDomains = self._pendingDomainsSwap or {}
        if self._pendingDomains == doms then
            self._pendingDomains = {}
        else
            wipe(self._pendingDomains)
        end
        self._pendingDomainsSwap = doms
        if self:_DoesDomainSetTouchVisible(dirtyAll, doms) then
            self:Refresh(doReset, dirtyAll and "all" or doms, wasPassive)
        else
            self:_RefreshDirtyTabBadgesOnly(doms)
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, RunQueuedRefresh)
    else
        RunQueuedRefresh()
    end
end

local function IsSocialHostFrame(hostFrame)
    return hostFrame ~= nil and (hostFrame == _G.SocialUIFrame or hostFrame == _G.FriendsFrame)
end

function UI._IsGuildHostFrame(hostFrame)
    return hostFrame ~= nil and ((_G.CommunitiesFrame and hostFrame == _G.CommunitiesFrame) or (_G.GuildFrame and hostFrame == _G.GuildFrame))
end

local function TriggerTabRefresh(tabId)
    if Theme and Theme.SetLastActiveWindow and frame and frame:IsShown() then
        Theme:SetLastActiveWindow((tabId == "chat") and "hub_chat" or "hub_other")
    end
    if tabId == "social" and ns.Social then
        if ns.Social.EnsureFullGuildScan then ns.Social:EnsureFullGuildScan() end
        ns.Social:RequestRosters(false)
    elseif tabId == "watchlist" then
        if ns.Social and ns.Social.RequestRosters then
            ns.Social:RequestRosters(false)
        end
    elseif tabId == "clan" then
        if ns.Social and ns.Social.EnsureFullGuildScan then ns.Social:EnsureFullGuildScan() end
        if ns.Social and ns.Social.RequestRosters then ns.Social:RequestRosters(false) end
        if ns.Clan then
            ns.Clan:RefreshGameCalendar(false)
            if ns.Clan.ClearNotificationCount then
                ns.Clan:ClearNotificationCount()
            end
        end
    elseif tabId == "nearby" then
        if ns.Social and ns.Social.RequestRosters then
            ns.Social:RequestRosters(false)
        end
    elseif tabId == "group" and ns.Group then
        ns.Group:Scan()
    elseif tabId == "alts" and ns.Alts then
        local nowSnap = (GetTime and GetTime()) or 0
        if (not ns.Alts._lastOpenSnapAt) or (nowSnap - ns.Alts._lastOpenSnapAt) >= 0.75 then
            ns.Alts._lastOpenSnapAt = nowSnap
            ns.Alts:Snapshot(false)
        end
    end
end
UI._TriggerTabRefresh = TriggerTabRefresh

--- Refresh active tab state, badges, and visible list items.
function UI:Refresh(resetScroll, dirtyDomains, isPassive)
    local isFullRefresh = (dirtyDomains == nil)
        or (dirtyDomains == "all")
        or (type(dirtyDomains) == "table" and dirtyDomains.all == true)
    for tabKey, container in pairs(embedContainers) do
        if container:IsShown() and container._active and (isFullRefresh or (type(dirtyDomains) == "table" and dirtyDomains[tabKey])) then
            ApplySingleEmbedTheme(tabKey)
            local spec = EMBED_HOST_SPECS[tabKey]
            local panel = spec and spec.getPanel and spec.getPanel()
            if panel then
                if tabKey == "clan" then
                    panel._dirty = nil
                end
                panel:Show()
                if spec.updatePanel then
                    spec.updatePanel(isPassive == true)
                end
                if tabKey ~= "group" and spec.reflowPanel then
                    spec.reflowPanel()
                end
            end
        end
    end
    if not frame or not frame:IsShown() then
        return
    end
    if (not embeddedState.active) and Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
        frame:Hide()
        return
    end
    if not IsTabAllowed(activeTab) then
        activeTab = PickFirstAllowedTab() or "social"
        if TriggerTabRefresh then
            TriggerTabRefresh(activeTab)
        end
    end

    local anyLabelChanged, cache = self:_RefreshTabBadgesAndSummaries(dirtyDomains, isFullRefresh, false)
    local watchEntry = cache.watchlist or self:_ComputeTabBadgeEntry("watchlist")
    local socialEntry = cache.social or self:_ComputeTabBadgeEntry("social")
    local nearbyEntry = cache.nearby or self:_ComputeTabBadgeEntry("nearby")
    local on = watchEntry.on or 0
    local watchCount = watchEntry.total or 0
    local off = watchEntry.off or 0
    local unk = watchEntry.unk or 0
    local stSoc = socialEntry.stSoc
    local nearbyCount = nearbyEntry.total or 0

    local tabSwitched = (self._lastRefreshActiveTab ~= activeTab)
    if anyLabelChanged or isFullRefresh or tabSwitched or (embeddedState.active and frame._embedSummaryText and not frame.tabBar._scLastRightTab) then
        if not (embeddedState.active and frame.tabBar and frame.tabBar:IsShown()) then
            ReflowTabStrip()
        elseif frame._embedSummaryText and not frame.tabBar._scLastRightTab then
            ReflowTabStrip()
        end
    end

    local wantSumText = ""
    local wantEmbedSumText = nil
    if activeTab == "social" and stSoc then
        wantSumText = ""
        wantEmbedSumText = string.format("|cff3fb950%d|r / %d %s", stSoc.onlineTotal or 0, stSoc.dirTotal or 0, L["Online"])
    elseif activeTab == "nearby" and ns.Nearby then
        wantSumText = string.format("%d %s", nearbyCount, L["Nearby"])
        wantEmbedSumText = string.format("|cff6ec1e4%d|r %s", nearbyCount, L["Nearby"])
    elseif activeTab == "alts" or activeTab == "chat" or activeTab == "clan" or activeTab == "group" then
        wantSumText = ""
        wantEmbedSumText = ""
    elseif ns.Watchlist then
        wantSumText = string.format("%d/%d %s", on, watchCount, L["Online"]:lower())
        wantEmbedSumText = string.format("|cff3fb950%d|r · |cff9da7b5%d|r · |cffffb833%d|r", on, off, unk)
    end
    if frame._scLastSummaryText ~= wantSumText then
        frame._scLastSummaryText = wantSumText
        frame.summaryText:SetText(wantSumText)
    end
    if frame._embedSummaryText and wantEmbedSumText ~= nil and frame._scLastEmbedSummaryText ~= wantEmbedSumText then
        frame._scLastEmbedSummaryText = wantEmbedSumText
        frame._embedSummaryText:SetText(wantEmbedSumText)
    end

    local fw = frame:GetWidth() or 760
    local isCompactHdr = embeddedState.active and fw < 540
    local remoteVer = ns.Clan and ns.Clan.latestRemoteVersion
    local hasUpdate = remoteVer and Compat.CompareSemVer(remoteVer, ns.version or "0.0.0") > 0
    UI._LayoutHeaderRightControls(frame, isCompactHdr, hasUpdate, remoteVer, embeddedState.active)
    if embeddedState.active and frame.tabBar and frame.tabBar:IsShown() then
        AnchorEmbeddedTabBar(isCompactHdr)
        if anyLabelChanged or isFullRefresh or tabSwitched then
            ReflowTabStrip()
        end
    end

    if activeTab == "watchlist" and ns.Watchlist and watchlistGroupFilter ~= "all" and watchlistGroupFilter ~= "__fav" and watchlistGroupFilter ~= "__friends" then
        local validGroup = false
        for _, grp in ipairs(ns.Watchlist:GetGroups()) do
            if grp == watchlistGroupFilter then
                validGroup = true
                break
            end
        end
        if not validGroup then
            watchlistGroupFilter = "all"
        end
    end

    if activeTab == "social" and ns.Store and socialFolderFilter ~= "all" and socialFolderFilter ~= "__none" then
        local validFolder = false
        for _, fn in ipairs(ns.Store:GetSocialFolders()) do
            if fn == socialFolderFilter then
                validFolder = true
                break
            end
        end
        if not validFolder then
            socialFolderFilter = "all"
        end
    end

    if frame.headerHelp then
        frame.headerHelp:SetShown(not IsSingleTabEmbedded())
    end
    local isFullPanel = (activeTab == "clan" or activeTab == "group" or activeTab == "chat" or activeTab == "alts")
    frame.filterBar:SetShown(not isFullPanel)
    frame.socialBar:SetShown(activeTab == "social")
    if frame.socialChipsBar then
        frame.socialChipsBar:SetShown(activeTab == "social")
        if activeTab == "social" and frame.socialChipsBar.chips then
            frame.socialChipsBar._stats = stSoc
            for _, chipBtn in ipairs(frame.socialChipsBar.chips) do
                local isAct = (socialFolderFilter == "all" and socialFilter == chipBtn._chipId)
                Theme:SetIconToggle(chipBtn, isAct)
            end
        end
    end
    frame.watchFilterBar:SetShown(activeTab == "watchlist")
    frame.altsBar:SetShown(false)
    frame.nearbyBar:SetShown(activeTab == "nearby")
    frame.watchBar:SetShown(activeTab == "watchlist")

    local curPalKey = (Theme.GetThemeName and Theme:GetThemeName()) or "blizzard"
    if activeTab == "watchlist" then
        if frame.groupFilterBtn then
            local gfSig = tostring(watchlistGroupFilter) .. ":" .. curPalKey
            if frame.groupFilterBtn._scBtnSig ~= gfSig then
                frame.groupFilterBtn._scBtnSig = gfSig
                local gTex = (watchlistGroupFilter == "__fav")
                    and "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
                    or "Interface\\Icons\\INV_Misc_GroupLooking"
                Theme:ConfigureIconButton(frame.groupFilterBtn, 24, 22, gTex, {
                    size = (watchlistGroupFilter == "__fav") and 14 or 16,
                    toggle = true,
                    active = (watchlistGroupFilter ~= "all"),
                    activeColor = UI._BTN_COLORS.watchGroup,
                    tooltipFn = function()
                        local lbl = L["All Groups"]
                        if watchlistGroupFilter == "__fav" then
                            lbl = L["Favorites"]
                        elseif watchlistGroupFilter == "__friends" then
                            lbl = L["In-Game Friends"]
                        elseif watchlistGroupFilter ~= "all" then
                            lbl = watchlistGroupFilter
                        end
                        return L["Groups"] .. ": " .. lbl, L["Filters your Watchlist by text, Favorites (*), or custom Group tags, and sorts by Online status, Name, or Recent."]
                    end,
                })
            end
        end
        if frame.sortBtn then
            local mode = (ns.db and ns.db.settings and ns.db.settings.sortBy) or "status"
            local sSig = (mode ~= "status" and "1:" or "0:") .. curPalKey
            if frame.sortBtn._scBtnSig ~= sSig then
                frame.sortBtn._scBtnSig = sSig
                Theme:SetIconToggle(frame.sortBtn, mode ~= "status", UI._BTN_COLORS.sortActive)
            end
        end
        if frame.watchOfflineBtn then
            local showWOff = not (ns.db and ns.db.settings and ns.db.settings.watchlistShowOffline == false)
            Theme:ApplyOnlineOfflineOrb(frame.watchOfflineBtn, showWOff, 24, 22)
        end
        if ReflowWatchBar then
            ReflowWatchBar()
        end
    end
    if activeTab == "social" then
        if frame.socialFilterBtn then
            local isAdvFilter = (socialFolderFilter ~= "all" or socialFilter == "online" or socialFilter == "offline")
            local sfSig = (isAdvFilter and "1:" or "0:") .. curPalKey
            if frame.socialFilterBtn._scBtnSig ~= sfSig then
                frame.socialFilterBtn._scBtnSig = sfSig
                Theme:SetIconToggle(frame.socialFilterBtn, isAdvFilter, UI._BTN_COLORS.watchGroup)
            end
            if frame.socialAddBtn then
                local isBlockedView = (socialFilter == "blocked")
                local isAvoidView = (socialFilter == "avoid")
                local isFavView = (socialFilter == "fav")
                frame.socialAddBtn._scIsBlockedView = isBlockedView
                frame.socialAddBtn._scIsAvoidView = isAvoidView
                frame.socialAddBtn._scIsFavView = isFavView
                local saMode = isBlockedView and "1:" or (isAvoidView and "2:" or (isFavView and "3:" or "0:"))
                local saSig = saMode .. curPalKey
                if frame.socialAddBtn._scBtnSig ~= saSig then
                    frame.socialAddBtn._scBtnSig = saSig
                    local texPath = isBlockedView and "Interface\\TARGETINGFRAME\\UI-TargetingFrame-Skull"
                        or (isAvoidView and "Interface\\RAIDFRAME\\ReadyCheck-NotReady"
                        or (isFavView and "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" or "Interface\\PaperDollInfoFrame\\Character-Plus"))
                    local iconColor = (isBlockedView or isAvoidView) and UI._BTN_COLORS.socialBlock
                        or (isFavView and { 0.98, 0.80, 0.20 } or UI._BTN_COLORS.watchAdd)
                    Theme:ConfigureIconButton(
                        frame.socialAddBtn,
                        26,
                        22,
                        texPath,
                        {
                            size = (isBlockedView or isAvoidView or isFavView) and 14 or 16,
                            color = iconColor,
                            tooltipFn = UI._SocialAddTooltipFn,
                        }
                    )
                end
            end
        end
        if frame.socialSortBtn then
            local curSMode = (ns.db and ns.db.settings and ns.db.settings.socialSortBy) or "smart"
            local ssSig = (curSMode ~= "smart" and "1:" or "0:") .. curPalKey
            if frame.socialSortBtn._scBtnSig ~= ssSig then
                frame.socialSortBtn._scBtnSig = ssSig
                Theme:SetIconToggle(frame.socialSortBtn, curSMode ~= "smart", UI._BTN_COLORS.sortActive)
            end
        end
        if frame.socialOfflineBtn then
            local showSocOff = not (ns.db and ns.db.settings and ns.db.settings.socialShowOffline == false)
            Theme:ApplyOnlineOfflineOrb(frame.socialOfflineBtn, showSocOff, 22, 22)
            if UI._ReflowSocialChipsBar then
                UI._ReflowSocialChipsBar()
            end
        end
    end
    local isCompactNow = (ns.db and ns.db.settings and ns.db.settings.compactListRows == true)
    if scrollList and scrollList.SetRowHeight then
        local hiSz = (Theme and Theme.GetRoleFontSize and Theme:GetRoleFontSize("highlight")) or 13
        local capSz = (Theme and Theme.GetRoleFontSize and Theme:GetRoleFontSize("caption")) or 12
        local targetRowH = isCompactNow
            and math.max(26, math.floor(hiSz + 13))
            or math.max(44, math.floor(hiSz + capSz + 18))
        if scrollList._scLastRowH ~= targetRowH then
            scrollList._scLastRowH = targetRowH
            scrollList:SetRowHeight(targetRowH)
        end
    end
    if not isFullPanel and ReflowFilterBar then
        ReflowFilterBar()
    end

    local isEmbedded = embeddedState.active == true
    local singleEmbedded = IsSingleTabEmbedded()
    local isBlizz = (not isEmbedded) and Theme:IsBlizzard() and frame.blizzChrome ~= nil
    if frame.tabBar and frame.tabBar:IsShown() ~= (not singleEmbedded) then
        frame.tabBar:SetShown(not singleEmbedded)
    end
    local contentAnchorSig = (activeTab == "watchlist" and "W:" or (activeTab == "social" and "S2:" or (isFullPanel and "F:" or "L:")))
        .. (isEmbedded and "E:" or "S:") .. (singleEmbedded and "1:" or "0:") .. (isBlizz and "B" or "N")
    if frame._scContentAnchorSig ~= contentAnchorSig then
        frame._scContentAnchorSig = contentAnchorSig
        frame.content:ClearAllPoints()
        if activeTab == "watchlist" then
            frame.content:SetPoint("TOPLEFT", frame.watchBar, "BOTTOMLEFT", 0, -4)
        elseif activeTab == "social" and frame.socialChipsBar then
            frame.content:SetPoint("TOPLEFT", frame.socialChipsBar, "BOTTOMLEFT", 0, -4)
        elseif isFullPanel then
            if isEmbedded then
                if singleEmbedded then
                    frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -6)
                else
                    frame.content:SetPoint("TOPLEFT", frame.tabBar, "BOTTOMLEFT", 0, -6)
                end
            elseif isBlizz then
                frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -93)
            else
                frame.content:SetPoint("TOPLEFT", frame.tabBar, "BOTTOMLEFT", 0, -8)
            end
        else
            frame.content:SetPoint("TOPLEFT", frame.filterBar, "BOTTOMLEFT", 0, -4)
        end
        local rightInset = isEmbedded and (singleEmbedded and -6 or -8) or (isBlizz and -14 or -12)
        local bottomInset = isEmbedded and (singleEmbedded and 6 or 8) or (isBlizz and 18 or 14)
        frame.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", rightInset, bottomInset)
    end

    local panelCreatedNow = false
    if activeTab == "clan" and not clanPanel then
        clanPanel = CreateClanPanel(frame.content)
        panelCreatedNow = true
    elseif activeTab == "group" and not groupPanel and ns.SocialPanels and ns.SocialPanels.CreateGroupPanel then
        groupPanel = ns.SocialPanels:CreateGroupPanel(frame.content)
        if groupPanel then groupPanel:Hide() end
        panelCreatedNow = true
    elseif activeTab == "chat" and not chatPanel and ns.SocialPanels and ns.SocialPanels.CreateChatPanel then
        chatPanel = ns.SocialPanels:CreateChatPanel(frame.content)
        if chatPanel then chatPanel:Hide() end
        panelCreatedNow = true
    elseif activeTab == "alts" and not altsPanel and ns.SocialPanels and ns.SocialPanels.CreateAltsPanel then
        altsPanel = ns.SocialPanels:CreateAltsPanel(frame.content)
        if altsPanel then altsPanel:Hide() end
        panelCreatedNow = true
    end
    if activeTab == "alts" and altsPanel and pendingAltsNav and altsPanel.ApplyNavigation then
        altsPanel:ApplyNavigation(pendingAltsNav)
        pendingAltsNav = nil
    end

    local function SyncFramePanelAttachment(panel, tabKey)
        if not panel or IsSingleEmbedActive(tabKey) then
            return false
        end
        if panel:GetParent() ~= frame.content then
            panel:SetParent(frame.content)
            panel:ClearAllPoints()
            panel:SetAllPoints(frame.content)
            SyncSubtreeButtonLayers(panel, 12)
        end
        if tabKey == "clan" and activeTab == "clan" then
            panel._dirty = nil
        end
        panel:SetShown(activeTab == tabKey)
        return activeTab == tabKey
    end

    local showClan = SyncFramePanelAttachment(clanPanel, "clan")
    local showGroup = SyncFramePanelAttachment(groupPanel, "group")
    local showChat = SyncFramePanelAttachment(chatPanel, "chat")
    local showAlts = SyncFramePanelAttachment(altsPanel, "alts")

    local showPendingInvite = false
    if activeTab == "social" and frame.socialInviteBanner and ns.Social and ns.Social.GetPendingBNetInvites then
        local invList = ns.Social:GetPendingBNetInvites()
        if type(invList) == "table" and #invList > 0 then
            local firstInv = invList[1]
            showPendingInvite = true
            frame.socialInviteBanner._inviteID = firstInv.inviteID
            frame.socialInviteBanner._invList = invList
            local invName = tostring(firstInv.accountName or "Battle.net")
            if Compat and Compat.IsStreamerMode and Compat.IsStreamerMode() and Compat.MaskStreamerBNetName then
                invName = Compat.MaskStreamerBNetName(invName)
            end
            local extraTxt = #invList > 1 and (" (+" .. tostring(#invList - 1) .. ")") or ""
            local isNarrowBanner = ((frame and frame.GetWidth and frame:GetWidth()) or 760) < 480
            local invPrefix = isNarrowBanner and ("|cff70b5f9BNet " .. L["Invite"] .. ":|r ") or ("|cff70b5f9" .. L["Pending Battle.net Friend Invite"] .. ":|r ")
            frame.socialInviteBanner.text:SetText(invPrefix .. invName .. extraTxt)
        else
            frame.socialInviteBanner._invList = nil
        end
    end
    if frame.socialInviteBanner then
        frame.socialInviteBanner:SetShown(showPendingInvite)
    end
    local scrollBannerSig = (showPendingInvite and frame.socialInviteBanner) and "banner" or "full"
    if scrollList._scBannerAnchorSig ~= scrollBannerSig then
        scrollList._scBannerAnchorSig = scrollBannerSig
        scrollList.container:ClearAllPoints()
        if scrollBannerSig == "banner" then
            scrollList.container:SetPoint("TOPLEFT", frame.socialInviteBanner, "BOTTOMLEFT", 0, -6)
            scrollList.container:SetPoint("BOTTOMRIGHT", frame.content, "BOTTOMRIGHT", 0, 0)
        else
            scrollList.container:SetAllPoints(frame.content)
        end
    end
    scrollList.container:SetShown(not isFullPanel)

    if activeTab == "clan" then
        if showClan then
            UpdateClanPanel()
        end
    elseif activeTab == "group" and groupPanel then
        if showGroup then
            groupPanel:Refresh(resetScroll, isPassive == true)
        end
    elseif activeTab == "chat" and chatPanel then
        if showChat then
            if UI._pendingChatNav and chatPanel.ApplyNavigation then
                ApplyPendingChatNav()
            else
                chatPanel:Refresh(resetScroll)
            end
        end
    elseif activeTab == "alts" and altsPanel then
        if showAlts then
            altsPanel:Refresh(resetScroll)
        end
    else
        local qCur = (searchBox and searchBox.GetText and Compat.Trim(searchBox:GetText() or "")) or ""
        local emptyText
        if activeTab == "watchlist" then
            emptyText = (watchCount == 0)
                and L["Watchlist is empty. Type a player name above or click Battle.net to monitor login alerts."]
                or L["No entries match your filter."]
        elseif activeTab == "nearby" then
            emptyText = (qCur == "")
                and L["No friendly players spotted nearby yet. Target or walk near friendly players to list them."]
                or L["No entries match your filter."]
        elseif activeTab == "social" and socialFilter == "avoid" and qCur == "" then
            emptyText = L["No players on your Avoid List yet. Click '+' above to add someone, or use the quick action if a teammate leaves a dungeon or raid early."]
        elseif activeTab == "social" and (socialFilter ~= "all" or socialFolderFilter ~= "all" or (ns.db and ns.db.settings and ns.db.settings.socialShowOffline == false)) then
            emptyText = L["No characters match this filter. Try switching chips above or enabling Show Offline."]
        else
            emptyText = L["No entries match your filter."]
        end
        scrollList:SetData(BuildFilteredRows(), emptyText, resetScroll)
    end

    UpdateWhoButtons()
    if frame and frame:IsShown() then
        if embeddedState.active
            and not embeddedState._suppressingHost
            and embeddedState.host
            and IsSocialHostFrame(embeddedState.host)
            and (type(embeddedState.alphaHiddenSocialFrames) ~= "table" or next(embeddedState.alphaHiddenSocialFrames) == nil)
            and self.HideEmbeddedHostSubframes
        then
            self:HideEmbeddedHostSubframes(embeddedState.host)
        end
        local palKey = (Theme and Theme.GetPalette and Theme:GetPalette().key) or "dark"
        if panelCreatedNow
            or frame._scLastLayerTab ~= activeTab
            or frame._scLastLayerTheme ~= palKey
            or frame._scLastLayerEmbed ~= isEmbedded
        then
            frame._scLastLayerTab = activeTab
            frame._scLastLayerTheme = palKey
            frame._scLastLayerEmbed = isEmbedded
            UI:SyncFrameSectionLayers()
        end
    end
    if panelCreatedNow or frame._scLastDragEmbed ~= isEmbedded then
        frame._scLastDragEmbed = isEmbedded
        UI:EnsureMainFrameDraggable()
    end
    self._lastRefreshActiveTab = activeTab
end

function UI._MaybePromptThemePicker()
    if Theme and Theme.IsWelcomeSetupPending and Theme:IsWelcomeSetupPending() then
        return
    end
    if not ((ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("themeChosen")) or (ns.db and ns.db.settings and ns.db.settings.themeChosen == true)) then
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombat and Theme and Theme.ShowThemeWelcomePicker then
            Theme:ShowThemeWelcomePicker()
        end
    end
end

function UI._maybePromptTabTutorial(tabId)
    if not (tabId and Theme and Theme.PromptWindowTutorial) then
        return
    end
    if Theme.IsFirstLoadOnboardingActive and Theme:IsFirstLoadOnboardingActive() then
        return
    end
    if not ((ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("themeChosen")) or (ns.db and ns.db.settings and ns.db.settings.themeChosen == true)) then
        return
    end
    if (_G.SocialCentralWelcomeMenu and _G.SocialCentralWelcomeMenu:IsShown())
        or (_G.SocialCentralThemePicker and _G.SocialCentralThemePicker:IsShown())
    then
        return
    end
    local hBtn = frame and frame._scTabHelpBtns and frame._scTabHelpBtns[tabId]
    if not hBtn then
        if tabId == "group" and groupPanel then hBtn = groupPanel._scHelpBtn
        elseif tabId == "chat" and chatPanel then hBtn = chatPanel._scHelpBtn
        elseif tabId == "alts" and altsPanel then hBtn = altsPanel._scHelpBtn
        end
    end
    local hOpts = hBtn and hBtn._scHelpOpts
    if not (hOpts and type(hOpts.steps) == "table" and #hOpts.steps > 0) then
        return
    end
    local tabLabel = (tabButtons[tabId] and tabButtons[tabId].baseLabel) or (hBtn and hBtn._scHelpTitle) or tabId
    local function IsTabStillVisible()
        local cont = embedContainers and embedContainers[tabId]
        if cont and cont._active and cont:IsVisible() == true then
            return true
        end
        if activeTab ~= tabId then return false end
        return (frame and frame:IsVisible() == true) or false
    end
    Theme:PromptWindowTutorial({
        tutorialKey = "tabPrompt_" .. tostring(tabId),
        title = tabLabel,
        guideSpec = {
            key = "tab_" .. tostring(tabId),
            title = tabLabel,
            defaultTarget = hOpts.target,
            isAnchorVisible = IsTabStillVisible,
            steps = hOpts.steps,
            detailSteps = hOpts.detailSteps,
            moreInfoLabel = hOpts.moreInfoLabel,
            detailBackLabel = hOpts.detailBackLabel,
        },
        isWindowVisible = IsTabStillVisible,
    })
    if tabId == "clan" and clanPanel and UI.MaybeShowGuildSyncPrompt then
        UI:MaybeShowGuildSyncPrompt(clanPanel)
    end
end

local function IsSafeHostObj(obj, allowProtected)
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

local elevatedHostChrome = setmetatable({}, { __mode = "k" })

local function SetMinFrameLevel(obj, minLevel)
    if obj and IsSafeHostObj(obj) and obj.GetFrameLevel and obj.SetFrameLevel then
        local target = math.min(9600, minLevel or 1)
        elevatedHostChrome[obj] = true
        local cur = obj:GetFrameLevel() or 0
        if cur < target then
            pcall(obj.SetFrameLevel, obj, target)
        end
    end
end

local function ScanEmbeddedHostContentMax(hostFrame)
    local contentMax = (hostFrame.GetFrameLevel and hostFrame:GetFrameLevel()) or 1
    local hostName = hostFrame.GetName and hostFrame:GetName() or nil
    local skip = {
        [hostFrame.NineSlice or false] = true,
        [hostFrame.BorderFrame or false] = true,
        [hostFrame.PortraitContainer or false] = true,
        [hostFrame.PortraitOverlay or false] = true,
        [hostFrame.TitleContainer or false] = true,
        [hostFrame.CloseButton or false] = true,
        [hostFrame.MaximizeMinimizeFrame or false] = true,
        [hostFrame.ModeTabs or false] = true,
        [(hostName and _G[hostName .. "CloseButton"]) or false] = true,
        [(hostName and _G[hostName .. "PortraitFrame"]) or false] = true,
        [frame or false] = true,
        [_G.SocialCentralLFGSubPanel or false] = true,
        [_G.SocialCentralWorldMapBuffsPill or false] = true,
        [_G.SocialCentralLFGNativeBridgeBar or false] = true,
    }
    if ns.LFGFrameTab then
        for _, scTab in pairs({ ns.LFGFrameTab.sideTab, ns.LFGFrameTab.socialTab, ns.LFGFrameTab.guildTab, ns.LFGFrameTab.charTab, ns.LFGFrameTab.mapSideTab }) do
            if scTab then
                skip[scTab] = true
            end
        end
    end
    local hRight = hostFrame.GetRight and hostFrame:GetRight() or nil
    local hLeft = hostFrame.GetLeft and hostFrame:GetLeft() or nil
    local hTop = hostFrame.GetTop and hostFrame:GetTop() or nil
    local visited = {}
    local Scan
    local function ScanVararg(depth, ...)
        local n = select("#", ...)
        for i = 1, n do
            local child = select(i, ...)
            if child and not visited[child] then
                Scan(child, depth)
            end
        end
    end
    Scan = function(node, depth)
        if not node or depth <= 0 or visited[node] then
            return
        end
        visited[node] = true
        if node ~= hostFrame then
            if not IsSafeHostObj(node)
                or skip[node]
                or elevatedHostChrome[node]
                or IsAnyEmbedContainer(node)
                or (node.IsShown and not node:IsShown())
            then
                return
            end
            local cLeft = node.GetLeft and node:GetLeft()
            local cTop = node.GetTop and node:GetTop()
            local cW = (node.GetWidth and node:GetWidth()) or 0
            local cH = (node.GetHeight and node:GetHeight()) or 0
            local isSideTab = hRight and cLeft and cLeft >= (hRight - 38) and cW >= 20 and cW <= 84 and (cH == 0 or (cH >= 24 and cH <= 96))
            local isPortraitCorner = hLeft and hTop and cLeft and cTop and cLeft <= (hLeft + 34) and cTop >= (hTop - 34) and cW <= 115 and cH <= 115
            if isSideTab or isPortraitCorner then
                return
            end
            local lvl = (node.GetFrameLevel and node:GetFrameLevel()) or 0
            if lvl > contentMax then
                contentMax = lvl
            end
        end
        if depth > 1 and node.GetChildren then
            ScanVararg(depth - 1, node:GetChildren())
        end
    end
    Scan(hostFrame, (hostFrame == _G.WorldMapFrame) and 6 or 5)
    return contentMax
end

local function ElevateEmbeddedHostChrome(hostFrame, minControlLevel)
    if not hostFrame then return end
    local hostName = hostFrame.GetName and hostFrame:GetName() or nil
    SetMinFrameLevel(hostFrame.CloseButton or (hostName and _G[hostName .. "CloseButton"]), minControlLevel + 12)
    SetMinFrameLevel(hostFrame.MaximizeMinimizeFrame, minControlLevel + 10)
    SetMinFrameLevel(hostFrame.PortraitContainer, minControlLevel + 8)
    SetMinFrameLevel(hostFrame.PortraitOverlay, minControlLevel + 9)
    SetMinFrameLevel(hostName and _G[hostName .. "PortraitFrame"], minControlLevel + 8)
    SetMinFrameLevel(hostFrame.TitleContainer, minControlLevel + 5)
    SetMinFrameLevel(hostFrame.NineSlice, minControlLevel + 5)
    if hostFrame.BorderFrame then
        SetMinFrameLevel(hostFrame.BorderFrame, minControlLevel + 5)
        SetMinFrameLevel(hostFrame.BorderFrame.NineSlice, minControlLevel + 5)
        SetMinFrameLevel(hostFrame.BorderFrame.PortraitContainer, minControlLevel + 8)
        SetMinFrameLevel(hostFrame.BorderFrame.TitleContainer, minControlLevel + 6)
        SetMinFrameLevel(hostFrame.BorderFrame.CloseButton, minControlLevel + 14)
        SetMinFrameLevel(hostFrame.BorderFrame.MaximizeMinimizeFrame, minControlLevel + 12)
    end

    local scSideTabs = {}
    if ns.LFGFrameTab then
        for _, scTab in pairs({ ns.LFGFrameTab.sideTab, ns.LFGFrameTab.socialTab, ns.LFGFrameTab.guildTab, ns.LFGFrameTab.charTab, ns.LFGFrameTab.mapSideTab }) do
            if scTab then
                scSideTabs[scTab] = true
            end
        end
        if type(ns.LFGFrameTab._socialTabsByHost) == "table" then
            for _, scTab in pairs(ns.LFGFrameTab._socialTabsByHost) do
                scSideTabs[scTab] = true
            end
        end
        if type(ns.LFGFrameTab._guildTabsByHost) == "table" then
            for _, scTab in pairs(ns.LFGFrameTab._guildTabsByHost) do
                scSideTabs[scTab] = true
            end
        end
    end

    local hRight = hostFrame.GetRight and hostFrame:GetRight() or nil
    local hLeft = hostFrame.GetLeft and hostFrame:GetLeft() or nil
    local hTop = hostFrame.GetTop and hostFrame:GetTop() or nil
    if hostFrame.GetChildren then
        local function VisitSubTabs(okSC, ...)
            if not okSC then return end
            local n = select("#", ...)
            for i = 1, n do
                local subTab = select(i, ...)
                if IsSafeHostObj(subTab) and not scSideTabs[subTab] then
                    SetMinFrameLevel(subTab, minControlLevel + 9)
                end
            end
        end
        local function VisitHostChildren(okC, ...)
            if not okC then return end
            local n = select("#", ...)
            for i = 1, n do
                local child = select(i, ...)
                if IsSafeHostObj(child) and child ~= frame and not IsAnyEmbedContainer(child) and child ~= _G.SocialCentralLFGSubPanel and not scSideTabs[child] then
                    local cLeft = child.GetLeft and child:GetLeft()
                    local cTop = child.GetTop and child:GetTop()
                    local cW = (child.GetWidth and child:GetWidth()) or 0
                    local cH = (child.GetHeight and child:GetHeight()) or 0
                    local cName = child.GetName and child:GetName() or ""
                    if hRight and cLeft and cLeft >= (hRight - 38) and cW >= 20 and cW <= 84 then
                        SetMinFrameLevel(child, minControlLevel + 8)
                        if child.GetChildren then
                            VisitSubTabs(pcall(child.GetChildren, child))
                        end
                    elseif cName:find("Portrait") or (hLeft and hTop and cLeft and cTop and cLeft <= (hLeft + 34) and cTop >= (hTop - 34) and cW > 0 and cW <= 115 and cH > 0 and cH <= 115) then
                        SetMinFrameLevel(child, minControlLevel + 8)
                    end
                end
            end
        end
        VisitHostChildren(pcall(hostFrame.GetChildren, hostFrame))
    end
    if hostFrame.socialTabPool and hostFrame.socialTabPool.EnumerateActive then
        for tab in hostFrame.socialTabPool:EnumerateActive() do
            if IsSafeHostObj(tab) then
                SetMinFrameLevel(tab, minControlLevel + 8)
            end
        end
    end
    if hostFrame.ModeTabs and hostFrame.ModeTabs.Tabs then
        for _, tab in ipairs(hostFrame.ModeTabs.Tabs) do
            if IsSafeHostObj(tab) then
                SetMinFrameLevel(tab, minControlLevel + 8)
            end
        end
    end
    if ns.LFGFrameTab then
        for scTab in pairs(scSideTabs) do
            if scTab and scTab.GetParent and scTab:GetParent() == hostFrame then
                SetMinFrameLevel(scTab, minControlLevel + 35)
                if scTab.SetHitRectInsets then
                    scTab:SetHitRectInsets(0, 0, 0, 0)
                end
                if scTab.scUnreadBadge then
                    if scTab.scUnreadBadge.EnableMouse then
                        scTab.scUnreadBadge:EnableMouse(false)
                    end
                    if scTab.scUnreadBadge.SetFrameLevel then
                        scTab.scUnreadBadge:SetFrameLevel(math.min(9600, (scTab:GetFrameLevel() or (minControlLevel + 35)) + 6))
                    end
                end
            end
        end
    end
end

function UI:IsEmbeddedFor(hostFrame, tabId)
    if hostFrame then
        local tabKey = ResolveSinglePanelEmbedKey(hostFrame)
        if tabKey then
            local c = embedContainers[tabKey]
            if not (c and c:IsShown() and c._active and c._host == hostFrame) then
                return false
            end
            if tabId and tabId ~= tabKey then
                return false
            end
            return true
        end
    end
    if not hostFrame and tabId and IsSingleEmbedActive(tabId) then
        return true
    end
    if not (frame and frame:IsShown() and embeddedState.active) then
        return false
    end
    if hostFrame and embeddedState.host ~= hostFrame then
        return false
    end
    if tabId and activeTab ~= tabId then
        return false
    end
    return true
end

function UI:IsAltsVisible()
    local c = embedContainers and embedContainers.alts
    if c and c:IsShown() and c._active then
        return true
    end
    return frame ~= nil and frame:IsShown() and activeTab == "alts"
end

local hiddenCharSubframes = {}
local hiddenCharChildren = {}
local hiddenCommunitiesChildren = {}
local hiddenWorldMapSubframes = {}

local function IsHostChromeOrTabChild(hostFrame, child)
    if not child then return true end
    local hostName = hostFrame.GetName and hostFrame:GetName() or nil
    if child == frame
        or IsAnyEmbedContainer(child)
        or child == _G.SocialCentralLFGSubPanel
        or child == hostFrame.NineSlice
        or child == hostFrame.BorderFrame
        or child == hostFrame.PortraitContainer
        or child == hostFrame.PortraitOverlay
        or child == hostFrame.TitleContainer
        or child == hostFrame.TitleDragArea
        or child == hostFrame.TitleBg
        or child == hostFrame.TopTileStreaks
        or child == hostFrame.Bg
        or child == hostFrame.CloseButton
        or (hostName and child == _G[hostName .. "CloseButton"])
        or (hostName and child == _G[hostName .. "PortraitFrame"])
        or child == hostFrame.MaximizeMinimizeFrame
        or child == hostFrame.ChatTab
        or child == hostFrame.RosterTab
        or child == hostFrame.GuildBenefitsTab
        or child == hostFrame.GuildInfoTab
        or child == hostFrame.GuildPreferredPlaySettingsTab
        or child == hostFrame.PerkRewardsTab
        or child == hostFrame.ListingTab
        or child == hostFrame.BrowsingTab
        or child == hostFrame.WhoListingTab
    then
        return true
    end
    local cName = child.GetName and child:GetName() or ""
    if cName:find("Portrait")
        or cName:find("SocialCentral")
        or cName:find("SideTab")
        or cName:find("^CharacterFrameTab%d+$")
        or cName:find("Tab%d+$")
        or cName:find("CloseButton$")
        or cName:find("Close$")
        or cName:find("TitleBg$")
        or cName:find("TopTileStreaks$")
        or cName:find("Title")
        or cName:find("Drag")
        or cName:find("Header")
        or cName:find("Mover")
    then
        return true
    end
    local hTop = hostFrame.GetTop and hostFrame:GetTop() or nil
    local cTop = child.GetTop and child:GetTop()
    local cH = (child.GetHeight and child:GetHeight()) or 0
    if hTop and cTop and cTop >= (hTop - 26) and cH > 0 and cH <= 32 then
        return true
    end
    local hRight = hostFrame.GetRight and hostFrame:GetRight() or nil
    local cLeft = child.GetLeft and child:GetLeft()
    local cW = (child.GetWidth and child:GetWidth()) or 0
    if hRight and cLeft and cLeft >= (hRight - 38) and cW >= 20 and cW <= 84 and (cH == 0 or (cH >= 24 and cH <= 96)) then
        return true
    end
    return false
end

local function AppendUniqueItem(list, item)
    if not item then
        return
    end
    for i = 1, #list do
        if list[i] == item then
            return
        end
    end
    list[#list + 1] = item
end

local function SuppressedFrameIsMouseOver()
    return false
end

local function IsPaneSkipForMouseSuppress(root, topPane, hostFrame)
    if not root or root == topPane then
        return false
    end
    if hostFrame and IsHostChromeOrTabChild(hostFrame, root) then
        return true
    end
    if root == frame or IsAnyEmbedContainer(root) or root == _G.SocialCentralLFGSubPanel or root == _G.SocialCentralLFGNativeBridgeBar then
        return true
    end
    local rName = (root.GetName and root:GetName()) or ""
    if rName ~= "" and (rName:find("SocialCentral", 1, true) or rName:find("SideTab", 1, true) or rName:find("Close", 1, true)) then
        return true
    end
    if ns.LFGFrameTab then
        for _, scTab in pairs({ ns.LFGFrameTab.sideTab, ns.LFGFrameTab.socialTab, ns.LFGFrameTab.guildTab, ns.LFGFrameTab.charTab, ns.LFGFrameTab.mapSideTab }) do
            if root == scTab then
                return true
            end
        end
    end
    local parent = root.GetParent and root:GetParent()
    if hostFrame and (not parent or parent == hostFrame) then
        local hRight = hostFrame.GetRight and hostFrame:GetRight() or nil
        local cLeft = root.GetLeft and root:GetLeft()
        local cW = (root.GetWidth and root:GetWidth()) or 0
        local cH = (root.GetHeight and root:GetHeight()) or 0
        if hRight and cLeft and cLeft >= (hRight - 22) and cW >= 20 and cW <= 84 and (cH == 0 or (cH >= 24 and cH <= 96)) then
            return true
        end
    end
    return false
end

local function IsHostCurrentlyEmbedded(hostFrame)
    if not hostFrame then
        return false
    end
    if embeddedState.active and embeddedState.host == hostFrame and frame and frame.IsShown and frame:IsShown() then
        return true
    end
    if IsSocialHostFrame(hostFrame) and embeddedState.active and IsSocialHostFrame(embeddedState.host) and frame and frame.IsShown and frame:IsShown() then
        return true
    end
    for _, c in pairs(embedContainers) do
        if c and c._active and c._host == hostFrame and c.IsShown and c:IsShown() then
            return true
        end
    end
    if hostFrame == _G.LFGParentFrame and ns.LFGFrameTab and ns.LFGFrameTab.active and ns.LFGFrameTab.subPanel and ns.LFGFrameTab.subPanel.IsShown and ns.LFGFrameTab.subPanel:IsShown() then
        return true
    end
    return false
end

local function IsSuppressedHostFrameOrDescendant(owner)
    if not owner or owner == _G.UIParent or owner == _G.WorldFrame then
        return false, nil, nil
    end
    local savedCtrls = embeddedState.mouseDisabledHostCtrls
    local alphaSoc = embeddedState.alphaHiddenSocialFrames
    local alphaChar = embeddedState.alphaHiddenCharFrames

    local cur = owner
    local prev = owner
    for _ = 1, 20 do
        if not cur or cur == _G.UIParent or cur == _G.WorldFrame then
            break
        end
        if cur == frame
            or IsAnyEmbedContainer(cur)
            or cur == _G.SocialCentralLFGSubPanel
            or cur == _G.SocialCentralLFGNativeBridgeBar
            or cur == _G.SocialCentralWorldMapBuffsPill
            or cur == _G.SocialCentralWorldMapQuickBtn
        then
            return false, nil, nil
        end
        local curName = (cur.GetName and cur:GetName()) or ""
        if curName ~= "" and curName:find("SocialCentral", 1, true) then
            return false, nil, nil
        end
        if ns.LFGFrameTab then
            if cur == ns.LFGFrameTab.sideTab
                or cur == ns.LFGFrameTab.socialTab
                or cur == ns.LFGFrameTab.guildTab
                or cur == ns.LFGFrameTab.charTab
                or cur == ns.LFGFrameTab.mapSideTab
            then
                return false, nil, nil
            end
        end
        local ctrlMeta = savedCtrls and savedCtrls[cur]
        if type(ctrlMeta) == "table" then
            local recHost = ctrlMeta.host
            if not recHost or IsHostCurrentlyEmbedded(recHost) then
                return true, cur, recHost
            end
        end
        if alphaSoc and alphaSoc[cur] ~= nil then
            local socHost = (IsHostCurrentlyEmbedded(_G.SocialUIFrame) and _G.SocialUIFrame)
                or (IsHostCurrentlyEmbedded(_G.FriendsFrame) and _G.FriendsFrame)
                or nil
            if socHost then
                return true, cur, socHost
            end
        end
        if alphaChar and alphaChar[cur] ~= nil then
            local charHost = _G.CharacterFrame
            if IsHostCurrentlyEmbedded(charHost) then
                return true, cur, charHost
            end
        end
        if IsHostCurrentlyEmbedded(cur) then
            if prev == cur then
                return false, nil, nil
            end
            local isPreservedChrome = IsHostChromeOrTabChild(cur, prev)
            if not isPreservedChrome and IsSocialHostFrame(cur) and prev ~= cur then
                local hTop = cur.GetTop and cur:GetTop() or nil
                local pBottom = prev.GetBottom and prev:GetBottom() or nil
                if hTop and pBottom and pBottom >= (hTop - 64) then
                    isPreservedChrome = true
                end
            end
            if not isPreservedChrome then
                return true, (prev ~= cur and prev) or owner, cur
            end
            return false, nil, nil
        end
        prev = cur
        cur = cur.GetParent and cur:GetParent() or nil
    end
    return false, nil, nil
end

local function HideNativeHostTooltips()
    if _G.FriendsTooltip and _G.FriendsTooltip.IsShown and _G.FriendsTooltip:IsShown() and _G.FriendsTooltip.Hide then
        pcall(_G.FriendsTooltip.Hide, _G.FriendsTooltip)
    end
    if _G.GameTooltip and _G.GameTooltip.IsShown and _G.GameTooltip:IsShown() then
        local owner = _G.GameTooltip.GetOwner and _G.GameTooltip:GetOwner() or nil
        if owner and IsSuppressedHostFrameOrDescendant(owner) then
            pcall(_G.GameTooltip.Hide, _G.GameTooltip)
        end
    end
end

local function SuppressSubtreeChildrenVararg(visitFn, hostFrame, nextDepth, topPane, visited, ...)
    local n = select("#", ...)
    for i = 1, n do
        local child = select(i, ...)
        if child and not visited[child] then
            visitFn(child, hostFrame, nextDepth, topPane, visited)
        end
    end
end

local function SuppressHostSubtreeMouse(root, hostFrame, depth, topPane, visited)
    topPane = topPane or root
    visited = visited or {}
    if not root or (depth or 0) <= 0 or visited[root] or not IsSafeHostObj(root, true) then
        return
    end
    visited[root] = true
    if root ~= hostFrame and IsPaneSkipForMouseSuppress(root, topPane, hostFrame) then
        return
    end
    embeddedState.mouseDisabledHostCtrls = embeddedState.mouseDisabledHostCtrls or {}
    local saved = embeddedState.mouseDisabledHostCtrls
    local canMutateProtectedState = IsSafeHostObj(root) and not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")))
    if root ~= hostFrame then
        if saved[root] == nil then
            local mOn = (root.IsMouseEnabled and root:IsMouseEnabled()) == true
            local wOn = (root.IsMouseWheelEnabled and root:IsMouseWheelEnabled()) == true
            local rawMo = (type(root) == "table") and rawget(root, "IsMouseOver") or nil
            saved[root] = { m = mOn, w = wOn, mo = rawMo or false, host = hostFrame }
        elseif type(saved[root]) == "table" and not saved[root].host and hostFrame then
            saved[root].host = hostFrame
        end
        if canMutateProtectedState then
            if root.IsMouseEnabled and root:IsMouseEnabled() and root.EnableMouse then
                pcall(root.EnableMouse, root, false)
            end
            if root.IsMouseWheelEnabled and root:IsMouseWheelEnabled() and root.EnableMouseWheel then
                pcall(root.EnableMouseWheel, root, false)
            end
            if type(root.UnlockHighlight) == "function" then
                pcall(root.UnlockHighlight, root)
            end
        end
        if type(root) == "table" and rawget(root, "IsMouseOver") ~= SuppressedFrameIsMouseOver then
            pcall(rawset, root, "IsMouseOver", SuppressedFrameIsMouseOver)
        end
        if _G.GameTooltip and _G.GameTooltip.IsShown and _G.GameTooltip:IsShown() and _G.GameTooltip.IsOwned and _G.GameTooltip:IsOwned(root) then
            pcall(_G.GameTooltip.Hide, _G.GameTooltip)
        end
    end
    if (depth or 0) > 1 then
        local nextDepth = (depth or 1) - 1
        if root.GetChildren then
            SuppressSubtreeChildrenVararg(SuppressHostSubtreeMouse, hostFrame, nextDepth, topPane, visited, root:GetChildren())
        end
        if type(root) == "table" then
            local st = root.ScrollTarget
            if st and st ~= root and not visited[st] then
                SuppressHostSubtreeMouse(st, hostFrame, nextDepth, topPane, visited)
            end
            local sb = root.ScrollBox
            if sb and sb ~= root and not visited[sb] then
                SuppressHostSubtreeMouse(sb, hostFrame, nextDepth, topPane, visited)
            end
        end
    end
end

local function InstallEmbeddedTooltipGuard()
    local function SuppressOwnerAncestryAndSubtree(owner, rootPane, recHost)
        local targetHost = recHost or embeddedState.host
        local visited = {}
        local node = owner
        for _ = 1, 12 do
            if not node or node == _G.UIParent or node == _G.WorldFrame or node == targetHost then
                break
            end
            SuppressHostSubtreeMouse(node, targetHost, 3, rootPane or node, visited)
            if node == rootPane then
                break
            end
            node = node.GetParent and node:GetParent() or nil
        end
        if rootPane and rootPane ~= owner and not visited[rootPane] then
            SuppressHostSubtreeMouse(rootPane, targetHost, 6, rootPane, visited)
        end
    end

    local function HasAnyActiveEmbeddedHost()
        if embeddedState.active then
            return true
        end
        for _, c in pairs(embedContainers) do
            if c and c._active and c.IsShown and c:IsShown() then
                return true
            end
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.active then
            return true
        end
        return false
    end

    local function HandleSuppressedTooltip(tip, owner, allowRecentBlocked)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return false
        end
        local mapSup = UI._mapCoex and UI._mapCoex.suppressed
        local hasMapSup = (type(mapSup) == "table" and next(mapSup) ~= nil) == true
        local hasMinimapSup = (ns.Minimap and ns.Minimap._hasSuppressedOfficialSurfaces == true) == true
        local toastOrig = ns.Social and ns.Social._blizzardToastMouseOrig
        local hasToastSup = (type(toastOrig) == "table" and next(toastOrig) ~= nil) == true
        if not tip or (not HasAnyActiveEmbeddedHost() and not hasMapSup and not hasMinimapSup and not hasToastSup) then
            return false
        end
        local blocked, rootPane, recHost = IsSuppressedHostFrameOrDescendant(owner)
        if not blocked and (hasMapSup or hasMinimapSup or hasToastSup) and UI._ShouldBlockFriendsTooltipNode then
            local blkOther, rootOther = UI:_ShouldBlockFriendsTooltipNode(owner)
            if blkOther then
                blocked = true
                rootPane = rootOther or owner
            end
        end
        if not blocked and allowRecentBlocked and (not owner) and tip._scBlockedOwner ~= nil then
            local nowT = (GetTime and GetTime()) or 0
            if (nowT - (tip._scBlockedOwnerAt or 0)) <= 0.15 then
                blocked, rootPane, recHost = IsSuppressedHostFrameOrDescendant(tip._scBlockedOwner)
                if not blocked and (hasMapSup or hasMinimapSup or hasToastSup) and UI._ShouldBlockFriendsTooltipNode then
                    local blkRecent, rootRecent = UI:_ShouldBlockFriendsTooltipNode(tip._scBlockedOwner)
                    if blkRecent then
                        blocked = true
                        rootPane = rootRecent or tip._scBlockedOwner
                    end
                end
                if blocked then
                    owner = tip._scBlockedOwner
                end
            else
                tip._scBlockedOwner = nil
                tip._scBlockedOwnerAt = nil
            end
        end
        if blocked then
            tip._scBlockedOwner = owner or rootPane or recHost
            tip._scBlockedOwnerAt = (GetTime and GetTime()) or 0
            if recHost or embeddedState.active then
                if owner then
                    SuppressOwnerAncestryAndSubtree(owner, rootPane, recHost)
                elseif rootPane then
                    SuppressHostSubtreeMouse(rootPane, recHost or embeddedState.host, 10, rootPane)
                end
            else
                local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                if not inCombatNow and owner and IsSafeHostObj(owner, false) and owner ~= _G.UIParent and owner ~= _G.WorldFrame then
                    local oName = (owner.GetName and owner:GetName()) or ""
                    if not (oName ~= "" and oName:find("SocialCentral", 1, true)) then
                        if owner.IsMouseEnabled and owner:IsMouseEnabled() and owner.EnableMouse then
                            pcall(owner.EnableMouse, owner, false)
                        end
                        if owner.IsMouseWheelEnabled and owner:IsMouseWheelEnabled() and owner.EnableMouseWheel then
                            pcall(owner.EnableMouseWheel, owner, false)
                        end
                    end
                end
            end
            if tip.ClearLines then
                pcall(tip.ClearLines, tip)
            end
            if tip.Hide then
                pcall(tip.Hide, tip)
            end
            return true
        end
        return false
    end

    if not embeddedState._tooltipGuardHooked and hooksecurefunc and _G.GameTooltip then
        embeddedState._tooltipGuardHooked = true
        if type(_G.GameTooltip.SetOwner) == "function" then
            hooksecurefunc(_G.GameTooltip, "SetOwner", function(tip, owner)
                if not tip then return end
                if not HandleSuppressedTooltip(tip, owner, false) then
                    tip._scBlockedOwner = nil
                    tip._scBlockedOwnerAt = nil
                end
            end)
        end
        if type(_G.GameTooltip.Show) == "function" then
            hooksecurefunc(_G.GameTooltip, "Show", function(tip)
                local owner = tip and tip.GetOwner and tip:GetOwner() or nil
                HandleSuppressedTooltip(tip, owner, true)
            end)
        end
        if _G.GameTooltip.HookScript then
            _G.GameTooltip:HookScript("OnShow", function(tip)
                local owner = tip and tip.GetOwner and tip:GetOwner() or nil
                HandleSuppressedTooltip(tip, owner, true)
            end)
        end
    end
    if UI and UI.EnsureFriendsTooltipGuard then
        UI:EnsureFriendsTooltipGuard()
    elseif _G.FriendsTooltip and _G.FriendsTooltip.HookScript and not _G.FriendsTooltip._scGuardHooked then
        _G.FriendsTooltip._scGuardHooked = true
        _G.FriendsTooltip:HookScript("OnShow", function(selfTip)
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            if embeddedState.active and IsSocialHostFrame(embeddedState.host) then
                pcall(selfTip.Hide, selfTip)
            end
        end)
    end
end

local function RestoreSuppressedHostMouse(hostFrame)
    if type(embeddedState.mouseDisabledHostCtrls) ~= "table" then
        return
    end
    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    for ctrl, prev in pairs(embeddedState.mouseDisabledHostCtrls) do
        local matchesHost = (not hostFrame) or (not prev.host) or (prev.host == hostFrame) or (IsSocialHostFrame(hostFrame) and IsSocialHostFrame(prev.host))
        if type(prev) == "table" and matchesHost then
            if ctrl and IsSafeHostObj(ctrl, true) then
                if type(ctrl) == "table" and rawget(ctrl, "IsMouseOver") == SuppressedFrameIsMouseOver then
                    pcall(rawset, ctrl, "IsMouseOver", (prev.mo and prev.mo ~= SuppressedFrameIsMouseOver) and prev.mo or nil)
                end
                if not inCombatNow and IsSafeHostObj(ctrl) then
                    if prev.m and ctrl.EnableMouse then
                        pcall(ctrl.EnableMouse, ctrl, true)
                    end
                    if prev.w and ctrl.EnableMouseWheel then
                        pcall(ctrl.EnableMouseWheel, ctrl, true)
                    end
                end
            end
            embeddedState.mouseDisabledHostCtrls[ctrl] = nil
        end
    end
end

local function SuppressSocialHostPanes(hostFrame)
    if not IsSocialHostFrame(hostFrame) then
        return false
    end
    -- Keep Forever SocialUIFrame / FriendsFrame panes shown at alpha 0 (Rule #17: preserves 2nd-press 'O' toggle) while disabling mouse & IsMouseOver so native rows and third-party overlays (e.g. OldFriendsList) never bleed through.
    embeddedState.alphaHiddenSocialFrames = embeddedState.alphaHiddenSocialFrames or {}
    local alphaSoc = embeddedState.alphaHiddenSocialFrames
    local socialPaneCandidates = {}
    local function AddSocialCandidate(cand)
        if cand and IsSafeHostObj(cand, true) then
            AppendUniqueItem(socialPaneCandidates, cand)
        end
    end
    AddSocialCandidate(_G.FriendsListFrame)
    AddSocialCandidate(_G.IgnoreListFrame)
    AddSocialCandidate(_G.WhoFrame)
    AddSocialCandidate(_G.QuickJoinFrame)
    AddSocialCandidate(_G.RaidFrame)
    AddSocialCandidate(_G.RecruitAFriendFrame)
    AddSocialCandidate(_G.FriendsTabHeader)
    AddSocialCandidate(_G.FriendsFrameInset)
    for _, socRoot in pairs({ hostFrame, _G.SocialUIFrame, _G.FriendsFrame }) do
        if socRoot and IsSafeHostObj(socRoot, true) then
            AddSocialCandidate(socRoot.FriendsListFrame)
            AddSocialCandidate(socRoot.FriendsList)
            AddSocialCandidate(socRoot.IgnoreListFrame)
            AddSocialCandidate(socRoot.IgnoreList)
            AddSocialCandidate(socRoot.WhoFrame)
            AddSocialCandidate(socRoot.WhoList)
            AddSocialCandidate(socRoot.GuildList)
            AddSocialCandidate(socRoot.QuickJoinFrame)
            AddSocialCandidate(socRoot.QuickJoin)
            AddSocialCandidate(socRoot.RaidFrame)
            AddSocialCandidate(socRoot.RaidList)
            AddSocialCandidate(socRoot.RecruitAFriend)
            AddSocialCandidate(socRoot.FriendsTabHeader)
            AddSocialCandidate(socRoot.Inset)
            if socRoot.GetChildren then
                local hTop = socRoot.GetTop and socRoot:GetTop() or nil
                local function CollectSocialChildrenVararg(...)
                    local n = select("#", ...)
                    for ci = 1, n do
                        local ch = select(ci, ...)
                        if IsSafeHostObj(ch, true) and not IsHostChromeOrTabChild(socRoot, ch) then
                            local cBottom = ch.GetBottom and ch:GetBottom() or nil
                            if not (hTop and cBottom and cBottom >= (hTop - 64)) then
                                AddSocialCandidate(ch)
                            end
                        end
                    end
                end
                CollectSocialChildrenVararg(socRoot:GetChildren())
            end
        end
    end
    AddSocialCandidate(hostFrame.FriendsList)
    local visited = {}
    for i = 1, #socialPaneCandidates do
        local sub = socialPaneCandidates[i]
        if sub and not visited[sub] and IsSafeHostObj(sub, true) and not IsHostChromeOrTabChild(hostFrame, sub) then
            if alphaSoc[sub] == nil then
                alphaSoc[sub] = (sub.GetAlpha and sub:GetAlpha()) or 1
            end
            if sub.SetAlpha and (sub:GetAlpha() or 1) > 0 then
                pcall(sub.SetAlpha, sub, 0)
            end
            SuppressHostSubtreeMouse(sub, hostFrame, 12, sub, visited)
        end
    end
    return true
end

local function HideCharacterHostSubframes(hostFrame, _)
    if not hostFrame then return end
    HideNativeHostTooltips()
    InstallEmbeddedTooltipGuard()
    if SuppressSocialHostPanes(hostFrame) then
        return
    end
    local visited = {}
    if hostFrame == _G.CharacterFrame then
        embeddedState.alphaHiddenCharFrames = embeddedState.alphaHiddenCharFrames or {}
        embeddedState.hiddenCharModels = embeddedState.hiddenCharModels or {}
        local alphaHidden = embeddedState.alphaHiddenCharFrames
        local hiddenModels = embeddedState.hiddenCharModels
        local function HideModelIfShown(modelObj)
            if modelObj and IsSafeHostObj(modelObj) and modelObj.IsShown and modelObj:IsShown() and modelObj.Hide then
                AppendUniqueItem(hiddenModels, modelObj)
                pcall(modelObj.Hide, modelObj)
            end
        end
        local exclusiveCharMap = {
            PaperDollFrame = true,
            ReputationFrame = true,
            TokenFrame = true,
            PetPaperDollFrame = true,
            SkillFrame = true,
            SkillsFrame = true,
            PVPFrame = true,
            HonorFrame = true,
            StatisticsFrame = true,
            CharacterStatisticsFrame = true,
        }
        -- Keep CharacterFrame subframes shown at alpha 0 so ToggleCharacter("PaperDollFrame") closes on 2nd press of 'C'.
        for name in pairs(exclusiveCharMap) do
            local sub = _G[name]
            if sub and IsSafeHostObj(sub, true) and sub.IsShown and sub:IsShown() then
                if alphaHidden[sub] == nil then
                    alphaHidden[sub] = (sub.GetAlpha and sub:GetAlpha()) or 1
                end
                if sub.SetAlpha then
                    pcall(sub.SetAlpha, sub, 0)
                end
                SuppressHostSubtreeMouse(sub, hostFrame, 12, sub, visited)
                if name == "PaperDollFrame" then
                    HideModelIfShown(_G.CharacterModelFrame)
                    HideModelIfShown(_G.CharacterModelScene)
                end
                HideModelIfShown(sub.ModelScene)
                HideModelIfShown(sub.CharacterModelFrame)
                if sub.GetChildren then
                    local function HideSubModelChildrenVararg(...)
                        local n = select("#", ...)
                        for ci = 1, n do
                            local ch = select(ci, ...)
                            if ch and IsSafeHostObj(ch) and ch.GetObjectType then
                                local ot = ch:GetObjectType()
                                if ot == "PlayerModel" or ot == "DressUpModel" or ot == "Model" or ot == "ModelScene" or ot == "CinematicModel" then
                                    HideModelIfShown(ch)
                                end
                            end
                        end
                    end
                    HideSubModelChildrenVararg(sub:GetChildren())
                end
            end
        end
        for _, name in ipairs({
            "PaperDollSidebarTabs",
            "CharacterFrameInset",
            "CharacterFrameInsetRight",
        }) do
            local sub = _G[name]
            if sub and IsSafeHostObj(sub) then
                SuppressHostSubtreeMouse(sub, hostFrame, 6, sub, visited)
                if sub.IsShown and sub:IsShown() and sub.Hide then
                    hiddenCharSubframes[name] = true
                    pcall(sub.Hide, sub)
                end
            end
        end
        if hostFrame.GetChildren then
            local function SuppressCharHostChildrenVararg(...)
                local n = select("#", ...)
                for ci = 1, n do
                    local child = select(ci, ...)
                    if IsSafeHostObj(child) then
                        local cName = child.GetName and child:GetName() or ""
                        if not IsHostChromeOrTabChild(hostFrame, child)
                            and alphaHidden[child] == nil
                            and not exclusiveCharMap[cName]
                        then
                            SuppressHostSubtreeMouse(child, hostFrame, 8, child, visited)
                            if child.IsShown and child:IsShown() and child.Hide then
                                AppendUniqueItem(hiddenCharChildren, child)
                                pcall(child.Hide, child)
                            end
                        end
                    end
                end
            end
            SuppressCharHostChildrenVararg(hostFrame:GetChildren())
        end
    elseif UI._IsGuildHostFrame(hostFrame) then
        if hostFrame.GetChildren then
            local function SuppressCommHostChildrenVararg(...)
                local n = select("#", ...)
                for ci = 1, n do
                    local child = select(ci, ...)
                    if IsSafeHostObj(child) and not IsHostChromeOrTabChild(hostFrame, child) then
                        SuppressHostSubtreeMouse(child, hostFrame, 8, child, visited)
                        if child.IsShown and child:IsShown() and child.Hide then
                            AppendUniqueItem(hiddenCommunitiesChildren, child)
                            pcall(child.Hide, child)
                        end
                    end
                end
            end
            SuppressCommHostChildrenVararg(hostFrame:GetChildren())
        end
    elseif hostFrame == _G.WorldMapFrame then
        for _, sub in pairs({ hostFrame.ScrollContainer, hostFrame.NavBar, _G.QuestMapFrame }) do
            if IsSafeHostObj(sub) then
                SuppressHostSubtreeMouse(sub, hostFrame, 12, sub, visited)
                if sub.IsShown and sub:IsShown() and sub.Hide then
                    AppendUniqueItem(hiddenWorldMapSubframes, sub)
                    pcall(sub.Hide, sub)
                end
            end
        end
    elseif hostFrame == _G.LFGParentFrame then
        for _, sub in pairs({ _G.LFGListingFrame, _G.LFGBrowseFrame, _G.LFGWhoListFrame }) do
            if sub and IsSafeHostObj(sub) then
                SuppressHostSubtreeMouse(sub, hostFrame, 12, sub, visited)
                if sub.IsShown and sub:IsShown() and sub.Hide then
                    pcall(sub.Hide, sub)
                end
            end
        end
    end
end

function UI:HideEmbeddedHostSubframes(hostFrame)
    HideCharacterHostSubframes(hostFrame, true)
end

function UI:ReleaseAlphaHiddenCharacterSubframesForTabClick()
    if type(embeddedState.alphaHiddenCharFrames) == "table" then
        for sub, origAlpha in pairs(embeddedState.alphaHiddenCharFrames) do
            if sub and IsSafeHostObj(sub, true) and sub.SetAlpha then
                pcall(sub.SetAlpha, sub, origAlpha or 1)
            end
        end
        wipe(embeddedState.alphaHiddenCharFrames)
    end
    RestoreSuppressedHostMouse(_G.CharacterFrame)
    if type(embeddedState.hiddenCharModels) == "table" then
        for i = #embeddedState.hiddenCharModels, 1, -1 do
            local m = embeddedState.hiddenCharModels[i]
            if m and IsSafeHostObj(m) and m.Show then
                pcall(m.Show, m)
            end
            embeddedState.hiddenCharModels[i] = nil
        end
    end
end

function UI:RestoreEmbeddedHostUI(hostFrame)
    if not hostFrame then return end
    HideNativeHostTooltips()
    RestoreSuppressedHostMouse(hostFrame)
    if IsSocialHostFrame(hostFrame) then
        if type(embeddedState.alphaHiddenSocialFrames) == "table" then
            for sub, origAlpha in pairs(embeddedState.alphaHiddenSocialFrames) do
                if sub and IsSafeHostObj(sub, true) and sub.SetAlpha then
                    pcall(sub.SetAlpha, sub, origAlpha or 1)
                end
            end
            wipe(embeddedState.alphaHiddenSocialFrames)
        end
    elseif hostFrame == _G.CharacterFrame then
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or false
        local hadHiddenAny = (type(embeddedState.alphaHiddenCharFrames) == "table" and next(embeddedState.alphaHiddenCharFrames) ~= nil)
            or (type(embeddedState.hiddenCharModels) == "table" and #embeddedState.hiddenCharModels > 0)
            or (next(hiddenCharSubframes) ~= nil)
            or (#hiddenCharChildren > 0)
        if type(embeddedState.alphaHiddenCharFrames) == "table" then
            for sub, origAlpha in pairs(embeddedState.alphaHiddenCharFrames) do
                if sub and IsSafeHostObj(sub, true) and sub.SetAlpha then
                    pcall(sub.SetAlpha, sub, origAlpha or 1)
                end
            end
            wipe(embeddedState.alphaHiddenCharFrames)
        end
        if not inCombatNow and type(embeddedState.hiddenCharModels) == "table" then
            for i = #embeddedState.hiddenCharModels, 1, -1 do
                local m = embeddedState.hiddenCharModels[i]
                if m and IsSafeHostObj(m, true) and m.Show then
                    pcall(m.Show, m)
                end
                embeddedState.hiddenCharModels[i] = nil
            end
        end
        if inCombatNow or not hadHiddenAny then
            return
        end
        local exclusiveCharNames = {
            PaperDollFrame = true,
            ReputationFrame = true,
            TokenFrame = true,
            PetPaperDollFrame = true,
            SkillFrame = true,
            SkillsFrame = true,
            PVPFrame = true,
            HonorFrame = true,
            StatisticsFrame = true,
            CharacterStatisticsFrame = true,
        }
        local otherNativeOpen = false
        for _, checkName in ipairs({ "ReputationFrame", "TokenFrame", "PetPaperDollFrame", "SkillFrame", "SkillsFrame", "PVPFrame", "HonorFrame", "StatisticsFrame", "CharacterStatisticsFrame" }) do
            local f = _G[checkName]
            if f and f.IsShown and f:IsShown() and not hiddenCharSubframes[checkName] then
                otherNativeOpen = true
                break
            end
        end
        if not otherNativeOpen then
            -- Ensure PaperDollFrame and its inset panes always restore cleanly after closing via [X].
            for _, coreName in ipairs({ "PaperDollFrame", "CharacterFrameInset", "CharacterFrameInsetRight", "PaperDollSidebarTabs" }) do
                local sub = _G[coreName]
                if sub and IsSafeHostObj(sub) and sub.Show and (hiddenCharSubframes[coreName] or (coreName ~= "PaperDollSidebarTabs" and sub.IsShown and not sub:IsShown())) then
                    pcall(sub.Show, sub)
                end
            end
        end
        for name in pairs(hiddenCharSubframes) do
            if (not otherNativeOpen) or (not exclusiveCharNames[name]) then
                local sub = _G[name]
                if sub and IsSafeHostObj(sub) and sub.Show then
                    pcall(sub.Show, sub)
                end
            end
        end
        for _, child in ipairs(hiddenCharChildren) do
            if child and IsSafeHostObj(child) and child.Show then
                local cName = child.GetName and child:GetName() or ""
                if (not otherNativeOpen) or (not exclusiveCharNames[cName]) then
                    pcall(child.Show, child)
                end
            end
        end
        for k in pairs(hiddenCharSubframes) do
            hiddenCharSubframes[k] = nil
        end
        for i = #hiddenCharChildren, 1, -1 do
            hiddenCharChildren[i] = nil
        end
    elseif UI._IsGuildHostFrame(hostFrame) then
        local exclusivePanes = {
            hostFrame.Chat,
            hostFrame.MemberList,
            hostFrame.GuildBenefitsFrame,
            hostFrame.GuildDetailsFrame,
            hostFrame.GuildInfoFrame,
            hostFrame.GuildPreferredPlaySettings,
            hostFrame.PreferredPlaySettings,
            hostFrame.PreferredPlaySettingsFrame,
            hostFrame.ClubFinderGuildAndCommunityFrame,
        }
        local exclusiveSet = {}
        local anyNativeShown = false
        for _, sub in pairs(exclusivePanes) do
            if sub then
                exclusiveSet[sub] = true
                if sub.IsShown and sub:IsShown() then
                    anyNativeShown = true
                end
            end
        end
        if anyNativeShown then
            if hostFrame.CommunitiesList and IsSafeHostObj(hostFrame.CommunitiesList) and hostFrame.CommunitiesList.Show then
                pcall(hostFrame.CommunitiesList.Show, hostFrame.CommunitiesList)
            end
            for _, sub in ipairs(hiddenCommunitiesChildren) do
                if sub and not exclusiveSet[sub] and IsSafeHostObj(sub) and sub.Show then
                    pcall(sub.Show, sub)
                end
            end
        else
            for _, sub in ipairs(hiddenCommunitiesChildren) do
                if sub and IsSafeHostObj(sub) and sub.Show then
                    pcall(sub.Show, sub)
                end
            end
        end
        for i = #hiddenCommunitiesChildren, 1, -1 do
            hiddenCommunitiesChildren[i] = nil
        end
        local restoredAnyExclusive = false
        for _, sub in pairs(exclusivePanes) do
            if sub and sub.IsShown and sub:IsShown() then
                restoredAnyExclusive = true
                break
            end
        end
        if not restoredAnyExclusive then
            if hostFrame.CommunitiesList and IsSafeHostObj(hostFrame.CommunitiesList) and hostFrame.CommunitiesList.Show then
                pcall(hostFrame.CommunitiesList.Show, hostFrame.CommunitiesList)
            end
            for _, fallbackSub in pairs({ hostFrame.Chat, hostFrame.MemberList }) do
                if fallbackSub and IsSafeHostObj(fallbackSub) and fallbackSub.Show then
                    pcall(fallbackSub.Show, fallbackSub)
                end
            end
        end
    elseif hostFrame == _G.WorldMapFrame then
        for _, sub in ipairs(hiddenWorldMapSubframes) do
            if sub and IsSafeHostObj(sub) and sub.Show then
                pcall(sub.Show, sub)
            end
        end
        for i = #hiddenWorldMapSubframes, 1, -1 do
            hiddenWorldMapSubframes[i] = nil
        end
        for _, sub in pairs({ hostFrame.ScrollContainer, hostFrame.NavBar }) do
            if sub and IsSafeHostObj(sub) and sub.Show and sub.IsShown and not sub:IsShown() then
                pcall(sub.Show, sub)
            end
        end
    elseif hostFrame == _G.LFGParentFrame then
        if not (ns.LFGFrameTab and ns.LFGFrameTab.active) then
            local selectedTab = hostFrame.selectedTab or 1
            local subs = { _G.LFGListingFrame, _G.LFGBrowseFrame, _G.LFGWhoListFrame }
            local shownOne = false
            for i = 1, 3 do
                local sub = subs[i]
                if sub and IsSafeHostObj(sub) and sub.SetShown then
                    local shouldShow = (i == selectedTab)
                    pcall(sub.SetShown, sub, shouldShow)
                    if shouldShow then
                        shownOne = true
                    end
                end
            end
            if not shownOne and _G.LFGListingFrame and IsSafeHostObj(_G.LFGListingFrame) and _G.LFGListingFrame.Show then
                pcall(_G.LFGListingFrame.Show, _G.LFGListingFrame)
            end
            if hostFrame.UpdateTabs then
                pcall(hostFrame.UpdateTabs, hostFrame)
            end
        end
    end
end

local function CloseSingleContainer(container, hostFrame)
    if not container then return end
    local tabKey = container._tabKey
    local spec = tabKey and EMBED_HOST_SPECS[tabKey]
    local matches = (not hostFrame) or (container._host == hostFrame) or (container:GetParent() == hostFrame)
    if container._active and matches then
        local activeHost = container._host
        container._embedSeq = (container._embedSeq or 0) + 1
        container._active = false
        container._combatOverlay = nil
        container._host = nil
        UI:_StopCombatOverlayTracker(container)
        if container:IsShown() then
            container:Hide()
        end
        local panel = spec and spec.getPanel and spec.getPanel()
        if panel and frame and frame.content then
            panel:SetParent(frame.content)
            panel:ClearAllPoints()
            panel:SetAllPoints(frame.content)
            panel:SetShown(frame:IsShown() and activeTab == tabKey)
            if frame:IsShown() and activeTab == tabKey then
                SyncSubtreeButtonLayers(panel, 12)
            end
        end
        UI:RestoreEmbeddedHostUI(activeHost or hostFrame)
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombatNow and container:GetParent() ~= UIParent then
            container:SetParent(UIParent)
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
    elseif matches and (container:IsShown() or (hostFrame and hostFrame ~= UIParent and container:GetParent() == hostFrame)) then
        container._embedSeq = (container._embedSeq or 0) + 1
        container._active = false
        container._combatOverlay = nil
        container._host = nil
        UI:_StopCombatOverlayTracker(container)
        if container:IsShown() then
            container:Hide()
        end
        local panel = spec and spec.getPanel and spec.getPanel()
        if panel and frame and frame.content then
            panel:SetParent(frame.content)
            panel:ClearAllPoints()
            panel:SetAllPoints(frame.content)
            panel:SetShown(frame:IsShown() and activeTab == tabKey)
            if frame:IsShown() and activeTab == tabKey then
                SyncSubtreeButtonLayers(panel, 12)
            end
        end
        if hostFrame then
            UI:RestoreEmbeddedHostUI(hostFrame)
        end
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombatNow and container:GetParent() ~= UIParent then
            container:SetParent(UIParent)
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
        if ns.RequestIdleGcStep then
            ns:RequestIdleGcStep(120, 0.8)
        end
    end
end

function UI:_ResolveCombatOverlayStrata(hStrata)
    if not hStrata or hStrata == "BACKGROUND" or hStrata == "LOW" or hStrata == "MEDIUM" then
        return "HIGH"
    end
    return hStrata
end

function UI:_CanCombatOverlayHost(hostFrame)
    if not hostFrame or not IsSafeHostObj(hostFrame, true) then
        return false
    end
    if not (hostFrame.IsShown and hostFrame:IsShown()) then
        return false
    end
    return IsSocialHostFrame(hostFrame) or UI._IsGuildHostFrame(hostFrame) or (hostFrame == _G.CharacterFrame)
end

function UI:_SyncCombatOverlayRect(targetFrame, hostFrame, leftPad, rightPad, topPad, bottomPad)
    if not (targetFrame and hostFrame and hostFrame.GetLeft and hostFrame.GetBottom and hostFrame.GetWidth and hostFrame.GetHeight) then
        return false
    end
    local okL, rawL = pcall(hostFrame.GetLeft, hostFrame)
    local okB, rawB = pcall(hostFrame.GetBottom, hostFrame)
    local okW, rawW = pcall(hostFrame.GetWidth, hostFrame)
    local okH, rawH = pcall(hostFrame.GetHeight, hostFrame)
    local hLeft = okL and Safe.Number(rawL) or nil
    local hBottom = okB and Safe.Number(rawB) or nil
    local hW = okW and Safe.Number(rawW) or nil
    local hH = okH and Safe.Number(rawH) or nil
    if not (hLeft and hBottom and hW and hH) or hW < 50 or hH < 50 then
        return false
    end
    local hScale = 1
    if hostFrame.GetEffectiveScale then
        local okHS, rawHS = pcall(hostFrame.GetEffectiveScale, hostFrame)
        local numHS = okHS and Safe.Number(rawHS) or nil
        if numHS and numHS > 0 then
            hScale = numHS
        end
    end
    local uScale = 1
    if UIParent and UIParent.GetEffectiveScale then
        local okUS, rawUS = pcall(UIParent.GetEffectiveScale, UIParent)
        local numUS = okUS and Safe.Number(rawUS) or nil
        if numUS and numUS > 0 then
            uScale = numUS
        end
    end
    local scale = hScale / uScale
    if not scale or scale <= 0 then
        scale = 1
    end
    local lp = leftPad or 0
    local rp = rightPad or 0
    local tp = topPad or 0
    local bp = bottomPad or 0
    local x = math.floor(hLeft * scale + 0.5) + lp
    local y = math.floor(hBottom * scale + 0.5) + bp
    local w = math.max(260, math.floor(hW * scale + 0.5) - lp - rp)
    local h = math.max(240, math.floor(hH * scale + 0.5) - tp - bp)
    local last = targetFrame._scCombatOverlayRect
    if not last or last.x ~= x or last.y ~= y or last.w ~= w or last.h ~= h then
        targetFrame._scCombatOverlayRect = { x = x, y = y, w = w, h = h }
        targetFrame:SetSize(w, h)
        targetFrame:ClearAllPoints()
        targetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    return true
end

function UI:_StopCombatOverlayTracker(targetFrame)
    if not targetFrame then return end
    targetFrame._scCombatOverlayHost = nil
    targetFrame._scCombatOverlayRect = nil
    targetFrame._scCombatOverlayStrata = nil
    if targetFrame._scCombatOverlayWatch then
        targetFrame._scCombatOverlayWatch:SetScript("OnUpdate", nil)
        targetFrame._scCombatOverlayWatch:Hide()
    end
end

function UI:_AttachCombatOverlayTracker(targetFrame, hostFrame, leftPad, rightPad, topPad, bottomPad)
    if not (targetFrame and hostFrame) then return end
    targetFrame._scCombatOverlayHost = hostFrame
    targetFrame._scOverlayPadL = leftPad
    targetFrame._scOverlayPadR = rightPad
    targetFrame._scOverlayPadT = topPad
    targetFrame._scOverlayPadB = bottomPad
    if not targetFrame._scCombatOverlayWatch then
        local w = CreateFrame("Frame", nil, UIParent)
        w:SetSize(1, 1)
        w:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
        w:Hide()
        w._targetFrame = targetFrame
        w._acc = 0
        w._onUpdateFn = function(selfW, dt)
            local tf = selfW._targetFrame
            local h = tf and tf._scCombatOverlayHost
            if not (h and tf and tf:IsShown()) then
                UI:_StopCombatOverlayTracker(tf)
                return
            end
            if not (h.IsShown and h:IsShown()) then
                UI:_StopCombatOverlayTracker(tf)
                UI:CloseEmbeddedIfHost(h)
                return
            end
            selfW._acc = (selfW._acc or 0) + (dt or 0)
            if selfW._acc < 0.08 then
                return
            end
            selfW._acc = 0
            if tf:GetParent() == UIParent then
                local mc = UI._mapCoex
                local isMapSuppressed = (mc and mc.suppressed and mc.suppressed[h] ~= nil)
                    or (h.GetAlpha and (h:GetAlpha() or 1) < 0.05)
                if isMapSuppressed then
                    if tf.GetAlpha and tf.SetAlpha and (tf:GetAlpha() or 1) > 0 then
                        pcall(tf.SetAlpha, tf, 0)
                    end
                else
                    local recSup = mc and mc.suppressed and mc.suppressed[h]
                    if (not recSup) and tf.GetAlpha and tf.SetAlpha and (tf:GetAlpha() or 1) < 0.99 then
                        pcall(tf.SetAlpha, tf, 1)
                    end
                    local wantStrata = (mc and mc.elevated and mc.elevated[h] and "DIALOG") or tf._scCombatOverlayStrata
                    if wantStrata and tf.GetFrameStrata and tf:GetFrameStrata() ~= wantStrata then
                        tf:SetFrameStrata(wantStrata)
                    end
                    UI:_SyncCombatOverlayRect(tf, h, tf._scOverlayPadL, tf._scOverlayPadR, tf._scOverlayPadT, tf._scOverlayPadB)
                end
            end
        end
        targetFrame._scCombatOverlayWatch = w
    end
    local watch = targetFrame._scCombatOverlayWatch
    watch._targetFrame = targetFrame
    watch._acc = 0
    watch:Show()
    if watch:GetScript("OnUpdate") ~= watch._onUpdateFn then
        watch:SetScript("OnUpdate", watch._onUpdateFn)
    end
end

local MapCoex = {
    HOSTS = {
        "SocialUIFrame",
        "FriendsFrame",
        "CommunitiesFrame",
        "GuildFrame",
        "CharacterFrame",
        "LFGParentFrame",
    },
    openedAt = setmetatable({}, { __mode = "k" }),
    openedSeq = setmetatable({}, { __mode = "k" }),
    suppressed = setmetatable({}, { __mode = "k" }),
    elevated = setmetatable({}, { __mode = "k" }),
    hooked = setmetatable({}, { __mode = "k" }),
    openSeqCounter = 0,
    worldMapOpenSeq = 0,
    worldMapOpenedAt = 0,
    mapHooked = false,
    syncQueued = false,
    pendingAfterCombat = false,
}
UI._mapCoex = MapCoex

function MapCoex.NextSeq()
    MapCoex.openSeqCounter = (MapCoex.openSeqCounter or 0) + 1
    return MapCoex.openSeqCounter
end

function MapCoex.ForEachOwnedOverlay(host, fn)
    if not (host and fn) then
        return
    end
    if frame and embeddedState.active and embeddedState.host == host and (not UIParent or (frame.GetParent and frame:GetParent() == UIParent)) then
        fn(frame)
    end
    if type(embedContainers) == "table" then
        for _, c in pairs(embedContainers) do
            if c and c._active and c._host == host and (not UIParent or (c.GetParent and c:GetParent() == UIParent)) then
                fn(c)
            end
        end
    end
    local lfgTab = ns and ns.LFGFrameTab
    if lfgTab and lfgTab.standaloneHost then
        local sh = lfgTab.standaloneHost
        if sh._combatOverlay and sh._combatLfgHost == host and (not UIParent or (sh.GetParent and sh:GetParent() == UIParent)) then
            fn(sh)
        end
    end
end

function MapCoex.ClearFocusIfOwnedBy(host)
    if not (host and GetCurrentKeyBoardFocus) then
        return
    end
    local focused = GetCurrentKeyBoardFocus()
    if not (focused and IsSafeHostObj(focused, true)) then
        return
    end
    local matchFound = false
    local ownedOverlays = {}
    MapCoex.ForEachOwnedOverlay(host, function(ov)
        ownedOverlays[ov] = true
    end)
    local cur = focused
    for _ = 1, 18 do
        if not cur or cur == UIParent or cur == WorldFrame then
            break
        end
        if cur == host or ownedOverlays[cur] then
            matchFound = true
            break
        end
        if not IsSafeHostObj(cur, true) or not cur.GetParent then
            break
        end
        cur = cur:GetParent()
    end
    if matchFound and focused.ClearFocus then
        pcall(focused.ClearFocus, focused)
    end
end

function MapCoex.MeasureFrameRect(f)
    if not (f and IsSafeHostObj(f, true)) then
        return nil
    end
    if not (f.IsShown and f:IsShown()) then
        return nil
    end
    if not (f.GetLeft and f.GetRight and f.GetTop and f.GetBottom) then
        return nil
    end
    local okL, rawL = pcall(f.GetLeft, f)
    local okR, rawR = pcall(f.GetRight, f)
    local okT, rawT = pcall(f.GetTop, f)
    local okB, rawB = pcall(f.GetBottom, f)
    local l = okL and Safe.Number(rawL) or nil
    local r = okR and Safe.Number(rawR) or nil
    local t = okT and Safe.Number(rawT) or nil
    local b = okB and Safe.Number(rawB) or nil
    if not (l and r and t and b) or (r - l) < 24 or (t - b) < 24 then
        return nil
    end
    local fScale = 1
    if f.GetEffectiveScale then
        local okFS, rawFS = pcall(f.GetEffectiveScale, f)
        local nFS = okFS and Safe.Number(rawFS) or nil
        if nFS and nFS > 0 then fScale = nFS end
    end
    local uScale = 1
    if UIParent and UIParent.GetEffectiveScale then
        local okUS, rawUS = pcall(UIParent.GetEffectiveScale, UIParent)
        local nUS = okUS and Safe.Number(rawUS) or nil
        if nUS and nUS > 0 then uScale = nUS end
    end
    local scale = fScale / uScale
    if not scale or scale <= 0 then scale = 1 end
    return l * scale, r * scale, t * scale, b * scale
end

function MapCoex.MeasureWorldMapRect()
    local wm = _G.WorldMapFrame
    local ml, mr, mt, mb = MapCoex.MeasureFrameRect(wm)
    if not ml then
        return nil
    end
    local qLog = (wm and wm.QuestLog) or _G.QuestMapFrame
    local ql, qr, qt, qb = MapCoex.MeasureFrameRect(qLog)
    if ql then
        ml = math.min(ml, ql)
        mr = math.max(mr, qr)
        mt = math.max(mt, qt)
        mb = math.min(mb, qb)
    end
    if UIParent and UIParent.GetChildren then
        local function CollectMapCompanion(...)
            local n = select("#", ...)
            for i = 1, n do
                local ch = select(i, ...)
                if ch and ch ~= wm and ch ~= qLog and IsSafeHostObj(ch, false) and ch.IsShown and ch:IsShown() then
                    local chName = (ch.GetName and ch:GetName()) or ""
                    local isMapAddonSidePanel = (chName ~= "" and chName:find("^Spoken"))
                    if (not isMapAddonSidePanel) and ch.GetNumPoints and ch.GetPoint then
                        local okN, np = pcall(ch.GetNumPoints, ch)
                        if okN and Safe.Number(np) and np >= 1 and np <= 4 then
                            for pi = 1, np do
                                local _, relTo = ch:GetPoint(pi)
                                if relTo and (relTo == wm or relTo == qLog) and (chName == "" or not chName:find("SocialCentral", 1, true)) then
                                    isMapAddonSidePanel = true
                                    break
                                end
                            end
                        end
                    end
                    if isMapAddonSidePanel then
                        local cl, cr, ct, cb = MapCoex.MeasureFrameRect(ch)
                        if cl and cl <= (mr + 180) and cr >= (ml - 180) and ct >= (mb - 80) and cb <= (mt + 80) then
                            ml = math.min(ml, cl)
                            mr = math.max(mr, cr)
                            mt = math.max(mt, ct)
                            mb = math.min(mb, cb)
                        end
                    end
                end
            end
        end
        CollectMapCompanion(UIParent:GetChildren())
    end
    return ml, mr, mt, mb
end

function MapCoex.DoRectsOverlap(al, ar, at, ab, bl, br, bt, bb)
    if not (al and bl) then
        return false
    end
    local ox = math.min(ar, br) - math.max(al, bl)
    local oy = math.min(at, bt) - math.max(ab, bb)
    return ox > 18 and oy > 18
end

function MapCoex.CollectMouseChildren(obj, depth, visited, outList)
    if not obj or (depth or 0) <= 0 or visited[obj] then
        return
    end
    if not IsSafeHostObj(obj, true) then
        return
    end
    visited[obj] = true
    if IsSafeHostObj(obj, false) then
        outList[#outList + 1] = obj
    end
    if obj.GetChildren then
        local nextDepth = depth - 1
        local function VisitMouseKids(okC, ...)
            if not okC then return end
            local n = select("#", ...)
            for i = 1, n do
                MapCoex.CollectMouseChildren(select(i, ...), nextDepth, visited, outList)
            end
        end
        VisitMouseKids(pcall(obj.GetChildren, obj))
    end
    if (depth or 0) > 1 and type(obj) == "table" then
        local okSb, sb = Safe.Field(obj, "ScrollBox")
        if okSb and sb and sb ~= obj and not visited[sb] then
            MapCoex.CollectMouseChildren(sb, depth - 1, visited, outList)
        end
        local okSt, st = Safe.Field(obj, "ScrollTarget")
        if okSt and st and st ~= obj and not visited[st] then
            MapCoex.CollectMouseChildren(st, depth - 1, visited, outList)
        end
    end
end

function MapCoex.SyncOwnedStrata(host, targetStrata, isRestore)
    if not (host and targetStrata) then
        return
    end
    if frame and (embeddedState.host == host or (frame.GetParent and frame:GetParent() == host)) then
        local wantS = (isRestore and embeddedState.combatOverlay and (frame._scCombatOverlayStrata or "HIGH")) or targetStrata
        if frame.GetFrameStrata and frame:GetFrameStrata() ~= wantS then
            pcall(frame.SetFrameStrata, frame, wantS)
        end
    end
    if type(embedContainers) == "table" then
        for _, c in pairs(embedContainers) do
            if c and (c._host == host or (c.GetParent and c:GetParent() == host)) then
                local wantS = (isRestore and c._combatOverlay and (c._scCombatOverlayStrata or "HIGH")) or targetStrata
                if c.GetFrameStrata and c:GetFrameStrata() ~= wantS then
                    pcall(c.SetFrameStrata, c, wantS)
                end
            end
        end
    end
    if host == _G.LFGParentFrame then
        local sub = _G.SocialCentralLFGSubPanel
        if sub and sub.GetParent and sub:GetParent() == host and sub.SetFrameStrata then
            pcall(sub.SetFrameStrata, sub, targetStrata)
        end
        local lfgTab = ns and ns.LFGFrameTab
        if lfgTab and lfgTab.standaloneHost and lfgTab.standaloneHost._combatOverlay and lfgTab.standaloneHost._combatLfgHost == host then
            local sh = lfgTab.standaloneHost
            local wantS = (isRestore and (sh._scCombatOverlayStrata or "HIGH")) or targetStrata
            if sh.SetFrameStrata and sh:GetFrameStrata() ~= wantS then
                pcall(sh.SetFrameStrata, sh, wantS)
            end
        end
    end
    if ns.LFGFrameTab then
        local tabs = {}
        if ns.LFGFrameTab._socialTabsByHost and ns.LFGFrameTab._socialTabsByHost[host] then
            tabs[#tabs + 1] = ns.LFGFrameTab._socialTabsByHost[host]
        end
        if ns.LFGFrameTab._guildTabsByHost and ns.LFGFrameTab._guildTabsByHost[host] then
            tabs[#tabs + 1] = ns.LFGFrameTab._guildTabsByHost[host]
        end
        if ns.LFGFrameTab.charTab and ns.LFGFrameTab.charTab.GetParent and ns.LFGFrameTab.charTab:GetParent() == host then
            tabs[#tabs + 1] = ns.LFGFrameTab.charTab
        end
        if ns.LFGFrameTab.sideTab and ns.LFGFrameTab.sideTab.GetParent and ns.LFGFrameTab.sideTab:GetParent() == host then
            tabs[#tabs + 1] = ns.LFGFrameTab.sideTab
        end
        for i = 1, #tabs do
            local st = tabs[i]
            if st and st.SetFrameStrata then
                pcall(st.SetFrameStrata, st, targetStrata)
            end
        end
    end
end

function MapCoex.SetHostMouseTree(host, disableMouse, rec)
    if not (host and rec) then
        return
    end
    rec.mouseSaved = rec.mouseSaved or {}
    rec.wheelSaved = rec.wheelSaved or {}
    if disableMouse then
        local targets = {}
        local visited = {}
        MapCoex.CollectMouseChildren(host, 10, visited, targets)
        if frame and (embeddedState.host == host or (frame.GetParent and frame:GetParent() == host)) then
            MapCoex.CollectMouseChildren(frame, 6, visited, targets)
        end
        if type(embedContainers) == "table" then
            for _, c in pairs(embedContainers) do
                if c and (c._host == host or (c.GetParent and c:GetParent() == host)) then
                    MapCoex.CollectMouseChildren(c, 6, visited, targets)
                end
            end
        end
        if host == _G.LFGParentFrame and _G.SocialCentralLFGSubPanel then
            MapCoex.CollectMouseChildren(_G.SocialCentralLFGSubPanel, 6, visited, targets)
        end
        MapCoex.ForEachOwnedOverlay(host, function(ov)
            MapCoex.CollectMouseChildren(ov, 6, visited, targets)
        end)
        for i = 1, #targets do
            local obj = targets[i]
            if obj and IsSafeHostObj(obj, false) then
                if obj.IsMouseEnabled and obj.EnableMouse then
                    local okM, wasM = pcall(obj.IsMouseEnabled, obj)
                    if okM and wasM == true then
                        if rec.mouseSaved[obj] == nil then
                            rec.mouseSaved[obj] = true
                        end
                        pcall(obj.EnableMouse, obj, false)
                    end
                end
                if obj.IsMouseWheelEnabled and obj.EnableMouseWheel then
                    local okW, wasW = pcall(obj.IsMouseWheelEnabled, obj)
                    if okW and wasW == true then
                        if rec.wheelSaved[obj] == nil then
                            rec.wheelSaved[obj] = true
                        end
                        pcall(obj.EnableMouseWheel, obj, false)
                    end
                end
            end
        end
    else
        local suppressedCtrls = embeddedState and embeddedState.mouseDisabledHostCtrls
        local embedKeepMouseOff = embeddedState and embeddedState.active and embeddedState.host == host
        for obj, wasM in pairs(rec.mouseSaved) do
            if wasM == true and IsSafeHostObj(obj, false) and obj.EnableMouse then
                if not (embedKeepMouseOff and suppressedCtrls and suppressedCtrls[obj]) then
                    pcall(obj.EnableMouse, obj, true)
                end
            end
            rec.mouseSaved[obj] = nil
        end
        for obj, wasW in pairs(rec.wheelSaved) do
            if wasW == true and IsSafeHostObj(obj, false) and obj.EnableMouseWheel then
                if not (embedKeepMouseOff and suppressedCtrls and suppressedCtrls[obj]) then
                    pcall(obj.EnableMouseWheel, obj, true)
                end
            end
            rec.wheelSaved[obj] = nil
        end
    end
end

function MapCoex.Unsuppress(host)
    local rec = host and MapCoex.suppressed[host]
    if not rec then
        return
    end
    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombatNow and not IsSafeHostObj(host, false) then
        MapCoex.pendingAfterCombat = true
    else
        MapCoex.SetHostMouseTree(host, false, rec)
    end
    if IsSafeHostObj(host, true) and host.SetAlpha then
        pcall(host.SetAlpha, host, rec.alpha or 1)
    end
    if type(rec.overlayAlphas) == "table" then
        for ov, origA in pairs(rec.overlayAlphas) do
            if ov and IsSafeHostObj(ov, true) and ov.SetAlpha then
                pcall(ov.SetAlpha, ov, origA or 1)
            end
            rec.overlayAlphas[ov] = nil
        end
    end
    MapCoex.ForEachOwnedOverlay(host, function(ov)
        if ov and IsSafeHostObj(ov, true) and ov.SetAlpha then
            pcall(ov.SetAlpha, ov, 1)
        end
    end)
    if not (inCombatNow and not IsSafeHostObj(host, false)) then
        MapCoex.suppressed[host] = nil
    else
        rec._pendingRestore = true
    end
end

function MapCoex.RestoreStrata(host)
    local origStrata = host and MapCoex.elevated[host]
    if not origStrata then
        return
    end
    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombatNow and not IsSafeHostObj(host, false) then
        MapCoex.pendingAfterCombat = true
        return
    end
    MapCoex.elevated[host] = nil
    if IsSafeHostObj(host, false) and host.SetFrameStrata then
        pcall(host.SetFrameStrata, host, origStrata)
    end
    MapCoex.SyncOwnedStrata(host, origStrata, true)
    if embeddedState.active and embeddedState.host == host and not embeddedState.combatOverlay and frame then
        local embedLvl = (frame.GetFrameLevel and frame:GetFrameLevel()) or 520
        ElevateEmbeddedHostChrome(host, embedLvl + 45)
    end
    if host == frame and UI.SyncFrameSectionLayers then
        UI:SyncFrameSectionLayers()
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
        ns.LFGFrameTab:SyncAllEmbeddedTabStates()
    end
end

function MapCoex.ApplySuppress(host)
    if not (host and IsSafeHostObj(host, true)) then
        return
    end
    MapCoex.RestoreStrata(host)
    local rec = MapCoex.suppressed[host]
    if not rec then
        local curA = (host.GetAlpha and host:GetAlpha()) or 1
        if curA < 0.1 then curA = 1 end
        rec = { alpha = curA, mouseSaved = {}, wheelSaved = {}, overlayAlphas = {} }
        MapCoex.suppressed[host] = rec
    else
        rec._pendingRestore = nil
        rec.overlayAlphas = rec.overlayAlphas or {}
    end
    MapCoex.ClearFocusIfOwnedBy(host)
    if host.SetAlpha then
        pcall(host.SetAlpha, host, 0)
    end
    MapCoex.ForEachOwnedOverlay(host, function(ov)
        if ov and IsSafeHostObj(ov, true) then
            if rec.overlayAlphas[ov] == nil then
                local ovA = (ov.GetAlpha and ov:GetAlpha()) or 1
                if ovA < 0.1 then ovA = 1 end
                rec.overlayAlphas[ov] = ovA
            end
            if ov.SetAlpha then
                pcall(ov.SetAlpha, ov, 0)
            end
        end
    end)
    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if not inCombatNow then
        MapCoex.SetHostMouseTree(host, true, rec)
        HideNativeHostTooltips()
    else
        MapCoex.pendingAfterCombat = true
        HideNativeHostTooltips()
    end
    if UI and UI.EnsureFriendsTooltipGuard then
        UI:EnsureFriendsTooltipGuard()
    end
end

function MapCoex.ApplyElevate(host)
    if not (host and IsSafeHostObj(host, true)) then
        return
    end
    MapCoex.Unsuppress(host)
    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombatNow and not IsSafeHostObj(host, false) then
        MapCoex.pendingAfterCombat = true
        return
    end
    if not MapCoex.elevated[host] then
        local curS = (host.GetFrameStrata and host:GetFrameStrata()) or ((host == frame) and "HIGH" or "MEDIUM")
        if curS == "DIALOG" or curS == "FULLSCREEN_DIALOG" then
            curS = (host == frame) and "HIGH" or "MEDIUM"
        end
        MapCoex.elevated[host] = curS
    end
    if host.SetFrameStrata then
        pcall(host.SetFrameStrata, host, "DIALOG")
    end
    if host.SetToplevel then
        pcall(host.SetToplevel, host, true)
    end
    MapCoex.SyncOwnedStrata(host, "DIALOG", false)
    if embeddedState.active and embeddedState.host == host and not embeddedState.combatOverlay and frame then
        local embedLvl = (frame.GetFrameLevel and frame:GetFrameLevel()) or 520
        ElevateEmbeddedHostChrome(host, embedLvl + 45)
    end
    if host == frame and UI.SyncFrameSectionLayers then
        UI:SyncFrameSectionLayers()
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
        ns.LFGFrameTab:SyncAllEmbeddedTabStates()
    end
end

function UI:MarkMapHostInteracted(host)
    local target = host or frame
    if not target then return end
    MapCoex.openedAt[target] = (GetTime and GetTime()) or 0
    MapCoex.openedSeq[target] = MapCoex.NextSeq()
    if MapCoex.suppressed[target] then
        MapCoex.Unsuppress(target)
    end
    if UI.SyncWorldMapHostCoexistence then
        UI:SyncWorldMapHostCoexistence()
    end
end

function UI:HookMapHost(h)
    MapCoex.AttachHooks()
    if h then
        MapCoex.HookHost(h)
    end
end

function UI:SyncWorldMapHostCoexistence()
    MapCoex.pendingAfterCombat = false
    local wm = _G.WorldMapFrame
    local wmShown = wm and IsSafeHostObj(wm, true) and wm.IsShown and wm:IsShown() == true
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
    then
        wmShown = false
    end
    local lfgStandalone = ns and ns.LFGFrameTab and ns.LFGFrameTab.standaloneHost
    local candidates = {}
    local seen = {}
    for _, gName in ipairs(MapCoex.HOSTS) do
        local h = _G[gName]
        if h and not seen[h] then
            seen[h] = true
            candidates[#candidates + 1] = h
        end
    end
    if frame and not seen[frame] then
        seen[frame] = true
        candidates[#candidates + 1] = frame
    end
    if lfgStandalone and not seen[lfgStandalone] then
        seen[lfgStandalone] = true
        candidates[#candidates + 1] = lfgStandalone
    end
    for h in pairs(MapCoex.suppressed) do
        if h and not seen[h] then
            seen[h] = true
            candidates[#candidates + 1] = h
        end
    end
    for h in pairs(MapCoex.elevated) do
        if h and not seen[h] then
            seen[h] = true
            candidates[#candidates + 1] = h
        end
    end

    if not wmShown then
        if next(MapCoex.suppressed) == nil and next(MapCoex.elevated) == nil then
            return
        end
        for i = 1, #candidates do
            local h = candidates[i]
            MapCoex.Unsuppress(h)
            MapCoex.RestoreStrata(h)
        end
        return
    end

    local isMax = (wm.IsMaximized and wm:IsMaximized() == true) or false
    local ml, mr, mt, mb = MapCoex.MeasureWorldMapRect()

    for i = 1, #candidates do
        local h = candidates[i]
        local isStandalone = (h == frame)
        local isLfgStandalone = (lfgStandalone ~= nil and h == lfgStandalone)
        local activeVisible = h and IsSafeHostObj(h, true) and h.IsShown and h:IsShown() == true
        if isStandalone then
            activeVisible = activeVisible and (not embeddedState.active) and (not UIParent or (h.GetParent and h:GetParent() == UIParent))
        elseif isLfgStandalone then
            activeVisible = activeVisible and (not h._combatOverlay) and (not UIParent or (h.GetParent and h:GetParent() == UIParent))
        end
        if not activeVisible then
            MapCoex.Unsuppress(h)
            MapCoex.RestoreStrata(h)
        else
            local overlaps = false
            if isMax then
                overlaps = true
            elseif ml then
                local hl, hr, ht, hb = MapCoex.MeasureFrameRect(h)
                if hl then
                    overlaps = MapCoex.DoRectsOverlap(hl, hr, ht, hb, ml, mr, mt, mb)
                end
            end
            if not overlaps then
                MapCoex.Unsuppress(h)
                MapCoex.RestoreStrata(h)
            else
                local wmSeq = MapCoex.worldMapOpenSeq or 0
                local hSeq = MapCoex.openedSeq[h] or 0
                local shouldSuppress
                if wmSeq ~= hSeq then
                    shouldSuppress = (wmSeq > hSeq)
                else
                    local hOpened = MapCoex.openedAt[h] or 0
                    shouldSuppress = (MapCoex.worldMapOpenedAt >= hOpened)
                end
                if shouldSuppress then
                    MapCoex.ApplySuppress(h)
                else
                    MapCoex.ApplyElevate(h)
                end
            end
        end
    end
end

function MapCoex.QueueSync()
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
    then
        if next(MapCoex.suppressed) ~= nil or next(MapCoex.elevated) ~= nil then
            UI:SyncWorldMapHostCoexistence()
        end
        return
    end
    if MapCoex.syncQueued then
        return
    end
    MapCoex.syncQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            MapCoex.syncQueued = false
            UI:SyncWorldMapHostCoexistence()
        end)
    else
        MapCoex.syncQueued = false
        UI:SyncWorldMapHostCoexistence()
    end
end

function MapCoex.HookHost(h)
    if not (h and IsSafeHostObj(h, true) and h.HookScript) or MapCoex.hooked[h] then
        return
    end
    MapCoex.hooked[h] = true
    if h.IsShown and h:IsShown() and not MapCoex.openedAt[h] then
        MapCoex.openedAt[h] = (GetTime and GetTime()) or 0
        MapCoex.openedSeq[h] = MapCoex.NextSeq()
    end
    h:HookScript("OnShow", function(selfH)
        MapCoex.openedAt[selfH] = (GetTime and GetTime()) or 0
        MapCoex.openedSeq[selfH] = MapCoex.NextSeq()
        if MapCoex.suppressed[selfH] then
            MapCoex.Unsuppress(selfH)
        end
        if _G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown() then
            UI:SyncWorldMapHostCoexistence()
        end
        MapCoex.QueueSync()
    end)
    h:HookScript("OnHide", function(selfH)
        MapCoex.Unsuppress(selfH)
        MapCoex.RestoreStrata(selfH)
    end)
    h:HookScript("OnMouseDown", function(selfH)
        if _G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown() then
            local alphaNow = (selfH.GetAlpha and selfH:GetAlpha()) or 1
            if alphaNow >= 0.5 then
                MapCoex.openedAt[selfH] = (GetTime and GetTime()) or 0
                MapCoex.openedSeq[selfH] = MapCoex.NextSeq()
                MapCoex.QueueSync()
            end
        end
    end)
end

function MapCoex.AttachHooks()
    if not MapCoex.mapHooked then
        local wm = _G.WorldMapFrame
        if wm and IsSafeHostObj(wm, true) and wm.HookScript then
            MapCoex.mapHooked = true
            if wm.IsShown and wm:IsShown() and MapCoex.worldMapOpenedAt <= 0 then
                MapCoex.worldMapOpenedAt = (GetTime and GetTime()) or 0
                MapCoex.worldMapOpenSeq = MapCoex.NextSeq()
            end
            wm:HookScript("OnShow", function()
                MapCoex.worldMapOpenedAt = (GetTime and GetTime()) or 0
                MapCoex.worldMapOpenSeq = MapCoex.NextSeq()
                MapCoex.QueueSync()
            end)
            wm:HookScript("OnHide", function()
                UI:SyncWorldMapHostCoexistence()
            end)
            wm:HookScript("OnSizeChanged", function()
                if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                            then
                    return
                end
                if wm:IsShown() then
                    MapCoex.QueueSync()
                end
            end)
            if hooksecurefunc then
                for _, mName in ipairs({ "Maximize", "Minimize", "SetDisplayState", "UpdateSpacerFrameAnchoring" }) do
                    if type(wm[mName]) == "function" then
                        hooksecurefunc(wm, mName, function()
                            if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                                                    then
                                return
                            end
                            if wm:IsShown() then
                                MapCoex.QueueSync()
                            end
                        end)
                    end
                end
            end
        end
    end
    for _, gName in ipairs(MapCoex.HOSTS) do
        local h = _G[gName]
        if h then
            MapCoex.HookHost(h)
        end
    end
    if frame then
        MapCoex.HookHost(frame)
    end
    if UI and UI.EnsureFriendsTooltipGuard then
        UI:EnsureFriendsTooltipGuard()
    end
end

function UI:_ShouldBlockFriendsTooltipNode(cand)
    if not cand or not IsSafeHostObj(cand, true) then
        return false, nil
    end
    local alphaSoc = embeddedState and embeddedState.alphaHiddenSocialFrames
    local cur = cand
    local hitZeroAlpha = false
    local hitSocialOrChatRoot = false
    local suppressOwnerHost = nil
    for _ = 1, 20 do
        if not cur or cur == _G.UIParent or cur == _G.WorldFrame or not IsSafeHostObj(cur, true) then
            break
        end
        if cur == frame or IsAnyEmbedContainer(cur) then
            return false, nil
        end
        local curName = (cur.GetName and cur:GetName()) or ""
        if curName ~= "" and curName:find("SocialCentral", 1, true) then
            return false, nil
        end
        if IsSuppressedHostFrameOrDescendant(cur) then
            return true, cur
        end
        if MapCoex and MapCoex.suppressed and MapCoex.suppressed[cur] then
            return true, cur
        end
        if alphaSoc and alphaSoc[cur] ~= nil then
            return true, cur
        end
        if ns.Minimap and ns.Minimap.IsSuppressedOfficialChatNode and ns.Minimap:IsSuppressedOfficialChatNode(cur) then
            return true, cur
        end
        if cur == _G.BNToastFrame and ns.db and ns.db.settings and ns.db.settings.hideBlizzardBNetToasts == true then
            return true, cur
        end
        if IsSocialHostFrame(cur)
            or cur == _G.FriendsListFrame
            or cur == _G.IgnoreListFrame
            or cur == _G.WhoFrame
            or cur == _G.QuickJoinFrame
            or cur == _G.QuickJoinToastButton
            or cur == _G.FriendsMicroButton
            or cur == _G.ChatAlertFrame
            or cur == _G.BNToastFrame
            or (curName ~= "" and (curName:find("^ChatFrame%d+$") ~= nil or curName:find("^FriendsList") ~= nil or curName:find("^SocialUI") ~= nil))
        then
            hitSocialOrChatRoot = true
            suppressOwnerHost = suppressOwnerHost or cur
        end
        if not hitZeroAlpha then
            local aVal = nil
            if cur.GetAlpha then
                local okA, rawA = pcall(cur.GetAlpha, cur)
                if okA then
                    aVal = (Safe and Safe.Number) and Safe.Number(rawA) or nil
                end
            end
            local effVal = nil
            if cur.GetEffectiveAlpha then
                local okE, rawE = pcall(cur.GetEffectiveAlpha, cur)
                if okE then
                    effVal = (Safe and Safe.Number) and Safe.Number(rawE) or nil
                end
            end
            if (aVal ~= nil and aVal <= 0.01) or (effVal ~= nil and effVal <= 0.01) then
                hitZeroAlpha = true
            end
        end
        cur = cur.GetParent and cur:GetParent() or nil
    end
    if hitZeroAlpha and hitSocialOrChatRoot then
        return true, suppressOwnerHost or cand
    end
    return false, nil
end

function UI:ShouldBlockFriendsTooltip(selfTip)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false, nil
    end
    if embeddedState.active and IsSocialHostFrame(embeddedState.host) then
        return true, embeddedState.host
    end
    if not selfTip or not IsSafeHostObj(selfTip, true) then
        return false, nil
    end
    -- Never let a Blizzard friend card float over SC Chat unless a visible Blizzard UI sits above SC Chat.
    local qrFrame = ns.QuickReply and ns.QuickReply.frame
    if qrFrame and qrFrame.IsShown and qrFrame:IsShown() and qrFrame.IsMouseOver and qrFrame:IsMouseOver() then
        local qrBlockedByHigher = ns.QuickReply.IsMouseOverHigherBlizzardBlocker
            and ns.QuickReply:IsMouseOverHigherBlizzardBlocker(true)
        if not qrBlockedByHigher then
            return true, nil
        end
    end
    -- Friend cards belong to a visible Social window ('O'); with none visible, the card is stale.
    local anySocialVisible = false
    for _, socHost in ipairs({ _G.SocialUIFrame, _G.FriendsFrame }) do
        if socHost and IsSafeHostObj(socHost, true) and socHost.IsVisible and socHost:IsVisible() then
            local effA = 1
            if socHost.GetEffectiveAlpha then
                local okE, rawE = pcall(socHost.GetEffectiveAlpha, socHost)
                effA = (okE and Safe and Safe.Number and Safe.Number(rawE)) or 1
            end
            if effA > 0.01 then
                anySocialVisible = true
                break
            end
        end
    end
    if not anySocialVisible then
        return true, nil
    end
    local candidates = self._friendsTipCands
    if not candidates then
        candidates = {}
        self._friendsTipCands = candidates
    else
        wipe(candidates)
    end
    local function addCand(obj)
        if obj and IsSafeHostObj(obj, true) then
            for i = 1, #candidates do
                if candidates[i] == obj then return end
            end
            candidates[#candidates + 1] = obj
        end
    end
    local okBtn, tipBtn = Safe.Field(selfTip, "button")
    if okBtn and tipBtn then
        addCand(tipBtn)
    end
    if selfTip.GetOwner then
        local okOwn, own = pcall(selfTip.GetOwner, selfTip)
        if okOwn and own then
            addCand(own)
        end
    end
    if selfTip.GetNumPoints and selfTip.GetPoint then
        local okN, rawNumP = pcall(selfTip.GetNumPoints, selfTip)
        local numP = (okN and Safe and Safe.Number) and Safe.Number(rawNumP) or nil
        local nPts = numP and math.min(numP, 4) or 0
        for pi = 1, nPts do
            local okP, _, relTo = pcall(selfTip.GetPoint, selfTip, pi)
            if okP and relTo then
                addCand(relTo)
            end
        end
    end
    if type(_G.GetMouseFoci) == "function" then
        local okF, foci = pcall(_G.GetMouseFoci)
        if okF and type(foci) == "table" then
            for fi = 1, math.min(#foci, 4) do
                addCand(foci[fi])
            end
        end
    elseif type(_G.GetMouseFocus) == "function" then
        local okF, foc = pcall(_G.GetMouseFocus)
        if okF and foc then
            addCand(foc)
        end
    end
    for i = 1, #candidates do
        local blocked, rootRef = self:_ShouldBlockFriendsTooltipNode(candidates[i])
        if blocked then
            return true, candidates[i], rootRef
        end
    end
    return false, nil
end

function UI:EnsureFriendsTooltipGuard()
    local ft = _G.FriendsTooltip
    if ft and IsSafeHostObj(ft, true) then
        local function HandleFriendsTooltipGuard(selfTip)
            local blocked, badCand, rootRef = UI:ShouldBlockFriendsTooltip(selfTip)
            if blocked then
                pcall(selfTip.Hide, selfTip)
                local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                if not inCombatNow and badCand and IsSafeHostObj(badCand, false) then
                    if embeddedState.active and IsSocialHostFrame(embeddedState.host) then
                        SuppressHostSubtreeMouse(badCand, embeddedState.host, 4, rootRef or badCand)
                    elseif rootRef and MapCoex and MapCoex.suppressed and MapCoex.suppressed[rootRef] then
                        MapCoex.SetHostMouseTree(rootRef, true, MapCoex.suppressed[rootRef])
                    elseif badCand ~= _G.UIParent and badCand ~= _G.WorldFrame then
                        local name = (badCand.GetName and badCand:GetName()) or ""
                        if not (name ~= "" and name:find("SocialCentral", 1, true)) then
                            if badCand.IsMouseEnabled and badCand:IsMouseEnabled() and badCand.EnableMouse then
                                pcall(badCand.EnableMouse, badCand, false)
                            end
                            if badCand.IsMouseWheelEnabled and badCand:IsMouseWheelEnabled() and badCand.EnableMouseWheel then
                                pcall(badCand.EnableMouseWheel, badCand, false)
                            end
                        end
                    end
                end
            end
        end
        if ft.HookScript and not ft._scGuardHooked then
            ft._scGuardHooked = true
            ft:HookScript("OnShow", HandleFriendsTooltipGuard)
        end
        if hooksecurefunc and type(ft.Show) == "function" and not ft._scGuardShowHooked then
            ft._scGuardShowHooked = true
            hooksecurefunc(ft, "Show", HandleFriendsTooltipGuard)
        end
        if ft.HookScript and not ft._scGuardUpdateHooked then
            ft._scGuardUpdateHooked = true
            ft:HookScript("OnUpdate", function(selfTip, elapsed)
                selfTip._scGuardAccum = (selfTip._scGuardAccum or 0) + (elapsed or 0)
                if selfTip._scGuardAccum < 0.15 then return end
                selfTip._scGuardAccum = 0
                HandleFriendsTooltipGuard(selfTip)
            end)
        end
        if hooksecurefunc and type(ft.SetPoint) == "function" and not ft._scGuardSetPointHooked then
            ft._scGuardSetPointHooked = true
            hooksecurefunc(ft, "SetPoint", function(selfTip)
                if selfTip and selfTip.IsShown and selfTip:IsShown() then
                    HandleFriendsTooltipGuard(selfTip)
                end
            end)
        end
    end
    if hooksecurefunc and type(_G.FriendsFrameTooltip_Show) == "function" and not self._friendsTooltipFnHooked then
        self._friendsTooltipFnHooked = true
        hooksecurefunc("FriendsFrameTooltip_Show", function()
            if _G.FriendsTooltip and IsSafeHostObj(_G.FriendsTooltip, true) and _G.FriendsTooltip.IsShown and _G.FriendsTooltip:IsShown() then
                local blocked = UI:ShouldBlockFriendsTooltip(_G.FriendsTooltip)
                if blocked then
                    pcall(_G.FriendsTooltip.Hide, _G.FriendsTooltip)
                end
            end
        end)
    end
end

function UI:InstallWorldMapCoexistenceHooks()
    if self._worldMapCoexInstalled then
        MapCoex.AttachHooks()
        self:EnsureFriendsTooltipGuard()
        return
    end
    self._worldMapCoexInstalled = true
    MapCoex.AttachHooks()
    self:EnsureFriendsTooltipGuard()
    if hooksecurefunc then
        if type(_G.UpdateUIPanelPositions) == "function" then
            hooksecurefunc("UpdateUIPanelPositions", function()
                if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                            then
                    if next(MapCoex.suppressed) ~= nil or next(MapCoex.elevated) ~= nil then
                        UI:SyncWorldMapHostCoexistence()
                    end
                    return
                end
                local wm = _G.WorldMapFrame
                if wm and wm.IsShown and wm:IsShown() then
                    UI:SyncWorldMapHostCoexistence()
                    MapCoex.QueueSync()
                end
            end)
        end
        if type(_G.ShowUIPanel) == "function" then
            hooksecurefunc("ShowUIPanel", function(panelArg)
                if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                            then
                    if next(MapCoex.suppressed) ~= nil or next(MapCoex.elevated) ~= nil then
                        UI:SyncWorldMapHostCoexistence()
                    end
                    return
                end
                MapCoex.AttachHooks()
                if panelArg and panelArg == _G.WorldMapFrame then
                    MapCoex.worldMapOpenedAt = (GetTime and GetTime()) or 0
                    MapCoex.worldMapOpenSeq = MapCoex.NextSeq()
                elseif panelArg and MapCoex.hooked[panelArg] then
                    MapCoex.openedAt[panelArg] = (GetTime and GetTime()) or 0
                    MapCoex.openedSeq[panelArg] = MapCoex.NextSeq()
                end
                local wm = _G.WorldMapFrame
                if wm and wm.IsShown and wm:IsShown() then
                    UI:SyncWorldMapHostCoexistence()
                    MapCoex.QueueSync()
                end
            end)
        end
        if type(UI.OpenEmbedded) == "function" then
            hooksecurefunc(UI, "OpenEmbedded", function(_, hostFrame)
                if hostFrame then
                    MapCoex.AttachHooks()
                    MapCoex.HookHost(hostFrame)
                    MapCoex.QueueSync()
                end
            end)
        end
    end
    ns.RegisterEvent(self, "ADDON_LOADED", function()
        MapCoex.AttachHooks()
    end)
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        MapCoex.AttachHooks()
        UI:SyncWorldMapHostCoexistence()
    end)
end

function UI:CloseEmbeddedIfHost(hostFrame)
    local singleKey = hostFrame and ResolveSinglePanelEmbedKey(hostFrame)
    if singleKey then
        if embedContainers[singleKey] then
            CloseSingleContainer(embedContainers[singleKey], hostFrame)
        end
        return
    end
    if not hostFrame then
        for _, container in pairs(embedContainers) do
            CloseSingleContainer(container, nil)
        end
    end
    if not frame then return end
    local matchesHost = (not hostFrame) or (embeddedState.host == hostFrame) or (frame:GetParent() == hostFrame)
    if embeddedState.active and matchesHost then
        local activeHost = embeddedState.host
        embeddedState._seq = (embeddedState._seq or 0) + 1
        embeddedState.active = false
        embeddedState.combatOverlay = nil
        embeddedState.host = nil
        embeddedState.allowedSet = nil
        frame._scLocked = false
        self:_StopCombatOverlayTracker(frame)
        if frame:IsShown() then
            frame:Hide()
        end
        self:RestoreEmbeddedHostUI(activeHost or hostFrame)
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombatNow and frame:GetParent() ~= UIParent then
            frame:SetParent(UIParent)
        end
        RestoreStandalonePlacement()
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
    elseif matchesHost and hostFrame and hostFrame ~= UIParent and frame:GetParent() == hostFrame then
        self:_StopCombatOverlayTracker(frame)
        if frame:IsShown() then
            frame:Hide()
        end
        self:RestoreEmbeddedHostUI(hostFrame)
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombatNow then
            frame:SetParent(UIParent)
        end
        RestoreStandalonePlacement()
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
        if ns.RequestIdleGcStep then
            ns:RequestIdleGcStep(120, 0.8)
        end
    elseif (not embeddedState.active) and hostFrame and IsSocialHostFrame(hostFrame)
        and type(embeddedState.alphaHiddenSocialFrames) == "table" and next(embeddedState.alphaHiddenSocialFrames) ~= nil
    then
        self:RestoreEmbeddedHostUI(hostFrame)
    end
end

function UI:OpenEmbedded(hostFrame, allowedTabs, defaultTab, forceKeepOpen)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    local useCombatOverlay = false
    if inCombat then
        if not self:_CanCombatOverlayHost(hostFrame) then
            if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
                ns.LFGFrameTab:SyncAllEmbeddedTabStates()
            end
            ns:Print("%s", L["Embedded SocialCentral tab unavailable during combat. Wait until combat ends or use /sc for the standalone window."])
            return false
        end
        useCombatOverlay = true
    end
    if not hostFrame then
        return false
    end
    if not (frame and frame._scBuiltOk) then
        BuildMainFrame()
    end
    if not (frame and frame._scBuiltOk) then
        return false
    end

    local singleKey = ResolveSinglePanelEmbedKey(hostFrame)
    if singleKey then
        local spec = EMBED_HOST_SPECS[singleKey]
        local container = BuildSingleEmbedContainer(singleKey)
        if not forceKeepOpen and container:IsShown() and container._active and container._host == hostFrame then
            container:Hide()
            return false
        end
        container._embedSeq = (container._embedSeq or 0) + 1
        local seq = container._embedSeq
        container._active = true
        container._combatOverlay = useCombatOverlay and true or nil
        container._host = hostFrame

        local hostMax = ScanEmbeddedHostContentMax(hostFrame)
        local leftPad, rightPad, topPad, bottomPad = spec.pad[1], spec.pad[2], spec.pad[3], spec.pad[4]
        local hStrata = hostFrame.GetFrameStrata and hostFrame:GetFrameStrata() or "MEDIUM"
        local baseHostLvl = (hostFrame.GetFrameLevel and hostFrame:GetFrameLevel()) or 1
        local lvlOff = (singleKey == "buffs") and 60 or 30
        local maxOff = (singleKey == "buffs") and 25 or 12
        local maxCap = (singleKey == "buffs") and 4500 or 2500
        local embedLvl = math.min(maxCap, math.max(spec.minEmbedLevel or 520, baseHostLvl + lvlOff, hostMax + maxOff))
        if useCombatOverlay then
            if container:GetParent() == hostFrame then
                container:SetAlpha(1)
                container:SetFrameStrata(hStrata)
                container:SetFrameLevel(embedLvl)
                container:ClearAllPoints()
                local hw = (hostFrame.GetWidth and hostFrame:GetWidth()) or 780
                local hh = (hostFrame.GetHeight and hostFrame:GetHeight()) or 520
                container:SetSize(math.max(260, hw - leftPad - rightPad), math.max(240, hh - topPad - bottomPad))
                container:SetPoint("TOPLEFT", hostFrame, "TOPLEFT", leftPad, -topPad)
                container:SetPoint("BOTTOMRIGHT", hostFrame, "BOTTOMRIGHT", -rightPad, bottomPad)
            else
                if container:GetParent() ~= UIParent then
                    -- Never reparent in combat; UIParent is already container's creation parent.
                    return false
                end
                local overlayStrata = self:_ResolveCombatOverlayStrata(hStrata)
                local overlayLvl = (overlayStrata == hStrata) and math.max(embedLvl, hostMax + maxOff) or 120
                container._scCombatOverlayStrata = overlayStrata
                container:SetAlpha(1)
                container:SetFrameStrata(overlayStrata)
                container:SetFrameLevel(overlayLvl)
                if not self:_SyncCombatOverlayRect(container, hostFrame, leftPad, rightPad, topPad, bottomPad) then
                    container._active = false
                    container._combatOverlay = nil
                    container._host = nil
                    container._scCombatOverlayStrata = nil
                    return false
                end
                if container.Raise then container:Raise() end
            end
        else
            self:_StopCombatOverlayTracker(container)
            if container:GetParent() ~= hostFrame then
                container:SetParent(hostFrame)
            end
            container:SetAlpha(1)
            container:SetFrameStrata(hStrata)
            container:SetFrameLevel(embedLvl)
            ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
            HideCharacterHostSubframes(hostFrame, false)
            container:ClearAllPoints()
            local hw = (hostFrame.GetWidth and hostFrame:GetWidth()) or 780
            local hh = (hostFrame.GetHeight and hostFrame:GetHeight()) or 520
            container:SetSize(math.max(260, hw - leftPad - rightPad), math.max(240, hh - topPad - bottomPad))
            container:SetPoint("TOPLEFT", hostFrame, "TOPLEFT", leftPad, -topPad)
            container:SetPoint("BOTTOMRIGHT", hostFrame, "BOTTOMRIGHT", -rightPad, bottomPad)
        end

        if not hostFrame[spec.hideHookKey] and hostFrame.HookScript then
            hostFrame[spec.hideHookKey] = true
            hostFrame:HookScript("OnHide", function()
                UI:CloseEmbeddedIfHost(hostFrame)
            end)
        end

        if singleKey == "clan" and ns.Social and ns.Social.EnsureFullGuildScan then
            ns.Social:EnsureFullGuildScan()
        end
        local panel = spec.getPanel and spec.getPanel()
        if panel then
            panel:SetParent(container.content)
            panel:ClearAllPoints()
            panel:SetAllPoints(container.content)
            if singleKey == "clan" then
                panel._dirty = nil
            end
            panel:Show()
        end

        TriggerTabRefresh(singleKey)
        ApplySingleEmbedTheme(singleKey, true)
        container:Show()
        if useCombatOverlay and container:GetParent() == UIParent then
            self:_AttachCombatOverlayTracker(container, hostFrame, leftPad, rightPad, topPad, bottomPad)
        end
        if spec.updatePanel then
            spec.updatePanel()
        end
        if singleKey ~= "group" and spec.reflowPanel then
            spec.reflowPanel()
        end
        if not useCombatOverlay then
            ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
        end
        UI._MaybePromptThemePicker()
        UI._maybePromptTabTutorial(singleKey)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if container and container._embedSeq == seq and container:IsShown() and container._active and container._host == hostFrame then
                    if not container._combatOverlay then
                        HideCharacterHostSubframes(hostFrame, true)
                        ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
                    end
                    UI:SyncFrameSectionLayers(container)
                    if spec.reflowPanel then
                        spec.reflowPanel()
                    end
                end
            end)
            C_Timer.After(0.16, function()
                if container and container._embedSeq == seq and container:IsShown() and container._active and container._host == hostFrame then
                    if not container._combatOverlay then
                        HideCharacterHostSubframes(hostFrame, true)
                        ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
                    end
                end
            end)
        end
        if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
            ns.LFGFrameTab:SyncAllEmbeddedTabStates()
        end
        return true
    end

    local targetTab = defaultTab or (allowedTabs and allowedTabs[1]) or "watchlist"
    local sameMultiHostGroup = false
    if frame:IsShown() and embeddedState.active and embeddedState.host == hostFrame then
        if activeTab == targetTab then
            sameMultiHostGroup = true
        elseif type(allowedTabs) == "table" and embeddedState.allowedSet then
            local matchesGroup = true
            for _, id in ipairs(allowedTabs) do
                if embeddedState.allowedSet[id] ~= true then
                    matchesGroup = false
                    break
                end
            end
            if matchesGroup and embeddedState.allowedSet[activeTab] == true then
                sameMultiHostGroup = true
            end
        end
    end
    if not forceKeepOpen and sameMultiHostGroup then
        frame:Hide()
        return false
    end

    if embeddedState.active and embeddedState.host and embeddedState.host ~= hostFrame then
        self:CloseEmbeddedIfHost(embeddedState.host)
    end

    local allowedSet = {}
    if type(allowedTabs) == "table" then
        for _, id in ipairs(allowedTabs) do
            allowedSet[id] = true
        end
    end

    embeddedState._seq = (embeddedState._seq or 0) + 1
    local multiSeq = embeddedState._seq
    embeddedState.active = true
    embeddedState.combatOverlay = useCombatOverlay and true or nil
    embeddedState.host = hostFrame
    embeddedState.allowedSet = next(allowedSet) and allowedSet or nil
    frame._scLocked = true

    if targetTab and tabButtons[targetTab] then
        activeTab = targetTab
    elseif allowedTabs and allowedTabs[1] and tabButtons[allowedTabs[1]] then
        activeTab = allowedTabs[1]
    end

    if frame.SetResizeBounds then
        frame:SetResizeBounds(260, 240, 1400, 1000)
    elseif frame.SetMinResize then
        frame:SetMinResize(260, 240)
        frame:SetMaxResize(1400, 1000)
    end
    frame:ClearAllPoints()

    local embedLvl = nil
    local ovLeftPad, ovRightPad, ovTopPad, ovBottomPad = 6, 6, 56, 6
    if hostFrame then
        local hostMax = ScanEmbeddedHostContentMax(hostFrame)
        local hStrata = hostFrame.GetFrameStrata and hostFrame:GetFrameStrata() or "MEDIUM"
        local baseHostLvl = (hostFrame.GetFrameLevel and hostFrame:GetFrameLevel()) or 1
        if hostFrame == _G.WorldMapFrame then
            embedLvl = math.min(4500, math.max(2600, baseHostLvl + 60, hostMax + 25))
        else
            embedLvl = math.min(2500, math.max(520, baseHostLvl + 30, hostMax + 12))
        end

        if hostFrame == _G.WorldMapFrame then
            ovLeftPad, ovRightPad, ovTopPad, ovBottomPad = 6, 6, 26, 6
        elseif IsSocialHostFrame(hostFrame) then
            ovLeftPad, ovRightPad, ovTopPad, ovBottomPad = 6, 6, 58, 6
        elseif hostFrame == _G.CommunitiesFrame or hostFrame == _G.GuildFrame then
            ovLeftPad, ovRightPad, ovTopPad, ovBottomPad = 4, 4, 21, 4
        elseif hostFrame == _G.CharacterFrame then
            ovLeftPad, ovRightPad, ovTopPad, ovBottomPad = 4, 4, 21, 4
        end

        if not hostFrame._scEmbedHideHooked and hostFrame.HookScript then
            hostFrame._scEmbedHideHooked = true
            hostFrame:HookScript("OnHide", function()
                UI:CloseEmbeddedIfHost(hostFrame)
            end)
        end

        if useCombatOverlay and frame:GetParent() ~= hostFrame then
            local overlayStrata = self:_ResolveCombatOverlayStrata(hStrata)
            local overlayLvl = (overlayStrata == hStrata) and embedLvl or 120
            frame._scCombatOverlayStrata = overlayStrata
            frame:SetAlpha(1)
            frame:SetFrameStrata(overlayStrata)
            frame:SetFrameLevel(overlayLvl)
            SuppressSocialHostPanes(hostFrame)
            if not self:_SyncCombatOverlayRect(frame, hostFrame, ovLeftPad, ovRightPad, ovTopPad, ovBottomPad) then
                self:RestoreEmbeddedHostUI(hostFrame)
                embeddedState.active = false
                embeddedState.combatOverlay = nil
                embeddedState.host = nil
                embeddedState.allowedSet = nil
                frame._scLocked = false
                frame._scCombatOverlayStrata = nil
                return false
            end
        else
            self:_StopCombatOverlayTracker(frame)
            if not useCombatOverlay and frame:GetParent() ~= hostFrame then
                frame:SetParent(hostFrame)
            end
            frame:SetAlpha(1)
            frame:SetFrameStrata(hStrata)
            frame:SetFrameLevel(embedLvl)
            if not useCombatOverlay then
                ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
                HideCharacterHostSubframes(hostFrame, false)
            else
                SuppressSocialHostPanes(hostFrame)
            end
            local hw = (hostFrame.GetWidth and hostFrame:GetWidth()) or 410
            local hh = (hostFrame.GetHeight and hostFrame:GetHeight()) or 675
            frame:SetSize(math.max(260, hw - ovLeftPad - ovRightPad), math.max(240, hh - ovTopPad - ovBottomPad))
            frame:SetPoint("TOPLEFT", hostFrame, "TOPLEFT", ovLeftPad, -ovTopPad)
            frame:SetPoint("BOTTOMRIGHT", hostFrame, "BOTTOMRIGHT", -ovRightPad, ovBottomPad)
        end
    else
        self:_StopCombatOverlayTracker(frame)
        RestoreStandalonePlacement()
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("HIGH")
    end

    local wasShown = frame:IsShown()
    if (activeTab == "social" or activeTab == "clan") and ns.Social and ns.Social.EnsureFullGuildScan then
        ns.Social:EnsureFullGuildScan()
    end
    embeddedState._suppressingHost = true
    TriggerTabRefresh(activeTab)
    frame:Show()
    if useCombatOverlay and hostFrame and frame:GetParent() == UIParent then
        if frame.Raise then frame:Raise() end
        self:_AttachCombatOverlayTracker(frame, hostFrame, ovLeftPad, ovRightPad, ovTopPad, ovBottomPad)
    end
    UI:SyncFrameSectionLayers()
    if wasShown then
        ApplyTheme()
        UI:Refresh(true)
    end
    embeddedState._suppressingHost = nil
    if activeTab == "chat" and chatPanel then
        if UI._pendingChatNav and chatPanel.ApplyNavigation then
            chatPanel:ApplyNavigation(UI._pendingChatNav)
            UI._pendingChatNav = nil
        else
            chatPanel._filter = "all"
            if chatPanel.Refresh then
                chatPanel:Refresh(true)
            end
        end
        UI:SyncFrameSectionLayers()
    end
    UI._MaybePromptThemePicker()
    UI._maybePromptTabTutorial(activeTab)
    if hostFrame and embedLvl then
        if not useCombatOverlay then
            ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if frame and embeddedState._seq == multiSeq and frame:IsShown() and embeddedState.active and embeddedState.host == hostFrame then
                    ApplyTheme()
                    if not embeddedState.combatOverlay then
                        ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
                    end
                    UI:SyncFrameSectionLayers()
                    ReflowTabStrip()
                    if ReflowFilterBar then ReflowFilterBar() end
                    if ReflowWatchBar then ReflowWatchBar() end
                    if ReflowClanPanel then ReflowClanPanel() end
                    if altsPanel and altsPanel:IsShown() and altsPanel.Refresh then
                        altsPanel:Refresh(false)
                    end
                end
            end)
            C_Timer.After(0.16, function()
                if frame and embeddedState._seq == multiSeq and frame:IsShown() and embeddedState.active and embeddedState.host == hostFrame then
                    if not embeddedState.combatOverlay then
                        HideCharacterHostSubframes(hostFrame, true)
                        ElevateEmbeddedHostChrome(hostFrame, embedLvl + 45)
                    end
                end
            end)
        end
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
        ns.LFGFrameTab:SyncAllEmbeddedTabStates()
    end
    return true
end

function UI:ShowHub(defaultTab)
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
        or (Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled()) then
        if frame and frame:IsShown() and not embeddedState.active then
            frame:Hide()
        end
        return false
    end
    if not (frame and frame._scBuiltOk) then
        BuildMainFrame()
    end
    if not (frame and frame._scBuiltOk) then
        return false
    end
    local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombatNow and (UIParent and frame:GetParent() ~= UIParent) then
        ns:Print("%s", L["Unavailable during combat."])
        return false
    end
    self:_StopCombatOverlayTracker(frame)
    local wasEmbedded = embeddedState.active == true
    if not inCombatNow then
        if embeddedState.active and embeddedState.host then
            self:CloseEmbeddedIfHost(embeddedState.host)
        end
        if defaultTab and embedContainers[defaultTab] and embedContainers[defaultTab]._active then
            self:CloseEmbeddedIfHost(embedContainers[defaultTab]._host)
        end
    elseif wasEmbedded and embeddedState.combatOverlay then
        if embeddedState.host then
            self:RestoreEmbeddedHostUI(embeddedState.host)
        end
    end
    embeddedState._seq = (embeddedState._seq or 0) + 1
    embeddedState.active = false
    embeddedState.combatOverlay = nil
    embeddedState.host = nil
    embeddedState.allowedSet = nil
    if wasEmbedded or not frame:IsShown() or frame:GetParent() ~= UIParent or frame._scLocked then
        RestoreStandalonePlacement()
    else
        frame:SetFrameStrata("HIGH")
        if (frame:GetFrameLevel() or 0) < 600 then
            frame:SetFrameLevel(600)
        end
        if frame.SetToplevel then
            frame:SetToplevel(true)
        end
    end
    MapCoex.HookHost(frame)
    UI:MarkMapHostInteracted(frame)
    local prevActiveTab = activeTab
    local wasShown = frame:IsShown()
    if defaultTab and tabButtons[defaultTab] and IsTabAllowed(defaultTab) then
        activeTab = defaultTab
    elseif not IsTabAllowed(activeTab) then
        activeTab = PickFirstAllowedTab() or activeTab
    end
    if activeTab == "chat" then
        QueueUnreadChatNavIfNeeded(wasShown, prevActiveTab)
    end
    if (activeTab == "social" or activeTab == "clan") and ns.Social and ns.Social.EnsureFullGuildScan then
        ns.Social:EnsureFullGuildScan()
    end
    TriggerTabRefresh(activeTab)
    frame:Show()
    if frame.Raise then
        frame:Raise()
    end
    if wasShown then
        ApplyTheme()
        UI:Refresh(true)
    else
        UI:SyncFrameSectionLayers()
    end
    if activeTab == "chat" and chatPanel then
        if UI._pendingChatNav and chatPanel.ApplyNavigation then
            ApplyPendingChatNav()
        elseif defaultTab == "chat" and chatPanel._filter ~= "all" then
            chatPanel._filter = "all"
            if chatPanel.Refresh then
                chatPanel:Refresh(true)
            end
        end
        UI:SyncFrameSectionLayers()
    end
    UI:EnsureMainFrameDraggable()
    UI._MaybePromptThemePicker()
    UI._maybePromptTabTutorial(activeTab)
    if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
        ns.LFGFrameTab:SyncAllEmbeddedTabStates()
    end
end

function UI:OpenGroupBrowseView()
    if Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        end
        return false
    end
    if Compat and Compat.IsHubTabEnabled and not Compat.IsHubTabEnabled("group") then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        else
            ns:Print("%s", L["This module is disabled in Settings."])
        end
        return false
    end
    self:ShowHub("group")
    if groupPanel then
        groupPanel._view = "browse"
        if groupPanel.Refresh then
            groupPanel:Refresh(true)
        end
        UI:SyncFrameSectionLayers()
    end
end

function UI:OpenGroupRunsView()
    if Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        end
        return false
    end
    if Compat and Compat.IsHubTabEnabled and not Compat.IsHubTabEnabled("group") then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        else
            ns:Print("%s", L["This module is disabled in Settings."])
        end
        return false
    end
    self:ShowHub("group")
    if groupPanel then
        groupPanel._view = "runs"
        if groupPanel.Refresh then
            groupPanel:Refresh(true)
        end
        UI:SyncFrameSectionLayers()
    end
end

function UI:OpenGroupRecentView()
    if Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        end
        return false
    end
    if Compat and Compat.IsHubTabEnabled and not Compat.IsHubTabEnabled("group") then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        else
            ns:Print("%s", L["This module is disabled in Settings."])
        end
        return false
    end
    self:ShowHub("group")
    if groupPanel then
        groupPanel._view = "recent"
        if groupPanel.Refresh then
            groupPanel:Refresh(true)
        end
        UI:SyncFrameSectionLayers()
    end
end

function UI:Show()
    self:ShowHub()
end

function UI:Hide()
    if frame then
        frame:Hide()
    end
end

function UI:OpenTab(tabId)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        if frame and frame:IsShown() then
            frame:Hide()
        end
        return
    end
    local tabAllowedNow = (not tabId)
        or (Compat and Compat.IsModuleEnabled and Compat.IsModuleEnabled(tabId))
        or (Compat and Compat.IsHubTabEnabled and Compat.IsHubTabEnabled(tabId))
    if not tabAllowedNow then
        if ns.PrintDisabledModuleNotice then
            ns:PrintDisabledModuleNotice("overview", "windows")
        else
            ns:Print("%s", L["This module is disabled in Settings."])
        end
        return
    end
    if not (frame and frame._scBuiltOk) then
        BuildMainFrame()
    end
    if not (frame and frame._scBuiltOk) then
        return
    end
    local singleSpec = tabId and EMBED_HOST_SPECS[tabId]
    if singleSpec then
        if IsSingleEmbedActive(tabId) then
            if singleSpec.updatePanel then
                singleSpec.updatePanel()
            end
            return
        end
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombat and ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule(tabId, true)
            return
        end
    elseif tabId == "chat" then
        if Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
            if ns.QuickReply and ns.QuickReply.OpenLatest and not (Compat.IsOfficialChatMode and Compat.IsOfficialChatMode()) then
                ns.QuickReply:OpenLatest(false, true, false)
            elseif ns.PrintDisabledModuleNotice then
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        return self:ShowHub("chat")
    elseif (not Compat or not Compat.IsModuleEnabled or Compat.IsModuleEnabled(tabId))
        and (tabId == "watchlist" or tabId == "social" or tabId == "nearby") then
        local inEmbeddedHost = embeddedState.active and IsTabAllowed(tabId) and embeddedState.host and embeddedState.host.IsShown and embeddedState.host:IsShown()
        if not inEmbeddedHost and ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
            if not inCombat then
                ns.LFGFrameTab:OpenOfficialModule(tabId, true)
                return
            end
        end
    end
    if embeddedState.active and tabId and not IsTabAllowed(tabId) then
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if inCombatNow then
            ns:Print("%s", L["Unavailable during combat."])
            return
        end
        if (tabId == "watchlist" or tabId == "social" or tabId == "nearby") and ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
            ns.LFGFrameTab:OpenOfficialModule(tabId, true)
            return
        end
        local host = embeddedState.host
        self:CloseEmbeddedIfHost(host)
        RestoreStandalonePlacement()
        frame:SetFrameStrata("HIGH")
        frame:SetFrameLevel(600)
        if frame.Raise then
            frame:Raise()
        end
    elseif not embeddedState.active then
        if Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
            if frame and frame:IsShown() then
                frame:Hide()
            end
            if ns.PrintDisabledModuleNotice then
                ns:PrintDisabledModuleNotice("overview", "windows")
            end
            return
        end
        if not frame:IsShown() or frame:GetParent() ~= UIParent or frame._scLocked then
            RestoreStandalonePlacement()
        else
            frame:SetFrameStrata("HIGH")
            if (frame:GetFrameLevel() or 0) < 600 then
                frame:SetFrameLevel(600)
            end
            if frame.Raise then
                frame:Raise()
            end
        end
    end
    local prevActiveTab = activeTab
    local wasShown = frame:IsShown()
    if tabId and tabButtons[tabId] then
        activeTab = tabId
    end
    if activeTab == "chat" then
        QueueUnreadChatNavIfNeeded(wasShown, prevActiveTab)
    end
    if (activeTab == "social" or activeTab == "clan") and ns.Social and ns.Social.EnsureFullGuildScan then
        ns.Social:EnsureFullGuildScan()
    end
    TriggerTabRefresh(activeTab)
    frame:Show()
    if wasShown then
        ApplyTheme()
        UI:Refresh(true)
    else
        UI:SyncFrameSectionLayers()
    end
    if activeTab == "chat" and chatPanel then
        if UI._pendingChatNav and chatPanel.ApplyNavigation then
            ApplyPendingChatNav()
        else
            chatPanel._filter = "all"
            if chatPanel.Refresh then
                chatPanel:Refresh(true)
            end
        end
        UI:SyncFrameSectionLayers()
    end
    UI:EnsureMainFrameDraggable()
    UI._MaybePromptThemePicker()
    UI._maybePromptTabTutorial(activeTab)
    if ns.LFGFrameTab and ns.LFGFrameTab.SyncAllEmbeddedTabStates then
        ns.LFGFrameTab:SyncAllEmbeddedTabStates()
    end
end

local commandsModalFrame

local function PrefillCommandInActiveChat(cmdText)
    if type(cmdText) ~= "string" or cmdText == "" then
        return false
    end
    if ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown()
        and ns.QuickReply.frame.inputBox and ns.QuickReply.frame.inputBox:IsShown()
        and not (ns.QuickReply.IsOfficialOnlyThread and ns.QuickReply:IsOfficialOnlyThread())
    then
        local eb = ns.QuickReply.frame.inputBox
        eb:SetText(cmdText)
        if eb.SetCursorPosition then eb:SetCursorPosition(#cmdText) end
        if ns.QuickReply.FocusInputBox then
            ns.QuickReply:FocusInputBox()
        elseif eb.SetFocus then
            eb:SetFocus()
        end
        return true
    end
    if ns.UI and ns.UI.IsChatTabVisible and ns.UI:IsChatTabVisible() and chatPanel and chatPanel._cw and chatPanel._cw.replyInput then
        local eb = chatPanel._cw.replyInput
        eb:SetText(cmdText)
        if eb.SetCursorPosition then eb:SetCursorPosition(#cmdText) end
        if eb.SetFocus then eb:SetFocus() end
        return true
    end
    if ns.QuickReply then
        ns.QuickReply._suppressBlizzSlashRedirectUntil = (GetTime and GetTime() or 0) + 0.6
        if ns.QuickReply.PrepareTemporaryOfficialEditBox then
            ns.QuickReply:PrepareTemporaryOfficialEditBox(25)
        end
    end
    if _G.ChatFrameUtil and _G.ChatFrameUtil.OpenChat then
        pcall(_G.ChatFrameUtil.OpenChat, cmdText)
    elseif _G.ChatFrame_OpenChat then
        pcall(_G.ChatFrame_OpenChat, cmdText)
    end
    if ns.QuickReply and ns.QuickReply.ShowActiveOfficialEditBox then
        ns.QuickReply:ShowActiveOfficialEditBox()
    end
    return true
end

local function ExecuteCommandModalEntry(entry)
    if type(entry) ~= "table" then return end
    if entry.isSocialCentral then
        local scFn = _G.SlashCmdList and _G.SlashCmdList.SOCIALCENTRAL
        if type(scFn) == "function" then
            if commandsModalFrame then commandsModalFrame:Hide() end
            pcall(scFn, tostring(entry.subArg or ""))
            return
        end
    elseif type(entry.slashFn) == "function" and entry.canExec then
        if commandsModalFrame then commandsModalFrame:Hide() end
        local eb = (_G.ChatEdit_GetLastActiveWindow and _G.ChatEdit_GetLastActiveWindow())
            or (_G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.editBox)
            or nil
        pcall(entry.slashFn, "", eb)
        return
    end
    if commandsModalFrame then commandsModalFrame:Hide() end
    PrefillCommandInActiveChat(entry.insert or entry.cmd or "")
end

function UI._CreateCommandsModalCard(content, onSelectEntry)
    local card = CreateFrame("Frame", nil, content, "BackdropTemplate")
    card:SetSize(710, 68)

    local stripe = card:CreateTexture(nil, "ARTWORK", nil, 1)
    stripe:SetWidth(3)
    stripe:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    stripe:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
    stripe:SetTexture(WHITE8X8)
    card.stripe = stripe

    local fillBtn = Theme:CreateButton(card, 112, 22, L["Fill in Chat"], "default")
    Theme:AutoFitButton(fillBtn, 90, 14, 190)
    fillBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -10)
    fillBtn:SetScript("OnClick", function()
        local entry = card._cmdEntry
        if not entry then return end
        if commandsModalFrame then commandsModalFrame:Hide() end
        PrefillCommandInActiveChat(entry.insert or entry.cmd or "")
    end)
    card.fillBtn = fillBtn

    local runBtn = Theme:CreateButton(card, 88, 22, L["Run"], "primary")
    Theme:AutoFitButton(runBtn, 72, 14, 150)
    runBtn:SetPoint("RIGHT", fillBtn, "LEFT", -6, 0)
    runBtn:SetScript("OnClick", function()
        if card._cmdEntry then
            onSelectEntry(card._cmdEntry)
        end
    end)
    card.runBtn = runBtn

    local cmdTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    cmdTxt:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -9)
    cmdTxt:SetJustifyH("LEFT")
    cmdTxt:SetWordWrap(true)
    card.cmdTxt = cmdTxt

    local descTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    descTxt:SetPoint("TOPLEFT", cmdTxt, "BOTTOMLEFT", 0, -4)
    descTxt:SetJustifyH("LEFT")
    descTxt:SetWordWrap(true)
    if descTxt.SetSpacing then descTxt:SetSpacing(2) end
    card.descTxt = descTxt

    local aliasTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    aliasTxt:SetPoint("TOPLEFT", descTxt, "BOTTOMLEFT", 0, -4)
    aliasTxt:SetJustifyH("LEFT")
    aliasTxt:SetWordWrap(true)
    card.aliasTxt = aliasTxt

    return card
end

function UI._PopulateCommandsModal(m)
    m:SetSize(784, 594)
    m:SetPoint("CENTER")
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    if type(UISpecialFrames) == "table" then
        local hasSpec = false
        for _, fn in ipairs(UISpecialFrames) do
            if fn == "SocialCentralCommandsModal" then
                hasSpec = true
                break
            end
        end
        if not hasSpec then
            table.insert(UISpecialFrames, "SocialCentralCommandsModal")
        end
    end
    m._scBlizzHeaderH = 34
    Theme:PrepareTopOverlayModal(m, 855, { aboveShownModals = true })

    local solid = m:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetAllPoints()
    solid:SetTexture(WHITE8X8)
    solid:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    m._solidOpaqueBg = solid

    local hdr = CreateFrame("Frame", nil, m)
    hdr:SetPoint("TOPLEFT", 14, -10)
    hdr:SetPoint("TOPRIGHT", -14, -10)
    hdr:SetHeight(26)

    local ico = Theme:CreateOfficialPortrait(hdr, "Interface\\Icons\\INV_Misc_Book_09", 24)
    ico:SetPoint("LEFT", hdr, "LEFT", 0, 0)

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("title"))
    titleFs:SetPoint("LEFT", ico, "RIGHT", 8, 0)
    titleFs:SetText(L["Official & Addon Commands"])
    m.titleFs = titleFs

    local closeX = Theme:CreateCloseButton(hdr, { size = 22, onClick = function() m:Hide() end })
    closeX:SetPoint("RIGHT", hdr, "RIGHT", 2, 0)
    m.closeX = closeX

    local helpBtn = Theme:CreateHelpButton(
        hdr,
        L["Official & Addon Commands"],
        L["Replaces the classic /ajuda (/help) chat wall of text with an organized, searchable window separating Official WoW commands & tips from commands registered by SocialCentral and your other installed addons."],
        L["Switch tabs at the top, click category or addon chips to filter, type any word to search, click 'Fill in Chat' to prefill a command ready for arguments, or click 'Run' on safe addon shortcuts."],
        18,
        {
            target = m,
            steps = {
                {
                    title = L["Official Commands & Blizzard Tips"],
                    tag = "1/2 · " .. L["Zero Chat Spam"],
                    text = L["Every built-in WoW slash command (chat channels, group tools, combat/macro conditionals, system tools) and localized Blizzard keyboard tips live here without flooding your chat window."],
                    target = m,
                },
                {
                    title = L["Addons & Live Search"],
                    tag = "2/2 · " .. L["All Installed Addons"],
                    text = L["See every command from SocialCentral alongside slash commands automatically detected from your other installed addons (such as Questie, DBM, or Auctionator) and filter or run them in 1 click."],
                    target = m,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", closeX, "LEFT", -6, 0)
    m.helpBtn = helpBtn
    local cmdTextSizeBtn = Theme.CreateHeaderTextSizeButton and Theme:CreateHeaderTextSizeButton(hdr, {
        minWidth = 26,
        height = 22,
        maxWidth = 38,
        tooltipAnchor = "ANCHOR_BOTTOMLEFT",
    }) or nil
    if cmdTextSizeBtn then
        cmdTextSizeBtn:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
        m.textSizeBtn = cmdTextSizeBtn
    end
    titleFs:SetPoint("RIGHT", cmdTextSizeBtn or helpBtn, "LEFT", -8, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)

    Theme:MakeMovable(m, {
        key = "commands_guide_modal",
        skipAutoRestore = true,
        handles = { hdr, m },
    })

    local tabOfficial = Theme:CreateButton(m, 168, 24, L["Official Commands"], "tab")
    Theme:AutoFitButton(tabOfficial, 138, 16, 260)
    tabOfficial:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -42)

    local tabAddons = Theme:CreateButton(m, 168, 24, L["Addon Commands"], "tab")
    Theme:AutoFitButton(tabAddons, 138, 16, 260)
    tabAddons:SetPoint("LEFT", tabOfficial, "RIGHT", 6, 0)

    local countFs = m:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    countFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
    countFs:SetPoint("TOP", tabOfficial, "TOP", 0, -5)
    countFs:SetJustifyH("RIGHT")
    countFs:SetWordWrap(false)
    m._countFs = countFs

    local searchIn = Theme:CreateEditBox(m, {
        name = "SocialCentralCommandsSearchBox",
        width = 240,
        height = 24,
        maxLetters = 64,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search command, alias, addon or description..."],
    })
    searchIn:SetPoint("LEFT", tabAddons, "RIGHT", 10, 0)
    searchIn:SetPoint("RIGHT", countFs, "LEFT", -10, 0)
    m._searchIn = searchIn

    local filterBar = CreateFrame("Frame", nil, m, "BackdropTemplate")
    filterBar:SetPoint("TOPLEFT", tabOfficial, "BOTTOMLEFT", 0, -8)
    filterBar:SetPoint("TOPRIGHT", m, "TOPRIGHT", -14, -8)
    filterBar:SetHeight(28)
    m._filterBar = filterBar

    local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
    listWrap:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -8)
    listWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 46)
    m._listWrap = listWrap

    local sf = CreateFrame("ScrollFrame", "SocialCentralCommandsScroll", listWrap, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", listWrap, "TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", listWrap, "BOTTOMRIGHT", -22, 4)
    sf:EnableMouseWheel(true)
    Theme:StyleScrollFrame(sf)

    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(720, 1)
    sf:SetScrollChild(content)
    sf:SetScript("OnMouseWheel", function(selfSf, delta)
        local cur = selfSf:GetVerticalScroll() or 0
        local maxS = math.max(0, (content:GetHeight() or 0) - (selfSf:GetHeight() or 0))
        selfSf:SetVerticalScroll(math.max(0, math.min(maxS, cur - delta * 42)))
    end)

    local emptyLbl = content:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    emptyLbl:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -14)
    emptyLbl:SetPoint("TOPRIGHT", content, "TOPRIGHT", -12, -14)
    emptyLbl:SetJustifyH("LEFT")
    emptyLbl:SetWordWrap(true)
    emptyLbl:SetText(L["No commands match your current search or filter."])
    emptyLbl:Hide()
    m._emptyLbl = emptyLbl

    local footerCloseBtn = Theme:CreateButton(m, 88, 24, L["Close"], "default")
    Theme:AutoFitButton(footerCloseBtn, 72, 16, 130)
    footerCloseBtn:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 11)
    footerCloseBtn:SetScript("OnClick", function() m:Hide() end)
    m._footerCloseBtn = footerCloseBtn

    local classicBtn = Theme:CreateButton(m, 164, 24, L["Classic Chat List"], "default")
    Theme:AutoFitButton(classicBtn, 128, 16, 250)
    classicBtn:SetPoint("RIGHT", footerCloseBtn, "LEFT", -8, 0)
    classicBtn:SetScript("OnClick", function()
        m:Hide()
        if ns.Chat and ns.Chat.RunClassicBlizzardHelpInChat then
            ns.Chat:RunClassicBlizzardHelpInChat()
        end
    end)
    m._classicBtn = classicBtn

    local footerInterceptCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
    footerInterceptCb:SetSize(22, 22)
    footerInterceptCb:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 12, 12)
    local footerCbLbl = footerInterceptCb:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    footerCbLbl:SetPoint("LEFT", footerInterceptCb, "RIGHT", 4, 0)
    footerCbLbl:SetPoint("RIGHT", classicBtn, "LEFT", -10, 0)
    footerCbLbl:SetJustifyH("LEFT")
    footerCbLbl:SetWordWrap(true)
    if footerCbLbl.SetMaxLines then footerCbLbl:SetMaxLines(2) end
    footerCbLbl:SetText(L["Open this window on /ajuda (/help) instead of chat spam"])
    local flw = (footerCbLbl.GetStringWidth and math.ceil(footerCbLbl:GetStringWidth() or 0)) or 240
    local maxCbLblW = math.max(180, (m:GetWidth() or 784) - 44 - (footerCloseBtn:GetWidth() or 88) - (classicBtn:GetWidth() or 164) - 34)
    if footerInterceptCb.SetHitRectInsets then
        footerInterceptCb:SetHitRectInsets(0, -(math.min(maxCbLblW, flw) + 8), 0, 0)
    end
    footerInterceptCb:SetScript("OnClick", function(selfCb)
        local on = selfCb:GetChecked() and true or false
        if ns.db and ns.db.settings then
            ns.db.settings.slashHelpWindowEnabled = on
        end
        ns:Emit("SETTINGS_UPDATED")
        if ns.Settings and ns.Settings.Refresh then
            ns.Settings:Refresh()
        end
    end)
    m._footerInterceptCb = footerInterceptCb
    m._footerCbLbl = footerCbLbl

    m._activeTab = "official"
    m._officialCat = "all"
    m._addonFilter = "all"
    m._cards = {}
    m._filterBtns = {}

    local function AcquireFilterButton(idx)
        local b = m._filterBtns[idx]
        if not b then
            b = Theme:CreateButton(filterBar, 88, 22, "", "default")
            m._filterBtns[idx] = b
        end
        return b
    end

    local function RefreshFilterBar(addonNames)
        local defs = {}
        if m._activeTab == "official" then
            defs = {
                { key = "all", label = L["All"] },
                { key = "chat", label = L["Chat"] },
                { key = "group", label = L["Group"] },
                { key = "macro", label = L["Macros & Combat"] },
                { key = "system", label = L["System"] },
                { key = "tips", label = L["WoW Tips"] },
            }
        else
            defs[#defs + 1] = { key = "all", label = L["All Addons"] }
            defs[#defs + 1] = { key = "SocialCentral", label = "SocialCentral" }
            for _, an in ipairs(addonNames or {}) do
                defs[#defs + 1] = { key = an, label = an }
            end
        end
        local shownBtns = {}
        local selVal = (m._activeTab == "official") and m._officialCat or m._addonFilter
        for i, fd in ipairs(defs) do
            local fb = AcquireFilterButton(i)
            fb._filterKey = fd.key
            Theme:SetButtonText(fb, fd.label)
            Theme:AutoFitButton(fb, 54, 14, 180)
            local isSel = (selVal == fd.key)
            Theme:StyleButton(fb, isSel and "primary" or "default")
            Theme:SetButtonActive(fb, isSel, isSel and "primary" or "default")
            fb:SetScript("OnClick", function()
                if m._activeTab == "official" then
                    m._officialCat = fb._filterKey
                else
                    m._addonFilter = fb._filterKey
                end
                m:RenderList(true)
            end)
            fb:Show()
            shownBtns[#shownBtns + 1] = fb
        end
        for i = #defs + 1, #m._filterBtns do
            m._filterBtns[i]:Hide()
        end
        local fh = Theme:FlowButtonGroup(filterBar, shownBtns, 6, 5, 4)
        filterBar:SetHeight(math.max(28, fh + 4))
    end

    function m:RenderList(resetScroll)
        local p = Theme:GetPalette()
        local catalog = (ns.Chat and ns.Chat.GetCommandsCatalog) and ns.Chat:GetCommandsCatalog() or { official = {}, addons = {}, addonNames = {} }
        RefreshFilterBar(catalog.addonNames)

        Theme:StyleButton(tabOfficial, "tab")
        Theme:SetButtonActive(tabOfficial, m._activeTab == "official", "tab")
        Theme:StyleButton(tabAddons, "tab")
        Theme:SetButtonActive(tabAddons, m._activeTab == "addons", "tab")

        local rawQ = Compat and Compat.Trim and Compat.Trim(searchIn:GetText() or "") or (searchIn:GetText() or "")
        local qFold = (ns.Chat and ns.Chat.FoldSearchText) and ns.Chat:FoldSearchText(rawQ) or rawQ:lower()

        local sourceList = (m._activeTab == "official") and (catalog.official or {}) or (catalog.addons or {})
        local filtered = {}
        for _, item in ipairs(sourceList) do
            local passCat = true
            if m._activeTab == "official" then
                passCat = (m._officialCat == "all") or (item.category == m._officialCat)
            else
                passCat = (m._addonFilter == "all") or (item.addonName == m._addonFilter)
            end
            if passCat then
                if qFold == "" then
                    filtered[#filtered + 1] = item
                else
                    local hay = tostring(item.cmd or "") .. " " .. tostring(item.desc or "") .. " " .. tostring(item.addonName or "") .. " " .. tostring(item.catLabel or "") .. " " .. table.concat(item.aliases or {}, " ")
                    local hFold = (ns.Chat and ns.Chat.FoldSearchText) and ns.Chat:FoldSearchText(hay) or hay:lower()
                    if hFold:find(qFold, 1, true) then
                        filtered[#filtered + 1] = item
                    end
                end
            end
        end

        countFs:SetText((#filtered == 1) and L["1 command"] or string.format(L["%d commands"], #filtered))
        if m._footerInterceptCb then
            local s = ns.db and ns.db.settings
            m._footerInterceptCb:SetChecked((not s) or (s.slashHelpWindowEnabled ~= false))
        end

        local wrapW = listWrap:GetWidth() or 756
        if wrapW < 400 then wrapW = 756 end
        local cw = math.max(400, math.floor(wrapW - 30))
        content:SetWidth(cw)

        if #filtered == 0 then
            for _, c in ipairs(m._cards) do c:Hide() end
            emptyLbl:Show()
            content:SetHeight(120)
            if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
            sf:SetVerticalScroll(0)
            return
        end
        emptyLbl:Hide()

        local yCursor = 2
        for idx, item in ipairs(filtered) do
            local card = m._cards[idx]
            if not card then
                card = UI._CreateCommandsModalCard(content, ExecuteCommandModalEntry)
                m._cards[idx] = card
            end
            card._cmdEntry = item
            Theme:ApplyBackdrop(card, (idx % 2 == 1) and "row" or "rowAlt", p)

            local isTip = (item.isTip == true)
            local canRun = (not isTip) and (item.canExec == true)
            card.fillBtn:SetShown(not isTip)
            card.runBtn:SetShown(canRun)
            if isTip then
                card.stripe:SetVertexColor(0.95, 0.78, 0.25, 0.85)
            elseif m._activeTab == "official" then
                card.stripe:SetVertexColor(0.98, 0.76, 0.24, 0.90)
            elseif item.isSocialCentral then
                card.stripe:SetVertexColor(0.28, 0.72, 1.00, 0.92)
            else
                card.stripe:SetVertexColor(0.68, 0.46, 0.96, 0.90)
            end

            local btnAreaW = 0
            if not isTip then
                Theme:SetButtonText(card.fillBtn, L["Fill in Chat"])
                local fw = Theme:AutoFitButton(card.fillBtn, 90, 14, 190) or 100
                Theme:StyleButton(card.fillBtn, canRun and "default" or "primary")
                btnAreaW = fw + 14
                if canRun then
                    Theme:SetButtonText(card.runBtn, L["Run"])
                    local rw = Theme:AutoFitButton(card.runBtn, 72, 14, 150) or 80
                    Theme:StyleButton(card.runBtn, "primary")
                    btnAreaW = btnAreaW + rw + 8
                end
            end

            local cardW = cw - 4
            local textW = math.max(220, cardW - 22 - btnAreaW - 10)
            card.cmdTxt:SetWidth(textW)
            card.descTxt:SetWidth(textW)
            card.aliasTxt:SetWidth(math.max(240, cardW - 24))
            if p and p.text then
                card.descTxt:SetTextColor(p.text[1], p.text[2], p.text[3])
            end
            if p and p.textMuted then
                card.aliasTxt:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            end

            local badgeTag = (m._activeTab == "official")
                and ("  |cff9da7b5[" .. tostring(item.catLabel or L["Official WoW"]) .. "]|r")
                or ("  |cff58a6ff[" .. tostring(item.addonName or "Addon") .. "]|r")
            local cmdHex = isTip and "|cffffd24d" or (item.isSocialCentral and "|cff58d0ff" or "|cffffd24d")
            card.cmdTxt:SetText(cmdHex .. tostring(item.cmd or "?") .. "|r" .. badgeTag)
            card.descTxt:SetText(tostring(item.desc or ""))

            local extraAliases = {}
            local primLow = tostring(item.baseCmd or item.cmd or ""):lower()
            for _, al in ipairs(item.aliases or {}) do
                if tostring(al):lower() ~= primLow then
                    extraAliases[#extraAliases + 1] = al
                end
            end
            local hasAliases = (#extraAliases > 0)
            if hasAliases then
                card.aliasTxt:SetText(L["Also accepts:"] .. " " .. table.concat(extraAliases, ", "))
                card.aliasTxt:Show()
            else
                card.aliasTxt:SetText("")
                card.aliasTxt:Hide()
            end

            local cmdH = math.max(14, math.ceil((card.cmdTxt.GetStringHeight and card.cmdTxt:GetStringHeight()) or 14))
            local descH = math.max(14, math.ceil((card.descTxt.GetStringHeight and card.descTxt:GetStringHeight()) or 14))
            local alH = hasAliases and (math.max(12, math.ceil((card.aliasTxt.GetStringHeight and card.aliasTxt:GetStringHeight()) or 12)) + 4) or 0
            local cardH = math.max(isTip and 52 or 60, 10 + cmdH + 4 + descH + alH + 10)

            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -yCursor)
            card:SetSize(cardW, cardH)
            card:Show()
            yCursor = yCursor + cardH + 6
        end
        for idx = #filtered + 1, #m._cards do
            m._cards[idx]:Hide()
        end

        content:SetHeight(math.max(1, yCursor))
        if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
        local maxS = math.max(0, yCursor - (sf:GetHeight() or 0))
        if resetScroll then
            sf:SetVerticalScroll(0)
        elseif (sf:GetVerticalScroll() or 0) > maxS then
            sf:SetVerticalScroll(maxS)
        end
    end

    function m:ApplyTheme()
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(m, "window", p)
        if m._solidOpaqueBg and p and p.windowBg then
            m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
        end
        if m.titleFs and p then
            local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
            m.titleFs:SetTextColor(gc[1], gc[2], gc[3])
        end
        if m._countFs and p and p.textMuted then
            m._countFs:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
        end
        if m._emptyLbl and p and p.textMuted then
            m._emptyLbl:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
        end
        Theme:ApplyBackdrop(filterBar, "surface", p)
        Theme:ApplyBackdrop(listWrap, "inset", p)
        Theme:StyleButton(tabOfficial, "tab")
        Theme:SetButtonActive(tabOfficial, m._activeTab == "official", "tab")
        Theme:AutoFitButton(tabOfficial, 138, 16, 260)
        Theme:StyleButton(tabAddons, "tab")
        Theme:SetButtonActive(tabAddons, m._activeTab == "addons", "tab")
        Theme:AutoFitButton(tabAddons, 138, 16, 260)
        Theme:StyleButton(closeX, "default")
        if m.textSizeBtn then
            Theme:StyleButton(m.textSizeBtn, "default")
            Theme:AutoFitButton(m.textSizeBtn, 26, 8, 38)
            m.textSizeBtn:SetHeight(22)
        end
        Theme:AutoFitButton(footerCloseBtn, 72, 16, 150)
        Theme:StyleButton(footerCloseBtn, "default")
        Theme:AutoFitButton(classicBtn, 128, 16, 250)
        Theme:StyleButton(classicBtn, "default")
        if m._footerCbLbl and p and p.text then
            m._footerCbLbl:SetTextColor(p.text[1], p.text[2], p.text[3])
            if m._footerInterceptCb and m._footerInterceptCb.SetHitRectInsets then
                local w = (m._footerCbLbl.GetStringWidth and math.ceil(m._footerCbLbl:GetStringWidth() or 0)) or 240
                local lim = math.max(180, (m:GetWidth() or 784) - 44 - (footerCloseBtn:GetWidth() or 88) - (classicBtn:GetWidth() or 164) - 34)
                m._footerInterceptCb:SetHitRectInsets(0, -(math.min(lim, w) + 8), 0, 0)
            end
        end
        if helpBtn and helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
        if Theme.StyleEditBox then Theme:StyleEditBox(searchIn) end
        local sb = sf.ScrollBar or (sf.GetName and sf:GetName() and _G[sf:GetName() .. "ScrollBar"]) or nil
        if sb then sb._scStyledSig = nil end
        Theme:StyleScrollFrame(sf)
        m:RenderList(false)
    end

    tabOfficial:SetScript("OnClick", function()
        m._activeTab = "official"
        m:RenderList(true)
    end)
    tabAddons:SetScript("OnClick", function()
        m._activeTab = "addons"
        m:RenderList(true)
    end)
    searchIn:HookScript("OnTextChanged", function()
        if not m:IsShown() then
            return
        end
        local txtNow = searchIn:GetText() or ""
        m._searchSeq = (m._searchSeq or 0) + 1
        if txtNow == "" or not (C_Timer and C_Timer.After) then
            m:RenderList(true)
            return
        end
        local seqSnap = m._searchSeq
        C_Timer.After(0.08, function()
            if m._searchSeq == seqSnap and m:IsShown() then
                m:RenderList(true)
            end
        end)
    end)
    m:HookScript("OnShow", function()
        m:RenderList(false)
    end)
    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            if m:IsShown() then
                m:ApplyTheme()
            end
        end)
    end
    ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
        if m:IsShown() then
            m:RenderList(false)
        end
    end)

    return m
end

function UI._EnsureCommandsModal()
    if commandsModalFrame and commandsModalFrame._scBuiltOk then
        return commandsModalFrame
    end
    local built = Theme:BuildAtomicFrame("SocialCentralCommandsModal", function()
        return CreateFrame("Frame", "SocialCentralCommandsModal", UIParent, "BackdropTemplate")
    end, UI._PopulateCommandsModal, function()
        commandsModalFrame = nil
    end)
    commandsModalFrame = built
    return built
end

function UI:OpenCommandsModal(tabKey, addonFilter)
    local m = UI._EnsureCommandsModal()
    if not m then
        return
    end
    if tabKey == "official" or tabKey == "addons" then
        m._activeTab = tabKey
    end
    if type(addonFilter) == "string" and addonFilter ~= "" then
        m._addonFilter = addonFilter
    else
        m._addonFilter = "all"
    end
    m._scBlizzHeaderH = 34
    Theme:PrepareTopOverlayModal(m, 855, { aboveShownModals = true })
    m:ApplyTheme()
    m:RenderList(true)
    m:Show()
    m:Raise()
end

function UI:Toggle()
    if Compat and Compat.IsMainWindowEnabled and not Compat.IsMainWindowEnabled() then
        if frame and frame:IsShown() and not embeddedState.active then
            frame:Hide()
        end
        if ns.Settings and ns.Settings.Toggle then
            ns.Settings:Toggle()
        elseif ns.Settings and ns.Settings.Open then
            ns.Settings:Open("overview")
        end
        return
    end
    if not (frame and frame._scBuiltOk) then
        self:ShowHub()
        return
    end
    if frame:IsShown() and not embeddedState.active then
        frame:Hide()
    else
        self:ShowHub()
    end
end

for ev, domains in pairs(UI._EVENT_DOMAINS) do
    ns:On(ev, function()
        UI:QueueRefresh(false, domains, true)
    end)
end

ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
    if frame and frame.tabBar then
        frame.tabBar._scLastStripSig = nil
    end
    for embTabKey, emb in pairs(embedContainers) do
        if emb then
            emb._scEmbedThemeSig = nil
            if emb.IsShown and emb:IsShown() then
                pcall(ApplySingleEmbedTheme, embTabKey, true)
            end
        end
    end
    UI:QueueRefresh(false, "all")
end)

ns:On("WATCHLIST_DISAMBIGUATE", function(entryId)
    if entryId and UI:IsMainVisible() then
        UI:OpenWatchlistDisambiguation(entryId)
    end
end)

ns.RegisterEvent(UI, "PLAYER_REGEN_DISABLED", UpdateWhoButtons)
ns.RegisterEvent(UI, "PLAYER_REGEN_ENABLED", function()
    UpdateWhoButtons()
    if frame and not embeddedState.active and UIParent and frame.GetParent and frame:GetParent() ~= UIParent then
        RestoreStandalonePlacement()
        UI:EnsureMainFrameDraggable()
    end
    for _, cont in pairs(embedContainers) do
        if cont and not cont._active and UIParent and cont.GetParent and cont:GetParent() ~= UIParent then
            pcall(cont.SetParent, cont, UIParent)
        end
    end
    if embeddedState.active and embeddedState.combatOverlay and embeddedState.host then
        local h = embeddedState.host
        if h.IsShown and h:IsShown() and IsSafeHostObj(h, true) then
            UI:_StopCombatOverlayTracker(frame)
            if frame:GetParent() ~= h then
                pcall(frame.SetParent, frame, h)
            end
            embeddedState.combatOverlay = nil
            local lp, rp, tp, bp = 6, 6, 56, 6
            if h == _G.WorldMapFrame then
                lp, rp, tp, bp = 6, 6, 26, 6
            elseif IsSocialHostFrame(h) then
                lp, rp, tp, bp = 6, 6, 58, 6
            elseif h == _G.CommunitiesFrame or h == _G.GuildFrame or h == _G.CharacterFrame then
                lp, rp, tp, bp = 4, 4, 21, 4
            end
            local hw = (h.GetWidth and h:GetWidth()) or 410
            local hh = (h.GetHeight and h:GetHeight()) or 675
            local hStrata = h.GetFrameStrata and h:GetFrameStrata() or "MEDIUM"
            local hostMax = ScanEmbeddedHostContentMax(h)
            local baseHostLvl = (h.GetFrameLevel and h:GetFrameLevel()) or 1
            local embedLvl = math.min(2500, math.max(520, baseHostLvl + 30, hostMax + 12))
            frame:SetAlpha(1)
            frame:SetFrameStrata(hStrata)
            frame:SetFrameLevel(embedLvl)
            frame:ClearAllPoints()
            frame:SetSize(math.max(260, hw - lp - rp), math.max(240, hh - tp - bp))
            frame:SetPoint("TOPLEFT", h, "TOPLEFT", lp, -tp)
            frame:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -rp, bp)
            ElevateEmbeddedHostChrome(h, embedLvl + 45)
            HideCharacterHostSubframes(h, false)
            UI:SyncFrameSectionLayers()
        end
    end
    for key, cont in pairs(embedContainers) do
        if cont and cont._active and cont._combatOverlay and cont._host then
            local h = cont._host
            local spec = EMBED_HOST_SPECS[key]
            if spec and h.IsShown and h:IsShown() and IsSafeHostObj(h, true) then
                UI:_StopCombatOverlayTracker(cont)
                if cont:GetParent() ~= h then
                    pcall(cont.SetParent, cont, h)
                end
                cont._combatOverlay = nil
                local lp, rp, tp, bp = spec.pad[1], spec.pad[2], spec.pad[3], spec.pad[4]
                local hw = (h.GetWidth and h:GetWidth()) or 780
                local hh = (h.GetHeight and h:GetHeight()) or 520
                local hStrata = h.GetFrameStrata and h:GetFrameStrata() or "MEDIUM"
                local hostMax = ScanEmbeddedHostContentMax(h)
                local baseHostLvl = (h.GetFrameLevel and h:GetFrameLevel()) or 1
                local embedLvl = math.min(2500, math.max(spec.minEmbedLevel or 520, baseHostLvl + 30, hostMax + 12))
                cont:SetAlpha(1)
                cont:SetFrameStrata(hStrata)
                cont:SetFrameLevel(embedLvl)
                cont:ClearAllPoints()
                cont:SetSize(math.max(260, hw - lp - rp), math.max(240, hh - tp - bp))
                cont:SetPoint("TOPLEFT", h, "TOPLEFT", lp, -tp)
                cont:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -rp, bp)
                ElevateEmbeddedHostChrome(h, embedLvl + 45)
                HideCharacterHostSubframes(h, false)
                UI:SyncFrameSectionLayers(cont)
            end
        end
    end
    if MapCoex.suppressed then
        for h, rec in pairs(MapCoex.suppressed) do
            if rec and type(rec.overlayAlphas) == "table" then
                for ov, origA in pairs(rec.overlayAlphas) do
                    if ov and ov.GetParent and ov:GetParent() == h and ov.SetAlpha then
                        pcall(ov.SetAlpha, ov, origA or 1)
                        rec.overlayAlphas[ov] = nil
                    end
                end
            end
        end
    end
    if UI.SyncWorldMapHostCoexistence and (MapCoex.pendingAfterCombat or (_G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown())) then
        UI:SyncWorldMapHostCoexistence()
    end
end)
ns.RegisterEvent(UI, "PLAYER_GUILD_UPDATE", function(_, _, unit)
    local cleanUnit = (unit ~= nil and Safe and Safe.String) and Safe.String(unit) or nil
    if unit == nil or cleanUnit == "player" then
        UI:QueueRefresh(false)
    end
end)

if Theme and Theme.RegisterViewportListener then
    Theme:RegisterViewportListener("main", function()
        if not frame or embeddedState.active or frame._scLocked then
            return
        end
        if UIParent and frame:GetParent() ~= UIParent then
            return
        end
        RestoreStandalonePlacement()
        if frame._scReflowResize then
            frame._scReflowResize()
        end
        UI:SyncFrameSectionLayers()
    end)
end

UI:InstallWorldMapCoexistenceHooks()
