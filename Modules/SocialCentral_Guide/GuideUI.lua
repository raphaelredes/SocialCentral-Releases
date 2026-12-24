local _, G = ...

-- Load-on-Demand conversational encyclopedia UI for SocialCentral_Guide (/sc ask).
-- Renders Chromie's authentic medallion portrait + aged-parchment comic speech bubble,
-- live ON/OFF status indicators using verified textures, zero clipping/overlap, and synced [?] help tours.

local GuideUI = {}
local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local CHROMIE_FALLBACK_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_02"
local DOT_TEX = "Interface\\AddOns\\SocialCentral\\Media\\dot"
local IND_GREEN_TEX = "Interface\\COMMON\\Indicator-Green"
local IND_YELLOW_TEX = "Interface\\COMMON\\Indicator-Yellow"
local MAX_HISTORY = 14

local STARTER_TOPICS = { "quickstart", "quickreply", "notes", "radar", "commands" }

local GUIDE_HELP_KEYS = {
    "guide_ask_intro",
    "guide_window_help",
    "guide_sidebar_help",
    "guide_dialog_help",
    "guide_composer_help",
}

local frame
local history = {}
local historyIdx = 0
local activeCat = "all"
local activeTopicId = nil
local filterText = ""
local catBtns = {}
local topicRowPool = {}
local actionBtns = {}
local suggestBtns = {}
local starterBtns = {}
local historyChipBtns = {}
local themeRegistered = false
local openSpotToken = 0

local function GetTheme()
    local scNs = G.GetMainNs()
    return scNs and scNs.Theme or nil
end

local function FontObj(role)
    local Theme = GetTheme()
    if Theme and Theme.GetFontObject then
        return Theme:GetFontObject(role)
    end
    return GameFontHighlight
end

local function IsInCombatNow()
    return (InCombatLockdown and InCombatLockdown() == true)
        or (UnitAffectingCombat and UnitAffectingCombat("player") == true)
        or false
end

local function FormatIconText(iconPath, text, sz)
    local icoSz = sz or 12
    local cleanTxt = tostring(text or "")
    if type(iconPath) == "string" and iconPath ~= "" then
        return "|T" .. iconPath .. ":" .. icoSz .. ":" .. icoSz .. ":0:-1:16:16:1:15:1:15|t " .. cleanTxt
    end
    return cleanTxt
end

local function FormatCompactTitle(rawTitle, maxChars)
    local s = tostring(rawTitle or "")
    s = s:gsub("%s*%([^)]+%)", "")
    local beforeComma = s:match("^([^,]+),")
    if beforeComma and #beforeComma >= 8 then
        s = beforeComma
    end
    s = s:match("^%s*(.-)%s*$") or s
    local limit = maxChars or 34
    if #s > limit then
        s = s:sub(1, math.max(8, limit - 3)) .. "..."
    end
    return s
end

local function AdaptInk(text)
    local Theme = GetTheme()
    if Theme and Theme.AdaptTextForParchment then
        return Theme:AdaptTextForParchment(text)
    end
    return text
end

local function DismissGuideHelpPopups()
    local Theme = GetTheme()
    if not (Theme and Theme.DismissNpcGuideSilently) then
        return
    end
    for i = 1, #GUIDE_HELP_KEYS do
        Theme:DismissNpcGuideSilently(GUIDE_HELP_KEYS[i])
    end
end

local function BuildEncyclopediaTourSteps(win)
    return {
        {
            title = G.UiStr("tourSidebarTitle"),
            tag = "|cff1d4ed8" .. G.UiStr("topicsTitle") .. "|r",
            text = G.UiStr("tourSidebarBody"),
            target = function() return win and win.leftCol or nil end,
        },
        {
            title = G.UiStr("tourBubbleTitle"),
            tag = "|cff7c2d12" .. G.UiStr("chromieName") .. "|r",
            text = G.UiStr("tourBubbleBody"),
            target = function() return win and win.comicBubble or nil end,
        },
        {
            title = G.UiStr("tourHistoryTitle"),
            tag = "|cff15803d" .. G.UiStr("historyLabel") .. "|r",
            text = G.UiStr("tourHistoryBody"),
            target = function()
                if win and win.starterBar and win.starterBar:IsVisible() then
                    return win.starterBar
                end
                return win and win.askDock or nil
            end,
        },
        {
            title = G.UiStr("tourHeaderTitle"),
            tag = "|cff6b3b09" .. G.UiStr("chromieName") .. "|r",
            text = G.UiStr("tourHeaderBody"),
            target = function() return win and win.hdrTools or nil end,
        },
    }
end

local function BuildAskIntroSpec(win, manualMode)
    local scNs = G.GetMainNs()
    local spec = {
        key = manualMode and "guide_window_help" or "guide_ask_intro",
        manual = manualMode and true or false,
        hideAskButton = true,
        title = G.UiStr("welcomeSpotTitle"),
        doneLabel = G.UiStr("welcomeSpotDone"),
        moreInfoLabel = G.UiStr("welcomeSpotMoreLabel"),
        detailBackLabel = "< " .. G.UiStr("welcomeSpotTitle"),
        defaultTarget = function() return win and win.composer or nil end,
        isAnchorVisible = function() return win ~= nil and win:IsShown() == true end,
        dropIfHiddenInQueue = true,
        steps = {
            {
                title = G.UiStr("welcomeSpotTitle"),
                tag = "|cff1d4ed8" .. G.UiStr("welcomeSpotTag") .. "|r",
                text = G.UiStr("welcomeSpotBody"),
                target = function() return win and win.composer or nil end,
            },
        },
        detailSteps = BuildEncyclopediaTourSteps(win),
        onComplete = function()
            if win and win:IsShown() and win.askBox and win.askBox.SetFocus then
                win.askBox:SetFocus()
            end
        end,
    }
    if not manualMode then
        local function MarkAskTipDone()
            if scNs and scNs.SetAccountTutorialShown then
                scNs:SetAccountTutorialShown("guideAskTipDismissed", true)
            elseif scNs and scNs.db and scNs.db.settings then
                scNs.db.settings.guideAskTipDismissed = true
            end
            if scNs and scNs.Settings and scNs.Settings.Refresh then
                pcall(scNs.Settings.Refresh, scNs.Settings)
            end
        end
        spec.skipLabel = G.UiStr("welcomeSpotDisableFuture")
        spec.showSkipOnLast = true
        spec.onDisplay = MarkAskTipDone
        spec.onSkip = MarkAskTipDone
        spec.onDismissAll = MarkAskTipDone
        spec.onClose = MarkAskTipDone
        local origComplete = spec.onComplete
        spec.onComplete = function()
            MarkAskTipDone()
            if type(origComplete) == "function" then
                pcall(origComplete)
            end
        end
    end
    return spec
end

local function SyncAllHelpButtonsInfo(win)
    local Theme = GetTheme()
    if not (Theme and Theme.SetHelpButtonInfo and win) then
        return
    end
    if win.helpBtn then
        Theme:SetHelpButtonInfo(win.helpBtn, G.UiStr("helpTitle"), G.UiStr("helpWhat"), G.UiStr("helpHow"), {
            key = "guide_window_help",
            hideAskButton = true,
            target = function() return win.composer end,
            steps = {
                {
                    title = G.UiStr("helpTitle"),
                    tag = "|cff1d4ed8" .. G.UiStr("chromieName") .. "|r",
                    text = "|cff1d4ed8" .. G.UiStr("helpWhat") .. "|r\n\n|cff15803d" .. G.UiStr("helpHow") .. "|r",
                    target = function() return win.composer end,
                },
            },
            detailSteps = BuildEncyclopediaTourSteps(win),
            moreInfoLabel = G.UiStr("welcomeSpotMoreLabel"),
            detailBackLabel = "< " .. G.UiStr("helpTitle"),
        })
    end
    if win.sidebarHelpBtn then
        Theme:SetHelpButtonInfo(
            win.sidebarHelpBtn,
            G.UiStr("helpSidebarTitle"),
            G.UiStr("helpSidebarWhat"),
            G.UiStr("helpSidebarHow"),
            {
                key = "guide_sidebar_help",
                hideAskButton = true,
                target = function() return win.leftCol end,
            }
        )
    end
    if win.dialogHelpBtn then
        Theme:SetHelpButtonInfo(
            win.dialogHelpBtn,
            G.UiStr("helpDialogTitle"),
            G.UiStr("helpDialogWhat"),
            G.UiStr("helpDialogHow"),
            {
                key = "guide_dialog_help",
                hideAskButton = true,
                target = function() return win.comicBubble end,
            }
        )
    end
    if win.composerHelpBtn then
        Theme:SetHelpButtonInfo(
            win.composerHelpBtn,
            G.UiStr("helpComposerTitle"),
            G.UiStr("helpComposerWhat"),
            G.UiStr("helpComposerHow"),
            {
                key = "guide_composer_help",
                hideAskButton = true,
                target = function() return win.askDock end,
            }
        )
    end
end

local function ScrollBubbleToTop()
    if not (frame and frame.bubbleScroll) then return end
    local sf = frame.bubbleScroll
    if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
    if sf.SetVerticalScroll then sf:SetVerticalScroll(0) end
end

local function UpdateTopicList()
    if not (frame and frame.topicContent) then
        return
    end
    local Theme = GetTheme()
    local pal = Theme and Theme:GetPalette() or {}
    local normFilter = G.Normalize(filterText or "")
    local rowH = 27
    local idx = 0

    for _, tp in ipairs(G.TOPICS) do
        local catOk = (activeCat == "all" or tp.cat == activeCat or normFilter ~= "")
        if catOk then
            local titleStr = G.Pick(tp.title[1], tp.title[2], tp.title[3])
            local matchOk = true
            if normFilter ~= "" then
                local sumStr = G.Pick(tp.summary[1], tp.summary[2], tp.summary[3])
                local hay = G.Normalize(titleStr .. " " .. (tp.keywords or "") .. " " .. sumStr)
                matchOk = (hay:find(normFilter, 1, true) ~= nil)
            end
            if matchOk then
                idx = idx + 1
                local row = topicRowPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, frame.topicContent, "BackdropTemplate")
                    row:SetHeight(rowH)

                    local ico = row:CreateTexture(nil, "ARTWORK")
                    ico:SetSize(16, 16)
                    ico:SetPoint("LEFT", row, "LEFT", 6, 0)
                    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.ico = ico

                    local stateDot = row:CreateTexture(nil, "ARTWORK")
                    stateDot:SetSize(8, 8)
                    stateDot:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                    stateDot:SetTexture(DOT_TEX)
                    row.stateDot = stateDot

                    local hl = row:CreateTexture(nil, "HIGHLIGHT")
                    hl:SetPoint("TOPLEFT", 2, -2)
                    hl:SetPoint("BOTTOMRIGHT", -2, 2)
                    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
                    hl:SetBlendMode("ADD")
                    hl:SetAlpha(0.35)
                    row._hl = hl

                    local lbl = row:CreateFontString(nil, "OVERLAY", FontObj("caption"))
                    lbl:SetPoint("LEFT", ico, "RIGHT", 6, 0)
                    lbl:SetPoint("RIGHT", stateDot, "LEFT", -5, 0)
                    lbl:SetJustifyH("LEFT")
                    lbl:SetWordWrap(false)
                    row.lbl = lbl

                    row:SetScript("OnEnter", function(selfRow)
                        local p = Theme and Theme:GetPalette() or {}
                        if selfRow.SetBackdropColor then
                            local ac = p.accent or { 0.85, 0.65, 0.25 }
                            selfRow:SetBackdropColor(ac[1], ac[2], ac[3], 0.22)
                        end
                        if GameTooltip and selfRow._topicRef then
                            local tRef = selfRow._topicRef
                            GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
                            GameTooltip:ClearLines()
                            GameTooltip:AddLine(G.Pick(tRef.title[1], tRef.title[2], tRef.title[3]), 1.0, 0.84, 0.30, true)
                            if type(tRef.stateFn) == "function" then
                                local st = tRef.stateFn()
                                if st == true then
                                    GameTooltip:AddLine(G.UiStr("statusActive"), 0.25, 0.82, 0.38)
                                elseif st == false then
                                    GameTooltip:AddLine(G.UiStr("statusOff"), 0.96, 0.62, 0.14)
                                end
                            end
                            GameTooltip:AddLine(G.Pick(tRef.summary[1], tRef.summary[2], tRef.summary[3]), 0.88, 0.91, 0.95, true)
                            GameTooltip:Show()
                        end
                    end)
                    row:SetScript("OnLeave", function(selfRow)
                        if GameTooltip and GameTooltip:IsOwned(selfRow) then
                            GameTooltip:Hide()
                        end
                        local p = Theme and Theme:GetPalette() or {}
                        if selfRow.SetBackdropColor then
                            if selfRow._topicId == activeTopicId then
                                local ac = p.accent or { 0.85, 0.65, 0.25 }
                                selfRow:SetBackdropColor(ac[1], ac[2], ac[3], 0.28)
                            else
                                local rb = p.surfaceBg or { 0.13, 0.14, 0.17 }
                                selfRow:SetBackdropColor(rb[1], rb[2], rb[3], 0.52)
                            end
                        end
                    end)
                    topicRowPool[idx] = row
                end
                row._topicId = tp.id
                row._topicRef = tp
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", frame.topicContent, "TOPLEFT", 2, -((idx - 1) * (rowH + 3)))
                row:SetPoint("RIGHT", frame.topicContent, "RIGHT", -2, 0)
                if row.SetBackdrop then
                    row:SetBackdrop({ bgFile = WHITE8X8, edgeFile = WHITE8X8, edgeSize = 1 })
                    if tp.id == activeTopicId then
                        local ac = pal.accent or { 0.85, 0.65, 0.25 }
                        row:SetBackdropColor(ac[1], ac[2], ac[3], 0.28)
                        row:SetBackdropBorderColor(ac[1], ac[2], ac[3], 0.90)
                    else
                        local rb = pal.surfaceBg or { 0.13, 0.14, 0.17 }
                        local br = pal.borderSoft or { 0.25, 0.25, 0.28, 0.6 }
                        row:SetBackdropColor(rb[1], rb[2], rb[3], 0.52)
                        row:SetBackdropBorderColor(br[1] or 0.25, br[2] or 0.25, br[3] or 0.28, 0.45)
                    end
                end
                row.ico:SetTexture(tp.icon or CHROMIE_FALLBACK_ICON)
                row.lbl:SetFontObject(FontObj("caption"))
                row.lbl:SetText(titleStr)
                if tp.id == activeTopicId then
                    local gCol = pal.textGold or pal.accent or { 1.0, 0.85, 0.3 }
                    row.lbl:SetTextColor(gCol[1], gCol[2], gCol[3])
                else
                    local tc = pal.textMain or { 0.92, 0.92, 0.95 }
                    row.lbl:SetTextColor(tc[1], tc[2], tc[3])
                end
                if type(tp.stateFn) == "function" then
                    local stVal = tp.stateFn()
                    if stVal == true then
                        row.stateDot:SetVertexColor(0.24, 0.82, 0.38, 1.0)
                        row.stateDot:Show()
                    elseif stVal == false then
                        row.stateDot:SetVertexColor(0.95, 0.60, 0.12, 0.95)
                        row.stateDot:Show()
                    else
                        row.stateDot:Hide()
                    end
                else
                    row.stateDot:Hide()
                end
                row:SetScript("OnClick", function()
                    GuideUI:SelectTopic(tp.id, false)
                end)
                row:Show()
            end
        end
    end

    for i = idx + 1, #topicRowPool do
        topicRowPool[i]:Hide()
    end
    if frame.topicsCountFs then
        frame.topicsCountFs:SetText(string.format(G.UiStr("topicsCountFmt"), idx))
    end
    if frame.noTopicsFs then
        frame.noTopicsFs:SetShown(idx == 0)
    end
    frame.topicContent:SetHeight(math.max(120, idx * (rowH + 3) + 6))
end

local function RefreshCategoryButtons()
    local Theme = GetTheme()
    if not (Theme and frame and frame.catBar) then
        return
    end
    for i, cat in ipairs(G.CATEGORIES) do
        local b = catBtns[i]
        if b then
            local catLbl = FormatIconText(cat.icon, G.Pick(cat.label[1], cat.label[2], cat.label[3]), 11)
            Theme:SetButtonText(b, catLbl)
            Theme:StyleButton(b, (cat.id == activeCat) and "primary" or "default")
            if b.label then b.label:SetFontObject(FontObj("meta")) end
            Theme:AutoFitButton(b, 56, 14, 180)
            b:SetHeight(21)
        end
    end
    local usedH = Theme:FlowButtonGroup(frame.catBar, catBtns, 4, 4, 0)
    frame.catBar:SetHeight(math.max(24, usedH + 2))
end

local function ReflowStarterDock()
    local Theme = GetTheme()
    if not (Theme and frame and frame.starterFlow) then
        return
    end
    for i, sb in ipairs(starterBtns) do
        local tp = G.GetTopicById(STARTER_TOPICS[i])
        if tp then
            local cleanTitle = FormatCompactTitle(G.Pick(tp.title[1], tp.title[2], tp.title[3]), 28)
            Theme:SetButtonText(sb, FormatIconText(tp.icon or CHROMIE_FALLBACK_ICON, cleanTitle, 11))
            Theme:StyleButton(sb, (tp.id == activeTopicId) and "primary" or "default")
            if sb.label then sb.label:SetFontObject(FontObj("meta")) end
            Theme:AutoFitButton(sb, 68, 16, 220)
            sb:SetHeight(21)
            sb:Show()
        end
    end
    local usedH = Theme:FlowButtonGroup(frame.starterFlow, starterBtns, 5, 4, 0)
    local sbH = math.max(24, usedH + 4)
    frame.starterBar:SetHeight(sbH)
    if frame.askDock and frame.composer then
        frame.askDock:SetHeight(math.max(54, sbH + (frame.composer:GetHeight() or 28) + 17))
    end
end

local function SyncHistoryRibbon()
    local Theme = GetTheme()
    if not (Theme and frame and frame.historyBar) then
        return
    end
    local count = #history
    if count <= 0 or historyIdx < 1 then
        historyIdx = count
    elseif historyIdx > count then
        historyIdx = count
    end
    if frame.prevHistBtn then
        Theme:SetButtonText(frame.prevHistBtn, G.UiStr("prevHistory"))
        Theme:AutoFitButton(frame.prevHistBtn, 56, 12, 92)
        frame.prevHistBtn:SetHeight(20)
        frame.prevHistBtn:SetEnabled(historyIdx > 1)
    end
    if frame.nextHistBtn then
        Theme:SetButtonText(frame.nextHistBtn, G.UiStr("nextHistory"))
        Theme:AutoFitButton(frame.nextHistBtn, 56, 12, 92)
        frame.nextHistBtn:SetHeight(20)
        frame.nextHistBtn:SetEnabled(historyIdx < count)
    end
    if frame.histPosFs then
        if count > 0 then
            frame.histPosFs:SetText(string.format("%s (%d/%d)", G.UiStr("historyLabel"), historyIdx, count))
        else
            frame.histPosFs:SetText(G.UiStr("historyLabel"))
        end
    end

    local strip = frame.historyChipStrip
    local maxW = (strip and strip.GetWidth and strip:GetWidth() or 300) - 4
    local curX = 0
    local shownChips = {}
    local startIdx = math.max(1, count - 4)
    for i = startIdx, count do
        local item = history[i]
        if item then
            shownChips[#shownChips + 1] = { idx = i, item = item }
        end
    end

    for bIdx = 1, #historyChipBtns do
        local cb = historyChipBtns[bIdx]
        local slot = shownChips[bIdx]
        if slot and cb then
            local it = slot.item
            local rawTxt = it.userQuestion or it.title or G.UiStr("chromieName")
            local shortTxt = FormatCompactTitle(rawTxt, 19)
            local icoPath = it.icon or CHROMIE_FALLBACK_ICON
            Theme:SetButtonText(cb, FormatIconText(icoPath, shortTxt, 10))
            Theme:StyleButton(cb, (slot.idx == historyIdx) and "primary" or "default")
            if cb.label then cb.label:SetFontObject(FontObj("meta")) end
            local bw = Theme:AutoFitButton(cb, 52, 12, 138)
            cb:SetHeight(20)
            if (curX + bw) <= maxW or curX == 0 then
                cb:ClearAllPoints()
                cb:SetPoint("LEFT", strip, "LEFT", curX, 0)
                local targetIdx = slot.idx
                cb:SetScript("OnClick", function()
                    GuideUI:ShowHistoryIndex(targetIdx)
                end)
                cb:Show()
                curX = curX + bw + 4
            else
                cb:Hide()
            end
        elseif cb then
            cb:Hide()
        end
    end
end

local function SetActionButtonSlot(bIdx, label, iconPath, variant, onClickFn, tipTitle, tipBody, Theme)
    local btn = actionBtns[bIdx]
    local textWithIcon = FormatIconText(iconPath, label, 12)
    if not btn then
        btn = Theme:CreateButton(frame.actionFlow, 100, 22, textWithIcon, variant or "default")
        actionBtns[bIdx] = btn
    else
        Theme:SetButtonText(btn, textWithIcon)
        Theme:StyleButton(btn, variant or "default")
    end
    if btn.label then btn.label:SetFontObject(FontObj("meta")) end
    Theme:AutoFitButton(btn, 76, 16, 236)
    btn:SetHeight(22)
    btn:SetScript("OnClick", function()
        if GameTooltip and GameTooltip:IsOwned(btn) then GameTooltip:Hide() end
        if type(onClickFn) == "function" then
            onClickFn()
        end
    end)
    btn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip and tipTitle then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(tipTitle, 1.0, 0.85, 0.28, true)
            if tipBody and tipBody ~= "" then
                GameTooltip:AddLine(tipBody, 0.88, 0.92, 0.96, true)
            end
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    btn:Show()
    return btn
end

local function RenderActiveDialog(animateChromie)
    if not (frame and frame.comicBubble) then
        return
    end
    local Theme = GetTheme()
    if not Theme then return end

    local entry = (historyIdx >= 1 and history[historyIdx]) or history[#history]
    if not entry then
        return
    end

    if entry.topicId then
        activeTopicId = entry.topicId
        local liveTp = G.GetTopicById(entry.topicId)
        if liveTp and type(liveTp.stateFn) == "function" then
            entry.state = liveTp.stateFn()
        end
    end

    SyncHistoryRibbon()

    local b = frame.comicBubble
    b.headIcon:SetTexture(entry.icon or CHROMIE_FALLBACK_ICON)
    b.titleFs:SetFontObject(FontObj("heading"))
    b.titleFs:SetTextColor(0.28, 0.14, 0.03)
    b.titleFs:ClearAllPoints()
    b.titleFs:SetPoint("LEFT", b.headIcon, "RIGHT", 8, 0)
    if entry.state ~= nil then
        b.titleFs:SetPoint("RIGHT", b.statusPill, "LEFT", -8, 0)
    else
        b.titleFs:SetPoint("RIGHT", b.dialogHelpBtn, "LEFT", -8, 0)
    end
    b.titleFs:SetText(entry.title or G.UiStr("chromieName"))

    if entry.state == true then
        b.statusDot:SetTexture(IND_GREEN_TEX)
        b.statusDot:SetVertexColor(1, 1, 1, 1)
        b.statusDot:Show()
        b.statusFs:SetFontObject(FontObj("meta"))
        b.statusFs:SetText("|cff15803d" .. G.UiStr("statusActive") .. "|r")
        if b.statusPill.SetBackdropColor then
            b.statusPill:SetBackdropColor(0.10, 0.45, 0.18, 0.16)
            b.statusPill:SetBackdropBorderColor(0.15, 0.56, 0.24, 0.55)
        end
        local sw = math.ceil((b.statusFs:GetStringWidth() or 70) + 26)
        b.statusPill:SetWidth(math.max(82, sw))
        b.statusPill:Show()
    elseif entry.state == false then
        b.statusDot:SetTexture(IND_YELLOW_TEX)
        b.statusDot:SetVertexColor(1, 1, 1, 1)
        b.statusDot:Show()
        b.statusFs:SetFontObject(FontObj("meta"))
        b.statusFs:SetText("|cff9a3412" .. G.UiStr("statusOff") .. "|r")
        if b.statusPill.SetBackdropColor then
            b.statusPill:SetBackdropColor(0.75, 0.40, 0.06, 0.16)
            b.statusPill:SetBackdropBorderColor(0.76, 0.44, 0.08, 0.55)
        end
        local sw = math.ceil((b.statusFs:GetStringWidth() or 80) + 26)
        b.statusPill:SetWidth(math.max(92, sw))
        b.statusPill:Show()
    else
        b.statusPill:Hide()
    end

    if entry.userQuestion and entry.userQuestion ~= "" then
        b.tagFs:SetFontObject(FontObj("caption"))
        b.tagFs:SetText("|cff6b3b09" .. G.UiStr("youAskedTag") .. "  |cff1d4ed8" .. tostring(entry.userQuestion) .. "|r")
        b.tagFs:Show()
        b.bubbleScroll:ClearAllPoints()
        b.bubbleScroll:SetPoint("TOPLEFT", b.tagFs, "BOTTOMLEFT", 0, -6)
    else
        b.tagFs:SetText("")
        b.tagFs:Hide()
        b.bubbleScroll:ClearAllPoints()
        b.bubbleScroll:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -42)
    end

    for _, ab in ipairs(actionBtns) do
        ab:Hide()
    end

    local btnCount = 0
    if type(entry.openAction) == "function" then
        btnCount = btnCount + 1
        SetActionButtonSlot(
            btnCount,
            G.UiStr("openAction"),
            entry.icon or CHROMIE_FALLBACK_ICON,
            "primary",
            entry.openAction,
            G.UiStr("openAction"),
            entry.title,
            Theme
        )
    end
    if entry.settingsTab then
        btnCount = btnCount + 1
        local stTab, stSec = entry.settingsTab, entry.settingsSec
        SetActionButtonSlot(
            btnCount,
            G.UiStr("settingsAction"),
            "Interface\\Icons\\Trade_Engineering",
            "default",
            function()
                local scNs = G.GetMainNs()
                if scNs and scNs.Settings and scNs.Settings.Open then
                    scNs.Settings:Open(stTab, stSec)
                end
            end,
            G.UiStr("settingsAction"),
            nil,
            Theme
        )
    end
    if type(entry.tourFn) == "function" then
        btnCount = btnCount + 1
        SetActionButtonSlot(
            btnCount,
            G.UiStr("tourAction"),
            CHROMIE_FALLBACK_ICON,
            "default",
            entry.tourFn,
            G.UiStr("tourAction"),
            nil,
            Theme
        )
    end
    if type(entry.related) == "table" then
        for _, rId in ipairs(entry.related) do
            local relTp = G.GetTopicById(rId)
            if relTp then
                btnCount = btnCount + 1
                local rFullTitle = G.Pick(relTp.title[1], relTp.title[2], relTp.title[3])
                local rSum = G.Pick(relTp.summary[1], relTp.summary[2], relTp.summary[3])
                local shortLbl = FormatCompactTitle(rFullTitle, 26)
                SetActionButtonSlot(
                    btnCount,
                    shortLbl,
                    relTp.icon or CHROMIE_FALLBACK_ICON,
                    "default",
                    function() GuideUI:SelectTopic(relTp.id, false) end,
                    rFullTitle,
                    rSum,
                    Theme
                )
            end
        end
    end

    local activeBtnList = {}
    for i = 1, btnCount do
        activeBtnList[i] = actionBtns[i]
    end
    local bubbleW = b:GetWidth() or 450
    frame.actionFlow:SetWidth(math.max(240, bubbleW - 32))
    local flowH = (btnCount > 0) and Theme:FlowButtonGroup(frame.actionFlow, activeBtnList, 6, 5, 0) or 0
    local dockH = (btnCount > 0) and math.max(30, flowH + 10) or 6
    frame.actionDock:SetHeight(dockH)
    b.divider:SetShown(btnCount > 0)
    b._scRuledBottomMargin = dockH + 16
    if b.SyncRuledLines then
        b:SyncRuledLines()
    end

    b.bubbleScroll:SetPoint("BOTTOMRIGHT", frame.actionDock, "TOPRIGHT", -14, 6)

    local lines = {}
    if entry.summary and entry.summary ~= "" then
        lines[#lines + 1] = AdaptInk(entry.summary)
    end
    if type(entry.tips) == "table" and #entry.tips > 0 then
        lines[#lines + 1] = "|cff1d4ed8" .. G.UiStr("tipsLabel") .. "|r"
        for _, tipStr in ipairs(entry.tips) do
            lines[#lines + 1] = "  |T" .. DOT_TEX .. ":8:8:0:-1:16:16:0:16:0:16:29:78:216|t  " .. AdaptInk(tipStr)
        end
    end
    if type(entry.slashHits) == "table" and #entry.slashHits > 0 then
        lines[#lines + 1] = "|cff15803d" .. G.UiStr("commandsFound") .. "|r"
        for _, sh in ipairs(entry.slashHits) do
            lines[#lines + 1] = "  |T" .. DOT_TEX .. ":8:8:0:-1:16:16:0:16:0:16:21:128:61|t  |cff7c2d12" .. tostring(sh.cmd) .. "|r — " .. AdaptInk(tostring(sh.desc))
        end
    end
    if entry.quirk and entry.quirk ~= "" then
        lines[#lines + 1] = "|cff6b3b09|T" .. CHROMIE_FALLBACK_ICON .. ":13:13:0:-1|t " .. G.UiStr("quirkPrefix") .. "|r |cff4a3520" .. AdaptInk(entry.quirk) .. "|r"
    end

    local scrollW = math.max(240, (b.bubbleScroll:GetWidth() or (bubbleW - 50)) - 10)
    b.content:SetWidth(scrollW)
    b.bodyFs:SetFontObject(FontObj("body"))
    b.bodyFs:SetTextColor(0.16, 0.11, 0.06)
    b.bodyFs:SetWidth(scrollW - 6)
    b.bodyFs:SetText(table.concat(lines, "\n\n"))
    local bodyH = math.ceil((b.bodyFs:GetStringHeight() or 40) + 14)
    b.content:SetHeight(math.max(80, bodyH))

    if animateChromie and frame.medallion and frame.medallion.PlayTalk then
        frame.medallion:PlayTalk(67)
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.02, ScrollBubbleToTop)
    else
        ScrollBubbleToTop()
    end
end

local function AppendEntry(entry, animateChromie)
    history[#history + 1] = entry
    while #history > MAX_HISTORY do
        table.remove(history, 1)
    end
    historyIdx = #history
    RenderActiveDialog(animateChromie ~= false)
end

local function BuildTopicReplyEntry(tp, slashHits, userQuestion)
    local outTips = {}
    if type(tp.tips) == "table" then
        for _, row in ipairs(tp.tips) do
            outTips[#outTips + 1] = G.Pick(row[1], row[2], row[3])
        end
    end
    return {
        role = "chromie",
        topicId = tp.id,
        userQuestion = userQuestion,
        icon = tp.icon or CHROMIE_FALLBACK_ICON,
        title = G.Pick(tp.title[1], tp.title[2], tp.title[3]),
        summary = G.Pick(tp.summary[1], tp.summary[2], tp.summary[3]),
        tips = outTips,
        quirk = tp.quirk and G.Pick(tp.quirk[1], tp.quirk[2], tp.quirk[3]) or nil,
        state = (type(tp.stateFn) == "function") and tp.stateFn() or nil,
        openAction = tp.openAction,
        settingsTab = tp.settingsTab,
        settingsSec = tp.settingsSec,
        tourFn = tp.tourFn,
        related = tp.related,
        slashHits = slashHits,
    }
end

function GuideUI:ShowHistoryIndex(idx)
    if #history == 0 then return end
    local clamped = math.max(1, math.min(#history, tonumber(idx) or #history))
    historyIdx = clamped
    local e = history[historyIdx]
    activeTopicId = e and e.topicId or activeTopicId
    UpdateTopicList()
    ReflowStarterDock()
    RenderActiveDialog(false)
end

function GuideUI:SelectTopic(topicId, skipEcho)
    local tp = G.GetTopicById(topicId) or G.ResolveTopicHint(topicId)
    if not tp then return end
    activeTopicId = tp.id
    UpdateTopicList()
    ReflowStarterDock()
    local uq = (not skipEcho) and G.Pick(tp.title[1], tp.title[2], tp.title[3]) or nil
    AppendEntry(BuildTopicReplyEntry(tp, nil, uq), true)
end

function GuideUI:AskQuestion(rawQuery)
    local q = (type(rawQuery) == "string") and rawQuery:match("^%s*(.-)%s*$") or ""
    if q == "" then
        return
    end
    local res = G.Query(q)
    if res.kind == "topic" and res.topic then
        activeTopicId = res.topic.id
        UpdateTopicList()
        ReflowStarterDock()
        local entry = BuildTopicReplyEntry(res.topic, res.slashHits, q)
        if type(res.related) == "table" and #res.related > 0 then
            entry.related = res.related
        end
        AppendEntry(entry, true)
    elseif res.kind == "chat" then
        AppendEntry({
            role = "chromie",
            userQuestion = q,
            icon = CHROMIE_FALLBACK_ICON,
            title = res.title or G.UiStr("chromieName"),
            summary = res.summary or "",
            related = res.related,
        }, true)
    else
        AppendEntry({
            role = "chromie",
            userQuestion = q,
            icon = CHROMIE_FALLBACK_ICON,
            title = G.UiStr("noMatchTitle"),
            summary = string.format(G.UiStr("noMatchBody"), q),
            related = res.suggestions,
        }, true)
    end
end

local function UpdateLiveSuggestions(txt)
    if not (frame and frame.suggestBar) then
        return
    end
    local Theme = GetTheme()
    if not Theme then return end
    local clean = G.Normalize(txt or "")
    if #clean < 2 then
        frame.suggestBar:Hide()
        return
    end
    local norm = clean
    local hits = {}
    local seen = {}
    for _, tp in ipairs(G.TOPICS) do
        local title = G.Pick(tp.title[1], tp.title[2], tp.title[3])
        if G.Normalize(title .. " " .. (tp.keywords or "")):find(norm, 1, true) then
            hits[#hits + 1] = tp
            seen[tp.id] = true
            if #hits >= 3 then break end
        end
    end
    if #hits == 0 then
        local qRes = G.Query(txt)
        if qRes.kind == "topic" and qRes.topic then
            hits[1] = qRes.topic
        elseif type(qRes.related) == "table" then
            for i = 1, math.min(#qRes.related, 3) do
                local sTp = G.GetTopicById(qRes.related[i])
                if sTp and not seen[sTp.id] then
                    hits[#hits + 1] = sTp
                    seen[sTp.id] = true
                end
            end
        elseif type(qRes.suggestions) == "table" then
            for i = 1, math.min(#qRes.suggestions, 3) do
                local sTp = G.GetTopicById(qRes.suggestions[i])
                if sTp and not seen[sTp.id] then
                    hits[#hits + 1] = sTp
                    seen[sTp.id] = true
                end
            end
        end
    end
    if #hits == 0 then
        frame.suggestBar:Hide()
        return
    end

    local xOff = 6
    local maxW = (frame.suggestBar:GetWidth() or 480) - 12
    local shown = 0
    for i = 1, 3 do
        local sb = suggestBtns[i]
        local tp = hits[i]
        if sb and tp then
            local lbl = FormatCompactTitle(G.Pick(tp.title[1], tp.title[2], tp.title[3]), 28)
            Theme:SetButtonText(sb, FormatIconText(tp.icon or CHROMIE_FALLBACK_ICON, lbl, 11))
            Theme:StyleButton(sb, "default")
            if sb.label then sb.label:SetFontObject(FontObj("meta")) end
            local bw = Theme:AutoFitButton(sb, 68, 14, 210)
            sb:SetHeight(20)
            if (xOff + bw) <= maxW or shown == 0 then
                sb:ClearAllPoints()
                sb:SetPoint("LEFT", frame.suggestBar, "LEFT", xOff, 0)
                sb:SetScript("OnClick", function()
                    if frame.askBox then
                        frame.askBox:SetText("")
                        frame.askBox:ClearFocus()
                    end
                    frame.suggestBar:Hide()
                    GuideUI:SelectTopic(tp.id, false)
                end)
                sb:Show()
                xOff = xOff + bw + 6
                shown = shown + 1
            else
                sb:Hide()
            end
        elseif sb then
            sb:Hide()
        end
    end
    frame.suggestBar:SetShown(shown > 0)
end

local function ApplyGuideTheme()
    if not frame then return end
    local Theme = GetTheme()
    if not Theme then return end
    local p = Theme:GetPalette() or {}

    if frame._solidOpaqueBg and p.windowBg then
        frame._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
    end
    local isBlizz = Theme.IsBlizzard and Theme:IsBlizzard(p)
    frame._scBlizzHeaderH = 52
    Theme:ApplyBackdrop(frame, "window", p)
    Theme:ApplyBackdrop(frame.hdr, isBlizz and "none" or "surface", p)
    Theme:ApplyBackdrop(frame.leftCol, "inset", p)
    Theme:ApplyBackdrop(frame.chatCard, "inset", p)
    Theme:ApplyBackdrop(frame.historyBar, "surface", p)
    Theme:ApplyBackdrop(frame.askDock, "surface", p)
    if frame.suggestBar then
        Theme:ApplyBackdrop(frame.suggestBar, "surface", p)
        frame.suggestBar:SetFrameLevel((frame.askDock and frame.askDock:GetFrameLevel() or 10) + 14)
    end

    local gc = p.textGold or p.accent or { 1.0, 0.85, 0.3 }
    local mc = p.textMuted or { 0.72, 0.76, 0.84 }
    if frame.titleFs then
        frame.titleFs:SetFontObject(FontObj("title"))
        frame.titleFs:SetTextColor(gc[1], gc[2], gc[3])
        frame.titleFs:SetText(G.UiStr("windowTitle"))
    end
    if frame.subFs then
        frame.subFs:SetFontObject(FontObj("meta"))
        frame.subFs:SetTextColor(mc[1], mc[2], mc[3])
        frame.subFs:SetText(G.UiStr("subtitle"))
    end
    if frame.topicsHdr then
        frame.topicsHdr:SetFontObject(FontObj("caption"))
        frame.topicsHdr:SetTextColor(gc[1], gc[2], gc[3])
        frame.topicsHdr:SetText(G.UiStr("topicsTitle"))
    end
    if frame.topicsCountFs then
        frame.topicsCountFs:SetFontObject(FontObj("meta"))
        frame.topicsCountFs:SetTextColor(mc[1], mc[2], mc[3])
    end
    if frame.noTopicsFs then
        frame.noTopicsFs:SetFontObject(FontObj("caption"))
        frame.noTopicsFs:SetTextColor(mc[1], mc[2], mc[3])
        frame.noTopicsFs:SetText(G.UiStr("noTopicsMatch"))
    end
    if frame.quickPickLbl then
        frame.quickPickLbl:SetFontObject(FontObj("meta"))
        frame.quickPickLbl:SetTextColor(gc[1], gc[2], gc[3])
        frame.quickPickLbl:SetText(G.UiStr("quickPromptsLabel"))
    end
    if frame.histPosFs then
        frame.histPosFs:SetFontObject(FontObj("meta"))
        frame.histPosFs:SetTextColor(mc[1], mc[2], mc[3])
    end

    Theme:StyleButton(frame.closeBtn, "default")
    Theme:StyleButton(frame.clearBtn, "default")
    Theme:AutoFitButton(frame.clearBtn, 56, 12, 96)
    frame.clearBtn:SetHeight(20)
    if frame.textSizeBtn then
        Theme:StyleButton(frame.textSizeBtn, "default")
        Theme:AutoFitButton(frame.textSizeBtn, 26, 8, 38)
        frame.textSizeBtn:SetHeight(20)
    end
    for _, hbKey in ipairs({ "helpBtn", "sidebarHelpBtn", "dialogHelpBtn", "composerHelpBtn" }) do
        local hb = frame[hbKey]
        if hb and hb.RefreshTheme then
            hb:RefreshTheme()
        end
    end
    Theme:StyleButton(frame.askBtn, "primary")
    Theme:SetButtonText(frame.askBtn, G.UiStr("askBtn"))
    Theme:AutoFitButton(frame.askBtn, 74, 16, 120)
    frame.askBtn:SetHeight(24)

    if Theme.StyleEditBox then
        Theme:StyleEditBox(frame.askBox)
        Theme:StyleEditBox(frame.filterBox)
    end
    if Theme.StyleScrollFrame then
        Theme:StyleScrollFrame(frame.topicScroll)
        Theme:StyleScrollFrame(frame.bubbleScroll)
    end
    if frame.medallion and frame.medallion.SyncLevels then
        frame.medallion:SyncLevels()
    end

    SyncAllHelpButtonsInfo(frame)
    ReflowStarterDock()
    RefreshCategoryButtons()
    UpdateTopicList()
    RenderActiveDialog(false)
end

local function BuildHeader(win, Theme)
    local hdr = CreateFrame("Frame", nil, win, "BackdropTemplate")
    hdr:SetHeight(48)
    hdr:SetPoint("TOPLEFT", win, "TOPLEFT", 6, -6)
    hdr:SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -6)
    win.hdr = hdr

    local crest
    if Theme.CreateOfficialPortrait then
        crest = Theme:CreateOfficialPortrait(hdr, CHROMIE_FALLBACK_ICON, 34)
    else
        crest = CreateFrame("Frame", nil, hdr, "BackdropTemplate")
        crest:SetSize(34, 34)
        if crest.SetBackdrop then
            crest:SetBackdrop({ bgFile = WHITE8X8, edgeFile = WHITE8X8, edgeSize = 1 })
            crest:SetBackdropColor(0.10, 0.08, 0.05, 0.95)
            crest:SetBackdropBorderColor(0.84, 0.65, 0.24, 0.90)
        end
        local crestIco = crest:CreateTexture(nil, "ARTWORK")
        crestIco:SetPoint("TOPLEFT", crest, "TOPLEFT", 2, -2)
        crestIco:SetPoint("BOTTOMRIGHT", crest, "BOTTOMRIGHT", -2, 2)
        crestIco:SetTexture(CHROMIE_FALLBACK_ICON)
        crestIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    crest:SetPoint("LEFT", hdr, "LEFT", 8, 0)
    win.crest = crest

    local hdrTools = CreateFrame("Frame", nil, hdr)
    hdrTools:SetHeight(24)
    hdrTools:SetPoint("RIGHT", hdr, "RIGHT", -8, 0)
    win.hdrTools = hdrTools

    local closeBtn = Theme.CreateCloseButton and Theme:CreateCloseButton(hdrTools, { size = 22, onClick = function() win:Hide() end }) or Theme:CreateButton(hdrTools, 22, 20, "X", "default")
    closeBtn:SetPoint("RIGHT", hdrTools, "RIGHT", 0, 0)
    closeBtn:SetScript("OnClick", function() win:Hide() end)
    win.closeBtn = closeBtn

    local helpBtn = Theme:CreateHelpButton(
        hdrTools,
        G.UiStr("helpTitle"),
        G.UiStr("helpWhat"),
        G.UiStr("helpHow"),
        20,
        { key = "guide_window_help", target = win, hideAskButton = true }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -5, 0)
    win.helpBtn = helpBtn

    local textSizeBtn = Theme.CreateHeaderTextSizeButton and Theme:CreateHeaderTextSizeButton(hdrTools, {
        minWidth = 26,
        height = 20,
        maxWidth = 38,
        onPick = function() ApplyGuideTheme() end,
    }) or nil
    if textSizeBtn then
        textSizeBtn:SetPoint("RIGHT", helpBtn, "LEFT", -5, 0)
        win.textSizeBtn = textSizeBtn
    end

    local clearBtn = Theme:CreateButton(hdrTools, 60, 20, G.UiStr("clearBtn"), "default")
    clearBtn:SetPoint("RIGHT", textSizeBtn or helpBtn, "LEFT", -6, 0)
    clearBtn:SetScript("OnClick", function()
        wipe(history)
        historyIdx = 0
        activeTopicId = nil
        UpdateTopicList()
        ReflowStarterDock()
        AppendEntry({
            role = "chromie",
            icon = CHROMIE_FALLBACK_ICON,
            title = G.UiStr("welcomeTitle"),
            summary = G.UiStr("welcomeBody"),
            related = { "quickstart", "quickreply", "commands", "windows" },
        }, true)
    end)
    win.clearBtn = clearBtn
    hdrTools:SetWidth(166)

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", FontObj("title"))
    titleFs:SetPoint("TOPLEFT", crest, "TOPRIGHT", 10, -2)
    titleFs:SetPoint("RIGHT", hdrTools, "LEFT", -8, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)
    win.titleFs = titleFs

    local subFs = hdr:CreateFontString(nil, "OVERLAY", FontObj("meta"))
    subFs:SetPoint("TOPLEFT", titleFs, "BOTTOMLEFT", 0, -2)
    subFs:SetPoint("RIGHT", hdrTools, "LEFT", -8, 0)
    subFs:SetJustifyH("LEFT")
    subFs:SetWordWrap(false)
    win.subFs = subFs
end

local function BuildSidebar(win, Theme)
    local leftCol = CreateFrame("Frame", nil, win, "BackdropTemplate")
    leftCol:SetWidth(266)
    leftCol:SetPoint("TOPLEFT", win.hdr, "BOTTOMLEFT", 0, -6)
    leftCol:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 6, 6)
    win.leftCol = leftCol

    local topBar = CreateFrame("Frame", nil, leftCol)
    topBar:SetHeight(20)
    topBar:SetPoint("TOPLEFT", leftCol, "TOPLEFT", 10, -8)
    topBar:SetPoint("TOPRIGHT", leftCol, "TOPRIGHT", -8, -8)

    local sidebarHelpBtn = Theme:CreateHelpButton(
        topBar,
        G.UiStr("helpSidebarTitle"),
        G.UiStr("helpSidebarWhat"),
        G.UiStr("helpSidebarHow"),
        16,
        { key = "guide_sidebar_help", target = leftCol, hideAskButton = true }
    )
    sidebarHelpBtn:SetPoint("RIGHT", topBar, "RIGHT", 0, 0)
    win.sidebarHelpBtn = sidebarHelpBtn

    local topicsCountFs = topBar:CreateFontString(nil, "OVERLAY", FontObj("meta"))
    topicsCountFs:SetPoint("RIGHT", sidebarHelpBtn, "LEFT", -6, 0)
    topicsCountFs:SetJustifyH("RIGHT")
    win.topicsCountFs = topicsCountFs

    local topicsHdr = topBar:CreateFontString(nil, "OVERLAY", FontObj("caption"))
    topicsHdr:SetPoint("LEFT", topBar, "LEFT", 0, 0)
    topicsHdr:SetPoint("RIGHT", topicsCountFs, "LEFT", -6, 0)
    topicsHdr:SetJustifyH("LEFT")
    win.topicsHdr = topicsHdr

    local filterBox = Theme:CreateEditBox(leftCol, {
        height = 22,
        clearButton = true,
        searchIcon = true,
        placeholder = G.UiStr("filterPlaceholder"),
        font = FontObj("meta"),
    })
    filterBox:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", -2, -5)
    filterBox:SetPoint("TOPRIGHT", topBar, "BOTTOMRIGHT", 0, -5)
    filterBox:HookScript("OnTextChanged", function(selfEd)
        filterText = selfEd:GetText() or ""
        UpdateTopicList()
    end)
    filterBox:SetScript("OnEscapePressed", function(selfEd)
        selfEd:ClearFocus()
    end)
    win.filterBox = filterBox

    local catBar = CreateFrame("Frame", nil, leftCol)
    catBar:SetPoint("TOPLEFT", filterBox, "BOTTOMLEFT", 0, -6)
    catBar:SetPoint("TOPRIGHT", filterBox, "BOTTOMRIGHT", 0, -6)
    catBar:SetHeight(56)
    catBar:SetWidth(248)
    win.catBar = catBar

    for i, cat in ipairs(G.CATEGORIES) do
        local cb = Theme:CreateButton(catBar, 66, 21, "", "default")
        cb:SetScript("OnClick", function()
            activeCat = cat.id
            RefreshCategoryButtons()
            UpdateTopicList()
        end)
        catBtns[i] = cb
    end

    local topicScroll = CreateFrame("ScrollFrame", "SocialCentralGuideCatScroll", leftCol, "UIPanelScrollFrameTemplate")
    topicScroll:SetPoint("TOPLEFT", catBar, "BOTTOMLEFT", 0, -6)
    topicScroll:SetPoint("BOTTOMRIGHT", leftCol, "BOTTOMRIGHT", -24, 6)
    if topicScroll.SetClipsChildren then
        topicScroll:SetClipsChildren(true)
    end
    local topicContent = CreateFrame("Frame", nil, topicScroll)
    topicContent:SetSize(222, 240)
    topicScroll:SetScrollChild(topicContent)
    topicScroll:HookScript("OnSizeChanged", function(_, w)
        if topicContent and (w or 0) > 20 then
            topicContent:SetWidth(w)
        end
    end)
    local noTopicsFs = topicContent:CreateFontString(nil, "OVERLAY", FontObj("caption"))
    noTopicsFs:SetPoint("TOPLEFT", topicContent, "TOPLEFT", 6, -12)
    noTopicsFs:SetPoint("RIGHT", topicContent, "RIGHT", -6, 0)
    noTopicsFs:SetJustifyH("LEFT")
    noTopicsFs:SetWordWrap(true)
    noTopicsFs:Hide()
    win.noTopicsFs = noTopicsFs
    win.topicScroll = topicScroll
    win.topicContent = topicContent
end

local function BuildAskDock(win, Theme)
    local chatCard = win.chatCard

    local askDock = CreateFrame("Frame", nil, chatCard, "BackdropTemplate")
    askDock:SetPoint("BOTTOMLEFT", chatCard, "BOTTOMLEFT", 6, 6)
    askDock:SetPoint("BOTTOMRIGHT", chatCard, "BOTTOMRIGHT", -6, 6)
    askDock:SetHeight(86)
    win.askDock = askDock

    local composer = CreateFrame("Frame", nil, askDock)
    composer:SetHeight(28)
    composer:SetPoint("BOTTOMLEFT", askDock, "BOTTOMLEFT", 8, 6)
    composer:SetPoint("BOTTOMRIGHT", askDock, "BOTTOMRIGHT", -8, 6)
    win.composer = composer

    local askBtn = Theme:CreateButton(composer, 86, 24, G.UiStr("askBtn"), "primary")
    askBtn:SetPoint("RIGHT", composer, "RIGHT", 0, 0)
    win.askBtn = askBtn

    local askBox = Theme:CreateEditBox(composer, {
        height = 24,
        clearButton = true,
        placeholder = G.UiStr("askPlaceholder"),
        font = FontObj("caption"),
    })
    askBox:SetPoint("LEFT", composer, "LEFT", 0, 0)
    askBox:SetPoint("RIGHT", askBtn, "LEFT", -6, 0)
    askBox:HookScript("OnTextChanged", function(selfEd)
        UpdateLiveSuggestions(selfEd:GetText() or "")
    end)
    askBox:SetScript("OnEnterPressed", function(selfEd)
        local txt = selfEd:GetText() or ""
        selfEd:SetText("")
        selfEd:ClearFocus()
        if win.suggestBar then win.suggestBar:Hide() end
        GuideUI:AskQuestion(txt)
    end)
    askBox:SetScript("OnEscapePressed", function(selfEd)
        selfEd:ClearFocus()
        if win.suggestBar then win.suggestBar:Hide() end
    end)
    askBtn:SetScript("OnClick", function()
        local txt = askBox:GetText() or ""
        askBox:SetText("")
        askBox:ClearFocus()
        if win.suggestBar then win.suggestBar:Hide() end
        GuideUI:AskQuestion(txt)
    end)
    win.askBox = askBox

    local starterBar = CreateFrame("Frame", nil, askDock)
    starterBar:SetHeight(26)
    starterBar:SetPoint("BOTTOMLEFT", composer, "TOPLEFT", 0, 5)
    starterBar:SetPoint("BOTTOMRIGHT", composer, "TOPRIGHT", 0, 5)
    win.starterBar = starterBar

    local composerHelpBtn = Theme:CreateHelpButton(
        starterBar,
        G.UiStr("helpComposerTitle"),
        G.UiStr("helpComposerWhat"),
        G.UiStr("helpComposerHow"),
        16,
        { key = "guide_composer_help", target = askDock, hideAskButton = true }
    )
    composerHelpBtn:SetPoint("TOPRIGHT", starterBar, "TOPRIGHT", 0, -2)
    win.composerHelpBtn = composerHelpBtn

    local quickPickLbl = starterBar:CreateFontString(nil, "OVERLAY", FontObj("meta"))
    quickPickLbl:SetPoint("TOPLEFT", starterBar, "TOPLEFT", 0, -4)
    quickPickLbl:SetJustifyH("LEFT")
    win.quickPickLbl = quickPickLbl

    local starterFlow = CreateFrame("Frame", nil, starterBar)
    starterFlow:SetPoint("TOPLEFT", quickPickLbl, "TOPRIGHT", 6, 4)
    starterFlow:SetPoint("TOPRIGHT", composerHelpBtn, "TOPLEFT", -6, 2)
    starterFlow:SetPoint("BOTTOM", starterBar, "BOTTOM", 0, 0)
    starterFlow:SetWidth(420)
    win.starterFlow = starterFlow

    for i, tpId in ipairs(STARTER_TOPICS) do
        local tp = G.GetTopicById(tpId)
        if tp then
            local sb = Theme:CreateButton(starterFlow, 80, 21, "", "default")
            sb:SetScript("OnClick", function()
                GuideUI:SelectTopic(tp.id, false)
            end)
            starterBtns[i] = sb
        end
    end

    starterBar:HookScript("OnSizeChanged", function()
        local dockH = math.max(54, (starterBar:GetHeight() or 26) + (composer:GetHeight() or 28) + 17)
        askDock:SetHeight(dockH)
    end)
    starterFlow:HookScript("OnSizeChanged", function()
        ReflowStarterDock()
    end)

    local suggestBar = CreateFrame("Frame", nil, chatCard, "BackdropTemplate")
    suggestBar:SetHeight(26)
    suggestBar:SetPoint("BOTTOMLEFT", askDock, "TOPLEFT", 0, 2)
    suggestBar:SetPoint("BOTTOMRIGHT", askDock, "TOPRIGHT", 0, 2)
    suggestBar:Hide()
    win.suggestBar = suggestBar
    for i = 1, 3 do
        suggestBtns[i] = Theme:CreateButton(suggestBar, 90, 20, "", "default")
        suggestBtns[i]:Hide()
    end
end

local function BuildChromieDialogStage(win, Theme)
    local chatCard = CreateFrame("Frame", nil, win, "BackdropTemplate")
    chatCard:SetPoint("TOPLEFT", win.leftCol, "TOPRIGHT", 6, 0)
    chatCard:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -6, 6)
    win.chatCard = chatCard

    BuildAskDock(win, Theme)

    -- Tier 1: Top History Breadcrumb Ribbon
    local historyBar = CreateFrame("Frame", nil, chatCard, "BackdropTemplate")
    historyBar:SetHeight(28)
    historyBar:SetPoint("TOPLEFT", chatCard, "TOPLEFT", 6, -6)
    historyBar:SetPoint("TOPRIGHT", chatCard, "TOPRIGHT", -6, -6)
    win.historyBar = historyBar

    local prevHistBtn = Theme:CreateButton(historyBar, 64, 20, G.UiStr("prevHistory"), "default")
    prevHistBtn:SetPoint("LEFT", historyBar, "LEFT", 6, 0)
    prevHistBtn:SetScript("OnClick", function()
        if historyIdx > 1 then
            GuideUI:ShowHistoryIndex(historyIdx - 1)
        end
    end)
    win.prevHistBtn = prevHistBtn

    local nextHistBtn = Theme:CreateButton(historyBar, 64, 20, G.UiStr("nextHistory"), "default")
    nextHistBtn:SetPoint("LEFT", prevHistBtn, "RIGHT", 4, 0)
    nextHistBtn:SetScript("OnClick", function()
        if historyIdx < #history then
            GuideUI:ShowHistoryIndex(historyIdx + 1)
        end
    end)
    win.nextHistBtn = nextHistBtn

    local histPosFs = historyBar:CreateFontString(nil, "OVERLAY", FontObj("meta"))
    histPosFs:SetPoint("RIGHT", historyBar, "RIGHT", -8, 0)
    histPosFs:SetJustifyH("RIGHT")
    win.histPosFs = histPosFs

    local historyChipStrip = CreateFrame("Frame", nil, historyBar)
    historyChipStrip:SetHeight(22)
    historyChipStrip:SetPoint("LEFT", nextHistBtn, "RIGHT", 8, 0)
    historyChipStrip:SetPoint("RIGHT", histPosFs, "LEFT", -8, 0)
    if historyChipStrip.SetClipsChildren then
        historyChipStrip:SetClipsChildren(true)
    end
    historyChipStrip:HookScript("OnSizeChanged", SyncHistoryRibbon)
    win.historyChipStrip = historyChipStrip

    for i = 1, 5 do
        local hb = Theme:CreateButton(historyChipStrip, 72, 20, "", "default")
        hb:Hide()
        historyChipBtns[i] = hb
    end

    -- Tier 2: Authentic Chromie Medallion + Parchment Speech Bubble Stage
    local chromieStage = CreateFrame("Frame", nil, chatCard)
    chromieStage:SetPoint("TOPLEFT", historyBar, "BOTTOMLEFT", 2, -8)
    chromieStage:SetPoint("BOTTOMRIGHT", win.askDock, "TOPRIGHT", -2, 8)
    win.chromieStage = chromieStage

    local medallion = Theme:CreateChromiePortraitMedallion(chromieStage, {
        size = 86,
        showNamePill = true,
        interactive = true,
    })
    medallion:SetPoint("TOPLEFT", chromieStage, "TOPLEFT", 2, -6)
    win.medallion = medallion

    local comicBubble = CreateFrame("Frame", nil, chromieStage)
    comicBubble:SetPoint("TOPLEFT", medallion, "TOPRIGHT", 16, 4)
    comicBubble:SetPoint("BOTTOMRIGHT", chromieStage, "BOTTOMRIGHT", -2, 2)
    Theme:ApplyComicParchmentBubble(comicBubble, {
        radius = 18,
        ruledCount = 15,
        ruledStartY = 30,
        ruledSpacing = 24,
        ruledBottomMargin = 54,
        tailY = -44,
        showTail = true,
    })
    win.comicBubble = comicBubble

    local dialogHelpBtn = Theme:CreateHelpButton(
        comicBubble,
        G.UiStr("helpDialogTitle"),
        G.UiStr("helpDialogWhat"),
        G.UiStr("helpDialogHow"),
        16,
        { key = "guide_dialog_help", target = comicBubble, hideAskButton = true }
    )
    dialogHelpBtn:SetPoint("TOPRIGHT", comicBubble, "TOPRIGHT", -14, -12)
    comicBubble.dialogHelpBtn = dialogHelpBtn
    win.dialogHelpBtn = dialogHelpBtn

    local statusPill = CreateFrame("Frame", nil, comicBubble, "BackdropTemplate")
    statusPill:SetHeight(18)
    statusPill:SetPoint("RIGHT", dialogHelpBtn, "LEFT", -6, 0)
    if statusPill.SetBackdrop then
        statusPill:SetBackdrop({ bgFile = WHITE8X8, edgeFile = WHITE8X8, edgeSize = 1 })
    end
    local statusDot = statusPill:CreateTexture(nil, "ARTWORK")
    statusDot:SetSize(10, 10)
    statusDot:SetPoint("LEFT", statusPill, "LEFT", 6, 0)
    local statusFs = statusPill:CreateFontString(nil, "OVERLAY", FontObj("meta"))
    statusFs:SetPoint("LEFT", statusDot, "RIGHT", 4, 0)
    statusFs:SetShadowColor(0, 0, 0, 0)
    statusPill:Hide()
    comicBubble.statusPill = statusPill
    comicBubble.statusDot = statusDot
    comicBubble.statusFs = statusFs

    local headIcon = comicBubble:CreateTexture(nil, "ARTWORK")
    headIcon:SetSize(22, 22)
    headIcon:SetPoint("TOPLEFT", comicBubble, "TOPLEFT", 16, -12)
    headIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    comicBubble.headIcon = headIcon

    local titleFs = comicBubble:CreateFontString(nil, "OVERLAY", FontObj("heading"))
    titleFs:SetPoint("LEFT", headIcon, "RIGHT", 8, 0)
    titleFs:SetPoint("RIGHT", statusPill, "LEFT", -8, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)
    titleFs:SetShadowColor(0, 0, 0, 0)
    comicBubble.titleFs = titleFs

    local tagFs = comicBubble:CreateFontString(nil, "OVERLAY", FontObj("caption"))
    tagFs:SetPoint("TOPLEFT", comicBubble, "TOPLEFT", 16, -40)
    tagFs:SetPoint("RIGHT", comicBubble, "RIGHT", -16, 0)
    tagFs:SetJustifyH("LEFT")
    tagFs:SetWordWrap(false)
    tagFs:SetShadowColor(0, 0, 0, 0)
    comicBubble.tagFs = tagFs

    local actionDock = CreateFrame("Frame", nil, comicBubble)
    actionDock:SetHeight(36)
    actionDock:SetPoint("BOTTOMLEFT", comicBubble, "BOTTOMLEFT", 14, 10)
    actionDock:SetPoint("BOTTOMRIGHT", comicBubble, "BOTTOMRIGHT", -14, 10)
    win.actionDock = actionDock

    local actionFlow = CreateFrame("Frame", nil, actionDock)
    actionFlow:SetPoint("TOPLEFT", actionDock, "TOPLEFT", 2, -4)
    actionFlow:SetPoint("BOTTOMRIGHT", actionDock, "BOTTOMRIGHT", -2, 0)
    win.actionFlow = actionFlow

    local divider = comicBubble:CreateTexture(nil, "ARTWORK", nil, 2)
    divider:SetHeight(1)
    divider:SetPoint("BOTTOMLEFT", actionDock, "TOPLEFT", 2, 4)
    divider:SetPoint("BOTTOMRIGHT", actionDock, "TOPRIGHT", -2, 4)
    divider:SetTexture(WHITE8X8)
    divider:SetVertexColor(0.68, 0.57, 0.40, 0.90)
    comicBubble.divider = divider

    local bubbleScroll = CreateFrame("ScrollFrame", "SocialCentralGuideScroll", comicBubble, "UIPanelScrollFrameTemplate")
    bubbleScroll:SetPoint("TOPLEFT", comicBubble, "TOPLEFT", 16, -42)
    bubbleScroll:SetPoint("BOTTOMRIGHT", actionDock, "TOPRIGHT", -14, 6)
    if bubbleScroll.SetClipsChildren then
        bubbleScroll:SetClipsChildren(true)
    end
    local content = CreateFrame("Frame", nil, bubbleScroll)
    content:SetSize(420, 200)
    bubbleScroll:SetScrollChild(content)
    bubbleScroll:HookScript("OnSizeChanged", function(_, w)
        if content and (w or 0) > 40 then
            RenderActiveDialog(false)
        end
    end)

    local bodyFs = content:CreateFontString(nil, "OVERLAY", FontObj("body"))
    bodyFs:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -2)
    bodyFs:SetPoint("RIGHT", content, "RIGHT", -4, 0)
    bodyFs:SetJustifyH("LEFT")
    bodyFs:SetJustifyV("TOP")
    bodyFs:SetWordWrap(true)
    bodyFs:SetSpacing(4)
    bodyFs:SetShadowColor(0, 0, 0, 0)

    comicBubble.bubbleScroll = bubbleScroll
    comicBubble.content = content
    comicBubble.bodyFs = bodyFs
    win.bubbleScroll = bubbleScroll
end

local function EnsureGuideWindow()
    if frame then
        return frame
    end
    local Theme = GetTheme()
    if not Theme then
        return nil
    end

    local win = CreateFrame("Frame", "SocialCentralGuideFrame", UIParent, "BackdropTemplate")
    win:Hide()
    win:SetSize(864, 574)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 16)
    Theme:PrepareTopOverlayModal(win, 825)
    table.insert(UISpecialFrames, "SocialCentralGuideFrame")
    frame = win

    BuildHeader(win, Theme)
    BuildSidebar(win, Theme)
    BuildChromieDialogStage(win, Theme)

    Theme:MakeMovable(win, {
        key = "guideWindow",
        handles = {
            win.hdr,
            win.leftCol,
            win.chatCard,
            win.historyBar,
            win.chromieStage,
            win.comicBubble,
            win.askDock,
        },
    })

    win:HookScript("OnHide", function()
        openSpotToken = openSpotToken + 1
        DismissGuideHelpPopups()
        if win.suggestBar then win.suggestBar:Hide() end
        if win.askBox and win.askBox.ClearFocus then win.askBox:ClearFocus() end
        if win.filterBox and win.filterBox.ClearFocus then win.filterBox:ClearFocus() end
        if win.medallion and win.medallion.Clear then
            win.medallion:Clear()
        end
    end)

    if not themeRegistered and Theme.RegisterListener then
        themeRegistered = true
        Theme:RegisterListener(ApplyGuideTheme)
    end

    ApplyGuideTheme()
    return win
end

local function MaybeShowWelcomeAskSpotlight(win)
    local Theme = GetTheme()
    local scNs = G.GetMainNs()
    if not (win and win:IsShown() and Theme and Theme.ShowNpcGuide) then
        return
    end
    if IsInCombatNow() then
        return
    end
    if Theme.IsChromieAddonEnabled and not Theme:IsChromieAddonEnabled() then
        return
    end
    if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
        return
    end
    if scNs and scNs.IsAccountTutorialShown and scNs:IsAccountTutorialShown("guideAskTipDismissed") then
        return
    end
    if Theme.IsNpcGuideShown and Theme:IsNpcGuideShown() then
        return
    end
    Theme:ShowNpcGuide(BuildAskIntroSpec(win, false))
end

function GuideUI:Open(topicOrQuery)
    local win = EnsureGuideWindow()
    if not win then
        return nil
    end
    local Theme = GetTheme()
    if Theme and Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(win, 825)
    end
    if Theme and Theme.RestoreWindowPosition then
        Theme:RestoreWindowPosition(win, "guideWindow", false, { allowLockedRestore = true })
    end
    ApplyGuideTheme()

    if win.medallion and win.medallion.LoadModel then
        win.medallion:LoadModel()
    end

    win:Show()
    if win.Raise then win:Raise() end

    if #history == 0 then
        AppendEntry({
            role = "chromie",
            icon = CHROMIE_FALLBACK_ICON,
            title = G.UiStr("welcomeTitle"),
            summary = G.UiStr("welcomeBody"),
            related = { "quickstart", "quickreply", "commands", "windows" },
        }, false)
    end

    if type(topicOrQuery) == "string" and topicOrQuery ~= "" then
        local resolved = G.ResolveTopicHint(topicOrQuery)
        if resolved then
            if #history == 1 and history[1].topicId == nil and resolved.id == "overview" then
                GuideUI:SelectTopic("overview", true)
            else
                GuideUI:SelectTopic(resolved.id, false)
            end
        else
            GuideUI:AskQuestion(topicOrQuery)
        end
    else
        RenderActiveDialog(true)
    end

    openSpotToken = openSpotToken + 1
    local myToken = openSpotToken
    if C_Timer and C_Timer.After then
        C_Timer.After(0.10, function()
            if myToken == openSpotToken and frame == win and win:IsShown() then
                MaybeShowWelcomeAskSpotlight(win)
            end
        end)
    else
        MaybeShowWelcomeAskSpotlight(win)
    end
    return win
end

_G.SocialCentralGuideBridge = _G.SocialCentralGuideBridge or {}
_G.SocialCentralGuideBridge.ui = GuideUI

local pending = _G.SocialCentralGuideBridge.pendingTopic
if pending ~= nil then
    _G.SocialCentralGuideBridge.pendingTopic = nil
    GuideUI:Open(pending)
end
