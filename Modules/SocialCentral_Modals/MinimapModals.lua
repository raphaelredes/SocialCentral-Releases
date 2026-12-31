local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local Compat = ns.Compat
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local MinimapBtn = ns.MinimapBtn
local QuickReply = ns.QuickReply
if not (MinimapBtn and QuickReply and MinimapBtn._modalExt) then return end
local _ext = MinimapBtn._modalExt
local ICON_TEX = _ext.ICON_TEX
local QR_WHITE8X8 = _ext.QR_WHITE8X8
local MP_WHITE8X8 = _ext.MP_WHITE8X8

function MinimapBtn:_buildChatDesignPreviewImpl(preview, styleId)
    if not (preview and styleId) then return end
    local Theme = ns.Theme
    local specBorder = { bgFile = QR_WHITE8X8, edgeFile = QR_WHITE8X8, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
    local specFlat = { bgFile = QR_WHITE8X8 }

    if styleId == "official" then
        local scenic = preview:CreateTexture(nil, "BACKGROUND", nil, -6)
        scenic:SetAllPoints()
        if Theme and Theme.ApplySafeGradient then
            Theme:ApplySafeGradient(scenic, "VERTICAL", 0.09, 0.13, 0.10, 1.0, 0.17, 0.22, 0.19, 1.0)
        else
            scenic:SetTexture(QR_WHITE8X8)
            scenic:SetVertexColor(0.12, 0.16, 0.14, 1.0)
        end

        local ridge = preview:CreateTexture(nil, "BACKGROUND", nil, -5)
        ridge:SetPoint("BOTTOMLEFT", 0, 0)
        ridge:SetPoint("BOTTOMRIGHT", 0, 0)
        ridge:SetHeight(56)
        ridge:SetTexture(QR_WHITE8X8)
        ridge:SetVertexColor(0.24, 0.19, 0.12, 0.55)

        local sunMist = preview:CreateTexture(nil, "BACKGROUND", nil, -4)
        sunMist:SetSize(112, 44)
        sunMist:SetPoint("TOPRIGHT", -8, -28)
        sunMist:SetTexture(QR_WHITE8X8)
        sunMist:SetVertexColor(0.25, 0.34, 0.32, 0.28)

        preview:SetBackdrop(specBorder)
        preview:SetBackdropColor(0.05, 0.06, 0.07, 0.10)
        preview:SetBackdropBorderColor(0.46, 0.39, 0.24, 0.85)

        local scrim = preview:CreateTexture(nil, "BORDER", nil, -3)
        scrim:SetPoint("TOPLEFT", 4, -22)
        scrim:SetPoint("BOTTOMRIGHT", -4, 4)
        scrim:SetTexture(QR_WHITE8X8)
        scrim:SetVertexColor(0.04, 0.04, 0.05, 0.36)

        local function MakeMiniTab(labelText, xOff, isAct)
            local tb = CreateFrame("Frame", nil, preview)
            tb:SetPoint("TOPLEFT", preview, "TOPLEFT", xOff, -4)
            local fill = tb:CreateTexture(nil, "BACKGROUND")
            fill:SetPoint("TOPLEFT", 1, -1)
            fill:SetPoint("BOTTOMRIGHT", -1, 0)
            fill:SetTexture(QR_WHITE8X8)
            fill:SetVertexColor(isAct and 0.12 or 0.05, isAct and 0.10 or 0.05, isAct and 0.07 or 0.06, isAct and 0.54 or 0.26)
            local rTop = tb:CreateTexture(nil, "BORDER")
            rTop:SetPoint("TOPLEFT", 1, 0); rTop:SetPoint("TOPRIGHT", -1, 0); rTop:SetHeight(1)
            rTop:SetTexture(QR_WHITE8X8)
            rTop:SetVertexColor(isAct and 0.90 or 0.42, isAct and 0.74 or 0.35, isAct and 0.34 or 0.22, isAct and 0.95 or 0.50)
            local rL = tb:CreateTexture(nil, "BORDER")
            rL:SetPoint("TOPLEFT", 0, -1); rL:SetPoint("BOTTOMLEFT", 0, 0); rL:SetWidth(1)
            rL:SetTexture(QR_WHITE8X8)
            rL:SetVertexColor(isAct and 0.80 or 0.36, isAct and 0.66 or 0.30, isAct and 0.30 or 0.18, isAct and 0.90 or 0.44)
            local rR = tb:CreateTexture(nil, "BORDER")
            rR:SetPoint("TOPRIGHT", 0, -1); rR:SetPoint("BOTTOMRIGHT", 0, 0); rR:SetWidth(1)
            rR:SetTexture(QR_WHITE8X8)
            rR:SetVertexColor(isAct and 0.80 or 0.36, isAct and 0.66 or 0.30, isAct and 0.30 or 0.18, isAct and 0.90 or 0.44)
            local fs = tb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetPoint("CENTER", 0, 0)
            fs:SetWordWrap(false)
            fs:SetText(labelText)
            if isAct then
                fs:SetTextColor(1.0, 0.88, 0.56)
            else
                fs:SetTextColor(0.68, 0.70, 0.74)
            end
            fs:SetShadowOffset(1, -1)
            tb.label = fs
            local rawW = (Theme and Theme.MeasureTextWidth) and Theme:MeasureTextWidth(tb) or (fs:GetStringWidth() or 0)
            local wPx = math.max(38, math.min(68, math.ceil((rawW or 0) + 12)))
            tb:SetSize(wPx, 18)
            fs:SetWidth(wPx - 4)
            return tb, wPx
        end

        local tGen, wGen = MakeMiniTab(L["General"], 6, true)
        local _, wParty = MakeMiniTab(L["Party"], 6 + wGen + 3, false)
        MakeMiniTab(L["Guild"], 6 + wGen + 3 + wParty + 3, false)

        local rIcons = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rIcons:SetPoint("TOPRIGHT", -7, -6)
        rIcons:SetText("|cffdbd0a4+  ...  ?  ×|r")

        local seamR = preview:CreateTexture(nil, "BORDER")
        seamR:SetPoint("TOPLEFT", tGen, "BOTTOMRIGHT", 0, 0)
        seamR:SetPoint("RIGHT", preview, "RIGHT", -4, 0)
        seamR:SetHeight(1)
        seamR:SetTexture(QR_WHITE8X8)
        seamR:SetVertexColor(0.66, 0.54, 0.28, 0.74)

        local l1 = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l1:SetPoint("TOPLEFT", 10, -32); l1:SetPoint("TOPRIGHT", -10, -32)
        l1:SetJustifyH("LEFT"); l1:SetWordWrap(false); l1:SetShadowOffset(1, -1)
        l1:SetText("|cffffdf85[1] Kael:|r LFM ZF heal")

        local l2 = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l2:SetPoint("TOPLEFT", 10, -52); l2:SetPoint("TOPRIGHT", -10, -52)
        l2:SetJustifyH("LEFT"); l2:SetWordWrap(false); l2:SetShadowOffset(1, -1)
        l2:SetText("|cffaaaaff[P] Lina:|r Ready!")

        local l3 = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l3:SetPoint("TOPLEFT", 10, -72); l3:SetPoint("TOPRIGHT", -10, -72)
        l3:SetJustifyH("LEFT"); l3:SetWordWrap(false); l3:SetShadowOffset(1, -1)
        l3:SetText("|cff40ff40[G] Tark:|r Buff up!")

        local compSep = preview:CreateTexture(nil, "BORDER")
        compSep:SetPoint("BOTTOMLEFT", 8, 25); compSep:SetPoint("BOTTOMRIGHT", -8, 25); compSep:SetHeight(1)
        compSep:SetTexture(QR_WHITE8X8)
        compSep:SetVertexColor(0.56, 0.46, 0.24, 0.44)

        local compFs = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        compFs:SetPoint("BOTTOMLEFT", 10, 9); compFs:SetPoint("BOTTOMRIGHT", -10, 9)
        compFs:SetJustifyH("LEFT"); compFs:SetWordWrap(false); compFs:SetShadowOffset(1, -1)
        compFs:SetText("|cffffe699" .. L["Say"] .. ":|r |cff8f99a8...|r")
    elseif styleId == "compact" then
        preview:SetBackdrop(specBorder)
        preview:SetBackdropColor(0.08, 0.10, 0.14, 0.98)
        preview:SetBackdropBorderColor(0.28, 0.40, 0.56, 0.95)

        local hdr = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        hdr:SetPoint("TOPLEFT", 1, -1); hdr:SetPoint("TOPRIGHT", -1, -1); hdr:SetHeight(24)
        hdr:SetBackdrop(specFlat)
        hdr:SetBackdropColor(0.13, 0.16, 0.22, 1.0)
        local hdrLine = hdr:CreateTexture(nil, "BORDER")
        hdrLine:SetPoint("BOTTOMLEFT", 0, 0); hdrLine:SetPoint("BOTTOMRIGHT", 0, 0); hdrLine:SetHeight(1)
        hdrLine:SetTexture(QR_WHITE8X8); hdrLine:SetVertexColor(0.28, 0.40, 0.56, 0.78)
        local dot = hdr:CreateTexture(nil, "ARTWORK")
        dot:SetSize(7, 7); dot:SetPoint("LEFT", 8, 0); dot:SetTexture(QR_WHITE8X8); dot:SetVertexColor(0.28, 0.85, 0.52, 1.0)
        local hTitle = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hTitle:SetPoint("LEFT", dot, "RIGHT", 6, 0); hTitle:SetText(L["General"]); hTitle:SetTextColor(0.95, 0.96, 0.98)
        local hAct = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hAct:SetPoint("RIGHT", -8, 0); hAct:SetText("|cff8898ad...  X|r")

        local chip1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        chip1:SetPoint("TOPLEFT", 7, -28)
        chip1:SetBackdrop(specBorder); chip1:SetBackdropColor(0.16, 0.36, 0.58, 0.96); chip1:SetBackdropBorderColor(0.36, 0.72, 1.0, 0.96)
        local c1t = chip1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); c1t:SetPoint("CENTER"); c1t:SetWordWrap(false); c1t:SetText(L["General"])
        chip1.label = c1t
        local wC1 = math.max(46, math.min(72, math.ceil(((Theme and Theme.MeasureTextWidth) and Theme:MeasureTextWidth(chip1) or (c1t:GetStringWidth() or 36)) + 14)))
        chip1:SetSize(wC1, 16)

        local chip2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        chip2:SetPoint("LEFT", chip1, "RIGHT", 4, 0)
        chip2:SetBackdrop(specBorder); chip2:SetBackdropColor(0.11, 0.13, 0.18, 0.96); chip2:SetBackdropBorderColor(0.22, 0.28, 0.38, 0.9)
        local c2t = chip2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); c2t:SetPoint("CENTER"); c2t:SetWordWrap(false); c2t:SetText(L["Party"]); c2t:SetTextColor(0.72, 0.78, 0.86)
        chip2.label = c2t
        local wC2 = math.max(44, math.min(68, math.ceil(((Theme and Theme.MeasureTextWidth) and Theme:MeasureTextWidth(chip2) or (c2t:GetStringWidth() or 32)) + 14)))
        chip2:SetSize(wC2, 16)

        local r1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        r1:SetPoint("TOPLEFT", 7, -49); r1:SetPoint("TOPRIGHT", -7, -49); r1:SetHeight(19)
        r1:SetBackdrop(specFlat); r1:SetBackdropColor(0.12, 0.15, 0.21, 0.72)
        local t1 = r1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t1:SetPoint("LEFT", 5, 0); t1:SetPoint("RIGHT", -5, 0); t1:SetJustifyH("LEFT"); t1:SetWordWrap(false)
        t1:SetText("|cff7e8b9b20:41|r |cffffdf85Kael:|r LFM Heal")

        local t2 = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t2:SetPoint("TOPLEFT", 12, -73); t2:SetPoint("TOPRIGHT", -12, -73); t2:SetJustifyH("LEFT"); t2:SetWordWrap(false)
        t2:SetText("|cff7e8b9b20:41|r |cffaaaaffLina:|r Ready!")

        local r3 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        r3:SetPoint("TOPLEFT", 7, -92); r3:SetPoint("TOPRIGHT", -7, -92); r3:SetHeight(19)
        r3:SetBackdrop(specFlat); r3:SetBackdropColor(0.12, 0.15, 0.21, 0.72)
        local t3 = r3:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t3:SetPoint("LEFT", 5, 0); t3:SetPoint("RIGHT", -5, 0); t3:SetJustifyH("LEFT"); t3:SetWordWrap(false)
        t3:SetText("|cff7e8b9b20:42|r |cff40ff40Tark:|r On way!")

        local inp = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        inp:SetPoint("BOTTOMLEFT", 7, 7); inp:SetPoint("BOTTOMRIGHT", -7, 7); inp:SetHeight(22)
        inp:SetBackdrop(specBorder); inp:SetBackdropColor(0.05, 0.06, 0.09, 1.0); inp:SetBackdropBorderColor(0.24, 0.34, 0.46, 0.95)
        local inpFs = inp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        inpFs:SetPoint("LEFT", 6, 0); inpFs:SetText("|cffffe699" .. L["Say"] .. ":|r |cff7f8a98...|r")
    else
        preview:SetBackdrop(specBorder)
        preview:SetBackdropColor(0.08, 0.09, 0.12, 0.98)
        preview:SetBackdropBorderColor(0.46, 0.38, 0.22, 0.95)

        local hdr = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        hdr:SetPoint("TOPLEFT", 1, -1); hdr:SetPoint("TOPRIGHT", -1, -1); hdr:SetHeight(24)
        hdr:SetBackdrop(specFlat)
        hdr:SetBackdropColor(0.13, 0.14, 0.18, 1.0)
        local hdrLine = hdr:CreateTexture(nil, "BORDER")
        hdrLine:SetPoint("BOTTOMLEFT", 0, 0); hdrLine:SetPoint("BOTTOMRIGHT", 0, 0); hdrLine:SetHeight(1)
        hdrLine:SetTexture(QR_WHITE8X8); hdrLine:SetVertexColor(0.46, 0.38, 0.22, 0.75)
        local dot = hdr:CreateTexture(nil, "ARTWORK")
        dot:SetSize(7, 7); dot:SetPoint("LEFT", 8, 0); dot:SetTexture(QR_WHITE8X8); dot:SetVertexColor(0.30, 0.90, 0.46, 1.0)
        local hTitle = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hTitle:SetPoint("LEFT", dot, "RIGHT", 6, 0); hTitle:SetText("Lina"); hTitle:SetTextColor(0.76, 0.80, 1.0)
        local hAct = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hAct:SetPoint("RIGHT", -8, 0); hAct:SetText("|cff9898a8...  X|r")

        local chip1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        chip1:SetSize(50, 16); chip1:SetPoint("TOPLEFT", 7, -28)
        chip1:SetBackdrop(specBorder); chip1:SetBackdropColor(0.11, 0.12, 0.16, 0.96); chip1:SetBackdropBorderColor(0.24, 0.26, 0.32, 0.9)
        local c1t = chip1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); c1t:SetPoint("CENTER"); c1t:SetText(L["General"]); c1t:SetTextColor(0.72, 0.76, 0.84)

        local chip2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        chip2:SetSize(44, 16); chip2:SetPoint("LEFT", chip1, "RIGHT", 4, 0)
        chip2:SetBackdrop(specBorder); chip2:SetBackdropColor(0.38, 0.28, 0.10, 0.96); chip2:SetBackdropBorderColor(0.92, 0.76, 0.32, 0.98)
        local c2t = chip2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); c2t:SetPoint("CENTER"); c2t:SetText("Lina"); c2t:SetTextColor(1.0, 0.92, 0.65)

        local b1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        b1:SetSize(144, 28); b1:SetPoint("TOPLEFT", 8, -49)
        b1:SetBackdrop(specBorder); b1:SetBackdropColor(0.14, 0.18, 0.25, 0.98); b1:SetBackdropBorderColor(0.30, 0.42, 0.58, 0.95)
        local b1t = b1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b1t:SetPoint("LEFT", 7, 0); b1t:SetText("|cffd2e0f5Ready for dungeon?|r")

        local b2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        b2:SetSize(134, 28); b2:SetPoint("TOPRIGHT", -8, -83)
        b2:SetBackdrop(specBorder); b2:SetBackdropColor(0.16, 0.32, 0.48, 0.98); b2:SetBackdropBorderColor(0.35, 0.68, 0.96, 0.95)
        local b2t = b2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b2t:SetPoint("RIGHT", -7, 0); b2t:SetText("|cffffffffYes, on my way!|r")

        local inp = CreateFrame("Frame", nil, preview, "BackdropTemplate")
        inp:SetPoint("BOTTOMLEFT", 7, 7); inp:SetPoint("BOTTOMRIGHT", -7, 7); inp:SetHeight(22)
        inp:SetBackdrop(specBorder); inp:SetBackdropColor(0.05, 0.055, 0.08, 1.0); inp:SetBackdropBorderColor(0.42, 0.35, 0.20, 0.95)
        local inpFs = inp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        inpFs:SetPoint("LEFT", 6, 0); inpFs:SetText("|cffff80ff" .. L["Whisper"] .. ":|r |cff8890a0...|r")
    end
end

function MinimapBtn:_showChatDesignPromptImpl(opts)
    local Theme = ns.Theme
    if not Theme then return end
    local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight())
        or (GetScreenHeight and GetScreenHeight())
        or 768
    local modalW = 808
    local modalH = math.min(454, math.max(410, math.floor(screenH - 60)))

    if not self._chatDesignPromptFrame then
        local mf = CreateFrame("Frame", "SocialCentralChatDesignPicker", UIParent, "BackdropTemplate")
        mf:Hide()
        mf._scBlizzHeaderH = 36
        mf:SetSize(modalW, modalH)
        mf:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        mf:SetClampedToScreen(true)
        Theme:PrepareTopOverlayModal(mf, 865)
        table.insert(UISpecialFrames, "SocialCentralChatDesignPicker")

        local hdr = CreateFrame("Frame", nil, mf)
        hdr:SetPoint("TOPLEFT", 16, -12)
        hdr:SetPoint("TOPRIGHT", -14, -12)
        hdr:SetHeight(24)

        local hIco = hdr:CreateTexture(nil, "ARTWORK")
        hIco:SetSize(18, 18)
        hIco:SetPoint("LEFT", hdr, "LEFT", 0, 0)
        hIco:SetTexture(ICON_TEX)

        local closeBtn = Theme:CreateCloseButton(hdr, { size = 22 })
        closeBtn:SetPoint("RIGHT", hdr, "RIGHT", 2, 0)

        local helpBtn = Theme:CreateHelpButton(
            hdr,
            L["Help: SC Chat Design Picker"],
            L["Lets you choose how SocialCentral Chat looks (Official WoW Minimalist, Inline Modern, or Speech Bubbles) before switching over from Official WoW Chat."],
            L["Click any preview card to select a design, check 'Remember my choice' to skip this prompt when switching between Official Chat and SC Chat later, and click 'Activate SC Chat' (or double-click a card). You can switch styles anytime in '...' -> Chat Design or Settings."],
            20,
            { target = mf }
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)

        local titleFs = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        titleFs:SetPoint("LEFT", hIco, "RIGHT", 8, 0)
        titleFs:SetPoint("RIGHT", helpBtn, "LEFT", -8, 0)
        titleFs:SetJustifyH("LEFT")
        titleFs:SetWordWrap(false)
        titleFs:SetText("SocialCentral — " .. L["Choose Your SC Chat Design"])

        Theme:MakeMovable(mf, { key = "chat_design_picker", skipAutoRestore = true, handles = { hdr, mf } })
        mf:HookScript("OnHide", function()
            if ns.Settings and ns.Settings.Refresh then
                ns.Settings:Refresh()
            end
        end)

        local subFs = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        subFs:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 2, -6)
        subFs:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", -2, -6)
        subFs:SetJustifyH("LEFT")
        subFs:SetWordWrap(true)
        subFs:SetText(L["Pick a design card below to select it, optionally check 'Remember my choice', then click 'Activate SC Chat' (or double-click a card)."])

        local designSpecs = {
            {
                id = "official",
                title = L["Official WoW (Minimalist)"],
                desc = L["Translucent WoW glass, rounded top folder tabs, classic chat lines & 5s idle fade."],
                recommended = true,
                xOff = 20,
            },
            {
                id = "compact",
                title = L["Inline Modern"],
                desc = L["Opaque sleek panel with full header controls, timestamps, and crisp inline messages."],
                recommended = false,
                xOff = 281,
            },
            {
                id = "bubbles",
                title = L["Speech Bubbles"],
                desc = L["Messenger style with rounded incoming/outgoing speech bubbles and full header controls."],
                recommended = false,
                xOff = 542,
            },
        }

        local function CommitSelection()
            local chosenStyle = mf._selectedDesign or "official"
            local remember = (mf._rememberCb and mf._rememberCb.GetChecked and mf._rememberCb:GetChecked() == true) or false
            local silent = mf._silentPrint
            if ns.Theme and ns.Theme.SetChatVisualStyle then
                ns.Theme:SetChatVisualStyle(chosenStyle)
            elseif ns.db and ns.db.settings then
                ns.db.settings.chatVisualStyle = chosenStyle
            end
            MinimapBtn:SetChatDesignRemembered(remember)
            mf._fromChatModePrompt = false
            mf:Hide()
            MinimapBtn:SetChatUiMode("addon", silent, { skipDesignPrompt = true })
        end

        local function SyncCardSelection()
            local pal = Theme:GetPalette()
            local palKey = (pal and pal.key) or "dark"
            local actBr = (pal and (pal.accentBorder or pal.accent)) or { 0.94, 0.78, 0.24, 1.0 }
            local defBr = (pal and pal.surfaceBorder) or { 0.32, 0.34, 0.38, 0.9 }
            for _, c in ipairs(mf._cards or {}) do
                local isSel = (c._designId == mf._selectedDesign)
                if c._lastPalKey ~= palKey then
                    c._lastPalKey = palKey
                    Theme:ApplyBackdrop(c, "inset", pal)
                end
                if c._hovered and not isSel then
                    c:SetBackdropBorderColor(actBr[1], actBr[2], actBr[3], 0.75)
                elseif isSel then
                    c:SetBackdropBorderColor(actBr[1], actBr[2], actBr[3], 1.0)
                else
                    c:SetBackdropBorderColor(defBr[1], defBr[2], defBr[3], defBr[4] or 0.9)
                end
                if c._selRibbon then
                    c._selRibbon:SetShown(isSel)
                end
                if c._ctaBtn then
                    Theme:SetButtonText(c._ctaBtn, isSel and L["Selected"] or L["Select"])
                    Theme:StyleButton(c._ctaBtn, isSel and "primary" or "default")
                end
                if c._badgeFs then
                    if isSel then
                        c._badgeFs:SetText(L["Selected"])
                        c._badgeFs:SetTextColor(1.0, 0.85, 0.28)
                        c._badgeFs:Show()
                    elseif c._isRecommended then
                        c._badgeFs:SetText(L["Recommended"])
                        c._badgeFs:SetTextColor(0.45, 0.92, 0.56)
                        c._badgeFs:Show()
                    else
                        c._badgeFs:SetText("")
                        c._badgeFs:Hide()
                    end
                end
            end
        end
        mf._syncCardSelection = SyncCardSelection

        local cards = {}
        for _, sp in ipairs(designSpecs) do
            local card = CreateFrame("Frame", nil, mf, "BackdropTemplate")
            card:SetSize(246, 282)
            card:SetPoint("TOPLEFT", mf, "TOPLEFT", sp.xOff, -82)
            card:EnableMouse(true)
            card:SetBackdrop(nil)
            card._designId = sp.id
            card._isRecommended = sp.recommended == true
            card._scNoBlizzChrome = true
            Theme:ApplyBackdrop(card, "inset")

            local selRibbon = card:CreateTexture(nil, "BACKGROUND", nil, -4)
            selRibbon:SetPoint("TOPLEFT", 2, -2)
            selRibbon:SetPoint("TOPRIGHT", -2, -2)
            selRibbon:SetHeight(48)
            Theme:ApplySafeGradient(selRibbon, "VERTICAL", 0, 0, 0, 0, 0.88, 0.72, 0.24, 0.22)
            selRibbon:Hide()
            card._selRibbon = selRibbon

            local cTitle = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            cTitle:SetPoint("TOPLEFT", 10, -9)
            cTitle:SetPoint("TOPRIGHT", -10, -9)
            cTitle:SetJustifyH("LEFT")
            cTitle:SetWordWrap(false)
            cTitle:SetText(sp.title)
            card._titleFs = cTitle

            local badgeFs = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            badgeFs:SetPoint("TOPLEFT", 10, -24)
            badgeFs:SetPoint("TOPRIGHT", -10, -24)
            badgeFs:SetJustifyH("LEFT")
            badgeFs:SetWordWrap(false)
            card._badgeFs = badgeFs

            local preview = CreateFrame("Frame", nil, card, "BackdropTemplate")
            preview:SetPoint("TOPLEFT", 10, -40)
            preview:SetPoint("TOPRIGHT", -10, -40)
            preview:SetHeight(146)
            self:_BuildChatDesignPreview(preview, sp.id)
            card._preview = preview

            local descFs = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            descFs:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 2, -8)
            descFs:SetPoint("TOPRIGHT", preview, "BOTTOMRIGHT", -2, -8)
            descFs:SetJustifyH("LEFT")
            descFs:SetWordWrap(true)
            descFs:SetText(sp.desc)
            descFs:SetTextColor(0.80, 0.84, 0.90)
            card._descFs = descFs

            local ctaBtn = Theme:CreateButton(card, 180, 24, L["Select"], "default")
            ctaBtn:SetPoint("BOTTOMLEFT", 10, 10)
            ctaBtn:SetPoint("BOTTOMRIGHT", -10, 10)
            card._ctaBtn = ctaBtn

            local function OnCardSelect()
                local now = (GetTime and GetTime()) or 0
                local isDouble = (mf._selectedDesign == sp.id) and card._lastClickAt and ((now - card._lastClickAt) < 0.38)
                card._lastClickAt = now
                mf._selectedDesign = sp.id
                SyncCardSelection()
                if isDouble then
                    CommitSelection()
                end
            end

            card:SetScript("OnEnter", function(selfCard)
                selfCard._hovered = true
                SyncCardSelection()
            end)
            card:SetScript("OnLeave", function(selfCard)
                selfCard._hovered = false
                SyncCardSelection()
            end)
            card:SetScript("OnMouseUp", function(_, btnName)
                if btnName == "LeftButton" then
                    OnCardSelect()
                end
            end)
            ctaBtn:SetScript("OnEnter", function()
                card._hovered = true
                SyncCardSelection()
            end)
            ctaBtn:SetScript("OnLeave", function()
                card._hovered = false
                SyncCardSelection()
            end)
            ctaBtn:SetScript("OnClick", OnCardSelect)

            cards[#cards + 1] = card
        end
        mf._cards = cards

        local sepLine = mf:CreateTexture(nil, "BORDER")
        sepLine:SetPoint("BOTTOMLEFT", 18, 72)
        sepLine:SetPoint("BOTTOMRIGHT", -18, 72)
        sepLine:SetHeight(1)
        sepLine:SetTexture(QR_WHITE8X8)
        sepLine:SetVertexColor(0.45, 0.42, 0.34, 0.55)
        mf._sepLine = sepLine

        local cb = CreateFrame("CheckButton", nil, mf, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("BOTTOMLEFT", mf, "BOTTOMLEFT", 20, 24)
        cb:SetHitRectInsets(0, -430, -4, -4)
        local cbLbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cbLbl:SetPoint("LEFT", cb, "RIGHT", 6, 0)
        cbLbl:SetWidth(430)
        cbLbl:SetJustifyH("LEFT")
        cbLbl:SetWordWrap(true)
        cbLbl:SetText(L["Remember my choice (don't ask again when switching back from Official Chat)"])
        cb._lbl = cbLbl
        cb:SetScript("OnEnter", function(selfCb)
            if GameTooltip then
                GameTooltip:SetOwner(selfCb, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(L["Remember SC Chat Design"], 1.0, 0.85, 0.25, true)
                GameTooltip:AddLine(L["Check this to remember your chosen design and skip this prompt if you return to Official WoW Chat and switch back to SocialCentral Chat later.\nYou can change this anytime in Settings -> General & Tools or '...' -> Chat Design."], 0.90, 0.93, 0.96, true)
                GameTooltip:Show()
            end
        end)
        cb:SetScript("OnLeave", function(selfCb)
            if GameTooltip and GameTooltip:IsOwned(selfCb) then GameTooltip:Hide() end
        end)
        mf._rememberCb = cb

        local btnConfirm = Theme:CreateButton(mf, 168, 26, L["Activate SC Chat"], "primary")
        Theme:AutoFitButton(btnConfirm, 132, 18, 224)
        btnConfirm:SetPoint("BOTTOMRIGHT", mf, "BOTTOMRIGHT", -20, 22)
        btnConfirm:SetScript("OnClick", CommitSelection)
        mf.btnConfirm = btnConfirm

        local btnCancel = Theme:CreateButton(mf, 110, 26, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 86, 16, 150)
        btnCancel:SetPoint("RIGHT", btnConfirm, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function()
            local fromPrompt = mf._fromChatModePrompt == true
            mf._fromChatModePrompt = false
            mf:Hide()
            if fromPrompt then
                MinimapBtn:ShowChatModePrompt(true)
            elseif ns.Settings and ns.Settings.Refresh then
                ns.Settings:Refresh()
            end
        end)
        mf.btnCancel = btnCancel

        closeBtn:SetScript("OnClick", function()
            mf._fromChatModePrompt = false
            mf:Hide()
            if ns.Settings and ns.Settings.Refresh then
                ns.Settings:Refresh()
            end
        end)

        mf.closeBtn = closeBtn
        mf.helpBtn = helpBtn
        if Theme.RegisterListener and not mf._scThemeHooked then
            mf._scThemeHooked = true
            Theme:RegisterListener(function()
                if mf and mf:IsShown() then
                    local pal = Theme:GetPalette()
                    if mf._solidOpaqueBg and pal then
                        local bg = pal.windowBg or { 0.08, 0.08, 0.09, 1.0 }
                        mf._solidOpaqueBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
                    end
                    Theme:ApplyBackdrop(mf, "window", pal)
                    if mf.btnConfirm then Theme:StyleButton(mf.btnConfirm, "primary") end
                    if mf.btnCancel then Theme:StyleButton(mf.btnCancel, "default") end
                    if mf.closeBtn then Theme:StyleButton(mf.closeBtn, "default") end
                    if mf.helpBtn and mf.helpBtn.RefreshTheme then mf.helpBtn:RefreshTheme() end
                    if mf._syncCardSelection then mf._syncCardSelection() end
                end
            end)
        end
        self._chatDesignPromptFrame = mf
    end

    local dFrame = self._chatDesignPromptFrame
    dFrame:SetSize(modalW, modalH)
    dFrame._silentPrint = opts and opts.silentPrint
    dFrame._fromChatModePrompt = (opts and opts.fromChatModePrompt == true)
    dFrame._selectedDesign = (Theme.GetChatVisualStyle and Theme:GetChatVisualStyle()) or "official"
    if dFrame._rememberCb and dFrame._rememberCb.SetChecked then
        dFrame._rememberCb:SetChecked(self:IsChatDesignRemembered())
    end
    if dFrame.btnCancel then
        Theme:SetButtonText(dFrame.btnCancel, dFrame._fromChatModePrompt and L["Back"] or L["Cancel"])
        Theme:AutoFitButton(dFrame.btnCancel, 86, 16, 150)
    end
    if dFrame.btnConfirm then
        Theme:AutoFitButton(dFrame.btnConfirm, 132, 18, 224)
    end

    Theme:PrepareTopOverlayModal(dFrame, 865)
    local p = Theme:GetPalette()
    if dFrame._solidOpaqueBg and p then
        local bg = p.windowBg or { 0.08, 0.08, 0.09, 1.0 }
        dFrame._solidOpaqueBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
    end
    Theme:ApplyBackdrop(dFrame, "window", p)
    if dFrame.btnConfirm then Theme:StyleButton(dFrame.btnConfirm, "primary") end
    if dFrame.btnCancel then Theme:StyleButton(dFrame.btnCancel, "default") end
    if dFrame.closeBtn then Theme:StyleButton(dFrame.closeBtn, "default") end
    if dFrame.helpBtn and dFrame.helpBtn.RefreshTheme then dFrame.helpBtn:RefreshTheme() end
    if dFrame._syncCardSelection then dFrame._syncCardSelection() end
    if Theme.SyncSubtreeLayers then Theme:SyncSubtreeLayers(dFrame, 8) end
    dFrame:ClearAllPoints()
    dFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    dFrame:Show()
    if dFrame.Raise then dFrame:Raise() end
end

function QuickReply:_reflowCombatLogBarsImpl(pop)
    pop = pop or self._combatLogFrame
    if not (pop and ns.Theme and ns.Theme.FlowButtonGroup) then
        return
    end
    local logTab = (pop._logTab == "addons") and "addons" or "combat"
    if pop.modeBar and pop._modeOrder then
        for _, tb in ipairs(pop._modeOrder) do
            ns.Theme:AutoFitButton(tb, 86, 14, 188)
        end
        local mh = ns.Theme:FlowButtonGroup(pop.modeBar, pop._modeOrder, 5, 4, 0)
        pop.modeBar:SetHeight(math.max(22, mh))
    end
    local activeHolder = (logTab == "addons" and pop._addonsFilterHolder) or pop._combatFilterHolder
    local activeOrder = (logTab == "addons" and pop._addonsFilterOrder) or pop._combatFilterOrder
    if pop.filterBar and activeHolder and activeOrder then
        for _, fb in ipairs(activeOrder) do
            ns.Theme:AutoFitButton(fb, 46, 14, 168)
        end
        local fh = ns.Theme:FlowButtonGroup(activeHolder, activeOrder, 4, 4, 0)
        pop.filterBar:SetHeight(math.max(22, fh))
    end
end

function QuickReply:_refreshCombatLogFrameImpl()
    local pop = self._combatLogFrame
    if not (pop and pop:IsShown() and pop.msgFrame) then
        return
    end
    local logTab = (pop._logTab == "addons") and "addons" or "combat"
    local isAddons = (logTab == "addons")
    if pop.icon then
        local icoPath = isAddons and "Interface\\Icons\\INV_Misc_Gear_01" or "Interface\\Icons\\Ability_DualWield"
        pop.icon:SetTexture(icoPath)
        pop.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if pop.title then
        pop.title:SetText(isAddons and L["Addons & Errors"] or L["Combat Log"])
    end
    if ns.Theme and (ns.Theme.GetAddonChatFontSpec or ns.Theme.GetOfficialChatFontSpec) then
        local cPath, cSize, cFlags
        if ns.Theme.GetAddonChatFontSpec then
            cPath, cSize, cFlags = ns.Theme:GetAddonChatFontSpec()
        else
            cPath, cSize, cFlags = ns.Theme:GetOfficialChatFontSpec()
        end
        if cPath and cSize and pop.msgFrame.SetFont then
            local fontSig = tostring(cPath) .. ":" .. tostring(cSize) .. ":" .. tostring(cFlags or "")
            if pop._scLastClFontSig ~= fontSig then
                pop._scLastClFontSig = fontSig
                pcall(pop.msgFrame.SetFont, pop.msgFrame, cPath, cSize, cFlags or "")
            end
        end
    end
    if pop._modeBtns and ns.Theme then
        for tk, tBtn in pairs(pop._modeBtns) do
            local isSel = (tk == logTab)
            ns.Theme:StyleButton(tBtn, "tab")
            ns.Theme:SetButtonActive(tBtn, isSel, "tab")
        end
    end
    local filterKind = isAddons and (pop._addonsFilterKind or "all") or (pop._filterKind or "all")
    local filterSet = isAddons and pop._addonsFilterBtns or pop._combatFilterBtns
    if pop._combatFilterHolder then pop._combatFilterHolder:SetShown(logTab == "combat") end
    if pop._addonsFilterHolder then pop._addonsFilterHolder:SetShown(isAddons) end
    if filterSet and ns.Theme then
        for fk, fBtn in pairs(filterSet) do
            ns.Theme:StyleButton(fBtn, (fk == filterKind) and "primary" or "default")
            ns.Theme:SetButtonActive(fBtn, fk == filterKind, (fk == filterKind) and "primary" or "default")
        end
    end
    self:ReflowCombatLogBars(pop)
    if ns.Theme and (ns.Theme.GetAddonChatFontSpec or ns.Theme.GetOfficialChatFontSpec) and pop.msgFrame and pop.msgFrame.SetFont then
        local cPath, cSize, cFlags
        if ns.Theme.GetAddonChatFontSpec then
            cPath, cSize, cFlags = ns.Theme:GetAddonChatFontSpec()
        else
            cPath, cSize, cFlags = ns.Theme:GetOfficialChatFontSpec()
        end
        if cPath and cSize then
            local fontSig = tostring(cPath) .. ":" .. tostring(cSize) .. ":" .. tostring(cFlags or "")
            if pop._scLastClFontSig ~= fontSig then
                pop._scLastClFontSig = fontSig
                pcall(pop.msgFrame.SetFont, pop.msgFrame, cPath, cSize, cFlags or "")
            end
        end
    end
    local entries = {}
    if ns.Chat then
        if isAddons and ns.Chat.GetAddonLogEntries then
            entries = ns.Chat:GetAddonLogEntries(filterKind) or {}
        elseif (not isAddons) and ns.Chat.GetCombatLogEntries then
            entries = ns.Chat:GetCombatLogEntries(filterKind) or {}
        end
    end
    if pop.countText then
        pop.countText:SetText(string.format("(%d)", #entries))
    end
    local msgFrame = pop.msgFrame
    local resetScroll = (pop._resetScrollOnRefresh == true)
    pop._resetScrollOnRefresh = nil
    local wasAtBottom = resetScroll or (not msgFrame.AtBottom) or (msgFrame:AtBottom() ~= false)
    local prevScroll = ((not wasAtBottom) and msgFrame.GetScrollOffset) and (msgFrame:GetScrollOffset() or 0) or 0
    msgFrame:Clear()
    if #entries == 0 then
        if isAddons then
            msgFrame:AddMessage("|cff9da7b5" .. L["No addon messages or errors captured yet this session."] .. "|r")
            msgFrame:AddMessage("|cff7f8a9c" .. L["Errors tagged with [Origin: Addon] and announcements from other addons are archived here so your General chat stays clean."] .. "|r")
        else
            msgFrame:AddMessage("|cff9da7b5" .. L["No combat log events captured yet this session."] .. "|r")
            msgFrame:AddMessage("|cff7f8a9c" .. L["Damage, healing, and deaths appear here automatically as combat occurs (kept in this button instead of a chat tab)."] .. "|r")
        end
    else
        local startIdx = math.max(1, #entries - 149)
        for i = startIdx, #entries do
            local item = entries[i]
            if type(item) == "table" and item.text then
                local tsStr = item.ts and date("%H:%M:%S", item.ts) or ""
                local tsPart = (tsStr ~= "") and ("|cff6e7681[" .. tsStr .. "]|r ") or ""
                msgFrame:AddMessage(tsPart .. item.text, item.r or 0.92, item.g or 0.88, item.b or 0.78)
            end
        end
    end
    if (not wasAtBottom) and prevScroll > 0 and msgFrame.SetScrollOffset then
        msgFrame:SetScrollOffset(prevScroll)
    else
        msgFrame:ScrollToBottom()
    end
    if pop._updateScrollBar then
        pop:_updateScrollBar()
    end
    if pop.btnScrollBottom then
        local atBotNow = (not msgFrame.AtBottom) or (msgFrame:AtBottom() ~= false)
        pop.btnScrollBottom:SetShown(not atBotNow)
    end
end

local function BuildCombatLogFrameUnsafe(self, pop)
    local Theme = ns.Theme
    pop._scBlizzHeaderH = 36
    pop:SetSize(510, 330)
    pop:SetFrameStrata("DIALOG")
    pop:SetFrameLevel(330)
    pop:SetToplevel(true)
    pop:EnableMouse(true)
    pop:SetClampedToScreen(true)
    pop:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    table.insert(UISpecialFrames, "SocialCentralCombatLogFrame")

    local solidBg = pop:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints()
    solidBg:SetTexture(MP_WHITE8X8)
    solidBg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    pop._solidOpaqueBg = solidBg

    local hdr = CreateFrame("Frame", nil, pop, "BackdropTemplate")
    hdr:SetPoint("TOPLEFT", pop, "TOPLEFT", 6, -6)
    hdr:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -6, -6)
    hdr:SetHeight(30)
    hdr:EnableMouse(true)
    pop.header = hdr

    local icon = hdr:CreateTexture(nil, "ARTWORK", nil, 2)
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", hdr, "LEFT", 8, 0)
    icon:SetTexture("Interface\\Icons\\Ability_DualWield")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pop.icon = icon

    local title = hdr:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetWordWrap(false)
    title:SetText(L["Combat Log"])
    pop.title = title

    local countText = hdr:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    countText:SetPoint("LEFT", title, "RIGHT", 6, 0)
    countText:SetJustifyH("LEFT")
    countText:SetWordWrap(false)
    countText:SetText("(0)")
    pop.countText = countText

    local btnClose = Theme:CreateCloseButton(hdr, { size = 21, onClick = function() pop:Hide() end })
    btnClose:SetPoint("RIGHT", hdr, "RIGHT", -2, 0)
    pop.btnClose = btnClose

    local btnHelp = Theme:CreateHelpButton(
        hdr,
        L["Logs (Combat & Addons)"],
        L["Separates Combat Log and Addon Messages/Errors ([Origin: Addon]) into two clean tabs while World Logs (loot, crafting, XP, progress, and system notices) have their own 'World' tab directly inside SC Chat & Conversations."],
        L["Switch between Combat and Addons & Errors at the top (or jump straight to the 'World' tab in chat), filter each view below, click Clear to reset the active tab, or drag the title bar/corner."],
        18,
        {
            key = "combat_log_help",
            guideTopic = "combatlog",
            target = pop,
            steps = {
                {
                    title = L["Logs (Combat & Addons)"],
                    tag = "1/2 · " .. L["Tabs"],
                    text = L["Switch between Combat Log and Addon Messages/Errors ([Origin: Addon]) here — while World Logs keep their own filterable 'World' tab right inside SC Chat & Conversations!"],
                    target = function() return pop.modeBar or pop end,
                },
                {
                    title = L["Logs (Combat & Addons)"],
                    tag = "2/2 · " .. L["Filters"],
                    text = L["Narrow down events or specific addon errors with the filter chips below, click Clear to wipe the active tab, or drag the header/corner to resize."],
                    target = function() return pop.filterBar or pop end,
                },
            },
        }
    )
    btnHelp:SetPoint("RIGHT", btnClose, "LEFT", -3, 0)
    pop.btnHelp = btnHelp

    local btnTextSize = Theme.CreateHeaderTextSizeButton and Theme:CreateHeaderTextSizeButton(hdr, {
        minWidth = 24,
        height = 20,
        maxWidth = 34,
        tooltipAnchor = "ANCHOR_TOP",
    }) or nil
    if btnTextSize then
        btnTextSize:SetPoint("RIGHT", btnHelp, "LEFT", -3, 0)
        pop.btnTextSize = btnTextSize
    end

    local btnClear = Theme:CreateButton(hdr, 58, 20, L["Clear"], "default")
    btnClear:SetPoint("RIGHT", btnTextSize or btnHelp, "LEFT", -4, 0)
    Theme:AutoFitButton(btnClear, 52, 12, 98)
    countText:SetPoint("RIGHT", btnClear, "LEFT", -6, 0)
    btnClear:SetScript("OnClick", function()
        if ns.Chat then
            if pop._logTab == "addons" and ns.Chat.ClearAddonLogEntries then
                ns.Chat:ClearAddonLogEntries()
            elseif ns.Chat.ClearCombatLogEntries then
                ns.Chat:ClearCombatLogEntries()
            end
        end
        QuickReply:RefreshCombatLogFrame()
    end)
    pop.btnClear = btnClear

    -- Mode Switcher Tabs: Combat Log | Addons & Errors (+ direct jump to World chat tab)
    local modeBar = CreateFrame("Frame", nil, pop)
    modeBar:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, -4)
    modeBar:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", 0, -4)
    modeBar:SetHeight(22)
    pop.modeBar = modeBar
    pop._logTab = "combat"
    pop._modeBtns = {}
    pop._modeOrder = {}

    local combatTabBtn = Theme:CreateButton(modeBar, 140, 21, L["Combat Log"], "tab")
    Theme:AutoFitButton(combatTabBtn, 92, 14, 188)
    combatTabBtn:SetScript("OnClick", function()
        pop._logTab = "combat"
        pop._resetScrollOnRefresh = true
        QuickReply:RefreshCombatLogFrame()
    end)
    pop._modeBtns.combat = combatTabBtn
    pop._modeOrder[1] = combatTabBtn

    local addonsTabBtn = Theme:CreateButton(modeBar, 140, 21, L["Addons & Errors"], "tab")
    Theme:AutoFitButton(addonsTabBtn, 92, 14, 188)
    addonsTabBtn:SetScript("OnClick", function()
        pop._logTab = "addons"
        pop._resetScrollOnRefresh = true
        QuickReply:RefreshCombatLogFrame()
    end)
    pop._modeBtns.addons = addonsTabBtn
    pop._modeOrder[2] = addonsTabBtn

    local worldJumpBtn = Theme:CreateButton(modeBar, 130, 21, L["World Tab"] .. " ->", "default")
    Theme:AutoFitButton(worldJumpBtn, 86, 14, 180)
    worldJumpBtn:SetScript("OnClick", function()
        QuickReply:OpenCombatLogTab("world")
    end)
    worldJumpBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(L["World"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["World Logs (loot, crafting, XP, skills, and system notices) now live in their own filterable 'World' tab inside SC Chat & Conversations. Click to open it."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    worldJumpBtn:SetScript("OnLeave", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
    end)
    pop._worldJumpBtn = worldJumpBtn
    pop._modeOrder[3] = worldJumpBtn

    local filterBar = CreateFrame("Frame", nil, pop)
    filterBar:SetPoint("TOPLEFT", modeBar, "BOTTOMLEFT", 0, -4)
    filterBar:SetPoint("TOPRIGHT", modeBar, "BOTTOMRIGHT", 0, -4)
    filterBar:SetHeight(22)
    pop.filterBar = filterBar
    pop._filterKind = "all"
    pop._addonsFilterKind = "all"
    pop._combatFilterBtns = {}
    pop._addonsFilterBtns = {}
    pop._combatFilterOrder = {}
    pop._addonsFilterOrder = {}

    local combatFilterHolder = CreateFrame("Frame", nil, filterBar)
    combatFilterHolder:SetAllPoints(filterBar)
    pop._combatFilterHolder = combatFilterHolder

    local combatFilterDefs = {
        { key = "all", label = L["All"] },
        { key = "damage", label = L["Damage"] },
        { key = "healing", label = L["Healing"] },
        { key = "kills", label = L["Kills & Misc"] },
    }
    for _, fd in ipairs(combatFilterDefs) do
        local fb = Theme:CreateButton(combatFilterHolder, 70, 20, fd.label, "default")
        Theme:AutoFitButton(fb, 46, 14, 168)
        fb:SetScript("OnClick", function()
            pop._filterKind = fd.key
            pop._resetScrollOnRefresh = true
            QuickReply:RefreshCombatLogFrame()
        end)
        pop._combatFilterBtns[fd.key] = fb
        pop._combatFilterOrder[#pop._combatFilterOrder + 1] = fb
    end

    local addonsFilterHolder = CreateFrame("Frame", nil, filterBar)
    addonsFilterHolder:SetAllPoints(filterBar)
    addonsFilterHolder:Hide()
    pop._addonsFilterHolder = addonsFilterHolder

    local addonsFilterDefs = {
        { key = "all", label = L["All"] },
        { key = "error", label = L["Addon Errors"] },
        { key = "info", label = L["Addon Messages"] },
    }
    for _, fd in ipairs(addonsFilterDefs) do
        local fb = Theme:CreateButton(addonsFilterHolder, 76, 20, fd.label, "default")
        Theme:AutoFitButton(fb, 46, 14, 168)
        fb:SetScript("OnClick", function()
            pop._addonsFilterKind = fd.key
            pop._resetScrollOnRefresh = true
            QuickReply:RefreshCombatLogFrame()
        end)
        pop._addonsFilterBtns[fd.key] = fb
        pop._addonsFilterOrder[#pop._addonsFilterOrder + 1] = fb
    end

    local msgBg = CreateFrame("Frame", nil, pop, "BackdropTemplate")
    msgBg:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -4)
    msgBg:SetPoint("BOTTOMRIGHT", pop, "BOTTOMRIGHT", -6, 6)
    pop.msgBg = msgBg

    local msgFrame = CreateFrame("ScrollingMessageFrame", nil, msgBg)
    msgFrame:SetClipsChildren(true)
    msgFrame:SetPoint("TOPLEFT", msgBg, "TOPLEFT", 7, -6)
    msgFrame:SetPoint("BOTTOMRIGHT", msgBg, "BOTTOMRIGHT", -12, 6)
    if Theme and (Theme.GetAddonChatFontSpec or Theme.GetOfficialChatFontSpec) then
        local cPath, cSize, cFlags
        if Theme.GetAddonChatFontSpec then
            cPath, cSize, cFlags = Theme:GetAddonChatFontSpec()
        else
            cPath, cSize, cFlags = Theme:GetOfficialChatFontSpec()
        end
        pcall(msgFrame.SetFont, msgFrame, cPath, cSize, cFlags)
    else
        msgFrame:SetFontObject(_G.ChatFontNormal or "GameFontHighlightSmall")
    end
    msgFrame:SetJustifyH("LEFT")
    if msgFrame.SetSpacing then msgFrame:SetSpacing(2) end
    if msgFrame.SetIndentedWordWrap then msgFrame:SetIndentedWordWrap(true) end
    if msgFrame.SetInsertMode then msgFrame:SetInsertMode("BOTTOM") end
    msgFrame:SetFading(false)
    msgFrame:SetMaxLines(250)
    msgFrame:EnableMouse(true)
    if msgFrame.SetHyperlinksEnabled then msgFrame:SetHyperlinksEnabled(true) end
    msgFrame.EnableMouseWheel(msgFrame, true)
    pop.msgFrame = msgFrame
    QuickReply:AttachMsgFrameHandlers(pop, msgFrame, Theme)

    local clTrack = CreateFrame("Frame", nil, msgBg)
    clTrack:SetWidth(4)
    clTrack:SetPoint("TOPLEFT", msgFrame, "TOPRIGHT", 3, -2)
    clTrack:SetPoint("BOTTOMLEFT", msgFrame, "BOTTOMRIGHT", 3, 2)
    clTrack:SetFrameLevel((msgFrame:GetFrameLevel() or 2) + 4)
    local clTrackBg = clTrack:CreateTexture(nil, "BACKGROUND")
    clTrackBg:SetAllPoints()
    clTrackBg:SetTexture(MP_WHITE8X8)
    clTrackBg:SetVertexColor(1, 1, 1, 0.08)
    local clThumb = clTrack:CreateTexture(nil, "OVERLAY")
    clThumb:SetWidth(4)
    clThumb:SetHeight(24)
    clThumb:SetPoint("TOP", clTrack, "TOP", 0, 0)
    clThumb:SetTexture(MP_WHITE8X8)
    clThumb:SetVertexColor(0.85, 0.72, 0.35, 0.65)
    clTrack:Hide()

    local function UpdateCombatLogScrollBar()
        local total = (msgFrame.GetNumMessages and msgFrame:GetNumMessages()) or 0
        local maxR = (msgFrame.GetMaxScrollRange and msgFrame:GetMaxScrollRange()) or 0
        if total <= 1 or maxR <= 0 then
            clTrack:Hide()
            return
        end
        local trackH = clTrack:GetHeight() or 0
        if trackH < 20 then
            clTrack:Hide()
            return
        end
        clTrack:Show()
        local off = (msgFrame.GetScrollOffset and msgFrame:GetScrollOffset()) or 0
        local ratio = math.max(0.14, math.min(0.85, 10 / math.max(10, total)))
        local thumbH = math.max(18, math.floor(trackH * ratio + 0.5))
        local travel = math.max(0, trackH - thumbH)
        local fracFromTop = 1.0 - math.max(0.0, math.min(1.0, off / maxR))
        local yOff = -math.floor(travel * fracFromTop + 0.5)
        clThumb:SetHeight(thumbH)
        clThumb:ClearAllPoints()
        clThumb:SetPoint("TOP", clTrack, "TOP", 0, yOff)
    end
    pop._updateScrollBar = UpdateCombatLogScrollBar

    local btnScrollBottom = Theme:CreateButton(msgBg, 22, 20, "", "default")
    Theme:ConfigureIconButton(btnScrollBottom, 22, 20, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", {
        size = 16,
        color = { 0.95, 0.88, 0.72 },
        title = L["Jump to latest messages"],
    })
    btnScrollBottom:SetPoint("BOTTOMRIGHT", msgFrame, "BOTTOMRIGHT", -2, 2)
    btnScrollBottom:SetFrameLevel((msgFrame:GetFrameLevel() or 2) + 5)
    btnScrollBottom:Hide()
    btnScrollBottom:SetScript("OnClick", function()
        msgFrame:ScrollToBottom()
        btnScrollBottom:Hide()
        UpdateCombatLogScrollBar()
    end)
    pop.btnScrollBottom = btnScrollBottom

    msgFrame:SetScript("OnMouseWheel", function(selfMsg, delta)
        if IsShiftKeyDown and IsShiftKeyDown() then
            if delta > 0 then selfMsg:ScrollToTop() else selfMsg:ScrollToBottom() end
        elseif IsControlKeyDown and IsControlKeyDown() then
            if delta > 0 then selfMsg:PageUp() else selfMsg:PageDown() end
        elseif delta > 0 then
            selfMsg:ScrollUp()
        else
            selfMsg:ScrollDown()
        end
        local atBot = selfMsg.AtBottom and selfMsg:AtBottom()
        btnScrollBottom:SetShown(atBot == false)
        UpdateCombatLogScrollBar()
    end)
    if Theme and Theme.AttachWheelForwarder then
        Theme:AttachWheelForwarder(msgBg, msgFrame)
        Theme:AttachWheelForwarder(btnScrollBottom, msgFrame)
    end

    if pop.SetResizable then pop:SetResizable(true) end
    if pop.SetResizeBounds then
        pop:SetResizeBounds(480, 220, 800, 620)
    elseif pop.SetMinResize then
        pop:SetMinResize(480, 220)
        if pop.SetMaxResize then pop:SetMaxResize(800, 620) end
    end
    pop:HookScript("OnSizeChanged", function()
        if pop:IsShown() then
            QuickReply:ReflowCombatLogBars(pop)
            UpdateCombatLogScrollBar()
        end
    end)
    local clResizeGrip = CreateFrame("Button", nil, pop)
    clResizeGrip:SetSize(16, 16)
    clResizeGrip:SetPoint("BOTTOMRIGHT", pop, "BOTTOMRIGHT", -3, 3)
    clResizeGrip:SetFrameLevel((msgBg:GetFrameLevel() or 3) + 12)
    clResizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    clResizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    clResizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local function FinishCombatLogResize()
        clResizeGrip:SetScript("OnUpdate", nil)
        if pop._clSizing and pop.StopMovingOrSizing then
            pop._clSizing = false
            pop:StopMovingOrSizing()
            local uw = (UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1280
            local uh = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 720
            local maxW = math.min(800, math.max(480, math.floor(uw - 16)))
            local maxH = math.min(620, math.max(220, math.floor(uh - 16)))
            local curW = math.floor((pop:GetWidth() or 480) + 0.5)
            local curH = math.floor((pop:GetHeight() or 310) + 0.5)
            local clampedW = math.max(480, math.min(maxW, curW))
            local clampedH = math.max(220, math.min(maxH, curH))
            if clampedW ~= curW or clampedH ~= curH then
                pop:SetSize(clampedW, clampedH)
            end
            if ns.Theme and ns.Theme.SaveWindowSize then
                ns.Theme:SaveWindowSize("quickReplyCombatLog", clampedW, clampedH)
            end
            local hasSavedPos = ns.Theme and ns.Theme.HasSavedWindowPosition and ns.Theme:HasSavedWindowPosition("quickReplyCombatLog")
            if hasSavedPos and pop._scSavePosition then
                pop._scSavePosition()
            end
            if hasSavedPos and ns.Theme and ns.Theme.RestoreWindowPosition then
                ns.Theme:RestoreWindowPosition(pop, "quickReplyCombatLog", false, { allowLockedRestore = true })
            elseif QuickReply.frame and QuickReply.frame:IsShown() then
                pop:ClearAllPoints()
                local topY = QuickReply.frame:GetTop() or 300
                if (topY + clampedH + 16) <= (uh - 16) then
                    pop:SetPoint("BOTTOMLEFT", QuickReply.frame, "TOPLEFT", 0, 8)
                else
                    pop:SetPoint("BOTTOMLEFT", QuickReply.frame, "BOTTOMRIGHT", 8, 0)
                end
            end
            UpdateCombatLogScrollBar()
        end
    end
    local function CombatLogResizeWatch()
        if not pop._clSizing or not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then
            FinishCombatLogResize()
        end
    end
    clResizeGrip:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" and pop.StartSizing and not pop._scDragging then
            pop:SetResizable(true)
            if pop.SetResizeBounds then
                pop:SetResizeBounds(480, 220, 800, 620)
            elseif pop.SetMinResize then
                pop:SetMinResize(480, 220)
                if pop.SetMaxResize then pop:SetMaxResize(800, 620) end
            end
            local left, top = pop:GetLeft(), pop:GetTop()
            if left and top then
                pop:ClearAllPoints()
                pop:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            end
            pop._clSizing = true
            pop:StartSizing("BOTTOMRIGHT")
            clResizeGrip:SetScript("OnUpdate", CombatLogResizeWatch)
        end
    end)
    clResizeGrip:SetScript("OnMouseUp", FinishCombatLogResize)
    clResizeGrip:HookScript("OnHide", FinishCombatLogResize)

    if Theme and Theme.MakeMovable then
        Theme:MakeMovable(pop, {
            key = "quickReplyCombatLog",
            skipAutoRestore = true,
            handles = { hdr, modeBar, filterBar, msgBg, msgFrame },
        })
    end

    pop:HookScript("OnShow", function()
        if ns.Theme and ns.Theme.GetSavedWindowSize then
            local sw, sh = ns.Theme:GetSavedWindowSize("quickReplyCombatLog")
            if sw and sh then
                pop:SetSize(math.max(480, math.min(800, sw)), math.max(220, math.min(620, sh)))
            end
        end
        QuickReply:RefreshCombatLogFrame()
        if QuickReply.UpdateWindowMenuButton then
            QuickReply:UpdateWindowMenuButton()
        end
    end)
    pop:HookScript("OnHide", function()
        if QuickReply.UpdateWindowMenuButton then
            QuickReply:UpdateWindowMenuButton()
        end
        if ns.Chat and ns.Chat.ClearCombatLogBufferSilent then
            ns.Chat:ClearCombatLogBufferSilent()
        end
    end)

    return pop
end

function QuickReply:_ensureCombatLogFrameImpl()
    if self._combatLogFrame and self._combatLogFrame._scBuiltOk then
        return self._combatLogFrame
    end
    local Theme = ns.Theme
    local built = Theme and Theme.BuildAtomicFrame and Theme:BuildAtomicFrame("SocialCentralCombatLogFrame", function()
        return CreateFrame("Frame", "SocialCentralCombatLogFrame", UIParent, "BackdropTemplate")
    end, function(candidate)
        BuildCombatLogFrameUnsafe(self, candidate)
    end, function()
        self._combatLogFrame = nil
    end)
    if built then
        self._combatLogFrame = built
        self:ApplyCombatLogTheme()
    end
    return built
end

function QuickReply:_applyCombatLogThemeImpl()
    local pop = self._combatLogFrame
    if not (pop and ns.Theme) then
        return
    end
    local p = ns.Theme:GetPalette()
    if pop._solidOpaqueBg then
        local bg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
        pop._solidOpaqueBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
    end
    local isBlizz = ns.Theme.IsBlizzard and ns.Theme:IsBlizzard(p)
    ns.Theme:ApplyBackdrop(pop, "window", p)
    ns.Theme:ApplyBackdrop(pop.header, isBlizz and "none" or "surface", p)
    ns.Theme:ApplyBackdrop(pop.msgBg, "inset", p)
    ns.Theme:StyleButton(pop.btnClose, "default")
    if pop.btnTextSize then
        ns.Theme:StyleButton(pop.btnTextSize, "default")
        if ns.Theme.AutoFitButton then
            ns.Theme:AutoFitButton(pop.btnTextSize, 24, 8, 34)
        end
        pop.btnTextSize:SetHeight(20)
    end
    ns.Theme:StyleButton(pop.btnClear, "default")
    if pop.btnHelp and pop.btnHelp.RefreshTheme then
        pop.btnHelp:RefreshTheme()
    end
    if pop.title and p then
        local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        pop.title:SetTextColor(gc[1], gc[2], gc[3])
    end
    if pop.countText and p and p.textMuted then
        pop.countText:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    if pop.btnScrollBottom then
        ns.Theme:StyleButton(pop.btnScrollBottom, "default")
    end
    if pop._modeBtns then
        local curTab = (pop._logTab == "addons") and "addons" or "combat"
        for k, tb in pairs(pop._modeBtns) do
            ns.Theme:StyleButton(tb, "tab")
            if ns.Theme.SetButtonActive then
                ns.Theme:SetButtonActive(tb, k == curTab, "tab")
            end
        end
    end
    if pop._worldJumpBtn then
        ns.Theme:StyleButton(pop._worldJumpBtn, "default")
    end
    if pop._combatFilterBtns then
        local activeKind = pop._filterKind or "all"
        for k, fb in pairs(pop._combatFilterBtns) do
            ns.Theme:StyleButton(fb, (k == activeKind) and "primary" or "default")
        end
    end
    if pop._addonsFilterBtns then
        local activeAdd = pop._addonsFilterKind or "all"
        for k, fb in pairs(pop._addonsFilterBtns) do
            ns.Theme:StyleButton(fb, (k == activeAdd) and "primary" or "default")
        end
    end
    self:ReflowCombatLogBars(pop)
end

function QuickReply:_toggleCombatLogFrameImpl()
    if Compat and Compat.IsOfficialChatMode and Compat.IsOfficialChatMode() then
        return false
    end
    local pop = self:EnsureCombatLogFrame()
    if not pop then
        return false
    end
    if pop:IsShown() then
        pop:Hide()
        return false
    end
    local restored = ns.Theme and ns.Theme.RestoreWindowPosition and ns.Theme:RestoreWindowPosition(pop, "quickReplyCombatLog", false, { allowLockedRestore = true })
    if not restored and self.frame and self.frame:IsShown() then
        local qrW = self.frame:GetWidth() or 480
        pop:SetWidth(math.max(480, math.min(540, qrW)))
        pop:ClearAllPoints()
        local topY = self.frame:GetTop() or 300
        local uh = (_G.UIParent and _G.UIParent:GetHeight()) or 720
        if (topY + 300) <= (uh - 16) then
            pop:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", 0, 8)
        else
            pop:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMRIGHT", 8, 0)
        end
    elseif not restored then
        pop:ClearAllPoints()
        pop:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 80)
    end
    pop:Show()
    pop:Raise()
    self:RefreshCombatLogFrame()
    if ns.Theme and ns.Theme.PromptWindowTutorial then
        ns.Theme:PromptWindowTutorial({
            tutorialKey = "winPrompt_combatLog",
            title = L["Logs (Combat & Addons)"],
            guideSpec = {
                key = "combat_log_win",
                title = L["Logs (Combat & Addons)"],
                defaultTarget = pop,
                isAnchorVisible = function() return pop:IsShown() end,
                steps = {
                    {
                        title = L["Logs (Combat & Addons)"],
                        text = L["Separates Combat Log and Addon Messages/Errors ([Origin: Addon]) into two clean tabs while World Logs (loot, crafting, XP, progress, and system notices) have their own 'World' tab directly inside SC Chat & Conversations."],
                        target = pop.modeBar or pop,
                    },
                    {
                        title = L["Logs (Combat & Addons)"],
                        text = L["Switch between Combat and Addons & Errors at the top (or jump straight to the 'World' tab in chat), filter each view below, click Clear to reset the active tab, or drag the title bar/corner."],
                        target = pop.filterBar or pop,
                    },
                },
            },
            isWindowVisible = function() return pop:IsShown() end,
        })
    end
    return true
end

function QuickReply:_openConfigModalImpl(initialTab)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local Theme = ns.Theme
    if not (Theme and ns.Chat) then return end
    if not self._configModal then
        local m = CreateFrame("Frame", "SocialCentralQuickReplyConfigModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(548, 448)
        m:SetPoint("CENTER")
        table.insert(UISpecialFrames, "SocialCentralQuickReplyConfigModal")
        Theme:PrepareTopOverlayModal(m, 855)

        local hdr = CreateFrame("Frame", nil, m)
        hdr:SetPoint("TOPLEFT", 12, -10)
        hdr:SetPoint("TOPRIGHT", -12, -10)
        hdr:SetHeight(24)
        local titleFs = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleFs:SetPoint("LEFT", hdr, "LEFT", 0, 0)
        titleFs:SetText(L["Quick Replies, Shortcuts & Ability Macros"])
        m.titleFs = titleFs

        local closeBtn = Theme:CreateCloseButton(hdr, { size = 21, onClick = function() m:Hide() end })
        closeBtn:SetPoint("RIGHT", hdr, "RIGHT", 0, 0)
        m.closeBtn = closeBtn

        local helpBtn = Theme:CreateHelpButton(
            hdr,
            L["Quick Replies & Shortcuts Guide"],
            L["Customize quick-reply templates per channel (including city portals in /1 and /2), create 1-click Ability+Chat macros you can assign in WoW Macros & Keybindings (works in combat!), or bind standalone keyboard shortcuts."],
            L["Switch between 'Quick Replies' and 'Shortcuts & Abilities', fill the fields, and click Save Macro or Copy so you can place it on your action bars."],
            18
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
        m.helpBtn = helpBtn
        titleFs:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
        titleFs:SetJustifyH("LEFT")
        titleFs:SetWordWrap(false)

        Theme:MakeMovable(m, {
            key = "qrConfigModal",
            skipAutoRestore = true,
            handles = { hdr, m },
        })

        local tabReplies = Theme:CreateButton(m, 160, 22, L["Quick Replies"], "tab")
        Theme:AutoFitButton(tabReplies, 140, 18, 220)
        tabReplies:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -40)
        local tabKeys = Theme:CreateButton(m, 190, 22, L["Shortcuts & Abilities"], "tab")
        Theme:AutoFitButton(tabKeys, 160, 18, 250)
        tabKeys:SetPoint("LEFT", tabReplies, "RIGHT", 6, 0)

        local panelReplies = CreateFrame("Frame", nil, m)
        panelReplies:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -68)
        panelReplies:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 14)

        local panelKeys = CreateFrame("Frame", nil, m)
        panelKeys:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -68)
        panelKeys:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 14)
        panelKeys:Hide()

        -- Panel 1: Context Quick Replies
        m._selCtx = ns.Chat:ResolveQuickReplyContext(QuickReply.activeKey)
        local ctxBtns = {}
        local contexts = ns.Chat:GetQuickReplyContexts()
        local cx, cy = 0, 0
        for i, ctx in ipairs(contexts) do
            local cb = Theme:CreateButton(panelReplies, 168, 20, ctx.label, "default")
            Theme:AutoFitButton(cb, 148, 12, 170)
            cb:SetPoint("TOPLEFT", panelReplies, "TOPLEFT", cx, cy)
            cb._ctxId = ctx.id
            cb:SetScript("OnClick", function()
                m._selCtx = ctx.id
                m:RefreshModal()
            end)
            ctxBtns[i] = cb
            cx = cx + 174
            if i % 3 == 0 then
                cx = 0
                cy = cy - 24
            end
        end

        local listHint = panelReplies:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        listHint:SetPoint("TOPLEFT", panelReplies, "TOPLEFT", 0, -50)
        listHint:SetPoint("TOPRIGHT", panelReplies, "TOPRIGHT", 0, -50)
        listHint:SetJustifyH("LEFT")
        listHint:SetWordWrap(true)
        listHint:SetText(L["Placeholders: {zone}, {level}, {class} (in /1 and /2, city portals appear automatically)"])

        local replyRows = {}
        for i = 1, 8 do
            local row = CreateFrame("Frame", nil, panelReplies)
            row:SetSize(520, 24)
            row:SetPoint("TOPLEFT", panelReplies, "TOPLEFT", 0, -72 - ((i - 1) * 26))
            local rBg = row:CreateTexture(nil, "BACKGROUND")
            rBg:SetAllPoints()
            rBg:SetColorTexture(1, 1, 1, (i % 2 == 1) and 0.04 or 0.02)
            local delB = Theme:CreateButton(row, 22, 20, "X", "danger")
            delB:SetPoint("RIGHT", row, "RIGHT", -2, 0)
            local txtFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txtFs:SetPoint("LEFT", row, "LEFT", 6, 0)
            txtFs:SetPoint("RIGHT", delB, "LEFT", -6, 0)
            txtFs:SetJustifyH("LEFT")
            txtFs:SetWordWrap(false)
            delB:SetScript("OnClick", function()
                ns.Chat:RemoveQuickReplyForContext(m._selCtx, i)
                m:RefreshModal()
                QuickReply:Refresh()
            end)
            row.txtFs = txtFs
            row.delB = delB
            replyRows[i] = row
        end

        local resetReplyBtn = Theme:CreateButton(panelReplies, 84, 22, L["Reset"], "default")
        Theme:AutoFitButton(resetReplyBtn, 76, 14, 136)
        resetReplyBtn:SetPoint("BOTTOMRIGHT", panelReplies, "BOTTOMRIGHT", 0, 2)
        local addReplyBtn = Theme:CreateButton(panelReplies, 88, 22, "+ " .. L["Add"], "primary")
        Theme:AutoFitButton(addReplyBtn, 80, 14, 136)
        addReplyBtn:SetPoint("RIGHT", resetReplyBtn, "LEFT", -4, 0)
        local addReplyBox = Theme:CreateEditBox(panelReplies, { width = 280, height = 22, maxLetters = 160, placeholder = L["Add custom phrase (supports {zone})..."] })
        addReplyBox:SetPoint("BOTTOMLEFT", panelReplies, "BOTTOMLEFT", 0, 2)
        addReplyBox:SetPoint("RIGHT", addReplyBtn, "LEFT", -6, 0)
        m.addReplyBox = addReplyBox

        local function SubmitNewReply()
            local txt = addReplyBox:GetText() or ""
            if ns.Chat:AddQuickReplyForContext(m._selCtx, txt) then
                addReplyBox:SetText("")
                m:RefreshModal()
                QuickReply:Refresh()
            end
        end
        addReplyBtn:SetScript("OnClick", SubmitNewReply)
        addReplyBox:SetScript("OnEnterPressed", SubmitNewReply)
        resetReplyBtn:SetScript("OnClick", function()
            ns.Chat:ResetQuickRepliesForContext(m._selCtx)
            m:RefreshModal()
            QuickReply:Refresh()
        end)

        -- Panel 2: Ability + Chat Macros & Direct Hotkeys
        local macTitle = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        macTitle:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -2)
        macTitle:SetText("|cffffd24d" .. L["Ability + Chat Shortcut (Same Keybind, Works in Combat)"] .. "|r")

        m._macKey = ""
        local macKeyBtn = Theme:CreateButton(panelKeys, 114, 22, L["Set Key..."], "default")
        Theme:AutoFitButton(macKeyBtn, 100, 14, 152)
        macKeyBtn:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -20)
        macKeyBtn:EnableKeyboard(false)
        macKeyBtn:SetScript("OnClick", function(selfBtn)
            if InCombatLockdown and InCombatLockdown() then
                ns:Print(L["In Combat"])
                return
            end
            Theme:SetButtonText(selfBtn, L["Press a key..."])
            selfBtn:EnableKeyboard(true)
            selfBtn:SetScript("OnKeyDown", function(_, key)
                if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
                    return
                end
                selfBtn:EnableKeyboard(false)
                selfBtn:SetScript("OnKeyDown", nil)
                if key == "ESCAPE" then
                    m._macKey = ""
                    Theme:SetButtonText(selfBtn, L["Set Key..."])
                    return
                end
                local mods = ""
                if IsAltKeyDown and IsAltKeyDown() then mods = mods .. "ALT-" end
                if IsControlKeyDown and IsControlKeyDown() then mods = mods .. "CTRL-" end
                if IsShiftKeyDown and IsShiftKeyDown() then mods = mods .. "SHIFT-" end
                m._macKey = mods .. tostring(key)
                Theme:SetButtonText(selfBtn, m._macKey)
            end)
        end)

        local spellBox = Theme:CreateEditBox(panelKeys, { width = 160, height = 22, maxLetters = 80, placeholder = L["Spell or ability name..."] })
        spellBox:SetPoint("LEFT", macKeyBtn, "RIGHT", 6, 0)
        m.spellBox = spellBox

        m._macroChanSlash = "/p"
        local macChanBtn = Theme:CreateButton(panelKeys, 116, 22, "/p (" .. L["Party"] .. ")", "default")
        Theme:AutoFitButton(macChanBtn, 108, 14, 165)
        macChanBtn:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", 0, -20)

        local pickSpellBtn = Theme:CreateButton(panelKeys, 90, 22, L["Spells..."], "default")
        Theme:AutoFitButton(pickSpellBtn, 78, 14, 130)
        pickSpellBtn:SetPoint("RIGHT", macChanBtn, "LEFT", -6, 0)
        pickSpellBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Choose Learned Ability"])
                if root.SetScrollMode then
                    pcall(root.SetScrollMode, root, 340)
                end
                local seen = {}
                local tabs = {}
                local flatSpells = {}
                if _G.C_SpellBook and _G.C_SpellBook.GetNumSpellBookSkillLines and _G.C_SpellBook.GetSpellBookSkillLineInfo and _G.C_SpellBook.GetSpellBookItemName then
                    local bank = (_G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player) or 0
                    local lines = _G.C_SpellBook.GetNumSpellBookSkillLines() or 0
                    for li = 1, lines do
                        local info = _G.C_SpellBook.GetSpellBookSkillLineInfo(li)
                        if info and info.numSpellBookItems and info.itemIndexOffset then
                            local tabSpells = {}
                            for si = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                                local sName = _G.C_SpellBook.GetSpellBookItemName(si, bank)
                                local isPass = _G.C_SpellBook.IsSpellBookItemPassive and _G.C_SpellBook.IsSpellBookItemPassive(si, bank)
                                if type(sName) == "string" and sName ~= "" and not isPass and not seen[sName] then
                                    seen[sName] = true
                                    tabSpells[#tabSpells + 1] = sName
                                    flatSpells[#flatSpells + 1] = sName
                                end
                            end
                            if #tabSpells > 0 then
                                table.sort(tabSpells, function(a, b) return a < b end)
                                local tabLabel = (type(info.name) == "string" and info.name ~= "") and info.name or L["Choose Learned Ability"]
                                tabs[#tabs + 1] = { name = tabLabel, spells = tabSpells }
                            end
                        end
                    end
                elseif _G.GetSpellBookItemName then
                    local bookSpell = _G.BOOKTYPE_SPELL or "spell"
                    for si = 1, 240 do
                        local sName = _G.GetSpellBookItemName(si, bookSpell)
                        local isPass = _G.IsPassiveSpell and _G.IsPassiveSpell(si, bookSpell)
                        if not sName then break end
                        if type(sName) == "string" and sName ~= "" and not isPass and not seen[sName] then
                            seen[sName] = true
                            flatSpells[#flatSpells + 1] = sName
                        end
                    end
                    if #flatSpells > 0 then
                        table.sort(flatSpells, function(a, b) return a < b end)
                    end
                end
                if #tabs >= 2 then
                    for _, tabInfo in ipairs(tabs) do
                        local sub = root:CreateButton(tabInfo.name)
                        if sub and sub.SetScrollMode then
                            pcall(sub.SetScrollMode, sub, 320)
                        end
                        for _, sName in ipairs(tabInfo.spells) do
                            local capName = sName
                            sub:CreateButton(capName, function()
                                spellBox:SetText(capName)
                            end)
                        end
                    end
                elseif #flatSpells > 0 then
                    if #tabs == 1 then
                        flatSpells = tabs[1].spells
                    end
                    for _, sName in ipairs(flatSpells) do
                        local capName = sName
                        root:CreateButton(capName, function()
                            spellBox:SetText(capName)
                        end)
                    end
                else
                    root:CreateTitle(L["Type ability name in the box."])
                end
            end)
        end)
        spellBox:ClearAllPoints()
        spellBox:SetPoint("LEFT", macKeyBtn, "RIGHT", 6, 0)
        spellBox:SetPoint("RIGHT", pickSpellBtn, "LEFT", -6, 0)
        local macChanChoices = {
            { slash = "/p", label = "/p (" .. L["Party"] .. ")" },
            { slash = "/ra", label = "/ra (" .. L["Raid"] .. ")" },
            { slash = "/i", label = "/i (" .. L["Instance"] .. ")" },
            { slash = "/g", label = "/g (" .. L["Guild"] .. ")" },
            { slash = "/o", label = "/o (" .. L["Officer"] .. ")" },
            { slash = "/s", label = "/s (" .. L["Say"] .. ")" },
            { slash = "/y", label = "/y (" .. L["Yell"] .. ")" },
            { slash = "/1", label = "/1 (" .. L["General"] .. ")" },
            { slash = "/2", label = "/2 (" .. L["Trade"] .. ")" },
            { slash = "/3", label = "/3 (" .. L["Defense"] .. ")" },
        }
        macChanBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                for _, ch in ipairs(macChanChoices) do
                    root:CreateButton(ch.label, function()
                        m._macroChanSlash = ch.slash
                        Theme:SetButtonText(macChanBtn, ch.label)
                    end)
                end
            end)
        end)

        local saveMacBtn = Theme:CreateButton(panelKeys, 128, 22, "+ " .. L["Save"], "primary")
        Theme:AutoFitButton(saveMacBtn, 96, 14, 154)
        saveMacBtn:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", 0, -46)

        local macMsgBox = Theme:CreateEditBox(panelKeys, { width = 326, height = 22, maxLetters = 160, placeholder = L["Message to say when casting (supports {spell})..."] })
        macMsgBox:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -46)
        macMsgBox:SetPoint("RIGHT", saveMacBtn, "LEFT", -6, 0)
        m.macMsgBox = macMsgBox

        m._macPage = 1
        m._macNextBtn = Theme:CreateButton(panelKeys, 20, 17, ">", "default")
        m._macNextBtn:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", 0, 0)
        m._macPageFs = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        m._macPageFs:SetPoint("RIGHT", m._macNextBtn, "LEFT", -4, 0)
        m._macPageFs:SetText("1/1")
        m._macPrevBtn = Theme:CreateButton(panelKeys, 20, 17, "<", "default")
        m._macPrevBtn:SetPoint("RIGHT", m._macPageFs, "LEFT", -4, 0)
        macTitle:SetPoint("RIGHT", m._macPrevBtn, "LEFT", -6, 0)
        macTitle:SetJustifyH("LEFT")
        macTitle:SetWordWrap(false)
        m._macPrevBtn:SetScript("OnClick", function()
            m._macPage = math.max(1, (m._macPage or 1) - 1)
            m:RefreshModal()
        end)
        m._macNextBtn:SetScript("OnClick", function()
            m._macPage = (m._macPage or 1) + 1
            m:RefreshModal()
        end)

        saveMacBtn:SetScript("OnClick", function()
            local ok, resOrErr = ns.Chat:SaveAndSyncAbilityChatMacro({
                key = m._macKey,
                spellName = spellBox:GetText(),
                channelSlash = m._macroChanSlash,
                message = macMsgBox:GetText(),
            })
            if ok then
                m._macKey = ""
                Theme:SetButtonText(macKeyBtn, L["Set Key..."])
                spellBox:SetText("")
                macMsgBox:SetText("")
                if m._keysStatusFs then m._keysStatusFs:SetText("") end
                m._macPage = math.max(1, math.ceil(#ns.Chat:GetAbilityChatMacros() / 4))
                QuickReply:SyncQuickReplyHotkeys()
                m:RefreshModal()
            elseif resOrErr == "combat" then
                if m._keysStatusFs then
                    m._keysStatusFs:SetText("|cffff6b6b" .. L["Leave combat to edit ability shortcuts."] .. "|r")
                else
                    ns:Print(L["Leave combat to edit ability shortcuts."])
                end
            else
                if m._keysStatusFs then
                    m._keysStatusFs:SetText("|cffffd24d" .. L["Enter an ability name and message first."] .. "|r")
                end
                if Compat.Trim(spellBox:GetText() or "") == "" and spellBox.SetFocus then
                    spellBox:SetFocus()
                elseif macMsgBox.SetFocus then
                    macMsgBox:SetFocus()
                end
            end
        end)

        local macRows = {}
        for i = 1, 4 do
            local row = CreateFrame("Frame", nil, panelKeys)
            row:SetSize(520, 22)
            row:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -72 - ((i - 1) * 24))
            local rBg = row:CreateTexture(nil, "BACKGROUND")
            rBg:SetAllPoints()
            rBg:SetColorTexture(1, 1, 1, (i % 2 == 1) and 0.04 or 0.02)
            local delB = Theme:CreateButton(row, 22, 19, "X", "danger")
            delB:SetPoint("RIGHT", row, "RIGHT", -2, 0)
            local copyB = Theme:CreateButton(row, 60, 19, L["Copy"], "default")
            Theme:AutoFitButton(copyB, 56, 12, 100)
            copyB:SetPoint("RIGHT", delB, "LEFT", -4, 0)
            local txtFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txtFs:SetPoint("LEFT", row, "LEFT", 6, 0)
            txtFs:SetPoint("RIGHT", copyB, "LEFT", -6, 0)
            txtFs:SetJustifyH("LEFT")
            txtFs:SetWordWrap(false)
            copyB:SetScript("OnClick", function()
                local list = ns.Chat:GetAbilityChatMacros()
                local rec = list[row._itemIndex or i]
                if rec and ns.UI and ns.UI.OpenCopyModal then
                    local body = ns.Chat:BuildAbilityMacroBody(rec.spellName, rec.channelSlash, rec.message)
                    ns.UI:OpenCopyModal(body, L["Copy Macro"], L["Press Ctrl+C to copy this macro into Blizzard's Macro window if you prefer placing it on an action bar slot."])
                end
            end)
            delB:SetScript("OnClick", function()
                ns.Chat:RemoveAbilityChatMacro(row._itemIndex or i)
                QuickReply:SyncQuickReplyHotkeys()
                m:RefreshModal()
            end)
            row.txtFs = txtFs
            row.delB = delB
            row.copyB = copyB
            macRows[i] = row
        end

        -- Section B: Direct Hotkeys
        local hkTitle = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hkTitle:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -176)
        hkTitle:SetText("|cff6ec1e4" .. L["Direct Quick-Reply Keyboard Shortcuts (Out of Combat)"] .. "|r")

        m._hkKey = ""
        m._hkTarget = "active"
        local keyCapBtn = Theme:CreateButton(panelKeys, 114, 22, L["Set Key..."], "default")
        Theme:AutoFitButton(keyCapBtn, 104, 14, 154)
        keyCapBtn:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -194)
        keyCapBtn:EnableKeyboard(false)
        keyCapBtn:SetScript("OnClick", function(selfBtn)
            if InCombatLockdown and InCombatLockdown() then
                ns:Print(L["In Combat"])
                return
            end
            Theme:SetButtonText(selfBtn, L["Press a key..."])
            selfBtn:EnableKeyboard(true)
            selfBtn:SetScript("OnKeyDown", function(_, key)
                if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
                    return
                end
                selfBtn:EnableKeyboard(false)
                selfBtn:SetScript("OnKeyDown", nil)
                if key == "ESCAPE" then
                    m._hkKey = ""
                    Theme:SetButtonText(selfBtn, L["Set Key..."])
                    return
                end
                local mods = ""
                if IsAltKeyDown and IsAltKeyDown() then mods = mods .. "ALT-" end
                if IsControlKeyDown and IsControlKeyDown() then mods = mods .. "CTRL-" end
                if IsShiftKeyDown and IsShiftKeyDown() then mods = mods .. "SHIFT-" end
                m._hkKey = mods .. tostring(key)
                Theme:SetButtonText(selfBtn, m._hkKey)
            end)
        end)

        local hkTargetChoices = {
            { id = "active", label = L["Active Tab"] },
            { id = "ch:party", label = "/p (" .. L["Party"] .. ")" },
            { id = "ch:raid", label = "/ra (" .. L["Raid"] .. ")" },
            { id = "ch:instance", label = "/i (" .. L["Instance"] .. ")" },
            { id = "ch:guild", label = "/g (" .. L["Guild"] .. ")" },
            { id = "ch:officer", label = "/o (" .. L["Officer"] .. ")" },
            { id = "ch:say", label = "/s (" .. L["Say"] .. ")" },
            { id = "ch:yell", label = "/y (" .. L["Yell"] .. ")" },
            { id = "ch:pub:1", label = "/1 (" .. L["General"] .. ")" },
            { id = "ch:pub:2", label = "/2 (" .. L["Trade"] .. ")" },
            { id = "ch:pub:3", label = "/3 (" .. L["Defense"] .. ")" },
            { id = "last_whisper", label = L["Last Whisper"] },
        }
        local hkTargetBtn = Theme:CreateButton(panelKeys, 128, 22, L["Active Tab"], "default")
        Theme:AutoFitButton(hkTargetBtn, 118, 14, 178)
        hkTargetBtn:SetPoint("LEFT", keyCapBtn, "RIGHT", 6, 0)
        hkTargetBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                for _, tc in ipairs(hkTargetChoices) do
                    root:CreateButton(tc.label, function()
                        m._hkTarget = tc.id
                        Theme:SetButtonText(hkTargetBtn, tc.label)
                    end)
                end
            end)
        end)

        local saveHkBtn = Theme:CreateButton(panelKeys, 88, 22, "+ " .. L["Save"], "primary")
        Theme:AutoFitButton(saveHkBtn, 84, 14, 142)
        saveHkBtn:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", 0, -220)

        local hkMsgBox = Theme:CreateEditBox(panelKeys, { width = 374, height = 22, maxLetters = 160, placeholder = L["Quick phrase to send on keypress..."] })
        hkMsgBox:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -220)
        hkMsgBox:SetPoint("RIGHT", saveHkBtn, "LEFT", -6, 0)
        m.hkMsgBox = hkMsgBox

        m._hkPage = 1
        m._hkNextBtn = Theme:CreateButton(panelKeys, 20, 17, ">", "default")
        m._hkNextBtn:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", 0, -174)
        m._hkPageFs = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        m._hkPageFs:SetPoint("RIGHT", m._hkNextBtn, "LEFT", -4, 0)
        m._hkPageFs:SetText("1/1")
        m._hkPrevBtn = Theme:CreateButton(panelKeys, 20, 17, "<", "default")
        m._hkPrevBtn:SetPoint("RIGHT", m._hkPageFs, "LEFT", -4, 0)
        hkTitle:SetPoint("RIGHT", m._hkPrevBtn, "LEFT", -6, 0)
        hkTitle:SetJustifyH("LEFT")
        hkTitle:SetWordWrap(false)
        m._hkPrevBtn:SetScript("OnClick", function()
            m._hkPage = math.max(1, (m._hkPage or 1) - 1)
            m:RefreshModal()
        end)
        m._hkNextBtn:SetScript("OnClick", function()
            m._hkPage = (m._hkPage or 1) + 1
            m:RefreshModal()
        end)

        m._keysStatusFs = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        m._keysStatusFs:SetPoint("BOTTOMLEFT", panelKeys, "BOTTOMLEFT", 2, 2)
        m._keysStatusFs:SetPoint("BOTTOMRIGHT", panelKeys, "BOTTOMRIGHT", -2, 2)
        m._keysStatusFs:SetJustifyH("LEFT")
        m._keysStatusFs:SetWordWrap(false)
        m._keysStatusFs:SetText("")

        saveHkBtn:SetScript("OnClick", function()
            local ok, errCode = ns.Chat:SaveQuickReplyHotkey({ key = m._hkKey, target = m._hkTarget, text = hkMsgBox:GetText() })
            if ok then
                m._hkKey = ""
                Theme:SetButtonText(keyCapBtn, L["Set Key..."])
                hkMsgBox:SetText("")
                if m._keysStatusFs then m._keysStatusFs:SetText("") end
                m._hkPage = math.max(1, math.ceil(#ns.Chat:GetQuickReplyHotkeys() / 4))
                QuickReply:SyncQuickReplyHotkeys()
                m:RefreshModal()
            else
                if m._keysStatusFs then
                    m._keysStatusFs:SetText("|cffffd24d" .. L["Press Set Key and enter a message first."] .. "|r")
                end
                if errCode == "missing_text" and hkMsgBox.SetFocus then
                    hkMsgBox:SetFocus()
                end
            end
        end)

        local hkRows = {}
        for i = 1, 4 do
            local row = CreateFrame("Frame", nil, panelKeys)
            row:SetSize(520, 22)
            row:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 0, -248 - ((i - 1) * 24))
            local rBg = row:CreateTexture(nil, "BACKGROUND")
            rBg:SetAllPoints()
            rBg:SetColorTexture(1, 1, 1, (i % 2 == 1) and 0.04 or 0.02)
            local delB = Theme:CreateButton(row, 22, 19, "X", "danger")
            delB:SetPoint("RIGHT", row, "RIGHT", -2, 0)
            local txtFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txtFs:SetPoint("LEFT", row, "LEFT", 6, 0)
            txtFs:SetPoint("RIGHT", delB, "LEFT", -6, 0)
            txtFs:SetJustifyH("LEFT")
            txtFs:SetWordWrap(false)
            delB:SetScript("OnClick", function()
                ns.Chat:RemoveQuickReplyHotkey(row._itemIndex or i)
                QuickReply:SyncQuickReplyHotkeys()
                m:RefreshModal()
            end)
            row.txtFs = txtFs
            row.delB = delB
            hkRows[i] = row
        end

        local macEmptyFs = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        macEmptyFs:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 4, -84)
        macEmptyFs:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", -4, -84)
        macEmptyFs:SetJustifyH("LEFT")
        macEmptyFs:SetWordWrap(true)
        macEmptyFs:SetText(L["No saved shortcuts yet — fill the fields above and click + Save."])

        local hkEmptyFs = panelKeys:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        hkEmptyFs:SetPoint("TOPLEFT", panelKeys, "TOPLEFT", 4, -260)
        hkEmptyFs:SetPoint("TOPRIGHT", panelKeys, "TOPRIGHT", -4, -260)
        hkEmptyFs:SetJustifyH("LEFT")
        hkEmptyFs:SetWordWrap(true)
        hkEmptyFs:SetText(L["No saved shortcuts yet — fill the fields above and click + Save."])

        local hkTargetLabels = {}
        for _, tc in ipairs(hkTargetChoices) do
            hkTargetLabels[tc.id] = tc.label
        end

        m:HookScript("OnHide", function()
            if macKeyBtn then
                macKeyBtn:EnableKeyboard(false)
                macKeyBtn:SetScript("OnKeyDown", nil)
                Theme:SetButtonText(macKeyBtn, (m._macKey and m._macKey ~= "") and m._macKey or L["Set Key..."])
            end
            if keyCapBtn then
                keyCapBtn:EnableKeyboard(false)
                keyCapBtn:SetScript("OnKeyDown", nil)
                Theme:SetButtonText(keyCapBtn, (m._hkKey and m._hkKey ~= "") and m._hkKey or L["Set Key..."])
            end
            if m._keysStatusFs then
                m._keysStatusFs:SetText("")
            end
        end)

        function m:ApplyTheme()
            local p = Theme.GetPalette and Theme:GetPalette() or nil
            Theme:ApplyBackdrop(m, "window", p)
            if m._solidOpaqueBg then
                local bg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
                m._solidOpaqueBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
            end
            if m.titleFs and p then
                local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
                m.titleFs:SetTextColor(gc[1], gc[2], gc[3])
            end
            Theme:StyleButton(closeBtn, "default")
            if helpBtn and helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
            Theme:StyleButton(addReplyBtn, "primary")
            Theme:StyleButton(resetReplyBtn, "default")
            Theme:StyleButton(macKeyBtn, "default")
            Theme:StyleButton(pickSpellBtn, "default")
            Theme:StyleButton(macChanBtn, "default")
            Theme:StyleButton(saveMacBtn, "primary")
            Theme:StyleButton(keyCapBtn, "default")
            Theme:StyleButton(hkTargetBtn, "default")
            Theme:StyleButton(saveHkBtn, "primary")
            if m._macPrevBtn then Theme:StyleButton(m._macPrevBtn, "default") end
            if m._macNextBtn then Theme:StyleButton(m._macNextBtn, "default") end
            if m._hkPrevBtn then Theme:StyleButton(m._hkPrevBtn, "default") end
            if m._hkNextBtn then Theme:StyleButton(m._hkNextBtn, "default") end
            if Theme.StyleEditBox then
                if m.addReplyBox then Theme:StyleEditBox(m.addReplyBox) end
                if m.spellBox then Theme:StyleEditBox(m.spellBox) end
                if m.macMsgBox then Theme:StyleEditBox(m.macMsgBox) end
                if m.hkMsgBox then Theme:StyleEditBox(m.hkMsgBox) end
            end
            for _, r in ipairs(replyRows) do
                if r.delB then Theme:StyleButton(r.delB, "danger") end
            end
            for _, r in ipairs(macRows) do
                if r.delB then Theme:StyleButton(r.delB, "danger") end
                if r.copyB then Theme:StyleButton(r.copyB, "default") end
            end
            for _, r in ipairs(hkRows) do
                if r.delB then Theme:StyleButton(r.delB, "danger") end
            end
            local isRep = (m._activeTab ~= "keys")
            Theme:StyleButton(tabReplies, "tab")
            Theme:SetButtonActive(tabReplies, isRep, "tab")
            Theme:StyleButton(tabKeys, "tab")
            Theme:SetButtonActive(tabKeys, not isRep, "tab")
            for _, cb in ipairs(ctxBtns) do
                Theme:StyleButton(cb, (cb._ctxId == m._selCtx) and "primary" or "default")
            end
        end

        function m:SelectTab(tabName)
            m._activeTab = tabName or "replies"
            if macKeyBtn then
                macKeyBtn:EnableKeyboard(false)
                macKeyBtn:SetScript("OnKeyDown", nil)
                Theme:SetButtonText(macKeyBtn, (m._macKey and m._macKey ~= "") and m._macKey or L["Set Key..."])
            end
            if keyCapBtn then
                keyCapBtn:EnableKeyboard(false)
                keyCapBtn:SetScript("OnKeyDown", nil)
                Theme:SetButtonText(keyCapBtn, (m._hkKey and m._hkKey ~= "") and m._hkKey or L["Set Key..."])
            end
            if m._keysStatusFs then
                m._keysStatusFs:SetText("")
            end
            local isRep = (m._activeTab == "replies")
            panelReplies:SetShown(isRep)
            panelKeys:SetShown(not isRep)
            Theme:StyleButton(tabReplies, isRep and "primary" or "default")
            Theme:StyleButton(tabKeys, (not isRep) and "primary" or "default")
            m:RefreshModal()
        end
        tabReplies:SetScript("OnClick", function() m:SelectTab("replies") end)
        tabKeys:SetScript("OnClick", function() m:SelectTab("keys") end)

        function m:RefreshModal()
            for _, cb in ipairs(ctxBtns) do
                Theme:StyleButton(cb, (cb._ctxId == m._selCtx) and "primary" or "default")
            end
            local rList = ns.Chat:GetQuickRepliesForContext(m._selCtx)
            for i = 1, #replyRows do
                local r = replyRows[i]
                local txt = rList[i]
                if txt then
                    r.txtFs:SetText(txt)
                    r:Show()
                else
                    r:Hide()
                end
            end
            local mList = ns.Chat:GetAbilityChatMacros()
            local macPages = math.max(1, math.ceil(#mList / #macRows))
            m._macPage = math.max(1, math.min(macPages, m._macPage or 1))
            local macOffset = (m._macPage - 1) * #macRows
            for i = 1, #macRows do
                local r = macRows[i]
                local idx = macOffset + i
                local rec = mList[idx]
                r._itemIndex = idx
                if rec then
                    local keyTag = (rec.key and rec.key ~= "") and ("|cff6ec1e4[" .. tostring(rec.key) .. "]|r ") or ""
                    r.txtFs:SetText(keyTag .. "|cffffd24d" .. tostring(rec.spellName) .. "|r -> " .. tostring(rec.channelSlash) .. ": " .. tostring(rec.message))
                    r:Show()
                else
                    r:Hide()
                end
            end
            if m._macPrevBtn and m._macNextBtn and m._macPageFs then
                local showMacPager = (#mList > #macRows)
                m._macPrevBtn:SetShown(showMacPager)
                m._macNextBtn:SetShown(showMacPager)
                m._macPageFs:SetShown(showMacPager)
                if showMacPager then
                    m._macPageFs:SetText(string.format("%d/%d", m._macPage, macPages))
                    m._macPrevBtn:SetEnabled(m._macPage > 1)
                    m._macNextBtn:SetEnabled(m._macPage < macPages)
                end
            end
            macEmptyFs:SetShown(#mList == 0)
            local kList = ns.Chat:GetQuickReplyHotkeys()
            local hkPages = math.max(1, math.ceil(#kList / #hkRows))
            m._hkPage = math.max(1, math.min(hkPages, m._hkPage or 1))
            local hkOffset = (m._hkPage - 1) * #hkRows
            for i = 1, #hkRows do
                local r = hkRows[i]
                local idx = hkOffset + i
                local rec = kList[idx]
                r._itemIndex = idx
                if rec then
                    local tgtLbl = hkTargetLabels[rec.target] or tostring(rec.target or L["Active Tab"])
                    r.txtFs:SetText("|cff6ec1e4[" .. tostring(rec.key) .. "]|r |cff9da7b5(" .. tgtLbl .. ")|r -> " .. tostring(rec.text))
                    r:Show()
                else
                    r:Hide()
                end
            end
            if m._hkPrevBtn and m._hkNextBtn and m._hkPageFs then
                local showHkPager = (#kList > #hkRows)
                m._hkPrevBtn:SetShown(showHkPager)
                m._hkNextBtn:SetShown(showHkPager)
                m._hkPageFs:SetShown(showHkPager)
                if showHkPager then
                    m._hkPageFs:SetText(string.format("%d/%d", m._hkPage, hkPages))
                    m._hkPrevBtn:SetEnabled(m._hkPage > 1)
                    m._hkNextBtn:SetEnabled(m._hkPage < hkPages)
                end
            end
            hkEmptyFs:SetShown(#kList == 0)
        end

        self._configModal = m
        ns.RegisterEvent(m, "PLAYER_REGEN_DISABLED", function()
            if macKeyBtn then
                macKeyBtn:EnableKeyboard(false)
                macKeyBtn:SetScript("OnKeyDown", nil)
                Theme:SetButtonText(macKeyBtn, (m._macKey and m._macKey ~= "") and m._macKey or L["Set Key..."])
            end
            if keyCapBtn then
                keyCapBtn:EnableKeyboard(false)
                keyCapBtn:SetScript("OnKeyDown", nil)
                Theme:SetButtonText(keyCapBtn, (m._hkKey and m._hkKey ~= "") and m._hkKey or L["Set Key..."])
            end
        end)
    end

    local mod = self._configModal
    mod._selCtx = ns.Chat:ResolveQuickReplyContext(QuickReply.activeKey)
    Theme:PrepareTopOverlayModal(mod, 855)
    if mod.ApplyTheme then
        mod:ApplyTheme()
    end
    mod:SelectTab(initialTab or "replies")
    if Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(mod, 8)
    end
    mod:Show()
    mod:Raise()
    if Theme.PromptWindowTutorial then
        Theme:PromptWindowTutorial({
            tutorialKey = "winPrompt_qrConfig",
            title = L["Quick Replies & Shortcuts"],
            guideSpec = {
                key = "qr_config",
                title = L["Quick Replies & Shortcuts Guide"],
                steps = {
                    {
                        title = L["Quick Replies & Shortcuts Guide"],
                        text = L["Edit channel phrases or create 1-click Ability+Chat combat macros."],
                        target = mod,
                    },
                },
            },
            isWindowVisible = function() return mod:IsShown() end,
        })
    end
end
