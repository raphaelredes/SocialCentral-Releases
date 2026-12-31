local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local Compat = ns.Compat
local Store = ns.Store
local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local CHAT_UNREAD_QUICK_COLOR = { 1.0, 0.40, 0.35 }

local SocialPanels = {}
ns.SocialPanels = SocialPanels

local ROLE_BADGES = {
    TANK = "|cff58a6ff[T]|r",
    HEALER = "|cff3fb950[H]|r",
    DAMAGER = "|cffff7b72[D]|r",
    NONE = "",
}

local PROF_LABELS = {
    NONE = L["None"],
    ALCHEMY = L["Alchemy"],
    BLACKSMITHING = L["Blacksmithing"],
    ENCHANTING = L["Enchanting"],
    ENGINEERING = L["Engineering"],
    HERBALISM = L["Herbalism"],
    LEATHERWORKING = L["Leatherworking"],
    MINING = L["Mining"],
    SKINNING = L["Skinning"],
    TAILORING = L["Tailoring"],
    FISHING = L["Fishing"],
    FIRST_AID = L["First Aid"],
    COOKING = L["Cooking"],
}
SocialPanels.PROF_LABELS = PROF_LABELS

SocialPanels._trackedModals = SocialPanels._trackedModals or {}

function SocialPanels._IsForbidden(obj)
    if not (obj and obj.IsForbidden) then
        return false
    end
    local okF, forb = pcall(obj.IsForbidden, obj)
    return (not okF) or (forb == true)
end

function SocialPanels._RefreshModalSubtreeTheme(root, p, depth)
    if (not root) or (depth <= 0) or SocialPanels._IsForbidden(root) then
        return
    end
    if not root.GetChildren then
        return
    end
    local function VisitThemeChild(child)
        if child and (not SocialPanels._IsForbidden(child)) then
            if child._scIsHelpBtn and child.RefreshTheme then
                child:RefreshTheme()
            elseif child._scIsCloseButton and Theme and Theme.StyleButton then
                Theme:StyleButton(child, "default")
            elseif child._scHooksInstalled and child._scVariant and Theme and Theme.StyleButton then
                Theme:StyleButton(child, child._scVariant)
                if child._scActive and Theme.SetButtonActive then
                    Theme:SetButtonActive(child, true, child._scVariant)
                end
            elseif child.GetObjectType then
                local oType = child:GetObjectType()
                if oType == "EditBox" and Theme and Theme.StyleEditBox and not child._scSkipEditStyle then
                    Theme:StyleEditBox(child)
                elseif oType == "CheckButton" and Theme and Theme.StyleCheckbox then
                    Theme:StyleCheckbox(child)
                elseif oType == "ScrollFrame" and Theme and Theme.StyleScrollFrame then
                    local sb = child.ScrollBar or (child.GetName and child:GetName() and _G[child:GetName() .. "ScrollBar"]) or nil
                    if sb then sb._scStyledSig = nil end
                    Theme:StyleScrollFrame(child)
                elseif child._scBackdropSig and Theme and Theme.ApplyBackdrop then
                    local k = tostring(child._scBackdropSig):match("^([^:]+)") or "surface"
                    Theme:ApplyBackdrop(child, k, p)
                end
            end
            if depth > 1 and (not child._scIsCloseButton) and (not child._scIsHelpBtn) then
                SocialPanels._RefreshModalSubtreeTheme(child, p, depth - 1)
            end
        end
    end
    local function VisitThemeChildren(...)
        local n = select("#", ...)
        for i = 1, n do
            VisitThemeChild(select(i, ...))
        end
    end
    VisitThemeChildren(root:GetChildren())
end

function SocialPanels:TrackModal(m, customRefreshFn)
    if not m then return end
    m._scBlizzHeaderH = m._scBlizzHeaderH or 34
    for _, entry in ipairs(self._trackedModals) do
        if entry.frame == m then
            if customRefreshFn then entry.refresh = customRefreshFn end
            return
        end
    end
    self._trackedModals[#self._trackedModals + 1] = { frame = m, refresh = customRefreshFn }
end

local function AddHelp(parent, anchorTo, title, whatText, howText, point, relPoint, xOff, yOff, opts)
    if not (Theme and Theme.CreateHelpButton) then return nil end
    local h = Theme:CreateHelpButton(parent, title, whatText, howText, 18, opts)
    h:SetPoint(point or "LEFT", anchorTo, relPoint or "RIGHT", xOff or 6, yOff or 0)
    return h
end


local DEFAULT_FOLDER_PRESETS = { "Dungeons", "Raid", "PvP", "Craft" }

local function LoadSocialModals(cb, key)
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then return end
    if ns.LoadOnDemandModule then
        ns:LoadOnDemandModule("SocialCentral_Modals", cb, { queueKey = key or ":spModals" })
    end
end

function SocialPanels:OpenSocialMetaModal(displayName, rawKey, contextItem)
    if self._openSocialMetaModalImpl then
        return self:_openSocialMetaModalImpl(displayName, rawKey, contextItem)
    end
    LoadSocialModals(function()
        if SocialPanels._openSocialMetaModalImpl then SocialPanels:_openSocialMetaModalImpl(displayName, rawKey, contextItem) end
    end, ":socialMeta")
end

function SocialPanels:OpenSocialExportImportModal(focusImport)
    if self._openSocialExportImportModalImpl then
        return self:_openSocialExportImportModalImpl(focusImport)
    end
    LoadSocialModals(function()
        if SocialPanels._openSocialExportImportModalImpl then SocialPanels:_openSocialExportImportModalImpl(focusImport) end
    end, ":socialExpImp")
end

function SocialPanels:OpenProfessionModal()
    if self._openProfessionModalImpl then
        return self:_openProfessionModalImpl()
    end
    LoadSocialModals(function()
        if SocialPanels._openProfessionModalImpl then SocialPanels:_openProfessionModalImpl() end
    end, ":profModal")
end

local function OpenCreateRoomModal()
    if SocialPanels._openCreateRoomModalImpl then
        return SocialPanels:_openCreateRoomModalImpl()
    end
    LoadSocialModals(function()
        if SocialPanels._openCreateRoomModalImpl then SocialPanels:_openCreateRoomModalImpl() end
    end, ":createRoom")
end

local function OpenRoomInviteModal(roomId)
    if SocialPanels._openRoomInviteModalImpl then
        return SocialPanels:_openRoomInviteModalImpl(roomId)
    end
    LoadSocialModals(function()
        if SocialPanels._openRoomInviteModalImpl then SocialPanels:_openRoomInviteModalImpl(roomId) end
    end, ":roomInvite")
end


--------------------------------------------------------------------------------
-- Shared Responsive Flow Helper
--------------------------------------------------------------------------------
local function LayoutButtonFlow(container, buttons, startX, startY, maxRowW, rowStep, gap)
    local x = 0
    local rows = 1
    local gapPx = gap or 4
    local stepY = rowStep or 24
    local limitW = math.floor(math.max(120, maxRowW or 360) + 0.5)
    local baseX = math.floor((startX or 0) + 0.5)
    local baseY = math.floor((startY or 0) + 0.5)
    for _, btn in ipairs(buttons) do
        if btn and btn:IsShown() then
            local bw = math.floor((btn._scAutoFitW or btn:GetWidth() or 60) + 0.5)
            if x > 0 and (x + bw) > limitW then
                x = 0
                rows = rows + 1
            end
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", container, "TOPLEFT", baseX + x, baseY - (rows - 1) * stepY)
            x = x + bw + gapPx
        end
    end
    return rows
end

--------------------------------------------------------------------------------
-- Group & Recent Companions Tab Panel
--------------------------------------------------------------------------------
local GROUP_CLASS_ORDER = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

local function GetLocalizedClassShort(cf)
    local loc = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cf]) or cf or "?"
    return loc
end

local function ResolveRecentCompanionPresence(item)
    if type(item) ~= "table" then
        return false, false, "unknown"
    end
    if item.inCurrentGroup == true then
        return true, false, "online"
    end
    local lk = item.lookupKey or (item.displayName and Compat.ParseCharacterFields and Compat.ParseCharacterFields(item.displayName))
    if lk and ns.Store and ns.Store.socialByLookup and ns.Store.socialByLookup[lk] then
        return true, false, "online"
    end
    local wlEntry = lk and ns.Watchlist and ns.Watchlist.GetEntry and ns.Watchlist:GetEntry(lk) or nil
    if wlEntry then
        if wlEntry.status == "online" then
            return true, false, "online"
        elseif wlEntry.status == "offline" then
            return false, true, "offline"
        end
    end
    local dirRow = lk and ns.Store and ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[lk] or nil
    if dirRow then
        if dirRow.online == true then
            return true, false, "online"
        end
        return false, true, "offline"
    end
    return false, false, "unknown"
end

function SocialPanels:GetRecentPlayerCandidates(limit)
    local cap = tonumber(limit) or 14
    local candidates = {}
    local seenCand = {}
    local function AddCand(name, classFile, note, isLeaver, tag)
        if type(name) ~= "string" or name == "" then return end
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(name)
        local disp = (parsed and parsed.displayName) or name
        local lk = (parsed and parsed.lookupKey) or disp:lower()
        if lk == "" or seenCand[lk] then return end
        if Compat.IsMe and Compat.IsMe(disp) then return end
        seenCand[lk] = true
        candidates[#candidates + 1] = {
            name = disp,
            lookupKey = lk,
            classFile = classFile,
            note = note,
            isLeaver = isLeaver == true,
            tag = tag,
        }
    end

    local leaverDetails = ns.Group and ns.Group._earlyLeaverDetails
    if type(leaverDetails) == "table" then
        local leaverList = {}
        for _, info in pairs(leaverDetails) do
            if type(info) == "table" and info.name and info.name ~= "" then
                leaverList[#leaverList + 1] = info
            end
        end
        table.sort(leaverList, function(a, b)
            if (a.leftAt or 0) ~= (b.leftAt or 0) then
                return (a.leftAt or 0) > (b.leftAt or 0)
            end
            local na = tostring(a.name or "")
            local nb = tostring(b.name or "")
            if na ~= nb then return na < nb end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
        for _, info in ipairs(leaverList) do
            AddCand(info.name, info.classFile, info.note, true, L["Left early"])
            if #candidates >= cap then return candidates end
        end
    end

    local comps = (Store and Store.GetRecentCompanionsList) and (Store:GetRecentCompanionsList() or {}) or {}
    for _, c in ipairs(comps) do
        if c and c.displayName and c.displayName ~= "" then
            AddCand(c.displayName, c.classFile, nil, false, c.area or L["Recent Companions"])
            if #candidates >= cap then return candidates end
        end
    end

    if ns.Nearby and ns.Nearby.GetList then
        local nearList = ns.Nearby:GetList() or {}
        for _, nItem in ipairs(nearList) do
            if nItem and nItem.displayName and nItem.displayName ~= "" then
                AddCand(nItem.displayName, nItem.classFile, nil, false, nItem.area or L["Nearby"])
                if #candidates >= cap then return candidates end
            end
        end
    end
    return candidates
end

function SocialPanels:GetRecentGuildSuggestions(limit)
    local cap = tonumber(limit) or 14
    local myGuild = (Compat and Compat.GuildName and Compat.GuildName()) or nil
    if (not myGuild or myGuild == "") and GetGuildInfo and ns.Safe then
        myGuild = ns.Safe.String(ns.Safe.Call(GetGuildInfo, "player"))
    end
    local myGuildLow = (myGuild and myGuild ~= "") and ((Compat.LowerUtf8 and Compat.LowerUtf8(myGuild)) or myGuild:lower()) or ""
    local out = {}
    local seen = {}

    local function AddGuild(rawGuild, stanceHint, sourceLabel, faction)
        if type(rawGuild) ~= "string" then return end
        local gTrim = (Compat.Trim and Compat.Trim(rawGuild)) or rawGuild:match("^%s*(.-)%s*$")
        if not gTrim or gTrim == "" then return end
        local gLow = (Compat.LowerUtf8 and Compat.LowerUtf8(gTrim)) or gTrim:lower()
        if gLow == "" or (myGuildLow ~= "" and gLow == myGuildLow) or seen[gLow] then
            return
        end
        seen[gLow] = true
        local st = stanceHint
        if not st and ns.Clan and ns.Clan.LookupGuildStance then
            st = ns.Clan:LookupGuildStance(gTrim)
        end
        out[#out + 1] = {
            guild = gTrim,
            stance = st,
            source = sourceLabel,
            faction = faction,
        }
    end

    if ns.Spotter and ns.Spotter.GetActiveTargets then
        for _, t in ipairs(ns.Spotter:GetActiveTargets() or {}) do
            if t and t.guild and t.guild ~= "" and t.stance ~= "SAME" then
                AddGuild(t.guild, t.stance, L["Target Radar"], t.faction)
                if #out >= cap then return out end
            end
        end
    end
    if ns.Nearby and ns.Nearby.GetList then
        for _, nItem in ipairs(ns.Nearby:GetList() or {}) do
            if nItem and nItem.guild and nItem.guild ~= "" then
                AddGuild(nItem.guild, nil, L["Nearby"], nItem.faction)
                if #out >= cap then return out end
            end
        end
    end
    if Store and Store.socialDirectory then
        for _, dItem in pairs(Store.socialDirectory) do
            if dItem and dItem.guild and dItem.guild ~= "" then
                AddGuild(dItem.guild, nil, L["Social"], dItem.faction)
                if #out >= cap then return out end
            end
        end
    end
    return out
end

function SocialPanels:ConfirmRemoveAccountIgnore(lookupKey, displayName, onDone)
    if not (Store and Store.RemoveAccountIgnore) then return end
    local key = lookupKey or displayName
    if not key or key == "" then return end
    local disp = displayName or key
    local function DoUnblock()
        Store:RemoveAccountIgnore(key, true)
        ns:Print("%s: %s", L["Account Ignore removed"], disp)
        if type(onDone) == "function" then onDone(false) end
    end
    if ns.UI and ns.UI.OpenConfirmModal then
        ns.UI:OpenConfirmModal({
            title = L["Unblock"],
            message = L["Are you sure you want to remove '%s' from your Account Ignore list?"]:format(disp),
            confirmText = L["Unblock"],
            confirmVariant = "danger",
            onConfirm = DoUnblock,
        })
    else
        DoUnblock()
    end
end

function SocialPanels:OpenAvoidReasonPopup(lookupKey, displayName, opts)
    opts = type(opts) == "table" and opts or {}
    local rawKey = lookupKey or displayName
    if type(rawKey) ~= "string" or rawKey == "" then return false end
    local disp = (type(displayName) == "string" and displayName ~= "") and displayName or rawKey
    if Compat and Compat.IsPlaceholderUnitName and (Compat.IsPlaceholderUnitName(rawKey) or Compat.IsPlaceholderUnitName(disp)) then
        return false
    end
    if rawKey:find("#", 1, true) or rawKey:find("|K", 1, true) or rawKey:find("@", 1, true)
        or disp:find("#", 1, true) or disp:find("|K", 1, true) or disp:find("@", 1, true)
    then
        ns:Print("%s", L["Use a character name (BattleTags are never stored)."])
        return false
    end
    if Compat and Compat.IsMe and Compat.IsMe(disp) then
        return false
    end

    local m = self._avoidReasonPopup
    if not m then
        m = CreateFrame("Frame", "SocialCentralAvoidReasonPopup", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(356, 152)
        m:EnableMouse(true)
        Theme:PrepareTopOverlayModal(m, 865)
        Theme:MakeMovable(m, { key = "popup_avoid_reason", skipAutoRestore = true })
        table.insert(UISpecialFrames, "SocialCentralAvoidReasonPopup")

        local ico = m:CreateTexture(nil, "OVERLAY")
        ico:SetSize(16, 16)
        ico:SetPoint("TOPLEFT", 14, -13)
        ico:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-NotReady")
        m.icon = ico

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("LEFT", ico, "RIGHT", 6, 0)
        title:SetPoint("RIGHT", m, "RIGHT", -60, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.noteIn then m.noteIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -8)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Avoid Reason"],
            L["Quickly add a short reason why you are avoiding this player so future tooltips, menus, warnings, and lists remind you immediately."],
            L["Type a brief reason and press Enter or click Avoid/Save (leave blank to flag without a note). Press Esc or Cancel to close without changing anything."],
            "RIGHT", "LEFT", -6, 0
        )

        local btnPreset = Theme:CreateButton(m, 80, 18, L["Left early"], "default")
        Theme:AutoFitButton(btnPreset, 66, 10, 114)
        btnPreset:SetPoint("TOPRIGHT", -14, -35)
        btnPreset:SetScript("OnClick", function()
            if m.noteIn then
                m.noteIn:SetText(L["Left dungeon/raid before completion"])
                if m.noteIn.SetCursorPosition then m.noteIn:SetCursorPosition(#(m.noteIn:GetText() or "")) end
                m.noteIn:SetFocus()
            end
        end)
        m.btnPreset = btnPreset

        local promptLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        promptLbl:SetPoint("TOPLEFT", 14, -38)
        promptLbl:SetPoint("RIGHT", btnPreset, "LEFT", -6, 0)
        promptLbl:SetJustifyH("LEFT")
        promptLbl:SetWordWrap(false)
        m.promptLbl = promptLbl

        local dateInfoFs = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        dateInfoFs:SetPoint("TOPLEFT", 14, -55)
        dateInfoFs:SetPoint("RIGHT", m, "RIGHT", -14, 0)
        dateInfoFs:SetJustifyH("LEFT")
        dateInfoFs:SetWordWrap(false)
        dateInfoFs:Hide()
        m.dateInfoFs = dateInfoFs

        local noteIn = Theme:CreateEditBox(m, {
            height = 24,
            maxLetters = 140,
            clearButton = true,
            placeholder = L["e.g. left on boss, ninja loot, toxic..."],
        })
        noteIn:SetPoint("TOPLEFT", 14, -58)
        noteIn:SetPoint("RIGHT", m, "RIGHT", -14, 0)
        m.noteIn = noteIn

        local footerSep = m:CreateTexture(nil, "ARTWORK")
        footerSep:SetHeight(1)
        footerSep:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 14, 44)
        footerSep:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 44)
        footerSep:SetColorTexture(0.55, 0.45, 0.25, 0.35)
        m.footerSep = footerSep

        local btnMore = Theme:CreateButton(m, 92, 22, L["More options..."], "default")
        Theme:AutoFitButton(btnMore, 82, 12, 136)
        btnMore:SetPoint("BOTTOMLEFT", 14, 12)
        btnMore:SetScript("OnClick", function()
            local tKey = m._targetKey
            local tDisp = m._targetDisp
            if m.noteIn then m.noteIn:ClearFocus() end
            m:Hide()
            if SocialPanels.OpenAddAvoidModal and (tDisp or tKey) then
                SocialPanels:OpenAddAvoidModal(tDisp or tKey, tKey or tDisp)
            end
        end)
        m.btnMore = btnMore

        local btnConfirm = Theme:CreateButton(m, 82, 22, L["Avoid"], "danger")
        Theme:AutoFitButton(btnConfirm, 72, 14, 126)
        btnConfirm:SetPoint("BOTTOMRIGHT", -14, 12)
        m.btnConfirm = btnConfirm

        local btnCancel = Theme:CreateButton(m, 78, 22, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 68, 12, 112)
        btnCancel:SetPoint("RIGHT", btnConfirm, "LEFT", -6, 0)
        btnCancel:SetScript("OnClick", function()
            if m.noteIn then m.noteIn:ClearFocus() end
            m:Hide()
        end)
        m.btnCancel = btnCancel

        local function SubmitAvoidReason()
            local tKey = m._targetKey
            local tDisp = m._targetDisp or tKey
            if not (tKey and Store) then
                m:Hide()
                return
            end
            local rawNote = (m.noteIn and m.noteIn:GetText()) or ""
            local cleanNote = (Compat and Compat.CleanInput and Compat.CleanInput(rawNote))
                or rawNote:match("^%s*(.-)%s*$")
                or ""
            if m._isEditExisting then
                if Store.SetSocialMeta then
                    Store:SetSocialMeta(tKey, { flag = "AVOID", note = cleanNote, displayName = tDisp })
                end
                local existingIgn, existingIgnKey = nil, nil
                if Store.GetAccountIgnore then
                    existingIgn, existingIgnKey = Store:GetAccountIgnore(tKey)
                end
                if existingIgn and Store.SetAccountIgnore then
                    Store:SetAccountIgnore(existingIgnKey or tKey, {
                        name = tDisp,
                        reason = existingIgn.reason or "OTHER",
                        note = cleanNote,
                        hideChat = existingIgn.hideChat,
                    })
                end
                if cleanNote ~= "" then
                    ns:Print("|cffff4d4d[!] %s|r (%s)", L["Avoid reason updated for %s."]:format(tDisp), cleanNote)
                else
                    ns:Print("|cffff4d4d[!] %s|r", L["Avoid reason updated for %s."]:format(tDisp))
                end
            else
                if Store.FlagPlayerAvoid then
                    Store:FlagPlayerAvoid(tKey, (cleanNote ~= "") and cleanNote or nil, tDisp)
                elseif Store.SetSocialMeta then
                    Store:SetSocialMeta(tKey, { flag = "AVOID", note = (cleanNote ~= "") and cleanNote or nil, displayName = tDisp })
                end
                if cleanNote ~= "" then
                    ns:Print("|cffff4d4d[!] %s|r (%s)", L["%s added to your Avoid list."]:format(tDisp), cleanNote)
                else
                    ns:Print("|cffff4d4d[!] %s|r", L["%s added to your Avoid list."]:format(tDisp))
                end
            end
            if m.noteIn then m.noteIn:ClearFocus() end
            local cb = m._onDone
            m._onDone = nil
            m:Hide()
            if ns.Emit then
                ns:Emit("SOCIAL_UPDATED")
                ns:Emit("GROUP_UPDATED")
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
            end
            if type(cb) == "function" then
                cb(true)
            end
        end

        btnConfirm:SetScript("OnClick", SubmitAvoidReason)
        noteIn:SetScript("OnEnterPressed", SubmitAvoidReason)
        noteIn:SetScript("OnEscapePressed", function(selfBox)
            selfBox:ClearFocus()
            m:Hide()
        end)
        m:HookScript("OnHide", function()
            m._onDone = nil
            m._targetKey = nil
            m._targetDisp = nil
        end)

        self._avoidReasonPopup = m
        SocialPanels:TrackModal(m)
    end

    local curMeta = (Store and Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(rawKey))
        or (Store and Store.GetSocialMeta and Store:GetSocialMeta(rawKey))
        or nil
    local isExisting = (opts.editExisting == true) or (curMeta and curMeta.flag == "AVOID") == true
    m._targetKey = rawKey
    m._targetDisp = disp
    m._isEditExisting = isExisting
    m._onDone = opts.onDone

    Theme:PrepareTopOverlayModal(m, 865)
    local pal = Theme:GetPalette()
    Theme:ApplyBackdrop(m, "window", pal)
    if m.title then
        local gc = (pal and (pal.textGold or pal.accent)) or { 1.0, 0.85, 0.30 }
        local dirEnt = (ns.Social and ns.Social.GetDirectoryEntry) and ns.Social:GetDirectoryEntry(rawKey) or nil
        local clsFile = opts.classFile or (curMeta and curMeta.classFile) or (dirEnt and dirEnt.classFile) or nil
        local hex = (clsFile and Compat and Compat.ClassHex and Compat.ClassHex(clsFile)) or "|cffffffff"
        m.title:SetText(string.format(L["Avoid: %s"], hex .. disp .. "|r"))
        m.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    if m.footerSep and pal then
        local rc = pal.surfaceBorder or pal.windowBorder or { 0.55, 0.45, 0.25 }
        m.footerSep:SetColorTexture(rc[1], rc[2], rc[3], 0.38)
    end
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnPreset, "default")
    Theme:StyleButton(m.btnMore, "default")
    Theme:StyleButton(m.btnCancel, "default")
    Theme:StyleButton(m.btnConfirm, isExisting and "primary" or "danger")
    if Theme.StyleEditBox and m.noteIn then Theme:StyleEditBox(m.noteIn) end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end

    if isExisting then
        m.promptLbl:SetText(L["Update the avoid reason (optional):"])
        Theme:SetButtonText(m.btnConfirm, L["Save"])
        Theme:AutoFitButton(m.btnConfirm, 72, 14, 126)
        local blkInfo = Store and Store.GetBlockDetails and Store:GetBlockDetails(rawKey, L, disp) or nil
        local dateTxt = blkInfo and blkInfo.dateWithRelText or ""
        if dateTxt ~= "" then
            m.dateInfoFs:SetText("|cffff9b9b" .. L["Blocked on:"] .. "|r " .. dateTxt)
            m.dateInfoFs:Show()
            m.noteIn:ClearAllPoints()
            m.noteIn:SetPoint("TOPLEFT", 14, -74)
            m.noteIn:SetPoint("RIGHT", m, "RIGHT", -14, 0)
            m:SetHeight(168)
        else
            m.dateInfoFs:Hide()
            m.noteIn:ClearAllPoints()
            m.noteIn:SetPoint("TOPLEFT", 14, -58)
            m.noteIn:SetPoint("RIGHT", m, "RIGHT", -14, 0)
            m:SetHeight(152)
        end
    else
        m.promptLbl:SetText(L["Why avoid? (optional):"])
        Theme:SetButtonText(m.btnConfirm, L["Avoid"])
        Theme:AutoFitButton(m.btnConfirm, 72, 14, 126)
        m.dateInfoFs:Hide()
        m.noteIn:ClearAllPoints()
        m.noteIn:SetPoint("TOPLEFT", 14, -58)
        m.noteIn:SetPoint("RIGHT", m, "RIGHT", -14, 0)
        m:SetHeight(152)
    end
    m.btnCancel:ClearAllPoints()
    m.btnCancel:SetPoint("RIGHT", m.btnConfirm, "LEFT", -6, 0)
    local wMore = (m.btnMore and m.btnMore:GetWidth()) or 92
    local wCancel = (m.btnCancel and m.btnCancel:GetWidth()) or 78
    local wConfirm = (m.btnConfirm and m.btnConfirm:GetWidth()) or 82
    m:SetWidth(math.max(368, math.ceil(wMore + wCancel + wConfirm + 54)))

    local existingIgnOpen = (Store and Store.GetAccountIgnore and Store:GetAccountIgnore(rawKey)) or nil
    local prefill = (type(opts.defaultNote) == "string" and opts.defaultNote ~= "") and opts.defaultNote
        or (isExisting and existingIgnOpen and type(existingIgnOpen.note) == "string" and existingIgnOpen.note ~= "" and existingIgnOpen.note)
        or (isExisting and curMeta and type(curMeta.note) == "string" and curMeta.note)
        or ""
    m.noteIn:SetText(prefill)

    -- Anchor right where the mouse cursor is, clamped cleanly inside screen bounds.
    local uiScale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    if uiScale <= 0 then uiScale = 1 end
    local screenW = (UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1280
    local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 720
    local pw = m:GetWidth() or 356
    local ph = m:GetHeight() or 152
    local cx, cy = screenW * 0.5, screenH * 0.5
    if GetCursorPosition then
        local rx, ry = GetCursorPosition()
        if rx and ry then
            cx = rx / uiScale
            cy = ry / uiScale
        end
    end
    local pad = 12
    local left = cx - 22
    local top = cy + 16
    if left < pad then left = pad end
    if (left + pw) > (screenW - pad) then left = math.max(pad, screenW - pw - pad) end
    if top > (screenH - pad) then top = screenH - pad end
    if (top - ph) < pad then top = math.min(screenH - pad, ph + pad) end
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", math.floor(left + 0.5), math.floor(top + 0.5))

    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    if m.noteIn then
        if m.noteIn.SetFocus then pcall(m.noteIn.SetFocus, m.noteIn) end
        if prefill ~= "" and m.noteIn.HighlightText then
            pcall(m.noteIn.HighlightText, m.noteIn)
        elseif m.noteIn.SetCursorPosition then
            pcall(m.noteIn.SetCursorPosition, m.noteIn, #prefill)
        end
    end
    return true
end

function SocialPanels:AppendAvoidMenuItems(root, lookupKey, displayName, onDone, opts)
    if not (root and Store) then return end
    local lk = lookupKey or displayName
    if not lk or lk == "" then return end
    local disp = displayName or lk
    local curMeta = (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lk))
        or (Store.GetSocialMeta and Store:GetSocialMeta(lk))
        or nil
    local isAvoid = (curMeta and curMeta.flag == "AVOID") == true
    if isAvoid then
        local blkMenu = Store.GetBlockDetails and Store:GetBlockDetails(lk, L, disp) or nil
        local rawNote = (blkMenu and type(blkMenu.noteText) == "string" and blkMenu.noteText ~= "" and blkMenu.noteText)
            or (curMeta and type(curMeta.note) == "string" and curMeta.note ~= "" and curMeta.note)
            or nil
        if rawNote then
            local shortNote = (Compat and Compat.TruncateUtf8 and #rawNote > 52)
                and (Compat.TruncateUtf8(rawNote, 49) .. "...")
                or rawNote
            root:CreateTitle("|cffff9b9b" .. L["Reason:"] .. " " .. shortNote .. "|r")
        end
        root:CreateButton("|cffff4d4d[x]|r " .. L["Flag: Avoid"], function()
            SocialPanels:ConfirmToggleOrRemoveAvoid(lk, disp, onDone, opts)
        end)
        root:CreateButton(L["Edit avoid reason..."], function()
            SocialPanels:OpenAvoidReasonPopup(lk, disp, { editExisting = true, onDone = onDone })
        end)
    else
        root:CreateButton(L["Flag: Avoid"], function()
            SocialPanels:ConfirmToggleOrRemoveAvoid(lk, disp, onDone, opts)
        end)
    end
end

function SocialPanels:ConfirmToggleOrRemoveAvoid(lookupKey, displayName, onDone, opts)
    if not Store then return end
    local key = lookupKey or displayName
    if not key or key == "" then return end
    local disp = displayName or key
    local isAcctIgn = Store.IsAccountIgnored and Store:IsAccountIgnored(key) == true
    if isAcctIgn then
        SocialPanels:ConfirmRemoveAccountIgnore(key, disp, onDone)
        return
    end
    local curMeta = (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(key)) or (Store.GetSocialMeta and Store:GetSocialMeta(key))
    if curMeta and curMeta.flag == "AVOID" then
        local function DoRemoveAvoid()
            if Store.SetSocialFlag then
                Store:SetSocialFlag(key, "AVOID")
            end
            ns:Print("%s: %s", L["Removed from Avoid List"], disp)
            if type(onDone) == "function" then onDone(false) end
        end
        if ns.UI and ns.UI.OpenConfirmModal then
            ns.UI:OpenConfirmModal({
                title = L["Remove from Avoid List"],
                message = L["Are you sure you want to remove %s from your Avoid List?"]:format(disp),
                confirmText = L["Remove"],
                confirmVariant = "danger",
                onConfirm = DoRemoveAvoid,
            })
        else
            DoRemoveAvoid()
        end
    elseif SocialPanels.OpenAvoidReasonPopup then
        SocialPanels:OpenAvoidReasonPopup(key, disp, {
            onDone = onDone,
            defaultNote = opts and opts.defaultNote or nil,
        })
    elseif Store.SetSocialFlag then
        Store:SetSocialFlag(key, "AVOID")
        ns:Print("|cffff4d4d[!] %s|r", L["%s added to your Avoid list."]:format(disp))
        if type(onDone) == "function" then onDone(true) end
    end
end

function SocialPanels:AppendGuildDiplomacyMenu(root, guildName, faction)
    if not (root and type(guildName) == "string" and guildName ~= "" and ns.Clan) then
        return false
    end
    local showGuild = (Compat.ShouldShowGuildFeatures and Compat.ShouldShowGuildFeatures())
        or (Compat.IsInGuild and Compat.IsInGuild())
    if not showGuild then
        return false
    end
    local gTrim = (Compat.Trim and Compat.Trim(guildName)) or guildName
    local myGuild = (Compat and Compat.GuildName and Compat.GuildName())
        or (GetGuildInfo and ns.Safe and ns.Safe.String(ns.Safe.Call(GetGuildInfo, "player")))
        or nil
    if myGuild and myGuild ~= "" then
        local gLow = (Compat.LowerUtf8 and Compat.LowerUtf8(gTrim)) or gTrim:lower()
        local mLow = (Compat.LowerUtf8 and Compat.LowerUtf8(myGuild)) or myGuild:lower()
        if gLow == mLow then
            return false
        end
    end

    local curStance, curEntry
    if ns.Clan.LookupGuildStance then
        curStance, curEntry = ns.Clan:LookupGuildStance(gTrim)
    end
    local canDip, authSummary = false, L["Guild Leader Only"]
    if ns.Clan.CanManageDiplomacy then
        canDip, authSummary = ns.Clan:CanManageDiplomacy()
    end

    local stanceSuffix = ""
    if curStance == "ALLY" then
        stanceSuffix = " |cff40d973[" .. L["ALLY"] .. "]|r"
    elseif curStance == "ENEMY" then
        stanceSuffix = " |cfff54747[" .. L["ENEMY"] .. "]|r"
    end
    local sub = root:CreateButton(L["Diplomacy"] .. ": <" .. gTrim .. ">" .. stanceSuffix)
    if not sub then return true end
    sub:CreateTitle("<" .. gTrim .. ">")
    if canDip then
        local allyLbl = (curStance == "ALLY") and ("|cff40d973[x]|r " .. L["Mark Ally"]) or L["Mark Ally"]
        local enemyLbl = (curStance == "ENEMY") and ("|cfff54747[x]|r " .. L["Mark Enemy"]) or L["Mark Enemy"]
        sub:CreateButton(allyLbl, function()
            ns.Clan:SetGuildStance(gTrim, "ALLY", (curEntry and curEntry.reason) or "", faction)
        end)
        sub:CreateButton(enemyLbl, function()
            ns.Clan:SetGuildStance(gTrim, "ENEMY", (curEntry and curEntry.reason) or "", faction)
        end)
        sub:CreateButton(L["Edit Diplomacy Entry"], function()
            if ns.UI and ns.UI.OpenDiplomacyModal then
                ns.UI:OpenDiplomacyModal(gTrim, curStance or "ENEMY", faction)
            end
        end)
        if curEntry and (curStance == "ALLY" or curStance == "ENEMY") and ns.Clan.RemoveGuildDiplomacy then
            sub:CreateDivider()
            sub:CreateButton("|cffff5555" .. L["Remove Diplomacy Entry"] .. "|r", function()
                if ns.UI and ns.UI.OpenConfirmModal then
                    ns.UI:OpenConfirmModal({
                        title = L["Remove Diplomacy Entry"],
                        message = L["Are you sure you want to remove <%s> from Guild Diplomacy?"]:format(curEntry.name or gTrim),
                        confirmText = L["Remove"],
                        onConfirm = function()
                            if ns.Clan and ns.Clan.RemoveGuildDiplomacy then
                                ns.Clan:RemoveGuildDiplomacy(curEntry.key or gTrim)
                            end
                        end,
                    })
                else
                    ns.Clan:RemoveGuildDiplomacy(curEntry.key or gTrim)
                end
            end)
        end
    else
        sub:CreateTitle("|cff8b949e" .. L["View Only (Leadership Controlled)"] .. "|r")
        sub:CreateTitle("|cff9da7b5" .. L["Diplomacy Authority: %s"]:format(authSummary) .. "|r")
    end
    return true
end

function SocialPanels:PopulatePlayerQuickMenu(root, opts)
    if not (root and type(opts) == "table") then return end
    local rawDisp = opts.displayName or opts.lookupKey
    if not rawDisp or rawDisp == "" then return end
    local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(rawDisp)
    local disp = (parsed and parsed.displayName) or rawDisp
    local lk = opts.lookupKey or (parsed and parsed.lookupKey) or disp:lower()
    if Compat.IsMe and Compat.IsMe(disp) then return end

    local friendly = (opts.isCrossFaction ~= true) and (opts.samePool ~= false)
    local onDone = opts.onAfterAction

    if opts.includeFavorite ~= false and friendly and Store and Store.IsSocialFavorite and Store.ToggleSocialFavorite then
        local isFav = Store:IsSocialFavorite(lk) == true
        local starMark = Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or ""
        root:CreateButton(isFav and (starMark .. L["Unfavorite"]) or L["Favorite"], function()
            Store:ToggleSocialFavorite(lk)
            if type(onDone) == "function" then onDone() end
        end)
    end

    if opts.includeWatchlist and friendly and ns.Watchlist and ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("watchlist") or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("watchlist"))) then
        local isWatched = ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(lk) == true
        if isWatched then
            root:CreateButton(L["Remove from Watchlist"], function()
                if ns.UI and ns.UI.OpenConfirmModal then
                    ns.UI:OpenConfirmModal({
                        title = L["Remove from Watchlist"],
                        message = L["Are you sure you want to remove %s from your Watchlist?"]:format(disp),
                        confirmText = L["Remove"],
                        onConfirm = function()
                            if ns.Watchlist then ns.Watchlist:Remove(lk) end
                            if type(onDone) == "function" then onDone() end
                        end,
                    })
                else
                    ns.Watchlist:Remove(lk)
                    if type(onDone) == "function" then onDone() end
                end
            end)
        else
            root:CreateButton("+ " .. L["Add to Watchlist"], function()
                ns.Watchlist:Add(disp, opts.watchlistNote or "")
                if type(onDone) == "function" then onDone() end
            end)
        end
    end

    if opts.includeCard ~= false and friendly then
        root:CreateButton(L["Edit Social Card"], function()
            SocialPanels:OpenSocialMetaModal(disp, lk, { displayName = disp, lookupKey = lk })
            if type(onDone) == "function" then onDone() end
        end)
        if opts.includeHistory ~= false and ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
            root:CreateButton(L["Shared History & Trades..."], function()
                ns.SocialMemoryUI:Open({ playerKey = lk, displayName = disp })
                if type(onDone) == "function" then onDone() end
            end)
        end
    end

    if opts.includeFlags ~= false and Store and Store.SetSocialFlag then
        local curMeta = (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lk)) or (Store.GetSocialMeta and Store:GetSocialMeta(lk))
        if friendly then
            local goodLbl = (curMeta and curMeta.flag == "GOOD") and ("|cff3fb950[x]|r " .. L["Good Partner (+)"]) or L["Good Partner (+)"]
            root:CreateButton(goodLbl, function()
                Store:SetSocialFlag(lk, "GOOD")
                if type(onDone) == "function" then onDone() end
            end)
        end
        SocialPanels:AppendAvoidMenuItems(root, lk, disp, onDone)
    end

    if opts.includeIgnore ~= false and Store then
        local isAcctIgn = Store.IsAccountIgnored and Store:IsAccountIgnored(lk) == true
        local ignLbl = isAcctIgn and ("|cffff4d4d[x]|r " .. L["Edit Account Ignore..."]) or L["Account Ignore..."]
        root:CreateButton(ignLbl, function()
            SocialPanels:OpenAccountIgnoreModal(disp, lk)
            if type(onDone) == "function" then onDone() end
        end)
        if isAcctIgn then
            root:CreateButton("|cff3fb950" .. L["Unblock"] .. "|r", function()
                SocialPanels:ConfirmRemoveAccountIgnore(lk, disp, onDone)
            end)
        end
    end

    if opts.includeDiplomacy ~= false then
        local resolvedGuild = opts.guild
        if (not resolvedGuild or resolvedGuild == "") and Store and Store.socialDirectoryByLookup and Store.socialDirectoryByLookup[lk] then
            resolvedGuild = Store.socialDirectoryByLookup[lk].guild
        end
        if (not resolvedGuild or resolvedGuild == "") and Store and Store.liveUnitObs and Store.liveUnitObs[lk] then
            resolvedGuild = Store.liveUnitObs[lk].guild
        end
        if (not resolvedGuild or resolvedGuild == "") and ns.Clan and ns.Clan.GetCachedLfgPlayerInfo then
            local lfgRec = ns.Clan:GetCachedLfgPlayerInfo(lk, disp)
            resolvedGuild = lfgRec and lfgRec.guild or nil
        end
        if (not resolvedGuild or resolvedGuild == "") and Store and Store.GetRecentCompanion then
            local comp = Store:GetRecentCompanion(lk)
            resolvedGuild = comp and comp.guild or nil
        end
        if resolvedGuild and resolvedGuild ~= "" then
            SocialPanels:AppendGuildDiplomacyMenu(root, resolvedGuild, opts.faction)
        end
    end
end

function SocialPanels:OpenQuickFavoritePicker(anchorBtn)
    if not (anchorBtn and MenuUtil and MenuUtil.CreateContextMenu and Store) then return end
    MenuUtil.CreateContextMenu(anchorBtn, function(_, root)
        root:CreateTitle(L["Favorites"])
        local hasTgt = UnitExists and UnitIsPlayer and ns.Safe
            and ns.Safe.Bool(ns.Safe.Call(UnitExists, "target")) == true
            and ns.Safe.Bool(ns.Safe.Call(UnitIsPlayer, "target")) == true
        if hasTgt then
            local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("target", nil, nil, true)
            local tName = (resolved and resolved.fullName) or (UnitName and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
            if tName and tName ~= "" and not (Compat.IsMe and Compat.IsMe(tName)) then
                local isTFav = Store.IsSocialFavorite and Store:IsSocialFavorite(tName) == true
                local tPrefix = isTFav and ("|cffffd24d[*]|r " .. L["Unfavorite"] .. ": ") or ("+ " .. L["Favorite"] .. ": ")
                root:CreateButton(tPrefix .. tName, function()
                    Store:ToggleSocialFavorite(tName)
                    if ns.UI and ns.UI.QueueRefresh then ns.UI:QueueRefresh(false) end
                end)
            end
        end

        if ns.Social and ns.Social.GetDirectoryList then
            local onlinePool = ns.Social:GetDirectoryList({ sourceFilter = "online", sortBy = "smart" }) or {}
            local picks = {}
            for _, row in ipairs(onlinePool) do
                if row and row.hasCharacterName ~= false and row.lookupKey and not row.isMe and row.samePool ~= false then
                    picks[#picks + 1] = row
                    if #picks >= 10 then break end
                end
            end
            if #picks > 0 then
                root:CreateDivider()
                root:CreateTitle(L["Online"])
                for _, pRow in ipairs(picks) do
                    local pLk = pRow.lookupKey
                    local pDisp = pRow.displayName or pLk
                    local isPFav = Store.IsSocialFavorite and Store:IsSocialFavorite(pLk) == true
                    local hex = Compat.ClassHex(pRow.classFile)
                    local mark = isPFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or "|cffffd24d*|r ") or ""
                    root:CreateButton(mark .. hex .. pDisp .. "|r", function()
                        Store:ToggleSocialFavorite(pLk)
                        if ns.UI and ns.UI.QueueRefresh then ns.UI:QueueRefresh(false) end
                    end)
                end
            end
        end

        root:CreateDivider()
        root:CreateButton(L["Add to Watchlist"] .. "...", function()
            if ns.UI and ns.UI.OpenTab then
                ns.UI:OpenTab("watchlist")
            end
        end)
        root:CreateButton(L["Show All Social"], function()
            if ns.UI and ns.UI.SetSocialNavigation then
                ns.UI:SetSocialNavigation({ socialFilter = "all" })
            end
        end)
    end)
end

local function GetGroupLootMethodLabel(methodKey)
    if methodKey == "freeforall" then return L["Free for All"]
    elseif methodKey == "roundrobin" then return L["Round Robin"]
    elseif methodKey == "master" then return L["Master Looter"]
    elseif methodKey == "needbeforegreed" then return L["Need Before Greed"]
    end
    return L["Group Loot"]
end

local function PopulateGroupLootMenu(root)
    if not (root and ns.Group) then return end
    local inGrp = Compat.IsInGroup and Compat.IsInGroup()
    local isLead = inGrp and Compat.IsGroupLeader and Compat.IsGroupLeader("player")
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    local canChange = inGrp and isLead and (not inCombat)
    local lInfo = (ns.Group.GetLootMethodInfo and ns.Group:GetLootMethodInfo()) or { methodKey = "group", threshold = 2 }

    local mlSuffix = (lInfo.methodKey == "master" and lInfo.masterLooterName and lInfo.masterLooterName ~= "")
        and (" (" .. lInfo.masterLooterName .. ")") or ""
    root:CreateTitle(L["Loot Method"] .. ": " .. GetGroupLootMethodLabel(lInfo.methodKey) .. mlSuffix)
    if not inGrp then
        local infoBtn = root:CreateButton("|cff9da7b5" .. L["You are not in a group."] .. "|r", function() end)
        if infoBtn and infoBtn.SetEnabled then infoBtn:SetEnabled(false) end
        return
    end
    if inCombat then
        local cBtn = root:CreateButton("|cffff9b3d" .. L["Locked during combat"] .. "|r", function() end)
        if cBtn and cBtn.SetEnabled then cBtn:SetEnabled(false) end
    elseif not isLead then
        local lBtn = root:CreateButton("|cff9da7b5" .. L["Only the group leader can change loot settings."] .. "|r", function() end)
        if lBtn and lBtn.SetEnabled then lBtn:SetEnabled(false) end
    end

    local methods = {
        { key = "group", label = L["Group Loot"] },
        { key = "freeforall", label = L["Free for All"] },
        { key = "roundrobin", label = L["Round Robin"] },
        { key = "needbeforegreed", label = L["Need Before Greed"] },
        { key = "master", label = L["Master Looter"] },
    }
    for _, md in ipairs(methods) do
        local mKey = md.key
        local rBtn = root:CreateRadio(md.label, function()
            return lInfo.methodKey == mKey
        end, function()
            if lInfo.methodKey == mKey then return end
            if canChange and ns.Group.SetGroupLootMethod then
                ns.Group:SetGroupLootMethod(mKey, (mKey == "master") and "player" or nil)
            end
        end)
        if (not canChange) and rBtn and rBtn.SetEnabled then
            rBtn:SetEnabled(false)
        end
    end

    root:CreateDivider()
    root:CreateTitle(L["Loot Threshold"])
    local thresholds = {
        { q = 2, label = "|cff1eff00" .. L["Uncommon"] .. "|r" },
        { q = 3, label = "|cff0070dd" .. L["Rare"] .. "|r" },
        { q = 4, label = "|cffa335ee" .. L["Epic"] .. "|r" },
    }
    for _, td in ipairs(thresholds) do
        local tq = td.q
        local qBtn = root:CreateRadio(td.label, function()
            return (lInfo.threshold or 2) == tq
        end, function()
            if canChange and ns.Group.SetGroupLootThreshold then
                ns.Group:SetGroupLootThreshold(tq)
            end
        end)
        if (not canChange) and qBtn and qBtn.SetEnabled then
            qBtn:SetEnabled(false)
        end
    end

    if isLead then
        root:CreateDivider()
        if Compat.IsInRaid and Compat.IsInRaid() then
            local canParty = (not inCombat) and (Compat.GetNumGroupMembers() <= 5)
            local cvBtn = root:CreateButton(L["Convert to Party"], function()
                if ns.Group.ConvertGroupType then
                    ns.Group:ConvertGroupType(false)
                end
            end)
            if (not canParty) and cvBtn and cvBtn.SetEnabled then
                cvBtn:SetEnabled(false)
            end
        else
            local cvBtn = root:CreateButton(L["Convert to Raid"], function()
                if ns.Group.ConvertGroupType then
                    ns.Group:ConvertGroupType(true)
                end
            end)
            if inCombat and cvBtn and cvBtn.SetEnabled then
                cvBtn:SetEnabled(false)
            end
        end
    end
end

local groupFramesPreviewFrame = nil

local PREVIEW_SAMPLE_CLASSES = {
    { file = "WARRIOR", name = "Tank", role = "TANK", hp = 0.94 },
    { file = "PRIEST", name = "Healer", role = "HEALER", hp = 0.88 },
    { file = "MAGE", name = "Mage", role = "DAMAGER", hp = 0.76 },
    { file = "ROGUE", name = "Rogue", role = "DAMAGER", hp = 0.82 },
    { file = "HUNTER", name = "Hunter", role = "DAMAGER", hp = 0.69 },
    { file = "PALADIN", name = "Paladin", role = "HEALER", hp = 0.91 },
    { file = "WARLOCK", name = "Warlock", role = "DAMAGER", hp = 0.74 },
    { file = "DRUID", name = "Druid", role = "TANK", hp = 0.96 },
    { file = "SHAMAN", name = "Shaman", role = "HEALER", hp = 0.85 },
}

local function BuildOrUpdateGroupFramesPreview()
    local mode = SocialPanels._groupFramesPreviewMode
    if not mode then
        if groupFramesPreviewFrame then
            groupFramesPreviewFrame:Hide()
        end
        if SocialPanels.SyncGroupFrameHoverSizer then
            SocialPanels:SyncGroupFrameHoverSizer()
        end
        return
    end
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        if groupFramesPreviewFrame then
            groupFramesPreviewFrame:Hide()
        end
        return
    end
    if not groupFramesPreviewFrame then
        local f = CreateFrame("Frame", "SocialCentralGroupFramesPreview", UIParent, "BackdropTemplate")
        f:Hide()
        f:SetPoint("LEFT", UIParent, "LEFT", 28, 30)
        f:SetFrameStrata("MEDIUM")
        f:SetFrameLevel(50)
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        Theme:MakeMovable(f, { key = "group_frames_preview" })

        local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints()
        bg:SetTexture(WHITE8X8)
        bg:SetVertexColor(0.06, 0.06, 0.08, 0.86)
        f._solidOpaqueBg = bg

        local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hdr:SetPoint("TOPLEFT", 8, -6)
        hdr:SetPoint("TOPRIGHT", -28, -6)
        hdr:SetJustifyH("LEFT")
        hdr:SetWordWrap(false)
        f.hdr = hdr

        local closeX = Theme:CreateCloseButton(f, {
            size = 18,
            onClick = function()
                SocialPanels._groupFramesPreviewMode = nil
                f:Hide()
                if SocialPanels._groupFramesSizerModal and SocialPanels._groupFramesSizerModal:IsShown() and SocialPanels._groupFramesSizerModal.SyncState then
                    SocialPanels._groupFramesSizerModal:SyncState()
                end
            end,
        })
        closeX:SetPoint("TOPRIGHT", -4, -4)
        f.closeX = closeX

        local body = CreateFrame("Frame", nil, f)
        body:SetPoint("TOPLEFT", 8, -24)
        f.body = body

        f.cells = {}
        for i = 1, 40 do
            local cell = CreateFrame("Frame", nil, body, "BackdropTemplate")
            cell:SetBackdrop({
                bgFile = WHITE8X8,
                edgeFile = WHITE8X8,
                edgeSize = 1,
            })
            cell:SetBackdropColor(0.10, 0.11, 0.14, 0.94)
            cell:SetBackdropBorderColor(0.02, 0.02, 0.03, 0.95)
            local bar = cell:CreateTexture(nil, "ARTWORK")
            bar:SetPoint("TOPLEFT", 1, -1)
            bar:SetPoint("BOTTOMLEFT", 1, 1)
            bar:SetTexture(WHITE8X8)
            cell.bar = bar
            local nm = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("TOPLEFT", 4, -3)
            nm:SetPoint("TOPRIGHT", -3, -3)
            nm:SetJustifyH("LEFT")
            nm:SetWordWrap(false)
            cell.nm = nm
            cell:Hide()
            f.cells[i] = cell
        end

        f:RegisterEvent("PLAYER_REGEN_DISABLED")
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        f:SetScript("OnEvent", function(selfF, ev)
            if ev == "PLAYER_REGEN_DISABLED" then
                if selfF:IsShown() then
                    selfF._hiddenForCombat = true
                    selfF:Hide()
                end
            elseif ev == "PLAYER_REGEN_ENABLED" then
                if selfF._hiddenForCombat then
                    selfF._hiddenForCombat = nil
                    if SocialPanels._groupFramesPreviewMode
                        and ((not Compat.IsAddonEnabled) or Compat.IsAddonEnabled())
                        and ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("group"))
                    then
                        BuildOrUpdateGroupFramesPreview()
                    end
                end
            end
        end)

        f:HookScript("OnHide", function(selfF)
            if not selfF._hiddenForCombat then
                SocialPanels._groupFramesPreviewMode = nil
            end
        end)

        groupFramesPreviewFrame = f
    end

    local f = groupFramesPreviewFrame
    local p = Theme:GetPalette()
    if p then
        Theme:ApplyBackdrop(f, "surface", p)
        if f._solidOpaqueBg and p.windowBg then
            f._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 0.92)
        end
    end
    Theme:StyleButton(f.closeX, "default")

    local pScale, rScale = 1.0, 1.0
    if ns.Group and ns.Group.GetOfficialFrameScales then
        pScale, rScale = ns.Group:GetOfficialFrameScales()
    end
    local isParty = (mode == 5)
    local scale = isParty and pScale or rScale
    local baseW = isParty and 144 or 76
    local baseH = isParty and 50 or 38
    local cellW = math.floor(baseW * scale + 0.5)
    local cellH = math.floor(baseH * scale + 0.5)
    local gap = math.max(2, math.floor(3 * scale + 0.5))
    local cols = isParty and 1 or math.max(2, math.min(8, math.ceil(mode / 5)))
    local rows = isParty and 5 or 5

    local bodyW = cols * cellW + (cols - 1) * gap
    local bodyH = rows * cellH + (rows - 1) * gap
    f.body:SetSize(bodyW, bodyH)
    f:SetSize(math.max(190, bodyW + 16), bodyH + 32)

    local pct = math.floor(scale * 100 + 0.5)
    if isParty then
        f.hdr:SetText("|cffffd24d" .. L["Preview: Party (5)"] .. "|r  " .. pct .. "%")
    else
        f.hdr:SetText("|cffffd24d" .. L["Preview: Raid (%d)"]:format(mode) .. "|r  " .. pct .. "%")
    end

    for i = 1, 40 do
        local cell = f.cells[i]
        if i <= mode then
            local col = isParty and 0 or math.floor((i - 1) / 5)
            local row = isParty and (i - 1) or ((i - 1) % 5)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", f.body, "TOPLEFT", col * (cellW + gap), -row * (cellH + gap))
            cell:SetSize(cellW, cellH)
            local sample = PREVIEW_SAMPLE_CLASSES[((i - 1) % #PREVIEW_SAMPLE_CLASSES) + 1]
            local cr, cg, cb = 0.35, 0.72, 0.95
            if Compat.ClassColor then
                local c = Compat.ClassColor(sample.file)
                if type(c) == "table" then
                    cr, cg, cb = c.r or cr, c.g or cg, c.b or cb
                end
            end
            cell.bar:SetWidth(math.max(8, math.floor((cellW - 2) * sample.hp)))
            cell.bar:SetVertexColor(cr, cg, cb, 0.85)
            local shortLbl = isParty and ((L[sample.name] or sample.name) .. " " .. i) or ("G" .. tostring(col + 1) .. "·" .. tostring(row + 1))
            cell.nm:SetText("|cffffffff" .. shortLbl .. "|r")
            cell:Show()
        else
            cell:Hide()
        end
    end
    f:Show()
    f:Raise()
    if SocialPanels.SyncGroupFrameHoverSizer then
        SocialPanels:SyncGroupFrameHoverSizer()
    end
end

local groupFrameHoverSizer = nil
local groupFrameHoverTicker = nil
local groupFrameHoverEventFrame = nil
local groupFrameHoverHideAt = 0

local function IsGroupFrameHoverSizerEnabled()
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
        or (Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("group"))
    then
        return false
    end
    local s = ns.db and ns.db.settings
    return (not s) or (s.groupFrameHoverSizer ~= false)
end

local function IsSafeReadableFrame(obj)
    if not obj or (ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(obj)) then return false end
    if type(obj) ~= "table" then return false end
    if obj.IsForbidden then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if not okF or (ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(forb)) or forb == true then
            return false
        end
    end
    return true
end

local function IsFrameShownSafe(obj)
    if not IsSafeReadableFrame(obj) then return false end
    if ns.Safe and ns.Safe.MethodBool then
        return ns.Safe.MethodBool(obj, "IsShown") == true
    end
    return false
end

local function IsTargetHoveredForSizer(obj, topMargin)
    if not IsFrameShownSafe(obj) then return false end
    if obj.IsMouseOver then
        local ok, hov = pcall(obj.IsMouseOver, obj, topMargin or 0, 6, 6, 6)
        if ok and not (ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(hov)) and hov == true then
            return true
        end
    end
    return false
end

local function ResolveHoverSizerTarget()
    if groupFramesPreviewFrame and IsFrameShownSafe(groupFramesPreviewFrame) then
        local kind = (SocialPanels._groupFramesPreviewMode == 5) and "party" or "raid"
        return groupFramesPreviewFrame, kind
    end
    if Compat and Compat.IsInGroup and Compat.IsInGroup() then
        if Compat.IsInRaid and Compat.IsInRaid() then
            local cr = _G.CompactRaidFrameContainer
            if IsFrameShownSafe(cr) then
                return cr, "raid"
            end
        else
            local cp = _G.CompactPartyFrame
            if IsFrameShownSafe(cp) then
                return cp, "party"
            end
            local pf = _G.PartyFrame
            if IsFrameShownSafe(pf) then
                return pf, "party"
            end
        end
    end
    return nil, nil
end

local function PositionHoverSizerOverTarget(bar, target)
    if not (bar and target and IsSafeReadableFrame(target)) then return false end
    local left = ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(target.GetLeft, target)) or nil
    local top = ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(target.GetTop, target)) or nil
    local bottom = ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(target.GetBottom, target)) or nil
    if not (left and top and bottom) then return false end
    local tScale = (target.GetEffectiveScale and ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(target.GetEffectiveScale, target))) or 1
    local uScale = (_G.UIParent and _G.UIParent.GetEffectiveScale and ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(_G.UIParent.GetEffectiveScale, _G.UIParent))) or 1
    local uiTop = (_G.UIParent and _G.UIParent.GetTop and ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(_G.UIParent.GetTop, _G.UIParent))) or 720
    local uiRight = (_G.UIParent and _G.UIParent.GetRight and ns.Safe and ns.Safe.Number and ns.Safe.Number(ns.Safe.Call(_G.UIParent.GetRight, _G.UIParent))) or 1280
    if not tScale or tScale <= 0 then tScale = 1 end
    if not uScale or uScale <= 0 then uScale = 1 end
    local ratio = tScale / uScale
    local sx = math.max(2, math.min(left * ratio, math.max(2, uiRight - 45)))
    local st = top * ratio
    local sb = bottom * ratio
    local flipBelow = (st + 24) > uiTop
    local mode = flipBelow and "below" or "above"
    local sy = flipBelow and math.max(20, sb - 4) or (st + 4)
    if bar._lastMode == mode and bar._lastSx and bar._lastSy and math.abs(bar._lastSx - sx) < 0.5 and math.abs(bar._lastSy - sy) < 0.5 then
        return true
    end
    bar._lastMode = mode
    bar._lastSx = sx
    bar._lastSy = sy
    bar:ClearAllPoints()
    if flipBelow then
        bar:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", sx, sy)
    else
        bar:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", sx, sy)
    end
    return true
end

local function EnsureGroupFrameHoverSizer()
    if groupFrameHoverSizer then return groupFrameHoverSizer end
    local bar = CreateFrame("Frame", "SocialCentralGroupFrameHoverSizer", UIParent)
    bar:Hide()
    bar:SetSize(41, 16)
    bar:SetFrameStrata("MEDIUM")
    bar:SetFrameLevel(140)
    bar:EnableMouse(false)

    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 0)
    bg:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -1, 1)
    bg:SetTexture(WHITE8X8)
    bg:SetVertexColor(0.03, 0.035, 0.045, 0.86)

    local function MakeEdge(a1, a2, w, h, x1, y1, x2, y2)
        local t = bar:CreateTexture(nil, "BORDER", nil, 0)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        t:SetPoint(a1, bar, a1, x1, y1)
        t:SetPoint(a2, bar, a2, x2, y2)
        t:SetTexture(WHITE8X8)
        t:SetVertexColor(0.60, 0.48, 0.25, 0.78)
        return t
    end
    MakeEdge("TOPLEFT", "TOPRIGHT", nil, 1, 0, 0, 0, 0)
    MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1, 0, 0, 0, 0)
    MakeEdge("TOPLEFT", "BOTTOMLEFT", 1, nil, 0, -1, 0, 1)
    MakeEdge("TOPRIGHT", "BOTTOMRIGHT", 1, nil, 0, -1, 0, 1)

    local div = bar:CreateTexture(nil, "ARTWORK", nil, 0)
    div:SetSize(1, 10)
    div:SetPoint("CENTER", bar, "CENTER", 0, 0)
    div:SetTexture(WHITE8X8)
    div:SetVertexColor(0.60, 0.48, 0.25, 0.50)

    local function ShowSizerTip(selfBtn)
        if not GameTooltip then return end
        local kind = bar._targetKind or "party"
        local pS, rS = 1.0, 1.0
        if ns.Group and ns.Group.GetOfficialFrameScales then
            pS, rS = ns.Group:GetOfficialFrameScales()
        end
        local curPct = math.floor(((kind == "raid") and rS or pS) * 100 + 0.5)
        local title = (kind == "raid") and L["Raid Frames Scale (on screen)"] or L["Party Frames Scale (on screen)"]
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(title, 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(string.format(L["Current scale: %d%%"], curPct), 0.92, 0.94, 0.98)
        GameTooltip:AddLine(L["Left-click: -/+5% · Shift+Click: -/+10%\nRight-click: reset to 100%."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
    end

    local function MakeHoverBtn(dir, anchorSide, xOff, glyph, yOff, hitL, hitR)
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(19, 14)
        b:SetPoint(anchorSide, bar, anchorSide, xOff, 0)
        b:SetFrameLevel(141)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        if b.SetHitRectInsets then
            b:SetHitRectInsets(hitL, hitR, -3, -3)
        end
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(WHITE8X8)
        hl:SetVertexColor(0.22, 0.19, 0.12, 0.55)
        local lbl = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("CENTER", b, "CENTER", 0, yOff)
        lbl:SetJustifyH("CENTER")
        lbl:SetText(glyph)
        lbl:SetTextColor(0.90, 0.82, 0.64, 1.0)
        b.label = lbl
        b:SetScript("OnEnter", function(selfBtn)
            groupFrameHoverHideAt = ((GetTime and GetTime()) or 0) + 1.0
            lbl:SetTextColor(1.0, 0.95, 0.74, 1.0)
            ShowSizerTip(selfBtn)
        end)
        b:SetScript("OnLeave", function(selfBtn)
            groupFrameHoverHideAt = ((GetTime and GetTime()) or 0) + 0.45
            lbl:SetTextColor(0.90, 0.82, 0.64, 1.0)
            if GameTooltip and ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(GameTooltip, "IsOwned", selfBtn) == true then
                GameTooltip:Hide()
            end
        end)
        b:SetScript("OnClick", function(selfBtn, mouseBtn)
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                bar:Hide()
                return
            end
            local kind = bar._targetKind or "party"
            local pS, rS = 1.0, 1.0
            if ns.Group and ns.Group.GetOfficialFrameScales then
                pS, rS = ns.Group:GetOfficialFrameScales()
            end
            local cur = (kind == "raid") and rS or pS
            local nextScale
            if mouseBtn == "RightButton" then
                nextScale = 1.0
            else
                local step = (IsShiftKeyDown and IsShiftKeyDown()) and 0.10 or 0.05
                nextScale = cur + (dir * step)
            end
            if ns.Group and ns.Group.SetOfficialFrameScale then
                ns.Group:SetOfficialFrameScale(kind, nextScale)
            end
            if SocialPanels._groupFramesPreviewMode and IsFrameShownSafe(groupFramesPreviewFrame) then
                BuildOrUpdateGroupFramesPreview()
            end
            if SocialPanels._groupFramesSizerModal and SocialPanels._groupFramesSizerModal:IsShown() and SocialPanels._groupFramesSizerModal.SyncState then
                SocialPanels._groupFramesSizerModal:SyncState()
            end
            local curTarget = ResolveHoverSizerTarget()
            if curTarget then
                PositionHoverSizerOverTarget(bar, curTarget)
            end
            groupFrameHoverHideAt = ((GetTime and GetTime()) or 0) + 1.2
            ShowSizerTip(selfBtn)
        end)
        return b
    end

    bar.btnMinus = MakeHoverBtn(-1, "LEFT", 1, "-", 1, -3, 0)
    bar.btnPlus = MakeHoverBtn(1, "RIGHT", -1, "+", 0, 0, -3)
    bar:HookScript("OnHide", function()
        if bar.btnMinus and bar.btnMinus.label then
            bar.btnMinus.label:SetTextColor(0.90, 0.82, 0.64, 1.0)
        end
        if bar.btnPlus and bar.btnPlus.label then
            bar.btnPlus.label:SetTextColor(0.90, 0.82, 0.64, 1.0)
        end
    end)
    groupFrameHoverSizer = bar
    return bar
end

local function StepGroupFrameHoverSizer()
    if not IsGroupFrameHoverSizerEnabled()
        or (InCombatLockdown and InCombatLockdown())
        or (UnitAffectingCombat and UnitAffectingCombat("player"))
    then
        if groupFrameHoverSizer then groupFrameHoverSizer:Hide() end
        return
    end
    local target, kind = ResolveHoverSizerTarget()
    if not target then
        if groupFrameHoverSizer then groupFrameHoverSizer:Hide() end
        return
    end
    local now = (GetTime and GetTime()) or 0
    local overTarget = IsTargetHoveredForSizer(target, 26)
    local overBar = groupFrameHoverSizer and groupFrameHoverSizer:IsShown() and (
        IsTargetHoveredForSizer(groupFrameHoverSizer, 2)
        or IsTargetHoveredForSizer(groupFrameHoverSizer.btnMinus, 3)
        or IsTargetHoveredForSizer(groupFrameHoverSizer.btnPlus, 3)
    )
    if overTarget or overBar then
        groupFrameHoverHideAt = now + 0.45
        local bar = EnsureGroupFrameHoverSizer()
        bar._targetKind = kind
        if PositionHoverSizerOverTarget(bar, target) then
            if not bar:IsShown() then
                bar:Show()
                bar:Raise()
            end
        end
    elseif groupFrameHoverSizer and groupFrameHoverSizer:IsShown() and now >= groupFrameHoverHideAt then
        groupFrameHoverSizer:Hide()
    end
end

function SocialPanels:HideGroupFrameHoverSizer()
    if groupFrameHoverTicker and groupFrameHoverTicker.Cancel then
        pcall(groupFrameHoverTicker.Cancel, groupFrameHoverTicker)
    end
    groupFrameHoverTicker = nil
    groupFrameHoverHideAt = 0
    if groupFrameHoverSizer then
        groupFrameHoverSizer:Hide()
    end
end

function SocialPanels:SyncGroupFrameHoverSizer()
    if not groupFrameHoverEventFrame then
        local ef = CreateFrame("Frame")
        ef:RegisterEvent("PLAYER_ENTERING_WORLD")
        ef:RegisterEvent("GROUP_ROSTER_UPDATE")
        ef:RegisterEvent("PLAYER_REGEN_DISABLED")
        ef:RegisterEvent("PLAYER_REGEN_ENABLED")
        ef:SetScript("OnEvent", function(_, ev)
            if ev == "PLAYER_REGEN_DISABLED" then
                SocialPanels:HideGroupFrameHoverSizer()
            else
                SocialPanels:SyncGroupFrameHoverSizer()
            end
        end)
        groupFrameHoverEventFrame = ef
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    local hasCandidate = (groupFramesPreviewFrame and IsFrameShownSafe(groupFramesPreviewFrame))
        or (Compat and Compat.IsInGroup and Compat.IsInGroup())
    if (not IsGroupFrameHoverSizerEnabled()) or inCombat or (not hasCandidate) then
        self:HideGroupFrameHoverSizer()
        return
    end
    if not groupFrameHoverTicker and C_Timer and C_Timer.NewTicker then
        groupFrameHoverTicker = C_Timer.NewTicker(0.15, StepGroupFrameHoverSizer)
    end
    StepGroupFrameHoverSizer()
end

function SocialPanels:HideGroupFramesPreview()
    SocialPanels._groupFramesPreviewMode = nil
    if groupFramesPreviewFrame then
        groupFramesPreviewFrame._hiddenForCombat = nil
        groupFramesPreviewFrame:Hide()
    end
    self:SyncGroupFrameHoverSizer()
end

function SocialPanels:OpenGroupFramesSizerModal()
    if self._openGroupFramesSizerModalImpl then
        return self:_openGroupFramesSizerModalImpl()
    end
    LoadSocialModals(function()
        if SocialPanels._openGroupFramesSizerModalImpl then SocialPanels:_openGroupFramesSizerModalImpl() end
    end, ":gfSizer")
end


local function OpenGroupMemberMenu(anchor, panel, item)
    if not (anchor and item and MenuUtil and MenuUtil.CreateContextMenu) then return end
    local rKey = item.lookupKey or item.displayName
    local bInfo = (rKey and ns.Social and ns.Social.GetBNetLinkInfo) and ns.Social:GetBNetLinkInfo(rKey) or nil
    local isCrossFac = (item.sameFaction == false) or (bInfo and bInfo.sameFaction == false)
    local bnetName = item.bnetName or (bInfo and bInfo.bnetName)
    local bnetId = item.bnetAccountID or (bInfo and bInfo.bnetAccountID)
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        root:CreateTitle(item.displayName or "")
        local inRaidNow = Compat.IsInRaid and Compat.IsInRaid()
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local canEditRaid = (panel._view == "current") and inRaidNow and ns.Group and ns.Group.CanEditRaidLayout and ns.Group:CanEditRaidLayout()
        local iAmLeader = Compat.IsGroupLeader and Compat.IsGroupLeader("player")
        local lInfo = (panel._view == "current" and iAmLeader and ns.Group and ns.Group.GetLootMethodInfo) and ns.Group:GetLootMethodInfo() or nil

        if canEditRaid and item.raidIndex then
            local sel = panel._raidSelectedMember
            if sel and sel.lookupKey == item.lookupKey then
                root:CreateButton(L["Cancel Move/Swap Selection"], function()
                    panel._raidSelectedMember = nil
                    panel:Refresh(false)
                end)
            elseif sel then
                local swBtn = root:CreateButton(L["Swap with %s"]:format(sel.displayName or "?"), function()
                    if ns.Group.SwapRaidMembers and ns.Group:SwapRaidMembers(sel, item) then
                        panel._raidSelectedMember = nil
                    end
                end)
                if inCombatNow and swBtn and swBtn.SetEnabled then swBtn:SetEnabled(false) end
            else
                local selBtn = root:CreateButton(L["Select to Move / Swap"], function()
                    panel._raidSelectedMember = item
                    panel:Refresh(false)
                end)
                if inCombatNow and selBtn and selBtn.SetEnabled then selBtn:SetEnabled(false) end
            end

            local subCounts = {}
            for _, gm in ipairs(ns.Group:GetMembers() or {}) do
                local sg = gm.subgroup or 1
                subCounts[sg] = (subCounts[sg] or 0) + 1
            end
            local moveSub = root:CreateButton(L["Move to Subgroup"])
            if moveSub and moveSub.CreateButton then
                for g = 1, 8 do
                    local cnt = subCounts[g] or 0
                    local isCur = (item.subgroup or 1) == g
                    local isFull = cnt >= 5
                    local label = L["Subgroup %d"]:format(g) .. " (" .. tostring(cnt) .. "/5)"
                    local gTarget = g
                    local gBtn = moveSub:CreateButton(label, function()
                        if ns.Group.MoveRaidMemberToSubgroup and ns.Group:MoveRaidMemberToSubgroup(item, gTarget) then
                            panel._raidSelectedMember = nil
                        end
                    end)
                    if (inCombatNow or isCur or isFull) and gBtn and gBtn.SetEnabled then
                        gBtn:SetEnabled(false)
                    end
                end
            end

            local isMT = (item.raidRole == "MAINTANK")
            local mtBtn = root:CreateButton(isMT and L["Clear Main Tank (MT)"] or L["Set Main Tank (MT)"], function()
                if ns.Group.SetRaidRoleAssignment then
                    ns.Group:SetRaidRoleAssignment("MAINTANK", item, not isMT)
                end
            end)
            if inCombatNow and mtBtn and mtBtn.SetEnabled then mtBtn:SetEnabled(false) end

            local isMA = (item.raidRole == "MAINASSIST")
            local maBtn = root:CreateButton(isMA and L["Clear Main Assist (MA)"] or L["Set Main Assist (MA)"], function()
                if ns.Group.SetRaidRoleAssignment then
                    ns.Group:SetRaidRoleAssignment("MAINASSIST", item, not isMA)
                end
            end)
            if inCombatNow and maBtn and maBtn.SetEnabled then maBtn:SetEnabled(false) end

            root:CreateDivider()
        end

        if panel._view == "current" and iAmLeader and lInfo and lInfo.methodKey == "master" and (not item.isML) and item.displayName then
            local mlBtn = root:CreateButton(L["Assign Master Looter"], function()
                if ns.Group and ns.Group.SetGroupLootMethod then
                    local masterRef = item.isMe and "player" or item.unit or item.displayName
                    ns.Group:SetGroupLootMethod("master", masterRef)
                end
            end)
            if inCombatNow and mlBtn and mlBtn.SetEnabled then mlBtn:SetEnabled(false) end
        end

        local radarModOn = (not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("radar")
        if radarModOn and not item.isMe and item.displayName and ns.Spotter and ns.Spotter.TrackPlayer then
            local isTracked = ns.Spotter.IsPlayerTracked and ns.Spotter:IsPlayerTracked(item.displayName, item.guid)
            if isTracked and ns.Spotter.UntrackPlayer then
                root:CreateButton(L["Untrack from Radar"], function()
                    ns.Spotter:UntrackPlayer(item.displayName, item.guid)
                end)
            else
                root:CreateButton(L["Track on Radar"], function()
                    ns.Spotter:TrackPlayer(item.displayName, item.guild, item.classFile, item.level, item.guid, nil)
                end)
            end
        end
        local chatModOn = ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("chat"))
            or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
        local scConfirmed = chatModOn and (not item.isMe) and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(rKey, bnetId)
        if scConfirmed then
            root:CreateButton(L["Whisper in SocialCentral"], function()
                if ns.Chat and ns.Chat.OpenPreferredConversation then
                    ns.Chat:OpenPreferredConversation({
                        targetName = rKey,
                        lookupKey = rKey,
                        bnetAccountID = bnetId,
                        bnetName = bnetName,
                        classFile = item.classFile,
                        isCrossFaction = isCrossFac,
                        online = item.online,
                        autoProbe = true,
                        scConfirmed = true,
                    })
                elseif ns.Chat and ns.Chat.OpenDirectConversation then
                    ns.Chat.focusInputPending = true
                    ns.Chat:OpenDirectConversation({
                        targetName = rKey,
                        classFile = item.classFile,
                        autoProbe = true,
                    })
                    if ns.UI and ns.UI.ShowHub then
                        ns.UI:ShowHub("chat")
                    end
                elseif isCrossFac and bnetName and Compat.BNetWhisper then
                    Compat.BNetWhisper(bnetName, item.displayName)
                elseif Compat.Whisper then
                    Compat.Whisper(item.displayName)
                end
            end)
        end
        if isCrossFac and bnetName and Compat.BNetWhisper then
            root:CreateButton(L["Battle.net Whisper"], function()
                Compat.BNetWhisper(bnetName, item.displayName)
            end)
        elseif not isCrossFac and not item.isMe then
            root:CreateButton(L["WoW Whisper (/w)"], function()
                Compat.Whisper(item.displayName)
            end)
        end
        if item.isMe then
            root:CreateButton(L["Leave Group"], function()
                if ns.Group and ns.Group.LeaveGroup then
                    ns.Group:LeaveGroup()
                end
            end)
        else
            if panel._view == "current" then
                if iAmLeader and not item.isLeader and item.unit then
                    root:CreateButton(L["Promote"], function()
                        if ns.Group then ns.Group:PromoteMember(item.unit) end
                    end)
                    if Compat.IsInRaid and Compat.IsInRaid() and ns.Group and ns.Group.ToggleAssistant then
                        root:CreateButton(item.isAssistant and L["Demote Assistant"] or L["Promote to Assistant"], function()
                            ns.Group:ToggleAssistant(item.unit)
                        end)
                    end
                end
            end
            local inGroupAlready = (panel._view == "current")
                or (item.inCurrentGroup == true)
                or (Compat.IsInMyGroup and Compat.IsInMyGroup(item.displayName, item.guid))
            if (not isCrossFac) and (not inGroupAlready) then
                root:CreateButton(L["Invite"], function()
                    Compat.Invite(item.displayName, bnetId)
                end)
            end
            local isWatched = rKey and ns.Watchlist and ns.Watchlist.IsWatched and ns.Watchlist:IsWatched(rKey)
            if isWatched then
                root:CreateButton(L["Check"], function()
                    if ns.Watchlist and ns.Watchlist.CheckEntry then
                        ns.Watchlist:CheckEntry(rKey, false, true)
                    end
                end)
                root:CreateButton(L["Remove from Watchlist"], function()
                    if ns.UI and ns.UI.OpenConfirmModal then
                        ns.UI:OpenConfirmModal({
                            title = L["Remove from Watchlist"],
                            message = L["Are you sure you want to remove %s from your Watchlist?"]:format(item.displayName or rKey or "?"),
                            confirmText = L["Remove"],
                            onConfirm = function()
                                if ns.Watchlist then ns.Watchlist:Remove(rKey) end
                            end,
                        })
                    elseif ns.Watchlist then
                        ns.Watchlist:Remove(rKey)
                    end
                end)
            end
            SocialPanels:PopulatePlayerQuickMenu(root, {
                displayName = item.displayName,
                lookupKey = item.lookupKey or item.displayName,
                guild = item.guild,
                faction = item.faction,
                isCrossFaction = isCrossFac,
                samePool = not isCrossFac,
                includeFavorite = true,
                includeWatchlist = not isWatched,
                includeCard = true,
                includeFlags = true,
                includeIgnore = true,
                includeDiplomacy = true,
                onAfterAction = function()
                    panel:Refresh(false)
                end,
            })
        end
    end)
end

local function AppendGroupSynergyTooltip(tt, comp, instStat)
    if not tt then return end
    tt:AddLine(L["Class & Buff Synergy"], 1.0, 0.82, 0.0)
    if not comp or not comp.counts or (comp.counts.total or 0) == 0 then
        local rec = (ns.Clan and ns.Clan.GetRecommendedRolesForCharacter) and ns.Clan:GetRecommendedRolesForCharacter() or nil
        if rec then
            tt:AddDoubleLine(rec.whoDesc or L["Player"], rec.rolesLabel or L["DPS"], 0.78, 0.84, 0.92, 0.35, 0.92, 0.55)
        end
        if ns.Group and ns.Group.AppendInstanceHistoryTooltip then
            ns.Group:AppendInstanceHistoryTooltip(tt)
        end
        return
    end
    local c = comp.counts
    tt:AddDoubleLine(L["Members"], string.format("%d  (%d %s · T:%d H:%d D:%d)", c.total, c.online or 0, L["Online"], c.TANK or 0, c.HEALER or 0, c.DAMAGER or 0), 0.78, 0.84, 0.92, 0.92, 0.96, 1.0)
    if (c.dead or 0) > 0 then
        tt:AddDoubleLine(L["Dead"], tostring(c.dead), 0.78, 0.84, 0.92, 1.0, 0.35, 0.35)
    end
    local u = comp.utilities or {}
    tt:AddLine(" ")
    tt:AddLine(L["Utility"], 0.35, 0.78, 1.0)
    local resVal = (u.resurrection or 0) > 0 and ("|cff3fb950" .. tostring(u.resurrection) .. "|r") or ("|cffff55550|r")
    tt:AddDoubleLine(L["Resurrection"], resVal, 0.82, 0.86, 0.92, 1, 1, 1)
    local dispParts = {
        L["Magic"] .. ": " .. ((u.dispelMagic or 0) > 0 and "|cff3fb950OK|r" or "|cff8b949e-|r"),
        L["Curse"] .. ": " .. ((u.dispelCurse or 0) > 0 and "|cff3fb950OK|r" or "|cff8b949e-|r"),
        L["Poison"] .. ": " .. ((u.dispelPoison or 0) > 0 and "|cff3fb950OK|r" or "|cff8b949e-|r"),
        L["Disease"] .. ": " .. ((u.dispelDisease or 0) > 0 and "|cff3fb950OK|r" or "|cff8b949e-|r"),
    }
    tt:AddLine(L["Dispels"] .. ": " .. table.concat(dispParts, "  ·  "), 0.88, 0.92, 0.96, true)

    local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    local buffList = {
        { label = L["Fortitude"], ok = (u.fortitude or 0) > 0 },
        { label = L["Intellect"], ok = (u.intellect or 0) > 0 },
        { label = L["MotW"], ok = (u.mark or 0) > 0 },
        { label = L["Battle Shout"], ok = (u.shout or 0) > 0 },
        { label = L["HS / Summon"], ok = (u.warlock or 0) > 0 },
    }
    if myFac ~= "Horde" then
        buffList[#buffList + 1] = { label = L["Blessings"], ok = (u.blessings or 0) > 0 }
    end
    if myFac ~= "Alliance" then
        buffList[#buffList + 1] = { label = L["Totems"], ok = (u.totems or 0) > 0 }
    end
    local bParts = {}
    for _, bf in ipairs(buffList) do
        bParts[#bParts + 1] = (bf.ok and "|cff3fb950" or "|cff6e7681") .. bf.label .. "|r"
    end
    tt:AddLine(table.concat(bParts, "  ·  "), 0.9, 0.9, 0.9, true)

    if comp.missingClasses and #comp.missingClasses > 0 then
        local mNames = {}
        for _, cf in ipairs(comp.missingClasses) do
            mNames[#mNames + 1] = GetLocalizedClassShort(cf)
        end
        tt:AddLine(L["Missing"] .. ": " .. table.concat(mNames, ", "), 0.72, 0.76, 0.82, true)
    else
        tt:AddLine(L["All classes covered"], 0.35, 0.92, 0.55)
    end
    if ns.Group and ns.Group.AppendInstanceHistoryTooltip then
        ns.Group:AppendInstanceHistoryTooltip(tt)
    end
end

local function CreateGroupCompCard(panel, topCard)
    local card = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    card:SetPoint("TOPLEFT", topCard, "BOTTOMLEFT", 0, -4)
    card:SetPoint("TOPRIGHT", topCard, "BOTTOMRIGHT", 0, -4)
    card:SetHeight(40)
    card:EnableMouse(true)

    local bottomRule = card:CreateTexture(nil, "ARTWORK", nil, 1)
    bottomRule:SetHeight(1)
    bottomRule:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 2, 0)
    bottomRule:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 0)
    bottomRule:SetColorTexture(0.45, 0.40, 0.30, 0.40)
    card._bottomRule = bottomRule

    local line1Right = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line1Right:SetPoint("TOPRIGHT", -6, -4)
    line1Right:SetJustifyH("RIGHT")
    line1Right:SetWordWrap(false)
    card.line1Right = line1Right

    local line1 = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line1:SetPoint("TOPLEFT", 6, -4)
    line1:SetPoint("RIGHT", line1Right, "LEFT", -8, 0)
    line1:SetJustifyH("LEFT")
    line1:SetWordWrap(false)
    card.line1 = line1

    local line2Right = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line2Right:SetPoint("BOTTOMRIGHT", -6, 5)
    line2Right:SetJustifyH("RIGHT")
    line2Right:SetWordWrap(false)
    card.line2Right = line2Right

    local line2 = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line2:SetPoint("BOTTOMLEFT", 6, 5)
    line2:SetPoint("RIGHT", line2Right, "LEFT", -8, 0)
    line2:SetJustifyH("LEFT")
    line2:SetWordWrap(false)
    card.line2 = line2

    card:SetScript("OnEnter", function(selfCard)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfCard, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        local comp = ns.Group and ns.Group.GetCompositionAnalysis and ns.Group:GetCompositionAnalysis() or nil
        local instStat = ns.Group and ns.Group.GetHourlyInstanceStatus and ns.Group:GetHourlyInstanceStatus() or nil
        AppendGroupSynergyTooltip(GameTooltip, comp, instStat)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    panel.compCard = card
    return card
end

local function UpdateGroupCompCard(panel, comp, instStat)
    local card = panel.compCard
    if not card then return end
    local showComp = (panel._view == "current")
    card:SetShown(showComp)
    if not showComp then return end

    local pal = Theme:GetPalette()
    Theme:ApplyBackdrop(card, "none", pal)
    if card._bottomRule then
        local rc = pal and (pal.surfaceBorder or pal.windowBorder) or { 0.45, 0.40, 0.30 }
        card._bottomRule:SetColorTexture(rc[1], rc[2], rc[3], 0.38)
    end

    local cardW = (card.GetWidth and card:GetWidth()) or 520
    if cardW <= 20 then cardW = 520 end

    if comp and comp.counts and (comp.counts.total or 0) > 0 then
        if math.abs((card:GetHeight() or 0) - 40) >= 1 then
            card:SetHeight(40)
        end
        card.line2:Show()
        card.line2Right:Show()
        local c = comp.counts
        local tIco = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:13:13:0:0:64:64:0:19:22:41|t "
        local hIco = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:13:13:0:0:64:64:20:39:1:20|t "
        local dIco = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:13:13:0:0:64:64:20:39:22:41|t "
        local p1 = {
            tIco .. "|cff58a6ff" .. tostring(c.TANK or 0) .. "|r",
            hIco .. "|cff3fb950" .. tostring(c.HEALER or 0) .. "|r",
            dIco .. "|cffff6b6b" .. tostring(c.DAMAGER or 0) .. "|r",
        }
        if (c.NONE or 0) > 0 then
            p1[#p1 + 1] = "|cff9da7b5?:" .. tostring(c.NONE) .. "|r"
        end
        p1[#p1 + 1] = "|cff3fb950" .. tostring(c.online or 0) .. "/" .. tostring(c.total or 0) .. " " .. L["Online"] .. "|r"
        if (c.dead or 0) > 0 then
            p1[#p1 + 1] = "|cffff4d4d" .. L["Dead"] .. ": " .. tostring(c.dead) .. "|r"
        end
        if (comp.scUsers or 0) > 0 then
            p1[#p1 + 1] = "|cff3fb950[SC:" .. tostring(comp.scUsers) .. "]|r"
        end
        card.line1:SetText(table.concat(p1, "  ·  "))

        local right1 = ""
        if (comp.avoidCount or 0) > 0 then
            right1 = "|cffff4d4d[!] " .. ((comp.avoidCount == 1) and L["Alert: 1 Avoid-flagged player in group!"] or L["Alert: %d Avoid-flagged players in group!"]:format(comp.avoidCount)) .. "|r"
        elseif comp.missingRolesText and comp.missingRolesText ~= "" then
            right1 = "|cffffd24d" .. L["Need"] .. ": " .. comp.missingRolesText .. "|r"
        elseif (not comp.inRaid) and comp.utilities and (comp.utilities.resurrection or 0) == 0 then
            right1 = "|cffff9b3d" .. L["No resurrection class in group"] .. "|r"
        end
        card.line1Right:SetWidth(0)
        card.line1Right:SetText(right1)
        if right1 ~= "" then
            card.line1Right:SetWidth(math.min(math.floor(cardW * 0.46), math.max(24, math.ceil((card.line1Right:GetStringWidth() or 0) + 2))))
        else
            card.line1Right:SetWidth(0)
        end

        local clsParts = {}
        for _, cf in ipairs(GROUP_CLASS_ORDER) do
            local n = comp.classCounts and comp.classCounts[cf] or 0
            if n > 0 then
                local hex = Compat.ClassHex and Compat.ClassHex(cf) or "|cffffffff"
                clsParts[#clsParts + 1] = hex .. GetLocalizedClassShort(cf) .. ":" .. tostring(n) .. "|r"
            end
        end
        card.line2:SetText(#clsParts > 0 and table.concat(clsParts, " ") or L["Class & Buff Synergy"])

        local u = comp.utilities or {}
        local dispCount = ((u.dispelMagic or 0) > 0 and 1 or 0) + ((u.dispelCurse or 0) > 0 and 1 or 0) + ((u.dispelPoison or 0) > 0 and 1 or 0) + ((u.dispelDisease or 0) > 0 and 1 or 0)
        local synRight = "|cff8ab4f8" .. L["Dispels"] .. " " .. tostring(dispCount) .. "/4|r"
        if comp.utilities and (comp.utilities.resurrection or 0) > 0 then
            synRight = synRight .. "  ·  |cff3fb950" .. L["Resurrection"] .. ":" .. tostring(comp.utilities.resurrection) .. "|r"
        end
        card.line2Right:SetWidth(0)
        card.line2Right:SetText(synRight)
        card.line2Right:SetWidth(math.min(math.floor(cardW * 0.50), math.max(24, math.ceil((card.line2Right:GetStringWidth() or 0) + 2))))
    else
        if math.abs((card:GetHeight() or 0) - 22) >= 1 then
            card:SetHeight(22)
        end
        local rec = (ns.Clan and ns.Clan.GetRecommendedRolesForCharacter) and ns.Clan:GetRecommendedRolesForCharacter() or nil
        card.line1Right:SetWidth(0)
        if rec then
            card.line1:SetText("|cffffd24d" .. L["Character Readiness & Suggested Roles"] .. ":|r " .. (rec.whoDesc or ""))
            card.line1Right:SetText("|cff3fb950" .. (rec.rolesLabel or L["DPS"]) .. "|r")
            card.line1Right:SetWidth(math.min(math.floor(cardW * 0.42), math.max(24, math.ceil((card.line1Right:GetStringWidth() or 0) + 2))))
        else
            card.line1:SetText("|cffffd24d" .. L["Character Readiness & Suggested Roles"] .. "|r")
            card.line1Right:SetText("")
        end
        card.line2:SetText("")
        card.line2Right:SetText("")
        card.line2:Hide()
        card.line2Right:Hide()
    end
end

local function CreateRaidGridFrame(listCard, panel)
    local toolbar = CreateFrame("Frame", nil, listCard, "BackdropTemplate")
    toolbar:SetPoint("TOPLEFT", 2, -2)
    toolbar:SetPoint("TOPRIGHT", -2, -2)
    toolbar:SetHeight(26)
    toolbar:Hide()

    local sizeBtns = {}
    local sizeDefs = {
        { key = "compact", label = L["Compact"] },
        { key = "normal", label = L["Normal"] },
        { key = "large", label = L["Large"] },
    }
    local prevSizeBtn = nil
    for _, sd in ipairs(sizeDefs) do
        local sb = Theme:CreateButton(toolbar, 68, 22, sd.label, "default")
        Theme:AutoFitButton(sb, 52, 12, 92)
        sb._sizeKey = sd.key
        if not prevSizeBtn then
            sb:SetPoint("LEFT", toolbar, "LEFT", 4, 0)
        else
            sb:SetPoint("LEFT", prevSizeBtn, "RIGHT", 4, 0)
        end
        sb:SetScript("OnClick", function()
            if ns.Group and ns.Group.SetRaidGridScale then
                ns.Group:SetRaidGridScale(sd.key)
            end
        end)
        sizeBtns[#sizeBtns + 1] = sb
        prevSizeBtn = sb
    end

    local btnShowAll = Theme:CreateButton(toolbar, 66, 22, L["All G1-G8"], "default")
    Theme:AutoFitButton(btnShowAll, 58, 12, 98)
    btnShowAll:SetPoint("LEFT", prevSizeBtn, "RIGHT", 6, 0)
    local function RenderShowAllTooltip(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Always show all G1-G8 subgroup boxes in Raid Grid"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Always renders all 8 subgroup boxes (G1-G8) in the Group tab Raid Grid instead of hiding empty higher subgroups."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end
    btnShowAll:HookScript("OnEnter", RenderShowAllTooltip)
    btnShowAll:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    btnShowAll:SetScript("OnClick", function(selfBtn)
        local cur = ns.db and ns.db.settings and ns.db.settings.groupRaidGridShowAll == true
        if ns.db and ns.db.settings then
            ns.db.settings.groupRaidGridShowAll = not cur
        end
        ns:Emit("GROUP_UPDATED")
        ns:Emit("SETTINGS_UPDATED")
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(selfBtn) then
            RenderShowAllTooltip(selfBtn)
        end
    end)

    local btnFrames = Theme:CreateButton(toolbar, 78, 22, L["Frames..."], "default")
    Theme:AutoFitButton(btnFrames, 62, 12, 114)
    btnFrames:SetPoint("RIGHT", toolbar, "RIGHT", -4, 0)
    btnFrames:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Group & Raid Frames"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Opens the compact Group & Raid Frames control panel with quick presets (100%–175%) and a solo screen preview (5 / 10 / 25 / 40)."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    btnFrames:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    btnFrames:SetScript("OnClick", function()
        SocialPanels:OpenGroupFramesSizerModal()
    end)

    local btnLoot = Theme:CreateButton(toolbar, 68, 22, L["Loot"], "default")
    Theme:AutoFitButton(btnLoot, 54, 12, 102)
    btnLoot:SetPoint("RIGHT", btnFrames, "LEFT", -4, 0)
    btnLoot:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        local lInfo = (ns.Group and ns.Group.GetLootMethodInfo) and ns.Group:GetLootMethodInfo() or nil
        local mLbl = GetGroupLootMethodLabel(lInfo and lInfo.methodKey or "group")
        GameTooltip:AddLine(L["Loot Method"] .. ": " .. mLbl, 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Only the group leader can change loot settings."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    btnLoot:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    btnLoot:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                PopulateGroupLootMenu(root)
            end)
        end
    end)

    toolbar.sizeBtns = sizeBtns
    toolbar.btnShowAll = btnShowAll
    toolbar.btnLoot = btnLoot
    toolbar.btnFrames = btnFrames

    local function LayoutRaidToolbar(_, widthHint)
        local w = (type(widthHint) == "number" and widthHint > 20) and widthHint or (toolbar:GetWidth() or listCard:GetWidth() or 640)
        w = math.floor(w + 0.5)
        local leftW = 8
        for _, sb in ipairs(sizeBtns) do
            leftW = leftW + (sb:GetWidth() or 60) + 4
        end
        leftW = leftW + (btnShowAll:GetWidth() or 66) + 8
        local rightW = (btnLoot:GetWidth() or 64) + (btnFrames:GetWidth() or 76) + 12
        local oneRow = (w >= (leftW + rightW))
        local sig = w .. ":" .. (oneRow and 1 or 0) .. ":" .. math.floor(btnShowAll:GetWidth() or 0) .. ":" .. math.floor(btnLoot:GetWidth() or 0)
        if toolbar._scTbSig == sig then return end
        toolbar._scTbSig = sig
        if oneRow then
            toolbar:SetHeight(26)
            local prev = nil
            for _, sb in ipairs(sizeBtns) do
                sb:ClearAllPoints()
                if not prev then
                    sb:SetPoint("LEFT", toolbar, "LEFT", 4, 0)
                else
                    sb:SetPoint("LEFT", prev, "RIGHT", 4, 0)
                end
                prev = sb
            end
            btnShowAll:ClearAllPoints()
            btnShowAll:SetPoint("LEFT", prev, "RIGHT", 6, 0)
            btnFrames:ClearAllPoints()
            btnFrames:SetPoint("RIGHT", toolbar, "RIGHT", -4, 0)
            btnLoot:ClearAllPoints()
            btnLoot:SetPoint("RIGHT", btnFrames, "LEFT", -4, 0)
        else
            local flow = {}
            for _, sb in ipairs(sizeBtns) do
                flow[#flow + 1] = sb
            end
            flow[#flow + 1] = btnShowAll
            flow[#flow + 1] = btnLoot
            flow[#flow + 1] = btnFrames
            local px, py, rowIdx = 4, -3, 1
            for _, fb in ipairs(flow) do
                local bw = math.floor((fb:GetWidth() or 60) + 0.5)
                if px > 4 and (px + bw) > (w - 4) then
                    px = 4
                    py = py - 24
                    rowIdx = rowIdx + 1
                end
                fb:ClearAllPoints()
                fb:SetPoint("TOPLEFT", toolbar, "TOPLEFT", px, py)
                px = px + bw + 4
            end
            toolbar:SetHeight(rowIdx * 24 + 4)
        end
    end
    toolbar:SetScript("OnSizeChanged", LayoutRaidToolbar)
    toolbar.LayoutRaidToolbar = LayoutRaidToolbar

    local selBanner = CreateFrame("Frame", nil, listCard, "BackdropTemplate")
    selBanner:SetPoint("TOPLEFT", toolbar, "BOTTOMLEFT", 0, -2)
    selBanner:SetPoint("TOPRIGHT", toolbar, "BOTTOMRIGHT", 0, -2)
    selBanner:SetHeight(28)
    selBanner:Hide()
    local selCancel = Theme:CreateButton(selBanner, 74, 18, L["Cancel"], "default")
    Theme:AutoFitButton(selCancel, 60, 10, 96)
    selCancel:SetPoint("RIGHT", selBanner, "RIGHT", -4, 0)
    selCancel:SetScript("OnClick", function()
        panel._raidSelectedMember = nil
        panel:Refresh(false)
    end)
    local selLbl = selBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    selLbl:SetPoint("LEFT", 8, 0)
    selLbl:SetPoint("RIGHT", selCancel, "LEFT", -6, 0)
    selLbl:SetJustifyH("LEFT")
    selLbl:SetWordWrap(true)
    selBanner.lbl = selLbl
    selBanner.cancelBtn = selCancel
    selBanner:RegisterEvent("PLAYER_REGEN_DISABLED")
    selBanner:RegisterEvent("PLAYER_REGEN_ENABLED")
    selBanner:SetScript("OnEvent", function()
        if not (panel._raidSelectedMember and panel.raidGrid and panel.raidGrid:IsShown()) then
            return
        end
        if panel.Refresh then
            panel:Refresh(false)
        end
    end)

    local sf = CreateFrame("ScrollFrame", "SocialCentralRaidGridScroll", listCard, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", toolbar, "BOTTOMLEFT", 0, -4)
    sf:SetPoint("BOTTOMRIGHT", -20, 2)
    sf:Hide()
    if Theme and Theme.StyleScrollFrame then
        Theme:StyleScrollFrame(sf)
    end

    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(620, 460)
    sf:SetScrollChild(child)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(selfSf, delta)
        local cur = selfSf:GetVerticalScroll() or 0
        local maxS = math.max(0, (child:GetHeight() or 0) - (selfSf:GetHeight() or 0))
        local nextS = math.max(0, math.min(maxS, cur - delta * 28))
        selfSf:SetVerticalScroll(nextS)
    end)

    local boxes = {}
    for g = 1, 8 do
        local box = CreateFrame("Frame", nil, child, "BackdropTemplate")
        box:SetHeight(126)
        box._subgroupIdx = g
        local hdrBtn = CreateFrame("Button", nil, box)
        hdrBtn:SetPoint("TOPLEFT", 4, -2)
        hdrBtn:SetPoint("TOPRIGHT", -4, -2)
        hdrBtn:SetHeight(20)
        hdrBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hdrHl = hdrBtn:CreateTexture(nil, "HIGHLIGHT")
        hdrHl:SetAllPoints()
        hdrHl:SetColorTexture(0.35, 0.78, 1.0, 0.14)
        local hdr = hdrBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hdr:SetPoint("LEFT", 4, 0)
        hdr:SetPoint("RIGHT", -4, 0)
        hdr:SetJustifyH("LEFT")
        hdr:SetWordWrap(false)
        box.hdrBtn = hdrBtn
        box.hdr = hdr

        local sgIdx = g
        hdrBtn:SetScript("OnClick", function()
            local sel = panel._raidSelectedMember
            if sel and ns.Group and ns.Group.CanEditRaidLayout and ns.Group:CanEditRaidLayout() then
                if ns.Group.MoveRaidMemberToSubgroup and ns.Group:MoveRaidMemberToSubgroup(sel, sgIdx) then
                    panel._raidSelectedMember = nil
                    panel:Refresh(false)
                end
            end
        end)
        hdrBtn:SetScript("OnEnter", function(selfHdr)
            local sel = panel._raidSelectedMember
            if not (sel and GameTooltip and ns.Group and ns.Group.CanEditRaidLayout and ns.Group:CanEditRaidLayout()) then return end
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then return end
            if (sel.subgroup or 1) == sgIdx then return end
            local cnt = 0
            for _, gm in ipairs(ns.Group:GetMembers() or {}) do
                if (gm.subgroup or 1) == sgIdx then
                    cnt = cnt + 1
                end
            end
            if cnt >= 5 then return end
            GameTooltip:SetOwner(selfHdr, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Move to G%d"]:format(sgIdx), 0.45, 0.85, 1.0)
            GameTooltip:Show()
        end)
        hdrBtn:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)

        local slots = {}
        for s = 1, 5 do
            local btn = CreateFrame("Button", nil, box)
            btn:SetHeight(20)
            btn:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -24 - (s - 1) * 20)
            btn:SetPoint("TOPRIGHT", box, "TOPRIGHT", -6, -24 - (s - 1) * 20)
            btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            local selTex = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
            selTex:SetAllPoints()
            selTex:SetColorTexture(1.0, 0.80, 0.22, 0.22)
            selTex:Hide()
            btn.selTex = selTex
            local hl = btn:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.82, 0.25, 0.14)
            local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", 4, 0)
            lbl:SetPoint("RIGHT", -4, 0)
            lbl:SetJustifyH("LEFT")
            lbl:SetWordWrap(false)
            btn.lbl = lbl
            btn:SetScript("OnClick", function(selfBtn, mouseBtn)
                local m = selfBtn._member
                if m then
                    if mouseBtn == "LeftButton" and panel._raidSelectedMember and ns.Group and ns.Group.CanEditRaidLayout and ns.Group:CanEditRaidLayout() then
                        local sel = panel._raidSelectedMember
                        if sel.lookupKey == m.lookupKey then
                            panel._raidSelectedMember = nil
                            panel:Refresh(false)
                        elseif ns.Group.SwapRaidMembers and ns.Group:SwapRaidMembers(sel, m) then
                            panel._raidSelectedMember = nil
                        end
                        return
                    end
                    OpenGroupMemberMenu(selfBtn, panel, m)
                elseif selfBtn._isEmptyMoveSlot and panel._raidSelectedMember and ns.Group and ns.Group.MoveRaidMemberToSubgroup then
                    if ns.Group:MoveRaidMemberToSubgroup(panel._raidSelectedMember, sgIdx) then
                        panel._raidSelectedMember = nil
                        panel:Refresh(false)
                    end
                end
            end)
            btn:SetScript("OnEnter", function(selfBtn)
                if not GameTooltip then return end
                if selfBtn._isEmptyMoveSlot and panel._raidSelectedMember then
                    GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                    GameTooltip:ClearLines()
                    GameTooltip:AddLine(L["Move to G%d"]:format(sgIdx), 0.45, 0.85, 1.0)
                    GameTooltip:Show()
                    return
                end
                if not selfBtn._member then return end
                local m = selfBtn._member
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                local hex = Compat.ClassHex and Compat.ClassHex(m.classFile) or "|cffffffff"
                GameTooltip:AddLine(hex .. (m.displayName or "?") .. "|r" .. (m.level and (" " .. L["Lv %d"]:format(m.level)) or ""))
                if m.zone and m.zone ~= "" then
                    GameTooltip:AddLine(m.zone, 0.78, 0.84, 0.92)
                end
                if m.instanceUsed ~= nil then
                    GameTooltip:AddLine(L["Instances (1h): %d/%d"]:format(m.instanceUsed, m.instanceMax or 5), 0.88, 0.82, 0.48)
                end
                if ns.Group and ns.Group.CanEditRaidLayout and ns.Group:CanEditRaidLayout() then
                    local inCombatTip = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                    if not inCombatTip then
                        if panel._raidSelectedMember and panel._raidSelectedMember.lookupKey ~= m.lookupKey then
                            GameTooltip:AddLine(L["Click: Swap with %s"]:format(panel._raidSelectedMember.displayName or "?"), 1.0, 0.84, 0.35, true)
                        else
                            GameTooltip:AddLine(L["Click: Move, swap, assign MT/MA, or options"], 0.45, 0.85, 1.0, true)
                        end
                    end
                end
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function()
                if GameTooltip then GameTooltip:Hide() end
            end)
            btn:Hide()
            slots[s] = btn
        end
        box.slots = slots
        boxes[g] = box
    end

    sf.toolbar = toolbar
    sf.selBanner = selBanner
    sf.content = child
    sf.boxes = boxes

    local function LayoutGrid()
        local w = math.floor((sf:GetWidth() or listCard:GetWidth() or 640) + 0.5)
        if w <= 40 then w = 640 end
        local activeCount = sf._visibleBoxes or 8
        local scaleMode = (ns.Group and ns.Group.GetRaidGridScale and ns.Group:GetRaidGridScale()) or "normal"
        local boxH, rowH, hdrH, minColW, gap, fontObj
        if scaleMode == "compact" then
            boxH, rowH, hdrH, minColW, gap, fontObj = 104, 16, 20, 155, 5, GameFontHighlightSmall
        elseif scaleMode == "large" then
            boxH, rowH, hdrH, minColW, gap, fontObj = 166, 26, 28, 285, 8, GameFontHighlight
        else
            boxH, rowH, hdrH, minColW, gap, fontObj = 128, 20, 23, 210, 6, GameFontHighlightSmall
        end
        local sig = w .. ":" .. activeCount .. ":" .. scaleMode
        if sf._scGridSig == sig then
            return
        end
        sf._scGridSig = sig
        if math.abs((child:GetWidth() or 0) - w) >= 1 then
            child:SetWidth(w)
        end
        local cols = math.max(1, math.min(scaleMode == "large" and 2 or 4, math.floor((w + gap) / (minColW + gap))))
        local boxW = math.floor((w - (cols - 1) * gap) / cols)
        local rowsNeeded = math.max(1, math.ceil(activeCount / cols))
        for g = 1, 8 do
            local box = boxes[g]
            if g <= activeCount then
                local idx0 = g - 1
                local col = idx0 % cols
                local row = math.floor(idx0 / cols)
                box:ClearAllPoints()
                box:SetPoint("TOPLEFT", child, "TOPLEFT", col * (boxW + gap), -row * (boxH + gap))
                if math.abs((box:GetWidth() or 0) - boxW) >= 1 then
                    box:SetWidth(boxW)
                end
                if math.abs((box:GetHeight() or 0) - boxH) >= 1 then
                    box:SetHeight(boxH)
                end
                box.hdrBtn:SetHeight(hdrH)
                if fontObj and box.hdr.SetFontObject then
                    box.hdr:SetFontObject(scaleMode == "large" and GameFontNormal or GameFontNormalSmall)
                end
                for s = 1, 5 do
                    local sBtn = box.slots[s]
                    sBtn:SetHeight(rowH)
                    sBtn:ClearAllPoints()
                    sBtn:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -hdrH - 3 - (s - 1) * rowH)
                    sBtn:SetPoint("TOPRIGHT", box, "TOPRIGHT", -6, -hdrH - 3 - (s - 1) * rowH)
                    if fontObj and sBtn.lbl.SetFontObject then
                        sBtn.lbl:SetFontObject(fontObj)
                    end
                end
            end
        end
        local targetH = rowsNeeded * (boxH + gap)
        if math.abs((child:GetHeight() or 0) - targetH) >= 1 then
            child:SetHeight(targetH)
        end
    end
    sf:SetScript("OnSizeChanged", LayoutGrid)
    sf.LayoutGrid = LayoutGrid

    panel.raidToolbar = toolbar
    panel.raidSelBanner = selBanner
    panel.raidGrid = sf
    return sf
end

local function UpdateRaidGridFrame(panel, comp)
    local sf = panel.raidGrid
    if not sf then return end
    local pal = Theme:GetPalette()
    if Theme and Theme.StyleScrollFrame then
        Theme:StyleScrollFrame(sf)
    end
    local toolbar = panel.raidToolbar
    local selBanner = panel.raidSelBanner
    local canEdit = ns.Group and ns.Group.CanEditRaidLayout and ns.Group:CanEditRaidLayout()
    local curScale = (ns.Group and ns.Group.GetRaidGridScale and ns.Group:GetRaidGridScale()) or "normal"
    local showAll = (ns.db and ns.db.settings and ns.db.settings.groupRaidGridShowAll == true) or (panel._raidSelectedMember ~= nil and canEdit)

    if panel._raidSelectedMember then
        local stillHere = false
        for _, gm in ipairs(ns.Group and ns.Group:GetMembers() or {}) do
            if gm.lookupKey == panel._raidSelectedMember.lookupKey then
                panel._raidSelectedMember = gm
                stillHere = true
                break
            end
        end
        if not stillHere or not canEdit then
            panel._raidSelectedMember = nil
        end
    end

    if toolbar then
        toolbar:Show()
        Theme:ApplyBackdrop(toolbar, "surface", pal)
        for _, sb in ipairs(toolbar.sizeBtns or {}) do
            Theme:StyleButton(sb, "default")
            Theme:SetButtonActive(sb, sb._sizeKey == curScale, "default")
        end
        Theme:StyleButton(toolbar.btnShowAll, "default")
        Theme:SetButtonActive(toolbar.btnShowAll, ns.db and ns.db.settings and ns.db.settings.groupRaidGridShowAll == true, "default")
        Theme:StyleButton(toolbar.btnLoot, "default")
        Theme:StyleButton(toolbar.btnFrames, "default")
        if toolbar.LayoutRaidToolbar then
            toolbar.LayoutRaidToolbar(toolbar)
        end
    end

    local hasSel = (panel._raidSelectedMember ~= nil) and canEdit
    local inCombatGrid = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if selBanner then
        selBanner:SetShown(hasSel)
        sf:ClearAllPoints()
        if hasSel then
            Theme:ApplyBackdrop(selBanner, "inset", pal)
            Theme:StyleButton(selBanner.cancelBtn, "default")
            if inCombatGrid then
                selBanner.lbl:SetText("|cffff9b3d" .. L["Locked during combat"] .. ": " .. (panel._raidSelectedMember.displayName or "?") .. "|r")
            else
                selBanner.lbl:SetText("|cffffd24d" .. L["Moving: %s — click a player to swap or an open subgroup slot."]:format(panel._raidSelectedMember.displayName or "?") .. "|r")
            end
            local bH = math.max(28, math.ceil(((selBanner.lbl.GetStringHeight and selBanner.lbl:GetStringHeight()) or 14) + 10))
            if math.abs((selBanner:GetHeight() or 0) - bH) >= 2 then
                selBanner:SetHeight(bH)
            end
            sf:SetPoint("TOPLEFT", selBanner, "BOTTOMLEFT", 0, -4)
        else
            sf:SetPoint("TOPLEFT", toolbar, "BOTTOMLEFT", 0, -4)
        end
        sf:SetPoint("BOTTOMRIGHT", -20, 2)
    end

    local visibleBoxes = showAll and 8 or math.max(2, comp and comp.maxSubgroup or 2)
    sf._visibleBoxes = visibleBoxes
    for g = 1, 8 do
        local box = sf.boxes[g]
        local sg = comp and comp.subgroups and comp.subgroups[g]
        if g <= visibleBoxes and sg then
            box:Show()
            Theme:ApplyBackdrop(box, "surface", pal)
            local sup = sg.hasShaman and " |cff0070de[Sha]|r" or (sg.hasPaladin and " |cfff58cba[Pal]|r" or "")
            local rt = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:0:19:22:41|t" .. tostring(sg.TANK or 0)
            local rh = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:20:39:1:20|t" .. tostring(sg.HEALER or 0)
            local rd = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:20:39:22:41|t" .. tostring(sg.DAMAGER or 0)
            box.hdr:SetText(string.format("|cffffd24d%s|r  |cff9da7b5%s %s %s|r%s", L["Subgroup %d"]:format(g), rt, rh, rd, sup))
            local memberCount = sg.members and #sg.members or 0
            local showedMoveHint = false
            for s = 1, 5 do
                local btn = box.slots[s]
                local m = sg.members and sg.members[s]
                btn._isEmptyMoveSlot = nil
                if m then
                    btn._member = m
                    local isSel = hasSel and panel._raidSelectedMember and panel._raidSelectedMember.lookupKey == m.lookupKey
                    btn.selTex:SetShown(isSel)
                    local hex = (m.online ~= false and not m.isDead) and Compat.ClassHex(m.classFile) or "|cff8b949e"
                    local rShort = (m.role == "TANK" and "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:0:19:22:41|t ")
                        or (m.role == "HEALER" and "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:20:39:1:20|t ")
                        or (m.role == "DAMAGER" and "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:20:39:22:41|t " or "|cff8b949e·|r ")
                    local tags = ""
                    if m.isLeader then tags = tags .. " |cffffd24d[L]|r"
                    elseif m.isAssistant then tags = tags .. " |cff58a6ff[A]|r" end
                    if m.raidRole == "MAINTANK" then tags = tags .. " |cff58a6ff[MT]|r"
                    elseif m.raidRole == "MAINASSIST" then tags = tags .. " |cffffb833[MA]|r" end
                    if m.isDead then tags = tags .. " |cffff4d4d[" .. L["Dead"] .. "]|r"
                    elseif m.online == false then tags = tags .. " |cff8b949e[Off]|r" end
                    if m.ready == true then tags = tags .. " |cff3fb950[OK]|r"
                    elseif m.ready == false then tags = tags .. " |cffff4d4d[NO]|r" end
                    btn.lbl:SetText(rShort .. hex .. (m.displayName or "?") .. "|r" .. tags)
                    btn:Show()
                elseif hasSel and (not inCombatGrid) and (not showedMoveHint) and memberCount < 5 and (panel._raidSelectedMember.subgroup or 1) ~= g then
                    showedMoveHint = true
                    btn._member = nil
                    btn._isEmptyMoveSlot = true
                    btn.selTex:Hide()
                    btn.lbl:SetText("|cff58a6ff+ " .. L["Move to G%d"]:format(g) .. "|r")
                    btn:Show()
                else
                    btn._member = nil
                    btn.selTex:Hide()
                    btn:Hide()
                end
            end
        else
            box:Hide()
        end
    end
    sf.LayoutGrid()
end

local dungeonLogPromptModal = nil

function SocialPanels:ShowDungeonLogFirstRunPrompt(runRec)
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
        or (Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("group"))
        or (Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
        or (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("dungeonLogPromptShown"))
    then
        self._pendingDungeonLogPromptRec = nil
        return
    end
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        self._pendingDungeonLogPromptRec = runRec or true
        if not self._dungeonLogCombatFrame then
            local cf = CreateFrame("Frame")
            cf:RegisterEvent("PLAYER_REGEN_ENABLED")
            cf:SetScript("OnEvent", function()
                if not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
                    if SocialPanels._pendingDungeonLogPromptRec then
                        local rec = SocialPanels._pendingDungeonLogPromptRec
                        SocialPanels._pendingDungeonLogPromptRec = nil
                        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                            or (Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("group"))
                            or (Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
                        then
                            return
                        end
                        if C_Timer and C_Timer.After then
                            C_Timer.After(1.8, function()
                                if not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
                                    SocialPanels:ShowDungeonLogFirstRunPrompt(type(rec) == "table" and rec or nil)
                                end
                            end)
                        end
                    end
                end
            end)
            self._dungeonLogCombatFrame = cf
        end
        return
    end
    local p = Theme:GetPalette()
    if not dungeonLogPromptModal then
        local m = CreateFrame("Frame", "SocialCentralDungeonLogPromptModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(512, 304)
        m:SetPoint("CENTER")
        m:EnableMouse(true)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_dungeon_log_prompt" })
        if type(UISpecialFrames) == "table" then
            table.insert(UISpecialFrames, "SocialCentralDungeonLogPromptModal")
        end

        local solidBg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        solidBg:SetAllPoints(m)
        solidBg:SetTexture(WHITE8X8)
        solidBg:SetVertexColor(0.08, 0.075, 0.07, 1.0)
        m._solidOpaqueBg = solidBg

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Dungeon & Raid Group Log"])
        m.title = title
        if Theme.DecorateSectionHeader then
            Theme:DecorateSectionHeader(m, title, 390)
        end

        local closeBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if ns.SetAccountTutorialShown then
                    ns:SetAccountTutorialShown("dungeonLogPromptShown", true)
                end
                m:Hide()
            end,
        })
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        m.closeBtn = closeBtn

        m.helpBtn = AddHelp(
            m,
            closeBtn,
            L["Help: Dungeon & Raid Log"],
            L["Passively records started dungeon and raid groups, teammate names, roles, bosses defeated, and total run time from the first enemy pulled until the run ends."],
            L["View anytime in /sc -> Dungeon & Raid Log (or /sc runs). Uses zero combat-log scanning and keeps up to 120 compact runs so PC impact stays negligible."],
            "RIGHT",
            "LEFT",
            -6,
            0
        )

        local summaryCard = CreateFrame("Frame", nil, m, "BackdropTemplate")
        summaryCard:SetPoint("TOPLEFT", 16, -44)
        summaryCard:SetPoint("TOPRIGHT", -16, -44)
        summaryCard:SetHeight(64)
        m.summaryCard = summaryCard

        local runTitle = summaryCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        runTitle:SetPoint("TOPLEFT", 10, -10)
        runTitle:SetPoint("TOPRIGHT", -10, -10)
        runTitle:SetJustifyH("LEFT")
        runTitle:SetWordWrap(false)
        m.runTitle = runTitle

        local runSub = summaryCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        runSub:SetPoint("TOPLEFT", runTitle, "BOTTOMLEFT", 0, -6)
        runSub:SetPoint("RIGHT", summaryCard, "RIGHT", -10, 0)
        runSub:SetJustifyH("LEFT")
        runSub:SetWordWrap(true)
        m.runSub = runSub

        local body = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        body:SetPoint("TOPLEFT", summaryCard, "BOTTOMLEFT", 0, -12)
        body:SetPoint("TOPRIGHT", summaryCard, "BOTTOMRIGHT", 0, -12)
        body:SetJustifyH("LEFT")
        body:SetWordWrap(true)
        body:SetText(L["Your first dungeon/raid group has been recorded! You can check who you ran with and how long each run took anytime via /sc (Dungeon & Raid Log). Would you like to keep recording future runs?"])
        m.body = body

        local perfNote = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        perfNote:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
        perfNote:SetPoint("TOPRIGHT", body, "BOTTOMRIGHT", 0, -10)
        perfNote:SetJustifyH("LEFT")
        perfNote:SetWordWrap(true)
        perfNote:SetText(L["Ultra-lightweight: only runs when a dungeon/raid actually starts combat, with zero background polling. You can change this anytime in Settings -> Summary & Windows -> Dungeon & Raid Group Log."])
        m.perfNote = perfNote

        local btnKeep = Theme:CreateButton(m, 140, 26, L["Keep Recording"], "primary")
        Theme:AutoFitButton(btnKeep, 124, 18, 176)
        btnKeep:SetPoint("BOTTOMLEFT", 16, 14)
        btnKeep:SetScript("OnClick", function()
            if ns.db and ns.db.settings then
                ns.db.settings.dungeonRunLogEnabled = true
            end
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown("dungeonLogPromptShown", true)
            end
            m:Hide()
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end)
        m.btnKeep = btnKeep

        local btnOpen = Theme:CreateButton(m, 130, 26, L["Open Log"], "default")
        Theme:AutoFitButton(btnOpen, 108, 16, 162)
        btnOpen:SetPoint("LEFT", btnKeep, "RIGHT", 8, 0)
        btnOpen:SetScript("OnClick", function()
            if ns.db and ns.db.settings then
                ns.db.settings.dungeonRunLogEnabled = true
            end
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown("dungeonLogPromptShown", true)
            end
            m:Hide()
            if ns.UI and ns.UI.OpenGroupRunsView then
                ns.UI:OpenGroupRunsView()
            end
        end)
        m.btnOpen = btnOpen

        local btnDisable = Theme:CreateButton(m, 124, 26, L["Disable Recording"], "danger")
        Theme:AutoFitButton(btnDisable, 110, 16, 168)
        btnDisable:SetPoint("BOTTOMRIGHT", -16, 14)
        btnDisable:SetScript("OnClick", function()
            if ns.db and ns.db.settings then
                ns.db.settings.dungeonRunLogEnabled = false
            end
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown("dungeonLogPromptShown", true)
            end
            m:Hide()
            if ns.BuildSettingsLink then
                ns:Print("%s %s", L["Dungeon & Raid recording disabled. Re-enable anytime in Settings -> Summary & Windows -> Dungeon & Raid Group Log."], ns:BuildSettingsLink("overview", "runs"))
            else
                ns:Print("%s", L["Dungeon & Raid recording disabled. Re-enable anytime in Settings -> Summary & Windows -> Dungeon & Raid Group Log."])
            end
            ns:Emit("GROUP_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end)
        m.btnDisable = btnDisable

        m:HookScript("OnHide", function()
            if not m._hidingForCombat and ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown("dungeonLogPromptShown", true)
            end
        end)
        m:RegisterEvent("PLAYER_REGEN_DISABLED")
        m:RegisterEvent("PLAYER_REGEN_ENABLED")
        m:SetScript("OnEvent", function(selfM, ev)
            if ev == "PLAYER_REGEN_DISABLED" and selfM:IsShown() then
                selfM._suspendedRunRec = selfM._activeRunRec or true
                selfM._hidingForCombat = true
                selfM:Hide()
                selfM._hidingForCombat = false
            elseif ev == "PLAYER_REGEN_ENABLED" and selfM._suspendedRunRec then
                local rec = selfM._suspendedRunRec
                selfM._suspendedRunRec = nil
                if C_Timer and C_Timer.After then
                    C_Timer.After(1.8, function()
                        if not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
                            SocialPanels:ShowDungeonLogFirstRunPrompt(type(rec) == "table" and rec or nil)
                        end
                    end)
                end
            end
        end)

        dungeonLogPromptModal = m
        SocialPanels:TrackModal(m)
    end

    local m = dungeonLogPromptModal
    m._activeRunRec = runRec
    local wBg = p.windowBg or { 0.08, 0.075, 0.07, 1.0 }
    if m._solidOpaqueBg then
        m._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
    end
    Theme:ApplyBackdrop(m, "window", p)
    Theme:ApplyBackdrop(m.summaryCard, "surface", p)
    local gold = p.textGold or p.accent or { 1.0, 0.82, 0.25 }
    m.title:SetTextColor(gold[1], gold[2], gold[3])
    m.body:SetTextColor(p.text[1], p.text[2], p.text[3])
    m.perfNote:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    Theme:StyleButton(m.closeBtn, "default")
    Theme:StyleButton(m.btnKeep, "primary")
    Theme:StyleButton(m.btnOpen, "default")
    Theme:StyleButton(m.btnDisable, "danger")
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end

    local kindLbl = (runRec and runRec.t == "raid") and L["Raid"] or L["Dungeon"]
    local durTxt = (ns.Group and ns.Group.FormatRunDuration and runRec) and ns.Group:FormatRunDuration(runRec.dur or 0) or "0s"
    local instName = (runRec and runRec.z) or L["Instance"]
    local sz = (runRec and runRec.sz) or 1
    local bk = (runRec and runRec.bk) or 0
    m.runTitle:SetText(string.format("|cff58a6ff[%s]|r  %s  ·  |cffffd24d%s|r", kindLbl, instName, durTxt))
    local endLbl = (ns.Group and ns.Group.GetRunEndReasonLabel and runRec) and ns.Group:GetRunEndReasonLabel(runRec.er) or L["Completed"]
    local bossPart = bk > 0 and ("  ·  " .. ((bk == 1) and L["1 boss"] or L["%d bosses"]:format(bk))) or ""
    local dmgPart = ""
    if runRec and runRec.dm and (runRec.dm.dmg or 0) > 0 and ns.Group and ns.Group.FormatCompactNumber then
        dmgPart = string.format("  ·  %s: %s (%s/s)", L["Dmg"], ns.Group:FormatCompactNumber(runRec.dm.dmg), ns.Group:FormatCompactNumber(runRec.dm.dps or 0))
    end
    m.runSub:SetText(string.format("%s: %d%s%s  ·  %s", L["Members"], sz, bossPart, dmgPart, endLbl))
    m.runSub:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])

    Theme:PrepareTopOverlayModal(m, 860)
    m:Show()
    if Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(m, 8)
    end
end

local function FormatStatCompact(n)
    if ns.Group and ns.Group.FormatCompactNumber then
        return ns.Group:FormatCompactNumber(n)
    end
    return tostring(math.floor(tonumber(n) or 0))
end

local function FormatGoldCompact(copper)
    if ns.Group and ns.Group.FormatCopperCompact then
        return ns.Group:FormatCopperCompact(copper)
    end
    return tostring(math.floor(tonumber(copper) or 0)) .. "c"
end

local function BuildDungeonRunMeterRows(rec)
    if type(rec) ~= "table" or not rec.dm then return {} end
    local rows = {}
    local dm = rec.dm
    if (dm.myDmg or 0) > 0 or (dm.myHeal or 0) > 0 or (dm.myTkn or 0) > 0 or (dm.myIntr or 0) > 0 or (dm.myDisp or 0) > 0 or (dm.myD or 0) > 0 then
        rows[#rows + 1] = {
            name = rec.ch or L["Player"],
            classFile = rec.cl,
            role = dm.myRole or "NONE",
            dmg = dm.myDmg or 0,
            dps = dm.myDps or 0,
            heal = dm.myHeal or 0,
            hps = dm.myHps or 0,
            tkn = dm.myTkn or 0,
            intr = dm.myIntr or 0,
            disp = dm.myDisp or 0,
            d = dm.myD or 0,
            isSelf = true,
        }
    end
    for _, mm in ipairs(rec.m or {}) do
        if mm and mm.n and ((mm.dmg or 0) > 0 or (mm.heal or 0) > 0 or (mm.tkn or 0) > 0 or (mm.intr or 0) > 0 or (mm.disp or 0) > 0 or (mm.d or 0) > 0) then
            rows[#rows + 1] = {
                name = mm.n,
                classFile = mm.c,
                role = mm.r or "NONE",
                dmg = mm.dmg or 0,
                dps = mm.dps or 0,
                heal = mm.heal or 0,
                hps = mm.hps or 0,
                tkn = mm.tkn or 0,
                intr = mm.intr or 0,
                disp = mm.disp or 0,
                d = mm.d or 0,
                isSelf = false,
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.dmg ~= b.dmg then return a.dmg > b.dmg end
        if a.heal ~= b.heal then return a.heal > b.heal end
        if a.tkn ~= b.tkn then return a.tkn > b.tkn end
        return (a.name or "") < (b.name or "")
    end)
    return rows
end

local function AppendDungeonRunTooltipMetrics(rec)
    if not (rec and GameTooltip) then return end
    if rec.diff and rec.diff ~= "" then
        GameTooltip:AddDoubleLine(L["Difficulty"], rec.diff, 0.78, 0.84, 0.92, 0.92, 0.94, 0.96)
    end
    if (rec.cdur or 0) > 0 or (rec.pulls or 0) > 0 then
        local cDurTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(rec.cdur or 0) or "0s"
        local pCnt = rec.pulls or 0
        local valTxt = (pCnt > 0) and (((pCnt == 1) and L["%s (1 pull)"] or L["%s (%d pulls)"]):format(cDurTxt, pCnt)) or cDurTxt
        GameTooltip:AddDoubleLine(L["Active Combat"], valTxt, 0.78, 0.84, 0.92, 1.0, 0.82, 0.35)
    end
    if (rec.dth or 0) > 0 or (rec.wipes or 0) > 0 then
        local dCnt = rec.dth or 0
        local wCnt = rec.wipes or 0
        GameTooltip:AddDoubleLine(
            L["Deaths / Wipes"],
            ((dCnt == 1) and L["1 death"] or L["%d deaths"]:format(dCnt)) .. "  ·  " .. ((wCnt == 1) and L["1 wipe"] or L["%d wipes"]:format(wCnt)),
            0.78, 0.84, 0.92,
            1.0, 0.45, 0.45
        )
    end

    local dm = rec.dm
    if dm and ((dm.dmg or 0) > 0 or (dm.heal or 0) > 0 or (dm.tkn or 0) > 0) then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Damage Meter (Blizzard)"], 1.0, 0.78, 0.25)
        if (dm.dmg or 0) > 0 then
            GameTooltip:AddDoubleLine(
                L["Group Damage"],
                string.format("%s (%s DPS)", FormatStatCompact(dm.dmg), FormatStatCompact(dm.dps or 0)),
                0.80, 0.86, 0.94,
                1.0, 0.74, 0.32
            )
        end
        if (dm.heal or 0) > 0 then
            GameTooltip:AddDoubleLine(
                L["Group Healing"],
                string.format("%s (%s HPS)", FormatStatCompact(dm.heal), FormatStatCompact(dm.hps or 0)),
                0.80, 0.86, 0.94,
                0.35, 0.90, 0.55
            )
        end
        if (dm.tkn or 0) > 0 then
            GameTooltip:AddDoubleLine(L["Damage Taken"], FormatStatCompact(dm.tkn), 0.80, 0.86, 0.94, 0.92, 0.62, 0.62)
        end
        if (dm.intr or 0) > 0 or (dm.disp or 0) > 0 then
            local iCnt = dm.intr or 0
            local dpCnt = dm.disp or 0
            GameTooltip:AddDoubleLine(
                L["Interrupts / Dispels"],
                ((iCnt == 1) and L["1 interrupt"] or L["%d interrupts"]:format(iCnt)) .. "  ·  " .. ((dpCnt == 1) and L["1 dispel"] or L["%d dispels"]:format(dpCnt)),
                0.80, 0.86, 0.94,
                0.55, 0.85, 1.0
            )
        end

        local mRows = BuildDungeonRunMeterRows(rec)
        local groupDmg = math.max(1, dm.dmg or 1)
        local capRows = math.min(#mRows, 10)
        for idx = 1, capRows do
            local r = mRows[idx]
            local hex = Compat.ClassHex(r.classFile)
            local rTag = ROLE_BADGES[r.role or "NONE"] or ""
            local selfStar = r.isSelf and "|cffffd24d*|r " or ""
            local left = string.format("%d. %s%s %s%s|r", idx, selfStar, rTag, hex, r.name or "?")
            local parts = {}
            if r.dmg > 0 then
                local pct = math.floor(((r.dmg / groupDmg) * 100) + 0.5)
                parts[#parts + 1] = string.format("|cffffb84d%s (%d%%, %s/s)|r", FormatStatCompact(r.dmg), pct, FormatStatCompact(r.dps))
            end
            if r.heal > 0 then
                parts[#parts + 1] = string.format("|cff57d98c+%s (%s/s)|r", FormatStatCompact(r.heal), FormatStatCompact(r.hps))
            end
            if r.intr > 0 then
                parts[#parts + 1] = string.format("|cff58a6ff%di|r", r.intr)
            end
            if r.disp > 0 then
                parts[#parts + 1] = string.format("|cffb392f0%ddp|r", r.disp)
            end
            if r.d > 0 then
                parts[#parts + 1] = string.format("|cffff5555%dd|r", r.d)
            end
            GameTooltip:AddDoubleLine(left, table.concat(parts, " · "), 1, 1, 1, 0.92, 0.94, 0.96)
        end
    end

    local hasRewards = (rec.xp or 0) > 0 or (rec.lvup or 0) > 0 or (rec.gold or 0) > 0
    local hasLoot = type(rec.loot) == "table" and #rec.loot > 0
    if hasRewards or hasLoot then
        GameTooltip:AddLine(" ")
        if hasRewards then
            local rw = {}
            if (rec.xp or 0) > 0 then rw[#rw + 1] = "|cffc084fc" .. L["+%s XP"]:format(FormatStatCompact(rec.xp)) .. "|r" end
            if (rec.lvup or 0) > 0 then rw[#rw + 1] = "|cffffd24d" .. L["+%d Lv"]:format(rec.lvup) .. "|r" end
            if (rec.gold or 0) > 0 then rw[#rw + 1] = "|cffffd24d+" .. FormatGoldCompact(rec.gold) .. "|r" end
            GameTooltip:AddDoubleLine(L["Rewards & Progress"], table.concat(rw, "  ·  "), 0.78, 0.84, 0.92, 1, 1, 1)
        end
        if hasLoot then
            GameTooltip:AddLine(L["Notable Loot (%d)"]:format(#rec.loot), 0.45, 0.82, 1.0)
            for idx = 1, #rec.loot do
                local it = rec.loot[idx]
                if it and it.n then
                    local qc = (ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.q or 1]) or nil
                    local qHex = (qc and qc.hex) or "|cff1eff00"
                    local whoTxt = (it.w and it.w ~= "") and ("  ->  " .. it.w) or ""
                    GameTooltip:AddLine("  " .. qHex .. "[" .. it.n .. "]|r" .. whoTxt, 0.85, 0.88, 0.92)
                end
            end
        end
    end
end

local function FormatDungeonRunCopyText(rec, meterOnly)
    if type(rec) ~= "table" then return "" end
    local kindLbl = (rec.t == "raid") and L["Raid"] or L["Dungeon"]
    local durTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(rec.dur or 0) or tostring(rec.dur or 0)
    local whenTxt = rec.st and date("%Y-%m-%d %H:%M", rec.st) or ""
    local lines = {}

    if meterOnly then
        local cPart = (rec.cdur and rec.cdur > 0 and ns.Group and ns.Group.FormatRunDuration)
            and ns.Group:FormatRunDuration(rec.cdur)
            or durTxt
        local pullPart = ((rec.pulls or 0) > 0) and (", " .. (((rec.pulls or 0) == 1) and L["1 pull"] or L["%d pulls"]:format(rec.pulls))) or ""
        lines[#lines + 1] = string.format("[%s] %s (%s%s)", L["Damage Meter (Blizzard)"], rec.z or "?", cPart, pullPart)
        if rec.dm then
            if (rec.dm.dmg or 0) > 0 then
                lines[#lines + 1] = string.format("%s: %s (%s DPS) | %s: %s (%s HPS)",
                    L["Group Damage"], FormatStatCompact(rec.dm.dmg), FormatStatCompact(rec.dm.dps or 0),
                    L["Group Healing"], FormatStatCompact(rec.dm.heal or 0), FormatStatCompact(rec.dm.hps or 0))
            end
            if (rec.dm.intr or 0) > 0 or (rec.dm.disp or 0) > 0 then
                local iCnt = rec.dm.intr or 0
                local dpCnt = rec.dm.disp or 0
                lines[#lines + 1] = ((iCnt == 1) and L["1 interrupt"] or L["%d interrupts"]:format(iCnt)) .. "  ·  " .. ((dpCnt == 1) and L["1 dispel"] or L["%d dispels"]:format(dpCnt))
            end
            local mRows = BuildDungeonRunMeterRows(rec)
            local groupDmg = math.max(1, rec.dm.dmg or 1)
            for idx, r in ipairs(mRows) do
                local roleTxt = (r.role and r.role ~= "NONE") and (" [" .. r.role .. "]") or ""
                local dmgPct = (r.dmg > 0) and string.format("%s (%d%%, %s DPS)", FormatStatCompact(r.dmg), math.floor(((r.dmg / groupDmg) * 100) + 0.5), FormatStatCompact(r.dps)) or "0"
                local extras = {}
                if r.heal > 0 then extras[#extras + 1] = string.format("%s HPS (%s)", FormatStatCompact(r.hps), FormatStatCompact(r.heal)) end
                if r.intr > 0 then extras[#extras + 1] = tostring(r.intr) .. " intr" end
                if r.disp > 0 then extras[#extras + 1] = tostring(r.disp) .. " disp" end
                if r.d > 0 then extras[#extras + 1] = tostring(r.d) .. " d" end
                local tail = (#extras > 0) and (" | " .. table.concat(extras, ", ")) or ""
                lines[#lines + 1] = string.format("%d. %s%s: %s%s", idx, r.name or "?", roleTxt, dmgPct, tail)
            end
        end
        return table.concat(lines, "\n")
    end

    lines = {
        string.format("[%s] %s — %s (%s)", kindLbl, rec.z or "?", durTxt, whenTxt),
        string.format("%s: %s", L["Character"], rec.ch or "?"),
    }
    if rec.diff and rec.diff ~= "" then
        lines[#lines + 1] = string.format("%s: %s", L["Difficulty"], rec.diff)
    end
    if (rec.cdur or 0) > 0 or (rec.pulls or 0) > 0 then
        local cTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(rec.cdur or 0) or "0s"
        local pCnt = rec.pulls or 0
        lines[#lines + 1] = string.format("%s: %s (%s)", L["Active Combat"], cTxt, (pCnt == 1) and L["1 pull"] or L["%d pulls"]:format(pCnt))
    end
    if (rec.dth or 0) > 0 or (rec.wipes or 0) > 0 then
        local dCnt = rec.dth or 0
        local wCnt = rec.wipes or 0
        lines[#lines + 1] = string.format("%s: %s", L["Deaths / Wipes"], ((dCnt == 1) and L["1 death"] or L["%d deaths"]:format(dCnt)) .. "  ·  " .. ((wCnt == 1) and L["1 wipe"] or L["%d wipes"]:format(wCnt)))
    end
    if (rec.bk or 0) > 0 or rec.done ~= nil or (rec.bt and rec.bt > 0) then
        local bossNames = (type(rec.bs) == "table" and #rec.bs > 0) and (" (" .. table.concat(rec.bs, ", ") .. ")") or ""
        local bCountStr = (rec.bt and rec.bt > 0) and (tostring(rec.bk or 0) .. "/" .. tostring(rec.bt)) or tostring(rec.bk or 0)
        local compStr = ""
        if rec.fb then
            compStr = " [" .. L["Final Boss Killed"] .. "]"
        elseif rec.ab or rec.done then
            compStr = " [" .. L["Completed"] .. "]"
        else
            compStr = " [" .. L["Incomplete"] .. "]"
        end
        lines[#lines + 1] = string.format("%s: %s%s%s", L["Bosses Defeated"], bCountStr, compStr, bossNames)
    end
    if rec.dm and ((rec.dm.dmg or 0) > 0 or (rec.dm.heal or 0) > 0) then
        lines[#lines + 1] = string.format("%s: %s (%s DPS) | %s: %s (%s HPS)",
            L["Group Damage"], FormatStatCompact(rec.dm.dmg or 0), FormatStatCompact(rec.dm.dps or 0),
            L["Group Healing"], FormatStatCompact(rec.dm.heal or 0), FormatStatCompact(rec.dm.hps or 0))
        local mRows = BuildDungeonRunMeterRows(rec)
        local groupDmg = math.max(1, rec.dm.dmg or 1)
        for idx, r in ipairs(mRows) do
            if idx <= 15 then
                local roleTxt = (r.role and r.role ~= "NONE") and (" [" .. r.role .. "]") or ""
                lines[#lines + 1] = string.format("  %d. %s%s: %s dmg (%d%%, %s DPS) | %s heal",
                    idx, r.name or "?", roleTxt, FormatStatCompact(r.dmg), math.floor(((r.dmg / groupDmg) * 100) + 0.5), FormatStatCompact(r.dps), FormatStatCompact(r.heal))
            end
        end
    end
    if (rec.xp or 0) > 0 or (rec.lvup or 0) > 0 or (rec.gold or 0) > 0 then
        local rw = {}
        if (rec.xp or 0) > 0 then rw[#rw + 1] = L["+%s XP"]:format(FormatStatCompact(rec.xp)) end
        if (rec.lvup or 0) > 0 then rw[#rw + 1] = L["+%d Lv"]:format(rec.lvup) end
        if (rec.gold or 0) > 0 then rw[#rw + 1] = "+" .. FormatGoldCompact(rec.gold) end
        lines[#lines + 1] = string.format("%s: %s", L["Rewards & Progress"], table.concat(rw, ", "))
    end
    if type(rec.loot) == "table" and #rec.loot > 0 then
        local lParts = {}
        for _, it in ipairs(rec.loot) do
            if it and it.n then
                lParts[#lParts + 1] = "[" .. it.n .. "]" .. ((it.w and it.w ~= "") and (" (" .. it.w .. ")") or "")
            end
        end
        lines[#lines + 1] = string.format("%s: %s", L["Notable Loot (%d)"]:format(#rec.loot), table.concat(lParts, ", "))
    end
    local names = {}
    for _, mm in ipairs(rec.m or {}) do
        if mm and mm.n then
            local roleTxt = (mm.r and mm.r ~= "NONE") and (" [" .. mm.r .. "]") or ""
            local lvTxt = mm.lv and (" [" .. L["Left early"] .. "]") or ""
            local gTxt = (mm.g and mm.g ~= "") and (" <" .. mm.g .. ">") or ""
            names[#names + 1] = mm.n .. roleTxt .. lvTxt .. gTxt
        end
    end
    lines[#lines + 1] = string.format("%s (%d): %s", L["Teammates"], #names, (#names > 0) and table.concat(names, ", ") or "-")
    return table.concat(lines, "\n")
end

local function OpenDungeonRunContextMenu(anchor, panel, rec)
    if not (anchor and rec and MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        local durTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(rec.dur or 0) or ""
        root:CreateTitle((rec.z or L["Instance"]) .. (durTxt ~= "" and ("  (" .. durTxt .. ")") or ""))

        local members = rec.m or {}
        local earlyLeavers = {}
        for _, mm in ipairs(members) do
            if mm and mm.n and mm.lv and not (Compat and Compat.IsPlaceholderUnitName and Compat.IsPlaceholderUnitName(mm.n)) then
                earlyLeavers[#earlyLeavers + 1] = mm
            end
        end
        if #earlyLeavers > 0 and Store then
            local compNote = (rec.bt and rec.bt > 0)
                and (((rec.bt == 1) and L["Left %s early (%d/%d boss)"] or L["Left %s early (%d/%d bosses)"]):format(rec.z or L["Instance"], rec.bk or 0, rec.bt))
                or ((((rec.bk or 0) == 1) and L["Left %s early (%d boss)"] or L["Left %s early (%d bosses)"]):format(rec.z or L["Instance"], rec.bk or 0))
            root:CreateTitle("|cffff9b42" .. L["Early Leavers"] .. " (" .. tostring(#earlyLeavers) .. ")|r")
            for _, mm in ipairs(earlyLeavers) do
                local mKey = mm.k or mm.n
                local mName = mm.n
                local hex = Compat.ClassHex(mm.c)
                local curMeta = (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(mKey)) or (Store.GetSocialMeta and Store:GetSocialMeta(mKey))
                local isAvoid = (curMeta and curMeta.flag == "AVOID") == true
                local leaverNote = (mm.lvBoss and rec.bt and rec.bt > 0)
                    and (((rec.bt == 1) and L["Left %s early (%d/%d boss)"] or L["Left %s early (%d/%d bosses)"]):format(rec.z or L["Instance"], mm.lvBoss, rec.bt))
                    or compNote
                local lbl = isAvoid
                    and ("|cffff4d4d[x] " .. L["Avoid List"] .. ":|r " .. hex .. mName .. "|r")
                    or ("|cffff9b42+ " .. L["Add to Avoid List"] .. ":|r " .. hex .. mName .. "|r")
                root:CreateButton(lbl, function()
                    if isAvoid then
                        SocialPanels:ConfirmToggleOrRemoveAvoid(mKey, mName, function()
                            if panel and panel.Refresh then panel:Refresh(false) end
                        end)
                    elseif SocialPanels.OpenAvoidReasonPopup then
                        SocialPanels:OpenAvoidReasonPopup(mKey, mName, {
                            defaultNote = leaverNote,
                            onDone = function()
                                if panel and panel.Refresh then panel:Refresh(false) end
                            end,
                        })
                    elseif Store.FlagPlayerAvoid then
                        Store:FlagPlayerAvoid(mKey, leaverNote, mName)
                        ns:Emit("SOCIAL_UPDATED")
                        ns:Emit("GROUP_UPDATED")
                        if panel and panel.Refresh then panel:Refresh(false) end
                    elseif Store.SetSocialMeta then
                        Store:SetSocialMeta(mKey, { flag = "AVOID", note = leaverNote, displayName = mName })
                        ns:Emit("SOCIAL_UPDATED")
                        ns:Emit("GROUP_UPDATED")
                        if panel and panel.Refresh then panel:Refresh(false) end
                    end
                end)
            end
            root:CreateDivider()
        end

        if #members > 0 then
            local sub = root:CreateButton(L["Teammates"] .. " (" .. tostring(#members) .. ")")
            local shownMax = math.min(#members, 25)
            for i = 1, shownMax do
                local mm = members[i]
                if mm and mm.n then
                    local hex = Compat.ClassHex(mm.c)
                    local roleTag = ROLE_BADGES[mm.r or "NONE"] or ""
                    local lvTag = mm.lv and (" |cffff9b42[" .. L["Left early"] .. "]|r") or ""
                    local mSub = sub:CreateButton(hex .. mm.n .. "|r " .. roleTag .. lvTag)
                    mSub:CreateButton(L["Whisper"], function()
                        if ns.Chat and ns.Chat.OpenPreferredConversation then
                            ns.Chat:OpenPreferredConversation({
                                targetName = mm.n,
                                lookupKey = mm.k,
                            })
                        else
                            Compat.Whisper(mm.n)
                        end
                    end)
                    mSub:CreateButton(L["Invite to Group"], function()
                        Compat.Invite(mm.n)
                    end)
                    if ns.Watchlist and ns.Watchlist.Add then
                        mSub:CreateButton(L["Add to Watchlist"], function()
                            ns.Watchlist:Add(mm.n)
                        end)
                    end
                    if Store and Store.SetSocialFlag then
                        local curMeta = (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(mm.k or mm.n)) or (Store.GetSocialMeta and Store:GetSocialMeta(mm.k or mm.n))
                        local isG = (curMeta and curMeta.flag == "GOOD") == true
                        local isA = (curMeta and curMeta.flag == "AVOID") == true
                        mSub:CreateButton((isG and "|cff3fb950[x]|r " or "") .. L["Good Partner (+)"], function()
                            Store:SetSocialFlag(mm.k or mm.n, "GOOD")
                            ns:Emit("SOCIAL_UPDATED")
                            if panel and panel.Refresh then panel:Refresh(false) end
                        end)
                        SocialPanels:AppendAvoidMenuItems(mSub, mm.k or mm.n, mm.n, function()
                            if panel and panel.Refresh then panel:Refresh(false) end
                        end, {
                            defaultNote = (not isA and mm.lv) and ((rec.bt and rec.bt > 0)
                                and (((rec.bt == 1) and L["Left %s early (%d/%d boss)"] or L["Left %s early (%d/%d bosses)"]):format(rec.z or L["Instance"], mm.lvBoss or rec.bk or 0, rec.bt))
                                or ((((mm.lvBoss or rec.bk or 0) == 1) and L["Left %s early (%d boss)"] or L["Left %s early (%d bosses)"]):format(rec.z or L["Instance"], mm.lvBoss or rec.bk or 0))) or nil,
                        })
                    end
                    mSub:CreateButton(L["Copy Name"], function()
                        if ns.UI and ns.UI.OpenCopyModal then
                            ns.UI:OpenCopyModal(mm.n, L["Copy Name"])
                        end
                    end)
                end
            end
        end

        root:CreateButton(L["Copy Run Summary"], function()
            if ns.UI and ns.UI.OpenCopyModal then
                ns.UI:OpenCopyModal(FormatDungeonRunCopyText(rec, false), L["Dungeon & Raid Log"])
            end
        end)

        if rec.dm and ((rec.dm.dmg or 0) > 0 or (rec.dm.heal or 0) > 0) then
            root:CreateButton(L["Copy Damage Meter Breakdown"], function()
                if ns.UI and ns.UI.OpenCopyModal then
                    ns.UI:OpenCopyModal(FormatDungeonRunCopyText(rec, true), L["Damage Meter (Blizzard)"])
                end
            end)
        end

        root:CreateDivider()
        root:CreateButton("|cffff5555" .. L["Delete This Run"] .. "|r", function()
            local function DoDelete()
                if ns.Group and ns.Group.DeleteDungeonRun then
                    ns.Group:DeleteDungeonRun(rec.id)
                end
                if panel and panel.Refresh then
                    panel:Refresh(false)
                end
            end
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Delete This Run"],
                    message = L["Remove %s from your Dungeon & Raid Log?"]:format(rec.z or L["Instance"]),
                    confirmText = L["Delete"],
                    confirmVariant = "danger",
                    onConfirm = DoDelete,
                })
            else
                DoDelete()
            end
        end)
    end)
end

local function CreateDungeonRunsSubView(panel, listCard)
    local rv = CreateFrame("Frame", nil, listCard)
    rv:SetAllPoints(listCard)
    rv:Hide()
    rv._filter = "ALL"

    local topStrip = CreateFrame("Frame", nil, rv)
    topStrip:SetPoint("TOPLEFT", 8, -6)
    topStrip:SetPoint("TOPRIGHT", -8, -6)
    topStrip:SetHeight(24)

    local helpBtn = AddHelp(
        topStrip,
        topStrip,
        L["Help: Dungeon & Raid Log"],
        L["Passively records started dungeon and raid groups, teammate names, roles, bosses defeated, completion status (final or all bosses), and any player who leaves early before completion."],
        L["Hover any run for the full roster and boss progress, click any run to flag early leavers onto your Avoid List or whisper/invite teammates, copy the summary, or click the Dice button to open Loot Roll Results."],
        "RIGHT",
        "RIGHT",
        0,
        0
    )

    local clearBtn = Theme:CreateButton(topStrip, 24, 22, "", "default")
    Theme:ConfigureIconButton(clearBtn, 24, 22, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
        size = 17,
        color = { 1.0, 0.45, 0.45 },
        title = L["Clear Dungeon Log"],
        desc = L["Clear"],
    })
    clearBtn:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
    clearBtn:SetScript("OnClick", function()
        local cnt = ns.Group and ns.Group.GetDungeonHistoryCount and ns.Group:GetDungeonHistoryCount() or 0
        if cnt <= 0 then return end
        local function DoClear()
            if ns.Group and ns.Group.ClearDungeonHistory then
                ns.Group:ClearDungeonHistory()
            end
            if panel and panel.Refresh then panel:Refresh(true) end
        end
        if ns.UI and ns.UI.OpenConfirmModal then
            ns.UI:OpenConfirmModal({
                title = L["Clear Dungeon Log"],
                message = (cnt == 1)
                    and L["Are you sure you want to delete this 1 recorded dungeon or raid run?"]
                    or L["Are you sure you want to delete all %d recorded dungeon and raid runs?"]:format(cnt),
                confirmText = L["Clear"],
                confirmVariant = "danger",
                onConfirm = DoClear,
            })
        else
            DoClear()
        end
    end)

    local filterBtn = Theme:CreateButton(topStrip, 24, 22, "", "default")
    Theme:ConfigureIconButton(filterBtn, 24, 22, "Interface\\Icons\\INV_Misc_Map_01", {
        size = 14,
        toggle = true,
        active = (rv._filter ~= "ALL"),
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local fLabels = {
                ALL = L["All"],
                DUNGEON = L["Dungeons"],
                RAID = L["Raids"],
                CHAR = L["This Character"],
            }
            return L["Filters"] .. ": " .. (fLabels[rv._filter] or L["All"])
        end,
    })
    filterBtn:SetPoint("RIGHT", clearBtn, "LEFT", -6, 0)
    filterBtn:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
        local opts = {
            { id = "ALL", label = L["All"] },
            { id = "DUNGEON", label = L["Dungeons"] },
            { id = "RAID", label = L["Raids"] },
            { id = "CHAR", label = L["This Character"] },
        }
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            for _, opt in ipairs(opts) do
                local fid = opt.id
                root:CreateRadio(opt.label, function()
                    return rv._filter == fid
                end, function()
                    rv._filter = fid
                    rv:Refresh(true)
                end)
            end
        end)
    end)

    local searchBox = Theme:CreateEditBox(topStrip, {
        height = 22,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search by dungeon, player or boss..."],
    })
    local lootRollsBtn = Theme:CreateButton(topStrip, 24, 22, "", "default")
    Theme:ConfigureIconButton(lootRollsBtn, 24, 22, "Interface\\Buttons\\UI-GroupLoot-Dice-Up", {
        size = 18,
        tooltipFn = function()
            return L["Loot Roll Results"], L["Open Loot Roll Results showing your latest dungeon, raid, or group summary (with an option inside for full history)."]
        end,
    })
    lootRollsBtn:SetPoint("RIGHT", filterBtn, "LEFT", -6, 0)
    lootRollsBtn:SetScript("OnClick", function()
        if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
            ns.LootRollUI:OpenResultsWindow()
        end
    end)

    searchBox:SetPoint("LEFT", topStrip, "LEFT", 0, 0)
    searchBox:SetPoint("RIGHT", lootRollsBtn, "LEFT", -6, 0)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:HookScript("OnTextChanged", function()
        if panel._view ~= "runs" then return end
        rv._searchTok = (rv._searchTok or 0) + 1
        local tok = rv._searchTok
        if C_Timer and C_Timer.After then
            C_Timer.After(0.12, function()
                if panel:IsShown() and panel._view == "runs" and rv._searchTok == tok then
                    rv:Refresh(true)
                end
            end)
        else
            rv:Refresh(true)
        end
    end)

    local statusBar = CreateFrame("Frame", nil, rv, "BackdropTemplate")
    statusBar:SetPoint("TOPLEFT", topStrip, "BOTTOMLEFT", 0, -4)
    statusBar:SetPoint("TOPRIGHT", topStrip, "BOTTOMRIGHT", 0, -4)
    statusBar:SetHeight(24)

    local statusLbl = statusBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusLbl:SetPoint("LEFT", 8, 0)
    statusLbl:SetJustifyH("LEFT")
    statusLbl:SetWordWrap(false)

    local toggleRecBtn = Theme:CreateButton(statusBar, 118, 20, L["Recording: ON"], "primary")
    Theme:AutoFitButton(toggleRecBtn, 92, 16, 154)
    toggleRecBtn:SetPoint("RIGHT", -6, 0)
    toggleRecBtn:SetScript("OnClick", function()
        if ns.db and ns.db.settings then
            local cur = ns.db.settings.dungeonRunLogEnabled ~= false
            ns.db.settings.dungeonRunLogEnabled = not cur
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            rv:Refresh(false)
        end
    end)
    toggleRecBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local recOn = ns.Group and ns.Group.IsDungeonRunLogEnabled and ns.Group:IsDungeonRunLogEnabled()
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:AddLine(recOn and L["Recording: ON"] or L["Recording: OFF"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Passively records started dungeon and raid groups, teammate names, roles, bosses defeated, and total run time from the first enemy pulled until the run ends."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    toggleRecBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    statusLbl:SetPoint("RIGHT", toggleRecBtn, "LEFT", -8, 0)

    local runsScroll = Theme:CreateScrollList(rv, 56, function(rowParent, _, rowHeight)
        local row = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
        row:SetHeight(rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.94, 0.78, 0.06)

        row.statusBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
        row.statusBar:SetWidth(3)
        row.statusBar:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -4)
        row.statusBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 4)
        row.statusBar:SetColorTexture(0.35, 0.72, 1.0, 0.90)

        row.durText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.durText:SetPoint("TOPRIGHT", -10, -7)
        row.durText:SetJustifyH("RIGHT")
        row.durText:SetWordWrap(false)

        row.whenText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.whenText:SetPoint("BOTTOMRIGHT", -10, 7)
        row.whenText:SetJustifyH("RIGHT")
        row.whenText:SetWordWrap(false)

        row.titleText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.titleText:SetPoint("TOPLEFT", 12, -7)
        row.titleText:SetPoint("RIGHT", row.durText, "LEFT", -8, 0)
        row.titleText:SetJustifyH("LEFT")
        row.titleText:SetWordWrap(false)

        row.membersText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.membersText:SetPoint("BOTTOMLEFT", 12, 7)
        row.membersText:SetPoint("RIGHT", row.whenText, "LEFT", -8, 0)
        row.membersText:SetJustifyH("LEFT")
        row.membersText:SetWordWrap(false)

        row:SetScript("OnClick", function(selfRow)
            if selfRow._rec then
                OpenDungeonRunContextMenu(selfRow, panel, selfRow._rec)
            end
        end)

        row:SetScript("OnEnter", function(selfRow)
            local rec = selfRow._rec
            if not (rec and GameTooltip) then return end
            GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
            local kindLbl = (rec.t == "raid") and L["Raid"] or L["Dungeon"]
            local durTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(rec.dur or 0) or ""
            GameTooltip:AddLine(string.format("[%s] %s", kindLbl, rec.z or L["Instance"]), 1.0, 0.85, 0.30)
            GameTooltip:AddDoubleLine(L["Duration (1st pull to end)"], durTxt, 0.78, 0.84, 0.92, 0.40, 0.95, 0.55)
            if rec.st then
                local startStr = date("%d/%m %H:%M", rec.st)
                local endStr = rec.en and date("%H:%M", rec.en) or ""
                GameTooltip:AddDoubleLine(L["Started / Ended"], startStr .. (endStr ~= "" and (" - " .. endStr) or ""), 0.78, 0.84, 0.92, 0.92, 0.94, 0.96)
            end
            if ns.Group and ns.Group.GetRunEndReasonLabel then
                GameTooltip:AddDoubleLine(L["Ended By"], ns.Group:GetRunEndReasonLabel(rec.er), 0.78, 0.84, 0.92, 0.85, 0.88, 0.94)
            end
            local myHex = Compat.ClassHex(rec.cl)
            local myLv = (rec.clv and rec.clv > 0) and (" Lv." .. tostring(rec.clv)) or ""
            GameTooltip:AddDoubleLine(L["Character"], myHex .. (rec.ch or "?") .. "|r" .. myLv, 0.78, 0.84, 0.92, 1, 1, 1)
            if (rec.bk or 0) > 0 or rec.done ~= nil or (rec.bt and rec.bt > 0) then
                local bStr = (rec.bt and rec.bt > 0) and (tostring(rec.bk or 0) .. "/" .. tostring(rec.bt)) or tostring(rec.bk or 0)
                local cState
                if rec.fb then
                    cState = "|cff3fb950" .. L["Final Boss Killed"] .. "|r"
                elseif rec.ab or rec.done then
                    cState = "|cff3fb950" .. L["Completed"] .. "|r"
                else
                    cState = "|cffff9b42" .. L["Incomplete"] .. "|r"
                end
                GameTooltip:AddDoubleLine(L["Bosses Defeated"], bStr .. " · " .. cState, 0.78, 0.84, 0.92, 1.0, 0.82, 0.25)
                if type(rec.bs) == "table" and #rec.bs > 0 then
                    GameTooltip:AddLine("  " .. table.concat(rec.bs, ", "), 0.86, 0.88, 0.92, true)
                end
            end
            AppendDungeonRunTooltipMetrics(rec)
            local members = rec.m or {}
            if #members > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(string.format("%s (%d):", L["Teammates"], #members), 0.45, 0.82, 1.0)
                local limit = math.min(#members, 20)
                for i = 1, limit do
                    local mm = members[i]
                    if mm and mm.n then
                        local hex = Compat.ClassHex(mm.c)
                        local rBadge = ROLE_BADGES[mm.r or "NONE"] or ""
                        local lvTxt = (mm.l and mm.l > 0) and (" Lv." .. tostring(mm.l)) or ""
                        local extra = ""
                        if mm.j then extra = extra .. " |cff58a6ff[" .. L["Joined mid-run"] .. "]|r" end
                        if mm.lv then extra = extra .. " |cffff9b42[" .. L["Left early"] .. "]|r" end
                        local rightTxt = (mm.g and mm.g ~= "") and ("<" .. mm.g .. ">") or ""
                        GameTooltip:AddDoubleLine(rBadge .. " " .. hex .. mm.n .. "|r" .. lvTxt .. extra, rightTxt, 1, 1, 1, 0.68, 0.76, 0.86)
                    end
                end
                if #members > limit then
                    GameTooltip:AddLine(L["...and %d more"]:format(#members - limit), 0.65, 0.72, 0.80)
                end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Click for teammate actions, quick Avoid, copy summary, or delete"], 0.60, 0.70, 0.82, true)
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)

        return row
    end, function(row, rec, _, pal)
        row._rec = rec
        local isRaid = (rec.t == "raid")
        if row.statusBar then
            if isRaid then
                row.statusBar:SetColorTexture(1.0, 0.56, 0.16, 0.92)
            else
                row.statusBar:SetColorTexture(0.32, 0.72, 1.0, 0.92)
            end
        end
        local typeBadge = isRaid and ("|cffff9433[" .. L["Raid"] .. "]|r ") or ("|cff58a6ff[" .. L["Dungeon"] .. "]|r ")
        local bossTag = ""
        if (rec.bk or 0) > 0 or (rec.bt and rec.bt > 0) then
            local bCnt = rec.bk or 0
            local bkTxt = (rec.bt and rec.bt > 0)
                and (tostring(bCnt) .. "/" .. tostring(rec.bt) .. " " .. ((rec.bt == 1) and L["boss"] or L["bosses"]))
                or ((bCnt == 1) and L["1 boss"] or L["%d bosses"]:format(bCnt))
            bossTag = "  |cffffd24d(" .. bkTxt .. ")|r"
        end
        local leaverNames = {}
        for _, mm in ipairs(rec.m or {}) do
            if mm and mm.lv and mm.n and not (Compat and Compat.IsPlaceholderUnitName and Compat.IsPlaceholderUnitName(mm.n)) then
                leaverNames[#leaverNames + 1] = mm.n
            end
        end
        local statusBadge = ""
        if rec.done or rec.fb or rec.ab then
            statusBadge = "  |cff3fb950[" .. L["Completed"] .. "]|r"
        elseif #leaverNames > 0 then
            local leaverListTxt = (#leaverNames <= 2) and table.concat(leaverNames, ", ") or (leaverNames[1] .. " +" .. tostring(#leaverNames - 1))
            statusBadge = "  |cffff9b42[" .. L["Left early: %s"]:format(leaverListTxt) .. "]|r"
        elseif rec.done == false then
            statusBadge = "  |cff9da7b5[" .. L["Incomplete"] .. "]|r"
        end
        local dmBadge = ""
        if rec.dm and (rec.dm.dmg or 0) > 0 then
            dmBadge = string.format("  |cffffb84d[%s · %s/s]|r", FormatStatCompact(rec.dm.dmg), FormatStatCompact(rec.dm.dps or 0))
        elseif rec.dm and (rec.dm.heal or 0) > 0 then
            dmBadge = string.format("  |cff57d98c[+%s]|r", FormatStatCompact(rec.dm.heal))
        end
        local charHex = Compat.ClassHex(rec.cl)
        local charTag = (rec.ch and rec.ch ~= "") and ("  |cff8b949e·|r " .. charHex .. rec.ch .. "|r") or ""
        row.titleText:SetText(typeBadge .. (rec.z or L["Instance"]) .. bossTag .. statusBadge .. dmBadge .. charTag)

        local durTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(rec.dur or 0) or ""
        row.durText:SetText("|cffffd24d" .. durTxt .. "|r")

        local whenStr = rec.st and ((Compat.FormatRelativeTime and Compat.FormatRelativeTime(rec.st, L)) or date("%d/%m %H:%M", rec.st)) or ""
        row.whenText:SetText(whenStr)
        row.whenText:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])

        local rwTail = ""
        if (rec.xp or 0) > 0 then
            rwTail = rwTail .. "  |cffc084fc" .. L["+%s XP"]:format(FormatStatCompact(rec.xp)) .. "|r"
        end
        if (rec.gold or 0) > 0 then
            rwTail = rwTail .. "  |cffffd24d+" .. FormatGoldCompact(rec.gold) .. "|r"
        end

        local members = rec.m or {}
        if #members > 0 then
            local parts = {}
            local capShow = isRaid and 5 or 7
            local lim = math.min(#members, capShow)
            for i = 1, lim do
                local mm = members[i]
                if mm and mm.n and not (Compat and Compat.IsPlaceholderUnitName and Compat.IsPlaceholderUnitName(mm.n)) then
                    local hex = Compat.ClassHex(mm.c)
                    local rShort = (mm.r == "TANK" and "|cff58a6ffT|r ")
                        or (mm.r == "HEALER" and "|cff3fb950H|r ")
                        or (mm.r == "DAMAGER" and "|cffff6b6bD|r ")
                        or ""
                    local mStat = ""
                    if (mm.dmg or 0) > 0 then
                        mStat = " |cff9da7b5(" .. FormatStatCompact(mm.dmg) .. ")|r"
                    elseif (mm.heal or 0) > 0 then
                        mStat = " |cff57d98c(+" .. FormatStatCompact(mm.heal) .. ")|r"
                    end
                    local lvTag = (mm.lv and not (rec.done or rec.fb or rec.ab)) and " |cffff9b42[" .. L["Left early"] .. "]|r" or ""
                    parts[#parts + 1] = rShort .. hex .. mm.n .. "|r" .. mStat .. lvTag
                end
            end
            local tail = (#members > lim) and ("  |cff9da7b5+" .. tostring(#members - lim) .. "|r") or ""
            row.membersText:SetTextColor(pal.text[1], pal.text[2], pal.text[3])
            row.membersText:SetText(table.concat(parts, " · ") .. tail .. rwTail)
        else
            row.membersText:SetText(L["Solo / no teammates recorded"] .. rwTail)
            row.membersText:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end
    end)

    runsScroll.container:SetPoint("TOPLEFT", 6, -62)
    runsScroll.container:SetPoint("BOTTOMRIGHT", -6, 6)

    function rv:RefreshTheme(skipRender)
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(statusBar, "surface", p)
        Theme:StyleButton(filterBtn, "default")
        Theme:StyleButton(lootRollsBtn, "default")
        Theme:StyleButton(clearBtn, "default")
        local recOn = ns.Group and ns.Group.IsDungeonRunLogEnabled and ns.Group:IsDungeonRunLogEnabled()
        Theme:SetButtonText(toggleRecBtn, recOn and ("|cff3fb950●|r " .. L["Recording: ON"]) or ("|cffff6b6b●|r " .. L["Recording: OFF"]))
        Theme:AutoFitButton(toggleRecBtn, 92, 16, 154)
        Theme:StyleButton(toggleRecBtn, recOn and "primary" or "default")
        if helpBtn and helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
        if runsScroll then
            runsScroll:RefreshTheme()
            if not skipRender then runsScroll:Render() end
        end
    end

    function rv:Refresh(resetScroll)
        local p = Theme:GetPalette()
        local recOn = ns.Group and ns.Group.IsDungeonRunLogEnabled and ns.Group:IsDungeonRunLogEnabled()
        Theme:SetButtonText(toggleRecBtn, recOn and ("|cff3fb950●|r " .. L["Recording: ON"]) or ("|cffff6b6b●|r " .. L["Recording: OFF"]))
        Theme:AutoFitButton(toggleRecBtn, 92, 16, 154)
        Theme:StyleButton(toggleRecBtn, recOn and "primary" or "default")
        Theme:SetIconToggle(filterBtn, rv._filter ~= "ALL", { 0.96, 0.76, 0.22 })

        local active = ns.Group and ns.Group.GetActiveDungeonRunSummary and ns.Group:GetActiveDungeonRunSummary()
        if active and active.started then
            local elTxt = (ns.Group and ns.Group.FormatRunDuration) and ns.Group:FormatRunDuration(active.elapsed or 0) or ""
            local liveExtra = ""
            if (active.pulls or 0) > 0 then
                liveExtra = liveExtra .. " · " .. ((active.pulls == 1) and L["1 pull"] or L["%d pulls"]:format(active.pulls))
            end
            if (active.dmg or 0) > 0 then
                liveExtra = liveExtra .. " · " .. FormatStatCompact(active.dmg) .. " " .. L["Dmg"]
            end
            statusLbl:SetText(string.format("|cff3fb950●|r %s: %s · %s (%d)%s", L["In Progress"], active.zone or "?", elTxt, active.memberCount or 1, liveExtra))
        elseif active then
            statusLbl:SetText(string.format("|cffffd24d●|r %s: %s (%s)", L["Armed"], active.zone or "?", L["waiting for 1st pull"]))
        elseif not recOn then
            statusLbl:SetText("|cffff6b6b" .. L["Recording is paused. Click 'Recording: OFF' to re-enable."] .. "|r")
        else
            local totalCount = ns.Group and ns.Group.GetDungeonHistoryCount and ns.Group:GetDungeonHistoryCount() or 0
            statusLbl:SetText(L["Recorded runs: %d / 120 (event-driven, zero lag)"]:format(totalCount))
        end
        statusLbl:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])

        local q = searchBox:GetText() or ""
        local rows = (ns.Group and ns.Group.GetDungeonHistory) and ns.Group:GetDungeonHistory(q, rv._filter) or {}
        clearBtn:SetEnabled((ns.Group and ns.Group.GetDungeonHistoryCount and ns.Group:GetDungeonHistoryCount() or 0) > 0)
        local emptyText = (q ~= "" or rv._filter ~= "ALL")
            and L["No matching dungeon or raid runs found."]
            or L["No started dungeons or raids recorded yet. Runs are logged automatically from the 1st enemy pulled."]
        runsScroll:SetData(rows, emptyText, resetScroll)
    end

    rv.runsScroll = runsScroll
    return rv
end

local function CreateGroupLfgSubView(panel, listCard)
    local bv = CreateFrame("Frame", nil, listCard)
    bv:SetAllPoints(listCard)
    bv:Hide()
    panel.browseView = bv

    local ROW_H = 74
    local lfgTab = ns.LFGFrameTab

    local function TriggerBrowseChange(triggerOfficial, resetScroll)
        if not ns.LFGFrameTab then return end
        local tab = ns.LFGFrameTab
        tab._hasSearchedThisSession = true
        if tab.ResetStableBrowseOrder then tab:ResetStableBrowseOrder() end
        if tab.SaveBrowseFilters then tab:SaveBrowseFilters() end
        if triggerOfficial and tab.TriggerOfficialBrowseSearch then
            tab:TriggerOfficialBrowseSearch(true)
        end
        if tab.active and tab.RefreshData then tab:RefreshData(false) end
        bv._skipNextQueuedSyncAt = GetTime and GetTime() or 0
        bv:Refresh(resetScroll == true, false)
        ns:Emit("LFG_BROWSE_STATE_CHANGED")
    end

    -- Row 1: Category, Activities ★, Search, Filters, Refresh, [?]
    local catBtn = Theme:CreateButton(bv, 92, 22, L["All Categories"], "default")
    Theme:AutoFitButton(catBtn, 92, 14, 176)
    catBtn:SetPoint("TOPLEFT", bv, "TOPLEFT", 8, -6)
    catBtn:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu and ns.LFGFrameTab and ns.LFGFrameTab.PopulateCategoryMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                ns.LFGFrameTab:PopulateCategoryMenu(root, function()
                    bv:Refresh(true)
                end)
            end)
        end
    end)

    local actBtn = Theme:CreateButton(bv, 126, 22, L["All"], "default")
    actBtn:SetPoint("LEFT", catBtn, "RIGHT", 4, 0)
    actBtn:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu and ns.LFGFrameTab and ns.LFGFrameTab.PopulateActivityMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                ns.LFGFrameTab:PopulateActivityMenu(root, function()
                    bv:Refresh(true)
                end)
            end)
        end
    end)

    local helpLfgBtn = AddHelp(
        bv,
        bv,
        L["Help: Find Groups (LFG)"],
        L["Browse groups ([LFM]) and individual players looking for a group ([Looking]) in separate collapsible sections, clearly badging Official Blizzard listings separately from [Guild], [Ally], and [Addon] listings."],
        L["Pick Category & Activities (starred favorites stay pinned above level filters), cycle Tri-State Roles (Any / + Needs / = Has), open Filters for Official Blizzard vs Guild/Addon controls and Favorites, toggle Bulletin Dungeon view, or click any row's right button to Ask to Join or Invite."],
        "TOPRIGHT",
        "TOPRIGHT",
        -8,
        -7,
        {
            target = bv,
            steps = {
                {
                    title = L["Category, Favorites & Search"],
                    tag = "1/3 · " .. L["Search"],
                    text = L["Select Category and Activities to filter specific dungeons/raids. Starred favorites remain visible above level limits."],
                    target = actBtn,
                },
                {
                    title = L["Tri-State Roles & Presets"],
                    tag = "2/3 · " .. L["Filters"],
                    text = L["Click Tank/Heal/DPS buttons to cycle Any -> + Needs -> = Has, use the 1-click Need My Role / Missing Party Roles pill, or open More Filters for Exclude Classes, Languages, Playstyle, and saved Presets."],
                    target = function() return bv.roleRow or bv end,
                },
                {
                    title = L["1-Click Ask to Join & Whisper Templates"],
                    tag = "3/3 · " .. L["Actions"],
                    text = L["Click the right button on any group to Ask to Join using your {spec}/{activity_en} template (green check tracks contacted groups), or invite [Looking] players directly."],
                    target = function() return bv.lfgScroll and bv.lfgScroll.container or bv end,
                },
            },
        }
    )

    local refreshBtn = Theme:CreateButton(bv, 24, 22, "", "default")
    Theme:ConfigureIconButton(refreshBtn, 24, 22, "Interface\\Buttons\\UI-RefreshButton", {
        size = 16,
        title = L["Refresh"],
        desc = L["Search Blizzard Official LFG, Guild, Allies, and Global Chat for active listings."],
    })
    refreshBtn:SetPoint("RIGHT", helpLfgBtn, "LEFT", -4, 0)
    refreshBtn:SetScript("OnClick", function()
        if ns.Social and ns.Social.RequestRosters then
            ns.Social:RequestRosters(false)
        end
        if ns.Clan and ns.Clan.RequestExternalLFGCatchup then
            ns.Clan:RequestExternalLFGCatchup()
        end
        TriggerBrowseChange(true, false)
    end)

    local drawerBtn = Theme:CreateButton(bv, 96, 22, L["More Filters »"], "default")
    drawerBtn:SetPoint("RIGHT", refreshBtn, "LEFT", -4, 0)
    Theme:AutoFitButton(drawerBtn, 84, 12, 126)
    drawerBtn:SetScript("OnClick", function()
        if ns.LFG and ns.LFG.ToggleSideDrawer then
            ns.LFG:ToggleSideDrawer(ns.LFGFrameTab)
            bv:Refresh(false)
        end
    end)

    local filterBtn = Theme:CreateButton(bv, 84, 22, L["Filters"], "default")
    filterBtn:SetPoint("RIGHT", drawerBtn, "LEFT", -4, 0)
    filterBtn:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu and ns.LFGFrameTab and ns.LFGFrameTab.PopulateBrowseFilterMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                ns.LFGFrameTab:PopulateBrowseFilterMenu(root, function()
                    bv:Refresh(true)
                end)
            end)
        end
    end)

    local searchBox = Theme:CreateEditBox(bv, {
        height = 22,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search dungeon, raid, or player..."],
    })
    searchBox:SetPoint("LEFT", actBtn, "RIGHT", 4, 0)
    searchBox:SetPoint("RIGHT", filterBtn, "LEFT", -4, 0)
    searchBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
    searchBox:HookScript("OnTextChanged", function(selfBox)
        if panel._view ~= "browse" or not ns.LFGFrameTab then return end
        local txt = selfBox:GetText() or ""
        if (ns.LFGFrameTab.query or "") == txt then return end
        ns.LFGFrameTab.query = txt
        if txt ~= "" then
            ns.LFGFrameTab._hasSearchedThisSession = true
        end
        bv._searchToken = (bv._searchToken or 0) + 1
        local tok = bv._searchToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.12, function()
                if bv._searchToken == tok and panel._view == "browse" and panel:IsShown() then
                    if ns.LFGFrameTab.ResetStableBrowseOrder then ns.LFGFrameTab:ResetStableBrowseOrder() end
                    if ns.LFGFrameTab.active and ns.LFGFrameTab.RefreshData then ns.LFGFrameTab:RefreshData(false, true) end
                    bv._skipNextQueuedSyncAt = GetTime and GetTime() or 0
                    bv:Refresh(true)
                    ns:Emit("LFG_BROWSE_STATE_CHANGED")
                end
            end)
        else
            if ns.LFGFrameTab.ResetStableBrowseOrder then ns.LFGFrameTab:ResetStableBrowseOrder() end
            if ns.LFGFrameTab.active and ns.LFGFrameTab.RefreshData then ns.LFGFrameTab:RefreshData(false, true) end
            bv._skipNextQueuedSyncAt = GetTime and GetTime() or 0
            bv:Refresh(true)
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
        end
    end)

    -- Row 2: All/Groups/Looking cycle, 3 Tri-State Role Buttons, Bulletin toggle, Role Check, List Group
    local roleRow = CreateFrame("Frame", nil, bv)
    roleRow:SetPoint("TOPLEFT", bv, "TOPLEFT", 8, -32)
    roleRow:SetPoint("TOPRIGHT", bv, "TOPRIGHT", -8, -32)
    roleRow:SetHeight(24)
    bv.roleRow = roleRow

    local typeBtn = Theme:CreateButton(roleRow, 74, 22, L["All"], "default")
    typeBtn:SetPoint("LEFT", roleRow, "LEFT", 0, 0)
    typeBtn:SetScript("OnClick", function()
        if not (ns.LFG and ns.LFG.GetListingType and ns.LFG.SetListingType) then return end
        local cur = ns.LFG:GetListingType()
        local nxt = (cur == "ALL" and "GROUPS") or (cur == "GROUPS" and "SOLO") or "ALL"
        ns.LFG:SetListingType(nxt)
    end)
    typeBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Listing Type Filter"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Click to cycle between All listings, Groups (LFM), and Players Looking (LFG)."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    typeBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    local roleBtns = {}
    local roleDefs = {
        { id = "TANK",   label = L["Tank"], ico = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:2:17:24:39|t " },
        { id = "HEALER", label = L["Heal"], ico = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:22:37:3:18|t " },
        { id = "DPS",    label = L["DPS"],  ico = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:22:37:24:39|t " },
    }
    local prevRoleBtn = typeBtn
    for _, rDef in ipairs(roleDefs) do
        local rb = Theme:CreateButton(roleRow, 86, 22, rDef.ico .. rDef.label, "default")
        rb._roleId = rDef.id
        rb._baseLabel = rDef.label
        rb._roleIco = rDef.ico
        rb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        rb:SetPoint("LEFT", prevRoleBtn, "RIGHT", 4, 0)
        rb:SetScript("OnClick", function(_, mouseBtn)
            if not ns.LFG then return end
            if mouseBtn == "RightButton" then
                ns.LFG:SetRoleState(rDef.id, 0)
            else
                ns.LFG:CycleRoleState(rDef.id)
            end
        end)
        rb:HookScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:AddLine(L["Tri-State Role Filter"] .. ": " .. rDef.label, 1.0, 0.82, 0.0)
            GameTooltip:AddLine(L["Left-click cycles: Any -> + Needs (looking for this role) -> = Has (role already filled). Right-click resets to Any."], 0.88, 0.90, 0.94, true)
            GameTooltip:Show()
        end)
        rb:HookScript("OnLeave", function() GameTooltip:Hide() end)
        roleBtns[#roleBtns + 1] = rb
        prevRoleBtn = rb
    end

    local smartFitBtn = Theme:CreateButton(roleRow, 94, 22, L["Need My Role"], "default")
    Theme:AutoFitButton(smartFitBtn, 94, 14, 184)
    smartFitBtn:SetPoint("LEFT", prevRoleBtn, "RIGHT", 6, 0)
    smartFitBtn:SetScript("OnClick", function(selfBtn)
        if ns.LFG and ns.LFG.ApplySmartOneClickPreset then
            ns.LFG:ApplySmartOneClickPreset(selfBtn._scSmartPresetMode or "MY_FIT")
            bv:Refresh(true)
        end
    end)
    smartFitBtn:HookScript("OnEnter", function(selfBtn)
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
    smartFitBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    local listGroupBtn = Theme:CreateButton(roleRow, 84, 22, L["List Group"], "primary")
    Theme:AutoFitButton(listGroupBtn, 74, 12, 118)
    listGroupBtn:SetPoint("RIGHT", roleRow, "RIGHT", 0, 0)
    listGroupBtn:SetScript("OnClick", function()
        if ns.LFGFrameTab then
            if ns.LFGFrameTab.HasSelfActiveListing and not ns.LFGFrameTab:HasSelfActiveListing() then
                ns.LFGFrameTab.viewMode = "categories"
            end
            if ns.Compat and ns.Compat.IsWindowIntegrationEnabled and not ns.Compat.IsWindowIntegrationEnabled("I") then
                local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
                if inCombat then
                    ns:Print("%s", L["Unavailable during combat."])
                elseif ns.LFGFrameTab.ShowSubPanel and ns.LFGFrameTab.EnsureStandaloneLfgHost then
                    local host = ns.LFGFrameTab:EnsureStandaloneLfgHost()
                    ns.LFGFrameTab:ShowSubPanel(host)
                end
                return
            end
            if ns.LFGFrameTab.OpenOfficialModule then
                ns.LFGFrameTab:OpenOfficialModule("lfg")
            end
        end
    end)

    local bulletinBtn = Theme:CreateButton(roleRow, 24, 22, "", "default")
    Theme:ConfigureIconButton(bulletinBtn, 24, 22, "Interface\\Icons\\INV_Misc_Note_01", {
        size = 17,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        toggle = true,
        active = true,
        activeColor = { 0.35, 0.90, 0.55 },
        title = L["Group by Dungeon (Bulletin Board)"],
        desc = L["Groups listings into collapsible dungeon headers or shows a flat sorted list."],
    })
    bulletinBtn:SetPoint("RIGHT", listGroupBtn, "LEFT", -4, 0)
    bulletinBtn:SetScript("OnClick", function()
        if ns.db and ns.db.settings then
            ns.db.settings.lfgBulletinMode = not (ns.db.settings.lfgBulletinMode ~= false)
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            TriggerBrowseChange(false, false)
        end
    end)

    local roleCheckBtn = Theme:CreateButton(roleRow, 82, 22, L["Role Check"], "default")
    Theme:AutoFitButton(roleCheckBtn, 72, 12, 136)
    roleCheckBtn:SetPoint("RIGHT", bulletinBtn, "LEFT", -4, 0)
    roleCheckBtn:SetScript("OnClick", function()
        if ns.LFG and ns.LFG.TriggerRoleCheck then
            ns.LFG:TriggerRoleCheck()
        end
    end)
    roleCheckBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Initiate Role Check"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Triggers Blizzard's native group role poll for all party or raid members."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    roleCheckBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- Row 3: Dynamic Active Filter Chips Bar (collapsed when 0 advanced filters active)
    local chipBar = CreateFrame("Frame", nil, bv)
    chipBar:SetPoint("TOPLEFT", bv, "TOPLEFT", 8, -58)
    chipBar:SetPoint("TOPRIGHT", bv, "TOPRIGHT", -8, -58)
    chipBar:SetHeight(20)
    chipBar:Hide()

    local chipPool = {}
    for ci = 1, 10 do
        local ch = Theme:CreateButton(chipBar, 72, 18, "", "default")
        ch:SetScript("OnClick", function(selfBtn)
            if selfBtn._onClear then selfBtn._onClear() end
        end)
        ch:Hide()
        chipPool[ci] = ch
    end
    local clearChipsBtn = Theme:CreateButton(chipBar, 54, 18, L["Clear"], "danger")
    Theme:AutoFitButton(clearChipsBtn, 54, 12, 92)
    clearChipsBtn:Hide()
    clearChipsBtn:SetScript("OnClick", function()
        if ns.LFGFrameTab and ns.LFGFrameTab.ResetAllBrowseFiltersAndSearch then
            ns.LFGFrameTab:ResetAllBrowseFiltersAndSearch()
        elseif ns.LFG and ns.LFG.ResetAdvancedFilters then
            ns.LFG:ResetAdvancedFilters()
        end
    end)

    local lfgScroll = Theme:CreateScrollList(bv, ROW_H, function(rowParent)
        if ns.LFGFrameTab and ns.LFGFrameTab.CreateSharedLfgRow then
            return ns.LFGFrameTab.CreateSharedLfgRow(rowParent)
        end
        return CreateFrame("Button", nil, rowParent, "BackdropTemplate")
    end, function(row, item, idx, pal)
        if ns.LFGFrameTab and ns.LFGFrameTab.UpdateSharedLfgRow then
            ns.LFGFrameTab.UpdateSharedLfgRow(row, item, idx, pal)
        end
    end)
    lfgScroll.container:SetPoint("TOPLEFT", 6, -60)
    lfgScroll.container:SetPoint("BOTTOMRIGHT", -6, 6)
    if lfgScroll.emptyLabel then
        lfgScroll.emptyLabel:ClearAllPoints()
        lfgScroll.emptyLabel:SetPoint("TOPLEFT", lfgScroll.viewport, "TOPLEFT", 14, -18)
        lfgScroll.emptyLabel:SetPoint("TOPRIGHT", lfgScroll.viewport, "TOPRIGHT", -14, -18)
        lfgScroll.emptyLabel:SetJustifyH("LEFT")
        local emptyClearBtn = Theme:CreateButton(lfgScroll.viewport, 168, 22, L["Reset Filters & Show All"], "primary")
        Theme:AutoFitButton(emptyClearBtn, 150, 18, 230)
        emptyClearBtn:SetPoint("TOPLEFT", lfgScroll.emptyLabel, "BOTTOMLEFT", 0, -10)
        emptyClearBtn:SetScript("OnClick", function()
            if ns.LFGFrameTab and ns.LFGFrameTab.ResetAllBrowseFiltersAndSearch then
                ns.LFGFrameTab:ResetAllBrowseFiltersAndSearch()
            elseif ns.LFG and ns.LFG.ResetAdvancedFilters then
                ns.LFG:ResetAdvancedFilters()
            end
        end)
        emptyClearBtn:Hide()
        bv._emptyResetBtn = emptyClearBtn
    end
    bv.lfgScroll = lfgScroll

    function bv:IsHoverFrozen()
        if lfgScroll and lfgScroll.container and lfgScroll.container.IsMouseOver and lfgScroll.container:IsMouseOver() then
            return true
        end
        if _G.Menu and _G.Menu.GetManager and ns.Safe and ns.Safe.MethodBool then
            local mgr = _G.Menu.GetManager()
            if mgr and ns.Safe.MethodBool(mgr, "IsAnyMenuOpen") == true then
                return true
            end
        end
        return false
    end

    local function ScheduleSocialBrowseFlush(delaySec)
        if not (bv._deferredBrowseRefresh and bv:IsShown() and panel._view == "browse") then
            return
        end
        if bv._flushPending then return end
        if C_Timer and C_Timer.After then
            bv._flushPending = true
            C_Timer.After(delaySec or 0.25, function()
                bv._flushPending = false
                if bv._deferredBrowseRefresh and bv:IsShown() and panel:IsShown() and panel._view == "browse" then
                    if not bv:IsHoverFrozen() then
                        bv._deferredBrowseRefresh = false
                        bv:Refresh(false, true)
                    elseif not (lfgScroll and lfgScroll.container and lfgScroll.container:IsMouseOver()) then
                        ScheduleSocialBrowseFlush(0.8)
                    end
                end
            end)
        elseif not bv:IsHoverFrozen() then
            bv._deferredBrowseRefresh = false
            bv:Refresh(false, true)
        end
    end
    bv.ScheduleDeferredFlush = ScheduleSocialBrowseFlush
    SocialPanels._scheduleBrowseFlushFn = ScheduleSocialBrowseFlush

    if lfgScroll.container and lfgScroll.container.HookScript then
        lfgScroll.container:HookScript("OnLeave", function()
            if bv._deferredBrowseRefresh then
                ScheduleSocialBrowseFlush(0.25)
            end
        end)
    end

    bv:HookScript("OnShow", function()
        SocialPanels._browseViewActive = true
        if ns.Clan and ns.Clan.MarkLfgUiActive then
            ns.Clan:MarkLfgUiActive()
        end
    end)

    bv:HookScript("OnHide", function()
        SocialPanels._browseViewActive = false
        bv._deferredBrowseRefresh = false
        if ns.LFG and ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown() then
            local subShown = ns.LFGFrameTab and ns.LFGFrameTab.subPanel and ns.LFGFrameTab.subPanel:IsShown()
            if not subShown and ns.LFG.HideSideDrawer then
                ns.LFG:HideSideDrawer(true)
            end
        end
        if not (ns.LFGFrameTab and ns.LFGFrameTab.active) then
            if ns.LFGFrameTab and ns.LFGFrameTab.TrimBrowseCaches then
                ns.LFGFrameTab:TrimBrowseCaches(true)
            end
            if ns.Clan and ns.Clan.TrimBrowseUiMemory then
                ns.Clan:TrimBrowseUiMemory()
            end
        end
    end)

    function bv:RefreshTheme(skipRender)
        local p = Theme:GetPalette()
        Theme:StyleButton(catBtn, "default")
        Theme:StyleButton(actBtn, "default")
        Theme:StyleButton(drawerBtn, (ns.LFG and ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown()) and "primary" or "default")
        Theme:StyleButton(filterBtn, "default")
        Theme:StyleButton(refreshBtn, "default")
        Theme:StyleButton(typeBtn, "default")
        Theme:StyleButton(listGroupBtn, "primary")
        Theme:StyleButton(bulletinBtn, "default")
        local sBull = ns.db and ns.db.settings
        local bullOn = (not sBull) or sBull.lfgBulletinMode ~= false
        Theme:SetIconToggle(bulletinBtn, bullOn == true, { 0.35, 0.90, 0.55 })
        Theme:StyleButton(roleCheckBtn, "default")
        Theme:StyleButton(clearChipsBtn, "danger")
        for _, rb in ipairs(roleBtns) do
            Theme:StyleButton(rb, "default")
        end
        for _, ch in ipairs(chipPool) do
            Theme:StyleButton(ch, "default")
        end
        if Theme.StyleEditBox then Theme:StyleEditBox(searchBox) end
        if helpLfgBtn and helpLfgBtn.RefreshTheme then helpLfgBtn:RefreshTheme() end
        if lfgScroll then
            lfgScroll:RefreshTheme()
            if not skipRender then lfgScroll:Render() end
        end
    end

    function bv:Refresh(resetScroll, isPassive)
        local tab = ns.LFGFrameTab
        if not tab then return end
        if tab.LoadSavedBrowseFilters and not tab._filtersLoadedFromDb then
            tab:LoadSavedBrowseFilters(false)
        end
        local nowMonoBv = (GetTime and GetTime()) or 0
        local bwNow = math.floor((bv:GetWidth() or (panel:GetWidth() or 680)) + 0.5)
        if bwNow <= 40 then bwNow = 680 end
        local chNow = ns.Group and ns.Group:GetChannelName()
        local canLeadNow = chNow and ((UnitIsGroupLeader and ns.Safe.Value(UnitIsGroupLeader("player"))) or (UnitIsGroupAssistant and ns.Safe.Value(UnitIsGroupAssistant("player"))))
        local inCombatNow = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local sCfgBv = ns.db and ns.db.settings
        local pendOffBv = (ns.Clan and (ns.Clan._officialSearchPendingUntil or 0) > nowMonoBv) and "1" or "0"
        local inGrpBv = (Compat and Compat.IsInGroup and Compat.IsInGroup()) and "1" or "0"
        local myLvlBv = (ns.Safe and ns.Safe.Number(UnitLevel and UnitLevel("player"))) or 60
        local bvSig = tostring(ns.Clan and ns.Clan._lfgListRev or 0) .. "|"
            .. tostring(ns.LFG and ns.LFG._filterStateRev or 0) .. "|"
            .. tostring(tab.categoryFilter or "") .. "|" .. tostring(tab.sourceFilter or "") .. "|"
            .. tostring(tab.roleFilter or "") .. "|" .. tostring(tab.query or "") .. "|"
            .. (tab.suitableLevelOnly and "1" or "0") .. "|" .. tostring(tab.selectedKey or "") .. "|"
            .. tostring(bwNow) .. "|" .. (canLeadNow and "1" or "0") .. "|" .. (inCombatNow and "1" or "0") .. "|"
            .. ((ns.LFG and ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown()) and "1" or "0") .. "|"
            .. pendOffBv .. "|" .. inGrpBv .. "|" .. tostring(myLvlBv) .. "|"
            .. ((sCfgBv and sCfgBv.lfgHideAvoidEnemy) and "1" or "0")
            .. ((sCfgBv and sCfgBv.lfgHideSavedLockouts) and "1" or "0")
            .. ((not sCfgBv or sCfgBv.lfgHideFullGroups ~= false) and "1" or "0")
            .. ((not sCfgBv or sCfgBv.lfgSplitGroupsAndPlayers ~= false) and "1" or "0")
            .. ((not sCfgBv or sCfgBv.lfgBulletinMode ~= false) and "1" or "0")
            .. ((not sCfgBv or sCfgBv.lfgShowClassIconsOnRows ~= false) and "1" or "0")
            .. ((not sCfgBv or sCfgBv.lfgShowPlayerRoles ~= false) and "1" or "0") .. "|"
            .. tostring(ns.Clan and ns.Clan._savedLockoutsCache or "") .. "|"
            .. tostring(ns.Clan and ns.Clan._activeGroupQuestsCache or "")
        if isPassive and (not resetScroll) and bv._lastBrowseDataSig == bvSig then
            if (nowMonoBv - (bv._lastBrowseRenderAt or 0)) >= 20.0 then
                bv._lastBrowseRenderAt = nowMonoBv
                if lfgScroll and lfgScroll.Render then
                    lfgScroll:Render()
                end
            end
            return
        end
        if tab.GetCategoryLabel then
            Theme:SetButtonText(catBtn, tab:GetCategoryLabel(tab.categoryFilter, true))
            Theme:AutoFitButton(catBtn, 92, 14, 152)
        end
        if tab.GetBrowseActivityDropdownLabel then
            Theme:SetButtonText(actBtn, tab:GetBrowseActivityDropdownLabel())
        end
        local advCount = (ns.LFG and ns.LFG.CountActiveAdvancedFilters) and ns.LFG:CountActiveAdvancedFilters() or 0
        local isDrawerOpen = (ns.LFG and ns.LFG.IsSideDrawerShown and ns.LFG:IsSideDrawerShown()) == true
        local hasQuickFlt = (tab.sourceFilter or "ALL") ~= "ALL" or (tab.suitableLevelOnly == true)
        Theme:SetButtonText(filterBtn, L["Filters"])
        Theme:StyleButton(filterBtn, hasQuickFlt and "primary" or "default")
        local drawerLabel = (advCount > 0)
            and (L["More Filters »"]:gsub("%s*»$", "") .. " (" .. tostring(advCount) .. ") »")
            or L["More Filters »"]
        Theme:SetButtonText(drawerBtn, drawerLabel)
        Theme:StyleButton(drawerBtn, (isDrawerOpen or advCount > 0) and "primary" or "default")

        if searchBox and searchBox.HasFocus and not searchBox:HasFocus() then
            local curQ = tab.query or ""
            if (searchBox:GetText() or "") ~= curQ then
                searchBox:SetText(curQ)
            end
        end

        local listType = (ns.LFG and ns.LFG.GetListingType) and ns.LFG:GetListingType() or "ALL"
        local typeTxt = (listType == "GROUPS" and L["Groups"]) or (listType == "SOLO" and L["Looking"]) or L["All"]
        Theme:SetButtonText(typeBtn, typeTxt)
        Theme:StyleButton(typeBtn, (listType ~= "ALL") and "primary" or "default")

        for _, rb in ipairs(roleBtns) do
            local st = (ns.LFG and ns.LFG.GetRoleState) and ns.LFG:GetRoleState(rb._roleId) or 0
            local txt = (rb._roleIco or "") .. rb._baseLabel
            if st == 1 then
                txt = (rb._roleIco or "") .. "|cff3fb950+|r " .. rb._baseLabel
            elseif st == 2 then
                txt = (rb._roleIco or "") .. "|cffffd24d=|r " .. rb._baseLabel
            end
            Theme:SetButtonText(rb, txt)
            Theme:StyleButton(rb, (st > 0) and "primary" or "default")
        end

        local sCfg = ns.db and ns.db.settings
        local bulOn = (not sCfg) or sCfg.lfgBulletinMode ~= false
        Theme:SetIconToggle(bulletinBtn, bulOn, { 0.35, 0.90, 0.55 })

        local bw = math.floor((bv:GetWidth() or (panel:GetWidth() or 680)) + 0.5)
        if bw <= 40 then bw = 680 end
        local narrowEmbed = (bw < 460)
        local tightRow1 = (bw < 660)
        if narrowEmbed then
            catBtn:SetWidth(64)
            actBtn:SetWidth(68)
            filterBtn:SetWidth(52)
            drawerBtn:SetWidth(64)
        else
            Theme:AutoFitButton(catBtn, tightRow1 and 64 or 72, tightRow1 and 10 or 14, tightRow1 and 104 or 140)
            Theme:AutoFitButton(actBtn, tightRow1 and 74 or 84, tightRow1 and 10 or 14, tightRow1 and 112 or 154)
            Theme:AutoFitButton(filterBtn, tightRow1 and 54 or 62, tightRow1 and 10 or 14, tightRow1 and 86 or 106)
            Theme:AutoFitButton(drawerBtn, tightRow1 and 72 or 84, tightRow1 and 10 or 12, tightRow1 and 108 or 140)

            local r1Fixed = (catBtn:GetWidth() or 72) + (actBtn:GetWidth() or 84) + (filterBtn:GetWidth() or 62) + (drawerBtn:GetWidth() or 84) + 24 + 16 + 38
            if (bw - r1Fixed) < 88 then
                catBtn:SetWidth(math.max(58, math.floor((catBtn:GetWidth() or 72) * 0.80)))
                actBtn:SetWidth(math.max(66, math.floor((actBtn:GetWidth() or 84) * 0.78)))
                drawerBtn:SetWidth(math.max(66, math.floor((drawerBtn:GetWidth() or 84) * 0.80)))
            end
        end

        local ch = ns.Group and ns.Group:GetChannelName()
        local canLead = ch and ((UnitIsGroupLeader and ns.Safe.Value(UnitIsGroupLeader("player"))) or (UnitIsGroupAssistant and ns.Safe.Value(UnitIsGroupAssistant("player"))))
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local tightRow2 = (bw < 620)
        if narrowEmbed then
            typeBtn:SetWidth(48)
            for _, rb in ipairs(roleBtns) do
                rb:SetWidth(50)
            end
            listGroupBtn:SetWidth(64)
        else
            Theme:AutoFitButton(typeBtn, tightRow2 and 48 or 58, tightRow2 and 8 or 12, tightRow2 and 86 or 106)
            for _, rb in ipairs(roleBtns) do
                Theme:AutoFitButton(rb, tightRow2 and 56 or 72, tightRow2 and 8 or 12, tightRow2 and 82 or 100)
            end
            Theme:AutoFitButton(listGroupBtn, tightRow2 and 66 or 74, tightRow2 and 10 or 12, tightRow2 and 96 or 116)
        end
        local leftRow2W = (typeBtn:GetWidth() or 58) + 12
        for _, rb in ipairs(roleBtns) do
            leftRow2W = leftRow2W + (rb:GetWidth() or 72)
        end
        if smartFitBtn then
            local partyInfo = (ns.LFG and ns.LFG.GetPartyMissingRolesSummary) and ns.LFG:GetPartyMissingRolesSummary() or nil
            local smartMode = (ns.LFG and ns.LFG.GetSmartQuickMode) and ns.LFG:GetSmartQuickMode() or nil
            if partyInfo and partyInfo.inParty then
                smartFitBtn._scSmartPresetMode = "FILL_PARTY"
                Theme:SetButtonText(smartFitBtn, L["Need: %s"]:format(partyInfo.shortLabel))
                Theme:StyleButton(smartFitBtn, (smartMode == "FILL_PARTY") and "primary" or "default")
            else
                smartFitBtn._scSmartPresetMode = "MY_FIT"
                Theme:SetButtonText(smartFitBtn, L["Need My Role"])
                Theme:StyleButton(smartFitBtn, (smartMode == "MY_FIT") and "primary" or "default")
            end
            Theme:AutoFitButton(smartFitBtn, tightRow2 and 78 or 90, tightRow2 and 10 or 14, tightRow2 and 148 or 190)
            local rightBaseW = (listGroupBtn:GetWidth() or 74) + 32
            local canFitSmart = (not narrowEmbed) and ((bw - leftRow2W - rightBaseW - (smartFitBtn:GetWidth() or 90)) >= 8)
            smartFitBtn:SetShown(canFitSmart)
            if canFitSmart then
                leftRow2W = leftRow2W + (smartFitBtn:GetWidth() or 90) + 6
            end
        end
        local rightNeedWithRc = (listGroupBtn:GetWidth() or 74) + 24 + (roleCheckBtn:GetWidth() or 82) + 24
        local showRoleCheckNow = (not narrowEmbed) and (canLead == true) and ((bw - leftRow2W - rightNeedWithRc) >= 6)
        roleCheckBtn:SetShown(showRoleCheckNow)
        roleCheckBtn:SetEnabled(not inCombat)
        bulletinBtn:SetShown(not narrowEmbed)
        bulletinBtn:ClearAllPoints()
        bulletinBtn:SetPoint("RIGHT", listGroupBtn, "LEFT", -4, 0)
        roleCheckBtn:ClearAllPoints()
        roleCheckBtn:SetPoint("RIGHT", bulletinBtn, "LEFT", -4, 0)

        local chips = (ns.LFG and (ns.LFG.GetAllBrowseFilterChips and ns.LFG:GetAllBrowseFilterChips() or (ns.LFG.GetActiveFilterChips and ns.LFG:GetActiveFilterChips()))) or {}
        local hasChips = (#chips > 0)
        chipBar:SetShown(hasChips)
        local prevChip = nil
        local maxBarW = math.max(180, (chipBar:GetWidth() or (bw - 16)) - 64)
        local usedW = 0
        for ci = 1, #chipPool do
            local chBtn = chipPool[ci]
            local def = chips[ci]
            if def then
                Theme:SetButtonText(chBtn, (def.label or "?") .. " |cffff7b72x|r")
                Theme:AutoFitButton(chBtn, 46, 10, 128)
                local chW = math.floor((chBtn._scAutoFitW or chBtn:GetWidth() or 60) + 0.5)
                if (usedW + chW) <= maxBarW then
                    chBtn:ClearAllPoints()
                    if not prevChip then
                        chBtn:SetPoint("LEFT", chipBar, "LEFT", 0, 0)
                    else
                        chBtn:SetPoint("LEFT", prevChip, "RIGHT", 4, 0)
                    end
                    chBtn._onClear = def.onClear
                    chBtn:Show()
                    prevChip = chBtn
                    usedW = usedW + chW + 4
                else
                    chBtn._onClear = nil
                    chBtn:Hide()
                end
            else
                chBtn._onClear = nil
                chBtn:Hide()
            end
        end
        if hasChips and prevChip then
            Theme:AutoFitButton(clearChipsBtn, 44, 16, 110)
            clearChipsBtn:ClearAllPoints()
            clearChipsBtn:SetPoint("LEFT", prevChip, "RIGHT", 6, 0)
            clearChipsBtn:Show()
        else
            clearChipsBtn:Hide()
        end

        lfgScroll.container:ClearAllPoints()
        lfgScroll.container:SetPoint("TOPLEFT", 6, hasChips and -81 or -60)
        lfgScroll.container:SetPoint("BOTTOMRIGHT", -6, 6)

        local rows, emptyMsg = {}, L["Loading..."]
        if not (tab and tab.CreateSharedLfgRow) then
            if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                return
            end
            if ns.LoadOnDemandModule then
                local loadedNow = ns:LoadOnDemandModule("SocialCentral_LFGUI", function()
                    if bv:IsShown() and bv.Refresh then
                        bv:Refresh(true, true)
                    end
                end, { queueKey = ":lfgUI" })
                if loadedNow then
                    return
                end
            end
            lfgScroll:SetData({}, L["Loading..."], resetScroll)
            return
        end
        if tab.GetSharedBrowseData then
            rows, emptyMsg = tab:GetSharedBrowseData(isPassive == true)
        end
        lfgScroll:SetData(rows, emptyMsg, resetScroll)
        bv._lastBrowseDataSig = bvSig
        bv._lastBrowseRenderAt = nowMonoBv
        if bv._emptyResetBtn then
            local showEmptyReset = (#rows == 0) and (tab._emptyHasActiveFilters == true or hasChips)
            bv._emptyResetBtn:SetShown(showEmptyReset)
        end
    end

    bv:SetScript("OnSizeChanged", function(selfFrm, w)
        local rw = math.floor((w or selfFrm:GetWidth() or 0) + 0.5)
        if bv:IsShown() and rw > 0 and rw ~= bv._lastReflowW then
            bv._lastReflowW = rw
            bv:Refresh(false, true)
        end
    end)

    return bv
end

function SocialPanels:CreateGroupPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel._view = "current"
    panel._raidLayout = "grid"
    panel._recentFilter = "ALL"

    local topCard = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    topCard:SetPoint("TOPLEFT", 0, 0)
    topCard:SetPoint("TOPRIGHT", 0, 0)
    topCard:SetHeight(60)
    panel.topCard = topCard

    local titleLbl = topCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    titleLbl:SetPoint("TOPLEFT", 10, -8)
    titleLbl:SetJustifyH("LEFT")
    titleLbl:SetWordWrap(false)
    panel.titleLbl = titleLbl

    local countLbl = topCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    countLbl:SetPoint("BOTTOMLEFT", 10, 8)
    countLbl:SetJustifyH("LEFT")
    countLbl:SetWordWrap(false)
    panel.countLbl = countLbl

    local btnBroadcast = nil
    local btnReady = nil
    local btnAuditBuffs = nil
    local helpTop = AddHelp(
        topCard,
        topCard,
        L["Help: Group, Find Groups & Companions"],
        L["Shows live Party/Raid members, integrated Find Groups (LFG) search, Recent Companions met in the last 365 days, and automatic Dungeon/Raid Run History."],
        L["Use 'Current Group' for active members, 'Find Groups (LFG)' to browse groups & players looking with Tri-State Role filters and Favorites, 'Recent' for past teammates & quick Good/Avoid ratings, or 'Dungeon Log' for recorded runs."],
        "TOPRIGHT",
        "TOPRIGHT",
        -8,
        -6,
        {
            target = topCard,
            steps = {
                {
                    title = L["Help: Group, Find Groups & Companions"],
                    tag = "1/4 · " .. L["Group"],
                    text = L["Switch Current Group, Find Groups (LFG), Recent Companions & Run Log."],
                    target = topCard,
                },
                {
                    title = L["Find Groups (LFG)"],
                    tag = "2/4 · " .. L["LFG"],
                    text = L["Browse Official + Guild/Ally groups by role/favorites and apply in 1 click."],
                    target = function()
                        return (panel._groupViewChips and panel._groupViewChips[2]) or topCard
                    end,
                },
                {
                    title = L["Buffs, Ready Check & Group Call"],
                    tag = "3/4 · " .. L["Actions"],
                    text = L["Send an LFG role call, Ready Check, or scan missing Raid & World Buffs."],
                    target = function()
                        if btnBroadcast and btnBroadcast:IsVisible() then return btnBroadcast end
                        if btnAuditBuffs and btnAuditBuffs:IsVisible() then return btnAuditBuffs end
                        if btnReady and btnReady:IsVisible() then return btnReady end
                        return topCard
                    end,
                },
                {
                    title = L["Roster, Comp & Raid Grid"],
                    tag = "4/4 · " .. L["Members"],
                    text = L["Inspect members, move/swap subgroups, set MT/MA & loot method in Raid Grid (G1-G8), resize the grid (Compact/Normal/Large), or open Group & Raid Frames to scale on-screen frames safely."],
                    target = function() return panel.listCard or panel end,
                },
            },
        }
    )
    panel._scHelpBtn = helpTop

    btnBroadcast = Theme:CreateButton(topCard, 26, 22, "", "primary")
    Theme:ConfigureIconButton(btnBroadcast, 26, 22, 132333, {
        size = 16,
    })
    btnBroadcast:SetPoint("RIGHT", helpTop, "LEFT", -6, 0)
    btnBroadcast:SetScript("OnClick", function()
        if ns.Clan and ns.Clan.PostSmartGroupFormation then
            local okPost, reason = ns.Clan:PostSmartGroupFormation()
            if not okPost and reason == "needs_activity" then
                if ns.LFGFrameTab then
                    ns.LFGFrameTab.viewMode = "categories"
                    if ns.LFGFrameTab.OpenOfficialModule then
                        ns.LFGFrameTab:OpenOfficialModule("lfg")
                    end
                end
                ns:Print("%s", L["Select the dungeon or activity you want to broadcast to Guild & Allies."])
            end
        end
    end)
    btnBroadcast:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Broadcast Group"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Publishes your current party composition or role attempt to Guildmates, Allied Guilds, Friends, and SocialCentral [SC] users."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    btnBroadcast:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    btnReady = Theme:CreateButton(topCard, 26, 22, "", "default")
    Theme:ConfigureIconButton(btnReady, 26, 22, "Interface\\RAIDFRAME\\ReadyCheck-Ready", {
        size = 16,
        title = L["Ready Check"],
        desc = L["Starts a Ready Check for your party or raid."],
    })
    btnReady:SetPoint("RIGHT", btnBroadcast, "LEFT", -6, 0)
    btnReady:SetScript("OnClick", function()
        if ns.Group then ns.Group:StartReadyCheck() end
    end)

    local buffAuditModal
    local function OpenGroupBuffAuditModal()
        if not buffAuditModal then
            local m = CreateFrame("Frame", "SocialCentralGroupBuffAuditModal", UIParent, "BackdropTemplate")
            m:Hide()
            m:SetSize(440, 360)
            m:SetPoint("CENTER")
            if Theme.PrepareTopOverlayModal then
                Theme:PrepareTopOverlayModal(m, 835)
            else
                m:SetFrameStrata("FULLSCREEN_DIALOG")
                m:SetFrameLevel(835)
                m:SetToplevel(true)
            end
            m:EnableMouse(true)
            Theme:MakeMovable(m, { key = "modal_group_buff_audit" })
            table.insert(UISpecialFrames, "SocialCentralGroupBuffAuditModal")

            local bg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
            bg:SetAllPoints()
            bg:SetTexture(WHITE8X8)
            m._solidOpaqueBg = bg

            local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            title:SetPoint("TOPLEFT", 14, -12)
            title:SetText(L["Raid Buffs & World Buffs Auditor"])
            m.title = title

            local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
            closeX:SetPoint("TOPRIGHT", -8, -8)
            m.closeX = closeX
            m.topCloseBtn = closeX

            m.helpBtn = AddHelp(
                m,
                closeX,
                L["Help: Raid Buffs & World Buffs Auditor"],
                L["Scans your party or raid for missing core class buffs and displays each player's active World Buffs and Chronoboon status."],
                L["Use this pre-pull checklist before bosses, or click Announce Missing Buffs to prefill a polite group reminder in chat."],
                "RIGHT",
                "LEFT",
                -4,
                0,
                { target = m }
            )
            title:ClearAllPoints()
            title:SetPoint("TOPLEFT", 14, -12)
            title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "TOPLEFT", -6, -2)
            title:SetJustifyH("LEFT")
            title:SetWordWrap(false)

            local raidBox = CreateFrame("Frame", nil, m, "BackdropTemplate")
            raidBox:SetPoint("TOPLEFT", 12, -42)
            raidBox:SetPoint("TOPRIGHT", -12, -42)
            raidBox:SetHeight(74)
            m.raidBox = raidBox

            local raidLbl = raidBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            raidLbl:SetPoint("TOPLEFT", 10, -8)
            raidLbl:SetPoint("BOTTOMRIGHT", -10, 8)
            raidLbl:SetJustifyH("LEFT")
            raidLbl:SetJustifyV("TOP")
            raidLbl:SetWordWrap(true)
            m.raidLbl = raidLbl

            local wbSummary = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            wbSummary:SetPoint("TOPLEFT", raidBox, "BOTTOMLEFT", 2, -10)
            wbSummary:SetPoint("TOPRIGHT", raidBox, "BOTTOMRIGHT", -2, -10)
            wbSummary:SetJustifyH("LEFT")
            m.wbSummary = wbSummary

            local scroll = Theme:CreateScrollList(m, 22, function(rowParent, _, rowHeight)
                local row = CreateFrame("Frame", nil, rowParent)
                row:SetHeight(rowHeight)
                row.nameLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.nameLbl:SetPoint("LEFT", 6, 0)
                row.nameLbl:SetWidth(148)
                row.nameLbl:SetJustifyH("LEFT")
                row.nameLbl:SetWordWrap(false)

                row.boonLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.boonLbl:SetPoint("RIGHT", -6, 0)
                row.boonLbl:SetWidth(86)
                row.boonLbl:SetJustifyH("RIGHT")
                row.boonLbl:SetWordWrap(false)

                row.buffsLbl = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                row.buffsLbl:SetPoint("LEFT", row.nameLbl, "RIGHT", 6, 0)
                row.buffsLbl:SetPoint("RIGHT", row.boonLbl, "LEFT", -6, 0)
                row.buffsLbl:SetJustifyH("LEFT")
                row.buffsLbl:SetWordWrap(false)
                return row
            end, function(row, item)
                local hex = Compat.ClassHex(item.classFile)
                row.nameLbl:SetText(hex .. (item.name or "?") .. "|r")
                if item.hasBoon then
                    row.boonLbl:SetText("|cff3fb950[" .. L["Chronoboon"] .. "]|r")
                else
                    row.boonLbl:SetText("|cff6e7681-|r")
                end
                if (item.activeCount or 0) > 0 then
                    row.buffsLbl:SetText("|cffffd24d" .. tostring(item.activeCount) .. ":|r |cffc8d1de" .. (item.buffsText or "") .. "|r")
                else
                    row.buffsLbl:SetText("|cff6e7681" .. L["No active World Buffs"] .. "|r")
                end
            end)
            scroll.container:SetPoint("TOPLEFT", wbSummary, "BOTTOMLEFT", -2, -6)
            scroll.container:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -12, 42)
            m.scroll = scroll

            local btnAnnounce = Theme:CreateButton(m, 190, 24, L["Announce Missing Buffs"], "primary")
            Theme:AutoFitButton(btnAnnounce, 150, 16, 240)
            btnAnnounce:SetPoint("BOTTOMLEFT", 12, 10)
            btnAnnounce:SetScript("OnClick", function()
                if ns.Group and ns.Group.OpenMissingBuffsDraft then
                    ns.Group:OpenMissingBuffsDraft()
                end
            end)
            m.btnAnnounce = btnAnnounce

            local btnClose = Theme:CreateButton(m, 88, 24, L["Close"], "default")
            Theme:AutoFitButton(btnClose, 78, 14, 130)
            btnClose:SetPoint("BOTTOMRIGHT", -12, 10)
            btnClose:SetScript("OnClick", function() m:Hide() end)
            m.btnClose = btnClose

            buffAuditModal = m
            SocialPanels:TrackModal(m)
        end

        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(buffAuditModal, "window", p)
        Theme:ApplyBackdrop(buffAuditModal.raidBox, "inset", p)
        if buffAuditModal._solidOpaqueBg and p and p.windowBg then
            buffAuditModal._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
        end
        Theme:StyleButton(buffAuditModal.closeX, "default")
        if buffAuditModal.helpBtn and buffAuditModal.helpBtn.RefreshTheme then buffAuditModal.helpBtn:RefreshTheme() end
        Theme:StyleButton(buffAuditModal.btnAnnounce, "primary")
        Theme:StyleButton(buffAuditModal.btnClose, "default")
        buffAuditModal.scroll:RefreshTheme()

        local rAudit = ns.Group and ns.Group.GetMissingRaidBuffsAudit and ns.Group:GetMissingRaidBuffsAudit() or { missingCount = 0, detailLines = {} }
        if (rAudit.missingCount or 0) > 0 and #(rAudit.detailLines or {}) > 0 then
            local parts = {}
            for _, dl in ipairs(rAudit.detailLines) do
                parts[#parts + 1] = ("|cffffd24d%s (%d):|r %s"):format(dl.buff, dl.count, dl.players)
            end
            buffAuditModal.raidLbl:SetText(table.concat(parts, "\n"))
            buffAuditModal.btnAnnounce:SetEnabled(true)
        else
            buffAuditModal.raidLbl:SetText("|cff3fb950" .. L["All covered raid buffs are already active on everyone!"] .. "|r")
            buffAuditModal.btnAnnounce:SetEnabled(false)
        end
        local raidTxtH = (buffAuditModal.raidLbl.GetStringHeight and buffAuditModal.raidLbl:GetStringHeight()) or 48
        local wantBoxH = math.max(58, math.min(138, math.ceil(raidTxtH + 18)))
        if buffAuditModal.raidBox and math.abs((buffAuditModal.raidBox:GetHeight() or 74) - wantBoxH) >= 2 then
            buffAuditModal.raidBox:SetHeight(wantBoxH)
            buffAuditModal:SetHeight(360 + (wantBoxH - 74))
        end

        local wAudit = ns.Group and ns.Group.GetWorldBuffsAudit and ns.Group:GetWorldBuffsAudit() or { totalMembers = 0, withActiveCount = 0, withBoonCount = 0, rows = {} }
        buffAuditModal.wbSummary:SetText(("|cff58a6ff%s:|r %d/%d %s · %d %s"):format(
            L["World Buffs & Chronoboon"],
            wAudit.withActiveCount or 0,
            wAudit.totalMembers or 0,
            L["Active"],
            wAudit.withBoonCount or 0,
            L["Chronoboon"]
        ))
        buffAuditModal.scroll:SetData(wAudit.rows or {}, L["You are not in a group."], true)

        if Theme.PrepareTopOverlayModal then
            Theme:PrepareTopOverlayModal(buffAuditModal, 835)
        end
        buffAuditModal:Show()
        buffAuditModal:Raise()
    end

    btnAuditBuffs = Theme:CreateButton(topCard, 26, 22, "", "default")
    Theme:ConfigureIconButton(btnAuditBuffs, 26, 22, 135964, {
        size = 16,
    })
    btnAuditBuffs:SetPoint("RIGHT", btnReady, "LEFT", -6, 0)
    btnAuditBuffs:SetScript("OnClick", function()
        if IsShiftKeyDown and IsShiftKeyDown() then
            if ns.Group and ns.Group.OpenMissingBuffsDraft then
                ns.Group:OpenMissingBuffsDraft()
            end
            return
        end
        OpenGroupBuffAuditModal()
    end)
    btnAuditBuffs:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Raid Buffs & World Buffs Auditor"], 1.0, 0.82, 0.0)
        GameTooltip:AddLine(L["Checks online group members for missing Fortitude, Arcane Intellect, Mark of the Wild, active World Buffs, and Chronoboon Displacer."], 0.88, 0.90, 0.94, true)
        GameTooltip:AddLine(L["Click: Open Auditor · Shift+Click: Draft Missing Buffs in chat"], 0.45, 0.85, 1.0, true)
        GameTooltip:Show()
    end)
    btnAuditBuffs:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    titleLbl:SetPoint("RIGHT", btnAuditBuffs, "LEFT", -10, 0)

    local viewChipDefs = {
        {
            id = "current",
            label = L["Group"],
            pillLabel = L["Group"],
            tex = "Interface\\GroupFrame\\UI-Group-LeaderIcon",
            sz = 15,
            activeColor = { 0.35, 0.78, 1.0 },
        },
        {
            id = "browse",
            label = L["Find Groups (LFG)"],
            pillLabel = L["LFG"],
            tex = "Interface\\GossipFrame\\BattleMasterGossipIcon",
            sz = 14,
            activeColor = { 0.35, 0.90, 0.55 },
            isBrowse = true,
        },
        {
            id = "recent",
            label = L["Recent Companions"],
            pillLabel = L["Recent"],
            tex = "Interface\\Icons\\INV_Misc_PocketWatch_01",
            sz = 14,
            activeColor = { 0.45, 0.80, 1.0 },
        },
        {
            id = "runs",
            label = L["Dungeon Log"],
            pillLabel = L["Dungeon Log"],
            tex = "Interface\\Icons\\INV_Misc_Map_01",
            sz = 14,
            activeColor = { 0.96, 0.76, 0.22 },
            isRuns = true,
        },
    }
    local function SyncGroupChipVisual(cb, usePill, isActive)
        if not cb then return end
        local def = cb._viewDef
        if usePill and def then
            if cb._scChipMode ~= "pill" then
                cb._scChipMode = "pill"
                cb._scIconToggle = nil
                cb._scQuietInactive = nil
                if cb._scToggleRing then
                    for _, edge in pairs(cb._scToggleRing) do
                        edge:Hide()
                    end
                end
                if cb.ico then cb.ico:Hide() end
                Theme:SetButtonText(cb, def.pillLabel or def.label or "")
                Theme:AutoFitButton(cb, 52, 18, 128)
                cb:SetHeight(22)
            end
            Theme:StyleButton(cb, "tab")
            Theme:SetButtonActive(cb, isActive == true, "tab")
        elseif def then
            if cb._scChipMode ~= "icon" then
                cb._scChipMode = "icon"
                Theme:ConfigureIconButton(cb, 26, 22, def.tex, {
                    size = def.sz or 14,
                    toggle = true,
                    quietInactive = true,
                    active = (isActive == true),
                    activeColor = def.activeColor,
                    tooltipFn = cb._viewTooltipFn,
                })
            else
                Theme:SetIconToggle(cb, isActive == true)
            end
        end
    end
    panel._groupViewChips = {}
    for _, def in ipairs(viewChipDefs) do
        local cBtn = Theme:CreateButton(topCard, 26, 22, "", "default")
        cBtn._viewId = def.id
        cBtn._viewDef = def
        cBtn._viewTooltipFn = function()
            if def.isRuns then
                local rc = (ns.Group and ns.Group.GetDungeonHistoryCount and ns.Group:GetDungeonHistoryCount()) or 0
                local ttl = L["Dungeon & Raid Log"] .. (rc > 0 and (" (" .. tostring(rc) .. ")") or "")
                return ttl, L["Shows started dungeons and raids with all teammate names, roles, bosses defeated, and total run time from the 1st enemy pulled."]
            end
            return def.label
        end
        Theme:ConfigureIconButton(cBtn, 26, 22, def.tex, {
            size = def.sz or 14,
            toggle = true,
            quietInactive = true,
            active = (panel._view == def.id),
            activeColor = def.activeColor,
            tooltipFn = cBtn._viewTooltipFn,
        })
        cBtn._scChipMode = "icon"
        cBtn:SetScript("OnClick", function()
            panel._view = def.id
            panel:Refresh(true)
        end)
        panel._groupViewChips[#panel._groupViewChips + 1] = cBtn
    end

    local btnView = Theme:CreateButton(topCard, 24, 22, "", "default")
    Theme:ConfigureIconButton(btnView, 24, 22, "Interface\\Buttons\\UI-OptionsButton", {
        size = 14,
        title = L["More"],
        desc = L["Current Group"] .. " · " .. L["Find Groups (LFG)"] .. " · " .. L["Recent Companions"] .. " · " .. L["Dungeon & Raid Log"],
    })
    btnView:SetPoint("BOTTOMRIGHT", -8, 6)
    btnView:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateRadio(L["Current Group"], function()
    return panel._view == "current"
                end, function()
                    panel._view = "current"
                    panel:Refresh(true)
                end)
                root:CreateRadio(L["Find Groups (LFG)"], function()
    return panel._view == "browse"
                end, function()
                    panel._view = "browse"
                    panel:Refresh(true)
                end)
                root:CreateRadio(L["Recent Companions"], function()
    return panel._view == "recent"
                end, function()
                    panel._view = "recent"
                    panel:Refresh(true)
                end)
                root:CreateRadio(L["Dungeon & Raid Log"], function()
    return panel._view == "runs"
                end, function()
                    panel._view = "runs"
                    panel:Refresh(true)
                end)
                if Compat.IsInRaid and Compat.IsInRaid() then
                    root:CreateDivider()
                    root:CreateRadio(L["Raid Grid (G1-G8)"], function()
    return panel._view == "current" and panel._raidLayout ~= "list"
                    end, function()
                        panel._view = "current"
                        panel._raidLayout = "grid"
                        panel:Refresh(true)
                    end)
                    root:CreateRadio(L["Group List"], function()
    return panel._view == "current" and panel._raidLayout == "list"
                    end, function()
                        panel._view = "current"
                        panel._raidLayout = "list"
                        panel:Refresh(true)
                    end)
                    local gSizeMenu = root:CreateButton(L["Raid Grid Size (Group Tab)"])
                    if gSizeMenu and gSizeMenu.CreateRadio then
                        for _, gd in ipairs({
                            { key = "compact", label = L["Compact"] },
                            { key = "normal", label = L["Normal"] },
                            { key = "large", label = L["Large"] },
                        }) do
                            local gk = gd.key
                            gSizeMenu:CreateRadio(gd.label, function()
                                return (ns.Group and ns.Group.GetRaidGridScale and ns.Group:GetRaidGridScale() or "normal") == gk
                            end, function()
                                if ns.Group and ns.Group.SetRaidGridScale then
                                    ns.Group:SetRaidGridScale(gk)
                                end
                            end)
                        end
                    end
                end
                root:CreateDivider()
                root:CreateButton(L["Group & Raid Frames..."], function()
                    SocialPanels:OpenGroupFramesSizerModal()
                end)
                if Compat.IsInGroup and Compat.IsInGroup() then
                    local lootMenu = root:CreateButton(L["Loot Method"])
                    if lootMenu and lootMenu.CreateRadio then
                        PopulateGroupLootMenu(lootMenu)
                    end
                end
                root:CreateButton(L["Broadcast Group to Clan & Friends"], function()
                    if ns.Clan and ns.Clan.PostSmartGroupFormation then
                        local okPost, reason = ns.Clan:PostSmartGroupFormation()
                        if not okPost and reason == "needs_activity" then
                            if ns.LFGFrameTab then
                                ns.LFGFrameTab.viewMode = "categories"
                                if ns.LFGFrameTab.OpenOfficialModule then
                                    ns.LFGFrameTab:OpenOfficialModule("lfg")
                                end
                            end
                            ns:Print("%s", L["Select the dungeon or activity you want to broadcast to Guild & Allies."])
                        end
                    end
                end)
                root:CreateButton(L["Open Group Finder (I)"], function()
                    if ns.LFGFrameTab and ns.LFGFrameTab.OpenOfficialModule then
                        ns.LFGFrameTab:OpenOfficialModule("lfg")
                    end
                end)
                root:CreateButton(L["Loot Roll Results"], function()
                    if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
                        ns.LootRollUI:OpenResultsWindow()
                    end
                end)
                if not ns.Compat or not ns.Compat.IsAddonModuleLoaded or ns.Compat.IsAddonModuleLoaded("loottracker") then
                    root:CreateButton(L["Group Loot Tracker (Who Has What)"], function()
                        if ns.LootTrackerUI and ns.LootTrackerUI.OpenWindow then
                            ns.LootTrackerUI:OpenWindow()
                        end
                    end)
                end
                if ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
                    root:CreateButton(L["Shared History & Trades..."], function()
                        ns.SocialMemoryUI:Open({ tab = "all" })
                    end)
                end
                root:CreateButton(L["Reset Dungeon Instances"], function()
                    if ns.UI and ns.UI.ConfirmResetInstances then
                        ns.UI:ConfirmResetInstances()
                    elseif ns.Group and ns.Group.ResetDungeonInstances then
                        ns.Group:ResetDungeonInstances()
                    end
                end)
            end)
        else
            panel._view = (panel._view == "current") and "recent" or ((panel._view == "recent") and "runs" or "current")
            panel:Refresh(true)
        end
    end)

    countLbl:SetPoint("RIGHT", btnView, "LEFT", -10, 0)

    local function LayoutGroupTopBar()
        local w = math.floor((topCard:GetWidth() or panel:GetWidth() or 730) + 0.5)
        if w <= 40 then w = 730 end
        local compact = topCard._scCompact and (w < 548) or (w < 532)
        if topCard._scCompact == nil then
            compact = (w < 540)
        end
        topCard._scCompact = compact
        local wideChips = (not compact)
        for _, cb in ipairs(panel._groupViewChips) do
            SyncGroupChipVisual(cb, wideChips, panel._view == cb._viewId)
        end
        local showReady = btnReady:IsShown()
        local showAuditBuffs = btnAuditBuffs:IsShown()
        local showBroadcast = btnBroadcast:IsShown()
        local sig = w .. ":" .. (compact and 1 or 0) .. ":" .. (showReady and 1 or 0) .. ":" .. (showAuditBuffs and 1 or 0) .. ":" .. (showBroadcast and 1 or 0)
            .. ":" .. math.floor(btnView._scAutoFitW or 0) .. ":" .. math.floor(panel._groupViewChips[1]._scAutoFitW or 0) .. ":" .. math.floor(panel._groupViewChips[3]._scAutoFitW or 0) .. ":" .. math.floor(panel._groupViewChips[4]._scAutoFitW or 0)
        if topCard._scTopBarSig == sig then
            return
        end
        topCard._scTopBarSig = sig

        titleLbl:ClearAllPoints()
        countLbl:ClearAllPoints()
        btnBroadcast:ClearAllPoints()
        btnBroadcast:SetPoint("RIGHT", helpTop, "LEFT", -6, 0)
        btnReady:ClearAllPoints()
        btnReady:SetPoint("RIGHT", showBroadcast and btnBroadcast or helpTop, "LEFT", -6, 0)
        btnAuditBuffs:ClearAllPoints()
        btnAuditBuffs:SetPoint("RIGHT", (showReady and btnReady) or (showBroadcast and btnBroadcast) or helpTop, "LEFT", -6, 0)
        local leftMostTopBtn = (showAuditBuffs and btnAuditBuffs) or (showReady and btnReady) or (showBroadcast and btnBroadcast) or helpTop

        if compact then
            if topCard._rowRule then topCard._rowRule:Hide() end
            titleLbl:SetPoint("TOPLEFT", topCard, "TOPLEFT", 10, -7)
            titleLbl:SetPoint("RIGHT", leftMostTopBtn, "LEFT", -8, 0)
            countLbl:SetPoint("TOPLEFT", topCard, "TOPLEFT", 10, -25)
            countLbl:SetPoint("TOPRIGHT", topCard, "TOPRIGHT", -10, -25)

            local flowBtns = {}
            for _, cb in ipairs(panel._groupViewChips) do
                flowBtns[#flowBtns + 1] = cb
            end
            flowBtns[#flowBtns + 1] = btnView
            local rows = LayoutButtonFlow(topCard, flowBtns, 8, -44, w - 16, 24, 4)
            local targetH = 44 + rows * 24 + 6
            if math.abs((topCard:GetHeight() or 0) - targetH) >= 1 then
                topCard:SetHeight(targetH)
            end
        else
            if math.abs((topCard:GetHeight() or 0) - 62) >= 1 then
                topCard:SetHeight(62)
            end
            if not topCard._rowRule then
                local rule = topCard:CreateTexture(nil, "ARTWORK", nil, 1)
                rule:SetHeight(1)
                rule:SetPoint("TOPLEFT", topCard, "TOPLEFT", 8, -34)
                rule:SetPoint("TOPRIGHT", topCard, "TOPRIGHT", -8, -34)
                rule:SetColorTexture(0.68, 0.62, 0.48, 0.24)
                topCard._rowRule = rule
            else
                topCard._rowRule:ClearAllPoints()
                topCard._rowRule:SetPoint("TOPLEFT", topCard, "TOPLEFT", 8, -34)
                topCard._rowRule:SetPoint("TOPRIGHT", topCard, "TOPRIGHT", -8, -34)
            end
            topCard._rowRule:Show()

            local prevChip
            for _, cb in ipairs(panel._groupViewChips) do
                cb:ClearAllPoints()
                if not prevChip then
                    cb:SetPoint("BOTTOMLEFT", topCard, "BOTTOMLEFT", 8, 5)
                else
                    cb:SetPoint("LEFT", prevChip, "RIGHT", 4, 0)
                end
                prevChip = cb
            end

            btnView:ClearAllPoints()
            btnView:SetPoint("BOTTOMRIGHT", topCard, "BOTTOMRIGHT", -8, 5)

            titleLbl:SetPoint("TOPLEFT", 10, -6)
            titleLbl:SetPoint("RIGHT", leftMostTopBtn, "LEFT", -10, 0)
            countLbl:SetPoint("TOPLEFT", 10, -20)
            countLbl:SetPoint("RIGHT", leftMostTopBtn, "LEFT", -10, 0)
        end
    end
    topCard:SetScript("OnSizeChanged", LayoutGroupTopBar)
    LayoutGroupTopBar()

    local compCard = CreateGroupCompCard(panel, topCard)

    local listCard = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    listCard:SetPoint("TOPLEFT", compCard, "BOTTOMLEFT", 0, -4)
    listCard:SetPoint("BOTTOMRIGHT", 0, 0)
    panel.listCard = listCard
    CreateRaidGridFrame(listCard, panel)
    panel.runsView = CreateDungeonRunsSubView(panel, listCard)
    panel.browseView = CreateGroupLfgSubView(panel, listCard)

    local recentFilterBtn = Theme:CreateButton(listCard, 24, 22, "", "default")
    Theme:ConfigureIconButton(recentFilterBtn, 24, 22, "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", {
        size = 15,
        toggle = true,
        active = (panel._recentFilter ~= "ALL"),
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local fLabels = {
                ALL = L["All"],
                ONLINE = L["Online Only"],
                FAV = L["Favorites"],
                GOOD = L["Good Partner (+)"],
                AVOID = L["Avoid List"],
                TANK = L["Tank"],
                HEALER = L["Healer"],
                DAMAGER = L["DPS"],
            }
            return L["Filters"] .. ": " .. (fLabels[panel._recentFilter] or L["All"])
        end,
    })
    recentFilterBtn:SetPoint("TOPRIGHT", -8, -6)
    recentFilterBtn:Hide()
    recentFilterBtn:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
        local opts = {
            { id = "ALL", label = L["All"] },
            { id = "ONLINE", label = L["Online Only"] },
            { id = "FAV", label = L["Favorites"] },
            { id = "GOOD", label = L["Good Partner (+)"] },
            { id = "AVOID", label = L["Avoid List"] },
            { id = "TANK", label = L["Tank"] },
            { id = "HEALER", label = L["Healer"] },
            { id = "DAMAGER", label = L["DPS"] },
        }
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            for _, opt in ipairs(opts) do
                local fid = opt.id
                root:CreateRadio(opt.label, function()
    return panel._recentFilter == fid
                end, function()
                    panel._recentFilter = fid
                    panel:Refresh(true)
                end)
            end
        end)
    end)

    local recentSearch = Theme:CreateEditBox(listCard, {
        height = 22,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search companions by name or zone..."],
    })
    recentSearch:SetPoint("TOPLEFT", 8, -6)
    recentSearch:SetPoint("RIGHT", recentFilterBtn, "LEFT", -6, 0)
    recentSearch:Hide()
    recentSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    recentSearch:HookScript("OnTextChanged", function()
        if panel._view ~= "recent" then return end
        panel._recentSearchToken = (panel._recentSearchToken or 0) + 1
        local tok = panel._recentSearchToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.12, function()
                if panel:IsShown() and panel._view == "recent" and panel._recentSearchToken == tok then
                    panel:Refresh(true)
                end
            end)
        else
            panel:Refresh(true)
        end
    end)

    local scroll = Theme:CreateScrollList(listCard, 44, function(rowParent, _, rowHeight)
        local row = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
        row:SetHeight(rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        row.statusBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
        row.statusBar:SetWidth(3)
        row.statusBar:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -4)
        row.statusBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 4)
        row.statusBar:SetColorTexture(0.35, 0.78, 1.0, 0.85)

        row.classIcon = row:CreateTexture(nil, "ARTWORK", nil, 2)
        row.classIcon:SetSize(24, 24)
        row.classIcon:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        row.classIcon:Hide()

        row.dotBg = row:CreateTexture(nil, "OVERLAY", nil, 2)
        row.dotBg:SetSize(11, 11)
        row.dotBg:SetPoint("CENTER", row.classIcon, "BOTTOMRIGHT", -2, 2)
        row.dotBg:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
        row.dotBg:SetVertexColor(0.05, 0.05, 0.06, 0.94)
        row.dotBg:Hide()

        row.dot = row:CreateTexture(nil, "OVERLAY", nil, 3)
        row.dot:SetSize(9, 9)
        row.dot:SetPoint("LEFT", 10, 6)
        row.dot:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
        row.dot._scKeepTexture = true

        row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.nameText:SetPoint("TOPLEFT", 40, -6)
        row.nameText:SetJustifyH("LEFT")
        row.nameText:SetWordWrap(false)

        row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.subText:SetPoint("BOTTOMLEFT", 40, 6)
        row.subText:SetJustifyH("LEFT")
        row.subText:SetWordWrap(false)

        row.btnPrimary = Theme:CreateButton(row, 80, 22, L["Whisper"], "default")
        Theme:AutoFitButton(row.btnPrimary, 72, 16, 124)
        row.btnPrimary:SetPoint("RIGHT", -8, 0)

        row.btnQuickAvoid = Theme:CreateButton(row, 22, 22, "", "default")
        Theme:ConfigureIconButton(row.btnQuickAvoid, 22, 22, "Interface\\RAIDFRAME\\ReadyCheck-NotReady", {
            size = 16,
            toggle = true,
            active = false,
            activeColor = { 0.98, 0.28, 0.28 },
            title = L["Mark Avoid"],
            desc = L["Flags this player as Avoid so warnings and red highlights appear across Group Finder, Chat, and Recent Companions."],
        })
        row.btnQuickAvoid:SetPoint("RIGHT", row.btnPrimary, "LEFT", -4, 0)
        row.btnQuickAvoid:SetScript("OnClick", function()
            local it = row._item
            if not (it and Store) then return end
            local rKey = it.lookupKey or it.displayName
            if not rKey or rKey == "" then return end
            if SocialPanels.ConfirmToggleOrRemoveAvoid then
                SocialPanels:ConfirmToggleOrRemoveAvoid(rKey, it.displayName or rKey, function()
                    ns:Emit("SOCIAL_UPDATED")
                    ns:Emit("LFG_BROWSE_STATE_CHANGED")
                    panel:Refresh(false)
                end)
                return
            end
            if Store.SetSocialFlag then
                Store:SetSocialFlag(rKey, "AVOID")
                ns:Emit("SOCIAL_UPDATED")
                ns:Emit("LFG_BROWSE_STATE_CHANGED")
                panel:Refresh(false)
            end
        end)
        row.btnQuickAvoid:Hide()

        row.btnQuickGood = Theme:CreateButton(row, 22, 22, "", "default")
        Theme:ConfigureIconButton(row.btnQuickGood, 22, 22, "Interface\\RAIDFRAME\\ReadyCheck-Ready", {
            size = 16,
            toggle = true,
            active = false,
            activeColor = { 0.25, 0.92, 0.45 },
            title = L["Mark Good Partner (+)"],
            desc = L["Flags this player as a Good Partner so green highlights and priority sorting appear across Group Finder and Recent Companions."],
        })
        row.btnQuickGood:SetPoint("RIGHT", row.btnQuickAvoid, "LEFT", -3, 0)
        row.btnQuickGood:SetScript("OnClick", function()
            local it = row._item
            if not (it and Store and Store.SetSocialFlag) then return end
            local rKey = it.lookupKey or it.displayName
            if not rKey or rKey == "" then return end
            Store:SetSocialFlag(rKey, "GOOD")
            ns:Emit("SOCIAL_UPDATED")
            ns:Emit("LFG_BROWSE_STATE_CHANGED")
            panel:Refresh(false)
        end)
        row.btnQuickGood:Hide()

        row.nameText:SetPoint("RIGHT", row.btnPrimary, "LEFT", -8, 0)
        row.subText:SetPoint("RIGHT", row.btnPrimary, "LEFT", -8, 0)

        row.btnPrimary:SetScript("OnClick", function()
            if not row._item then return end
            if row._mode == "current" and row._item.isMe then
                if ns.Group and ns.Group.LeaveGroup then ns.Group:LeaveGroup() end
                return
            end
            if row._item.displayName then
                local rKey = row._item.lookupKey or row._item.displayName
                local bInfo = ns.Social and ns.Social.GetBNetLinkInfo and ns.Social:GetBNetLinkInfo(rKey)
                local isCrossFac = (row._item.sameFaction == false) or (bInfo and bInfo.sameFaction == false)
                local bnetName = row._item.bnetName or (bInfo and bInfo.bnetName)
                local bnetAccId = row._item.bnetAccountID or (bInfo and bInfo.bnetAccountID)
                local chatModOn = ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("chat"))
                    or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
                local scConfirmed = chatModOn and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(rKey, bnetAccId)
                if scConfirmed and ns.Chat and ns.Chat.OpenPreferredConversation then
                    ns.Chat:OpenPreferredConversation({
                        targetName = rKey,
                        lookupKey = rKey,
                        bnetAccountID = bnetAccId,
                        bnetName = bnetName,
                        classFile = row._item.classFile,
                        isCrossFaction = isCrossFac,
                        online = row._item.online,
                        autoProbe = true,
                        scConfirmed = true,
                    })
                elseif isCrossFac and bnetName and Compat.BNetWhisper then
                    Compat.BNetWhisper(bnetName, row._item.displayName)
                else
                    Compat.Whisper(row._item.displayName)
                end
            end
        end)

        row:SetScript("OnClick", function(self, btn)
            if (btn == "RightButton" or btn == "LeftButton") and self._item then
                OpenGroupMemberMenu(self, panel, self._item)
            end
        end)
        row:SetScript("OnEnter", function(self)
            local it = self._item
            if not (it and GameTooltip) then return end
            local rKey = it.lookupKey or it.displayName
            local hex = Compat.ClassHex(it.classFile)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(hex .. tostring(it.displayName or "?") .. "|r", 1, 1, 1)
            local m = rKey and Store and ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(rKey)) or (Store.GetSocialMeta and Store:GetSocialMeta(rKey))) or nil
            local bInfo = rKey and Store and Store.GetBlockDetails and Store:GetBlockDetails(rKey, L, it.displayName) or nil
            if m and m.flag == "GOOD" then
                GameTooltip:AddLine(L["Good Partner (+)"], 0.35, 0.92, 0.50)
            elseif bInfo and bInfo.isAccountIgnored then
                GameTooltip:AddLine("|cffff4d4d[!] " .. L["ACCOUNT IGNORED"] .. "|r", 1.0, 0.35, 0.35)
            elseif m and m.flag == "AVOID" then
                GameTooltip:AddLine("|cffff4d4d[!] " .. L["FLAGGED: AVOID (SocialCentral)"] .. "|r", 1.0, 0.35, 0.35)
            end
            if bInfo then
                if bInfo.reasonAndNote and bInfo.reasonAndNote ~= "" then
                    GameTooltip:AddLine(L["Reason:"] .. " " .. bInfo.reasonAndNote, 1.0, 0.82, 0.56, true)
                end
                if bInfo.dateWithRelText and bInfo.dateWithRelText ~= "" then
                    GameTooltip:AddLine(L["Blocked on:"] .. " " .. bInfo.dateWithRelText, 0.90, 0.74, 0.74, true)
                end
            elseif m and m.note and m.note ~= "" then
                GameTooltip:AddLine(m.note, 0.85, 0.88, 0.92, true)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then
                GameTooltip:Hide()
            end
        end)

        function row:RefreshTheme()
            Theme:StyleButton(self.btnPrimary, "default")
            if self.btnQuickGood then Theme:StyleButton(self.btnQuickGood, "default") end
            if self.btnQuickAvoid then Theme:StyleButton(self.btnQuickAvoid, "default") end
        end

        return row
    end, function(row, item, idx, pal)
        row._item = item
        row._mode = panel._view
        row.subText:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])

        local hex = Compat.ClassHex(item.classFile)
        local lvl = (item.level and item.level > 0) and (" |cff9da7b5Lv." .. item.level .. "|r") or ""
        local roleTag = ROLE_BADGES[item.role or "NONE"] or ""
        local subTag = (panel._view == "current" and Compat.IsInRaid and Compat.IsInRaid() and item.subgroup)
            and (" |cff9da7b5[G" .. tostring(item.subgroup) .. "]|r") or ""
        local raidRoleTag = ""
        if panel._view == "current" then
            if item.raidRole == "MAINTANK" then raidRoleTag = " |cff58a6ff[MT]|r"
            elseif item.raidRole == "MAINASSIST" then raidRoleTag = " |cffffb833[MA]|r" end
            if item.isML then raidRoleTag = raidRoleTag .. " |cfff2c94c[ML]|r" end
            if item.isDead then raidRoleTag = raidRoleTag .. " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("DEAD", 13) or ("|cffff4d4d[" .. L["Dead"] .. "]|r")) end
        end
        local leadTag = item.isLeader and (" " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("LEADER", 13) or ("|cffffd24d[" .. L["Leader"] .. "]|r"))) or (item.isAssistant and (" |cff58a6ff[" .. L["Assistant"] .. "]|r") or "")
        local recentOn, recentOff, recentStatusKey = ResolveRecentCompanionPresence(item)
        local readyTag = ""
        if item.ready == true then
            readyTag = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("READY", 13) or "|cff3fb950[OK]|r")
        elseif item.ready == false then
            readyTag = " " .. (Compat.StatusIconMarkup and Compat.StatusIconMarkup("NOTREADY", 13) or "|cffff6b6b[NO]|r")
        elseif item.inCurrentGroup then
            readyTag = " |cff3fb950[" .. L["Group"] .. "]|r"
        elseif panel._view == "recent" and recentOn then
            readyTag = " |cff3fb950[" .. L["Online"] .. "]|r"
        end
        local chatModOnGrp = ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("chat"))
            or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
        local scTag = (chatModOnGrp and not item.isMe and ns.Chat and ns.Chat.IsLookupKeyVerified and ns.Chat:IsLookupKeyVerified(item.lookupKey or item.displayName))
            and (" " .. (Compat.AddonIconMarkup and Compat.AddonIconMarkup(true, 13) or "|cff3fb950[SC]|r")) or ""
        local meta = Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(item.lookupKey or item.displayName) or Store:GetSocialMeta(item.lookupKey or item.displayName))
        local flagTag = ""
        if meta and meta.flag == "AVOID" then
            flagTag = (Compat.StatusIconMarkup and Compat.StatusIconMarkup("AVOID", 13) or ("|cffff4d4d[" .. L["AVOID"] .. "]|r")) .. " "
        elseif meta and meta.flag == "GOOD" then
            flagTag = (Compat.StatusIconMarkup and Compat.StatusIconMarkup("GOOD", 13) or "|cff3fb950[+]|r") .. " "
        end
        local mainTag = (meta and meta.mainName) and (" |cff6ec1e4[" .. meta.mainName .. "]|r") or ""
        local isFavGrp = (not item.isMe) and Store and Store.IsSocialFavorite and (item.lookupKey or item.displayName) and Store:IsSocialFavorite(item.lookupKey or item.displayName)
        local starGrp = isFavGrp and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(13) or "") or ""

        row.nameText:SetText(starGrp .. flagTag .. hex .. (item.displayName or "") .. "|r" .. lvl .. " " .. roleTag .. subTag .. leadTag .. raidRoleTag .. readyTag .. scTag .. mainTag)

        local subParts = {}
        if item.zone and item.zone ~= "" then table.insert(subParts, item.zone) end
        if panel._view == "current" and item.instanceUsed ~= nil then
            local iMax = item.instanceMax or 5
            local iCol = (item.instanceUsed >= iMax) and "|cffff5555" or ((item.instanceUsed >= iMax - 1) and "|cffffb833" or "|cff3fb950")
            table.insert(subParts, iCol .. L["Instances (1h): %d/%d"]:format(item.instanceUsed, iMax) .. "|r")
        end
        if panel._view == "recent" and (item.runs or 0) > 1 then
            table.insert(subParts, L["%d runs"]:format(item.runs))
        end
        if meta and meta.folder then table.insert(subParts, "[" .. meta.folder .. "]") end
        if meta and meta.flag == "AVOID" and meta.note and meta.note ~= "" then
            table.insert(subParts, "|cffff9b42" .. L["Reason:"] .. " " .. meta.note .. "|r")
        elseif meta and meta.note and meta.note ~= "" then
            table.insert(subParts, meta.note)
        end
        if item.lastSeen then
            table.insert(subParts, Compat.FormatRelativeTime(item.lastSeen, L))
        end
        row.subText:SetText(table.concat(subParts, "  ·  "))

        local isDimRow = (panel._view == "current") and (item.online == false) or (panel._view == "recent" and recentOff)
        local clsCoords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
        local showCls = clsCoords ~= nil
        if row.classIcon then
            if showCls then
                row.classIcon:SetTexCoord(clsCoords[1] + 0.025, clsCoords[2] - 0.025, clsCoords[3] + 0.025, clsCoords[4] - 0.025)
                row.classIcon:SetDesaturated(isDimRow == true)
                row.classIcon:SetAlpha(isDimRow and 0.48 or 1.0)
                row.classIcon:Show()
            else
                row.classIcon:SetDesaturated(false)
                row.classIcon:SetAlpha(1.0)
                row.classIcon:Hide()
            end
        end
        if row.dotBg then
            row.dotBg:SetShown(showCls)
        end
        if row.dot then
            row.dot:ClearAllPoints()
            if showCls and row.classIcon then
                row.dot:SetPoint("CENTER", row.classIcon, "BOTTOMRIGHT", -2, 2)
                row.dot:SetSize(8, 8)
            else
                row.dot:SetPoint("LEFT", row, "LEFT", 10, 6)
                row.dot:SetSize(9, 9)
            end
        end

        if panel._view == "current" then
            local st = item.online ~= false and "online" or "offline"
            Theme:ApplyStatusColor(row.dot, st)
            if row.statusBar then
                Theme:ApplyStatusColor(row.statusBar, st)
                row.statusBar:SetAlpha(item.online ~= false and 0.90 or 0.25)
            end
            row.nameText:SetAlpha(item.online ~= false and 1.0 or 0.65)
            row.subText:SetAlpha(item.online ~= false and 0.94 or 0.58)
        else
            Theme:ApplyStatusColor(row.dot, recentStatusKey)
            if row.statusBar then
                Theme:ApplyStatusColor(row.statusBar, recentStatusKey)
                row.statusBar:SetAlpha(recentOn and 0.90 or (recentOff and 0.24 or 0.36))
            end
            row.nameText:SetAlpha(recentOn and 1.0 or (recentOff and 0.62 or 0.78))
            row.subText:SetAlpha(recentOn and 0.94 or (recentOff and 0.56 or 0.68))
        end

        local palKey = (Theme and Theme.GetPalette and Theme:GetPalette().key) or "dark"
        if panel._view == "current" and item.isMe then
            row.btnPrimary:Show()
            if row.btnPrimary._scVariant ~= "danger" or row.btnPrimary._scThemeKey ~= palKey then
                Theme:StyleButton(row.btnPrimary, "danger")
            end
            Theme:SetButtonText(row.btnPrimary, L["Leave"])
        elseif not item.isMe then
            row.btnPrimary:Show()
            if row.btnPrimary._scVariant ~= "default" or row.btnPrimary._scThemeKey ~= palKey then
                Theme:StyleButton(row.btnPrimary, "default")
            end
            Theme:SetButtonText(row.btnPrimary, L["Whisper"])
        else
            row.btnPrimary:Hide()
        end

        local compactRow = (row:GetWidth() or 700) < 520
        if compactRow then
            Theme:AutoFitButton(row.btnPrimary, 56, 10, 98)
        else
            Theme:AutoFitButton(row.btnPrimary, 72, 16, 124)
        end
        row.btnPrimary:ClearAllPoints()
        row.btnPrimary:SetPoint("RIGHT", -8, 0)

        local showQuickFlags = (panel._view == "recent" and not item.isMe)
        if row.btnQuickGood and row.btnQuickAvoid then
            row.btnQuickGood:SetShown(showQuickFlags)
            row.btnQuickAvoid:SetShown(showQuickFlags)
            if showQuickFlags then
                local isG = (meta and meta.flag == "GOOD") == true
                local isA = (meta and meta.flag == "AVOID") == true
                Theme:SetIconToggle(row.btnQuickGood, isG, { 0.25, 0.92, 0.45 })
                Theme:SetIconToggle(row.btnQuickAvoid, isA, { 0.98, 0.28, 0.28 })
            end
        end

        local leftTextX = showCls and 40 or 26
        row.nameText:ClearAllPoints()
        row.nameText:SetPoint("TOPLEFT", leftTextX, -6)
        row.subText:ClearAllPoints()
        row.subText:SetPoint("BOTTOMLEFT", leftTextX, 6)
        if showQuickFlags and row.btnQuickGood then
            row.nameText:SetPoint("RIGHT", row.btnQuickGood, "LEFT", -8, 0)
            row.subText:SetPoint("RIGHT", row.btnQuickGood, "LEFT", -8, 0)
        elseif row.btnPrimary:IsShown() then
            row.nameText:SetPoint("RIGHT", row.btnPrimary, "LEFT", -8, 0)
            row.subText:SetPoint("RIGHT", row.btnPrimary, "LEFT", -8, 0)
        else
            row.nameText:SetPoint("RIGHT", row, "RIGHT", -10, 0)
            row.subText:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        end
    end)
    scroll.container:SetPoint("TOPLEFT", 0, -2)
    scroll.container:SetPoint("BOTTOMRIGHT", 0, 0)

    function panel:RefreshTheme(skipRender)
        local p = Theme:GetPalette()
        if not self:IsShown() then
            self._lastThemeKey = nil
            return
        end
        if self._lastThemeKey == p.key then
            if not skipRender and scroll then
                scroll:Render()
            end
            return
        end
        self._lastThemeKey = p.key
        Theme:ApplyBackdrop(topCard, "surface", p)
        if compCard then
            Theme:ApplyBackdrop(compCard, "none", p)
            if compCard._bottomRule then
                local rc = p.surfaceBorder or p.windowBorder or { 0.45, 0.40, 0.30 }
                compCard._bottomRule:SetColorTexture(rc[1], rc[2], rc[3], 0.38)
            end
        end
        Theme:ApplyBackdrop(listCard, "none", p)
        Theme:StyleButton(btnView, "default")
        if self._groupViewChips then
            local wideChips = not (topCard._scCompact == true)
            for _, cb in ipairs(self._groupViewChips) do
                SyncGroupChipVisual(cb, wideChips, self._view == cb._viewId)
            end
        end
        Theme:StyleButton(btnReady, "default")
        Theme:StyleButton(btnAuditBuffs, "default")
        Theme:StyleButton(btnBroadcast, "primary")
        Theme:StyleButton(recentFilterBtn, "default")
        Theme:SetIconToggle(recentFilterBtn, self._recentFilter ~= "ALL", { 0.96, 0.76, 0.22 })
        if helpTop and helpTop.RefreshTheme then helpTop:RefreshTheme() end
        if self.runsView and self.runsView.RefreshTheme then
            self.runsView:RefreshTheme(skipRender)
        end
        if self.browseView and self.browseView.RefreshTheme then
            self.browseView:RefreshTheme(skipRender)
        end
        if self.raidGrid and self.raidGrid:IsShown() and ns.Group and ns.Group.GetCompositionAnalysis then
            UpdateRaidGridFrame(self, ns.Group:GetCompositionAnalysis())
        end
        if scroll then
            scroll:RefreshTheme()
            if not skipRender then
                scroll:Render()
            end
        end
    end

    panel:HookScript("OnShow", function()
        if panel._dirty or panel._lastThemeKey ~= Theme:GetPalette().key then
            panel:Refresh(false)
        end
    end)

    function panel:Refresh(resetScroll, isPassive)
        if not self:IsShown() then
            self._dirty = true
            return
        end
        self._dirty = false
        local p = Theme:GetPalette()
        self:RefreshTheme(true)
        local ch = ns.Group and ns.Group:GetChannelName()
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local canLead = ch and ((UnitIsGroupLeader and ns.Safe.Value(UnitIsGroupLeader("player"))) or (UnitIsGroupAssistant and ns.Safe.Value(UnitIsGroupAssistant("player"))))
        local counts = ns.Group and ns.Group:GetSummaryCounts() or { total = 0, TANK = 0, HEALER = 0, DAMAGER = 0 }
        local inRaidNow = Compat.IsInRaid and Compat.IsInRaid()
        local isRunsView = (self._view == "runs")
        local isBrowseView = (self._view == "browse")
        local runCount = (ns.Group and ns.Group.GetDungeonHistoryCount and ns.Group:GetDungeonHistoryCount()) or 0
        btnReady:SetShown(ch ~= nil and self._view == "current")
        btnReady:SetEnabled((not inCombat) and canLead == true)
        btnAuditBuffs:SetShown(ch ~= nil and self._view == "current")
        btnBroadcast:SetShown(self._view == "current" and (not inRaidNow) and (counts.total or 0) < 5)
        btnBroadcast:SetEnabled(not inCombat)
        if self._groupViewChips then
            local wideChips = not (topCard._scCompact == true)
            for _, cb in ipairs(self._groupViewChips) do
                SyncGroupChipVisual(cb, wideChips, self._view == cb._viewId)
            end
        end
        LayoutGroupTopBar()

        local showRecentSearch = (self._view == "recent")
        if recentSearch:IsShown() ~= showRecentSearch then
            recentSearch:SetShown(showRecentSearch)
        end
        if recentFilterBtn:IsShown() ~= showRecentSearch then
            recentFilterBtn:SetShown(showRecentSearch)
        end
        if showRecentSearch then
            Theme:SetIconToggle(recentFilterBtn, panel._recentFilter ~= "ALL", { 0.96, 0.76, 0.22 })
        end
        local recentTopY = showRecentSearch and -28 or -2
        if panel._lastScrollTopY ~= recentTopY then
            panel._lastScrollTopY = recentTopY
            scroll.container:ClearAllPoints()
            scroll.container:SetPoint("TOPLEFT", 0, recentTopY)
            scroll.container:SetPoint("BOTTOMRIGHT", 0, 0)
        end

        local instStat = (ns.Group and ns.Group.GetHourlyInstanceStatus and ns.Group:GetHourlyInstanceStatus()) or { used = 0, max = 5 }
        local comp = (ns.Group and ns.Group.GetCompositionAnalysis) and ns.Group:GetCompositionAnalysis() or nil
        if isRunsView or isBrowseView then
            if panel.compCard then panel.compCard:Hide() end
        else
            UpdateGroupCompCard(panel, comp, instStat)
        end
        local useCompTop = (panel.compCard and panel.compCard:IsShown()) and true or false
        if panel._lastListCardComp ~= useCompTop then
            panel._lastListCardComp = useCompTop
            listCard:ClearAllPoints()
            if useCompTop then
                listCard:SetPoint("TOPLEFT", panel.compCard, "BOTTOMLEFT", 0, -4)
            else
                listCard:SetPoint("TOPLEFT", topCard, "BOTTOMLEFT", 0, -4)
            end
            listCard:SetPoint("BOTTOMRIGHT", 0, 0)
        end

        local useRaidGrid = (self._view == "current") and (comp and comp.inRaid) and (self._raidLayout ~= "list")
        local showRaidGrid = (not isRunsView) and (not isBrowseView) and useRaidGrid
        if not (comp and comp.inRaid) then
            panel._raidSelectedMember = nil
        end
        if panel.raidToolbar then
            panel.raidToolbar:SetShown(showRaidGrid)
        end
        if panel.raidSelBanner and (not showRaidGrid) then
            panel.raidSelBanner:Hide()
        end
        if panel.raidGrid then
            panel.raidGrid:SetShown(showRaidGrid)
        end
        if panel.runsView then
            panel.runsView:SetShown(isRunsView)
        end
        if panel.browseView then
            panel.browseView:SetShown(isBrowseView)
        end
        scroll.container:SetShown((not isRunsView) and (not isBrowseView) and (not useRaidGrid))

        local instTag = "  ·  " .. L["Instances (1h): %d/%d"]:format(instStat.used or 0, instStat.max or 5)
        if isBrowseView then
            if ns.LFGFrameTab then
                if ns.LFGFrameTab.LoadSavedBrowseFilters then
                    ns.LFGFrameTab:LoadSavedBrowseFilters(false)
                end
                if not ns.LFGFrameTab._hasSearchedThisSession then
                    ns.LFGFrameTab._hasSearchedThisSession = true
                    if ns.LFGFrameTab.TriggerOfficialBrowseSearch then
                        ns.LFGFrameTab:TriggerOfficialBrowseSearch(false)
                    end
                end
            end
            titleLbl:SetText(L["Find Groups (LFG)"])
            local advCnt = (ns.LFG and ns.LFG.CountActiveAdvancedFilters) and ns.LFG:CountActiveAdvancedFilters() or 0
            local advStr = (advCnt > 0) and (" · " .. ((advCnt == 1) and L["1 filter"] or L["%d filters"]:format(advCnt))) or ""
            countLbl:SetText(L["Official LFG, Global Chat, Guild, Allies & Watchlist"] .. advStr .. instTag)
            countLbl:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            if panel.browseView and panel.browseView.Refresh then
                if isPassive and panel.browseView.IsHoverFrozen and panel.browseView:IsHoverFrozen() then
                    panel.browseView._deferredBrowseRefresh = true
                    if not (panel.browseView.lfgScroll and panel.browseView.lfgScroll.container and panel.browseView.lfgScroll.container:IsMouseOver()) then
                        if panel.browseView.ScheduleDeferredFlush then
                            panel.browseView:ScheduleDeferredFlush(0.8)
                        end
                    end
                    return
                end
                panel.browseView._deferredBrowseRefresh = false
                panel.browseView:Refresh(resetScroll, isPassive == true)
            end
            return
        elseif isRunsView then
            titleLbl:SetText(L["Dungeon & Raid Log"])
            countLbl:SetText(string.format("%s: %d%s", L["Recorded Runs"], runCount, instTag))
            countLbl:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            if panel.runsView and panel.runsView.Refresh then
                panel.runsView:Refresh(resetScroll)
            end
            return
        end
        local rQuery = showRecentSearch and (recentSearch:GetText() or "") or nil
        local rows, emptyText
        if self._view == "recent" then
            local allRecent = ns.Group and ns.Group:GetRecentCompanions(rQuery) or {}
            local onlineRecent = 0
            local filteredRecent = {}
            local rf = panel._recentFilter or "ALL"
            for _, rec in ipairs(allRecent) do
                local isOn = ResolveRecentCompanionPresence(rec)
                local passFilter = true
                if rf == "ONLINE" then
                    passFilter = isOn == true
                elseif rf == "FAV" then
                    passFilter = (Store and Store.IsSocialFavorite and Store:IsSocialFavorite(rec.lookupKey or rec.displayName)) == true
                elseif rf == "GOOD" or rf == "AVOID" then
                    local recMeta = Store and (Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(rec.lookupKey or rec.displayName) or Store:GetSocialMeta(rec.lookupKey or rec.displayName))
                    passFilter = (recMeta and recMeta.flag == rf) == true
                elseif rf == "TANK" or rf == "HEALER" or rf == "DAMAGER" then
                    passFilter = (rec.role == rf)
                end
                if passFilter then
                    if isOn then
                        onlineRecent = onlineRecent + 1
                    end
                    rec._isOnlineRecent = isOn
                    filteredRecent[#filteredRecent + 1] = rec
                end
            end
            table.sort(filteredRecent, function(a, b)
                local aOn = a._isOnlineRecent == true
                local bOn = b._isOnlineRecent == true
                if aOn ~= bOn then return aOn end
                local aSeen = tonumber(a.lastSeen) or 0
                local bSeen = tonumber(b.lastSeen) or 0
                if aSeen ~= bSeen then return aSeen > bSeen end
                return tostring(a.displayName or "") < tostring(b.displayName or "")
            end)
            titleLbl:SetText(L["Recent Companions"])
            countLbl:SetText(string.format("%s: %d  |cff3fb950(%d %s)|r%s", L["Recent Companions"], #filteredRecent, onlineRecent, L["Online"], instTag))
            rows = filteredRecent
            emptyText = (rQuery and rQuery ~= "" or rf ~= "ALL") and L["No matching players found."] or L["No recent companions recorded yet."]
        elseif ch then
            local rcTag = ""
            if ns.Group and ns.Group.readyCheckActive and ns.Group.GetReadyCheckProgress then
                local rOk, _, _, rTot = ns.Group:GetReadyCheckProgress()
                rcTag = "  |cffffd24d[" .. string.format(L["Ready Check: %d/%d"], rOk, rTot) .. "]|r"
            end
            titleLbl:SetText(L["Active Group"] .. "  |cff3fb950[" .. ch .. "]|r" .. rcTag)
            countLbl:SetText(string.format("%s: %d  (T:%d  H:%d  D:%d)%s", L["Members"], counts.total, counts.TANK, counts.HEALER, counts.DAMAGER, instTag))
            rows = ns.Group and ns.Group:GetMembers() or {}
            emptyText = L["Join a Party, Raid, or Instance group to track live members and roles."]
        else
            titleLbl:SetText(L["Not currently in a Party/Raid/Instance group"])
            countLbl:SetText(L["Switch to 'Recent Companions' to re-contact past instance teammates."] .. instTag)
            rows = ns.Group and ns.Group:GetMembers() or {}
            emptyText = L["Join a Party, Raid, or Instance group to track live members and roles."]
        end
        countLbl:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
        if useRaidGrid then
            UpdateRaidGridFrame(panel, comp)
        else
            scroll:SetData(rows, emptyText, resetScroll)
        end
    end

    local browseSyncQueued = false
    local browseSyncPassive = false
    local browseSyncToken = 0
    local function RunBrowseViewSync(expectedToken, wasPassive)
        if expectedToken ~= nil and expectedToken ~= browseSyncToken then
            return
        end
        browseSyncQueued = false
        browseSyncPassive = false
        if not (panel:IsShown() and panel._view == "browse" and panel.browseView and panel.browseView.Refresh) then
            return
        end
        if wasPassive and panel.browseView.IsHoverFrozen and panel.browseView:IsHoverFrozen() then
            panel.browseView._deferredBrowseRefresh = true
            if not (panel.browseView.lfgScroll and panel.browseView.lfgScroll.container and panel.browseView.lfgScroll.container:IsMouseOver()) then
                if panel.browseView.ScheduleDeferredFlush then
                    panel.browseView:ScheduleDeferredFlush(0.8)
                end
            end
            return
        end
        panel.browseView._deferredBrowseRefresh = false
        panel.browseView:Refresh(false, wasPassive == true)
    end
    local function QueueBrowseViewSync(isPassive)
        if not (panel:IsShown() and panel._view == "browse" and panel.browseView and panel.browseView.Refresh) then
            return
        end
        local nowT = GetTime and GetTime() or 0
        if panel.browseView._skipNextQueuedSyncAt and (nowT - panel.browseView._skipNextQueuedSyncAt) < 0.05 then
            return
        end
        if C_Timer and C_Timer.After then
            if browseSyncQueued then
                if isPassive or not browseSyncPassive then
                    return
                end
            end
            browseSyncQueued = true
            browseSyncPassive = (isPassive == true)
            browseSyncToken = browseSyncToken + 1
            local tok = browseSyncToken
            local passiveSnap = browseSyncPassive
            C_Timer.After(passiveSnap and 1.6 or 0.06, function()
                RunBrowseViewSync(tok, passiveSnap)
            end)
        else
            RunBrowseViewSync(nil, isPassive == true)
        end
    end
    ns:On("LFG_BROWSE_STATE_CHANGED", function() QueueBrowseViewSync(false) end)
    ns:On("CLAN_UPDATED", function() QueueBrowseViewSync(true) end)
    ns:On("SOCIAL_UPDATED", function() QueueBrowseViewSync(true) end)
    ns:On("GROUP_UPDATED", function() QueueBrowseViewSync(true) end)
    ns:On("SETTINGS_UPDATED", function()
        if panel:IsShown() and panel._view == "current" and panel.raidGrid and panel.raidGrid:IsShown() and ns.Group and ns.Group.GetCompositionAnalysis then
            UpdateRaidGridFrame(panel, ns.Group:GetCompositionAnalysis())
        end
    end)

    panel:RefreshTheme()
    return panel
end


--------------------------------------------------------------------------------
-- Conversations & Private Rooms Tab Panel
--------------------------------------------------------------------------------

local function ResolveWritableScheduleTarget(rawKey)
    if type(rawKey) ~= "string" or rawKey == "" then
        return "notes:self"
    end
    if rawKey == "mentions:radar" or rawKey == "ch:world" or rawKey == "ch:loot" or rawKey == "ch:sc" or rawKey == "ch:addons" then
        return "notes:self"
    end
    return rawKey
end

function SocialPanels:OpenNewDirectChatModal(opts)
    if self._openNewDirectChatModalImpl then
        return self:_openNewDirectChatModalImpl(opts)
    end
    LoadSocialModals(function()
        if SocialPanels._openNewDirectChatModalImpl then SocialPanels:_openNewDirectChatModalImpl(opts) end
    end, ":newChat")
end

local function OpenNewDirectChatModal(opts)
    return SocialPanels:OpenNewDirectChatModal(opts)
end

function SocialPanels:OpenAccountIgnoreModal(displayName, rawKey)
    if self._openAccountIgnoreModalImpl then
        return self:_openAccountIgnoreModalImpl(displayName, rawKey)
    end
    LoadSocialModals(function()
        if SocialPanels._openAccountIgnoreModalImpl then SocialPanels:_openAccountIgnoreModalImpl(displayName, rawKey) end
    end, ":acctIgnore")
end

function SocialPanels:OpenAddAvoidModal(displayName, rawKey)
    if self._openAddAvoidModalImpl then
        return self:_openAddAvoidModalImpl(displayName, rawKey)
    end
    LoadSocialModals(function()
        if SocialPanels._openAddAvoidModalImpl then SocialPanels:_openAddAvoidModalImpl(displayName, rawKey) end
    end, ":addAvoid")
end

function SocialPanels:OpenMentionKeywordsModal()
    if self._openMentionKeywordsModalImpl then
        return self:_openMentionKeywordsModalImpl()
    end
    LoadSocialModals(function()
        if SocialPanels._openMentionKeywordsModalImpl then SocialPanels:_openMentionKeywordsModalImpl() end
    end, ":mentionKw")
end

function SocialPanels:OpenFilteredChatModal()
    if self._openFilteredChatModalImpl then
        return self:_openFilteredChatModalImpl()
    end
    LoadSocialModals(function()
        if SocialPanels._openFilteredChatModalImpl then SocialPanels:_openFilteredChatModalImpl() end
    end, ":filteredChat")
end

function SocialPanels:OpenSnoozeMenu(anchorBtn, schedId)
    if self._openSnoozeMenuImpl then
        return self:_openSnoozeMenuImpl(anchorBtn, schedId)
    end
    LoadSocialModals(function()
        if SocialPanels._openSnoozeMenuImpl then SocialPanels:_openSnoozeMenuImpl(anchorBtn, schedId) end
    end, ":snoozeMenu")
end

function SocialPanels:OpenScheduleMessageModal(threadKey, initialText, editRecOrOpts)
    if self._openScheduleMessageModalImpl then
        return self:_openScheduleMessageModalImpl(threadKey, initialText, editRecOrOpts)
    end
    LoadSocialModals(function()
        if SocialPanels._openScheduleMessageModalImpl then SocialPanels:_openScheduleMessageModalImpl(threadKey, initialText, editRecOrOpts) end
    end, ":schedMsg")
end

function SocialPanels:OpenOfflineMailModal(targetName, threadKey, prefillBody)
    if self._openOfflineMailModalImpl then
        return self:_openOfflineMailModalImpl(targetName, threadKey, prefillBody)
    end
    LoadSocialModals(function()
        if SocialPanels._openOfflineMailModalImpl then SocialPanels:_openOfflineMailModalImpl(targetName, threadKey, prefillBody) end
    end, ":offlineMail")
end

function SocialPanels:OpenForwardMessageModal(srcThreadKey, msgIdx)
    if self._openForwardMessageModalImpl then
        return self:_openForwardMessageModalImpl(srcThreadKey, msgIdx)
    end
    LoadSocialModals(function()
        if SocialPanels._openForwardMessageModalImpl then SocialPanels:_openForwardMessageModalImpl(srcThreadKey, msgIdx) end
    end, ":fwdMsg")
end

function SocialPanels:OpenStarredMessagesModal(threadKeyFilter)
    if self._openStarredMessagesModalImpl then
        return self:_openStarredMessagesModalImpl(threadKeyFilter)
    end
    LoadSocialModals(function()
        if SocialPanels._openStarredMessagesModalImpl then SocialPanels:_openStarredMessagesModalImpl(threadKeyFilter) end
    end, ":starredMsg")
end

function SocialPanels:OpenCreateChecklistModal(threadKey)
    if self._openCreateChecklistModalImpl then
        return self:_openCreateChecklistModalImpl(threadKey)
    end
    LoadSocialModals(function()
        if SocialPanels._openCreateChecklistModalImpl then SocialPanels:_openCreateChecklistModalImpl(threadKey) end
    end, ":checklist")
end

function SocialPanels:OpenCreatePollModal(threadKey)
    if self._openCreatePollModalImpl then
        return self:_openCreatePollModalImpl(threadKey)
    end
    LoadSocialModals(function()
        if SocialPanels._openCreatePollModalImpl then SocialPanels:_openCreatePollModalImpl(threadKey) end
    end, ":poll")
end

function SocialPanels:OpenChatFolderModal(folderObj, initialThreadKey)
    if self._openChatFolderModalImpl then
        return self:_openChatFolderModalImpl(folderObj, initialThreadKey)
    end
    LoadSocialModals(function()
        if SocialPanels._openChatFolderModalImpl then SocialPanels:_openChatFolderModalImpl(folderObj, initialThreadKey) end
    end, ":chatFolder")
end


local function ResolveChatFavKey(item)
    if not item or (item.kind ~= "WHISPER" and item.kind ~= "BN_WHISPER") then
        return nil
    end
    local raw = nil
    if type(item.activeChar) == "string" and item.activeChar ~= "" and not item.activeChar:find("#", 1, true) then
        raw = item.activeChar
    elseif type(item.targetName) == "string" and item.targetName ~= "" and not item.targetName:find("#", 1, true) then
        raw = item.targetName
    elseif type(item.key) == "string" and item.key:sub(1, 2) == "w:" then
        raw = item.key:sub(3)
    end
    if not raw or raw == "" then
        return nil
    end
    local lk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(raw)
    return lk or raw:lower()
end

local function IsChatThreadOnline(item)
    if not item then return false end
    local k = item.kind
    if k == "NOTES" or k == "MENTIONS" or k == "ROOM" or k == "GUILD" or k == "OFFICER" or k == "ALLIANCE" or k == "PARTY" or k == "RAID" or k == "INSTANCE_CHAT" or k == "LOCAL_SAY" or k == "LOCAL_YELL" or k == "GENERAL" or k == "PUB_CHANNEL" then
        return true
    end
    local pres = (item.key and ns.Chat and ns.Chat.GetThreadPresenceStatus) and ns.Chat:GetThreadPresenceStatus(item.key) or nil
    if pres and pres.status ~= "unknown" and pres.status ~= "checking" then
        return pres.isOnline == true
    end
    local lk = ResolveChatFavKey(item)
    if lk and Store and Store.socialByLookup then
        local sRow = Store.socialByLookup[lk]
        if sRow and sRow.online == true then
            local bnetOnly = sRow.sources and sRow.sources.bnet == true and not sRow.sources.friend and not sRow.sources.guild
            if not bnetOnly or sRow.bnetState == "wow_forever" or sRow.bnetState == "wow_other" then
                return true
            end
        end
    end
    if item.bnetAccountID and Store and Store.socialDirectoryByKey then
        local bRow = Store.socialDirectoryByKey["bnet:" .. tostring(item.bnetAccountID)]
        if bRow and bRow.online == true and (bRow.bnetState == "wow_forever" or bRow.bnetState == "wow_other") then
            return true
        end
    end
    local grpTarget = item.activeChar or item.targetName or lk
    if grpTarget and Compat.IsInMyGroup and Compat.IsInMyGroup(grpTarget) then
        return true
    end
    if lk and ns.Watchlist and ns.Watchlist.GetEntry then
        local wl = ns.Watchlist:GetEntry(lk)
        if wl and wl.status == "online" then
            return true
        end
    end
    if lk and ns.Chat and ns.Chat.seenOnlineChars and ns.Chat.seenOnlineChars[lk]
        and (time() - ns.Chat.seenOnlineChars[lk]) <= 900
        and not (ns.Chat.sessionOfflineChars and ns.Chat.sessionOfflineChars[lk])
    then
        return true
    end
    return false
end

local function MatchesChatTypeFilter(item, filterId)
    if not item then return false end
    if filterId == "pinned" then
        return item.pinned == true
    elseif filterId == "favorites" then
        local fk = ResolveChatFavKey(item)
        return (fk and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(fk) == true) or false
    elseif filterId == "online" then
        return IsChatThreadOnline(item)
    elseif filterId == "offline" then
        return (item.kind == "WHISPER" or item.kind == "BN_WHISPER") and (not IsChatThreadOnline(item))
    elseif filterId == "scheduled" then
        return (item.scheduledCount or 0) > 0 or (item.dueScheduledCount or 0) > 0
    elseif filterId == "starred" then
        return (ns.Chat and ns.Chat.HasStarredInThread and ns.Chat:HasStarredInThread(item.key)) == true
    elseif filterId == "archived" then
        return item.archived == true
    elseif type(filterId) == "string" and filterId:sub(1, 7) == "folder:" then
        local fId = filterId:sub(8)
        return (ns.Chat and ns.Chat.IsThreadInFolder and ns.Chat:IsThreadInFolder(fId, item.key)) == true
    end
    return true
end

local function FilterChatThreadsByType(filterId, forceIncludeOffline, precomputedAll)
    local fId = filterId or "all"
    local isDerivedFromAll = (fId == "all" or fId == "pinned" or fId == "favorites" or fId == "online" or fId == "offline")
    local baseFilter = isDerivedFromAll and "all" or fId
    local raw = (isDerivedFromAll and type(precomputedAll) == "table") and precomputedAll
        or ((ns.Chat and ns.Chat.GetThreadsList) and ns.Chat:GetThreadsList(baseFilter) or {})
    local hideOff = (fId ~= "offline") and (fId ~= "archived") and (fId ~= "scheduled") and (fId ~= "starred")
        and (not (type(fId) == "string" and fId:sub(1, 7) == "folder:"))
        and (not forceIncludeOffline)
        and (ns.db and ns.db.settings and ns.db.settings.chatShowOffline == false)
    if fId == "all" and not hideOff then
        return raw
    end
    local out = {}
    for i = 1, #raw do
        local th = raw[i]
        if MatchesChatTypeFilter(th, fId) then
            local isDirectTh = (th.kind == "WHISPER" or th.kind == "BN_WHISPER")
            if (not hideOff) or (not isDirectTh) or IsChatThreadOnline(th) or ((th.unread or 0) > 0) then
                out[#out + 1] = th
            end
        end
    end
    return out
end

local function FindNewestUnreadThread(threads)
    local best = nil
    local bestAt = -1
    if type(threads) ~= "table" then return nil end
    for i = 1, #threads do
        local th = threads[i]
        if th and (not th.muted) and ((th.unread or 0) > 0) then
            local at = tonumber(th.lastAt) or 0
            if (not best) or at > bestAt then
                best = th
                bestAt = at
            end
        end
    end
    return best
end

local function MapChatKindToBadgeTone(kind)
    if kind == "PARTY" or kind == "RAID" or kind == "INSTANCE_CHAT" then
        return "party"
    elseif kind == "GUILD" or kind == "OFFICER" or kind == "ALLIANCE" then
        return "guild"
    elseif kind == "ROOM" or kind == "PUB_CHANNEL" or kind == "GENERAL" then
        return "room"
    end
    return "whisper"
end

local function ThreadMatchesFilterIdForUnread(th, fid)
    if fid == "all" or fid == "unread" then
        return true
    elseif fid == "pinned" then
        return th.pinned == true
    elseif fid == "favorites" then
        local fk = ResolveChatFavKey(th)
        return (fk and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(fk) == true) or false
    elseif fid == "online" then
        return IsChatThreadOnline(th)
    elseif fid == "offline" then
        return (th.kind == "WHISPER" or th.kind == "BN_WHISPER") and (not IsChatThreadOnline(th))
    elseif fid == "whispers" then
        return th.kind == "WHISPER" or th.kind == "BN_WHISPER" or th.kind == "NOTES"
    elseif fid == "guild" then
        return th.kind == "GUILD" or th.kind == "OFFICER"
    elseif fid == "group" then
        return th.kind == "PARTY" or th.kind == "RAID" or th.kind == "INSTANCE_CHAT"
    elseif fid == "alliance" then
        return th.kind == "ALLIANCE"
    elseif fid == "rooms" then
        return th.kind == "ROOM"
    elseif fid == "channels" then
        return th.kind == "ALLIANCE" or th.kind == "GENERAL" or th.kind == "PUB_CHANNEL" or th.kind == "LOCAL_SAY" or th.kind == "LOCAL_YELL"
    elseif fid == "mentions" then
        return th.kind == "MENTIONS" or th.hasMention == true
    end
    return false
end

local function CollectUnreadBadgeSummary(filterDefs, tonesBuf, seenBuf, byFilterBuf)
    local allThreads = FilterChatThreadsByType("all", true)
    local totalUnread = 0
    local tones = tonesBuf or {}
    if tonesBuf then wipe(tones) end
    local seenTones = seenBuf or {}
    if seenBuf then wipe(seenTones) end
    local byFilter = byFilterBuf or {}
    if byFilterBuf then wipe(byFilter) end
    if type(filterDefs) == "table" then
        for i = 1, #filterDefs do
            byFilter[filterDefs[i].id] = 0
        end
    end
    for i = 1, #allThreads do
        local th = allThreads[i]
        local u = (th and not th.muted) and (tonumber(th.unread) or 0) or 0
        if u > 0 then
            totalUnread = totalUnread + u
            local tone = MapChatKindToBadgeTone(th.kind)
            if not seenTones[tone] then
                seenTones[tone] = true
                tones[#tones + 1] = tone
            end
            if type(filterDefs) == "table" then
                for j = 1, #filterDefs do
                    local fid = filterDefs[j].id
                    if ThreadMatchesFilterIdForUnread(th, fid) then
                        byFilter[fid] = (byFilter[fid] or 0) + u
                    end
                end
            end
        end
    end
    return totalUnread, tones, byFilter, allThreads
end

local function SetupChatThreadDragReorder(threadsScroll, panel)
    local vp = threadsScroll and threadsScroll.viewport
    if not vp then return end

    local dropLine = CreateFrame("Frame", nil, vp)
    dropLine:SetHeight(2)
    dropLine:SetFrameLevel((vp:GetFrameLevel() or 1) + 25)
    dropLine:Hide()
    local lineTex = dropLine:CreateTexture(nil, "OVERLAY", nil, 7)
    lineTex:SetAllPoints()
    lineTex:SetColorTexture(1.0, 0.84, 0.24, 1.0)
    local leftDot = dropLine:CreateTexture(nil, "OVERLAY", nil, 7)
    leftDot:SetSize(6, 6)
    leftDot:SetPoint("LEFT", dropLine, "LEFT", -2, 0)
    leftDot:SetColorTexture(1.0, 0.84, 0.24, 1.0)

    local dragWatch = CreateFrame("Frame", nil, vp)
    dragWatch:Hide()

    local function UpdateDropTarget()
        if not panel._dragThreadKey then return end
        local _, curY = GetCursorPosition()
        local scale = (vp.GetEffectiveScale and vp:GetEffectiveScale()) or 1
        if scale <= 0 then scale = 1 end
        local cy = curY / scale

        local bestRow, bestDist, bestAfter = nil, nil, false
        for _, row in ipairs(threadsScroll.rows or {}) do
            local it = row._item
            if row:IsShown() and it and not it._isChatSectionHeader and it.pinned == true then
                local top = row:GetTop()
                local bot = row:GetBottom()
                if top and bot then
                    local mid = (top + bot) * 0.5
                    local dist = math.abs(cy - mid)
                    if not bestDist or dist < bestDist then
                        bestDist = dist
                        bestRow = row
                        bestAfter = (cy < mid)
                    end
                end
            end
        end

        if bestRow and bestRow._item then
            panel._dragDropTargetKey = bestRow._item.key
            panel._dragDropAfter = bestAfter
            dropLine:ClearAllPoints()
            if bestAfter then
                dropLine:SetPoint("LEFT", bestRow, "BOTTOMLEFT", 6, 0)
                dropLine:SetPoint("RIGHT", bestRow, "BOTTOMRIGHT", -6, 0)
            else
                dropLine:SetPoint("LEFT", bestRow, "TOPLEFT", 6, 0)
                dropLine:SetPoint("RIGHT", bestRow, "TOPRIGHT", -6, 0)
            end
            dropLine:SetFrameLevel((bestRow:GetFrameLevel() or 2) + 8)
            dropLine:Show()
        else
            panel._dragDropTargetKey = nil
            dropLine:Hide()
        end
    end

    function panel._EndPinnedDrag()
        dragWatch:SetScript("OnUpdate", nil)
        dragWatch:Hide()
        dropLine:Hide()
        local srcKey = panel._dragThreadKey
        local tgtKey = panel._dragDropTargetKey
        local insAfter = panel._dragDropAfter == true
        panel._dragThreadKey = nil
        panel._dragDropTargetKey = nil
        panel._dragDropAfter = false
        panel._justDraggedAt = (GetTime and GetTime()) or 0
        if srcKey and tgtKey and srcKey ~= tgtKey and ns.Chat and ns.Chat.MovePinnedThread then
            ns.Chat:MovePinnedThread(srcKey, tgtKey, insAfter)
        elseif panel.Refresh then
            panel:Refresh(false)
        end
    end

    function panel._BeginPinnedDrag(row)
        if not (row and row._item and row._item.pinned == true and not row._item._isChatSectionHeader) then
            return
        end
        panel._dragThreadKey = row._item.key
        panel._dragDropTargetKey = nil
        panel._dragDropAfter = false
        UpdateDropTarget()
        if not dragWatch._scPinOnUpdateFn then
            dragWatch._scPinOnUpdateFn = function()
                if not panel._dragThreadKey then
                    dragWatch:SetScript("OnUpdate", nil)
                    dragWatch:Hide()
                    dropLine:Hide()
                    return
                end
                if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                    panel._EndPinnedDrag()
                    return
                end
                UpdateDropTarget()
            end
        end
        dragWatch:Show()
        dragWatch:SetScript("OnUpdate", dragWatch._scPinOnUpdateFn)
    end
end

function SocialPanels:CreateChatPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel._filter = "all"
    panel._compactHideThreads = false

    local topBar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    topBar:SetPoint("TOPLEFT", 0, 0)
    topBar:SetPoint("TOPRIGHT", 0, 0)
    topBar:SetHeight(28)
    local topRule = topBar:CreateTexture(nil, "ARTWORK", nil, 1)
    topRule:SetHeight(1)
    topRule:SetPoint("BOTTOMLEFT", topBar, "BOTTOMLEFT", 0, 0)
    topRule:SetPoint("BOTTOMRIGHT", topBar, "BOTTOMRIGHT", 0, 0)
    topRule:SetColorTexture(0.45, 0.40, 0.30, 0.40)
    topBar._bottomRule = topRule
    panel.topBar = topBar

    local filterDefs = {
        { id = "all", label = L["All"] },
        { id = "unread", label = L["Unread"] },
        { id = "pinned", label = L["Pinned"] },
        { id = "favorites", label = L["Favorites"] },
        { id = "online", label = L["Online"] },
        { id = "offline", label = L["Offline"] },
        { id = "whispers", label = L["Whispers"] },
        { id = "guild", label = L["Guild"] },
        { id = "group", label = L["Group"] },
        { id = "alliance", label = L["Alliance"] },
        { id = "rooms", label = L["Rooms"] },
        { id = "channels", label = L["Channels"] },
        { id = "mentions", label = L["Mentions"] },
        { id = "scheduled", label = L["Scheduled"] },
        { id = "starred", label = L["Starred"] },
        { id = "archived", label = L["Archived"] },
    }
    local function GetFilterLabel(id)
        for _, def in ipairs(filterDefs) do
            if def.id == id then return def.label end
        end
        if type(id) == "string" and id:sub(1, 7) == "folder:" and ns.Chat and ns.Chat.GetChatFolders then
            local fId = id:sub(8)
            for _, fObj in ipairs(ns.Chat:GetChatFolders()) do
                if fObj.id == fId then
                    return fObj.name
                end
            end
        end
        return L["All"]
    end

    local btnFilterMenu = Theme:CreateButton(topBar, 114, 22, L["All"], "default")
    local dropArrow = btnFilterMenu:CreateTexture(nil, "OVERLAY")
    dropArrow:SetSize(13, 13)
    dropArrow:SetPoint("RIGHT", btnFilterMenu, "RIGHT", -5, 0)
    dropArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    dropArrow:SetTexCoord(0.18, 0.82, 0.18, 0.82)
    dropArrow:SetVertexColor(0.96, 0.80, 0.34, 1)
    btnFilterMenu._dropArrow = dropArrow
    if btnFilterMenu.label then
        btnFilterMenu.label:ClearAllPoints()
        btnFilterMenu.label:SetPoint("LEFT", btnFilterMenu, "LEFT", 8, 0)
        btnFilterMenu.label:SetPoint("RIGHT", dropArrow, "LEFT", -4, 0)
        btnFilterMenu.label:SetJustifyH("LEFT")
        btnFilterMenu.label:SetWordWrap(false)
    end

    local filterUnreadBadge = Theme:CreateCounterBadge(topBar, {
        height = 19,
        maxNum = 99,
        haloAlpha = 0.50,
        minFontSize = 13,
        maxFontSize = 16,
    })
    filterUnreadBadge:SetPoint("CENTER", btnFilterMenu, "TOPRIGHT", -2, -1)
    filterUnreadBadge:SetFrameLevel((btnFilterMenu:GetFrameLevel() or 8) + 12)
    filterUnreadBadge:Hide()
    panel._filterUnreadBadge = filterUnreadBadge

    local btnFilterUnreadHit = CreateFrame("Button", nil, topBar)
    btnFilterUnreadHit:SetPoint("CENTER", filterUnreadBadge, "CENTER", 0, 0)
    btnFilterUnreadHit:SetSize(22, 22)
    btnFilterUnreadHit:SetFrameLevel((filterUnreadBadge:GetFrameLevel() or 20) + 4)
    btnFilterUnreadHit:Hide()

    local function OpenNewestUnreadForFilter(targetFilter)
        local fId = targetFilter or panel._filter or "all"
        local list = FilterChatThreadsByType(fId, true)
        local best = FindNewestUnreadThread(list)
        local chosenFilter = fId
        if not best and fId ~= "all" and targetFilter == nil then
            list = FilterChatThreadsByType("all", true)
            best = FindNewestUnreadThread(list)
            if best then
                chosenFilter = "all"
            end
        end
        panel._filter = chosenFilter
        if best and ns.Chat and ns.Chat.SetActiveThread then
            ns.Chat:SetActiveThread(best.key, false)
        elseif list[1] and ns.Chat and ns.Chat.SetActiveThread then
            local activeKey = ns.Chat.activeThreadKey
            local foundActive = false
            for i = 1, #list do
                if list[i].key == activeKey then
                    foundActive = true
                    break
                end
            end
            if not foundActive then
                ns.Chat:SetActiveThread(list[1].key, false)
            end
        end
        panel:Refresh(true)
    end

    local function SyncFilterDropdownVisual()
        local lbl = GetFilterLabel(panel._filter)
        Theme:SetButtonText(btnFilterMenu, lbl)
        local tw = 44
        if btnFilterMenu.label then
            tw = (btnFilterMenu.label.GetUnboundedStringWidth and btnFilterMenu.label:GetUnboundedStringWidth())
                or (btnFilterMenu.label.GetStringWidth and btnFilterMenu.label:GetStringWidth()) or 44
        end
        local wantW = math.max(92, math.min(168, math.ceil(tw + 30)))
        if math.abs((btnFilterMenu:GetWidth() or 0) - wantW) >= 1 then
            btnFilterMenu:SetWidth(wantW)
        end
        btnFilterMenu._scAutoFitW = wantW
        if btnFilterMenu._dropArrow then
            if panel._filter ~= "all" then
                btnFilterMenu._dropArrow:SetVertexColor(0.98, 0.80, 0.24, 1)
            else
                btnFilterMenu._dropArrow:SetVertexColor(0.84, 0.88, 0.94, 0.95)
            end
        end
        Theme:SetButtonActive(btnFilterMenu, panel._filter ~= "all", "default")
    end

    btnFilterMenu:SetPoint("TOPLEFT", topBar, "TOPLEFT", 2, -2)
    btnFilterMenu:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btnFilterMenu:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local totalUnread = panel._lastTotalUnread or 0
        GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOMLEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(string.format(L["Filter: %s"], GetFilterLabel(panel._filter)), 1, 0.85, 0.28)
        GameTooltip:AddLine(L["Conversation Type"], 0.82, 0.88, 0.96, true)
        if totalUnread > 0 then
            GameTooltip:AddLine((totalUnread == 1) and L["Click badge: open next unread conversation (1 remaining)"] or string.format(L["Click badge: open next unread conversation (%d remaining)"], totalUnread), 0.35, 0.95, 0.55, true)
        end
        GameTooltip:Show()
    end)
    btnFilterMenu:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    btnFilterMenu:SetScript("OnClick", function(self, mouseBtn)
        if mouseBtn == "RightButton" and (panel._lastTotalUnread or 0) > 0 then
            OpenNewestUnreadForFilter(nil)
            return
        end
        if MenuUtil and MenuUtil.CreateContextMenu then
            local totalU, _, byFilter = CollectUnreadBadgeSummary(filterDefs)
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateTitle(L["Conversation Type"])
                if totalU > 0 then
                    root:CreateButton("|cff47ef66" .. string.format(L["Open latest unread (%d)"], totalU) .. "|r", function()
                        OpenNewestUnreadForFilter(nil)
                    end)
                    root:CreateDivider()
                end
                local showGuildChatFilt = (not Compat or not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("clan")
                    or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("clan"))
                for _, def in ipairs(filterDefs) do
                    if (def.id ~= "guild" and def.id ~= "alliance") or showGuildChatFilt then
                        local uCnt = byFilter[def.id] or 0
                        local optText = (uCnt > 0 and def.id ~= "unread")
                            and (def.label .. " |cff47ef66(" .. tostring(uCnt) .. ")|r")
                            or def.label
                        root:CreateRadio(optText, function()
    return panel._filter == def.id
                        end, function()
                            OpenNewestUnreadForFilter(def.id)
                        end)
                    end
                end
                if ns.Chat and ns.Chat.GetChatFolders then
                    local folders = ns.Chat:GetChatFolders()
                    root:CreateDivider()
                    root:CreateTitle(L["Chat Folders"])
                    for _, fObj in ipairs(folders) do
                        local fFilterId = "folder:" .. fObj.id
                        root:CreateRadio(fObj.name, function()
    return panel._filter == fFilterId
                        end, function()
                            OpenNewestUnreadForFilter(fFilterId)
                        end)
                    end
                    root:CreateButton("+ " .. L["New Chat Folder..."], function()
                        SocialPanels:OpenChatFolderModal(nil)
                    end)
                    if #folders > 0 then
                        local editSub = root:CreateButton(L["Rename Chat Folder"] .. " / " .. L["Delete"])
                        for _, fObj in ipairs(folders) do
                            local targetFolder = fObj
                            editSub:CreateButton(targetFolder.name, function()
                                SocialPanels:OpenChatFolderModal(targetFolder)
                            end)
                        end
                    end
                end
                root:CreateDivider()
                root:CreateCheckbox(L["Show Offline"], function()
                    return not (ns.db and ns.db.settings and ns.db.settings.chatShowOffline == false)
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.chatShowOffline = (ns.db.settings.chatShowOffline == false)
                    end
                    panel:Refresh(true)
                end)
            end)
        else
            local idx = 1
            for i, def in ipairs(filterDefs) do
                if def.id == panel._filter then
                    idx = (i % #filterDefs) + 1
                    break
                end
            end
            OpenNewestUnreadForFilter(filterDefs[idx].id)
        end
    end)

    btnFilterUnreadHit:SetScript("OnClick", function()
        OpenNewestUnreadForFilter(nil)
    end)
    btnFilterUnreadHit:SetScript("OnEnter", function(selfHit)
        if not GameTooltip then return end
        local n = panel._lastTotalUnread or 0
        if n <= 0 then return end
        GameTooltip:SetOwner(selfHit, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Unread"] .. " (" .. tostring(n) .. ")", 0.35, 0.95, 0.55)
        GameTooltip:AddLine((n == 1) and L["Click badge: open next unread conversation (1 remaining)"] or string.format(L["Click badge: open next unread conversation (%d remaining)"], n), 0.92, 0.94, 0.98, true)
        GameTooltip:Show()
    end)
    btnFilterUnreadHit:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local btnChatOffline = Theme:CreateButton(topBar, 24, 22, "", "default")
    Theme:ApplyOnlineOfflineOrb(btnChatOffline, not (ns.db and ns.db.settings and ns.db.settings.chatShowOffline == false), 24, 22)
    btnChatOffline:SetPoint("LEFT", btnFilterMenu, "RIGHT", 10, 0)
    btnChatOffline:SetScript("OnClick", function()
        if ns.db and ns.db.settings then
            ns.db.settings.chatShowOffline = (ns.db.settings.chatShowOffline == false)
        end
        panel:Refresh(true)
    end)
    btnChatOffline:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local showOff = not (ns.db and ns.db.settings and ns.db.settings.chatShowOffline == false)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(showOff and L["Showing Offline"] or L["Show Offline"], 1, 0.9, 0.55)
        GameTooltip:AddLine(L["Click to show offline players"], 0.88, 0.91, 0.95, true)
        GameTooltip:AddLine(L["Green = Online Only · Red = Showing Offline"], 0.65, 0.75, 0.85, true)
        GameTooltip:Show()
    end)
    btnChatOffline:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    panel.btnChatOffline = btnChatOffline

    local btnUnreadQuick = Theme:CreateButton(topBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(btnUnreadQuick, 24, 22, "Interface\\AddOns\\SocialCentral\\Media\\bell-on", {
        size = 14,
        toggle = true,
        active = false,
        activeColor = { 1.0, 0.40, 0.35 },
        tooltipFn = function(selfBtn)
            local n = selfBtn._unreadCount or 0
            local t = L["Unread"] .. (n > 0 and (" (" .. tostring(n) .. ")") or "")
            local d = (n > 0) and ((n == 1) and L["Click badge: open next unread conversation (1 remaining)"] or string.format(L["Click badge: open next unread conversation (%d remaining)"], n))
                or L["Show all conversations"]
            return t, d
        end,
    })
    btnUnreadQuick:SetPoint("LEFT", btnChatOffline, "RIGHT", 4, 0)
    btnUnreadQuick:SetScript("OnClick", function()
        if (panel._lastTotalUnread or 0) > 0 then
            OpenNewestUnreadForFilter(nil)
        else
            panel._filter = (panel._filter == "unread") and "all" or "unread"
            panel:Refresh(true)
        end
    end)
    btnUnreadQuick:Hide()

    local helpTop = AddHelp(
        topBar,
        topBar,
        L["Help: Conversations & Private Rooms"],
        L["Collects whispers, Battle.net chats, group/guild tabs, and Addon Private Chat Rooms (SCentral1) in one view without storing BattleTags or Real IDs."],
        L["Private Rooms send directly to invited friends via addon packets. Click the green New Chat icon to browse Friends, Guildmates, and discovered SocialCentral [SC] users — or type any same-realm/same-faction character name to start chatting immediately."],
        "TOPRIGHT",
        "TOPRIGHT",
        -8,
        -8,
        {
            key = "conversations_help",
            guideTopic = "conversations",
            target = topBar,
            moreInfoLabel = L["Explore more window parts >"],
            detailBackLabel = L["< Back to summary"],
            steps = {
                {
                    title = L["Conversation Type"],
                    tag = "1/4 · " .. L["Filters"],
                    text = L["Filter All, Unread, Whispers, Guild, Group, Private Rooms, Scheduled, Starred, Archived, or your Custom Chat Folders."],
                    target = btnFilterMenu,
                },
                {
                    title = L["Conversation List"],
                    tag = "2/4 · " .. L["Threads"],
                    text = L["Pick any chat or Personal Notes on the left! Live dots track Online, AFK, DND, or Offline friends, and right-clicking lets you pin, reorder, mute, or file conversations into Custom Folders."],
                    target = function()
                        return (panel._leftCard and panel._leftCard:IsShown() and panel._leftCard) or panel._rightCard or panel
                    end,
                },
                {
                    title = L["Help: Conversations & Private Rooms"],
                    tag = "3/4 · " .. L["Messages"],
                    text = L["Read clean history in Official WoW inline lines, Inline Modern, or Speech Bubbles (switch anytime in Manage -> Chat Design). Double-click any message to quote reply, right-click for reactions or pins, or click 'Lv.?' to inspect unknown senders via safe /who."],
                    target = function() return panel._rightCard or panel end,
                },
                {
                    title = L["Safe Chat Composer"],
                    tag = "4/4 · " .. L["Send"],
                    text = L["Press Enter to reply in whispers or Rooms, type '/' or '@' for smart autocomplete, or right-click Send for silent mode. Drafts save per tab and channel without grabbing keys until you click or press Enter!"],
                    target = function() return panel._composer or panel end,
                },
            },
            detailSteps = {
                {
                    title = L["Type Filter, Offline Visibility & Unread Jump"],
                    tag = "1/6 · " .. L["Top Bar"],
                    text = L["Use the filter dropdown to isolate Unread, Whispers, Guild, Group, Rooms, Scheduled, Starred, Archived, or your Custom Chat Folders. Toggle Offline hiding or click the Unread quick button whenever hidden chats have waiting messages."],
                    target = function()
                        local t = { btnFilterMenu, btnChatOffline }
                        if btnUnreadQuick and btnUnreadQuick:IsShown() then
                            t[#t + 1] = btnUnreadQuick
                        end
                        return t
                    end,
                },
                {
                    title = L["Manage Menu & Conversation List"],
                    tag = "2/6 · " .. L["Threads"],
                    text = L["Manage lets you switch Chat Design (Official WoW, Inline Modern, Speech Bubbles), filter or mark all read, or open Starred and Archived items. Below, search threads or pick any chat from the sidebar (Personal Notes stays pinned at top; right-click for per-chat options and folders)."],
                    target = function()
                        local t = {}
                        if panel._btnManageMenu then
                            t[#t + 1] = panel._btnManageMenu
                        end
                        t[#t + 1] = (panel._leftCard and panel._leftCard:IsShown()) and panel._leftCard or panel._rightCard or panel
                        return t
                    end,
                },
                {
                    title = L["Header Identity, Character Filter & Notes Tools"],
                    tag = "3/6 · " .. L["Chat Header"],
                    text = L["Shows the active conversation's portrait, live presence badge, Lv.? lookup button, character history filter ('This char' or alts), and tab filters for General (Clean Players Only vs NPCs), Loot, [SC], and World. Empty or filtered tabs also include direct clickable links in the chat area to reveal messages or switch characters. Personal Notes shows quick reminder and clear tools here."],
                    target = function()
                        local cw = panel._cw
                        local t = {}
                        local candidates = {
                            cw and cw.hdrIcoRim or nil,
                            cw and cw.btnTargetCard or nil,
                            cw and cw.btnTargetWho or nil,
                            cw and cw.btnPinLoc or nil,
                            panel.btnCharHistory,
                            panel.btnGenFilter,
                            panel.btnWorldFilter,
                            panel.btnNewReminder,
                            panel.btnClearNotes,
                        }
                        for _, w in ipairs(candidates) do
                            if w and w.IsShown and w:IsShown() then
                                t[#t + 1] = w
                            end
                        end
                        return (#t > 0) and t or ((cw and cw.rightHdr) or panel._rightCard or panel)
                    end,
                },
                {
                    title = L["Quick Reply Pop-Out, Mute & Thread Actions"],
                    tag = "4/6 · " .. L["Actions"],
                    text = L["Pop the active chat into floating SC Chat, mute alerts, invite or leave Private Rooms, or click Thread Actions (...) for Scheduled messages, Disappearing Messages, Checklists/Polls, Chat Folders, Archive, Watchlist, and Copy."],
                    target = function()
                        local cw = panel._cw
                        local t = {}
                        local candidates = {
                            cw and cw.btnQuickReply or nil,
                            cw and cw.btnMuteThread or nil,
                            cw and cw.btnRoomInvite or nil,
                            cw and cw.btnLeaveRoom or nil,
                            cw and cw.btnThreadActions or nil,
                            panel.btnMentionCfg,
                        }
                        for _, w in ipairs(candidates) do
                            if w and w.IsShown and w:IsShown() then
                                t[#t + 1] = w
                            end
                        end
                        return (#t > 0) and t or ((cw and cw.rightHdr) or panel._rightCard or panel)
                    end,
                },
                {
                    title = L["Pinned Banner, Sticky Header & Message Stream"],
                    tag = "5/6 · " .. L["Messages"],
                    text = L["Cycle pinned messages from the top banner, click the Sticky group/day bar to jump straight to that block's start, double-click any line or bubble to quote reply, right-click for reactions and actions, and use the bottom pill to return after scrolling up."],
                    target = function()
                        local cw = panel._cw
                        local t = {}
                        local candidates = {
                            cw and cw.pinnedBanner or nil,
                            cw and cw.msgFrame or nil,
                            cw and cw.msgScrollTrack or nil,
                            cw and cw.btnScrollBottom or nil,
                        }
                        for _, w in ipairs(candidates) do
                            if w and w.IsShown and w:IsShown() then
                                t[#t + 1] = w
                            end
                        end
                        return (#t > 0) and t or (panel._rightCard or panel)
                    end,
                },
                {
                    title = L["Composer, Silent Send & Persistent Drafts"],
                    tag = "6/6 · " .. L["Send"],
                    text = L["Type '/' (including /schedule) or '@' mentions, use Right-Click Send (or '/sil') for silent whisper delivery, Shift+Click links safely, and Alt+Up/Down for sent history. Your drafts are saved separately per tab AND per channel mode, shared live with SC Chat, and survive /reload and logouts without stealing focus on login."],
                    target = function()
                        return (panel._cw and panel._cw.composer) or panel._composer or panel
                    end,
                },
            },
        }
    )
    panel._scHelpBtn = helpTop

    local OpenDeleteThreadModal

    local btnManageMenu = Theme:CreateButton(topBar, 24, 22, "", "default")
    panel._btnManageMenu = btnManageMenu
    do
        local layer = btnManageMenu._textLayer or btnManageMenu
        local ico = layer:CreateTexture(nil, "OVERLAY", nil, 2)
        ico:SetSize(16, 16)
        ico:SetPoint("CENTER")
        ico:SetTexture("Interface\\Buttons\\UI-OptionsButton")
        btnManageMenu.ico = ico
    end
    btnManageMenu:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Manage Conversations"], 1, 0.9, 0.55, true)
        GameTooltip:AddLine(L["Mark all conversations read, open Personal Notes, or clear/delete the active conversation."], 0.85, 0.88, 0.94, true)
        GameTooltip:Show()
    end)
    btnManageMenu:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    btnManageMenu:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu and ns.Chat) then
            if ns.Chat then ns.Chat:MarkAllRead() end
            return
        end
        local activeKey = ns.Chat.activeThreadKey
        local activeThread = activeKey and ns.Chat.threads and ns.Chat.threads[activeKey]
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["Manage Conversations"])
            local styleSub = root:CreateButton(L["Chat Design"])
            if styleSub then
                local addStyleRadio = styleSub.CreateRadio or styleSub.CreateCheckbox
                local styleOpts = {
                    { id = "official", label = L["Official WoW (Minimalist)"] },
                    { id = "compact", label = L["Inline Modern"] },
                    { id = "bubbles", label = L["Speech Bubbles"] },
                }
                for _, sOpt in ipairs(styleOpts) do
                    if addStyleRadio then
                        addStyleRadio(styleSub, sOpt.label, function()
                            return (Theme.GetChatVisualStyle and Theme:GetChatVisualStyle() or "official") == sOpt.id
                        end, function()
                            if Theme.SetChatVisualStyle then
                                Theme:SetChatVisualStyle(sOpt.id)
                            elseif ns.db and ns.db.settings then
                                ns.db.settings.chatVisualStyle = sOpt.id
                                ns:Emit("CHAT_UPDATED")
                            end
                            panel:Refresh(true)
                        end)
                    else
                        styleSub:CreateButton(sOpt.label, function()
                            if Theme.SetChatVisualStyle then
                                Theme:SetChatVisualStyle(sOpt.id)
                            end
                            panel:Refresh(true)
                        end)
                    end
                end
            end
            root:CreateButton(L["Mark All Read"], function()
                ns.Chat:MarkAllRead()
            end)
            root:CreateButton(L["Personal Notes (You)"], function()
                if ns.Chat.EnsurePersonalNotesThread then
                    local nt = ns.Chat:EnsurePersonalNotesThread()
                    if nt then
                        ns.Chat:SetActiveThread(nt.key, false)
                        ns:Emit("CHAT_UPDATED")
                    end
                end
            end)
            root:CreateButton(L["Scheduled Messages & Reminders..."], function()
                SocialPanels:OpenScheduleMessageModal(activeKey)
            end)
            local starMenuIco = (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12)) or ""
            root:CreateButton(starMenuIco .. L["Starred Messages..."], function()
                SocialPanels:OpenStarredMessagesModal(nil)
            end)
            root:CreateButton(L["Mentions & Keywords Radar..."], function()
                SocialPanels:OpenMentionKeywordsModal()
            end)
            local filtCnt = (ns.Chat.GetFilteredChatCount and ns.Chat:GetFilteredChatCount()) or 0
            local filtLbl = (filtCnt > 0) and (L["Filtered Chat Log"] .. " (" .. filtCnt .. ")") or L["Filtered Chat Log"]
            root:CreateButton(filtLbl, function()
                SocialPanels:OpenFilteredChatModal()
            end)
            root:CreateButton(L["Account Ignore..."], function()
                SocialPanels:OpenAccountIgnoreModal()
            end)
            if activeKey and activeThread then
                local hasMsgs = type(activeThread.messages) == "table" and #activeThread.messages > 0
                local canDel = ns.Chat.CanDeleteThread and ns.Chat:CanDeleteThread(activeKey) and OpenDeleteThreadModal
                if hasMsgs or canDel then
                    root:CreateDivider()
                end
                if hasMsgs then
                    root:CreateButton(L["Clear Active Chat"], function()
                        local targetKey = activeKey
                        local title = activeThread.title or activeKey
                        if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                            if activeThread.kind == "ROOM" then
                                title = L["Private Room"]
                            elseif (activeThread.kind == "BN_WHISPER" or tostring(title):find("#", 1, true))
                                and Compat.MaskStreamerBNetName
                            then
                                title = Compat.MaskStreamerBNetName(title)
                            end
                        end
                        local msg = L["Are you sure you want to clear all messages in '%s'?"]:format(title)
                        if ns.UI and ns.UI.OpenConfirmModal then
                            ns.UI:OpenConfirmModal({
                                title = L["Clear Active Chat"],
                                message = msg,
                                confirmText = L["Clear"],
                                onConfirm = function()
                                    if ns.Chat and ns.Chat.ClearHistory then
                                        ns.Chat:ClearHistory(targetKey)
                                    end
                                end,
                            })
                        elseif ns.Chat and ns.Chat.ClearHistory then
                            ns.Chat:ClearHistory(targetKey)
                        end
                    end)
                end
                if canDel then
                    root:CreateButton("|cfff54747" .. L["Delete Conversation"] .. "|r", function()
                        OpenDeleteThreadModal(activeKey, activeThread.title or activeKey)
                    end)
                end
            end
        end)
    end)

    local btnRoomMenu = Theme:CreateButton(topBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(btnRoomMenu, 24, 22, "Interface\\AddOns\\SocialCentral\\Media\\toast-party", {
        size = 16,
        color = { 0.62, 0.84, 1.0 },
        title = L["+ Room"],
        desc = L["Create a Private Addon Room for synced group or friend chats."],
    })
    btnRoomMenu:SetScript("OnClick", OpenCreateRoomModal)

    local btnNewChat = Theme:CreateButton(topBar, 24, 22, "", "primary")
    Theme:ConfigureIconButton(btnNewChat, 24, 22, "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", {
        size = 16,
        color = { 0.45, 0.95, 0.55 },
        title = L["New 1-on-1 / [SC] Chat"],
        desc = L["Talk with any friend, guildmate, target, discovered SocialCentral [SC] user, or typed character name on your realm/faction — even if not a friend, guildmate, or nearby."],
    })
    btnNewChat:SetScript("OnClick", OpenNewDirectChatModal)

    local btnAskChromie = Theme:CreateButton(topBar, 102, 22, "   " .. L["Ask Chromie"], "default")
    local askIco = (btnAskChromie._textLayer or btnAskChromie):CreateTexture(nil, "OVERLAY", nil, 2)
    askIco:SetSize(14, 14)
    askIco:SetPoint("LEFT", btnAskChromie, "LEFT", 6, 0)
    askIco:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_02")
    askIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btnAskChromie._cIco = askIco
    btnAskChromie:SetScript("OnClick", function()
        if GameTooltip then GameTooltip:Hide() end
        if ns and ns.OpenChromieGuide then
            ns:OpenChromieGuide("conversations")
        end
    end)
    btnAskChromie:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Ask Chromie (Encyclopedia)"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Open Chromie's dedicated Q&A chat to ask anything about SocialCentral (/sc ask)."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    btnAskChromie:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    btnAskChromie:SetShown((not Theme.IsChromieAddonEnabled) or Theme:IsChromieAddonEnabled())

    local function ReflowChatTopBar(arg1, arg2)
        local widthHint = (type(arg1) == "number" and arg1)
            or (type(arg2) == "number" and arg2)
            or nil
        local topW = math.floor(((widthHint and widthHint > 40 and widthHint) or topBar:GetWidth() or panel:GetWidth() or 500) + 0.5)
        local compactTop = topBar._scCompactTop and (topW < 498) or (topW < 482)
        if topBar._scCompactTop == nil then
            compactTop = (topW < 490)
        end
        topBar._scCompactTop = compactTop
        local showUnread = btnUnreadQuick:IsShown()

        local showAsk = (not Theme.IsChromieAddonEnabled) or Theme:IsChromieAddonEnabled()
        btnAskChromie:SetShown(showAsk)
        local bwAsk = 0
        if showAsk then
            if compactTop then
                Theme:SetButtonText(btnAskChromie, "")
                btnAskChromie._scAutoFit = false
                btnAskChromie:SetSize(24, 22)
                Theme:StyleButton(btnAskChromie, "default")
                btnAskChromie._cIco:SetSize(15, 15)
                btnAskChromie._cIco:ClearAllPoints()
                btnAskChromie._cIco:SetPoint("CENTER", btnAskChromie, "CENTER", 0, 0)
                bwAsk = 24
            else
                Theme:SetButtonText(btnAskChromie, "   " .. L["Ask Chromie"])
                Theme:StyleButton(btnAskChromie, "default")
                bwAsk = math.floor((Theme:AutoFitButton(btnAskChromie, 86, 12, 136) or 98) + 0.5)
                btnAskChromie:SetHeight(22)
                btnAskChromie._cIco:SetSize(14, 14)
                btnAskChromie._cIco:ClearAllPoints()
                btnAskChromie._cIco:SetPoint("LEFT", btnAskChromie, "LEFT", 6, 0)
            end
        end

        local bwFilt = math.floor((btnFilterMenu._scAutoFitW or btnFilterMenu:GetWidth() or 104) + 0.5)
        local bwOff = math.floor((btnChatOffline:GetWidth() or 24) + 0.5)
        local bwUnread = showUnread and math.floor((btnUnreadQuick:GetWidth() or 24) + 0.5) or 0
        local bwRoom = math.floor((btnRoomMenu:GetWidth() or 24) + 0.5)
        local bwNew = math.floor((btnNewChat:GetWidth() or 24) + 0.5)
        local leftW = 8 + bwFilt + 10 + bwOff + (showUnread and (4 + bwUnread) or 0)
        local rightW = 8 + 18 + 4 + 24 + 4 + bwRoom + 4 + bwNew + (showAsk and (4 + bwAsk) or 0)
        local twoRows = (topW > 120) and ((leftW + rightW + 8) > topW)
        topBar._scTwoRows = twoRows

        local sig = topW .. ":" .. (compactTop and 1 or 0) .. ":" .. (twoRows and 1 or 0)
            .. ":" .. bwFilt .. ":" .. bwOff .. ":" .. bwUnread .. ":" .. bwRoom .. ":" .. bwNew .. ":" .. bwAsk .. ":" .. (showUnread and 1 or 0)
        if topBar._scChatTopSig == sig then
            return
        end
        topBar._scChatTopSig = sig

        btnFilterMenu:ClearAllPoints()
        btnFilterMenu:SetPoint("TOPLEFT", topBar, "TOPLEFT", 2, -2)
        btnChatOffline:ClearAllPoints()
        btnChatOffline:SetPoint("LEFT", btnFilterMenu, "RIGHT", 8, 0)
        btnUnreadQuick:ClearAllPoints()
        btnUnreadQuick:SetPoint("LEFT", btnChatOffline, "RIGHT", 4, 0)

        helpTop:ClearAllPoints()
        helpTop:SetPoint("TOPRIGHT", topBar, "TOPRIGHT", -2, -4)

        btnManageMenu:ClearAllPoints()
        btnRoomMenu:ClearAllPoints()
        btnNewChat:ClearAllPoints()
        btnAskChromie:ClearAllPoints()

        if twoRows then
            if math.abs((topBar:GetHeight() or 0) - 54) >= 1 then
                topBar:SetHeight(54)
            end
            btnManageMenu:SetPoint("TOPRIGHT", topBar, "TOPRIGHT", -2, -28)
            btnRoomMenu:SetPoint("RIGHT", btnManageMenu, "LEFT", -4, 0)
            btnNewChat:SetPoint("RIGHT", btnRoomMenu, "LEFT", -4, 0)
            btnAskChromie:SetPoint("RIGHT", btnNewChat, "LEFT", -4, 0)
        else
            if math.abs((topBar:GetHeight() or 0) - 28) >= 1 then
                topBar:SetHeight(28)
            end
            btnManageMenu:SetPoint("RIGHT", helpTop, "LEFT", -4, 0)
            btnRoomMenu:SetPoint("RIGHT", btnManageMenu, "LEFT", -4, 0)
            btnNewChat:SetPoint("RIGHT", btnRoomMenu, "LEFT", -4, 0)
            btnAskChromie:SetPoint("RIGHT", btnNewChat, "LEFT", -4, 0)
        end
    end
    topBar:SetScript("OnSizeChanged", ReflowChatTopBar)
    ReflowChatTopBar()

    -- Pending room invite banner (auto-hidden when empty)
    local inviteBar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    inviteBar:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", 0, -4)
    inviteBar:SetPoint("TOPRIGHT", topBar, "BOTTOMRIGHT", 0, -4)
    inviteBar:SetHeight(28)
    inviteBar:Hide()

    local invText = inviteBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    invText:SetPoint("LEFT", 10, 0)
    invText:SetJustifyH("LEFT")
    invText:SetWordWrap(false)

    local invDecline = Theme:CreateButton(inviteBar, 24, 20, "", "danger")
    Theme:ConfigureIconButton(invDecline, 24, 20, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
        size = 16,
        color = { 1.0, 0.45, 0.45 },
        title = L["Decline"],
    })
    invDecline:SetPoint("RIGHT", -8, 0)
    invDecline:SetScript("OnClick", function(selfBtn)
        if selfBtn._invId and ns.Chat then ns.Chat:DeclineRoomInvite(selfBtn._invId) end
    end)
    local invAccept = Theme:CreateButton(inviteBar, 24, 20, "", "primary")
    Theme:ConfigureIconButton(invAccept, 24, 20, "Interface\\RAIDFRAME\\ReadyCheck-Ready", {
        size = 16,
        title = L["Accept"],
    })
    invAccept:SetPoint("RIGHT", invDecline, "LEFT", -6, 0)
    invAccept:SetScript("OnClick", function(selfBtn)
        if selfBtn._invId and ns.Chat then ns.Chat:AcceptRoomInvite(selfBtn._invId) end
    end)
    invText:SetPoint("RIGHT", invAccept, "LEFT", -8, 0)

    -- Left: Threads list
    local leftCard = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    leftCard:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", 0, -8)
    leftCard:SetPoint("BOTTOMLEFT", 0, 0)
    leftCard:SetWidth(238)

    local threadSearch = Theme:CreateEditBox(leftCard, {
        height = 22,
        clearButton = true,
        placeholder = L["Search conversations..."],
    })
    threadSearch:SetPoint("TOPLEFT", 6, -6)
    threadSearch:SetPoint("TOPRIGHT", -6, -6)
    threadSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    threadSearch:HookScript("OnTextChanged", function()
        panel._chatSearchToken = (panel._chatSearchToken or 0) + 1
        local tok = panel._chatSearchToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.10, function()
                if panel:IsShown() and panel._chatSearchToken == tok then
                    panel:Refresh(true)
                end
            end)
        else
            panel:Refresh(true)
        end
    end)

    local deleteThreadModal
    OpenDeleteThreadModal = function(threadKey, threadTitle)
        if not threadKey then return end
        local confirmWord = L["DELETE"]
        if not deleteThreadModal then
            local m = CreateFrame("Frame", "SocialCentralDeleteThreadModal", UIParent, "BackdropTemplate")
            m:Hide()
            m:SetSize(380, 176)
            m:SetPoint("CENTER")
            Theme:PrepareTopOverlayModal(m, 850)
            Theme:MakeMovable(m, { key = "modal_delete_thread" })
            table.insert(UISpecialFrames, "SocialCentralDeleteThreadModal")

            local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            title:SetPoint("TOPLEFT", 16, -14)
            title:SetPoint("TOPRIGHT", -36, -14)
            title:SetJustifyH("LEFT")
            title:SetWordWrap(false)
            title:SetText("|cfff54747" .. L["Delete Conversation"] .. "|r")

            local topCloseBtn = Theme:CreateCloseButton(m, {
                size = 20,
                onClick = function()
                    if m.input then m.input:ClearFocus() end
                    m:Hide()
                end,
            })
            topCloseBtn:SetPoint("TOPRIGHT", -8, -7)
            m.topCloseBtn = topCloseBtn

            local confirmWord = (L["DELETE"] or "DELETE"):upper()
            m.helpBtn = AddHelp(
                m,
                topCloseBtn,
                L["Help: Delete Conversation"],
                L["Permanently deletes this conversation's local message history stored on your account."],
                string.format(L["Type %s in the confirmation box and click '%s' to remove this thread, or Cancel to keep it."], confirmWord, L["Delete"]),
                "RIGHT",
                "LEFT",
                -6,
                0,
                { target = m }
            )
            if m.helpBtn then
                title:ClearAllPoints()
                title:SetPoint("TOPLEFT", 16, -14)
                title:SetPoint("TOPRIGHT", m.helpBtn, "TOPLEFT", -6, -4)
            end

            local desc = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            desc:SetPoint("TOPLEFT", 16, -42)
            desc:SetPoint("TOPRIGHT", -16, -42)
            desc:SetJustifyH("LEFT")
            desc:SetWordWrap(true)
            m.desc = desc

            local input = Theme:CreateEditBox(m, { height = 24, maxLetters = 24 })
            input:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -10)
            input:SetPoint("RIGHT", m, "RIGHT", -16, 0)
            m.input = input

            local btnConfirm = Theme:CreateButton(m, 110, 24, L["Delete"], "danger")
            Theme:AutoFitButton(btnConfirm, 96, 16, 150)
            btnConfirm:SetPoint("BOTTOMRIGHT", -16, 14)
            btnConfirm:SetEnabled(false)
            m.btnConfirm = btnConfirm

            local btnCancel = Theme:CreateButton(m, 90, 24, L["Cancel"], "default")
            Theme:AutoFitButton(btnCancel, 80, 14, 130)
            btnCancel:SetPoint("RIGHT", btnConfirm, "LEFT", -8, 0)
            btnCancel:SetScript("OnClick", function()
                input:ClearFocus()
                m:Hide()
            end)
            m.btnCancel = btnCancel

            local function IsWordMatched()
                local raw = (input:GetText() or ""):gsub("^%s*(.-)%s*$", "%1"):upper()
                local targetWord = (L["DELETE"] or "DELETE"):upper()
                return raw == targetWord
            end

            input:HookScript("OnTextChanged", function()
                btnConfirm:SetEnabled(IsWordMatched())
            end)
            input:SetScript("OnEscapePressed", function()
                input:ClearFocus()
                m:Hide()
            end)

            local function ConfirmDelete()
                if not IsWordMatched() then return end
                local targetKey = m._threadKey
                input:ClearFocus()
                m:Hide()
                if targetKey and ns.Chat and ns.Chat.DeleteThread then
                    ns.Chat:DeleteThread(targetKey)
                end
            end

            input:SetScript("OnEnterPressed", ConfirmDelete)
            btnConfirm:SetScript("OnClick", ConfirmDelete)
            deleteThreadModal = m
            SocialPanels:TrackModal(m)
        end

        deleteThreadModal._threadKey = threadKey
        Theme:PrepareTopOverlayModal(deleteThreadModal, 850)
        Theme:ApplyBackdrop(deleteThreadModal, "window")
        if deleteThreadModal.topCloseBtn then Theme:StyleButton(deleteThreadModal.topCloseBtn, "default") end
        if deleteThreadModal.helpBtn and deleteThreadModal.helpBtn.RefreshTheme then deleteThreadModal.helpBtn:RefreshTheme() end
        if deleteThreadModal.btnConfirm then Theme:StyleButton(deleteThreadModal.btnConfirm, "danger") end
        if deleteThreadModal.btnCancel then Theme:StyleButton(deleteThreadModal.btnCancel, "default") end
        if Theme.StyleEditBox and deleteThreadModal.input then Theme:StyleEditBox(deleteThreadModal.input) end
        local delThr = ns.Chat and ns.Chat.threads and ns.Chat.threads[threadKey]
        local shownDelTitle = threadTitle or threadKey
        if Compat.IsStreamerMode and Compat.IsStreamerMode() then
            if (delThr and delThr.kind == "ROOM") or (type(threadKey) == "string" and threadKey:sub(1, 5) == "room:") then
                shownDelTitle = L["Private Room"]
            elseif ((delThr and delThr.kind == "BN_WHISPER") or (type(threadKey) == "string" and threadKey:sub(1, 3) == "bn:") or tostring(shownDelTitle):find("#", 1, true)) and Compat.MaskStreamerBNetName then
                shownDelTitle = Compat.MaskStreamerBNetName(shownDelTitle)
            end
        end
        deleteThreadModal.desc:SetText(string.format(
            L["Are you sure you want to permanently delete the conversation with \"%s\"?\n\nType %s to confirm:"],
            shownDelTitle,
            "|cffffd24d" .. confirmWord .. "|r"
        ))
        local descH = (deleteThreadModal.desc.GetStringHeight and deleteThreadModal.desc:GetStringHeight()) or 36
        deleteThreadModal:SetHeight(math.max(176, math.ceil(42 + descH + 10 + 24 + 54)))
        deleteThreadModal.input:SetText("")
        deleteThreadModal.btnConfirm:SetEnabled(false)
        Theme:SyncSubtreeLayers(deleteThreadModal, 8)
        deleteThreadModal:Show()
        if deleteThreadModal.Raise then deleteThreadModal:Raise() end
        deleteThreadModal.input:SetFocus()
    end

    local threadsScroll = Theme:CreateScrollList(leftCard, 38, function(rowParent, _, rowHeight)
        local r = CreateFrame("Button", nil, rowParent)
        r._scLiteFlatBg = true
        r:SetHeight(rowHeight)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        r.selBar = r:CreateTexture(nil, "ARTWORK", nil, 1)
        r.selBar:SetWidth(3)
        r.selBar:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -4)
        r.selBar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 2, 4)
        r.selBar:Hide()

        r.unreadDot = r:CreateTexture(nil, "ARTWORK", nil, 2)
        r.unreadDot:SetSize(7, 7)
        r.unreadDot:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -8)
        r.unreadDot:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
        r.unreadDot:SetVertexColor(1.0, 0.30, 0.32, 1.0)
        r.unreadDot:Hide()

        r.kindIcon = r:CreateTexture(nil, "ARTWORK", nil, 2)
        r.kindIcon:SetSize(14, 14)
        r.kindIcon:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -4)

        r.scDot = r:CreateTexture(nil, "ARTWORK", nil, 3)
        r.scDot:SetSize(6, 6)
        r.scDot:SetPoint("BOTTOMRIGHT", r.kindIcon, "BOTTOMRIGHT", 2, -1)
        r.scDot:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
        r.scDot:Hide()

        if Theme and Theme.CreateCounterBadge then
            r.unreadBadge = Theme:CreateCounterBadge(r, {
                height = 22,
                maxNum = 99,
                haloAlpha = 0.25,
                noPulse = true,
                minFontSize = 14,
                maxFontSize = 16,
                fontScaleOffset = 0,
            })
            r.unreadBadge:SetPoint("RIGHT", r, "RIGHT", -6, 0)
        else
            r.unreadBadge = CreateFrame("Frame", nil, r, "BackdropTemplate")
            r.unreadBadge:SetSize(22, 22)
            r.unreadBadge:SetPoint("RIGHT", r, "RIGHT", -6, 0)
            r.unreadBadge:EnableMouse(false)
            if r.unreadBadge.SetBackdrop then
                r.unreadBadge:SetBackdrop({
                    bgFile = "Interface\\Buttons\\WHITE8X8",
                    edgeFile = "Interface\\Buttons\\WHITE8X8",
                    edgeSize = 1,
                })
                r.unreadBadge:SetBackdropColor(0.84, 0.14, 0.18, 1.0)
                r.unreadBadge:SetBackdropBorderColor(0.08, 0.08, 0.10, 1.0)
            end
            r.unreadBadge.text = r.unreadBadge:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            if Theme and Theme.ApplyReadableCounterFont then
                Theme:ApplyReadableCounterFont(r.unreadBadge.text, 14, 16, 0, true)
            end
            r.unreadBadge.text:SetPoint("CENTER", 0, 0)
            r.unreadBadge.text:SetTextColor(1, 1, 1)
            r.unreadBadge:Hide()
        end

        r.title = r:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
        r.title:SetPoint("TOPLEFT", 10, -4)
        r.title:SetPoint("RIGHT", -8, 0)
        r.title:SetJustifyH("LEFT")
        r.title:SetWordWrap(false)

        r.sub = r:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
        r.sub:SetPoint("BOTTOMLEFT", 10, 4)
        r.sub:SetPoint("RIGHT", -8, 0)
        r.sub:SetJustifyH("LEFT")
        r.sub:SetWordWrap(false)

        r:RegisterForDrag("LeftButton")
        r:SetScript("OnDragStart", function(selfBtn)
            if selfBtn._item and selfBtn._item.pinned == true and not selfBtn._item._isChatSectionHeader and panel._BeginPinnedDrag then
                panel._BeginPinnedDrag(selfBtn)
            end
        end)
        r:SetScript("OnDragStop", function()
            if panel._EndPinnedDrag then
                panel._EndPinnedDrag()
            end
        end)
        r:HookScript("OnHide", function()
            if panel._dragThreadKey and panel._EndPinnedDrag then
                panel._EndPinnedDrag()
            end
        end)

        r:SetScript("OnClick", function(selfBtn, mouseBtn)
            if panel._dragThreadKey or (panel._justDraggedAt and GetTime and (GetTime() - panel._justDraggedAt) < 0.08) then
                return
            end
            if not (r._item and ns.Chat) then return end
            if r._item._isChatSectionHeader then
                local sk = r._item.sectionKey
                if sk and panel._collapsedSections then
                    panel._collapsedSections[sk] = not (panel._collapsedSections[sk] == true)
                end
                panel:Refresh(false)
                return
            end
            if mouseBtn == "RightButton" then
                if MenuUtil and MenuUtil.CreateContextMenu then
                    local key = r._item.key
                    local favKey = ResolveChatFavKey(r._item)
                    MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                        local menuTitle = r._item.title or key
                        if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                            if r._item.kind == "ROOM" then
                                menuTitle = L["Private Room"]
                            elseif (r._item.kind == "BN_WHISPER" or tostring(menuTitle):find("#", 1, true))
                                and Compat.MaskStreamerBNetName
                            then
                                menuTitle = Compat.MaskStreamerBNetName(menuTitle)
                            end
                        end
                        root:CreateTitle(menuTitle)
                        if key == "ch:general" and ns.Chat and ns.Chat.AttachGeneralFilterSubmenu then
                            ns.Chat:AttachGeneralFilterSubmenu(root, function()
                                panel:Refresh()
                            end)
                            root:CreateDivider()
                        elseif key == "ch:world" and ns.Chat and ns.Chat.PopulateWorldFilterMenu then
                            local wfSub = root:CreateButton(L["Filter World Log"])
                            if wfSub then
                                ns.Chat:PopulateWorldFilterMenu(wfSub, function()
                                    panel:Refresh()
                                end)
                            end
                            if ns.Chat.SetWorldTabSeparated then
                                root:CreateButton(L["Merge World Logs into General"], function()
                                    ns.Chat:SetWorldTabSeparated(false)
                                    panel:Refresh()
                                    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                                        ns.Theme:NotifyElementHiddenByChromie({
                                            key = "hidden_world_tab",
                                            title = L["World Tab"],
                                            howText = L["To bring the dedicated 'World' tab back anytime, click the top filter bar (or open '...') -> Separate world logs into 'World' tab, or re-enable it in Settings -> General & Tools."],
                                            settingsTab = "general",
                                            settingsSection = "official",
                                            isStillHidden = function()
                                                return ns.Chat and ns.Chat.IsWorldTabSeparated and not ns.Chat:IsWorldTabSeparated()
                                            end,
                                            onReenable = function()
                                                if ns.Chat and ns.Chat.SetWorldTabSeparated then ns.Chat:SetWorldTabSeparated(true) end
                                                panel:Refresh()
                                            end,
                                        })
                                    end
                                end)
                            end
                            root:CreateDivider()
                        elseif key == "ch:loot" and ns.Chat and ns.Chat.PopulateLootFilterMenu then
                            local lfSub = root:CreateButton(L["Filter Loot Log"])
                            if lfSub then
                                ns.Chat:PopulateLootFilterMenu(lfSub, function()
                                    panel:Refresh()
                                end)
                            end
                            if ns.Chat.SetLootTabSeparated then
                                root:CreateButton(L["Merge Loot Logs back into Chat"], function()
                                    ns.Chat:SetLootTabSeparated(false)
                                    panel:Refresh()
                                    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                                        ns.Theme:NotifyElementHiddenByChromie({
                                            key = "hidden_loot_tab",
                                            title = L["Loot Tab"],
                                            howText = L["To bring the dedicated 'Loot' tab back anytime, click the top filter bar (or open '...') -> Separate all loot into 'Loot' tab, or re-enable it in Settings -> General & Tools."],
                                            settingsTab = "general",
                                            settingsSection = "official",
                                            isStillHidden = function()
                                                return ns.Chat and ns.Chat.IsLootTabSeparated and not ns.Chat:IsLootTabSeparated()
                                            end,
                                            onReenable = function()
                                                if ns.Chat and ns.Chat.SetLootTabSeparated then ns.Chat:SetLootTabSeparated(true) end
                                                panel:Refresh()
                                            end,
                                        })
                                    end
                                end)
                            end
                            root:CreateDivider()
                        elseif key == "ch:sc" and ns.Chat then
                            if ns.Chat.SetScTabSeparated then
                                root:CreateButton(L["Merge SocialCentral Info into General"], function()
                                    ns.Chat:SetScTabSeparated(false)
                                    panel:Refresh()
                                    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                                        ns.Theme:NotifyElementHiddenByChromie({
                                            key = "hidden_sc_tab",
                                            title = "SocialCentral [SC]",
                                            howText = L["To bring the dedicated [SC] icon tab back anytime, click the top filter bar (or open '...') -> Separate SocialCentral info into [SC] tab, or re-enable it in Settings -> General & Tools."],
                                            settingsTab = "general",
                                            settingsSection = "official",
                                            isStillHidden = function()
                                                return ns.Chat and ns.Chat.IsScTabSeparated and not ns.Chat:IsScTabSeparated()
                                            end,
                                            onReenable = function()
                                                if ns.Chat and ns.Chat.SetScTabSeparated then ns.Chat:SetScTabSeparated(true) end
                                                panel:Refresh()
                                            end,
                                        })
                                    end
                                end)
                                root:CreateDivider()
                            end
                        end
                        local hasOrgItems = false
                        if key ~= "notes:self" and ns.Chat.ToggleThreadPinned then
                            local isPinned = ns.Chat:IsThreadPinned(key)
                            root:CreateButton(isPinned and L["Unpin Conversation"] or L["Pin Conversation"], function()
                                ns.Chat:ToggleThreadPinned(key)
                            end)
                            hasOrgItems = true
                        end
                        if key ~= "notes:self" and key ~= "mentions:radar" and key ~= "ch:world" and key ~= "ch:loot" and key ~= "ch:sc" and key ~= "ch:addons" and ns.Chat.ToggleQuickReplyPinned then
                            local qrPinned = ns.Chat.IsQuickReplyPinned and ns.Chat:IsQuickReplyPinned(key) == true
                            root:CreateButton(qrPinned and L["Unpin from Quick Reply"] or L["Pin in Quick Reply"], function()
                                ns.Chat:ToggleQuickReplyPinned(key)
                            end)
                            hasOrgItems = true
                        end
                        if favKey and Store and Store.IsSocialFavorite and Store.ToggleSocialFavorite then
                            local isFav = Store:IsSocialFavorite(favKey)
                            local starMark = Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or ""
                            root:CreateButton(isFav and (starMark .. L["Unfavorite"]) or L["Favorite"], function()
                                Store:ToggleSocialFavorite(favKey)
                                panel:Refresh(false)
                            end)
                            hasOrgItems = true
                        end
                        if hasOrgItems then
                            root:CreateDivider()
                        end
                        local hasMuteSection = false
                        if key ~= "notes:self" and key ~= "ch:general" and key ~= "ch:world" and key ~= "ch:loot" and key ~= "ch:sc" and key ~= "ch:addons" then
                            if ns.Chat.PopulateThreadMuteMenu then
                                local muteSub = root:CreateButton(L["Silence Notifications"])
                                ns.Chat:PopulateThreadMuteMenu(muteSub, key, menuTitle)
                            else
                                local isMuted = ns.Chat:IsThreadMuted(key)
                                root:CreateButton(isMuted and L["Unmute Conversation"] or L["Mute Conversation"], function()
                                    ns.Chat:ToggleThreadMuted(key)
                                end)
                            end
                            hasMuteSection = true
                        end
                        if (r._item.unread or 0) > 0 then
                            root:CreateButton(L["Mark Read"], function()
                                ns.Chat:MarkThreadRead(key)
                            end)
                            hasMuteSection = true
                        elseif key ~= "notes:self" and key ~= "ch:general" and key ~= "ch:world" and key ~= "ch:loot" and key ~= "ch:sc" and key ~= "ch:addons" and ns.Chat.MarkThreadUnread then
                            root:CreateButton(L["Mark Unread"], function()
                                ns.Chat:MarkThreadUnread(key)
                            end)
                            hasMuteSection = true
                        end
                        if ns.Chat and key ~= "mentions:radar" then
                            root:CreateDivider()
                            root:CreateButton(L["Schedule Message / Reminder..."], function()
                                SocialPanels:OpenScheduleMessageModal(ResolveWritableScheduleTarget(key))
                            end)
                        end
                        if key ~= "mentions:radar" and key ~= "ch:world" and key ~= "ch:loot" and key ~= "ch:sc" and key ~= "ch:addons" and ns.Chat then
                            if ns.Chat.GetChatFolders and ns.Chat.ToggleThreadInFolder then
                                local folderSub = root:CreateButton(L["Chat Folders"])
                                for _, fObj in ipairs(ns.Chat:GetChatFolders()) do
                                    local fId = fObj.id
                                    folderSub:CreateCheckbox(fObj.name, function()
                                        return ns.Chat:IsThreadInFolder(fId, key)
                                    end, function()
                                        ns.Chat:ToggleThreadInFolder(fId, key)
                                    end)
                                end
                                folderSub:CreateButton("+ " .. L["New Chat Folder..."], function()
                                    SocialPanels:OpenChatFolderModal(nil, key)
                                end)
                            end
                            if key ~= "notes:self" and key ~= "ch:general" and ns.Chat.ArchiveThread then
                                local isArch = ns.Chat.IsThreadArchived and ns.Chat:IsThreadArchived(key)
                                root:CreateButton(isArch and L["Unarchive Conversation"] or L["Archive Conversation"], function()
                                    ns.Chat:ArchiveThread(key, not isArch)
                                end)
                            end
                            hasOrgItems = true
                        end
                        local msgsTbl = (r._item and r._item.messages) or (ns.Chat.threads and ns.Chat.threads[key] and ns.Chat.threads[key].messages)
                        local hasMsgs = type(msgsTbl) == "table" and #msgsTbl > 0
                        local canDel = ns.Chat.CanDeleteThread and ns.Chat:CanDeleteThread(key)
                        if (hasOrgItems or hasMuteSection) and (hasMsgs or canDel) then
                            root:CreateDivider()
                        end
                        if hasMsgs then
                            root:CreateButton(L["Clear"], function()
                                local threadTitle = menuTitle
                                if ns.UI and ns.UI.OpenConfirmModal then
                                    ns.UI:OpenConfirmModal({
                                        title = L["Clear"],
                                        message = L["Are you sure you want to clear all messages in '%s'?"]:format(threadTitle),
                                        confirmText = L["Clear"],
                                        onConfirm = function()
                                            if ns.Chat and ns.Chat.ClearHistory then
                                                ns.Chat:ClearHistory(key)
                                            end
                                        end,
                                    })
                                elseif ns.Chat and ns.Chat.ClearHistory then
                                    ns.Chat:ClearHistory(key)
                                end
                            end)
                        end
                        if canDel then
                            root:CreateButton("|cfff54747" .. L["Delete Conversation"] .. "|r", function()
                                OpenDeleteThreadModal(key, menuTitle)
                            end)
                        end
                        if not hasOrgItems and not hasMuteSection and not hasMsgs and not canDel then
                            local emptyBtn = root:CreateButton(L["No messages yet."], function() end)
                            if emptyBtn and emptyBtn.SetEnabled then
                                emptyBtn:SetEnabled(false)
                            end
                        end
                    end)
                else
                    ns.Chat:ToggleThreadMuted(r._item.key)
                end
                return
            end
            local curKb = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or nil
            if curKb and not ns.Safe.IsSecret(curKb) and ns.Safe.MethodBool(curKb, "IsForbidden") == false then
                local okFn, clearFn = ns.Safe.Field(curKb, "ClearFocus")
                if okFn and type(clearFn) == "function" then
                    pcall(clearFn, curKb)
                end
            end
            if Theme and Theme.SetLastActiveWindow then
                Theme:SetLastActiveWindow("hub_chat")
            end
            ns.Chat:SetActiveThread(r._item.key)
            if ns.Chat and ns.Chat.MarkThreadRead then
                ns.Chat:MarkThreadRead(r._item.key, true)
            end
            if panel._composeState and panel._composeState.threadKey ~= r._item.key and panel._clearHubComposeState then
                panel._clearHubComposeState(false)
            end
            if (r._item.kind == "WHISPER" or r._item.kind == "BN_WHISPER") and ns.Social and ns.Social.RequestRosters then
                if not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
                    ns.Social:RequestRosters(false)
                end
            end
            if r._item.kind == "WHISPER" and ns.Chat.SyncChatThreadPresenceNow then
                ns.Chat:SyncChatThreadPresenceNow(r._item.key)
            end
            if ns.Chat.ShouldAutoProbe and ns.Chat.ProbePeerAddon then
                if ns.Chat:ShouldAutoProbe(r._item.key) then
                    ns.Chat:ProbePeerAddon(r._item.key, false)
                end
            elseif ns.Chat.GetPeerAddonState and ns.Chat.ProbePeerAddon then
                local st = ns.Chat:GetPeerAddonState(r._item.key)
                if st and st.state == "unprobed" then
                    ns.Chat:ProbePeerAddon(r._item.key, false)
                end
            end
            panel:Refresh(false)
        end)
        r:SetScript("OnEnter", function(selfBtn)
            local it = selfBtn._item
            if not (it and GameTooltip) then return end
            if it._isChatSectionHeader then
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(it.sectionLabel or "", 1.0, 0.84, 0.28)
                if it.isPinnedGroup then
                    GameTooltip:AddLine(string.format("%d", it.totalCount or 0), 0.72, 0.88, 1.0)
                else
                    GameTooltip:AddLine(string.format(L["%d online / %d total"], it.onlineCount or 0, it.totalCount or 0), 0.72, 0.88, 1.0)
                end
                GameTooltip:AddLine(L["Click: Expand / Collapse"], 0.45, 0.85, 1.0)
                GameTooltip:Show()
                return
            end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
            local tipTitle = it.title or it.key or "?"
            if streamerOn then
                if it.kind == "ROOM" then
                    tipTitle = L["Private Room"]
                elseif (it.kind == "BN_WHISPER" or tostring(tipTitle):find("#", 1, true)) and Compat.MaskStreamerBNetName then
                    tipTitle = Compat.MaskStreamerBNetName(tipTitle)
                end
            end
            local tipHex = it.classFile and Compat.ClassHex(it.classFile) or "|cffffffff"
            local tipUnread = (not it.muted and (it.unread or 0) > 0) and ("  |cffff5555[" .. ((it.unread == 1) and L["1 unread"] or string.format(L["%d unread"], it.unread)) .. "]|r") or ""
            GameTooltip:SetText(tipHex .. tipTitle .. "|r" .. tipUnread, 1, 1, 1)
            local kindNames = {
                WHISPER = L["WoW Whisper (/w)"],
                BN_WHISPER = "Battle.net",
                ROOM = L["Addon Private Room"],
                NOTES = L["Personal Notes"],
                MENTIONS = L["Mentions & Keywords Radar"],
                LOOT_LOG = L["Loot Log"],
                WORLD = L["World Log"],
                SC_LOG = "SocialCentral [SC]",
                ADDONS = L["Addons"],
            }
            local kindLbl = kindNames[it.kind] or L["Official WoW Channel"]
            local stPeer = (ns.Chat and ns.Chat.GetPeerAddonState) and ns.Chat:GetPeerAddonState(it.key) or nil
            if it.kind ~= "ROOM" and it.kind ~= "NOTES" and stPeer then
                if stPeer.state == "verified" then
                    kindLbl = kindLbl .. " · |cff3fb950SocialCentral|r"
                elseif stPeer.state == "registered" or stPeer.knownAddon then
                    kindLbl = kindLbl .. " · |cff58a6ffSocialCentral|r"
                end
            end
            if it.lastAt and it.lastAt > 0 and Compat.FormatRelativeTime then
                local relT = Compat.FormatRelativeTime(it.lastAt, L)
                if relT and relT ~= "" then
                    kindLbl = kindLbl .. "  ·  " .. relT
                end
            end
            GameTooltip:AddLine(kindLbl, 0.72, 0.80, 0.90, true)
            local presTip = ((it.kind == "WHISPER" or it.kind == "BN_WHISPER") and ns.Chat and ns.Chat.GetThreadPresenceStatus) and ns.Chat:GetThreadPresenceStatus(it.key) or nil
            if presTip and presTip.label then
                local srcPart = presTip.sourceLabel and (" (" .. presTip.sourceLabel .. ")") or ""
                local chkPart = (presTip.checkedAt and presTip.checkedAt > 0 and Compat and Compat.FormatRelativeTime)
                    and (" · " .. string.format(L["Last checked: %s"], Compat.FormatRelativeTime(presTip.checkedAt, L)))
                    or ""
                local cr, cg, cb = 0.72, 0.80, 0.90
                if presTip.color then cr, cg, cb = presTip.color[1], presTip.color[2], presTip.color[3] end
                GameTooltip:AddLine(string.format(L["Status: %s"], presTip.label) .. srcPart .. chkPart, cr, cg, cb, true)
            end
            local muteTxt = (ns.Chat and ns.Chat.FormatThreadMuteStatus) and ns.Chat:FormatThreadMuteStatus(it.key) or nil
            if muteTxt and muteTxt ~= "" then
                GameTooltip:AddLine(muteTxt, 1.0, 0.68, 0.30, true)
            end
            local st, stMsg
            if ns.Chat and ns.Chat.GetThreadAvailabilityStatus then
                st, stMsg = ns.Chat:GetThreadAvailabilityStatus(it.key)
            end
            if st then
                local stTag = (st == "DND") and L["DND"] or L["AFK"]
                local stFull = (stMsg and stMsg ~= "") and (stTag .. ": " .. stMsg) or stTag
                GameTooltip:AddLine(stFull, 1.0, 0.65, 0.25, true)
            end
            if it.preview and it.preview ~= "" then
                local isPrivatePreview = (it.kind == "WHISPER" or it.kind == "BN_WHISPER" or it.kind == "ROOM" or it.kind == "NOTES")
                local prevShown
                if streamerOn and isPrivatePreview then
                    prevShown = L["[Hidden in Streamer Mode]"]
                elseif ns.Chat and ns.Chat.FormatCompactPreview then
                    prevShown = ns.Chat:FormatCompactPreview(it.preview)
                else
                    prevShown = tostring(it.preview):gsub("|cn[%a%d_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
                end
                GameTooltip:AddLine(prevShown, 0.84, 0.88, 0.94, true)
            end
            if it.pinned == true then
                GameTooltip:AddLine(L["Drag up or down to reorder pinned conversations."], 0.55, 0.85, 1.0, true)
            end
            GameTooltip:AddLine(L["Right-click: Pin, Silence, Clear or Delete"], 0.45, 0.85, 1.0, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        return r
    end, function(r, item, idx, pal)
        r._item = item
        if item._isChatSectionHeader then
            if r._hadUnreadBorder then
                r._scBackdropSig = nil
                r._hadUnreadBorder = false
            end
            Theme:ApplyBackdrop(r, "surface", pal)
            if r.selBar then
                if item.sectionKey == "__pinned" or item.sectionKey == "__fav" then
                    r.selBar:SetColorTexture(1.0, 0.78, 0.24, 0.95)
                elseif item.sectionKey == "__guild" then
                    r.selBar:SetColorTexture(0.25, 0.82, 0.45, 0.92)
                elseif item.sectionKey == "__offline" then
                    r.selBar:SetColorTexture(0.45, 0.50, 0.58, 0.70)
                else
                    r.selBar:SetColorTexture(0.32, 0.74, 0.98, 0.92)
                end
                r.selBar:Show()
            end
            if r.unreadDot then r.unreadDot:Hide() end
            if r.kindIcon then r.kindIcon:Hide() end
            if r.scDot then r.scDot:Hide() end
            if r.unreadBadge then
                if r.unreadBadge.SetCount then r.unreadBadge:SetCount(0) else r.unreadBadge:Hide() end
            end
            if r._scRowLayoutSig ~= "HDR" then
                r._scRowLayoutSig = "HDR"
                r.title:ClearAllPoints()
                r.title:SetPoint("LEFT", r, "LEFT", 12, 0)
                r.title:SetPoint("RIGHT", r, "RIGHT", -8, 0)
                r.sub:ClearAllPoints()
                r.sub:SetPoint("BOTTOMLEFT", 12, 4)
                r.sub:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            end
            local arrow = item.isCollapsed and "|cffffd24d[+]|r " or "|cffffd24d[-]|r "
            local cntStr = (item.isPinnedGroup or item.sectionKey == "__online" or item.sectionKey == "__offline")
                and string.format(" |cff9da7b5(%d)|r", item.totalCount or 0)
                or string.format(" |cff9da7b5(%d/%d)|r", item.onlineCount or 0, item.totalCount or 0)
            r.title:SetAlpha(1.0)
            r.title:SetText(arrow .. (item.sectionLabel or "") .. cntStr)
            r.sub:SetAlpha(1.0)
            r.sub:SetText("")
            r.sub:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
            return
        end
        if r.kindIcon then r.kindIcon:Show() end
        local isSel = ns.Chat and ns.Chat.activeThreadKey == item.key
        local hasUnread = (not item.muted and item.unread and item.unread > 0)
        if r._hadUnreadBorder then
            r._scBackdropSig = nil
            r._hadUnreadBorder = false
        end
        Theme:ApplyBackdrop(r, isSel and "surface" or ((idx % 2 == 1) and "row" or "rowAlt"), pal)
        if not r._scRowHoverTex then
            local rh = r:CreateTexture(nil, "HIGHLIGHT")
            rh:SetAllPoints()
            rh:SetColorTexture(1, 0.94, 0.78, 0.06)
            r._scRowHoverTex = rh
        end
        if r.selBar then
            if hasUnread then
                r.selBar:SetColorTexture(0.95, 0.24, 0.28, 1.0)
                r.selBar:Show()
            elseif isSel then
                local rowToneKey = (Theme and Theme.GetChatToneForKind) and Theme:GetChatToneForKind(item.kind) or nil
                local rowToneSpec = (rowToneKey and Theme.GetChatToneSpec) and Theme:GetChatToneSpec(rowToneKey) or nil
                local ac = (rowToneSpec and rowToneSpec.accent) or pal.accentBorder or { 0.88, 0.70, 0.25 }
                r.selBar:SetColorTexture(ac[1], ac[2], ac[3], 1.0)
                r.selBar:Show()
            else
                r.selBar:Hide()
            end
        end
        if r.unreadDot then
            r.unreadDot:Hide()
        end
        if r.unreadBadge then
            local rowTone = (Theme and Theme.GetChatToneForKind) and Theme:GetChatToneForKind(item.kind) or "whisper"
            if r.unreadBadge.SetCount then
                r.unreadBadge:SetCount(hasUnread and (item.unread or 0) or 0, rowTone)
            elseif hasUnread then
                local uCount = item.unread or 0
                if Theme and Theme.ApplyReadableCounterFont then
                    Theme:ApplyReadableCounterFont(r.unreadBadge.text, 14, 16, 0, true)
                end
                r.unreadBadge.text:SetText(uCount > 99 and "99+" or tostring(uCount))
                r.unreadBadge:SetSize((uCount > 99 and 36) or (uCount > 9 and 30) or 22, 22)
                r.unreadBadge:Show()
            else
                r.unreadBadge:Hide()
            end
        end

        if r.kindIcon then
            local kSig = tostring(item.kind or "") .. ":" .. tostring(item.classFile or "")
            if r._scKindIconSig ~= kSig then
                r._scKindIconSig = kSig
                if Theme and Theme.ResolveThreadIcon then
                    local kTex, kTc, kr, kg, kb = Theme:ResolveThreadIcon(item.kind, item.classFile)
                    r.kindIcon:SetTexture(kTex)
                    if kTc then
                        r.kindIcon:SetTexCoord(kTc[1], kTc[2], kTc[3], kTc[4])
                    else
                        r.kindIcon:SetTexCoord(0, 1, 0, 1)
                    end
                    r.kindIcon:SetVertexColor(kr or 1, kg or 1, kb or 1, 1)
                else
                    r.kindIcon:SetTexCoord(0.15, 0.85, 0.15, 0.85)
                    r.kindIcon:SetVertexColor(0.84, 0.92, 1.0, 1)
                    r.kindIcon:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
                end
            end
        end

        local layoutSig = (hasUnread and "U1:" or "U0:") .. (r.kindIcon and "K1:" or "K0:") .. (r.unreadBadge and "B1" or "B0")
        if r._scRowLayoutSig ~= layoutSig then
            r._scRowLayoutSig = layoutSig
            if r.kindIcon then
                r.kindIcon:ClearAllPoints()
                r.kindIcon:SetPoint("TOPLEFT", r, "TOPLEFT", hasUnread and 18 or 8, -4)
            end
            r.title:ClearAllPoints()
            r.title:SetPoint("TOPLEFT", r.kindIcon or r, r.kindIcon and "TOPRIGHT" or "TOPLEFT", r.kindIcon and 6 or (hasUnread and 18 or 10), r.kindIcon and 0 or -5)
            r.sub:ClearAllPoints()
            r.sub:SetPoint("BOTTOMLEFT", 10, 4)
            if hasUnread and r.unreadBadge then
                r.title:SetPoint("RIGHT", r.unreadBadge, "LEFT", -6, 0)
                r.sub:SetPoint("RIGHT", r.unreadBadge, "LEFT", -6, 0)
            else
                r.title:SetPoint("RIGHT", r, "RIGHT", -8, 0)
                r.sub:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            end
        end

        local st = (ns.Chat and ns.Chat.GetPeerAddonState) and ns.Chat:GetPeerAddonState(item.key) or nil
        if r.scDot then
            if item.kind ~= "ROOM" and item.kind ~= "NOTES" and st then
                if st.state == "verified" then
                    r.scDot:SetVertexColor(0.25, 0.73, 0.31, 1.0)
                    r.scDot:Show()
                elseif st.state == "registered" or st.knownAddon then
                    r.scDot:SetVertexColor(0.35, 0.65, 1.0, 1.0)
                    r.scDot:Show()
                else
                    r.scDot:Hide()
                end
            else
                r.scDot:Hide()
            end
        end
        local favKey = ResolveChatFavKey(item)
        local isFav = favKey and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(favKey) == true
        local favStar = isFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or "") or ""
        local pinTag = item.pinned and ("|cffffd24d[" .. L["Pinned"] .. "]|r ") or ""
        local mentionTag = item.hasMention and "|cffffd24d[@]|r " or ""
        local mutedTag = item.muted and (" |cffff9b3d[" .. L["Muted"] .. "]|r") or ""
        local availTag = ""
        if item.statusTag == "DND" then
            availTag = " |cfff54747[" .. L["DND"] .. "]|r"
        elseif item.statusTag == "AFK" then
            availTag = " |cffff9b3d[" .. L["AFK"] .. "]|r"
        end
        local isDirectRow = (item.kind == "WHISPER" or item.kind == "BN_WHISPER")
        local rowFac = isDirectRow and (item.faction
            or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(item.targetName, nil, item.bnetAccountID))
            or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(item.targetName, nil, item.bnetAccountID))) or nil
        local facIco = (rowFac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(rowFac, 12)) or ""
        local hex = item.classFile and Compat.ClassHex(item.classFile) or "|cffffffff"
        local presRow = (isDirectRow and ns.Chat and ns.Chat.GetThreadPresenceStatus) and ns.Chat:GetThreadPresenceStatus(item.key) or nil
        local presDot = (presRow and presRow.dotTex) and ("|T" .. presRow.dotTex .. ":10:10:0:-1|t ") or ""
        local isOfflineDirect = isDirectRow and ((presRow and presRow.status == "offline") or (not presRow and not IsChatThreadOnline(item))) and not hasUnread
        local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
        local rowTitle = item.title or ""
        if streamerOn then
            if item.kind == "ROOM" then
                rowTitle = L["Private Room"]
            elseif (item.kind == "BN_WHISPER" or rowTitle:find("#", 1, true)) and Compat.MaskStreamerBNetName then
                rowTitle = Compat.MaskStreamerBNetName(rowTitle)
            end
        end
        local schedCnt = tonumber(item.scheduledCount) or 0
        local dueCnt = tonumber(item.dueScheduledCount) or 0
        local schedTag = (dueCnt > 0 and (" |cff4ade80[" .. L["DUE"] .. "]|r"))
            or (schedCnt > 0 and (" |cff8ab4f8[" .. tostring(schedCnt) .. "s]|r"))
            or ""
        r.title:SetAlpha(isOfflineDirect and 0.62 or ((isSel or hasUnread) and 1.0 or 0.90))
        r.sub:SetAlpha(isOfflineDirect and 0.58 or (hasUnread and 0.98 or 0.88))
        r.title:SetText(favStar .. pinTag .. mentionTag .. presDot .. facIco .. hex .. rowTitle .. "|r" .. availTag .. schedTag .. mutedTag)

        local draftTxt = (ns.Chat and ns.Chat.GetQuickReplyDraft and ns.Chat:GetQuickReplyDraft(item.key))
            or (item.key == "ch:general" and ns.Chat and ns.Chat.HasAnyDraftForThread and select(2, ns.Chat:HasAnyDraftForThread("ch:general")))
            or (panel._drafts and panel._drafts[item.key])
        local isPrivatePreview = (item.kind == "WHISPER" or item.kind == "BN_WHISPER" or item.kind == "ROOM" or item.kind == "NOTES")
        local activeSearchTxt = (threadSearch and threadSearch.GetText) and (threadSearch:GetText() or "") or ""
        local typingLblRow = item.typingLabel or ((ns.Chat and ns.Chat.GetThreadTypingLabel) and ns.Chat:GetThreadTypingLabel(item.key) or nil)
        local subStr
        if streamerOn and isPrivatePreview then
            subStr = L["[Hidden in Streamer Mode]"]
        elseif typingLblRow and typingLblRow ~= "" then
            subStr = "|cff4ade80" .. tostring(typingLblRow) .. "|r"
        elseif activeSearchTxt ~= "" and item._searchPreview and item._searchPreview ~= "" then
            local mTag = (item._searchMatchCount and item._searchMatchCount > 1)
                and (L["Match"] .. " (" .. item._searchMatchCount .. "):")
                or L["Match:"]
            subStr = "|cff8ab4f8" .. mTag .. "|r " .. item._searchPreview
        elseif draftTxt and draftTxt ~= "" and not isSel then
            local cleanDraft = (ns.Chat and ns.Chat.FormatCompactPreview and ns.Chat:FormatCompactPreview(draftTxt)) or draftTxt
            if cleanDraft ~= "" then
                subStr = "|cffff9b3d[" .. L["Draft"] .. "]|r " .. cleanDraft
            else
                subStr = "|cffff9b3d[" .. L["Draft"] .. "]|r"
            end
        else
            subStr = (item.preview ~= "" and item.preview) or (Compat.FormatRelativeTime(item.lastAt, L))
        end
        r.sub:SetText(subStr)
        if hasUnread then
            local tc = pal.text or { 0.95, 0.96, 0.98 }
            r.sub:SetTextColor(tc[1], tc[2], tc[3])
        else
            r.sub:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end
    end)
    threadsScroll.container:SetPoint("TOPLEFT", 6, -32)
    threadsScroll.container:SetPoint("BOTTOMRIGHT", -6, 6)
    SetupChatThreadDragReorder(threadsScroll, panel)

    -- Right: Active conversation & composer
    local rightCard = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    rightCard:SetPoint("TOPLEFT", leftCard, "TOPRIGHT", 8, 0)
    rightCard:SetPoint("BOTTOMRIGHT", 0, 0)
    panel._leftCard = leftCard
    panel._rightCard = rightCard

    local rightHdr = CreateFrame("Frame", nil, rightCard)
    rightHdr:SetPoint("TOPLEFT", 8, -6)
    rightHdr:SetPoint("TOPRIGHT", -8, -6)
    rightHdr:SetHeight(24)

    local rightHdrWash = rightCard:CreateTexture(nil, "BACKGROUND", nil, 1)
    rightHdrWash:SetPoint("TOPLEFT", rightCard, "TOPLEFT", 4, -4)
    rightHdrWash:SetPoint("TOPRIGHT", rightCard, "TOPRIGHT", -4, -4)
    rightHdrWash:SetHeight(28)
    rightHdrWash:SetTexture(WHITE8X8)
    rightHdrWash:SetVertexColor(0.25, 0.35, 0.45, 0.08)

    local rightHdrSep = rightCard:CreateTexture(nil, "ARTWORK", nil, 1)
    rightHdrSep:SetHeight(1)
    rightHdrSep:SetPoint("TOPLEFT", rightHdr, "BOTTOMLEFT", 0, -2)
    rightHdrSep:SetPoint("TOPRIGHT", rightHdr, "BOTTOMRIGHT", 0, -2)
    rightHdrSep:SetTexture(WHITE8X8)
    rightHdrSep:SetVertexColor(0.68, 0.54, 0.24, 0.35)

    local hdrIcoRim = rightHdr:CreateTexture(nil, "ARTWORK", nil, 1)
    hdrIcoRim:SetSize(20, 20)
    hdrIcoRim:SetPoint("LEFT", rightHdr, "LEFT", 2, 0)
    hdrIcoRim:SetTexture(WHITE8X8)
    hdrIcoRim:SetVertexColor(0.35, 0.45, 0.55, 0.55)
    hdrIcoRim:Hide()

    local hdrIcoBg = rightHdr:CreateTexture(nil, "ARTWORK", nil, 2)
    hdrIcoBg:SetSize(18, 18)
    hdrIcoBg:SetPoint("CENTER", hdrIcoRim, "CENTER", 0, 0)
    hdrIcoBg:SetTexture(WHITE8X8)
    hdrIcoBg:SetVertexColor(0.06, 0.06, 0.08, 0.96)
    hdrIcoBg:Hide()

    local hdrIcon = rightHdr:CreateTexture(nil, "ARTWORK", nil, 3)
    hdrIcon:SetSize(16, 16)
    hdrIcon:SetPoint("CENTER", hdrIcoRim, "CENTER", 0, 0)
    hdrIcon:Hide()

    local hdrTitle = rightHdr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hdrTitle:SetPoint("LEFT", 2, 0)
    hdrTitle:SetJustifyH("LEFT")
    hdrTitle:SetWordWrap(false)

    panel.btnToggleThreads = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    Theme:ConfigureIconButton(panel.btnToggleThreads, 24, 20, "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", {
        size = 15,
        tooltipFn = function()
            return (panel._compactHideThreads == true) and L["Show Threads"] or L["Focus Chat"]
        end,
    })
    panel.btnToggleThreads:SetPoint("LEFT", rightHdr, "LEFT", 0, 0)
    panel.btnToggleThreads:Hide()

    local function SetupIconBtn(btn, w, h, tex, opts)
        opts = opts or {}
        if not opts.anchor then
            opts.anchor = "ANCHOR_TOP"
        end
        Theme:ConfigureIconButton(btn, w, h, tex, opts)
    end

    local btnLeaveRoom = Theme:CreateButton(rightHdr, 24, 20, "", "danger")
    SetupIconBtn(btnLeaveRoom, 24, 20, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
        size = 16,
        color = { 1.0, 0.45, 0.45 },
        title = L["Leave"],
        desc = L["Leave this Private Addon Room."],
    })
    btnLeaveRoom:SetPoint("RIGHT", 0, 0)
    btnLeaveRoom:Hide()

    local btnRoomInvite = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    SetupIconBtn(btnRoomInvite, 24, 20, "Interface\\PaperDollInfoFrame\\Character-Plus", {
        size = 16,
        color = { 0.45, 0.95, 0.55 },
        title = L["Invite"],
        desc = L["Invite another player to this Private Addon Room."],
    })
    btnRoomInvite:SetPoint("RIGHT", btnLeaveRoom, "LEFT", -4, 0)
    btnRoomInvite:Hide()

    local btnTargetCard = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    SetupIconBtn(btnTargetCard, 24, 20, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
        size = 16,
        color = { 1.0, 0.85, 0.35 },
        title = L["Social Card & Notes"],
        desc = L["Open Social Card, folders, alts, and friend notes."],
    })
    btnTargetCard:SetPoint("RIGHT", 0, 0)
    btnTargetCard:Hide()

    local btnTargetWho = Theme:CreateButton(rightHdr, 38, 20, L["Lv.?"], "primary")
    Theme:AutoFitButton(btnTargetWho, 34, 10, 56)
    btnTargetWho:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Check Level & Zone (/who)"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Level unknown because WoW doesn't include it in incoming whispers.\nClick here (or Shift+Click any name with input unfocused) to run one safe /who check and reveal Level, Class, Guild, and Zone."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    btnTargetWho:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    btnTargetWho:SetPoint("RIGHT", 0, 0)
    btnTargetWho:Hide()

    local btnPinLoc = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    SetupIconBtn(btnPinLoc, 24, 20, "Interface\\Icons\\INV_Misc_Map_01", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        title = L["Location"],
        desc = L["Send your current zone and coordinates to this player."],
    })
    btnPinLoc:SetPoint("RIGHT", 0, 0)
    btnPinLoc:Hide()

    local btnMuteThread = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    SetupIconBtn(btnMuteThread, 24, 20, "Interface\\AddOns\\SocialCentral\\Media\\bell-on", {
        size = 16,
        tooltipFn = function(selfBtn)
            local k = ns.Chat and ns.Chat.activeThreadKey
            local statusTxt = (k and ns.Chat and ns.Chat.FormatThreadMuteStatus) and ns.Chat:FormatThreadMuteStatus(k) or nil
            if statusTxt then
                return L["Notifications Muted"], statusTxt .. "\n" .. L["Click to unmute or change duration."]
            elseif selfBtn._scMuted then
                return L["Unmute Conversation"], L["Sound alerts are muted for this conversation. Click to re-enable."]
            end
            return L["Silence Notifications"], L["Silence this tab for 5, 10, 30 minutes, until leaving a dungeon/raid, or permanently."]
        end,
    })
    btnMuteThread:SetPoint("RIGHT", 0, 0)
    btnMuteThread:Hide()

    local btnNewReminder = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    SetupIconBtn(btnNewReminder, 24, 20, "Interface\\Icons\\INV_Misc_PocketWatch_02", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        title = L["New Reminder"],
        desc = L["Schedule a fixed clock time, date, or repeating reminder in Personal Notes."],
    })
    btnNewReminder:SetPoint("RIGHT", 0, 0)
    btnNewReminder:SetScript("OnClick", function()
        local draft = (panel._cw and panel._cw.replyInput and panel._cw.replyInput.GetText) and panel._cw.replyInput:GetText() or ""
        SocialPanels:OpenScheduleMessageModal("notes:self", draft)
    end)
    btnNewReminder:Hide()

    local btnThreadActions = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    SetupIconBtn(btnThreadActions, 24, 20, "Interface\\Buttons\\UI-OptionsButton", {
        size = 16,
        color = { 0.92, 0.85, 0.72 },
        title = L["Conversation Actions"],
        desc = L["Pin, mark unread, copy, clear history, or delete this conversation."],
    })
    btnThreadActions:SetPoint("RIGHT", 0, 0)
    btnThreadActions:Hide()

    local btnClearNotes = Theme:CreateButton(rightHdr, 24, 20, "", "danger")
    SetupIconBtn(btnClearNotes, 24, 20, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
        size = 16,
        color = { 1.0, 0.45, 0.45 },
        tooltipFn = function()
            return L["Clear Notes"], L["Delete all saved personal notes."]
        end,
    })
    btnClearNotes:SetPoint("RIGHT", 0, 0)
    btnClearNotes:SetScript("OnClick", function()
        if ns.UI and ns.UI.OpenConfirmModal then
            ns.UI:OpenConfirmModal({
                title = L["Clear Notes"],
                message = L["Are you sure you want to clear all saved personal notes?"],
                confirmText = L["Clear"],
                onConfirm = function()
                    if ns.Chat and ns.Chat.ClearHistory then
                        ns.Chat:ClearHistory("notes:self")
                    end
                end,
            })
        elseif ns.Chat and ns.Chat.ClearHistory then
            ns.Chat:ClearHistory("notes:self")
        end
    end)
    btnClearNotes:Hide()

    panel.btnGenFilter = Theme:CreateButton(rightHdr, 24, 20, "", "default")
    Theme:ConfigureIconButton(panel.btnGenFilter, 24, 20, "Interface\\Icons\\INV_Misc_Spyglass_03", {
        size = 15,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        toggle = true,
        activeColor = { 0.98, 0.78, 0.24 },
        tooltipFn = function()
            local preset = (ns.Chat and ns.Chat.GetGeneralFilterPreset) and ns.Chat:GetGeneralFilterPreset() or "all"
            local modeText = (preset == "players" and L["Players Only"])
                or (preset == "players_npc" and L["Players + NPCs"])
                or L["All Messages"]
            if ns.Chat and ns.Chat.GetGeneralFilterCounts then
                local en, tot = ns.Chat:GetGeneralFilterCounts()
                modeText = modeText .. " (" .. tostring(en) .. "/" .. tostring(tot) .. ")"
            end
            return L["Filter General"], L["Active view"] .. ": " .. modeText .. "\n" .. L["Click here or right-click General to switch Players Only, NPCs, Addon Errors, or Logs."]
        end,
    })
    panel.btnGenFilter:SetPoint("RIGHT", 0, 0)
    panel.btnGenFilter:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu and ns.Chat and ns.Chat.PopulateGeneralFilterMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                ns.Chat:PopulateGeneralFilterMenu(root, function()
                    panel:Refresh()
                end)
            end)
        end
    end)
    panel.btnGenFilter:Hide()

    panel.btnWorldFilter = Theme:CreateButton(rightHdr, 78, 20, L["All"], "default")
    Theme:AutoFitButton(panel.btnWorldFilter, 52, 16, 148)
    panel.btnWorldFilter:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    panel.btnWorldFilter:SetPoint("RIGHT", 0, 0)
    panel.btnWorldFilter:SetScript("OnClick", function(selfBtn, mouseBtn)
        local isLootHub = (ns.Chat and ns.Chat.activeThreadKey == "ch:loot")
        if mouseBtn == "RightButton" then
            if isLootHub and ns.Chat and ns.Chat.CycleLootTabFilter then
                ns.Chat:CycleLootTabFilter()
                panel:Refresh(false)
            elseif ns.Chat and ns.Chat.CycleWorldTabFilter then
                ns.Chat:CycleWorldTabFilter()
                panel:Refresh(false)
            end
            return
        end
        if isLootHub then
            if MenuUtil and MenuUtil.CreateContextMenu and ns.Chat and ns.Chat.PopulateLootFilterMenu then
                MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                    ns.Chat:PopulateLootFilterMenu(root, function()
                        panel:Refresh(false)
                    end)
                end)
            end
            return
        end
        if MenuUtil and MenuUtil.CreateContextMenu and ns.Chat and ns.Chat.PopulateWorldFilterMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                ns.Chat:PopulateWorldFilterMenu(root, function()
                    panel:Refresh(false)
                end)
            end)
        end
    end)
    panel.btnWorldFilter:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        if ns.Chat and ns.Chat.activeThreadKey == "ch:loot" then
            local lf = (ns.Chat and ns.Chat.GetLootFilterLabel) and ns.Chat:GetLootFilterLabel() or L["All"]
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:SetText(L["Filter Loot Log"] .. " · " .. lf, 0.28, 0.90, 0.46)
            GameTooltip:AddLine(L["Left-click: choose category (Items, Rolls, Money)\nRight-click: cycle category in 1 click"], 0.90, 0.93, 0.96, true)
            GameTooltip:Show()
            return
        end
        local wf = (ns.Chat and ns.Chat.GetWorldFilterLabel) and ns.Chat:GetWorldFilterLabel() or L["All"]
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:SetText(L["Filter World Log"] .. " · " .. wf, 0.44, 0.90, 0.76)
        GameTooltip:AddLine(L["Left-click: choose category (Loot, Crafting, Progress, System)\nRight-click: cycle category in 1 click"], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    panel.btnWorldFilter:SetScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    panel.btnWorldFilter:Hide()

    panel.btnCharHistory = Theme:CreateButton(rightHdr, 74, 20, L["This char"] .. " v", "default")
    Theme:AutoFitButton(panel.btnCharHistory, 50, 14, 132)
    panel.btnCharHistory:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    panel.btnCharHistory:SetPoint("RIGHT", 0, 0)
    local function RenderHubCharHistoryTooltip(selfBtn)
        local tKey = ns.Chat and ns.Chat.activeThreadKey
        if not (GameTooltip and tKey and ns.Chat) then return end
        local mode = ns.Chat.GetThreadCharHistoryFilter and ns.Chat:GetThreadCharHistoryFilter(tKey) or "current"
        local sum = ns.Chat.GetThreadCharHistorySummary and ns.Chat:GetThreadCharHistorySummary(tKey) or nil
        local activeLbl = (mode == "current" and string.format(L["Only %s"], tostring(sum and sum.curName or L["This character"])))
            or (mode == "all" and L["All characters"])
            or (mode == "__legacy__" and L["Previous history"])
            or (ns.Chat.GetCharHistoryFilterButtonLabel and ns.Chat:GetCharHistoryFilterButtonLabel(tKey, false))
            or L["This char"]
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:SetText(L["History by Character"] .. " · " .. activeLbl, 1.0, 0.85, 0.25)
        if sum then
            GameTooltip:AddLine(string.format(L["This character: %d · Other characters: %d"], tonumber(sum.curCount) or 0, tonumber(sum.otherCount) or 0), 0.90, 0.93, 0.96, true)
            if (tonumber(sum.curFilteredOutCount) or 0) > 0 then
                GameTooltip:AddLine(string.format(L["Hidden on this character by tab filters: %d"], tonumber(sum.curFilteredOutCount) or 0), 0.98, 0.78, 0.24, true)
            end
        end
        GameTooltip:AddLine(L["Left-click: choose character history · Right-click: toggle This character / All"], 0.65, 0.72, 0.82, true)
        GameTooltip:Show()
    end
    panel.btnCharHistory:SetScript("OnClick", function(selfBtn, mouseBtn)
        local tKey = ns.Chat and ns.Chat.activeThreadKey
        if not (tKey and ns.Chat) then
            return
        end
        if mouseBtn == "RightButton" then
            if ns.Chat.ToggleThreadCharHistoryFilter then
                ns.Chat:ToggleThreadCharHistoryFilter(tKey)
                panel:Refresh(false)
                if GameTooltip and GameTooltip:IsOwned(selfBtn) then
                    RenderHubCharHistoryTooltip(selfBtn)
                end
            end
            return
        end
        if MenuUtil and MenuUtil.CreateContextMenu and ns.Chat.PopulateCharHistoryFilterMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                ns.Chat:PopulateCharHistoryFilterMenu(tKey, root, function()
                    panel:Refresh(false)
                end)
                if Theme and Theme.AttachMenuElevationToRoot then
                    Theme:AttachMenuElevationToRoot(root, panel)
                end
            end)
        end
    end)
    panel.btnCharHistory:SetScript("OnEnter", RenderHubCharHistoryTooltip)
    panel.btnCharHistory:SetScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    panel.btnCharHistory:Hide()

    panel.btnMentionCfg = Theme:CreateButton(rightHdr, 24, 20, "", "primary")
    Theme:ConfigureIconButton(panel.btnMentionCfg, 24, 20, "Interface\\Icons\\INV_Letter_15", {
        size = 16,
        texCoord = { 0.08, 0.92, 0.08, 0.92 },
        title = L["Keywords"],
    })
    panel.btnMentionCfg:SetPoint("RIGHT", 0, 0)
    panel.btnMentionCfg:SetScript("OnClick", function()
        SocialPanels:OpenMentionKeywordsModal()
    end)
    panel.btnMentionCfg:Hide()

    hdrTitle:SetPoint("RIGHT", btnThreadActions, "LEFT", -8, 0)

    local function CopyActiveThreadLog()
        local k = ns.Chat and ns.Chat.activeThreadKey
        if not (k and ns.Chat and ns.Chat.BuildThreadCopyText) then return end
        local copyTxt, copyTitle = ns.Chat:BuildThreadCopyText(k, true)
        if copyTxt == nil then return end
        if copyTxt == "" then
            if ns.Chat.NotifyChatInlineFeedback then
                ns.Chat:NotifyChatInlineFeedback(L["No messages match the active filters to copy."], k, "copy_empty")
            end
            return
        end
        if ns.UI and ns.UI.OpenCopyModal then
            ns.UI:OpenCopyModal(copyTxt, L["Copy Chat: %s"]:format(copyTitle or k), L["Press Ctrl+C to copy the conversation log to clipboard."])
        end
    end

    local function TriggerHubChatWho(rawName, threadKey, fromMessageClick)
        if type(rawName) ~= "string" or rawName == "" then return false end
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(rawName)
        local disp = (parsed and parsed.displayName) or rawName
        if not (ns.Watchlist and ns.Watchlist.CheckCharacter) then
            if ns.Chat and ns.Chat.ExecuteSlashCommand then
                return ns.Chat:ExecuteSlashCommand('/who n-"' .. disp .. '"', true)
            end
            return false
        end
        if ns.Chat and ns.Chat.SetInlineWhoPending then
            ns.Chat:SetInlineWhoPending(disp, threadKey, fromMessageClick == true)
        end
        local ok, reason, rem = ns.Watchlist:CheckCharacter(disp, false, {
            inlineChatOnly = true,
            threadKey = threadKey,
            fromMessageClick = (fromMessageClick == true),
            preferHubFeedback = true,
        })
        if ok then
            return true
        end
        if ns.Chat and ns.Chat.ClearInlineWhoState then
            ns.Chat:ClearInlineWhoState(disp)
        end
        if panel and panel.ShowInlineNotice then
            if reason == "combat" then
                panel:ShowInlineNotice(L["/who paused during combat to prevent UI taint."])
            elseif reason == "cooldown" and rem then
                panel:ShowInlineNotice(L["/who cooldown active (%ds remaining)."]:format(rem))
            elseif reason == "busy" then
                panel:ShowInlineNotice(L["Another /who check is already in progress; wait a moment."])
            end
        end
        return false
    end

    btnThreadActions:SetScript("OnClick", function(selfBtn)
        local k = ns.Chat and ns.Chat.activeThreadKey
        local act = k and ns.Chat and ns.Chat.threads and ns.Chat.threads[k]
        if not k or not act or act.kind == "MENTIONS" then return end
        if not MenuUtil or not MenuUtil.CreateContextMenu then
            CopyActiveThreadLog()
            return
        end
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            if act.kind == "NOTES" then
                root:CreateButton(L["Schedule Message / Reminder..."], function()
                    local draft = (panel._cw and panel._cw.replyInput and panel._cw.replyInput.GetText) and panel._cw.replyInput:GetText() or ""
                    SocialPanels:OpenScheduleMessageModal("notes:self", draft)
                end)
                root:CreateButton(L["Create Checklist..."], function()
                    SocialPanels:OpenCreateChecklistModal("notes:self")
                end)
                if ns.Chat and ns.Chat.ToggleQuickReplyPinned then
                    local qrPinned = ns.Chat.IsQuickReplyPinned and ns.Chat:IsQuickReplyPinned("notes:self") == true
                    root:CreateButton(qrPinned and L["Unpin from Quick Reply"] or L["Pin in Quick Reply"], function()
                        ns.Chat:ToggleQuickReplyPinned("notes:self")
                        panel:Refresh()
                    end)
                end
                if ns.SocialPanels and ns.SocialPanels.OpenStarredMessagesModal then
                    local starIco = (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12)) or ""
                    root:CreateButton(starIco .. L["Starred Messages..."], function()
                        SocialPanels:OpenStarredMessagesModal("notes:self")
                    end)
                end
                root:CreateDivider()
                local fontSubN = root:CreateButton(L["Font Size"])
                for _, fOpt in ipairs({
                    { val = 0, label = L["Default"] },
                    { val = 11, label = L["Small"] .. " (11)" },
                    { val = 13, label = L["Medium"] .. " (13)" },
                    { val = 14, label = L["Large"] .. " (14)" },
                    { val = 16, label = L["Extra Large"] .. " (16)" },
                    { val = 18, label = "18pt" },
                    { val = 20, label = "20pt" },
                }) do
                    fontSubN:CreateRadio(fOpt.label, function()
                        return ((ns.db and ns.db.settings and tonumber(ns.db.settings.chatHubFontSize)) or 0) == fOpt.val
                    end, function()
                        if ns.db and ns.db.settings then ns.db.settings.chatHubFontSize = fOpt.val end
                        if panel.ApplyHubChatFontSize then panel.ApplyHubChatFontSize() end
                        panel._renderedMsgActiveKey = nil
                        panel:Refresh(false)
                    end)
                end
                if type(act.messages) == "table" and #act.messages > 0 then
                    root:CreateButton(L["Copy"], CopyActiveThreadLog)
                    root:CreateDivider()
                    root:CreateButton("|cffff5555" .. L["Clear Notes"] .. "|r", function()
                        if ns.UI and ns.UI.OpenConfirmModal then
                            ns.UI:OpenConfirmModal({
                                title = L["Clear Notes"],
                                message = L["Are you sure you want to clear all saved personal notes?"],
                                confirmText = L["Clear"],
                                onConfirm = function()
                                    if ns.Chat and ns.Chat.ClearHistory then ns.Chat:ClearHistory("notes:self") end
                                end,
                            })
                        elseif ns.Chat and ns.Chat.ClearHistory then
                            ns.Chat:ClearHistory("notes:self")
                        end
                    end)
                end
                return
            end
            if k == "ch:general" and ns.Chat and ns.Chat.AttachGeneralFilterSubmenu then
                ns.Chat:AttachGeneralFilterSubmenu(root, function()
                    panel:Refresh()
                end)
                root:CreateDivider()
            elseif k == "ch:world" and ns.Chat and ns.Chat.PopulateWorldFilterMenu then
                local wfSub = root:CreateButton(L["Filter World Log"])
                if wfSub then
                    ns.Chat:PopulateWorldFilterMenu(wfSub, function()
                        panel:Refresh()
                    end)
                end
                if ns.Chat.SetWorldTabSeparated then
                    root:CreateButton(L["Merge World Logs into General"], function()
                        ns.Chat:SetWorldTabSeparated(false)
                        panel:Refresh()
                        if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                            ns.Theme:NotifyElementHiddenByChromie({
                                key = "hidden_world_tab",
                                title = L["World Tab"],
                                howText = L["To bring the dedicated 'World' tab back anytime, click the top filter bar (or open '...') -> Separate world logs into 'World' tab, or re-enable it in Settings -> General & Tools."],
                                settingsTab = "general",
                                settingsSection = "official",
                                isStillHidden = function()
                                    return ns.Chat and ns.Chat.IsWorldTabSeparated and not ns.Chat:IsWorldTabSeparated()
                                end,
                                onReenable = function()
                                    if ns.Chat and ns.Chat.SetWorldTabSeparated then ns.Chat:SetWorldTabSeparated(true) end
                                    panel:Refresh()
                                end,
                            })
                        end
                    end)
                end
                root:CreateDivider()
            elseif k == "ch:loot" and ns.Chat and ns.Chat.PopulateLootFilterMenu then
                local lfSub = root:CreateButton(L["Filter Loot Log"])
                if lfSub then
                    ns.Chat:PopulateLootFilterMenu(lfSub, function()
                        panel:Refresh()
                    end)
                end
                if ns.Chat.SetLootTabSeparated then
                    root:CreateButton(L["Merge Loot Logs back into Chat"], function()
                        ns.Chat:SetLootTabSeparated(false)
                        panel:Refresh()
                        if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                            ns.Theme:NotifyElementHiddenByChromie({
                                key = "hidden_loot_tab",
                                title = L["Loot Tab"],
                                howText = L["To bring the dedicated 'Loot' tab back anytime, click the top filter bar (or open '...') -> Separate all loot into 'Loot' tab, or re-enable it in Settings -> General & Tools."],
                                settingsTab = "general",
                                settingsSection = "official",
                                isStillHidden = function()
                                    return ns.Chat and ns.Chat.IsLootTabSeparated and not ns.Chat:IsLootTabSeparated()
                                end,
                                onReenable = function()
                                    if ns.Chat and ns.Chat.SetLootTabSeparated then ns.Chat:SetLootTabSeparated(true) end
                                    panel:Refresh()
                                end,
                            })
                        end
                    end)
                end
                root:CreateDivider()
            elseif k == "ch:sc" and ns.Chat and ns.Chat.SetScTabSeparated then
                root:CreateButton(L["Merge SocialCentral Info into General"], function()
                    ns.Chat:SetScTabSeparated(false)
                    panel:Refresh()
                    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                        ns.Theme:NotifyElementHiddenByChromie({
                            key = "hidden_sc_tab",
                            title = "SocialCentral [SC]",
                            howText = L["To bring the dedicated [SC] icon tab back anytime, click the top filter bar (or open '...') -> Separate SocialCentral info into [SC] tab, or re-enable it in Settings -> General & Tools."],
                            settingsTab = "general",
                            settingsSection = "official",
                            isStillHidden = function()
                                return ns.Chat and ns.Chat.IsScTabSeparated and not ns.Chat:IsScTabSeparated()
                            end,
                            onReenable = function()
                                if ns.Chat and ns.Chat.SetScTabSeparated then ns.Chat:SetScTabSeparated(true) end
                                panel:Refresh()
                            end,
                        })
                    end
                end)
                root:CreateDivider()
            end
            local isPinned = ns.Chat and ns.Chat.IsThreadPinned and ns.Chat:IsThreadPinned(k)
            root:CreateButton(isPinned and L["Unpin Conversation"] or L["Pin Conversation"], function()
                if ns.Chat and ns.Chat.ToggleThreadPinned then
                    ns.Chat:ToggleThreadPinned(k)
                    panel:Refresh()
                end
            end)
            if k ~= "notes:self" and k ~= "mentions:radar" and k ~= "ch:world" and k ~= "ch:loot" and k ~= "ch:sc" and k ~= "ch:addons" and ns.Chat and ns.Chat.ToggleQuickReplyPinned then
                local qrPinned = ns.Chat.IsQuickReplyPinned and ns.Chat:IsQuickReplyPinned(k) == true
                root:CreateButton(qrPinned and L["Unpin from Quick Reply"] or L["Pin in Quick Reply"], function()
                    ns.Chat:ToggleQuickReplyPinned(k)
                    panel:Refresh()
                end)
            end
            local whoTarget = ns.QuickReply and ns.QuickReply.ResolveThreadWhoTarget and ns.QuickReply:ResolveThreadWhoTarget(act) or nil
            if whoTarget and ns.Watchlist and ns.Watchlist.CheckCharacter then
                root:CreateButton(L["Check Level & Zone (/who)"], function()
                    TriggerHubChatWho(whoTarget, k, false)
                end)
            end
            local actFavKey = ResolveChatFavKey(act)
            if actFavKey and Store and Store.IsSocialFavorite and Store.ToggleSocialFavorite then
                local isFav = Store:IsSocialFavorite(actFavKey)
                local starMark = Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or ""
                root:CreateButton(isFav and (starMark .. L["Unfavorite"]) or L["Favorite"], function()
                    Store:ToggleSocialFavorite(actFavKey)
                    panel:Refresh()
                end)
            end
            if ns.SocialMemoryUI and ns.SocialMemoryUI.Open then
                root:CreateButton(L["Shared History & Trades..."], function()
                    if whoTarget or act.kind == "WHISPER" then
                        local rawName = whoTarget or act.targetName or act.title
                        local parsedName = rawName and Compat and Compat.ParseCharacterName and Compat.ParseCharacterName(rawName)
                        ns.SocialMemoryUI:Open({
                            playerKey = (parsedName and parsedName.lookupKey) or act.lookupKey or rawName,
                            displayName = (parsedName and parsedName.displayName) or rawName,
                        })
                    else
                        ns.SocialMemoryUI:Open({ tab = "all" })
                    end
                end)
            end
            root:CreateDivider()
            if ns.Chat and ns.Chat.ScheduleMessage then
                root:CreateButton(L["Schedule Message / Reminder..."], function()
                    local draft = (panel._cw and panel._cw.replyInput and panel._cw.replyInput.GetText) and panel._cw.replyInput:GetText() or ""
                    SocialPanels:OpenScheduleMessageModal(ResolveWritableScheduleTarget(k), draft)
                end)
                local starActIco = (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12)) or ""
                root:CreateButton(starActIco .. L["Starred Messages..."], function()
                    SocialPanels:OpenStarredMessagesModal(k)
                end)
                if act.kind == "ROOM" then
                    root:CreateButton(L["Create Room Poll..."], function()
                        SocialPanels:OpenCreatePollModal(k)
                    end)
                    root:CreateButton(L["Create Checklist..."], function()
                        SocialPanels:OpenCreateChecklistModal(k)
                    end)
                end
                if k ~= "ch:general" and k ~= "ch:world" and k ~= "ch:loot" and k ~= "ch:sc" and k ~= "ch:addons" and k ~= "notes:self" and k ~= "mentions:radar" then
                    if ns.Chat.GetChatFolders and ns.Chat.ToggleThreadInFolder then
                        local fSub = root:CreateButton(L["Chat Folders"])
                        for _, fObj in ipairs(ns.Chat:GetChatFolders()) do
                            local fId = fObj.id
                            fSub:CreateCheckbox(fObj.name, function()
                                return ns.Chat:IsThreadInFolder(fId, k)
                            end, function()
                                ns.Chat:ToggleThreadInFolder(fId, k)
                            end)
                        end
                        fSub:CreateButton("+ " .. L["New Chat Folder..."], function()
                            SocialPanels:OpenChatFolderModal(nil, k)
                        end)
                    end
                    if ns.Chat.GetThreadAutoExpire and ns.Chat.SetThreadAutoExpire then
                        local expSub = root:CreateButton(L["Disappearing Messages"])
                        local expDefs = {
                            { id = nil, label = L["Off"] },
                            { id = "24h", label = L["24 Hours"] },
                            { id = "7d", label = L["7 Days"] },
                            { id = "30d", label = L["30 Days"] },
                            { id = "session", label = L["This Session Only"] },
                        }
                        for _, ed in ipairs(expDefs) do
                            expSub:CreateRadio(ed.label, function()
                                return ns.Chat:GetThreadAutoExpire(k) == ed.id
                            end, function()
                                ns.Chat:SetThreadAutoExpire(k, ed.id)
                            end)
                        end
                    end
                    if ns.Chat.ArchiveThread then
                        local isArch = ns.Chat.IsThreadArchived and ns.Chat:IsThreadArchived(k)
                        root:CreateButton(isArch and L["Unarchive Conversation"] or L["Archive Conversation"], function()
                            ns.Chat:ArchiveThread(k, not isArch)
                            panel:Refresh()
                        end)
                    end
                end
                root:CreateDivider()
            end
            local fontSub = root:CreateButton(L["Font Size"])
            local fontOpts = {
                { val = 0, label = L["Default"] },
                { val = 11, label = L["Small"] .. " (11)" },
                { val = 13, label = L["Medium"] .. " (13)" },
                { val = 14, label = L["Large"] .. " (14)" },
                { val = 16, label = L["Extra Large"] .. " (16)" },
                { val = 18, label = "18pt" },
                { val = 20, label = "20pt" },
            }
            for _, fOpt in ipairs(fontOpts) do
                fontSub:CreateRadio(fOpt.label, function()
                    local cur = (ns.db and ns.db.settings and tonumber(ns.db.settings.chatHubFontSize)) or 0
                    return cur == fOpt.val
                end, function()
                    if ns.db and ns.db.settings then
                        ns.db.settings.chatHubFontSize = fOpt.val
                    end
                    if panel.ApplyHubChatFontSize then
                        panel.ApplyHubChatFontSize()
                    end
                    panel._renderedMsgActiveKey = nil
                    panel:Refresh(false)
                end)
            end
            if (act.unread or 0) > 0 then
                root:CreateButton(L["Mark Read"], function()
                    if ns.Chat and ns.Chat.MarkThreadRead then
                        ns.Chat:MarkThreadRead(k)
                        panel:Refresh()
                    end
                end)
            elseif k ~= "ch:general" and k ~= "ch:world" and k ~= "ch:loot" and k ~= "ch:sc" and k ~= "ch:addons" and k ~= "notes:self" and ns.Chat and ns.Chat.MarkThreadUnread then
                root:CreateButton(L["Mark Unread"], function()
                    ns.Chat:MarkThreadUnread(k)
                    panel:Refresh()
                end)
            end
            local hasMsgs = type(act.messages) == "table" and #act.messages > 0
            local canDel = ns.Chat and ns.Chat.CanDeleteThread and ns.Chat:CanDeleteThread(k) and OpenDeleteThreadModal
            if hasMsgs then
                root:CreateButton(L["Copy"], CopyActiveThreadLog)
            end
            if hasMsgs or canDel then
                root:CreateDivider()
            end
            if hasMsgs then
                root:CreateButton("|cffff5555" .. L["Clear Active Chat"] .. "|r", function()
                    local targetKey = k
                    local title = act.title or k
                    if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                        if act.kind == "ROOM" then
                            title = L["Private Room"]
                        elseif (act.kind == "BN_WHISPER" or tostring(title):find("#", 1, true)) and Compat.MaskStreamerBNetName then
                            title = Compat.MaskStreamerBNetName(title)
                        end
                    end
                    if ns.UI and ns.UI.OpenConfirmModal then
                        ns.UI:OpenConfirmModal({
                            title = L["Clear Active Chat"],
                            message = L["Are you sure you want to clear all messages in '%s'?"]:format(title),
                            confirmText = L["Clear"],
                            onConfirm = function()
                                if ns.Chat and ns.Chat.ClearHistory then
                                    ns.Chat:ClearHistory(targetKey)
                                    panel:Refresh()
                                end
                            end,
                        })
                    elseif ns.Chat and ns.Chat.ClearHistory then
                        ns.Chat:ClearHistory(targetKey)
                        panel:Refresh()
                    end
                end)
            end
            if canDel then
                root:CreateButton("|cffff5555" .. L["Delete Conversation"] .. "|r", function()
                    OpenDeleteThreadModal(k, act.title)
                end)
            end
        end)
    end)

    btnMuteThread:SetScript("OnClick", function(selfBtn)
        local k = ns.Chat and ns.Chat.activeThreadKey
        if not (k and ns.Chat) then return end
        if MenuUtil and MenuUtil.CreateContextMenu and ns.Chat.PopulateThreadMuteMenu then
            local thr = ns.Chat.threads and ns.Chat.threads[k]
            local titleStr = (thr and (thr.title or thr.targetName)) or k
            if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                if thr and thr.kind == "ROOM" then
                    titleStr = L["Private Room"]
                elseif ((thr and thr.kind == "BN_WHISPER") or k:sub(1, 3) == "bn:" or tostring(titleStr):find("#", 1, true)) and Compat.MaskStreamerBNetName then
                    titleStr = Compat.MaskStreamerBNetName(titleStr)
                end
            end
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Silence Notifications"] .. ": " .. titleStr)
                ns.Chat:PopulateThreadMuteMenu(root, k, titleStr)
            end)
        else
            ns.Chat:ToggleThreadMuted(k)
        end
    end)

    btnPinLoc:SetScript("OnClick", function()
        local k = ns.Chat and ns.Chat.activeThreadKey
        if k and ns.Chat and ns.Chat.SendLocationPing then
            ns.Chat:SendLocationPing(k)
        end
    end)

    btnRoomInvite:SetScript("OnClick", function()
        local k = ns.Chat and ns.Chat.activeThreadKey
        if k and k:sub(1, 5) == "room:" then
            OpenRoomInviteModal(k:sub(6))
        end
    end)
    btnLeaveRoom:SetScript("OnClick", function()
        local k = ns.Chat and ns.Chat.activeThreadKey
        if k and k:sub(1, 5) == "room:" and ns.Chat then
            local roomId = k:sub(6)
            local thr = ns.Chat.threads and ns.Chat.threads[k]
            local roomTitle = (thr and thr.title) or roomId
            if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                roomTitle = L["Private Room"]
            end
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Leave"],
                    message = L["Are you sure you want to leave room '%s'?"]:format(roomTitle),
                    confirmText = L["Leave"],
                    onConfirm = function()
                        if ns.Chat and ns.Chat.LeaveRoom then
                            ns.Chat:LeaveRoom(roomId)
                        end
                    end,
                })
            else
                ns.Chat:LeaveRoom(roomId)
            end
        end
    end)
    btnTargetCard:SetScript("OnClick", function()
        local k = ns.Chat and ns.Chat.activeThreadKey
        local t = k and ns.Chat and ns.Chat.threads[k]
        if not t then return end
        local rawTarget = t.targetName or t.bnetName or t.title
        local parsed = rawTarget and Compat.ParseCharacterName and Compat.ParseCharacterName(rawTarget)
        local lk = parsed and parsed.lookupKey or rawTarget
        local disp = (parsed and parsed.displayName) or rawTarget
        local ctx = (t.bnetAccountID and {
            lookupKey = parsed and parsed.lookupKey or nil,
            bnetAccountID = t.bnetAccountID,
            bnetName = t.bnetName,
            sources = { bnet = true },
        }) or nil
        if disp or ctx then
            SocialPanels:OpenSocialMetaModal(disp, lk, ctx)
        end
    end)
    btnTargetWho:SetScript("OnClick", function()
        local k = ns.Chat and ns.Chat.activeThreadKey
        local t = k and ns.Chat and ns.Chat.threads[k]
        if not t then return end
        local whoDisp = ns.QuickReply and ns.QuickReply.ResolveThreadWhoTarget and ns.QuickReply:ResolveThreadWhoTarget(t) or nil
        if not whoDisp then
            local rawTarget = t.targetName or (t.kind == "WHISPER" and t.title) or nil
            local parsed = (type(rawTarget) == "string" and rawTarget ~= "" and not rawTarget:find("#", 1, true) and not rawTarget:find("|K", 1, true) and Compat.ParseCharacterName) and Compat.ParseCharacterName(rawTarget) or nil
            whoDisp = parsed and parsed.displayName or rawTarget
        end
        if whoDisp and ns.Watchlist and ns.Watchlist.CheckCharacter then
            TriggerHubChatWho(whoDisp, k, false)
        end
    end)

    local peerBar = CreateFrame("Frame", nil, rightHdr)
    peerBar:SetSize(78, 20)
    peerBar:SetPoint("RIGHT", rightHdr, "RIGHT", 0, 0)

    local peerStatusIcon = peerBar:CreateTexture(nil, "OVERLAY")
    peerStatusIcon:SetSize(12, 12)
    peerStatusIcon:SetPoint("LEFT", 2, 0)
    peerStatusIcon:Hide()

    local peerStatusText = peerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    peerStatusText:SetPoint("LEFT", peerStatusIcon, "RIGHT", 4, 0)
    peerStatusText:SetPoint("RIGHT", peerBar, "RIGHT", -2, 0)
    peerStatusText:SetJustifyH("LEFT")
    peerStatusText:SetWordWrap(false)

    local peerStatusHover = CreateFrame("Frame", nil, peerBar)
    peerStatusHover:SetPoint("TOPLEFT", peerBar, "TOPLEFT", 0, 0)
    peerStatusHover:SetPoint("BOTTOMRIGHT", peerBar, "BOTTOMRIGHT", 0, 0)
    peerStatusHover:EnableMouse(true)
    peerStatusHover:SetScript("OnEnter", function(selfFrm)
        if not GameTooltip or not selfFrm._tipTitle then return end
        GameTooltip:SetOwner(selfFrm, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(selfFrm._tipTitle, 1, 0.9, 0.55, true)
        if selfFrm._tipDesc and selfFrm._tipDesc ~= "" then
            GameTooltip:AddLine(selfFrm._tipDesc, 0.85, 0.88, 0.94, true)
        end
        GameTooltip:Show()
    end)
    peerStatusHover:SetScript("OnLeave", function(selfFrm)
        if GameTooltip and GameTooltip:IsOwned(selfFrm) then GameTooltip:Hide() end
    end)

    local pinnedBanner = CreateFrame("Frame", nil, rightCard, "BackdropTemplate")
    pinnedBanner:SetPoint("TOPLEFT", rightHdr, "BOTTOMLEFT", 0, -5)
    pinnedBanner:SetPoint("TOPRIGHT", rightHdr, "BOTTOMRIGHT", 0, -5)
    pinnedBanner:SetHeight(20)
    Theme:ApplyBackdrop(pinnedBanner, "inset")
    pinnedBanner:Hide()

    local pinnedAccent = pinnedBanner:CreateTexture(nil, "OVERLAY", nil, 1)
    pinnedAccent:SetWidth(2)
    pinnedAccent:SetPoint("TOPLEFT", pinnedBanner, "TOPLEFT", 1, -2)
    pinnedAccent:SetPoint("BOTTOMLEFT", pinnedBanner, "BOTTOMLEFT", 1, 2)
    pinnedAccent:SetTexture(WHITE8X8)
    pinnedAccent:SetVertexColor(1.0, 0.78, 0.24, 0.95)

    local btnUnpinBanner = Theme:CreateButton(pinnedBanner, 20, 18, "x", "default")
    btnUnpinBanner:SetPoint("RIGHT", -2, 0)
    btnUnpinBanner:SetScript("OnClick", function()
        local k = ns.Chat and ns.Chat.activeThreadKey
        if k and ns.Chat and ns.Chat.UnpinMessage and ns.Chat.GetPinnedMessages then
            local pins = ns.Chat:GetPinnedMessages(k)
            local total = #pins
            if total > 0 then
                local idx = math.max(1, math.min(total, tonumber(panel._pinCycleIdx and panel._pinCycleIdx[k]) or total))
                local targetPin = pins[idx]
                ns.Chat:UnpinMessage(k, targetPin and targetPin.id or idx)
                if panel._pinCycleIdx then panel._pinCycleIdx[k] = nil end
            end
        elseif k and panel._pinnedMsgs then
            panel._pinnedMsgs[k] = nil
            panel:Refresh(false)
        end
    end)

    local btnPinNext = Theme:CreateButton(pinnedBanner, 18, 18, ">", "default")
    btnPinNext:SetPoint("RIGHT", btnUnpinBanner, "LEFT", -2, 0)
    btnPinNext:Hide()
    local btnPinPrev = Theme:CreateButton(pinnedBanner, 18, 18, "<", "default")
    btnPinPrev:SetPoint("RIGHT", btnPinNext, "LEFT", -1, 0)
    btnPinPrev:Hide()

    local function CycleHubPin(delta)
        local k = ns.Chat and ns.Chat.activeThreadKey
        if not (k and ns.Chat and ns.Chat.GetPinnedMessages) then return end
        local pins = ns.Chat:GetPinnedMessages(k)
        if #pins <= 1 then return end
        panel._pinCycleIdx = panel._pinCycleIdx or {}
        local cur = tonumber(panel._pinCycleIdx[k]) or #pins
        local nxt = ((cur - 1 + delta) % #pins) + 1
        panel._pinCycleIdx[k] = nxt
        panel:Refresh(false)
    end
    btnPinPrev:SetScript("OnClick", function() CycleHubPin(-1) end)
    btnPinNext:SetScript("OnClick", function() CycleHubPin(1) end)

    local pinnedBannerText = pinnedBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pinnedBannerText:SetPoint("LEFT", 6, 0)
    pinnedBannerText:SetPoint("RIGHT", btnPinPrev, "LEFT", -4, 0)
    pinnedBannerText:SetJustifyH("LEFT")
    pinnedBannerText:SetWordWrap(false)

    pinnedBanner:EnableMouse(true)
    pinnedBanner:SetScript("OnMouseUp", function(_, btn)
        if btn ~= "LeftButton" then return end
        local k = ns.Chat and ns.Chat.activeThreadKey
        if not (k and ns.Chat and ns.Chat.GetPinnedMessages and ns.Chat.FindMessageIndexByRef) then return end
        local pins = ns.Chat:GetPinnedMessages(k)
        if #pins == 0 then return end
        local idx = math.max(1, math.min(#pins, tonumber(panel._pinCycleIdx and panel._pinCycleIdx[k]) or #pins))
        local pinItem = pins[idx]
        local msgIdx = pinItem and ns.Chat:FindMessageIndexByRef(k, pinItem.id) or nil
        if msgIdx and panel._cw and panel._cw.msgFrame and panel._cw.msgFrame.ScrollToMessageIndex then
            local mf = panel._cw.msgFrame
            if not mf:ScrollToMessageIndex(msgIdx) and panel._cw.threadSearch and (panel._cw.threadSearch:GetText() or "") ~= "" then
                panel._cw.threadSearch:SetText("")
                panel:Refresh(false)
                mf:ScrollToMessageIndex(msgIdx)
            end
            panel._scExplicitHistoryBrowse = (not mf.AtBottom) or (mf:AtBottom() == false)
            if panel._cw.SyncHubScrollBottomPill then panel._cw.SyncHubScrollBottomPill(false) end
            if panel._cw.UpdateChatMsgScrollbar then panel._cw.UpdateChatMsgScrollbar() end
            if panel._syncHubStickyHeader then panel._syncHubStickyHeader() end
        elseif panel.ShowTransientStatus then
            panel:ShowTransientStatus("|cffffb347" .. L["Unable to locate that message in current history."] .. "|r", 2.4)
        end
    end)
    pinnedBanner:SetScript("OnEnter", function(selfPin)
        if not GameTooltip then return end
        local k = ns.Chat and ns.Chat.activeThreadKey
        local pins = (k and ns.Chat and ns.Chat.GetPinnedMessages) and ns.Chat:GetPinnedMessages(k) or {}
        GameTooltip:SetOwner(selfPin, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(string.format(L["Pinned (%d)"], #pins), 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Click to jump to this message or cycle pinned items."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    pinnedBanner:SetScript("OnLeave", function(selfPin)
        if GameTooltip and GameTooltip:IsOwned(selfPin) then GameTooltip:Hide() end
    end)

    local replyInput
    local UpdateChatMsgScrollbar
    local SyncHubScrollBottomPill
    local msgFrame = Theme:CreateChatStreamViewport(rightCard, {
        defaultWidth = 460,
        handleWheel = true,
        dragScroll = true,
        onDragScrollUpdate = function()
            panel._scExplicitHistoryBrowse = (msgFrame and msgFrame.AtBottom and msgFrame:AtBottom() == false) and true or nil
            if SyncHubScrollBottomPill then SyncHubScrollBottomPill(false) end
            if UpdateChatMsgScrollbar then UpdateChatMsgScrollbar() end
            if panel._syncHubStickyHeader then panel._syncHubStickyHeader() end
        end,
        onWheelScroll = function(delta)
            if delta and delta > 0 then
                panel._scExplicitHistoryBrowse = true
            elseif msgFrame and msgFrame.AtBottom and msgFrame:AtBottom() ~= false then
                panel._scExplicitHistoryBrowse = nil
            end
        end,
        onLayoutChanged = function()
            if SyncHubScrollBottomPill then SyncHubScrollBottomPill(false) end
            if UpdateChatMsgScrollbar then UpdateChatMsgScrollbar() end
            if panel._syncHubStickyHeader then panel._syncHubStickyHeader() end
        end,
        onBubbleDoubleClick = function(msgIdx, tKey)
            if panel._startHubReplyByIndex then
                panel._startHubReplyByIndex(tKey, msgIdx)
            end
        end,
    })
    msgFrame:SetPoint("TOPLEFT", 10, -60)
    msgFrame:SetPoint("BOTTOMRIGHT", -16, 40)
    msgFrame:SetScript("OnHyperlinkClick", function(selfFrame, link, text, button)
        if type(link) ~= "string" then return end
        if link:find("addon:SCentral:jump:", 1, true) then
            local linkTKey, idxStr = link:match("addon:SCentral:jump:(.+):(%d+)")
            local msgIdx = tonumber(idxStr)
            local tk = (linkTKey and linkTKey ~= "") and linkTKey or (ns.Chat and ns.Chat.activeThreadKey)
            local curT = tk and ns.Chat and ns.Chat.threads and ns.Chat.threads[tk]
            local srcM = curT and curT.messages and msgIdx and curT.messages[msgIdx]
            if srcM and ns.Chat and ns.Chat.FindMessageIndexByReply then
                local jumpIdx = ns.Chat:FindMessageIndexByReply(tk, srcM.replyToMsgId, srcM.replyToSender, srcM.replyToSnippet)
                if jumpIdx and msgFrame.ScrollToMessageIndex then
                    if not msgFrame:ScrollToMessageIndex(jumpIdx) and panel._cw and panel._cw.threadSearch and (panel._cw.threadSearch:GetText() or "") ~= "" then
                        panel._cw.threadSearch:SetText("")
                        panel:Refresh(false)
                        msgFrame:ScrollToMessageIndex(jumpIdx)
                    end
                    panel._scExplicitHistoryBrowse = (not msgFrame.AtBottom) or (msgFrame:AtBottom() == false)
                    if SyncHubScrollBottomPill then SyncHubScrollBottomPill(false) end
                    if UpdateChatMsgScrollbar then UpdateChatMsgScrollbar() end
                    if panel._syncHubStickyHeader then panel._syncHubStickyHeader() end
                elseif panel.ShowTransientStatus then
                    panel:ShowTransientStatus("|cffffb347" .. L["Unable to locate that message in current history."] .. "|r", 2.4)
                end
            end
            return
        elseif link:find("addon:SCentral:react:", 1, true) then
            local linkTKey, idxStr, reactId = link:match("addon:SCentral:react:(.+):(%d+):([^:|]+)")
            local tk = (linkTKey and linkTKey ~= "") and linkTKey or (ns.Chat and ns.Chat.activeThreadKey)
            if tk and idxStr and reactId and ns.Chat and ns.Chat.ToggleReaction then
                ns.Chat:ToggleReaction(tk, tonumber(idxStr), reactId)
            end
            return
        elseif link:find("addon:SCentral:delnote:", 1, true) then
            local noteId = link:match("addon:SCentral:delnote:([^|]+)")
            if noteId and noteId ~= "" and ns.Chat and ns.Chat.DeletePersonalNote then
                if ns.UI and ns.UI.OpenConfirmModal then
                    ns.UI:OpenConfirmModal({
                        title = L["Delete"],
                        message = L["Are you sure you want to delete this personal note?"],
                        confirmText = L["Delete"],
                        onConfirm = function()
                            if ns.Chat and ns.Chat.DeletePersonalNote then
                                ns.Chat:DeletePersonalNote(noteId)
                            end
                        end,
                    })
                else
                    ns.Chat:DeletePersonalNote(noteId)
                end
            end
        elseif link:find("addon:SCentral:url:", 1, true) then
            local encoded = link:match("addon:SCentral:url:([^|]+)")
            if encoded and encoded ~= "" and ns.UI and ns.UI.OpenCopyModal then
                local decoded = (ns.Chat and ns.Chat.DecodeUrlLink) and ns.Chat:DecodeUrlLink(encoded) or encoded
                ns.UI:OpenCopyModal(decoded, L["Copy Link"], L["Press Ctrl+C to copy this link to your clipboard."])
            end
        elseif link:find("addon:SCentral:lootroll:", 1, true) then
            local rollResultId = link:match("addon:SCentral:lootroll:([^|]+)")
            if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
                ns.LootRollUI:OpenResultsWindow((rollResultId and rollResultId ~= "") and rollResultId or nil)
            end
        elseif link:find("addon:SCentral:npc:", 1, true) then
            local npcName = link:match("addon:SCentral:npc:([^|]+)")
            if npcName and npcName ~= "" then
                if button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() and not (IsAltKeyDown and IsAltKeyDown()) and not (IsControlKeyDown and IsControlKeyDown()) then
                    if replyInput and replyInput.HasFocus and replyInput:HasFocus() and replyInput.Insert then
                        local cur = (replyInput.GetText and replyInput:GetText()) or ""
                        local ins = (cur ~= "" and cur:sub(-1) ~= " " and " " or "") .. npcName .. " "
                        pcall(replyInput.Insert, replyInput, ins)
                        return
                    end
                end
                if MenuUtil and MenuUtil.CreateContextMenu then
                    MenuUtil.CreateContextMenu(msgFrame, function(_, root)
                        root:CreateTitle("|cffffa040" .. npcName .. "|r · |cff8b949e" .. L["NPC"] .. "|r")
                        root:CreateButton(L["Copy Name"], function()
                            if ns.UI and ns.UI.OpenCopyModal then
                                ns.UI:OpenCopyModal(npcName, L["Copy Name"])
                            end
                        end)
                    end)
                end
            end
        elseif link:find("addon:SCentral:w:", 1, true) then
            local who = link:match("addon:SCentral:w:([^|]+)")
            if who and who ~= "" then
                if button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() and not (IsAltKeyDown and IsAltKeyDown()) and not (IsControlKeyDown and IsControlKeyDown()) then
                    local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(who)
                    local disp = (parsed and parsed.displayName) or who
                    if replyInput and replyInput.HasFocus and replyInput:HasFocus() and replyInput.Insert then
                        local cur = (replyInput.GetText and replyInput:GetText()) or ""
                        local ins = (cur ~= "" and cur:sub(-1) ~= " " and " " or "") .. disp .. " "
                        pcall(replyInput.Insert, replyInput, ins)
                    elseif not (Compat.IsMe and Compat.IsMe(disp)) then
                        TriggerHubChatWho(disp, ns.Chat and ns.Chat.activeThreadKey, true)
                    end
                    return
                elseif button == "LeftButton" and IsAltKeyDown and IsAltKeyDown() and not (IsControlKeyDown and IsControlKeyDown()) and not (IsShiftKeyDown and IsShiftKeyDown()) and (not ns.db or not ns.db.settings or ns.db.settings.chatModifierQuickActions ~= false) then
                    if InCombatLockdown and InCombatLockdown() then
                        if ns.Chat and ns.Chat.NotifyChatInlineFeedback then
                            ns.Chat:NotifyChatInlineFeedback(L["Unavailable during combat."], ns.Chat.activeThreadKey, "combat_action")
                        else
                            ns:Print("%s", L["Unavailable during combat."])
                        end
                    elseif Compat and Compat.Invite then
                        local invLk = who:lower()
                        if Compat.ParseCharacterFields then
                            local lkRes = Compat.ParseCharacterFields(who)
                            if lkRes and lkRes ~= "" then
                                invLk = lkRes
                            end
                        end
                        local bInv = ns.Social and ns.Social.GetBNetLinkInfo and ns.Social:GetBNetLinkInfo(invLk) or nil
                        Compat.Invite(who, bInv and bInv.bnetAccountID or nil)
                    end
                    return
                elseif button == "LeftButton" and IsControlKeyDown and IsControlKeyDown() and not (IsAltKeyDown and IsAltKeyDown()) and not (IsShiftKeyDown and IsShiftKeyDown()) and (not ns.db or not ns.db.settings or ns.db.settings.chatModifierQuickActions ~= false) then
                    local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(who)
                    local disp = (parsed and parsed.displayName) or who
                    local lk = (parsed and parsed.lookupKey) or disp:lower()
                    if ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
                        ns.SocialPanels:OpenSocialMetaModal(disp, lk, { displayName = disp, lookupKey = lk })
                    end
                    return
                end
                local lookup = who:lower()
                if Compat.ParseCharacterFields then
                    local lkRes = Compat.ParseCharacterFields(who)
                    if lkRes and lkRes ~= "" then
                        lookup = lkRes
                    end
                end
                local bInfo = ns.Social and ns.Social.GetBNetLinkInfo and lookup and ns.Social:GetBNetLinkInfo(lookup)
                local bnetAccId = bInfo and bInfo.bnetAccountID or nil
                local bnetName = bInfo and bInfo.bnetName or nil
                local chatModOn = ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("chat"))
                    or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
                local scConfirmed = chatModOn and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(who, bnetAccId)
                local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
                local tgtFac = Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(who, nil, bnetAccId) or nil
                local isOppFac = (myFac and tgtFac and tgtFac ~= myFac) and true or false
                if button == "RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
                    local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(who)
                    local disp = (parsed and parsed.displayName) or who
                    local lk = (parsed and parsed.lookupKey) or lookup
                    MenuUtil.CreateContextMenu(msgFrame, function(_, root)
                        root:CreateTitle(disp)
                        if scConfirmed and ns.Chat and ns.Chat.OpenDirectConversation then
                            root:CreateButton(L["Whisper in SocialCentral"], function()
                                ns.Chat.focusInputPending = true
                                ns.Chat:OpenDirectConversation({ targetName = who, bnetAccountID = bnetAccId, bnetName = bnetName, autoProbe = true })
                                panel:Refresh(false)
                            end)
                        elseif bnetAccId and Compat.BNetWhisper then
                            root:CreateButton(L["Battle.net Whisper"], function()
                                Compat.BNetWhisper(bnetName, who)
                            end)
                        elseif Compat.Whisper then
                            root:CreateButton(L["WoW Whisper (/w)"], function()
                                Compat.Whisper(disp)
                            end)
                        end
                        if not (Compat.IsMe and Compat.IsMe(disp)) and ns.Watchlist and ns.Watchlist.CheckCharacter then
                            root:CreateButton(L["Check Level & Zone (/who)"], function()
                                TriggerHubChatWho(disp, ns.Chat and ns.Chat.activeThreadKey, true)
                            end)
                        end
                        if not (Compat.IsMe and Compat.IsMe(disp)) and not (Compat.IsInMyGroup and Compat.IsInMyGroup(disp)) and Compat.Invite then
                            root:CreateButton(L["Invite to Group"], function()
                                Compat.Invite(disp, bnetAccId)
                            end)
                        end
                        root:CreateDivider()
                        SocialPanels:PopulatePlayerQuickMenu(root, {
                            displayName = disp,
                            lookupKey = lk,
                            includeFavorite = true,
                            includeWatchlist = true,
                            includeCard = true,
                            includeFlags = true,
                            includeIgnore = true,
                            includeDiplomacy = true,
                            onAfterAction = function()
                                panel:Refresh(false)
                            end,
                        })
                        root:CreateDivider()
                        root:CreateButton(L["Copy Name"], function()
                            if ns.UI and ns.UI.OpenCopyModal then
                                ns.UI:OpenCopyModal(disp, L["Copy Name"])
                            end
                        end)
                    end)
                    return
                end
                if chatModOn and ns.Chat and ns.Chat.OpenDirectConversation and ((not isOppFac) or scConfirmed or bnetAccId ~= nil) then
                    ns.Chat.focusInputPending = true
                    ns.Chat:OpenDirectConversation({ targetName = who, bnetAccountID = bnetAccId, bnetName = bnetName, autoProbe = true })
                    panel:Refresh(false)
                elseif isOppFac and bnetAccId and Compat.BNetWhisper then
                    Compat.BNetWhisper(bnetName, who)
                elseif isOppFac then
                    if ns.Chat and ns.Chat.NotifyChatInlineFeedback then
                        ns.Chat:NotifyChatInlineFeedback(L["Cannot whisper opposing-faction targets unless they are Battle.net friends."], ns.Chat and ns.Chat.activeThreadKey, "opposing_faction")
                    end
                elseif Compat.Whisper then
                    Compat.Whisper(who)
                end
            end
        elseif link:find("addon:SCentral:grp:", 1, true) then
            local idxStr, tKey = link:match("addon:SCentral:grp:(%d+):([^|]+)")
            if idxStr and tKey and Theme and Theme.OpenGroupSnapshotMenu then
                Theme:OpenGroupSnapshotMenu(msgFrame, tKey, tonumber(idxStr))
            end
        elseif link:find("addon:SCentral:guildact:", 1, true) then
            local idxStr, tKey = link:match("addon:SCentral:guildact:(%d+):([^|]+)")
            if idxStr and tKey and ns.Chat and ns.Chat.HandleGuildMilestoneHyperlink then
                ns.Chat:HandleGuildMilestoneHyperlink(tKey, tonumber(idxStr), button, function(prefillTxt)
                    if ns.Chat.activeThreadKey ~= tKey and ns.Chat.SetActiveThread then
                        ns.Chat:SetActiveThread(tKey)
                        panel:Refresh(false)
                    end
                    if replyInput and replyInput.SetText
                        and ((not replyInput.IsShown) or replyInput:IsShown())
                        and ((not replyInput.IsEnabled) or replyInput:IsEnabled())
                    then
                        replyInput:SetText(prefillTxt)
                        if replyInput.SetCursorPosition then replyInput:SetCursorPosition(#prefillTxt) end
                        if replyInput.SetFocus then replyInput:SetFocus() end
                    elseif ns.Chat and ns.Chat.OpenOfficialChatForThread then
                        ns.Chat:OpenOfficialChatForThread(tKey, prefillTxt, false)
                    end
                end)
            end
        elseif link:find("addon:SCentral:spoiler:", 1, true) then
            local spId = link:match("addon:SCentral:spoiler:(.+)")
            if spId and ns.Chat and ns.Chat.RevealSpoiler then
                ns.Chat:RevealSpoiler(spId)
                panel._renderedMsgActiveKey = nil
                panel:Refresh(false)
            end
        elseif link:find("addon:SCentral:chk:", 1, true) then
            local tk, idxS, itemS = link:match("addon:SCentral:chk:(.+):(%d+):(%d+)")
            if tk and idxS and itemS and ns.Chat and ns.Chat.ToggleChecklistItem then
                ns.Chat:ToggleChecklistItem(tk, tonumber(idxS), tonumber(itemS))
            end
        elseif link:find("addon:SCentral:poll:", 1, true) then
            local tk, idxS, optS = link:match("addon:SCentral:poll:(.+):(%d+):(%d+)")
            if tk and idxS and optS and ns.Chat and ns.Chat.VoteRoomPoll then
                ns.Chat:VoteRoomPoll(tk, tonumber(idxS), tonumber(optS))
            end
        elseif link:find("addon:SCentral:sched:", 1, true) then
            local tk = link:match("addon:SCentral:sched:(.+)")
            SocialPanels:OpenScheduleMessageModal(tk)
        elseif link:find("addon:SCentral:charhist:", 1, true) then
            local tk, act = link:match("addon:SCentral:charhist:(.+):([^:|]+)")
            local targetKey = (tk and tk ~= "") and tk or (ns.Chat and ns.Chat.activeThreadKey)
            if targetKey and ns.Chat then
                if act == "all" and ns.Chat.SetThreadCharHistoryFilter then
                    ns.Chat:SetThreadCharHistoryFilter(targetKey, "all")
                    panel:Refresh(false)
                elseif act == "menu" and MenuUtil and MenuUtil.CreateContextMenu and ns.Chat.PopulateCharHistoryFilterMenu then
                    local anchor = (panel.btnCharHistory and panel.btnCharHistory:IsShown() and panel.btnCharHistory) or msgFrame
                    MenuUtil.CreateContextMenu(anchor, function(_, root)
                        ns.Chat:PopulateCharHistoryFilterMenu(targetKey, root, function()
                            panel:Refresh(false)
                        end)
                        if Theme and Theme.AttachMenuElevationToRoot then
                            Theme:AttachMenuElevationToRoot(root, panel)
                        end
                    end)
                end
            end
        elseif link:find("addon:SCentral:genfilter:", 1, true) then
            local act = link:match("addon:SCentral:genfilter:([^:|]+)")
            if ns.Chat then
                if act == "all" and ns.Chat.ApplyGeneralFilterPreset then
                    ns.Chat:ApplyGeneralFilterPreset("all")
                    panel:Refresh(false)
                elseif act == "menu" and MenuUtil and MenuUtil.CreateContextMenu and ns.Chat.PopulateGeneralFilterMenu then
                    local anchor = (panel.btnGenFilter and panel.btnGenFilter:IsShown() and panel.btnGenFilter) or msgFrame
                    MenuUtil.CreateContextMenu(anchor, function(_, root)
                        ns.Chat:PopulateGeneralFilterMenu(root, function()
                            panel:Refresh(false)
                        end)
                        if Theme and Theme.AttachMenuElevationToRoot then
                            Theme:AttachMenuElevationToRoot(root, panel)
                        end
                    end)
                end
            end
        elseif link:find("addon:SCentral:tabfilter:", 1, true) then
            local tk, act = link:match("addon:SCentral:tabfilter:(.+):([^:|]+)")
            if act == "all" and ns.Chat then
                if tk == "ch:world" and ns.Chat.SetWorldTabFilter then
                    ns.Chat:SetWorldTabFilter("all")
                elseif tk == "ch:loot" and ns.Chat.SetLootTabFilter then
                    ns.Chat:SetLootTabFilter("all")
                end
                panel:Refresh(false)
            end
        elseif link:find("addon:SCentral:thread:", 1, true) then
            local targetTk = link:match("addon:SCentral:thread:([^|]+)")
            if targetTk and targetTk ~= "" and ns.Chat and ns.Chat.threads and ns.Chat.SetActiveThread then
                if (not ns.Chat.threads[targetTk]) and ns.Chat.EnsureThreadForTabNavigation then
                    ns.Chat:EnsureThreadForTabNavigation(targetTk)
                end
                if ns.Chat.threads[targetTk] then
                    ns.Chat:SetActiveThread(targetTk, false)
                    panel:Refresh(false)
                end
            end
        elseif link:find("addon:SCentral:notetag:", 1, true) then
            local tagName = link:match("addon:SCentral:notetag:([^|]+)")
            SocialPanels:SetNotesTagFilter(tagName)
        elseif link:find("addon:SCentral:msgact:", 1, true) then
            local idxStr, linkTKey = link:match("addon:SCentral:msgact:(%d+):?([^|]*)")
            local idx = tonumber(idxStr)
            local k = (type(linkTKey) == "string" and linkTKey ~= "") and linkTKey or (ns.Chat and ns.Chat.activeThreadKey)
            local t = k and ns.Chat and ns.Chat.threads and ns.Chat.threads[k]
            local entry = idx and t and t.messages and t.messages[idx]
            if entry and MenuUtil and MenuUtil.CreateContextMenu then
                local rawPlain
                if ns.Chat and ns.Chat.ExtractPlainTextForCompose then
                    rawPlain = ns.Chat:ExtractPlainTextForCompose(entry, true)
                else
                    rawPlain = tostring(entry.text or "")
                    local tags = (ns.Chat and ns.Chat._RICH_LINK_TAGS) or SocialPanels._RICH_LINK_TAGS
                    if not tags then
                        tags = { "item", "spell", "ach", "quest", "enchant" }
                        SocialPanels._RICH_LINK_TAGS = tags
                    end
                    for _, tag in ipairs(tags) do
                        rawPlain = rawPlain:gsub("{" .. tag .. ":%d+:([^}]+)}", "[%1]")
                    end
                    rawPlain = rawPlain:gsub("|TInterface\\TargetingFrame\\UI%-RaidTargetingIcon_(%d):[^|]*|t", "{rt%1}")
                        :gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
                end
                local senderLbl = entry.sender or t.title or "?"
                MenuUtil.CreateContextMenu(msgFrame, function(_, root)
                    local titleSender = senderLbl
                    if Compat.IsStreamerMode and Compat.IsStreamerMode()
                        and (t.kind == "BN_WHISPER" or tostring(titleSender):find("#", 1, true))
                        and Compat.MaskStreamerBNetName
                    then
                        titleSender = Compat.MaskStreamerBNetName(titleSender)
                    end
                    local mTsVal = tonumber(entry.ts) or 0
                    local menuTitle = (mTsVal > 0) and (titleSender .. " · " .. date("%H:%M", mTsVal)) or titleSender
                    root:CreateTitle(menuTitle)
                    local isNpcMsg = (ns.Chat and ns.Chat.IsNpcOrNonPlayerEntry and ns.Chat:IsNpcOrNonPlayerEntry(entry)) == true
                    local senderRaw = entry.senderCharName or (entry.incoming and entry.sender) or nil
                    local canActSender = entry.incoming == true
                        and (not isNpcMsg)
                        and type(senderRaw) == "string" and senderRaw ~= "" and senderRaw ~= "?"
                        and (not senderRaw:find("#", 1, true))
                        and (t.kind ~= "WHISPER" and t.kind ~= "BN_WHISPER")
                        and (not entry.isStatusNotice) and (not entry.isSystem)
                        and (not (Compat.IsMe and Compat.IsMe(senderRaw)))
                    if canActSender then
                        local sParsed = Compat.ParseCharacterName and Compat.ParseCharacterName(senderRaw)
                        local sDisp = (sParsed and sParsed.displayName) or senderRaw
                        local sLk = (sParsed and sParsed.lookupKey) or sDisp:lower()
                        local bInfo = ns.Social and ns.Social.GetBNetLinkInfo and sLk and ns.Social:GetBNetLinkInfo(sLk) or nil
                        local bnetAccId = bInfo and bInfo.bnetAccountID or nil
                        local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
                        local tgtFac = Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(sDisp, nil, bnetAccId) or nil
                        local isOppFac = (myFac and tgtFac and tgtFac ~= myFac) and true or false
                        local scConfirmed = ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(sDisp, bnetAccId)
                        if (not isOppFac) or scConfirmed or bnetAccId ~= nil then
                            root:CreateButton(string.format(L["Whisper %s"], sDisp), function()
                                if ns.Chat and ns.Chat.OpenDirectConversation then
                                    ns.Chat.focusInputPending = true
                                    ns.Chat:OpenDirectConversation({
                                        targetName = sDisp,
                                        bnetAccountID = bnetAccId,
                                        bnetName = bInfo and bInfo.bnetName or nil,
                                        autoProbe = true,
                                    })
                                    panel:Refresh(false)
                                end
                            end)
                        end
                        if t.kind ~= "MENTIONS" then
                            root:CreateButton(string.format(L["Reply with @%s"], sDisp), function()
                                local tok = "@" .. sDisp .. " "
                                local cur = replyInput:GetText() or ""
                                local nextTxt = (cur == "" or cur:sub(-1) == " ") and (cur .. tok) or (cur .. " " .. tok)
                                replyInput:SetText(nextTxt)
                                if replyInput.SetCursorPosition then replyInput:SetCursorPosition(#nextTxt) end
                                if replyInput.SetFocus then replyInput:SetFocus() end
                            end)
                        end
                    end
                    if k == "ch:general" and tonumber(entry.channelId) and ns.Chat and ns.Chat.SetGeneralTargetChannel then
                        local msgChId = tonumber(entry.channelId)
                        root:CreateButton(string.format(L["Switch to /%s"], tostring(msgChId)), function()
                            if SocialPanels.FlushActiveChatDraft then
                                SocialPanels:FlushActiveChatDraft()
                            end
                            ns.Chat:SetGeneralTargetChannel(msgChId)
                            panel:Refresh(false)
                            if replyInput.SetFocus then replyInput:SetFocus() end
                        end)
                    end
                    if t.kind ~= "MENTIONS" and not entry.deleted and not entry.isStatusNotice and not entry.isSystem and not entry.noSenderColon and not entry.guildEventKind then
                        root:CreateButton(L["Quote Reply"], function()
                            if panel._startHubReplyByIndex then
                                panel._startHubReplyByIndex(k, idx)
                            end
                        end)
                    end
                    if not entry.deleted and not entry.isStatusNotice and not entry.isSystem and not entry.noSenderColon and not entry.guildEventKind and ns.Chat and ns.Chat.PinMessage and ns.Chat.GetPinnedMessages then
                        local refId = ns.Chat.GetMessageRef and ns.Chat:GetMessageRef(entry) or nil
                        local curPins = ns.Chat:GetPinnedMessages(k)
                        local alreadyPinned = false
                        local matchHead = (Compat and Compat.TruncateUtf8) and Compat.TruncateUtf8(rawPlain, 18) or rawPlain:sub(1, 18)
                        for _, pItem in ipairs(curPins) do
                            if pItem and ((refId and pItem.id == refId) or (pItem.ts == entry.ts and pItem.preview and matchHead ~= "" and pItem.preview:find(matchHead, 1, true))) then
                                alreadyPinned = true
                                break
                            end
                        end
                        if alreadyPinned and ns.Chat.UnpinMessage then
                            root:CreateButton(L["Unpin"], function()
                                ns.Chat:UnpinMessage(k, refId)
                            end)
                        else
                            root:CreateButton(L["Pin Message"], function()
                                ns.Chat:PinMessage(k, idx)
                            end)
                        end
                    end
                    local canReact = (not entry.deleted) and (
                        (k == "notes:self")
                        or ((t.kind == "WHISPER" or t.kind == "BN_WHISPER") and entry.viaAddon == true and type(entry.deliveryMsgId) == "string")
                        or (t.kind == "ROOM" and type(entry.roomMsgSig) == "string")
                    )
                    if canReact and ns.Chat and ns.Chat.GetReactionCatalog and ns.Chat.ToggleReaction then
                        local reactSub = root:CreateButton(L["React"])
                        for _, rDef in ipairs(ns.Chat:GetReactionCatalog()) do
                            local rId = rDef.id
                            reactSub:CreateButton("|T" .. rDef.icon .. ":12:12:0:-1|t " .. rDef.label, function()
                                ns.Chat:ToggleReaction(k, idx, rId)
                            end)
                        end
                    end
                    local canEditMsg, canDeleteMsg = false, false
                    if ns.Chat and ns.Chat.CanEditOrDeleteMessage then
                        canEditMsg, canDeleteMsg = ns.Chat:CanEditOrDeleteMessage(k, idx)
                    end
                    if canEditMsg then
                        root:CreateButton(L["Edit Message"], function()
                            if panel._startHubEditByIndex then
                                panel._startHubEditByIndex(k, idx)
                            end
                        end)
                    end
                    if canDeleteMsg and ns.Chat and ns.Chat.DeleteMessage then
                        root:CreateButton("|cfff54747" .. L["Delete Message"] .. "|r", function()
                            local confirmMsg = (k == "notes:self")
                                and L["Are you sure you want to delete this personal note?"]
                                or L["Are you sure you want to delete this message?"]
                            if ns.UI and ns.UI.OpenConfirmModal then
                                ns.UI:OpenConfirmModal({
                                    title = L["Delete Message"],
                                    message = confirmMsg,
                                    confirmText = L["Delete"],
                                    onConfirm = function()
                                        if ns.Chat and ns.Chat.DeleteMessage then
                                            ns.Chat:DeleteMessage(k, idx)
                                        end
                                    end,
                                })
                            else
                                ns.Chat:DeleteMessage(k, idx)
                            end
                        end)
                    elseif k ~= "notes:self" and not entry.deleted and ns.Chat and ns.Chat.SavePersonalNote then
                        root:CreateButton(L["Save to Personal Notes"], function()
                            if ns.Chat:SavePersonalNote("[" .. titleSender .. "] " .. rawPlain) then
                                if panel.ShowTransientStatus then
                                    panel:ShowTransientStatus(
                                        "|cff3fb950" .. L["Saved to Personal Notes."] .. "|r",
                                        2.6,
                                        L["Personal Notes"],
                                        L["Saved permanently until you delete them."],
                                        0.35, 0.90, 0.45,
                                        "Interface\\Buttons\\UI-GuildButton-PublicNote-Up"
                                    )
                                else
                                    panel:Refresh(false)
                                end
                            end
                        end)
                    end
                    if isNpcMsg and not entry.deleted and type(titleSender) == "string" and titleSender ~= "" and titleSender ~= "?" then
                        root:CreateButton(L["Copy Name"], function()
                            if ns.UI and ns.UI.OpenCopyModal then
                                ns.UI:OpenCopyModal(titleSender, L["Copy Name"])
                            end
                        end)
                    end
                    if not entry.deleted and not entry.isStatusNotice and not entry.isSystem and not entry.noSenderColon and not entry.guildEventKind and ns.Chat then
                        if ns.Chat.IsMessageStarred and ns.Chat.ToggleStarMessage then
                            local isStar = ns.Chat:IsMessageStarred(k, entry)
                            local starRowIco = (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12)) or ""
                            root:CreateButton(starRowIco .. (isStar and L["Unstar Message"] or L["Star Message"]), function()
                                ns.Chat:ToggleStarMessage(k, idx)
                            end)
                        end
                        root:CreateButton(L["Forward Message..."], function()
                            SocialPanels:OpenForwardMessageModal(k, idx)
                        end)
                        if ns.Chat.ScheduleMessage then
                            root:CreateButton(L["Schedule Message..."], function()
                                SocialPanels:OpenScheduleMessageModal(k, rawPlain)
                            end)
                        end
                    end
                    if not entry.deleted then
                        root:CreateButton(L["Copy Message"], function()
                            if ns.UI and ns.UI.OpenCopyModal then
                                local copyBody = rawPlain
                                if entry.replyToSender and entry.replyToSnippet then
                                    copyBody = "> " .. tostring(entry.replyToSender) .. ": \"" .. tostring(entry.replyToSnippet) .. "\" — " .. copyBody
                                end
                                ns.UI:OpenCopyModal(titleSender .. ": " .. copyBody, L["Copy Message"], L["Press Ctrl+C to copy this message."])
                            end
                        end)
                    end
                end)
            end
        elseif not link:find("^addon:") then
            if Theme and Theme.HandleGameHyperlinkClick then
                Theme:HandleGameHyperlinkClick(link, text, button, selfFrame, replyInput)
            elseif _G.ChatFrame_OnHyperlinkShow then
                pcall(_G.ChatFrame_OnHyperlinkShow, selfFrame, link, text, button)
            elseif _G.SetItemRef and not (InCombatLockdown and InCombatLockdown()) then
                pcall(_G.SetItemRef, link, text, button, selfFrame)
            end
        end
    end)
    if Theme and Theme.ShowHyperlinkTooltip then
        msgFrame:SetScript("OnHyperlinkEnter", function(selfFrame, link)
            Theme:ShowHyperlinkTooltip(selfFrame, link)
        end)
        msgFrame:SetScript("OnHyperlinkLeave", function(selfFrame)
            Theme:HideHyperlinkTooltip(selfFrame)
        end)
    end
    local msgScrollTrack = CreateFrame("Frame", nil, rightCard)
    msgScrollTrack:SetWidth(4)
    msgScrollTrack:SetPoint("TOPLEFT", msgFrame, "TOPRIGHT", 3, -2)
    msgScrollTrack:SetPoint("BOTTOMLEFT", msgFrame, "BOTTOMRIGHT", 3, 2)
    local trackBg = msgScrollTrack:CreateTexture(nil, "BACKGROUND")
    trackBg:SetAllPoints()
    trackBg:SetTexture(WHITE8X8)
    trackBg:SetVertexColor(1, 1, 1, 0.08)
    local msgScrollThumb = CreateFrame("Button", nil, msgScrollTrack)
    msgScrollThumb:SetWidth(4)
    msgScrollThumb:SetHeight(24)
    msgScrollThumb:SetPoint("TOP", msgScrollTrack, "TOP", 0, 0)
    local thumbTex = msgScrollThumb:CreateTexture(nil, "OVERLAY")
    thumbTex:SetAllPoints()
    thumbTex:SetTexture(WHITE8X8)
    thumbTex:SetVertexColor(0.85, 0.72, 0.35, 0.65)
    msgScrollThumb._tex = thumbTex
    msgScrollTrack:Hide()

    UpdateChatMsgScrollbar = function()
        local maxRange = 0
        local off = 0
        local visFrac = nil
        if msgFrame._isStreamViewport and msgFrame.GetScrollMetrics then
            local pxOff, pxMax, vpH, totH = msgFrame:GetScrollMetrics()
            off = pxOff or 0
            maxRange = pxMax or 0
            if totH and totH > 0 and vpH and vpH > 0 then
                visFrac = math.max(0.08, math.min(1.0, vpH / totH))
            end
        else
            local numMsgs = (msgFrame.GetNumMessages and msgFrame:GetNumMessages()) or 0
            if msgFrame.GetMaxScrollRange then
                local okR, rng = pcall(msgFrame.GetMaxScrollRange, msgFrame)
                if okR and type(rng) == "number" and rng > 0 then
                    maxRange = rng
                end
            elseif numMsgs > 12 then
                maxRange = numMsgs - 12
            end
            off = (msgFrame.GetScrollOffset and msgFrame:GetScrollOffset()) or 0
        end
        if maxRange <= 0 and off <= 0 then
            msgScrollTrack:Hide()
            return
        end
        local effMax = math.max(1, maxRange, off)
        local trackH = msgScrollTrack:GetHeight() or 0
        if trackH < 20 then
            msgScrollTrack:Hide()
            return
        end
        msgScrollTrack:Show()
        local thumbH
        if visFrac then
            thumbH = math.max(18, math.min(trackH, math.floor(trackH * visFrac + 0.5)))
        else
            local visLines = (msgFrame.GetNumVisibleLines and msgFrame:GetNumVisibleLines()) or 14
            local totalEst = math.max(effMax + visLines, 1)
            thumbH = math.max(18, math.min(trackH, math.floor(trackH * (visLines / totalEst) + 0.5)))
        end
        if math.abs((msgScrollThumb:GetHeight() or 0) - thumbH) >= 1 then
            msgScrollThumb:SetHeight(thumbH)
        end
        local travel = math.max(0, trackH - thumbH)
        local fracFromTop = 1.0 - math.max(0.0, math.min(1.0, off / effMax))
        local yOff = -math.floor(fracFromTop * travel + 0.5)
        msgScrollThumb:ClearAllPoints()
        msgScrollThumb:SetPoint("TOP", msgScrollTrack, "TOP", 0, yOff)
    end

    local btnScrollBottom
    SyncHubScrollBottomPill = function(resetCount)
        if not btnScrollBottom then return end
        local atBot = (not msgFrame.AtBottom) or (msgFrame:AtBottom() ~= false)
        if resetCount or atBot then
            panel._scrollUnreadNew = 0
        end
        local n = panel._scrollUnreadNew or 0
        local wantTxt = (n > 0) and ("v " .. L["Latest"] .. " |cff4ade80(" .. tostring(n) .. ")|r") or ("v " .. L["Latest"])
        if btnScrollBottom._scLastPillTxt ~= wantTxt then
            btnScrollBottom._scLastPillTxt = wantTxt
            Theme:SetButtonText(btnScrollBottom, wantTxt)
            Theme:AutoFitButton(btnScrollBottom, 60, 12, 140)
        end
        btnScrollBottom:SetShown(not atBot)
    end

    if Theme and Theme.CreateStickySectionBar then
        panel._stickyHeader = Theme:CreateStickySectionBar(rightCard, function()
            SyncHubScrollBottomPill(false)
            UpdateChatMsgScrollbar()
            if panel._syncHubStickyHeader then
                panel._syncHubStickyHeader()
            end
        end)
        if panel._stickyHeader then
            panel._stickyHeader:SetFrameLevel((msgFrame:GetFrameLevel() or 2) + 3)
            if Theme.AttachWheelForwarder then
                Theme:AttachWheelForwarder(panel._stickyHeader, msgFrame)
            end
        end
    end

    function panel._syncHubStickyHeader(palOverride)
        local bar = panel._stickyHeader
        if not bar then return end
        local hasPinned = (panel._hasHubPinnedBanner == true)
        local hasActive = (panel._hasHubActiveThread == true)
        local lineCount = panel._hubLineCount or 0
        local qActive = (panel._hubSearchActive == true)
        local isGroupAct = (panel._hubIsGroupThread == true)
        local wantShow = false
        if hasActive and lineCount > 0 and (not qActive) and Theme and Theme.SyncStickySectionBar then
            local pal = palOverride or Theme:GetPalette()
            wantShow = Theme:SyncStickySectionBar(bar, msgFrame, panel._msgTrackState, isGroupAct, pal)
        else
            bar._activeSec = nil
            bar:Hide()
        end
        local hasNotesBar = (panel._hasHubNotesBar == true)
        local hasReplyBanner = (panel._hasHubReplyBanner == true)
        local hasDueBanner = (panel._hasHubDueBanner == true)
        local sig = (hasNotesBar and "N" or "") .. (hasPinned and "P" or "") .. (wantShow and "S" or "") .. (hasReplyBanner and "R" or "") .. (hasDueBanner and "D" or "")
        if panel._msgFrameTopLayoutSig ~= sig then
            panel._msgFrameTopLayoutSig = sig
            local topBase = hasNotesBar and panel._notesFilterBar or rightHdr
            local topBaseGap = hasNotesBar and -3 or -5
            if hasPinned then
                pinnedBanner:ClearAllPoints()
                pinnedBanner:SetPoint("TOPLEFT", topBase, "BOTTOMLEFT", 0, topBaseGap)
                pinnedBanner:SetPoint("TOPRIGHT", topBase, "BOTTOMRIGHT", 0, topBaseGap)
            end
            if wantShow then
                bar:ClearAllPoints()
                if hasPinned then
                    bar:SetPoint("TOPLEFT", pinnedBanner, "BOTTOMLEFT", 0, -2)
                    bar:SetPoint("TOPRIGHT", pinnedBanner, "BOTTOMRIGHT", 0, -2)
                else
                    bar:SetPoint("TOPLEFT", topBase, "BOTTOMLEFT", 0, topBaseGap)
                    bar:SetPoint("TOPRIGHT", topBase, "BOTTOMRIGHT", 0, topBaseGap)
                end
            end
            msgFrame:ClearAllPoints()
            msgFrame:SetPoint("TOPLEFT", 10, -( (hasNotesBar and 24 or 0) + ((hasPinned and wantShow and 82) or ((hasPinned or wantShow) and 60) or 38) ))
            msgFrame:SetPoint("BOTTOMRIGHT", -16, 40 + (hasReplyBanner and 20 or 0) + (hasDueBanner and 24 or 0))
            UpdateChatMsgScrollbar()
        end
    end

    local function ApplyHubChatFontSize()
        local sz = (ns.db and ns.db.settings and tonumber(ns.db.settings.chatHubFontSize)) or 0
        local offPath, offSize, offFlags
        if Theme.GetAddonChatFontSpec then
            offPath, offSize, offFlags = Theme:GetAddonChatFontSpec()
        else
            offPath, offSize, offFlags = Theme:GetOfficialChatFontSpec()
        end
        local targetSize = (sz >= 10 and sz <= 24) and sz or (offSize or 14)
        local fontPath = offPath or ((msgFrame.GetFont and msgFrame:GetFont()) or "Fonts\\FRIZQT__.TTF")
        local fontFlags = offFlags or ""
        local fontSig = tostring(fontPath) .. ":" .. tostring(targetSize) .. ":" .. tostring(fontFlags)
        if panel._lastHubFontSig == fontSig then
            return
        end
        panel._lastHubFontSig = fontSig
        if msgFrame.SetFont then
            pcall(msgFrame.SetFont, msgFrame, fontPath, targetSize, fontFlags)
        end
        if replyInput and replyInput.SetFont then
            pcall(replyInput.SetFont, replyInput, fontPath, targetSize, fontFlags)
            if replyInput.placeholder and replyInput.placeholder.SetFont then
                pcall(replyInput.placeholder.SetFont, replyInput.placeholder, fontPath, targetSize, fontFlags)
            end
        end
        if msgFrame.SetShadowColor then
            msgFrame:SetShadowColor(0, 0, 0, 0.95)
        end
        if msgFrame.SetShadowOffset then
            msgFrame:SetShadowOffset(1, -1)
        end
    end
    panel.ApplyHubChatFontSize = ApplyHubChatFontSize

    if not msgScrollThumb._dragOnUpdateFn then
        msgScrollThumb._dragOnUpdateFn = function()
            if not msgScrollThumb._dragging or not IsMouseButtonDown("LeftButton") then
                msgScrollThumb._dragging = false
                msgScrollThumb:SetScript("OnUpdate", nil)
                return
            end
            local _, cy = GetCursorPosition()
            local dy = (cy / (msgScrollThumb._dragScale or 1)) - (msgScrollThumb._dragStartY or 0)
            local maxR = msgScrollThumb._dragMaxR or 1
            local newOff = math.max(0, math.min(maxR, math.floor((msgScrollThumb._dragStartOff or 0) + (dy / (msgScrollThumb._dragTravel or 1)) * maxR + 0.5)))
            if msgFrame.SetScrollOffset then
                msgFrame:SetScrollOffset(newOff)
            end
            if msgFrame.AtBottom and msgFrame:AtBottom() ~= false then
                panel._scExplicitHistoryBrowse = nil
            elseif (msgScrollThumb._dragStartOff or 0) < newOff and newOff >= 12 then
                panel._scExplicitHistoryBrowse = true
            end
            SyncHubScrollBottomPill(false)
            UpdateChatMsgScrollbar()
            if panel._syncHubStickyHeader then panel._syncHubStickyHeader() end
        end
    end
    msgScrollThumb:SetScript("OnMouseDown", function(_, mouseBtn)
        if mouseBtn ~= "LeftButton" then return end
        local _, curY = GetCursorPosition()
        local scale = msgScrollTrack:GetEffectiveScale() or 1
        local maxR = (msgFrame.GetMaxScrollRange and msgFrame:GetMaxScrollRange()) or 1
        if maxR < 1 then maxR = 1 end
        local trackH = math.max(20, msgScrollTrack:GetHeight() or 100)
        msgScrollThumb._dragScale = scale
        msgScrollThumb._dragStartY = curY / scale
        msgScrollThumb._dragStartOff = (msgFrame.GetScrollOffset and msgFrame:GetScrollOffset()) or 0
        msgScrollThumb._dragMaxR = maxR
        msgScrollThumb._dragTravel = math.max(1, trackH - (msgScrollThumb:GetHeight() or 24))
        msgScrollThumb._dragging = true
        msgScrollThumb:SetScript("OnUpdate", msgScrollThumb._dragOnUpdateFn)
    end)

    btnScrollBottom = Theme:CreateButton(rightCard, 74, 20, "v " .. L["Latest"], "default")
    Theme:AutoFitButton(btnScrollBottom, 60, 12, 118)
    btnScrollBottom._scLastPillTxt = "v " .. L["Latest"]
    btnScrollBottom:SetPoint("BOTTOMRIGHT", msgFrame, "BOTTOMRIGHT", -4, 4)
    btnScrollBottom._scLevelOffset = 5
    btnScrollBottom:SetFrameLevel((msgFrame:GetFrameLevel() or 2) + 5)
    btnScrollBottom:Hide()
    if Theme and Theme.AttachWheelForwarder then
        Theme:AttachWheelForwarder(btnScrollBottom, msgFrame)
        Theme:AttachWheelForwarder(rightCard, msgFrame)
        Theme:AttachWheelForwarder(msgScrollTrack, msgFrame)
        Theme:AttachWheelForwarder(msgScrollThumb, msgFrame)
        if pinnedBanner then
            Theme:AttachWheelForwarder(pinnedBanner, msgFrame)
        end
    end
    btnScrollBottom:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["Jump to latest messages"], 1.0, 0.85, 0.25)
        GameTooltip:Show()
    end)
    btnScrollBottom:SetScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    btnScrollBottom:SetScript("OnClick", function()
        panel._scExplicitHistoryBrowse = nil
        if msgFrame.ScrollToBottom then
            msgFrame:ScrollToBottom()
        end
        SyncHubScrollBottomPill(true)
        UpdateChatMsgScrollbar()
        if panel._syncHubStickyHeader then panel._syncHubStickyHeader() end
    end)

    local composer = CreateFrame("Frame", nil, rightCard)
    composer:SetPoint("BOTTOMLEFT", 8, 6)
    composer:SetPoint("BOTTOMRIGHT", -8, 6)
    composer:SetHeight(26)
    panel._composer = composer

    do
        local rb = CreateFrame("Frame", nil, rightCard, "BackdropTemplate")
        rb:SetPoint("BOTTOMLEFT", composer, "TOPLEFT", 0, 2)
        rb:SetPoint("BOTTOMRIGHT", composer, "TOPRIGHT", 0, 2)
        rb:SetHeight(18)
        Theme:ApplyBackdrop(rb, "inset")
        local rbAcc = rb:CreateTexture(nil, "OVERLAY", nil, 1)
        rbAcc:SetWidth(2)
        rbAcc:SetPoint("TOPLEFT", rb, "TOPLEFT", 1, -2)
        rbAcc:SetPoint("BOTTOMLEFT", rb, "BOTTOMLEFT", 1, 2)
        rbAcc:SetTexture(WHITE8X8)
        rbAcc:SetVertexColor(0.35, 0.74, 1.0, 0.95)
        local rbClose = Theme:CreateButton(rb, 18, 16, "x", "default")
        rbClose:SetPoint("RIGHT", rb, "RIGHT", -2, 0)
        rbClose:HookScript("OnEnter", function(selfBtn)
            if not GameTooltip then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(L["Cancel"], 1.0, 0.85, 0.25)
            GameTooltip:AddLine("Esc", 0.72, 0.80, 0.90)
            GameTooltip:Show()
        end)
        rbClose:HookScript("OnLeave", function(selfBtn)
            if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
        end)
        local rbTxt = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rbTxt:SetPoint("LEFT", rb, "LEFT", 7, 0)
        rbTxt:SetPoint("RIGHT", rbClose, "LEFT", -4, 0)
        rbTxt:SetJustifyH("LEFT")
        rbTxt:SetWordWrap(false)
        rb:Hide()
        panel._replyBanner = rb
        panel._replyBannerAccent = rbAcc
        panel._replyBannerText = rbTxt
        panel._replyBannerClose = rbClose

        local function TruncUtf8(str, maxB)
            if type(str) ~= "string" then return "" end
            if Compat and Compat.TruncateUtf8 then
                return Compat.TruncateUtf8(str, maxB)
            end
            return (#str > maxB) and (str:sub(1, math.max(1, maxB - 3)) .. "...") or str
        end

        function panel._syncComposerBannerUI()
            local st = panel._composeState
            local curKey = ns.Chat and ns.Chat.activeThreadKey
            if st and curKey and st.threadKey == curKey then
                local isEdit = (st.mode == "edit")
                if isEdit then
                    rbAcc:SetVertexColor(0.98, 0.72, 0.25, 0.95)
                    rbTxt:SetText("|cffffd24d" .. L["Editing message:"] .. "|r |cffd8e0eb" .. tostring(st.snippet or "") .. "|r")
                else
                    rbAcc:SetVertexColor(0.35, 0.74, 1.0, 0.95)
                    local head = string.format(L["Replying to %s:"], tostring(st.sender or "?"))
                    rbTxt:SetText("|cff67c1ff" .. head .. "|r |cffd8e0eb\"" .. tostring(st.snippet or "") .. "\"|r")
                end
                Theme:ApplyBackdrop(rb, "inset", Theme:GetPalette())
                rb:Show()
                panel._hasHubReplyBanner = true
            else
                rb:Hide()
                panel._hasHubReplyBanner = false
            end
            if panel._syncHubStickyHeader then
                panel._syncHubStickyHeader()
            end
        end

        function panel._clearHubComposeState(skipRestoreDraft)
            local st = panel._composeState
            panel._composeState = nil
            local curKey = ns.Chat and ns.Chat.activeThreadKey
            if (not skipRestoreDraft) and st and st.mode == "edit" then
                local prevDraft = st.prevDraft or ""
                if st.threadKey == curKey and replyInput and replyInput.SetText then
                    panel._suppressHubDraftSave = true
                    replyInput:SetText(prevDraft)
                    panel._suppressHubDraftSave = false
                    if replyInput.SetCursorPosition then replyInput:SetCursorPosition(#prevDraft) end
                elseif st.threadKey then
                    panel._drafts = panel._drafts or {}
                    panel._drafts[st.threadKey] = (prevDraft ~= "") and prevDraft or nil
                    if ns.Chat and ns.Chat.SetQuickReplyDraft then
                        ns.Chat:SetQuickReplyDraft(st.threadKey, prevDraft)
                    end
                    panel._editedRestoreDraftKey = st.threadKey
                end
            end
            panel._syncComposerBannerUI()
        end

        function panel._startHubReplyByIndex(tKey, msgIdx)
            local tk = (type(tKey) == "string" and tKey ~= "") and tKey or (ns.Chat and ns.Chat.activeThreadKey)
            local t = tk and ns.Chat and ns.Chat.threads and ns.Chat.threads[tk]
            local m = t and t.messages and msgIdx and t.messages[msgIdx]
            if not (t and m) or m.isStatusNotice or m.isSystem or m.noSenderColon or m.guildEventKind or m.deleted or t.kind == "MENTIONS" then
                return
            end
            local rawPlain
            if ns.Chat and ns.Chat.ExtractPlainTextForCompose then
                rawPlain = ns.Chat:ExtractPlainTextForCompose(m, false)
            else
                rawPlain = tostring(m.text or "")
                for _, tag in ipairs({ "item", "spell", "ach", "quest", "enchant" }) do
                    rawPlain = rawPlain:gsub("{" .. tag .. ":%d+:([^}]+)}", "[%1]")
                end
                rawPlain = rawPlain:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
                rawPlain = rawPlain:gsub("[\r\n]+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
            end
            local senderName = (m.incoming == false and ns.Chat and ns.Chat.ResolveOutgoingSenderDisplay)
                and ns.Chat:ResolveOutgoingSenderDisplay(m.sender)
                or (m.sender or (m.incoming == false and L["You"]) or t.title or "?")
            if senderName:find("|", 1, true) then
                senderName = senderName:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            end
            panel._composeState = {
                mode = "reply",
                threadKey = tk,
                msgIdx = msgIdx,
                refId = ns.Chat and ns.Chat.GetMessageRef and ns.Chat:GetMessageRef(m) or nil,
                sender = TruncUtf8(senderName, 24),
                snippet = TruncUtf8(rawPlain, 40),
            }
            panel._syncComposerBannerUI()
            if replyInput and replyInput.SetFocus then replyInput:SetFocus() end
        end

        function panel._startHubEditByIndex(tKey, msgIdx)
            local tk = (type(tKey) == "string" and tKey ~= "") and tKey or (ns.Chat and ns.Chat.activeThreadKey)
            if not (tk and msgIdx and ns.Chat and ns.Chat.CanEditOrDeleteMessage) then return end
            local canEdit, _, errReason = ns.Chat:CanEditOrDeleteMessage(tk, msgIdx)
            if not canEdit then
                if errReason and panel.ShowTransientStatus then
                    panel:ShowTransientStatus("|cffffb347" .. errReason .. "|r", 2.8)
                end
                return
            end
            local t = ns.Chat.threads and ns.Chat.threads[tk]
            local m = t and t.messages and t.messages[msgIdx]
            if not (m and replyInput) then return end
            local rawPlain
            if ns.Chat and ns.Chat.ExtractPlainTextForCompose then
                rawPlain = ns.Chat:ExtractPlainTextForCompose(m, true)
            else
                rawPlain = tostring(m.text or "")
                for _, tag in ipairs({ "item", "spell", "ach", "quest", "enchant" }) do
                    rawPlain = rawPlain:gsub("{" .. tag .. ":%d+:([^}]+)}", "[%1]")
                end
                rawPlain = rawPlain:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
            end
            local prevDraft = (panel._composeState and panel._composeState.mode == "edit") and panel._composeState.prevDraft or (replyInput:GetText() or "")
            panel._composeState = {
                mode = "edit",
                threadKey = tk,
                msgIdx = msgIdx,
                refId = ns.Chat.GetMessageRef and ns.Chat:GetMessageRef(m) or nil,
                snippet = TruncUtf8(rawPlain, 36),
                prevDraft = prevDraft,
            }
            replyInput:SetText(rawPlain)
            if replyInput.SetCursorPosition then replyInput:SetCursorPosition(#rawPlain) end
            panel._syncComposerBannerUI()
            if replyInput.SetFocus then replyInput:SetFocus() end
        end

        function panel._enhanceHubRenderedBody(activeT, entry, msgIdx, threadKey, bodyTxt, p)
            if type(entry) ~= "table" then return bodyTxt end
            if entry.deleted then
                return "|cff768390" .. L["[Message deleted]"] .. "|r"
            end
            if (not ns.db or not ns.db.settings or ns.db.settings.chatRichFormatting ~= false)
                and ns.Chat and ns.Chat.FormatRichDisplayText
            then
                bodyTxt = ns.Chat:FormatRichDisplayText(bodyTxt, threadKey, msgIdx, entry)
            end
            if ns.Chat and ns.Chat.EnrichDisplayItemIcons then
                bodyTxt = ns.Chat:EnrichDisplayItemIcons(bodyTxt)
            end
            if entry.checklist and ns.Chat and ns.Chat.FormatChecklistMarkup then
                local chkStr = ns.Chat:FormatChecklistMarkup(threadKey, msgIdx, entry)
                if chkStr and chkStr ~= "" then
                    bodyTxt = chkStr
                end
            elseif entry.poll and ns.Chat and ns.Chat.FormatPollMarkup then
                local pollStr = ns.Chat:FormatPollMarkup(threadKey, msgIdx, entry)
                if pollStr and pollStr ~= "" then
                    bodyTxt = pollStr
                end
            end
            if entry.editedAt then
                bodyTxt = bodyTxt .. " |cff768390(" .. L["edited"] .. ")|r"
            end
            if ns.Chat and ns.Chat.IsMessageStarred and ns.Chat:IsMessageStarred(threadKey, entry) then
                local starMsgMark = (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(11)) or ""
                if starMsgMark ~= "" then
                    bodyTxt = bodyTxt .. " " .. starMsgMark
                end
            end
            if entry.replyToSender and entry.replyToSnippet then
                local safeKey = tostring(threadKey or ""):gsub("[|%c]", "")
                local qHeader = "|Haddon:SCentral:jump:" .. safeKey .. ":" .. tostring(msgIdx) .. "|h|cff7cb7e8> "
                    .. tostring(entry.replyToSender) .. ": \"" .. tostring(entry.replyToSnippet) .. "\"|r|h\n"
                bodyTxt = qHeader .. bodyTxt
            end
            if ns.Chat and ns.Chat.FormatReactionsMarkup then
                local reactLine = ns.Chat:FormatReactionsMarkup(threadKey, msgIdx, entry, p)
                if reactLine and reactLine ~= "" then
                    bodyTxt = bodyTxt .. "\n" .. reactLine
                end
            end
            return bodyTxt
        end

        rbClose:SetScript("OnClick", function()
            panel._clearHubComposeState(false)
        end)
    end

    local inlineNotice = Theme:CreateInlineNoticeOverlay(rightCard, {
        topOffsetX = 2,
        topOffsetY = -2,
        bottomOffsetX = -2,
        bottomOffsetY = 2,
        maxWidth = 420,
    })
    inlineNotice:SetFrameLevel((rightCard:GetFrameLevel() or 2) + 16)
    panel._inlineNotice = inlineNotice
    panel:HookScript("OnHide", function()
        if panel._inlineNotice then panel._inlineNotice:Hide() end
        if Theme and Theme.HideSlashAutocompleteIfBox and replyInput then
            Theme:HideSlashAutocompleteIfBox(replyInput, false)
        end
    end)

    local function ShowInlineNotice(msgText, opts)
        if not (panel._inlineNotice and Theme and Theme.ShowInlineNoticeOverlay) then
            return
        end
        local ovOpts = {}
        if type(opts) == "table" then
            for k, v in pairs(opts) do
                ovOpts[k] = v
            end
        end
        ovOpts.levelOffset = 16
        Theme:ShowInlineNoticeOverlay(panel._inlineNotice, msgText, ovOpts)
    end

    local function ShowGroupUnavailableNotice()
        local opts = nil
        if ((not Compat or not Compat.IsModuleEnabled or Compat.IsModuleEnabled("group")) or (Compat and Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("group"))) and ns.UI and ns.UI.ShowHub then
            opts = {
                actionLabel = L["Open Group Tab"],
                onAction = function()
                    if ns.UI and ns.UI.ShowHub then
                        ns.UI:ShowHub("group")
                    end
                end,
            }
        end
        ShowInlineNotice(L["There is no active group at the moment."], opts)
    end

    panel.ShowInlineNotice = function(_, msgText, opts)
        ShowInlineNotice(msgText, opts)
    end
    panel.ShowTransientStatus = function(selfP, msgText, durationSec, titleTxt, descTxt, r, g, b, iconTex)
        if type(msgText) ~= "string" or msgText == "" then return end
        local dur = tonumber(durationSec) or 2.6
        local nowT = (GetTime and GetTime()) or 0
        selfP._hubTransientSeq = (selfP._hubTransientSeq or 0) + 1
        local seq = selfP._hubTransientSeq
        selfP._hubTransientText = msgText
        selfP._hubTransientUntil = nowT + dur
        selfP._hubTransientTitle = titleTxt or msgText
        selfP._hubTransientDesc = descTxt or ""
        selfP._hubTransientR = r or 0.35
        selfP._hubTransientG = g or 0.90
        selfP._hubTransientB = b or 0.45
        selfP._hubTransientIcon = iconTex or "Interface\\Buttons\\UI-GuildButton-PublicNote-Up"
        local hdrW = (selfP._cw and selfP._cw.rightHdr and selfP._cw.rightHdr.GetWidth and selfP._cw.rightHdr:GetWidth()) or 420
        selfP:Refresh(false)
        if hdrW > 40 and hdrW < 340 and selfP.ShowInlineNotice then
            selfP:ShowInlineNotice(msgText, { duration = math.min(2.2, dur) })
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(dur + 0.06, function()
                if selfP._hubTransientSeq ~= seq then
                    return
                end
                selfP._hubTransientText = nil
                selfP._hubTransientUntil = nil
                selfP:Refresh(false)
            end)
        end
    end
    SocialPanels._chatPanel = panel
    if not SocialPanels.ShowChatInlineNotice then
        function SocialPanels:ShowChatInlineNotice(msgText, opts)
            local p = self._chatPanel
            if p and p.IsShown and p:IsShown() and p.ShowInlineNotice then
                p:ShowInlineNotice(msgText, opts)
                return true
            end
            return false
        end
    end

    local helpComposer = AddHelp(
        composer,
        composer,
        L["Help: Safe Chat Composer"],
        L["In Addon Private Rooms and verified 1-on-1 SocialCentral chats, messages send directly inside the addon via SCentral1 packets. When whispering an offline player, you can arm 'Send When Online' or 'Queue for Mail' in 1 click."],
        L["Type your message and press Enter, or start with '/' for command & player suggestions (Tab or Enter completes). Double-click a bubble to quote reply, right-click for reactions, pins, edit or delete (<=15m)."] .. "\n\n" .. L["Right-click Send (or type /sil) to send quietly without sound or alert popup."],
        "RIGHT",
        "RIGHT",
        0,
        0
    )

    local btnSend = Theme:CreateButton(composer, 56, 24, L["Send"], "primary")
    SetupIconBtn(btnSend, 56, 24, "Interface\\AddOns\\SocialCentral\\Media\\arrow", {
        size = 15,
        color = { 1.0, 0.92, 0.65 },
    })
    btnSend:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(selfBtn._tipTitle or L["Send"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(selfBtn._tipDesc or L["Send your message."], 0.88, 0.90, 0.94, true)
        GameTooltip:Show()
    end)
    btnSend:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    if btnSend.ico then
        if btnSend.ico.SetRotation then
            btnSend.ico:SetRotation(-math.pi / 2)
        end
        btnSend.ico:Hide()
    end
    btnSend:SetPoint("RIGHT", helpComposer, "LEFT", -6, 0)

    local function SyncSendButtonVisual()
        local cw = composer.GetWidth and composer:GetWidth() or 0
        if cw <= 0 then
            cw = (panel.GetWidth and panel:GetWidth() or 0) - 20
        end
        local useText = (cw <= 0) or (cw >= 260)
        local palNow = Theme and Theme.GetPalette and Theme:GetPalette()
        local visSig = (useText and "T" or (btnSend._isBNetSend and "BN" or "SC")) .. ":" .. tostring(palNow and palNow.key or "")
        if btnSend._scSendVisSig == visSig then
            return
        end
        btnSend._scSendVisSig = visSig
        if useText then
            if btnSend.ico then btnSend.ico:Hide() end
            Theme:SetButtonText(btnSend, L["Send"])
            Theme:AutoFitButton(btnSend, 52, 16, 115)
        else
            Theme:SetButtonText(btnSend, "")
            btnSend:SetSize(28, 24)
            if btnSend.ico then
                if btnSend._isBNetSend then
                    btnSend.ico:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-BattleNet")
                    btnSend.ico:SetTexCoord(0.14, 0.86, 0.14, 0.86)
                    btnSend.ico:SetSize(15, 15)
                    btnSend.ico:SetVertexColor(1, 1, 1)
                    if btnSend.ico.SetRotation then btnSend.ico:SetRotation(0) end
                else
                    btnSend.ico:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\arrow")
                    btnSend.ico:SetTexCoord(0, 1, 0, 1)
                    btnSend.ico:SetSize(15, 15)
                    btnSend.ico:SetVertexColor(1.0, 0.92, 0.65)
                    if btnSend.ico.SetRotation then btnSend.ico:SetRotation(-math.pi / 2) end
                end
                btnSend.ico:Show()
            end
        end
    end

    local btnQuickReply = Theme:CreateButton(composer, 26, 24, "", "default")
    SetupIconBtn(btnQuickReply, 26, 24, "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", {
        size = 15,
        title = L["Quick Replies"],
        desc = L["Send a saved message in 1 click or save the current text as a new template."],
    })
    btnQuickReply:SetPoint("RIGHT", btnSend, "LEFT", -4, 0)

    replyInput = Theme:CreateEditBox(composer, {
        height = 24,
        maxLetters = 255,
        insertLinkMode = "full",
        placeholder = L["Select a conversation to reply..."],
    })
    Theme._activeChatReplyBox = replyInput
    replyInput:SetPoint("LEFT", 0, 0)
    replyInput:SetPoint("RIGHT", btnQuickReply, "LEFT", -6, 0)

    local charCounter = composer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    charCounter:SetPoint("RIGHT", replyInput, "RIGHT", -8, 0)
    charCounter:SetJustifyH("RIGHT")
    charCounter:Hide()
    local function HandleHubSlashAccept(_, item)
        panel._replyHistIdx = nil
        panel._replyHistDraft = nil
        if item and item.isPlayerTarget and item.targetName and type(item.insert) == "string"
            and item.insert:sub(1, 3) == "/w "
            and ns.Chat
        then
            local openKey = nil
            if ns.Chat.OpenDirectConversation then
                ns.Chat.focusInputPending = true
                openKey = ns.Chat:OpenDirectConversation({
                    targetName = item.targetName,
                    bnetAccountID = item.bnetAccountID,
                    bnetName = item.bnetName,
                    autoProbe = true,
                })
                if type(openKey) == "table" then
                    openKey = openKey.key
                end
            elseif ns.Chat.EnsureWhisperThread and ns.Chat.SetActiveThread then
                local wt = ns.Chat:EnsureWhisperThread(item.targetName)
                if wt and wt.key then
                    ns.Chat.focusInputPending = true
                    ns.Chat:SetActiveThread(wt.key)
                    ns:Emit("CHAT_UPDATED")
                    openKey = wt.key
                end
            end
            if openKey then
                if replyInput and replyInput.SetText then
                    replyInput:SetText("")
                end
                return true
            end
        elseif item and item.isChannelSwitch and item.available ~= false and type(item.insert) == "string"
            and ns.Chat and ns.QuickReply and ns.QuickReply.ResolveLiveSlashThread
        then
            local curActKey = ns.Chat and ns.Chat.activeThreadKey
            local prevSlotKey = (curActKey == "ch:general" and ns.Chat.GetGeneralSubDraftKey)
                and ns.Chat:GetGeneralSubDraftKey()
                or curActKey
            local targetKey = ns.QuickReply:ResolveLiveSlashThread(item.insert, nil, nil, true, nil, true)
            if targetKey then
                local newSlotKey = (targetKey == "ch:general" and ns.Chat.GetGeneralSubDraftKey)
                    and ns.Chat:GetGeneralSubDraftKey()
                    or targetKey
                if prevSlotKey and prevSlotKey ~= newSlotKey then
                    panel._drafts = panel._drafts or {}
                    panel._drafts[prevSlotKey] = nil
                    if curActKey then
                        panel._drafts[curActKey] = nil
                    end
                    if ns.Chat.SetQuickReplyDraft then
                        ns.Chat:SetQuickReplyDraft(prevSlotKey, "")
                    end
                end
                panel._lastDraftSlotKey = nil
                panel._lastDraftThreadKey = nil
                ns.Chat.focusInputPending = true
                if ns.Chat.SetActiveThread then
                    ns.Chat:SetActiveThread(targetKey)
                end
                if replyInput and replyInput.SetText then
                    panel._suppressHubDraftSave = true
                    replyInput:SetText("")
                    panel._suppressHubDraftSave = false
                end
                ns:Emit("CHAT_UPDATED")
                return true
            end
        end
        return false
    end

    replyInput:HookScript("OnTextChanged", function(selfBox)
        if not panel._replyHistNav then
            panel._replyHistIdx = nil
            panel._replyHistDraft = nil
        end
        local rawBoxTxt = selfBox:GetText() or ""
        local len = #rawBoxTxt
        local activeKey = ns.Chat and ns.Chat.activeThreadKey
        local activeThr = activeKey and ns.Chat and ns.Chat.threads and ns.Chat.threads[activeKey]
        local skipSlashAccept = Theme and Theme._slashAutocomplete and Theme._slashAutocomplete._acceptingPlayerTarget == true
        if (not panel._replyHistNav) and (not panel._suppressHubDraftSave) and (not skipSlashAccept)
            and selfBox.HasFocus and selfBox:HasFocus()
            and ns.QuickReply and ns.QuickReply.IsSlashAutoOpenEnabled and ns.QuickReply:IsSlashAutoOpenEnabled()
            and ns.QuickReply.ResolveLiveSlashThread
        then
            local slashTok, restTxt = rawBoxTxt:match("^%s*(/%S+)%s+(.*)$")
            if slashTok then
                local prevSlotKey = (activeKey == "ch:general" and ns.Chat and ns.Chat.GetGeneralSubDraftKey)
                    and ns.Chat:GetGeneralSubDraftKey()
                    or activeKey
                local targetKey, overrideRest = ns.QuickReply:ResolveLiveSlashThread(rawBoxTxt, nil, nil, true, nil, true)
                if targetKey then
                    if Theme and Theme.HideSlashAutocompleteIfBox then
                        Theme:HideSlashAutocompleteIfBox(selfBox, false)
                    end
                    local finalRest = (overrideRest ~= nil) and overrideRest or (restTxt or "")
                    if prevSlotKey then
                        panel._drafts = panel._drafts or {}
                        panel._drafts[prevSlotKey] = nil
                        if activeKey then
                            panel._drafts[activeKey] = nil
                        end
                        if ns.Chat and ns.Chat.SetQuickReplyDraft then
                            ns.Chat:SetQuickReplyDraft(prevSlotKey, "")
                        end
                    end
                    panel._suppressHubDraftSave = true
                    selfBox:SetText("")
                    panel._suppressHubDraftSave = false
                    panel._lastDraftSlotKey = nil
                    panel._lastDraftThreadKey = nil
                    if finalRest ~= "" and ns.Chat then
                        ns.Chat.pendingDraftText = finalRest
                        ns.Chat.pendingDraftThreadKey = targetKey
                    end
                    ns.Chat.focusInputPending = true
                    if ns.Chat and ns.Chat.SetActiveThread then
                        ns.Chat:SetActiveThread(targetKey)
                    end
                    ns:Emit("CHAT_UPDATED")
                    return
                end
            end
        end
        if (not panel._replyHistNav) and (not panel._suppressHubDraftSave) and activeKey and activeKey ~= "mentions:radar" then
            if not (panel._composeState and panel._composeState.mode == "edit" and panel._composeState.threadKey == activeKey) then
                local cleanTrim = Compat.Trim and Compat.Trim(rawBoxTxt) or rawBoxTxt:match("^%s*(.-)%s*$") or ""
                if cleanTrim:sub(1, 1) ~= "/" then
                    panel._drafts = panel._drafts or {}
                    panel._drafts[activeKey] = (cleanTrim ~= "") and rawBoxTxt or nil
                    if ns.Chat and ns.Chat.SetQuickReplyDraft then
                        ns.Chat:SetQuickReplyDraft(activeKey, (cleanTrim ~= "") and rawBoxTxt or "")
                    end
                end
            end
        end
        if (not panel._replyHistNav) and Theme and Theme.UpdateSlashAutocomplete then
            if selfBox.HasFocus and selfBox:HasFocus() and ns.Chat and ns.Chat.ShouldShowInputAutocomplete and ns.Chat:ShouldShowInputAutocomplete(rawBoxTxt) then
                Theme:UpdateSlashAutocomplete(selfBox, activeKey, {
                    anchorFrame = composer,
                    onAccept = HandleHubSlashAccept,
                })
            elseif Theme.HideSlashAutocompleteIfBox then
                Theme:HideSlashAutocompleteIfBox(selfBox, false)
            end
        end
        if (not panel._replyHistNav) and (not panel._suppressHubDraftSave)
            and selfBox.HasFocus and selfBox:HasFocus()
            and rawBoxTxt ~= "" and rawBoxTxt:sub(1, 1) ~= "/"
            and activeKey and ns.Chat and ns.Chat.NotifyTyping
        then
            ns.Chat:NotifyTyping(activeKey)
        end
        local pSt = (activeKey and ns.Chat and ns.Chat.GetPeerAddonState) and ns.Chat:GetPeerAddonState(activeKey) or nil
        local isAddonPacket = activeThr and (activeThr.kind == "ROOM" or (pSt and pSt.verified == true))
        local maxChars = (activeKey == "ch:alliance") and 120 or (isAddonPacket and 180 or 255)
        if len >= (maxChars - 65) then
            if selfBox.SetTextInsets then
                selfBox:SetTextInsets(9, 54, 2, 2)
            end
            charCounter:SetText(string.format("%d/%d", len, maxChars))
            if len > maxChars then
                charCounter:SetTextColor(1.0, 0.35, 0.35)
            elseif len >= (maxChars - 20) then
                charCounter:SetTextColor(1.0, 0.72, 0.25)
            else
                charCounter:SetTextColor(0.65, 0.72, 0.80)
            end
            charCounter:Show()
        else
            if selfBox.SetTextInsets then
                selfBox:SetTextInsets(9, 9, 2, 2)
            end
            charCounter:Hide()
        end
    end)

    replyInput:HookScript("OnEditFocusGained", function(selfBox)
        if Theme and Theme.SetLastActiveWindow then
            Theme:SetLastActiveWindow("main_hub")
        end
        local acc = panel._activeToneRgb
        if acc and selfBox.SetBackdropBorderColor then
            selfBox:SetBackdropBorderColor(acc[1], acc[2], acc[3], 0.95)
        end
        if Theme and Theme.UpdateSlashAutocomplete then
            local curTxt = selfBox:GetText() or ""
            if ns.Chat and ns.Chat.ShouldShowInputAutocomplete and ns.Chat:ShouldShowInputAutocomplete(curTxt) then
                Theme:UpdateSlashAutocomplete(selfBox, ns.Chat and ns.Chat.activeThreadKey, {
                    anchorFrame = composer,
                    onAccept = HandleHubSlashAccept,
                })
            end
        end
    end)

    replyInput:HookScript("OnEditFocusLost", function(selfBox)
        if Theme and Theme.HideSlashAutocompleteIfBox then
            Theme:HideSlashAutocompleteIfBox(selfBox, true)
        end
        local activeKey = ns.Chat and ns.Chat.activeThreadKey
        if (not panel._replyHistNav) and (not panel._suppressHubDraftSave) and activeKey and activeKey ~= "mentions:radar" then
            if not (panel._composeState and panel._composeState.mode == "edit" and panel._composeState.threadKey == activeKey) then
                local rawBoxTxt = selfBox:GetText() or ""
                local cleanTrim = Compat.Trim and Compat.Trim(rawBoxTxt) or rawBoxTxt:match("^%s*(.-)%s*$") or ""
                if cleanTrim:sub(1, 1) ~= "/" then
                    panel._drafts = panel._drafts or {}
                    panel._drafts[activeKey] = (cleanTrim ~= "") and rawBoxTxt or nil
                    if ns.Chat and ns.Chat.SetQuickReplyDraft then
                        ns.Chat:SetQuickReplyDraft(activeKey, (cleanTrim ~= "") and rawBoxTxt or "")
                    end
                end
            end
        end
    end)

    pcall(replyInput.SetScript, replyInput, "OnArrowPressed", function(selfBox, key)
        if key ~= "UP" and key ~= "DOWN" then return end
        if Theme and Theme.IsSlashAutocompleteShown and Theme:IsSlashAutocompleteShown(selfBox) then
            Theme:MoveSlashAutocompleteSelection((key == "UP") and -1 or 1, selfBox)
            return
        end
        local offEb = _G.ChatFrame1EditBox
        local requireAlt = (offEb and offEb.GetAltArrowKeyMode and offEb:GetAltArrowKeyMode()) == true
        if requireAlt and not (IsAltKeyDown and IsAltKeyDown()) then
            return
        end
        local hist = ns.Chat and ns.Chat.GetSentInputHistory and ns.Chat:GetSentInputHistory()
        if type(hist) ~= "table" or #hist == 0 then return end
        panel._replyHistNav = true
        if key == "UP" then
            if panel._replyHistIdx == nil then
                panel._replyHistDraft = selfBox:GetText() or ""
                panel._replyHistIdx = #hist
            elseif panel._replyHistIdx > 1 then
                panel._replyHistIdx = panel._replyHistIdx - 1
            end
            local val = hist[panel._replyHistIdx] or ""
            selfBox:SetText(val)
            if selfBox.SetCursorPosition then selfBox:SetCursorPosition(#val) end
        elseif key == "DOWN" and panel._replyHistIdx ~= nil then
            if panel._replyHistIdx < #hist then
                panel._replyHistIdx = panel._replyHistIdx + 1
                local val = hist[panel._replyHistIdx] or ""
                selfBox:SetText(val)
                if selfBox.SetCursorPosition then selfBox:SetCursorPosition(#val) end
            else
                local restore = panel._replyHistDraft or ""
                panel._replyHistIdx = nil
                panel._replyHistDraft = nil
                selfBox:SetText(restore)
                if selfBox.SetCursorPosition then selfBox:SetCursorPosition(#restore) end
            end
        end
        panel._replyHistNav = false
    end)

    local function SubmitReply(forceSilentArg)
        if not ns.Chat then return end
        local isSilentClick = (forceSilentArg == true)
        local txt = replyInput:GetText() or ""
        local trimmedTxt = Compat.Trim and Compat.Trim(txt) or txt
        if trimmedTxt == "" then
            if Theme and Theme.HideSlashAutocompleteIfBox then
                Theme:HideSlashAutocompleteIfBox(replyInput, false)
            end
            replyInput:ClearFocus()
            return
        end
        if Theme and Theme.ShouldEnterAcceptSlashAutocomplete and Theme:ShouldEnterAcceptSlashAutocomplete(replyInput) then
            if Theme:AcceptSlashAutocomplete(nil, "enter") then
                return
            end
        end
        if Theme and Theme.HideSlashAutocompleteIfBox then
            Theme:HideSlashAutocompleteIfBox(replyInput, false)
        end
        if ns.Chat.IsSlashCommandText and ns.Chat:IsSlashCommandText(txt) then
            local prevReplyKey = ns.Chat.activeThreadKey
            local prevSlotKey = (prevReplyKey == "ch:general" and ns.Chat.GetGeneralSubDraftKey) and ns.Chat:GetGeneralSubDraftKey() or prevReplyKey
            local okSlash, slashReason = ns.Chat:ExecuteSlashCommand(txt, true)
            if okSlash then
                local blizzActive = (slashReason == "slash_prefilled")
                    and ((_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
                        or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
                        or nil)
                    or nil
                local blizzFocused = (blizzActive and blizzActive.HasFocus and blizzActive:HasFocus() == true) == true
                local hasSlashBody = (slashReason == "slash_prefilled") and (trimmedTxt:match("^/%S+%s+%S") ~= nil)
                if hasSlashBody and not blizzFocused then
                    panel._drafts = panel._drafts or {}
                    if prevSlotKey then
                        panel._drafts[prevSlotKey] = txt
                        if ns.Chat.SetQuickReplyDraft then
                            ns.Chat:SetQuickReplyDraft(prevSlotKey, txt)
                        end
                    end
                    if panel.ShowTransientStatus then
                        panel:ShowTransientStatus("|cffffb347" .. L["Combat blocked Official Chat — message kept in box."] .. "|r", 3.2)
                    end
                    return
                end
                if ns.Chat.RecordSentInputHistory then
                    ns.Chat:RecordSentInputHistory(trimmedTxt)
                end
                panel._replyHistIdx = nil
                panel._replyHistDraft = nil
                panel._suppressHubDraftSave = true
                replyInput:SetText("")
                if replyInput.SetCursorPosition then replyInput:SetCursorPosition(0) end
                if replyInput.UpdatePlaceholder then replyInput:UpdatePlaceholder() end
                panel._suppressHubDraftSave = false
                if prevSlotKey and ns.Chat.SetQuickReplyDraft then
                    ns.Chat:SetQuickReplyDraft(prevSlotKey, "")
                end
                if slashReason == "slash_executed" and ns.Chat.activeThreadKey and ns.Chat.activeThreadKey ~= prevSlotKey and ns.Chat.SetQuickReplyDraft then
                    local afterDraft = ns.Chat.GetQuickReplyDraft and ns.Chat:GetQuickReplyDraft(ns.Chat.activeThreadKey) or nil
                    if type(afterDraft) == "string" and afterDraft:match("^%s*/") then
                        ns.Chat:SetQuickReplyDraft(ns.Chat.activeThreadKey, "")
                    end
                end
                if slashReason == "slash_executed" and _G.ChatFrame1EditBox then
                    local isExecEmoteHub = ns.Chat.IsEmoteSlashText and ns.Chat:IsEmoteSlashText(trimmedTxt)
                    local eb1 = _G.ChatFrame1EditBox
                    local eb1Forb = ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(eb1, "IsForbidden")
                    local eb1Prot = (not eb1Forb) and ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(eb1, "IsProtected")
                    if (not eb1Forb) and (not eb1Prot) and eb1.GetText and eb1.SetText then
                        local eb1Txt = (ns.Safe and ns.Safe.String and ns.Safe.String(eb1:GetText())) or ""
                        local eb1Trim = (Compat and Compat.Trim and Compat.Trim(eb1Txt)) or eb1Txt:match("^%s*(.-)%s*$") or ""
                        local eb1Low = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(eb1Trim)) or eb1Trim:lower()
                        local trimLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(trimmedTxt)) or trimmedTxt:lower()
                        if eb1Trim ~= "" and (eb1Low == trimLow or (isExecEmoteHub and ns.Chat:IsEmoteSlashText(eb1Trim))) then
                            eb1._scRedirecting = true
                            pcall(eb1.SetText, eb1, "")
                            eb1._scRedirecting = nil
                            eb1._scLastLiveDraftBody = nil
                            eb1._scHadLiveDraftInSession = nil
                        end
                    end
                end
                if panel._drafts and prevSlotKey then
                    panel._drafts[prevSlotKey] = nil
                    if prevReplyKey then
                        panel._drafts[prevReplyKey] = nil
                    end
                end
                if slashReason == "slash_switched" then
                    panel._lastDraftSlotKey = nil
                    panel._lastDraftThreadKey = nil
                    ns.Chat.focusInputPending = true
                    panel:Refresh(false)
                else
                    replyInput:ClearFocus()
                end
            elseif slashReason == "not_in_group" then
                replyInput:ClearFocus()
                ShowGroupUnavailableNotice()
            elseif slashReason == "slash_blocked" then
                replyInput:ClearFocus()
            end
            return
        end
        if not ns.Chat.activeThreadKey or ns.Chat.activeThreadKey == "mentions:radar" then
            replyInput:ClearFocus()
            return
        end
        local key = ns.Chat.activeThreadKey
        local composeSt = panel._composeState
        if composeSt and composeSt.mode == "edit" and composeSt.threadKey == key and ns.Chat.EditMessage then
            local targetIdx, valErr = composeSt.msgIdx, nil
            if ns.Chat.ValidateComposeTarget then
                targetIdx, valErr = ns.Chat:ValidateComposeTarget(composeSt.threadKey, "edit", composeSt.refId, composeSt.msgIdx)
            end
            if not targetIdx then
                panel._clearHubComposeState(false)
                if panel.ShowTransientStatus then
                    panel:ShowTransientStatus("|cffffb347" .. tostring(valErr or L["This message is no longer available."]) .. "|r", 2.6)
                end
                return
            end
            local okEdit = ns.Chat:EditMessage(composeSt.threadKey, targetIdx, trimmedTxt)
            if okEdit then
                if ns.Chat.RecordSentInputHistory then
                    ns.Chat:RecordSentInputHistory(trimmedTxt)
                end
                panel._clearHubComposeState(true)
                panel._replyHistIdx = nil
                panel._replyHistDraft = nil
                panel._suppressHubDraftSave = true
                replyInput:SetText("")
                panel._suppressHubDraftSave = false
                if panel._drafts then
                    panel._drafts[key] = nil
                end
                if ns.Chat.SetQuickReplyDraft then
                    ns.Chat:SetQuickReplyDraft(key, "")
                end
                replyInput:ClearFocus()
            end
            return
        end
        local validReplyIdx = nil
        if composeSt and composeSt.mode == "reply" and composeSt.threadKey == key then
            if ns.Chat.ValidateComposeTarget then
                local rErr
                validReplyIdx, rErr = ns.Chat:ValidateComposeTarget(composeSt.threadKey, "reply", composeSt.refId, composeSt.msgIdx)
                if not validReplyIdx then
                    panel._clearHubComposeState(false)
                    if panel.ShowTransientStatus then
                        panel:ShowTransientStatus("|cffffb347" .. tostring(rErr or L["This message is no longer available."]) .. "|r", 2.6)
                    end
                    return
                end
            else
                validReplyIdx = composeSt.msgIdx
            end
        end
        local sendOpts = nil
        if isSilentClick or validReplyIdx then
            sendOpts = {
                silent = isSilentClick or nil,
                replyTo = validReplyIdx
                    and { refId = composeSt.refId, sender = composeSt.sender, snippet = composeSt.snippet }
                    or nil,
            }
        end
        local okSent, sendMode = ns.Chat:SendOrOpenReply(key, txt, true, sendOpts)
        if okSent ~= false then
            if sendOpts and sendOpts.replyTo then
                panel._clearHubComposeState(true)
            end
            if sendMode == "prefilled" or (sendMode == "slash_prefilled" and trimmedTxt:match("^/%S+%s+%S") ~= nil) then
                local blizzActive = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
                    or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
                    or nil
                local blizzFocused = (blizzActive and blizzActive.HasFocus and blizzActive:HasFocus() == true) == true
                local blizzHasDraft = false
                if blizzFocused then
                    if sendMode == "slash_prefilled" then
                        local bTxt = (blizzActive.GetText and ns.Safe and ns.Safe.String(blizzActive:GetText())) or ""
                        blizzHasDraft = (bTxt ~= "")
                    elseif ns.QuickReply and ns.QuickReply.VerifyOfficialEditBoxHasDraft then
                        blizzHasDraft = ns.QuickReply:VerifyOfficialEditBoxHasDraft(blizzActive, trimmedTxt)
                    else
                        local bTxt = (blizzActive.GetText and ns.Safe and ns.Safe.String(blizzActive:GetText())) or ""
                        blizzHasDraft = bTxt ~= "" and (bTxt == trimmedTxt or bTxt:find(trimmedTxt, 1, true) ~= nil)
                    end
                end
                if (not blizzFocused) or (not blizzHasDraft) then
                    panel._drafts = panel._drafts or {}
                    panel._drafts[key] = txt
                    if ns.Chat.SetQuickReplyDraft then
                        ns.Chat:SetQuickReplyDraft(key, txt)
                    end
                    if panel.ShowTransientStatus then
                        panel:ShowTransientStatus("|cffffb347" .. L["Combat blocked Official Chat — message kept in box."] .. "|r", 3.2)
                    end
                    return
                end
                local liveBody = (blizzActive.GetText and ns.Safe and ns.Safe.String(blizzActive:GetText())) or ""
                if liveBody == "" and blizzActive.setText == 1 and type(blizzActive.text) == "string"
                    and not (ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(blizzActive.text))
                then
                    liveBody = blizzActive.text
                end
                if liveBody == "" then
                    liveBody = trimmedTxt
                end
                blizzActive._scDraftThreadKey = key
                blizzActive._scLastLiveDraftKey = key
                blizzActive._scLastLiveDraftBody = liveBody
                blizzActive._scHadLiveDraftInSession = true
                if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                    blizzActive._scCombatLockedOfficialSession = true
                end
                if ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() and ns.QuickReply.ShowActiveOfficialEditBox then
                    ns.QuickReply:ShowActiveOfficialEditBox(blizzActive)
                end
                panel._drafts = panel._drafts or {}
                panel._drafts[key] = liveBody
                if ns.Chat.SetQuickReplyDraft then
                    ns.Chat:SetQuickReplyDraft(key, liveBody)
                end
                if ns.Chat.RecordSentInputHistory then
                    ns.Chat:RecordSentInputHistory(trimmedTxt)
                end
                panel._replyHistIdx = nil
                panel._replyHistDraft = nil
                panel._suppressHubDraftSave = true
                replyInput:SetText("")
                panel._suppressHubDraftSave = false
                replyInput:ClearFocus()
                if panel.ShowTransientStatus then
                    panel:ShowTransientStatus("|cff7aaeff" .. L["Press Enter in Official Chat"] .. "|r", 3.5)
                end
                return
            end
            if ns.Chat.RecordSentInputHistory then
                ns.Chat:RecordSentInputHistory(trimmedTxt)
            end
            panel._replyHistIdx = nil
            panel._replyHistDraft = nil
            panel._suppressHubDraftSave = true
            replyInput:SetText("")
            panel._suppressHubDraftSave = false
            if panel._drafts then
                panel._drafts[key] = nil
            end
            if ns.Chat.SetQuickReplyDraft then
                ns.Chat:SetQuickReplyDraft(key, "")
            end
            replyInput:ClearFocus()
        elseif sendMode == "not_in_group" then
            replyInput:ClearFocus()
            ShowGroupUnavailableNotice()
        elseif ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
            panel._drafts = panel._drafts or {}
            panel._drafts[key] = txt
            if ns.Chat.SetQuickReplyDraft then
                ns.Chat:SetQuickReplyDraft(key, txt)
            end
            if panel.ShowTransientStatus then
                panel:ShowTransientStatus("|cffffb347" .. L["Combat blocked Official Chat — message kept in box."] .. "|r", 3.2)
            end
        end
    end
    do
        local db = CreateFrame("Frame", nil, rightCard, "BackdropTemplate")
        db:SetHeight(22)
        db:SetPoint("BOTTOMLEFT", composer, "TOPLEFT", 0, 2)
        db:SetPoint("BOTTOMRIGHT", composer, "TOPRIGHT", 0, 2)
        Theme:ApplyBackdrop(db, "inset")
        local dbAcc = db:CreateTexture(nil, "OVERLAY", nil, 1)
        dbAcc:SetWidth(2)
        dbAcc:SetPoint("TOPLEFT", db, "TOPLEFT", 1, -2)
        dbAcc:SetPoint("BOTTOMLEFT", db, "BOTTOMLEFT", 1, 2)
        dbAcc:SetTexture(WHITE8X8)
        dbAcc:SetVertexColor(0.30, 0.88, 0.48, 0.95)
        local dbCancel = Theme:CreateButton(db, 20, 18, "X", "danger")
        dbCancel:SetPoint("RIGHT", db, "RIGHT", -2, 0)
        local dbSnooze = Theme:CreateButton(db, 42, 18, "+10m", "default")
        Theme:AutoFitButton(dbSnooze, 38, 14, 74)
        dbSnooze:SetPoint("RIGHT", dbCancel, "LEFT", -3, 0)
        local dbSkip = Theme:CreateButton(db, 42, 18, L["Skip"], "default")
        Theme:AutoFitButton(dbSkip, 40, 16, 96)
        dbSkip:SetPoint("RIGHT", dbSnooze, "LEFT", -3, 0)
        local dbSend = Theme:CreateButton(db, 72, 18, L["Send Now"], "primary")
        Theme:AutoFitButton(dbSend, 56, 18, 140)
        dbSend:SetPoint("RIGHT", dbSkip, "LEFT", -3, 0)
        local dbTxt = db:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dbTxt:SetPoint("LEFT", db, "LEFT", 7, 0)
        dbTxt:SetPoint("RIGHT", dbSend, "LEFT", -6, 0)
        dbTxt:SetJustifyH("LEFT")
        dbTxt:SetWordWrap(false)
        db:Hide()
        panel._dueBar = db
        panel._dueBarSend = dbSend
        panel._dueBarSkip = dbSkip
        panel._dueBarSnooze = dbSnooze
        panel._dueBarCancel = dbCancel
        panel._dueBarTxt = dbTxt
        dbSend:SetScript("OnClick", function()
            if db._schedId and ns.Chat and ns.Chat.DispatchDueScheduledMessage then
                local okSent, sendMode = ns.Chat:DispatchDueScheduledMessage(db._schedId, true)
                if okSent == false and ns.Chat.NotifyScheduledDispatchFailure then
                    ns.Chat:NotifyScheduledDispatchFailure(sendMode)
                elseif sendMode == "prefilled" and ns.Chat.NotifyChatInlineFeedback then
                    ns.Chat:NotifyChatInlineFeedback(L["Message prefilled in chat — press Enter to send!"])
                end
            end
        end)
        dbSnooze:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        dbSnooze:SetScript("OnClick", function(selfBtn, mouseBtn)
            if not (db._schedId and ns.Chat) then return end
            if mouseBtn == "RightButton" then
                SocialPanels:OpenSnoozeMenu(selfBtn, db._schedId)
                return
            end
            if ns.Chat.SnoozeScheduledMessage then
                ns.Chat:SnoozeScheduledMessage(db._schedId, 10)
            end
        end)
        dbSkip:SetScript("OnClick", function()
            if db._schedId and ns.Chat and ns.Chat.SkipScheduledCycle then
                ns.Chat:SkipScheduledCycle(db._schedId)
            end
        end)
        dbCancel:SetScript("OnClick", function()
            if db._schedId and ns.Chat and ns.Chat.CancelScheduledMessage then
                ns.Chat:CancelScheduledMessage(db._schedId)
            end
        end)

        function panel._syncDueScheduleBannerUI()
            local curKey = ns.Chat and ns.Chat.activeThreadKey
            local dueList = (curKey and ns.Chat and ns.Chat.GetDueScheduledMessages) and ns.Chat:GetDueScheduledMessages(curKey) or {}
            local isGlobalFallback = false
            if #dueList == 0 and ns.Chat and ns.Chat.GetDueScheduledMessages then
                dueList = ns.Chat:GetDueScheduledMessages(nil) or {}
                isGlobalFallback = (#dueList > 0)
            end
            local dueRec = dueList[1]
            if dueRec then
                db._schedId = dueRec.id
                Theme:ApplyBackdrop(db, "inset", Theme:GetPalette())
                Theme:StyleButton(dbSend, "primary")
                Theme:StyleButton(dbSnooze, "default")
                Theme:StyleButton(dbSkip, "default")
                Theme:StyleButton(dbCancel, "danger")
                Theme:SetButtonText(dbSend, dueRec.isReminder and L["Done"] or L["Send Now"])
                Theme:AutoFitButton(dbSend, 56, 18, 140)
                local isPeriodic = (dueRec.repeatRule and dueRec.repeatRule ~= "none")
                dbSkip:SetShown(isPeriodic)
                dbSend:ClearAllPoints()
                if isPeriodic then
                    dbSend:SetPoint("RIGHT", dbSkip, "LEFT", -3, 0)
                else
                    dbSend:SetPoint("RIGHT", dbSnooze, "LEFT", -3, 0)
                end
                local tag = dueRec.isReminder and ("|cffffd24d" .. L["Reminder due:"] .. "|r ") or ("|cff4ade80" .. L["Scheduled due:"] .. "|r ")
                local destTag = (isGlobalFallback and dueRec.targetDisplay and not dueRec.isReminder)
                    and ("|cff8ab4f8[" .. tostring(dueRec.targetDisplay) .. "]|r ")
                    or ""
                dbTxt:SetText(destTag .. tag .. tostring(dueRec.text or ""))
                db:ClearAllPoints()
                local yOff = (panel._hasHubReplyBanner == true) and 22 or 2
                db:SetPoint("BOTTOMLEFT", composer, "TOPLEFT", 0, yOff)
                db:SetPoint("BOTTOMRIGHT", composer, "TOPRIGHT", 0, yOff)
                db:Show()
                panel._hasHubDueBanner = true
            else
                db._schedId = nil
                db:Hide()
                panel._hasHubDueBanner = false
            end
            if panel._syncHubStickyHeader then
                panel._syncHubStickyHeader()
            end
        end
    end

    btnSend:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btnSend:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            local raw = Compat.Trim and Compat.Trim(replyInput:GetText() or "") or (replyInput:GetText() or "")
            if raw == "" then
                local curKey = ns.Chat and ns.Chat.activeThreadKey
                if curKey and curKey ~= "mentions:radar" then
                    SocialPanels:OpenScheduleMessageModal(curKey, "")
                end
                return
            end
            SubmitReply(true)
            return
        end
        SubmitReply(false)
    end)
    btnQuickReply:SetScript("OnClick", function(selfBtn)
        if not (MenuUtil and MenuUtil.CreateContextMenu and ns.Chat) then return end
        local key = ns.Chat.activeThreadKey
        local actThr = key and ns.Chat.threads and ns.Chat.threads[key]
        local qrCtx = (key and ns.Chat.ResolveQuickReplyContext) and ns.Chat:ResolveQuickReplyContext(key) or "whisper"
        local list = ns.Chat.GetQuickReplies and ns.Chat:GetQuickReplies(key) or {}
        local curTxt = Compat.CleanInput(replyInput:GetText() or "")
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            if key and key ~= "mentions:radar" then
                root:CreateButton(L["Schedule Message / Reminder..."], function()
                    SocialPanels:OpenScheduleMessageModal(key, replyInput:GetText() or "")
                end)
                if (key == "notes:self") or (actThr and actThr.kind == "ROOM") then
                    root:CreateButton(L["Create Checklist..."], function()
                        SocialPanels:OpenCreateChecklistModal(key)
                    end)
                end
                if actThr and actThr.kind == "ROOM" then
                    root:CreateButton(L["Create Room Poll..."], function()
                        SocialPanels:OpenCreatePollModal(key)
                    end)
                end
                root:CreateDivider()
            end
            local function SendHubPreset(presetRaw, presetExpanded)
                if not key then return end
                local okSent, sendMode = ns.Chat:SendOrOpenReply(key, presetRaw, true)
                if okSent ~= false then
                    if ns.Chat.RecordSentInputHistory and presetExpanded and presetExpanded ~= "" then
                        ns.Chat:RecordSentInputHistory(presetExpanded)
                    end
                    panel._replyHistIdx = nil
                    panel._replyHistDraft = nil
                    replyInput:ClearFocus()
                elseif sendMode == "not_in_group" then
                    replyInput:ClearFocus()
                    ShowGroupUnavailableNotice()
                end
            end
            root:CreateTitle(L["Quick Replies"])
            for _, tpl in ipairs(list) do
                local dispTpl = (ns.Chat.ExpandQuickReplyText and ns.Chat:ExpandQuickReplyText(tpl)) or tpl
                root:CreateButton(dispTpl, function()
                    SendHubPreset(tpl, dispTpl)
                end)
            end
            if ns.Chat.GetCategorizedQuickReplies then
                root:CreateDivider()
                local cats = ns.Chat:GetCategorizedQuickReplies()
                for _, cat in ipairs(cats) do
                    local cSub = root:CreateButton(cat.title)
                    for _, cTpl in ipairs(cat.items) do
                        local preview = (ns.Chat.ExpandQuickReplyText and ns.Chat:ExpandQuickReplyText(cTpl)) or cTpl
                        cSub:CreateButton(preview, function()
                            SendHubPreset(cTpl, preview)
                        end)
                    end
                end
            end
            root:CreateDivider()
            if curTxt and curTxt ~= "" then
                root:CreateButton("+ " .. L["Save current text as Quick Reply"], function()
                    if ns.Chat and ns.Chat.AddQuickReply and ns.Chat:AddQuickReply(curTxt, key) then
                        if panel.ShowTransientStatus then
                            panel:ShowTransientStatus("|cff3fb950" .. L["Quick Reply saved!"] .. "|r", 2.2)
                        end
                    end
                end)
            end
            if #list > 0 then
                local sub = root:CreateButton(L["Remove Quick Reply"])
                for idx, tpl in ipairs(list) do
                    sub:CreateButton(tpl, function()
                        if ns.UI and ns.UI.OpenConfirmModal then
                            ns.UI:OpenConfirmModal({
                                title = L["Remove Quick Reply"],
                                message = L["Are you sure you want to remove this quick reply?"],
                                confirmText = L["Remove"],
                                onConfirm = function()
                                    if ns.Chat and ns.Chat.RemoveQuickReplyForContext then
                                        ns.Chat:RemoveQuickReplyForContext(qrCtx, idx)
                                    elseif ns.Chat and ns.Chat.RemoveQuickReply then
                                        ns.Chat:RemoveQuickReply(idx)
                                    end
                                end,
                            })
                        elseif ns.Chat and ns.Chat.RemoveQuickReplyForContext then
                            ns.Chat:RemoveQuickReplyForContext(qrCtx, idx)
                        else
                            ns.Chat:RemoveQuickReply(idx)
                        end
                    end)
                end
            end
            root:CreateButton(L["Reset Defaults"], function()
                if ns.UI and ns.UI.OpenConfirmModal then
                    ns.UI:OpenConfirmModal({
                        title = L["Reset Defaults"],
                        message = L["Are you sure you want to reset all quick replies to defaults?"],
                        confirmText = L["Reset"],
                        onConfirm = function()
                            if ns.Chat and ns.Chat.ResetQuickRepliesForContext then
                                ns.Chat:ResetQuickRepliesForContext(qrCtx)
                            elseif ns.Chat and ns.Chat.ResetQuickReplies then
                                ns.Chat:ResetQuickReplies()
                            end
                        end,
                    })
                elseif ns.Chat and ns.Chat.ResetQuickRepliesForContext then
                    ns.Chat:ResetQuickRepliesForContext(qrCtx)
                else
                    ns.Chat:ResetQuickReplies()
                end
            end)
            if ns.QuickReply and ns.QuickReply.OpenConfigModal then
                root:CreateDivider()
                root:CreateButton(L["Customize Replies & Shortcuts..."], function()
                    ns.QuickReply:OpenConfigModal()
                end)
            end
        end)
    end)
    replyInput:HookScript("OnKeyDown", function(_, key)
        if IsControlKeyDown and IsControlKeyDown() and key == "F" then
            if threadSearch and threadSearch.SetFocus then
                threadSearch:SetFocus()
            end
        end
    end)
    replyInput:SetScript("OnTabPressed", function(selfBox)
        if Theme and Theme.IsSlashAutocompleteShown and Theme:IsSlashAutocompleteShown(selfBox) then
            Theme:AcceptSlashAutocomplete(nil, "tab")
            return
        end
    end)
    replyInput:SetScript("OnEnterPressed", function()
        SubmitReply(false)
    end)
    replyInput:SetScript("OnEscapePressed", function(self)
        if Theme and Theme.IsSlashAutocompleteShown and Theme:IsSlashAutocompleteShown(self) then
            Theme:HideSlashAutocomplete()
            return
        end
        if panel._composeState and panel._clearHubComposeState then
            panel._clearHubComposeState(false)
            return
        end
        self:ClearFocus()
    end)
    replyInput:HookScript("OnEditFocusGained", function()
        if panel._inlineNotice and panel._inlineNotice.IsShown and panel._inlineNotice:IsShown() then
            panel._inlineNotice:Hide()
        end
        if ns.Chat and ns.Chat.activeThreadKey and ns.Chat.MarkThreadRead then
            ns.Chat:MarkThreadRead(ns.Chat.activeThreadKey, true)
        end
    end)

    function panel:RefreshTheme()
        panel._lastHubFontSig = nil
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(topBar, "none", p)
        if topBar._bottomRule then
            local rc = p.surfaceBorder or p.windowBorder or { 0.45, 0.40, 0.30 }
            topBar._bottomRule:SetColorTexture(rc[1], rc[2], rc[3], 0.40)
        end
        Theme:ApplyBackdrop(inviteBar, "surface", p)
        Theme:ApplyBackdrop(leftCard, "surface", p)
        Theme:ApplyBackdrop(rightCard, "surface", p)
        Theme:StyleButton(btnFilterMenu, "default")
        SyncFilterDropdownVisual()
        Theme:StyleButton(btnChatOffline, "default")
        Theme:ApplyOnlineOfflineOrb(btnChatOffline, not (ns.db and ns.db.settings and ns.db.settings.chatShowOffline == false), 24, 22)
        Theme:StyleButton(btnUnreadQuick, "default")
        Theme:StyleButton(btnNewChat, "primary")
        topBar._scChatTopSig = nil
        ReflowChatTopBar()
        Theme:StyleButton(btnRoomMenu, "default")
        Theme:StyleButton(btnManageMenu, "default")
        Theme:StyleButton(invAccept, "primary")
        Theme:StyleButton(invDecline, "danger")
        Theme:StyleButton(btnRoomInvite, "default")
        Theme:StyleButton(btnLeaveRoom, "danger")
        Theme:StyleButton(btnTargetCard, "default")
        Theme:StyleButton(btnTargetWho, "primary")
        Theme:StyleButton(btnPinLoc, "default")
        Theme:StyleButton(btnThreadActions, "default")
        Theme:StyleButton(panel.btnGenFilter, "default")
        if panel.btnWorldFilter then
            Theme:StyleButton(panel.btnWorldFilter, "default")
            panel.btnWorldFilter._scWfTxt = nil
        end
        if panel.btnCharHistory then
            Theme:StyleButton(panel.btnCharHistory, "default")
            panel.btnCharHistory._scChTxt = nil
            panel.btnCharHistory._scChBorderSig = nil
        end
        Theme:StyleButton(btnClearNotes, "danger")
        Theme:StyleButton(panel.btnMentionCfg, "primary")
        Theme:StyleButton(btnMuteThread, "default")
        Theme:StyleButton(btnSend, "primary")
        Theme:StyleButton(btnQuickReply, "default")
        Theme:StyleButton(btnScrollBottom, "default")
        Theme:ApplyBackdrop(pinnedBanner, "inset", p)
        Theme:StyleButton(btnPinPrev, "default")
        Theme:StyleButton(btnPinNext, "default")
        Theme:StyleButton(btnUnpinBanner, "default")
        if panel._replyBanner then
            Theme:ApplyBackdrop(panel._replyBanner, "inset", p)
            if panel._replyBannerClose then Theme:StyleButton(panel._replyBannerClose, "default") end
        end
        if panel._dueBar then
            Theme:ApplyBackdrop(panel._dueBar, "inset", p)
            if panel._dueBarSend then Theme:StyleButton(panel._dueBarSend, "primary") end
            if panel._dueBarSkip then Theme:StyleButton(panel._dueBarSkip, "default") end
            if panel._dueBarSnooze then Theme:StyleButton(panel._dueBarSnooze, "default") end
            if panel._dueBarCancel then Theme:StyleButton(panel._dueBarCancel, "danger") end
        end
        -- dead officialBar theme removed
        if panel.btnToggleThreads then Theme:StyleButton(panel.btnToggleThreads, "default") end
        if helpTop and helpTop.RefreshTheme then helpTop:RefreshTheme() end
        if helpComposer and helpComposer.RefreshTheme then helpComposer:RefreshTheme() end
        -- dead officialBar help theme removed
        if threadsScroll then
            threadsScroll:RefreshTheme()
            threadsScroll:Render()
        end
        if panel._syncHubStickyHeader then
            panel._syncHubStickyHeader(p)
        end
        if msgFrame and msgFrame.SetThemePalette then
            msgFrame:SetThemePalette(p)
        end
        if panel._inlineNotice and Theme and Theme.RefreshInlineNoticeOverlayTheme then
            Theme:RefreshInlineNoticeOverlayTheme(panel._inlineNotice, p)
        end
        local curStyle = (Theme.GetChatVisualStyle and Theme:GetChatVisualStyle()) or "official"
        panel._lastThemeKey = tostring(p.key or "") .. ":" .. curStyle
    end

    local function LayoutChatPanels()
        local pw = math.floor((panel:GetWidth() or 730) + 0.5)
        if pw <= 40 then pw = 730 end
        local ph = math.floor((panel:GetHeight() or 0) + 0.5)
        ReflowChatTopBar(pw)
        SyncSendButtonVisual()

        local hadToggle = panel.btnToggleThreads and panel.btnToggleThreads:IsShown() or false
        local isNarrow = pw < 540
        local hideThreads = isNarrow and (panel._compactHideThreads == true)
        if panel.btnToggleThreads then
            panel.btnToggleThreads:SetShown(isNarrow)
            if isNarrow then
                Theme:SetButtonActive(panel.btnToggleThreads, hideThreads, "default")
            end
        end
        if hadToggle ~= isNarrow then
            panel._rightHdrLayoutSig = nil
            if not (ns.Chat and ns.Chat.activeThreadKey) then
                hdrTitle:ClearAllPoints()
                if isNarrow then
                    hdrTitle:SetPoint("LEFT", panel.btnToggleThreads, "RIGHT", 6, 0)
                else
                    hdrTitle:SetPoint("LEFT", 2, 0)
                end
                hdrTitle:SetPoint("RIGHT", rightHdr, "RIGHT", -4, 0)
            else
                hdrIcoRim:ClearAllPoints()
                if isNarrow then
                    hdrIcoRim:SetPoint("LEFT", panel.btnToggleThreads, "RIGHT", 6, 0)
                else
                    hdrIcoRim:SetPoint("LEFT", rightHdr, "LEFT", 2, 0)
                end
            end
        end

        local pending = ns.Chat and ns.Chat:GetPendingRoomInvites() or {}
        local showInvite = (#pending > 0 and inviteBar:IsShown()) and true or false
        local topH = math.floor((topBar:GetHeight() or 60) + 0.5)
        local sig = pw .. ":" .. ph .. ":" .. topH .. ":" .. (showInvite and 1 or 0) .. ":" .. (hideThreads and 1 or 0)
        if panel._scChatSplitSig == sig then
            return
        end
        panel._scChatSplitSig = sig

        local topAnchor = showInvite and inviteBar or topBar
        local topGap = -4

        leftCard:ClearAllPoints()
        rightCard:ClearAllPoints()
        if isNarrow then
            if hideThreads then
                leftCard:Hide()
                rightCard:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", 0, topGap)
                rightCard:SetPoint("BOTTOMRIGHT", 0, 0)
            else
                leftCard:Show()
                local avail = math.max(200, ph - topH - 16)
                local rows = math.max(2, math.min(4, math.floor((math.floor(avail * 0.42) - 38) / 38)))
                local leftH = 38 + rows * 38
                leftCard:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", 0, topGap)
                leftCard:SetPoint("TOPRIGHT", topAnchor, "BOTTOMRIGHT", 0, topGap)
                if math.abs((leftCard:GetHeight() or 0) - leftH) >= 1 then
                    leftCard:SetHeight(leftH)
                end

                rightCard:SetPoint("TOPLEFT", leftCard, "BOTTOMLEFT", 0, -6)
                rightCard:SetPoint("BOTTOMRIGHT", 0, 0)
            end
        else
            leftCard:Show()
            local leftW = math.max(205, math.min(288, math.floor(pw * 0.31)))
            if math.abs((leftCard:GetWidth() or 0) - leftW) >= 1 then
                leftCard:SetWidth(leftW)
            end
            leftCard:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", 0, topGap)
            leftCard:SetPoint("BOTTOMLEFT", 0, 0)

            rightCard:SetPoint("TOPLEFT", leftCard, "TOPRIGHT", 8, 0)
            rightCard:SetPoint("BOTTOMRIGHT", 0, 0)
        end
    end
    if panel.btnToggleThreads then
        panel.btnToggleThreads:SetScript("OnClick", function()
            panel._compactHideThreads = not (panel._compactHideThreads == true)
            LayoutChatPanels()
            if panel.Refresh then
                panel:Refresh(false)
            end
        end)
    end
    panel:SetScript("OnSizeChanged", LayoutChatPanels)

    function panel:ApplyNavigation(opts)
        if type(opts) ~= "table" then return end
        if opts.chatFilter and opts.chatFilter ~= "" then
            self._filter = opts.chatFilter
        end
        if opts.focusInput and ns.Chat then
            ns.Chat.focusInputPending = true
        end
        local targetThreadKey = opts.chatThreadKey or opts.threadKey
        if targetThreadKey and ns.Chat and ns.Chat.SetActiveThread then
            ns.Chat:SetActiveThread(targetThreadKey, false)
        else
            local navList = FilterChatThreadsByType(self._filter, true)
            local bestUnread = FindNewestUnreadThread(navList)
            if bestUnread and ns.Chat and ns.Chat.SetActiveThread then
                ns.Chat:SetActiveThread(bestUnread.key, false)
            elseif navList[1] and ns.Chat and ns.Chat.SetActiveThread then
                ns.Chat:SetActiveThread(navList[1].key, false)
            end
        end
        if self.Refresh then
            self:Refresh(true)
        end
    end

    panel._cw = {
        ApplyHubChatFontSize = ApplyHubChatFontSize,
        LayoutChatPanels = LayoutChatPanels,
        SyncFilterDropdownVisual = SyncFilterDropdownVisual,
        SyncHubScrollBottomPill = SyncHubScrollBottomPill,
        SyncSendButtonVisual = SyncSendButtonVisual,
        UpdateChatMsgScrollbar = UpdateChatMsgScrollbar,
        btnChatOffline = btnChatOffline,
        btnClearNotes = btnClearNotes,
        btnNewReminder = btnNewReminder,
        btnFilterMenu = btnFilterMenu,
        btnFilterUnreadHit = btnFilterUnreadHit,
        btnLeaveRoom = btnLeaveRoom,
        btnMuteThread = btnMuteThread,
        btnPinLoc = btnPinLoc,
        btnQuickReply = btnQuickReply,
        btnRoomInvite = btnRoomInvite,
        btnScrollBottom = btnScrollBottom,
        btnSend = btnSend,
        btnTargetCard = btnTargetCard,
        btnTargetWho = btnTargetWho,
        btnThreadActions = btnThreadActions,
        btnUnreadQuick = btnUnreadQuick,
        composer = composer,
        filterDefs = filterDefs,
        filterUnreadBadge = filterUnreadBadge,
        hdrIcoBg = hdrIcoBg,
        hdrIcoRim = hdrIcoRim,
        hdrIcon = hdrIcon,
        hdrTitle = hdrTitle,
        invAccept = invAccept,
        invDecline = invDecline,
        invText = invText,
        inviteBar = inviteBar,
        msgFrame = msgFrame,
        msgScrollTrack = msgScrollTrack,
        -- officialBar removed
        peerBar = peerBar,
        peerStatusHover = peerStatusHover,
        peerStatusIcon = peerStatusIcon,
        peerStatusText = peerStatusText,
        pinnedBanner = pinnedBanner,
        pinnedBannerText = pinnedBannerText,
        btnPinPrev = btnPinPrev,
        btnPinNext = btnPinNext,
        replyInput = replyInput,
        rightHdr = rightHdr,
        rightHdrSep = rightHdrSep,
        rightHdrWash = rightHdrWash,
        threadSearch = threadSearch,
        threadsScroll = threadsScroll,
        thumbTex = thumbTex,
    }

    function panel:Refresh(resetScroll)
        local cw = self._cw
        local p = Theme:GetPalette()
        local themeChanged = (panel._lastThemeKey ~= p.key)
        if themeChanged then
            self:RefreshTheme()
        end

        cw.SyncFilterDropdownVisual()
        panel._unreadTonesScratch = panel._unreadTonesScratch or {}
        panel._unreadSeenScratch = panel._unreadSeenScratch or {}
        panel._unreadByFilterScratch = panel._unreadByFilterScratch or {}
        local totalUnread, badgeTones, _, allThreadsCached = CollectUnreadBadgeSummary(
            cw.filterDefs,
            panel._unreadTonesScratch,
            panel._unreadSeenScratch,
            panel._unreadByFilterScratch
        )
        self._lastTotalUnread = totalUnread
        if totalUnread > 0 then
            cw.filterUnreadBadge:SetAlpha(1)
            if cw.filterUnreadBadge.SetCountMulti and #badgeTones >= 2 then
                cw.filterUnreadBadge:SetCountMulti(totalUnread, badgeTones, false)
            elseif cw.filterUnreadBadge.SetCount then
                cw.filterUnreadBadge:SetCount(totalUnread, badgeTones[1] or "whisper")
            end
            cw.filterUnreadBadge:SetFrameLevel((cw.btnFilterMenu:GetFrameLevel() or 8) + 12)
            cw.btnFilterUnreadHit:SetSize(math.max(20, cw.filterUnreadBadge:GetWidth() or 20), math.max(20, cw.filterUnreadBadge:GetHeight() or 20))
            cw.btnFilterUnreadHit:SetFrameLevel((cw.filterUnreadBadge:GetFrameLevel() or 20) + 4)
            cw.btnFilterUnreadHit:Show()
        else
            if cw.filterUnreadBadge.SetCount then
                cw.filterUnreadBadge:SetCount(0)
            else
                cw.filterUnreadBadge:Hide()
            end
            cw.btnFilterUnreadHit:Hide()
        end

        local showChatOff = not (ns.db and ns.db.settings and ns.db.settings.chatShowOffline == false)
        local offSig = (showChatOff and "1:" or "0:") .. tostring(p.key or "")
        if cw.btnChatOffline._scOffOrbSig ~= offSig then
            cw.btnChatOffline._scOffOrbSig = offSig
            Theme:ApplyOnlineOfflineOrb(cw.btnChatOffline, showChatOff, 24, 22)
        end
        local showQuickUnread = (totalUnread > 0) or (self._filter == "unread")
        cw.btnUnreadQuick:SetShown(showQuickUnread)
        if showQuickUnread then
            cw.btnUnreadQuick._unreadCount = totalUnread
            local isUnreadActive = (self._filter == "unread" or totalUnread > 0)
            local qSig = (isUnreadActive and "1:" or "0:") .. tostring(p.key or "")
            if cw.btnUnreadQuick._scQuickToggleSig ~= qSig then
                cw.btnUnreadQuick._scQuickToggleSig = qSig
                Theme:SetIconToggle(cw.btnUnreadQuick, isUnreadActive, CHAT_UNREAD_QUICK_COLOR)
            end
        else
            cw.btnUnreadQuick._scQuickToggleSig = nil
        end

        local pending = ns.Chat and ns.Chat:GetPendingRoomInvites() or {}
        if #pending > 0 then
            local inv = pending[1]
            local invHost = inv.host or "?"
            local invRoomTitle = inv.title or inv.id
            if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                invRoomTitle = L["Private Room"]
                if tostring(invHost):find("#", 1, true) and Compat.MaskStreamerBNetName then
                    invHost = Compat.MaskStreamerBNetName(invHost)
                end
            end
            cw.invText:SetText(string.format(L["Invite to room '%s' from %s"], invRoomTitle, invHost))
            cw.invAccept._invId = inv.id
            cw.invDecline._invId = inv.id
            cw.inviteBar:Show()
        else
            cw.invAccept._invId = nil
            cw.invDecline._invId = nil
            cw.inviteBar:Hide()
        end
        cw.LayoutChatPanels()

        local threads
        if self._filter == "all" and type(allThreadsCached) == "table" then
            if showChatOff then
                threads = allThreadsCached
            else
                local visAll = panel._allOnlineScratch
                if not visAll then
                    visAll = {}
                    panel._allOnlineScratch = visAll
                else
                    wipe(visAll)
                end
                for ai = 1, #allThreadsCached do
                    local ath = allThreadsCached[ai]
                    local isDirectTh = (ath.kind == "WHISPER" or ath.kind == "BN_WHISPER")
                    if (not isDirectTh) or IsChatThreadOnline(ath) or ((ath.unread or 0) > 0) then
                        visAll[#visAll + 1] = ath
                    end
                end
                threads = visAll
            end
        else
            threads = FilterChatThreadsByType(self._filter, false, allThreadsCached)
        end
        local tQuery = cw.threadSearch and cw.threadSearch:GetText() or ""
        local qFold = (tQuery ~= "") and ((ns.Chat and ns.Chat.FoldSearchText) and ns.Chat:FoldSearchText(tQuery) or tQuery:lower()) or ""
        if qFold ~= "" then
            local filtered = panel._chatSearchScratch
            if not filtered then
                filtered = {}
                panel._chatSearchScratch = filtered
            else
                wipe(filtered)
            end
            local foldFn = ns.Chat and ns.Chat.FoldSearchText
            for _, th in ipairs(threads) do
                th._searchPreview = nil
                th._searchMatchCount = nil
                local rawThread = ns.Chat and ns.Chat.threads and ns.Chat.threads[th.key]
                if rawThread and ns.Chat then
                    if rawThread._unhydratedPrefixCount and rawThread._unhydratedPrefixCount > 0 and ns.Chat.EnsureFullHistoryHydrated then
                        ns.Chat:EnsureFullHistoryHydrated(rawThread)
                    elseif rawThread._hydrated == false and ns.Chat.EnsureThreadHydrated then
                        ns.Chat:EnsureThreadHydrated(rawThread)
                    end
                end
                local msgs = rawThread and rawThread.messages
                local msgLen = (type(msgs) == "table") and #msgs or 0
                local lastMsgRef = (msgLen > 0) and msgs[msgLen] or nil
                local titlePrevSig = (th.title or "") .. "\1" .. (th.preview or "")
                local contentRev = (ns.Chat and ns.Chat.GetThreadContentRevision)
                    and ns.Chat:GetThreadContentRevision(rawThread or th.key)
                    or ((ns.Chat and ns.Chat._contentRevision) or 0)
                local cachedHit = rawThread
                    and rawThread._scSearchQ == qFold
                    and rawThread._scSearchCnt == msgLen
                    and rawThread._scSearchLast == lastMsgRef
                    and rawThread._scSearchTitleSig == titlePrevSig
                    and rawThread._scSearchRev == contentRev
                local matchCount, latestMatchText, hayHit
                if cachedHit then
                    matchCount = rawThread._scSearchMatches or 0
                    latestMatchText = rawThread._scSearchPreview
                    hayHit = rawThread._scSearchHayHit == true
                else
                    local hay = foldFn and foldFn(ns.Chat, (th.title or "") .. " " .. (th.preview or ""))
                        or ((th.title or "") .. " " .. (th.preview or "")):lower()
                    hayHit = hay:find(qFold, 1, true) ~= nil
                    matchCount = 0
                    latestMatchText = nil
                    if type(msgs) == "table" then
                        local hayFn = ns.Chat and ns.Chat.GetMessageSearchHaystack
                        for i = msgLen, 1, -1 do
                            local m = msgs[i]
                            local mText = m and (m.deleted and L["[Message deleted]"] or (m.rawText or m.text)) or ""
                            local mSender = m and m.sender or ""
                            local mFold = (hayFn and m) and hayFn(ns.Chat, m)
                                or (foldFn and foldFn(ns.Chat, mSender .. " " .. mText) or (mSender .. " " .. mText):lower())
                            if mFold:find(qFold, 1, true) then
                                matchCount = matchCount + 1
                                if not latestMatchText then
                                    latestMatchText = (ns.Chat and ns.Chat.FormatCompactPreview) and ns.Chat:FormatCompactPreview(mText, 90, m) or mText
                                end
                            end
                        end
                    end
                    if rawThread then
                        rawThread._scSearchQ = qFold
                        rawThread._scSearchCnt = msgLen
                        rawThread._scSearchLast = lastMsgRef
                        rawThread._scSearchTitleSig = titlePrevSig
                        rawThread._scSearchRev = contentRev
                        rawThread._scSearchMatches = matchCount
                        rawThread._scSearchPreview = latestMatchText
                        rawThread._scSearchHayHit = hayHit
                    end
                end
                if matchCount > 0 then
                    th._searchPreview = latestMatchText
                    th._searchMatchCount = matchCount
                    filtered[#filtered + 1] = th
                elseif hayHit then
                    filtered[#filtered + 1] = th
                end
            end
            threads = filtered
        else
            for _, th in ipairs(threads) do
                th._searchPreview = nil
                th._searchMatchCount = nil
            end
        end
        if ns.Chat and (not ns.Chat.activeThreadKey or not ns.Chat.threads[ns.Chat.activeThreadKey]) and #threads > 0 then
            local bestUnread = FindNewestUnreadThread(threads)
            local initKey = bestUnread and bestUnread.key or nil
            if (not initKey) and ns.QuickReply and ns.QuickReply.activeKey and ns.Chat.threads[ns.QuickReply.activeKey] then
                for i = 1, #threads do
                    if threads[i] and threads[i].key == ns.QuickReply.activeKey then
                        initKey = threads[i].key
                        break
                    end
                end
            end
            if not initKey then
                for i = 1, #threads do
                    local tk = threads[i] and threads[i].key
                    if tk and tk ~= "notes:self" and tk ~= "mentions:radar" and (threads[i].count or 0) > 0 then
                        initKey = tk
                        break
                    end
                end
            end
            if not initKey then
                initKey = threads[1].key
            end
            local isPanelVisible = panel.IsVisible and panel:IsVisible() or panel:IsShown()
            ns.Chat:SetActiveThread(initKey, not isPanelVisible)
        end
        local activeKeyNow = ns.Chat and ns.Chat.activeThreadKey
        if activeKeyNow and panel:IsShown() and ns.Chat and ns.Chat.GetPeerAddonState and ns.Chat.ShouldAutoProbe and ns.Chat.ProbePeerAddon then
            local stProbe = ns.Chat:GetPeerAddonState(activeKeyNow)
            if stProbe and (stProbe.state == "registered" or stProbe.bnetGameAccId ~= nil) and ns.Chat:ShouldAutoProbe(activeKeyNow) then
                ns.Chat:ProbePeerAddon(activeKeyNow, false)
            end
        end
        if panel._composeState then
            if panel._composeState.threadKey ~= activeKeyNow and panel._clearHubComposeState then
                panel._clearHubComposeState(false)
            elseif panel._composeState.threadKey == activeKeyNow and ns.Chat and ns.Chat.ValidateComposeTarget then
                local aliveIdx = ns.Chat:ValidateComposeTarget(activeKeyNow, "reply", panel._composeState.refId, panel._composeState.msgIdx)
                if not aliveIdx and panel._clearHubComposeState then
                    panel._clearHubComposeState(true)
                elseif aliveIdx then
                    panel._composeState.msgIdx = aliveIdx
                end
            end
        end
        panel._drafts = panel._drafts or {}
        local activeDraftSlot = (activeKeyNow == "ch:general" and ns.Chat and ns.Chat.GetGeneralSubDraftKey)
            and ns.Chat:GetGeneralSubDraftKey()
            or activeKeyNow
        if panel._lastDraftSlotKey ~= activeDraftSlot then
            local prevSlot = panel._lastDraftSlotKey or panel._lastDraftThreadKey
            if prevSlot then
                if panel._editedRestoreDraftKey == panel._lastDraftThreadKey or panel._editedRestoreDraftKey == prevSlot then
                    panel._editedRestoreDraftKey = nil
                else
                    local prevText = cw.replyInput:GetText() or ""
                    local prevTrim = (Compat and Compat.Trim and Compat.Trim(prevText)) or prevText:match("^%s*(.-)%s*$") or ""
                    if prevTrim:sub(1, 1) ~= "/" then
                        panel._drafts[prevSlot] = (prevText ~= "") and prevText or nil
                        if ns.Chat and ns.Chat.SetQuickReplyDraft then
                            ns.Chat:SetQuickReplyDraft(prevSlot, prevText)
                        end
                    end
                end
            end
            panel._lastDraftThreadKey = activeKeyNow
            panel._lastDraftSlotKey = activeDraftSlot
            local hasMatchingPending = ns.Chat and ns.Chat.pendingDraftText and ((not ns.Chat.pendingDraftThreadKey) or ns.Chat.pendingDraftThreadKey == activeKeyNow)
            if not hasMatchingPending then
                local hasCentralDraftApi = (ns.Chat and ns.Chat.GetQuickReplyDraft) ~= nil
                local savedDraft = (activeDraftSlot and hasCentralDraftApi and ns.Chat:GetQuickReplyDraft(activeDraftSlot))
                    or ((not hasCentralDraftApi) and activeDraftSlot and panel._drafts[activeDraftSlot])
                    or ""
                if activeDraftSlot then
                    panel._drafts[activeDraftSlot] = (savedDraft ~= "") and savedDraft or nil
                end
                panel._suppressHubDraftSave = true
                cw.replyInput:SetText(savedDraft)
                panel._suppressHubDraftSave = false
            end
        elseif activeDraftSlot and cw.replyInput and not (cw.replyInput.HasFocus and cw.replyInput:HasFocus()) then
            if not (panel._composeState and panel._composeState.mode == "edit" and panel._composeState.threadKey == activeKeyNow) then
                local extDraft = (ns.Chat and ns.Chat.GetQuickReplyDraft and ns.Chat:GetQuickReplyDraft(activeDraftSlot)) or ""
                if (cw.replyInput:GetText() or "") ~= extDraft then
                    panel._drafts[activeDraftSlot] = (extDraft ~= "") and extDraft or nil
                    panel._suppressHubDraftSave = true
                    cw.replyInput:SetText(extDraft)
                    panel._suppressHubDraftSave = false
                end
            end
        end
        local emptyMsg = (tQuery ~= "" and L["No matching conversations found."])
            or (self._filter == "unread" and L["No unread conversations right now."])
            or L["No conversations yet. Whispers, group chats, and Private Rooms appear here."]
        local displayThreads = threads
        if cw.threadsScroll and cw.threadsScroll.SetRowHeight then
            local hiSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("highlight")) or 13
            local capSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("caption")) or 12
            local wantThH = math.max(38, math.floor(hiSz + capSz + 14))
            if cw.threadsScroll._scLastThRowH ~= wantThH then
                cw.threadsScroll._scLastThRowH = wantThH
                cw.threadsScroll:SetRowHeight(wantThH)
            end
        end
        cw.threadsScroll:SetData(displayThreads, emptyMsg, resetScroll)

        local activeKey = ns.Chat and ns.Chat.activeThreadKey
        local active = activeKey and ns.Chat.threads[activeKey]
        if active and ns.Chat then
            if active._hydrated == false and ns.Chat.EnsureThreadHydrated then
                ns.Chat:EnsureThreadHydrated(active)
            end
            if active._unhydratedPrefixCount and active._unhydratedPrefixCount > 0 and ns.Chat.EnsureFullHistoryHydrated then
                local needFull = (qFold ~= "")
                    or (ns.Chat.IsCharScopedThread and ns.Chat:IsCharScopedThread(active) and ns.Chat.GetThreadCharHistoryFilter and ns.Chat:GetThreadCharHistoryFilter(activeKey) ~= "current")
                if needFull then
                    ns.Chat:EnsureFullHistoryHydrated(active)
                elseif ns.Chat.IsCharScopedThread and ns.Chat:IsCharScopedThread(active) and ns.Chat.HydrateCurrentCharPrefixIfNeeded then
                    panel._genVisIdxScratch = panel._genVisIdxScratch or {}
                    local recentVis = ns.Chat.CollectThreadVisibleIndices and ns.Chat:CollectThreadVisibleIndices(activeKey, active.messages, 1, panel._genVisIdxScratch)
                    if type(recentVis) == "table" and #recentVis == 0 then
                        ns.Chat:HydrateCurrentCharPrefixIfNeeded(activeKey, 400, panel._genVisIdxScratch)
                    end
                end
            end
        end
        local lines = active and active.messages or nil
        local lineCount = lines and #lines or 0
        local streamerFlag = (Compat.IsStreamerMode and Compat.IsStreamerMode()) and "S1|" or "S0|"
        local urlsFlag = (not ns.db or not ns.db.settings or ns.db.settings.chatClickableUrls ~= false) and "U1|" or "U0|"
        local isGeneralAct = (activeKey == "ch:general")
        local isWorldAct = (activeKey == "ch:world")
        local isLootAct = (activeKey == "ch:loot")
        local isNotesAct = (activeKey == "notes:self")
        SocialPanels._activeChatHubPanel = panel
        panel._hubReplyInput = cw.replyInput
        if isNotesAct and SocialPanels._pendingNotesTagFilter ~= nil then
            panel._notesTagFilter = (SocialPanels._pendingNotesTagFilter ~= false) and SocialPanels._pendingNotesTagFilter or nil
            SocialPanels._pendingNotesTagFilter = nil
        end
        local isCharScopedAct = (active ~= nil and ns.Chat and ns.Chat.IsCharScopedThread and ns.Chat:IsCharScopedThread(active)) == true
        local baseGenFilterSig = (isGeneralAct and ns.Chat and ns.Chat.GetGeneralFilterSignature and ns.Chat:GetGeneralFilterSignature())
            or (isWorldAct and ns.Chat and ns.Chat.GetWorldFilterSignature and ns.Chat:GetWorldFilterSignature())
            or (isLootAct and ns.Chat and ns.Chat.GetLootFilterSignature and ns.Chat:GetLootFilterSignature())
            or ""
        local charHistSig = (isCharScopedAct and ns.Chat and ns.Chat.GetCharHistoryFilterSignature)
            and ns.Chat:GetCharHistoryFilterSignature(activeKey)
            or ""
        local genFilterSig = baseGenFilterSig .. "|" .. charHistSig
        local notesFilterSig = isNotesAct and (tostring(panel._notesFilter or "all") .. ":" .. tostring(panel._notesTagFilter or "")) or ""
        local actContentRev = (ns.Chat and ns.Chat.GetThreadContentRevision)
            and ns.Chat:GetThreadContentRevision(active or activeKey)
            or ((ns.Chat and ns.Chat._contentRevision) or 0)
        local curStyleHub = (Theme.GetChatVisualStyle and Theme:GetChatVisualStyle()) or "official"
        local dBuf = panel._delivSigBuf
        if not dBuf then dBuf = {}; panel._delivSigBuf = dBuf end
        dBuf[1] = streamerFlag
        dBuf[2] = urlsFlag
        dBuf[3] = tostring((ns.Chat and ns.Chat._guildActionRev) or 0)
        dBuf[4] = "|CS:"
        dBuf[5] = curStyleHub
        dBuf[6] = "|CR:"
        dBuf[7] = tostring(actContentRev)
        dBuf[8] = "|GF:"
        dBuf[9] = genFilterSig
        dBuf[10] = "|NF:"
        dBuf[11] = notesFilterSig
        dBuf[12] = "|"
        local dN = 12
        if active and lines and lineCount > 0 then
            local startScan = math.max(1, lineCount - 149)
            for i = startScan, lineCount do
                local ent = lines[i]
                if ent and not ent.incoming and ent.viaAddon then
                    dBuf[dN + 1] = i
                    dBuf[dN + 2] = ":"
                    dBuf[dN + 3] = tostring(ent.deliveryState or "")
                    dBuf[dN + 4] = ";"
                    dN = dN + 4
                end
            end
        end
        local delivSig = table.concat(dBuf, "", 1, dN)
        local sameRenderedThread = (panel._renderedMsgActiveKey == activeKey) and (panel._renderedMsgNil == (active == nil))
        local needBannerReset = resetScroll and (panel._renderedUnreadBannerShown == true)
        local prevSameThread = sameRenderedThread and (not needBannerReset)
        local filterChangedNow = (isGeneralAct or isWorldAct or isLootAct or isCharScopedAct) and (panel._renderedGeneralFilterSig ~= genFilterSig)
        local prevMsgCount = panel._renderedMsgCount or 0
        local wasAtBottom = (not cw.msgFrame.AtBottom) or (cw.msgFrame:AtBottom() ~= false)
        local savedScrollOff = (prevSameThread and (not filterChangedNow) and (not wasAtBottom) and cw.msgFrame.GetScrollOffset) and (cw.msgFrame:GetScrollOffset() or 0) or 0
        local prevRenderedLines = (prevSameThread and cw.msgFrame.GetNumMessages) and (cw.msgFrame:GetNumMessages() or 0) or 0
        local incStartMsgIdx = nil
        if (not themeChanged)
            and (not needBannerReset)
            and (not panel._showingEmptyGeneralHint)
            and active ~= nil
            and prevSameThread
            and (panel._renderedMsgNil == false)
            and (panel._renderedSearchFold == "")
            and (qFold == "")
            and (panel._renderedMsgDelivSig == delivSig)
            and (prevMsgCount > 0)
            and (cw.msgFrame._isStreamViewport or prevRenderedLines < 480)
            and (lineCount >= prevMsgCount)
            and lines ~= nil
        then
            if lineCount > prevMsgCount and panel._renderedMsgFirst == lines[1] and panel._renderedMsgLast == lines[prevMsgCount] then
                incStartMsgIdx = prevMsgCount + 1
            elseif panel._renderedMsgLast and lineCount >= prevMsgCount then
                for backIdx = lineCount, math.max(1, lineCount - 10), -1 do
                    if lines[backIdx] == panel._renderedMsgLast then
                        if backIdx < lineCount then
                            incStartMsgIdx = backIdx + 1
                        end
                        break
                    end
                end
            end
        end
        local canIncrementalAppend = (incStartMsgIdx ~= nil and incStartMsgIdx <= lineCount)
        local needMsgRebuild = canIncrementalAppend
            or themeChanged or (not sameRenderedThread) or needBannerReset
            or panel._renderedMsgCount ~= lineCount
            or (lines and (panel._renderedMsgFirst ~= lines[1] or panel._renderedMsgLast ~= lines[lineCount]))
            or panel._renderedMsgDelivSig ~= delivSig
            or panel._renderedSearchFold ~= qFold
        if (not needMsgRebuild) and resetScroll and not panel._scExplicitHistoryBrowse then
            if cw.msgFrame.ScrollToBottom then
                cw.msgFrame:ScrollToBottom()
            end
        end
        local prevTotalH = (canIncrementalAppend and cw.msgFrame.GetTotalHeight) and (cw.msgFrame:GetTotalHeight() or 0) or 0
        local visDeltaAdded = 0
        local hasOutgoingAdded = false
        if prevSameThread and (not filterChangedNow) and (qFold == "") and lines and lineCount > prevMsgCount then
            local chkFrom = canIncrementalAppend and incStartMsgIdx or math.max(1, prevMsgCount + 1)
            for di = chkFrom, lineCount do
                local dm = lines[di]
                local dmVisOk = (not ns.Chat or not ns.Chat.IsThreadEntryVisible or ns.Chat:IsThreadEntryVisible(activeKey, dm))
                if type(dm) == "table" and dm.text and dmVisOk then
                    visDeltaAdded = visDeltaAdded + 1
                    if dm.incoming == false then
                        hasOutgoingAdded = true
                    end
                end
            end
        end
        local shouldPreserveHubScroll = false
        if prevSameThread and (not filterChangedNow) and (qFold == "") and (not hasOutgoingAdded) and (not wasAtBottom) and savedScrollOff > 0 then
            if visDeltaAdded <= 0 or panel._scExplicitHistoryBrowse == true or not cw.msgFrame._isStreamViewport then
                shouldPreserveHubScroll = true
            else
                local vpH = (cw.msgFrame.GetHeight and cw.msgFrame:GetHeight()) or 220
                local nearBottomThreshold = math.max(54, math.min(96, math.floor(vpH * 0.36 + 0.5)))
                if savedScrollOff > nearBottomThreshold then
                    shouldPreserveHubScroll = true
                end
            end
        end
        panel._pendingRestoreScrollOffset = shouldPreserveHubScroll and savedScrollOff or nil
        panel._pendingRestorePrevLines = prevRenderedLines
        panel._pendingRestorePrevTotalH = prevTotalH
        if not prevSameThread or hasOutgoingAdded or not shouldPreserveHubScroll then
            panel._scrollUnreadNew = 0
            if not prevSameThread or hasOutgoingAdded then
                panel._scExplicitHistoryBrowse = nil
            end
        elseif panel._pendingRestoreScrollOffset and visDeltaAdded > 0 then
            panel._scrollUnreadNew = (panel._scrollUnreadNew or 0) + visDeltaAdded
        end
        cw.ApplyHubChatFontSize()
        if needMsgRebuild then
            panel._renderedMsgActiveKey = activeKey
            panel._renderedMsgNil = (active == nil)
            panel._renderedMsgCount = lineCount
            panel._renderedMsgFirst = lines and lines[1] or nil
            panel._renderedMsgLast = (lines and lineCount > 0) and lines[lineCount] or nil
            panel._renderedMsgDelivSig = delivSig
            panel._renderedGeneralFilterSig = genFilterSig
            panel._renderedSearchFold = qFold
            if not canIncrementalAppend then
                panel._showingEmptyGeneralHint = nil
                panel._renderedLastDayKey = nil
                panel._renderedLastDateLabel = nil
                panel._renderedLastPairKey = nil
                panel._renderedLastGroupKey = nil
                panel._renderedLastMsgTs = nil
                panel._renderedUnreadBannerShown = nil
                panel._renderedLastSenderKey = nil
                panel._renderedLastSenderTs = nil
                panel._renderedLastTurnStartTs = nil
                panel._renderedLastSenderTextX = nil
                cw.msgFrame:Clear()
            end
        end

        if active then
            local isRoom = active.kind == "ROOM"
            local isNotes = active.kind == "NOTES"
            local isMentions = active.kind == "MENTIONS"
            local isAddons = (active.kind == "ADDONS" or activeKey == "ch:addons")
            local isWorld = (active.kind == "WORLD" or activeKey == "ch:world")
            local isLoot = (active.kind == "LOOT_LOG" or activeKey == "ch:loot")
            local isSc = (active.kind == "SC_LOG" or activeKey == "ch:sc")
            local isReadOnly = isMentions or isAddons or isWorld or isLoot or isSc
            local isDirect = (active.kind == "WHISPER" or active.kind == "BN_WHISPER")
            local pState = (ns.Chat and ns.Chat.GetPeerAddonState) and ns.Chat:GetPeerAddonState(activeKey) or { state = "none", verified = isRoom }
            local isMuted = ns.Chat and ns.Chat:IsThreadMuted(activeKey)
            local activeUnread = (not isMuted and active.unread) or 0
            local room = isRoom and ns.Chat:GetRoom(active.roomId)
            local memberCount = 0
            if room and room.members then
                for _ in pairs(room.members) do memberCount = memberCount + 1 end
            end
            local unreadHdrTag = (activeUnread > 0) and ("  |cffff5555[" .. ((activeUnread == 1) and L["1 unread"] or string.format(L["%d unread"], activeUnread)) .. "]|r") or ""
            local availState = ns.Chat and ns.Chat.GetThreadAvailabilityStatus and ns.Chat:GetThreadAvailabilityStatus(activeKey)
            local availHdrTag = (availState == "DND" and ("  |cfff54747[" .. L["DND"] .. "]|r"))
                or (availState == "AFK" and ("  |cffff9b3d[" .. L["AFK"] .. "]|r"))
                or ""
            local hdrFac = ((not isNotes) and (not isRoom) and isDirect) and (pState.faction
                or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(pState.activeChar or active.targetName, nil, active.bnetAccountID))
                or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(pState.activeChar or active.targetName, nil, active.bnetAccountID))) or nil
            local hdrFacIco = (hdrFac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(hdrFac, 14)) or ""
            local shownHdrTitle = (isDirect and (not isNotes) and pState.activeChar and pState.activeChar ~= "" and not tostring(pState.activeChar):find("#", 1, true))
                and pState.activeChar
                or (active.title or "")
            if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                if isRoom then
                    shownHdrTitle = L["Private Room"]
                elseif (active.kind == "BN_WHISPER" or tostring(shownHdrTitle):find("#", 1, true)) and Compat.MaskStreamerBNetName then
                    shownHdrTitle = Compat.MaskStreamerBNetName(shownHdrTitle)
                end
            end
            local hdrFavKey = isDirect and ResolveChatFavKey(active) or nil
            local hdrStar = (hdrFavKey and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(hdrFavKey) == true)
                and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(14) or "") or ""
            local hdrLvl = isDirect and (not isNotes) and ((active.level and active.level > 0 and active.level)
                or (ns.Chat and ns.Chat.ResolvePlayerLevel and ns.Chat:ResolvePlayerLevel(active.lookupKey, shownHdrTitle, active.guid, active.bnetAccountID))) or nil
            local hdrLvlTag = (hdrLvl and hdrLvl > 0) and (" |cff9da7b5[" .. L["Lv."] .. tostring(math.floor(hdrLvl)) .. "]|r") or ""
            local hdrOut = hdrStar .. hdrFacIco .. shownHdrTitle .. hdrLvlTag .. availHdrTag .. unreadHdrTag
            if qFold ~= "" and active._scSearchMatches and active._scSearchMatches > 0 then
                hdrOut = hdrOut .. "  |cffffd24d[" .. tostring(active._scSearchMatches) .. "]|r"
            end
            if cw.hdrTitle._scHdrText ~= hdrOut then
                cw.hdrTitle._scHdrText = hdrOut
                cw.hdrTitle:SetText(hdrOut)
            end
            if cw.hdrIcon and Theme and Theme.ResolveThreadIcon then
                local gT = (active.kind == "GENERAL" and ns.Chat and ns.Chat.GetGeneralTargetInfo) and ns.Chat:GetGeneralTargetInfo() or nil
                local chromeSig = tostring(active.kind) .. ":" .. tostring(isDirect and active.classFile or "") .. ":" .. tostring(gT and gT.channelId or 0) .. ":" .. tostring(gT and gT.isYell and 1 or 0) .. ":" .. tostring(p.key or "")
                if themeChanged or panel._scRightHdrChromeSig ~= chromeSig then
                    panel._scRightHdrChromeSig = chromeSig
                    local icoTex, icoTc, ir, ig, ib = Theme:ResolveThreadIcon(active.kind, isDirect and active.classFile or nil, gT)
                    local toneKey = Theme.GetChatToneForKind and Theme:GetChatToneForKind(active.kind) or "whisper"
                    local toneSpec = Theme.GetChatToneSpec and Theme:GetChatToneSpec(toneKey)
                    local acc = (toneSpec and toneSpec.accent) or { 0.65, 0.72, 0.85 }
                    cw.hdrIcoRim:SetVertexColor(acc[1], acc[2], acc[3], 0.75)
                    cw.hdrIcon:SetTexture(icoTex)
                    if icoTc then
                        cw.hdrIcon:SetTexCoord(icoTc[1], icoTc[2], icoTc[3], icoTc[4])
                    else
                        cw.hdrIcon:SetTexCoord(0, 1, 0, 1)
                    end
                    cw.hdrIcon:SetVertexColor(ir or 1, ig or 1, ib or 1, 1)
                    cw.hdrIcoRim:Show()
                    cw.hdrIcoBg:Show()
                    cw.hdrIcon:Show()
                    if cw.thumbTex then
                        cw.thumbTex:SetVertexColor(acc[1], acc[2], acc[3], 0.72)
                    end
                    panel._activeToneRgb = acc
                    if cw.replyInput and cw.replyInput.HasFocus and cw.replyInput:HasFocus() and cw.replyInput.SetBackdropBorderColor then
                        cw.replyInput:SetBackdropBorderColor(acc[1], acc[2], acc[3], 0.95)
                    end
                    if cw.btnScrollBottom and cw.btnScrollBottom.SetBackdropBorderColor then
                        cw.btnScrollBottom:SetBackdropBorderColor(acc[1], acc[2], acc[3], 0.85)
                    end
                    if cw.rightHdrWash then
                        cw.rightHdrWash:Show()
                        if Theme.ApplySafeGradient then
                            Theme:ApplySafeGradient(cw.rightHdrWash, "HORIZONTAL", acc[1], acc[2], acc[3], 0.14, acc[1], acc[2], acc[3], 0.00)
                        else
                            cw.rightHdrWash:SetColorTexture(acc[1], acc[2], acc[3], 0.08)
                        end
                    end
                    if cw.rightHdrSep then
                        if Theme.ApplySafeGradient then
                            Theme:ApplySafeGradient(cw.rightHdrSep, "HORIZONTAL", acc[1], acc[2], acc[3], 0.65, acc[1], acc[2], acc[3], 0.12)
                        else
                            cw.rightHdrSep:SetColorTexture(acc[1], acc[2], acc[3], 0.45)
                        end
                    end
                end
            end

            cw.btnRoomInvite:SetShown(isRoom)
            cw.btnLeaveRoom:SetShown(isRoom)
            local hubWhoDisp = (not isNotes and not isMentions and not isRoom and isDirect and ns.QuickReply and ns.QuickReply.ResolveThreadWhoTarget)
                and ns.QuickReply:ResolveThreadWhoTarget(active) or nil
            cw.btnTargetCard:SetShown((not isNotes) and (not isMentions) and isDirect and (active.targetName ~= nil or active.bnetAccountID ~= nil))
            cw.btnTargetWho:SetShown(hubWhoDisp ~= nil and ((not hdrLvl) or hdrLvl <= 0))
            cw.btnPinLoc:SetShown((not isNotes) and (not isMentions) and (not isRoom) and isDirect and pState.verified == true)
            cw.btnNewReminder:SetShown(isNotes)
            cw.btnClearNotes:SetShown(isNotes and type(active.messages) == "table" and #active.messages > 0)
            cw.btnMuteThread:SetShown((not isNotes) and (not isAddons) and (not isWorld) and (not isLoot) and (not isSc))
            cw.btnThreadActions:SetShown((not isMentions))
            if panel.btnGenFilter then
                local showGenFilt = (activeKey == "ch:general")
                panel.btnGenFilter:SetShown(showGenFilt)
                if showGenFilt and ns.Chat and ns.Chat.GetGeneralFilterCounts then
                    local enCnt, totCnt = ns.Chat:GetGeneralFilterCounts()
                    local gfOn = ((tonumber(enCnt) or 0) < (tonumber(totCnt) or 0))
                        or (ns.Chat.IsAddonTabSeparated and ns.Chat:IsAddonTabSeparated())
                    Theme:SetIconToggle(panel.btnGenFilter, gfOn == true, { 0.98, 0.78, 0.24 })
                end
            end
            if panel.btnWorldFilter then
                local showWorldFilt = (activeKey == "ch:world" or activeKey == "ch:loot")
                panel.btnWorldFilter:SetShown(showWorldFilt)
                if showWorldFilt and ns.Chat then
                    local isLootFilt = (activeKey == "ch:loot")
                    local wfKind = isLootFilt and "loot" or "world"
                    local wfKey = isLootFilt
                        and (ns.Chat.GetLootTabFilter and ns.Chat:GetLootTabFilter() or "all")
                        or (ns.Chat.GetWorldTabFilter and ns.Chat:GetWorldTabFilter() or "all")
                    local wfLbl = isLootFilt
                        and (ns.Chat.GetLootFilterLabel and ns.Chat:GetLootFilterLabel(wfKey) or L["All"])
                        or (ns.Chat.GetWorldFilterLabel and ns.Chat:GetWorldFilterLabel(wfKey) or L["All"])
                    local wCounts = isLootFilt
                        and (ns.Chat.GetLootFilterCounts and ns.Chat:GetLootFilterCounts() or nil)
                        or (ns.Chat.GetWorldFilterCounts and ns.Chat:GetWorldFilterCounts() or nil)
                    local activeCnt = (wCounts and tonumber(wCounts[wfKey])) or 0
                    local wfTxt = wfLbl .. (activeCnt > 0 and (" (" .. tostring(activeCnt) .. ")") or "") .. " v"
                    local fontRev = (Theme and Theme._fontScaleRev) or 0
                    if panel.btnWorldFilter._scWfTxt ~= wfTxt or panel.btnWorldFilter._scWfFontRev ~= fontRev or panel.btnWorldFilter._scWfKind ~= wfKind then
                        panel.btnWorldFilter._scWfTxt = wfTxt
                        panel.btnWorldFilter._scWfFontRev = fontRev
                        panel.btnWorldFilter._scWfKind = wfKind
                        Theme:SetButtonText(panel.btnWorldFilter, wfTxt)
                        Theme:AutoFitButton(panel.btnWorldFilter, 52, 16, 148)
                    end
                    local wfAcc = panel._activeToneRgb
                    if panel.btnWorldFilter.SetBackdropBorderColor and wfAcc then
                        if wfKey ~= "all" then
                            panel.btnWorldFilter:SetBackdropBorderColor(0.98, 0.78, 0.24, 0.92)
                        else
                            panel.btnWorldFilter:SetBackdropBorderColor(wfAcc[1], wfAcc[2], wfAcc[3], 0.85)
                        end
                    end
                end
            end
            if panel.btnCharHistory then
                panel.btnCharHistory:SetShown(isCharScopedAct)
                if isCharScopedAct and ns.Chat and activeKey then
                    local chMode = ns.Chat.GetThreadCharHistoryFilter and ns.Chat:GetThreadCharHistoryFilter(activeKey) or "current"
                    local chLbl = (ns.Chat.GetCharHistoryFilterButtonLabel and ns.Chat:GetCharHistoryFilterButtonLabel(activeKey, false)) or L["This char"]
                    local chTxt = chLbl .. " v"
                    local fontRev = (Theme and Theme._fontScaleRev) or 0
                    if panel.btnCharHistory._scChTxt ~= chTxt or panel.btnCharHistory._scChFontRev ~= fontRev or panel.btnCharHistory._scChMode ~= chMode then
                        panel.btnCharHistory._scChTxt = chTxt
                        panel.btnCharHistory._scChFontRev = fontRev
                        panel.btnCharHistory._scChMode = chMode
                        Theme:SetButtonText(panel.btnCharHistory, chTxt)
                        Theme:AutoFitButton(panel.btnCharHistory, 48, 14, 132)
                    end
                    local isNonDef = (chMode ~= "current")
                    local chBorderSig = (isNonDef and "1:" or "0:") .. tostring(p and p.key or "dark")
                    Theme:SetButtonActive(panel.btnCharHistory, isNonDef, "default")
                    if panel.btnCharHistory._scChBorderSig ~= chBorderSig then
                        panel.btnCharHistory._scChBorderSig = chBorderSig
                        if panel.btnCharHistory.SetBackdropBorderColor then
                            if isNonDef then
                                panel.btnCharHistory:SetBackdropBorderColor(0.98, 0.78, 0.24, 0.92)
                            elseif p and (p.btnBorder or p.surfaceBorder) then
                                local bc = p.btnBorder or p.surfaceBorder
                                panel.btnCharHistory:SetBackdropBorderColor(bc[1], bc[2], bc[3], bc[4] or 1)
                            end
                        end
                    end
                end
            end
            if panel.btnMentionCfg then
                panel.btnMentionCfg:SetShown(isMentions)
            end
            cw.btnMuteThread._scMuted = isMuted
            local muteBtnSig = (isMuted and "1:" or "0:") .. tostring(p.key or "")
            if cw.btnMuteThread._scMuteStateSig ~= muteBtnSig then
                cw.btnMuteThread._scMuteStateSig = muteBtnSig
                if cw.btnMuteThread.ico then
                    local bellTex = isMuted
                        and "Interface\\AddOns\\SocialCentral\\Media\\bell-off"
                        or "Interface\\AddOns\\SocialCentral\\Media\\bell-on"
                    cw.btnMuteThread.ico:SetTexture(bellTex)
                    local btc = Theme and Theme.ResolveIconTexCoord and Theme:ResolveIconTexCoord(bellTex)
                    if btc then
                        cw.btnMuteThread.ico:SetTexCoord(btc[1], btc[2], btc[3], btc[4])
                    end
                    if isMuted then
                        cw.btnMuteThread.ico:SetVertexColor(0.96, 0.58, 0.28, 1)
                    else
                        cw.btnMuteThread.ico:SetVertexColor(1, 1, 1, 1)
                    end
                end
                Theme:SetButtonActive(cw.btnMuteThread, isMuted, "default")
            end

            local orderedRight = panel._orderedRightScratch
            if not orderedRight then
                orderedRight = {}
                panel._orderedRightScratch = orderedRight
            else
                wipe(orderedRight)
            end
            if cw.btnLeaveRoom:IsShown() then orderedRight[#orderedRight + 1] = cw.btnLeaveRoom end
            if cw.btnRoomInvite:IsShown() then orderedRight[#orderedRight + 1] = cw.btnRoomInvite end
            if cw.btnNewReminder:IsShown() then orderedRight[#orderedRight + 1] = cw.btnNewReminder end
            if cw.btnClearNotes:IsShown() then orderedRight[#orderedRight + 1] = cw.btnClearNotes end
            if cw.btnThreadActions:IsShown() then orderedRight[#orderedRight + 1] = cw.btnThreadActions end
            if panel.btnGenFilter and panel.btnGenFilter:IsShown() then orderedRight[#orderedRight + 1] = panel.btnGenFilter end
            if panel.btnWorldFilter and panel.btnWorldFilter:IsShown() then orderedRight[#orderedRight + 1] = panel.btnWorldFilter end
            if panel.btnCharHistory and panel.btnCharHistory:IsShown() then orderedRight[#orderedRight + 1] = panel.btnCharHistory end
            if panel.btnMentionCfg and panel.btnMentionCfg:IsShown() then orderedRight[#orderedRight + 1] = panel.btnMentionCfg end
            if cw.btnMuteThread:IsShown() then orderedRight[#orderedRight + 1] = cw.btnMuteThread end
            if cw.btnTargetCard:IsShown() then orderedRight[#orderedRight + 1] = cw.btnTargetCard end
            if cw.btnTargetWho:IsShown() then orderedRight[#orderedRight + 1] = cw.btnTargetWho end
            if cw.btnPinLoc:IsShown() then orderedRight[#orderedRight + 1] = cw.btnPinLoc end
            local rightSig = (cw.btnLeaveRoom:IsShown() and "1" or "0")
                .. (cw.btnRoomInvite:IsShown() and "1" or "0")
                .. (cw.btnNewReminder:IsShown() and "1" or "0")
                .. (cw.btnClearNotes:IsShown() and "1" or "0")
                .. (cw.btnThreadActions:IsShown() and "1" or "0")
                .. ((panel.btnGenFilter and panel.btnGenFilter:IsShown()) and "1" or "0")
                .. ((panel.btnWorldFilter and panel.btnWorldFilter:IsShown()) and (tostring(panel.btnWorldFilter:GetWidth() or 78)) or "0")
                .. ((panel.btnCharHistory and panel.btnCharHistory:IsShown()) and (tostring(panel.btnCharHistory:GetWidth() or 74)) or "0")
                .. ((panel.btnMentionCfg and panel.btnMentionCfg:IsShown()) and "1" or "0")
                .. (cw.btnMuteThread:IsShown() and "1" or "0")
                .. (cw.btnTargetCard:IsShown() and "1" or "0")
                .. (cw.btnTargetWho:IsShown() and "1" or "0")
                .. (cw.btnPinLoc:IsShown() and "1" or "0")
                .. ((panel.btnToggleThreads and panel.btnToggleThreads:IsShown()) and "1" or "0")
            if panel._rightHdrLayoutSig ~= rightSig then
                panel._rightHdrLayoutSig = rightSig
                local rightGap = -4
                local prevR
                for _, rb in ipairs(orderedRight) do
                    rb:ClearAllPoints()
                    if not prevR then
                        rb:SetPoint("RIGHT", cw.rightHdr, "RIGHT", 0, 0)
                    else
                        rb:SetPoint("RIGHT", prevR, "LEFT", rightGap, 0)
                    end
                    prevR = rb
                end
                cw.peerBar:Show()
                cw.peerBar:ClearAllPoints()
                if prevR then
                    cw.peerBar:SetPoint("RIGHT", prevR, "LEFT", -6, 0)
                else
                    cw.peerBar:SetPoint("RIGHT", cw.rightHdr, "RIGHT", -2, 0)
                end
                cw.hdrIcoRim:ClearAllPoints()
                if panel.btnToggleThreads and panel.btnToggleThreads:IsShown() then
                    cw.hdrIcoRim:SetPoint("LEFT", panel.btnToggleThreads, "RIGHT", 6, 0)
                else
                    cw.hdrIcoRim:SetPoint("LEFT", cw.rightHdr, "LEFT", 2, 0)
                end
                cw.hdrTitle:ClearAllPoints()
                cw.hdrTitle:SetPoint("LEFT", cw.hdrIcoRim, "RIGHT", 6, 0)
                cw.hdrTitle:SetPoint("RIGHT", cw.peerBar, "LEFT", -6, 0)
            end

            -- Compact inline peer status pill inside rightHdr (full explanation + AFK/DND message on hover)
            cw.peerStatusIcon:Show()
            if not cw.peerStatusText._scAnchored then
                cw.peerStatusText._scAnchored = true
                cw.peerStatusIcon:SetTexCoord(0, 1, 0, 1)
                cw.peerStatusIcon:SetVertexColor(1, 1, 1)
                cw.peerStatusText:ClearAllPoints()
                cw.peerStatusText:SetPoint("LEFT", cw.peerStatusIcon, "RIGHT", 4, 0)
                cw.peerStatusText:SetPoint("RIGHT", cw.peerBar, "RIGHT", -2, 0)
            end
            if themeChanged or cw.peerStatusText._scThemeKey ~= p.key then
                cw.peerStatusText._scThemeKey = p.key
                cw.peerStatusText:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            end

            local function SetPeerStatus(iconTex, r, g, b, shortTxt, tipTitle, tipDesc, texCoord)
                cw.peerBar:Show()
                local finalDesc = tipDesc or ""
                if isDirect and (availState == "AFK" or availState == "DND") and type(active.peerStatusMsg) == "string" and active.peerStatusMsg ~= "" then
                    local stTag = (availState == "DND") and L["DND"] or L["AFK"]
                    finalDesc = (finalDesc ~= "" and (finalDesc .. "\n") or "") .. "|cffffd24d" .. stTag .. ":|r " .. active.peerStatusMsg
                end
                cw.peerStatusHover._tipTitle = tipTitle
                cw.peerStatusHover._tipDesc = finalDesc
                local pSig = tostring(iconTex) .. ":" .. tostring(r) .. ":" .. tostring(g) .. ":" .. tostring(b) .. ":" .. tostring(shortTxt)
                if cw.peerBar._scPeerStatusSig == pSig then
                    return
                end
                cw.peerBar._scPeerStatusSig = pSig
                cw.peerStatusIcon:SetTexture(iconTex)
                local tc = texCoord or (Theme and Theme.ResolveIconTexCoord and Theme:ResolveIconTexCoord(iconTex))
                if tc then
                    cw.peerStatusIcon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
                else
                    cw.peerStatusIcon:SetTexCoord(0, 1, 0, 1)
                end
                cw.peerStatusIcon:SetVertexColor(r, g, b)
                local hdrW = (cw.rightHdr and cw.rightHdr.GetWidth and cw.rightHdr:GetWidth()) or 420
                local iconOnly = (hdrW > 40 and hdrW < 340)
                if iconOnly then
                    cw.peerStatusText:Hide()
                    cw.peerBar:SetWidth(20)
                else
                    cw.peerStatusText:Show()
                    cw.peerStatusText:SetWidth(0)
                    cw.peerStatusText:SetText(shortTxt)
                    local txtW = (cw.peerStatusText.GetStringWidth and cw.peerStatusText:GetStringWidth()) or 40
                    cw.peerBar:SetWidth(math.max(38, math.min(132, math.ceil(txtW) + 20)))
                end
            end

            local parsedAct = active.targetName and Compat.ParseCharacterName and Compat.ParseCharacterName(active.targetName) or nil
            local bInfo = parsedAct and parsedAct.lookupKey and ns.Social and ns.Social.GetBNetLinkInfo
                and ns.Social:GetBNetLinkInfo(parsedAct.lookupKey) or nil
            local isBNetRedirectActive = (not isNotes) and (not isRoom) and active.kind == "WHISPER"
                and bInfo and bInfo.online == true
                and ((bInfo.sameFaction == false) or (pState.state == "offline") or (bInfo.activeLookupKey ~= (parsedAct and parsedAct.lookupKey)))

            local destInfo = (not isNotes and not isRoom and ns.Chat and ns.Chat.GetOfficialDestinationInfo)
                and ns.Chat:GetOfficialDestinationInfo(activeKey) or nil
            local isAltRedirectActive = (destInfo and destInfo.isAltRedirect == true) or false

            local nowTransient = (GetTime and GetTime()) or 0
            local typingHdr = (ns.Chat and ns.Chat.GetThreadTypingLabel) and ns.Chat:GetThreadTypingLabel(activeKey) or nil
            if panel._hubTransientText and panel._hubTransientUntil and nowTransient < panel._hubTransientUntil then
                SetPeerStatus(
                    panel._hubTransientIcon or "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
                    panel._hubTransientR or 0.35,
                    panel._hubTransientG or 0.90,
                    panel._hubTransientB or 0.45,
                    panel._hubTransientText,
                    panel._hubTransientTitle or panel._hubTransientText,
                    panel._hubTransientDesc or ""
                )
            elseif typingHdr and typingHdr ~= "" then
                SetPeerStatus(
                    "Interface\\Icons\\INV_Misc_Note_01", 0.35, 0.92, 0.55,
                    "|cff4ade80" .. typingHdr .. "|r",
                    L["Typing Indicator"],
                    typingHdr,
                    { 0.08, 0.92, 0.08, 0.92 }
                )
            elseif isNotes or isMentions then
                cw.peerBar._scPeerStatusSig = "__HIDDEN__"
                cw.peerBar:SetWidth(1)
                cw.peerBar:Hide()
            elseif isWorld then
                local wfLbl = (ns.Chat and ns.Chat.GetWorldFilterLabel) and ns.Chat:GetWorldFilterLabel() or L["All"]
                SetPeerStatus(
                    "Interface\\Icons\\INV_Misc_Note_01", 0.44, 0.90, 0.76,
                    "|cff70e6c2" .. L["Read-Only"] .. " · " .. wfLbl .. "|r",
                    L["World Logs"] .. " · " .. wfLbl,
                    L["Click to filter Loot, Crafting, Progress, and System logs — or right-click for tab options."],
                    { 0.08, 0.92, 0.08, 0.92 }
                )
            elseif isLoot then
                local lfLbl = (ns.Chat and ns.Chat.GetLootFilterLabel) and ns.Chat:GetLootFilterLabel() or L["All"]
                SetPeerStatus(
                    "Interface\\Icons\\INV_Misc_Bag_10_Blue", 0.28, 0.90, 0.46,
                    "|cff47ef66" .. L["Read-Only"] .. " · " .. lfLbl .. "|r",
                    L["Loot Log"] .. " · " .. lfLbl,
                    L["Click to filter Items, Rolls, and Money — or right-click for tab options."],
                    { 0.08, 0.92, 0.08, 0.92 }
                )
            elseif isSc then
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\icon", 1, 1, 1,
                    "|cff58a6ff" .. L["Read-Only"] .. "|r",
                    "SocialCentral [SC]",
                    L["SocialCentral notices, alerts, and command output appear here cleanly separated from General player chat (read-only). Right-click for tab options."]
                )
            elseif isAddons then
                SetPeerStatus(
                    "Interface\\Icons\\INV_Misc_Gear_01", 1.0, 0.85, 0.35,
                    "|cfff5b841" .. L["Read-Only"] .. "|r",
                    L["Addons & Errors"],
                    L["Notices and [Origin: Addon] system warnings from other addons appear here cleanly separated from General chat."],
                    { 0.08, 0.92, 0.08, 0.92 }
                )
            elseif activeKey == "ch:general" then
                local gTInfo = (ns.Chat and ns.Chat.GetGeneralTargetInfo) and ns.Chat:GetGeneralTargetInfo() or nil
                local chanLbl = (gTInfo and gTInfo.isYell and ("/y · " .. L["Yell"]))
                    or (gTInfo and gTInfo.channelId and ("/" .. tostring(gTInfo.channelId) .. " · " .. tostring(gTInfo.title or gTInfo.name or "")))
                    or ("/s · " .. L["Say"])
                local preset = (ns.Chat and ns.Chat.GetGeneralFilterPreset) and ns.Chat:GetGeneralFilterPreset() or "all"
                local modeTxt = (preset == "players" and L["Players Only"])
                    or (preset == "players_npc" and L["Players + NPCs"])
                    or L["All Messages"]
                SetPeerStatus(
                    "Interface\\Icons\\INV_Misc_Spyglass_03", 0.98, 0.80, 0.28,
                    "|cff9da7b5" .. chanLbl .. "|r",
                    L["General"] .. " · " .. chanLbl .. " · " .. modeTxt,
                    L["Click the filter icon on the right (or right-click General) to switch Players Only, NPCs, System, or Addons."],
                    { 0.08, 0.92, 0.08, 0.92 }
                )
            elseif isRoom then
                local memLabel = (memberCount == 1) and L["1 member"] or string.format(L["%d members"], memberCount)
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\icon", 1, 1, 1,
                    "|cff3fb950" .. memLabel .. "|r",
                    L["Addon Private Room"],
                    memLabel
                )
            elseif activeKey == "ch:alliance" or pState.state == "alliance" then
                local allCfg = ns.Clan and ns.Clan.GetAllianceConfig and ns.Clan:GetAllianceConfig() or {}
                local allName = (allCfg.name and allCfg.name ~= "") and allCfg.name or L["Cross-Guild Alliance"]
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\icon", 1, 1, 1,
                    "|cff3fb950" .. allName .. "|r",
                    L["Alliance Chat"],
                    allName
                )
            elseif isBNetRedirectActive then
                local activeLbl = bInfo.activeDisplayName or bInfo.bnetName or "Battle.net"
                if Compat.IsStreamerMode and Compat.IsStreamerMode()
                    and ((not bInfo.activeDisplayName) or tostring(activeLbl):find("#", 1, true))
                    and Compat.MaskStreamerBNetName
                then
                    activeLbl = Compat.MaskStreamerBNetName(activeLbl)
                end
                local facLbl = bInfo.faction and ((bInfo.faction == "Alliance") and L["Alliance"] or L["Horde"]) or nil
                local shortLbl = (bInfo.sameFaction == false and facLbl)
                    and ("|cff58a6ffB.net · " .. facLbl .. "|r")
                    or ("|cff58a6ffB.net -> " .. activeLbl .. "|r")
                local desc = string.format(
                    L["Character offline or opposite faction. Messages sent here are automatically redirected to Battle.net (%s) tagged [To %s]."],
                    activeLbl,
                    (parsedAct and parsedAct.displayName) or active.title or "?"
                )
                SetPeerStatus("Interface\\ChatFrame\\UI-ChatIcon-BattleNet", 1, 1, 1, shortLbl, L["Battle.net Redirect"], desc)
            elseif isAltRedirectActive then
                local altLbl = destInfo.activeChar or destInfo.label or "?"
                local desc = string.format(
                    L["Character offline. Messages sent here are automatically redirected to %s tagged [To %s]."],
                    altLbl,
                    destInfo.targetDisplay or active.title or "?"
                )
                SetPeerStatus("Interface\\Icons\\INV_Letter_15", 0.55, 0.82, 1.0, "|cff58a6ff-> " .. altLbl .. "|r", L["Alt Redirect"], desc, { 0.08, 0.92, 0.08, 0.92 })
            elseif pState.state == "registered" then
                local verTag = pState.version and ("v" .. pState.version) or "OK"
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\icon", 1, 1, 1,
                    "|cff58a6ffSC " .. verTag .. "|r",
                    "SocialCentral " .. verTag .. " · " .. L["Registered"],
                    L["In-addon direct chat ready"]
                )
            elseif pState.verified then
                local verTag = pState.version and ("v" .. pState.version) or "OK"
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\icon", 1, 1, 1,
                    "|cff3fb950SC " .. verTag .. "|r",
                    "SocialCentral " .. verTag,
                    L["Both players verified — in-addon direct chat active"]
                )
            elseif pState.state == "checking" then
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\dot", 1.0, 0.82, 0.30,
                    "|cffffd24d...|r",
                    L["Checking SocialCentral..."],
                    L["Waiting for addon handshake response."]
                )
            elseif pState.state == "disabled" then
                SetPeerStatus(
                    "Interface\\AddOns\\SocialCentral\\Media\\dot", 1.0, 0.60, 0.24,
                    "|cffff9b3d/w|r",
                    L["In-addon direct chat disabled in Settings"],
                    L["Messages will be sent via standard WoW whisper."]
                )
            elseif pState.state == "offline" then
                if pState.knownAddon then
                    local verStr = pState.version and ("v" .. pState.version .. " · ") or ""
                    SetPeerStatus(
                        "Interface\\AddOns\\SocialCentral\\Media\\dot", 0.54, 0.71, 0.97,
                        "|cff8ab4f8" .. L["Offline"] .. "|r",
                        "SocialCentral " .. verStr .. L["Offline"],
                        L["Registered user — in-addon chat resumes automatically when online"]
                    )
                else
                    SetPeerStatus(
                        "Interface\\AddOns\\SocialCentral\\Media\\dot", 0.62, 0.65, 0.71,
                        "|cff9da7b5" .. L["Offline"] .. "|r",
                        L["Offline or out of addon range"],
                        L["Player is currently offline or unreachable."]
                    )
                end
            elseif pState.state == "channel" then
                SetPeerStatus(
                    "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", 0.35, 0.65, 1.0,
                    "|cff58a6ff" .. (pState.slash or "") .. "|r",
                    L["Official WoW Channel"],
                    (pState.slash or "")
                )
            else
                local pres = (ns.Chat and ns.Chat.GetThreadPresenceStatus) and ns.Chat:GetThreadPresenceStatus(activeKey) or nil
                local statusTxt = (pres and pres.label) and ((pres.hex or "|cff9da7b5") .. pres.label .. "|r") or nil
                local chkSuffix = (pres and pres.checkedAt and pres.checkedAt > 0 and Compat and Compat.FormatRelativeTime)
                    and ("\n" .. string.format(L["Last checked: %s"], Compat.FormatRelativeTime(pres.checkedAt, L)))
                    or ""
                local srcLine = (pres and pres.sourceLabel and pres.sourceLabel ~= "")
                    and (string.format(L["Status: %s"], pres.label or L["Unknown"]) .. " (" .. pres.sourceLabel .. ")" .. chkSuffix)
                    or (L["SocialCentral not detected on peer"] .. chkSuffix)
                if active.kind == "BN_WHISPER" then
                    SetPeerStatus(
                        (pres and pres.dotTex) or "Interface\\ChatFrame\\UI-ChatIcon-BattleNet", 1, 1, 1,
                        statusTxt and (statusTxt .. " · |cff58a6ffB.net|r") or "|cff58a6ffB.net|r",
                        "Battle.net",
                        srcLine
                    )
                else
                    SetPeerStatus(
                        (pres and pres.dotTex) or "Interface\\Icons\\INV_Letter_15", 1, 1, 1,
                        statusTxt or "|cff9da7b5/w|r",
                        L["WoW Whisper (/w)"] .. ((pres and pres.label) and (" · " .. pres.label) or ""),
                        srcLine
                    )
                end
            end

            if qFold == "" and #(active.messages or {}) == 0 and ns.Chat and ns.Chat.UnpinMessage then
                local curPinsEmpty = ns.Chat.GetPinnedMessages and ns.Chat:GetPinnedMessages(activeKey)
                if type(curPinsEmpty) == "table" and #curPinsEmpty > 0 then
                    ns.Chat:UnpinMessage(activeKey, nil)
                end
            end
            do
                local pinsList = (ns.Chat and ns.Chat.GetPinnedMessages) and ns.Chat:GetPinnedMessages(activeKey) or nil
                local pinTotal = (type(pinsList) == "table") and #pinsList or 0
                local hasPinnedBanner = (pinTotal > 0)
                if hasPinnedBanner then
                    local pinIdx = math.max(1, math.min(pinTotal, tonumber(panel._pinCycleIdx and panel._pinCycleIdx[activeKey]) or pinTotal))
                    if panel._pinCycleIdx and panel._pinCycleIdx[activeKey] then
                        panel._pinCycleIdx[activeKey] = pinIdx
                    end
                    local curPin = pinsList[pinIdx]
                    local pinTxt = (curPin and curPin.preview) or ""
                    local pinSig = tostring(pinIdx) .. "/" .. tostring(pinTotal) .. ":" .. tostring(pinTxt) .. ":" .. tostring(p.key or "")
                    if cw.pinnedBanner._scPinSig ~= pinSig then
                        cw.pinnedBanner._scPinSig = pinSig
                        local hdrTag = (pinTotal > 1)
                            and ("|cffffd24d[" .. L["Pinned"] .. " " .. tostring(pinIdx) .. "/" .. tostring(pinTotal) .. "]|r ")
                            or ("|cffffd24d[" .. L["Pinned"] .. "]|r ")
                        cw.pinnedBannerText:SetText(hdrTag .. pinTxt)
                        cw.pinnedBannerText:ClearAllPoints()
                        cw.pinnedBannerText:SetPoint("LEFT", cw.pinnedBanner, "LEFT", 6, 0)
                        cw.pinnedBannerText:SetPoint("RIGHT", cw.pinnedBanner, "RIGHT", (pinTotal > 1) and -62 or -24, 0)
                        Theme:ApplyBackdrop(cw.pinnedBanner, "inset", p)
                    end
                    cw.btnPinPrev:SetShown(pinTotal > 1)
                    cw.btnPinNext:SetShown(pinTotal > 1)
                    cw.pinnedBanner:Show()
                else
                    cw.pinnedBanner._scPinSig = nil
                    cw.btnPinPrev:Hide()
                    cw.btnPinNext:Hide()
                    cw.pinnedBanner:Hide()
                end
                panel._hasHubPinnedBanner = hasPinnedBanner
            end
            if panel._syncComposerBannerUI then
                panel._syncComposerBannerUI()
            end
            panel._hasHubNotesBar = isNotes
            if isNotes then
                if not panel._notesFilterBar then
                    local nb = CreateFrame("Frame", nil, rightCard)
                    nb:SetHeight(20)
                    nb:SetPoint("TOPLEFT", rightHdr, "BOTTOMLEFT", 0, -4)
                    nb:SetPoint("TOPRIGHT", rightHdr, "BOTTOMRIGHT", 0, -4)
                    panel._notesFilterBar = nb
                    panel._notesFilterBtns = {}
                    local prevNb = nil
                    for _, nDef in ipairs({
                        { id = "all", label = L["All"] },
                        { id = "reminders", label = L["Reminders"] },
                        { id = "checklists", label = L["Checklists"] },
                        { id = "starred", label = L["Starred"] },
                        { id = "links", label = L["Links"] },
                    }) do
                        local fb = Theme:CreateButton(nb, 52, 18, nDef.label, "default")
                        Theme:AutoFitButton(fb, 34, 10, 88)
                        fb._noteFilterId = nDef.id
                        if not prevNb then
                            fb:SetPoint("LEFT", nb, "LEFT", 0, 0)
                        else
                            fb:SetPoint("LEFT", prevNb, "RIGHT", 3, 0)
                        end
                        fb:SetScript("OnClick", function()
                            panel._notesFilter = nDef.id
                            panel._renderedMsgActiveKey = nil
                            panel:Refresh(false)
                        end)
                        panel._notesFilterBtns[#panel._notesFilterBtns + 1] = fb
                        prevNb = fb
                    end
                    nb:SetClipsChildren(true)
                    local tagChip = Theme:CreateButton(nb, 64, 18, "#tag x", "primary")
                    tagChip:SetPoint("RIGHT", nb, "RIGHT", 0, 0)
                    tagChip:SetScript("OnClick", function()
                        panel._notesTagFilter = nil
                        panel._renderedMsgActiveKey = nil
                        panel:Refresh(false)
                    end)
                    tagChip:Hide()
                    panel._notesTagChip = tagChip
                end
                local curNf = panel._notesFilter or "all"
                for _, fb in ipairs(panel._notesFilterBtns) do
                    local isActF = (fb._noteFilterId == curNf)
                    local v = isActF and "primary" or "default"
                    Theme:StyleButton(fb, v)
                    Theme:SetButtonActive(fb, isActF, v)
                end
                if panel._notesTagChip then
                    if panel._notesTagFilter and panel._notesTagFilter ~= "" then
                        Theme:StyleButton(panel._notesTagChip, "primary")
                        Theme:SetButtonText(panel._notesTagChip, "#" .. tostring(panel._notesTagFilter) .. " x")
                        Theme:AutoFitButton(panel._notesTagChip, 44, 10, 96)
                        panel._notesTagChip:Show()
                    else
                        panel._notesTagChip:Hide()
                    end
                end
                panel._notesFilterBar:Show()
            elseif panel._notesFilterBar then
                panel._notesFilterBar:Hide()
            end
            if panel._syncDueScheduleBannerUI then
                panel._syncDueScheduleBannerUI()
            end
            panel._hasHubActiveThread = true
            panel._hubLineCount = lineCount
            panel._hubSearchActive = (qFold ~= "")
            panel._hubIsGroupThread = (active.kind == "PARTY" or active.kind == "RAID" or active.kind == "INSTANCE_CHAT")

            -- Unified composer bar (direct in-addon packets when verified, instant WoW /w or channel reply otherwise)
            local isAlliance = (activeKey == "ch:alliance")
            -- officialBar removed
            cw.composer:Show()
            cw.btnQuickReply:SetEnabled(true)
            local inCombatHubFocus = ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) == true
            panel._hadPendingHubFocus = (ns.Chat and ns.Chat.focusInputPending == true) or nil
            if ns.Chat and ns.Chat.focusInputPending then
                ns.Chat.focusInputPending = nil
                if (not inCombatHubFocus) and cw.replyInput and cw.replyInput.IsVisible and cw.replyInput:IsVisible() and cw.replyInput.SetFocus then
                    cw.replyInput:SetFocus()
                end
            end
            local desiredPh = nil
            cw.replyInput:SetEnabled(not isReadOnly)
            if isMentions then
                cw.btnSend:SetEnabled(false)
                cw.btnQuickReply:SetEnabled(false)
                desiredPh = L["Click a sender name above to reply, or click 'Keywords' to configure."]
            elseif isWorld then
                cw.btnSend:SetEnabled(false)
                cw.btnQuickReply:SetEnabled(false)
                desiredPh = L["World Logs appear here automatically (read-only) — click a category pill above to filter or General to chat."]
            elseif isLoot then
                cw.btnSend:SetEnabled(false)
                cw.btnQuickReply:SetEnabled(false)
                desiredPh = L["All loot, rolls, guild loot, and gold appear here (read-only) — click the filter pill above or choose Group/General to chat."]
            elseif isSc then
                cw.btnSend:SetEnabled(false)
                cw.btnQuickReply:SetEnabled(false)
                desiredPh = L["SocialCentral alerts & command output appear here (read-only) — click General or any conversation tab to chat."]
            elseif isAddons then
                cw.btnSend:SetEnabled(false)
                cw.btnQuickReply:SetEnabled(false)
                desiredPh = L["Addon warnings & errors appear here (read-only) — click '+' or General to chat."]
            elseif (isNotes or isRoom or pState.verified or isAlliance) and not isBNetRedirectActive and not isAltRedirectActive then
                cw.btnSend:SetEnabled(true)
                cw.btnSend._isBNetSend = false
                cw.SyncSendButtonVisual()
                cw.btnSend._tipTitle = L["Send"]
                cw.btnSend._tipDesc = isNotes and L["Save personal note."]
                    or (isAlliance and L["Send to Alliance chat inside SocialCentral."]
                    or (isRoom and L["Send to Private Addon Room."]
                    or (L["Send direct in-addon message."] .. "\n" .. L["Right-click Send (or type /sil) to send quietly without sound or alert popup."])))
                desiredPh = isNotes
                    and L["Type a personal note to save permanently..."]
                    or (isAlliance and L["Type in-addon alliance message and press Enter..."]
                    or (isRoom and L["Type message to Private Room and press Enter..."]
                    or L["Type in-addon direct message and press Enter..."]))
            else
                cw.btnSend:SetEnabled(destInfo ~= nil)
                cw.btnSend._isBNetSend = (destInfo and destInfo.kind == "BN_WHISPER") or false
                cw.SyncSendButtonVisual()
                cw.btnSend._tipTitle = (destInfo and destInfo.buttonText) or L["Send"]
                if destInfo and destInfo.isBNetRedirect then
                    cw.btnSend._tipDesc = string.format(L["Redirects to Battle.net tagged [To %s]."], destInfo.targetDisplay or active.title or "?")
                elseif destInfo and destInfo.isAltRedirect then
                    cw.btnSend._tipDesc = string.format(L["Redirects to %s tagged [To %s]."], destInfo.activeChar or "?", destInfo.targetDisplay or active.title or "?")
                else
                    cw.btnSend._tipDesc = L["Press Enter or click to send."]
                end
                local phTarget = (active and (shownHdrTitle or active.title))
                if activeKey == "ch:general" then
                    local gTPh = (ns.Chat and ns.Chat.GetGeneralTargetInfo) and ns.Chat:GetGeneralTargetInfo() or nil
                    if gTPh and gTPh.isYell then
                        phTarget = L["Yell"] .. " (/y)"
                    elseif gTPh and gTPh.channelId then
                        phTarget = "/" .. tostring(gTPh.channelId) .. " " .. tostring(gTPh.title or gTPh.name or L["Channel"])
                    else
                        phTarget = L["Say"] .. " (/s)"
                    end
                end
                if destInfo and phTarget and phTarget ~= "" then
                    desiredPh = string.format(L["Message %s..."], phTarget)
                else
                    desiredPh = (destInfo and destInfo.buttonText) or L["Select a conversation to reply..."]
                end
            end
            if desiredPh and cw.replyInput.SetPlaceholder and cw.replyInput._scLastPhText ~= desiredPh then
                cw.replyInput._scLastPhText = desiredPh
                cw.replyInput:SetPlaceholder(desiredPh)
            end
            if not panel._replyInputAnchored then
                panel._replyInputAnchored = true
                cw.replyInput:ClearAllPoints()
                cw.replyInput:SetPoint("LEFT", 0, 0)
                cw.replyInput:SetPoint("RIGHT", cw.btnQuickReply, "LEFT", -6, 0)
            end
            if ns.Chat and ns.Chat.pendingDraftText and ((not ns.Chat.pendingDraftThreadKey) or ns.Chat.pendingDraftThreadKey == activeKey) then
                local draft = ns.Chat.pendingDraftText
                ns.Chat.pendingDraftText = nil
                ns.Chat.pendingDraftThreadKey = nil
                panel._suppressHubDraftSave = true
                cw.replyInput:SetText(draft)
                panel._suppressHubDraftSave = false
                if activeKey and ns.Chat.SetQuickReplyDraft then
                    ns.Chat:SetQuickReplyDraft(activeKey, draft)
                end
                if cw.replyInput.SetCursorPosition then
                    cw.replyInput:SetCursorPosition(#draft)
                end
                if panel._hadPendingHubFocus and (not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")))) and cw.replyInput.SetFocus then
                    cw.replyInput:SetFocus()
                end
                panel._hadPendingHubFocus = nil
            else
                panel._hadPendingHubFocus = nil
            end

            if needMsgRebuild then
                if qFold == "" and ns.Chat and ns.Chat.BeginTrackedMessageRender then
                    panel._msgTrackState = ns.Chat:BeginTrackedMessageRender(panel._msgTrackState, cw.msgFrame, canIncrementalAppend)
                else
                    panel._msgTrackState = nil
                end
                local function AddHubDivider(txt, divOpts)
                    if cw.msgFrame._isStreamViewport and cw.msgFrame.AddStreamDivider then
                        return cw.msgFrame:AddStreamDivider(txt, divOpts)
                    end
                    if panel._msgTrackState and ns.Chat and ns.Chat.AddTrackedMessage then
                        return ns.Chat:AddTrackedMessage(cw.msgFrame, panel._msgTrackState, txt, divOpts and divOpts.r, divOpts and divOpts.g, divOpts and divOpts.b)
                    end
                    cw.msgFrame:AddMessage(txt, divOpts and divOpts.r, divOpts and divOpts.g, divOpts and divOpts.b)
                    return (cw.msgFrame.GetNumMessages and cw.msgFrame:GetNumMessages()) or 0
                end
                local function AddHubNotice(txt, noticeOpts)
                    if cw.msgFrame._isStreamViewport and cw.msgFrame.AddNoticeStrip then
                        return cw.msgFrame:AddNoticeStrip(txt, noticeOpts)
                    end
                    return AddHubDivider(txt, noticeOpts)
                end
                if #lines == 0 then
                    local hubZeroTxt = isWorld and L["No world log events captured yet — loot, crafting, XP, skill-ups, and world notices appear here automatically."]
                        or (isLoot and L["No loot events captured yet — drops, rolls, guild loot, and gold/currency appear here automatically."])
                        or (isSc and L["No SocialCentral messages captured yet — addon alerts and command output appear here automatically."])
                        or (isAddons and L["No addon messages or errors captured yet this session."])
                        or L["No messages yet."]
                    AddHubDivider(hubZeroTxt, { r = p.textMuted[1], g = p.textMuted[2], b = p.textMuted[3] })
                else
                    local todayKey = date("%Y-%m-%d")
                    local yesterdayKey = date("%Y-%m-%d", time() - 86400)
                    local lastDayKey = canIncrementalAppend and panel._renderedLastDayKey or nil
                    local lastDateLabel = canIncrementalAppend and panel._renderedLastDateLabel or nil
                    local lastPairKey = canIncrementalAppend and panel._renderedLastPairKey or nil
                    local lastGroupKey = canIncrementalAppend and panel._renderedLastGroupKey or nil
                    local lastMsgTs = canIncrementalAppend and panel._renderedLastMsgTs or nil
                    local lastSenderKey = canIncrementalAppend and panel._renderedLastSenderKey or nil
                    local lastSenderTs = canIncrementalAppend and panel._renderedLastSenderTs or nil
                    local lastTurnStartTs = canIncrementalAppend and panel._renderedLastTurnStartTs or nil
                    local lastSenderTextX = canIncrementalAppend and panel._renderedLastSenderTextX or nil
                    local grpRenderMap = ((active.kind == "PARTY" or active.kind == "RAID" or active.kind == "INSTANCE_CHAT") and ns.Chat and ns.Chat.GetThreadGroupRenderMap)
                        and ns.Chat:GetThreadGroupRenderMap(active)
                        or nil
                    local unreadTargetEntry = active.lastReadBannerEntry or active.firstUnreadEntry
                    local unreadTargetTs = active.lastReadBannerTs or active.firstUnreadTs
                    local unreadBannerShown = canIncrementalAppend and (panel._renderedUnreadBannerShown == true) or false
                    local maxRenderLines = (qFold ~= "") and 400 or 200
                    if cw.msgFrame.SetMaxLines then
                        cw.msgFrame:SetMaxLines(maxRenderLines)
                    end
                    local startMsgIdx = canIncrementalAppend and incStartMsgIdx or ((qFold ~= "") and 1 or math.max(1, #lines - 399))
                    local visIdx = nil
                    local iterCount = math.max(0, #lines - startMsgIdx + 1)
                    if (isGeneralAct or isWorldAct or isLootAct or isCharScopedAct) and (not canIncrementalAppend) and ns.Chat and ns.Chat.CollectThreadVisibleIndices then
                        panel._genVisIdxScratch = panel._genVisIdxScratch or {}
                        visIdx = ns.Chat:CollectThreadVisibleIndices(activeKey, lines, maxRenderLines, panel._genVisIdxScratch)
                        iterCount = #visIdx
                    end
                    local hubEmptyNotice = nil
                    if (not canIncrementalAppend) and #lines > 0 and iterCount == 0
                        and (isGeneralAct or isWorldAct or isLootAct or isCharScopedAct)
                        and ns.Chat and ns.Chat.BuildEmptyThreadNoticeText
                    then
                        hubEmptyNotice = ns.Chat:BuildEmptyThreadNoticeText(
                            activeKey, #lines, iterCount, isGeneralAct, isWorldAct, isLootAct, isCharScopedAct
                        )
                    end
                    if hubEmptyNotice then
                        panel._showingEmptyGeneralHint = true
                        AddHubNotice(hubEmptyNotice, { isNotice = true })
                    else
                        panel._showingEmptyGeneralHint = nil
                        local latestOutgoingAddonIdx = 0
                        for li = #lines, 1, -1 do
                            local lm = lines[li]
                            if type(lm) == "table" and not lm.incoming and lm.viaAddon and not isRoom then
                                latestOutgoingAddonIdx = li
                                break
                            end
                        end
                        panel._notesShownCount = 0
                        for msgStep = 1, iterCount do
                            local msgIdx = visIdx and visIdx[msgStep] or (startMsgIdx + msgStep - 1)
                            local entry = lines[msgIdx]
                            local noteMatchOk = true
                            if isNotes and entry then
                                local nf = panel._notesFilter or "all"
                                if nf == "reminders" then
                                    noteMatchOk = (entry.isStatusNotice == true and entry.statusKind == "REMINDER")
                                elseif nf == "checklists" then
                                    noteMatchOk = (type(entry.checklist) == "table")
                                elseif nf == "starred" then
                                    noteMatchOk = (ns.Chat and ns.Chat.IsMessageStarred and ns.Chat:IsMessageStarred("notes:self", entry)) == true
                                elseif nf == "links" then
                                    local rTxt = tostring(entry.text or "")
                                    noteMatchOk = (rTxt:find("|H", 1, true) ~= nil) or (rTxt:find("http", 1, true) ~= nil) or (rTxt:find("discord.gg", 1, true) ~= nil)
                                end
                                if noteMatchOk and panel._notesTagFilter and panel._notesTagFilter ~= "" then
                                    local hayTag = (" " .. tostring(entry.text or "") .. " "):lower()
                                    noteMatchOk = hayTag:find("#" .. panel._notesTagFilter, 1, true) ~= nil
                                end
                            end
                            local entryVisOk = (not ns.Chat or not ns.Chat.IsThreadEntryVisible or ns.Chat:IsThreadEntryVisible(activeKey, entry))
                            if entry and noteMatchOk and entryVisOk then
                        if isNotes then
                            panel._notesShownCount = (panel._notesShownCount or 0) + 1
                        end
                        local eTs = tonumber(entry.ts) or 0
                        local showedBreakLine = false
                        local gInfo = (not entry.isStatusNotice and grpRenderMap and entry.groupRosterId and grpRenderMap[entry.groupRosterId]) or nil
                        local mGrpSess = gInfo and gInfo.sessKey or nil
                        if eTs > 0 then
                            local dKey = date("%Y-%m-%d", eTs)
                            if dKey ~= lastDayKey then
                                lastDayKey = dKey
                                lastPairKey = nil
                                local dLabel = (dKey == todayKey and L["Today"])
                                    or (dKey == yesterdayKey and L["Yesterday"])
                                    or date("%d/%m/%Y", eTs)
                                lastDateLabel = dLabel
                                local dLine = AddHubDivider("|cff8f9eb3— " .. dLabel .. "|r", { isGroup = false })
                                showedBreakLine = true
                                if panel._msgTrackState and (not mGrpSess) and ns.Chat.RecordTrackedSection then
                                    ns.Chat:RecordTrackedSection(panel._msgTrackState, {
                                        kind = "DATE",
                                        stepId = msgIdx,
                                        bannerLineIdx = dLine,
                                        firstMsgLineIdx = dLine + 1,
                                        label = "|cff9db0c9" .. dLabel .. "|r",
                                        plainTitle = dLabel,
                                        rgb = { 0.50, 0.58, 0.68 },
                                    })
                                end
                            end
                        end
                        if mGrpSess and mGrpSess ~= lastGroupKey then
                            lastGroupKey = mGrpSess
                            local grpBanner = ns.Chat and ns.Chat.FormatGroupSessionBanner and ns.Chat:FormatGroupSessionBanner(active.key, msgIdx, gInfo, eTs)
                            if grpBanner then
                                local gLbl = ns.Chat.FormatGroupSessionLabel and ns.Chat:FormatGroupSessionLabel(gInfo, eTs)
                                local gLine = AddHubDivider(grpBanner, { isGroup = true, accentRgb = gLbl and gLbl.rgb or { 0.48, 0.68, 1.0 } })
                                showedBreakLine = true
                                if panel._msgTrackState and ns.Chat.RecordTrackedSection then
                                    ns.Chat:RecordTrackedSection(panel._msgTrackState, {
                                        kind = "GROUP",
                                        stepId = msgIdx,
                                        bannerLineIdx = gLine,
                                        firstMsgLineIdx = gLine + 1,
                                        threadKey = active.key,
                                        msgIdx = msgIdx,
                                        sessKey = mGrpSess,
                                        label = gLbl and gLbl.colored or grpBanner,
                                        plainTitle = gLbl and gLbl.label or grpBanner,
                                        rgb = gLbl and gLbl.rgb or { 0.48, 0.68, 1.0 },
                                    })
                                end
                            end
                        elseif mGrpSess and mGrpSess == lastGroupKey and panel._msgTrackState and ns.Chat.RefreshTrackedGroupSectionLabel then
                            ns.Chat:RefreshTrackedGroupSectionLabel(panel._msgTrackState, mGrpSess, gInfo, eTs)
                        elseif (not mGrpSess) and lastGroupKey ~= nil and not entry.isStatusNotice then
                            lastGroupKey = nil
                        end
                        if eTs > 0 then
                            lastMsgTs = eTs
                        end
                        if not unreadBannerShown and entry.incoming and ((unreadTargetEntry and entry == unreadTargetEntry) or (not unreadTargetEntry and unreadTargetTs and entry.ts and entry.ts >= unreadTargetTs)) then
                            unreadBannerShown = true
                            showedBreakLine = true
                            AddHubDivider("|cffffd24d» |r|cffffe89a" .. L["New Messages"] .. "|r", { isUnread = true, accentRgb = { 1.0, 0.78, 0.24 } })
                        end
                        local myDispName = nil
                        if not entry.incoming then
                            myDispName = (ns.Chat and ns.Chat.ResolveOutgoingSenderDisplay)
                                and ns.Chat:ResolveOutgoingSenderDisplay(entry.sender)
                                or ((entry.sender and entry.sender ~= "" and entry.sender ~= L["You"] and entry.sender ~= "You") and entry.sender or L["You"])
                            if Compat.IsStreamerMode and Compat.IsStreamerMode()
                                and tostring(myDispName):find("#", 1, true)
                                and Compat.MaskStreamerBNetName
                            then
                                myDispName = Compat.MaskStreamerBNetName(myDispName)
                            end
                        end
                        local curSenderKey = nil
                        if (qFold == "") and (not isNotes) and (not isMentions)
                            and (not entry.isStatusNotice) and (not entry.isSystem) and (not entry.noSenderColon) and (not entry.guildEventKind)
                        then
                            if isGeneralAct then
                                local gWho = (not entry.incoming and myDispName) or entry.senderCharName or entry.sender
                                if gWho and gWho ~= "" and gWho ~= L["System"] then
                                    curSenderKey = "gen:" .. tostring(gWho) .. "|" .. tostring(entry.generalTag or "")
                                end
                            elseif entry.incoming then
                                curSenderKey = "in:" .. tostring(entry.senderCharName or entry.sender or "?")
                            else
                                curSenderKey = "me:" .. tostring(myDispName or entry.sender or "") .. "|" .. tostring(entry.targetChar or "")
                            end
                        end
                        local altCharBadgeHub = (isCharScopedAct and ns.Chat and ns.Chat.FormatOtherCharHistoryBadge)
                            and ns.Chat:FormatOtherCharHistoryBadge(active.key, entry)
                            or ""
                        if curSenderKey and altCharBadgeHub ~= "" then
                            curSenderKey = curSenderKey .. "|alt:" .. altCharBadgeHub
                        end
                        local isSameAuthorGroup = (ns.Chat and ns.Chat.ShouldGroupWithPreviousTurn)
                            and ns.Chat:ShouldGroupWithPreviousTurn(curSenderKey, lastSenderKey, lastSenderTs, lastTurnStartTs, eTs, showedBreakLine)
                            or false
                        local ts
                        if ns.Chat and ns.Chat.BuildMessageTimestampPrefix then
                            ts = ns.Chat:BuildMessageTimestampPrefix(entry.ts, msgIdx, active.key, entry.isStatusNotice, false, nil)
                        else
                            local tsRaw = entry.ts and entry.ts > 0 and date("[%H:%M]", entry.ts) or nil
                            ts = tsRaw and (entry.isStatusNotice and ("|cff8b949e" .. tsRaw .. "|r ") or ("|Haddon:SCentral:msgact:" .. tostring(msgIdx) .. ":" .. tostring(active.key) .. "|h|cff8b949e" .. tsRaw .. "|r|h ")) or ""
                        end
                        local tsRawHdr = (entry.ts and entry.ts > 0) and date("%H:%M", entry.ts) or nil
                        local tsBadge = tsRawHdr
                            and (entry.isStatusNotice and ("|cff8b949e" .. tsRawHdr .. "|r") or ("|Haddon:SCentral:msgact:" .. tostring(msgIdx) .. ":" .. tostring(active.key) .. "|h|cff8b949e" .. tsRawHdr .. "|r|h"))
                            or ""
                        local bodyTxt = (isMentions and entry.rawText) or entry.text or ""
                        if (not ns.db or not ns.db.settings or ns.db.settings.chatClickableUrls ~= false) and ns.Chat and ns.Chat.LinkifyUrls then
                            bodyTxt = ns.Chat:LinkifyUrls(bodyTxt)
                        end
                        if ns.Chat and ns.Chat.FormatRaidTargetTokens then
                            bodyTxt = ns.Chat:FormatRaidTargetTokens(bodyTxt)
                        end
                        local hasMentionMatch = isMentions or (entry.mentionTerm ~= nil)
                        if entry.incoming and not entry.isStatusNotice and not isNotes and ns.Chat and ns.Chat.HighlightMentionsInline then
                            local mKind
                            if isMentions then
                                mKind = nil
                            else
                                mKind = active.kind
                            end
                            local hlTxt = ns.Chat:HighlightMentionsInline(bodyTxt, mKind, entry.mentionTerm)
                            if hlTxt ~= bodyTxt then
                                hasMentionMatch = true
                                bodyTxt = hlTxt
                            end
                        end
                        if panel._enhanceHubRenderedBody then
                            bodyTxt = panel._enhanceHubRenderedBody(active, entry, msgIdx, active.key, bodyTxt, p)
                        end
                        local searchHitTag = ""
                        if qFold ~= "" and ns.Chat then
                            local hayFold = ns.Chat.GetMessageSearchHaystack and ns.Chat:GetMessageSearchHaystack(entry)
                                or (ns.Chat.FoldSearchText and ns.Chat:FoldSearchText((entry.sender or "") .. " " .. (entry.rawText or entry.text or "")))
                            if hayFold and hayFold:find(qFold, 1, true) then
                                searchHitTag = "|cffffd24d[»]|r "
                            end
                        end
                        if entry.guildEventKind and ns.Chat and ns.Chat.FormatGuildEventDisplayLine then
                            local guildLine = ns.Chat:FormatGuildEventDisplayLine(entry, msgIdx, active.key, ts .. searchHitTag .. altCharBadgeHub)
                            if guildLine then
                                AddHubNotice(guildLine, { isNotice = true, accentRgb = { 0.30, 0.86, 0.45 } })
                            end
                        elseif entry.isOtherAddon or entry.isStatusNotice or entry.isSystem then
                            local genTagPartHub = altCharBadgeHub .. ((entry.generalTag and entry.generalTag ~= "") and (entry.generalTag .. " ") or "")
                            local hubNoticeLine, hubNoticeAccent = (ns.Chat and ns.Chat.FormatOfficialNoticeDisplay)
                                and ns.Chat:FormatOfficialNoticeDisplay(entry, ts, searchHitTag, genTagPartHub, bodyTxt)
                                or nil
                            if hubNoticeLine then
                                AddHubNotice(hubNoticeLine, {
                                    isNotice = true,
                                    accentRgb = hubNoticeAccent,
                                    isOtherAddon = (entry.isOtherAddon == true),
                                    sourceAddon = entry.sourceAddon,
                                })
                            elseif entry.isOtherAddon or (entry.isStatusNotice and entry.noSenderColon) then
                                AddHubNotice(ts .. searchHitTag .. genTagPartHub .. bodyTxt, {
                                    isNotice = true,
                                    accentRgb = entry.isOtherAddon and { 0.95, 0.72, 0.24 } or { 0.95, 0.60, 0.24 },
                                    isOtherAddon = (entry.isOtherAddon == true),
                                    sourceAddon = entry.sourceAddon,
                                })
                            else
                                local delNoteNotice = (isNotes and entry.noteId) and ("|Haddon:SCentral:delnote:" .. tostring(entry.noteId) .. "|h|cffff6b6b[x]|r|h ") or ""
                                local sCol = (entry.statusKind == "DND") and "|cfff54747" or ((entry.statusKind == "REMINDER") and "|cffffd24d" or "|cffff9b3d")
                                local wrappedStatus = (ns.Chat and ns.Chat.WrapColorPreservingResets)
                                    and ns.Chat:WrapColorPreservingResets(bodyTxt, "|cffb8c2d0")
                                    or ("|cffb8c2d0" .. bodyTxt .. "|r")
                                AddHubNotice(ts .. searchHitTag .. delNoteNotice .. sCol .. "[" .. (entry.sender or L["Status"]) .. "]|r " .. wrappedStatus, { isNotice = true, accentRgb = (entry.statusKind == "REMINDER") and { 1.0, 0.78, 0.24 } or { 0.95, 0.60, 0.24 } })
                            end
                        elseif isNotes then
                            local delLink = entry.noteId and ("|Haddon:SCentral:delnote:" .. tostring(entry.noteId) .. "|h|cffff6b6b[x]|r|h ") or ""
                            local noteSender = tostring(myDispName or entry.sender or "")
                            if cw.msgFrame._isStreamViewport and cw.msgFrame.PushChatMessage then
                                local noteHdr = "|cffffdf85" .. noteSender .. "|r" .. ((tsBadge ~= "") and (" |cff6e7681·|r " .. tsBadge) or "")
                                local noteInline = ts .. searchHitTag .. delLink .. "|cffffd24d" .. noteSender .. "|r: " .. bodyTxt
                                cw.msgFrame:PushChatMessage({
                                    msgIdx = msgIdx,
                                    threadKey = active.key,
                                    ts = eTs,
                                    headerText = noteHdr,
                                    text = searchHitTag .. delLink .. bodyTxt,
                                    inlineText = noteInline,
                                    isSelf = true,
                                    hasMention = false,
                                    senderKey = nil,
                                    appendToLastTurn = false,
                                })
                            else
                                AddHubDivider(ts .. searchHitTag .. delLink .. "|cffffd24d" .. noteSender .. "|r: " .. bodyTxt, { r = 0.93, g = 0.95, b = 0.98 })
                            end
                        elseif isMentions then
                            local hex = entry.classFile and Compat.ClassHex(entry.classFile) or "|cff58a6ff"
                            local chTag = entry.mentionChannel and ("|cff8ab4f8[" .. entry.mentionChannel .. "]|r ") or ""
                            local kwTag = entry.mentionTerm and ("|cffffd24d[" .. entry.mentionTerm .. "]|r ") or ""
                            local sName = entry.sender or "?"
                            local senderLink = "|Haddon:SCentral:w:" .. sName .. "|h" .. hex .. "[" .. sName .. "]|r|h"
                            local mLine = ts .. searchHitTag .. altCharBadgeHub .. chTag .. kwTag .. senderLink .. ": " .. bodyTxt
                            if cw.msgFrame._isStreamViewport and cw.msgFrame.PushChatMessage then
                                local mHdr = altCharBadgeHub .. chTag .. kwTag .. senderLink .. ((tsBadge ~= "") and (" |cff6e7681·|r " .. tsBadge) or "")
                                cw.msgFrame:PushChatMessage({
                                    msgIdx = msgIdx,
                                    threadKey = active.key,
                                    ts = eTs,
                                    headerText = mHdr,
                                    text = searchHitTag .. bodyTxt,
                                    inlineText = mLine,
                                    isSelf = false,
                                    hasMention = true,
                                    senderKey = nil,
                                    appendToLastTurn = false,
                                })
                            else
                                AddHubDivider(mLine, { r = 0.93, g = 0.95, b = 0.98 })
                            end
                        elseif entry.isSystem or entry.noSenderColon then
                            AddHubNotice(ts .. searchHitTag .. altCharBadgeHub .. bodyTxt, { isNotice = true, accentRgb = { 0.54, 0.66, 0.82 } })
                        else
                            local addonTag = (entry.viaAddon and not isRoom) and ((Compat.AddonIconMarkup and (Compat.AddonIconMarkup(true, 12) .. " ")) or "|cff3fb950[SC]|r ") or ""
                            local mentionPrefix = ""
                            local tick = ""
                            if not entry.incoming and entry.viaAddon and not isRoom then
                                if entry.deliveryState == "off" or entry.deliveryState == "declined" then
                                    tick = " |cfff54747[" .. L["off"] .. "]|r"
                                elseif msgIdx == latestOutgoingAddonIdx then
                                    if entry.deliveryState == "read" then
                                        tick = " |cff5cc8ff[" .. L["read"] .. "]|r"
                                    elseif entry.deliveryState == "delivered" then
                                        tick = " |cff3fb950[" .. L["ok"] .. "]|r"
                                    else
                                        tick = " |cff9da7b5[" .. L["sent"] .. "]|r"
                                    end
                                end
                            end
                            local isDirectMsg = (not isRoom) and (not isNotes) and (not entry.isSystem)
                                and (active.kind == "WHISPER" or active.kind == "BN_WHISPER")
                                and (entry.sender ~= L["System"])
                            if isDirectMsg and entry.targetChar and entry.targetChar ~= "" then
                                local sLk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(entry.sender) or tostring(entry.sender):lower()
                                local tLk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(entry.targetChar) or tostring(entry.targetChar):lower()
                                local pairKey = (sLk < tLk) and (sLk .. "|" .. tLk) or (tLk .. "|" .. sLk)
                                if pairKey ~= lastPairKey then
                                    lastPairKey = pairKey
                                    local myChar = entry.incoming and entry.targetChar or entry.sender
                                    local myClass = entry.incoming and entry.targetClass or entry.classFile
                                    local myFac = entry.incoming and entry.targetFaction or entry.senderFaction
                                    local peerChar = entry.incoming and entry.sender or entry.targetChar
                                    local peerClass = entry.incoming and entry.classFile or entry.targetClass
                                    local peerFac = entry.incoming and entry.senderFaction or entry.targetFaction
                                    if (not myFac or myFac == "") and myChar then
                                        myFac = (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(myChar))
                                            or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(myChar))
                                    end
                                    if (not peerFac or peerFac == "") and peerChar then
                                        peerFac = (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(peerChar, nil, active.bnetAccountID))
                                            or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(peerChar, nil, active.bnetAccountID))
                                    end
                                    local myFacIco = (myFac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(myFac, 11)) or ""
                                    local peerFacIco = (peerFac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(peerFac, 11)) or ""
                                    local myHex = (myClass and Compat.ClassHex(myClass)) or "|cff58a6ff"
                                    local peerHex = (peerClass and Compat.ClassHex(peerClass)) or "|cffd2a8ff"
                                    local peerDisp = peerChar or ""
                                    if Compat.IsStreamerMode and Compat.IsStreamerMode()
                                        and (active.kind == "BN_WHISPER" or tostring(peerDisp):find("#", 1, true))
                                        and Compat.MaskStreamerBNetName
                                    then
                                        peerDisp = Compat.MaskStreamerBNetName(peerDisp)
                                    end
                                    AddHubDivider("|cff8f9eb3— |r" .. myFacIco .. myHex .. myChar .. "|r |cff8f9eb3&|r " .. peerFacIco .. peerHex .. peerDisp .. "|r", { isGroup = false })
                                    isSameAuthorGroup = false
                                end
                            end
                            local shortSender = (not entry.incoming and myDispName) or entry.sender or ""
                            if Compat.IsStreamerMode and Compat.IsStreamerMode()
                                and (active.kind == "BN_WHISPER" or tostring(shortSender):find("#", 1, true))
                                and Compat.MaskStreamerBNetName
                            then
                                shortSender = Compat.MaskStreamerBNetName(shortSender)
                            end
                            local isNpcEntry = (ns.Chat and ns.Chat.IsNpcOrNonPlayerEntry and ns.Chat:IsNpcOrNonPlayerEntry(entry)) == true
                            local outClsHub = nil
                            if not entry.incoming and not isNotes then
                                outClsHub = (entry.classFile and entry.classFile ~= "") and entry.classFile or nil
                                if not outClsHub and _G.UnitClass then
                                    local _, myClsHub = _G.UnitClass("player")
                                    outClsHub = myClsHub
                                end
                            end
                            local hex = (not entry.incoming and ((outClsHub and Compat.ClassHex and Compat.ClassHex(outClsHub)) or "|cffffdf85"))
                                or (isNpcEntry and "|cffffd24d")
                                or (entry.classFile and Compat.ClassHex(entry.classFile))
                                or "|cffd2a8ff"
                            local msgLvlTag = ""
                            local mLvl = nil
                            if entry.incoming and not entry.isStatusNotice and not isNpcEntry then
                                mLvl = (tonumber(entry.senderLevel) and tonumber(entry.senderLevel) > 0 and math.floor(tonumber(entry.senderLevel)))
                                    or (ns.Chat and ns.Chat.ResolvePlayerLevel and ns.Chat:ResolvePlayerLevel(nil, entry.senderCharName or entry.sender, entry.senderGuid, isDirectMsg and active.bnetAccountID or nil, true))
                                    or nil
                                if mLvl and mLvl > 0 then
                                    entry.senderLevel = mLvl
                                    if not (isDirectMsg and hdrLvl and hdrLvl > 0 and math.floor(hdrLvl) == mLvl) then
                                        msgLvlTag = " |cff9da7b5[" .. L["Lv."] .. tostring(mLvl) .. "]|r"
                                    end
                                end
                            end
                            local clickTarget = entry.senderCharName or entry.sender
                            local cleanWho = (clickTarget and clickTarget ~= "")
                                and tostring(clickTarget):gsub("^<[^>]+>%s*", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[|\r\n]", "")
                                or ""
                            local inlineWhoTag = (entry.incoming and not entry.isStatusNotice and not isNpcEntry and cleanWho ~= "" and ns.Chat and ns.Chat.GetInlineWhoTag)
                                and ns.Chat:GetInlineWhoTag(cleanWho, entry.senderGuid, mLvl, active.key, isDirectMsg)
                                or nil
                            if inlineWhoTag and inlineWhoTag ~= "" then
                                msgLvlTag = inlineWhoTag
                            end
                            local senderCore = hex .. shortSender .. "|r"
                            if entry.incoming and (not isNotes) and cleanWho ~= "" and clickTarget ~= L["System"] then
                                if isNpcEntry then
                                    senderCore = "|Haddon:SCentral:npc:" .. cleanWho .. "|h" .. senderCore .. "|h"
                                else
                                    senderCore = "|Haddon:SCentral:w:" .. cleanWho .. "|h" .. senderCore .. "|h"
                                end
                            end
                            local senderDisp = senderCore .. msgLvlTag
                            local genTagPart = altCharBadgeHub .. ((entry.generalTag and entry.generalTag ~= "") and (entry.generalTag .. " ") or "")
                            local turnBarCol = nil
                            if not entry.incoming then
                                turnBarCol = Theme and Theme.CHAT_SELF_BAR_COLOR or { 0.35, 0.65, 1.0 }
                            elseif entry.classFile and entry.classFile ~= "" and Theme and Theme.GetClassBarColor then
                                turnBarCol = Theme:GetClassBarColor(entry.classFile)
                            elseif entry.classFile and entry.classFile ~= "" and Compat.ClassColor then
                                local cr, cg, cb = Compat.ClassColor(entry.classFile)
                                turnBarCol = cr and { cr, cg, cb } or nil
                            end
                            if cw.msgFrame._isStreamViewport and cw.msgFrame.PushChatMessage then
                                local headerText = nil
                                if not isSameAuthorGroup then
                                    local sepTs = (tsBadge ~= "") and (" |cff6e7681·|r " .. tsBadge) or ""
                                    headerText = addonTag .. genTagPart .. senderDisp .. sepTs
                                end
                                local fullLineTxt = searchHitTag .. mentionPrefix .. bodyTxt .. tick
                                local inlineTxt = (Theme and Theme.BuildOfficialChatInlineLine)
                                    and Theme:BuildOfficialChatInlineLine({
                                        tsPart = ts,
                                        genTagPart = searchHitTag .. addonTag .. genTagPart,
                                        mentionBadges = mentionPrefix,
                                        senderLbl = senderCore,
                                        senderSuffix = msgLvlTag,
                                        bodyTxt = bodyTxt,
                                        tickPart = tick,
                                        threadKind = active.kind,
                                        generalTag = entry.generalTag,
                                        msgKind = entry.msgKind,
                                        isIncoming = entry.incoming,
                                        skipSenderBrackets = (isNotes == true),
                                    })
                                    or nil
                                local pSpec = panel._pushSpecScratch
                                if not pSpec then
                                    pSpec = {}
                                    panel._pushSpecScratch = pSpec
                                end
                                pSpec.msgIdx = msgIdx
                                pSpec.threadKey = active.key
                                pSpec.ts = eTs
                                pSpec.headerText = headerText
                                pSpec.text = fullLineTxt
                                pSpec.inlineText = inlineTxt
                                pSpec.barColor = turnBarCol
                                pSpec.isSelf = (not entry.incoming)
                                pSpec.hasMention = hasMentionMatch
                                pSpec.senderKey = curSenderKey
                                pSpec.appendToLastTurn = isSameAuthorGroup
                                cw.msgFrame:PushChatMessage(pSpec)
                            elseif isSameAuthorGroup then
                                local groupedPrefix = (ns.Chat and ns.Chat.BuildMessageTimestampPrefix)
                                    and ns.Chat:BuildMessageTimestampPrefix(entry.ts, msgIdx, active.key, false, true, lastSenderTs, cw.msgFrame, lastSenderTextX)
                                    or (ts .. "|cff586069·|r ")
                                AddHubDivider(groupedPrefix .. searchHitTag .. mentionPrefix .. bodyTxt .. tick, { r = 0.93, g = 0.95, b = 0.98 })
                            else
                                local headPrefix = ts .. searchHitTag .. mentionPrefix .. addonTag .. senderDisp .. ": "
                                AddHubDivider(headPrefix .. bodyTxt .. tick, { r = 0.93, g = 0.95, b = 0.98 })
                                lastSenderTextX = nil
                            end
                        end
                        if curSenderKey then
                            if not isSameAuthorGroup then
                                lastTurnStartTs = eTs
                            end
                            lastSenderKey = curSenderKey
                            if eTs > 0 then lastSenderTs = eTs end
                        else
                            lastSenderKey = nil
                            lastSenderTs = nil
                            lastTurnStartTs = nil
                            lastSenderTextX = nil
                        end
                            end
                        end
                        if isNotes and (panel._notesShownCount or 0) == 0 and #lines > 0 then
                            AddHubNotice("|cff9da7b5" .. L["No notes match this filter."] .. "|r", { isNotice = true })
                        end
                    end
                    panel._renderedLastDayKey = lastDayKey
                    panel._renderedLastDateLabel = lastDateLabel
                    panel._renderedLastPairKey = lastPairKey
                    panel._renderedLastGroupKey = lastGroupKey
                    panel._renderedLastMsgTs = lastMsgTs
                    panel._renderedUnreadBannerShown = unreadBannerShown
                    panel._renderedLastSenderKey = lastSenderKey
                    panel._renderedLastSenderTs = lastSenderTs
                    panel._renderedLastTurnStartTs = lastTurnStartTs
                    panel._renderedLastSenderTextX = lastSenderTextX
                end
                local addedPx = (canIncrementalAppend and cw.msgFrame._isStreamViewport and cw.msgFrame.GetTotalHeight)
                    and math.max(0, (cw.msgFrame:GetTotalHeight() or 0) - (panel._pendingRestorePrevTotalH or 0))
                    or 0
                if canIncrementalAppend and cw.msgFrame._isStreamViewport and cw.msgFrame.TrimOldestItems then
                    local trimmedHub = cw.msgFrame:TrimOldestItems(180)
                    if trimmedHub > 0 and panel._msgTrackState and ns.Chat and ns.Chat.ShiftTrackedSections then
                        ns.Chat:ShiftTrackedSections(panel._msgTrackState, trimmedHub)
                    end
                end
                if cw.msgFrame.FinalizeRender then
                    cw.msgFrame:FinalizeRender()
                end
                if isGeneralAct and ns.Chat and (ns.Chat._pendingOtherAddonPrompt or ns.Chat._pendingAntiSpamPrompt or ns.Chat._pendingErrorOriginPrompt)
                    and ns.QuickReply
                    and not panel._otherAddonPromptCheckQueued
                then
                    panel._otherAddonPromptCheckQueued = true
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0.15, function()
                            panel._otherAddonPromptCheckQueued = false
                            if ns.QuickReply then
                                if ns.QuickReply.MaybeShowOtherAddonChatIntervention then
                                    ns.QuickReply:MaybeShowOtherAddonChatIntervention()
                                end
                                if ns.QuickReply.MaybeShowAntiSpamPrompt then
                                    ns.QuickReply:MaybeShowAntiSpamPrompt()
                                end
                                if ns.QuickReply.MaybeShowErrorOriginPrompt then
                                    ns.QuickReply:MaybeShowErrorOriginPrompt()
                                end
                            end
                        end)
                    else
                        panel._otherAddonPromptCheckQueued = false
                        if ns.QuickReply.MaybeShowOtherAddonChatIntervention then
                            ns.QuickReply:MaybeShowOtherAddonChatIntervention()
                        end
                        if ns.QuickReply.MaybeShowAntiSpamPrompt then
                            ns.QuickReply:MaybeShowAntiSpamPrompt()
                        end
                        if ns.QuickReply.MaybeShowErrorOriginPrompt then
                            ns.QuickReply:MaybeShowErrorOriginPrompt()
                        end
                    end
                end
                local restoredHubScroll = (panel._pendingRestoreScrollOffset and panel._pendingRestoreScrollOffset > 0) == true
                if restoredHubScroll and cw.msgFrame.SetScrollOffset then
                    if cw.msgFrame._isStreamViewport and cw.msgFrame.GetTotalHeight then
                        cw.msgFrame:SetScrollOffset(panel._pendingRestoreScrollOffset + addedPx)
                    else
                        local newLinesTotal = (cw.msgFrame.GetNumMessages and cw.msgFrame:GetNumMessages()) or 0
                        local addedDisplayLines = (panel._pendingRestorePrevLines and panel._pendingRestorePrevLines > 0)
                            and math.max(0, newLinesTotal - panel._pendingRestorePrevLines) or 0
                        cw.msgFrame:SetScrollOffset(panel._pendingRestoreScrollOffset + addedDisplayLines)
                    end
                elseif cw.msgFrame.ScrollToBottom then
                    cw.msgFrame:ScrollToBottom()
                end
                panel._pendingRestoreScrollOffset = nil
                panel._pendingRestorePrevLines = nil
                panel._pendingRestorePrevTotalH = nil
                cw.SyncHubScrollBottomPill(not restoredHubScroll)
                cw.UpdateChatMsgScrollbar()
            end
            if panel._syncHubStickyHeader then
                panel._syncHubStickyHeader(p)
            end
        else
            panel._activeToneRgb = nil
            panel._hasHubActiveThread = false
            panel._hasHubNotesBar = false
            if panel._notesFilterBar then panel._notesFilterBar:Hide() end
            panel._hasHubPinnedBanner = false
            panel._hasHubReplyBanner = false
            if panel._replyBanner then panel._replyBanner:Hide() end
            panel._hubLineCount = 0
            panel._hubSearchActive = false
            panel._hubIsGroupThread = false
            panel._msgTrackState = nil
            if panel._syncHubStickyHeader then
                panel._syncHubStickyHeader(p)
            end
            cw.hdrIcoRim:Hide()
            cw.hdrIcoBg:Hide()
            cw.hdrIcon:Hide()
            panel._scRightHdrChromeSig = nil
            if cw.rightHdrWash then cw.rightHdrWash:Hide() end
            cw.msgScrollTrack:Hide()
            cw.hdrTitle._scHdrText = nil
            cw.hdrTitle:SetText(L["Select a conversation or create a Private Room"])
            cw.peerBar:Hide()
            cw.peerBar._scPeerStatusSig = nil
            cw.peerStatusText:SetText("")
            cw.peerStatusIcon:Hide()
            cw.peerStatusHover._tipTitle = nil
            cw.peerStatusHover._tipDesc = nil
            cw.pinnedBanner:Hide()
            if cw.btnPinPrev then cw.btnPinPrev:Hide() end
            if cw.btnPinNext then cw.btnPinNext:Hide() end
            cw.btnRoomInvite:Hide()
            cw.btnLeaveRoom:Hide()
            cw.btnTargetCard:Hide()
            cw.btnTargetWho:Hide()
            cw.btnPinLoc:Hide()
            cw.btnThreadActions:Hide()
            cw.btnClearNotes:Hide()
            if panel.btnMentionCfg then panel.btnMentionCfg:Hide() end
            if panel.btnGenFilter then panel.btnGenFilter:Hide() end
            if panel.btnWorldFilter then panel.btnWorldFilter:Hide() end
            if panel.btnCharHistory then panel.btnCharHistory:Hide() end
    cw.btnMuteThread:Hide()
            if panel._dueBar then
                panel._dueBar:Hide()
                panel._hasHubDueBanner = false
            end
            cw.hdrTitle:ClearAllPoints()
            if panel.btnToggleThreads and panel.btnToggleThreads:IsShown() then
                cw.hdrTitle:SetPoint("LEFT", panel.btnToggleThreads, "RIGHT", 6, 0)
            else
                cw.hdrTitle:SetPoint("LEFT", 2, 0)
            end
            cw.hdrTitle:SetPoint("RIGHT", cw.rightHdr, "RIGHT", -4, 0)
            cw.composer:Show()
            cw.replyInput:SetEnabled(false)
            if cw.replyInput.HasFocus and cw.replyInput:HasFocus() and cw.replyInput.ClearFocus then
                cw.replyInput:ClearFocus()
            end
            cw.btnSend:SetEnabled(false)
            cw.btnQuickReply:SetEnabled(false)
            if cw.replyInput.SetPlaceholder then
                local emptyPh = L["Select a conversation to reply..."]
                cw.replyInput._scLastPhText = emptyPh
                cw.replyInput:SetPlaceholder(emptyPh)
            end
            if needMsgRebuild then
                cw.msgFrame:AddMessage(L["Use 'New 1-on-1 Chat' (speech bubble icon) for 1-on-1 chat or '+ Room' (group icon) in the top bar for group rooms."], p.textMuted[1], p.textMuted[2], p.textMuted[3])
                if cw.msgFrame.FinalizeRender then
                    cw.msgFrame:FinalizeRender()
                end
                if isGeneralAct and ns.Chat and (ns.Chat._pendingOtherAddonPrompt or ns.Chat._pendingAntiSpamPrompt or ns.Chat._pendingErrorOriginPrompt)
                    and ns.QuickReply
                    and not panel._otherAddonPromptCheckQueued
                then
                    panel._otherAddonPromptCheckQueued = true
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0.15, function()
                            panel._otherAddonPromptCheckQueued = false
                            if ns.QuickReply then
                                if ns.QuickReply.MaybeShowOtherAddonChatIntervention then
                                    ns.QuickReply:MaybeShowOtherAddonChatIntervention()
                                end
                                if ns.QuickReply.MaybeShowAntiSpamPrompt then
                                    ns.QuickReply:MaybeShowAntiSpamPrompt()
                                end
                                if ns.QuickReply.MaybeShowErrorOriginPrompt then
                                    ns.QuickReply:MaybeShowErrorOriginPrompt()
                                end
                            end
                        end)
                    else
                        panel._otherAddonPromptCheckQueued = false
                        if ns.QuickReply.MaybeShowOtherAddonChatIntervention then
                            ns.QuickReply:MaybeShowOtherAddonChatIntervention()
                        end
                        if ns.QuickReply.MaybeShowAntiSpamPrompt then
                            ns.QuickReply:MaybeShowAntiSpamPrompt()
                        end
                        if ns.QuickReply.MaybeShowErrorOriginPrompt then
                            ns.QuickReply:MaybeShowErrorOriginPrompt()
                        end
                    end
                end
            end
        end
    end

    panel:HookScript("OnShow", function()
        if ns.Social then
            if ns.Social.EnsureUiPollTicker then
                ns.Social:EnsureUiPollTicker()
            end
            if ns.Social.RequestRosters and not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
                ns.Social:RequestRosters(false)
            end
        end
        if ns.Chat then
            local aKey = ns.Chat.activeThreadKey
            if aKey and ns.Chat.SyncChatThreadPresenceNow then
                ns.Chat:SyncChatThreadPresenceNow(aKey)
            elseif ns.Chat.SyncPresenceProbeTicker then
                ns.Chat:SyncPresenceProbeTicker()
            end
        end
    end)

    panel:HookScript("OnHide", function()
        if ns.Social and ns.Social.EnsureUiPollTicker then
            ns.Social:EnsureUiPollTicker()
        end
        if ns.Chat and ns.Chat.SyncPresenceProbeTicker then
            ns.Chat:SyncPresenceProbeTicker()
        end
        local k = ns.Chat and ns.Chat.activeThreadKey
        local act = k and ns.Chat.threads and ns.Chat.threads[k]
        if act then
            act.lastReadBannerTs = nil
            act.lastReadBannerEntry = nil
        end
        local cw = panel._cw
        local hugeViewport = cw and cw.msgFrame and cw.msgFrame._items and #cw.msgFrame._items > 450
        if hugeViewport and cw.msgFrame.Clear then
            cw.msgFrame:Clear()
        end
        if panel._renderedUnreadBannerShown or hugeViewport then
            panel._renderedMsgActiveKey = nil
            panel._msgTrackState = nil
            panel._renderedLastDayKey = nil
            panel._renderedLastDateLabel = nil
            panel._renderedLastPairKey = nil
            panel._renderedLastGroupKey = nil
            panel._renderedLastMsgTs = nil
            panel._renderedUnreadBannerShown = nil
            panel._renderedLastSenderKey = nil
            panel._renderedLastSenderTs = nil
            panel._renderedLastTurnStartTs = nil
            panel._renderedLastSenderTextX = nil
        end
    end)

    panel:RefreshTheme()
    for _, ev in ipairs({ "CHAT_SCHEDULED_UPDATED", "CHAT_STARRED_UPDATED", "CHAT_FOLDERS_UPDATED", "CHAT_THREAD_TYPING" }) do
        ns:On(ev, function()
            if panel.IsShown and panel:IsShown() and panel.Refresh then
                panel:Refresh(false)
            end
        end)
    end
    ns:On("CHAT_OFFLINE_DRAFT_CONSUMED", function(payload)
        local tKey = type(payload) == "table" and payload.threadKey or nil
        if tKey and panel._drafts then
            panel._drafts[tKey] = nil
        end
        local cw = panel._cw
        if tKey and cw and cw.replyInput and ns.Chat and ns.Chat.activeThreadKey == tKey then
            panel._suppressHubDraftSave = true
            cw.replyInput:SetText("")
            panel._suppressHubDraftSave = false
            if cw.replyInput.ClearFocus then
                cw.replyInput:ClearFocus()
            end
            if panel.IsShown and panel:IsShown() and panel.Refresh then
                panel:Refresh(false)
            end
        end
    end)
    ns:On("CHAT_DRAFT_STATE_CHANGED", function(threadKey, hasDraft)
        if type(threadKey) == "string" and panel._drafts and not hasDraft then
            panel._drafts[threadKey] = nil
        end
        local cw = panel._cw
        if panel.IsShown and panel:IsShown() and panel.Refresh then
            if not (cw and cw.replyInput and cw.replyInput.HasFocus and cw.replyInput:HasFocus()) then
                panel:Refresh(false)
            end
        end
    end)
    ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
        local cw = panel._cw
        if cw and cw.ApplyHubChatFontSize then
            cw.ApplyHubChatFontSize()
        end
        if panel.IsShown and panel:IsShown() and panel.Refresh then
            panel._renderedMsgActiveKey = nil
            panel:Refresh(false)
        else
            panel._dirty = true
            panel._renderedMsgActiveKey = nil
        end
    end)
    return panel
end


local SLOT_INFO_NAMES = {
    [1] = "HeadSlot",
    [2] = "NeckSlot",
    [3] = "ShoulderSlot",
    [4] = "ShirtSlot",
    [5] = "ChestSlot",
    [6] = "WaistSlot",
    [7] = "LegsSlot",
    [8] = "FeetSlot",
    [9] = "WristSlot",
    [10] = "HandsSlot",
    [11] = "Finger0Slot",
    [12] = "Finger1Slot",
    [13] = "Trinket0Slot",
    [14] = "Trinket1Slot",
    [15] = "BackSlot",
    [16] = "MainHandSlot",
    [17] = "SecondaryHandSlot",
    [18] = "RangedSlot",
    [19] = "TabardSlot",
}

local EQUIP_DISPLAY_ORDER = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

local EQUIP_SLOT_LABEL_KEYS = {
    [1] = "Head",
    [2] = "Neck",
    [3] = "Shoulders",
    [4] = "Shirt",
    [5] = "Chest",
    [6] = "Waist",
    [7] = "Legs",
    [8] = "Feet",
    [9] = "Wrist",
    [10] = "Hands",
    [11] = "Ring 1",
    [12] = "Ring 2",
    [13] = "Trinket 1",
    [14] = "Trinket 2",
    [15] = "Cloak",
    [16] = "Main Hand",
    [17] = "Off Hand",
    [18] = "Ranged",
    [19] = "Tabard",
}

local QUALITY_FALLBACK = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.85, 0.85, 0.85 },
    [2] = { 0.12, 1.00, 0.00 },
    [3] = { 0.00, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 },
    [5] = { 1.00, 0.50, 0.00 },
    [6] = { 0.90, 0.80, 0.50 },
}

local function GetSlotLabel(slotId)
    local key = EQUIP_SLOT_LABEL_KEYS[slotId]
    if key and L[key] then
        return L[key]
    end
    local raw = slotId and SLOT_INFO_NAMES[slotId]
    return raw and raw:gsub("Slot$", "") or L["Empty Slot"]
end

local function GetQualityRGB(quality)
    local q = tonumber(quality) or 1
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if qc and qc.r and qc.g and qc.b then
        return qc.r, qc.g, qc.b
    end
    local fb = QUALITY_FALLBACK[q] or QUALITY_FALLBACK[1]
    return fb[1], fb[2], fb[3]
end

local function ExtractLinkName(link)
    if type(link) ~= "string" then return "" end
    return link:match("%[(.-)%]") or ""
end

local function ResolveItemDisplayName(item)
    if ns.Alts and ns.Alts.ResolveItemName then
        local n = ns.Alts:ResolveItemName(item)
        if n and n ~= "" then return n end
    end
    local n = item and ExtractLinkName(item.link) or ""
    if n ~= "" then return n end
    if item and item.itemID then
        return "Item #" .. tostring(item.itemID)
    end
    return ""
end

local function FormatDurationCompact(sec)
    local s = tonumber(sec) or 0
    if ns.Clan and ns.Clan.FormatResetDuration then
        return ns.Clan:FormatResetDuration(s)
    end
    if s <= 0 then return "0m" end
    local days = math.floor(s / 86400)
    local hrs = math.floor((s % 86400) / 3600)
    local mins = math.floor((s % 3600) / 60)
    if days > 0 then return ("%dd %dh"):format(days, hrs) end
    if hrs > 0 then return ("%dh %dm"):format(hrs, mins) end
    return ("%dm"):format(math.max(1, mins))
end

local function ShowItemTooltip(anchor, itemData, slotId)
    if not GameTooltip then return end
    GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
    if itemData and itemData._isRecipe then
        local shown = false
        if itemData.link then
            shown = pcall(GameTooltip.SetHyperlink, GameTooltip, itemData.link)
        elseif itemData.itemID then
            shown = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(itemData.itemID))
        elseif itemData.spellID and GameTooltip.SetSpellByID then
            shown = pcall(GameTooltip.SetSpellByID, GameTooltip, itemData.spellID)
        end
        if not shown then
            GameTooltip:ClearLines()
            GameTooltip:AddLine(itemData.name or "?", 1, 0.85, 0.25, true)
        end
        if itemData._profName and itemData._profName ~= "" then
            GameTooltip:AddLine("|cff58a6ff" .. L["Profession"] .. ":|r " .. itemData._profName, 0.88, 0.94, 1.0, true)
        end
        if itemData._reagentsSummary and itemData._reagentsSummary ~= "" then
            GameTooltip:AddLine("|cffffd24d" .. L["Materials"] .. ":|r " .. itemData._reagentsSummary, 0.92, 0.92, 0.94, true)
        end
        GameTooltip:Show()
        return
    end
    if itemData and itemData.link then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, itemData.link)
        if ok then
            GameTooltip:Show()
            return
        end
    elseif itemData and itemData.itemID then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(itemData.itemID))
        if ok then
            GameTooltip:Show()
            return
        end
    end
    if slotId then
        GameTooltip:SetText(GetSlotLabel(slotId), 1, 0.82, 0)
    else
        GameTooltip:SetText(L["Empty Slot"], 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

local altRemoveModal

local function CurrentAltKey()
    if Store and Store.GetCurrentAltKey then
        return Store:GetCurrentAltKey()
    end
    return Compat.CharacterKey and Compat.CharacterKey() or nil
end
local function EnsureAltRemoveModal()
    if altRemoveModal then
        Theme:PrepareTopOverlayModal(altRemoveModal, 850)
        Theme:ApplyBackdrop(altRemoveModal, "window")
        Theme:StyleButton(altRemoveModal.topCloseBtn, "default")
        Theme:StyleButton(altRemoveModal.btnConfirm, "danger")
        Theme:StyleButton(altRemoveModal.btnCancel, "default")
        Theme:SyncSubtreeLayers(altRemoveModal, 8)
        return altRemoveModal
    end

    local m = CreateFrame("Frame", "SocialCentralRemoveAltModal", UIParent, "BackdropTemplate")
    m:SetSize(400, 168)
    m:SetPoint("CENTER")
    Theme:PrepareTopOverlayModal(m, 850)
    Theme:MakeMovable(m, { key = "modal_alt_remove" })
    table.insert(UISpecialFrames, "SocialCentralRemoveAltModal")
    m:Hide()

    local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetPoint("TOPRIGHT", -42, -14)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetText("|cfff54747" .. L["Remove Alt"] .. "|r")
    if Theme.DecorateSectionHeader then
        Theme:DecorateSectionHeader(m, title, 340)
    end

    local topCloseBtn = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
    topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
    m.topCloseBtn = topCloseBtn

    m.helpBtn = AddHelp(
        m,
        topCloseBtn,
        L["Help: Remove Saved Alt"],
        L["Removes an offline character snapshot (gold, items, professions, and lockouts) from your SocialCentral account roster."],
        L["Click Remove Alt to erase the saved snapshot, or Cancel to keep it. Logging back in on that character records it again."],
        "RIGHT",
        "LEFT",
        -6,
        0,
        { target = m }
    )
    if m.helpBtn then
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", m.helpBtn, "TOPLEFT", -6, -4)
    end

    local desc = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", 16, -44)
    desc:SetPoint("TOPRIGHT", -16, -44)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    m.desc = desc

    local btnConfirm = Theme:CreateButton(m, 118, 24, L["Remove Alt"], "danger")
    Theme:AutoFitButton(btnConfirm, 102, 18)
    btnConfirm:SetPoint("BOTTOMRIGHT", -16, 14)
    m.btnConfirm = btnConfirm

    local btnCancel = Theme:CreateButton(m, 90, 24, L["Cancel"], "default")
    Theme:AutoFitButton(btnCancel, 84, 18)
    btnCancel:SetPoint("RIGHT", btnConfirm, "LEFT", -8, 0)
    m.btnCancel = btnCancel
    btnCancel:SetScript("OnClick", function() m:Hide() end)

    btnConfirm:SetScript("OnClick", function()
        local key = m._altKey
        local onDone = m._onRemoved
        m:Hide()
        if key and ns.Alts and ns.Alts.RemoveAlt then
            if ns.Alts:RemoveAlt(key) and type(onDone) == "function" then
                onDone(key)
            end
        end
    end)

    SocialPanels:TrackModal(m)
    Theme:ApplyBackdrop(m, "window")
    Theme:SyncSubtreeLayers(m, 8)
    altRemoveModal = m
    return m
end

local function OpenAltRemoveModal(altData, onRemoved)
    if not altData or not altData.key then return end
    if altData.key == CurrentAltKey() then
        ns:Print("%s", L["Cannot remove the currently logged-in character."])
        return
    end
    local m = EnsureAltRemoveModal()
    m._altKey = altData.key
    m._onRemoved = onRemoved
    local hex = altData.deleted and "|cff8d98a6" or Compat.ClassHex(altData.classFile)
    local disp = hex .. (altData.fullName or altData.name or altData.key) .. "|r"
    if altData.deleted then
        m.desc:SetText(L["Remove the historical snapshot for deleted character %s?\n\nThis removes the saved local record permanently from your SocialCentral roster."]:format(disp))
    else
        m.desc:SetText(L["Remove the saved local snapshot for %s?\n\nThis does not affect your character in-game, and it will be recorded again if you log in with it."]:format(disp))
    end
    m:Show()
    if m.Raise then m:Raise() end
end

local function OpenItemContextMenu(anchor, itemData, onSearchAllAlts)
    if not itemData then return end
    local itemName = ResolveItemDisplayName(itemData)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(anchor, function(_, root)
            local r, g, b = GetQualityRGB(itemData.quality)
            local hex = ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
            root:CreateTitle(hex .. (itemName ~= "" and itemName or L["Items"]) .. "|r")
            if itemName ~= "" and type(onSearchAllAlts) == "function" then
                root:CreateButton(L["Search this item across all Alts"], function()
                    onSearchAllAlts(itemName, itemData._isRecipe == true)
                end)
            end
            if itemName ~= "" and (not Compat.ShouldShowGuildFeatures or Compat.ShouldShowGuildFeatures()) and ns.NavigateToModule then
                root:CreateButton(L["Find crafters in Guild (J)"], function()
                    ns:NavigateToModule("clan", { clanRightView = "prof", clanProfQuery = itemName })
                end)
            end
            if itemData.link and ChatEdit_InsertLink then
                root:CreateButton(L["Insert link in chat"], function()
                    if Theme then Theme._explicitChatLinkOnce = true end
                    ChatEdit_InsertLink(itemData.link)
                end)
            elseif itemData.spellID and C_Spell and C_Spell.GetSpellLink and ChatEdit_InsertLink then
                local spLink = C_Spell.GetSpellLink(itemData.spellID)
                if spLink then
                    root:CreateButton(L["Insert link in chat"], function()
                        if Theme then Theme._explicitChatLinkOnce = true end
                        ChatEdit_InsertLink(spLink)
                    end)
                end
            end
            if itemName ~= "" and ns.UI and ns.UI.OpenCopyModal then
                local copyText = (itemData._reagentsSummary and itemData._reagentsSummary ~= "")
                    and (itemName .. " — " .. itemData._reagentsSummary)
                    or itemName
                root:CreateButton(L["Copy Name"], function()
                    ns.UI:OpenCopyModal(copyText)
                end)
            end
        end)
    elseif itemName ~= "" and type(onSearchAllAlts) == "function" then
        onSearchAllAlts(itemName, itemData._isRecipe == true)
    end
end

local function FormatAltWorldBadge(alt, showAlways)
    if type(alt) ~= "table" then return "" end
    local wt, altPool, wtLabel
    if Compat.GetAltWorldInfo then
        wt, altPool, wtLabel = Compat.GetAltWorldInfo(alt)
    else
        local rName = (type(alt.realmName) == "string" and alt.realmName ~= "") and alt.realmName or nil
        local rPool = (type(alt.realmPool) == "string" and alt.realmPool ~= "") and alt.realmPool or nil
        wt = alt.worldType or (Compat.DetectWorldType and Compat.DetectWorldType(rName or rPool, alt.realmRaw))
        altPool = (rName and Compat.RealmPool and Compat.RealmPool(rName))
            or (rPool and Compat.RealmPool and Compat.RealmPool(rPool))
            or rPool
        wtLabel = (Compat.FormatWorldTypeLabel and Compat.FormatWorldTypeLabel(wt)) or wt or rName
    end
    local curWorld, myPool
    if Compat.GetAltWorldInfo then
        curWorld, myPool = Compat.GetAltWorldInfo(nil)
    else
        myPool = Compat.RealmPool and Compat.RealmPool() or nil
        curWorld = Compat.DetectWorldType and Compat.DetectWorldType(Compat.Realm()) or nil
    end
    local sameWorld = (altPool and myPool and altPool == myPool) and (not curWorld or not wt or wt == curWorld)
    if (not wtLabel or wtLabel == "") and not sameWorld and alt.realmName and alt.realmName ~= "" then
        wtLabel = alt.realmName
    end
    if not wtLabel or wtLabel == "" then return "" end
    if not showAlways and sameWorld then
        return ""
    end
    local col = (wt == "PvP" or wt == "RP-PvP") and "|cffd29922" or "|cff58a6ff"
    return " " .. col .. "[" .. wtLabel .. "]|r"
end

local function ResolveAltRestedInfo(alt)
    if ns.Alts and ns.Alts.GetEstimatedRested then
        return ns.Alts:GetEstimatedRested(alt)
    end
    local lvl = tonumber(alt and alt.level) or 0
    if lvl >= 60 then return 0, false, 0, false, 0 end
    local xpMax = math.max(1, tonumber(alt and alt.xpMax) or 1)
    local r = tonumber(alt and alt.rested) or 0
    local pct = math.min(150, math.floor((r / xpMax) * 100 + 0.5))
    return pct, false, 0, false, pct
end

local function UnpackAltItem(raw, locLabel, slotId)
    if ns.Alts and ns.Alts.UnpackItem then
        return ns.Alts:UnpackItem(raw, locLabel, slotId)
    end
    if type(raw) ~= "table" then return nil end
    return {
        itemID = raw.itemID,
        link = raw.link,
        name = raw.name,
        icon = raw.icon,
        quality = raw.quality or 1,
        count = raw.count or 1,
        _isEquip = slotId ~= nil or nil,
        _slotId = slotId,
        _locLabel = locLabel,
    }
end

local function GetSortedAltsList(sortBy, worldScope)
    local raw = (Store and Store.GetAltsList and Store:GetAltsList(worldScope, true)) or {}
    local out = {}
    for i = 1, #raw do
        out[i] = raw[i]
    end
    local curKey = CurrentAltKey()
    local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
    if sortBy == "gold" then
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local am, bm = tonumber(a.money) or 0, tonumber(b.money) or 0
            if am ~= bm then return am > bm end
            local an, bn = lowerFn(a.fullName or a.name or ""), lowerFn(b.fullName or b.name or "")
            if an ~= bn then return an < bn end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "level" then
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local al, bl = tonumber(a.level) or 0, tonumber(b.level) or 0
            if al ~= bl then return al > bl end
            local ax = (tonumber(a.xp) or 0) / math.max(1, tonumber(a.xpMax) or 1)
            local bx = (tonumber(b.xp) or 0) / math.max(1, tonumber(b.xpMax) or 1)
            if ax ~= bx then return ax > bx end
            local ala, bla = tonumber(a.lastActive) or 0, tonumber(b.lastActive) or 0
            if ala ~= bla then return ala > bla end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "rested" then
        local restedByAlt = {}
        for i = 1, #out do
            restedByAlt[out[i]] = (not out[i].deleted and ResolveAltRestedInfo(out[i])) or 0
        end
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local al, bl = tonumber(a.level) or 0, tonumber(b.level) or 0
            local aMax, bMax = (al >= 60), (bl >= 60)
            if aMax ~= bMax then return not aMax end
            local ar = restedByAlt[a] or 0
            local br = restedByAlt[b] or 0
            if ar ~= br then return ar > br end
            if al ~= bl then return al > bl end
            local ala, bla = tonumber(a.lastActive) or 0, tonumber(b.lastActive) or 0
            if ala ~= bla then return ala > bla end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "mail" then
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local am, bm = a.hasMail == true, b.hasMail == true
            if am ~= bm then return am end
            if am and (a.mailSince or 0) ~= (b.mailSince or 0) then
                return (a.mailSince or 0) < (b.mailSince or 0)
            end
            local ac, bc = (a.key == curKey), (b.key == curKey)
            if ac ~= bc then return ac end
            local ala, bla = tonumber(a.lastActive) or 0, tonumber(b.lastActive) or 0
            if ala ~= bla then return ala > bla end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "lockouts" then
        local valByAlt = {}
        for i = 1, #out do
            local locks = (ns.Alts and ns.Alts.GetLockouts) and ns.Alts:GetLockouts(out[i]) or nil
            valByAlt[out[i]] = (type(locks) == "table" and #locks) or 0
        end
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local av, bv = valByAlt[a] or 0, valByAlt[b] or 0
            if av ~= bv then return av > bv end
            local al, bl = tonumber(a.level) or 0, tonumber(b.level) or 0
            if al ~= bl then return al > bl end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "reps" then
        local valByAlt = {}
        for i = 1, #out do
            local reps = (ns.Alts and ns.Alts.GetReputations) and ns.Alts:GetReputations(out[i]) or nil
            valByAlt[out[i]] = (type(reps) == "table" and #reps) or 0
        end
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local av, bv = valByAlt[a] or 0, valByAlt[b] or 0
            if av ~= bv then return av > bv end
            local al, bl = tonumber(a.level) or 0, tonumber(b.level) or 0
            if al ~= bl then return al > bl end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "marks" then
        local valByAlt = {}
        for i = 1, #out do
            local marks = (ns.Alts and ns.Alts.GetMarks) and ns.Alts:GetMarks(out[i]) or nil
            local tot = 0
            if type(marks) == "table" then
                for _, mk in ipairs(marks) do tot = tot + (tonumber(mk.count) or 0) end
            end
            valByAlt[out[i]] = tot
        end
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local av, bv = valByAlt[a] or 0, valByAlt[b] or 0
            if av ~= bv then return av > bv end
            local al, bl = tonumber(a.level) or 0, tonumber(b.level) or 0
            if al ~= bl then return al > bl end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    elseif sortBy == "name" then
        table.sort(out, function(a, b)
            local aDel, bDel = (a.deleted == true), (b.deleted == true)
            if aDel ~= bDel then return not aDel end
            local an, bn = lowerFn(a.fullName or a.name or ""), lowerFn(b.fullName or b.name or "")
            if an ~= bn then return an < bn end
            return tostring(a.key or "") < tostring(b.key or "")
        end)
    end
    return out
end

local function ShowAltTooltip(anchor, altData)
    if not (GameTooltip and altData) then return end
    GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()

    local curKey = CurrentAltKey()
    local isCurrent = (altData.key == curKey)
    local isDeleted = (altData.deleted == true)
    local hex = isDeleted and "|cff8d98a6" or Compat.ClassHex(altData.classFile)
    local dispName = altData.fullName or altData.name or altData.key or "?"
    local titleRight
    if isCurrent then
        titleRight = "|cff3fb950[" .. L["Current"] .. "]|r"
    elseif isDeleted then
        titleRight = "|cfff54747[" .. L["Deleted"] .. "]|r"
    else
        titleRight = Compat.FormatRelativeTime(altData.lastActive, L)
    end
    GameTooltip:AddDoubleLine(hex .. dispName .. "|r", titleRight)

    if isDeleted then
        GameTooltip:AddLine(L["No longer found on this account (excluded from gold and mail)."], 0.96, 0.42, 0.42, true)
    end

    local lvl = tonumber(altData.level) or 0
    local classLoc = altData.className or (altData.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[altData.classFile]) or altData.classFile or ""
    local raceLoc = altData.raceName or ""
    local raceClass = (raceLoc ~= "" and classLoc ~= "") and (raceLoc .. " " .. classLoc) or (classLoc ~= "" and classLoc or raceLoc)
    local facLbl = altData.faction == "Alliance" and L["Alliance"] or (altData.faction == "Horde" and L["Horde"] or "")
    GameTooltip:AddDoubleLine(("%s %d · %s"):format(L["Level"], lvl, raceClass), facLbl, 0.90, 0.92, 0.96, 0.72, 0.84, 1.0)

    if altData.guild and altData.guild ~= "" then
        GameTooltip:AddDoubleLine(L["Guild"], "<" .. altData.guild .. ">", 0.75, 0.78, 0.85, 0.35, 0.92, 0.55)
    end
    if altData.itemLevel and altData.itemLevel > 0 then
        GameTooltip:AddDoubleLine(L["Item Level"], tostring(math.floor(altData.itemLevel)), 0.75, 0.78, 0.85, 1.0, 0.85, 0.35)
    end
    if lvl < 60 and not isDeleted then
        local xpVal = tonumber(altData.xp) or 0
        local xpMaxVal = math.max(1, tonumber(altData.xpMax) or 1)
        local xpPct = math.min(100, math.floor((xpVal / xpMaxVal) * 100 + 0.5))
        local restPct, isEst, etaSec = ResolveAltRestedInfo(altData)
        local xpStr
        if restPct > 0 then
            local estPref = isEst and "~" or ""
            local estTag = isEst and (" " .. L["Rested (est.)"]) or (" " .. L["Rested"])
            xpStr = ("%d%% (+%s%d%%%s)"):format(xpPct, estPref, restPct, estTag)
            if etaSec and etaSec > 60 and restPct < 150 then
                xpStr = xpStr .. " · " .. L["MAX in %s"]:format(FormatDurationCompact(etaSec))
            end
        else
            xpStr = ("%d%%"):format(xpPct)
        end
        GameTooltip:AddDoubleLine(L["Experience"], xpStr, 0.75, 0.78, 0.85, restPct >= 148 and 0.35 or (restPct > 0 and 0.45 or 0.92), restPct >= 148 and 0.92 or (restPct > 0 and 0.76 or 0.94), restPct >= 148 and 0.55 or 1.0)
    end

    GameTooltip:AddDoubleLine(L["Zone"], (altData.zone and altData.zone ~= "") and altData.zone or "-", 0.75, 0.78, 0.85, 1, 1, 1)
    if altData.bindLocation and altData.bindLocation ~= "" then
        local bindStr = altData.bindLocation
        if ns.Alts and ns.Alts.GetHearthstoneStatus then
            local hsReadyAt, hsRem = ns.Alts:GetHearthstoneStatus(altData)
            if hsReadyAt ~= nil then
                bindStr = bindStr .. ((hsRem and hsRem > 1) and (" [" .. FormatDurationCompact(hsRem) .. "]") or (" [" .. L["Ready"] .. "]"))
            end
        end
        GameTooltip:AddDoubleLine(L["Hearthstone"], bindStr, 0.75, 0.78, 0.85, 0.65, 0.88, 1.0)
    end

    local goldLabel = (altData.fullName or altData.name or dispName)
    local goldValTxt = Compat.FormatMoney(altData.money or 0)
    if isDeleted then
        goldValTxt = "|cff8d98a6" .. goldValTxt .. " (" .. L["Excluded"] .. ")|r"
    end
    GameTooltip:AddDoubleLine(L["Gold (%s)"]:format(goldLabel), goldValTxt, 0.75, 0.78, 0.85, 1, 1, 1)

    local bagCap = altData.bagTotal or 0
    local bagFree = tonumber(altData.bagFree) or 0
    local bagUsed = math.max(0, bagCap - bagFree)
    GameTooltip:AddDoubleLine(L["Bags"], ("%d / %d (%s)"):format(bagUsed, bagCap, (bagFree == 1) and L["1 free"] or L["%d free"]:format(bagFree)), 0.75, 0.78, 0.85, 0.92, 0.94, 0.96)

    if type(altData.bank) == "table" then
        local bUsed = math.max(0, (altData.bankTotal or 0) - (altData.bankFree or 0))
        local bStr = (altData.bankTotal and altData.bankTotal > 0)
            and L["%d / %d slots"]:format(bUsed, altData.bankTotal)
            or ("%d %s"):format(#altData.bank, (#altData.bank == 1) and L["item"] or L["items"])
        if altData.bankUpdatedAt and altData.bankUpdatedAt > 0 then
            bStr = bStr .. " · " .. Compat.FormatRelativeTime(altData.bankUpdatedAt, L)
        end
        GameTooltip:AddDoubleLine(L["Bank"], bStr, 0.75, 0.78, 0.85, 0.92, 0.94, 0.96)
    end

    if ns.Alts and ns.Alts.GetMailStatus then
        local hasMail, ageDays, _, senders = ns.Alts:GetMailStatus(altData)
        if hasMail then
            local mTxt = (ageDays > 0) and L["Detected %dd ago"]:format(ageDays) or L["Pending Mail"]
            if type(senders) == "table" and #senders > 0 then
                mTxt = mTxt .. " (" .. table.concat(senders, ", ") .. ")"
            end
            GameTooltip:AddDoubleLine(L["Mailbox"], mTxt, 0.75, 0.78, 0.85, 1.0, ageDays >= 15 and 0.42 or 0.82, 0.28)
        end
    end

    if type(altData.professions) == "table" and #altData.professions > 0 then
        local pNames = {}
        for _, pr in ipairs(altData.professions) do
            if pr and pr.name and pr.isPrimary then
                pNames[#pNames + 1] = ("%s (%d/%d)"):format(pr.name, pr.rank or 0, pr.maxRank or 0)
            end
        end
        if #pNames > 0 then
            GameTooltip:AddDoubleLine(L["Professions"], table.concat(pNames, ", "), 0.75, 0.78, 0.85, 0.35, 0.92, 0.55)
        end
    end

    if ns.Alts and ns.Alts.GetCraftCooldowns then
        local cds = ns.Alts:GetCraftCooldowns(altData)
        if #cds > 0 then
            local cdParts = {}
            for i = 1, math.min(#cds, 3) do
                local c = cds[i]
                cdParts[#cdParts + 1] = c.isReady
                    and (c.name .. " [" .. L["Ready"] .. "]")
                    or (c.name .. " [" .. FormatDurationCompact(c.remaining) .. "]")
            end
            local anyReady = cds[1].isReady == true
            GameTooltip:AddDoubleLine(L["Craft Cooldowns"], table.concat(cdParts, ", "), 0.75, 0.78, 0.85, anyReady and 0.35 or 1.0, anyReady and 0.92 or 0.74, anyReady and 0.55 or 0.30)
        end
    end

    if ns.Alts and ns.Alts.GetLockouts then
        local locks = ns.Alts:GetLockouts(altData)
        if #locks > 0 then
            GameTooltip:AddDoubleLine(L["Active Lockouts"], ("%d (%s)"):format(#locks, FormatDurationCompact(locks[1].reset)), 0.75, 0.78, 0.85, 1.0, 0.65, 0.30)
        end
    end
    if ns.Group and ns.Group.GetHourlyInstanceStatus then
        local st = ns.Group:GetHourlyInstanceStatus()
        local usedH, maxH = st and st.used or 0, st and st.max or 5
        GameTooltip:AddDoubleLine(L["Instance Limit (1h)"], string.format("%d/%d", usedH, maxH), 0.75, 0.78, 0.85, usedH >= maxH and 1.0 or 0.35, usedH >= maxH and 0.35 or 0.92, usedH >= maxH and 0.35 or 0.55)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Right-click to inspect, copy Armory URL, or remove."], 0.58, 0.72, 0.92, true)
    GameTooltip:Show()
end

local function ShowGoldBreakdownTooltip(anchor, worldScope, curWorldType)
    if not GameTooltip then return end
    local scopeArg = (Compat.NormalizeWorldScope and Compat.NormalizeWorldScope(worldScope)) or ((worldScope == "all") and "all" or "pool")
    local rawList = GetSortedAltsList("gold", scopeArg)
    local list = {}
    for _, alt in ipairs(rawList) do
        if type(alt) == "table" and not alt.deleted then
            list[#list + 1] = alt
        end
    end
    local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
    local byFac = (Store and Store.GetTotalAltsGoldByFaction and Store:GetTotalAltsGoldByFaction(scopeArg)) or nil
    local facTot = (byFac and myFac and byFac[myFac]) or (Store and Store.GetTotalAltsGold and Store:GetTotalAltsGold(scopeArg, true)) or 0
    local allTot = (byFac and byFac.total) or facTot
    local hasDualFaction = byFac and (byFac.Alliance or 0) > 0 and (byFac.Horde or 0) > 0

    GameTooltip:SetOwner(anchor, "ANCHOR_TOP")
    GameTooltip:ClearLines()
    GameTooltip:AddDoubleLine(L["Gold Breakdown"], Compat.FormatMoney(hasDualFaction and facTot or allTot), 1.0, 0.85, 0.25, 1.0, 1.0, 1.0)
    if hasDualFaction then
        GameTooltip:AddDoubleLine("|cff70b5ff" .. L["Alliance"] .. "|r", Compat.FormatMoney(byFac.Alliance or 0), 0.65, 0.82, 1.0, 1, 1, 1)
        GameTooltip:AddDoubleLine("|cffff7878" .. L["Horde"] .. "|r", Compat.FormatMoney(byFac.Horde or 0), 1.0, 0.65, 0.65, 1, 1, 1)
        GameTooltip:AddDoubleLine("|cffffd24d" .. L["Total (Account)"] .. "|r", Compat.FormatMoney(allTot), 1.0, 0.85, 0.25, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    local denom = (not hasDualFaction) and allTot or nil
    local showAllBadges = (scopeArg ~= "pool")
    for _, alt in ipairs(list) do
        local hex = Compat.ClassHex(alt.classFile)
        local disp = alt.fullName or alt.name or alt.key or "?"
        local m = tonumber(alt.money) or 0
        local facDenominator = denom or (alt.faction and byFac and byFac[alt.faction]) or allTot
        local pct = (facDenominator > 0) and math.floor((m / facDenominator) * 100 + 0.5) or 0
        local facTag = hasDualFaction and (alt.faction == "Alliance" and " |cff70b5ff[A]|r" or (alt.faction == "Horde" and " |cffff7878[H]|r" or "")) or ""
        local wTag = FormatAltWorldBadge(alt, showAllBadges)
        local leftTxt = hex .. disp .. "|r" .. facTag .. wTag .. ((facDenominator > 0 and #list > 1) and (" |cff9da7b5(" .. pct .. "%)|r") or "")
        GameTooltip:AddDoubleLine(leftTxt, Compat.FormatMoney(m))
    end
    local recordedWorlds = (Store and Store.GetRecordedAltWorlds and Store:GetRecordedAltWorlds()) or {}
    if scopeArg == "all" and #recordedWorlds <= 1 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Log in once on a character in PvE, RP PvE, or RP PvP to unlock its world filter here."], 0.70, 0.82, 0.96, true)
    end
    GameTooltip:Show()
end

local function ConsolidateItems(rawList, isEquip)
    if type(rawList) ~= "table" then return {} end
    if isEquip then return rawList end
    local out = {}
    local byKey = {}
    for _, item in ipairs(rawList) do
        if type(item) == "table" and (item.icon or item.itemID or item.link) then
            local k = item.link or (item.itemID and ("id:" .. tostring(item.itemID))) or nil
            local qty = math.max(1, tonumber(item.count) or 1)
            if k and byKey[k] then
                byKey[k].count = byKey[k].count + qty
            else
                local copy = {
                    itemID = item.itemID,
                    link = item.link,
                    name = item.name,
                    icon = item.icon,
                    quality = item.quality,
                    classID = item.classID,
                    subClassID = item.subClassID,
                    equipLoc = item.equipLoc,
                    count = qty,
                    _isEquip = item._isEquip,
                    _slotId = item._slotId,
                    _locLabel = item._locLabel,
                }
                if k then byKey[k] = copy end
                out[#out + 1] = copy
            end
        end
    end
    return out
end

local function CreateRosterWorldHintBar(panel, rosterPane, goldBar)
    local bar = CreateFrame("Frame", nil, rosterPane)
    bar:SetPoint("BOTTOMLEFT", goldBar, "TOPLEFT", 0, 2)
    bar:SetPoint("BOTTOMRIGHT", goldBar, "TOPRIGHT", 0, 2)
    bar:SetHeight(34)
    bar:Hide()

    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetAllPoints()
    bg:SetTexture(WHITE8X8)
    bg:SetVertexColor(0.08, 0.12, 0.18, 0.96)

    local line = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    line:SetTexture(WHITE8X8)
    line:SetVertexColor(0.35, 0.62, 0.92, 0.70)

    local lbl = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", bar, "TOPLEFT", 8, -4)
    lbl:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -8, 4)
    lbl:SetJustifyH("LEFT")
    lbl:SetJustifyV("MIDDLE")
    lbl:SetWordWrap(true)
    lbl:SetTextColor(0.68, 0.84, 0.98)
    lbl:SetText(L["No other world alts saved yet — log in once on each PvE / PvP character to sync them."])
    panel._worldHintBar = bar
    panel._goldBar = goldBar
end

-- Modular Alt UI helpers extracted outside CreateAltsPanel to stay well below Lua 5.1 local/upvalue compiler caps.
local AltUI = {}

function AltUI.CreateOverviewScrollbar(overviewFrame, overviewScroll)
    local track = CreateFrame("Frame", nil, overviewFrame)
    track:SetWidth(6)
    track:SetPoint("TOPRIGHT", overviewFrame, "TOPRIGHT", -2, -4)
    track:SetPoint("BOTTOMRIGHT", overviewFrame, "BOTTOMRIGHT", -2, 4)
    track:Hide()

    local trackBg = track:CreateTexture(nil, "BACKGROUND")
    trackBg:SetAllPoints()
    trackBg:SetColorTexture(0, 0, 0, 0.28)

    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(6)
    thumb:SetHeight(32)
    thumb:SetPoint("TOP", track, "TOP", 0, 0)
    thumb.tex = thumb:CreateTexture(nil, "ARTWORK")
    thumb.tex:SetAllPoints()

    local hovered = false
    local function RefreshThumbColor()
        local p = Theme:GetPalette()
        local c = hovered and (p.scrollThumbHover or { 0.85, 0.70, 0.30, 1.0 }) or (p.scrollThumb or { 0.56, 0.45, 0.24, 0.88 })
        thumb.tex:SetColorTexture(c[1], c[2], c[3], c[4])
    end

    local prevTrackShown = nil
    local function SyncThumb(maxScroll)
        local maxS = math.max(0, tonumber(maxScroll) or 0)
        overviewScroll._scMaxScroll = maxS
        local showTrack = (maxS > 1)
        if prevTrackShown ~= showTrack then
            prevTrackShown = showTrack
            overviewScroll:ClearAllPoints()
            overviewScroll:SetPoint("TOPLEFT", overviewFrame, "TOPLEFT", 2, -2)
            overviewScroll:SetPoint("BOTTOMRIGHT", overviewFrame, "BOTTOMRIGHT", showTrack and -10 or -2, 2)
        end
        if not showTrack then
            track:Hide()
            return
        end
        track:Show()
        local trackH = math.max(40, track:GetHeight() or 120)
        local vpH = overviewScroll:GetHeight() or 120
        local ratio = math.max(0.14, math.min(0.90, vpH / math.max(1, vpH + maxS)))
        local thumbH = math.max(22, math.floor(trackH * ratio))
        thumb:SetHeight(thumbH)
        local cur = overviewScroll:GetVerticalScroll() or 0
        local travel = math.max(1, trackH - thumbH)
        local pos = math.floor((math.min(maxS, math.max(0, cur)) / maxS) * travel)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -pos)
        RefreshThumbColor()
    end

    thumb:SetScript("OnEnter", function() hovered = true; RefreshThumbColor() end)
    thumb:SetScript("OnLeave", function() hovered = false; RefreshThumbColor() end)

    local dragStartY, dragStartVal = 0, 0
    local function OnThumbDragUpdate()
        if not IsMouseButtonDown("LeftButton") or (overviewScroll._scMaxScroll or 0) <= 0 then
            thumb:SetScript("OnUpdate", nil)
            return
        end
        local _, curY = GetCursorPosition()
        local sc = thumb:GetEffectiveScale() or 1
        local dy = dragStartY - (curY / sc)
        local trackH = math.max(40, track:GetHeight() or 120)
        local travel = math.max(1, trackH - (thumb:GetHeight() or 22))
        local maxS = overviewScroll._scMaxScroll or 0
        local nxt = math.max(0, math.min(maxS, dragStartVal + (dy / travel) * maxS))
        overviewScroll:SetVerticalScroll(nxt)
        SyncThumb(maxS)
    end
    thumb:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or (overviewScroll._scMaxScroll or 0) <= 0 then return end
        local _, cy = GetCursorPosition()
        local scale = thumb:GetEffectiveScale() or 1
        dragStartY = cy / scale
        dragStartVal = overviewScroll:GetVerticalScroll() or 0
        thumb:SetScript("OnUpdate", OnThumbDragUpdate)
    end)
    local function StopDrag() thumb:SetScript("OnUpdate", nil) end
    thumb:SetScript("OnMouseUp", StopDrag)
    thumb:SetScript("OnHide", StopDrag)
    RefreshThumbColor()
    return SyncThumb, RefreshThumbColor
end

function AltUI.AttachHeaderTooltip(charHeader, panel)
    charHeader:EnableMouse(true)
    charHeader:SetScript("OnEnter", function(selfHdr)
        if panel._headerAltData then
            ShowAltTooltip(selfHdr, panel._headerAltData)
        end
    end)
    charHeader:SetScript("OnLeave", function(selfHdr)
        if GameTooltip and GameTooltip:IsOwned(selfHdr) then GameTooltip:Hide() end
    end)
end

function AltUI.ConfigureHeaderRow(row, rowData, panel, openAltActionMenuFn)
    if not row._headerHit then
        local hit = CreateFrame("Button", nil, row)
        hit:SetAllPoints()
        hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = hit:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1.0, 0.85, 0.35, 0.08)
        hit:SetScript("OnEnter", function(selfBtn)
            if not (GameTooltip and selfBtn._altKey) then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(selfBtn._altName or "Alt", 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Click to inspect this character's overview, or right-click for actions."], 0.82, 0.86, 0.94, true)
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function(selfBtn)
            if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
        end)
        hit:SetScript("OnClick", function(selfBtn, button)
            local altKey = selfBtn._altKey
            if not altKey then return end
            local altRec = ns.db and ns.db.alts and ns.db.alts[altKey]
            if button == "RightButton" and altRec and openAltActionMenuFn then
                altRec.key = altKey
                openAltActionMenuFn(selfBtn, altRec)
                return
            end
            if panel._worldScope ~= "all" and type(altRec) == "table" then
                local matchesCurrentScope = Store and Store.AltMatchesWorldScope and Store:AltMatchesWorldScope(altRec, panel._worldScope)
                if not matchesCurrentScope then
                    panel._worldScope = "all"
                    if ns.db and ns.db.settings then
                        ns.db.settings.altsWorldScope = "all"
                    end
                    if ns.UI and ns.UI.QueueRefresh then
                        ns.UI:QueueRefresh(false)
                    end
                end
            end
            panel._userPickedAlt = true
            panel._selectedKey = altKey
            panel._narrowTabPicked = true
            panel._subTab = "overview"
            panel:Refresh(true)
        end)
        row._headerHit = hit
    end
    row._headerHit._altKey = rowData.altKey
    row._headerHit._altName = rowData.altName
    row._headerHit:SetShown(rowData.altKey ~= nil and rowData.altKey ~= "")
end

function AltUI.MatchesItemFilter(panel, item)
    if type(item) ~= "table" then return false end
    local minQ = panel._minQuality or 0
    if minQ > 0 and (tonumber(item.quality) or 1) < minQ then
        return false
    end
    local cat = panel._itemCategory or "all"
    if cat ~= "all" then
        local c = tonumber(item.classID)
        local eq = (type(item.equipLoc) == "string" and item.equipLoc ~= "") or item._isEquip == true
        if cat == "equip" and not (eq or c == 2 or c == 4) then
            return false
        elseif cat == "consumable" and c ~= 0 then
            return false
        elseif cat == "trade" and c ~= 7 and c ~= 9 then
            return false
        elseif cat == "other" and (eq or c == 2 or c == 4 or c == 0 or c == 7 or c == 9) then
            return false
        end
    end
    return true
end

function AltUI.OpenItemFilterMenu(panel, selfBtn, getSelectedAltFn, renderItemsFn)
    local locOpts = {
        { id = "all", label = L["All"] },
        { id = "equip", label = L["Equipped"] },
        { id = "bags", label = L["Bags"] },
        { id = "bank", label = L["Bank"] },
        { id = "recipes", label = L["Recipes"] },
    }
    local catOpts = {
        { id = "all", label = L["All Types"] },
        { id = "equip", label = L["Gear / Equipment"] },
        { id = "consumable", label = L["Consumables"] },
        { id = "trade", label = L["Materials & Recipes"] },
        { id = "other", label = L["Quest / Misc"] },
    }
    local qualOpts = {
        { id = 0, label = L["Any Rarity"] },
        { id = 2, label = "|cff1eff00" .. L["Uncommon+"] .. "|r" },
        { id = 3, label = "|cff0070dd" .. L["Rare+"] .. "|r" },
        { id = 4, label = "|cffa335ee" .. L["Epic+"] .. "|r" },
    }
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["Location"])
            for _, o in ipairs(locOpts) do
                root:CreateRadio(o.label, function() return panel._bagSource == o.id end, function()
                    panel._bagSource = o.id
                    if o.id == "recipes" then
                        panel._viewMode = "list"
                    end
                    renderItemsFn(getSelectedAltFn(), true)
                end)
            end
            root:CreateDivider()
            root:CreateTitle(L["Item Category"])
            for _, o in ipairs(catOpts) do
                root:CreateRadio(o.label, function() return (panel._itemCategory or "all") == o.id end, function()
                    panel._itemCategory = o.id
                    renderItemsFn(getSelectedAltFn(), true)
                end)
            end
            root:CreateDivider()
            root:CreateTitle(L["Minimum Rarity"])
            for _, o in ipairs(qualOpts) do
                root:CreateRadio(o.label, function() return (panel._minQuality or 0) == o.id end, function()
                    panel._minQuality = o.id
                    renderItemsFn(getSelectedAltFn(), true)
                end)
            end
            if panel._bagSource ~= "all" or (panel._itemCategory and panel._itemCategory ~= "all") or (panel._minQuality or 0) > 0 then
                root:CreateDivider()
                root:CreateButton(L["Reset Filters"], function()
                    panel._bagSource = "all"
                    panel._itemCategory = "all"
                    panel._minQuality = 0
                    renderItemsFn(getSelectedAltFn(), true)
                end)
            end
        end)
    else
        local idx = 1
        for i, o in ipairs(locOpts) do
            if o.id == panel._bagSource then idx = (i % #locOpts) + 1; break end
        end
        panel._bagSource = locOpts[idx].id
        renderItemsFn(getSelectedAltFn(), true)
    end
end

function AltUI.BuildRecipeSections(panel, altData, query)
    if not (ns.Alts and ns.Alts.SearchAllRecipes) then
        return {}, L["No learned recipes recorded yet."]
    end
    local onlyAltKey = (panel._allAltsScope ~= true and altData) and altData.key or nil
    local facFilter = panel._allAltsScope
        and (panel._includeOppositeFaction and "ALL" or ((altData and altData.faction) or (Compat.PlayerFaction and Compat.PlayerFaction())))
        or nil
    local wScope = panel._allAltsScope and AltUI.NormalizeWorldScope(panel._itemsWorldScope) or AltUI.NormalizeWorldScope(panel._worldScope)
    local groups = ns.Alts:SearchAllRecipes(query or "", onlyAltKey, facFilter, wScope)
    local sections = {}
    local dualFac = (facFilter == "ALL")
    local showWorldBadge = AltUI.NormalizeWorldScope(wScope) ~= "pool"
    local minQ = tonumber(panel._minQuality) or 0
    local function FilterRecipeItems(rawItems)
        if minQ <= 0 then return rawItems end
        local filtered = {}
        for _, it in ipairs(rawItems or {}) do
            if type(it) == "table" and (tonumber(it.quality) or 1) >= minQ then
                filtered[#filtered + 1] = it
            end
        end
        return filtered
    end

    if panel._allAltsScope then
        for _, g in ipairs(groups) do
            local items = FilterRecipeItems(g.items)
            if #items > 0 then
                local hex = Compat.ClassHex(g.classFile)
                local facTag = ""
                if dualFac then
                    facTag = (g.faction == "Alliance" and " |cff70b5ff[A]|r") or (g.faction == "Horde" and " |cffff7878[H]|r") or ""
                end
                local wBadge = FormatAltWorldBadge(g, showWorldBadge)
                sections[#sections + 1] = {
                    title = hex .. (g.displayName or "?") .. "|r" .. facTag .. wBadge .. " |cffc6ceda(" .. #items .. ")|r",
                    altKey = g.altKey,
                    altName = g.displayName,
                    items = items,
                }
            end
        end
    elseif groups[1] and type(groups[1].items) == "table" then
        local byProf, profOrder = {}, {}
        for _, item in ipairs(FilterRecipeItems(groups[1].items)) do
            local pn = (item._profName and item._profName ~= "") and item._profName or (item._profCode or L["Profession"])
            if not byProf[pn] then
                byProf[pn] = {}
                profOrder[#profOrder + 1] = pn
            end
            byProf[pn][#byProf[pn] + 1] = item
        end
        table.sort(profOrder)
        for _, pn in ipairs(profOrder) do
            local pItems = byProf[pn]
            sections[#sections + 1] = {
                title = ("|cffffd200%s|r |cffc6ceda(%d)|r"):format(pn, #pItems),
                items = pItems,
            }
        end
    end

    if #sections == 0 then
        local emptyMsg = (query and query ~= "")
            and L["No matching recipes found."]
            or L["No learned recipes recorded yet. Open a Profession window once to catalog recipes automatically."]
        return {}, emptyMsg
    end
    return sections, ""
end

AltUI.MAX_GRID_COLS = 14

function AltUI.NormalizeWorldScope(scopeMode)
    if Compat.NormalizeWorldScope then
        return Compat.NormalizeWorldScope(scopeMode)
    end
    return (scopeMode == "all") and "all" or "pool"
end

function AltUI.GetWorldScopeLabel(scopeMode)
    local norm = AltUI.NormalizeWorldScope(scopeMode)
    if norm == "all" then
        return L["All Worlds"]
    elseif norm:sub(1, 6) == "world:" then
        local rawWt = norm:sub(7)
        return (Compat.FormatWorldTypeLabel and Compat.FormatWorldTypeLabel(rawWt)) or rawWt
    elseif norm:sub(1, 5) == "pool:" then
        local wantPool = norm:sub(6)
        local recorded = (Store and Store.GetRecordedAltWorlds and Store:GetRecordedAltWorlds()) or {}
        for _, w in ipairs(recorded) do
            if w.scopeKey == norm or w.realmPool == wantPool then
                return w.displayLabel
            end
        end
        return wantPool
    end
    local _, _, curLabel = Compat.GetAltWorldInfo(nil)
    return curLabel or L["This World Only"]
end

function AltUI.PopulateWorldScopeMenu(root, panel)
    local _, _, curLabel = Compat.GetAltWorldInfo(nil)
    local recordedWorlds = (Store and Store.GetRecordedAltWorlds and Store:GetRecordedAltWorlds()) or {}
    local curScope = AltUI.NormalizeWorldScope(panel._worldScope)

    local function SetScope(nextScope)
        panel._worldScope = nextScope
        if ns.db and ns.db.settings then
            ns.db.settings.altsWorldScope = nextScope
        end
        panel:Refresh(true)
        if ns.UI and ns.UI.QueueRefresh then
            ns.UI:QueueRefresh(false)
        end
    end

    local thisWorldLbl = (curLabel and curLabel ~= "")
        and L["This World (%s)"]:format(curLabel)
        or L["This World Only"]
    root:CreateRadio(thisWorldLbl, function()
        return curScope == "pool"
    end, function()
        SetScope("pool")
    end)

    -- Add each distinct world/ruleset dynamically ONLY when at least 1 character record exists for it.
    if #recordedWorlds > 1 then
        for _, w in ipairs(recordedWorlds) do
            if (w.totalCount or w.count or 0) > 0 then
                local wKey = w.scopeKey
                local wLbl = string.format("%s (%d)", w.displayLabel, w.count)
                root:CreateRadio(wLbl, function()
                    return curScope == wKey
                end, function()
                    SetScope(wKey)
                end)
            end
        end
    end

    local worldNames = {}
    for _, w in ipairs(recordedWorlds) do
        worldNames[#worldNames + 1] = w.displayLabel
    end
    local allWorldsLbl = (#worldNames > 1)
        and L["All Recorded Worlds (%s)"]:format(table.concat(worldNames, " + "))
        or L["All Worlds"]
    root:CreateRadio(allWorldsLbl, function()
        return curScope == "all"
    end, function()
        SetScope("all")
    end)

    if #recordedWorlds <= 1 then
        root:CreateTitle("|cff8b949e" .. L["Log in once on a character in PvE, RP PvE, or RP PvP to unlock its world filter here."] .. "|r")
    end
end

function AltUI.CycleWorldScope(panel)
    local order = { "pool" }
    local recordedWorlds = (Store and Store.GetRecordedAltWorlds and Store:GetRecordedAltWorlds()) or {}
    if #recordedWorlds > 1 then
        for _, w in ipairs(recordedWorlds) do
            if (w.count or 0) > 0 then
                order[#order + 1] = w.scopeKey
            end
        end
    end
    order[#order + 1] = "all"
    local cur = AltUI.NormalizeWorldScope(panel._worldScope)
    local nextIdx = 1
    for i, s in ipairs(order) do
        if s == cur then
            nextIdx = (i % #order) + 1
            break
        end
    end
    panel._worldScope = order[nextIdx]
    if ns.db and ns.db.settings then
        ns.db.settings.altsWorldScope = panel._worldScope
    end
    panel:Refresh(true)
    if ns.UI and ns.UI.QueueRefresh then
        ns.UI:QueueRefresh(false)
    end
end

function AltUI.AcquireGridCell(row, colIdx, onEnterFn, onLeaveFn, onClickFn)
    row._cells = row._cells or {}
    local cell = row._cells[colIdx]
    if cell then
        return cell
    end
    cell = CreateFrame("Button", nil, row, "BackdropTemplate")
    cell:SetSize(34, 34)
    cell._scNoStone = true
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Theme:ApplyBackdrop(cell, "inset")

    local tex = cell:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cell.icon = tex

    local hl = cell:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 2, -2)
    hl:SetPoint("BOTTOMRIGHT", -2, 2)
    hl:SetColorTexture(1, 0.92, 0.65, 0.16)
    hl:SetBlendMode("ADD")

    local eqLbl = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    eqLbl:SetPoint("TOPLEFT", 3, -2)
    eqLbl:SetText("|cffffd200E|r")
    eqLbl:Hide()
    cell.eqLbl = eqLbl

    local countLbl = cell:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    countLbl:SetPoint("BOTTOMRIGHT", -2, 2)
    countLbl:SetJustifyH("RIGHT")
    cell.countLbl = countLbl

    cell:SetScript("OnEnter", onEnterFn)
    cell:SetScript("OnLeave", onLeaveFn)
    cell:SetScript("OnClick", onClickFn)
    cell:Hide()
    row._cells[colIdx] = cell
    return cell
end

function AltUI.OpenScopeMenu(panel, selfBtn, getSelectedAltFn, renderItemsFn)
    local recordedWorlds = (Store and Store.GetRecordedAltWorlds and Store:GetRecordedAltWorlds()) or {}
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["All Alts"])
            root:CreateRadio(L["This Alt"], function()
                return not panel._allAltsScope
            end, function()
                panel._allAltsScope = false
                renderItemsFn(getSelectedAltFn(), true)
            end)
            root:CreateRadio(L["All Alts (This World)"], function()
    return panel._allAltsScope == true and AltUI.NormalizeWorldScope(panel._itemsWorldScope) == "pool"
            end, function()
                panel._allAltsScope = true
                panel._itemsWorldScope = "pool"
                renderItemsFn(getSelectedAltFn(), true)
            end)
            if #recordedWorlds > 1 then
                for _, w in ipairs(recordedWorlds) do
                    if (w.count or 0) > 0 then
                        local wKey = w.scopeKey
                        local wLbl = L["All Alts (%s)"]:format(w.displayLabel)
                        root:CreateRadio(wLbl, function()
    return panel._allAltsScope == true and AltUI.NormalizeWorldScope(panel._itemsWorldScope) == wKey
                        end, function()
                            panel._allAltsScope = true
                            panel._itemsWorldScope = wKey
                            renderItemsFn(getSelectedAltFn(), true)
                        end)
                    end
                end
            end
            root:CreateRadio(L["All Alts (All Worlds)"], function()
    return panel._allAltsScope == true and panel._itemsWorldScope == "all"
            end, function()
                panel._allAltsScope = true
                panel._itemsWorldScope = "all"
                renderItemsFn(getSelectedAltFn(), true)
            end)
            root:CreateDivider()
            root:CreateCheckbox(L["Include Opposite Faction"], function()
    return panel._includeOppositeFaction == true
            end, function()
                panel._includeOppositeFaction = not panel._includeOppositeFaction
                panel._allAltsScope = true
                renderItemsFn(getSelectedAltFn(), true)
            end)
        end)
    else
        if not panel._allAltsScope then
            panel._allAltsScope = true
            panel._itemsWorldScope = "pool"
        elseif panel._itemsWorldScope ~= "all" then
            panel._itemsWorldScope = "all"
        else
            panel._allAltsScope = false
            panel._itemsWorldScope = "pool"
        end
        renderItemsFn(getSelectedAltFn(), true)
    end
end

function AltUI.OpenWorldSortMenu(panel, selfBtn, sortModes, fallbackStep)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(selfBtn, function(_, root)
            root:CreateTitle(L["World / Ruleset"])
            AltUI.PopulateWorldScopeMenu(root, panel)
            root:CreateDivider()
            root:CreateTitle(L["Sort Alts"])
            for _, m in ipairs(sortModes) do
                local id = m.id
                root:CreateRadio(m.label, function()
    return panel._sortBy == id
                end, function()
                    panel._sortBy = id
                    panel:Refresh(true)
                end)
            end
        end)
    elseif type(fallbackStep) == "function" then
        fallbackStep()
    end
end

local function FormatShortProfList(alt, compactMode)
    if type(alt and alt.professions) ~= "table" then return "-" end
    local parts = {}
    for _, pr in ipairs(alt.professions) do
        if pr and pr.name and pr.isPrimary then
            local pName = tostring(pr.name)
            if compactMode and #pName > 5 then
                pName = pName:sub(1, 4) .. "."
            end
            parts[#parts + 1] = ("%s %d"):format(pName, tonumber(pr.rank) or 0)
        end
    end
    return #parts > 0 and table.concat(parts, compactMode and "/" or " · ") or "-"
end

local function ComputeMatrixColBounds(rw, compact)
    local p1 = compact and 0.34 or 0.33
    local p2 = compact and 0.22 or 0.24
    local p3 = compact and 0.22 or 0.26
    local w1 = math.floor(rw * p1 + 0.5)
    local w2 = math.floor(rw * p2 + 0.5)
    local w3 = math.floor(rw * p3 + 0.5)
    local w4 = math.max(54, rw - w1 - w2 - w3)
    return { 0, w1, w1 + w2, w1 + w2 + w3, rw }, { w1, w2, w3, w4 }
end

function AltUI.CreateAccountMatrixPane(panel, subArea, AddHelpFn, openAltActionMenuFn, sortModes)
    local frame = CreateFrame("Frame", nil, subArea)
    frame:SetAllPoints()
    frame:Hide()

    local topBar = CreateFrame("Frame", nil, frame)
    topBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    topBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    topBar:SetHeight(26)

    local backBtn = Theme:CreateButton(topBar, 66, 22, "< " .. L["Alts"], "default")
    Theme:AutoFitButton(backBtn, 56, 10, 96)
    backBtn:SetPoint("LEFT", topBar, "LEFT", 0, 0)
    backBtn:SetScript("OnClick", function()
        panel._narrowTabPicked = true
        panel._subTab = "alts"
        panel:Refresh(true)
    end)
    backBtn:Hide()

    local helpBtn = AddHelpFn(
        topBar, topBar,
        L["Help: Account Summary Matrix"],
        L["Compares every character across level, live estimated rested XP, professions, ready craft cooldowns, free bag slots, pending mail, lockouts, reputations, marks, and gold at a glance. Characters marked [Deleted] are excluded from totals."],
        L["Click any column header to sort, toggle the pocket-watch icon for Resets & Reputations, click a row to inspect that character, or right-click for Armory / mark deleted / remove."],
        "RIGHT", "RIGHT", -2, 0
    )

    local matrixMode = "overview" -- "overview" | "resets"

    local modeBtn = Theme:CreateButton(topBar, 24, 20, "", "default")
    Theme:ConfigureIconButton(modeBtn, 24, 20, "Interface\\Icons\\INV_Misc_PocketWatch_01", {
        size = 16,
        toggle = true,
        active = false,
        activeColor = { 1.0, 0.82, 0.12 },
        tooltipFn = function()
            return (matrixMode == "resets") and L["View: Resets, Reputations & Marks"] or L["View: Level, Professions & Gold"],
                L["Click to toggle between Overview (XP/Profs/Gold) and Account Resets & Reputations Checklist."]
        end,
    })
    modeBtn:SetPoint("RIGHT", helpBtn or topBar, helpBtn and "LEFT" or "RIGHT", -4, 0)

    local sortBtn = Theme:CreateButton(topBar, 24, 20, "", "default")
    Theme:ConfigureIconButton(sortBtn, 24, 20, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", {
        size = 16,
        toggle = true,
        active = (panel._sortBy ~= "recent"),
        activeColor = { 0.35, 0.78, 1.0 },
        tooltipFn = function()
            local sortLbl = L["Sort: Recent"]
            for _, sm in ipairs(sortModes or {}) do
                if sm.id == panel._sortBy then
                    sortLbl = sm.label
                    break
                end
            end
            return sortLbl
        end,
    })
    sortBtn:SetPoint("RIGHT", modeBtn, "LEFT", -4, 0)
    sortBtn:SetScript("OnClick", function(selfBtn)
        AltUI.OpenWorldSortMenu(panel, selfBtn, sortModes or {})
    end)

    local titleLbl = topBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleLbl:SetPoint("LEFT", topBar, "LEFT", 4, 0)
    titleLbl:SetPoint("RIGHT", sortBtn, "LEFT", -6, 0)
    titleLbl:SetJustifyH("LEFT")
    titleLbl:SetWordWrap(false)
    titleLbl:SetTextColor(1.0, 0.82, 0.0)

    local kpiBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    kpiBar:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", 0, -2)
    kpiBar:SetPoint("TOPRIGHT", topBar, "BOTTOMRIGHT", 0, -2)
    kpiBar:SetHeight(24)
    kpiBar._scNoStone = true
    Theme:ApplyBackdrop(kpiBar, "surface")
    kpiBar:EnableMouse(true)
    kpiBar:SetScript("OnEnter", function(selfBar)
        ShowGoldBreakdownTooltip(selfBar, panel._worldScope)
    end)
    kpiBar:SetScript("OnLeave", function(selfBar)
        if GameTooltip and GameTooltip:IsOwned(selfBar) then GameTooltip:Hide() end
    end)

    local kpiLeft = kpiBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    kpiLeft:SetPoint("LEFT", kpiBar, "LEFT", 8, 0)
    kpiLeft:SetJustifyH("LEFT")
    kpiLeft:SetWordWrap(false)

    local kpiRight = kpiBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    kpiRight:SetPoint("RIGHT", kpiBar, "RIGHT", -8, 0)
    kpiRight:SetPoint("LEFT", kpiLeft, "RIGHT", 6, 0)
    kpiRight:SetJustifyH("RIGHT")
    kpiRight:SetWordWrap(false)

    local colHeader = CreateFrame("Frame", nil, frame)
    colHeader:SetHeight(20)
    local colHdrBg = colHeader:CreateTexture(nil, "BACKGROUND", nil, -4)
    colHdrBg:SetAllPoints()
    colHdrBg:SetTexture(WHITE8X8)
    colHdrBg:SetVertexColor(0.14, 0.11, 0.08, 1.0)
    local colHdrLine = colHeader:CreateTexture(nil, "ARTWORK", nil, 1)
    colHdrLine:SetHeight(1)
    colHdrLine:SetPoint("BOTTOMLEFT", colHeader, "BOTTOMLEFT", 0, 0)
    colHdrLine:SetPoint("BOTTOMRIGHT", colHeader, "BOTTOMRIGHT", 0, 0)
    colHdrLine:SetTexture(WHITE8X8)
    colHdrLine:SetVertexColor(0.68, 0.54, 0.24, 0.85)

    local colSpecs = {
        { id = "char", title = L["Character"],   align = "LEFT",  sortId = "level",  altSortId = "name",   resetSortId = "level" },
        { id = "xp",   title = L["Experience"],  align = "LEFT",  sortId = "rested",                       resetSortId = "lockouts" },
        { id = "prof", title = L["Professions"], align = "LEFT",  sortId = "mail",   altSortId = "recent", resetSortId = "reps" },
        { id = "gold", title = L["Gold"],        align = "RIGHT", sortId = "gold",                         resetSortId = "marks" },
    }
    local colBtns, colHdrDivs = {}, {}
    for ci, sp in ipairs(colSpecs) do
        local cb = CreateFrame("Button", nil, colHeader)
        cb:SetHeight(20)
        local hl = cb:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1.0, 0.82, 0.25, 0.12)
        cb.lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cb.lbl:SetPoint("LEFT", cb, "LEFT", 5, 0)
        cb.lbl:SetPoint("RIGHT", cb, "RIGHT", -5, 0)
        cb.lbl:SetJustifyH(sp.align)
        cb.lbl:SetWordWrap(false)
        cb._spec = sp
        cb:SetScript("OnClick", function()
            local effSort = (matrixMode == "resets" and sp.resetSortId) or sp.sortId
            local effAlt = (matrixMode == "resets" and sp.id == "char") and sp.altSortId or ((matrixMode ~= "resets") and sp.altSortId or nil)
            if effAlt and panel._sortBy == effSort then
                panel._sortBy = effAlt
            else
                panel._sortBy = effSort
            end
            panel:Refresh(true)
        end)
        colBtns[ci] = cb
        if ci > 1 then
            local dv = colHeader:CreateTexture(nil, "ARTWORK", nil, 2)
            dv:SetSize(1, 14)
            colHdrDivs[ci - 1] = dv
        end
    end

    local matrixState = { totalMoney = 0, compact = false, listW = 308 }

    local function LayoutRowCols(row, rw)
        local compact = (rw < 450)
        if row._lastColW == rw and row._lastColCompact == compact then
            return
        end
        row._lastColW = rw
        row._lastColCompact = compact
        local bounds = ComputeMatrixColBounds(rw, compact)
        for di = 1, 3 do
            local dv = row.colDivs[di]
            if dv then
                dv:ClearAllPoints()
                dv:SetPoint("TOPLEFT", row, "TOPLEFT", bounds[di + 1], -5)
                dv:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", bounds[di + 1], 5)
            end
        end
        row.classIcon:ClearAllPoints()
        row.classIcon:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.col1Top:ClearAllPoints()
        row.col1Top:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 5, 2)
        row.col1Top:SetPoint("RIGHT", row, "LEFT", bounds[2] - 4, 0)
        row.col1Bot:ClearAllPoints()
        row.col1Bot:SetPoint("BOTTOMLEFT", row.classIcon, "BOTTOMRIGHT", 5, -2)
        row.col1Bot:SetPoint("RIGHT", row, "LEFT", bounds[2] - 4, 0)

        row.xpBarBg:ClearAllPoints()
        row.xpBarBg:SetPoint("TOPLEFT", row, "TOPLEFT", bounds[2] + 5, -8)
        row.xpBarBg:SetPoint("RIGHT", row, "LEFT", bounds[3] - 5, 0)
        row.xpBarBg:SetHeight(12)
        row._c2x = bounds[2] + 5
        row._c2w = math.max(40, bounds[3] - bounds[2] - 9)
        row.col2Bot:ClearAllPoints()
        row.col2Bot:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", bounds[2] + 5, 6)
        row.col2Bot:SetPoint("RIGHT", row, "LEFT", bounds[3] - 4, 0)

        row.col3Top:ClearAllPoints()
        row.col3Top:SetPoint("TOPLEFT", row, "TOPLEFT", bounds[3] + 5, -7)
        row.col3Top:SetPoint("RIGHT", row, "LEFT", bounds[4] - 4, 0)
        row.col3Bot:ClearAllPoints()
        row.col3Bot:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", bounds[3] + 5, 6)
        row.col3Bot:SetPoint("RIGHT", row, "LEFT", bounds[4] - 4, 0)

        row.col4Top:ClearAllPoints()
        row.col4Top:SetPoint("TOPLEFT", row, "TOPLEFT", bounds[4] + 3, -7)
        row.col4Top:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.col4Bot:ClearAllPoints()
        row.col4Bot:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", bounds[4] + 3, 6)
        row.col4Bot:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    end

    local scroll = Theme:CreateScrollList(frame, 48, function(rowParent, _, rowHeight)
        local row = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
        row:SetHeight(rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1.0, 0.82, 0.25, 0.12)

        row.statusBar = row:CreateTexture(nil, "ARTWORK", nil, 2)
        row.statusBar:SetWidth(3)
        row.statusBar:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -4)
        row.statusBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 1, 4)

        row.colDivs = {}
        for di = 1, 3 do
            local dv = row:CreateTexture(nil, "ARTWORK", nil, 1)
            dv:SetWidth(1)
            dv:SetColorTexture(0.65, 0.54, 0.30, 0.16)
            row.colDivs[di] = dv
        end

        row.classIcon = row:CreateTexture(nil, "ARTWORK", nil, 2)
        row.classIcon:SetSize(18, 18)
        row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")

        row.col1Top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.col1Top:SetJustifyH("LEFT")
        row.col1Top:SetWordWrap(false)

        row.col1Bot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.col1Bot:SetJustifyH("LEFT")
        row.col1Bot:SetWordWrap(false)

        row.xpBarBg = CreateFrame("Frame", nil, row)
        row.xpBarBg.tex = row.xpBarBg:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.xpBarBg.tex:SetAllPoints()
        row.xpBarBg.tex:SetColorTexture(0.04, 0.04, 0.05, 0.90)
        row.xpBarRest = row.xpBarBg:CreateTexture(nil, "BORDER", nil, 1)
        row.xpBarRest:SetPoint("TOPLEFT", 0, 0)
        row.xpBarRest:SetPoint("BOTTOMLEFT", 0, 0)
        row.xpBarRest:SetColorTexture(0.24, 0.56, 0.96, 0.52)
        row.xpBarFill = row.xpBarBg:CreateTexture(nil, "ARTWORK", nil, 1)
        row.xpBarFill:SetPoint("TOPLEFT", 0, 0)
        row.xpBarFill:SetPoint("BOTTOMLEFT", 0, 0)
        row.col2Top = row.xpBarBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.col2Top:SetAllPoints()
        row.col2Top:SetJustifyH("CENTER")
        row.col2Top:SetJustifyV("MIDDLE")
        row.col2Top:SetWordWrap(false)

        row.col2Bot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.col2Bot:SetJustifyH("LEFT")
        row.col2Bot:SetWordWrap(false)

        row.col3Top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.col3Top:SetJustifyH("LEFT")
        row.col3Top:SetWordWrap(false)

        row.col3Bot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.col3Bot:SetJustifyH("LEFT")
        row.col3Bot:SetWordWrap(false)

        row.col4Top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.col4Top:SetJustifyH("RIGHT")
        row.col4Top:SetWordWrap(false)

        row.col4Bot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.col4Bot:SetJustifyH("RIGHT")
        row.col4Bot:SetWordWrap(false)

        row:SetScript("OnEnter", function(selfRow) ShowAltTooltip(selfRow, selfRow._alt) end)
        row:SetScript("OnLeave", function(selfRow)
            if GameTooltip and GameTooltip:IsOwned(selfRow) then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(selfRow, button)
            local alt = selfRow._alt
            if not alt then return end
            if button == "RightButton" then
                openAltActionMenuFn(selfRow, alt)
                return
            end
            panel._userPickedAlt = true
            panel._selectedKey = alt.key
            panel._narrowTabPicked = true
            panel._subTab = "overview"
            panel:Refresh(true)
        end)
        return row
    end, function(row, alt, _, pal)
        row._alt = alt
        local rw = math.floor((row.GetWidth and row:GetWidth()) or 0)
        if rw < 180 then rw = matrixState.listW or 308 end
        LayoutRowCols(row, rw)
        local compact = (rw < 450)
        local curKey = CurrentAltKey()
        local isCurrent = (alt.key == curKey)
        local isSelected = (alt.key == panel._selectedKey)
        local isDeleted = (alt.deleted == true)

        if isSelected then
            Theme:ApplyBackdrop(row, "surface", pal)
            row.statusBar:SetColorTexture(1.0, 0.82, 0.12, 1.0)
        elseif isDeleted then
            row.statusBar:SetColorTexture(0.85, 0.25, 0.25, 0.72)
        elseif isCurrent then
            row.statusBar:SetColorTexture(0.24, 0.86, 0.46, 0.95)
        else
            row.statusBar:SetColorTexture(0.55, 0.44, 0.22, 0.35)
        end

        local coords = alt.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[alt.classFile]
        if coords then
            row.classIcon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
            if row.classIcon.SetDesaturated then row.classIcon:SetDesaturated(isDeleted) end
            row.classIcon:SetAlpha(isDeleted and 0.55 or 1.0)
            row.classIcon:Show()
        else
            if row.classIcon.SetDesaturated then row.classIcon:SetDesaturated(false) end
            row.classIcon:SetAlpha(1.0)
            row.classIcon:Hide()
        end
        local fac = alt.faction or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(alt.fullName or alt.name or alt.key))
        local facIco = (fac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 11)) or ""
        local hex = isDeleted and "|cff8d98a6" or Compat.ClassHex(alt.classFile)
        local disp = alt.fullName or alt.name or alt.key or "?"
        local lvl = tonumber(alt.level) or 0
        local wBadge = FormatAltWorldBadge(alt, panel._worldScope == "all")
        local delBadge = isDeleted and (" |cfff54747[" .. L["Deleted"] .. "]|r") or ""
        row.col1Top:SetText(("%s%s%s|r%s"):format(facIco, hex, disp, delBadge))

        local lvlCol = isDeleted and "|cff8d98a6" or ((lvl >= 60) and "|cff3fb950" or "|cffd8dde6")
        local ilvlTag = (not compact and alt.itemLevel and alt.itemLevel > 0) and (" · iLvl " .. math.floor(alt.itemLevel)) or ""
        local curTag = isCurrent and (" |cff3fb950[" .. L["Current"] .. "]|r") or wBadge
        row.col1Bot:SetText(lvlCol .. L["Lv %d"]:format(lvl) .. "|r" .. ilvlTag .. curTag)

        -- Col 2..4: Overview vs Resets & Reputations checklist
        local lockCount = (ns.Alts and ns.Alts.GetLockouts) and #ns.Alts:GetLockouts(alt) or 0
        local hasReadyCraft = (ns.Alts and ns.Alts.HasReadyCraftCooldown and ns.Alts:HasReadyCraftCooldown(alt)) == true
        local hasMail, ageDays = false, 0
        if ns.Alts and ns.Alts.GetMailStatus then
            hasMail, ageDays = ns.Alts:GetMailStatus(alt)
        end
        if matrixMode == "resets" then
            row.xpBarBg:Hide()
            row.col2Top:SetParent(row)
            row.col2Top:ClearAllPoints()
            row.col2Top:SetPoint("TOPLEFT", row, "TOPLEFT", row._c2x or 100, -7)
            row.col2Top:SetWidth(row._c2w or 70)
            row.col2Top:SetJustifyH("LEFT")
            row.col2Top:SetText((lockCount > 0) and ("|cffff9b3d" .. ((lockCount == 1) and L["1 lockout"] or L["%d lockouts"]:format(lockCount)) .. "|r") or ("|cff3fb950" .. L["No lockouts"] .. "|r"))
            row.col2Bot:SetText(hasReadyCraft and ("|cff3fb950" .. L["Craft Ready"] .. "|r") or ("|cff8d98a6" .. L["No ready CD"] .. "|r"))

            local reps = (ns.Alts and ns.Alts.GetReputations) and ns.Alts:GetReputations(alt) or {}
            local topRep = reps[1]
            if topRep then
                local stLbl = (ns.Alts and ns.Alts.GetStandingLabel) and ns.Alts:GetStandingLabel(topRep.standing) or ""
                row.col3Top:SetText("|cff7ee787" .. tostring(topRep.name) .. "|r")
                row.col3Bot:SetText("|cff9da7b5" .. stLbl .. " (" .. tostring(#reps) .. ")|r")
            else
                row.col3Top:SetText("|cff8d98a6-|r")
                row.col3Bot:SetText("|cff8d98a6" .. L["No rep cached"] .. "|r")
            end

            local marks = (ns.Alts and ns.Alts.GetMarks) and ns.Alts:GetMarks(alt) or {}
            local totMarks = 0
            for _, mk in ipairs(marks) do
                totMarks = totMarks + (tonumber(mk.count) or 0)
            end
            row.col4Top:SetText((totMarks > 0) and ("|cffffd24d" .. ((totMarks == 1) and L["1 mark"] or L["%d marks"]:format(totMarks)) .. "|r") or "|cff8d98a60|r")
            if hasMail then
                row.col4Bot:SetText("|cffffb833" .. L["Mailbox"] .. (ageDays >= 15 and (" " .. ageDays .. "d") or "") .. "|r")
            else
                local dPct = tonumber(alt.durabilityPct)
                row.col4Bot:SetText(dPct and ("|cff9da7b5" .. math.floor(dPct + 0.5) .. "% " .. L["Dur."] .. "|r") or "|cff6e7681-|r")
            end
            return
        end

        row.xpBarBg:Show()
        row.col2Top:SetParent(row.xpBarBg)
        row.col2Top:ClearAllPoints()
        row.col2Top:SetAllPoints()
        row.col2Top:SetJustifyH("CENTER")

        -- Col 2: Visual Mini XP/Rested Progress Bar + Lockouts or Activity
        local barW = math.max(36, math.floor((row._c2w or row.xpBarBg:GetWidth() or 60) + 0.5))
        if lvl >= 60 then
            row.xpBarFill:SetColorTexture(0.22, 0.72, 0.38, 0.85)
            row.xpBarFill:SetWidth(barW)
            row.xpBarRest:Hide()
            row.col2Top:SetText(compact and L["Lv %d"]:format(60) or L["Max Level"])
        else
            local xpVal = tonumber(alt.xp) or 0
            local xpMax = math.max(1, tonumber(alt.xpMax) or 1)
            local rawXpFrac = math.max(0, math.min(1, xpVal / xpMax))
            local xpPct = math.floor(rawXpFrac * 100 + 0.5)
            local xpFrac = math.max(0.02, rawXpFrac)
            local restPct = (not isDeleted and ResolveAltRestedInfo(alt)) or 0
            row.xpBarFill:SetColorTexture(0.56, 0.32, 0.86, 0.90)
            row.xpBarFill:SetWidth(math.max(2, math.floor(barW * xpFrac)))
            if restPct > 0 then
                local combFrac = math.min(1, rawXpFrac + (restPct / 100))
                row.xpBarRest:SetWidth(math.max(2, math.floor(barW * combFrac)))
                row.xpBarRest:Show()
                row.col2Top:SetText(("%d%% +%d%%"):format(xpPct, restPct))
            else
                row.xpBarRest:Hide()
                row.col2Top:SetText(("%d%%"):format(xpPct))
            end
        end
        if isDeleted then
            row.col2Bot:SetText("|cfff54747" .. L["Not on account"] .. "|r")
        elseif lockCount > 0 then
            row.col2Bot:SetText("|cffff9b3d" .. ((lockCount == 1) and L["1 lockout"] or L["%d lockouts"]:format(lockCount)) .. "|r")
        else
            local seenStr = isCurrent and ("|cff3fb950" .. L["Current"] .. "|r") or Compat.FormatRelativeTime(alt.lastActive, L)
            local locOrTime = (not compact and alt.zone and alt.zone ~= "") and alt.zone or seenStr
            row.col2Bot:SetText("|cff8d98a6" .. locOrTime .. "|r")
        end

        -- Col 3: Professions + Craft Cooldown + Free Bags + Mail
        local profStr = FormatShortProfList(alt, compact)
        if not isDeleted and hasReadyCraft then
            profStr = (profStr ~= "-" and (profStr .. " ") or "") .. "|cff3fb950[" .. L["Ready"] .. "]|r"
        end
        row.col3Top:SetText(profStr)

        local bagFree = tonumber(alt.bagFree) or 0
        local bagCol = (bagFree <= 1 and (alt.bagTotal or 0) > 0) and "|cfff54747" or ((bagFree <= 5 and (alt.bagTotal or 0) > 0) and "|cffffb833" or "|cff9da7b5")
        local bagPart = bagCol .. L["%d free"]:format(bagFree) .. "|r"
        if hasMail then
            local mCol = (ageDays >= 15) and "|cfff54747" or "|cffffd24d"
            bagPart = bagPart .. " " .. mCol .. "[" .. L["Mailbox"] .. (ageDays >= 15 and (" " .. ageDays .. "d") or "") .. "]|r"
        end
        row.col3Bot:SetText(bagPart)

        -- Col 4: Gold + % share
        if isDeleted then
            row.col4Top:SetText("|cff8d98a6" .. Compat.FormatMoney(alt.money or 0) .. "|r")
            row.col4Bot:SetText("|cff8d98a6" .. L["Excluded"] .. "|r")
        else
            row.col4Top:SetText(Compat.FormatMoney(alt.money or 0))
            local pct = (matrixState.totalMoney > 0) and math.floor(((tonumber(alt.money) or 0) / matrixState.totalMoney) * 100 + 0.5) or 0
            row.col4Bot:SetText((matrixState.totalMoney > 0) and ("|cffffd24d" .. pct .. "%|r") or "")
        end
    end)

    colHeader:SetPoint("TOPLEFT", kpiBar, "BOTTOMLEFT", 3, -3)
    colHeader:SetPoint("TOPRIGHT", kpiBar, "BOTTOMRIGHT", -13, -3)
    scroll.container:ClearAllPoints()
    scroll.container:SetPoint("TOPLEFT", kpiBar, "BOTTOMLEFT", 0, -24)
    scroll.container:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)

    local function UpdateColHeadersAndTheme()
        local p = Theme:GetPalette()
        local isBlizz = Theme:IsBlizzard(p)
        local isNative = (p and p.key == "native")
        if isBlizz then
            colHdrBg:SetVertexColor(0.11, 0.10, 0.09, 1.0)
            colHdrLine:SetVertexColor(0.68, 0.56, 0.28, 0.85)
        elseif isNative then
            colHdrBg:SetVertexColor(0.16, 0.13, 0.09, 1.0)
            colHdrLine:SetVertexColor(0.78, 0.62, 0.24, 0.90)
        else
            colHdrBg:SetVertexColor(0.09, 0.11, 0.15, 1.0)
            colHdrLine:SetVertexColor(0.30, 0.62, 0.95, 0.65)
        end
        if titleLbl and p then
            local gc = p.textGold or p.accent or { 1.0, 0.82, 0.0 }
            titleLbl:SetTextColor(gc[1], gc[2], gc[3])
        end
        local hdrW = math.max(260, math.floor((colHeader:GetWidth() or (frame:GetWidth() or 320) - 16) + 0.5))
        local hdrChanged = (matrixState.lastHdrW == nil) or (math.abs(matrixState.lastHdrW - hdrW) >= 2)
        matrixState.lastHdrW = hdrW
        local compact = (hdrW < 450)
        matrixState.listW = hdrW
        matrixState.compact = compact
        local bounds, widths = ComputeMatrixColBounds(hdrW, compact)
        for ci, cb in ipairs(colBtns) do
            cb:ClearAllPoints()
            cb:SetPoint("TOPLEFT", colHeader, "TOPLEFT", bounds[ci], 0)
            cb:SetWidth(widths[ci])
            local sp = cb._spec
            local hdrTitle = sp.title
            if matrixMode == "resets" then
                if sp.id == "xp" then hdrTitle = L["Resets"]
                elseif sp.id == "prof" then hdrTitle = L["Reputations"]
                elseif sp.id == "gold" then hdrTitle = L["Marks"]
                end
            end
            local effSort = (matrixMode == "resets" and sp.resetSortId) or sp.sortId
            local effAlt = (matrixMode == "resets" and sp.id == "char") and sp.altSortId or ((matrixMode ~= "resets") and sp.altSortId or nil)
            local isActive = (panel._sortBy == effSort) or (effAlt ~= nil and panel._sortBy == effAlt)
            local arrow = isActive and " v" or ""
            cb.lbl:SetText(hdrTitle .. arrow)
            if isActive then
                if isBlizz then
                    cb.lbl:SetTextColor(1.0, 0.85, 0.22)
                else
                    local ac = (p and p.accentBorder) or { 0.35, 0.78, 1.0 }
                    cb.lbl:SetTextColor(ac[1], ac[2], ac[3])
                end
            else
                local tc = (p and p.textMuted) or { 0.78, 0.80, 0.84 }
                cb.lbl:SetTextColor(tc[1], tc[2], tc[3])
            end
            if ci > 1 and colHdrDivs[ci - 1] then
                colHdrDivs[ci - 1]:ClearAllPoints()
                colHdrDivs[ci - 1]:SetPoint("LEFT", colHeader, "LEFT", bounds[ci], 0)
                if isBlizz then
                    colHdrDivs[ci - 1]:SetColorTexture(0.70, 0.56, 0.28, 0.35)
                else
                    colHdrDivs[ci - 1]:SetColorTexture(0.30, 0.62, 0.95, 0.32)
                end
            end
        end
        return hdrChanged
    end

    colHeader:HookScript("OnSizeChanged", function()
        local w = math.floor((colHeader:GetWidth() or 0) + 0.5)
        if w >= 260 and ((matrixState.lastHdrW == nil) or (math.abs(matrixState.lastHdrW - w) >= 2)) then
            if UpdateColHeadersAndTheme() and panel.Refresh then
                panel:Refresh(false)
            end
        end
    end)

    return {
        frame = frame,
        scroll = scroll,
        summaryLbl = titleLbl,
        backBtn = backBtn,
        helpBtn = helpBtn,
        RefreshTheme = function()
            Theme:StyleButton(backBtn, "default")
            Theme:StyleButton(modeBtn, "default")
            Theme:StyleButton(sortBtn, "default")
            Theme:SetIconToggle(modeBtn, matrixMode == "resets", { 1.0, 0.82, 0.12 })
            Theme:SetIconToggle(sortBtn, panel._sortBy ~= "recent", { 0.35, 0.78, 1.0 })
            Theme:ApplyBackdrop(kpiBar, "surface")
            if helpBtn and helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
            UpdateColHeadersAndTheme()
            scroll:RefreshTheme()
        end,
        Render = function(list, isNarrow, resetScroll)
            if not modeBtn._scClickWired then
                modeBtn._scClickWired = true
                modeBtn:SetScript("OnClick", function()
                    matrixMode = (matrixMode == "resets") and "overview" or "resets"
                    Theme:SetIconToggle(modeBtn, matrixMode == "resets", { 1.0, 0.82, 0.12 })
                    panel:Refresh(false)
                end)
            end
            Theme:SetIconToggle(modeBtn, matrixMode == "resets", { 1.0, 0.82, 0.12 })
            backBtn:SetShown(isNarrow)
            titleLbl:ClearAllPoints()
            if isNarrow then
                titleLbl:SetPoint("LEFT", backBtn, "RIGHT", 6, 0)
            else
                titleLbl:SetPoint("LEFT", topBar, "LEFT", 4, 0)
            end
            titleLbl:SetPoint("RIGHT", sortBtn, "LEFT", -6, 0)
            local activeCnt, totMoney, totFree, maxRestedCnt, readyCraftCnt = 0, 0, 0, 0, 0
            for _, alt in ipairs(list) do
                if type(alt) == "table" and not alt.deleted then
                    activeCnt = activeCnt + 1
                    totMoney = totMoney + (tonumber(alt.money) or 0)
                    totFree = totFree + (tonumber(alt.bagFree) or 0)
                    if (tonumber(alt.level) or 0) < 60 and ResolveAltRestedInfo(alt) >= 100 then
                        maxRestedCnt = maxRestedCnt + 1
                    end
                    if ns.Alts and ns.Alts.HasReadyCraftCooldown and ns.Alts:HasReadyCraftCooldown(alt) then
                        readyCraftCnt = readyCraftCnt + 1
                    end
                end
            end
            titleLbl:SetText(("%s (%d)"):format(matrixMode == "resets" and L["Resets & Reputations"] or L["Account Matrix"], activeCnt))

            Theme:SetIconToggle(sortBtn, panel._sortBy ~= "recent", { 0.35, 0.78, 1.0 })
            matrixState.totalMoney = totMoney
            local scopeArg = AltUI.NormalizeWorldScope(panel._worldScope)
            local kpiMoney = (Store and Store.GetTotalAltsGold and Store:GetTotalAltsGold(scopeArg, true)) or totMoney
            kpiLeft:SetText("|cffffd200" .. Compat.FormatMoney(kpiMoney) .. "|r")

            local rParts = { L["Bags Free: %d"]:format(totFree) }
            if maxRestedCnt > 0 then
                rParts[#rParts + 1] = "|cff58a6ff" .. L["Rested 100%%+: %d"]:format(maxRestedCnt) .. "|r"
            end
            if readyCraftCnt > 0 then
                rParts[#rParts + 1] = "|cff3fb950" .. L["Crafts Ready: %d"]:format(readyCraftCnt) .. "|r"
            end
            kpiRight:SetText(table.concat(rParts, " · "))

            UpdateColHeadersAndTheme()
            scroll:SetData(list, L["No characters recorded yet."], resetScroll)
        end,
    }
end

function SocialPanels:CreateAltsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel:Hide()
    panel._bagSource = "all" -- "all" | "equip" | "bags" | "bank"
    panel._itemCategory = "all" -- "all" | "equip" | "consumable" | "trade" | "other"
    panel._minQuality = 0
    panel._allAltsScope = false
    panel._includeOppositeFaction = false
    panel._itemsWorldScope = AltUI.NormalizeWorldScope(ns.db and ns.db.settings and ns.db.settings.altsWorldScope)
    panel._worldScope = AltUI.NormalizeWorldScope(ns.db and ns.db.settings and ns.db.settings.altsWorldScope)
    panel._viewMode = "grid" -- "grid" | "list"
    panel._sortBy = "recent" -- "recent" | "gold" | "level" | "rested" | "mail" | "name"
    panel._subTab = "overview" -- "alts" (narrow only) | "overview" | "items" | "gear" | "account"
    panel._narrowTabPicked = false
    panel._selectedKey = CurrentAltKey()
    panel._userPickedAlt = false

    local SORT_MODES = {
        { id = "recent", label = L["Sort: Recent"] },
        { id = "gold", label = L["Sort: Gold"] },
        { id = "level", label = L["Sort: Level"] },
        { id = "rested", label = L["Sort: Rested"] },
        { id = "mail", label = L["Sort: Mail"] },
        { id = "name", label = L["Sort: Name"] },
    }

    local function GetSortLabel(modeId)
        for _, m in ipairs(SORT_MODES) do
            if m.id == modeId then return m.label end
        end
        return L["Sort: Recent"]
    end

    local function GetSelectedAlt()
        local myKey = CurrentAltKey()
        local list = GetSortedAltsList(panel._sortBy, panel._worldScope)
        local preferred, fallback
        for _, rec in ipairs(list) do
            if rec.key == panel._selectedKey then
                return rec, list
            end
            if rec.key == myKey then
                preferred = rec
            elseif not fallback then
                fallback = rec
            end
        end
        local chosen = preferred or fallback
        if chosen then
            panel._selectedKey = chosen.key
        end
        return chosen, list
    end

    local function IsNarrowLayout()
        local w = math.floor((panel:GetWidth() or 560) + 0.5)
        return w < 580, w
    end

    local function OpenAltActionMenu(anchor, altData)
        if not altData then return end
        local function CopyArmory()
            local url = ns.Alts and ns.Alts:GetArmoryURL(altData)
            if url and ns.UI and ns.UI.OpenCopyModal then
                ns.UI:OpenCopyModal(url, L["Web Armory Link"], L["Blizzard's addon sandbox prohibits external internet requests. Copy this link to open your Web Armory in a browser:"])
            end
        end
        local function SelectSubTab(subId)
            panel._userPickedAlt = true
            panel._selectedKey = altData.key
            panel._narrowTabPicked = true
            panel._subTab = subId
            panel:Refresh(true)
        end
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(anchor, function(_, root)
                local hex = altData.deleted and "|cff8d98a6" or Compat.ClassHex(altData.classFile)
                local delTitleTag = altData.deleted and (" |cfff54747[" .. L["Deleted"] .. "]|r") or ""
                root:CreateTitle(hex .. (altData.fullName or altData.name or altData.key) .. "|r" .. delTitleTag)
                root:CreateButton(L["Inspect Character"], function() SelectSubTab("overview") end)
                root:CreateButton(L["Items"], function() SelectSubTab("items") end)
                root:CreateButton(L["Gear"], function() SelectSubTab("gear") end)
                root:CreateButton(L["Account Matrix"], function()
                    panel._narrowTabPicked = true
                    panel._subTab = "account"
                    panel:Refresh(true)
                end)
                root:CreateDivider()
                root:CreateButton(L["Web Armory Link"], CopyArmory)
                if ns.Alts and ns.Alts.VerifyAccountAltsExistence then
                    root:CreateButton(L["Recheck Deleted Alts"], function()
                        ns.Alts:VerifyAccountAltsExistence({ force = true, verbose = true })
                        panel:Refresh(false)
                    end)
                end
                if altData.key ~= CurrentAltKey() then
                    if altData.deleted then
                        root:CreateButton("|cff3fb950" .. L["Restore as Active"] .. "|r", function()
                            if ns.Alts and ns.Alts.SetAltDeleted then
                                ns.Alts:SetAltDeleted(altData.key, false, "manual")
                            end
                            panel:Refresh(false)
                        end)
                    else
                        root:CreateButton("|cffffb833" .. L["Mark as Deleted"] .. "|r", function()
                            if ns.Alts and ns.Alts.SetAltDeleted then
                                ns.Alts:SetAltDeleted(altData.key, true, "manual")
                            end
                            panel:Refresh(false)
                        end)
                    end
                    root:CreateButton("|cfff54747" .. L["Remove Alt"] .. "|r", function()
                        OpenAltRemoveModal(altData, function()
                            panel._userPickedAlt = false
                            panel._selectedKey = CurrentAltKey()
                            panel:Refresh(true)
                        end)
                    end)
                end
            end)
        else
            SelectSubTab("overview")
        end
    end

    -- Narrow Top Character Bar (clears CharacterFrame portrait & Settings/Update buttons)
    panel._dirty = true
    local topBar = CreateFrame("Frame", nil, panel)
    topBar:SetHeight(24)
    panel.topBar = topBar

    local charBtn = Theme:CreateButton(topBar, 168, 22, "...", "default")
    charBtn:SetPoint("LEFT", 0, 0)
    charBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Help: Select Character & Armory"], 1, 0.9, 0.55, true)
        GameTooltip:AddLine(L["Click to pick any saved character on this server or copy their Web Armory profile URL."], 0.85, 0.88, 0.94, true)
        GameTooltip:Show()
    end)
    charBtn:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)

    local charHelpBtn = AddHelp(
        topBar,
        topBar,
        L["Help: Select Character & Armory"],
        L["Switches between your recorded characters and WoW Forever worlds (PvP / PvE) to inspect overview stats, gear, items, recipes, and gold. Deleted same-faction characters are tagged [Deleted] and excluded from totals."],
        L["Select any character or click the map icon beside it to switch worlds, use the sub-tabs below for Alts, Overview, Items, Gear, and Account Matrix, or open Armory / Recheck Deleted Alts / Remove inside the character menu."],
        "RIGHT",
        "RIGHT",
        -2,
        0
    )

    panel._worldBtn = Theme:CreateButton(topBar, 24, 22, "", "default")
    Theme:ConfigureIconButton(panel._worldBtn, 24, 22, "Interface\\Icons\\INV_Misc_Map_01", {
        size = 16,
        toggle = true,
        active = (AltUI.NormalizeWorldScope(panel._worldScope) ~= "pool"),
        activeColor = { 0.35, 0.78, 1.0 },
    })
    panel._worldBtn:SetPoint("LEFT", charBtn, "RIGHT", 6, 0)
    panel._worldBtn:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["World / Ruleset"])
                AltUI.PopulateWorldScopeMenu(root, panel)
            end)
        else
            AltUI.CycleWorldScope(panel)
        end
    end)
    panel._worldBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local curW = AltUI.GetWorldScopeLabel(panel._worldScope)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["World / Ruleset"], 1, 0.9, 0.55, true)
        GameTooltip:AddLine(L["Show characters from this realm ruleset only or include other WoW Forever worlds (PvP / PvE)."] .. " (" .. tostring(curW) .. ")", 0.85, 0.88, 0.94, true)
        GameTooltip:AddLine(L["Log in once on a character in PvE, RP PvE, or RP PvP to unlock its world filter here."], 0.68, 0.82, 0.96, true)
        GameTooltip:Show()
    end)
    panel._worldBtn:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)

    -- Narrow Sub-Tab Strip (Alts | Overview | Items | Gear | Account)
    local narrowTabBar = CreateFrame("Frame", nil, panel)
    narrowTabBar:SetHeight(24)
    narrowTabBar:Hide()

    local btnNarrowAlts = Theme:CreateButton(narrowTabBar, 70, 22, L["Alts"], "tab")
    local btnNarrowOverview = Theme:CreateButton(narrowTabBar, 82, 22, L["Overview"], "tab")
    local btnNarrowItems = Theme:CreateButton(narrowTabBar, 66, 22, L["Items"], "tab")
    local btnNarrowGear = Theme:CreateButton(narrowTabBar, 76, 22, L["Gear"], "tab")
    local btnNarrowAccount = Theme:CreateButton(narrowTabBar, 82, 22, L["Account"], "tab")
    for _, nb in ipairs({ btnNarrowAlts, btnNarrowOverview, btnNarrowItems, btnNarrowGear, btnNarrowAccount }) do
        if nb.SetClipsChildren then nb:SetClipsChildren(true) end
    end

    -- Left Column: All Account Alts Roster + Gold Vault Footer
    local rosterPane = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    Theme:ApplyBackdrop(rosterPane, "surface")
    panel._rosterPane = rosterPane

    local rosterHeader = CreateFrame("Frame", nil, rosterPane)
    rosterHeader:SetPoint("TOPLEFT", rosterPane, "TOPLEFT", 2, -2)
    rosterHeader:SetPoint("TOPRIGHT", rosterPane, "TOPRIGHT", -2, -2)
    rosterHeader:SetHeight(24)

    local rosterHdrLine = rosterHeader:CreateTexture(nil, "ARTWORK", nil, 1)
    rosterHdrLine:SetHeight(1)
    rosterHdrLine:SetPoint("BOTTOMLEFT", rosterHeader, "BOTTOMLEFT", 4, 0)
    rosterHdrLine:SetPoint("BOTTOMRIGHT", rosterHeader, "BOTTOMRIGHT", -4, 0)
    rosterHdrLine:SetTexture(WHITE8X8)
    rosterHdrLine:SetVertexColor(0.45, 0.40, 0.30, 0.42)

    local rosterSortBtn = Theme:CreateButton(rosterHeader, 24, 20, "", "default")
    Theme:ConfigureIconButton(rosterSortBtn, 24, 20, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", {
        size = 17,
        toggle = true,
        active = (panel._sortBy ~= "recent"),
        activeColor = { 0.35, 0.78, 1.0 },
        tooltipFn = function()
            return GetSortLabel(panel._sortBy)
        end,
    })
    rosterSortBtn:SetPoint("RIGHT", rosterHeader, "RIGHT", -4, 0)

    local rosterAccountBtn = Theme:CreateButton(rosterHeader, 62, 20, L["Account"], "default")
    Theme:AutoFitButton(rosterAccountBtn, 52, 10, 82)
    rosterAccountBtn:SetHeight(20)
    rosterAccountBtn:SetPoint("RIGHT", rosterSortBtn, "LEFT", -4, 0)
    rosterAccountBtn:Hide()

    local rosterTitleLbl = rosterHeader:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rosterTitleLbl:SetPoint("LEFT", rosterHeader, "LEFT", 8, 0)
    rosterTitleLbl:SetPoint("RIGHT", rosterSortBtn, "LEFT", -6, 0)
    rosterTitleLbl:SetJustifyH("LEFT")
    rosterTitleLbl:SetWordWrap(false)

    -- Gold Vault Footer at bottom of Roster Pane
    local goldBar = CreateFrame("Frame", nil, rosterPane)
    goldBar:SetPoint("BOTTOMLEFT", rosterPane, "BOTTOMLEFT", 2, 2)
    goldBar:SetPoint("BOTTOMRIGHT", rosterPane, "BOTTOMRIGHT", -2, 2)
    goldBar:SetHeight(26)
    goldBar:EnableMouse(true)

    local goldBarLine = goldBar:CreateTexture(nil, "ARTWORK", nil, 1)
    goldBarLine:SetHeight(1)
    goldBarLine:SetPoint("TOPLEFT", goldBar, "TOPLEFT", 4, 0)
    goldBarLine:SetPoint("TOPRIGHT", goldBar, "TOPRIGHT", -4, 0)
    goldBarLine:SetTexture(WHITE8X8)
    goldBarLine:SetVertexColor(0.45, 0.40, 0.30, 0.42)

    local goldVaultLbl = goldBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    goldVaultLbl:SetPoint("LEFT", goldBar, "LEFT", 8, 0)
    goldVaultLbl:SetJustifyH("LEFT")
    goldVaultLbl:SetWordWrap(false)

    local goldVaultVal = goldBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    goldVaultVal:SetPoint("RIGHT", goldBar, "RIGHT", -8, 0)
    goldVaultVal:SetJustifyH("RIGHT")
    goldVaultVal:SetWordWrap(false)
    goldVaultLbl:SetPoint("RIGHT", goldVaultVal, "LEFT", -6, 0)

    CreateRosterWorldHintBar(panel, rosterPane, goldBar)

    goldBar:SetScript("OnEnter", function(selfBar)
        ShowGoldBreakdownTooltip(selfBar, panel._worldScope)
    end)
    goldBar:SetScript("OnLeave", function(selfBar)
        if GameTooltip and GameTooltip:IsOwned(selfBar) then GameTooltip:Hide() end
    end)

    local rosterScroll = Theme:CreateScrollList(rosterPane, 58, function(rowParent, _, rowHeight)
        local row = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
        row:SetHeight(rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.94, 0.78, 0.06)

        row.statusBar = row:CreateTexture(nil, "ARTWORK", nil, 2)
        row.statusBar:SetWidth(3)
        row.statusBar:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -4)
        row.statusBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 4)

        row.classIcon = row:CreateTexture(nil, "ARTWORK", nil, 2)
        row.classIcon:SetSize(22, 22)
        row.classIcon:SetPoint("TOPLEFT", row, "TOPLEFT", 9, -6)
        row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")

        row.goldText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
        row.goldText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -6)
        row.goldText:SetJustifyH("RIGHT")
        row.goldText:SetWordWrap(false)

        row.nameText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
        row.nameText:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 7, 1)
        row.nameText:SetPoint("RIGHT", row.goldText, "LEFT", -6, 0)
        row.nameText:SetJustifyH("LEFT")
        row.nameText:SetWordWrap(false)

        row.badgesText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
        row.badgesText:SetPoint("TOPRIGHT", row.goldText, "BOTTOMRIGHT", 0, -2)
        row.badgesText:SetJustifyH("RIGHT")
        row.badgesText:SetWordWrap(false)

        row.zoneText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
        row.zoneText:SetPoint("TOPLEFT", row.nameText, "BOTTOMLEFT", 0, -2)
        row.zoneText:SetPoint("RIGHT", row.badgesText, "LEFT", -6, 0)
        row.zoneText:SetJustifyH("LEFT")
        row.zoneText:SetWordWrap(false)

        row.seenText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
        row.seenText:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 5)
        row.seenText:SetJustifyH("RIGHT")
        row.seenText:SetWordWrap(false)

        row.profText = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
        row.profText:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 10, 5)
        row.profText:SetPoint("RIGHT", row.seenText, "LEFT", -6, 0)
        row.profText:SetJustifyH("LEFT")
        row.profText:SetWordWrap(false)

        row:SetScript("OnClick", function(selfRow, button)
            local alt = selfRow._alt
            if not alt then return end
            if button == "RightButton" then
                OpenAltActionMenu(selfRow, alt)
                return
            end
            panel._userPickedAlt = true
            panel._selectedKey = alt.key
            local narrow = IsNarrowLayout()
            if narrow then
                panel._narrowTabPicked = true
                panel._subTab = "overview"
            end
            panel:Refresh(true)
        end)
        row:SetScript("OnEnter", function(selfRow)
            ShowAltTooltip(selfRow, selfRow._alt)
        end)
        row:SetScript("OnLeave", function(selfRow)
            if GameTooltip and GameTooltip:IsOwned(selfRow) then GameTooltip:Hide() end
        end)

        return row
    end, function(row, alt, _, pal)
        row._alt = alt
        local curKey = CurrentAltKey()
        local isCurrent = (alt.key == curKey)
        local isSelected = (alt.key == panel._selectedKey)
        local isDeleted = (alt.deleted == true)

        if isSelected then
            Theme:ApplyBackdrop(row, "surface", pal)
            row.statusBar:SetColorTexture(1.0, 0.82, 0.12, 1.0)
        elseif isDeleted then
            row.statusBar:SetColorTexture(0.85, 0.25, 0.25, 0.72)
        elseif isCurrent then
            row.statusBar:SetColorTexture(0.24, 0.86, 0.46, 0.95)
        else
            row.statusBar:SetColorTexture(0.55, 0.44, 0.22, 0.35)
        end

        local coords = alt.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[alt.classFile]
        if coords then
            row.classIcon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
            if row.classIcon.SetDesaturated then row.classIcon:SetDesaturated(isDeleted) end
            row.classIcon:SetAlpha(isDeleted and 0.55 or 1.0)
            row.classIcon:Show()
        else
            if row.classIcon.SetDesaturated then row.classIcon:SetDesaturated(false) end
            row.classIcon:SetAlpha(1.0)
            row.classIcon:Hide()
        end

        local fac = alt.faction or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(alt.fullName or alt.name or alt.key))
        local facIco = (fac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
        local hex = isDeleted and "|cff8d98a6" or Compat.ClassHex(alt.classFile)
        local disp = alt.fullName or alt.name or alt.key or "?"
        local lvl = tonumber(alt.level) or 0
        row.nameText:SetText(("%s%s%s|r |cffc6ceda%s|r"):format(facIco, hex, disp, L["Lv %d"]:format(lvl)))
        local moneyStr = Compat.FormatMoney(alt.money or 0)
        row.goldText:SetText(isDeleted and ("|cff8d98a6" .. moneyStr .. "|r") or moneyStr)

        local badgeParts = {}
        if isDeleted then
            badgeParts[#badgeParts + 1] = "|cfff54747[" .. L["Deleted"] .. "]|r"
        else
            if ns.Alts and ns.Alts.GetMailStatus then
                local hasMail, ageDays = ns.Alts:GetMailStatus(alt)
                if hasMail then
                    if ageDays >= 15 then
                        badgeParts[#badgeParts + 1] = ("|cfff54747[%s %dd!]|r"):format(L["Mailbox"], ageDays)
                    else
                        badgeParts[#badgeParts + 1] = "|cffffd24d[" .. L["Mailbox"] .. "]|r"
                    end
                end
            end
            if ns.Alts and ns.Alts.HasReadyCraftCooldown and ns.Alts:HasReadyCraftCooldown(alt) then
                badgeParts[#badgeParts + 1] = "|cff3fb950[" .. L["Craft Ready"] .. "]|r"
            end
            if lvl < 60 then
                local rPct, isEst = ResolveAltRestedInfo(alt)
                if rPct > 0 then
                    local pref = isEst and "~" or ""
                    badgeParts[#badgeParts + 1] = (rPct >= 148)
                        and ("|cff58a6ff[" .. L["150% MAX"] .. "]|r")
                        or ("|cff58a6ff[" .. pref .. rPct .. "%]|r")
                end
            end
            local bagCap = alt.bagTotal or 0
            local bagFree = tonumber(alt.bagFree) or 0
            if bagCap > 0 and bagFree <= 3 then
                local bCol = (bagFree <= 1) and "|cfff54747" or "|cffff9b3d"
                badgeParts[#badgeParts + 1] = bCol .. "[" .. L["%d free"]:format(bagFree) .. "]|r"
            end
        end
        row.badgesText:SetText(table.concat(badgeParts, " "))

        local zoneStr = (alt.zone and alt.zone ~= "") and alt.zone or ((alt.guild and alt.guild ~= "") and ("<" .. alt.guild .. ">") or "-")
        local wBadge = FormatAltWorldBadge(alt, AltUI.NormalizeWorldScope(panel._worldScope) ~= "pool")
        if wBadge ~= "" then
            zoneStr = wBadge:gsub("^%s+", "") .. " " .. zoneStr
        end
        row.zoneText:SetText(zoneStr)
        row.zoneText:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])

        local profParts = {}
        if type(alt.professions) == "table" then
            for _, pr in ipairs(alt.professions) do
                if pr and pr.name and pr.isPrimary then
                    profParts[#profParts + 1] = ("%s %d"):format(pr.name, pr.rank or 0)
                end
            end
        end
        row.profText:SetText(#profParts > 0 and table.concat(profParts, " · ") or L["No professions learned"])

        local lockCount = (not isDeleted and ns.Alts and ns.Alts.GetLockouts) and #ns.Alts:GetLockouts(alt) or 0
        local rightFoot
        if isDeleted then
            rightFoot = "|cfff54747" .. L["Not on account"] .. "|r"
        else
            rightFoot = isCurrent and ("|cff3fb950" .. L["Current"] .. "|r") or Compat.FormatRelativeTime(alt.lastActive, L)
            if lockCount > 0 then
                rightFoot = ("|cffff9b3d%s|r · %s"):format((lockCount == 1) and L["1 lockout"] or L["%d lockouts"]:format(lockCount), rightFoot)
            end
        end
        row.seenText:SetText(rightFoot)
    end)
    rosterScroll.container:ClearAllPoints()
    rosterScroll.container:SetPoint("TOPLEFT", rosterHeader, "BOTTOMLEFT", 2, -2)
    rosterScroll.container:SetPoint("BOTTOMRIGHT", goldBar, "TOPRIGHT", -2, 2)

    -- Right Column: Inspector Pane (Header + Sub-Tabs + Overview / Items / Gear)
    local inspectorPane = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    Theme:ApplyBackdrop(inspectorPane, "surface")
    panel._inspectorPane = inspectorPane

    local charHeader = CreateFrame("Frame", nil, inspectorPane)
    charHeader:SetPoint("TOPLEFT", inspectorPane, "TOPLEFT", 2, -2)
    charHeader:SetPoint("TOPRIGHT", inspectorPane, "TOPRIGHT", -2, -2)
    charHeader:SetHeight(38)

    local charHdrLine = charHeader:CreateTexture(nil, "ARTWORK", nil, 1)
    charHdrLine:SetHeight(1)
    charHdrLine:SetPoint("BOTTOMLEFT", charHeader, "BOTTOMLEFT", 4, 0)
    charHdrLine:SetPoint("BOTTOMRIGHT", charHeader, "BOTTOMRIGHT", -4, 0)
    charHdrLine:SetTexture(WHITE8X8)
    charHdrLine:SetVertexColor(0.45, 0.40, 0.30, 0.42)

    local charIcon = charHeader:CreateTexture(nil, "ARTWORK", nil, 2)
    charIcon:SetSize(26, 26)
    charIcon:SetPoint("LEFT", charHeader, "LEFT", 8, 0)
    charIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")

    local headerHelpBtn = AddHelp(
        charHeader,
        charHeader,
        L["Help: Character Inspector & Actions"],
        L["Displays the selected character's full profile and character management actions. Same-faction deleted characters are detected automatically, badged [Deleted], and excluded from gold and Mailbox totals."],
        L["Click 'Actions' to view Armory, mark/restore a deleted character, or remove an offline alt; switch between 'Overview', 'Items', 'Gear', and 'Account' below."],
        "RIGHT",
        "RIGHT",
        -6,
        0,
        {
            target = charHeader,
            steps = {
                {
                    title = L["Alts Roster & Gold Vault"],
                    tag = "1/4 · " .. L["Alts"],
                    text = L["Select any alt on the left or hover the bottom bar for total gold. Characters marked [Deleted] stay listed at the bottom without adding to your gold."],
                    target = function()
                        if rosterPane and rosterPane:IsShown() then
                            return rosterPane
                        end
                        return narrowTabBar:IsShown() and narrowTabBar or charHeader
                    end,
                },
                {
                    title = L["Help: Character Inspector & Actions"],
                    tag = "2/4 · " .. L["Character"],
                    text = L["Shows level, zone, and Armory, deleted status toggle, or removal via Actions."],
                    target = function()
                        return (charHeader and charHeader:IsShown() and charHeader) or inspectorPane
                    end,
                },
                {
                    title = L["Help: Alt Items & Account Search"],
                    tag = "3/4 · " .. L["Items"],
                    text = L["Type to search, click the bag icon to filter source/category/rarity (including Recipes), click the people icon to switch single-alt vs all-alts & world/faction scope, Shift+Click to link, Ctrl+Click to preview, or Right-Click for actions."],
                    target = function()
                        return (panel._itemsFrame and panel._itemsFrame:IsShown() and panel._itemsToolbar) or (panel._wideTabBar and panel._wideTabBar:IsShown() and panel._wideTabBar) or narrowTabBar
                    end,
                },
                {
                    title = L["Overview, Items, Gear & Account Matrix"],
                    tag = "4/4 · " .. L["Account"],
                    text = L["Browse Overview, Items across bags/bank, Gear, and Account Matrix."],
                    target = function()
                        return (inspectorPane and inspectorPane:IsShown() and inspectorPane) or (narrowTabBar and narrowTabBar:IsShown() and narrowTabBar) or panel
                    end,
                },
            },
        }
    )
    panel._scHelpBtn = headerHelpBtn

    local btnActions = Theme:CreateButton(charHeader, 76, 22, L["Actions"] .. "  v", "default")
    Theme:AutoFitButton(btnActions, 64, 12, 108)
    btnActions:SetPoint("RIGHT", headerHelpBtn or charHeader, headerHelpBtn and "LEFT" or "RIGHT", -4, 0)

    local charTitleLbl = charHeader:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    charTitleLbl:SetPoint("TOPLEFT", charIcon, "TOPRIGHT", 8, -1)
    charTitleLbl:SetPoint("RIGHT", btnActions, "LEFT", -8, 0)
    charTitleLbl:SetJustifyH("LEFT")
    charTitleLbl:SetWordWrap(false)

    local charSubLbl = charHeader:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    charSubLbl:SetPoint("BOTTOMLEFT", charIcon, "BOTTOMRIGHT", 8, 1)
    charSubLbl:SetPoint("RIGHT", btnActions, "LEFT", -8, 0)
    charSubLbl:SetJustifyH("LEFT")
    charSubLbl:SetWordWrap(false)
    AltUI.AttachHeaderTooltip(charHeader, panel)

    -- Wide Sub-Tabs Bar (Overview | Items | Gear | Account)
    local wideTabBar = CreateFrame("Frame", nil, inspectorPane)
    panel._wideTabBar = wideTabBar
    wideTabBar:SetPoint("TOPLEFT", charHeader, "BOTTOMLEFT", 4, -4)
    wideTabBar:SetPoint("TOPRIGHT", charHeader, "BOTTOMRIGHT", -4, -4)
    wideTabBar:SetHeight(26)

    local btnWideOverview = Theme:CreateButton(wideTabBar, 82, 22, L["Overview"], "tab")
    Theme:AutoFitButton(btnWideOverview, 68, 12, 108)
    btnWideOverview:SetPoint("LEFT", wideTabBar, "LEFT", 2, 0)

    local btnWideItems = Theme:CreateButton(wideTabBar, 74, 22, L["Items"], "tab")
    Theme:AutoFitButton(btnWideItems, 60, 12, 98)
    btnWideItems:SetPoint("LEFT", btnWideOverview, "RIGHT", 4, 0)

    local btnWideGear = Theme:CreateButton(wideTabBar, 80, 22, L["Gear"], "tab")
    Theme:AutoFitButton(btnWideGear, 64, 12, 108)
    btnWideGear:SetPoint("LEFT", btnWideItems, "RIGHT", 4, 0)

    local btnWideAccount = Theme:CreateButton(wideTabBar, 74, 22, L["Account"], "tab")
    Theme:AutoFitButton(btnWideAccount, 60, 12, 98)
    btnWideAccount:SetPoint("LEFT", btnWideGear, "RIGHT", 4, 0)

    local wideSummaryLbl = wideTabBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    wideSummaryLbl:SetPoint("LEFT", btnWideAccount, "RIGHT", 8, 0)
    wideSummaryLbl:SetPoint("RIGHT", wideTabBar, "RIGHT", -4, 0)
    wideSummaryLbl:SetJustifyH("RIGHT")
    wideSummaryLbl:SetWordWrap(false)

    local wideTabLine = wideTabBar:CreateTexture(nil, "ARTWORK", nil, 1)
    wideTabLine:SetHeight(1)
    wideTabLine:SetPoint("BOTTOMLEFT", wideTabBar, "BOTTOMLEFT", 0, 0)
    wideTabLine:SetPoint("BOTTOMRIGHT", wideTabBar, "BOTTOMRIGHT", 0, 0)
    wideTabLine:SetTexture(WHITE8X8)
    wideTabLine:SetVertexColor(0.45, 0.40, 0.30, 0.35)

    local subArea = CreateFrame("Frame", nil, inspectorPane)
    subArea:SetPoint("TOPLEFT", wideTabBar, "BOTTOMLEFT", 0, -4)
    subArea:SetPoint("BOTTOMRIGHT", inspectorPane, "BOTTOMRIGHT", -4, 4)

    -- ========================================================================
    -- Sub-View 1: Overview (Rich Character Dossier with Bars, Profs, Lockouts)
    -- ========================================================================
    local overviewFrame = CreateFrame("Frame", nil, subArea)
    overviewFrame:SetAllPoints()

    local overviewScroll = CreateFrame("ScrollFrame", nil, overviewFrame)
    overviewScroll:SetPoint("TOPLEFT", 2, -2)
    overviewScroll:SetPoint("BOTTOMRIGHT", -2, 2)
    overviewScroll:SetClipsChildren(true)
    overviewScroll:EnableMouseWheel(true)

    local overviewContent = CreateFrame("Frame", nil, overviewScroll)
    overviewContent:SetPoint("TOPLEFT", 0, 0)
    overviewContent:SetSize(300, 200)
    overviewScroll:SetScrollChild(overviewContent)

    local overviewRows, overviewBars, overviewIconRows, overviewSeps = {}, {}, {}, {}
    local overviewMaxScroll = 0
    local syncOverviewScrollUI, refreshOverviewThumb = AltUI.CreateOverviewScrollbar(overviewFrame, overviewScroll)
    local accountMatrix = AltUI.CreateAccountMatrixPane(panel, subArea, AddHelp, OpenAltActionMenu, SORT_MODES)

    local function UpdateOverviewScrollBounds()
        local vpH = math.floor((overviewScroll:GetHeight() or 0) + 0.5)
        local contentH = math.floor((overviewContent:GetHeight() or 0) + 0.5)
        overviewMaxScroll = math.max(0, contentH - vpH)
        local cur = overviewScroll:GetVerticalScroll() or 0
        if cur > overviewMaxScroll then
            overviewScroll:SetVerticalScroll(overviewMaxScroll)
        end
        syncOverviewScrollUI(overviewMaxScroll)
        local vpW = math.floor((overviewScroll:GetWidth() or 300) + 0.5)
        if vpW > 60 and math.abs((overviewContent:GetWidth() or 0) - vpW) >= 1 then
            overviewContent:SetWidth(vpW)
        end
    end

    overviewScroll:SetScript("OnMouseWheel", function(selfScroll, delta)
        if overviewMaxScroll <= 0 then return end
        local cur = selfScroll:GetVerticalScroll() or 0
        local nxt = math.max(0, math.min(overviewMaxScroll, cur - delta * 24))
        selfScroll:SetVerticalScroll(nxt)
        syncOverviewScrollUI(overviewMaxScroll)
    end)
    overviewScroll:SetScript("OnSizeChanged", UpdateOverviewScrollBounds)

    local function AcquireOverviewRow(idx)
        if not overviewRows[idx] then
            local row = CreateFrame("Frame", nil, overviewContent)
            row:SetHeight(18)
            row:EnableMouse(true)
            local lLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -1)
            lLbl:SetJustifyH("LEFT")
            lLbl:SetWordWrap(false)
            local rLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            rLbl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -1)
            rLbl:SetJustifyH("RIGHT")
            rLbl:SetWordWrap(false)
            row.left = lLbl
            row.right = rLbl
            row:SetScript("OnEnter", function(selfRow)
                if not GameTooltip then return end
                local lt, rt = selfRow._leftFull or "", selfRow._rightFull or ""
                if lt == "" and rt == "" then return end
                GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                if rt ~= "" then
                    GameTooltip:AddDoubleLine(lt, rt, 0.85, 0.88, 0.94, 1.0, 1.0, 1.0)
                else
                    GameTooltip:AddLine(lt, 1.0, 0.85, 0.25, true)
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(selfRow)
                if GameTooltip and GameTooltip:IsOwned(selfRow) then GameTooltip:Hide() end
            end)
            overviewRows[idx] = row
        end
        return overviewRows[idx]
    end

    local function AcquireOverviewIconRow(idx)
        if not overviewIconRows[idx] then
            local row = CreateFrame("Frame", nil, overviewContent)
            row:SetHeight(20)
            row:EnableMouse(true)
            local ico = row:CreateTexture(nil, "ARTWORK")
            ico:SetSize(16, 16)
            ico:SetPoint("LEFT", row, "LEFT", 6, 0)
            ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local rLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            rLbl:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            rLbl:SetJustifyH("RIGHT")
            rLbl:SetWordWrap(false)
            local lLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lLbl:SetPoint("LEFT", ico, "RIGHT", 6, 0)
            lLbl:SetPoint("RIGHT", rLbl, "LEFT", -8, 0)
            lLbl:SetJustifyH("LEFT")
            lLbl:SetWordWrap(false)
            row.icon = ico
            row.left = lLbl
            row.right = rLbl
            row:SetScript("OnEnter", function(selfRow)
                if not GameTooltip then return end
                local lt, rt = selfRow._leftFull or "", selfRow._rightFull or ""
                if lt == "" and rt == "" then return end
                GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddDoubleLine(lt, rt, 0.90, 0.92, 0.96, 1.0, 1.0, 1.0)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(selfRow)
                if GameTooltip and GameTooltip:IsOwned(selfRow) then GameTooltip:Hide() end
            end)
            overviewIconRows[idx] = row
        end
        return overviewIconRows[idx]
    end

    local function AcquireOverviewBar(idx)
        if not overviewBars[idx] then
            local bar = CreateFrame("Frame", nil, overviewContent, "BackdropTemplate")
            bar:SetHeight(18)
            Theme:ApplyBackdrop(bar, "inset")
            local fill = bar:CreateTexture(nil, "ARTWORK", nil, 1)
            fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -2)
            fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 2, 2)
            fill:SetTexture(WHITE8X8)
            local subFill = bar:CreateTexture(nil, "ARTWORK", nil, 0)
            subFill:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -2)
            subFill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 2, 2)
            subFill:SetTexture(WHITE8X8)
            subFill:Hide()
            local lbl = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", bar, "LEFT", 6, 0)
            lbl:SetPoint("RIGHT", bar, "RIGHT", -6, 0)
            lbl:SetJustifyH("CENTER")
            lbl:SetWordWrap(false)
            bar.fill = fill
            bar.subFill = subFill
            bar.label = lbl
            overviewBars[idx] = bar
        end
        return overviewBars[idx]
    end

    local function AcquireOverviewSep(idx)
        if not overviewSeps[idx] then
            local sep = overviewContent:CreateTexture(nil, "ARTWORK", nil, 1)
            sep:SetHeight(1)
            sep:SetTexture(WHITE8X8)
            sep:SetVertexColor(0.55, 0.44, 0.20, 0.45)
            overviewSeps[idx] = sep
        end
        return overviewSeps[idx]
    end

    local function RenderOverview(altData, resetScroll)
        if not altData then
            panel._overviewSigKey = nil
            panel._overviewRenderedAt = nil
            for i = 1, #overviewRows do overviewRows[i]:Hide() end
            for i = 1, #overviewBars do overviewBars[i]:Hide() end
            for i = 1, #overviewIconRows do overviewIconRows[i]:Hide() end
            for i = 1, #overviewSeps do overviewSeps[i]:Hide() end
            overviewContent:SetHeight(24)
            UpdateOverviewScrollBounds()
            return
        end

        local cw = math.max(220, (overviewScroll:GetWidth() or 320) - 4)
        local nowOverview = (GetTime and GetTime()) or 0
        local scopeSig = AltUI.NormalizeWorldScope(panel._worldScope)
        local palKey = (Theme and Theme.GetPalette and Theme:GetPalette().key) or "dark"
        local instSt = (ns.Group and ns.Group.GetHourlyInstanceStatus) and ns.Group:GetHourlyInstanceStatus() or nil
        local facGoldCheck = (Store and Store.GetTotalAltsGold and Store:GetTotalAltsGold(scopeSig, altData.faction or true)) or (tonumber(altData.money) or 0)
        local ovSig = tostring(altData.key or "") .. ":" .. tostring(altData.fullName or "") .. ":" .. tostring(altData.lastActive or 0)
            .. ":" .. tostring(math.floor(cw + 0.5)) .. ":" .. tostring(scopeSig) .. ":" .. tostring(palKey)
            .. ":" .. tostring(altData.level or 0) .. ":" .. tostring(altData.itemLevel or 0)
            .. ":" .. (altData.hasMail and "1" or "0") .. ":" .. tostring(altData.guild or "")
            .. ":" .. tostring(altData.zone or "") .. ":" .. tostring(altData.bindLocation or "")
            .. ":" .. tostring(altData.bankUpdatedAt or 0) .. ":" .. tostring(altData.bankTotal or 0)
            .. ":" .. tostring(altData.xp or 0) .. ":" .. tostring(altData.rested or 0)
            .. ":" .. tostring(altData.bagFree or 0) .. ":" .. tostring(altData.bagTotal or 0)
            .. ":" .. tostring(altData.money or 0) .. ":" .. tostring(facGoldCheck)
            .. ":" .. tostring(type(altData.professions) == "table" and #altData.professions or 0)
            .. ":" .. tostring(type(altData.craftCooldowns) == "table" and #altData.craftCooldowns or 0)
            .. ":" .. tostring(type(altData.lockouts) == "table" and #altData.lockouts or 0)
            .. ":" .. tostring(type(altData.reputations) == "table" and #altData.reputations or 0)
            .. ":" .. tostring(type(altData.marks) == "table" and #altData.marks or 0)
            .. ":" .. tostring(instSt and instSt.used or 0)
            .. ":" .. (altData.deleted and "1" or "0")
        if (not resetScroll)
            and panel._overviewSigKey == ovSig
            and panel._overviewRenderedAt
            and (nowOverview - panel._overviewRenderedAt) < 15
        then
            UpdateOverviewScrollBounds()
            return
        end
        panel._overviewSigKey = ovSig
        panel._overviewRenderedAt = nowOverview

        for i = 1, #overviewRows do overviewRows[i]:Hide() end
        for i = 1, #overviewBars do overviewBars[i]:Hide() end
        for i = 1, #overviewIconRows do overviewIconRows[i]:Hide() end
        for i = 1, #overviewSeps do overviewSeps[i]:Hide() end

        overviewContent:SetWidth(cw)
        local rIdx, bIdx, iIdx, sIdx, yOff = 0, 0, 0, 0, 2

        local function AddLine(leftTxt, rightTxt, lr, lg, lb, rr, rg, rb, stepH)
            rIdx = rIdx + 1
            local row = AcquireOverviewRow(rIdx)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", overviewContent, "TOPLEFT", 0, -yOff)
            row:SetPoint("TOPRIGHT", overviewContent, "TOPRIGHT", 0, -yOff)
            row._leftFull = leftTxt or ""
            row._rightFull = rightTxt or ""
            row.left:SetText(leftTxt or "")
            row.left:SetTextColor(lr or 0.78, lg or 0.80, lb or 0.86)
            row.right:SetText(rightTxt or "")
            row.right:SetTextColor(rr or 1.0, rg or 1.0, rb or 1.0)
            row.left:ClearAllPoints()
            row.left:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -1)
            if rightTxt and rightTxt ~= "" then
                local rightMax = math.floor(cw * 0.62)
                row.right:SetWidth(0)
                local rw = math.min(rightMax, math.ceil(row.right:GetStringWidth() or 60) + 4)
                row.right:SetWidth(math.max(24, rw))
                row.left:SetPoint("RIGHT", row.right, "LEFT", -8, 0)
            else
                row.right:SetWidth(0)
                row.left:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            end
            row:Show()
            yOff = yOff + (stepH or 18)
        end

        local function AddBar(pct, r, g, b, text, subPct, sr, sg, sb)
            bIdx = bIdx + 1
            local bar = AcquireOverviewBar(bIdx)
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", overviewContent, "TOPLEFT", 4, -yOff)
            bar:SetPoint("TOPRIGHT", overviewContent, "TOPRIGHT", -4, -yOff)
            local innerW = math.max(40, cw - 12)
            local clamped = math.max(0, math.min(1, pct or 0))
            if clamped > 0.01 then
                bar.fill:SetWidth(math.max(3, math.floor(innerW * clamped)))
                bar.fill:SetVertexColor(r, g, b, 0.82)
                bar.fill:Show()
            else
                bar.fill:Hide()
            end
            if subPct and subPct > clamped then
                local sClamped = math.max(0, math.min(1, subPct))
                bar.subFill:SetWidth(math.max(3, math.floor(innerW * sClamped)))
                bar.subFill:SetVertexColor(sr or 0.25, sg or 0.55, sb or 0.95, 0.55)
                bar.subFill:Show()
            else
                bar.subFill:Hide()
            end
            bar.label:SetText(text or "")
            bar:Show()
            yOff = yOff + 22
        end

        local function AddIconLine(tex, leftTxt, rightTxt, lr, lg, lb, rr, rg, rb)
            iIdx = iIdx + 1
            local row = AcquireOverviewIconRow(iIdx)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", overviewContent, "TOPLEFT", 0, -yOff)
            row:SetPoint("TOPRIGHT", overviewContent, "TOPRIGHT", 0, -yOff)
            row.icon:SetTexture(tex or 136243)
            row._leftFull = leftTxt or ""
            row._rightFull = rightTxt or ""
            row.left:SetText(leftTxt or "")
            row.left:SetTextColor(lr or 0.90, lg or 0.92, lb or 0.96)
            row.right:SetText(rightTxt or "")
            row.right:SetTextColor(rr or 0.35, rg or 0.92, rb or 0.55)
            row:Show()
            yOff = yOff + 20
        end

        local function AddSep()
            sIdx = sIdx + 1
            local sep = AcquireOverviewSep(sIdx)
            sep:ClearAllPoints()
            sep:SetPoint("TOPLEFT", overviewContent, "TOPLEFT", 4, -(yOff + 3))
            sep:SetPoint("TOPRIGHT", overviewContent, "TOPRIGHT", -4, -(yOff + 3))
            sep:Show()
            yOff = yOff + 8
        end

        -- 0. Deleted Status Banner (when character was removed from account)
        if altData.deleted then
            AddLine("|cfff54747" .. L["Deleted Character"] .. "|r", L["Excluded from gold and mail"], 0.96, 0.36, 0.36, 0.90, 0.65, 0.65, 19)
            AddSep()
        end

        -- 1. Experience / Live Estimated Rested Progress + Item Level
        local lvl = tonumber(altData.level) or 0
        if lvl >= 60 then
            local rightLvl = (altData.itemLevel and altData.itemLevel > 0) and L["Item Level: %d"]:format(math.floor(altData.itemLevel)) or ""
            AddLine(L["Experience"] .. ": |cff3fb950" .. L["Max Level"] .. "|r", rightLvl, 0.85, 0.88, 0.94, 1.0, 0.85, 0.35, 19)
        else
            local xpVal = tonumber(altData.xp) or 0
            local xpMaxVal = math.max(1, tonumber(altData.xpMax) or 1)
            local xpFrac = math.max(0, math.min(1, xpVal / xpMaxVal))
            local xpPct = math.floor(xpFrac * 100 + 0.5)
            local restPct, isEst, etaSec, wasResting = 0, false, nil, false
            if not altData.deleted then
                restPct, isEst, etaSec, wasResting = ResolveAltRestedInfo(altData)
            end
            local restTag = ""
            if restPct > 0 then
                if restPct >= 148 then
                    restTag = " · |cff58a6ff" .. L["150% MAX"] .. "|r"
                elseif isEst then
                    restTag = " · |cff58a6ff+~" .. L["Rested: %d%%"]:format(restPct) .. "|r"
                else
                    restTag = " · |cff58a6ff+" .. L["Rested: %d%%"]:format(restPct) .. "|r"
                end
            end
            local barText = ("%s %d · %d%%%s"):format(L["Level"], lvl, xpPct, restTag)
            local subFrac = (restPct > 0) and math.min(1, xpFrac + (restPct / 100)) or nil
            AddBar(xpFrac, 0.58, 0.34, 0.88, barText, subFrac, 0.25, 0.56, 0.96)
            if (not altData.deleted) and (isEst or (etaSec and etaSec > 60 and restPct < 150)) then
                local restDesc = wasResting and L["Inn/City Rest Estimate"] or L["Outdoors Rest Estimate"]
                local restRight = (etaSec and etaSec > 60 and restPct < 150)
                    and L["MAX in %s"]:format(FormatDurationCompact(etaSec))
                    or ("|cff3fb950" .. L["150% MAX"] .. "|r")
                AddLine(restDesc, restRight, 0.65, 0.72, 0.84, 0.58, 0.82, 1.0, 18)
            end
            if altData.itemLevel and altData.itemLevel > 0 then
                AddLine(L["Item Level"], tostring(math.floor(altData.itemLevel)), 0.75, 0.78, 0.85, 1.0, 0.85, 0.35, 18)
            end
        end

        -- 2. Bags Capacity Bar & Bank Snapshot
        local bagFreeVal = tonumber(altData.bagFree) or 0
        local bagCap = altData.bagTotal or 0
        local bagUsed = math.max(0, bagCap - bagFreeVal)
        local bagFrac = (bagCap > 0) and (bagUsed / bagCap) or 0
        local br, bg, bb = 0.24, 0.72, 0.42
        if bagCap > 0 and bagFreeVal <= 1 then
            br, bg, bb = 0.88, 0.26, 0.26
        elseif bagCap > 0 and bagFreeVal <= 4 then
            br, bg, bb = 0.92, 0.56, 0.20
        end
        AddBar(bagFrac, br, bg, bb, ("%s: %d / %d (%s)"):format(L["Bags"], bagUsed, bagCap, (bagFreeVal == 1) and L["1 free"] or L["%d free"]:format(bagFreeVal)))

        if type(altData.bank) == "table" then
            local bankUsed = math.max(0, (altData.bankTotal or 0) - (altData.bankFree or 0))
            local bankStr = (altData.bankTotal and altData.bankTotal > 0)
                and L["%d / %d slots"]:format(bankUsed, altData.bankTotal)
                or ("%d %s"):format(#altData.bank, (#altData.bank == 1) and L["item"] or L["items"])
            if altData.bankUpdatedAt and altData.bankUpdatedAt > 0 then
                bankStr = bankStr .. " · " .. Compat.FormatRelativeTime(altData.bankUpdatedAt, L)
            end
            AddLine(L["Bank"], bankStr, 0.75, 0.78, 0.85, 0.92, 0.94, 0.96, 18)
        else
            AddLine(L["Bank"], L["Visit a Bank NPC to snapshot bank items."], 0.75, 0.78, 0.85, 0.58, 0.62, 0.68, 18)
        end

        AddSep()

        -- 3. Location, Hearthstone, Supplies, Mail & Gold
        local zoneTxt = (altData.zone and altData.zone ~= "") and altData.zone or "-"
        AddLine(L["Zone"], zoneTxt, 0.75, 0.78, 0.85, 1.0, 1.0, 1.0, 18)

        local bindTxt = (altData.bindLocation and altData.bindLocation ~= "") and altData.bindLocation or "-"
        if ns.Alts and ns.Alts.GetHearthstoneStatus and altData.bindLocation and altData.bindLocation ~= "" then
            local hsReadyAt, hsRem = ns.Alts:GetHearthstoneStatus(altData)
            if hsReadyAt ~= nil then
                if hsRem and hsRem > 1 then
                    bindTxt = bindTxt .. " |cffff9b3d[" .. FormatDurationCompact(hsRem) .. "]|r"
                else
                    bindTxt = bindTxt .. " |cff3fb950[" .. L["Ready"] .. "]|r"
                end
            end
        end
        AddLine(L["Hearthstone"], bindTxt, 0.75, 0.78, 0.85, 0.65, 0.88, 1.0, 18)

        if ns.Alts and ns.Alts.GetClassSuppliesSummary then
            local supStr = ns.Alts:GetClassSuppliesSummary(altData)
            if supStr and supStr ~= "" then
                AddLine(L["Class Supplies"], supStr, 0.75, 0.78, 0.85, 0.78, 0.86, 0.98, 18)
            end
        end

        if ns.Alts and ns.Alts.GetMailStatus then
            local hasMail, ageDays, _, senders = ns.Alts:GetMailStatus(altData)
            if hasMail then
                local tagCol = ageDays >= 15 and "|cfff54747" or "|cffffd24d"
                local mStr = tagCol .. "[" .. L["Pending Mail"] .. "]|r"
                if ageDays > 0 then
                    mStr = mStr .. " " .. L["Detected %dd ago"]:format(ageDays)
                end
                if type(senders) == "table" and #senders > 0 then
                    mStr = mStr .. " · " .. table.concat(senders, ", ")
                end
                AddLine(L["Mailbox"], mStr, 0.75, 0.78, 0.85, 1.0, ageDays >= 15 and 0.45 or 0.82, 0.30, 18)
            end
        end

        local charGoldLabel = altData.fullName or altData.name or "?"
        local myMoney = tonumber(altData.money) or 0
        local charGold = Compat.FormatMoney(myMoney)
        if altData.deleted then
            charGold = "|cff8d98a6" .. charGold .. " (" .. L["Excluded"] .. ")|r"
        end
        AddLine(L["Gold (%s)"]:format(charGoldLabel), charGold, 1.0, 0.84, 0.25, 1.0, 1.0, 1.0, 18)
        local altFac = altData.faction or true
        local scopeArg = AltUI.NormalizeWorldScope(panel._worldScope)
        local facGoldNum = (Store and Store.GetTotalAltsGold and Store:GetTotalAltsGold(scopeArg, altFac)) or myMoney
        local sameFacCount = 0
        for _, rec in ipairs((Store and Store.GetAltsList and Store:GetAltsList(scopeArg)) or {}) do
            if type(rec) == "table" and (altData.faction == nil or rec.faction == altData.faction) then
                sameFacCount = sameFacCount + 1
            end
        end
        if sameFacCount > 1 or facGoldNum > myMoney then
            local facSuffix = (altData.faction == "Alliance" and (" (" .. L["Alliance"] .. ")"))
                or (altData.faction == "Horde" and (" (" .. L["Horde"] .. ")"))
                or ""
            local totHeading
            if scopeArg == "all" then
                totHeading = L["Total Gold (All Worlds)"]
            elseif scopeArg == "pool" then
                totHeading = L["Total Server Gold"]
            else
                totHeading = L["Total Gold (%s)"]:format(AltUI.GetWorldScopeLabel(scopeArg))
            end
            AddLine(totHeading .. facSuffix, Compat.FormatMoney(facGoldNum), 1.0, 0.84, 0.25, 1.0, 1.0, 1.0, 18)
        end

        AddSep()

        -- 4. Professions & Tracked Craft Cooldowns
        AddLine(L["Professions"], "", 1.0, 0.82, 0.0, 1.0, 0.82, 0.0, 18)
        local profs = altData.professions
        if type(profs) == "table" and #profs > 0 then
            local primaryList, secondaryList = {}, {}
            for _, pr in ipairs(profs) do
                if pr and pr.name and pr.name ~= "" then
                    if pr.isPrimary then
                        primaryList[#primaryList + 1] = pr
                    else
                        secondaryList[#secondaryList + 1] = pr
                    end
                end
            end
            local function RenderProfList(plist, isPrim)
                for _, pr in ipairs(plist) do
                    local rank = pr.rank or 0
                    local maxR = pr.maxRank or 0
                    local rankStr = (maxR > 0) and ("%d / %d"):format(rank, maxR) or tostring(rank)
                    local isCap = (maxR > 0 and rank >= maxR)
                    AddIconLine(
                        pr.icon or 136243,
                        pr.name,
                        rankStr,
                        isPrim and 0.94 or 0.80,
                        isPrim and 0.96 or 0.84,
                        isPrim and 1.0 or 0.90,
                        isCap and 0.35 or 1.0,
                        isCap and 0.92 or 0.82,
                        isCap and 0.55 or 0.35
                    )
                end
            end
            RenderProfList(primaryList, true)
            RenderProfList(secondaryList, false)
        else
            AddLine("  " .. L["No professions learned"], "", 0.62, 0.65, 0.70, 0.62, 0.65, 0.70, 18)
        end

        if ns.Alts and ns.Alts.GetCraftCooldowns then
            local cds = ns.Alts:GetCraftCooldowns(altData)
            if #cds > 0 then
                AddLine(L["Craft Cooldowns"], "", 1.0, 0.82, 0.0, 1.0, 0.82, 0.0, 18)
                for _, cd in ipairs(cds) do
                    local lbl = (cd.prof and cd.prof ~= "") and (cd.prof .. ": " .. cd.name) or cd.name
                    if cd.isReady then
                        AddLine("  " .. lbl, "[" .. L["Ready"] .. "]", 0.92, 0.96, 1.0, 0.35, 0.92, 0.55, 18)
                    else
                        AddLine("  " .. lbl, L["Ready in %s"]:format(FormatDurationCompact(cd.remaining)), 0.88, 0.90, 0.95, 1.0, 0.74, 0.36, 18)
                    end
                end
            end
        end

        AddSep()

        -- 5. Account Hourly Instance Cap + Active Dungeon / Raid Lockouts
        if ns.Group and ns.Group.GetHourlyInstanceStatus then
            local st = ns.Group:GetHourlyInstanceStatus()
            local usedH, maxH = st and st.used or 0, st and st.max or 5
            local valTxt = string.format("%d/%d", usedH, maxH)
            if usedH > 0 and (st.nextSlotSecs or 0) > 0 and ns.Clan and ns.Clan.FormatResetDuration then
                valTxt = valTxt .. " · " .. ns.Clan:FormatResetDuration(st.nextSlotSecs)
            end
            local ir = (usedH >= maxH) and 1.0 or ((usedH >= maxH - 1) and 1.0 or 0.35)
            local ig = (usedH >= maxH) and 0.35 or ((usedH >= maxH - 1) and 0.72 or 0.92)
            local ib = (usedH >= maxH) and 0.35 or ((usedH >= maxH - 1) and 0.25 or 0.55)
            AddLine(L["Instance Limit (1h)"], valTxt, 0.75, 0.78, 0.85, ir, ig, ib, 18)
        end
        AddLine(L["Active Lockouts"], "", 1.0, 0.82, 0.0, 1.0, 0.82, 0.0, 18)
        local locks = (ns.Alts and ns.Alts.GetLockouts) and ns.Alts:GetLockouts(altData) or {}
        if #locks > 0 then
            for _, lk in ipairs(locks) do
                local tag = lk.isRaid and ("|cffff8040[" .. L["Raid"] .. "]|r ") or ""
                local diff = (lk.difficultyName and lk.difficultyName ~= "") and (" |cff9da7b5[" .. lk.difficultyName .. "]|r") or ""
                local boss = ((lk.numEncounters or 0) > 0) and (" · " .. lk.encounterProgress .. "/" .. lk.numEncounters .. " " .. L["Bosses"]) or ""
                local leftTxt = tag .. (lk.name or "?") .. diff .. boss
                local rightTxt = L["Resets in"] .. " " .. FormatDurationCompact(lk.reset or 0)
                AddLine("  " .. leftTxt, rightTxt, 0.92, 0.94, 0.98, 1.0, 0.74, 0.36, 18)
            end
        else
            AddLine("  " .. L["No active dungeon or raid lockouts."], "", 0.62, 0.65, 0.70, 0.62, 0.65, 0.70, 18)
        end

        local reps = (ns.Alts and ns.Alts.GetReputations) and ns.Alts:GetReputations(altData) or {}
        if #reps > 0 then
            AddLine(L["Reputations"], "", 1.0, 0.82, 0.0, 1.0, 0.82, 0.0, 18)
            for ri = 1, math.min(#reps, 6) do
                local rep = reps[ri]
                local stLbl = (ns.Alts and ns.Alts.GetStandingLabel) and ns.Alts:GetStandingLabel(rep.standing) or ""
                local prog = (rep.standing == 8) and stLbl or ("%s (%d/%d)"):format(stLbl, rep.cur or 0, rep.max or 1)
                local rr, rg, rb = (rep.standing == 8) and 0.25 or 0.45, (rep.standing == 8) and 0.90 or 0.82, (rep.standing == 8) and 0.45 or 0.98
                AddLine("  " .. (rep.name or "?"), prog, 0.92, 0.94, 0.98, rr, rg, rb, 18)
            end
        end

        local marks = (ns.Alts and ns.Alts.GetMarks) and ns.Alts:GetMarks(altData) or {}
        if #marks > 0 then
            AddLine(L["Marks & Tokens"], "", 1.0, 0.82, 0.0, 1.0, 0.82, 0.0, 18)
            for mi = 1, math.min(#marks, 6) do
                local mk = marks[mi]
                AddLine("  " .. (mk.name or "?"), "x" .. tostring(mk.count or 0), 0.92, 0.94, 0.98, 1.0, 0.84, 0.30, 18)
            end
        end

        overviewContent:SetHeight(math.max(24, yOff + 6))
        if resetScroll then
            overviewScroll:SetVerticalScroll(0)
        end
        UpdateOverviewScrollBounds()
    end

    -- ========================================================================
    -- Sub-View 2: Items (Search + Scope + Filter + Grid/List Toggle)
    -- ========================================================================
    local itemsFrame = CreateFrame("Frame", nil, subArea)
    panel._itemsFrame = itemsFrame
    itemsFrame:SetAllPoints()
    itemsFrame:Hide()

    local itemsToolbar = CreateFrame("Frame", nil, itemsFrame)
    panel._itemsToolbar = itemsToolbar
    itemsToolbar:SetPoint("TOPLEFT", itemsFrame, "TOPLEFT", 2, -2)
    itemsToolbar:SetPoint("TOPRIGHT", itemsFrame, "TOPRIGHT", -2, -2)
    itemsToolbar:SetHeight(24)

    local bagSearch = Theme:CreateEditBox(itemsToolbar, {
        width = 148,
        height = 22,
        placeholder = L["Search items..."],
        clearButton = true,
        searchIcon = true,
    })

    local filterBtn = Theme:CreateButton(itemsToolbar, 24, 22, "", "default")
    Theme:ConfigureIconButton(filterBtn, 24, 22, "Interface\\Icons\\INV_Misc_Bag_08", {
        size = 17,
        toggle = true,
        active = false,
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            return L["Filter Items"] .. ": " .. (filterBtn._scLastLabel or L["All"]), L["Filter by source: All, Equipped, Bags, Bank, or Recipes."]
        end,
    })

    local scopeBtn = Theme:CreateButton(itemsToolbar, 24, 22, "", "default")
    Theme:ConfigureIconButton(scopeBtn, 24, 22, "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", {
        size = 17,
        toggle = true,
        active = (panel._allAltsScope == true),
        activeColor = { 0.35, 0.78, 1.0 },
        tooltipFn = function()
            return scopeBtn._scLastLabel or L["This Alt"], L["Toggle between searching only the selected alt or all saved alts."]
        end,
    })

    local viewModeBtn = Theme:CreateButton(itemsToolbar, 24, 22, "", "default")
    Theme:ConfigureIconButton(viewModeBtn, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
        size = 17,
        toggle = true,
        active = (panel._viewMode == "list"),
        activeColor = { 0.96, 0.76, 0.22 },
        tooltipFn = function()
            local curMode = (panel._viewMode == "list") and L["List"] or L["Grid"]
            return (L["Grid"] .. " / " .. L["List"]) .. ": " .. curMode, L["Click 'Grid' or 'List' to switch item view mode."]
        end,
    })

    local infoLbl = itemsToolbar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    infoLbl:SetHeight(16)
    infoLbl:SetJustifyH("RIGHT")
    infoLbl:SetJustifyV("MIDDLE")
    infoLbl:SetWordWrap(false)

    -- Forward-declared so RenderItems resolves it lexically instead of global nil.
    local RelayoutItemsToolbar

    local itemsCard = CreateFrame("Frame", nil, itemsFrame, "BackdropTemplate")
    itemsCard:SetPoint("TOPLEFT", itemsToolbar, "BOTTOMLEFT", 0, -4)
    itemsCard:SetPoint("BOTTOMRIGHT", itemsFrame, "BOTTOMRIGHT", 0, 0)

    local function TriggerSearchAllAlts(itemName, keepRecipesMode)
        if not itemName or itemName == "" then return end
        panel._allAltsScope = true
        panel._bagSource = keepRecipesMode and "recipes" or "all"
        panel._itemCategory = "all"
        panel._minQuality = 0
        panel._itemsWorldScope = AltUI.NormalizeWorldScope(panel._worldScope)
        if keepRecipesMode then
            panel._viewMode = "list"
        end
        panel._subTab = "items"
        panel._narrowTabPicked = true
        panel._suppressSearchOnce = true
        bagSearch:SetText(itemName)
        panel._suppressSearchOnce = nil
        panel:Refresh(true)
    end

    local function HandleAltItemLeftClick(itemObj)
        if not itemObj then return end
        if IsModifiedClick and IsModifiedClick("DRESSUP") and itemObj.link and DressUpItemLink then
            pcall(DressUpItemLink, itemObj.link)
            return
        end
        if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            if itemObj.link then
                ChatEdit_InsertLink(itemObj.link)
            elseif itemObj.spellID and C_Spell and C_Spell.GetSpellLink then
                local spLink = C_Spell.GetSpellLink(itemObj.spellID)
                if spLink then
                    ChatEdit_InsertLink(spLink)
                end
            end
        end
    end

    local function OnGridCellEnter(selfCell)
        if selfCell._item then
            ShowItemTooltip(selfCell, selfCell._item, selfCell._item._slotId)
        end
    end
    local function OnGridCellLeave(selfCell)
        if GameTooltip and GameTooltip:IsOwned(selfCell) then GameTooltip:Hide() end
    end
    local function OnGridCellClick(selfCell, button)
        if not selfCell._item then return end
        if button == "RightButton" then
            OpenItemContextMenu(selfCell, selfCell._item, TriggerSearchAllAlts)
            return
        end
        HandleAltItemLeftClick(selfCell._item)
    end

    local bagGridScroll = Theme:CreateScrollList(itemsCard, 40, function(rowParent, _, rowHeight)
        local row = CreateFrame("Frame", nil, rowParent)
        row:SetHeight(rowHeight)

        local headerTitle = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        headerTitle:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 8)
        headerTitle:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 8)
        headerTitle:SetJustifyH("LEFT")
        headerTitle:SetWordWrap(false)
        headerTitle:Hide()
        row._headerTitle = headerTitle

        local headerLine = row:CreateTexture(nil, "ARTWORK")
        headerLine:SetHeight(1)
        headerLine:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 4)
        headerLine:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 4)
        headerLine:SetTexture(WHITE8X8)
        headerLine:SetVertexColor(0.55, 0.44, 0.20, 0.75)
        headerLine:Hide()
        row._headerLine = headerLine

        row._cells = {}
        return row
    end, function(row, rowData)
        row._cells = row._cells or {}
        if rowData.isHeader then
            row._headerTitle:SetText(rowData.title or "")
            row._headerTitle:Show()
            row._headerLine:Show()
            AltUI.ConfigureHeaderRow(row, rowData, panel, OpenAltActionMenu)
            for c = 1, #row._cells do
                local cell = row._cells[c]
                if cell then
                    cell._item = nil
                    cell:Hide()
                end
            end
            return
        end

        if row._headerHit then row._headerHit:Hide() end
        row._headerTitle:Hide()
        row._headerLine:Hide()

        local cols = math.max(1, math.min(AltUI.MAX_GRID_COLS or 14, rowData.cols or 7))
        for c = 1, cols do
            local item = rowData.items and rowData.items[c]
            if item then
                local cell = AltUI.AcquireGridCell(row, c, OnGridCellEnter, OnGridCellLeave, OnGridCellClick)
                cell:ClearAllPoints()
                cell:SetPoint("LEFT", row, "LEFT", 4 + (c - 1) * 38, 0)
                cell.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                local r, g, b = GetQualityRGB(item.quality)
                if cell.SetBackdropBorderColor then
                    pcall(cell.SetBackdropBorderColor, cell, r, g, b, 1.0)
                end
                if Theme and Theme.ApplyBlizzSlotBevel then
                    Theme:ApplyBlizzSlotBevel(cell, r, g, b)
                end
                if item._isEquip then
                    cell.eqLbl:Show()
                else
                    cell.eqLbl:Hide()
                end
                cell.countLbl:SetText((item.count and item.count > 1) and tostring(item.count) or "")
                cell._item = item
                cell:Show()
            elseif row._cells[c] then
                row._cells[c]._item = nil
                row._cells[c]:Hide()
            end
        end
        for c = cols + 1, #row._cells do
            local extra = row._cells[c]
            if extra then
                extra._item = nil
                extra:Hide()
            end
        end
    end)
    bagGridScroll.container:ClearAllPoints()
    bagGridScroll.container:SetAllPoints(itemsCard)

    local bagListScroll = Theme:CreateScrollList(itemsCard, 32, function(rowParent, _, rowHeight)
        local row = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
        row:SetHeight(rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.94, 0.78, 0.06)

        local headerTitle = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        headerTitle:SetPoint("LEFT", row, "LEFT", 8, 0)
        headerTitle:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        headerTitle:SetJustifyH("LEFT")
        headerTitle:SetWordWrap(false)
        headerTitle:Hide()
        row._headerTitle = headerTitle

        local headerLine = row:CreateTexture(nil, "ARTWORK")
        headerLine:SetHeight(1)
        headerLine:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 2)
        headerLine:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 2)
        headerLine:SetTexture(WHITE8X8)
        headerLine:SetVertexColor(0.55, 0.44, 0.20, 0.75)
        headerLine:Hide()
        row._headerLine = headerLine

        local iconBox = CreateFrame("Frame", nil, row, "BackdropTemplate")
        iconBox:SetSize(24, 24)
        iconBox:SetPoint("LEFT", row, "LEFT", 8, 0)
        iconBox._scNoStone = true
        Theme:ApplyBackdrop(iconBox, "inset")
        row.iconBox = iconBox

        local icon = iconBox:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", -2, 2)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icon = icon

        local rightLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rightLbl:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        rightLbl:SetJustifyH("RIGHT")
        rightLbl:SetWordWrap(false)
        row.rightLbl = rightLbl

        local nameLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("LEFT", iconBox, "RIGHT", 8, 0)
        nameLbl:SetPoint("RIGHT", rightLbl, "LEFT", -8, 0)
        nameLbl:SetJustifyH("LEFT")
        nameLbl:SetWordWrap(false)
        row.nameLbl = nameLbl

        row:SetScript("OnEnter", function(selfRow)
            if selfRow._item then
                ShowItemTooltip(selfRow, selfRow._item, selfRow._item._slotId)
            end
        end)
        row:SetScript("OnLeave", function(selfRow)
            if GameTooltip and GameTooltip:IsOwned(selfRow) then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(selfRow, button)
            if not selfRow._item then return end
            if button == "RightButton" then
                OpenItemContextMenu(selfRow, selfRow._item, TriggerSearchAllAlts)
                return
            end
            HandleAltItemLeftClick(selfRow._item)
        end)
        return row
    end, function(row, rowData)
        if rowData.isHeader then
            row._item = nil
            row.iconBox:Hide()
            row.nameLbl:Hide()
            row.rightLbl:Hide()
            row._headerTitle:SetText(rowData.title or "")
            row._headerTitle:Show()
            row._headerLine:Show()
            AltUI.ConfigureHeaderRow(row, rowData, panel, OpenAltActionMenu)
            return
        end

        if row._headerHit then row._headerHit:Hide() end
        row._headerTitle:Hide()
        row._headerLine:Hide()
        local item = rowData.item
        row._item = item
        if not item then
            row.iconBox:Hide()
            row.nameLbl:Hide()
            row.rightLbl:Hide()
            return
        end

        row.iconBox:Show()
        row.nameLbl:Show()
        row.rightLbl:Show()
        row.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local r, g, b = GetQualityRGB(item.quality)
        row.iconBox:SetBackdropBorderColor(r, g, b, 1.0)
        if Theme and Theme.ApplyBlizzSlotBevel then
            Theme:ApplyBlizzSlotBevel(row.iconBox, r, g, b)
        end
        local qtyStr = (item.count and item.count > 1) and (" |cffffffffx" .. item.count .. "|r") or ""
        local iName = ResolveItemDisplayName(item)
        row.nameLbl:SetText(iName .. qtyStr)
        row.nameLbl:SetTextColor(r, g, b)

        local locParts = {}
        if item._locLabel and item._locLabel ~= "" then
            locParts[#locParts + 1] = item._locLabel
        end
        if item.itemID and ns.Alts and ns.Alts.GetAccountItemTotal then
            local facArg = panel._includeOppositeFaction and "ALL" or panel._inspectedFaction
            local wScope = panel._allAltsScope and AltUI.NormalizeWorldScope(panel._itemsWorldScope) or AltUI.NormalizeWorldScope(panel._worldScope)
            local acctTot = ns.Alts:GetAccountItemTotal(item.itemID, facArg, wScope)
            local threshold = item._isRecipe and 0 or (item.count or 1)
            if acctTot > threshold then
                locParts[#locParts + 1] = "|cffffd24d" .. L["Account: %d"]:format(acctTot) .. "|r"
            end
        end
        row.rightLbl:SetText(table.concat(locParts, " · "))
    end)
    bagListScroll.container:ClearAllPoints()
    bagListScroll.container:SetAllPoints(itemsCard)
    bagListScroll.container:Hide()

    -- ========================================================================
    -- Sub-View 3: Equipped Gear (2D Slot Sheet with All 19 Slots)
    -- ========================================================================
    local gearFrame = CreateFrame("Frame", nil, subArea)
    gearFrame:SetAllPoints()
    gearFrame:Hide()

    local gearTopBar = CreateFrame("Frame", nil, gearFrame)
    gearTopBar:SetPoint("TOPLEFT", gearFrame, "TOPLEFT", 2, -2)
    gearTopBar:SetPoint("TOPRIGHT", gearFrame, "TOPRIGHT", -2, -2)
    gearTopBar:SetHeight(22)

    local gearSummaryLbl = gearTopBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    gearSummaryLbl:SetPoint("LEFT", gearTopBar, "LEFT", 4, 0)
    gearSummaryLbl:SetPoint("RIGHT", gearTopBar, "RIGHT", -4, 0)
    gearSummaryLbl:SetJustifyH("LEFT")
    gearSummaryLbl:SetWordWrap(false)

    local gearScroll = Theme:CreateScrollList(gearFrame, 40, function(rowParent, _, rowHeight)
        local row = CreateFrame("Frame", nil, rowParent)
        row:SetHeight(rowHeight)
        row._cells = {}
        for c = 1, 2 do
            local cell = CreateFrame("Button", nil, row, "BackdropTemplate")
            cell:SetHeight(36)
            cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            Theme:ApplyBackdrop(cell, "inset")

            local iconBox = CreateFrame("Frame", nil, cell, "BackdropTemplate")
            iconBox:SetSize(28, 28)
            iconBox:SetPoint("LEFT", cell, "LEFT", 5, 0)
            iconBox._scNoStone = true
            Theme:ApplyBackdrop(iconBox, "inset")
            cell.iconBox = iconBox

            local tex = iconBox:CreateTexture(nil, "ARTWORK")
            tex:SetPoint("TOPLEFT", 2, -2)
            tex:SetPoint("BOTTOMRIGHT", -2, 2)
            tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            cell.icon = tex

            local hl = cell:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.92, 0.65, 0.08)

            local slotLbl = cell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            slotLbl:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 7, -1)
            slotLbl:SetPoint("RIGHT", cell, "RIGHT", -6, 0)
            slotLbl:SetJustifyH("LEFT")
            slotLbl:SetWordWrap(false)
            cell.slotLbl = slotLbl

            local itemLbl = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            itemLbl:SetPoint("BOTTOMLEFT", iconBox, "BOTTOMRIGHT", 7, 1)
            itemLbl:SetPoint("RIGHT", cell, "RIGHT", -6, 0)
            itemLbl:SetJustifyH("LEFT")
            itemLbl:SetWordWrap(false)
            cell.itemLbl = itemLbl

            cell:SetScript("OnEnter", function(selfCell)
                ShowItemTooltip(selfCell, selfCell._item, selfCell._slotId)
            end)
            cell:SetScript("OnLeave", function(selfCell)
                if GameTooltip and GameTooltip:IsOwned(selfCell) then GameTooltip:Hide() end
            end)
            cell:SetScript("OnClick", function(selfCell, button)
                if not selfCell._item then return end
                if button == "RightButton" then
                    OpenItemContextMenu(selfCell, selfCell._item, TriggerSearchAllAlts)
                    return
                end
                HandleAltItemLeftClick(selfCell._item)
            end)
            row._cells[c] = cell
        end
        return row
    end, function(row, rowData, _, pal)
        local cols = rowData.cols or 1
        local rowW = (row:GetWidth() and row:GetWidth() > 40) and row:GetWidth() or 300
        local gap = 6
        local cellW = (cols == 2) and math.floor((rowW - 10 - gap) / 2) or (rowW - 8)
        for c = 1, 2 do
            local cell = row._cells[c]
            local slotData = rowData.slots and rowData.slots[c]
            if c <= cols and slotData then
                cell:ClearAllPoints()
                cell:SetWidth(math.max(120, cellW))
                if c == 1 then
                    cell:SetPoint("LEFT", row, "LEFT", 4, 0)
                else
                    cell:SetPoint("LEFT", row._cells[1], "RIGHT", gap, 0)
                end
                cell._slotId = slotData.slotId
                cell._item = slotData.item
                local enchantTag = ""
                if slotData.item and slotData.enchantable then
                    enchantTag = slotData.enchanted
                        and (" |cff3fb950[" .. L["Ench"] .. "]|r")
                        or (slotData.warnNoEnchant and (" |cffff9b3d[" .. L["No Ench"] .. "]|r") or "")
                elseif slotData.item and slotData.enchanted then
                    enchantTag = " |cff3fb950[" .. L["Ench"] .. "]|r"
                end
                cell.slotLbl:SetText(GetSlotLabel(slotData.slotId) .. enchantTag)
                if slotData.item then
                    cell.icon:SetTexture(slotData.item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                    cell.icon:SetAlpha(1.0)
                    local r, g, b = GetQualityRGB(slotData.item.quality)
                    cell.iconBox:SetBackdropBorderColor(r, g, b, 1.0)
                    if Theme and Theme.ApplyBlizzSlotBevel then
                        Theme:ApplyBlizzSlotBevel(cell.iconBox, r, g, b)
                    end
                    cell.itemLbl:SetText(ResolveItemDisplayName(slotData.item))
                    cell.itemLbl:SetTextColor(r, g, b)
                    Theme:ApplyBackdrop(cell, "surface", pal)
                else
                    cell.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
                    cell.icon:SetAlpha(0.35)
                    cell.iconBox:SetBackdropBorderColor(0.35, 0.32, 0.28, 0.7)
                    if Theme and Theme.ApplyBlizzSlotBevel then
                        Theme:ApplyBlizzSlotBevel(cell.iconBox)
                    end
                    cell.itemLbl:SetText(L["Empty Slot"])
                    cell.itemLbl:SetTextColor(0.50, 0.52, 0.56)
                    Theme:ApplyBackdrop(cell, "inset", pal)
                end
                cell:Show()
            else
                cell._slotId = nil
                cell._item = nil
                cell:Hide()
            end
        end
    end)
    gearScroll.container:ClearAllPoints()
    gearScroll.container:SetPoint("TOPLEFT", gearTopBar, "BOTTOMLEFT", -2, -4)
    gearScroll.container:SetPoint("BOTTOMRIGHT", gearFrame, "BOTTOMRIGHT", -2, 2)

    -- ========================================================================
    -- Data Collection & Rendering
    -- ========================================================================
    local function GetFilterButtonLabel(altData)
        local extra = ((panel._itemCategory and panel._itemCategory ~= "all") or (panel._minQuality or 0) > 0) and " *" or ""
        if panel._bagSource == "equip" then
            return L["Equipped"] .. extra .. "  v"
        elseif panel._bagSource == "bags" then
            if not panel._allAltsScope and altData then
                local used = math.max(0, (altData.bagTotal or 0) - (altData.bagFree or 0))
                return (L["Bags"] .. " (%d/%d)" .. extra .. "  v"):format(used, altData.bagTotal or 0)
            end
            return L["Bags"] .. extra .. "  v"
        elseif panel._bagSource == "bank" then
            if not panel._allAltsScope and altData then
                local used = math.max(0, (altData.bankTotal or 0) - (altData.bankFree or 0))
                return (L["Bank"] .. " (%d/%d)" .. extra .. "  v"):format(used, altData.bankTotal or 0)
            end
            return L["Bank"] .. extra .. "  v"
        elseif panel._bagSource == "recipes" then
            return L["Recipes"] .. extra .. "  v"
        end
        return L["All"] .. extra .. "  v"
    end

    local function AppendGlobalSearchSections(sections, queryText, excludeAltKey, headingPrefix, srcFilter, factionFilter, worldScope)
        if not (ns.Alts and ns.Alts.SearchAllItems) then return end
        local opts = {
            itemCat = panel._itemCategory or "all",
            minQuality = panel._minQuality or 0,
        }
        local groups = ns.Alts:SearchAllItems(queryText, excludeAltKey, srcFilter, factionFilter, worldScope, opts)
        local dualFac = (factionFilter == "ALL")
        local showWorldBadge = AltUI.NormalizeWorldScope(worldScope) ~= "pool"
        for _, g in ipairs(groups) do
            local consolidated = ConsolidateItems(g.items, false)
            local hex = Compat.ClassHex(g.classFile)
            local facTag = ""
            if dualFac then
                facTag = (g.faction == "Alliance" and " |cff70b5ff[A]|r") or (g.faction == "Horde" and " |cffff7878[H]|r") or ""
            end
            local wBadge = FormatAltWorldBadge(g, showWorldBadge)
            local lbl = headingPrefix
                and ("|cff8ab4f8" .. headingPrefix .. "|r " .. hex .. (g.displayName or "?") .. "|r" .. facTag .. wBadge .. " |cffc6ceda(" .. #consolidated .. ")|r")
                or (hex .. (g.displayName or "?") .. "|r" .. facTag .. wBadge .. " |cffc6ceda(" .. #consolidated .. ")|r")
            sections[#sections + 1] = {
                title = lbl,
                altKey = g.altKey,
                altName = g.displayName,
                items = consolidated,
            }
        end
    end

    local function CollectFilteredItems(altData)
        local src = panel._bagSource or "all"
        local query = Compat.Trim(bagSearch:GetText() or ""):lower()
        if src == "recipes" and AltUI.BuildRecipeSections then
            return AltUI.BuildRecipeSections(panel, altData, query)
        end
        local hasExtraFilters = (panel._itemCategory and panel._itemCategory ~= "all") or (panel._minQuality or 0) > 0

        if panel._allAltsScope then
            local sections = {}
            local facFilter = panel._includeOppositeFaction and "ALL" or ((altData and altData.faction) or (Compat.PlayerFaction and Compat.PlayerFaction()))
            local wScope = AltUI.NormalizeWorldScope(panel._itemsWorldScope)
            AppendGlobalSearchSections(sections, query, nil, nil, src, facFilter, wScope)
            if #sections == 0 then
                return {}, ((query ~= "" or hasExtraFilters) and L["No matching items found across any character."] or L["No items recorded yet."])
            end
            return sections, ""
        end

        if not altData then return {}, "" end

        local function MatchesQuery(item)
            if not AltUI.MatchesItemFilter(panel, item) then return false end
            if query == "" then return true end
            local iName = ResolveItemDisplayName(item):lower()
            local slotLabel = (item._slotId and GetSlotLabel(item._slotId) or ""):lower()
            return iName:find(query, 1, true) ~= nil or (slotLabel ~= "" and slotLabel:find(query, 1, true) ~= nil)
        end

        local sections = {}

        if (src == "all" or src == "equip") and type(altData.equipment) == "table" then
            local equipItems = {}
            for _, slotId in ipairs(EQUIP_DISPLAY_ORDER) do
                local obj = UnpackAltItem(altData.equipment[slotId], L["Equipped"], slotId)
                if obj and MatchesQuery(obj) then
                    equipItems[#equipItems + 1] = obj
                end
            end
            if #equipItems > 0 then
                sections[#sections + 1] = {
                    title = ("|cffffd200%s|r |cffc6ceda(%d)|r"):format(L["Equipped"], #equipItems),
                    items = equipItems,
                }
            end
        end

        if (src == "all" or src == "bags") and type(altData.bags) == "table" then
            local bagItems = {}
            for _, rawItem in ipairs(altData.bags) do
                local obj = UnpackAltItem(rawItem, L["Bags"])
                if obj and MatchesQuery(obj) then
                    bagItems[#bagItems + 1] = obj
                end
            end
            bagItems = ConsolidateItems(bagItems, false)
            if #bagItems > 0 then
                local bagUsed = math.max(0, (altData.bagTotal or 0) - (altData.bagFree or 0))
                local bagCap = (altData.bagTotal or 0) > 0 and altData.bagTotal or #bagItems
                sections[#sections + 1] = {
                    title = ("|cffffd200%s|r |cffc6ceda(%d/%d)|r"):format(L["Bags"], bagUsed, bagCap),
                    items = bagItems,
                }
            end
        end

        if (src == "all" or src == "bank") and type(altData.bank) == "table" then
            local bankItems = {}
            for _, rawItem in ipairs(altData.bank) do
                local obj = UnpackAltItem(rawItem, L["Bank"])
                if obj and MatchesQuery(obj) then
                    bankItems[#bankItems + 1] = obj
                end
            end
            bankItems = ConsolidateItems(bankItems, false)
            if #bankItems > 0 then
                sections[#sections + 1] = {
                    title = ("|cffffd200%s|r |cffc6ceda(%d)|r"):format(L["Bank"], #bankItems),
                    items = bankItems,
                }
            end
        end

        if #sections == 0 then
            if query ~= "" or hasExtraFilters then
                local fallbackFac = panel._includeOppositeFaction and "ALL" or (altData.faction or (Compat.PlayerFaction and Compat.PlayerFaction()))
                local iScope = AltUI.NormalizeWorldScope(panel._itemsWorldScope)
                local wScope = (iScope ~= "pool") and iScope or AltUI.NormalizeWorldScope(panel._worldScope)
                AppendGlobalSearchSections(sections, query, altData.key, L["Other Alt:"], src, fallbackFac, wScope)
                if #sections > 0 then
                    return sections, ""
                end
                return {}, L["No matching items found."]
            elseif src == "bank" and type(altData.bank) ~= "table" then
                return {}, L["Visit a Bank NPC to snapshot bank items."]
            end
            return {}, L["No bag snapshot recorded yet."]
        end

        return sections, ""
    end

    local function RenderItems(altData, resetScroll)
        panel._inspectedFaction = (altData and altData.faction) or (Compat.PlayerFaction and Compat.PlayerFaction())
        filterBtn._scLastLabel = GetFilterButtonLabel(altData)
        local hasItemFilter = (panel._bagSource and panel._bagSource ~= "all")
            or (panel._itemCategory and panel._itemCategory ~= "all")
            or ((panel._minQuality or 0) > 0)
        Theme:SetIconToggle(filterBtn, hasItemFilter == true, { 0.96, 0.76, 0.22 })

        local scopeText = L["This Alt"]
        if panel._allAltsScope then
            local iScope = AltUI.NormalizeWorldScope(panel._itemsWorldScope)
            if iScope == "all" then
                scopeText = L["All Alts (All Worlds)"]
            elseif iScope == "pool" then
                scopeText = L["All Alts (This World)"]
            else
                scopeText = L["All Alts (%s)"]:format(AltUI.GetWorldScopeLabel(iScope))
            end
            if panel._includeOppositeFaction then
                scopeText = scopeText .. " +"
            end
        end
        scopeBtn._scLastLabel = scopeText
        Theme:SetIconToggle(scopeBtn, panel._allAltsScope == true, { 0.35, 0.78, 1.0 })

        Theme:SetIconToggle(viewModeBtn, panel._viewMode == "list", { 0.96, 0.76, 0.22 })
        RelayoutItemsToolbar()

        local sections, emptyMsg = CollectFilteredItems(altData)
        local shownCount = 0
        for _, sec in ipairs(sections) do
            shownCount = shownCount + #sec.items
        end
        infoLbl:SetText(shownCount > 0 and ((shownCount == 1) and L["1 item"] or L["%d items"]:format(shownCount)) or "")

        local isList = (panel._viewMode == "list")
        bagGridScroll.container:SetShown(not isList)
        bagListScroll.container:SetShown(isList)

        if isList then
            panel._lastGridCols = nil
            local rows = {}
            for _, sec in ipairs(sections) do
                rows[#rows + 1] = { isHeader = true, title = sec.title, altKey = sec.altKey, altName = sec.altName }
                for _, it in ipairs(sec.items) do
                    rows[#rows + 1] = { item = it }
                end
            end
            bagListScroll:SetData(rows, emptyMsg, resetScroll)
        else
            local vpW = (bagGridScroll.viewport and bagGridScroll.viewport.GetWidth and bagGridScroll.viewport:GetWidth()) or 0
            if vpW < 80 then
                local isNarrow, pw = IsNarrowLayout()
                local rosterW = isNarrow and 0 or math.max(236, math.min(278, math.floor(pw * 0.34)))
                vpW = math.max(180, pw - rosterW - 36)
            end
            local maxGridCols = AltUI.MAX_GRID_COLS or 14
            local cols = math.max(1, math.min(maxGridCols, math.floor((vpW - 8) / 38)))
            panel._lastGridCols = cols
            local rows = {}
            for _, sec in ipairs(sections) do
                rows[#rows + 1] = { isHeader = true, title = sec.title, altKey = sec.altKey, altName = sec.altName }
                for i = 1, #sec.items, cols do
                    local chunk = {}
                    for j = 0, cols - 1 do
                        if sec.items[i + j] then
                            chunk[j + 1] = sec.items[i + j]
                        end
                    end
                    rows[#rows + 1] = { cols = cols, items = chunk }
                end
            end
            bagGridScroll:SetData(rows, emptyMsg, resetScroll)
        end
        panel._lastRenderedW = math.floor((panel:GetWidth() or 0) + 0.5)
    end

    local ENCHANTABLE_GEAR_SLOTS = {
        [5] = true, [7] = true, [8] = true, [9] = true, [10] = true,
        [15] = true, [16] = true, [17] = true,
    }

    local function HasPermanentEnchant(itemObj)
        local lnk = itemObj and itemObj.link
        if type(lnk) ~= "string" or lnk == "" then return false end
        local enchId = tonumber(lnk:match("item:%d+:(%d+)")) or 0
        return enchId > 0
    end

    local function RenderGear(altData, resetScroll)
        if not altData then
            gearSummaryLbl:SetText("")
            gearScroll:SetData({}, L["No characters recorded yet."], true)
            return
        end
        local eq = type(altData.equipment) == "table" and altData.equipment or {}
        local equippedCount = 0
        local missingEnchCount = 0
        local charLvl = tonumber(altData.level) or 0
        local checkMissingEnch = (charLvl >= 45)
        for _, slotId in ipairs(EQUIP_DISPLAY_ORDER) do
            if eq[slotId] then
                local parsedId = (type(eq[slotId]) == "string") or (type(eq[slotId]) == "table" and (eq[slotId].icon or eq[slotId].itemID or eq[slotId].link))
                if parsedId then
                    equippedCount = equippedCount + 1
                end
            end
        end

        local vpW = (gearScroll.viewport and gearScroll.viewport.GetWidth and gearScroll.viewport:GetWidth()) or 0
        if vpW < 80 then
            local isNarrow, pw = IsNarrowLayout()
            local rosterW = isNarrow and 0 or math.max(236, math.min(278, math.floor(pw * 0.34)))
            vpW = math.max(180, pw - rosterW - 36)
        end
        local cols = (vpW >= 400) and 2 or 1
        local rows = {}
        local slotEntryMap = {}
        for _, sid in ipairs(EQUIP_DISPLAY_ORDER) do
            local raw = eq[sid]
            local itemObj = raw and UnpackAltItem(raw, L["Equipped"], sid) or nil
            local isEnchSlot = ENCHANTABLE_GEAR_SLOTS[sid] == true
            if isEnchSlot and sid == 17 and itemObj then
                local eqLoc = itemObj.equipLoc
                if (not eqLoc or eqLoc == "") and itemObj.itemID and C_Item and C_Item.GetItemInfoInstant then
                    local okInst, _, _, _, invType = pcall(C_Item.GetItemInfoInstant, itemObj.itemID)
                    local cleanInv = okInst and ns.Safe and ns.Safe.String(invType) or nil
                    if cleanInv and cleanInv ~= "" then
                        eqLoc = cleanInv
                    end
                end
                if eqLoc == "INVTYPE_HOLDABLE" then
                    isEnchSlot = false
                end
            end
            local isEnchanted = itemObj and HasPermanentEnchant(itemObj) or false
            if itemObj and isEnchSlot and checkMissingEnch and not isEnchanted then
                missingEnchCount = missingEnchCount + 1
            end
            slotEntryMap[sid] = {
                slotId = sid,
                item = itemObj,
                enchantable = isEnchSlot,
                enchanted = isEnchanted,
                warnNoEnchant = (isEnchSlot and checkMissingEnch and not isEnchanted) == true,
            }
        end
        local sumStr = L["Equipped (%d/%d)"]:format(equippedCount, #EQUIP_DISPLAY_ORDER)
        if altData.itemLevel and altData.itemLevel > 0 then
            sumStr = sumStr .. " · iLvl " .. math.floor(altData.itemLevel)
        end
        if altData.durabilityPct ~= nil then
            local dCol = (altData.durabilityPct >= 80) and "|cff3fb950" or ((altData.durabilityPct >= 45) and "|cffffd24d" or "|cffff4d4d")
            sumStr = sumStr .. " · " .. L["Durability"] .. ": " .. dCol .. tostring(altData.durabilityPct) .. "%|r"
        end
        if checkMissingEnch then
            if missingEnchCount > 0 then
                sumStr = sumStr .. " · |cffff9b3d" .. L["Missing Enchants: %d"]:format(missingEnchCount) .. "|r"
            elseif equippedCount >= 8 then
                sumStr = sumStr .. " · |cff3fb950" .. L["All Enchanted"] .. "|r"
            end
        end
        gearSummaryLbl:SetText(sumStr)

        for i = 1, #EQUIP_DISPLAY_ORDER, cols do
            local slots = {}
            for j = 0, cols - 1 do
                local sid = EQUIP_DISPLAY_ORDER[i + j]
                if sid then
                    slots[j + 1] = slotEntryMap[sid]
                end
            end
            rows[#rows + 1] = { cols = cols, slots = slots }
        end
        gearScroll:SetData(rows, L["No characters recorded yet."], resetScroll)
    end

    local function RenderCharHeader(altData)
        panel._headerAltData = altData
        if not altData then
            charIcon:Hide()
            charTitleLbl:SetText(L["No characters recorded yet."])
            charSubLbl:SetText("")
            wideSummaryLbl:SetText("")
            btnActions:SetEnabled(false)
            return
        end
        btnActions:SetEnabled(true)

        local isDeleted = (altData.deleted == true)
        local coords = altData.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[altData.classFile]
        if coords then
            charIcon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
            if charIcon.SetDesaturated then charIcon:SetDesaturated(isDeleted) end
            charIcon:SetAlpha(isDeleted and 0.55 or 1.0)
            charIcon:Show()
        else
            if charIcon.SetDesaturated then charIcon:SetDesaturated(false) end
            charIcon:SetAlpha(1.0)
            charIcon:Hide()
        end

        local fac = altData.faction or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(altData.fullName or altData.name or altData.key))
        local facIco = (fac and Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 14)) or ""
        local hex = isDeleted and "|cff8d98a6" or Compat.ClassHex(altData.classFile)
        local disp = altData.fullName or altData.name or altData.key or "?"
        local lvl = tonumber(altData.level) or 0
        local classLoc = altData.className or (altData.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[altData.classFile]) or altData.classFile or ""
        local raceLoc = altData.raceName or ""
        local rc = (raceLoc ~= "" and classLoc ~= "") and (raceLoc .. " " .. classLoc) or (classLoc ~= "" and classLoc or raceLoc)
        local wBadge = FormatAltWorldBadge(altData, AltUI.NormalizeWorldScope(panel._worldScope) ~= "pool")
        local delBadge = isDeleted and (" |cfff54747[" .. L["Deleted"] .. "]|r") or ""
        charTitleLbl:SetText(("%s%s%s|r |cffc6ceda· %s|r%s"):format(facIco, hex, disp, L["Lv %d"]:format(lvl), delBadge))

        local subParts = {}
        if isDeleted then
            subParts[#subParts + 1] = "|cfff54747" .. L["No longer exists on account"] .. "|r"
        end
        if wBadge ~= "" then
            subParts[#subParts + 1] = wBadge:gsub("^%s+", "")
        end
        if rc ~= "" then
            subParts[#subParts + 1] = rc
        end
        if altData.guild and altData.guild ~= "" then
            subParts[#subParts + 1] = "<" .. altData.guild .. ">"
        else
            subParts[#subParts + 1] = L["No guild"]
        end
        if altData.zone and altData.zone ~= "" then
            subParts[#subParts + 1] = altData.zone
        end
        if altData.key == CurrentAltKey() then
            subParts[#subParts + 1] = "|cff3fb950" .. L["Current"] .. "|r"
        elseif altData.lastActive then
            subParts[#subParts + 1] = Compat.FormatRelativeTime(altData.lastActive, L)
        end
        charSubLbl:SetText(table.concat(subParts, " · "))

        local _, panelW = IsNarrowLayout()
        if panelW >= 690 then
            local eqCount = 0
            if type(altData.equipment) == "table" then
                for _, sid in ipairs(EQUIP_DISPLAY_ORDER) do
                    if altData.equipment[sid] then eqCount = eqCount + 1 end
                end
            end
            local bagCap = altData.bagTotal or 0
            local bagUsed = math.max(0, bagCap - (tonumber(altData.bagFree) or 0))
            wideSummaryLbl:SetText(("%d/19 · %d/%d"):format(eqCount, bagUsed, bagCap))
        else
            wideSummaryLbl:SetText("")
        end
    end

    local function SyncSubTabs(altCount)
        local isNarrow = IsNarrowLayout()
        local activeSub = panel._subTab or "overview"
        if not isNarrow and activeSub == "alts" then
            activeSub = "overview"
            panel._subTab = "overview"
        end

        rosterAccountBtn:SetShown(false)
        rosterTitleLbl:ClearAllPoints()
        rosterTitleLbl:SetPoint("LEFT", rosterHeader, "LEFT", 8, 0)
        rosterTitleLbl:SetPoint("RIGHT", rosterSortBtn, "LEFT", -6, 0)

        Theme:SetButtonText(btnNarrowAlts, ("%s (%d)"):format(L["Alts"], altCount or 0))
        Theme:SetButtonActive(btnNarrowAlts, activeSub == "alts", "tab")
        Theme:SetButtonActive(btnNarrowOverview, activeSub == "overview", "tab")
        Theme:SetButtonActive(btnNarrowItems, activeSub == "items", "tab")
        Theme:SetButtonActive(btnNarrowGear, activeSub == "gear", "tab")
        Theme:SetButtonActive(btnNarrowAccount, activeSub == "account", "tab")

        Theme:SetButtonActive(btnWideOverview, activeSub == "overview", "tab")
        Theme:SetButtonActive(btnWideItems, activeSub == "items", "tab")
        Theme:SetButtonActive(btnWideGear, activeSub == "gear", "tab")
        Theme:SetButtonActive(btnWideAccount, activeSub == "account", "tab")

        local isAcct = (activeSub == "account")
        rosterPane:SetShown((not isNarrow and not isAcct) or (isNarrow and activeSub == "alts"))
        inspectorPane:SetShown((not isNarrow) or (activeSub ~= "alts"))
        charHeader:SetShown(not isAcct)
        if charHelpBtn then
            charHelpBtn:SetShown(not (inspectorPane:IsShown() and charHeader:IsShown()))
        end
        local anchorSig = (isNarrow and "N:" or "W:") .. (isAcct and "A" or "C")
        if panel._scSubTabAnchorSig ~= anchorSig then
            panel._scSubTabAnchorSig = anchorSig
            if isNarrow then
                subArea:ClearAllPoints()
                if isAcct then
                    subArea:SetPoint("TOPLEFT", inspectorPane, "TOPLEFT", 2, -2)
                else
                    subArea:SetPoint("TOPLEFT", charHeader, "BOTTOMLEFT", 2, -4)
                end
                subArea:SetPoint("BOTTOMRIGHT", inspectorPane, "BOTTOMRIGHT", -4, 4)
            else
                wideTabBar:ClearAllPoints()
                if isAcct then
                    wideTabBar:SetPoint("TOPLEFT", inspectorPane, "TOPLEFT", 4, -6)
                    wideTabBar:SetPoint("TOPRIGHT", inspectorPane, "TOPRIGHT", -4, -6)
                else
                    wideTabBar:SetPoint("TOPLEFT", charHeader, "BOTTOMLEFT", 4, -4)
                    wideTabBar:SetPoint("TOPRIGHT", charHeader, "BOTTOMRIGHT", -4, -4)
                end
            end
        end
        overviewFrame:SetShown(activeSub == "overview")
        itemsFrame:SetShown(activeSub == "items")
        gearFrame:SetShown(activeSub == "gear")
        accountMatrix.frame:SetShown(isAcct)
    end

    RelayoutItemsToolbar = function(twOverride)
        local rawTw = tonumber(twOverride) or (itemsToolbar:GetWidth() or 0)
        local tw = math.floor(rawTw + 0.5)
        if tw < 120 then
            local isNarrow, pw = IsNarrowLayout()
            local rosterW = isNarrow and 0 or math.max(240, math.min(278, math.floor(pw * 0.34)))
            tw = math.max(220, isNarrow and (pw - 16) or (pw - rosterW - 24))
        end
        local bwFilter = math.floor((filterBtn._scAutoFitW or filterBtn:GetWidth() or 88) + 0.5)
        local bwScope = math.floor((scopeBtn._scAutoFitW or scopeBtn:GetWidth() or 92) + 0.5)
        local bwView = math.floor((viewModeBtn._scAutoFitW or viewModeBtn:GetWidth() or 64) + 0.5)
        local btnsNeed = bwFilter + 4 + bwScope + 4 + bwView
        local enterSingleW = 104 + btnsNeed + 64
        local exitSingleW = 94 + btnsNeed + 52
        local singleRow = itemsToolbar._scSingleRow and (tw >= exitSingleW) or (tw >= enterSingleW)
        if itemsToolbar._scSingleRow == nil then
            singleRow = (tw >= enterSingleW)
        end
        itemsToolbar._scSingleRow = singleRow

        local sig = tw .. ":" .. bwFilter .. ":" .. bwScope .. ":" .. bwView .. ":" .. (singleRow and "1" or "0")
        if itemsToolbar._scToolbarSig == sig then
            return
        end
        itemsToolbar._scToolbarSig = sig

        bagSearch:ClearAllPoints()
        bagSearch:SetPoint("TOPLEFT", itemsToolbar, "TOPLEFT", 0, 0)
        local buttons = { filterBtn, scopeBtn, viewModeBtn }
        if singleRow then
            local searchW = math.floor(math.max(96, math.min(200, tw - btnsNeed - 56)) + 0.5)
            if math.abs((bagSearch:GetWidth() or 0) - searchW) >= 1 then
                bagSearch:SetWidth(searchW)
            end
            if math.abs((itemsToolbar:GetHeight() or 0) - 24) >= 1 then
                itemsToolbar:SetHeight(24)
            end
            LayoutButtonFlow(itemsToolbar, buttons, searchW + 6, -1, btnsNeed + 16, 24, 4)
            infoLbl:ClearAllPoints()
            infoLbl:SetPoint("LEFT", viewModeBtn, "RIGHT", 6, 0)
            infoLbl:SetPoint("RIGHT", itemsToolbar, "RIGHT", -4, 0)
        else
            local searchW = math.max(108, math.min(240, math.floor(tw * 0.54)))
            if math.abs((bagSearch:GetWidth() or 0) - searchW) >= 1 then
                bagSearch:SetWidth(searchW)
            end
            local rows = LayoutButtonFlow(itemsToolbar, buttons, 0, -26, tw - 4, 24, 4)
            local targetH = 26 + rows * 24 + 2
            if math.abs((itemsToolbar:GetHeight() or 0) - targetH) >= 1 then
                itemsToolbar:SetHeight(targetH)
            end
            infoLbl:ClearAllPoints()
            infoLbl:SetPoint("LEFT", bagSearch, "RIGHT", 6, 0)
            infoLbl:SetPoint("RIGHT", itemsToolbar, "RIGHT", -4, 0)
        end
    end

    local function ApplyAltsHeaderBarPalette(p)
        local ruleCol = (p and (p.surfaceBorder or p.windowBorder)) or { 0.45, 0.40, 0.30 }
        if rosterHdrLine then rosterHdrLine:SetVertexColor(ruleCol[1], ruleCol[2], ruleCol[3], 0.42) end
        if charHdrLine then charHdrLine:SetVertexColor(ruleCol[1], ruleCol[2], ruleCol[3], 0.42) end
        if wideTabLine then wideTabLine:SetVertexColor(ruleCol[1], ruleCol[2], ruleCol[3], 0.35) end
        if goldBarLine then goldBarLine:SetVertexColor(ruleCol[1], ruleCol[2], ruleCol[3], 0.45) end
    end

    local function RelayoutAltsPanel(altCountHint)
        local emb = _G.SocialCentralAltsEmbeddedFrame
        local isEmbeddedChar = (emb ~= nil and emb.content ~= nil and panel:GetParent() == emb.content)
        local isNarrow, w = IsNarrowLayout()
        local p = Theme:GetPalette()

        local embRightClear = 34
        if isEmbeddedChar then
            if emb then
                local rClear = 8
                if emb.settingsBtn and emb.settingsBtn:IsShown() then
                    rClear = rClear + (emb.settingsBtn:GetWidth() or 90) + 6
                elseif emb.settingsCompactBtn and emb.settingsCompactBtn:IsShown() then
                    rClear = rClear + (emb.settingsCompactBtn:GetWidth() or 22) + 6
                end
                if emb.textSizeBtn and emb.textSizeBtn:IsShown() then
                    rClear = rClear + (emb.textSizeBtn:GetWidth() or 26) + 6
                end
                if emb.updateBtn and emb.updateBtn:IsShown() then
                    rClear = rClear + (emb.updateBtn:GetWidth() or 24) + 6
                end
                if emb.quickBtn and emb.quickBtn:IsShown() then
                    rClear = rClear + (emb.quickBtn:GetWidth() or 18) + 4
                end
                embRightClear = math.max(34, math.ceil(rClear))
            elseif w >= 540 then
                embRightClear = 136
            else
                embRightClear = 56
            end
        end

        local cntTag = tostring(altCountHint or panel._lastNarrowAltCount or 0)
        local layoutSig = (isEmbeddedChar and "E:" or "M:") .. (isNarrow and "N:" or "W:") .. w .. ":" .. embRightClear .. ":" .. tostring(panel._subTab) .. ":" .. tostring(p and p.key or "dark") .. ":" .. cntTag
        if panel._lastLayoutSig == layoutSig then
            return
        end
        panel._lastLayoutSig = layoutSig
        panel._scSubTabAnchorSig = nil

        topBar:SetShown(isNarrow or isEmbeddedChar)
        narrowTabBar:SetShown(isNarrow)
        wideTabBar:SetShown(not isNarrow)

        if isNarrow or isEmbeddedChar then
            local portraitPad = (isEmbeddedChar or w < 520) and 54 or 4
            local rightPad = isEmbeddedChar and -embRightClear or -4
            local topY = isEmbeddedChar and -3 or 0
            topBar:ClearAllPoints()
            topBar:SetPoint("TOPLEFT", panel, "TOPLEFT", portraitPad, topY)
            topBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", rightPad, topY)
            local topAvail = math.max(120, w - portraitPad + rightPad)
            local showTopWorld = topAvail >= 164 and panel._worldBtn ~= nil
            local worldReserve = showTopWorld and (math.ceil(panel._worldBtn:GetWidth() or 24) + 8) or 0
            local charW = math.max(96, math.min(220, topAvail - 28 - worldReserve))
            charBtn:SetWidth(charW)
            if panel._worldBtn then
                panel._worldBtn:SetShown(showTopWorld)
            end
        end

        if isNarrow then
            narrowTabBar:ClearAllPoints()
            narrowTabBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -31)
            narrowTabBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, -31)
            local narrowBtns = { btnNarrowAlts, btnNarrowOverview, btnNarrowItems, btnNarrowGear, btnNarrowAccount }
            local gapPx = 3
            local availW = math.max(240, w - 4 - ((#narrowBtns - 1) * gapPx))
            local widths = {}
            local totalNeed = 0
            for idx, b in ipairs(narrowBtns) do
                Theme:AutoFitButton(b, 44, 16, math.floor(availW * 0.42))
                local bw = math.ceil(b:GetWidth() or 52)
                widths[idx] = bw
                totalNeed = totalNeed + bw
            end
            local delta = availW - totalNeed
            if delta >= 0 then
                local extraEach = math.floor(delta / #narrowBtns)
                for idx = 1, #narrowBtns do
                    widths[idx] = widths[idx] + extraEach
                end
            elseif totalNeed > 0 then
                local scale = availW / totalNeed
                for idx = 1, #narrowBtns do
                    widths[idx] = math.max(38, math.floor(widths[idx] * scale))
                end
            end
            for idx, b in ipairs(narrowBtns) do
                b:SetWidth(widths[idx])
                b:ClearAllPoints()
                if idx == 1 then
                    b:SetPoint("LEFT", narrowTabBar, "LEFT", 0, 0)
                else
                    b:SetPoint("LEFT", narrowBtns[idx - 1], "RIGHT", gapPx, 0)
                end
            end

            rosterPane:ClearAllPoints()
            rosterPane:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -59)
            rosterPane:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)

            inspectorPane:ClearAllPoints()
            inspectorPane:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -59)
            inspectorPane:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)

            subArea:ClearAllPoints()
            if panel._subTab == "account" then
                subArea:SetPoint("TOPLEFT", inspectorPane, "TOPLEFT", 2, -2)
            else
                subArea:SetPoint("TOPLEFT", charHeader, "BOTTOMLEFT", 2, -4)
            end
            subArea:SetPoint("BOTTOMRIGHT", inspectorPane, "BOTTOMRIGHT", -4, 4)
        else
            local topPad = isEmbeddedChar and -32 or -2
            local rosterW = math.max(240, math.min(278, math.floor(w * 0.34)))
            rosterPane:ClearAllPoints()
            rosterPane:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, topPad)
            rosterPane:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 2, 2)
            rosterPane:SetWidth(rosterW)

            inspectorPane:ClearAllPoints()
            if panel._subTab == "account" then
                inspectorPane:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, topPad)
            else
                inspectorPane:SetPoint("TOPLEFT", rosterPane, "TOPRIGHT", 6, 0)
            end
            inspectorPane:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)

            subArea:ClearAllPoints()
            subArea:SetPoint("TOPLEFT", wideTabBar, "BOTTOMLEFT", 0, -4)
            subArea:SetPoint("BOTTOMRIGHT", inspectorPane, "BOTTOMRIGHT", -4, 4)
        end

        ApplyAltsHeaderBarPalette(p)

        Theme:ApplyBackdrop(rosterPane, (Theme.IsBlizzard and Theme:IsBlizzard(p)) and "inset" or "surface", p)
        Theme:ApplyBackdrop(inspectorPane, (Theme.IsBlizzard and Theme:IsBlizzard(p)) and "inset" or "surface", p)
        Theme:ApplyBackdrop(itemsCard, "none", p)

        charTitleLbl:ClearAllPoints()
        charTitleLbl:SetPoint("TOPLEFT", charIcon, "TOPRIGHT", 8, -1)
        charTitleLbl:SetPoint("RIGHT", btnActions, "LEFT", -8, 0)
        charSubLbl:ClearAllPoints()
        charSubLbl:SetPoint("BOTTOMLEFT", charIcon, "BOTTOMRIGHT", 8, 1)
        charSubLbl:SetPoint("RIGHT", btnActions, "LEFT", -8, 0)

        local estTw = isNarrow and math.max(220, w - 16) or math.max(220, w - math.max(240, math.min(278, math.floor(w * 0.34))) - 24)
        RelayoutItemsToolbar(estTw)
        UpdateOverviewScrollBounds()
    end

    -- Button Scripts
    local function SwitchSubTab(tabId)
        panel._narrowTabPicked = true
        panel._subTab = tabId
        panel:Refresh(true)
    end
    btnNarrowAlts:SetScript("OnClick", function() SwitchSubTab("alts") end)
    btnNarrowOverview:SetScript("OnClick", function() SwitchSubTab("overview") end)
    btnNarrowItems:SetScript("OnClick", function() SwitchSubTab("items") end)
    btnNarrowGear:SetScript("OnClick", function() SwitchSubTab("gear") end)
    btnNarrowAccount:SetScript("OnClick", function() SwitchSubTab("account") end)
    btnWideOverview:SetScript("OnClick", function() SwitchSubTab("overview") end)
    btnWideItems:SetScript("OnClick", function() SwitchSubTab("items") end)
    btnWideGear:SetScript("OnClick", function() SwitchSubTab("gear") end)
    btnWideAccount:SetScript("OnClick", function() SwitchSubTab("account") end)
    rosterAccountBtn:SetScript("OnClick", function() SwitchSubTab("account") end)

    rosterSortBtn:SetScript("OnClick", function(selfBtn)
        AltUI.OpenWorldSortMenu(panel, selfBtn, SORT_MODES, function()
            local idx = 1
            for i, m in ipairs(SORT_MODES) do
                if m.id == panel._sortBy then idx = (i % #SORT_MODES) + 1; break end
            end
            panel._sortBy = SORT_MODES[idx].id
            panel:Refresh(true)
        end)
    end)

    btnActions:SetScript("OnClick", function(selfBtn)
        local selectedAlt = GetSelectedAlt()
        if selectedAlt then
            OpenAltActionMenu(selfBtn, selectedAlt)
        end
    end)

    charBtn:SetScript("OnClick", function(selfBtn)
        local selectedAlt, list = GetSelectedAlt()
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["World / Ruleset"])
                AltUI.PopulateWorldScopeMenu(root, panel)
                if #list > 0 then
                    root:CreateDivider()
                    root:CreateTitle(L["Select Character"])
                    for _, rec in ipairs(list) do
                        local hex = rec.deleted and "|cff8d98a6" or Compat.ClassHex(rec.classFile)
                        local delTag = rec.deleted and (" |cfff54747[" .. L["Deleted"] .. "]|r") or ""
                        local mailTag = (not rec.deleted and rec.hasMail) and (" |cffffd24d[" .. L["Mailbox"] .. "]|r") or ""
                        local wBadge = FormatAltWorldBadge(rec, AltUI.NormalizeWorldScope(panel._worldScope) ~= "pool")
                        local lbl = ("%s%s|r%s%s |cffc6ceda(%s)|r · %s%s"):format(
                            hex,
                            rec.fullName or rec.name or rec.key,
                            wBadge,
                            delTag,
                            L["Lv %d"]:format(tonumber(rec.level) or 0),
                            Compat.FormatMoney(rec.money or 0),
                            mailTag
                        )
                        root:CreateRadio(lbl, function()
    return panel._selectedKey == rec.key
                        end, function()
                            panel._userPickedAlt = true
                            panel._selectedKey = rec.key
                            if panel._subTab == "alts" then
                                panel._narrowTabPicked = true
                                panel._subTab = "overview"
                            end
                            panel:Refresh(true)
                        end)
                    end
                end
                if selectedAlt then
                    root:CreateDivider()
                    root:CreateButton(L["Web Armory Link"], function()
                        local url = ns.Alts and ns.Alts:GetArmoryURL(selectedAlt)
                        if url and ns.UI and ns.UI.OpenCopyModal then
                            ns.UI:OpenCopyModal(url, L["Web Armory Link"], L["Blizzard's addon sandbox prohibits external internet requests. Copy this link to open your Web Armory in a browser:"])
                        end
                    end)
                    if ns.Alts and ns.Alts.VerifyAccountAltsExistence then
                        root:CreateButton(L["Recheck Deleted Alts"], function()
                            ns.Alts:VerifyAccountAltsExistence({ force = true, verbose = true })
                            panel:Refresh(false)
                        end)
                    end
                    if selectedAlt.key ~= CurrentAltKey() then
                        if selectedAlt.deleted then
                            root:CreateButton("|cff3fb950" .. L["Restore as Active"] .. "|r", function()
                                if ns.Alts and ns.Alts.SetAltDeleted then
                                    ns.Alts:SetAltDeleted(selectedAlt.key, false, "manual")
                                end
                                panel:Refresh(false)
                            end)
                        else
                            root:CreateButton("|cffffb833" .. L["Mark as Deleted"] .. "|r", function()
                                if ns.Alts and ns.Alts.SetAltDeleted then
                                    ns.Alts:SetAltDeleted(selectedAlt.key, true, "manual")
                                end
                                panel:Refresh(false)
                            end)
                        end
                        root:CreateButton("|cfff54747" .. L["Remove Alt"] .. "|r", function()
                            OpenAltRemoveModal(selectedAlt, function()
                                panel._userPickedAlt = false
                                panel._selectedKey = CurrentAltKey()
                                panel:Refresh(true)
                            end)
                        end)
                    end
                end
            end)
        else
            if list and #list > 0 then
                local idx = 1
                for i, rec in ipairs(list) do
                    if rec.key == panel._selectedKey then idx = (i % #list) + 1; break end
                end
                panel._userPickedAlt = true
                panel._selectedKey = list[idx].key
                panel:Refresh(true)
            end
        end
    end)

    bagSearch:HookScript("OnTextChanged", function()
        if panel._suppressSearchOnce then return end
        panel._searchToken = (panel._searchToken or 0) + 1
        local token = panel._searchToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.10, function()
                if panel:IsShown() and panel._searchToken == token and panel._subTab == "items" then
                    local altData = GetSelectedAlt()
                    RenderItems(altData, true)
                end
            end)
        elseif panel._subTab == "items" then
            local altData = GetSelectedAlt()
            RenderItems(altData, true)
        end
    end)

    filterBtn:SetScript("OnClick", function(selfBtn)
        AltUI.OpenItemFilterMenu(panel, selfBtn, GetSelectedAlt, RenderItems)
    end)

    scopeBtn:SetScript("OnClick", function(selfBtn)
        AltUI.OpenScopeMenu(panel, selfBtn, GetSelectedAlt, RenderItems)
    end)

    viewModeBtn:SetScript("OnClick", function()
        if panel._bagSource == "recipes" then
            panel._viewMode = "list"
        else
            panel._viewMode = (panel._viewMode == "list") and "grid" or "list"
        end
        local altData = GetSelectedAlt()
        RenderItems(altData, true)
    end)

    function panel:RefreshTheme(skipRender)
        local p = Theme:GetPalette()
        ApplyAltsHeaderBarPalette(p)
        local buttonsToStyle = {
            { charBtn, "default" },
            { rosterSortBtn, "default" },
            { rosterAccountBtn, "default" },
            { btnActions, "default" },
            { filterBtn, "default" },
            { scopeBtn, "default" },
            { viewModeBtn, "default" },
            { btnNarrowAlts, "tab" },
            { btnNarrowOverview, "tab" },
            { btnNarrowItems, "tab" },
            { btnNarrowGear, "tab" },
            { btnNarrowAccount, "tab" },
            { btnWideOverview, "tab" },
            { btnWideItems, "tab" },
            { btnWideGear, "tab" },
            { btnWideAccount, "tab" },
        }
        for _, pair in ipairs(buttonsToStyle) do
            Theme:StyleButton(pair[1], pair[2])
        end
        local curSub = panel._subTab or "overview"
        Theme:SetButtonActive(btnNarrowAlts, curSub == "alts", "tab")
        Theme:SetButtonActive(btnNarrowOverview, curSub == "overview", "tab")
        Theme:SetButtonActive(btnNarrowItems, curSub == "items", "tab")
        Theme:SetButtonActive(btnNarrowGear, curSub == "gear", "tab")
        Theme:SetButtonActive(btnNarrowAccount, curSub == "account", "tab")
        Theme:SetButtonActive(btnWideOverview, curSub == "overview", "tab")
        Theme:SetButtonActive(btnWideItems, curSub == "items", "tab")
        Theme:SetButtonActive(btnWideGear, curSub == "gear", "tab")
        Theme:SetButtonActive(btnWideAccount, curSub == "account", "tab")
        if panel._worldBtn then
            Theme:StyleButton(panel._worldBtn, "default")
            local wScope = AltUI.NormalizeWorldScope(panel._worldScope)
            Theme:SetIconToggle(panel._worldBtn, wScope ~= "pool", { 0.35, 0.78, 1.0 })
        end
        local hasItemFilter = (panel._bagSource and panel._bagSource ~= "all")
            or (panel._itemCategory and panel._itemCategory ~= "all")
            or ((panel._minQuality or 0) > 0)
        Theme:SetIconToggle(filterBtn, hasItemFilter == true, { 0.96, 0.76, 0.22 })
        Theme:SetIconToggle(scopeBtn, panel._allAltsScope == true, { 0.35, 0.78, 1.0 })
        Theme:SetIconToggle(viewModeBtn, panel._viewMode == "list", { 0.96, 0.76, 0.22 })
        Theme:AutoFitButton(rosterAccountBtn, 52, 10, 82)
        rosterAccountBtn:SetHeight(20)
        Theme:SetIconToggle(rosterSortBtn, panel._sortBy ~= "recent", { 0.35, 0.78, 1.0 })
        Theme:AutoFitButton(btnActions, 64, 12, 108)
        if altRemoveModal and altRemoveModal:IsShown() then
            EnsureAltRemoveModal()
        end

        for _, ob in ipairs(overviewBars) do
            Theme:ApplyBackdrop(ob, "inset", p)
        end
        for _, hb in ipairs({ charHelpBtn, headerHelpBtn }) do
            if hb and hb.RefreshTheme then hb:RefreshTheme() end
        end
        accountMatrix.RefreshTheme()
        refreshOverviewThumb()
        Theme:ApplyBackdrop(rosterPane, (Theme.IsBlizzard and Theme:IsBlizzard(p)) and "inset" or "surface", p)
        Theme:ApplyBackdrop(inspectorPane, (Theme.IsBlizzard and Theme:IsBlizzard(p)) and "inset" or "surface", p)
        Theme:ApplyBackdrop(itemsCard, "none", p)
        for _, sc in ipairs({ rosterScroll, bagGridScroll, bagListScroll, gearScroll }) do
            if sc and sc.RefreshTheme then
                sc:RefreshTheme()
                if not skipRender and sc.container and sc.container:IsShown() then
                    sc:Render()
                end
            end
        end
    end

    local isRefreshing = false

    local function RenderActiveSubView(altData, list, resetScroll)
        local isNarrow = IsNarrowLayout()
        local activeSub = panel._subTab or "overview"
        local isAcct = (activeSub == "account")
        if not isNarrow and activeSub == "alts" then
            activeSub = "overview"
        end
        local scopeArg = AltUI.NormalizeWorldScope(panel._worldScope)
        if panel._worldBtn then
            Theme:SetIconToggle(panel._worldBtn, scopeArg ~= "pool", { 0.35, 0.78, 1.0 })
        end
        if (not isNarrow and not isAcct) or activeSub == "alts" then
            local activeRosterCnt = 0
            for _, rec in ipairs(list) do
                if type(rec) == "table" and not rec.deleted then
                    activeRosterCnt = activeRosterCnt + 1
                end
            end
            rosterTitleLbl:SetText(("%s (%d)"):format(L["My Alts"], activeRosterCnt))
            Theme:SetIconToggle(rosterSortBtn, panel._sortBy ~= "recent", { 0.35, 0.78, 1.0 })
            local totGold = (Store and Store.GetTotalAltsGold and Store:GetTotalAltsGold(scopeArg, true)) or 0
            local curFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
            local byFac = (Store and Store.GetTotalAltsGoldByFaction and Store:GetTotalAltsGoldByFaction(scopeArg)) or nil
            local dualFac = byFac and (byFac.Alliance or 0) > 0 and (byFac.Horde or 0) > 0
            local facSuffix = (dualFac and curFac == "Alliance" and (" (" .. L["Alliance"] .. ")"))
                or (dualFac and curFac == "Horde" and (" (" .. L["Horde"] .. ")"))
                or ""
            local goldHeading
            if scopeArg == "all" then
                goldHeading = L["Total Gold (All Worlds)"]
            elseif scopeArg == "pool" then
                goldHeading = L["Total Server Gold"]
            else
                goldHeading = L["Total Gold (%s)"]:format(AltUI.GetWorldScopeLabel(scopeArg))
            end
            goldVaultLbl:SetText("|cffffd200" .. goldHeading .. facSuffix .. "|r")
            goldVaultVal:SetText(Compat.FormatMoney(totGold))
            if panel._worldHintBar and panel._goldBar then
                local showOtherHint = false
                if scopeArg == "all" then
                    local recordedWorlds = (Store and Store.GetRecordedAltWorlds and Store:GetRecordedAltWorlds()) or {}
                    showOtherHint = (#recordedWorlds <= 1)
                end
                panel._worldHintBar:SetShown(showOtherHint)
                rosterScroll.container:ClearAllPoints()
                rosterScroll.container:SetPoint("TOPLEFT", rosterHeader, "BOTTOMLEFT", 2, -2)
                rosterScroll.container:SetPoint("BOTTOMRIGHT", showOtherHint and panel._worldHintBar or panel._goldBar, "TOPRIGHT", -2, 2)
            end
            local rosterEmpty = (scopeArg == "pool" or scopeArg == "all") and L["No characters recorded yet."] or L["No alts recorded in this world yet."]
            if rosterScroll and rosterScroll.SetRowHeight then
                local hiSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("highlight")) or 13
                local capSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("caption")) or 12
                local metaSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("meta")) or 11
                local wantAltRowH = math.max(58, math.floor(hiSz + capSz + metaSz + 22))
                if rosterScroll._scLastAltRowH ~= wantAltRowH then
                    rosterScroll._scLastAltRowH = wantAltRowH
                    rosterScroll:SetRowHeight(wantAltRowH)
                end
            end
            rosterScroll:SetData(list, rosterEmpty, resetScroll)
        end
        if charHeader and Theme and Theme.GetRoleFontSize then
            local headSz = Theme:GetRoleFontSize("heading") or 14
            local capSz = Theme:GetRoleFontSize("caption") or 12
            local wantHdrH = math.max(38, math.floor(headSz + capSz + 12))
            if math.abs((charHeader:GetHeight() or 38) - wantHdrH) >= 1 then
                charHeader:SetHeight(wantHdrH)
            end
        end
        if (not isNarrow) or activeSub ~= "alts" then
            if activeSub ~= "account" then
                RenderCharHeader(altData)
            end
            if activeSub == "overview" then
                RenderOverview(altData, resetScroll)
            elseif activeSub == "items" then
                RenderItems(altData, resetScroll)
            elseif activeSub == "gear" then
                RenderGear(altData, resetScroll)
            elseif activeSub == "account" then
                accountMatrix.Render(list, isNarrow, resetScroll)
            end
        end
    end

    function panel:Relayout()
        if not self:IsShown() then return end
        RelayoutAltsPanel()
        local curW = math.floor((self:GetWidth() or 0) + 0.5)
        local needColsSync = false
        if panel._subTab == "items" and itemsFrame:IsShown() and panel._viewMode ~= "list" then
            local liveVpW = (bagGridScroll.viewport and bagGridScroll.viewport.GetWidth and bagGridScroll.viewport:GetWidth()) or 0
            if liveVpW >= 80 then
                local liveCols = math.max(1, math.min(AltUI.MAX_GRID_COLS or 14, math.floor((liveVpW - 8) / 38)))
                if panel._lastGridCols ~= liveCols then
                    needColsSync = true
                end
            end
        end
        if needColsSync or not self._lastRenderedW or math.abs(curW - self._lastRenderedW) >= 2 then
            self._lastRenderedW = curW
            local altData, list = GetSelectedAlt()
            SyncSubTabs(#list)
            RenderActiveSubView(altData, list, false)
        end
    end

    local function ExecutePanelRefreshBody()
        local myKey = CurrentAltKey()
        if not panel._userPickedAlt then
            panel._selectedKey = myKey
        end

        local altData, list = GetSelectedAlt()
        local isNarrow = IsNarrowLayout()
        if isNarrow and not panel._narrowTabPicked then
            panel._subTab = (#list >= 2) and "alts" or "overview"
        elseif (not isNarrow) and panel._subTab == "alts" then
            panel._subTab = "overview"
        end

        panel._lastNarrowAltCount = #list
        Theme:SetButtonText(btnNarrowAlts, ("%s (%d)"):format(L["Alts"], #list))
        RelayoutAltsPanel(#list)
        SyncSubTabs(#list)

        if altData then
            Theme:SetButtonText(charBtn, (altData.fullName or altData.name or altData.key) .. "  v")
        else
            Theme:SetButtonText(charBtn, L["Select Character"])
        end

        RenderActiveSubView(altData, list, panel._pendingResetScroll)
        local curThemeKey = Theme.GetThemeName and Theme:GetThemeName() or "blizzard"
        if panel._scLastThemeKey ~= curThemeKey then
            panel._scLastThemeKey = curThemeKey
            panel:RefreshTheme(true)
        end
        SyncSubTabs(#list)
    end

    function panel:Refresh(resetScroll)
        if isRefreshing then return end
        if not self:IsShown() then
            self._dirty = true
            return
        end
        self._dirty = false
        self._pendingResetScroll = resetScroll
        isRefreshing = true
        local errFn = (type(geterrorhandler) == "function" and geterrorhandler()) or tostring
        xpcall(ExecutePanelRefreshBody, errFn)
        -- Always release lock so no subview error can permanently freeze character inspection.
        isRefreshing = false
        self._pendingResetScroll = nil
    end

    function panel:ApplyNavigation(opts)
        if type(opts) ~= "table" then return end
        if not self:IsShown() then
            self._pendingNav = opts
        else
            self._preserveSubTabOnReparent = true
        end
        if opts.altSubTab and opts.altSubTab ~= "" then
            self._subTab = opts.altSubTab
            self._narrowTabPicked = true
        end
        if opts.altBagSource and opts.altBagSource ~= "" then
            self._bagSource = opts.altBagSource
        end
        if opts.altViewMode and (opts.altViewMode == "list" or opts.altViewMode == "grid") then
            self._viewMode = opts.altViewMode
        elseif opts.altBagSource == "recipes" then
            self._viewMode = "list"
        end
        if opts.altAllAlts ~= nil then
            self._allAltsScope = opts.altAllAlts == true
        end
        if opts.altSearch ~= nil and bagSearch and bagSearch.SetText then
            panel._suppressSearchOnce = true
            bagSearch:SetText(Compat.CleanInput(opts.altSearch) or "")
            panel._suppressSearchOnce = nil
        end
        self._dirty = true
        if self:IsShown() then
            self:Refresh(true)
        end
    end

    panel:SetScript("OnShow", function()
        isRefreshing = false
        panel._preserveSubTabOnReparent = nil
        if panel._pendingNav then
            local pNav = panel._pendingNav
            panel._pendingNav = nil
            panel:ApplyNavigation(pNav)
        end
        if ns.Alts and ns.Alts.Snapshot and panel._selectedKey == CurrentAltKey() then
            local nowSnap = (GetTime and GetTime()) or 0
            if (not ns.Alts._lastOpenSnapAt) or (nowSnap - ns.Alts._lastOpenSnapAt) >= 0.75 then
                ns.Alts._lastOpenSnapAt = nowSnap
                pcall(ns.Alts.Snapshot, ns.Alts, false)
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if panel:IsShown() then
                    if panel._dirty then
                        panel:Refresh(false)
                    else
                        panel:Relayout()
                    end
                end
            end)
            C_Timer.After(0.15, function()
                if panel:IsShown() and ns.Alts and ns.Alts.VerifyAccountAltsExistence then
                    ns.Alts:VerifyAccountAltsExistence()
                end
            end)
        else
            panel:Refresh(false)
        end
    end)

    panel:SetScript("OnHide", function()
        isRefreshing = false
        panel._lastLayoutSig = nil
        panel._scSubTabAnchorSig = nil
        panel._lastRenderedW = nil
        panel._lastGridCols = nil
        itemsToolbar._scToolbarSig = nil
        itemsToolbar._scSingleRow = nil
        if panel._preserveSubTabOnReparent then
            panel._preserveSubTabOnReparent = nil
        else
            panel._userPickedAlt = false
            panel._narrowTabPicked = false
            panel._subTab = "overview"
        end
    end)

    panel:SetScript("OnSizeChanged", function()
        if not panel:IsShown() then return end
        panel._resizeToken = (panel._resizeToken or 0) + 1
        local token = panel._resizeToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, function()
                if panel:IsShown() and panel._resizeToken == token then
                    panel:Relayout()
                end
            end)
        else
            panel:Relayout()
        end
    end)

    if ns.On then
        ns:On("ALTS_UPDATED", function()
            if panel:IsShown() and not isRefreshing then
                panel:Refresh(false)
            end
        end)
        ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
            if panel:IsShown() and not isRefreshing then
                panel:Refresh(false)
            else
                panel._dirty = true
            end
        end)
    end

    panel:RefreshTheme()
    return panel
end

--------------------------------------------------------------------------------
-- Searchable Battle.net Friend Picker Modal (Watchlist All-Alts Tracker)
--------------------------------------------------------------------------------

function SocialPanels:OpenBNetWatchlistPickerModal()
    if self._openBNetWatchlistPickerModalImpl then
        return self:_openBNetWatchlistPickerModalImpl()
    end
    LoadSocialModals(function()
        if SocialPanels._openBNetWatchlistPickerModalImpl then SocialPanels:_openBNetWatchlistPickerModalImpl() end
    end, ":bnetPicker")
end

function SocialPanels:OpenFolderBatchModal(initialFolder)
    if self._openFolderBatchModalImpl then
        return self:_openFolderBatchModalImpl(initialFolder)
    end
    LoadSocialModals(function()
        if SocialPanels._openFolderBatchModalImpl then SocialPanels:_openFolderBatchModalImpl(initialFolder) end
    end, ":folderBatch")
end



SocialPanels._modalExt = {
    WHITE8X8 = WHITE8X8,
    PROF_LABELS = PROF_LABELS,
    AddHelp = AddHelp,
    DEFAULT_FOLDER_PRESETS = DEFAULT_FOLDER_PRESETS,
    LayoutButtonFlow = LayoutButtonFlow,
    BuildOrUpdateGroupFramesPreview = BuildOrUpdateGroupFramesPreview,
    ResolveWritableScheduleTarget = ResolveWritableScheduleTarget,
}

function SocialPanels:TrimRuntimeCaches(hardTrim)
    local vp = self._activeChatVp
    if vp and vp.TrimMemory and ((not vp:IsShown()) or hardTrim) then
        vp:TrimMemory()
    end
    local cp = self._chatPanel
    if cp and cp.msgFrame and cp.msgFrame.TrimMemory and ((not cp:IsShown()) or hardTrim) then
        cp.msgFrame:TrimMemory()
    end
end

function SocialPanels:FlushActiveChatDraft()
    local panel = self._activeChatHubPanel
    if not (panel and panel._hubReplyInput and ns.Chat and ns.Chat.SetQuickReplyDraft) then
        return
    end
    local slotKey = panel._lastDraftSlotKey or panel._lastDraftThreadKey or ns.Chat.activeThreadKey
    if not (type(slotKey) == "string" and slotKey ~= "") then
        return
    end
    if panel._composeState and panel._composeState.mode == "edit" then
        ns.Chat:SetQuickReplyDraft(slotKey, panel._composeState.prevDraft or "")
        return
    end
    local rawTxt = panel._hubReplyInput:GetText() or ""
    local cleanTrim = (Compat and Compat.Trim and Compat.Trim(rawTxt)) or rawTxt:match("^%s*(.-)%s*$") or ""
    if cleanTrim:sub(1, 1) == "/" then
        return
    end
    ns.Chat:SetQuickReplyDraft(slotKey, (cleanTrim ~= "") and rawTxt or "")
end

if Theme and Theme.RegisterListener then
    Theme:RegisterListener(function()
        local p = Theme:GetPalette()
        for _, entry in ipairs(SocialPanels._trackedModals or {}) do
            local m = entry and entry.frame
            if m and m.IsShown and m:IsShown() then
                if m._solidOpaqueBg and p and p.windowBg then
                    m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
                end
                Theme:ApplyBackdrop(m, "window", p)
                local titleObj = m.title or m._title or m.titleFs
                if titleObj and titleObj.SetTextColor and p then
                    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
                    titleObj:SetTextColor(gc[1], gc[2], gc[3])
                end
                if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end
                if m.list and m.list.RefreshTheme then m.list:RefreshTheme() end
                SocialPanels._RefreshModalSubtreeTheme(m, p, 4)
                if type(entry.refresh) == "function" then
                    entry.refresh(m, p)
                end
                if Theme.SyncSubtreeLayers then
                    Theme:SyncSubtreeLayers(m, 8)
                end
            end
        end
    end)
end

ns:On("SETTINGS_UPDATED", function()
    if SocialPanels.SyncGroupFrameHoverSizer then
        SocialPanels:SyncGroupFrameHoverSizer()
    end
end)
if C_Timer and C_Timer.After then
    C_Timer.After(1.2, function()
        if SocialPanels.SyncGroupFrameHoverSizer then
            SocialPanels:SyncGroupFrameHoverSizer()
        end
    end)
end
