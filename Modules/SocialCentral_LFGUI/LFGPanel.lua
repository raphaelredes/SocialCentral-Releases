local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat
local Store = ns.Store
local Theme = ns.Theme
local LFGFrameTab = ns.LFGFrameTab
if not (LFGFrameTab and LFGFrameTab._lfgUiExt) then return end
local _ext = LFGFrameTab._lfgUiExt
local WHITE8X8 = _ext.WHITE8X8
local STAR_TEX = _ext.STAR_TEX
local CATEGORY_OPTIONS = _ext.CATEGORY_OPTIONS
local LISTING_CATEGORIES = _ext.LISTING_CATEGORIES
local LISTING_MODES = _ext.LISTING_MODES
local PLAYSTYLE_OPTIONS = _ext.PLAYSTYLE_OPTIONS
local BROADCAST_OPTIONS = _ext.BROADCAST_OPTIONS
local SOURCE_FILTERS = _ext.SOURCE_FILTERS
local GetCategoryLabel = _ext.GetCategoryLabel
local GetListingModeLabel = _ext.GetListingModeLabel
local GetPlaystyleLabel = _ext.GetPlaystyleLabel
local GetBroadcastLabel = _ext.GetBroadcastLabel
local GetSourceFilterDropdownLabel = _ext.GetSourceFilterDropdownLabel
local GetItemIdentityKey = _ext.GetItemIdentityKey
local GetActivityLockout = _ext.GetActivityLockout
local MatchesCategoryFilter = _ext.MatchesCategoryFilter
local CheckActivityLevelSuitability = _ext.CheckActivityLevelSuitability
local GetBrowseActivityOptions = _ext.GetBrowseActivityOptions
local MatchesBrowseActivityFilter = _ext.MatchesBrowseActivityFilter
local ResolveCanonicalActivityBucket = _ext.ResolveCanonicalActivityBucket
local RestoreCategoryActivitySelection = _ext.RestoreCategoryActivitySelection
local HasAtlas = _ext.HasAtlas
local MaxHierarchyLevel = _ext.MaxHierarchyLevel
local IsCombatLocked = _ext.IsCombatLocked
local StyleNativeButton = _ext.StyleNativeButton
local CreateNativeButton = _ext.CreateNativeButton
local AutoFitNativeButton = _ext.AutoFitNativeButton
local SyncSubPanelTemplateChrome = _ext.SyncSubPanelTemplateChrome
local ApplyTexSpec = _ext.ApplyTexSpec
local ResolveActivityDisplayName = _ext.ResolveActivityDisplayName
local FormatLeaderOnlyMessage = _ext.FormatLeaderOnlyMessage
local ApplySubPanelChromeLayout = _ext.ApplySubPanelChromeLayout
local ResolveLfgInviteTarget = _ext.ResolveLfgInviteTarget
local BuildLfgGuideSteps = _ext.BuildLfgGuideSteps
local OpenPlayerWhisper = _ext.OpenPlayerWhisper
local AddDropdownMenuChoice = _ext.AddDropdownMenuChoice
local CreateNativeDropdown = _ext.CreateNativeDropdown
local OpenBulletinHeaderMenu = _ext.OpenBulletinHeaderMenu
local OpenLfgRowContextMenu = _ext.OpenLfgRowContextMenu
local SyncRowSelectionVisuals = _ext.SyncRowSelectionVisuals
local IsItemFullForBrowse = _ext.IsItemFullForBrowse
local CompareBulletinBuckets = _ext.CompareBulletinBuckets
local PopulateWatchedActivitiesSubmenu = _ext.PopulateWatchedActivitiesSubmenu
local GetLfgQuickStatusState = _ext.GetLfgQuickStatusState
local GetLfgQuickTooltipLines = _ext.GetLfgQuickTooltipLines
local BuildLfgQuickOptionsMenu = _ext.BuildLfgQuickOptionsMenu

function LFGFrameTab:_openWhisperTemplateModalImpl()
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

function LFGFrameTab:_getSharedBrowseDataImpl(isPassive)
    local rows, emptyMsg = self:ComputeBrowseRows(isPassive == true)
    return rows, emptyMsg
end

function LFGFrameTab:_updateQuickMicroBarVisualsImpl()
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

function LFGFrameTab:_refreshDataImpl(isPassive, resetOrder)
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

function LFGFrameTab._buildSubPanelUnsafeImpl(self, parent, panel, useLfgHost, artInfo)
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
            local tp = (p and p.text) or { 0.94, 0.90, 0.80 }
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
            local tp = (p and p.text) or { 0.94, 0.90, 0.80 }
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
                    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                        return
                    end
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
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                    return
                end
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
