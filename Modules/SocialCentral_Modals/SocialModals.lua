local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Theme = ns.Theme
local Compat = ns.Compat
local Safe = ns.Safe
local Store = ns.Store
local SocialPanels = ns.SocialPanels
if not (SocialPanels and SocialPanels._modalExt) then return end
local _ext = SocialPanels._modalExt
local WHITE8X8 = _ext.WHITE8X8
local PROF_LABELS = _ext.PROF_LABELS
local AddHelp = _ext.AddHelp
local DEFAULT_FOLDER_PRESETS = _ext.DEFAULT_FOLDER_PRESETS
local LayoutButtonFlow = _ext.LayoutButtonFlow
local BuildOrUpdateGroupFramesPreview = _ext.BuildOrUpdateGroupFramesPreview
local ResolveWritableScheduleTarget = _ext.ResolveWritableScheduleTarget

function SocialPanels:_openSocialMetaModalImpl(displayName, rawKey, contextItem)
    local socialEntry = (ns.Social and ns.Social.GetDirectoryEntry and ns.Social:GetDirectoryEntry(rawKey or displayName)) or nil
    local dirEntry = socialEntry or contextItem or nil

    local isExplicitBNetOnly = (dirEntry and dirEntry.hasCharacterName == false)
        or (contextItem and contextItem.hasCharacterName == false)
    local charKey = nil
    if not isExplicitBNetOnly then
        if dirEntry and dirEntry.lookupKey and dirEntry.lookupKey ~= "" then
            charKey = dirEntry.lookupKey
        elseif contextItem and contextItem.lookupKey and contextItem.lookupKey ~= "" then
            charKey = contextItem.lookupKey
        elseif type(rawKey) == "string" and rawKey ~= "" then
            charKey = rawKey
        elseif type(displayName) == "string" and displayName ~= "" then
            charKey = displayName
        end
        if charKey and (charKey:find("#", 1, true) or charKey:find("|K", 1, true) or charKey:find("|k", 1, true) or charKey:find("@", 1, true)) then
            charKey = nil
        end
    end

    local bnetAccountID = (dirEntry and dirEntry.bnetAccountID) or (contextItem and contextItem.bnetAccountID) or nil
    local isCharFriend = dirEntry and dirEntry.sources and dirEntry.sources.friend == true
    local isBNetFriend = dirEntry and dirEntry.sources and dirEntry.sources.bnet == true and bnetAccountID ~= nil
    local allowSocialCard = charKey ~= nil
    if not allowSocialCard and not isBNetFriend then
        return
    end

    if not SocialPanels._metaModal then
        local m = CreateFrame("Frame", "SocialCentralMetaModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(488, 456)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 850)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_social_meta" })
        table.insert(UISpecialFrames, "SocialCentralMetaModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        m.title = title
        if Theme.DecorateSectionHeader then
            Theme:DecorateSectionHeader(m, title, 396)
        end

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                m.folderIn:ClearFocus()
                m.nickIn:ClearFocus()
                m.mainIn:ClearFocus()
                m.noteIn:ClearFocus()
                m.nativeNoteIn:ClearFocus()
                if m.bnetNoteIn then m.bnetNoteIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Social Card & Friend Notes"],
            L["Organizes players with Favorite, Social Folders, Good/Avoid relationship tags, linked Main/Alts, personal Social Card notes, and native WoW/Battle.net Friend Notes."],
            L["Social Card fields are stored safely by character name (never saving Real ID or BattleTag), while Blizzard Friend Note updates your official Friend/Battle.net note outside combat."],
            "RIGHT",
            "LEFT",
            -6,
            0
        )

        local fLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fLbl:SetJustifyH("LEFT")
        fLbl:SetWordWrap(false)
        fLbl:SetText(L["Social Folder (e.g. M+ Team, Guild Core):"])
        m.fLbl = fLbl

        local fIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 24 })
        m.folderIn = fIn

        local folderPickBtn = Theme:CreateButton(m, 26, 24, "v", "default")
        folderPickBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                if root.SetScrollMode then root:SetScrollMode(240) end
                root:CreateTitle(L["Choose Social Folder"])
                local existing = Store and Store.GetSocialFolders and Store:GetSocialFolders() or {}
                local seen = {}
                for _, fn in ipairs(existing) do
                    seen[fn] = true
                    root:CreateButton(fn, function()
                        fIn:SetText(fn)
                    end)
                end
                if #existing > 0 then root:CreateDivider() end
                for _, def in ipairs(DEFAULT_FOLDER_PRESETS) do
                    local lbl = L[def] or def
                    if not seen[lbl] then
                        root:CreateButton(lbl, function()
                            fIn:SetText(lbl)
                        end)
                    end
                end
                root:CreateDivider()
                root:CreateButton("|cff9da7b5" .. L["No Folder (Clear)"] .. "|r", function()
                    fIn:SetText("")
                end)
            end)
        end)
        m.folderPickBtn = folderPickBtn

        local chipBtns = {}
        for i = 1, 5 do
            local cb = Theme:CreateButton(m, 64, 18, "", "default")
            cb:SetScript("OnClick", function(self)
                if self._folderVal then
                    fIn:SetText(self._folderVal)
                end
            end)
            chipBtns[i] = cb
        end
        m.chipBtns = chipBtns

        local nickLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nickLbl:SetJustifyH("LEFT")
        nickLbl:SetWordWrap(false)
        nickLbl:SetText(L["Personal Nickname (shown in lists, Tooltips & Official Chat):"])
        m.nickLbl = nickLbl

        local nickIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 28 })
        m.nickIn = nickIn

        local mainLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        mainLbl:SetJustifyH("LEFT")
        mainLbl:SetWordWrap(false)
        mainLbl:SetText(L["Linked Main Character (optional):"])
        m.mainLbl = mainLbl

        local mainIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 32 })
        m.mainIn = mainIn

        local altsLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        altsLbl:SetJustifyH("LEFT")
        altsLbl:SetWordWrap(true)
        altsLbl:SetTextColor(0.66, 0.74, 0.84)
        m.altsLbl = altsLbl

        local noteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        noteLbl:SetJustifyH("LEFT")
        noteLbl:SetWordWrap(false)
        noteLbl:SetText(L["Social Note:"])
        m.noteLbl = noteLbl

        local noteIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 60, insertLinkMode = "full" })
        m.noteIn = noteIn

        local nativeNoteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nativeNoteLbl:SetJustifyH("LEFT")
        nativeNoteLbl:SetWordWrap(false)
        m.nativeNoteLbl = nativeNoteLbl

        local nativeNoteIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 48 })
        m.nativeNoteIn = nativeNoteIn

        local bnetNoteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bnetNoteLbl:SetJustifyH("LEFT")
        bnetNoteLbl:SetWordWrap(false)
        bnetNoteLbl:SetText(L["Battle.net Friend Note:"])
        m.bnetNoteLbl = bnetNoteLbl

        local bnetNoteIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 120 })
        m.bnetNoteIn = bnetNoteIn

        local btnFav = Theme:CreateButton(m, 104, 22, "* " .. L["Favorite"], "default")
        Theme:AutoFitButton(btnFav, 88, 12, 122)
        m.btnFav = btnFav

        local btnFlagGood = Theme:CreateButton(m, 144, 22, L["Good Partner (+)"], "default")
        Theme:AutoFitButton(btnFlagGood, 112, 12, 168)
        m.btnFlagGood = btnFlagGood

        local btnFlagAvoid = Theme:CreateButton(m, 130, 22, L["Flag: Avoid"], "default")
        Theme:AutoFitButton(btnFlagAvoid, 100, 12, 152)
        m.btnFlagAvoid = btnFlagAvoid

        local function SyncActionButtons()
            Theme:SetButtonActive(btnFav, m._pendingFav == true, "primary")
            Theme:SetButtonActive(btnFlagGood, m._pendingFlag == "GOOD", "primary")
            Theme:SetButtonActive(btnFlagAvoid, m._pendingFlag == "AVOID", "danger")
        end
        m.SyncFlagButtons = SyncActionButtons

        btnFav:SetScript("OnClick", function()
            m._pendingFav = not (m._pendingFav == true)
            SyncActionButtons()
        end)
        btnFlagGood:SetScript("OnClick", function()
            m._pendingFlag = (m._pendingFlag == "GOOD") and "" or "GOOD"
            SyncActionButtons()
        end)
        btnFlagAvoid:SetScript("OnClick", function()
            m._pendingFlag = (m._pendingFlag == "AVOID") and "" or "AVOID"
            SyncActionButtons()
            if m._pendingFlag == "AVOID" and noteIn and noteIn:IsShown() and (noteIn:GetText() or "") == "" and noteIn.SetFocus then
                noteIn:SetFocus()
            end
        end)

        local btnSave = Theme:CreateButton(m, 92, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 78, 16, 124)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 92, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 78, 16, 124)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        m.btnCancel = btnCancel

        local btnAcctIgnore = Theme:CreateButton(m, 124, 24, L["Account Ignore..."], "danger")
        Theme:AutoFitButton(btnAcctIgnore, 112, 16, 244)
        btnAcctIgnore:SetPoint("BOTTOMLEFT", 16, 14)
        m.btnAcctIgnore = btnAcctIgnore

        btnCancel:SetScript("OnClick", function()
            fIn:ClearFocus()
            nickIn:ClearFocus()
            mainIn:ClearFocus()
            noteIn:ClearFocus()
            nativeNoteIn:ClearFocus()
            bnetNoteIn:ClearFocus()
            m:Hide()
        end)
        for _, box in ipairs({ fIn, nickIn, mainIn, noteIn, nativeNoteIn, bnetNoteIn }) do
            box:SetScript("OnEscapePressed", function() m:Hide() end)
        end

        SocialPanels._metaModal = m
        SocialPanels:TrackModal(m)
    end

    local meta = (allowSocialCard and Store and Store:GetSocialMeta(charKey)) or {}
    local curFav = false
    if allowSocialCard and Store and Store.IsSocialFavorite then
        curFav = Store:IsSocialFavorite(charKey)
    end

    Theme:ApplyBackdrop(SocialPanels._metaModal, "window")
    Theme:StyleButton(SocialPanels._metaModal.topCloseBtn, "default")
    if SocialPanels._metaModal.folderPickBtn then Theme:StyleButton(SocialPanels._metaModal.folderPickBtn, "default") end
    Theme:StyleButton(SocialPanels._metaModal.btnSave, "primary")
    Theme:StyleButton(SocialPanels._metaModal.btnCancel, "default")
    Theme:StyleButton(SocialPanels._metaModal.btnFav, "default")
    Theme:StyleButton(SocialPanels._metaModal.btnFlagGood, "default")
    Theme:StyleButton(SocialPanels._metaModal.btnFlagAvoid, "danger")
    if SocialPanels._metaModal.helpBtn and SocialPanels._metaModal.helpBtn.RefreshTheme then
        SocialPanels._metaModal.helpBtn:RefreshTheme()
    end

    local safeModalTitle = displayName or charKey or ""
    if Compat.IsStreamerMode and Compat.IsStreamerMode()
        and (isExplicitBNetOnly or tostring(safeModalTitle):find("#", 1, true))
        and Compat.MaskStreamerBNetName
    then
        safeModalTitle = Compat.MaskStreamerBNetName(safeModalTitle)
    end
    SocialPanels._metaModal.title:SetText(L["Social Card: %s"]:format(safeModalTitle))

    -- Dynamically stack visible sections cleanly with zero overlap.
    local y = -44
    if allowSocialCard then
        SocialPanels._metaModal.fLbl:Show()
        SocialPanels._metaModal.fLbl:ClearAllPoints()
        SocialPanels._metaModal.fLbl:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.fLbl:SetPoint("TOPRIGHT", -16, y)
        y = y - 16

        if SocialPanels._metaModal.folderPickBtn then
            SocialPanels._metaModal.folderPickBtn:Show()
            SocialPanels._metaModal.folderPickBtn:ClearAllPoints()
            SocialPanels._metaModal.folderPickBtn:SetPoint("TOPRIGHT", SocialPanels._metaModal, "TOPRIGHT", -16, y)
        end
        SocialPanels._metaModal.folderIn:Show()
        SocialPanels._metaModal.folderIn:ClearAllPoints()
        SocialPanels._metaModal.folderIn:SetPoint("TOPLEFT", 16, y)
        if SocialPanels._metaModal.folderPickBtn then
            SocialPanels._metaModal.folderIn:SetPoint("RIGHT", SocialPanels._metaModal.folderPickBtn, "LEFT", -6, 0)
        else
            SocialPanels._metaModal.folderIn:SetPoint("RIGHT", SocialPanels._metaModal, "RIGHT", -16, 0)
        end
        SocialPanels._metaModal.folderIn:SetText(meta and meta.folder or "")
        y = y - 28

        -- Populate folder chips: existing user folders first, then curated defaults.
        local chipList, seenChip = {}, {}
        if Store and Store.GetSocialFolders then
            for _, fn in ipairs(Store:GetSocialFolders()) do
                if #chipList < 5 and not seenChip[fn] then
                    seenChip[fn] = true
                    chipList[#chipList + 1] = fn
                end
            end
        end
        for _, def in ipairs(DEFAULT_FOLDER_PRESETS) do
            if #chipList < 5 and not seenChip[def] then
                seenChip[def] = true
                chipList[#chipList + 1] = def
            end
        end
        local cx = 16
        for i, cb in ipairs(SocialPanels._metaModal.chipBtns) do
            local fn = chipList[i]
            if fn then
                local chipLabel = (fn == "Dungeons" or fn == "Raid" or fn == "PvP" or fn == "Craft") and (L[fn] or fn) or fn
                cb._folderVal = chipLabel
                Theme:StyleButton(cb, "default")
                Theme:SetButtonText(cb, chipLabel)
                Theme:AutoFitButton(cb, 42, 12, 108)
                local cw = cb:GetWidth() or 60
                if (cx + cw) <= 472 then
                    cb:ClearAllPoints()
                    cb:SetPoint("TOPLEFT", SocialPanels._metaModal, "TOPLEFT", cx, y)
                    cb:Show()
                    cx = cx + cw + 6
                else
                    cb:Hide()
                end
            else
                cb:Hide()
            end
        end
        y = y - 26

        SocialPanels._metaModal.nickLbl:Show()
        SocialPanels._metaModal.nickLbl:ClearAllPoints()
        SocialPanels._metaModal.nickLbl:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.nickLbl:SetPoint("TOPRIGHT", -16, y)
        y = y - 16

        SocialPanels._metaModal.nickIn:Show()
        SocialPanels._metaModal.nickIn:ClearAllPoints()
        SocialPanels._metaModal.nickIn:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.nickIn:SetPoint("RIGHT", SocialPanels._metaModal, "RIGHT", -16, 0)
        SocialPanels._metaModal.nickIn:SetText(meta and meta.nickname or "")
        y = y - 28

        SocialPanels._metaModal.mainLbl:Show()
        SocialPanels._metaModal.mainLbl:ClearAllPoints()
        SocialPanels._metaModal.mainLbl:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.mainLbl:SetPoint("TOPRIGHT", -16, y)
        y = y - 16

        SocialPanels._metaModal.mainIn:Show()
        SocialPanels._metaModal.mainIn:ClearAllPoints()
        SocialPanels._metaModal.mainIn:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.mainIn:SetPoint("RIGHT", SocialPanels._metaModal, "RIGHT", -16, 0)
        SocialPanels._metaModal.mainIn:SetText(meta and meta.mainName or "")
        y = y - 28

        local linkedAlts = Store and Store.GetLinkedAltsForCharacter and Store:GetLinkedAltsForCharacter(charKey)
        if linkedAlts and #linkedAlts > 0 then
            SocialPanels._metaModal.altsLbl:ClearAllPoints()
            SocialPanels._metaModal.altsLbl:SetPoint("TOPLEFT", 16, y)
            SocialPanels._metaModal.altsLbl:SetPoint("TOPRIGHT", -16, y)
            SocialPanels._metaModal.altsLbl:SetText(L["Linked Alts"] .. ": " .. table.concat(linkedAlts, ", "))
            SocialPanels._metaModal.altsLbl:Show()
            y = y - 18
        else
            SocialPanels._metaModal.altsLbl:Hide()
        end

        SocialPanels._metaModal.noteLbl:Show()
        SocialPanels._metaModal.noteLbl:ClearAllPoints()
        SocialPanels._metaModal.noteLbl:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.noteLbl:SetPoint("TOPRIGHT", -16, y)
        y = y - 16

        SocialPanels._metaModal.noteIn:Show()
        SocialPanels._metaModal.noteIn:ClearAllPoints()
        SocialPanels._metaModal.noteIn:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.noteIn:SetPoint("RIGHT", SocialPanels._metaModal, "RIGHT", -16, 0)
        SocialPanels._metaModal.noteIn:SetText(meta and meta.note or "")
        y = y - 30
    else
        SocialPanels._metaModal.fLbl:Hide()
        SocialPanels._metaModal.folderIn:Hide()
        if SocialPanels._metaModal.folderPickBtn then SocialPanels._metaModal.folderPickBtn:Hide() end
        for _, cb in ipairs(SocialPanels._metaModal.chipBtns) do cb:Hide() end
        SocialPanels._metaModal.nickLbl:Hide()
        SocialPanels._metaModal.nickIn:Hide()
        SocialPanels._metaModal.mainLbl:Hide()
        SocialPanels._metaModal.mainIn:Hide()
        SocialPanels._metaModal.altsLbl:Hide()
        SocialPanels._metaModal.noteLbl:Hide()
        SocialPanels._metaModal.noteIn:Hide()
    end

    local showCharNote = isCharFriend == true
    local showBNetNote = isBNetFriend == true
    local initialCharNote = (dirEntry and dirEntry.friendNote) or ""
    local initialBNetNote = (dirEntry and dirEntry.bnetNote) or ""
    if showCharNote then
        SocialPanels._metaModal.nativeNoteLbl:SetText(L["Blizzard Friend Note (synced with WoW Friends):"])
        SocialPanels._metaModal.nativeNoteIn:SetMaxLetters(48)
        SocialPanels._metaModal.nativeNoteLbl:ClearAllPoints()
        SocialPanels._metaModal.nativeNoteLbl:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.nativeNoteLbl:SetPoint("TOPRIGHT", -16, y)
        SocialPanels._metaModal.nativeNoteLbl:Show()
        y = y - 16

        SocialPanels._metaModal.nativeNoteIn:ClearAllPoints()
        SocialPanels._metaModal.nativeNoteIn:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.nativeNoteIn:SetPoint("RIGHT", SocialPanels._metaModal, "RIGHT", -16, 0)
        SocialPanels._metaModal.nativeNoteIn:SetText(initialCharNote)
        SocialPanels._metaModal.nativeNoteIn:Show()
        y = y - 30
    else
        SocialPanels._metaModal.nativeNoteLbl:Hide()
        SocialPanels._metaModal.nativeNoteIn:Hide()
    end
    if showBNetNote then
        SocialPanels._metaModal.bnetNoteLbl:ClearAllPoints()
        SocialPanels._metaModal.bnetNoteLbl:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.bnetNoteLbl:SetPoint("TOPRIGHT", -16, y)
        SocialPanels._metaModal.bnetNoteLbl:Show()
        y = y - 16

        SocialPanels._metaModal.bnetNoteIn:ClearAllPoints()
        SocialPanels._metaModal.bnetNoteIn:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.bnetNoteIn:SetPoint("RIGHT", SocialPanels._metaModal, "RIGHT", -16, 0)
        SocialPanels._metaModal.bnetNoteIn:SetText(initialBNetNote)
        SocialPanels._metaModal.bnetNoteIn:Show()
        y = y - 32
    else
        SocialPanels._metaModal.bnetNoteLbl:Hide()
        SocialPanels._metaModal.bnetNoteIn:Hide()
    end

    if allowSocialCard then
        SocialPanels._metaModal.btnFav:Show()
        SocialPanels._metaModal.btnFav:ClearAllPoints()
        SocialPanels._metaModal.btnFav:SetPoint("TOPLEFT", 16, y)
        SocialPanels._metaModal.btnFlagGood:Show()
        SocialPanels._metaModal.btnFlagGood:ClearAllPoints()
        SocialPanels._metaModal.btnFlagGood:SetPoint("LEFT", SocialPanels._metaModal.btnFav, "RIGHT", 6, 0)
        SocialPanels._metaModal.btnFlagAvoid:Show()
        SocialPanels._metaModal.btnFlagAvoid:ClearAllPoints()
        SocialPanels._metaModal.btnFlagAvoid:SetPoint("LEFT", SocialPanels._metaModal.btnFlagGood, "RIGHT", 6, 0)
        if SocialPanels._metaModal.btnAcctIgnore then
            local isIgn = Store and Store.IsAccountIgnored and Store:IsAccountIgnored(charKey)
            Theme:SetButtonText(SocialPanels._metaModal.btnAcctIgnore, isIgn and L["Edit Account Ignore..."] or L["Account Ignore..."])
            local wIgn = Theme:AutoFitButton(SocialPanels._metaModal.btnAcctIgnore, 112, 16, 244)
            local wCancel = (SocialPanels._metaModal.btnCancel and SocialPanels._metaModal.btnCancel:GetWidth()) or 92
            local wSave = (SocialPanels._metaModal.btnSave and SocialPanels._metaModal.btnSave:GetWidth()) or 92
            SocialPanels._metaModal:SetWidth(math.max(488, math.ceil(wIgn + wCancel + wSave + 64)))
            Theme:StyleButton(SocialPanels._metaModal.btnAcctIgnore, "danger")
            SocialPanels._metaModal.btnAcctIgnore:Show()
            SocialPanels._metaModal.btnAcctIgnore:SetScript("OnClick", function()
                SocialPanels._metaModal:Hide()
                SocialPanels:OpenAccountIgnoreModal(displayName or charKey, charKey)
            end)
        end
    else
        SocialPanels._metaModal.btnFav:Hide()
        SocialPanels._metaModal.btnFlagGood:Hide()
        SocialPanels._metaModal.btnFlagAvoid:Hide()
        if SocialPanels._metaModal.btnAcctIgnore then SocialPanels._metaModal.btnAcctIgnore:Hide() end
        SocialPanels._metaModal:SetWidth(488)
    end

    SocialPanels._metaModal:SetHeight(math.max(182, math.abs(y) + (allowSocialCard and 74 or 46)))

    SocialPanels._metaModal._pendingFav = curFav
    SocialPanels._metaModal._pendingFlag = (allowSocialCard and meta and meta.flag) or ""
    SocialPanels._metaModal.SyncFlagButtons()

    local function Commit()
        if allowSocialCard and Store and Store.SetSocialMeta then
            Store:SetSocialMeta(charKey, {
                folder = SocialPanels._metaModal.folderIn:GetText() or "",
                nickname = SocialPanels._metaModal.nickIn:GetText() or "",
                mainName = SocialPanels._metaModal.mainIn:GetText() or "",
                note = SocialPanels._metaModal.noteIn:GetText() or "",
                flag = SocialPanels._metaModal._pendingFlag or "",
                favorite = SocialPanels._metaModal._pendingFav == true,
            })
            if Store.TouchFriendPresence then
                Store:TouchFriendPresence(charKey, { favorite = SocialPanels._metaModal._pendingFav == true })
            end
            if ns.Chat and ns.Chat.InvalidateOfficialChatCache then
                ns.Chat:InvalidateOfficialChatCache()
            end
        end

        if showCharNote and Compat and Compat.SetCharacterFriendNote then
            local nextNative = SocialPanels._metaModal.nativeNoteIn:GetText() or ""
            if nextNative ~= initialCharNote then
                local savedOk = Compat.SetCharacterFriendNote(displayName or charKey, nextNative)
                if not savedOk and InCombatLockdown and InCombatLockdown() then
                    ns:Print("%s", L["Cannot update Blizzard friend note while in combat."])
                end
            end
        end
        if showBNetNote and Compat and Compat.SetBNetFriendNote then
            local nextBNet = SocialPanels._metaModal.bnetNoteIn:GetText() or ""
            if nextBNet ~= initialBNetNote then
                local savedOk = Compat.SetBNetFriendNote(bnetAccountID, nextBNet)
                if not savedOk and InCombatLockdown and InCombatLockdown() then
                    ns:Print("%s", L["Cannot update Blizzard friend note while in combat."])
                end
            end
        end

        SocialPanels._metaModal.folderIn:ClearFocus()
        SocialPanels._metaModal.nickIn:ClearFocus()
        SocialPanels._metaModal.mainIn:ClearFocus()
        SocialPanels._metaModal.noteIn:ClearFocus()
        SocialPanels._metaModal.nativeNoteIn:ClearFocus()
        SocialPanels._metaModal.bnetNoteIn:ClearFocus()
        SocialPanels._metaModal:Hide()
    end

    Theme:PrepareTopOverlayModal(SocialPanels._metaModal, 850, { aboveShownModals = true })
    SocialPanels._metaModal.btnSave:SetScript("OnClick", Commit)
    SocialPanels._metaModal.noteIn:SetScript("OnEnterPressed", Commit)
    SocialPanels._metaModal.nativeNoteIn:SetScript("OnEnterPressed", Commit)
    SocialPanels._metaModal.bnetNoteIn:SetScript("OnEnterPressed", Commit)
    SocialPanels._metaModal:Show()
    if SocialPanels._metaModal.Raise then SocialPanels._metaModal:Raise() end
    if allowSocialCard then
        SocialPanels._metaModal.folderIn:SetFocus()
    elseif showBNetNote then
        SocialPanels._metaModal.bnetNoteIn:SetFocus()
    else
        SocialPanels._metaModal.nativeNoteIn:SetFocus()
    end
end

local exportImportModal = nil

function SocialPanels:_openSocialExportImportModalImpl(focusImport)
    if not exportImportModal then
        local m = CreateFrame("Frame", "SocialCentralExportImportModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(486, 366)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 860)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_social_export" })
        table.insert(UISpecialFrames, "SocialCentralExportImportModal")

        local solidBg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        solidBg:SetAllPoints()
        solidBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        solidBg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
        m._solidOpaqueBg = solidBg

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Export / Import Social Data"])
        m.title = title
        if Theme.DecorateSectionHeader then
            Theme:DecorateSectionHeader(m, title, 390)
        end

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.editBox then m.editBox:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m, topCloseBtn,
            L["Help: Export / Import Social Data"],
            L["Generates a compact backup string containing your Account Ignores, Social Cards (nicknames, folders, notes, Good/Avoid flags), and Watchlist entries (no BattleTags saved)."],
            L["Press Ctrl+C to copy your backup string, or paste a received string and click 'Import & Merge' to merge entries safely without overwriting active timers."],
            "RIGHT", "LEFT", -6, 0
        )

        local desc = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", 16, -42)
        desc:SetPoint("TOPRIGHT", -16, -42)
        desc:SetJustifyH("LEFT")
        desc:SetWordWrap(true)
        desc:SetText(L["Press Ctrl+C to copy your SocialCentral backup, or paste a string below and click Import & Merge."])
        m.desc = desc

        local boxWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        boxWrap:SetPoint("TOPLEFT", 16, -74)
        boxWrap:SetPoint("BOTTOMRIGHT", -16, 70)
        Theme:ApplyBackdrop(boxWrap, "inset")
        m.boxWrap = boxWrap

        local sf = CreateFrame("ScrollFrame", "SocialCentralExportImportScroll", boxWrap, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 6, -6)
        sf:SetPoint("BOTTOMRIGHT", -26, 6)
        if Theme.StyleScrollFrame then Theme:StyleScrollFrame(sf) end
        m.scrollFrame = sf

        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
        eb:SetWidth(420)
        eb:SetScript("OnEscapePressed", function()
            eb:ClearFocus()
            m:Hide()
        end)
        sf:SetScrollChild(eb)
        m.editBox = eb

        local statusLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        statusLbl:SetPoint("TOPLEFT", boxWrap, "BOTTOMLEFT", 2, -6)
        statusLbl:SetPoint("TOPRIGHT", boxWrap, "BOTTOMRIGHT", -2, -6)
        statusLbl:SetJustifyH("LEFT")
        statusLbl:SetWordWrap(false)
        m.statusLbl = statusLbl

        local btnClose = Theme:CreateButton(m, 88, 24, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 78, 14, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 12)
        btnClose:SetScript("OnClick", function()
            eb:ClearFocus()
            m:Hide()
        end)
        m.btnClose = btnClose

        local btnImport = Theme:CreateButton(m, 134, 24, L["Import & Merge"], "primary")
        Theme:AutoFitButton(btnImport, 118, 18, 180)
        btnImport:SetPoint("RIGHT", btnClose, "LEFT", -8, 0)
        btnImport:SetScript("OnClick", function()
            if not (Store and Store.ImportSocialDataString) then return end
            local ok, igC, mC, wC = Store:ImportSocialDataString(eb:GetText() or "")
            if ok then
                statusLbl:SetTextColor(0.28, 0.92, 0.50)
                statusLbl:SetText(string.format(
                    L["Imported %s, %s & %s."],
                    (igC == 1) and L["1 ignore"] or string.format(L["%d ignores"], igC),
                    (mC == 1) and L["1 note"] or string.format(L["%d notes"], mC),
                    (wC == 1) and L["1 watchlist entry"] or string.format(L["%d watchlist entries"], wC)
                ))
                if ns.UI and ns.UI.Refresh then ns.UI:Refresh(true) end
            else
                statusLbl:SetTextColor(1.0, 0.35, 0.35)
                statusLbl:SetText(L["Invalid backup string. Ensure it begins with 'SC1'."])
            end
        end)
        m.btnImport = btnImport

        local btnRefreshExp = Theme:CreateButton(m, 130, 24, L["Generate Export"], "default")
        Theme:AutoFitButton(btnRefreshExp, 114, 18, 180)
        btnRefreshExp:SetPoint("BOTTOMLEFT", 16, 12)
        btnRefreshExp:SetScript("OnClick", function()
            if not (Store and Store.ExportSocialDataString) then return end
            local str, igC, mC, wC = Store:ExportSocialDataString()
            eb:SetText(str or "")
            eb:SetFocus()
            eb:HighlightText()
            statusLbl:SetTextColor(0.55, 0.85, 1.0)
            statusLbl:SetText(string.format(
                L["Ready to copy: %s, %s, %s."],
                (igC == 1) and L["1 ignore"] or string.format(L["%d ignores"], igC),
                (mC == 1) and L["1 note"] or string.format(L["%d notes"], mC),
                (wC == 1) and L["1 watchlist entry"] or string.format(L["%d watchlist entries"], wC)
            ))
        end)
        m.btnRefreshExp = btnRefreshExp

        exportImportModal = m
        SocialPanels:TrackModal(m)
    end

    local m = exportImportModal
    Theme:ApplyBackdrop(m, "window")
    Theme:ApplyBackdrop(m.boxWrap, "inset")
    if m.scrollFrame and Theme.StyleScrollFrame then Theme:StyleScrollFrame(m.scrollFrame) end
    Theme:StyleButton(m.topCloseBtn, "default")
    Theme:StyleButton(m.btnClose, "default")
    Theme:StyleButton(m.btnImport, "primary")
    Theme:StyleButton(m.btnRefreshExp, "default")
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    Theme:PrepareTopOverlayModal(m, 860)

    if focusImport then
        m.editBox:SetText("")
        m.statusLbl:SetTextColor(0.75, 0.82, 0.90)
        m.statusLbl:SetText(L["Paste your SC1 backup text above and click Import & Merge."])
    elseif Store and Store.ExportSocialDataString then
        local str, igC, mC, wC = Store:ExportSocialDataString()
        m.editBox:SetText(str or "")
        m.statusLbl:SetTextColor(0.55, 0.85, 1.0)
        m.statusLbl:SetText(string.format(
            L["Ready to copy: %s, %s, %s."],
            (igC == 1) and L["1 ignore"] or string.format(L["%d ignores"], igC),
            (mC == 1) and L["1 note"] or string.format(L["%d notes"], mC),
            (wC == 1) and L["1 watchlist entry"] or string.format(L["%d watchlist entries"], wC)
        ))
    end
    m:Show()
    if m.Raise then m:Raise() end
    m.editBox:SetFocus()
    if not focusImport then
        m.editBox:HighlightText()
    end
end

function SocialPanels:_openProfessionModalImpl()
    local profs = ns.Clan and ns.Clan.PROFESSIONS or {}

    if not SocialPanels._profModal then
        local m = CreateFrame("Frame", "SocialCentralProfModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(526, 372)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 850)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_professions" })
        table.insert(UISpecialFrames, "SocialCentralProfModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["My Clan Professions"])

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.noteIn then m.noteIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.profModalHelp = AddHelp(
            m,
            topCloseBtn,
            L["Help: Profession Auto-Detect & Guild Note"],
            L["Detects your character's current professions and skill ranks automatically, and lets you publish a compact tag to your Guild Public Note."],
            L["Click 'Auto-Detect' to pull your live professions, or click 'Publish Note' so all guildmates see your crafts even without SocialCentral."],
            "RIGHT",
            "LEFT",
            -6,
            0,
            { target = m }
        )
        if m.profModalHelp then
            title:ClearAllPoints()
            title:SetPoint("TOPLEFT", 16, -14)
            title:SetPoint("TOPRIGHT", m.profModalHelp, "TOPLEFT", -6, -4)
        end

        local sub = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", 16, -38)
        sub:SetPoint("TOPRIGHT", -16, -38)
        sub:SetJustifyH("LEFT")
        sub:SetText(L["Pick up to 2 primary professions + a short craft/service note:"])

        m._slot = 1
        m._p1 = "NONE"
        m._p2 = "NONE"
        m._r1 = ""
        m._r2 = ""

        local s1Btn = Theme:CreateButton(m, 228, 24, "", "default")
        s1Btn:SetPoint("TOPLEFT", 16, -64)
        m.s1Btn = s1Btn

        local s2Btn = Theme:CreateButton(m, 228, 24, "", "default")
        s2Btn:SetPoint("LEFT", s1Btn, "RIGHT", 14, 0)
        m.s2Btn = s2Btn

        local function RefreshSlots()
            Theme:SetButtonActive(s1Btn, m._slot == 1, "default")
            Theme:SetButtonActive(s2Btn, m._slot == 2, "default")
            local r1Txt = (m._r1 and m._r1 ~= "" and m._p1 ~= "NONE") and (" (" .. m._r1 .. ")") or ""
            local r2Txt = (m._r2 and m._r2 ~= "" and m._p2 ~= "NONE") and (" (" .. m._r2 .. ")") or ""
            Theme:SetButtonText(s1Btn, L["Prof 1"] .. ": " .. (PROF_LABELS[m._p1 or "NONE"] or L["None"]) .. r1Txt)
            Theme:SetButtonText(s2Btn, L["Prof 2"] .. ": " .. (PROF_LABELS[m._p2 or "NONE"] or L["None"]) .. r2Txt)
        end
        m.RefreshSlots = RefreshSlots

        s1Btn:SetScript("OnClick", function() m._slot = 1; RefreshSlots() end)
        s2Btn:SetScript("OnClick", function() m._slot = 2; RefreshSlots() end)

        local profIcons = {
            ALCHEMY = "Interface\\Icons\\Trade_Alchemy",
            BLACKSMITHING = "Interface\\Icons\\Trade_BlackSmithing",
            COOKING = "Interface\\Icons\\INV_Misc_Food_15",
            ENCHANTING = "Interface\\Icons\\Trade_Engraving",
            ENGINEERING = "Interface\\Icons\\Trade_Engineering",
            FIRST_AID = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
            FISHING = "Interface\\Icons\\Trade_Fishing",
            HERBALISM = "Interface\\Icons\\Trade_Herbalism",
            INSCRIPTION = "Interface\\Icons\\INV_Inscription_Tradeskill01",
            JEWELCRAFTING = "Interface\\Icons\\INV_Misc_Gem_01",
            LEATHERWORKING = "Interface\\Icons\\Trade_LeatherWorking",
            MINING = "Interface\\Icons\\Trade_Mining",
            SKINNING = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
            TAILORING = "Interface\\Icons\\Trade_Tailoring",
        }
        m._profBtns = {}
        local cols = 3
        for idx, item in ipairs(profs) do
            local pid = type(item) == "table" and item.id or item
            local r = math.floor((idx - 1) / cols)
            local c = (idx - 1) % cols
            local b = Theme:CreateButton(m, 152, 22, PROF_LABELS[pid] or pid, "default")
            local pTex = profIcons[pid]
            if pTex and b.label then
                local pIco = (b._textLayer or b):CreateTexture(nil, "OVERLAY", nil, 2)
                pIco:SetSize(15, 15)
                pIco:SetPoint("LEFT", b, "LEFT", 6, 0)
                pIco:SetTexture(pTex)
                pIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                b.label:ClearAllPoints()
                b.label:SetPoint("LEFT", pIco, "RIGHT", 5, 0)
                b.label:SetPoint("RIGHT", b, "RIGHT", -5, 0)
                b.label:SetJustifyH("LEFT")
                b.label:SetWordWrap(false)
            end
            b:SetPoint("TOPLEFT", 16 + c * 158, -98 - r * 26)
            b:SetScript("OnClick", function()
                local det = ns.Clan and ns.Clan._myDetectedRanks and ns.Clan._myDetectedRanks[pid]
                local detRank = det and det.rank or ""
                if m._slot == 1 then
                    m._p1 = pid
                    m._r1 = (pid ~= "NONE") and detRank or ""
                else
                    m._p2 = pid
                    m._r2 = (pid ~= "NONE") and detRank or ""
                end
                RefreshSlots()
            end)
            table.insert(m._profBtns, b)
        end

        local noteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        noteLbl:SetPoint("BOTTOMLEFT", 16, 86)
        noteLbl:SetPoint("BOTTOMRIGHT", -16, 86)
        noteLbl:SetJustifyH("LEFT")
        noteLbl:SetWordWrap(false)
        noteLbl:SetText(L["Craft Note (e.g. Flasks, Gems, Locks):"])

        local noteIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 48 })
        noteIn:SetPoint("BOTTOMLEFT", 16, 56)
        noteIn:SetPoint("BOTTOMRIGHT", -16, 56)
        m.noteIn = noteIn

        local btnAuto = Theme:CreateButton(m, 112, 24, L["Auto-Detect"], "default")
        Theme:AutoFitButton(btnAuto, 98, 16, 138)
        btnAuto:SetPoint("BOTTOMLEFT", 16, 14)
        m.btnAuto = btnAuto

        local btnPubNote = Theme:CreateButton(m, 116, 24, L["Publish Note"], "default")
        Theme:AutoFitButton(btnPubNote, 102, 16, 146)
        btnPubNote:SetPoint("LEFT", btnAuto, "RIGHT", 6, 0)
        m.btnPubNote = btnPubNote

        local btnSave = Theme:CreateButton(m, 88, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 78, 16, 116)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 88, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 78, 16, 116)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -6, 0)
        m.btnCancel = btnCancel

        btnCancel:SetScript("OnClick", function() noteIn:ClearFocus(); m:Hide() end)
        noteIn:SetScript("OnEscapePressed", function() noteIn:ClearFocus(); m:Hide() end)

        local function SaveProfs()
            if ns.Clan and ns.Clan.SetMyProfessions then
                ns.Clan:SetMyProfessions(m._p1, m._p2, noteIn:GetText() or "", m._r1, m._r2)
            end
            noteIn:ClearFocus()
            m:Hide()
        end
        btnSave:SetScript("OnClick", SaveProfs)
        noteIn:SetScript("OnEnterPressed", SaveProfs)

        btnAuto:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.AutoDetectMyProfessions then
                local found, p1, p2, r1, r2 = ns.Clan:AutoDetectMyProfessions(true)
                if found then
                    m._p1 = p1 or "NONE"
                    m._p2 = p2 or "NONE"
                    m._r1 = r1 or ""
                    m._r2 = r2 or ""
                    RefreshSlots()
                else
                    ns:Print("%s", L["No primary professions detected yet on this character."])
                end
            end
        end)

        btnPubNote:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SetMyProfessions then
                ns.Clan:SetMyProfessions(m._p1, m._p2, noteIn:GetText() or "", m._r1, m._r2)
            end
            if ns.Clan and ns.Clan.PublishProfessionsToGuildNote then
                local ok, msgOrErr = ns.Clan:PublishProfessionsToGuildNote(noteIn:GetText() or "")
                if ok then
                    ns:Print("%s", L["Guild Public Note updated: %s"]:format(msgOrErr))
                else
                    ns:Print("%s", msgOrErr or L["Unable to update Guild Public Note right now."])
                end
            end
        end)

        SocialPanels._profModal = m
        SocialPanels:TrackModal(m)
    end

    if ns.Clan and ns.Clan.AutoDetectMyProfessions then
        ns.Clan:AutoDetectMyProfessions(false)
    end
    local bucket = Store and Store:GetClanScopeData() or {}
    local p1 = (type(bucket.myProf1) == "string" and bucket.myProf1 ~= "") and bucket.myProf1 or "NONE"
    local p2 = (type(bucket.myProf2) == "string" and bucket.myProf2 ~= "") and bucket.myProf2 or "NONE"
    local r1 = bucket.myProf1Rank or ""
    local r2 = bucket.myProf2Rank or ""
    if p1 == "NONE" and p2 == "NONE" and ns.db and ns.db.alts then
        local myAlt = (Store and Store.GetCurrentAltRecord and Store:GetCurrentAltRecord())
            or (Compat.CharacterKey and ns.db.alts[Compat.CharacterKey()])
        if myAlt and type(myAlt.professions) == "table" then
            local matched, ranks = {}, {}
            for _, ap in ipairs(myAlt.professions) do
                if ap and ap.isPrimary and ap.name and ap.name ~= "" then
                    local pid = (ns.Clan and ns.Clan.MatchProfessionId) and ns.Clan:MatchProfessionId(ap.name) or "NONE"
                    if pid ~= "NONE" then
                        matched[#matched + 1] = pid
                        ranks[#matched] = ((ap.maxRank or 0) > 0) and string.format("%d/%d", ap.rank or 0, ap.maxRank or 0) or ""
                    else
                        local low = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(ap.name)) or ap.name:lower()
                        for lpid, lbl in pairs(PROF_LABELS) do
                            if lpid ~= "NONE" and lbl and ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(lbl)) or lbl:lower()) == low then
                                matched[#matched + 1] = lpid
                                ranks[#matched] = ""
                                break
                            end
                        end
                    end
                end
            end
            if matched[1] then p1, r1 = matched[1], ranks[1] or "" end
            if matched[2] then p2, r2 = matched[2], ranks[2] or "" end
        end
    end
    SocialPanels._profModal._p1 = p1
    SocialPanels._profModal._p2 = p2
    SocialPanels._profModal._r1 = r1
    SocialPanels._profModal._r2 = r2
    SocialPanels._profModal._slot = 1
    local canPub = (ns.Clan and ns.Clan.CanEditMyGuildNote and ns.Clan:CanEditMyGuildNote()) == true
    if SocialPanels._profModal.btnPubNote then
        SocialPanels._profModal.btnPubNote:SetEnabled(canPub)
    end
    Theme:PrepareTopOverlayModal(SocialPanels._profModal, 850)
    Theme:ApplyBackdrop(SocialPanels._profModal, "window")
    Theme:StyleButton(SocialPanels._profModal.topCloseBtn, "default")
    Theme:StyleButton(SocialPanels._profModal.btnAuto, "default")
    Theme:StyleButton(SocialPanels._profModal.btnPubNote, "default")
    Theme:StyleButton(SocialPanels._profModal.btnSave, "primary")
    Theme:StyleButton(SocialPanels._profModal.btnCancel, "default")
    Theme:StyleButton(SocialPanels._profModal.s1Btn, "default")
    Theme:StyleButton(SocialPanels._profModal.s2Btn, "default")
    for _, b in ipairs(SocialPanels._profModal._profBtns) do
        Theme:StyleButton(b, "default")
    end
    SocialPanels._profModal.RefreshSlots()
    SocialPanels._profModal.noteIn:SetText(bucket.myCraftNote or "")
    SocialPanels._profModal:Show()
    if SocialPanels._profModal.Raise then SocialPanels._profModal:Raise() end
end

function SocialPanels:_openCreateRoomModalImpl()
    if not SocialPanels._createRoomModal then
        local m = CreateFrame("Frame", "SocialCentralCreateRoomModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(420, 168)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 850)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_create_room" })
        table.insert(UISpecialFrames, "SocialCentralCreateRoomModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Create Private Chat Room"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.input then m.input:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -7)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Create Private Chat Room"],
            L["Creates an addon-synced private multi-person room in Conversations so you can chat with specific dungeon partners or friends."],
            L["Type a room title (e.g. Raid Officers or Dungeon Crew) and click Create, then invite friends inside the thread."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "TOPLEFT", -6, -3)

        local lbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", 16, -44)
        lbl:SetPoint("TOPRIGHT", -16, -44)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        lbl:SetText(L["Room Title (e.g. M+ Push, Officer Desk):"])

        local input = Theme:CreateEditBox(m, { height = 24, maxLetters = 32 })
        input:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -6)
        input:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        m.input = input

        local errFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errFs:SetPoint("TOPLEFT", input, "BOTTOMLEFT", 0, -6)
        errFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        errFs:SetJustifyH("LEFT")
        errFs:SetWordWrap(true)
        errFs:SetText("")
        errFs:Hide()
        m.errFs = errFs

        m.SetError = function(_, msg)
            if type(msg) == "string" and msg ~= "" then
                errFs:SetText("|cffff6b6b" .. msg .. "|r")
                errFs:Show()
            else
                errFs:SetText("")
                errFs:Hide()
            end
        end

        input:HookScript("OnTextChanged", function()
            if m.SetError then m:SetError(nil) end
        end)

        local btnSave = Theme:CreateButton(m, 92, 24, L["Create"], "primary")
        Theme:AutoFitButton(btnSave, 86, 18, 140)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 92, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 86, 18, 140)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        m.btnCancel = btnCancel

        btnCancel:SetScript("OnClick", function() input:ClearFocus(); m:Hide() end)
        input:SetScript("OnEscapePressed", function() input:ClearFocus(); m:Hide() end)

        local function Commit()
            if ns.Chat and ns.Chat.CreateRoom then
                local created, errMsg = ns.Chat:CreateRoom(input:GetText() or "", true)
                if created then
                    m:SetError(nil)
                    input:ClearFocus()
                    m:Hide()
                else
                    m:SetError(errMsg or L["Enter a valid room name."])
                    if input.SetFocus then input:SetFocus() end
                end
            end
        end
        btnSave:SetScript("OnClick", Commit)
        input:SetScript("OnEnterPressed", Commit)

        SocialPanels._createRoomModal = m
        SocialPanels:TrackModal(m)
    end

    Theme:PrepareTopOverlayModal(SocialPanels._createRoomModal, 850)
    local p = Theme:GetPalette()
    Theme:ApplyBackdrop(SocialPanels._createRoomModal, "window", p)
    if SocialPanels._createRoomModal.title and p then
        local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        SocialPanels._createRoomModal.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:StyleButton(SocialPanels._createRoomModal.topCloseBtn, "default")
    if SocialPanels._createRoomModal.helpBtn and SocialPanels._createRoomModal.helpBtn.RefreshTheme then SocialPanels._createRoomModal.helpBtn:RefreshTheme() end
    Theme:StyleButton(SocialPanels._createRoomModal.btnSave, "primary")
    Theme:StyleButton(SocialPanels._createRoomModal.btnCancel, "default")
    if Theme.StyleEditBox and SocialPanels._createRoomModal.input then Theme:StyleEditBox(SocialPanels._createRoomModal.input) end
    SocialPanels._createRoomModal.input:SetText("")
    if SocialPanels._createRoomModal.SetError then SocialPanels._createRoomModal:SetError(nil) end
    Theme:SyncSubtreeLayers(SocialPanels._createRoomModal, 8)
    SocialPanels._createRoomModal:Show()
    if SocialPanels._createRoomModal.Raise then SocialPanels._createRoomModal:Raise() end
    SocialPanels._createRoomModal.input:SetFocus()
end

function SocialPanels:_openRoomInviteModalImpl(roomId)
    if not roomId then return end
    if not SocialPanels._roomInviteModal then
        local m = CreateFrame("Frame", "SocialCentralRoomInvModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(442, 310)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 850)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_room_invite" })
        table.insert(UISpecialFrames, "SocialCentralRoomInvModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Invite to Private Room"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.input then m.input:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -7)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Invite to Private Room"],
            L["Invites online SocialCentral friends into this private room so everyone receives messages in one shared thread."],
            L["Click any online friend from the list below or type a Character-Realm name and click Invite."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "TOPLEFT", -6, -3)

        local lbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", 16, -42)
        lbl:SetPoint("TOPRIGHT", -16, -42)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        lbl:SetText(L["Character-Realm or click an online friend below:"])

        local btnInvite = Theme:CreateButton(m, 84, 24, L["Invite"], "primary")
        Theme:AutoFitButton(btnInvite, 80, 18, 130)
        btnInvite:SetPoint("TOPRIGHT", -16, -62)
        m.btnInvite = btnInvite

        local input = Theme:CreateEditBox(m, { height = 24, maxLetters = 48, clearButton = true })
        input:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -62)
        input:SetPoint("RIGHT", btnInvite, "LEFT", -8, 0)
        m.input = input

        m._applyFilter = function()
            local all = m._allOnline or {}
            local raw = input:GetText() or ""
            local q = (Compat.Trim and Compat.Trim(raw) or raw):lower()
            if q == "" then
                m.scroll:SetData(all, L["No online friends found right now."], true)
                return
            end
            local filtered = {}
            for _, row in ipairs(all) do
                local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
                local dn = lowerFn(row.displayName or "")
                local g = lowerFn(row.guild or "")
                if dn:find(q, 1, true) or (g ~= "" and g:find(q, 1, true)) then
                    filtered[#filtered + 1] = row
                end
            end
            m.scroll:SetData(filtered, L["No online friends found right now."], true)
        end
        input:HookScript("OnTextChanged", function()
            if m.SetError then m:SetError(nil) end
            if not m._applyFilter then return end
            m._filterToken = (m._filterToken or 0) + 1
            local token = m._filterToken
            if C_Timer and C_Timer.After then
                C_Timer.After(0.10, function()
                    if m:IsShown() and m._filterToken == token and m._applyFilter then
                        m._applyFilter()
                    end
                end)
            else
                m._applyFilter()
            end
        end)

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", 16, -96)
        listWrap:SetPoint("BOTTOMRIGHT", -16, 46)
        m.listWrap = listWrap

        m.scroll = Theme:CreateScrollList(listWrap, 30, function(parent, _, rowHeight)
            local r = CreateFrame("Button", nil, parent, "BackdropTemplate")
            r:SetHeight(rowHeight)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.06)
            r.ico = r:CreateTexture(nil, "ARTWORK")
            r.ico:SetSize(16, 16)
            r.ico:SetPoint("LEFT", 8, 0)
            r.tag = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.tag:SetPoint("RIGHT", -8, 0)
            r.tag:SetJustifyH("RIGHT")
            r.tag:SetWordWrap(false)
            r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.name:SetPoint("LEFT", r.ico, "RIGHT", 6, 0)
            r.name:SetPoint("RIGHT", r.tag, "LEFT", -6, 0)
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)
            r:SetScript("OnClick", function()
                if r._item and ns.Chat and m._roomId then
                    local ok, errMsg = ns.Chat:InviteToRoom(m._roomId, r._item.displayName, r._item.bnetAccountID, true)
                    if ok then
                        if m.SetError then m:SetError(nil) end
                        input:ClearFocus()
                        m:Hide()
                    elseif m.SetError then
                        m:SetError(errMsg)
                    end
                end
            end)
            return r
        end, function(r, item, idx, pal)
            r._item = item
            local classCoords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
            if classCoords then
                r.ico:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                r.ico:SetTexCoord(classCoords[1] + 0.02, classCoords[2] - 0.02, classCoords[3] + 0.02, classCoords[4] - 0.02)
            elseif item.bnetAccountID then
                r.ico:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-BattleNet")
                r.ico:SetTexCoord(0.14, 0.86, 0.14, 0.86)
            else
                r.ico:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
                r.ico:SetTexCoord(0.15, 0.85, 0.15, 0.85)
            end
            local hex = Compat.ClassHex(item.classFile)
            local dispName = item.displayName or ""
            if Compat.IsStreamerMode and Compat.IsStreamerMode()
                and (item.hasCharacterName == false or dispName:find("#", 1, true))
                and Compat.MaskStreamerBNetName
            then
                dispName = Compat.MaskStreamerBNetName(dispName)
            end
            local lkFav = item.lookupKey or (Compat.ParseCharacterFields and Compat.ParseCharacterFields(item.displayName or "")) or nil
            local isFav = lkFav and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(lkFav)
            local favStar = isFav and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or "") or ""
            local fac = item.faction
                or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(lkFav or item.displayName, item.guid, item.bnetAccountID))
                or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(lkFav or item.displayName, item.guid, item.bnetAccountID))
            local facIco = (Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
            local scBadge = item._isRoomScConfirmed and (" " .. (Compat.AddonIconMarkup and Compat.AddonIconMarkup(true, 13) or "|cff3fb950[SC]|r")) or ""
            r.name:SetText(favStar .. facIco .. hex .. dispName .. "|r" .. scBadge)
            r.tag:SetText(item.guild and ("<" .. item.guild .. ">") or (item.bnetAccountID and "Battle.net" or ""))
            r.tag:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        m.scroll.container:SetAllPoints()

        local btnClose = Theme:CreateButton(m, 92, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnClose, 84, 18, 135)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnClose = btnClose

        local errFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errFs:SetPoint("BOTTOMLEFT", 16, 18)
        errFs:SetPoint("RIGHT", btnClose, "LEFT", -8, 0)
        errFs:SetJustifyH("LEFT")
        errFs:SetWordWrap(true)
        errFs:SetText("")
        errFs:Hide()
        m.errFs = errFs

        m.SetError = function(_, msg)
            if type(msg) == "string" and msg ~= "" then
                errFs:SetText("|cffff6b6b" .. msg .. "|r")
                errFs:Show()
            else
                errFs:SetText("")
                errFs:Hide()
            end
        end

        btnClose:SetScript("OnClick", function() input:ClearFocus(); m:Hide() end)
        input:SetScript("OnEscapePressed", function() input:ClearFocus(); m:Hide() end)

        local function SubmitInput()
            if ns.Chat and m._roomId then
                local rawTxt = Compat.CleanInput and Compat.CleanInput(input:GetText() or "") or (input:GetText() or "")
                local targetDisp = rawTxt
                local matchedBnetId = nil
                if rawTxt ~= "" then
                    local qLk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(rawTxt) or ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(rawTxt)) or rawTxt:lower())
                    for _, row in ipairs(m._allOnline or {}) do
                        local rLk = row.lookupKey or (row.displayName and ((Compat.ParseCharacterFields and Compat.ParseCharacterFields(row.displayName)) or ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(row.displayName)) or row.displayName:lower())))
                        local bLow = (row.bnetName and ((Compat.LowerUtf8 and Compat.LowerUtf8(row.bnetName)) or row.bnetName:lower())) or ""
                        if (rLk and rLk == qLk) or (bLow ~= "" and bLow == ((Compat.LowerUtf8 and Compat.LowerUtf8(rawTxt)) or rawTxt:lower())) then
                            targetDisp = row.displayName or rawTxt
                            matchedBnetId = row.bnetAccountID
                            break
                        end
                    end
                    if not matchedBnetId and qLk and ns.Social and ns.Social.GetBNetLinkInfo then
                        local bInfo = ns.Social:GetBNetLinkInfo(qLk)
                        matchedBnetId = bInfo and bInfo.bnetAccountID or nil
                    end
                end
                local ok, errMsg = ns.Chat:InviteToRoom(m._roomId, targetDisp, matchedBnetId, true)
                if ok then
                    m:SetError(nil)
                    input:ClearFocus()
                    m:Hide()
                else
                    m:SetError(errMsg)
                    if input.SetFocus then input:SetFocus() end
                end
            end
        end
        btnInvite:SetScript("OnClick", SubmitInput)
        input:SetScript("OnEnterPressed", SubmitInput)

        SocialPanels._roomInviteModal = m
        SocialPanels:TrackModal(m)
    end

    SocialPanels._roomInviteModal._roomId = roomId
    Theme:PrepareTopOverlayModal(SocialPanels._roomInviteModal, 850)
    local p = Theme:GetPalette()
    Theme:ApplyBackdrop(SocialPanels._roomInviteModal, "window", p)
    if SocialPanels._roomInviteModal.title and p then
        local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        SocialPanels._roomInviteModal.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:StyleButton(SocialPanels._roomInviteModal.topCloseBtn, "default")
    if SocialPanels._roomInviteModal.helpBtn and SocialPanels._roomInviteModal.helpBtn.RefreshTheme then SocialPanels._roomInviteModal.helpBtn:RefreshTheme() end
    Theme:ApplyBackdrop(SocialPanels._roomInviteModal.listWrap, "surface")
    if SocialPanels._roomInviteModal.scroll and SocialPanels._roomInviteModal.scroll.RefreshTheme then
        SocialPanels._roomInviteModal.scroll:RefreshTheme()
    end
    Theme:StyleButton(SocialPanels._roomInviteModal.btnInvite, "primary")
    Theme:StyleButton(SocialPanels._roomInviteModal.btnClose, "default")
    if Theme.StyleEditBox and SocialPanels._roomInviteModal.input then Theme:StyleEditBox(SocialPanels._roomInviteModal.input) end
    local rawOnline = ns.Social and ns.Social:GetList("all") or {}
    local roomObj = ns.Chat and ns.Chat.GetRoom and ns.Chat:GetRoom(roomId) or nil
    local members = roomObj and type(roomObj.members) == "table" and roomObj.members or nil
    local onlineList = {}
    local scMap = {}
    for _, item in ipairs(rawOnline) do
        if item and item.online and not item.isMe then
            local lk = item.lookupKey or (item.displayName and ((Compat.ParseCharacterFields and Compat.ParseCharacterFields(item.displayName)) or ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(item.displayName)) or item.displayName:lower())))
            local alreadyIn = members and lk and (members[lk] ~= nil)
            if not alreadyIn then
                local isSc = (ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(lk or item.displayName, item.bnetAccountID)) == true
                item._isRoomScConfirmed = isSc
                scMap[item] = isSc and 1 or 0
                onlineList[#onlineList + 1] = item
            end
        end
    end
    table.sort(onlineList, function(a, b)
        local sa, sb = scMap[a] or 0, scMap[b] or 0
        if sa ~= sb then return sa > sb end
        local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
        local na, nb = lowerFn(a.displayName or ""), lowerFn(b.displayName or "")
        if na ~= nb then return na < nb end
        return tostring(a.lookupKey or "") < tostring(b.lookupKey or "")
    end)
    SocialPanels._roomInviteModal._allOnline = onlineList
    SocialPanels._roomInviteModal.input:SetText("")
    if SocialPanels._roomInviteModal.SetError then SocialPanels._roomInviteModal:SetError(nil) end
    if SocialPanels._roomInviteModal._applyFilter then
        SocialPanels._roomInviteModal._applyFilter()
    else
        SocialPanels._roomInviteModal.scroll:SetData(onlineList, L["No online friends found right now."], true)
    end
    Theme:SyncSubtreeLayers(SocialPanels._roomInviteModal, 8)
    SocialPanels._roomInviteModal:Show()
    if SocialPanels._roomInviteModal.Raise then SocialPanels._roomInviteModal:Raise() end
end

function SocialPanels:_openGroupFramesSizerModalImpl()
    if not SocialPanels._groupFramesSizerModal then
        local m = CreateFrame("Frame", "SocialCentralGroupFramesSizerModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(548, 422)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 845)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_group_frames_sizer" })
        table.insert(UISpecialFrames, "SocialCentralGroupFramesSizerModal")

        local solidBg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        solidBg:SetAllPoints()
        solidBg:SetTexture(WHITE8X8)
        m._solidOpaqueBg = solidBg

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Group & Raid Frames"])
        m.title = title
        if Theme.DecorateSectionHeader then
            Theme:DecorateSectionHeader(m, title, 458)
        end

        local closeX = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                m:Hide()
            end,
        })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Group & Raid Frames"],
            L["Safely enlarges or shrinks your on-screen Party and Raid frames beyond the default Edit Mode slider limits, previews their size while solo, and sets the Group tab Raid Grid size."],
            L["Changes to on-screen Party and Raid frames apply automatically outside combat. Pair this with Esc -> Edit Mode -> Use Raid-Style Party Frames to position frames anywhere on screen."],
            "RIGHT",
            "LEFT",
            -6,
            0,
            { target = m }
        )

        local function MakeScaleSection(parent, yTop, labelText, targetKey)
            local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            lbl:SetPoint("TOPLEFT", 16, yTop)
            lbl:SetPoint("TOPRIGHT", -16, yTop)
            lbl:SetJustifyH("LEFT")
            lbl:SetText(labelText)

            local minus = Theme:CreateButton(parent, 32, 24, "-", "default")
            minus:SetPoint("TOPLEFT", 16, yTop - 20)

            local valLbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            valLbl:SetPoint("LEFT", minus, "RIGHT", 8, 0)
            valLbl:SetWidth(64)
            valLbl:SetJustifyH("CENTER")

            local plus = Theme:CreateButton(parent, 32, 24, "+", "default")
            plus:SetPoint("LEFT", valLbl, "RIGHT", 8, 0)

            local presets = { 1.0, 1.2, 1.35, 1.5, 1.75 }
            local pBtns = {}
            local prev = plus
            for _, pv in ipairs(presets) do
                local pctTxt = tostring(math.floor(pv * 100 + 0.5)) .. "%"
                local pb = Theme:CreateButton(parent, 54, 24, pctTxt, "default")
                Theme:AutoFitButton(pb, 48, 8, 60)
                pb:SetPoint("LEFT", prev, "RIGHT", (prev == plus) and 12 or 4, 0)
                pb._presetVal = pv
                pb:SetScript("OnClick", function()
                    if ns.Group and ns.Group.SetOfficialFrameScale then
                        ns.Group:SetOfficialFrameScale(targetKey, pv)
                    end
                    if SocialPanels._groupFramesPreviewMode then
                        BuildOrUpdateGroupFramesPreview()
                    end
                    m:SyncState()
                end)
                pBtns[#pBtns + 1] = pb
                prev = pb
            end

            minus:SetScript("OnClick", function()
                local pS, rS = 1.0, 1.0
                if ns.Group and ns.Group.GetOfficialFrameScales then
                    pS, rS = ns.Group:GetOfficialFrameScales()
                end
                local cur = (targetKey == "raid") and rS or pS
                if ns.Group and ns.Group.SetOfficialFrameScale then
                    ns.Group:SetOfficialFrameScale(targetKey, math.max(0.70, cur - 0.05))
                end
                if SocialPanels._groupFramesPreviewMode then
                    BuildOrUpdateGroupFramesPreview()
                end
                m:SyncState()
            end)
            plus:SetScript("OnClick", function()
                local pS, rS = 1.0, 1.0
                if ns.Group and ns.Group.GetOfficialFrameScales then
                    pS, rS = ns.Group:GetOfficialFrameScales()
                end
                local cur = (targetKey == "raid") and rS or pS
                if ns.Group and ns.Group.SetOfficialFrameScale then
                    ns.Group:SetOfficialFrameScale(targetKey, math.min(2.00, cur + 0.05))
                end
                if SocialPanels._groupFramesPreviewMode then
                    BuildOrUpdateGroupFramesPreview()
                end
                m:SyncState()
            end)

            local rule = parent:CreateTexture(nil, "ARTWORK", nil, 1)
            rule:SetHeight(1)
            rule:SetPoint("TOPLEFT", 16, yTop - 54)
            rule:SetPoint("TOPRIGHT", -16, yTop - 54)
            rule:SetColorTexture(0.68, 0.62, 0.48, 0.22)

            return { lbl = lbl, minus = minus, valLbl = valLbl, plus = plus, pBtns = pBtns, rule = rule }
        end

        m.partySec = MakeScaleSection(m, -48, L["Party Frames Scale (on screen)"], "party")
        m.raidSec = MakeScaleSection(m, -112, L["Raid Frames Scale (on screen)"], "raid")

        local prevLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        prevLbl:SetPoint("TOPLEFT", 16, -176)
        prevLbl:SetPoint("TOPRIGHT", -16, -176)
        prevLbl:SetJustifyH("LEFT")
        prevLbl:SetText(L["Solo Size Preview on Screen"])
        m.prevLbl = prevLbl

        local prevDefs = {
            { mode = nil, label = L["Hide"] },
            { mode = 5, label = L["Party (5)"] },
            { mode = 10, label = L["Raid 10"] },
            { mode = 25, label = L["Raid 25"] },
            { mode = 40, label = L["Raid 40"] },
        }
        m.prevBtns = {}
        local pAnchor = nil
        for _, pd in ipairs(prevDefs) do
            local pb = Theme:CreateButton(m, 86, 24, pd.label, "default")
            Theme:AutoFitButton(pb, 68, 12, 108)
            pb._previewMode = pd.mode
            if not pAnchor then
                pb:SetPoint("TOPLEFT", 16, -196)
            else
                pb:SetPoint("LEFT", pAnchor, "RIGHT", 6, 0)
            end
            pb:SetScript("OnClick", function()
                SocialPanels._groupFramesPreviewMode = pd.mode
                BuildOrUpdateGroupFramesPreview()
                m:SyncState()
            end)
            m.prevBtns[#m.prevBtns + 1] = pb
            pAnchor = pb
        end

        local rulePrev = m:CreateTexture(nil, "ARTWORK", nil, 1)
        rulePrev:SetHeight(1)
        rulePrev:SetPoint("TOPLEFT", 16, -230)
        rulePrev:SetPoint("TOPRIGHT", -16, -230)
        rulePrev:SetColorTexture(0.68, 0.62, 0.48, 0.22)
        m.rulePrev = rulePrev

        local gridLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        gridLbl:SetPoint("TOPLEFT", 16, -240)
        gridLbl:SetPoint("TOPRIGHT", -16, -240)
        gridLbl:SetJustifyH("LEFT")
        gridLbl:SetText(L["Raid Grid Size (Group Tab)"])
        m.gridLbl = gridLbl

        local gridDefs = {
            { key = "compact", label = L["Compact"] },
            { key = "normal", label = L["Normal"] },
            { key = "large", label = L["Large"] },
        }
        m.gridBtns = {}
        local gAnchor = nil
        for _, gd in ipairs(gridDefs) do
            local gb = Theme:CreateButton(m, 92, 24, gd.label, "default")
            Theme:AutoFitButton(gb, 78, 14, 118)
            gb._gridKey = gd.key
            if not gAnchor then
                gb:SetPoint("TOPLEFT", 16, -260)
            else
                gb:SetPoint("LEFT", gAnchor, "RIGHT", 6, 0)
            end
            gb:SetScript("OnClick", function()
                if ns.Group and ns.Group.SetRaidGridScale then
                    ns.Group:SetRaidGridScale(gd.key)
                end
                m:SyncState()
            end)
            m.gridBtns[#m.gridBtns + 1] = gb
            gAnchor = gb
        end

        local showAllCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        showAllCb:SetSize(22, 22)
        showAllCb:SetPoint("LEFT", gAnchor, "RIGHT", 14, 0)
        if Theme and Theme.StyleCheckbox then Theme:StyleCheckbox(showAllCb) end
        showAllCb:SetScript("OnClick", function(selfCb)
            local checked = selfCb:GetChecked() == true
            if ns.db and ns.db.settings then
                ns.db.settings.groupRaidGridShowAll = checked
            end
            ns:Emit("GROUP_UPDATED")
            ns:Emit("SETTINGS_UPDATED")
        end)
        local showAllLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        showAllLbl:SetPoint("LEFT", showAllCb, "RIGHT", 4, 0)
        showAllLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        showAllLbl:SetJustifyH("LEFT")
        showAllLbl:SetWordWrap(false)
        showAllLbl:SetText(L["All G1-G8"])
        m.showAllCb = showAllCb
        m.showAllLbl = showAllLbl

        local statusLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        statusLbl:SetPoint("TOPLEFT", 16, -296)
        statusLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        statusLbl:SetJustifyH("LEFT")
        statusLbl:SetWordWrap(true)
        m.statusLbl = statusLbl

        local noteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        noteLbl:SetPoint("TOPLEFT", statusLbl, "BOTTOMLEFT", 0, -8)
        noteLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        noteLbl:SetJustifyH("LEFT")
        noteLbl:SetWordWrap(true)
        noteLbl:SetText(L["On-screen frame scales apply only outside combat. To move frames freely, use Esc -> Edit Mode (and enable Raid-Style Party Frames)."])
        m.noteLbl = noteLbl

        local btnReset = Theme:CreateButton(m, 168, 24, L["Reset to Default (100%)"], "default")
        Theme:AutoFitButton(btnReset, 146, 16, 248)
        btnReset:SetPoint("BOTTOMLEFT", 16, 14)
        btnReset:SetScript("OnClick", function()
            if ns.Group then
                if ns.Group.SetOfficialFrameScale then
                    ns.Group:SetOfficialFrameScale("party", 1.0)
                    ns.Group:SetOfficialFrameScale("raid", 1.0)
                end
                if ns.Group.SetRaidGridScale then
                    ns.Group:SetRaidGridScale("normal")
                end
            end
            if ns.db and ns.db.settings then
                ns.db.settings.groupRaidGridShowAll = false
            end
            if SocialPanels._groupFramesPreviewMode then
                BuildOrUpdateGroupFramesPreview()
            end
            ns:Emit("GROUP_UPDATED")
            ns:Emit("SETTINGS_UPDATED")
            m:SyncState()
        end)
        m.btnReset = btnReset

        local btnClose = Theme:CreateButton(m, 88, 24, L["Close"], "primary")
        Theme:AutoFitButton(btnClose, 76, 16, 124)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 14)
        btnClose:SetScript("OnClick", function() m:Hide() end)
        m.btnClose = btnClose

        function m:UpdateLayoutHeight()
            local stH = math.max(16, (m.statusLbl.GetStringHeight and m.statusLbl:GetStringHeight()) or 16)
            local ntH = math.max(28, (m.noteLbl.GetStringHeight and m.noteLbl:GetStringHeight()) or 28)
            local wantH = math.max(422, math.ceil(358 + stH + ntH))
            if math.abs((m:GetHeight() or 0) - wantH) >= 2 then
                m:SetHeight(wantH)
            end
        end

        function m:SyncState()
            local p = Theme:GetPalette()
            Theme:ApplyBackdrop(m, "window", p)
            if m._solidOpaqueBg and p and p.windowBg then
                m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
            end
            local gold = (p and (p.textGold or p.accent)) or { 1.0, 0.82, 0.25 }
            local txtC = (p and p.text) or { 0.92, 0.92, 0.92 }
            local mutedC = (p and p.textMuted) or { 0.65, 0.68, 0.74 }
            local ruleC = (p and (p.surfaceBorder or p.windowBorder)) or { 0.68, 0.62, 0.48 }
            m.title:SetTextColor(gold[1], gold[2], gold[3])
            m.prevLbl:SetTextColor(gold[1], gold[2], gold[3])
            m.gridLbl:SetTextColor(gold[1], gold[2], gold[3])
            m.showAllLbl:SetTextColor(txtC[1], txtC[2], txtC[3])
            m.noteLbl:SetTextColor(mutedC[1], mutedC[2], mutedC[3])
            m.rulePrev:SetColorTexture(ruleC[1], ruleC[2], ruleC[3], 0.28)
            Theme:StyleButton(m.closeX, "default")
            if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
            Theme:StyleButton(m.btnReset, "default")
            Theme:StyleButton(m.btnClose, "primary")
            if Theme and Theme.StyleCheckbox then Theme:StyleCheckbox(m.showAllCb) end

            local pScale, rScale = 1.0, 1.0
            if ns.Group and ns.Group.GetOfficialFrameScales then
                pScale, rScale = ns.Group:GetOfficialFrameScales()
            end
            local function SyncSec(sec, curScale)
                local pct = math.floor(curScale * 100 + 0.5)
                sec.lbl:SetTextColor(gold[1], gold[2], gold[3])
                sec.valLbl:SetTextColor(txtC[1], txtC[2], txtC[3])
                sec.valLbl:SetText(tostring(pct) .. "%")
                sec.rule:SetColorTexture(ruleC[1], ruleC[2], ruleC[3], 0.28)
                Theme:StyleButton(sec.minus, "default")
                Theme:StyleButton(sec.plus, "default")
                sec.minus:SetEnabled(curScale > 0.701)
                sec.plus:SetEnabled(curScale < 1.999)
                for _, pb in ipairs(sec.pBtns) do
                    Theme:StyleButton(pb, "default")
                    Theme:SetButtonActive(pb, math.abs(curScale - pb._presetVal) < 0.01, "default")
                end
            end
            SyncSec(m.partySec, pScale)
            SyncSec(m.raidSec, rScale)

            for _, pb in ipairs(m.prevBtns) do
                Theme:StyleButton(pb, "default")
                Theme:SetButtonActive(pb, SocialPanels._groupFramesPreviewMode == pb._previewMode, "default")
            end

            local curGrid = (ns.Group and ns.Group.GetRaidGridScale and ns.Group:GetRaidGridScale()) or "normal"
            for _, gb in ipairs(m.gridBtns) do
                Theme:StyleButton(gb, "default")
                Theme:SetButtonActive(gb, curGrid == gb._gridKey, "default")
            end
            m.showAllCb:SetChecked(ns.db and ns.db.settings and ns.db.settings.groupRaidGridShowAll == true)

            if ns.Group and ns.Group._pendingFrameScaleApply then
                m.statusLbl:SetText("|cffff9b3d" .. L["In Combat — scale will apply automatically when combat ends."] .. "|r")
            elseif math.abs(pScale - 1.0) < 0.005 and math.abs(rScale - 1.0) < 0.005 then
                m.statusLbl:SetText("|cff9da7b5" .. L["Status: Default game size (100%). On-screen frames are untouched."] .. "|r")
            else
                m.statusLbl:SetText("|cff3fb950" .. L["Status: Custom scale active (Party %d%% · Raid %d%%)."]:format(math.floor(pScale * 100 + 0.5), math.floor(rScale * 100 + 0.5)) .. "|r")
            end
            m:UpdateLayoutHeight()
        end

        ns:On("GROUP_FRAME_SCALES_UPDATED", function()
            if m:IsShown() then m:SyncState() end
        end)
        ns:On("SETTINGS_UPDATED", function()
            if (Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                or (Compat.IsModuleEnabled and not Compat.IsModuleEnabled("group"))
            then
                SocialPanels:HideGroupFramesPreview()
                if m:IsShown() then m:Hide() end
                return
            end
            if m:IsShown() then m:SyncState() end
            if SocialPanels._groupFramesPreviewMode then BuildOrUpdateGroupFramesPreview() end
        end)

        SocialPanels._groupFramesSizerModal = m
        SocialPanels:TrackModal(m, function()
            if m:IsShown() then m:SyncState() end
        end)
    end

    if Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(SocialPanels._groupFramesSizerModal, 845)
    end
    SocialPanels._groupFramesSizerModal:SyncState()
    SocialPanels._groupFramesSizerModal:Show()
    SocialPanels._groupFramesSizerModal:Raise()
    SocialPanels._groupFramesSizerModal:UpdateLayoutHeight()
end

function SocialPanels:_openNewDirectChatModalImpl(opts)
    if not SocialPanels._newChatModal then
        local m = CreateFrame("Frame", "SocialCentralNewChatModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(468, 376)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_new_chat" })
        table.insert(UISpecialFrames, "SocialCentralNewChatModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["New 1-on-1 Chat"])
        if Theme.DecorateSectionHeader then
            Theme:DecorateSectionHeader(m, title, 360)
        end

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.input then m.input:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -7)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: New 1-on-1 Chat"],
            L["Starts a 1-on-1 conversation with any same-realm/same-faction player — including SocialCentral [SC] users who are not friends, guildmates, or nearby on the map — plus Battle.net friends."],
            L["Switch to '[SC] Users' to browse confirmed addon players, click '+ Target' to fill your target, or type any character name and click 'Start' to open chat and auto-check [SC]. Note: Blizzard blocks hidden global broadcast channels and cross-faction open-world chat with strangers (use Battle.net for opposite-faction friends)."],
            "RIGHT",
            "LEFT",
            -6,
            0
        )

        local lbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", 16, -42)
        lbl:SetPoint("TOPRIGHT", -16, -42)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        lbl:SetText(L["Filter contacts or [SC] users — or type any character name on your realm/faction:"])

        local targetBtn = Theme:CreateButton(m, 84, 24, L["+ Target"], "default")
        Theme:AutoFitButton(targetBtn, 72, 12, 118)
        targetBtn:SetPoint("TOPRIGHT", -16, -62)
        m.targetBtn = targetBtn

        local input = Theme:CreateEditBox(m, {
            height = 24,
            maxLetters = 64,
            clearButton = true,
            placeholder = L["Character name (Name or Name-Realm):"],
        })
        input:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -62)
        input:SetPoint("RIGHT", targetBtn, "LEFT", -6, 0)
        m.input = input

        targetBtn:SetScript("OnClick", function()
            if UnitExists and UnitIsPlayer and ns.Safe
                and ns.Safe.Bool(ns.Safe.Call(UnitExists, "target")) == true
                and ns.Safe.Bool(ns.Safe.Call(UnitIsPlayer, "target")) == true
            then
                local guid = UnitGUID and ns.Safe.String(ns.Safe.Call(UnitGUID, "target")) or nil
                local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("target", guid)
                local targetName = resolved and resolved.fullName
                if not targetName or targetName == "" then
                    local rawName, rawRealm
                    if UnitFullName then
                        local okF, n, r = pcall(UnitFullName, "target")
                        if okF then
                            rawName, rawRealm = ns.Safe.String(n), ns.Safe.String(r)
                        end
                    elseif UnitName then
                        rawName, rawRealm = ns.Safe.Call(UnitName, "target")
                        rawName = ns.Safe.String(rawName)
                        rawRealm = ns.Safe.String(rawRealm)
                    end
                    if rawName and rawName ~= "" then
                        local hasTwoPart = rawName:find("[%s%-]") ~= nil
                        local isShardOrSame = Compat and Compat.IsForeverShardLabel and Compat.IsForeverShardLabel(rawRealm)
                        if (not hasTwoPart) and (not isShardOrSame) and rawRealm and rawRealm ~= "" then
                            local myRealm = Compat and Compat.Realm and Compat.Realm() or ""
                            if myRealm == "" or rawRealm:lower() ~= myRealm:lower() then
                                rawName = rawName .. "-" .. rawRealm
                            end
                        end
                        targetName = (Compat and Compat.FormatForeverTarget and Compat.FormatForeverTarget(rawName)) or rawName
                    end
                end
                if targetName and not ns.Safe.IsSecret(targetName) then
                    local isFriendTarget = (not UnitIsFriend) or (ns.Safe.Bool(ns.Safe.Call(UnitIsFriend, "player", "target")) == true)
                    if not isFriendTarget then
                        local tLk = (Compat.ParseCharacterFields and Compat.ParseCharacterFields(targetName)) or ((Compat.LowerUtf8 and Compat.LowerUtf8(targetName)) or targetName:lower())
                        local bInfo = tLk and ns.Social and ns.Social.GetBNetLinkInfo and ns.Social:GetBNetLinkInfo(tLk) or nil
                        if not (bInfo and bInfo.bnetAccountID) then
                            if m.SetError then
                                m:SetError(L["Cannot whisper opposing-faction targets unless they are Battle.net friends."])
                            end
                            return
                        end
                    end
                    if m.SetError then m:SetError(nil) end
                    input:SetText(targetName)
                end
            end
        end)

        local filtRow = CreateFrame("Frame", nil, m)
        filtRow:SetHeight(22)
        filtRow:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -92)
        filtRow:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, -92)
        m._filterMode = "all"

        local btnFiltAll = Theme:CreateButton(filtRow, 66, 20, L["All"], "primary")
        btnFiltAll:SetPoint("LEFT", filtRow, "LEFT", 0, 0)
        local btnFiltSocial = Theme:CreateButton(filtRow, 118, 20, L["Friends & Guild"], "default")
        btnFiltSocial:SetPoint("LEFT", btnFiltAll, "RIGHT", 6, 0)
        local btnFiltSc = Theme:CreateButton(filtRow, 138, 20, L["[SC] Users"], "default")
        btnFiltSc:SetPoint("LEFT", btnFiltSocial, "RIGHT", 6, 0)
        m.btnFiltAll = btnFiltAll
        m.btnFiltSocial = btnFiltSocial
        m.btnFiltSc = btnFiltSc

        local function SyncModalFilterButtons()
            local scCnt = #(m._allScPeers or {})
            Theme:SetButtonText(btnFiltSc, scCnt > 0 and (L["[SC] Users"] .. " (" .. tostring(scCnt) .. ")") or L["[SC] Users"])
            Theme:AutoFitButton(btnFiltAll, 56, 14, 96)
            Theme:AutoFitButton(btnFiltSocial, 98, 14, 165)
            Theme:AutoFitButton(btnFiltSc, 102, 14, 178)
            Theme:StyleButton(btnFiltAll, (m._filterMode == "all") and "primary" or "default")
            Theme:StyleButton(btnFiltSocial, (m._filterMode == "social") and "primary" or "default")
            Theme:StyleButton(btnFiltSc, (m._filterMode == "sc") and "primary" or "default")
            Theme:SetButtonActive(btnFiltAll, m._filterMode == "all", (m._filterMode == "all") and "primary" or "default")
            Theme:SetButtonActive(btnFiltSocial, m._filterMode == "social", (m._filterMode == "social") and "primary" or "default")
            Theme:SetButtonActive(btnFiltSc, m._filterMode == "sc", (m._filterMode == "sc") and "primary" or "default")
        end
        m._syncFilterBtns = SyncModalFilterButtons

        btnFiltAll:SetScript("OnClick", function()
            m._filterMode = "all"
            SyncModalFilterButtons()
            if m._applyFilter then m._applyFilter() end
        end)
        btnFiltSocial:SetScript("OnClick", function()
            m._filterMode = "social"
            SyncModalFilterButtons()
            if m._applyFilter then m._applyFilter() end
        end)
        btnFiltSc:SetScript("OnClick", function()
            m._filterMode = "sc"
            SyncModalFilterButtons()
            if m._applyFilter then m._applyFilter() end
        end)

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", 16, -120)
        listWrap:SetPoint("BOTTOMRIGHT", -16, 46)
        m.listWrap = listWrap

        m.scroll = Theme:CreateScrollList(listWrap, 30, function(rowParent, _, rowHeight)
            local r = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rowHeight)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.06)

            r.ico = r:CreateTexture(nil, "ARTWORK")
            r.ico:SetSize(16, 16)
            r.ico:SetPoint("LEFT", 8, 0)

            r.tag = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.tag:SetPoint("RIGHT", -8, 0)
            r.tag:SetJustifyH("RIGHT")
            r.tag:SetWordWrap(false)

            r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.name:SetPoint("LEFT", r.ico, "RIGHT", 6, 0)
            r.name:SetPoint("RIGHT", r.tag, "LEFT", -6, 0)
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)

            r:SetScript("OnClick", function(selfRow)
                local item = selfRow._item
                if not item then return end
                input:ClearFocus()
                m:Hide()
                if ns.Chat and ns.Chat.OpenDirectConversation then
                    ns.Chat.focusInputPending = true
                    ns.Chat:OpenDirectConversation({
                        targetName = (item.hasCharacterName ~= false) and (item.displayName or item.lookupKey) or nil,
                        bnetAccountID = item.bnetAccountID,
                        bnetName = (item.sources and item.sources.bnet) and (item.bnetName or item.displayName) or nil,
                        classFile = item.classFile,
                        autoProbe = true,
                    })
                    if m._onOpenedCallback then
                        m._onOpenedCallback(ns.Chat.activeThreadKey)
                    elseif ns.UI and ns.UI.Refresh then
                        ns.UI:Refresh()
                    end
                end
            end)
            return r
        end, function(r, item, _, pal)
            r._item = item
            local isBNet = item.sources and item.sources.bnet == true
            local classCoords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
            if classCoords then
                r.ico:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                r.ico:SetTexCoord(classCoords[1] + 0.02, classCoords[2] - 0.02, classCoords[3] + 0.02, classCoords[4] - 0.02)
            elseif isBNet then
                r.ico:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-BattleNet")
                r.ico:SetTexCoord(0.14, 0.86, 0.14, 0.86)
            else
                r.ico:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
                r.ico:SetTexCoord(0.15, 0.85, 0.15, 0.85)
            end

            local hex = Compat.ClassHex(item.classFile)
            local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
            local disp = item.displayName or item.bnetName or "?"
            if streamerOn and (item.hasCharacterName == false or disp:find("#", 1, true)) and Compat.MaskStreamerBNetName then
                disp = Compat.MaskStreamerBNetName(disp)
            end
            if isBNet and item.bnetName and item.bnetName ~= "" and item.bnetName ~= disp and item.hasCharacterName ~= false then
                local bnShown = (streamerOn and Compat.MaskStreamerBNetName) and Compat.MaskStreamerBNetName(item.bnetName) or item.bnetName
                disp = disp .. " |cff70b5f9(" .. bnShown .. ")|r"
            end
            local fac = item.faction
                or (Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(item.lookupKey or item.displayName, item.guid, item.bnetAccountID))
                or (ns.Chat and ns.Chat.GetKnownCharacterFaction and ns.Chat:GetKnownCharacterFaction(item.lookupKey or item.displayName, item.guid, item.bnetAccountID))
            local facIco = (Compat.FactionIconMarkup and Compat.FactionIconMarkup(fac, 12)) or ""
            local chatModOn = ((not Compat.IsModuleEnabled) or Compat.IsModuleEnabled("chat"))
                or (Compat.IsHubTabEnabled and Compat.IsHubTabEnabled("chat"))
            local scConfirmed = chatModOn and ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(item.lookupKey or item.displayName, item.bnetAccountID)
            local scTag = scConfirmed and (" " .. (Compat.AddonIconMarkup and Compat.AddonIconMarkup(true, 13) or "|cff3fb950[SC]|r")) or ""
            local isFavModal = Store and Store.IsSocialFavorite and (item.lookupKey or item.displayName) and Store:IsSocialFavorite(item.lookupKey or item.displayName)
            local starModal = isFavModal and (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12) or "") or ""
            r.name:SetText(starModal .. facIco .. hex .. disp .. "|r" .. scTag)

            local rightStr = ""
            if isBNet then
                rightStr = (Compat.BNetIconMarkup and Compat.BNetIconMarkup(14)) or "|cff70b5f9Battle.net|r"
            elseif item.sources and item.sources.friend then
                rightStr = (Compat.StatusIconMarkup and Compat.StatusIconMarkup("FRIEND", 14)) or ("|cff58a6ff" .. L["Friend"] .. "|r")
            elseif item.guild and item.guild ~= "" then
                rightStr = "<" .. item.guild .. ">"
            elseif item.isScPeer then
                local verStr = (item.version and item.version ~= "" and item.version ~= "SC") and ("v" .. tostring(item.version)) or "SC"
                if item.verifiedNow then
                    rightStr = "|cff3fb950" .. L["Active now"] .. "|r · " .. verStr
                elseif item.lastSeenAt and item.lastSeenAt > 0 and Compat.FormatRelativeTime then
                    rightStr = Compat.FormatRelativeTime(item.lastSeenAt, L) .. " · " .. verStr
                else
                    rightStr = verStr
                end
            end
            r.tag:SetText(rightStr)
            r.tag:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        m.scroll.container:SetAllPoints()

        m._applyFilter = function()
            local mode = m._filterMode or "all"
            local pool = (mode == "sc") and (m._allScPeers or {})
                or ((mode == "social") and (m._allSocialOnly or {}) or (m._allOnline or {}))
            local emptyMsg = (mode == "sc")
                and L["No SocialCentral [SC] users discovered yet. Type any character name above to start a chat and check [SC]!"]
                or L["No online friends found right now."]
            local raw = input:GetText() or ""
            local q = (Compat.Trim and Compat.Trim(raw) or raw):lower()
            if q == "" then
                m.scroll:SetData(pool, emptyMsg, true)
                return
            end
            local filtered = {}
            for _, row in ipairs(pool) do
                local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
                local dn = lowerFn(row.displayName or "")
                local bn = lowerFn(row.bnetName or "")
                local g = (row.guild or ""):lower()
                local v = (row.version or ""):lower()
                if dn:find(q, 1, true) or (bn ~= "" and bn:find(q, 1, true)) or (g ~= "" and g:find(q, 1, true)) or (v ~= "" and v:find(q, 1, true)) then
                    filtered[#filtered + 1] = row
                end
            end
            m.scroll:SetData(filtered, emptyMsg, true)
        end

        input:HookScript("OnTextChanged", function()
            if m.SetError then m:SetError(nil) end
            if not m._applyFilter then return end
            m._filterToken = (m._filterToken or 0) + 1
            local tok = m._filterToken
            if C_Timer and C_Timer.After then
                C_Timer.After(0.10, function()
                    if m:IsShown() and m._filterToken == tok and m._applyFilter then
                        m._applyFilter()
                    end
                end)
            else
                m._applyFilter()
            end
        end)

        local btnStart = Theme:CreateButton(m, 110, 24, L["Start"], "primary")
        Theme:AutoFitButton(btnStart, 92, 18, 150)
        btnStart:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnStart = btnStart

        local btnCancel = Theme:CreateButton(m, 86, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 74, 16, 120)
        btnCancel:SetPoint("RIGHT", btnStart, "LEFT", -8, 0)
        m.btnCancel = btnCancel

        local errFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errFs:SetPoint("BOTTOMLEFT", 16, 18)
        errFs:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        errFs:SetJustifyH("LEFT")
        errFs:SetWordWrap(true)
        errFs:SetText("")
        errFs:Hide()
        m.errFs = errFs

        m.SetError = function(_, msg)
            if type(msg) == "string" and msg ~= "" then
                errFs:SetText("|cffff6b6b" .. msg .. "|r")
                errFs:Show()
            else
                errFs:SetText("")
                errFs:Hide()
            end
        end

        local function SubmitStart()
            local txt = Compat.CleanInput(input:GetText() or "")
            if not txt or txt == "" then
                m:SetError(L["Enter a character name first."])
                if input.SetFocus then input:SetFocus() end
                return
            end
            if ns.Chat and ns.Chat.OpenDirectConversation then
                local targetNameArg = txt
                local bnetAccArg, bnetNameArg, classArg = nil, nil, nil
                local qLk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(txt) or ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(txt)) or txt:lower())
                local qLow = (Compat.LowerUtf8 and Compat.LowerUtf8(txt)) or txt:lower()
                for _, row in ipairs(m._allOnline or {}) do
                    local rLk = row.lookupKey or (row.displayName and ((Compat.ParseCharacterFields and Compat.ParseCharacterFields(row.displayName)) or ((Compat and Compat.LowerUtf8 and Compat.LowerUtf8(row.displayName)) or row.displayName:lower())))
                    local bLow = (row.bnetName and ((Compat.LowerUtf8 and Compat.LowerUtf8(row.bnetName)) or row.bnetName:lower())) or ""
                    if (rLk and rLk == qLk) or (bLow ~= "" and bLow == qLow) then
                        targetNameArg = (row.hasCharacterName ~= false) and (row.displayName or row.lookupKey) or nil
                        bnetAccArg = row.bnetAccountID
                        bnetNameArg = (row.sources and row.sources.bnet) and (row.bnetName or row.displayName) or nil
                        classArg = row.classFile
                        break
                    end
                end
                if not bnetAccArg and qLk and ns.Social and ns.Social.GetBNetLinkInfo then
                    local bInfo = ns.Social:GetBNetLinkInfo(qLk)
                    if bInfo then
                        bnetAccArg = bInfo.bnetAccountID
                        bnetNameArg = bInfo.bnetName
                    end
                end
                if not bnetAccArg and targetNameArg then
                    local myFac = Compat.PlayerFaction and Compat.PlayerFaction() or nil
                    local tgtFac = Compat.ResolveCharacterFaction and Compat.ResolveCharacterFaction(targetNameArg) or nil
                    if myFac and tgtFac and tgtFac ~= myFac then
                        m:SetError(L["Cannot whisper opposing-faction targets unless they are Battle.net friends."])
                        if input.SetFocus then input:SetFocus() end
                        return
                    end
                end
                m:SetError(nil)
                input:ClearFocus()
                m:Hide()
                ns.Chat.focusInputPending = true
                ns.Chat:OpenDirectConversation({
                    targetName = targetNameArg,
                    bnetAccountID = bnetAccArg,
                    bnetName = bnetNameArg,
                    classFile = classArg,
                    autoProbe = true,
                })
                if m._onOpenedCallback then
                    m._onOpenedCallback(ns.Chat.activeThreadKey)
                elseif ns.UI and ns.UI.Refresh then
                    ns.UI:Refresh()
                end
            end
        end

        btnStart:SetScript("OnClick", SubmitStart)
        input:SetScript("OnEnterPressed", SubmitStart)
        btnCancel:SetScript("OnClick", function() input:ClearFocus(); m:Hide() end)
        input:SetScript("OnEscapePressed", function() input:ClearFocus(); m:Hide() end)

        SocialPanels._newChatModal = m
        SocialPanels:TrackModal(m, function()
            if m._syncFilterBtns then
                m._syncFilterBtns()
            end
        end)
    end

    local socialList = {}
    local mergedList = {}
    local seenByLk = {}
    local affByItem = {}
    local rawEntries = (ns.Social and ns.Social.GetDirectoryList and ns.Social:GetDirectoryList({ sourceFilter = "online", showOffline = false, sortBy = "smart" }))
        or (ns.Social and ns.Social:GetList("all"))
        or {}
    for _, item in ipairs(rawEntries) do
        if item and item.online and not item.isMe then
            socialList[#socialList + 1] = item
            mergedList[#mergedList + 1] = item
            local lkItem = item.lookupKey or (item.displayName and Compat.ParseCharacterFields and Compat.ParseCharacterFields(item.displayName))
            if lkItem and lkItem ~= "" then
                seenByLk[lkItem] = item
            end
            affByItem[item] = (Store and Store.GetPlayerAffinityScore and item.hasCharacterName ~= false and Store:GetPlayerAffinityScore(item.lookupKey or item.displayName)) or 0
        end
    end
    local scPeersList = (ns.Chat and ns.Chat.GetKnownAddonPeersList) and ns.Chat:GetKnownAddonPeersList() or {}
    for _, peer in ipairs(scPeersList) do
        local ex = peer.lookupKey and seenByLk[peer.lookupKey]
        if ex then
            ex.isScPeer = true
            ex.verifiedNow = (ex.verifiedNow == true) or (peer.verifiedNow == true)
            if (not ex.version) or ex.version == "SC" then
                ex.version = peer.version
            end
            if (peer.lastSeenAt or 0) > (ex.lastSeenAt or 0) then
                ex.lastSeenAt = peer.lastSeenAt
            end
        else
            mergedList[#mergedList + 1] = peer
            if peer.lookupKey and peer.lookupKey ~= "" then
                seenByLk[peer.lookupKey] = peer
            end
            affByItem[peer] = (Store and Store.GetPlayerAffinityScore and Store:GetPlayerAffinityScore(peer.lookupKey or peer.displayName)) or 0
        end
    end
    local function SortChatCandidates(list)
        table.sort(list, function(a, b)
            local aWow = (a.bnetState == "wow_forever" or (a.sources and (a.sources.friend or a.sources.guild)) or a.verifiedNow == true) and 1 or 0
            local bWow = (b.bnetState == "wow_forever" or (b.sources and (b.sources.friend or b.sources.guild)) or b.verifiedNow == true) and 1 or 0
            if aWow ~= bWow then return aWow > bWow end
            local aSc = (a.isScPeer and a.verifiedNow) and 1 or 0
            local bSc = (b.isScPeer and b.verifiedNow) and 1 or 0
            if aSc ~= bSc then return aSc > bSc end
            local aa, ab = affByItem[a] or 0, affByItem[b] or 0
            if aa ~= ab then return aa > ab end
            local aB = (a.sources and a.sources.bnet) and 1 or 0
            local bB = (b.sources and b.sources.bnet) and 1 or 0
            if aB ~= bB then return aB > bB end
            local aF = (a.sources and a.sources.friend) and 1 or 0
            local bF = (b.sources and b.sources.friend) and 1 or 0
            if aF ~= bF then return aF > bF end
            local aTs, bTs = (a.lastSeenAt or 0), (b.lastSeenAt or 0)
            if aTs ~= bTs then return aTs > bTs end
            local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
            local na, nb = lowerFn(a.displayName or ""), lowerFn(b.displayName or "")
            if na ~= nb then return na < nb end
            return tostring(a.key or a.lookupKey or a.bnetAccountID or "") < tostring(b.key or b.lookupKey or b.bnetAccountID or "")
        end)
    end
    SortChatCandidates(socialList)
    SortChatCandidates(mergedList)

    Theme:PrepareTopOverlayModal(SocialPanels._newChatModal, 855)
    Theme:ApplyBackdrop(SocialPanels._newChatModal, "window")
    Theme:ApplyBackdrop(SocialPanels._newChatModal.listWrap, "surface")
    if Theme.StyleEditBox and SocialPanels._newChatModal.input then
        Theme:StyleEditBox(SocialPanels._newChatModal.input)
    end
    Theme:StyleButton(SocialPanels._newChatModal.topCloseBtn, "default")
    Theme:StyleButton(SocialPanels._newChatModal.targetBtn, "default")
    Theme:StyleButton(SocialPanels._newChatModal.btnStart, "primary")
    Theme:StyleButton(SocialPanels._newChatModal.btnCancel, "default")
    if SocialPanels._newChatModal.helpBtn and SocialPanels._newChatModal.helpBtn.RefreshTheme then
        SocialPanels._newChatModal.helpBtn:RefreshTheme()
    end
    if SocialPanels._newChatModal.scroll and SocialPanels._newChatModal.scroll.RefreshTheme then
        SocialPanels._newChatModal.scroll:RefreshTheme()
    end
    SocialPanels._newChatModal._onOpenedCallback = (type(opts) == "table" and opts.onOpened) or nil
    SocialPanels._newChatModal._allOnline = mergedList
    SocialPanels._newChatModal._allSocialOnly = socialList
    SocialPanels._newChatModal._allScPeers = scPeersList
    if type(opts) == "table" and (opts.filterMode == "all" or opts.filterMode == "social" or opts.filterMode == "sc") then
        SocialPanels._newChatModal._filterMode = opts.filterMode
    end
    if SocialPanels._newChatModal._syncFilterBtns then
        SocialPanels._newChatModal._syncFilterBtns()
    end
    SocialPanels._newChatModal.input:SetText("")
    if SocialPanels._newChatModal.SetError then SocialPanels._newChatModal:SetError(nil) end
    SocialPanels._newChatModal._applyFilter()
    SocialPanels._newChatModal:Show()
    if SocialPanels._newChatModal.Raise then SocialPanels._newChatModal:Raise() end
    SocialPanels._newChatModal.input:SetFocus()
end



-- =====================================================================
-- Phase 1 Modals: Account Ignore, Mentions/Keywords & Filtered Chat Log
-- =====================================================================

local accountIgnoreModal
function SocialPanels:_openAccountIgnoreModalImpl(displayName, rawKey)
    if not accountIgnoreModal then
        local m = CreateFrame("Frame", "SocialCentralAccountIgnoreModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(430, 326)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_account_ignore" })
        table.insert(UISpecialFrames, "SocialCentralAccountIgnoreModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Account Ignore (Unlimited)"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.nameIn then m.nameIn:ClearFocus() end
                if m.noteIn then m.noteIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -8)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Account Ignore"],
            L["Blocks a player across all characters on your account with a reason, optional expiration, and automatic official chat hiding without using WoW's 50-slot character ignore limit."],
            L["Type a name, click Target or Recent (leavers/companions/nearby), choose reason & duration, and click Save (or Unblock when editing). Never stores BattleTags or Real IDs."],
            "RIGHT", "LEFT", -6, 0
        )

        local nameLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("TOPLEFT", 16, -44)
        nameLbl:SetText(L["Character Name:"])
        m.nameLbl = nameLbl

        local dateInfoFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dateInfoFs:SetPoint("LEFT", nameLbl, "RIGHT", 8, 0)
        dateInfoFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        dateInfoFs:SetJustifyH("RIGHT")
        dateInfoFs:SetWordWrap(false)
        dateInfoFs:Hide()
        m.dateInfoFs = dateInfoFs

        local btnTarget = Theme:CreateButton(m, 64, 22, L["Target"], "default")
        Theme:AutoFitButton(btnTarget, 58, 12, 98)
        btnTarget:SetPoint("TOPRIGHT", -16, -60)
        btnTarget:SetScript("OnClick", function()
            if UnitExists and UnitIsPlayer and ns.Safe
                and ns.Safe.Bool(ns.Safe.Call(UnitExists, "target")) == true
                and ns.Safe.Bool(ns.Safe.Call(UnitIsPlayer, "target")) == true
            then
                local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("target", nil, nil, true)
                local tName = (resolved and resolved.fullName) or (UnitName and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
                if tName and tName ~= "" then
                    m.nameIn:SetText(tName)
                end
            else
                ns:Print("%s", L["Target a player first."])
            end
        end)
        m.btnTarget = btnTarget

        local btnRecent = Theme:CreateButton(m, 68, 22, L["Recent"], "default")
        Theme:AutoFitButton(btnRecent, 58, 12, 102)
        btnRecent:SetPoint("RIGHT", btnTarget, "LEFT", -4, 0)
        btnRecent:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            local candidates = SocialPanels:GetRecentPlayerCandidates(14)
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Recent"])
                if #candidates == 0 then
                    root:CreateButton(L["None"], function() end)
                    return
                end
                for _, cand in ipairs(candidates) do
                    local hex = Compat.ClassHex(cand.classFile)
                    local disp = cand.name
                    local tag = cand.tag and (" |cff9da7b5[" .. cand.tag .. "]|r") or ""
                    local candNote = cand.note
                    root:CreateButton(hex .. disp .. "|r" .. tag, function()
                        m.nameIn:SetText(disp)
                        if candNote and candNote ~= "" and (m.noteIn:GetText() or "") == "" then
                            m.noteIn:SetText(candNote)
                        end
                    end)
                end
            end)
        end)
        m.btnRecent = btnRecent

        local nameIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 48, clearButton = true, placeholder = L["FirstName Surname"] })
        nameIn:SetPoint("TOPLEFT", 16, -60)
        nameIn:SetPoint("RIGHT", btnRecent, "LEFT", -6, 0)
        nameIn:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        m.nameIn = nameIn

        local reasonLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        reasonLbl:SetPoint("TOPLEFT", 16, -92)
        reasonLbl:SetText(L["Reason:"])

        local reasonDefs = {
            { id = "SPAM", label = L["Spammer"], w = 74 },
            { id = "SCAM", label = L["Scammer"], w = 74 },
            { id = "NINJA", label = L["Ninja Loot"], w = 82 },
            { id = "TOXIC", label = L["Toxic"], w = 68 },
            { id = "OTHER", label = L["Other"], w = 68 },
        }
        m.reasonBtns = {}
        for _, def in ipairs(reasonDefs) do
            local rb = Theme:CreateButton(m, def.w, 22, def.label, "default")
            Theme:AutoFitButton(rb, 56, 12, 112)
            rb._reasonId = def.id
            rb:SetScript("OnClick", function()
                m._selectedReason = def.id
                m.SyncChoiceVisuals()
            end)
            m.reasonBtns[#m.reasonBtns + 1] = rb
        end
        local rRows = LayoutButtonFlow(m, m.reasonBtns, 16, -108, 398, 26, 4)

        local durLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local durLblY = -108 - (rRows * 26) - 4
        durLbl:SetPoint("TOPLEFT", 16, durLblY)
        durLbl:SetText(L["Duration:"])

        local durDefs = {
            { sec = 86400, label = L["24h"], w = 62 },
            { sec = 604800, label = L["7 days"], w = 74 },
            { sec = 2592000, label = L["30 days"], w = 78 },
            { sec = 0, label = L["Permanent"], w = 98 },
        }
        m.durBtns = {}
        for _, def in ipairs(durDefs) do
            local dbBtn = Theme:CreateButton(m, def.w, 22, def.label, "default")
            Theme:AutoFitButton(dbBtn, 56, 14, 120)
            dbBtn._durSec = def.sec
            dbBtn:SetScript("OnClick", function()
                m._selectedDur = def.sec
                m.SyncChoiceVisuals()
            end)
            m.durBtns[#m.durBtns + 1] = dbBtn
        end
        local dStartY = durLblY - 16
        local dRows = LayoutButtonFlow(m, m.durBtns, 16, dStartY, 398, 26, 6)

        local noteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local noteLblY = dStartY - (dRows * 26) - 6
        noteLbl:SetPoint("TOPLEFT", 16, noteLblY)
        noteLbl:SetText(L["Optional Note:"])

        local noteIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 120, clearButton = true, placeholder = L["Add details (optional)..."] })
        noteIn:SetPoint("TOPLEFT", 16, noteLblY - 16)
        noteIn:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        noteIn:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        m.noteIn = noteIn

        local hideChatCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        hideChatCb:SetSize(22, 22)
        hideChatCb:SetPoint("TOPLEFT", 14, noteLblY - 48)
        m:SetHeight(math.max(314, math.abs(noteLblY - 48) + 80))
        hideChatCb.text = hideChatCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hideChatCb.text:SetPoint("LEFT", hideChatCb, "RIGHT", 4, 0)
        hideChatCb.text:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        hideChatCb.text:SetJustifyH("LEFT")
        hideChatCb.text:SetWordWrap(true)
        hideChatCb.text:SetText(L["Hide this player's messages in official WoW chat"])
        m.hideChatCb = hideChatCb

        local ignFooterSep = m:CreateTexture(nil, "ARTWORK")
        ignFooterSep:SetHeight(1)
        ignFooterSep:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 48)
        ignFooterSep:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 48)
        ignFooterSep:SetColorTexture(0.55, 0.45, 0.25, 0.35)
        m.footerSep = ignFooterSep

        local btnSave = Theme:CreateButton(m, 118, 24, L["Save Block"], "primary")
        Theme:AutoFitButton(btnSave, 108, 16, 170)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 86, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 80, 14, 136)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function()
            nameIn:ClearFocus()
            noteIn:ClearFocus()
            m:Hide()
        end)
        m.btnCancel = btnCancel

        local btnRemove = Theme:CreateButton(m, 112, 24, L["Unblock"], "danger")
        Theme:AutoFitButton(btnRemove, 100, 16, 160)
        btnRemove:SetPoint("BOTTOMLEFT", 16, 14)
        btnRemove:Hide()
        m.btnRemove = btnRemove

        function m.SyncChoiceVisuals()
            for _, rb in ipairs(m.reasonBtns) do
                Theme:SetButtonActive(rb, rb._reasonId == m._selectedReason, "default")
            end
            for _, dbBtn in ipairs(m.durBtns) do
                Theme:SetButtonActive(dbBtn, dbBtn._durSec == m._selectedDur, "default")
            end
        end

        btnSave:SetScript("OnClick", function()
            local raw = Compat.CleanInput and Compat.CleanInput(nameIn:GetText() or "") or (nameIn:GetText() or "")
            if not raw or raw == "" then
                ns:Print("%s", L["Enter a character name to block."])
                return
            end
            if raw:find("#", 1, true) then
                ns:Print("%s", L["Use a character name (BattleTags are never stored)."])
                return
            end
            if Store and Store.SetAccountIgnore then
                local saved = Store:SetAccountIgnore(raw, {
                    name = raw,
                    reason = m._selectedReason or "OTHER",
                    note = noteIn:GetText() or "",
                    durationSec = m._selectedDur or 0,
                    hideChat = hideChatCb:GetChecked() == true,
                })
                if saved then
                    ns:Print("%s: %s", L["Account Ignore saved"], saved.name or raw)
                end
            end
            nameIn:ClearFocus()
            noteIn:ClearFocus()
            m:Hide()
        end)

        btnRemove:SetScript("OnClick", function()
            local keyToRemove = m._editingKey
            local dispToRemove = m._editingDisplay or keyToRemove
            if not keyToRemove then return end
            local function DoRemove()
                if Store and Store.RemoveAccountIgnore then
                    Store:RemoveAccountIgnore(keyToRemove, true)
                    ns:Print("%s: %s", L["Account Ignore removed"], dispToRemove or keyToRemove)
                end
                m:Hide()
            end
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Unblock"],
                    message = L["Are you sure you want to remove '%s' from your Account Ignore list?"]:format(dispToRemove or keyToRemove),
                    confirmText = L["Unblock"],
                    confirmVariant = "danger",
                    onConfirm = DoRemove,
                })
            else
                DoRemove()
            end
        end)

        accountIgnoreModal = m
        SocialPanels:TrackModal(m)
    end

    local m = accountIgnoreModal
    Theme:PrepareTopOverlayModal(m, 855)
    local pal = Theme:GetPalette()
    Theme:ApplyBackdrop(m, "window", pal)
    if m.title and pal then
        local gc = pal.textGold or pal.accent or { 1.0, 0.85, 0.30 }
        m.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    if m.footerSep and pal then
        local bc = pal.accentBorder or pal.surfaceBorder or { 0.55, 0.45, 0.25 }
        m.footerSep:SetColorTexture(bc[1], bc[2], bc[3], 0.35)
    end
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnTarget, "default")
    if m.btnRecent then Theme:StyleButton(m.btnRecent, "default") end
    Theme:StyleButton(m.btnSave, "primary")
    Theme:StyleButton(m.btnCancel, "default")
    Theme:StyleButton(m.btnRemove, "danger")
    if Theme.StyleEditBox then
        if m.nameIn then Theme:StyleEditBox(m.nameIn) end
        if m.noteIn then Theme:StyleEditBox(m.noteIn) end
    end
    for _, rb in ipairs(m.reasonBtns) do Theme:StyleButton(rb, "default") end
    for _, dbBtn in ipairs(m.durBtns) do Theme:StyleButton(dbBtn, "default") end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end

    local lookupInput = rawKey or displayName
    local existing, existKey
    if lookupInput and Store and Store.GetAccountIgnore then
        existing, existKey = Store:GetAccountIgnore(lookupInput)
    end
    if existing then
        m._editingKey = existKey or lookupInput
        m._editingDisplay = existing.name or displayName or lookupInput
        m.nameIn:SetText(existing.name or displayName or "")
        m.noteIn:SetText(existing.note or "")
        m._selectedReason = existing.reason or "OTHER"
        if (existing.expiresAt or 0) <= 0 then
            m._selectedDur = 0
        else
            local rem = existing.expiresAt - time()
            if rem <= 100000 then m._selectedDur = 86400
            elseif rem <= 700000 then m._selectedDur = 604800
            else m._selectedDur = 2592000 end
        end
        m.hideChatCb:SetChecked(existing.hideChat ~= false)
        if m.dateInfoFs then
            local blkDate = (Store and Store.GetBlockDetails and Store:GetBlockDetails(existKey or lookupInput, L, existing.name or displayName))
            local dateTxt = blkDate and blkDate.dateWithRelText or ""
            if dateTxt ~= "" then
                m.dateInfoFs:SetText("|cffff9b9b" .. L["Blocked on:"] .. "|r " .. dateTxt)
                m.dateInfoFs:Show()
            else
                m.dateInfoFs:Hide()
            end
        end
        m.btnRemove:Show()
    else
        m._editingKey = nil
        m._editingDisplay = nil
        m.nameIn:SetText(displayName or "")
        local prevMeta = (lookupInput and Store)
            and ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lookupInput)) or (Store.GetSocialMeta and Store:GetSocialMeta(lookupInput)))
            or nil
        m.noteIn:SetText((prevMeta and prevMeta.note) or "")
        m._selectedReason = "SPAM"
        m._selectedDur = 0
        m.hideChatCb:SetChecked(true)
        if m.dateInfoFs then m.dateInfoFs:Hide() end
        m.btnRemove:Hide()
    end
    m.SyncChoiceVisuals()
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    if (m.nameIn:GetText() or "") == "" then
        m.nameIn:SetFocus()
    else
        m.noteIn:SetFocus()
    end
end

local addAvoidModal
function SocialPanels:_openAddAvoidModalImpl(displayName, rawKey)
    if not addAvoidModal then
        local m = CreateFrame("Frame", "SocialCentralAddAvoidModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(458, 250)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_add_avoid" })
        table.insert(UISpecialFrames, "SocialCentralAddAvoidModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Add to Avoid List"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.nameIn then m.nameIn:ClearFocus() end
                if m.noteIn then m.noteIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -8)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Add to Avoid List"],
            L["Flags any player across your account as Avoid with an optional note, triggering Group Avoid Warnings, Group Finder warnings, and Target Radar alerts if you cross paths again."],
            L["Type a name, click Target or Recent, optionally hide official chat (Account Ignore), and click Save or Remove when editing. Never stores BattleTags or Real IDs."],
            "RIGHT", "LEFT", -6, 0
        )

        local nameLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("TOPLEFT", 16, -44)
        nameLbl:SetText(L["Character Name:"])

        local avoidDateInfoFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        avoidDateInfoFs:SetPoint("LEFT", nameLbl, "RIGHT", 8, 0)
        avoidDateInfoFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        avoidDateInfoFs:SetJustifyH("RIGHT")
        avoidDateInfoFs:SetWordWrap(false)
        avoidDateInfoFs:Hide()
        m.dateInfoFs = avoidDateInfoFs

        local btnTarget = Theme:CreateButton(m, 64, 22, L["Target"], "default")
        Theme:AutoFitButton(btnTarget, 58, 12, 98)
        btnTarget:SetPoint("TOPRIGHT", -16, -60)
        btnTarget:SetScript("OnClick", function()
            if UnitExists and UnitIsPlayer and ns.Safe
                and ns.Safe.Bool(ns.Safe.Call(UnitExists, "target")) == true
                and ns.Safe.Bool(ns.Safe.Call(UnitIsPlayer, "target")) == true
            then
                local resolved = Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("target", nil, nil, true)
                local tName = (resolved and resolved.fullName) or (UnitName and ns.Safe.String(ns.Safe.Call(UnitName, "target")))
                if tName and tName ~= "" then
                    m.nameIn:SetText(tName)
                end
            else
                ns:Print("%s", L["Target a player first."])
            end
        end)
        m.btnTarget = btnTarget

        local btnRecent = Theme:CreateButton(m, 68, 22, L["Recent"], "default")
        Theme:AutoFitButton(btnRecent, 58, 12, 102)
        btnRecent:SetPoint("RIGHT", btnTarget, "LEFT", -4, 0)
        btnRecent:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            local candidates = SocialPanels:GetRecentPlayerCandidates(14)
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Recent"])
                if #candidates == 0 then
                    root:CreateButton(L["None"], function() end)
                    return
                end
                for _, cand in ipairs(candidates) do
                    local hex = Compat.ClassHex(cand.classFile)
                    local disp = cand.name
                    local tag = cand.isLeaver and (" |cffff9b42[" .. L["Left early"] .. "]|r")
                        or (cand.tag and (" |cff9da7b5[" .. cand.tag .. "]|r") or "")
                    local candNote = cand.note
                    root:CreateButton(hex .. disp .. "|r" .. tag, function()
                        m.nameIn:SetText(disp)
                        if candNote and candNote ~= "" and (m.noteIn:GetText() or "") == "" then
                            m.noteIn:SetText(candNote)
                        end
                    end)
                end
            end)
        end)
        m.btnRecent = btnRecent

        local nameIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 48, clearButton = true, placeholder = L["FirstName Surname"] })
        nameIn:SetPoint("TOPLEFT", 16, -60)
        nameIn:SetPoint("RIGHT", btnRecent, "LEFT", -6, 0)
        nameIn:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        m.nameIn = nameIn

        local noteLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        noteLbl:SetPoint("TOPLEFT", 16, -94)
        noteLbl:SetText(L["Optional Note:"])

        local btnPreset = Theme:CreateButton(m, 88, 20, L["Left early"], "default")
        Theme:AutoFitButton(btnPreset, 74, 12, 124)
        btnPreset:SetPoint("TOPRIGHT", -16, -92)
        btnPreset:SetScript("OnClick", function()
            m.noteIn:SetText(L["Left dungeon/raid before completion"])
            m.noteIn:SetFocus()
        end)
        m.btnPreset = btnPreset

        local noteIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 140, clearButton = true, placeholder = L["Add details (optional)..."] })
        noteIn:SetPoint("TOPLEFT", 16, -116)
        noteIn:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        noteIn:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        m.noteIn = noteIn

        local alsoIgnoreCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        alsoIgnoreCb:SetSize(22, 22)
        alsoIgnoreCb:SetPoint("TOPLEFT", 14, -146)
        local alsoIgnoreLbl = alsoIgnoreCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        alsoIgnoreLbl:SetPoint("LEFT", alsoIgnoreCb, "RIGHT", 4, 0)
        alsoIgnoreLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        alsoIgnoreLbl:SetJustifyH("LEFT")
        alsoIgnoreLbl:SetWordWrap(true)
        alsoIgnoreLbl:SetText(L["Also hide official chat across account (Account Ignore)"])
        m.alsoIgnoreCb = alsoIgnoreCb

        local footerSep = m:CreateTexture(nil, "ARTWORK")
        footerSep:SetHeight(1)
        footerSep:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 48)
        footerSep:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 48)
        footerSep:SetColorTexture(0.55, 0.45, 0.25, 0.35)

        local btnSave = Theme:CreateButton(m, 124, 24, L["Add to Avoid List"], "primary")
        Theme:AutoFitButton(btnSave, 110, 16, 190)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 86, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 80, 14, 136)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function()
            nameIn:ClearFocus()
            noteIn:ClearFocus()
            m:Hide()
        end)
        m.btnCancel = btnCancel

        local btnRemove = Theme:CreateButton(m, 96, 24, L["Remove"], "danger")
        Theme:AutoFitButton(btnRemove, 84, 14, 130)
        btnRemove:SetPoint("BOTTOMLEFT", 16, 14)
        btnRemove:Hide()
        btnRemove:SetScript("OnClick", function()
            local keyToRemove = m._editingKey
            local dispToRemove = m._editingDisplay or keyToRemove
            if not keyToRemove then return end
            SocialPanels:ConfirmToggleOrRemoveAvoid(keyToRemove, dispToRemove, function()
                m:Hide()
            end)
        end)
        m.btnRemove = btnRemove

        btnSave:SetScript("OnClick", function()
            local raw = Compat.CleanInput and Compat.CleanInput(nameIn:GetText() or "") or (nameIn:GetText() or "")
            if not raw or raw == "" then
                ns:Print("%s", L["Enter a character name first."])
                return
            end
            if raw:find("#", 1, true) or raw:find("|K", 1, true) then
                ns:Print("%s", L["Use a character name (BattleTags are never stored)."])
                return
            end
            local nTxt = noteIn:GetText() or ""
            local rawParsedLk = Compat.ParseCharacterFields and Compat.ParseCharacterFields(raw) or nil
            local editParsedLk = m._editingKey and ((Compat.ParseCharacterFields and Compat.ParseCharacterFields(m._editingKey)) or m._editingKey:lower()) or nil
            local saveTargetKey = (m._editingKey and editParsedLk and ((not rawParsedLk) or rawParsedLk == editParsedLk))
                and m._editingKey
                or raw
            if Store and Store.FlagPlayerAvoid then
                if saveTargetKey == m._editingKey and Store.SetSocialMeta then
                    Store:SetSocialMeta(saveTargetKey, { flag = "AVOID", note = nTxt, displayName = raw })
                    ns:Print("|cffff4d4d[!] %s|r", L["%s added to your Avoid list."]:format(raw))
                else
                    local saved = Store:FlagPlayerAvoid(raw, nTxt, raw)
                    if saved then
                        ns:Print("|cffff4d4d[!] %s|r", L["%s added to your Avoid list."]:format(saved.displayName or raw))
                    end
                end
            elseif Store and Store.SetSocialMeta then
                Store:SetSocialMeta(saveTargetKey, { flag = "AVOID", note = nTxt, displayName = raw })
                ns:Print("|cffff4d4d[!] %s|r", L["%s added to your Avoid list."]:format(raw))
            end
            local wantHideChat = (m.alsoIgnoreCb and m.alsoIgnoreCb:GetChecked() == true)
            if wantHideChat and Store and Store.SetAccountIgnore then
                local existingIgnSave, existingIgnKey = nil, nil
                if Store.GetAccountIgnore then
                    existingIgnSave, existingIgnKey = Store:GetAccountIgnore(saveTargetKey)
                end
                Store:SetAccountIgnore(existingIgnKey or saveTargetKey, {
                    name = raw,
                    reason = (existingIgnSave and existingIgnSave.reason) or "OTHER",
                    note = nTxt,
                    durationSec = (not existingIgnSave) and 0 or nil,
                    hideChat = true,
                })
            elseif (not wantHideChat) and m._wasAlsoIgnored and saveTargetKey == m._editingKey and Store and Store.RemoveAccountIgnore then
                Store:RemoveAccountIgnore(saveTargetKey, true)
            end
            nameIn:ClearFocus()
            noteIn:ClearFocus()
            m:Hide()
        end)

        addAvoidModal = m
        SocialPanels:TrackModal(m)
    end

    local m = addAvoidModal
    Theme:PrepareTopOverlayModal(m, 855)
    local pal = Theme:GetPalette()
    Theme:ApplyBackdrop(m, "window", pal)
    if m.title and pal then
        local gc = pal.textGold or pal.accent or { 1.0, 0.85, 0.30 }
        m.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnTarget, "default")
    if m.btnRecent then Theme:StyleButton(m.btnRecent, "default") end
    Theme:StyleButton(m.btnPreset, "default")
    Theme:StyleButton(m.btnSave, "primary")
    Theme:StyleButton(m.btnCancel, "default")
    if m.btnRemove then Theme:StyleButton(m.btnRemove, "danger") end
    if Theme.StyleEditBox then
        if m.nameIn then Theme:StyleEditBox(m.nameIn) end
        if m.noteIn then Theme:StyleEditBox(m.noteIn) end
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end

    local lookupInput = rawKey or displayName
    local existingMeta = (lookupInput and Store)
        and ((Store.GetResolvedSocialMeta and Store:GetResolvedSocialMeta(lookupInput)) or (Store.GetSocialMeta and Store:GetSocialMeta(lookupInput)))
        or nil
    local existingIgn = (lookupInput and Store and Store.GetAccountIgnore) and Store:GetAccountIgnore(lookupInput) or nil
    local isExistingAvoid = (existingMeta and existingMeta.flag == "AVOID") == true
    m._wasAlsoIgnored = (isExistingAvoid and existingIgn ~= nil)
    if isExistingAvoid and lookupInput then
        m._editingKey = lookupInput
        m._editingDisplay = (existingMeta and existingMeta.displayName) or (existingIgn and existingIgn.name) or displayName or lookupInput
        m.nameIn:SetText(displayName or (existingMeta and existingMeta.displayName) or (existingIgn and existingIgn.name) or rawKey or "")
        m.noteIn:SetText((existingMeta and existingMeta.note) or (existingIgn and existingIgn.note) or "")
        if m.dateInfoFs then
            local blkInfo = Store and Store.GetBlockDetails and Store:GetBlockDetails(lookupInput, L, m._editingDisplay) or nil
            local dateTxt = blkInfo and blkInfo.dateWithRelText or ""
            if dateTxt ~= "" then
                m.dateInfoFs:SetText("|cffff9b9b" .. L["Blocked on:"] .. "|r " .. dateTxt)
                m.dateInfoFs:Show()
            else
                m.dateInfoFs:Hide()
            end
        end
        if m.alsoIgnoreCb then m.alsoIgnoreCb:SetChecked(existingIgn ~= nil) end
        Theme:SetButtonText(m.btnSave, L["Save"])
        Theme:AutoFitButton(m.btnSave, 90, 16, 170)
        if m.btnRemove then m.btnRemove:Show() end
    else
        m._editingKey = nil
        m._editingDisplay = nil
        m.nameIn:SetText(displayName or rawKey or "")
        m.noteIn:SetText("")
        if m.dateInfoFs then m.dateInfoFs:Hide() end
        if m.alsoIgnoreCb then m.alsoIgnoreCb:SetChecked(false) end
        Theme:SetButtonText(m.btnSave, L["Add to Avoid List"])
        Theme:AutoFitButton(m.btnSave, 110, 16, 190)
        if m.btnRemove then m.btnRemove:Hide() end
    end
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    if (m.nameIn:GetText() or "") == "" then
        m.nameIn:SetFocus()
    else
        m.noteIn:SetFocus()
    end
end

local mentionKeywordsModal
function SocialPanels:_openMentionKeywordsModalImpl()
    if not mentionKeywordsModal then
        local m = CreateFrame("Frame", "SocialCentralMentionKeywordsModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(508, 330)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_mention_keywords" })
        table.insert(UISpecialFrames, "SocialCentralMentionKeywordsModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Mentions & Keywords Radar"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.nickIn then m.nickIn:ClearFocus() end
                if m.kwIn then m.kwIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Mentions & Keywords Radar"],
            L["Highlights matched words in gold directly inside chat messages, triggers optional alerts, and logs matches in the Mentions Radar whenever your name, nicknames, or keywords appear in selected channels."],
            L["Separate multiple entries with commas (e.g. 'Onyxia, Crusader, Portal, Tank'). Respects Do Not Disturb and Auto-Silence in Instances."],
            "RIGHT", "LEFT", -6, 0
        )

        local function MakeModalCb(xOff, yOff, text, maxW)
            local cb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
            cb:SetSize(22, 22)
            cb:SetPoint("TOPLEFT", xOff, yOff)
            cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cb.text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            if maxW then
                cb.text:SetWidth(maxW)
            else
                cb.text:SetPoint("RIGHT", m, "RIGHT", -16, 0)
            end
            cb.text:SetJustifyH("LEFT")
            cb.text:SetWordWrap(false)
            cb.text:SetText(text)
            return cb
        end

        m.enableCb = MakeModalCb(14, -42, L["Enable Mentions & Keywords Radar"])
        m.soundCb = MakeModalCb(14, -66, L["Play audio chime on mention or keyword match"])

        local nickLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nickLbl:SetPoint("TOPLEFT", 16, -96)
        nickLbl:SetPoint("TOPRIGHT", -16, -96)
        nickLbl:SetJustifyH("LEFT")
        nickLbl:SetWordWrap(false)
        nickLbl:SetText(L["Personal nicknames / alt names (comma-separated):"])
        local nickIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 160, clearButton = true, placeholder = L["e.g. Rapha, Tank, MainName"] })
        nickIn:SetPoint("TOPLEFT", 16, -112)
        nickIn:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        nickIn:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        nickIn:SetScript("OnEnterPressed", function()
            if m.btnSave and m.btnSave.Click then m.btnSave:Click() end
        end)
        m.nickIn = nickIn

        local kwLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kwLbl:SetPoint("TOPLEFT", 16, -142)
        kwLbl:SetPoint("TOPRIGHT", -16, -142)
        kwLbl:SetJustifyH("LEFT")
        kwLbl:SetWordWrap(false)
        kwLbl:SetText(L["Custom monitored keywords (comma-separated):"])
        local kwIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 200, clearButton = true, placeholder = L["e.g. Onyxia, Crusader, Portal, BRD"] })
        kwIn:SetPoint("TOPLEFT", 16, -158)
        kwIn:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        kwIn:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        kwIn:SetScript("OnEnterPressed", function()
            if m.btnSave and m.btnSave.Click then m.btnSave:Click() end
        end)
        m.kwIn = kwIn

        local chLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        chLbl:SetPoint("TOPLEFT", 16, -188)
        chLbl:SetPoint("TOPRIGHT", -16, -188)
        chLbl:SetJustifyH("LEFT")
        chLbl:SetWordWrap(false)
        chLbl:SetText(L["Monitored chat channels:"])

        m.chGuildCb = MakeModalCb(14, -206, L["Guild / Officer"], 206)
        m.chGroupCb = MakeModalCb(256, -206, L["Party / Raid / Instance"])
        m.chSayCb = MakeModalCb(14, -232, L["Say / Yell"], 206)
        m.chPubCb = MakeModalCb(256, -232, L["Public Channels (Trade/General)"])

        local footerSep = m:CreateTexture(nil, "ARTWORK")
        footerSep:SetHeight(1)
        footerSep:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 48)
        footerSep:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 48)
        footerSep:SetColorTexture(0.55, 0.45, 0.25, 0.35)
        m.footerSep = footerSep

        local btnSave = Theme:CreateButton(m, 96, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 86, 16, 140)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 84, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 78, 14, 130)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function()
            nickIn:ClearFocus()
            kwIn:ClearFocus()
            m:Hide()
        end)
        m.btnCancel = btnCancel

        local btnTest = Theme:CreateButton(m, 128, 24, L["Test Mention Alert"], "default")
        Theme:AutoFitButton(btnTest, 112, 16, 204)
        btnTest:SetPoint("BOTTOMLEFT", 16, 14)
        btnTest:SetScript("OnClick", function()
            if ns.Chat and ns.Chat.TriggerTestMention then
                ns.Chat:TriggerTestMention()
            end
        end)
        m.btnTest = btnTest

        btnSave:SetScript("OnClick", function()
            local s = ns.db and ns.db.settings
            if s then
                s.mentionAlertsEnabled = m.enableCb:GetChecked() == true
                s.mentionSound = m.soundCb:GetChecked() == true
                s.mentionNicknames = (Compat.CleanInput and Compat.CleanInput(nickIn:GetText() or "")) or ""
                s.mentionKeywords = (Compat.CleanInput and Compat.CleanInput(kwIn:GetText() or "")) or ""
                s.mentionWatchGuild = m.chGuildCb:GetChecked() == true
                s.mentionWatchGroup = m.chGroupCb:GetChecked() == true
                s.mentionWatchSayYell = m.chSayCb:GetChecked() == true
                s.mentionWatchPublic = m.chPubCb:GetChecked() == true
            end
            nickIn:ClearFocus()
            kwIn:ClearFocus()
            if ns.Chat and ns.Chat.MarkMentionsPromptAnswered then
                ns.Chat:MarkMentionsPromptAnswered()
            end
            ns:Emit("SETTINGS_UPDATED")
            ns:Emit("CHAT_UPDATED")
            m:Hide()
        end)

        mentionKeywordsModal = m
        SocialPanels:TrackModal(m)
    end

    local m = mentionKeywordsModal
    local s = ns.db and ns.db.settings or {}
    Theme:PrepareTopOverlayModal(m, 855)
    local pal = Theme:GetPalette()
    Theme:ApplyBackdrop(m, "window", pal)
    if m.title and pal then
        local gc = pal.textGold or pal.accent or { 1.0, 0.85, 0.30 }
        m.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnSave, "primary")
    Theme:StyleButton(m.btnCancel, "default")
    Theme:StyleButton(m.btnTest, "default")
    if Theme.StyleEditBox then
        if m.nickIn then Theme:StyleEditBox(m.nickIn) end
        if m.kwIn then Theme:StyleEditBox(m.kwIn) end
    end
    if m.footerSep then
        local bc = (pal and (pal.accentBorder or pal.surfaceBorder)) or { 0.55, 0.45, 0.25 }
        m.footerSep:SetColorTexture(bc[1], bc[2], bc[3], 0.35)
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end

    local function SyncMentionModalDeps()
        local en = (m.enableCb:GetChecked() == true)
        local subAlpha = en and 1.0 or 0.45
        for _, cb in ipairs({ m.soundCb, m.chGuildCb, m.chGroupCb, m.chSayCb, m.chPubCb }) do
            if cb then
                cb:SetEnabled(en)
                cb:SetAlpha(subAlpha)
            end
        end
        for _, inp in ipairs({ m.nickIn, m.kwIn }) do
            if inp then
                if inp.SetEnabled then inp:SetEnabled(en) end
                inp:SetAlpha(subAlpha)
            end
        end
    end
    m.enableCb:SetScript("OnClick", SyncMentionModalDeps)

    m.enableCb:SetChecked(s.mentionAlertsEnabled ~= false)
    m.soundCb:SetChecked(s.mentionSound ~= false)
    m.nickIn:SetText(s.mentionNicknames or "")
    m.kwIn:SetText(s.mentionKeywords or "")
    m.chGuildCb:SetChecked(s.mentionWatchGuild ~= false)
    m.chGroupCb:SetChecked(s.mentionWatchGroup ~= false)
    m.chSayCb:SetChecked(s.mentionWatchSayYell ~= false)
    m.chPubCb:SetChecked(s.mentionWatchPublic ~= false)
    SyncMentionModalDeps()

    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
end

local filteredChatModal
function SocialPanels:_openFilteredChatModalImpl()
    if not filteredChatModal then
        local m = CreateFrame("Frame", "SocialCentralFilteredChatModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(556, 368)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_filtered_chat" })
        table.insert(UISpecialFrames, "SocialCentralFilteredChatModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Filtered Chat Log"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function() m:Hide() end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Filtered Chat Log"],
            L["Shows every message hidden this session by your Account Ignore list or the optional Public Anti-Spam Shield so nothing legitimate is ever lost silently."],
            L["Click any row to copy the message, edit/remove an Account Ignore, or block a spammer permanently."],
            "RIGHT", "LEFT", -6, 0
        )

        local summaryLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        summaryLbl:SetPoint("TOPLEFT", 16, -40)
        summaryLbl:SetPoint("TOPRIGHT", -16, -40)
        summaryLbl:SetJustifyH("LEFT")
        m.summaryLbl = summaryLbl

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", 14, -60)
        listWrap:SetPoint("BOTTOMRIGHT", -14, 46)
        m.listWrap = listWrap

        local function FormatFilteredLogBody(it, streamerOn, maxLen)
            if not it then return "" end
            local isPrivateCh = (it.channel == "WHISPER" or it.channel == "BN_WHISPER" or it.channel == L["Whisper"] or it.channel == "Battle.net" or it.channel == L["Battle.net"])
            if streamerOn and isPrivateCh then
                return L["[Hidden in Streamer Mode]"]
            end
            if ns.Chat and ns.Chat.FormatCompactPreview then
                return ns.Chat:FormatCompactPreview(it.text or "", maxLen or 240, it)
            end
            local txt = tostring(it.text or "")
            local tags = (ns.Chat and ns.Chat._RICH_LINK_TAGS) or SocialPanels._RICH_LINK_TAGS
            if not tags then
                tags = { "item", "spell", "ach", "quest", "enchant" }
                SocialPanels._RICH_LINK_TAGS = tags
            end
            for _, tag in ipairs(tags) do
                txt = txt:gsub("{" .. tag .. ":%d+:([^}]+)}", "[%1]")
            end
            return txt:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("[\r\n]+", " ")
        end

        local scroll = Theme:CreateScrollList(listWrap, 42, function(rowParent, _, rh)
            local r = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rh)
            r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.06)
            r.top = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.top:SetPoint("TOPLEFT", 8, -5)
            r.top:SetPoint("TOPRIGHT", -8, -5)
            r.top:SetJustifyH("LEFT")
            r.top:SetWordWrap(false)

            r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.sub:SetPoint("BOTTOMLEFT", 8, 5)
            r.sub:SetPoint("BOTTOMRIGHT", -8, 5)
            r.sub:SetJustifyH("LEFT")
            r.sub:SetWordWrap(false)

            r:SetScript("OnClick", function(selfBtn)
                local it = selfBtn._item
                if not it then return end
                if MenuUtil and MenuUtil.CreateContextMenu then
                    local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
                    local senderTitle = it.sender or "?"
                    if streamerOn and senderTitle:find("#", 1, true) and Compat.MaskStreamerBNetName then
                        senderTitle = Compat.MaskStreamerBNetName(senderTitle)
                    end
                    MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                        root:CreateTitle(senderTitle)
                        root:CreateButton(L["Copy Message"], function()
                            if ns.UI and ns.UI.OpenCopyModal then
                                local isPrivCopy = (it.channel == "WHISPER" or it.channel == "BN_WHISPER" or it.channel == L["Whisper"] or it.channel == "Battle.net" or it.channel == L["Battle.net"])
                                local copyBody = (streamerOn and isPrivCopy) and L["[Hidden in Streamer Mode]"] or (it.text or "")
                                ns.UI:OpenCopyModal(senderTitle .. ": " .. copyBody, L["Copy Message"], L["Press Ctrl+C to copy this message."])
                            end
                        end)
                        if it.lookupKey and it.lookupKey ~= "" then
                            local isIgn = Store and Store.IsAccountIgnored and Store:IsAccountIgnored(it.lookupKey)
                            if isIgn then
                                root:CreateButton(L["Edit Account Ignore..."], function()
                                    SocialPanels:OpenAccountIgnoreModal(it.sender, it.lookupKey)
                                end)
                                root:CreateButton("|cff3fb950" .. L["Unblock"] .. "|r", function()
                                    if ns.UI and ns.UI.OpenConfirmModal then
                                        ns.UI:OpenConfirmModal({
                                            title = L["Unblock"],
                                            message = L["Are you sure you want to remove '%s' from your Account Ignore list?"]:format(senderTitle),
                                            confirmText = L["Unblock"],
                                            confirmVariant = "danger",
                                            onConfirm = function()
                                                if Store and Store.RemoveAccountIgnore then
                                                    Store:RemoveAccountIgnore(it.lookupKey, true)
                                                end
                                            end,
                                        })
                                    end
                                end)
                            else
                                root:CreateButton(L["Account Ignore..."], function()
                                    SocialPanels:OpenAccountIgnoreModal(it.sender, it.lookupKey)
                                end)
                            end
                        end
                    end)
                end
            end)
            r:SetScript("OnEnter", function(selfBtn)
                local it = selfBtn._item
                if not (it and GameTooltip) then return end
                local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
                local senderTip = it.sender or "?"
                if streamerOn and senderTip:find("#", 1, true) and Compat.MaskStreamerBNetName then
                    senderTip = Compat.MaskStreamerBNetName(senderTip)
                end
                local bodyTip = FormatFilteredLogBody(it, streamerOn, 240)
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:SetText(senderTip .. " · " .. (it.channel or ""), 1, 0.9, 0.55)
                GameTooltip:AddLine(it.reason or "", 1.0, 0.45, 0.45, true)
                GameTooltip:AddLine(bodyTip, 0.9, 0.92, 0.96, true)
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function()
                if GameTooltip then GameTooltip:Hide() end
            end)
            return r
        end, function(r, item, idx, pal)
            r._item = item
            Theme:ApplyBackdrop(r, (idx % 2 == 1) and "row" or "rowAlt", pal)
            local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
            local tsStr = item.ts and item.ts > 0 and date("[%H:%M]", item.ts) or ""
            local tagCol = (item.filterType == "IGNORE") and "|cffff5555" or "|cffff9b3d"
            local senderDisp = item.sender or "?"
            if streamerOn and senderDisp:find("#", 1, true) and Compat.MaskStreamerBNetName then
                senderDisp = Compat.MaskStreamerBNetName(senderDisp)
            end
            local cleanSub = FormatFilteredLogBody(item, streamerOn, 140)
            r.top:SetText("|cff9da7b5" .. tsStr .. "|r " .. tagCol .. "[" .. (item.reason or "") .. "]|r  |cffffffff" .. senderDisp .. "|r  |cff8ab4f8(" .. (item.channel or "") .. ")|r")
            r.sub:SetText(cleanSub)
            r.sub:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        scroll.container:SetAllPoints(listWrap)
        m.scroll = scroll

        local btnClose = Theme:CreateButton(m, 84, 24, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 78, 14, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -14, 12)
        btnClose:SetScript("OnClick", function() m:Hide() end)
        m.btnClose = btnClose

        local btnClear = Theme:CreateButton(m, 118, 24, L["Clear Log"], "danger")
        Theme:AutoFitButton(btnClear, 98, 16, 150)
        btnClear:SetPoint("BOTTOMLEFT", 14, 12)
        btnClear:SetScript("OnClick", function()
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Clear Log"],
                    message = L["Are you sure you want to clear the session filtered messages log?"],
                    confirmText = L["Clear"],
                    confirmVariant = "danger",
                    onConfirm = function()
                        if ns.Chat and ns.Chat.ClearFilteredChatLog then
                            ns.Chat:ClearFilteredChatLog()
                        end
                    end,
                })
            elseif ns.Chat and ns.Chat.ClearFilteredChatLog then
                ns.Chat:ClearFilteredChatLog()
            end
        end)
        m.btnClear = btnClear

        local btnManageIgn = Theme:CreateButton(m, 156, 24, L["Manage Account Ignores"], "default")
        Theme:AutoFitButton(btnManageIgn, 136, 16, 210)
        btnManageIgn:SetPoint("LEFT", btnClear, "RIGHT", 8, 0)
        btnManageIgn:SetScript("OnClick", function()
            m:Hide()
            if ns.NavigateToModule then
                ns:NavigateToModule("social", { socialFilter = "blocked" })
            end
        end)
        m.btnManageIgn = btnManageIgn

        function m:Refresh()
            local log = (ns.Chat and ns.Chat.GetFilteredChatLog) and ns.Chat:GetFilteredChatLog() or {}
            local total = (ns.Chat and ns.Chat.GetFilteredChatCount) and ns.Chat:GetFilteredChatCount() or #log
            local ignCnt = (Store and Store.GetAccountIgnoresCount) and Store:GetAccountIgnoresCount() or 0
            m.summaryLbl:SetText(string.format(L["Filtered this session: %d  ·  Account Ignores: %d"], total, ignCnt))
            m.scroll:SetData(log, L["No messages have been filtered this session."], false)
        end

        ns:On("CHAT_FILTERED_UPDATED", function()
            if m:IsShown() then m:Refresh() end
        end)
        ns:On("ACCOUNT_IGNORES_UPDATED", function()
            if m:IsShown() then m:Refresh() end
        end)

        filteredChatModal = m
        SocialPanels:TrackModal(m)
    end

    local m = filteredChatModal
    Theme:PrepareTopOverlayModal(m, 855)
    local fPal = Theme:GetPalette()
    Theme:ApplyBackdrop(m, "window", fPal)
    if m.title and fPal then
        local gc = fPal.textGold or fPal.accent or { 1.0, 0.85, 0.30 }
        m.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:ApplyBackdrop(m.listWrap, "surface", fPal)
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnClose, "default")
    Theme:StyleButton(m.btnClear, "danger")
    Theme:StyleButton(m.btnManageIgn, "default")
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end
    m:Refresh()
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
end

-- =====================================================================
-- Messaging Productivity Modals (Schedule, Forward, Starred, Checklist, Poll, Folder)
-- =====================================================================

function SocialPanels:_openSnoozeMenuImpl(anchorBtn, schedId)
    if not (anchorBtn and schedId and MenuUtil and MenuUtil.CreateContextMenu and ns.Chat and ns.Chat.SnoozeScheduledMessage) then
        return
    end
    MenuUtil.CreateContextMenu(anchorBtn, function(_, root)
        root:CreateTitle(L["Snooze Reminder"])
        root:CreateButton("+10 " .. L["min"], function()
            ns.Chat:SnoozeScheduledMessage(schedId, 10)
        end)
        root:CreateButton("+30 " .. L["min"], function()
            ns.Chat:SnoozeScheduledMessage(schedId, 30)
        end)
        root:CreateButton("+1 " .. L["h"], function()
            ns.Chat:SnoozeScheduledMessage(schedId, 60)
        end)
        root:CreateButton("+3 " .. L["h"], function()
            ns.Chat:SnoozeScheduledMessage(schedId, 180)
        end)
        root:CreateButton(L["Tomorrow"] .. " 09:00", function()
            local res = ns.Chat.ParseScheduleDueSpec and ns.Chat:ParseScheduleDueSpec("09:00", time())
            local dt = date("*t", time() + 86400)
            dt.hour, dt.min, dt.sec = 9, 0, 0
            local tomTs = time(dt)
            if ns.Chat.UpdateScheduledMessage then
                ns.Chat:UpdateScheduledMessage(schedId, nil, (tomTs > time() and tomTs) or (res and res.dueAt) or (time() + 43200), nil)
            else
                ns.Chat:SnoozeScheduledMessage(schedId, 720)
            end
        end)
    end)
end

function SocialPanels:SetNotesTagFilter(tagName)
    local clean = type(tagName) == "string" and tagName:gsub("^#", ""):lower() or ""
    if clean == "" then clean = nil end
    SocialPanels._pendingNotesTagFilter = clean or false
    local p = SocialPanels._activeChatHubPanel
    if p then
        p._notesTagFilter = clean
        p._renderedMsgActiveKey = nil
        if p.Refresh then
            p:Refresh(false)
        end
    end
end


local function ResolveScheduleDestinationLabel(threadKey)
    if threadKey == "notes:self" then
        return L["Personal Notes (Reminder)"]
    end
    local thr = ns.Chat and ns.Chat.threads and ns.Chat.threads[threadKey]
    local staticTitles = {
        ["ch:general"] = L["General"],
        ["ch:party"] = L["Party"],
        ["ch:raid"] = L["Raid"],
        ["ch:instance"] = L["Instance"],
        ["ch:guild"] = L["Guild"],
        ["ch:officer"] = L["Officer"],
        ["ch:alliance"] = L["Alliance"],
    }
    local disp = (thr and thr.title) or staticTitles[threadKey] or threadKey
    if Compat.IsStreamerMode and Compat.IsStreamerMode() and thr then
        if thr.kind == "ROOM" then
            disp = L["Private Room"]
        elseif thr.kind == "BN_WHISPER" and Compat.MaskStreamerBNetName then
            disp = Compat.MaskStreamerBNetName(disp)
        end
    end
    return tostring(disp or threadKey)
end

local function OpenScheduleTargetPickerMenu(m)
    if not (m and m.btnTargetPick and MenuUtil and MenuUtil.CreateContextMenu and ns.Chat) then
        return
    end
    MenuUtil.CreateContextMenu(m.btnTargetPick, function(_, root)
        root:CreateTitle(L["Choose Reminder or Chat Destination"])
        root:CreateRadio(L["Personal Notes (Reminder Popup)"], function()
            return m._targetKey == "notes:self"
        end, function()
            m:SetScheduleDestination("notes:self")
        end)
        root:CreateDivider()
        local chanList = {
            { key = "ch:general", label = L["General"] },
            { key = "ch:party", label = L["Party"] },
            { key = "ch:raid", label = L["Raid"] },
            { key = "ch:instance", label = L["Instance"] },
            { key = "ch:guild", label = L["Guild"] },
            { key = "ch:officer", label = L["Officer"] },
            { key = "ch:alliance", label = L["Alliance"] },
        }
        local chanSub = root:CreateButton(L["Channels & Group"])
        for _, ch in ipairs(chanList) do
            local ck = ch.key
            chanSub:CreateRadio(ch.label, function()
                return m._targetKey == ck
            end, function()
                m:SetScheduleDestination(ck)
            end)
        end
        local directItems = {}
        for tk, tObj in pairs(ns.Chat.threads or {}) do
            if type(tObj) == "table" and (tObj.kind == "WHISPER" or tObj.kind == "BN_WHISPER" or tObj.kind == "ROOM") then
                directItems[#directItems + 1] = {
                    key = tk,
                    label = ResolveScheduleDestinationLabel(tk),
                    lastAt = tonumber(tObj.lastAt) or 0,
                }
            end
        end
        if #directItems > 0 then
            table.sort(directItems, function(a, b)
                if a.lastAt ~= b.lastAt then return a.lastAt > b.lastAt end
                return a.label < b.label
            end)
            local directSub = root:CreateButton(L["Recent Chats & Rooms"])
            for i = 1, math.min(20, #directItems) do
                local item = directItems[i]
                directSub:CreateRadio(item.label, function()
                    return m._targetKey == item.key
                end, function()
                    m:SetScheduleDestination(item.key)
                end)
            end
        end
    end)
end

function SocialPanels:_openScheduleMessageModalImpl(threadKey, initialText, editRecOrOpts)
    local editRec = (type(editRecOrOpts) == "table" and editRecOrOpts.id ~= nil) and editRecOrOpts or nil
    local optTrig = (type(editRecOrOpts) == "table" and editRecOrOpts.id == nil) and editRecOrOpts.triggerType or nil
    local rawPick = (editRec and editRec.threadKey) or threadKey or (ns.Chat and ns.Chat.activeThreadKey) or "notes:self"
    local targetKey = ResolveWritableScheduleTarget(rawPick)
    local thr = ns.Chat and ns.Chat.threads and ns.Chat.threads[targetKey]
    if targetKey == "notes:self" and not thr and ns.Chat and ns.Chat.EnsurePersonalNotesThread then
        thr = ns.Chat:EnsurePersonalNotesThread()
    end

    if not SocialPanels._scheduleModal then
        local m = CreateFrame("Frame", "SocialCentralScheduleMsgModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(534, 514)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_schedule_msg" })
        table.insert(UISpecialFrames, "SocialCentralScheduleMsgModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Schedule Message / Reminder"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.msgIn then m.msgIn:ClearFocus() end
                if m.customMinIn then m.customMinIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Scheduled Messages & Reminders"],
            L["Schedule personal reminders (automatic popup, sound chime & Personal Notes alert) or delayed/periodic chat messages (1-click Send Now prompt when due, respecting Blizzard rules)."],
            L["Pick 'Personal Notes (Reminder)' or any chat/channel at the top. Use quick buttons, Next Login/After Combat/When Online, or type 30s, 25m, 2h, 20:00, tomorrow 09:00, or DD/MM 20:00."],
            "RIGHT", "LEFT", -6, 0
        )

        local destLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        destLbl:SetPoint("TOPLEFT", 16, -42)
        destLbl:SetText(L["Destination:"])
        destLbl:SetJustifyH("LEFT")
        m.destLbl = destLbl

        local btnTargetPick = Theme:CreateButton(m, 340, 22, "", "default")
        btnTargetPick:SetPoint("LEFT", destLbl, "RIGHT", 8, 0)
        btnTargetPick:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        btnTargetPick:SetScript("OnClick", function()
            OpenScheduleTargetPickerMenu(m)
        end)
        m.btnTargetPick = btnTargetPick

        local modeHintLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        modeHintLbl:SetPoint("TOPLEFT", 16, -65)
        modeHintLbl:SetPoint("TOPRIGHT", -16, -65)
        modeHintLbl:SetJustifyH("LEFT")
        modeHintLbl:SetWordWrap(false)
        m.modeHintLbl = modeHintLbl

        local msgIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 240, placeholder = L["Message or reminder text..."] })
        msgIn:SetPoint("TOPLEFT", modeHintLbl, "BOTTOMLEFT", 0, -6)
        msgIn:SetPoint("TOPRIGHT", -16, -86)
        m.msgIn = msgIn

        local whenLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        whenLbl:SetPoint("TOPLEFT", msgIn, "BOTTOMLEFT", 0, -10)
        whenLbl:SetText(L["Trigger:"])
        m.whenLbl = whenLbl

        local trigWrap = CreateFrame("Frame", nil, m)
        trigWrap:SetPoint("TOPLEFT", whenLbl, "BOTTOMLEFT", 0, -5)
        trigWrap:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        trigWrap:SetWidth(502)
        trigWrap:SetHeight(48)
        m.trigWrap = trigWrap

        local trigDefs = {
            { id = "5m", label = L["5m"], triggerType = "time", delay = 300 },
            { id = "15m", label = L["15m"], triggerType = "time", delay = 900 },
            { id = "1h", label = L["1h"], triggerType = "time", delay = 3600 },
            { id = "3h", label = L["3h"], triggerType = "time", delay = 10800 },
            { id = "online", label = L["When Online"], triggerType = "online" },
            { id = "login", label = L["Next Login"], triggerType = "login" },
            { id = "combat", label = L["After Combat"], triggerType = "out_of_combat" },
        }
        m.trigButtons = {}
        local trigFlowItems = {}
        for _, td in ipairs(trigDefs) do
            local b = Theme:CreateButton(trigWrap, 54, 22, td.label, "default")
            Theme:AutoFitButton(b, 44, 20, 220)
            b._def = td
            b:SetScript("OnClick", function()
                m._selectedTrig = td.id
                if td.id ~= "custom" and m.customMinIn then
                    m.customMinIn:ClearFocus()
                end
                m:SyncChips()
            end)
            m.trigButtons[#m.trigButtons + 1] = b
            trigFlowItems[#trigFlowItems + 1] = b
        end

        local customMinUnit = CreateFrame("Frame", nil, trigWrap)
        customMinUnit:SetSize(168, 22)
        customMinUnit._scFlowWidth = 168
        local customMinIn = Theme:CreateEditBox(customMinUnit, { height = 22, maxLetters = 24, placeholder = L["30s / 15m / 20:00"] })
        customMinIn:SetWidth(164)
        customMinIn:SetPoint("LEFT", customMinUnit, "LEFT", 0, 0)
        customMinIn:HookScript("OnEditFocusGained", function()
            m._selectedTrig = "custom"
            m:SyncChips()
        end)
        customMinIn:HookScript("OnTextChanged", function(selfBox)
            local txt = selfBox:GetText() or ""
            if txt ~= "" and m._selectedTrig ~= "custom" then
                m._selectedTrig = "custom"
                m:SyncChips()
            end
        end)
        customMinIn:SetScript("OnEscapePressed", function(selfBox)
            selfBox:ClearFocus()
        end)
        customMinIn:HookScript("OnEnter", function(selfBox)
            if not GameTooltip then return end
            GameTooltip:SetOwner(selfBox, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Custom Time or Fixed Schedule"], 1, 0.85, 0.25)
            GameTooltip:AddLine(L["Examples:\n- 30s -> in 30 seconds (quick test!)\n- 25 or 25m -> in 25 minutes\n- 2h or 1d -> in 2 hours / 1 day\n- 20:00 or tomorrow 09:00 -> fixed clock time\n- 15/06 21:30 -> exact date and clock time"], 0.90, 0.94, 0.98, true)
            GameTooltip:Show()
        end)
        customMinIn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        m.customMinIn = customMinIn
        m.customMinUnit = customMinUnit
        trigFlowItems[#trigFlowItems + 1] = customMinUnit
        m._trigFlowItems = trigFlowItems

        local repLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        repLbl:SetPoint("TOPLEFT", trigWrap, "BOTTOMLEFT", 0, -10)
        repLbl:SetText(L["Repeat:"])
        m.repLbl = repLbl

        local repWrap = CreateFrame("Frame", nil, m)
        repWrap:SetPoint("TOPLEFT", repLbl, "BOTTOMLEFT", 0, -5)
        repWrap:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        repWrap:SetWidth(502)
        repWrap:SetHeight(24)
        m.repWrap = repWrap

        local repDefs = {
            { id = "none", label = L["Once"] },
            { id = "15m", label = L["15m"] },
            { id = "30m", label = L["30m"] },
            { id = "60m", label = L["1h"] },
            { id = "2h", label = L["2h"] },
            { id = "4h", label = L["4h"] },
            { id = "daily", label = L["Daily"] },
            { id = "weekdays", label = L["Weekdays (Mon-Fri)"] },
            { id = "weekly", label = L["Weekly"] },
        }
        m.repButtons = {}
        for _, rd in ipairs(repDefs) do
            local b = Theme:CreateButton(repWrap, 52, 22, rd.label, "default")
            Theme:AutoFitButton(b, 48, 20, 180)
            b._repId = rd.id
            b:SetScript("OnClick", function()
                m._selectedRepeat = rd.id
                m:SyncChips()
            end)
            m.repButtons[#m.repButtons + 1] = b
        end

        local actionBand = CreateFrame("Frame", nil, m)
        actionBand:SetHeight(24)
        actionBand:SetPoint("TOPLEFT", repWrap, "BOTTOMLEFT", 0, -8)
        actionBand:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        m.actionBand = actionBand

        local btnSave = Theme:CreateButton(actionBand, 128, 22, L["Schedule"], "primary")
        Theme:AutoFitButton(btnSave, 106, 20, 200)
        btnSave:SetPoint("RIGHT", actionBand, "RIGHT", 0, 0)
        m.btnSave = btnSave

        local btnCancelEdit = Theme:CreateButton(actionBand, 88, 22, L["Cancel Edit"], "default")
        Theme:AutoFitButton(btnCancelEdit, 76, 16, 140)
        btnCancelEdit:SetPoint("RIGHT", btnSave, "LEFT", -6, 0)
        btnCancelEdit:Hide()
        btnCancelEdit:SetScript("OnClick", function()
            m._editId = nil
            m.msgIn:SetText("")
            m.customMinIn:SetText("")
            m.errLbl:SetText("")
            m:SyncChips()
        end)
        m.btnCancelEdit = btnCancelEdit

        local silentCb = CreateFrame("CheckButton", nil, actionBand, "UICheckButtonTemplate")
        silentCb:SetSize(20, 20)
        silentCb:SetPoint("LEFT", actionBand, "LEFT", -2, 0)
        local silentLbl = actionBand:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        silentLbl:SetPoint("LEFT", silentCb, "RIGHT", 4, 0)
        silentLbl:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        silentLbl:SetJustifyH("LEFT")
        silentLbl:SetWordWrap(false)
        silentLbl:SetText(L["Silent send (direct addon message only)"])
        m.silentCb = silentCb
        m.silentLbl = silentLbl

        function m:ReflowScheduleChips()
            for _, b in ipairs(m.trigButtons) do
                Theme:AutoFitButton(b, 44, 20, 220)
            end
            for _, b in ipairs(m.repButtons) do
                Theme:AutoFitButton(b, 48, 20, 180)
            end
            if m.btnSave then
                Theme:AutoFitButton(m.btnSave, 106, 20, 200)
            end
            if m.btnCancelEdit then
                Theme:AutoFitButton(m.btnCancelEdit, 76, 16, 140)
            end
            if m.btnClose then
                Theme:AutoFitButton(m.btnClose, 80, 20, 140)
            end
            local trigH = Theme:FlowButtonGroup(m.trigWrap, m._trigFlowItems, 5, 5, 0)
            m.trigWrap:SetHeight(math.max(24, trigH))
            local repH = Theme:FlowButtonGroup(m.repWrap, m.repButtons, 5, 5, 0)
            m.repWrap:SetHeight(math.max(22, repH))
            if m.silentLbl and m.btnSave then
                local leftStop = (m.btnCancelEdit and m.btnCancelEdit:IsShown()) and m.btnCancelEdit or m.btnSave
                m.silentLbl:ClearAllPoints()
                m.silentLbl:SetPoint("LEFT", m.silentCb, "RIGHT", 4, 0)
                m.silentLbl:SetPoint("RIGHT", leftStop, "LEFT", -8, 0)
            end
            local wantH = math.max(506, 370 + trigH + repH)
            if math.abs((m:GetHeight() or 0) - wantH) >= 2 then
                m:SetHeight(wantH)
            end
        end
        m:ReflowScheduleChips()

        local listHdr = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        listHdr:SetPoint("TOPLEFT", actionBand, "BOTTOMLEFT", 0, -10)
        listHdr:SetJustifyH("LEFT")
        listHdr:SetWordWrap(false)
        listHdr:SetText(L["Active & Due Schedules:"])
        m.listHdr = listHdr

        local scopeDefs = {
            { id = "notes", label = L["Notes"] },
            { id = "current", label = L["This Chat"] },
            { id = "all", label = L["All"] },
        }
        m.scopeButtons = {}
        local prevScopeBtn = nil
        for i = #scopeDefs, 1, -1 do
            local sd = scopeDefs[i]
            local sb = Theme:CreateButton(m, 54, 18, sd.label, "default")
            Theme:AutoFitButton(sb, 44, 14, 120)
            sb:SetHeight(19)
            sb._scopeId = sd.id
            if not prevScopeBtn then
                sb:SetPoint("RIGHT", m, "RIGHT", -16, 0)
                sb:SetPoint("TOP", listHdr, "TOP", 0, 2)
            else
                sb:SetPoint("RIGHT", prevScopeBtn, "LEFT", -4, 0)
            end
            sb:SetScript("OnClick", function()
                m._listScope = sd.id
                m:SyncChips()
                m:RefreshList()
            end)
            m.scopeButtons[sd.id] = sb
            prevScopeBtn = sb
        end
        listHdr:SetPoint("RIGHT", prevScopeBtn, "LEFT", -8, 0)

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", listHdr, "BOTTOMLEFT", 0, -4)
        listWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 40)
        m.listWrap = listWrap

        local scroll = Theme:CreateScrollList(listWrap, 40, function(rowParent, _, rh)
            local r = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rh)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.06)
            r.top = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.top:SetPoint("TOPLEFT", 6, -4)
            r.top:SetPoint("TOPRIGHT", -152, -4)
            r.top:SetJustifyH("LEFT")
            r.top:SetWordWrap(false)

            r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.sub:SetPoint("BOTTOMLEFT", 6, 4)
            r.sub:SetPoint("BOTTOMRIGHT", -152, 4)
            r.sub:SetJustifyH("LEFT")
            r.sub:SetWordWrap(false)

            r.btnGo = Theme:CreateButton(r, 56, 20, L["Send"], "primary")
            Theme:AutoFitButton(r.btnGo, 54, 18, 145)
            r.btnGo:SetPoint("RIGHT", -56, 0)

            r.btnPause = Theme:CreateButton(r, 24, 20, "||", "default")
            r.btnPause:SetPoint("RIGHT", -30, 0)

            r.btnDel = Theme:CreateButton(r, 24, 20, "X", "danger")
            r.btnDel:SetPoint("RIGHT", -4, 0)

            r.top:ClearAllPoints()
            r.top:SetPoint("TOPLEFT", 6, -4)
            r.top:SetPoint("TOPRIGHT", r, "TOPRIGHT", -144, -4)
            r.sub:ClearAllPoints()
            r.sub:SetPoint("BOTTOMLEFT", 6, 4)
            r.sub:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -144, 4)

            r:SetScript("OnClick", function()
                local it = r._item
                if it and m.LoadEditRecord then
                    m:LoadEditRecord(it)
                end
            end)
            r.btnGo:SetScript("OnClick", function()
                local it = r._item
                if not (it and ns.Chat and ns.Chat.DispatchDueScheduledMessage) then return end
                local okSent, sendMode = ns.Chat:DispatchDueScheduledMessage(it.id, true)
                if okSent == false then
                    local errTxt = (ns.Chat.GetScheduledDispatchFailureMessage)
                        and ns.Chat:GetScheduledDispatchFailureMessage(sendMode)
                        or L["Could not send scheduled message right now."]
                    m.errLbl:SetText("|cfff54747" .. tostring(errTxt) .. "|r")
                elseif sendMode == "prefilled" then
                    m.errLbl:SetText("|cff7aaeff" .. L["Message prefilled in chat — press Enter to send!"] .. "|r")
                    if m.msgIn then m.msgIn:ClearFocus() end
                    if m.customMinIn then m.customMinIn:ClearFocus() end
                else
                    m.errLbl:SetText("|cff4ade80" .. (it.isReminder and L["Done!"] or L["Sent!"]) .. "|r")
                end
                m:RefreshList()
            end)
            r.btnPause:SetScript("OnClick", function()
                local it = r._item
                if not (it and ns.Chat and ns.Chat.TogglePauseScheduledMessage) then return end
                ns.Chat:TogglePauseScheduledMessage(it.id)
                m:RefreshList()
            end)
            r.btnDel:SetScript("OnClick", function()
                local it = r._item
                if not (it and ns.Chat and ns.Chat.CancelScheduledMessage) then return end
                ns.Chat:CancelScheduledMessage(it.id)
                m:RefreshList()
            end)
            r.btnGo:HookScript("OnEnter", function(selfBtn)
                if not (GameTooltip and r._item) then return end
                GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
                GameTooltip:SetText(r._item.isReminder and L["Done"] or L["Send Now"], 1, 0.85, 0.25)
                GameTooltip:Show()
            end)
            r.btnGo:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            r.btnDel:HookScript("OnEnter", function(selfBtn)
                if not GameTooltip then return end
                GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
                GameTooltip:SetText(L["Cancel"], 1, 0.45, 0.45)
                GameTooltip:Show()
            end)
            r.btnDel:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            return r
        end, function(r, it, idx, pal)
            r._item = it
            Theme:ApplyBackdrop(r, (idx % 2 == 1) and "row" or "rowAlt", pal)
            Theme:StyleButton(r.btnGo, (it.status == "due") and "primary" or "default")
            Theme:StyleButton(r.btnPause, "default")
            Theme:StyleButton(r.btnDel, "danger")
            Theme:SetButtonText(r.btnGo, it.isReminder and L["Done"] or L["Send Now"])
            Theme:AutoFitButton(r.btnGo, 54, 18, 145)
            local rightClear = -math.ceil((r.btnGo:GetWidth() or 80) + 64)
            r.top:ClearAllPoints()
            r.top:SetPoint("TOPLEFT", 6, -4)
            r.top:SetPoint("TOPRIGHT", r, "TOPRIGHT", rightClear, -4)
            r.sub:ClearAllPoints()
            r.sub:SetPoint("BOTTOMLEFT", 6, 4)
            r.sub:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", rightClear, 4)
            Theme:SetButtonText(r.btnPause, (it.status == "paused") and ">" or "||")
            local stCol = (it.status == "due") and "|cff4ade80" or ((it.status == "paused") and "|cffff9b3d" or "|cff8ab4f8")
            local stTxt = (ns.Chat and ns.Chat.FormatScheduleDueLabel)
                and ns.Chat:FormatScheduleDueLabel(it)
                or ((it.status == "due") and L["DUE"] or ((it.status == "paused") and L["Paused"] or ((it.dueAt and date("%d/%m %H:%M", it.dueAt)) or "?")))
            local repLbl = (it.repeatRule and it.repeatRule ~= "none" and ns.Chat and ns.Chat.GetRepeatRuleLabel)
                and ns.Chat:GetRepeatRuleLabel(it.repeatRule)
                or (it.repeatRule and it.repeatRule ~= "none" and tostring(it.repeatRule) or nil)
            local repTxt = repLbl and (" · " .. repLbl) or ""
            r.top:SetText(stCol .. "[" .. stTxt .. repTxt .. "]|r " .. tostring(it.targetDisplay or it.threadKey or ""))
            r.sub:SetText(tostring(it.text or ""))
            r.sub:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        scroll.container:SetAllPoints(listWrap)
        m.scroll = scroll

        local function PrefillScheduleEditInputs(recObj)
            if type(recObj) ~= "table" then return end
            if recObj.triggerType == "online" then
                m._selectedTrig = "online"
                m.customMinIn:SetText("")
            elseif recObj.triggerType == "login" then
                m._selectedTrig = "login"
                m.customMinIn:SetText("")
            elseif recObj.triggerType == "out_of_combat" then
                m._selectedTrig = "combat"
                m.customMinIn:SetText("")
            elseif recObj.dueAt then
                m._selectedTrig = "custom"
                local nowT = time()
                if recObj.fixedHour ~= nil or recObj.hasExplicitDate or math.abs(recObj.dueAt - nowT) >= 7200 then
                    local sameDay = date("%Y-%m-%d", recObj.dueAt) == date("%Y-%m-%d", nowT)
                    m.customMinIn:SetText(sameDay and date("%H:%M", recObj.dueAt) or date("%d/%m %H:%M", recObj.dueAt))
                else
                    local remM = math.max(1, math.ceil((recObj.dueAt - nowT) / 60))
                    m.customMinIn:SetText(tostring(remM))
                end
            else
                m._selectedTrig = "15m"
                m.customMinIn:SetText("")
            end
        end

        function m:SetScheduleDestination(newKey)
            local cleanKey = ResolveWritableScheduleTarget(newKey)
            m._targetKey = cleanKey
            if cleanKey == "notes:self" and m._listScope == "current" then
                m._listScope = "notes"
            elseif cleanKey ~= "notes:self" and m._listScope == "notes" then
                m._listScope = "all"
            end
            m:SyncChips()
            m:RefreshList()
        end

        function m:LoadEditRecord(editRec)
            if type(editRec) ~= "table" then return end
            m._targetKey = ResolveWritableScheduleTarget(editRec.threadKey or m._targetKey)
            m._editId = editRec.id
            PrefillScheduleEditInputs(editRec)
            m._selectedRepeat = editRec.repeatRule or "none"
            m.msgIn:SetText(tostring(editRec.text or ""))
            m.silentCb:SetChecked(editRec.silent == true)
            m:SyncChips()
            m.msgIn:SetFocus()
        end

        local errLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errLbl:SetPoint("BOTTOMLEFT", 16, 14)
        errLbl:SetPoint("RIGHT", -104, 0)
        errLbl:SetJustifyH("LEFT")
        errLbl:SetWordWrap(false)
        m.errLbl = errLbl

        local btnClose = Theme:CreateButton(m, 80, 22, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 80, 20, 140)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 10)
        btnClose:SetScript("OnClick", function()
            msgIn:ClearFocus()
            customMinIn:ClearFocus()
            m:Hide()
        end)
        m.btnClose = btnClose

        function m:SyncChips()
            local isNotesTarget = (m._targetKey == "notes:self")
            local isDirectTarget = (type(m._targetKey) == "string") and (m._targetKey:sub(1, 2) == "w:" or m._targetKey:sub(1, 3) == "bn:")
            if m._selectedTrig == "online" and not isDirectTarget then
                m._selectedTrig = "15m"
            end
            for _, b in ipairs(m.trigButtons) do
                local isOnlineBtn = (b._def.triggerType == "online")
                b:SetEnabled((not isOnlineBtn) or isDirectTarget)
                Theme:SetButtonActive(b, m._selectedTrig == b._def.id, "primary")
            end
            for _, b in ipairs(m.repButtons) do
                Theme:SetButtonActive(b, m._selectedRepeat == b._repId, "primary")
            end
            if m.scopeButtons then
                local sc = m._listScope or "all"
                for sid, sb in pairs(m.scopeButtons) do
                    Theme:StyleButton(sb, (sc == sid) and "primary" or "default")
                    Theme:SetButtonActive(sb, sc == sid, (sc == sid) and "primary" or "default")
                end
            end
            if m.btnTargetPick then
                local destTxt = ResolveScheduleDestinationLabel(m._targetKey)
                Theme:SetButtonText(m.btnTargetPick, destTxt .. "  v")
            end
            if m.modeHintLbl then
                if isNotesTarget then
                    m.modeHintLbl:SetText("|cffffd24d" .. L["Reminder mode:"] .. "|r |cff9da7b5" .. L["Alerts with a floating popup, sound cue, and Personal Notes entry when due."] .. "|r")
                else
                    m.modeHintLbl:SetText("|cff58a6ff" .. L["Scheduled chat mode:"] .. "|r |cff9da7b5" .. L["Prompts a 1-click Send Now alert when due (never auto-sends unattended)."] .. "|r")
                end
            end
            if m.btnCancelEdit then
                m.btnCancelEdit:SetShown(m._editId ~= nil)
            end
            if m.btnSave then
                local saveLbl = m._editId and L["Save"] or (isNotesTarget and L["Schedule Reminder"] or L["Schedule Message"])
                Theme:SetButtonText(m.btnSave, saveLbl)
            end
            m.silentCb:SetShown(not isNotesTarget)
            m.silentLbl:SetShown(not isNotesTarget)
            if m.ReflowScheduleChips then
                m:ReflowScheduleChips()
            end
        end

        function m:RefreshList()
            local filterKey = nil
            if m._listScope == "notes" then
                filterKey = "notes:self"
            elseif m._listScope == "current" then
                filterKey = m._targetKey
            end
            local list = (ns.Chat and ns.Chat.GetScheduledMessages) and ns.Chat:GetScheduledMessages(filterKey, nil) or {}
            m.scroll:SetData(list, L["No scheduled messages yet."], true)
        end

        local function SubmitSchedule()
            m.errLbl:SetText("")
            local txt = Compat.Trim and Compat.Trim(m.msgIn:GetText() or "") or (m.msgIn:GetText() or "")
            if txt == "" then
                m.errLbl:SetText("|cfff54747" .. L["Type a message first."] .. "|r")
                return
            end
            local trigType = "time"
            local delaySec = 900
            local parsedDueAt = nil
            local parsedFixedHour = nil
            local parsedFixedMin = nil
            local parsedExplicitDate = nil
            if m._selectedTrig == "custom" then
                local spec = Compat.Trim and Compat.Trim(m.customMinIn:GetText() or "") or ""
                if ns.Chat and ns.Chat.ParseScheduleDueSpec then
                    local res, perr = ns.Chat:ParseScheduleDueSpec(spec, time())
                    if not res then
                        local msgErr = (perr == "past")
                            and L["Choose a future date and time."]
                            or L["Enter minutes (25, 2h) or clock time (20:00, DD/MM 20:00)."]
                        m.errLbl:SetText("|cfff54747" .. msgErr .. "|r")
                        return
                    end
                    parsedDueAt = res.dueAt
                    parsedFixedHour = res.fixedHour
                    parsedFixedMin = res.fixedMin
                    parsedExplicitDate = res.hasExplicitDate
                else
                    local mins = tonumber(spec)
                    if not mins or mins < 1 then
                        m.errLbl:SetText("|cfff54747" .. L["Enter minutes (>= 1)."] .. "|r")
                        return
                    end
                    delaySec = math.floor(mins * 60)
                end
            else
                for _, b in ipairs(m.trigButtons) do
                    if b._def.id == m._selectedTrig then
                        trigType = b._def.triggerType
                        delaySec = b._def.delay or 900
                        break
                    end
                end
            end
            local finalDueAt = (trigType == "time") and (parsedDueAt or (time() + delaySec)) or nil
            if m._editId and ns.Chat and ns.Chat.UpdateScheduledMessage then
                ns.Chat:UpdateScheduledMessage(m._editId, txt, finalDueAt, m._selectedRepeat, {
                    triggerType = trigType,
                    silent = m.silentCb:GetChecked() == true,
                    fixedHour = parsedFixedHour,
                    fixedMin = parsedFixedMin,
                    hasExplicitDate = parsedExplicitDate,
                })
                m._editId = nil
                Theme:SetButtonText(m.btnSave, L["Schedule"])
            elseif ns.Chat and ns.Chat.ScheduleMessage then
                local rec, err = ns.Chat:ScheduleMessage({
                    threadKey = m._targetKey,
                    text = txt,
                    triggerType = trigType,
                    delaySec = delaySec,
                    dueAt = finalDueAt,
                    fixedHour = parsedFixedHour,
                    fixedMin = parsedFixedMin,
                    hasExplicitDate = parsedExplicitDate,
                    repeatRule = m._selectedRepeat,
                    silent = m.silentCb:GetChecked() == true,
                })
                if not rec then
                    m.errLbl:SetText("|cfff54747" .. tostring(err or L["Could not schedule message."]) .. "|r")
                    return
                end
            end
            m.msgIn:SetText("")
            m.customMinIn:SetText("")
            m.errLbl:SetText("|cff4ade80" .. L["Scheduled!"] .. "|r")
            m:SyncChips()
            m:RefreshList()
        end

        btnSave:SetScript("OnClick", SubmitSchedule)
        msgIn:SetScript("OnEnterPressed", SubmitSchedule)
        customMinIn:SetScript("OnEnterPressed", SubmitSchedule)
        msgIn:SetScript("OnEscapePressed", function() msgIn:ClearFocus(); m:Hide() end)

        ns:On("CHAT_SCHEDULED_UPDATED", function()
            if m:IsShown() then m:RefreshList() end
        end)

        SocialPanels._scheduleModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._scheduleModal
    m._targetKey = targetKey
    m._editId = editRec and editRec.id or nil
    m._listScope = (targetKey == "notes:self") and "notes" or "all"
    m._selectedTrig = (editRec and editRec.triggerType == "online" and "online")
        or (editRec and editRec.triggerType == "login" and "login")
        or (editRec and editRec.triggerType == "out_of_combat" and "combat")
        or (optTrig == "online" and "online")
        or (optTrig == "login" and "login")
        or (optTrig == "out_of_combat" and "combat")
        or "15m"
    m._selectedRepeat = (editRec and editRec.repeatRule) or "none"

    local preBody = (editRec and editRec.text) or initialText or ""
    local preSpec = ""
    if editRec and editRec.triggerType == "time" and editRec.dueAt then
        m._selectedTrig = "custom"
        local nowT = time()
        if editRec.fixedHour ~= nil or editRec.hasExplicitDate or math.abs(editRec.dueAt - nowT) >= 7200 then
            local sameDay = date("%Y-%m-%d", editRec.dueAt) == date("%Y-%m-%d", nowT)
            preSpec = sameDay and date("%H:%M", editRec.dueAt) or date("%d/%m %H:%M", editRec.dueAt)
        else
            preSpec = tostring(math.max(1, math.ceil((editRec.dueAt - nowT) / 60)))
        end
    elseif (not editRec) and type(initialText) == "string" and initialText ~= "" and ns.Chat and ns.Chat.ParseScheduleDueSpec then
        local t1, t2, rest2 = initialText:match("^%s*(%S+)%s+(%S+)%s+(.+)$")
        local parsedTwo = (t1 and t2 and rest2 and rest2 ~= "") and ns.Chat:ParseScheduleDueSpec(t1 .. " " .. t2, time()) or nil
        if parsedTwo then
            preSpec = t1 .. " " .. t2
            preBody = rest2
            m._selectedTrig = "custom"
        else
            local firstTok, restBody = initialText:match("^%s*(%S+)%s+(.+)$")
            if firstTok and restBody and restBody ~= "" then
                local parsedLead = ns.Chat:ParseScheduleDueSpec(firstTok, time())
                if parsedLead then
                    preSpec = firstTok
                    preBody = restBody
                    m._selectedTrig = "custom"
                end
            end
        end
    end

    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    Theme:ApplyBackdrop(m.listWrap, "surface", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnClose, "default")
    Theme:StyleButton(m.btnSave, "primary")
    if m.btnCancelEdit then Theme:StyleButton(m.btnCancelEdit, "default") end
    if m.btnTargetPick then Theme:StyleButton(m.btnTargetPick, "default") end
    if m.ReflowScheduleChips then
        m:ReflowScheduleChips()
    end
    if Theme.StyleEditBox then
        Theme:StyleEditBox(m.msgIn)
        Theme:StyleEditBox(m.customMinIn)
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end

    m.msgIn:SetText(tostring(preBody))
    m.customMinIn:SetText(tostring(preSpec))
    m.silentCb:SetChecked((editRec and editRec.silent == true) or false)
    m.errLbl:SetText("")
    m:SyncChips()
    m:RefreshList()
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    m.msgIn:SetFocus()
end

function SocialPanels:_openOfflineMailModalImpl(targetName, threadKey, prefillBody)
    if type(targetName) ~= "string" or targetName == "" then
        return
    end
    if not SocialPanels._offlineMailModal then
        local m = CreateFrame("Frame", "SocialCentralOfflineMailModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(410, 266)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_offline_mail" })
        table.insert(UISpecialFrames, "SocialCentralOfflineMailModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Queue for Mail"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.subjIn then m.subjIn:ClearFocus() end
                if m.bodyIn then m.bodyIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -8)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Queue for Offline Mail"],
            L["Saves an offline message for any in-game character on the same realm pool and faction so you can send it cleanly in 1 click next time you visit a Mailbox."],
            L["Fill an optional Subject and your Message below, then click Queue for Mail. At any Mailbox, click the queued letter above Send Mail to fill To:, Subject, and Body automatically."],
            "RIGHT", "LEFT", -6, 0
        )

        local destLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        destLbl:SetPoint("TOPLEFT", 16, -42)
        destLbl:SetPoint("TOPRIGHT", -16, -42)
        destLbl:SetJustifyH("LEFT")
        destLbl:SetWordWrap(false)
        m.destLbl = destLbl

        local subjLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        subjLbl:SetPoint("TOPLEFT", 16, -64)
        subjLbl:SetText(L["Subject (optional)"])
        m.subjLbl = subjLbl

        local subjIn = Theme:CreateEditBox(m, 376, 24, L["Offline Message"])
        subjIn:SetPoint("TOPLEFT", 16, -82)
        subjIn:SetPoint("TOPRIGHT", -16, -82)
        subjIn:SetMaxLetters(64)
        m.subjIn = subjIn

        local bodyLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bodyLbl:SetPoint("TOPLEFT", 16, -114)
        bodyLbl:SetText(L["Message"])
        m.bodyLbl = bodyLbl

        local bodyIn = Theme:CreateEditBox(m, 376, 56, L["Write your message to send by Mailbox..."])
        bodyIn:SetPoint("TOPLEFT", 16, -132)
        bodyIn:SetPoint("TOPRIGHT", -16, -132)
        bodyIn:SetMultiLine(true)
        bodyIn:SetMaxLetters(500)
        m.bodyIn = bodyIn

        local errLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errLbl:SetPoint("BOTTOMLEFT", 16, 42)
        errLbl:SetPoint("BOTTOMRIGHT", -16, 42)
        errLbl:SetJustifyH("LEFT")
        errLbl:SetWordWrap(false)
        m.errLbl = errLbl

        local btnClose = Theme:CreateButton(m, 88, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnClose, 76, 16, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 12)
        btnClose:SetScript("OnClick", function()
            if m.subjIn then m.subjIn:ClearFocus() end
            if m.bodyIn then m.bodyIn:ClearFocus() end
            m:Hide()
        end)
        m.btnClose = btnClose

        local btnSave = Theme:CreateButton(m, 128, 24, L["Queue for Mail"], "primary")
        Theme:AutoFitButton(btnSave, 96, 18, 200)
        btnSave:SetPoint("RIGHT", btnClose, "LEFT", -8, 0)
        m.btnSave = btnSave

        local function SubmitOfflineMail()
            local rawBody = m.bodyIn and m.bodyIn:GetText() or ""
            local cleanBody = (Compat and Compat.Trim and Compat.Trim(rawBody)) or rawBody
            if cleanBody == "" then
                m.errLbl:SetText("|cfff54747" .. L["Write a message first."] .. "|r")
                return
            end
            if ns.Chat and ns.Chat.QueueOfflineMail then
                local rec, reason = ns.Chat:QueueOfflineMail({
                    targetDisplay = m._targetName,
                    threadKey = m._threadKey,
                    subject = m.subjIn and m.subjIn:GetText() or "",
                    body = cleanBody,
                })
                if not rec then
                    m.errLbl:SetText("|cfff54747" .. tostring(reason == "cross_faction" and L["Cross-faction targets cannot receive in-game mail."] or L["Could not save message for Mailbox."]) .. "|r")
                    return
                end
                if ns.Chat.SetQuickReplyDraft and m._threadKey then
                    ns.Chat:SetQuickReplyDraft(m._threadKey, "")
                end
                ns:Emit("CHAT_OFFLINE_DRAFT_CONSUMED", {
                    threadKey = m._threadKey,
                    mode = "mail",
                    targetDisplay = m._targetName,
                })
                m:Hide()
                if ns.Chat.NotifyChatInlineFeedback then
                    ns.Chat:NotifyChatInlineFeedback(string.format(L["Saved in Mail Outbox for %s."], m._targetName), { duration = 4.0 })
                end
            end
        end

        btnSave:SetScript("OnClick", SubmitOfflineMail)
        subjIn:SetScript("OnEnterPressed", function()
            if m.bodyIn and m.bodyIn.SetFocus then m.bodyIn:SetFocus() end
        end)
        subjIn:SetScript("OnEscapePressed", function() subjIn:ClearFocus(); m:Hide() end)
        bodyIn:SetScript("OnEscapePressed", function() bodyIn:ClearFocus(); m:Hide() end)

        SocialPanels._offlineMailModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._offlineMailModal
    m._targetName = targetName
    m._threadKey = threadKey
    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnClose, "default")
    Theme:StyleButton(m.btnSave, "primary")
    if Theme.StyleEditBox then
        Theme:StyleEditBox(m.subjIn)
        Theme:StyleEditBox(m.bodyIn)
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    m.destLbl:SetText(L["Recipient"] .. ": |cff58a6ff" .. tostring(targetName) .. "|r")
    m.subjIn:SetText("")
    m.bodyIn:SetText(tostring(prefillBody or ""))
    m.errLbl:SetText("")
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    m.bodyIn:SetFocus()
end

function SocialPanels:_openForwardMessageModalImpl(srcThreadKey, msgIdx)
    if not (srcThreadKey and msgIdx and ns.Chat and ns.Chat.threads) then return end
    local srcThr = ns.Chat.threads[srcThreadKey]
    local entry = srcThr and srcThr.messages and srcThr.messages[msgIdx]
    if not entry then return end

    if not SocialPanels._forwardModal then
        local m = CreateFrame("Frame", "SocialCentralForwardMsgModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(400, 390)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_forward_msg" })
        table.insert(UISpecialFrames, "SocialCentralForwardMsgModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Forward Message"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.searchIn then m.searchIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Forward Message"],
            L["Forwards any message safely into another open conversation or Personal Notes without breaking Blizzard chat rules."],
            L["Optionally check 'Hide original sender' to send cleanly as your own text, filter conversations below, and click any destination row to forward immediately."],
            "RIGHT", "LEFT", -6, 0
        )

        local previewLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        previewLbl:SetPoint("TOPLEFT", 16, -42)
        previewLbl:SetPoint("TOPRIGHT", -16, -42)
        previewLbl:SetJustifyH("LEFT")
        previewLbl:SetWordWrap(true)
        previewLbl:SetMaxLines(2)
        m.previewLbl = previewLbl

        local hideCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        hideCb:SetSize(20, 20)
        hideCb:SetPoint("TOPLEFT", previewLbl, "BOTTOMLEFT", -2, -8)
        local hideLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hideLbl:SetPoint("LEFT", hideCb, "RIGHT", 4, 0)
        hideLbl:SetText(L["Hide original sender"])
        m.hideCb = hideCb

        local searchIn = Theme:CreateEditBox(m, { height = 22, clearButton = true, placeholder = L["Filter destination conversation..."] })
        searchIn:SetPoint("TOPLEFT", hideCb, "BOTTOMLEFT", 2, -8)
        searchIn:SetPoint("TOPRIGHT", -16, -86)
        m.searchIn = searchIn

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", searchIn, "BOTTOMLEFT", 0, -6)
        listWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 42)
        m.listWrap = listWrap

        local scroll = Theme:CreateScrollList(listWrap, 30, function(rowParent, _, rh)
            local r = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rh)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.08)
            r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.name:SetPoint("LEFT", 8, 0)
            r.name:SetPoint("RIGHT", -74, 0)
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)
            r.tag = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            r.tag:SetPoint("RIGHT", -8, 0)
            r:SetScript("OnClick", function()
                local it = r._item
                if not (it and ns.Chat and ns.Chat.ForwardMessage) then return end
                local ok = ns.Chat:ForwardMessage(m._srcKey, m._msgIdx, it.key, nil, m.hideCb:GetChecked() == true, true)
                if ok ~= false then
                    if searchIn then searchIn:ClearFocus() end
                    m:Hide()
                end
            end)
            return r
        end, function(r, it, idx, pal)
            r._item = it
            Theme:ApplyBackdrop(r, (idx % 2 == 1) and "row" or "rowAlt", pal)
            local ttl = it.title or it.key
            if Compat.IsStreamerMode and Compat.IsStreamerMode() then
                if it.kind == "ROOM" then
                    ttl = L["Private Room"]
                elseif it.kind == "BN_WHISPER" and Compat.MaskStreamerBNetName then
                    ttl = Compat.MaskStreamerBNetName(ttl)
                end
            end
            r.name:SetText(tostring(ttl))
            r.tag:SetText(tostring(it.kind or ""))
            r.tag:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        scroll.container:SetAllPoints(listWrap)
        m.scroll = scroll

        local function ApplyFilter()
            local all = (ns.Chat and ns.Chat.GetThreadsList) and ns.Chat:GetThreadsList("all") or {}
            local q = (Compat.Trim and Compat.Trim(searchIn:GetText() or "") or ""):lower()
            local filtered = {}
            for _, th in ipairs(all) do
                if th.key ~= "mentions:radar" then
                    local ttl = tostring(th.title or th.key):lower()
                    if q == "" or ttl:find(q, 1, true) then
                        filtered[#filtered + 1] = th
                    end
                end
            end
            m.scroll:SetData(filtered, L["No destinations found."], true)
        end
        m.ApplyFilter = ApplyFilter
        searchIn:HookScript("OnTextChanged", ApplyFilter)
        searchIn:SetScript("OnEscapePressed", function() searchIn:ClearFocus(); m:Hide() end)

        local btnCancel = Theme:CreateButton(m, 84, 22, L["Cancel"], "default")
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() searchIn:ClearFocus(); m:Hide() end)
        m.btnCancel = btnCancel

        SocialPanels._forwardModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._forwardModal
    m._srcKey = srcThreadKey
    m._msgIdx = msgIdx
    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    Theme:ApplyBackdrop(m.listWrap, "surface", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnCancel, "default")
    if Theme.StyleEditBox then Theme:StyleEditBox(m.searchIn) end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end

    local plain = (ns.Chat.ExtractPlainTextForCompose and ns.Chat:ExtractPlainTextForCompose(entry, true)) or tostring(entry.text or "")
    local sender = tostring(entry.sender or srcThr.title or "?")
    if Compat.IsStreamerMode and Compat.IsStreamerMode() and (srcThr.kind == "BN_WHISPER" or srcThr.kind == "ROOM") then
        plain = L["[Hidden in Streamer Mode]"]
    end
    m.previewLbl:SetText("|cff8ab4f8" .. sender .. ":|r " .. plain)
    m.hideCb:SetChecked(false)
    m.searchIn:SetText("")
    m:ApplyFilter()
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    m.searchIn:SetFocus()
end

function SocialPanels:_openStarredMessagesModalImpl(threadKeyFilter)
    if not SocialPanels._starredModal then
        local m = CreateFrame("Frame", "SocialCentralStarredMsgsModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(460, 410)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_starred_msgs" })
        table.insert(UISpecialFrames, "SocialCentralStarredMsgsModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Starred Messages"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.searchIn then m.searchIn:ClearFocus() end
                m:Hide()
            end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Starred Messages"],
            L["Central bookmark list of messages you starred across all conversations on this character."],
            L["Search by sender or text, toggle Active Chat Only vs All Chats, click Open to jump straight to that conversation, or click Unstar to remove a bookmark."],
            "RIGHT", "LEFT", -6, 0
        )

        local btnScope = Theme:CreateButton(m, 112, 22, L["All Chats"], "default")
        Theme:AutoFitButton(btnScope, 96, 14, 176)
        btnScope:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, -42)
        btnScope:SetScript("OnClick", function()
            m._onlyActive = not (m._onlyActive == true)
            m:Refresh()
        end)
        m.btnScope = btnScope

        local searchIn = Theme:CreateEditBox(m, { height = 22, clearButton = true, placeholder = L["Search starred messages..."] })
        searchIn:SetPoint("TOPLEFT", 16, -42)
        searchIn:SetPoint("RIGHT", btnScope, "LEFT", -6, 0)
        m.searchIn = searchIn

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", 16, -72)
        listWrap:SetPoint("BOTTOMRIGHT", -16, 42)
        m.listWrap = listWrap

        local function FormatFilteredLogBody(it, streamerOn, maxLen)
            if not it then return "" end
            local isPrivateCh = (it.channel == "WHISPER" or it.channel == "BN_WHISPER" or it.channel == L["Whisper"] or it.channel == "Battle.net" or it.channel == L["Battle.net"])
            if streamerOn and isPrivateCh then
                return L["[Hidden in Streamer Mode]"]
            end
            if ns.Chat and ns.Chat.FormatCompactPreview then
                return ns.Chat:FormatCompactPreview(it.text or "", maxLen or 240, it)
            end
            local txt = tostring(it.text or "")
            local tags = (ns.Chat and ns.Chat._RICH_LINK_TAGS) or SocialPanels._RICH_LINK_TAGS
            if not tags then
                tags = { "item", "spell", "ach", "quest", "enchant" }
                SocialPanels._RICH_LINK_TAGS = tags
            end
            for _, tag in ipairs(tags) do
                txt = txt:gsub("{" .. tag .. ":%d+:([^}]+)}", "[%1]")
            end
            return txt:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("[\r\n]+", " ")
        end

        local scroll = Theme:CreateScrollList(listWrap, 42, function(rowParent, _, rh)
            local r = CreateFrame("Frame", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rh)
            r.top = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.top:SetPoint("TOPLEFT", 8, -4)
            r.top:SetPoint("TOPRIGHT", -116, -4)
            r.top:SetJustifyH("LEFT")
            r.top:SetWordWrap(false)

            r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.sub:SetPoint("BOTTOMLEFT", 8, 5)
            r.sub:SetPoint("BOTTOMRIGHT", -116, 5)
            r.sub:SetJustifyH("LEFT")
            r.sub:SetWordWrap(false)

            r.btnOpen = Theme:CreateButton(r, 56, 20, L["Open"], "primary")
            Theme:AutoFitButton(r.btnOpen, 48, 10, 70)
            r.btnOpen:SetPoint("RIGHT", -34, 0)
            r.btnOpen:SetScript("OnClick", function()
                local it = r._item
                if not (it and ns.Chat) then return end
                ns.Chat:SetActiveThread(it.threadKey, false)
                m:Hide()
                ns:Emit("CHAT_UPDATED")
            end)

            r.btnUnstar = Theme:CreateButton(r, 24, 20, "X", "danger")
            r.btnUnstar:SetPoint("RIGHT", -6, 0)
            r.btnUnstar:SetScript("OnClick", function()
                local it = r._item
                if it and ns.Chat and ns.Chat.RemoveStarredById then
                    ns.Chat:RemoveStarredById(it.id)
                    m:Refresh()
                end
            end)
            return r
        end, function(r, it, idx, pal)
            r._item = it
            Theme:ApplyBackdrop(r, (idx % 2 == 1) and "row" or "rowAlt", pal)
            Theme:StyleButton(r.btnOpen, "primary")
            Theme:StyleButton(r.btnUnstar, "danger")
            local tsTxt = (tonumber(it.ts) or 0) > 0 and date("%d/%m %H:%M", it.ts) or ""
            local streamerOn = (Compat.IsStreamerMode and Compat.IsStreamerMode()) == true
            local thrTitle = tostring(it.threadTitle or it.threadKey or "")
            local body = FormatFilteredLogBody(it, streamerOn, 200)
            if streamerOn and (tostring(it.threadKey):sub(1, 3) == "bn:" or tostring(it.threadKey):sub(1, 5) == "room:") then
                thrTitle = L["Hidden"]
                body = L["[Hidden in Streamer Mode]"]
            end
            local starMark = (Compat.FavoriteStarMarkup and Compat.FavoriteStarMarkup(12)) or ""
            r.top:SetText(starMark .. thrTitle .. " · |cff8ab4f8" .. tostring(it.sender or "?") .. "|r |cff768390" .. tsTxt .. "|r")
            r.sub:SetText(body)
            r.sub:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        scroll.container:SetAllPoints(listWrap)
        m.scroll = scroll

        function m:Refresh()
            local actKey = m._filterKey or (ns.Chat and ns.Chat.activeThreadKey)
            local all = (ns.Chat and ns.Chat.GetStarredMessages) and ns.Chat:GetStarredMessages() or {}
            local q = (Compat.Trim and Compat.Trim(m.searchIn:GetText() or "") or ""):lower()
            local out = {}
            for _, it in ipairs(all) do
                local passScope = (not m._onlyActive) or (actKey and it.threadKey == actKey)
                local hay = (tostring(it.threadTitle or "") .. " " .. tostring(it.sender or "") .. " " .. tostring(it.text or "")):lower()
                if passScope and (q == "" or hay:find(q, 1, true)) then
                    out[#out + 1] = it
                end
            end
            Theme:SetButtonText(m.btnScope, m._onlyActive and L["Active Chat Only"] or L["All Chats"])
            Theme:AutoFitButton(m.btnScope, 96, 14, 176)
            Theme:SetButtonActive(m.btnScope, m._onlyActive == true, "primary")
            m.scroll:SetData(out, L["No starred messages yet."], true)
        end

        searchIn:HookScript("OnTextChanged", function() m:Refresh() end)
        searchIn:SetScript("OnEscapePressed", function() searchIn:ClearFocus(); m:Hide() end)

        local btnClose = Theme:CreateButton(m, 84, 22, L["Close"], "default")
        btnClose:SetPoint("BOTTOMRIGHT", -16, 12)
        btnClose:SetScript("OnClick", function() searchIn:ClearFocus(); m:Hide() end)
        m.btnClose = btnClose

        ns:On("CHAT_STARRED_UPDATED", function()
            if m:IsShown() then m:Refresh() end
        end)

        SocialPanels._starredModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._starredModal
    m._filterKey = threadKeyFilter
    m._onlyActive = (threadKeyFilter ~= nil)
    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    Theme:ApplyBackdrop(m.listWrap, "surface", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnClose, "default")
    Theme:StyleButton(m.btnScope, "default")
    if Theme.StyleEditBox then Theme:StyleEditBox(m.searchIn) end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end
    m.searchIn:SetText("")
    m:Refresh()
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
end

function SocialPanels:_openCreateChecklistModalImpl(threadKey)
    local tk = threadKey or (ns.Chat and ns.Chat.activeThreadKey) or "notes:self"
    if not SocialPanels._checklistModal then
        local m = CreateFrame("Frame", "SocialCentralChecklistModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(380, 398)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_checklist" })
        table.insert(UISpecialFrames, "SocialCentralChecklistModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Create Interactive Checklist"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function() m:Hide() end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Interactive Checklists"],
            L["Creates an interactive checklist with clickable [ ] / [x] items inside Personal Notes or a Private Addon Room."],
            L["Enter a checklist title and up to 8 tasks below, then click Create. Everything stays saved in Personal Notes across reloads, and Private Room members can toggle items live."],
            "RIGHT", "LEFT", -6, 0
        )

        local titleIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 42, placeholder = L["Checklist title..."] })
        titleIn:SetPoint("TOPLEFT", 16, -46)
        titleIn:SetPoint("TOPRIGHT", -16, -46)
        m.titleIn = titleIn

        m.itemInputs = {}
        local prev = titleIn
        for i = 1, 8 do
            local eb = Theme:CreateEditBox(m, { height = 22, maxLetters = 48, placeholder = string.format(L["Task item %d..."], i) })
            eb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, (i == 1) and -12 or -6)
            eb:SetPoint("RIGHT", m, "RIGHT", -16, 0)
            eb:SetScript("OnEscapePressed", function() eb:ClearFocus(); m:Hide() end)
            m.itemInputs[i] = eb
            prev = eb
        end

        local errLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errLbl:SetPoint("BOTTOMLEFT", 16, 46)
        errLbl:SetPoint("TOPRIGHT", -16, -46)
        errLbl:SetJustifyH("LEFT")
        m.errLbl = errLbl

        local btnCreate = Theme:CreateButton(m, 108, 24, L["Create"], "primary")
        Theme:AutoFitButton(btnCreate, 90, 16, 140)
        btnCreate:SetPoint("BOTTOMRIGHT", -16, 12)
        m.btnCreate = btnCreate

        local btnCancel = Theme:CreateButton(m, 84, 24, L["Cancel"], "default")
        btnCancel:SetPoint("RIGHT", btnCreate, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        btnCreate:SetScript("OnClick", function()
            local rawItems = {}
            for i = 1, #m.itemInputs do
                local v = Compat.Trim and Compat.Trim(m.itemInputs[i]:GetText() or "") or (m.itemInputs[i]:GetText() or "")
                if v ~= "" then rawItems[#rawItems + 1] = v end
            end
            if #rawItems == 0 then
                m.errLbl:SetText("|cfff54747" .. L["Add at least 1 checklist item."] .. "|r")
                return
            end
            local tTxt = Compat.Trim and Compat.Trim(m.titleIn:GetText() or "") or L["Checklist"]
            local ok, err = ns.Chat:CreateChecklistMessage(m._threadKey, tTxt ~= "" and tTxt or L["Checklist"], rawItems, true)
            if not ok then
                m.errLbl:SetText("|cfff54747" .. tostring(err or L["Could not create checklist."]) .. "|r")
                return
            end
            m:Hide()
        end)

        SocialPanels._checklistModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._checklistModal
    m._threadKey = tk
    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnCreate, "primary")
    Theme:StyleButton(m.btnCancel, "default")
    if Theme.StyleEditBox then
        Theme:StyleEditBox(m.titleIn)
        for _, eb in ipairs(m.itemInputs) do Theme:StyleEditBox(eb) end
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    m.titleIn:SetText("")
    for _, eb in ipairs(m.itemInputs) do eb:SetText("") end
    m.errLbl:SetText("")
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    m.titleIn:SetFocus()
end

function SocialPanels:_openCreatePollModalImpl(threadKey)
    local tk = threadKey or (ns.Chat and ns.Chat.activeThreadKey)
    if not tk or tostring(tk):sub(1, 5) ~= "room:" then return end
    if not SocialPanels._pollModal then
        local m = CreateFrame("Frame", "SocialCentralPollModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(380, 326)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_room_poll" })
        table.insert(UISpecialFrames, "SocialCentralPollModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Create Room Poll"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function() m:Hide() end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Room Polls"],
            L["Creates an interactive live poll inside a Private Addon Room synced across all connected members."],
            L["Type a question and 2 to 4 choices, optionally allow multiple selections, then click Create Poll. Click any choice link in chat to cast or toggle your vote."],
            "RIGHT", "LEFT", -6, 0
        )

        local qIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 64, placeholder = L["Poll question..."] })
        qIn:SetPoint("TOPLEFT", 16, -46)
        qIn:SetPoint("TOPRIGHT", -16, -46)
        m.qIn = qIn

        m.optInputs = {}
        local prev = qIn
        for i = 1, 4 do
            local eb = Theme:CreateEditBox(m, { height = 22, maxLetters = 32, placeholder = string.format(L["Option %d..."], i) })
            eb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, (i == 1) and -12 or -6)
            eb:SetPoint("RIGHT", m, "RIGHT", -16, 0)
            eb:SetScript("OnEscapePressed", function() eb:ClearFocus(); m:Hide() end)
            m.optInputs[i] = eb
            prev = eb
        end

        local multiCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        multiCb:SetSize(20, 20)
        multiCb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", -2, -8)
        local multiLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        multiLbl:SetPoint("LEFT", multiCb, "RIGHT", 4, 0)
        multiLbl:SetText(L["Allow multiple choices"])
        m.multiCb = multiCb

        local errLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errLbl:SetPoint("BOTTOMLEFT", 16, 44)
        errLbl:SetJustifyH("LEFT")
        m.errLbl = errLbl

        local btnCreate = Theme:CreateButton(m, 112, 24, L["Create Poll"], "primary")
        Theme:AutoFitButton(btnCreate, 92, 16, 146)
        btnCreate:SetPoint("BOTTOMRIGHT", -16, 12)
        m.btnCreate = btnCreate

        local btnCancel = Theme:CreateButton(m, 84, 24, L["Cancel"], "default")
        btnCancel:SetPoint("RIGHT", btnCreate, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        btnCreate:SetScript("OnClick", function()
            local qTxt = Compat.Trim and Compat.Trim(m.qIn:GetText() or "") or (m.qIn:GetText() or "")
            local opts = {}
            for i = 1, #m.optInputs do
                local v = Compat.Trim and Compat.Trim(m.optInputs[i]:GetText() or "") or (m.optInputs[i]:GetText() or "")
                if v ~= "" then opts[#opts + 1] = v end
            end
            if qTxt == "" or #opts < 2 then
                m.errLbl:SetText("|cfff54747" .. L["Enter a question and at least 2 options."] .. "|r")
                return
            end
            local ok, err = ns.Chat:CreateRoomPoll(m._threadKey, qTxt, opts, m.multiCb:GetChecked() == true, true)
            if not ok then
                m.errLbl:SetText("|cfff54747" .. tostring(err or L["Could not create poll."]) .. "|r")
                return
            end
            m:Hide()
        end)

        SocialPanels._pollModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._pollModal
    m._threadKey = tk
    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnCreate, "primary")
    Theme:StyleButton(m.btnCancel, "default")
    if Theme.StyleEditBox then
        Theme:StyleEditBox(m.qIn)
        for _, eb in ipairs(m.optInputs) do Theme:StyleEditBox(eb) end
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    m.qIn:SetText("")
    for _, eb in ipairs(m.optInputs) do eb:SetText("") end
    m.multiCb:SetChecked(false)
    m.errLbl:SetText("")
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    m.qIn:SetFocus()
end

function SocialPanels:_openChatFolderModalImpl(folderObj, initialThreadKey)
    if not SocialPanels._folderModal then
        local m = CreateFrame("Frame", "SocialCentralChatFolderModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(360, 178)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_chat_folder" })
        table.insert(UISpecialFrames, "SocialCentralChatFolderModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -64, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Chat Folder"])
        m.title = title

        local topClose = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function() m:Hide() end,
        })
        topClose:SetPoint("TOPRIGHT", -8, -7)
        m.topClose = topClose

        m.helpBtn = AddHelp(
            m, topClose,
            L["Help: Custom Chat Folders"],
            L["Organizes your conversations into custom filter folders (such as Raid Core, Mythic+, Friends, or Guild Officers)."],
            L["Give the folder a short name (up to 6 folders). Assign or remove conversations anytime via the thread menu."],
            "RIGHT", "LEFT", -6, 0
        )

        local nameLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("TOPLEFT", 16, -46)
        nameLbl:SetText(L["Folder Name:"])
        m.nameLbl = nameLbl

        local nameIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 24, placeholder = L["e.g. Raid Core, Friends..."] })
        nameIn:SetPoint("TOPLEFT", nameLbl, "BOTTOMLEFT", 0, -6)
        nameIn:SetPoint("TOPRIGHT", -16, -64)
        m.nameIn = nameIn

        local errLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errLbl:SetPoint("TOPLEFT", nameIn, "BOTTOMLEFT", 0, -6)
        errLbl:SetJustifyH("LEFT")
        m.errLbl = errLbl

        local btnSave = Theme:CreateButton(m, 92, 24, L["Save"], "primary")
        btnSave:SetPoint("BOTTOMRIGHT", -16, 12)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Cancel"], "default")
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function() nameIn:ClearFocus(); m:Hide() end)
        m.btnCancel = btnCancel

        local btnDel = Theme:CreateButton(m, 82, 24, L["Delete"], "danger")
        btnDel:SetPoint("BOTTOMLEFT", 16, 12)
        btnDel:SetScript("OnClick", function()
            if m._folderId and ns.Chat and ns.Chat.DeleteChatFolder then
                ns.Chat:DeleteChatFolder(m._folderId)
            end
            nameIn:ClearFocus()
            m:Hide()
        end)
        m.btnDel = btnDel

        local function SubmitFolder()
            local raw = Compat.Trim and Compat.Trim(nameIn:GetText() or "") or (nameIn:GetText() or "")
            if raw == "" then
                errLbl:SetText("|cfff54747" .. L["Enter a folder name."] .. "|r")
                return
            end
            if m._folderId and ns.Chat and ns.Chat.RenameChatFolder then
                ns.Chat:RenameChatFolder(m._folderId, raw)
            elseif ns.Chat and ns.Chat.CreateChatFolder then
                local rec = ns.Chat:CreateChatFolder(raw)
                if not rec then
                    errLbl:SetText("|cfff54747" .. L["Maximum of 6 folders reached."] .. "|r")
                    return
                end
                if m._initThreadKey and ns.Chat.ToggleThreadInFolder then
                    ns.Chat:ToggleThreadInFolder(rec.id, m._initThreadKey)
                end
            end
            nameIn:ClearFocus()
            m:Hide()
        end
        btnSave:SetScript("OnClick", SubmitFolder)
        nameIn:SetScript("OnEnterPressed", SubmitFolder)
        nameIn:SetScript("OnEscapePressed", function() nameIn:ClearFocus(); m:Hide() end)

        SocialPanels._folderModal = m
        SocialPanels:TrackModal(m)
    end

    local m = SocialPanels._folderModal
    m._folderId = folderObj and folderObj.id or nil
    m._initThreadKey = initialThreadKey
    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(m, 855)
    Theme:ApplyBackdrop(m, "window", p)
    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
    m.title:SetTextColor(gc[1], gc[2], gc[3])
    m.title:SetText(m._folderId and L["Rename Chat Folder"] or L["New Chat Folder"])
    Theme:StyleButton(m.topClose, "default")
    Theme:StyleButton(m.btnSave, "primary")
    Theme:StyleButton(m.btnCancel, "default")
    Theme:StyleButton(m.btnDel, "danger")
    m.btnDel:SetShown(m._folderId ~= nil)
    if Theme.StyleEditBox then Theme:StyleEditBox(m.nameIn) end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    m.nameIn:SetText((folderObj and folderObj.name) or "")
    m.errLbl:SetText("")
    Theme:SyncSubtreeLayers(m, 8)
    m:Show()
    if m.Raise then m:Raise() end
    m.nameIn:SetFocus()
end

local function FormatBNetPickerPresence(bf, streamerOn)
    local parts = {}
    if bf.bnetState == "wow_forever" then
        if bf.area and bf.area ~= "" then
            parts[#parts + 1] = bf.area
        elseif bf.richPresence and bf.richPresence ~= "" then
            parts[#parts + 1] = bf.richPresence
        else
            parts[#parts + 1] = "WoW: Forever"
        end
    elseif bf.online then
        if bf.richPresence and bf.richPresence ~= "" then
            parts[#parts + 1] = bf.richPresence
        elseif bf.clientProgram and bf.clientProgram ~= "" and bf.clientProgram ~= "App" then
            parts[#parts + 1] = tostring(bf.clientProgram)
        else
            parts[#parts + 1] = "Battle.net"
        end
    else
        local rel = (bf.lastSeen and bf.lastSeen > 0 and Compat.FormatRelativeTime)
            and Compat.FormatRelativeTime(bf.lastSeen, L) or nil
        parts[#parts + 1] = rel and (L["Offline"] .. " (" .. rel .. ")") or L["Offline"]
    end

    local altCount = 0
    if type(bf.knownChars) == "table" then
        for _ in pairs(bf.knownChars) do
            altCount = altCount + 1
        end
    end
    if altCount > 1 then
        parts[#parts + 1] = string.format(L["%d known characters"], altCount)
    end
    if bf.bnetNote and bf.bnetNote ~= "" and not streamerOn then
        local cleanNote = (Compat.TruncateUtf8 and Compat.TruncateUtf8(bf.bnetNote, 32)) or bf.bnetNote
        parts[#parts + 1] = "\"" .. cleanNote .. "\""
    end
    return table.concat(parts, " · ")
end

local function BuildBNetPickerRows(allFriends, watchedMap, filterMode, hideWatched, query)
    local q = (Compat.LowerUtf8 and Compat.LowerUtf8(Compat.Trim(query or ""))) or (query or ""):lower()
    local wowList, otherList, offList = {}, {}, {}
    local cntWow, cntOnline, cntOffline, cntWatched = 0, 0, 0, 0

    for i = 1, #allFriends do
        local bf = allFriends[i]
        local isW = (bf.bnetAccountID and watchedMap[bf.bnetAccountID] ~= nil) == true
        if isW then cntWatched = cntWatched + 1 end
        if bf.bnetState == "wow_forever" then
            cntWow = cntWow + 1
            cntOnline = cntOnline + 1
        elseif bf.online then
            cntOnline = cntOnline + 1
        else
            cntOffline = cntOffline + 1
        end

        local passFilter = (filterMode == "all")
            or (filterMode == "wow" and bf.bnetState == "wow_forever")
            or (filterMode == "online" and bf.online == true)
            or (filterMode == "offline" and bf.online ~= true)

        if passFilter and (not (hideWatched and isW)) then
            local passQ = (q == "")
            if not passQ then
                local bn = (Compat.LowerUtf8 and Compat.LowerUtf8(bf.bnetName or "")) or (bf.bnetName or ""):lower()
                local dn = (Compat.LowerUtf8 and Compat.LowerUtf8(bf.activeDisplayName or bf.displayName or "")) or (bf.activeDisplayName or bf.displayName or ""):lower()
                local ar = (Compat.LowerUtf8 and Compat.LowerUtf8(bf.area or bf.richPresence or "")) or (bf.area or bf.richPresence or ""):lower()
                local nt = (Compat.LowerUtf8 and Compat.LowerUtf8(bf.bnetNote or "")) or (bf.bnetNote or ""):lower()
                if bn:find(q, 1, true) or dn:find(q, 1, true) or ar:find(q, 1, true) or nt:find(q, 1, true) then
                    passQ = true
                elseif type(bf.knownChars) == "table" then
                    for _, cname in pairs(bf.knownChars) do
                        local cn = (Compat.LowerUtf8 and Compat.LowerUtf8(tostring(cname))) or tostring(cname):lower()
                        if cn:find(q, 1, true) then
                            passQ = true
                            break
                        end
                    end
                end
            end
            if passQ then
                if bf.bnetState == "wow_forever" then
                    wowList[#wowList + 1] = bf
                elseif bf.online then
                    otherList[#otherList + 1] = bf
                else
                    offList[#offList + 1] = bf
                end
            end
        end
    end

    local rows = {}
    local showHeaders = (filterMode == "all" or filterMode == "online")
    local function AppendGroup(label, accentKind, list)
        if #list == 0 then return end
        if showHeaders then
            rows[#rows + 1] = {
                _isBNetSection = true,
                label = label,
                count = #list,
                accentKind = accentKind,
            }
        end
        for i = 1, #list do
            rows[#rows + 1] = list[i]
        end
    end
    AppendGroup(L["Playing WoW: Forever"], "wow", wowList)
    AppendGroup(L["Battle.net & Other Games"], "bnet", otherList)
    AppendGroup(L["Offline"], "offline", offList)

    return rows, {
        wow = cntWow,
        online = cntOnline,
        offline = cntOffline,
        total = #allFriends,
        watched = cntWatched,
    }
end

function SocialPanels:_openBNetWatchlistPickerModalImpl()
    if not (ns.Social and ns.Social.GetBNetFriendsList and ns.Watchlist) then
        return
    end
    if not SocialPanels._bnetPickerModal then
        local m = CreateFrame("Frame", "SocialCentralBNetPickerModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(576, 486)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 860)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_bnet_picker" })
        table.insert(UISpecialFrames, "SocialCentralBNetPickerModal")

        local titleIco = m:CreateTexture(nil, "ARTWORK")
        titleIco:SetSize(20, 20)
        titleIco:SetPoint("TOPLEFT", 16, -13)
        titleIco:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-BattleNet")
        titleIco:SetTexCoord(0.10, 0.90, 0.10, 0.90)
        m.titleIco = titleIco

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("LEFT", titleIco, "RIGHT", 7, 1)
        title:SetPoint("RIGHT", m, "TOPRIGHT", -66, -22)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Add Battle.net Friends to Watchlist"])
        m.title = title

        local subTitle = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        subTitle:SetPoint("TOPLEFT", 16, -36)
        subTitle:SetPoint("TOPRIGHT", -16, -36)
        subTitle:SetJustifyH("LEFT")
        subTitle:SetWordWrap(false)
        m.subTitle = subTitle

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.searchBox then m.searchBox:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Battle.net Watchlist Picker"],
            L["Search and filter all your Battle.net friends without overflowing the screen, then click '+ Follow' to track every character and alt on their account under one Watchlist entry."],
            L["Use the search bar or filter pills (WoW, Online, Offline, All). Click '+ Follow' to add or 'Following' to remove — the window stays open so you can organize multiple friends quickly."],
            "RIGHT",
            "LEFT",
            -6,
            0
        )

        local searchBox = Theme:CreateEditBox(m, {
            height = 24,
            maxLetters = 64,
            clearButton = true,
            searchIcon = true,
            placeholder = L["Search Battle.net friend, character, alt or zone..."],
        })
        searchBox:SetPoint("TOPLEFT", 16, -54)
        searchBox:SetPoint("TOPRIGHT", -16, -54)
        searchBox:SetScript("OnEscapePressed", function(selfBox)
            if (selfBox:GetText() or "") ~= "" then
                selfBox:SetText("")
            else
                selfBox:ClearFocus()
                m:Hide()
            end
        end)
        m.searchBox = searchBox

        local pillBar = CreateFrame("Frame", nil, m)
        pillBar:SetPoint("TOPLEFT", 16, -84)
        pillBar:SetPoint("TOPRIGHT", -16, -84)
        pillBar:SetHeight(24)
        m.pillBar = pillBar

        local filterDefs = {
            { id = "wow", label = "WoW" },
            { id = "online", label = L["Online"] },
            { id = "offline", label = L["Offline"] },
            { id = "all", label = L["All"] },
        }
        m.filterBtns = {}
        for i, fd in ipairs(filterDefs) do
            local btn = Theme:CreateButton(pillBar, 74, 22, fd.label, "default")
            btn._filterId = fd.id
            btn._baseLabel = fd.label
            btn:SetScript("OnClick", function(selfBtn)
                m._filterMode = selfBtn._filterId
                m:RefreshData(true)
            end)
            m.filterBtns[i] = btn
        end

        local hideWatchedBtn = Theme:CreateButton(pillBar, 114, 22, L["Hide watched"], "default")
        Theme:AutoFitButton(hideWatchedBtn, 114, 20, 210)
        hideWatchedBtn:SetPoint("RIGHT", pillBar, "RIGHT", 0, 0)
        hideWatchedBtn:SetScript("OnClick", function()
            m._hideWatched = not (m._hideWatched == true)
            m:RefreshData(true)
        end)
        m.hideWatchedBtn = hideWatchedBtn

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", 16, -114)
        listWrap:SetPoint("BOTTOMRIGHT", -16, 46)
        m.listWrap = listWrap

        m.scroll = Theme:CreateScrollList(listWrap, 46, function(rowParent, _, rowHeight)
            local r = CreateFrame("Frame", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rowHeight)
            r:EnableMouse(true)
            if r.SetClipsChildren then r:SetClipsChildren(true) end

            local accent = r:CreateTexture(nil, "ARTWORK")
            accent:SetSize(3, rowHeight - 6)
            accent:SetPoint("LEFT", 3, 0)
            r.accent = accent

            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.05)

            local avatar = r:CreateTexture(nil, "ARTWORK")
            avatar:SetSize(24, 24)
            avatar:SetPoint("LEFT", 12, 0)
            r.avatar = avatar

            local dot = r:CreateTexture(nil, "OVERLAY")
            dot:SetSize(9, 9)
            dot:SetPoint("BOTTOMRIGHT", avatar, "BOTTOMRIGHT", 2, -2)
            dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
            r.dot = dot

            local actionBtn = Theme:CreateButton(r, 94, 24, "+ " .. L["Follow"], "primary")
            actionBtn:SetPoint("RIGHT", -8, 0)
            actionBtn:SetScript("OnClick", function(selfBtn)
                local item = r._item
                if not (item and item.bnetAccountID and ns.Watchlist) then return end
                if r._isWatched then
                    if ns.Watchlist.RemoveBNetAccount then
                        ns.Watchlist:RemoveBNetAccount(item.bnetAccountID)
                    end
                else
                    if ns.Watchlist.AddBNetAccount then
                        ns.Watchlist:AddBNetAccount(item)
                    end
                end
                m:RefreshData(false)
            end)
            actionBtn:HookScript("OnEnter", function(selfBtn)
                if not GameTooltip or not r._item then return end
                GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                if r._isWatched then
                    GameTooltip:AddLine(L["Following in Watchlist"], 0.25, 0.85, 0.45)
                    GameTooltip:AddLine(L["Click to stop tracking this Battle.net account."], 0.85, 0.88, 0.92, true)
                else
                    GameTooltip:AddLine(L["Add Battle.net Account to Watchlist"], 1.0, 0.85, 0.25)
                    GameTooltip:AddLine(L["Follows every character and alt on this Battle.net account automatically."], 0.85, 0.88, 0.92, true)
                end
                GameTooltip:Show()
            end)
            actionBtn:HookScript("OnLeave", function()
                if GameTooltip then GameTooltip:Hide() end
            end)
            r.actionBtn = actionBtn

            local titleFs = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            titleFs:SetPoint("TOPLEFT", avatar, "TOPRIGHT", 10, 1)
            titleFs:SetPoint("RIGHT", actionBtn, "LEFT", -8, 0)
            titleFs:SetJustifyH("LEFT")
            titleFs:SetWordWrap(false)
            r.titleFs = titleFs

            local subFs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            subFs:SetPoint("BOTTOMLEFT", avatar, "BOTTOMRIGHT", 10, -1)
            subFs:SetPoint("RIGHT", actionBtn, "LEFT", -8, 0)
            subFs:SetJustifyH("LEFT")
            subFs:SetWordWrap(false)
            r.subFs = subFs

            local secTitle = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            secTitle:SetPoint("LEFT", 14, 0)
            secTitle:SetPoint("RIGHT", -14, 0)
            secTitle:SetJustifyH("LEFT")
            secTitle:SetWordWrap(false)
            secTitle:Hide()
            r.secTitle = secTitle

            r:SetScript("OnEnter", function(selfRow)
                local item = selfRow._item
                if not (item and not item._isBNetSection and GameTooltip) then return end
                local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
                local bnDisp = item.bnetName or item.displayName or "Battle.net"
                if streamerOn and Compat.MaskStreamerBNetName then
                    bnDisp = Compat.MaskStreamerBNetName(bnDisp)
                end
                GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(bnDisp, 0.44, 0.71, 0.98)
                if item.bnetState == "wow_forever" and item.activeDisplayName then
                    local hex = Compat.ClassHex(item.classFile)
                    local lvStr = (item.level and item.level > 0) and (" " .. L["Lv"] .. " " .. tostring(item.level)) or ""
                    GameTooltip:AddLine(hex .. item.activeDisplayName .. "|r" .. lvStr, 1, 1, 1)
                    if item.area and item.area ~= "" then
                        GameTooltip:AddLine(item.area, 0.85, 0.88, 0.94)
                    end
                elseif item.online then
                    GameTooltip:AddLine(item.richPresence or "Battle.net", 0.72, 0.84, 0.98, true)
                else
                    GameTooltip:AddLine(L["Offline"], 0.62, 0.66, 0.72)
                end
                if type(item.knownChars) == "table" then
                    local cNames = {}
                    for _, cn in pairs(item.knownChars) do
                        cNames[#cNames + 1] = tostring(cn)
                    end
                    table.sort(cNames)
                    if #cNames > 0 then
                        GameTooltip:AddLine(L["Known Characters"] .. ": " .. table.concat(cNames, ", "), 0.72, 0.82, 0.94, true)
                    end
                end
                if item.bnetNote and item.bnetNote ~= "" and not streamerOn then
                    GameTooltip:AddLine(L["Battle.net Note"] .. ": " .. item.bnetNote, 1.0, 0.88, 0.45, true)
                end
                if selfRow._isWatched then
                    GameTooltip:AddLine(L["Already followed in Watchlist (all alts)."], 0.25, 0.88, 0.48)
                end
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function()
                if GameTooltip then GameTooltip:Hide() end
            end)
            return r
        end, function(r, item, idx, pal)
            r._item = item
            if item._isBNetSection then
                Theme:ApplyBackdrop(r, "surface", pal)
                r.avatar:Hide()
                r.dot:Hide()
                r.actionBtn:Hide()
                r.titleFs:Hide()
                r.subFs:Hide()
                r.secTitle:Show()
                if item.accentKind == "wow" then
                    r.accent:SetColorTexture(0.24, 0.82, 0.45, 0.95)
                    r.secTitle:SetText("|cff4ade80" .. item.label .. "|r |cff9da7b5(" .. tostring(item.count or 0) .. ")|r")
                elseif item.accentKind == "bnet" then
                    r.accent:SetColorTexture(0.32, 0.72, 0.98, 0.95)
                    r.secTitle:SetText("|cff70b5f9" .. item.label .. "|r |cff9da7b5(" .. tostring(item.count or 0) .. ")|r")
                else
                    r.accent:SetColorTexture(0.45, 0.50, 0.58, 0.75)
                    r.secTitle:SetText("|cff9da7b5" .. item.label .. " (" .. tostring(item.count or 0) .. ")|r")
                end
                r.accent:Show()
                return
            end

            r.secTitle:Hide()
            r.avatar:Show()
            r.dot:Show()
            r.actionBtn:Show()
            r.titleFs:Show()
            r.subFs:Show()
            r.accent:Show()

            local isWatched = (item.bnetAccountID and m._watchedMap and m._watchedMap[item.bnetAccountID] ~= nil) == true
            r._isWatched = isWatched
            Theme:ApplyBackdrop(r, isWatched and "surface" or ((idx % 2 == 1) and "row" or "rowAlt"), pal)

            if item.bnetState == "wow_forever" then
                r.accent:SetColorTexture(0.24, 0.82, 0.45, 0.95)
            elseif item.dnd then
                r.accent:SetColorTexture(0.95, 0.32, 0.32, 0.90)
            elseif item.afk then
                r.accent:SetColorTexture(0.98, 0.74, 0.24, 0.90)
            elseif item.online then
                r.accent:SetColorTexture(0.32, 0.72, 0.98, 0.90)
            else
                r.accent:SetColorTexture(0.38, 0.42, 0.48, 0.55)
            end

            local classCoords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
            if classCoords and item.bnetState == "wow_forever" then
                r.avatar:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                r.avatar:SetTexCoord(classCoords[1] + 0.02, classCoords[2] - 0.02, classCoords[3] + 0.02, classCoords[4] - 0.02)
                r.avatar:SetDesaturated(false)
                r.avatar:SetAlpha(1.0)
            else
                r.avatar:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-BattleNet")
                r.avatar:SetTexCoord(0.10, 0.90, 0.10, 0.90)
                r.avatar:SetDesaturated(not item.online)
                r.avatar:SetAlpha(item.online and 1.0 or 0.55)
            end

            if item.bnetState == "wow_forever" then
                r.dot:SetTexture(item.dnd and "Interface\\COMMON\\Indicator-Red" or (item.afk and "Interface\\COMMON\\Indicator-Yellow" or "Interface\\COMMON\\Indicator-Green"))
            elseif item.online then
                r.dot:SetTexture(item.dnd and "Interface\\COMMON\\Indicator-Red" or (item.afk and "Interface\\COMMON\\Indicator-Yellow" or "Interface\\COMMON\\Indicator-Green"))
                if not item.dnd and not item.afk then
                    r.dot:SetVertexColor(0.35, 0.78, 1.0)
                else
                    r.dot:SetVertexColor(1, 1, 1)
                end
            else
                r.dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
                r.dot:SetVertexColor(0.7, 0.7, 0.7)
            end
            if item.bnetState == "wow_forever" then
                r.dot:SetVertexColor(1, 1, 1)
            end

            local streamerOn = Compat.IsStreamerMode and Compat.IsStreamerMode()
            local bnDisp = item.bnetName or item.displayName or "Battle.net"
            if streamerOn and Compat.MaskStreamerBNetName then
                bnDisp = Compat.MaskStreamerBNetName(bnDisp)
            end
            local isScFav = item.lookupKey and Store and Store.IsSocialFavorite and Store:IsSocialFavorite(item.lookupKey) == true
            local starStr = (isScFav and Compat.FavoriteStarMarkup) and Compat.FavoriteStarMarkup(12) or ""
            local line1 = starStr .. "|cff70b5f9" .. bnDisp .. "|r"
            if item.bnetState == "wow_forever" and item.activeDisplayName then
                local hex = Compat.ClassHex(item.classFile)
                local lvStr = (item.level and item.level > 0) and (" |cff9da7b5" .. L["Lv"] .. " " .. tostring(item.level) .. "|r") or ""
                line1 = line1 .. "  ·  " .. hex .. item.activeDisplayName .. "|r" .. lvStr
            end
            r.titleFs:SetText(line1)

            r.subFs:SetText(FormatBNetPickerPresence(item, streamerOn))
            r.subFs:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])

            if isWatched then
                Theme:SetButtonText(r.actionBtn, "|cff3fb950" .. L["Following"] .. "|r")
                Theme:StyleButton(r.actionBtn, "default")
            else
                Theme:SetButtonText(r.actionBtn, "+ " .. L["Follow"])
                Theme:StyleButton(r.actionBtn, "primary")
            end
            Theme:AutoFitButton(r.actionBtn, 86, 16, 114)
        end)
        m.scroll.container:SetAllPoints()

        local btnDone = Theme:CreateButton(m, 96, 24, L["Done"], "primary")
        Theme:AutoFitButton(btnDone, 84, 18, 128)
        btnDone:SetPoint("BOTTOMRIGHT", -16, 14)
        btnDone:SetScript("OnClick", function()
            if m.searchBox then m.searchBox:ClearFocus() end
            m:Hide()
        end)
        m.btnDone = btnDone

        local footerHint = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        footerHint:SetPoint("BOTTOMLEFT", 16, 18)
        footerHint:SetPoint("RIGHT", btnDone, "LEFT", -10, 0)
        footerHint:SetJustifyH("LEFT")
        footerHint:SetWordWrap(false)
        footerHint:SetText(L["Follows all characters & alts · BattleTags are never saved"])
        m.footerHint = footerHint

        function m:RefreshData(resetScroll)
            local allFriends = (ns.Social and ns.Social.GetBNetFriendsList and ns.Social:GetBNetFriendsList()) or {}
            local wMap = (ns.Watchlist and ns.Watchlist.BuildWatchedBNetMap and ns.Watchlist:BuildWatchedBNetMap(allFriends)) or {}
            m._watchedMap = wMap

            local q = m.searchBox and (m.searchBox:GetText() or "") or ""
            local rows, counts = BuildBNetPickerRows(allFriends, wMap, m._filterMode or "all", m._hideWatched == true, q)

            if m._autoPickDefault then
                m._autoPickDefault = false
                if counts.wow > 0 then
                    m._filterMode = "wow"
                elseif counts.online > 0 then
                    m._filterMode = "online"
                else
                    m._filterMode = "all"
                end
                rows, counts = BuildBNetPickerRows(allFriends, wMap, m._filterMode, m._hideWatched == true, q)
            end

            local p = Theme:GetPalette()
            if m.subTitle then
                m.subTitle:SetText(string.format(
                    L["%d in WoW · %d Online · %d Total · %d Watched"],
                    counts.wow, counts.online, counts.total, counts.watched
                ))
                m.subTitle:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            end

            local countById = { wow = counts.wow, online = counts.online, offline = counts.offline, all = counts.total }
            local prevBtn = nil
            for _, btn in ipairs(m.filterBtns) do
                local c = countById[btn._filterId] or 0
                Theme:SetButtonText(btn, string.format("%s (%d)", btn._baseLabel, c))
                Theme:AutoFitButton(btn, 58, 12, 134)
                Theme:SetButtonActive(btn, m._filterMode == btn._filterId, "primary")
                btn:ClearAllPoints()
                if prevBtn then
                    btn:SetPoint("LEFT", prevBtn, "RIGHT", 5, 0)
                else
                    btn:SetPoint("LEFT", m.pillBar, "LEFT", 0, 0)
                end
                prevBtn = btn
            end
            Theme:SetButtonText(m.hideWatchedBtn, L["Hide watched"])
            Theme:AutoFitButton(m.hideWatchedBtn, 86, 14, 166)
            Theme:SetButtonActive(m.hideWatchedBtn, m._hideWatched == true, "primary")

            local emptyMsg = (#allFriends == 0) and L["No Battle.net friends found."] or L["No Battle.net friends match this filter."]
            m.scroll:SetData(rows, emptyMsg, resetScroll == true)
        end

        searchBox:HookScript("OnTextChanged", function()
            m._searchToken = (m._searchToken or 0) + 1
            local tok = m._searchToken
            if C_Timer and C_Timer.After then
                C_Timer.After(0.08, function()
                    if m:IsShown() and m._searchToken == tok then
                        m:RefreshData(true)
                    end
                end)
            else
                m:RefreshData(true)
            end
        end)

        if ns.On then
            ns:On("WATCHLIST_UPDATED", function()
                if m:IsShown() then m:RefreshData(false) end
            end)
            ns:On("SOCIAL_UPDATED", function()
                if m:IsShown() then m:RefreshData(false) end
            end)
        end

        SocialPanels._bnetPickerModal = m
        SocialPanels:TrackModal(m)
    end

    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(SocialPanels._bnetPickerModal, 860)
    Theme:ApplyBackdrop(SocialPanels._bnetPickerModal, "window", p)
    Theme:ApplyBackdrop(SocialPanels._bnetPickerModal.listWrap, "surface", p)
    if SocialPanels._bnetPickerModal.title and p then
        local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        SocialPanels._bnetPickerModal.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    if SocialPanels._bnetPickerModal.footerHint and p then
        SocialPanels._bnetPickerModal.footerHint:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    Theme:StyleButton(SocialPanels._bnetPickerModal.topCloseBtn, "default")
    Theme:StyleButton(SocialPanels._bnetPickerModal.btnDone, "primary")
    if SocialPanels._bnetPickerModal.helpBtn and SocialPanels._bnetPickerModal.helpBtn.RefreshTheme then
        SocialPanels._bnetPickerModal.helpBtn:RefreshTheme()
    end
    if SocialPanels._bnetPickerModal.scroll and SocialPanels._bnetPickerModal.scroll.RefreshTheme then
        SocialPanels._bnetPickerModal.scroll:RefreshTheme()
    end
    SocialPanels._bnetPickerModal._autoPickDefault = true
    SocialPanels._bnetPickerModal._hideWatched = false
    SocialPanels._bnetPickerModal.searchBox:SetText("")
    SocialPanels._bnetPickerModal:RefreshData(true)
    Theme:SyncSubtreeLayers(SocialPanels._bnetPickerModal, 8)
    SocialPanels._bnetPickerModal:Show()
    if SocialPanels._bnetPickerModal.Raise then SocialPanels._bnetPickerModal:Raise() end
end

--------------------------------------------------------------------------------
-- Batch Social Folder Organizer Modal (Assign / Rename / Delete Folders)
--------------------------------------------------------------------------------
local folderBatchModal = nil

local function CollectFolderEligibleContacts()
    local byKey = {}
    if Store and type(Store.socialDirectory) == "table" then
        for _, row in pairs(Store.socialDirectory) do
            if type(row) == "table" and row.hasCharacterName ~= false and type(row.lookupKey) == "string" and row.lookupKey ~= "" then
                local lk = row.lookupKey
                if not (lk:find("#", 1, true) or lk:find("|K", 1, true) or lk:find("@", 1, true)) then
                    local meta = Store.GetSocialMeta and Store:GetSocialMeta(lk) or nil
                    byKey[lk] = {
                        lookupKey = lk,
                        displayName = row.displayName or lk,
                        classFile = row.classFile,
                        guild = row.guild,
                        online = row.online == true,
                        folder = meta and meta.folder or nil,
                    }
                end
            end
        end
    end
    if Store and Store.GetSocialMetaTable then
        for lk, meta in pairs(Store:GetSocialMetaTable()) do
            if type(lk) == "string" and lk ~= "" and not byKey[lk] and type(meta) == "table"
                and not (lk:find("#", 1, true) or lk:find("|K", 1, true) or lk:find("@", 1, true))
            then
                local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(lk) or nil
                byKey[lk] = {
                    lookupKey = lk,
                    displayName = (parsed and parsed.displayName) or lk,
                    classFile = nil,
                    guild = nil,
                    online = false,
                    folder = meta.folder,
                }
            end
        end
    end
    local out = {}
    for _, item in pairs(byKey) do
        out[#out + 1] = item
    end
    table.sort(out, function(a, b)
        local ao, bo = (a.online == true), (b.online == true)
        if ao ~= bo then return ao end
        local lowerFn = (Compat and Compat.LowerUtf8) or string.lower
        local na, nb = lowerFn(a.displayName or ""), lowerFn(b.displayName or "")
        if na ~= nb then return na < nb end
        return tostring(a.lookupKey or "") < tostring(b.lookupKey or "")
    end)
    return out
end

function SocialPanels:_openFolderBatchModalImpl(initialFolder)
    if not Store then return end
    if not folderBatchModal then
        local m = CreateFrame("Frame", "SocialCentralFolderBatchModal", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(512, 488)
        m:SetPoint("CENTER")
        Theme:PrepareTopOverlayModal(m, 860)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        m:EnableMouse(true)
        Theme:MakeMovable(m, { key = "modal_folder_batch" })
        table.insert(UISpecialFrames, "SocialCentralFolderBatchModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -66, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Organize Social Folders"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 20,
            onClick = function()
                if m.folderInput then m.folderInput:ClearFocus() end
                if m.searchInput then m.searchInput:ClearFocus() end
                if m.renameInput then m.renameInput:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -7)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Organize Social Folders"],
            L["Create, rename, or delete custom Social folders and assign multiple WoW friends to a folder in one batch."],
            L["Pick or type a folder name above, check the friends you want in the list below, and click 'Apply Folder'. Character names only (BattleTags are never saved)."],
            "RIGHT",
            "LEFT",
            -6,
            0
        )

        local fLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fLbl:SetPoint("TOPLEFT", 16, -42)
        fLbl:SetPoint("TOPRIGHT", -16, -42)
        fLbl:SetJustifyH("LEFT")
        fLbl:SetWordWrap(false)
        fLbl:SetText(L["Target Folder (pick existing or type a new name):"])
        m.fLbl = fLbl

        local deleteBtn = Theme:CreateButton(m, 64, 24, L["Delete"], "danger")
        Theme:AutoFitButton(deleteBtn, 58, 16, 120)
        deleteBtn:SetPoint("TOPRIGHT", -16, -58)
        m.deleteBtn = deleteBtn

        local renameBtn = Theme:CreateButton(m, 72, 24, L["Rename"], "default")
        Theme:AutoFitButton(renameBtn, 62, 16, 130)
        renameBtn:SetPoint("RIGHT", deleteBtn, "LEFT", -4, 0)
        m.renameBtn = renameBtn

        local pickBtn = Theme:CreateButton(m, 78, 24, L["Folders"] .. " v", "default")
        Theme:AutoFitButton(pickBtn, 68, 16, 135)
        pickBtn:SetPoint("RIGHT", renameBtn, "LEFT", -4, 0)
        m.pickBtn = pickBtn

        local folderInput = Theme:CreateEditBox(m, { height = 24, maxLetters = 24, clearButton = true })
        folderInput:SetPoint("TOPLEFT", 16, -58)
        folderInput:SetPoint("RIGHT", pickBtn, "LEFT", -6, 0)
        m.folderInput = folderInput

        -- Inline rename strip (hidden until user clicks Rename on an existing folder)
        local renameRow = CreateFrame("Frame", nil, m)
        renameRow:SetPoint("TOPLEFT", 16, -86)
        renameRow:SetPoint("TOPRIGHT", -16, -86)
        renameRow:SetHeight(24)
        renameRow:Hide()
        m.renameRow = renameRow

        local renameCancelBtn = Theme:CreateButton(renameRow, 64, 22, L["Cancel"], "default")
        Theme:AutoFitButton(renameCancelBtn, 56, 16, 120)
        renameCancelBtn:SetPoint("RIGHT", 0, 0)
        m.renameCancelBtn = renameCancelBtn

        local renameOkBtn = Theme:CreateButton(renameRow, 68, 22, L["Save"], "primary")
        Theme:AutoFitButton(renameOkBtn, 56, 16, 120)
        renameOkBtn:SetPoint("RIGHT", renameCancelBtn, "LEFT", -4, 0)
        m.renameOkBtn = renameOkBtn

        local renameInput = Theme:CreateEditBox(renameRow, {
            height = 22,
            maxLetters = 24,
            placeholder = L["New folder name..."],
        })
        renameInput:SetPoint("LEFT", 0, 0)
        renameInput:SetPoint("RIGHT", renameOkBtn, "LEFT", -6, 0)
        m.renameInput = renameInput

        local searchRow = CreateFrame("Frame", nil, m)
        searchRow:SetHeight(24)
        m.searchRow = searchRow

        local scopeDefs = {
            { id = "all", label = L["All"] },
            { id = "unassigned", label = L["Unassigned"] },
            { id = "in_folder", label = L["In Folder"] },
        }
        m.scopeBtns = {}
        local rightAnchor = nil
        for i = #scopeDefs, 1, -1 do
            local sd = scopeDefs[i]
            local sb = Theme:CreateButton(searchRow, 68, 22, sd.label, "default")
            Theme:AutoFitButton(sb, 52, 12, 98)
            sb._scopeId = sd.id
            if rightAnchor then
                sb:SetPoint("RIGHT", rightAnchor, "LEFT", -4, 0)
            else
                sb:SetPoint("RIGHT", searchRow, "RIGHT", 0, 0)
            end
            sb:SetScript("OnClick", function(selfBtn)
                m._scope = selfBtn._scopeId
                m:RefreshList(true)
            end)
            m.scopeBtns[i] = sb
            rightAnchor = sb
        end

        local searchInput = Theme:CreateEditBox(searchRow, {
            height = 24,
            maxLetters = 48,
            clearButton = true,
            searchIcon = true,
            placeholder = L["Search friend by name, guild or folder..."],
        })
        searchInput:SetPoint("LEFT", searchRow, "LEFT", 0, 0)
        searchInput:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
        m.searchInput = searchInput

        local selBar = CreateFrame("Frame", nil, m)
        selBar:SetHeight(22)
        m.selBar = selBar

        local btnSelAll = Theme:CreateButton(selBar, 104, 20, L["Select Visible"], "default")
        Theme:AutoFitButton(btnSelAll, 88, 12, 172)
        btnSelAll:SetPoint("LEFT", 0, 0)
        m.btnSelAll = btnSelAll

        local btnSelNone = Theme:CreateButton(selBar, 72, 20, L["Clear"], "default")
        Theme:AutoFitButton(btnSelNone, 56, 12, 96)
        btnSelNone:SetPoint("LEFT", btnSelAll, "RIGHT", 6, 0)
        m.btnSelNone = btnSelNone

        local selCountFs = selBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        selCountFs:SetPoint("RIGHT", 0, 0)
        selCountFs:SetJustifyH("RIGHT")
        m.selCountFs = selCountFs

        local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
        m.listWrap = listWrap

        m.scroll = Theme:CreateScrollList(listWrap, 32, function(rowParent, _, rowHeight)
            local r = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
            r:SetHeight(rowHeight)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.94, 0.78, 0.06)

            local chk = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            chk:SetPoint("LEFT", 8, 0)
            chk:SetWidth(20)
            chk:SetJustifyH("CENTER")
            r.chk = chk

            local ico = r:CreateTexture(nil, "ARTWORK")
            ico:SetSize(16, 16)
            ico:SetPoint("LEFT", chk, "RIGHT", 4, 0)
            r.ico = ico

            local metaFs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            metaFs:SetPoint("RIGHT", -8, 0)
            metaFs:SetJustifyH("RIGHT")
            metaFs:SetWordWrap(false)
            r.metaFs = metaFs

            local nameFs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameFs:SetPoint("LEFT", ico, "RIGHT", 6, 0)
            nameFs:SetPoint("RIGHT", metaFs, "LEFT", -8, 0)
            nameFs:SetJustifyH("LEFT")
            nameFs:SetWordWrap(false)
            r.nameFs = nameFs

            r:SetScript("OnClick", function(selfRow)
                local item = selfRow._item
                if not (item and item.lookupKey) then return end
                m._selected[item.lookupKey] = not (m._selected[item.lookupKey] == true)
                m:UpdateSelectionFooter()
                m.scroll:Refresh()
            end)
            return r
        end, function(r, item, idx, pal)
            r._item = item
            local isSel = m._selected and m._selected[item.lookupKey] == true
            Theme:ApplyBackdrop(r, isSel and "surface" or ((idx % 2 == 1) and "row" or "rowAlt"), pal)
            r.chk:SetText(isSel and "|cff3fb950[x]|r" or "|cff7d8590[ ]|r")

            local classCoords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
            if classCoords then
                r.ico:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                r.ico:SetTexCoord(classCoords[1] + 0.02, classCoords[2] - 0.02, classCoords[3] + 0.02, classCoords[4] - 0.02)
                r.ico:SetDesaturated(not item.online)
                r.ico:SetAlpha(item.online and 1.0 or 0.55)
            else
                r.ico:SetTexture("Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon")
                r.ico:SetTexCoord(0.10, 0.90, 0.10, 0.90)
                r.ico:SetDesaturated(not item.online)
                r.ico:SetAlpha(item.online and 0.95 or 0.45)
            end

            local hex = item.online and Compat.ClassHex(item.classFile) or "|cff9da7b5"
            r.nameFs:SetText(hex .. (item.displayName or item.lookupKey) .. "|r")

            local rightParts = {}
            if item.folder and item.folder ~= "" then
                rightParts[#rightParts + 1] = "|cffffd24d[" .. item.folder .. "]|r"
            end
            if item.guild and item.guild ~= "" then
                rightParts[#rightParts + 1] = "<" .. item.guild .. ">"
            end
            r.metaFs:SetText(table.concat(rightParts, "  "))
            r.metaFs:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
        end)
        m.scroll.container:SetAllPoints()

        local btnRemoveFolder = Theme:CreateButton(m, 134, 24, L["Remove from Folder"], "default")
        Theme:AutoFitButton(btnRemoveFolder, 118, 16, 174)
        btnRemoveFolder:SetPoint("BOTTOMLEFT", 16, 14)
        m.btnRemoveFolder = btnRemoveFolder

        local btnApply = Theme:CreateButton(m, 112, 24, L["Apply Folder"], "primary")
        Theme:AutoFitButton(btnApply, 96, 18, 148)
        btnApply:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnApply = btnApply

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 68, 16, 110)
        btnCancel:SetPoint("RIGHT", btnApply, "LEFT", -8, 0)
        m.btnCancel = btnCancel

        function m:LayoutBody()
            local showRen = m.renameRow:IsShown() == true
            local yTop = showRen and -116 or -90
            m.searchRow:ClearAllPoints()
            m.searchRow:SetPoint("TOPLEFT", m, "TOPLEFT", 16, yTop)
            m.searchRow:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, yTop)

            m.selBar:ClearAllPoints()
            m.selBar:SetPoint("TOPLEFT", m.searchRow, "BOTTOMLEFT", 0, -6)
            m.selBar:SetPoint("TOPRIGHT", m.searchRow, "BOTTOMRIGHT", 0, -6)

            m.listWrap:ClearAllPoints()
            m.listWrap:SetPoint("TOPLEFT", m.selBar, "BOTTOMLEFT", 0, -6)
            m.listWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 46)
        end

        function m:UpdateSelectionFooter()
            local n = 0
            for _, v in pairs(m._selected or {}) do
                if v == true then n = n + 1 end
            end
            m.selCountFs:SetText((n == 1) and L["1 selected"] or string.format(L["%d selected"], n))
            local p = Theme:GetPalette()
            m.selCountFs:SetTextColor(n > 0 and 0.35 or p.textMuted[1], n > 0 and 0.90 or p.textMuted[2], n > 0 and 0.52 or p.textMuted[3])
            local folderTxt = Compat.CleanInput and Compat.CleanInput(m.folderInput:GetText() or "") or ""
            m.btnApply:SetEnabled(n > 0 and folderTxt ~= nil and folderTxt ~= "")
            m.btnRemoveFolder:SetEnabled(n > 0)

            local isExisting = false
            if folderTxt and folderTxt ~= "" and Store.GetSocialFolders then
                for _, fn in ipairs(Store:GetSocialFolders()) do
                    if fn == folderTxt then isExisting = true; break end
                end
            end
            m.renameBtn:SetEnabled(isExisting)
            m.deleteBtn:SetEnabled(isExisting)
        end

        function m:RefreshList(resetScroll)
            local all = CollectFolderEligibleContacts()
            local q = (Compat.LowerUtf8 and Compat.LowerUtf8(Compat.Trim(m.searchInput:GetText() or ""))) or ""
            local targetFolder = Compat.CleanInput and Compat.CleanInput(m.folderInput:GetText() or "") or ""
            local visible = {}
            for i = 1, #all do
                local it = all[i]
                local passScope = (m._scope == "all")
                    or (m._scope == "unassigned" and (not it.folder or it.folder == ""))
                    or (m._scope == "in_folder" and targetFolder and targetFolder ~= "" and it.folder == targetFolder)
                if passScope then
                    local passQ = (q == "")
                    if not passQ then
                        local dn = (Compat.LowerUtf8 and Compat.LowerUtf8(it.displayName or "")) or ""
                        local g = (Compat.LowerUtf8 and Compat.LowerUtf8(it.guild or "")) or ""
                        local fn = (Compat.LowerUtf8 and Compat.LowerUtf8(it.folder or "")) or ""
                        if dn:find(q, 1, true) or g:find(q, 1, true) or fn:find(q, 1, true) then
                            passQ = true
                        end
                    end
                    if passQ then
                        visible[#visible + 1] = it
                    end
                end
            end
            m._visibleItems = visible
            for _, sb in ipairs(m.scopeBtns) do
                Theme:SetButtonActive(sb, m._scope == sb._scopeId, "primary")
            end
            m.scroll:SetData(visible, L["No characters match this filter."], resetScroll == true)
            m:UpdateSelectionFooter()
        end

        pickBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                if root.SetScrollMode then root:SetScrollMode(260) end
                root:CreateTitle(L["Choose Social Folder"])
                local existing = Store.GetSocialFolders and Store:GetSocialFolders() or {}
                local seen = {}
                for _, fn in ipairs(existing) do
                    seen[fn] = true
                    root:CreateButton(fn, function()
                        m.folderInput:SetText(fn)
                        m.renameRow:Hide()
                        m:LayoutBody()
                        m:RefreshList(true)
                    end)
                end
                if #existing > 0 then root:CreateDivider() end
                for _, def in ipairs(DEFAULT_FOLDER_PRESETS) do
                    local lbl = L[def] or def
                    if not seen[lbl] then
                        root:CreateButton(lbl, function()
                            m.folderInput:SetText(lbl)
                            m.renameRow:Hide()
                            m:LayoutBody()
                            m:RefreshList(true)
                        end)
                    end
                end
            end)
        end)

        renameBtn:SetScript("OnClick", function()
            local cur = Compat.CleanInput and Compat.CleanInput(m.folderInput:GetText() or "") or ""
            if not cur or cur == "" then return end
            m._renamingFrom = cur
            m.renameInput:SetText(cur)
            m.renameRow:Show()
            m:LayoutBody()
            m.renameInput:SetFocus()
        end)

        local function CommitRename()
            local oldF = m._renamingFrom
            local newF = Compat.CleanInput and Compat.CleanInput(m.renameInput:GetText() or "") or ""
            if oldF and newF and newF ~= "" and oldF ~= newF and Store.RenameSocialFolder then
                Store:RenameSocialFolder(oldF, newF)
                m.folderInput:SetText(newF)
            end
            m.renameInput:ClearFocus()
            m.renameRow:Hide()
            m:LayoutBody()
            m:RefreshList(false)
        end
        renameOkBtn:SetScript("OnClick", CommitRename)
        renameInput:SetScript("OnEnterPressed", CommitRename)
        renameCancelBtn:SetScript("OnClick", function()
            m.renameInput:ClearFocus()
            m.renameRow:Hide()
            m:LayoutBody()
        end)

        deleteBtn:SetScript("OnClick", function()
            local cur = Compat.CleanInput and Compat.CleanInput(m.folderInput:GetText() or "") or ""
            if not cur or cur == "" then return end
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Delete Folder"],
                    message = string.format(L["Remove folder '%s' from all assigned friends? (Friends themselves are not removed.)"], cur),
                    confirmText = L["Delete"],
                    confirmVariant = "danger",
                    onConfirm = function()
                        if Store.DeleteSocialFolder then
                            Store:DeleteSocialFolder(cur)
                        end
                        m.folderInput:SetText("")
                        m.renameRow:Hide()
                        m:LayoutBody()
                        m:RefreshList(true)
                    end,
                })
            end
        end)

        btnSelAll:SetScript("OnClick", function()
            for _, it in ipairs(m._visibleItems or {}) do
                if it.lookupKey then m._selected[it.lookupKey] = true end
            end
            m:UpdateSelectionFooter()
            m.scroll:Refresh()
        end)
        btnSelNone:SetScript("OnClick", function()
            wipe(m._selected)
            m:UpdateSelectionFooter()
            m.scroll:Refresh()
        end)

        btnApply:SetScript("OnClick", function()
            local target = Compat.CleanInput and Compat.CleanInput(m.folderInput:GetText() or "") or ""
            if not target or target == "" then return end
            local keys = {}
            for k, v in pairs(m._selected or {}) do
                if v == true then keys[#keys + 1] = k end
            end
            if #keys > 0 and Store.BatchSetSocialFolder then
                Store:BatchSetSocialFolder(keys, target)
            end
            wipe(m._selected)
            m:RefreshList(false)
        end)

        btnRemoveFolder:SetScript("OnClick", function()
            local keys = {}
            for k, v in pairs(m._selected or {}) do
                if v == true then keys[#keys + 1] = k end
            end
            if #keys > 0 and Store.BatchSetSocialFolder then
                Store:BatchSetSocialFolder(keys, "")
            end
            wipe(m._selected)
            m:RefreshList(false)
        end)

        btnCancel:SetScript("OnClick", function()
            m.folderInput:ClearFocus()
            m.searchInput:ClearFocus()
            m.renameInput:ClearFocus()
            m:Hide()
        end)

        folderInput:HookScript("OnTextChanged", function()
            if m:IsShown() then
                m:UpdateSelectionFooter()
                if m._scope == "in_folder" then
                    m:RefreshList(true)
                end
            end
        end)
        searchInput:HookScript("OnTextChanged", function()
            m._qToken = (m._qToken or 0) + 1
            local tok = m._qToken
            if C_Timer and C_Timer.After then
                C_Timer.After(0.08, function()
                    if m:IsShown() and m._qToken == tok then
                        m:RefreshList(true)
                    end
                end)
            else
                m:RefreshList(true)
            end
        end)

        folderBatchModal = m
        SocialPanels:TrackModal(m)
    end

    local p = Theme:GetPalette()
    Theme:PrepareTopOverlayModal(folderBatchModal, 860)
    Theme:ApplyBackdrop(folderBatchModal, "window", p)
    Theme:ApplyBackdrop(folderBatchModal.listWrap, "surface", p)
    if folderBatchModal.title and p then
        local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        folderBatchModal.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:StyleButton(folderBatchModal.topCloseBtn, "default")
    Theme:StyleButton(folderBatchModal.pickBtn, "default")
    Theme:StyleButton(folderBatchModal.renameBtn, "default")
    Theme:StyleButton(folderBatchModal.deleteBtn, "danger")
    Theme:StyleButton(folderBatchModal.renameOkBtn, "primary")
    Theme:StyleButton(folderBatchModal.renameCancelBtn, "default")
    Theme:StyleButton(folderBatchModal.btnSelAll, "default")
    Theme:StyleButton(folderBatchModal.btnSelNone, "default")
    Theme:StyleButton(folderBatchModal.btnRemoveFolder, "default")
    Theme:StyleButton(folderBatchModal.btnApply, "primary")
    Theme:StyleButton(folderBatchModal.btnCancel, "default")
    if folderBatchModal.helpBtn and folderBatchModal.helpBtn.RefreshTheme then
        folderBatchModal.helpBtn:RefreshTheme()
    end
    if folderBatchModal.scroll and folderBatchModal.scroll.RefreshTheme then
        folderBatchModal.scroll:RefreshTheme()
    end

    folderBatchModal._selected = {}
    folderBatchModal._scope = "all"
    folderBatchModal.renameRow:Hide()
    local startFolder = (type(initialFolder) == "string" and initialFolder ~= "" and initialFolder ~= "all" and initialFolder ~= "__none") and initialFolder or ""
    folderBatchModal.folderInput:SetText(startFolder)
    folderBatchModal.searchInput:SetText("")
    folderBatchModal:LayoutBody()
    folderBatchModal:RefreshList(true)
    Theme:SyncSubtreeLayers(folderBatchModal, 8)
    folderBatchModal:Show()
    if folderBatchModal.Raise then folderBatchModal:Raise() end
end
