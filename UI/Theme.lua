local _, ns = ...

local L = ns.L
local Theme = {}
ns.Theme = Theme

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local listeners = {}
local decoratedHeaders = setmetatable({}, { __mode = "k" })
local autoFitButtons = setmetatable({}, { __mode = "k" })
local closeButtons = setmetatable({}, { __mode = "k" })
local officialPortraits = setmetatable({}, { __mode = "k" })

function Theme:HasAtlas(atlasName)
    return C_Texture and C_Texture.GetAtlasInfo and atlasName and C_Texture.GetAtlasInfo(atlasName) ~= nil
end

local function HasAtlas(atlasName)
    return Theme:HasAtlas(atlasName)
end

Theme.PALETTES = {
    dark = {
        key = "dark",
        windowBg = { 0.055, 0.065, 0.088, 1.0 },
        windowBorder = { 0.24, 0.30, 0.39, 1.0 },
        headerBg = { 0.085, 0.105, 0.145, 1.0 },
        surfaceBg = { 0.085, 0.105, 0.145, 1.0 },
        surfaceBorder = { 0.21, 0.27, 0.35, 1.0 },
        insetBg = { 0.045, 0.055, 0.075, 1.0 },
        rowBg = { 0.10, 0.125, 0.17, 0.68 },
        rowAltBg = { 0.075, 0.090, 0.125, 0.68 },
        rowHoverBg = { 0.16, 0.22, 0.30, 0.92 },
        rowSelectedBg = { 0.14, 0.28, 0.44, 0.92 },
        accent = { 0.24, 0.68, 0.98, 1.0 },
        accentDim = { 0.13, 0.36, 0.56, 1.0 },
        accentBorder = { 0.34, 0.76, 1.0, 1.0 },
        btnBg = { 0.14, 0.175, 0.23, 1.0 },
        btnHoverBg = { 0.20, 0.26, 0.34, 1.0 },
        btnBorder = { 0.30, 0.36, 0.45, 1.0 },
        dangerBg = { 0.42, 0.14, 0.14, 1.0 },
        dangerHoverBg = { 0.58, 0.18, 0.18, 1.0 },
        dangerBorder = { 0.75, 0.25, 0.25, 1.0 },
        text = { 0.94, 0.96, 0.99 },
        textGold = { 0.98, 0.82, 0.36 },
        textMuted = { 0.68, 0.74, 0.82 },
        textDim = { 0.52, 0.58, 0.66 },
        online = { 0.24, 0.85, 0.45 },
        offline = { 0.52, 0.55, 0.60 },
        unknown = { 0.95, 0.74, 0.22 },
        nearby = { 0.30, 0.78, 0.98 },
        scrollTrack = { 0.07, 0.08, 0.10, 0.75 },
        scrollThumb = { 0.30, 0.37, 0.48, 0.90 },
        scrollThumbHover = { 0.42, 0.52, 0.66, 1.0 },
    },
    native = {
        key = "native",
        windowBg = { 0.11, 0.10, 0.09, 1.0 },
        windowBorder = { 0.56, 0.48, 0.31, 1.0 },
        headerBg = { 0.16, 0.14, 0.11, 1.0 },
        surfaceBg = { 0.14, 0.13, 0.11, 1.0 },
        surfaceBorder = { 0.45, 0.39, 0.26, 1.0 },
        insetBg = { 0.08, 0.07, 0.06, 1.0 },
        rowBg = { 0.15, 0.14, 0.11, 0.68 },
        rowAltBg = { 0.12, 0.11, 0.09, 0.68 },
        rowHoverBg = { 0.25, 0.22, 0.16, 0.92 },
        rowSelectedBg = { 0.33, 0.26, 0.13, 0.92 },
        accent = { 0.86, 0.68, 0.22, 1.0 },
        accentDim = { 0.44, 0.33, 0.11, 1.0 },
        accentBorder = { 0.92, 0.76, 0.31, 1.0 },
        btnBg = { 0.22, 0.18, 0.13, 1.0 },
        btnHoverBg = { 0.32, 0.26, 0.18, 1.0 },
        btnBorder = { 0.58, 0.49, 0.31, 1.0 },
        dangerBg = { 0.44, 0.15, 0.13, 1.0 },
        dangerHoverBg = { 0.60, 0.20, 0.17, 1.0 },
        dangerBorder = { 0.78, 0.30, 0.26, 1.0 },
        text = { 0.98, 0.94, 0.84 },
        textGold = { 1.0, 0.84, 0.24 },
        textMuted = { 0.80, 0.74, 0.62 },
        textDim = { 0.58, 0.53, 0.45 },
        online = { 0.25, 0.88, 0.42 },
        offline = { 0.56, 0.54, 0.49 },
        unknown = { 0.98, 0.78, 0.24 },
        nearby = { 0.35, 0.80, 1.0 },
        scrollTrack = { 0.09, 0.08, 0.06, 0.80 },
        scrollThumb = { 0.52, 0.44, 0.28, 0.92 },
        scrollThumbHover = { 0.74, 0.62, 0.38, 1.0 },
    },
    blizzard = {
        key = "blizzard",
        windowBg = { 0.09, 0.085, 0.075, 1.0 },
        windowBorder = { 0.56, 0.48, 0.30, 1.0 },
        headerBg = { 0.07, 0.065, 0.055, 1.0 },
        surfaceBg = { 0.07, 0.065, 0.06, 1.0 },
        surfaceBorder = { 0.44, 0.39, 0.30, 1.0 },
        insetBg = { 0.04, 0.038, 0.036, 1.0 },
        rowBg = { 0.09, 0.085, 0.08, 0.16 },
        rowAltBg = { 0.02, 0.02, 0.02, 0.30 },
        rowHoverBg = { 0.30, 0.23, 0.08, 0.40 },
        rowSelectedBg = { 0.38, 0.20, 0.06, 0.55 },
        accent = { 0.72, 0.16, 0.13, 1.0 },
        accentDim = { 0.48, 0.10, 0.08, 1.0 },
        accentBorder = { 0.94, 0.78, 0.24, 1.0 },
        btnBg = { 0.22, 0.22, 0.24, 1.0 },
        btnHoverBg = { 0.32, 0.32, 0.36, 1.0 },
        btnBorder = { 0.55, 0.50, 0.40, 1.0 },
        dangerBg = { 0.46, 0.11, 0.10, 1.0 },
        dangerHoverBg = { 0.64, 0.15, 0.14, 1.0 },
        dangerBorder = { 0.88, 0.34, 0.26, 1.0 },
        text = { 1.0, 0.95, 0.84 },
        textGold = { 1.0, 0.82, 0.0 },
        textMuted = { 0.82, 0.78, 0.70 },
        textDim = { 0.58, 0.55, 0.49 },
        online = { 0.20, 0.88, 0.38 },
        offline = { 0.54, 0.54, 0.58 },
        unknown = { 0.98, 0.78, 0.24 },
        nearby = { 0.35, 0.80, 1.0 },
        scrollTrack = { 0.03, 0.03, 0.03, 0.68 },
        scrollThumb = { 0.56, 0.45, 0.24, 0.88 },
        scrollThumbHover = { 0.90, 0.72, 0.28, 1.0 },
    },
}

local BACKDROP_SPEC = {
    bgFile = WHITE8X8,
    edgeFile = WHITE8X8,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local FLAT_BACKDROP_SPEC = {
    bgFile = WHITE8X8,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

Theme._SC = {
    defWindowBg = { 0.08, 0.08, 0.08, 1.0 },
    defAccent = { 0.3, 0.7, 1.0 },
    defAccentBorder = { 0.35, 0.78, 1.0 },
    blizzRow = { 0.085, 0.078, 0.070 },
    blizzRowAlt = { 0.055, 0.050, 0.045 },
    blizzListSurf = { 0.22, 0.17, 0.08 },
    blizzWinBg = { 0.08, 0.075, 0.07 },
    blizzWinBr = { 0.86, 0.80, 0.68 },
    blizzModernWinBr = { 0.90, 0.78, 0.48 },
    blizzHdrBg = { 0.085, 0.08, 0.07 },
    blizzHdrBr = { 0.46, 0.38, 0.22 },
    blizzInsetBg = { 0.048, 0.045, 0.042 },
    blizzInsetBr = { 0.36, 0.30, 0.19 },
    blizzSurfBg = { 0.075, 0.068, 0.060 },
    blizzSurfBr = { 0.44, 0.36, 0.22 },
    navDisBg = { 0.06, 0.055, 0.050, 0.55 },
    navDisBr = { 0.16, 0.15, 0.14, 0.30 },
    navActBg = { 0.24, 0.17, 0.07, 0.95 },
    navActBr = { 0.84, 0.66, 0.24, 0.90 },
    navActTxt = { 1.0, 0.96, 0.82 },
    navActInd = { 0.98, 0.78, 0.20 },
    navHovBg = { 0.16, 0.13, 0.09, 0.90 },
    navHovBr = { 0.52, 0.42, 0.22, 0.75 },
    navHovTxt = { 1.0, 0.92, 0.65 },
    navBlizzBg = { 0.085, 0.078, 0.070, 0.78 },
    navDarkBg = { 0.08, 0.09, 0.12, 0.65 },
    navBlizzBr = { 0.26, 0.22, 0.15, 0.55 },
    navDarkBr = { 0.16, 0.20, 0.26, 0.55 },
    navBlizzTxt = { 0.88, 0.82, 0.68 },
    togDefAc = { 0.96, 0.76, 0.22 },
    togDisBg = { 0.06, 0.065, 0.075, 0.92 },
    togDisBr = { 0.26, 0.28, 0.32, 0.75 },
    togActTxt = { 1.0, 0.96, 0.84 },
    togOffHovBg = { 0.14, 0.15, 0.17, 0.96 },
    togOffBg = { 0.08, 0.085, 0.095, 0.94 },
    togOffHovBr = { 0.56, 0.60, 0.66, 0.96 },
    togOffBr = { 0.36, 0.38, 0.42, 0.90 },
    togScratchBg = { 0, 0, 0, 0.96 },
    togScratchBr = { 0, 0, 0, 1.0 },
    btnDisBlizzBg = { 0.07, 0.065, 0.06, 0.88 },
    btnDisBlizzBr = { 0.24, 0.21, 0.16, 0.75 },
    whiteTxt = { 1.0, 1.0, 1.0 },
    btnActHovBlizzBg = { 0.28, 0.21, 0.09, 0.98 },
    btnActBlizzBg = { 0.21, 0.16, 0.07, 0.96 },
    btnActBlizzBr = { 0.90, 0.72, 0.26, 1.0 },
    btnActBlizzTxt = { 1.0, 0.95, 0.78 },
    btnDangerBlizzTxt = { 1.0, 0.86, 0.82 },
    clearCol = { 0, 0, 0, 0 },
    helpHovTxt = { 1.0, 0.95, 0.72 },
    helpTxt = { 0.84, 0.72, 0.38 },
    ghostHovBlizzBg = { 0.22, 0.17, 0.09, 0.85 },
    ghostHovBlizzBr = { 0.68, 0.54, 0.22, 0.85 },
    ghostHovBlizzTxt = { 1.0, 0.90, 0.55 },
    btnDefHovBlizzBg = { 0.20, 0.17, 0.12, 0.98 },
    btnDefBlizzBg = { 0.12, 0.11, 0.095, 0.96 },
    btnDefHovBlizzBr = { 0.84, 0.66, 0.24, 1.0 },
    btnDefBlizzBr = { 0.40, 0.34, 0.21, 0.92 },
    btnDefBlizzTxt = { 0.94, 0.86, 0.64 },
    inBlizzBg = { 0.055, 0.050, 0.045, 1.0 },
    inBlizzFocBr = { 0.96, 0.78, 0.22, 1.0 },
    inBlizzHovBr = { 0.70, 0.58, 0.34, 1.0 },
    inBlizzDefBr = { 0.46, 0.40, 0.28, 1.0 },
    inBlizzTxt = { 1.0, 0.95, 0.84 },
    quickGoldFb = { 0.85, 0.68, 0.28, 1.0 },
    quickBgFb = { 0.08, 0.08, 0.09, 1.0 },
}

local BLIZZ_DIALOG_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileEdge = true,
    tileSize = 32,
    edgeSize = 18,
    insets = { left = 5, right = 5, top = 5, bottom = 5 },
}

local BLIZZ_SURFACE_BACKDROP = {
    bgFile = WHITE8X8,
    edgeFile = WHITE8X8,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local BLIZZ_MODERN_WIN_BACKDROP = {
    bgFile = WHITE8X8,
    edgeFile = WHITE8X8,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local BLIZZ_INPUT_BACKDROP = {
    bgFile = WHITE8X8,
    edgeFile = WHITE8X8,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local BLIZZ_TAB_BACKDROP = {
    bgFile = WHITE8X8,
    edgeFile = WHITE8X8,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 0 },
}

function Theme:_FlipTexVertical(tex)
    if not (tex and tex.GetTexCoord and tex.SetTexCoord) then
        return
    end
    local ulx, uly, llx, lly, urx, ury, lrx, lry = tex:GetTexCoord()
    if ulx and uly and llx and lly and urx and ury and lrx and lry then
        tex:SetTexCoord(llx, lly, ulx, uly, lrx, lry, urx, ury)
    end
end

function Theme:_ExtractDropdownLabel(rawText)
    local s = tostring(rawText or "")
    local stripped = s:match("^(.-)%s+v$")
    if stripped and stripped ~= "" then
        return stripped, true
    end
    return s, false
end

function Theme:_SyncDropdownArrowVisual(btn, pal, pushed, enabled, hovered)
    if not btn then
        return
    end
    if not btn._scIsDropdown then
        if btn._scDropdownArrow then
            btn._scDropdownArrow:Hide()
        end
        return
    end
    if not btn._scDropdownArrow then
        local layer = btn._textLayer or btn
        local arr = layer:CreateTexture(nil, "OVERLAY", nil, 3)
        arr:SetSize(13, 13)
        btn._scDropdownArrow = arr
    end
    local layer = btn._textLayer or btn
    local arr = btn._scDropdownArrow
    arr:ClearAllPoints()
    arr:SetPoint("RIGHT", layer, "RIGHT", pushed and -4 or -5, pushed and -1 or 0)
    arr:SetTexture(pushed and "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down" or "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arr:SetTexCoord(0.16, 0.84, 0.16, 0.84)
    if not enabled then
        arr:SetVertexColor(0.50, 0.48, 0.44, 0.55)
    elseif self:IsBlizzard(pal) or (pal and pal.key == "native") then
        if hovered then
            arr:SetVertexColor(1.0, 0.96, 0.72, 1.0)
        else
            arr:SetVertexColor(1.0, 0.84, 0.28, 0.96)
        end
    else
        local ac = (pal and pal.accent) or { 0.45, 0.82, 1.0 }
        arr:SetVertexColor(ac[1], ac[2], ac[3], hovered and 1.0 or 0.90)
    end
    arr:Show()
end

function Theme:_ApplyBlizzDropdown(btn, p, hovered, pushed, enabled, bgOp, active)
    if not btn then return end
    if btn._scGradBg then btn._scGradBg:Hide() end
    if btn._scBtnShadow then btn._scBtnShadow:Hide() end
    if btn._scBtnGloss then btn._scBtnGloss:Hide() end
    if btn._scNavIndicator then btn._scNavIndicator:Hide() end
    if btn._scNavBlizzTex then btn._scNavBlizzTex:Hide() end
    if btn.SetBackdrop then
        if btn._scAppliedBackdrop ~= BLIZZ_SURFACE_BACKDROP then
            btn:SetBackdrop(BLIZZ_SURFACE_BACKDROP)
            btn._scAppliedBackdrop = BLIZZ_SURFACE_BACKDROP
        end
        local a = bgOp or 1.0
        if not enabled then
            btn:SetBackdropColor(0.08, 0.075, 0.068, a * 0.82)
            btn:SetBackdropBorderColor(0.30, 0.27, 0.23, 0.72)
        elseif active then
            btn:SetBackdropColor(0.20, 0.16, 0.09, a)
            btn:SetBackdropBorderColor(0.95, 0.78, 0.28, 1.0)
        elseif hovered then
            btn:SetBackdropColor(0.16, 0.135, 0.10, a)
            btn:SetBackdropBorderColor(0.86, 0.70, 0.32, 1.0)
        else
            btn:SetBackdropColor(0.11, 0.095, 0.075, a)
            btn:SetBackdropBorderColor(0.52, 0.43, 0.27, 1.0)
        end
    end
    if btn._scDropHilite == nil and btn.CreateTexture then
        local dh = btn:CreateTexture(nil, "HIGHLIGHT")
        dh:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
        dh:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
        dh:SetTexture(WHITE8X8)
        dh:SetVertexColor(1.0, 0.86, 0.42, 0.12)
        dh:SetBlendMode("ADD")
        btn._scDropHilite = dh
    end
    if btn._scDropHilite then
        btn._scDropHilite:SetShown(enabled == true)
    end
    local dx, dy = (pushed and enabled) and 1 or 0, (pushed and enabled) and -1 or 0
    if btn.label then
        if not btn.label._scBasePt and btn.label.GetPoint then
            local p1, rel, p2, ox, oy = btn.label:GetPoint(1)
            if p1 then
                btn.label._scBasePt = { p1, rel, p2, ox or 0, oy or 0 }
            end
        end
        local bp = btn.label._scBasePt
        if bp then
            btn.label:ClearAllPoints()
            btn.label:SetPoint(bp[1], bp[2] or btn, bp[3] or bp[1], (bp[4] or 0) + dx, (bp[5] or 0) + dy)
        end
        if not enabled then
            btn.label:SetTextColor(0.50, 0.50, 0.50)
        elseif active or hovered then
            btn.label:SetTextColor(1.0, 0.88, 0.34)
        else
            btn.label:SetTextColor(0.95, 0.90, 0.78)
        end
        if not btn._scHasCustomShadow then
            btn._scHasCustomShadow = true
            if btn.label.SetShadowColor then btn.label:SetShadowColor(0, 0, 0, 0.95) end
            if btn.label.SetShadowOffset then btn.label:SetShadowOffset(1, -1) end
        end
    end
    self:_SyncDropdownArrowVisual(btn, p, pushed, enabled, hovered)
end

function Theme:_ResolveBlizzFrameAtlases()
    if self._blizzAtlasProbeDone then
        return self._blizzAtlasProbe
    end
    self._blizzAtlasProbeDone = true
    local probe = {
        hasFolderTabs = HasAtlas("uiframe-activetab-left")
            and HasAtlas("_uiframe-activetab-center")
            and HasAtlas("uiframe-activetab-right")
            and HasAtlas("uiframe-tab-left")
            and HasAtlas("_uiframe-tab-center")
            and HasAtlas("uiframe-tab-right"),
        hasHorizDivider = HasAtlas("Options_HorizontalDivider"),
        hasInsideFrame = HasAtlas("common-insideframe"),
        hasStoneHeader = HasAtlas("groupfinder-Stat-StoneBG"),
        hasStoneBg = HasAtlas("groupfinder-background"),
        hasScrollTrack = HasAtlas("minimal-scrollbar-track-top")
            and HasAtlas("minimal-scrollbar-track-middle")
            and HasAtlas("minimal-scrollbar-track-bottom"),
        hasQuickSlot = HasAtlas("UI-Quickslot2") or HasAtlas("hud-MainMenuBar-slot-background"),
    }
    self._blizzAtlasProbe = probe
    return probe
end

function Theme:HideBlizzWindowChrome(frame)
    if not frame or not frame._scBlizzWinKit then
        return
    end
    local kit = frame._scBlizzWinKit
    for _, reg in pairs(kit) do
        if type(reg) == "table" and reg.Hide then
            reg:Hide()
        end
    end
    if type(frame._scDecoratedRules) == "table" then
        for _, sep in ipairs(frame._scDecoratedRules) do
            if sep and sep.Show then
                sep:Show()
                if sep._refreshRuleFn then sep._refreshRuleFn(sep, self:GetPalette()) end
            end
        end
    end
    frame._scBlizzWinKitSig = nil
end

function Theme:SyncBlizzWindowChrome(frame, kind, pal)
    if not frame or not frame.CreateTexture then
        return
    end
    local isBlizz = self:IsBlizzard(pal)
    local hasHostNine = (frame.blizzChrome ~= nil) or (frame.NineSlice ~= nil) or (frame.TitleBg ~= nil)
    if (not isBlizz) or hasHostNine or frame._scNoBlizzChrome or kind == "none" or frame._scIsChatWindow == true then
        self:HideBlizzWindowChrome(frame)
        return
    end
    local nm = (frame.GetName and frame:GetName()) or ""
    if type(nm) == "string" and (
        nm == "SocialCentralQuickReplyFrame"
        or (nm:find("SocialCentralMsgPreview", 1, true) == 1
            and nm ~= "SocialCentralMsgPreviewSetupModal"
            and nm ~= "SocialCentralMsgPreviewConfirmPopup")
        or nm:find("SocialCentralWorldBubble", 1, true) == 1
        or nm:find("SocialCentralChatAfkBanner", 1, true) == 1
        or nm:find("ChatFrame", 1, true) == 1
    ) then
        self:HideBlizzWindowChrome(frame)
        return
    end

    if (kind == "window" or kind == "inset") and (not frame._scBlizzResizeHooked) and frame.HookScript then
        frame._scBlizzResizeHooked = true
        frame:HookScript("OnSizeChanged", function(selfF)
            if selfF._scLastChromeKind and selfF:IsShown() then
                Theme:SyncBlizzWindowChrome(selfF, selfF._scLastChromeKind, Theme:GetPalette())
            end
        end)
    end
    frame._scLastChromeKind = kind

    local fw = math.floor((frame.GetWidth and frame:GetWidth() or 0) + 0.5)
    local fh = math.floor((frame.GetHeight and frame:GetHeight() or 0) + 0.5)
    local noHdr = frame._scNoBlizzHeader and "NH" or "H"
    local isHeaderWindow = (kind == "window") and (fw >= 220) and (fh >= 120) and (not frame._scNoBlizzHeader)
    local wantInside = (kind == "inset") and (fw >= 64) and (fh >= 48)
    local sig = tostring(kind) .. ":" .. tostring(pal and pal.key or "blizzard") .. ":" .. noHdr .. ":" .. tostring(isHeaderWindow) .. ":" .. tostring(wantInside)
    if frame._scBlizzWinKitSig == sig and frame._scBlizzWinKit then
        return
    end
    frame._scBlizzWinKitSig = sig

    if (not isHeaderWindow) and (not wantInside) then
        self:HideBlizzWindowChrome(frame)
        frame._scBlizzWinKitSig = sig
        return
    end

    local probe = self:_ResolveBlizzFrameAtlases()
    local kit = frame._scBlizzWinKit
    if not kit then
        kit = {}
        frame._scBlizzWinKit = kit
    end

    if isHeaderWindow and probe.hasStoneHeader then
        local hb = kit.headerBand
        if not hb then
            hb = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
            kit.headerBand = hb
        end
        hb:SetAtlas("groupfinder-Stat-StoneBG", false)
        hb:ClearAllPoints()
        hb:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        hb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
        hb:SetHeight(tonumber(frame._scBlizzHeaderH) or 33)
        hb:SetVertexColor(0.56, 0.51, 0.45, 0.94)
        hb:Show()

        local hr = kit.headerRule
        if not hr then
            hr = frame:CreateTexture(nil, "BORDER", nil, 3)
            kit.headerRule = hr
        end
        hr:ClearAllPoints()
        hr:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 5, 1)
        hr:SetPoint("TOPRIGHT", hb, "BOTTOMRIGHT", -5, 1)
        if probe.hasHorizDivider then
            hr:SetAtlas("Options_HorizontalDivider", false)
            hr:SetHeight(4)
            hr:SetVertexColor(0.94, 0.84, 0.58, 0.92)
        else
            hr:SetTexture(WHITE8X8)
            hr:SetHeight(1)
            hr:SetVertexColor(0.58, 0.47, 0.28, 0.72)
        end
        hr:Show()
        if type(frame._scDecoratedRules) == "table" then
            for _, sep in ipairs(frame._scDecoratedRules) do
                if sep and sep.Hide then sep:Hide() end
            end
        end
    else
        if kit.headerBand then kit.headerBand:Hide() end
        if kit.headerRule then kit.headerRule:Hide() end
        if type(frame._scDecoratedRules) == "table" then
            for _, sep in ipairs(frame._scDecoratedRules) do
                if sep and sep.Show then
                    sep:Show()
                    if sep._refreshRuleFn then sep._refreshRuleFn(sep, pal) end
                end
            end
        end
    end

    if wantInside then
        local ins = kit.insideFrame
        if not ins then
            ins = frame:CreateTexture(nil, "BORDER", nil, 4)
            kit.insideFrame = ins
        end
        ins:ClearAllPoints()
        ins:SetAllPoints(frame)
        if probe.hasInsideFrame then
            ins:SetAtlas("common-insideframe", false)
            ins:SetVertexColor(0.74, 0.67, 0.56, 0.48)
        else
            ins:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock")
            ins:SetVertexColor(0.28, 0.25, 0.22, 0.22)
        end
        ins:Show()
    elseif kit.insideFrame then
        kit.insideFrame:Hide()
    end
end

function Theme:ApplyBlizzSlotBevel(slotFrame, r, g, b)
    if not slotFrame or not slotFrame.CreateTexture then
        return
    end
    local pal = self:GetPalette()
    local isBlizz = self:IsBlizzard(pal)
    if not slotFrame._scSlotRing then
        local ring = slotFrame:CreateTexture(nil, "OVERLAY", nil, 2)
        ring:SetPoint("TOPLEFT", slotFrame, "TOPLEFT", -3, 3)
        ring:SetPoint("BOTTOMRIGHT", slotFrame, "BOTTOMRIGHT", 3, -3)
        slotFrame._scSlotRing = ring
    end
    local ring = slotFrame._scSlotRing
    if not isBlizz then
        ring:Hide()
        return
    end
    local setOk = false
    if ring.SetTexture then
        ring:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        ring:SetTexCoord(0.18, 0.82, 0.18, 0.82)
        setOk = true
    end
    if setOk then
        if r and g and b then
            ring:SetVertexColor(r, g, b, 0.96)
        else
            ring:SetVertexColor(0.84, 0.74, 0.52, 0.92)
        end
        ring:Show()
    end
end

--- Return the active skin identifier ("blizzard" | "dark" | "native").
function Theme:GetThemeName()
    local key = ns.db and ns.db.settings and ns.db.settings.theme or "blizzard"
    if self.PALETTES[key] then
        return key
    end
    return "blizzard"
end

--- Return the currently selected palette table.
function Theme:GetPalette()
    local key = ns.db and ns.db.settings and ns.db.settings.theme or "blizzard"
    return self.PALETTES[key] or self.PALETTES.blizzard
end

--- Return true when the official Blizzard game UI style is active.
function Theme:IsBlizzard(palette)
    local p = palette or self:GetPalette()
    return p and p.key == "blizzard"
end

--- Register a callback invoked when the active skin changes.
function Theme:RegisterListener(fn)
    if type(fn) == "function" then
        listeners[#listeners + 1] = fn
    end
end

--- Notify registered UI views to re-apply the current palette.
function Theme:NotifyChanged()
    local pal = self:GetPalette()
    local errHandler = geterrorhandler and geterrorhandler()
    for sep in pairs(decoratedHeaders) do
        if sep and sep._refreshRuleFn then
            local ok, err = pcall(sep._refreshRuleFn, sep, pal)
            if (not ok) and errHandler then
                errHandler(err)
            end
        end
    end
    for cBtn in pairs(closeButtons) do
        if cBtn and cBtn._scSyncCloseFn then
            local ok, err = pcall(cBtn._scSyncCloseFn, cBtn, pal)
            if (not ok) and errHandler then
                errHandler(err)
            end
        end
    end
    for port in pairs(officialPortraits) do
        if port and port._scSyncPortraitFn then
            local ok, err = pcall(port._scSyncPortraitFn, port, pal)
            if (not ok) and errHandler then
                errHandler(err)
            end
        end
    end
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, pal)
        if (not ok) and errHandler then
            errHandler(err)
        end
    end
    if ns and ns.Emit then
        ns:Emit("THEME_CHANGED", pal)
    end
end

local addonFonts = {}
local fontSyncHookFrame

local ROLE_FONT_SPECS = {
    title = { name = "SocialCentralFontTitle", fallback = "GameFontNormalLarge", defaultSize = 16, r = 1.0, g = 0.82, b = 0.0 },
    heading = { name = "SocialCentralFontHeading", fallback = "GameFontNormal", defaultSize = 14, r = 1.0, g = 0.82, b = 0.0 },
    highlight = { name = "SocialCentralFontHighlight", fallback = "GameFontHighlight", defaultSize = 13, r = 1.0, g = 1.0, b = 1.0 },
    body = { name = "SocialCentralFontBody", fallback = "GameFontHighlightSmall", defaultSize = 12, r = 0.95, g = 0.97, b = 1.0 },
    caption = { name = "SocialCentralFontCaption", fallback = "GameFontNormalSmall", defaultSize = 12, r = 1.0, g = 0.82, b = 0.0 },
    meta = { name = "SocialCentralFontMuted", fallback = "GameFontDisableSmall", defaultSize = 11, r = 0.64, g = 0.68, b = 0.75 },
    control = { name = "SocialCentralFontControl", fallback = "GameFontHighlightSmall", defaultSize = 12, r = 1.0, g = 1.0, b = 1.0 },
    chat = { name = "SocialCentralFontChat", fallback = "ChatFontNormal", defaultSize = 14, r = 1.0, g = 1.0, b = 1.0 },
}

local function ResolveNonSecretFallbackString(v)
    if issecretvalue and issecretvalue(v) then
        return nil
    end
    if canaccessvalue and not canaccessvalue(v) then
        return nil
    end
    return type(v) == "string" and v or nil
end

local function ResolveNonSecretFallbackNumber(v)
    if issecretvalue and issecretvalue(v) then
        return nil
    end
    if canaccessvalue and not canaccessvalue(v) then
        return nil
    end
    return type(v) == "number" and v or nil
end

--- Return the player's current official WoW Chat (ChatFrame1) font path, size, and flags safely.
function Theme:GetOfficialChatFontSpec()
    local SafeRef = ns and ns.Safe or nil
    local SafeStr = SafeRef and SafeRef.String or nil
    local SafeNum = SafeRef and SafeRef.Number or nil
    local fPath, fSize, fFlags = nil, nil, ""
    local cf = _G.ChatFrame1
    if cf and cf.GetFont then
        local ok, p, sz, fl = pcall(cf.GetFont, cf)
        local sP = SafeStr and SafeStr(p) or ((not SafeStr) and ResolveNonSecretFallbackString(p) or nil)
        local sSz = SafeNum and SafeNum(sz) or ((not SafeNum) and ResolveNonSecretFallbackNumber(sz) or nil)
        local sFl = SafeStr and SafeStr(fl) or ((not SafeStr) and ResolveNonSecretFallbackString(fl) or "")
        if ok and sP and sP ~= "" then
            fPath = sP
        end
        if ok and sSz and sSz > 0 then
            fSize = sSz
        end
        if ok and sFl then
            fFlags = sFl
        end
    end
    if (not fSize) and _G.GetChatWindowInfo then
        local okW, _, wSz = pcall(_G.GetChatWindowInfo, 1)
        local sSz = SafeNum and SafeNum(wSz) or ((not SafeNum) and ResolveNonSecretFallbackNumber(wSz) or nil)
        if okW and sSz and sSz > 0 then
            fSize = sSz
        end
    end
    if ((not fPath) or (not fSize)) and _G.ChatFontNormal and _G.ChatFontNormal.GetFont then
        local okC, p, sz, fl = pcall(_G.ChatFontNormal.GetFont, _G.ChatFontNormal)
        local sP = SafeStr and SafeStr(p) or ((not SafeStr) and ResolveNonSecretFallbackString(p) or nil)
        local sSz = SafeNum and SafeNum(sz) or ((not SafeNum) and ResolveNonSecretFallbackNumber(sz) or nil)
        local sFl = SafeStr and SafeStr(fl) or ((not SafeStr) and ResolveNonSecretFallbackString(fl) or "")
        if okC and sP and sP ~= "" and (not fPath) then
            fPath = sP
        end
        if okC and sSz and sSz > 0 and (not fSize) then
            fSize = sSz
        end
        if okC and sFl and fFlags == "" then
            fFlags = sFl
        end
    end
    local stdPath = (type(_G.STANDARD_TEXT_FONT) == "string" and _G.STANDARD_TEXT_FONT ~= "")
        and _G.STANDARD_TEXT_FONT
        or "Fonts\\FRIZQT__.TTF"
    if not fPath or fPath == "" then
        fPath = stdPath
    end
    local cleanSz = math.floor((tonumber(fSize) or 14) + 0.5)
    if cleanSz < 8 then cleanSz = 8 end
    if cleanSz > 32 then cleanSz = 32 end
    return fPath, cleanSz, fFlags or ""
end

--- Return the player's current official WoW Chat font size (default 14).
function Theme:GetOfficialChatFontSize()
    local _, sz = self:GetOfficialChatFontSpec()
    return sz or 14
end

local function CreateIsolatedRoleFont(spec)
    if type(spec) ~= "table" or not CreateFont then
        return nil
    end
    local inheritObj = _G[spec.fallback]
    local fo = _G[spec.name]
    if not fo then
        local okC, created = pcall(CreateFont, spec.name)
        fo = okC and created or nil
    end
    if not fo then
        return nil
    end
    _G[spec.name] = fo
    if inheritObj and fo.SetFontObject then
        pcall(fo.SetFontObject, fo, inheritObj)
    end
    local basePath = (_G.STANDARD_TEXT_FONT and _G.STANDARD_TEXT_FONT ~= "") and _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local baseFlags = ""
    if inheritObj and inheritObj.GetFont then
        local ok, p, _, fl = pcall(inheritObj.GetFont, inheritObj)
        if ok and type(p) == "string" and p ~= "" then
            basePath = p
        end
        if ok and type(fl) == "string" then
            baseFlags = fl
        end
    end
    fo._scBasePath = basePath
    fo._scBaseFlags = baseFlags
    if fo.SetFont then
        pcall(fo.SetFont, fo, basePath, spec.defaultSize or 13, baseFlags or "")
    end
    if fo.SetTextColor and spec.r then
        pcall(fo.SetTextColor, fo, spec.r, spec.g, spec.b, 1)
    end
    if fo.SetShadowColor then
        pcall(fo.SetShadowColor, fo, 0, 0, 0, 0.92)
    end
    if fo.SetShadowOffset then
        pcall(fo.SetShadowOffset, fo, 1, -1)
    end
    local valid = false
    if fo.GetFont then
        local okChk, chkPath = pcall(fo.GetFont, fo)
        valid = (okChk and type(chkPath) == "string" and chkPath ~= "")
    end
    fo._scValidFont = valid
    return fo
end

local function EnsureAddonFontObjects()
    if addonFonts._ready then
        return addonFonts
    end
    for role, spec in pairs(ROLE_FONT_SPECS) do
        addonFonts[role] = CreateIsolatedRoleFont(spec)
    end
    addonFonts._ready = true
    return addonFonts
end

--- Return saved SocialCentral window text size (0 = Auto sync with Official Chat, 11..22 = explicit pt).
function Theme:GetUiFontSize()
    local raw = ns and ns.db and ns.db.settings and ns.db.settings.uiFontSize
    if raw == nil and SocialCentralDB and SocialCentralDB.settings then
        raw = SocialCentralDB.settings.uiFontSize
    end
    local n = tonumber(raw) or 0
    if n <= 0 then
        return 0
    end
    n = math.floor(n + 0.5)
    if n < 11 then n = 11 end
    if n > 22 then n = 22 end
    return n
end

--- Return effective base window text size (uses explicit uiFontSize or Official Chat size).
function Theme:GetEffectiveUiBaseFontSize()
    local custom = self:GetUiFontSize()
    if custom > 0 then
        return custom
    end
    local chatSz = self:GetOfficialChatFontSize() or 14
    return math.max(11, math.min(22, chatSz))
end

--- Return addon font spec respecting explicit Window Text Size override when set.
function Theme:GetAddonChatFontSpec()
    local chatPath, chatSz, chatFlags = self:GetOfficialChatFontSpec()
    local custom = self:GetUiFontSize()
    if custom > 0 then
        return chatPath, custom, chatFlags
    end
    return chatPath, chatSz, chatFlags
end

--- Set SocialCentral window text size (0 = Auto, or 11..22 pt) and immediately scale all UI typography.
function Theme:SetUiFontSize(sizeVal, opts)
    local n
    if sizeVal == nil or sizeVal == "auto" or sizeVal == "default" then
        n = 0
    else
        n = math.floor((tonumber(sizeVal) or 0) + 0.5)
        if n <= 0 then
            n = 0
        elseif n < 11 then
            n = 11
        elseif n > 22 then
            n = 22
        end
    end
    local prev = self:GetUiFontSize()
    if ns and ns.db and ns.db.settings then
        ns.db.settings.uiFontSize = n
    elseif SocialCentralDB and SocialCentralDB.settings then
        SocialCentralDB.settings.uiFontSize = n
    end
    self:SyncOfficialFontScale(true)
    if prev ~= n and not (opts and opts.silent) and ns and ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
    end
    return n
end

--- Increment or decrement SocialCentral window text size cleanly within 11..22 pt.
function Theme:StepUiFontSize(delta, opts)
    local step = tonumber(delta) or 0
    local curEff = self:GetEffectiveUiBaseFontSize()
    local nextVal = math.max(11, math.min(22, math.floor(curEff + step + 0.5)))
    return self:SetUiFontSize(nextVal, opts)
end

--- Populate a Blizzard MenuUtil menu/submenu with quick Window Text Size presets and A-/A+ steppers.
function Theme:PopulateUiTextSizeMenu(root, opts)
    if not root then
        return
    end
    local onPick = opts and opts.onPick
    local curUi = self:GetUiFontSize()
    local offSz = self:GetOfficialChatFontSize() or 14
    local effSz = self:GetEffectiveUiBaseFontSize()
    local statusLabel = (curUi > 0)
        and (tostring(curUi) .. "pt")
        or (L["Auto (Chat)"] .. " · " .. tostring(effSz) .. "pt")

    if (not opts) or (opts.showHeader ~= false) then
        if root.CreateTitle then
            local titleDesc = root:CreateTitle(L["Window Text Size"] .. ": " .. statusLabel)
            if self.AttachMenuElevationInitializer then
                self:AttachMenuElevationInitializer(titleDesc, opts and opts.owner)
            end
        end
    end

    local function NotifyPick()
        if type(onPick) == "function" then
            pcall(onPick)
        end
    end

    if root.CreateButton then
        local decLbl = (effSz <= 11)
            and ("|cff8892a0A-  " .. L["Decrease Text Size"] .. " (11pt)|r")
            or ("A-  " .. L["Decrease Text Size"])
        local decDesc = root:CreateButton(decLbl, function()
            self:StepUiFontSize(-1)
            NotifyPick()
        end)
        if self.AttachMenuElevationInitializer then
            self:AttachMenuElevationInitializer(decDesc, opts and opts.owner)
        end
        local incLbl = (effSz >= 22)
            and ("|cff8892a0A+  " .. L["Increase Text Size"] .. " (22pt)|r")
            or ("A+  " .. L["Increase Text Size"])
        root:CreateButton(incLbl, function()
            self:StepUiFontSize(1)
            NotifyPick()
        end)
    end
    if root.CreateDivider then
        root:CreateDivider()
    end

    local presets = {
        { val = 0, label = L["Auto (Sync with Official Chat)"] .. " (" .. tostring(offSz) .. "pt)" },
        { val = 12, label = L["Small"] .. " (12pt)" },
        { val = 14, label = L["Medium"] .. " (14pt)" },
        { val = 16, label = L["Large"] .. " (16pt)" },
        { val = 18, label = L["Extra Large"] .. " (18pt)" },
        { val = 20, label = "20pt" },
        { val = 22, label = "22pt" },
    }
    local addRadio = root.CreateRadio or root.CreateCheckbox
    for _, opt in ipairs(presets) do
        local pVal = opt.val
        if addRadio then
            addRadio(root, opt.label, function()
                return self:GetUiFontSize() == pVal
            end, function()
                self:SetUiFontSize(pVal)
                NotifyPick()
            end)
        elseif root.CreateButton then
            root:CreateButton(opt.label, function()
                self:SetUiFontSize(pVal)
                NotifyPick()
            end)
        end
    end

    if (not opts) or (opts.showSettingsLink ~= false) then
        if root.CreateDivider then
            root:CreateDivider()
        end
        if root.CreateButton then
            root:CreateButton(L["Text Size in Settings..."], function()
                NotifyPick()
                if ns and ns.Settings and ns.Settings.Open then
                    ns.Settings:Open("general", "textSize")
                end
            end)
        end
    end
end

--- Create a crisp, auto-fitted 'Aa' header button that opens the shared Window Text Size menu.
function Theme:CreateHeaderTextSizeButton(parent, opts)
    if not (parent and self.CreateButton) then
        return nil
    end
    local h = (opts and opts.height) or 22
    local minW = (opts and opts.minWidth) or 26
    local maxW = (opts and opts.maxWidth) or 42
    local tipAnchor = (opts and opts.tooltipAnchor) or "ANCHOR_BOTTOMLEFT"
    local onPick = opts and opts.onPick
    local btn = self:CreateButton(parent, minW, h, "Aa", "default")
    btn._scCenterLabel = true
    if self.AutoFitButton then
        self:AutoFitButton(btn, minW, 8, maxW)
    end
    btn:SetHeight(h)
    btn:SetScript("OnClick", function(selfBtn)
        if MenuUtil and MenuUtil.CreateContextMenu and self.PopulateUiTextSizeMenu then
            local menuObj = MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                self:PopulateUiTextSizeMenu(root, { onPick = onPick, owner = selfBtn })
            end)
            if self.ElevateMenuObject then
                self:ElevateMenuObject(menuObj, selfBtn)
            end
        elseif ns and ns.Settings and ns.Settings.Open then
            ns.Settings:Open("general", "textSize")
        end
    end)
    btn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, tipAnchor)
        GameTooltip:ClearLines()
        local curUi = self.GetUiFontSize and self:GetUiFontSize() or 0
        local effUi = self.GetEffectiveUiBaseFontSize and self:GetEffectiveUiBaseFontSize() or 14
        local curTxt = (curUi > 0) and (tostring(curUi) .. "pt") or (L["Auto (Chat)"] .. " · " .. tostring(effUi) .. "pt")
        GameTooltip:SetText(L["Window Text Size"] .. ": " .. curTxt, 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Click to adjust text size across all SocialCentral windows (A- / A+, presets, or Auto)."], 0.90, 0.94, 0.98, true)
        GameTooltip:Show()
    end)
    btn:HookScript("OnLeave", function(selfBtn)
        if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(selfBtn)) then
            GameTooltip:Hide()
        end
    end)
    return btn
end

--- Recalculate SocialCentral's private typography hierarchy from Official WoW Chat or custom UI text size.
function Theme:SyncOfficialFontScale(force)
    local fonts = EnsureAddonFontObjects()
    local chatPath, chatSz, chatFlags = self:GetOfficialChatFontSpec()
    local customUi = self:GetUiFontSize()
    local sig = tostring(chatPath) .. ":" .. tostring(chatSz) .. ":" .. tostring(chatFlags) .. ":u" .. tostring(customUi)
    if (not force) and self._lastFontSyncSig == sig then
        return false
    end
    self._lastFontSyncSig = sig
    self._fontScaleRev = (self._fontScaleRev or 0) + 1

    local effectiveChatSz = (customUi > 0) and customUi or (tonumber(chatSz) or 14)
    local uiBase = math.max(11, math.min(22, effectiveChatSz))
    local specSizes = {
        title = math.max(14, math.min(24, math.floor(uiBase + 2 + 0.5))),
        heading = math.max(12, math.min(21, math.floor(uiBase + 0.5))),
        highlight = math.max(11, math.min(20, math.floor((uiBase * 0.94) + 0.5))),
        body = math.max(11, math.min(19, math.floor((uiBase * 0.90) + 0.5))),
        caption = math.max(11, math.min(18, math.floor((uiBase * 0.86) + 0.5))),
        meta = math.max(10, math.min(17, math.floor((uiBase * 0.82) + 0.5))),
        control = math.max(10, math.min(15, math.floor((uiBase * 0.80) + 0.5))),
    }
    self._roleSizes = specSizes
    self._roleSizes.chat = effectiveChatSz

    for role, targetSz in pairs(specSizes) do
        local fo = fonts[role]
        if fo and fo.SetFont and role ~= "chat" then
            local p = fo._scBasePath or chatPath
            local fl = fo._scBaseFlags or ""
            pcall(fo.SetFont, fo, p, targetSz, fl)
        end
    end
    if fonts.chat and fonts.chat.SetFont then
        pcall(fonts.chat.SetFont, fonts.chat, chatPath, effectiveChatSz, chatFlags)
    end

    if self.AutoFitButton then
        for btn in pairs(autoFitButtons) do
            if btn and btn._scAutoFit then
                btn._scLastAutoFontRev = nil
                if btn.IsVisible and btn:IsVisible() then
                    pcall(self.AutoFitButton, self, btn)
                end
            end
        end
    end
    if self.npcGuidePopup and self.npcGuidePopup:IsShown() and self.npcGuidePopup.RenderCurrentStep then
        pcall(self.npcGuidePopup.RenderCurrentStep)
    end
    if self.themeModal and self.themeModal:IsShown() and self.themeModal.Refresh then
        pcall(self.themeModal.Refresh)
    end
    if ns and ns.Emit then
        ns:Emit("OFFICIAL_CHAT_FONT_CHANGED", effectiveChatSz, self._fontScaleRev)
    end
    return true
end

local function EnsureOfficialFontSyncInstalled()
    if fontSyncHookFrame then
        return
    end
    if CreateFrame then
        fontSyncHookFrame = CreateFrame("Frame")
        if ns and ns.RegisterEvent then
            local function OnChatFontEnvEvent()
                if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                    return
                end
                Theme:SyncOfficialFontScale(false)
            end
            ns.RegisterEvent(fontSyncHookFrame, "PLAYER_ENTERING_WORLD", OnChatFontEnvEvent)
            ns.RegisterEvent(fontSyncHookFrame, "UPDATE_CHAT_WINDOWS", OnChatFontEnvEvent)
            ns.RegisterEvent(fontSyncHookFrame, "UI_SCALE_CHANGED", OnChatFontEnvEvent)
        end
    end
    if type(_G.FCF_SetChatWindowFontSize) == "function" and type(hooksecurefunc) == "function" and not Theme._fcfFontHooked then
        Theme._fcfFontHooked = true
        hooksecurefunc("FCF_SetChatWindowFontSize", function(_, chatFrame)
            if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                return
            end
            if (not chatFrame) or chatFrame == _G.ChatFrame1 then
                Theme:SyncOfficialFontScale(false)
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.05, function()
                        if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                            return
                        end
                        Theme:SyncOfficialFontScale(false)
                    end)
                end
            end
        end)
    end
    if type(_G.FCF_ResetChatWindows) == "function" and type(hooksecurefunc) == "function" and not Theme._fcfResetHooked then
        Theme._fcfResetHooked = true
        hooksecurefunc("FCF_ResetChatWindows", function()
            if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                return
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, function()
                    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                        return
                    end
                    Theme:SyncOfficialFontScale(false)
                end)
            else
                Theme:SyncOfficialFontScale(false)
            end
        end)
    end
end

--- Return SocialCentral's registered font-template name string for a given semantic UI role.
function Theme:GetFontObject(role)
    EnsureOfficialFontSyncInstalled()
    local fonts = EnsureAddonFontObjects()
    if not self._lastFontSyncSig then
        self:SyncOfficialFontScale(false)
    end
    local resolvedRole = ROLE_FONT_SPECS[role] and role or "body"
    local spec = ROLE_FONT_SPECS[resolvedRole]
    local fo = fonts[resolvedRole]
    if fo and fo._scValidFont and spec and _G[spec.name] == fo then
        return spec.name
    end
    if spec and spec.fallback and _G[spec.fallback] then
        return spec.fallback
    end
    return "GameFontHighlightSmall"
end

--- Return SocialCentral's live addon-private Font userdata instance for a semantic role.
function Theme:GetFontInstance(role)
    EnsureOfficialFontSyncInstalled()
    local fonts = EnsureAddonFontObjects()
    if not self._lastFontSyncSig then
        self:SyncOfficialFontScale(false)
    end
    local resolvedRole = ROLE_FONT_SPECS[role] and role or "body"
    local spec = ROLE_FONT_SPECS[resolvedRole]
    return fonts[resolvedRole] or (spec and _G[spec.fallback]) or _G.GameFontHighlightSmall
end

--- Create a FontString typed strictly via SocialCentral's semantic role registry.
function Theme:CreateFontString(parent, drawLayer, role, name)
    if not (parent and parent.CreateFontString) then
        return nil
    end
    local validLayer = (drawLayer == "BACKGROUND" or drawLayer == "BORDER" or drawLayer == "ARTWORK" or drawLayer == "OVERLAY" or drawLayer == "HIGHLIGHT")
        and drawLayer
        or "OVERLAY"
    return parent:CreateFontString(name, validLayer, self:GetFontObject(role))
end

--- Return numeric font point size for a given SocialCentral semantic font role.
function Theme:GetRoleFontSize(role)
    self:GetFontObject(role)
    return (self._roleSizes and self._roleSizes[role]) or self:GetOfficialChatFontSize() or 13
end

local function ApplyBackdropSpec(frame, spec, bg, border, forceOpaque)
    if frame._scAppliedBackdrop ~= spec then
        frame:SetBackdrop(spec)
        frame._scAppliedBackdrop = spec
    end
    local bgMul = (frame._scBgOpacity ~= nil) and frame._scBgOpacity or 1.0
    local brMul = (frame._scBorderOpacity ~= nil) and frame._scBorderOpacity or bgMul
    if bg then
        local a = forceOpaque and 1.0 or (bg[4] or 1.0)
        frame._scBaseBgR, frame._scBaseBgG, frame._scBaseBgB, frame._scBaseBgA = bg[1], bg[2], bg[3], a
        frame:SetBackdropColor(bg[1], bg[2], bg[3], a * bgMul)
    else
        frame._scBaseBgR, frame._scBaseBgG, frame._scBaseBgB, frame._scBaseBgA = nil, nil, nil, nil
    end
    if border then
        local ba = forceOpaque and 1.0 or (border[4] or 1.0)
        frame._scBaseBrR, frame._scBaseBrG, frame._scBaseBrB, frame._scBaseBrA = border[1], border[2], border[3], ba
        frame:SetBackdropBorderColor(border[1], border[2], border[3], ba * brMul)
    else
        frame._scBaseBrR, frame._scBaseBrG, frame._scBaseBrB, frame._scBaseBrA = nil, nil, nil, nil
    end
end

local gradColorA, gradColorB

local function ApplySafeGradient(tex, orient, r1, g1, b1, a1, r2, g2, b2, a2)
    if not tex then return end
    if tex.SetGradient and CreateColor then
        if not gradColorA then gradColorA = CreateColor(0, 0, 0, 1) end
        if not gradColorB then gradColorB = CreateColor(0, 0, 0, 1) end
        gradColorA:SetRGBA(r1, g1, b1, a1)
        gradColorB:SetRGBA(r2, g2, b2, a2)
        tex:SetTexture(WHITE8X8)
        tex:SetVertexColor(1, 1, 1, 1)
        pcall(tex.SetGradient, tex, orient, gradColorA, gradColorB)
    else
        tex:SetColorTexture((r1 + r2) * 0.5, (g1 + g2) * 0.5, (b1 + b2) * 0.5, (a1 + a2) * 0.5)
    end
end

--- Apply a zero-allocation horizontal or vertical gradient using shared pooled ColorMixin objects.
function Theme:ApplySafeGradient(tex, orient, r1, g1, b1, a1, r2, g2, b2, a2)
    return ApplySafeGradient(tex, orient, r1, g1, b1, a1, r2, g2, b2, a2)
end

local function IsChatExcludedVisual(obj)
    local cur = obj
    for _ = 1, 6 do
        if not cur then
            return false
        end
        if cur.IsForbidden then
            local okF, forb = pcall(cur.IsForbidden, cur)
            if (not okF) or forb then
                return false
            end
        end
        if cur._scIsChatWindow == true then
            return true
        end
        if cur.GetName then
            local okN, nm = pcall(cur.GetName, cur)
            if okN and type(nm) == "string" and nm ~= "" then
                if nm == "SocialCentralQuickReplyFrame"
                    or (nm:find("SocialCentralMsgPreview", 1, true) == 1
                        and nm ~= "SocialCentralMsgPreviewSetupModal"
                        and nm ~= "SocialCentralMsgPreviewConfirmPopup")
                    or nm:find("SocialCentralWorldBubble", 1, true) == 1
                    or nm:find("SocialCentralChatAfkBanner", 1, true) == 1
                    or nm:find("ChatFrame", 1, true) == 1
                then
                    return true
                end
            end
        end
        cur = cur.GetParent and cur:GetParent() or nil
    end
    return false
end

function Theme:ApplyBlizzStatusBarLook(fillTex, sparkTex, parentFrame, heightPx)
    if not fillTex then return end
    local isBlizz = self:IsBlizzard()
    if isBlizz and not IsChatExcludedVisual(parentFrame or fillTex) then
        if fillTex.SetTexture then
            fillTex:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        end
        if sparkTex then
            sparkTex:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
            sparkTex:SetBlendMode("ADD")
            local spH = math.max(12, math.floor((heightPx or 6) * 2.4))
            sparkTex:SetSize(math.max(10, spH * 0.75), spH)
        end
    else
        if fillTex.SetTexture then
            fillTex:SetTexture(WHITE8X8)
        end
    end
end

local function SyncHelpButtonVisual(btn, pal, hovered)
    if not btn then return end
    local p = pal or Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    local isHov
    if hovered ~= nil then
        isHov = (hovered == true)
    else
        isHov = (btn._scHelpHovered == true)
    end
    local useBlizzCoin = isBlizz and (not IsChatExcludedVisual(btn))
    if useBlizzCoin then
        if btn._scGradBg then btn._scGradBg:Hide() end
        if btn._scBtnShadow then btn._scBtnShadow:Hide() end
        if btn._scBtnGloss then btn._scBtnGloss:Hide() end
        if btn._scHelpLiteBg then btn._scHelpLiteBg:Hide() end
        if btn._scHelpLiteBorder then btn._scHelpLiteBorder:Hide() end
        if btn._scAppliedBackdrop ~= nil and btn.SetBackdrop then
            btn:SetBackdrop(nil)
            btn._scAppliedBackdrop = nil
        end
        if btn.ico and (not btn._scHelpMasked) and btn.CreateMaskTexture and btn.ico.AddMaskTexture then
            local msk = btn:CreateMaskTexture()
            msk:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            msk:SetAllPoints(btn.ico)
            btn.ico:AddMaskTexture(msk)
            btn._scHelpMasked = true
        end
        local sz = math.max(14, math.min(btn:GetWidth() or 16, btn:GetHeight() or 16))
        if not btn._scHelpBlizzRing then
            local layer = btn._textLayer or btn
            local ring = layer:CreateTexture(nil, "OVERLAY", nil, 5)
            ring:SetPoint("CENTER", layer, "CENTER", 0, 0)
            if HasAtlas("Artifacts-PerkRing-Final") then
                ring:SetAtlas("Artifacts-PerkRing-Final", false)
                btn._scHelpRingScale = 1.24
            elseif HasAtlas("common-ring-gold") then
                ring:SetAtlas("common-ring-gold", false)
                btn._scHelpRingScale = 1.18
            else
                ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
                ring:SetTexCoord(0.03, 0.84, 0.03, 0.84)
                btn._scHelpRingScale = 1.26
            end
            btn._scHelpBlizzRing = ring
        end
        local ringSz = math.floor(sz * (btn._scHelpRingScale or 1.24) + 0.5)
        btn._scHelpBlizzRing:SetSize(ringSz, ringSz)
        if btn.ico then
            local icoSz = math.max(11, sz - 3)
            btn.ico:SetSize(icoSz, icoSz)
        end
        if isHov then
            btn._scHelpBlizzRing:SetVertexColor(1.0, 0.96, 0.72, 1.0)
            if btn.ico then btn.ico:SetVertexColor(1.0, 1.0, 1.0, 1.0) end
        else
            btn._scHelpBlizzRing:SetVertexColor(0.96, 0.84, 0.44, 0.98)
            if btn.ico then btn.ico:SetVertexColor(0.98, 0.94, 0.84, 1.0) end
        end
        btn._scHelpBlizzRing:Show()
        btn._scThemeKey = p and p.key or "blizzard"
        return
    end
    if btn._scHelpBlizzRing then
        btn._scHelpBlizzRing:Hide()
    end
    if btn._scLiteHelpBtn then
        if btn._scNoLiteBox then
            if btn._scHelpLiteBg then btn._scHelpLiteBg:Hide() end
            if btn._scHelpLiteBorder then btn._scHelpLiteBorder:Hide() end
            if btn.ico then btn.ico:Hide() end
            if not btn._scHelpTextGlyph then
                local layer = btn._textLayer or btn
                local qFs = layer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                qFs:SetPoint("CENTER", layer, "CENTER", 0, 0)
                qFs:SetText("?")
                if qFs.SetShadowColor then qFs:SetShadowColor(0, 0, 0, 0.95) end
                if qFs.SetShadowOffset then qFs:SetShadowOffset(1, -1) end
                btn._scHelpTextGlyph = qFs
            end
            if isHov then
                btn._scHelpTextGlyph:SetTextColor(1.0, 0.96, 0.72, 1.0)
            else
                btn._scHelpTextGlyph:SetTextColor(0.92, 0.82, 0.48, 0.96)
            end
            btn._scHelpTextGlyph:Show()
            btn._scThemeKey = p and p.key or "dark"
            return
        end
        if btn._scHelpTextGlyph then btn._scHelpTextGlyph:Hide() end
        if btn.ico then btn.ico:Show() end
        if not btn._scHelpLiteBorder then
            local lbr = btn:CreateTexture(nil, "BACKGROUND", nil, -3)
            lbr:SetAllPoints(btn)
            btn._scHelpLiteBorder = lbr
        end
        if not btn._scHelpLiteBg then
            local lbg = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
            lbg:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
            lbg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
            btn._scHelpLiteBg = lbg
        end
        local bgCol = isHov and (p.btnHoverBg or { 0.20, 0.24, 0.30, 0.95 }) or (p.btnBg or { 0.13, 0.16, 0.21, 0.92 })
        local brCol = isHov and (p.accentBorder or { 0.88, 0.72, 0.30, 1.0 }) or (p.btnBorder or { 0.32, 0.38, 0.48, 0.90 })
        btn._scHelpLiteBg:SetColorTexture(bgCol[1], bgCol[2], bgCol[3], bgCol[4] or 0.95)
        btn._scHelpLiteBorder:SetColorTexture(brCol[1], brCol[2], brCol[3], brCol[4] or 0.90)
        btn._scHelpLiteBg:Show()
        btn._scHelpLiteBorder:Show()
        if btn.ico then
            if isHov then
                btn.ico:SetVertexColor(1.0, 1.0, 1.0, 1)
            else
                btn.ico:SetVertexColor(0.94, 0.90, 0.80, 1)
            end
        end
        btn._scThemeKey = p and p.key or "dark"
    end
end

local function SyncDepthPolish(frame, kind, p, isBlizz)
    if not frame then return end
    local fw = frame.GetWidth and frame:GetWidth() or 0
    local fh = frame.GetHeight and frame:GetHeight() or 0
    local isChatExcl = (kind == "window" and isBlizz) and IsChatExcludedVisual(frame) or false
    local depthSig = tostring(kind or "") .. ":" .. tostring(p and p.key or "dark") .. ":" .. tostring(math.floor((fw or 0) + 0.5)) .. "x" .. tostring(math.floor((fh or 0) + 0.5)) .. ":" .. (frame._scNoStone and "1" or "0") .. ":" .. (isChatExcl and "1" or "0")
    if frame._scDepthSig == depthSig then
        return
    end
    frame._scDepthSig = depthSig

    local isLargeFrame = (not frame._scIsListRow) and (fw == 0 or fw >= 60)
    local isWideFrame = (not frame._scIsListRow) and (fw == 0 or fw >= 100)
    local wantWinDepth = (kind == "window" and isBlizz and not isChatExcl)
    local wantGrad = isLargeFrame and (kind == "header" or kind == "surface" or kind == "inset" or (kind == "window" and (not isBlizz or wantWinDepth)))
    local wantSheen = isWideFrame and (kind == "header" or kind == "surface" or kind == "window")
    local wantBevel = isWideFrame and (kind == "header" or kind == "surface")
    local wantBotBevel = isWideFrame and (kind == "header" or kind == "surface")
    local wantInsetStone = ((kind == "inset") or wantWinDepth) and isBlizz and not frame._scNoStone and fw >= 120 and fh >= 80 and HasAtlas("groupfinder-background")

    if wantGrad then
        if not frame._scGradBg then
            local gbg = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
            gbg:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
            gbg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
            frame._scGradBg = gbg
        end
        if kind == "header" then
            if isBlizz then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.055, 0.048, 0.040, 0.85, 0.145, 0.120, 0.085, 0.92)
            elseif p.key == "native" then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.10, 0.09, 0.07, 0.92, 0.21, 0.18, 0.13, 0.95)
            else
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.07, 0.09, 0.12, 0.92, 0.13, 0.17, 0.23, 0.96)
            end
        elseif kind == "surface" then
            if isBlizz then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.055, 0.050, 0.045, 0.90, 0.098, 0.088, 0.076, 0.94)
            elseif p.key == "native" then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.11, 0.10, 0.08, 0.90, 0.17, 0.15, 0.12, 0.95)
            else
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.075, 0.09, 0.125, 0.92, 0.115, 0.14, 0.19, 0.96)
            end
        elseif kind == "inset" then
            if isBlizz then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.048, 0.044, 0.040, 0.65, 0.024, 0.022, 0.020, 0.82)
            elseif p.key == "native" then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.085, 0.075, 0.062, 0.86, 0.050, 0.044, 0.036, 0.92)
            else
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.058, 0.070, 0.092, 0.88, 0.034, 0.040, 0.056, 0.94)
            end
        else -- window atmospheric shading
            if isBlizz then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.055, 0.050, 0.045, 0.78, 0.105, 0.095, 0.082, 0.86)
            elseif p.key == "native" then
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.085, 0.078, 0.065, 0.96, 0.145, 0.128, 0.102, 0.96)
            else
                ApplySafeGradient(frame._scGradBg, "VERTICAL", 0.052, 0.062, 0.082, 0.96, 0.088, 0.108, 0.142, 0.96)
            end
        end
        frame._scGradBg:Show()
    elseif frame._scGradBg then
        frame._scGradBg:Hide()
    end

    if wantSheen then
        if not frame._scCardSheen then
            local sheen = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
            sheen:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
            sheen:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
            frame._scCardSheen = sheen
        end
        local acc = p.accent or { 0.3, 0.7, 1.0 }
        if kind == "header" then
            frame._scCardSheen:SetHeight(math.max(20, (frame:GetHeight() or 36) - 4))
            if isBlizz then
                ApplySafeGradient(frame._scCardSheen, "VERTICAL", 0, 0, 0, 0, 0.56, 0.42, 0.16, 0.22)
            else
                ApplySafeGradient(frame._scCardSheen, "VERTICAL", 0, 0, 0, 0, acc[1] * 0.26 + 0.06, acc[2] * 0.26 + 0.06, acc[3] * 0.26 + 0.08, 0.32)
            end
        elseif kind == "surface" then
            frame._scCardSheen:SetHeight(48)
            ApplySafeGradient(frame._scCardSheen, "VERTICAL", 0, 0, 0, 0, 1, 1, 1, isBlizz and 0.04 or 0.055)
        else
            frame._scCardSheen:SetHeight(58)
            ApplySafeGradient(frame._scCardSheen, "VERTICAL", 0, 0, 0, 0, acc[1] * 0.3 + 0.05, acc[2] * 0.3 + 0.05, acc[3] * 0.3 + 0.08, isBlizz and 0.04 or 0.16)
        end
        frame._scCardSheen:Show()
    elseif frame._scCardSheen then
        frame._scCardSheen:Hide()
    end

    if wantBevel then
        if not frame._scTopBevel then
            local bev = frame:CreateTexture(nil, "BORDER", nil, 2)
            bev:SetHeight(1)
            bev:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -1)
            bev:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -1)
            frame._scTopBevel = bev
        end
        if isBlizz then
            frame._scTopBevel:SetColorTexture(0.96, 0.88, 0.68, 0.11)
            frame._scTopBevelBaseA = 0.11
            frame._scTopBevel:Show()
        elseif p.key == "native" then
            frame._scTopBevel:SetColorTexture(0.96, 0.82, 0.42, 0.32)
            frame._scTopBevelBaseA = 0.32
            frame._scTopBevel:Show()
        else
            frame._scTopBevel:SetColorTexture(0.68, 0.88, 1.0, 0.24)
            frame._scTopBevelBaseA = 0.24
            frame._scTopBevel:Show()
        end
    elseif frame._scTopBevel then
        frame._scTopBevel:Hide()
    end

    local wantInsetShade = isWideFrame and (kind == "inset")
    if wantInsetShade then
        if not frame._scInsetTopShade then
            local ish = frame:CreateTexture(nil, "BORDER", nil, 1)
            ish:SetHeight(2)
            ish:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
            ish:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
            frame._scInsetTopShade = ish
        end
        local ishA = isBlizz and 0.44 or 0.34
        frame._scInsetTopShade:SetColorTexture(0, 0, 0, ishA)
        frame._scInsetTopShadeBaseA = ishA
        frame._scInsetTopShade:Show()
    elseif frame._scInsetTopShade then
        frame._scInsetTopShade:Hide()
    end

    if wantBotBevel then
        if not frame._scBotBevel then
            local bBev = frame:CreateTexture(nil, "BORDER", nil, 2)
            bBev:SetHeight(1)
            bBev:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 1)
            bBev:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 1)
            frame._scBotBevel = bBev
        end
        local bA = isBlizz and 0.48 or 0.38
        frame._scBotBevel:SetColorTexture(0, 0, 0, bA)
        frame._scBotBevelBaseA = bA
        frame._scBotBevel:Show()
    elseif frame._scBotBevel then
        frame._scBotBevel:Hide()
    end

    if wantInsetStone then
        if not frame._scInsetStone then
            local st = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
            st:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
            st:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
            st:SetAtlas("groupfinder-background", false)
            frame._scInsetStone = st
        end
        local stBaseA = (kind == "window") and 0.25 or 0.40
        frame._scInsetStoneBaseA = stBaseA
        frame._scInsetStone:SetVertexColor(0.36, 0.34, 0.32, stBaseA)
        frame._scInsetStone:Show()
    elseif frame._scInsetStone then
        frame._scInsetStone:Hide()
    end

    if frame._scBgOpacity ~= nil then
        local bgMul = frame._scBgOpacity
        if frame._scGradBg and frame._scGradBg.SetAlpha then frame._scGradBg:SetAlpha(bgMul) end
        if frame._scCardSheen and frame._scCardSheen.SetAlpha then frame._scCardSheen:SetAlpha(bgMul) end
        if frame._foreverSurfaceStone and frame._foreverSurfaceStone.SetAlpha then frame._foreverSurfaceStone:SetAlpha(0.95 * bgMul) end
        if frame._scInsetStone and frame._scInsetStone.SetVertexColor then frame._scInsetStone:SetVertexColor(0.36, 0.34, 0.32, (frame._scInsetStoneBaseA or 0.40) * bgMul) end
        if frame._scTopBevel and frame._scTopBevel.SetAlpha then frame._scTopBevel:SetAlpha((frame._scTopBevelBaseA or 0.24) * bgMul) end
        if frame._scBotBevel and frame._scBotBevel.SetAlpha then frame._scBotBevel:SetAlpha((frame._scBotBevelBaseA or 0.38) * bgMul) end
        if frame._scInsetTopShade and frame._scInsetTopShade.SetAlpha then frame._scInsetTopShade:SetAlpha((frame._scInsetTopShadeBaseA or 0.34) * bgMul) end
    end
end

local function ApplyDecoratedHeaderColors(sep, p)
    if not sep then return end
    local pal = p or Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(pal)
    local isWarm = (pal and (pal.key == "blizzard" or pal.key == "native"))
    local pWin = sep._scParentWin
    if isBlizz and pWin and pWin._scBlizzWinKit and pWin._scBlizzWinKit.headerRule and pWin._scBlizzWinKit.headerRule:IsShown() then
        sep:Hide()
        return
    end
    sep:Show()
    local probe = Theme:_ResolveBlizzFrameAtlases()
    if isBlizz and probe and probe.hasHorizDivider then
        if not sep._blizzDivider then
            local div = sep:CreateTexture(nil, "ARTWORK", nil, 1)
            div:SetAtlas("Options_HorizontalDivider", false)
            div:SetHeight(4)
            div:SetPoint("LEFT", sep, "LEFT", 0, 0)
            div:SetPoint("RIGHT", sep, "RIGHT", 0, 0)
            sep._blizzDivider = div
        end
        sep._blizzDivider:SetVertexColor(0.90, 0.78, 0.50, 0.86)
        sep._blizzDivider:Show()
        if sep._accentPip then sep._accentPip:Hide() end
        if sep._leftTex then sep._leftTex:Hide() end
        if sep._rightTex then sep._rightTex:Hide() end
        return
    end
    if sep._blizzDivider then
        sep._blizzDivider:Hide()
    end
    local r, g, b = 0.90, 0.74, 0.28
    if not isWarm and pal and pal.accentBorder then
        r, g, b = pal.accentBorder[1], pal.accentBorder[2], pal.accentBorder[3]
    end
    if sep._accentPip then
        sep._accentPip:SetColorTexture(r, g, b, isBlizz and 0.78 or 0.95)
        sep._accentPip:Show()
    end
    if sep._leftTex then
        ApplySafeGradient(sep._leftTex, "HORIZONTAL", r, g, b, isBlizz and 0.55 or 0.80, r, g, b, isBlizz and 0.16 or 0.24)
        sep._leftTex:Show()
    end
    if sep._rightTex then
        ApplySafeGradient(sep._rightTex, "HORIZONTAL", r, g, b, isBlizz and 0.16 or 0.24, r, g, b, 0.0)
        sep._rightTex:Show()
    end
end

--- Add a clean tapered gold/accent horizontal rule directly below a section heading (auto-updates on theme switch).
function Theme:DecorateSectionHeader(parent, labelFs, lineWidth)
    if not (parent and labelFs) then return nil end
    local halfW = math.floor((lineWidth or 280) * 0.5)
    local sep = CreateFrame("Frame", nil, parent)
    sep:SetHeight(3)
    sep:SetPoint("TOPLEFT", labelFs, "BOTTOMLEFT", 0, -4)
    sep:SetWidth(halfW * 2)

    local pip = sep:CreateTexture(nil, "ARTWORK", nil, 1)
    pip:SetSize(14, 2)
    pip:SetPoint("LEFT", sep, "LEFT", 0, 0)
    sep._accentPip = pip

    local leftTex = sep:CreateTexture(nil, "ARTWORK")
    leftTex:SetPoint("LEFT", pip, "RIGHT", 2, 0)
    leftTex:SetSize(math.max(12, halfW - 16), 1)
    sep._leftTex = leftTex

    local rightTex = sep:CreateTexture(nil, "ARTWORK")
    rightTex:SetPoint("LEFT", leftTex, "RIGHT", 0, 0)
    rightTex:SetSize(halfW, 1)
    sep._rightTex = rightTex

    sep._scParentWin = parent
    if type(parent._scDecoratedRules) ~= "table" then
        parent._scDecoratedRules = {}
    end
    parent._scDecoratedRules[#parent._scDecoratedRules + 1] = sep
    sep._refreshRuleFn = ApplyDecoratedHeaderColors
    decoratedHeaders[sep] = true
    ApplyDecoratedHeaderColors(sep, self:GetPalette())

    return sep
end

--- Apply a flat, bordered, or Blizzard-official backdrop to a frame created with BackdropTemplate.
function Theme:ApplyBackdrop(frame, kind, palette)
    if not frame then
        return
    end
    if not frame.SetBackdrop then
        if not (frame._scIsListRow or frame._scLiteFlatBg) then
            return
        end
        local p = palette or self:GetPalette()
        local resolvedKind = kind or "surface"
        local sig = resolvedKind .. ":" .. tostring(p and p.key or "dark") .. ":lite"
        if frame._scBackdropSig == sig then
            return
        end
        frame._scBackdropSig = sig
        if resolvedKind == "none" then
            if frame._scFlatBg then
                frame._scFlatBg:Hide()
            end
            return
        end
        if not frame._scFlatBg and frame.CreateTexture then
            local bgTex = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
            bgTex:SetAllPoints(frame)
            frame._scFlatBg = bgTex
        end
        local sc = Theme._SC
        local br, bgC, bb, ba = 0.08, 0.09, 0.11, 0.72
        if self:IsBlizzard(p) then
            if resolvedKind == "row" then
                local c = sc.blizzRow
                br, bgC, bb, ba = c[1], c[2], c[3], 0.42
            elseif resolvedKind == "rowAlt" then
                local c = sc.blizzRowAlt
                br, bgC, bb, ba = c[1], c[2], c[3], 0.25
            else
                br, bgC, bb, ba = 0.22, 0.17, 0.08, 0.55
            end
            if frame.GetObjectType and frame:GetObjectType() == "Button" and not frame._foreverRowHl then
                local hl = frame:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints(frame)
                if HasAtlas("groupfinder-highlightbar-blue") then
                    hl:SetAtlas("groupfinder-highlightbar-blue", false)
                    hl:SetVertexColor(0.95, 0.88, 0.65, 0.28)
                else
                    hl:SetColorTexture(0.95, 0.78, 0.28, 0.10)
                end
                frame._foreverRowHl = hl
            end
        else
            local col = (resolvedKind == "row" and p.rowBg)
                or (resolvedKind == "rowAlt" and p.rowAltBg)
                or p.surfaceBg
            if col then
                br, bgC, bb, ba = col[1], col[2], col[3], col[4] or 0.90
            end
        end
        if frame._scFlatBg then
            frame._scFlatBg:SetColorTexture(br, bgC, bb, ba)
            frame._scFlatBg:Show()
        end
        return
    end
    local p = palette or self:GetPalette()
    local resolvedKind = kind or "surface"
    local fwCur = frame.GetWidth and frame:GetWidth() or 0
    local fhCur = frame.GetHeight and frame:GetHeight() or 0
    local isCompactTrim = (frame._scCompactTrim == true) or (fhCur > 0 and fhCur < 36) or (fwCur > 0 and fwCur < 48)
    local isTinySurf = (fhCur > 0 and fhCur < 20) or (fwCur > 0 and fwCur < 32)
    local isChatExcl = IsChatExcludedVisual(frame)
    local isThinChatWin = (frame._scThinOfficialChatFrame == true)
    local isTopScrimOnly = (frame._scTopInsetScrimOnly == true)
    local sig = resolvedKind .. ":" .. tostring(p and p.key or "dark") .. (isChatExcl and ":chat" or "") .. (isThinChatWin and ":thin" or "") .. (isTopScrimOnly and ":scrim" or "") .. (isCompactTrim and ":c" or "") .. (isTinySurf and ":t" or "")
    if frame._scBackdropSig == sig then
        return
    end
    frame._scBackdropSig = sig
    if resolvedKind == "none" then
        if frame._scAppliedBackdrop ~= nil then
            frame:SetBackdrop(nil)
            frame._scAppliedBackdrop = nil
        end
        if frame._solidOpaqueBg then
            frame._solidOpaqueBg:Hide()
        end
        if frame._foreverRowBg then
            frame._foreverRowBg:Hide()
        end
        if frame._foreverSurfaceStone then
            frame._foreverSurfaceStone:Hide()
        end
        self:HideBlizzWindowChrome(frame)
        SyncDepthPolish(frame, "none", p, false)
        return
    end

    -- Mandatory 100% Opacity enforcement for any window, modal, or popup dialog:
    -- Ensure an explicit solid opaque quad is present on the frame's BACKGROUND layer (-8)
    -- unless a custom backdrop opacity (`_scBgOpacity`, e.g. SC Chat translucency) is active.
    if resolvedKind == "window" then
        if isTopScrimOnly then
            if frame._solidOpaqueBg then
                frame._solidOpaqueBg:SetVertexColor(0, 0, 0, 0)
            end
            if frame._scAppliedBackdrop ~= nil and frame.SetBackdrop then
                frame:SetBackdrop(nil)
                frame._scAppliedBackdrop = nil
            end
            frame._scBaseBgR, frame._scBaseBgG, frame._scBaseBgB, frame._scBaseBgA = 0, 0, 0, 0
            frame._scBaseBrR, frame._scBaseBrG, frame._scBaseBrB, frame._scBaseBrA = 0, 0, 0, 0
            self:HideBlizzWindowChrome(frame)
            SyncDepthPolish(frame, "none", p, false)
            return
        end
        if not frame._solidOpaqueBg then
            frame._solidOpaqueBg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
            frame._solidOpaqueBg:SetAllPoints(frame)
        end
        frame._solidOpaqueBg:SetTexture(WHITE8X8)
        local wBg = p.windowBg or Theme._SC.defWindowBg
        local solidA = (frame._scBgOpacity ~= nil) and frame._scBgOpacity or 1.0
        frame._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], solidA)
        frame._solidOpaqueBg:Show()
    end

    if self:IsBlizzard(p) then
        local sc = Theme._SC
        local hasStoneAtlas = HasAtlas("groupfinder-Stat-StoneBG")

        if resolvedKind == "row" or resolvedKind == "rowAlt" then
            if frame._foreverSurfaceStone then
                frame._foreverSurfaceStone:Hide()
            end
            if frame._foreverRowBg then
                frame._foreverRowBg:Hide()
            end
            self:HideBlizzWindowChrome(frame)
            SyncDepthPolish(frame, "none", p, true)
            local bgRow = (resolvedKind == "row") and sc.blizzRow or sc.blizzRowAlt
            ApplyBackdropSpec(frame, FLAT_BACKDROP_SPEC, bgRow, nil, false)
            frame:SetBackdropColor(bgRow[1], bgRow[2], bgRow[3], (resolvedKind == "row") and 0.42 or 0.25)
            if frame.GetObjectType and frame:GetObjectType() == "Button" and not frame._foreverRowHl then
                local hl = frame:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints(frame)
                if HasAtlas("groupfinder-highlightbar-blue") then
                    hl:SetAtlas("groupfinder-highlightbar-blue", false)
                    hl:SetVertexColor(0.95, 0.88, 0.65, 0.28)
                else
                    hl:SetColorTexture(0.95, 0.78, 0.28, 0.10)
                end
                frame._foreverRowHl = hl
            end
            return
        end

        if resolvedKind == "surface" and frame._scIsListRow then
            ApplyBackdropSpec(frame, FLAT_BACKDROP_SPEC, sc.blizzListSurf, nil, false)
            frame:SetBackdropColor(0.22, 0.17, 0.08, 0.55)
            if frame._foreverRowBg then frame._foreverRowBg:Hide() end
            self:HideBlizzWindowChrome(frame)
            SyncDepthPolish(frame, "none", p, true)
            return
        end

        if frame._foreverRowBg then
            frame._foreverRowBg:Hide()
        end

        if resolvedKind == "window" then
            if frame._foreverSurfaceStone then
                frame._foreverSurfaceStone:Hide()
            end
            if isChatExcl then
                self:HideBlizzWindowChrome(frame)
                if isThinChatWin then
                    ApplyBackdropSpec(frame, BLIZZ_MODERN_WIN_BACKDROP, sc.blizzWinBg, { 0.24, 0.21, 0.16, 0.40 }, true)
                else
                    ApplyBackdropSpec(frame, BLIZZ_DIALOG_BACKDROP, sc.blizzWinBg, sc.blizzWinBr, true)
                end
                SyncDepthPolish(frame, "none", p, true)
            else
                local winSpec = isCompactTrim and BLIZZ_INPUT_BACKDROP or BLIZZ_MODERN_WIN_BACKDROP
                local winBr = (p and p.windowBorder) or { 0.56, 0.48, 0.30, 1.0 }
                ApplyBackdropSpec(frame, winSpec, sc.blizzWinBg, winBr, true)
                self:SyncBlizzWindowChrome(frame, "window", p)
                SyncDepthPolish(frame, "window", p, true)
            end
            return
        elseif resolvedKind == "header" then
            ApplyBackdropSpec(frame, hasStoneAtlas and BACKDROP_SPEC or BLIZZ_SURFACE_BACKDROP, sc.blizzHdrBg, { 0.42, 0.36, 0.24, 1.0 }, true)
            if hasStoneAtlas then
                if not frame._foreverSurfaceStone then
                    frame._foreverSurfaceStone = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
                    frame._foreverSurfaceStone:SetAllPoints(frame)
                    frame._foreverSurfaceStone:SetAtlas("groupfinder-Stat-StoneBG", false)
                end
                frame._foreverSurfaceStone:SetAlpha(0.95 * ((frame._scBgOpacity ~= nil) and frame._scBgOpacity or 1.0))
                frame._foreverSurfaceStone:Show()
            elseif frame._foreverSurfaceStone then
                frame._foreverSurfaceStone:Hide()
            end
            self:SyncBlizzWindowChrome(frame, "header", p)
            SyncDepthPolish(frame, "header", p, true)
            return
        elseif resolvedKind == "inset" then
            if frame._foreverSurfaceStone then
                frame._foreverSurfaceStone:Hide()
            end
            local insetSpec = (not frame._scIsListRow and not isTinySurf and not isChatExcl) and BLIZZ_INPUT_BACKDROP or BACKDROP_SPEC
            ApplyBackdropSpec(frame, insetSpec, sc.blizzInsetBg, { 0.34, 0.29, 0.20, 1.0 }, true)
            self:SyncBlizzWindowChrome(frame, "inset", p)
            SyncDepthPolish(frame, "inset", p, true)
            return
        elseif resolvedKind == "surface" then
            if frame._foreverSurfaceStone then
                frame._foreverSurfaceStone:Hide()
            end
            local surfSpec = (not frame._scIsListRow and not frame._scSkipBevel and not isTinySurf and not isChatExcl) and BLIZZ_INPUT_BACKDROP or BACKDROP_SPEC
            ApplyBackdropSpec(frame, surfSpec, sc.blizzSurfBg, { 0.38, 0.32, 0.22, 1.0 }, true)
            self:SyncBlizzWindowChrome(frame, "surface", p)
            SyncDepthPolish(frame, "surface", p, true)
            return
        end
    else
        self:HideBlizzWindowChrome(frame)
        if frame._foreverRowBg then
            frame._foreverRowBg:Hide()
        end
        if frame._foreverSurfaceStone then
            frame._foreverSurfaceStone:Hide()
        end
    end

    local bg, border

    if resolvedKind == "window" then
        if isThinChatWin then
            local brCol = p.windowBorder or { 0.24, 0.34, 0.46, 0.95 }
            frame._scThinBr = frame._scThinBr or {}
            frame._scThinBr[1], frame._scThinBr[2], frame._scThinBr[3], frame._scThinBr[4] = brCol[1], brCol[2], brCol[3], 0.38
            bg, border = p.windowBg, frame._scThinBr
        else
            bg, border = p.windowBg, p.windowBorder
        end
    elseif resolvedKind == "header" then
        bg, border = p.headerBg, p.surfaceBorder
    elseif resolvedKind == "surface" then
        bg, border = p.surfaceBg, p.surfaceBorder
    elseif resolvedKind == "inset" then
        bg, border = p.insetBg, p.surfaceBorder
    elseif resolvedKind == "button" then
        bg, border = p.btnBg, p.btnBorder
    elseif resolvedKind == "primary" then
        bg, border = p.accentDim, p.accentBorder
    elseif resolvedKind == "danger" then
        bg, border = p.dangerBg, p.dangerBorder
    elseif resolvedKind == "row" then
        bg, border = p.rowBg, nil
    elseif resolvedKind == "rowAlt" then
        bg, border = p.rowAltBg, nil
    elseif resolvedKind == "activeTab" then
        bg, border = p.accentDim, p.accentBorder
    elseif resolvedKind == "tab" then
        bg, border = p.surfaceBg, p.surfaceBorder
    else
        bg, border = p.surfaceBg, p.surfaceBorder
    end

    ApplyBackdropSpec(frame, border and BACKDROP_SPEC or FLAT_BACKDROP_SPEC, bg, border, true)
    SyncDepthPolish(frame, resolvedKind, p, false)
end

--- Adjusts only the background & border chrome opacity on a BackdropTemplate frame while leaving foreground text crisp.
function Theme:SetBackdropSurfaceOpacity(frame, bgAlpha, borderAlpha, force)
    if not frame then
        return
    end
    local bgMul = math.max(0, math.min(1, tonumber(bgAlpha) or 1.0))
    local brMul = (borderAlpha ~= nil) and math.max(0, math.min(1, tonumber(borderAlpha) or bgMul)) or bgMul
    if (not force)
        and frame._scBgOpacity ~= nil
        and math.abs(frame._scBgOpacity - bgMul) < 0.004
        and math.abs((frame._scBorderOpacity or frame._scBgOpacity) - brMul) < 0.004
    then
        return
    end
    frame._scBgOpacity = bgMul
    frame._scBorderOpacity = brMul
    if frame._solidOpaqueBg then
        local p = self:GetPalette()
        local wBg = (p and p.windowBg) or Theme._SC.defWindowBg
        local solidA = (not frame._scTopInsetScrimOnly) and ((bgMul >= 0.99 or frame._scBaseBgR == nil) and bgMul or 0) or 0
        frame._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], solidA)
    end
    if frame._solidBg and frame._scSolidR then
        local solidFillA = (bgMul >= 0.99 or frame._scBaseBgR == nil) and ((frame._scSolidBaseA or 1.0) * bgMul) or 0
        frame._solidBg:SetVertexColor(frame._scSolidR, frame._scSolidG, frame._scSolidB, solidFillA)
    end
    if frame.SetBackdropColor and frame._scBaseBgR ~= nil then
        local skipDupBg = (bgMul < 0.99) and (frame._scGradBg and frame._scGradBg.IsShown and frame._scGradBg:IsShown())
        frame:SetBackdropColor(frame._scBaseBgR, frame._scBaseBgG, frame._scBaseBgB, skipDupBg and 0 or ((frame._scBaseBgA or 1.0) * bgMul))
    end
    if frame.SetBackdropBorderColor and frame._scBaseBrR ~= nil then
        frame:SetBackdropBorderColor(frame._scBaseBrR, frame._scBaseBrG, frame._scBaseBrB, (frame._scBaseBrA or 1.0) * brMul)
    end
    if frame._scInputTopShade and frame._scInputTopShade.SetAlpha then
        frame._scInputTopShade:SetAlpha(bgMul)
    end
    if frame._scGradBg and frame._scGradBg.SetAlpha then
        frame._scGradBg:SetAlpha(bgMul)
    end
    if frame._scCardSheen and frame._scCardSheen.SetAlpha then
        frame._scCardSheen:SetAlpha(bgMul)
    end
    if frame._foreverSurfaceStone and frame._foreverSurfaceStone.SetAlpha then
        frame._foreverSurfaceStone:SetAlpha(0.95 * bgMul)
    end
    if frame._scInsetStone and frame._scInsetStone.SetVertexColor then
        frame._scInsetStone:SetVertexColor(0.36, 0.34, 0.32, (frame._scInsetStoneBaseA or 0.40) * bgMul)
    end
    if frame._scTopBevel and frame._scTopBevel.SetAlpha then
        frame._scTopBevel:SetAlpha((frame._scTopBevelBaseA or 0.24) * bgMul)
    end
    if frame._scBotBevel and frame._scBotBevel.SetAlpha then
        frame._scBotBevel:SetAlpha((frame._scBotBevelBaseA or 0.38) * bgMul)
    end
    if frame._scInsetTopShade and frame._scInsetTopShade.SetAlpha then
        frame._scInsetTopShade:SetAlpha((frame._scInsetTopShadeBaseA or 0.34) * bgMul)
    end
end

local function SyncBlizzTextOffset(btn, xOff, yOff)
    if not btn or not btn.label or btn._scCustomLabelLayout then
        return
    end
    local w = btn._scAutoFitW or (btn:GetWidth() or 0)
    local isCenterBtn = (btn._scCenterLabel == true) or (w > 0 and w <= 28)
    local variant = btn._scVariant or "default"
    local effYOff = (yOff or 0) + (btn._scLabelYOff or 0)
    local padX
    if w < 26 then
        padX = 1
    elseif variant == "tab" then
        padX = (w < 60) and 4 or 6
    elseif Theme:IsBlizzard() then
        padX = (w < 54) and 5 or 7
    else
        padX = (w < 50) and 4 or 5
    end
    local parent = btn._textLayer or btn
    local leftPad = btn._scLeftPad or padX
    local rightPad = btn._scIsDropdown and (padX + 14) or padX
    local sig = (isCenterBtn and "C:" or "L:") .. padX .. ":" .. leftPad .. ":" .. rightPad .. ":" .. (xOff or 0) .. ":" .. effYOff
    if btn._scTextOffsetSig == sig and btn._scTextOffsetParent == parent then
        return
    end
    btn._scTextOffsetSig = sig
    btn._scTextOffsetParent = parent
    btn.label:ClearAllPoints()
    if isCenterBtn then
        btn.label:SetPoint("CENTER", parent, "CENTER", xOff or 0, effYOff)
    else
        btn.label:SetPoint("LEFT", parent, "LEFT", leftPad + (xOff or 0), effYOff)
        btn.label:SetPoint("RIGHT", parent, "RIGHT", -rightPad + (xOff or 0), effYOff)
    end
    if not btn._scLabelFmtInit then
        btn._scLabelFmtInit = true
        btn.label:SetJustifyH("CENTER")
        if btn.label.SetJustifyV then
            btn.label:SetJustifyV("MIDDLE")
        end
        btn.label:SetWordWrap(false)
        if btn.label.SetMaxLines then
            btn.label:SetMaxLines(1)
        end
    end
end

local sharedMeasureProbe

local function MeasureLabelWidth(btn)
    if not btn or not btn.label then
        return 0
    end
    local prevText = btn.label:GetText() or ""
    if prevText == "" then
        return 0
    end
    local fontObj = (btn.label.GetFontObject and btn.label:GetFontObject()) or GameFontHighlightSmall
    local scale = (btn.GetEffectiveScale and btn:GetEffectiveScale()) or 1
    local fontRev = Theme._fontScaleRev or 0
    if btn._scMeasuredText == prevText
        and btn._scMeasuredFont == fontObj
        and btn._scMeasuredFontRev == fontRev
        and btn._scMeasuredScale == scale
        and btn._scMeasuredW
        and btn._scMeasuredW > 0
    then
        return btn._scMeasuredW
    end
    local directW = 0
    if btn.label.GetUnboundedStringWidth then
        directW = math.ceil(btn.label:GetUnboundedStringWidth() or 0)
    end
    if not sharedMeasureProbe and UIParent and UIParent.CreateFontString then
        sharedMeasureProbe = UIParent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sharedMeasureProbe:SetPoint("TOPLEFT", UIParent, "TOPRIGHT", 64, 64)
        sharedMeasureProbe:SetAlpha(0)
        sharedMeasureProbe:SetWordWrap(false)
        if sharedMeasureProbe.SetNonSpaceWrap then
            sharedMeasureProbe:SetNonSpaceWrap(false)
        end
        sharedMeasureProbe:SetWidth(0)
        sharedMeasureProbe:Show()
    end
    local probeW = 0
    if sharedMeasureProbe then
        pcall(sharedMeasureProbe.SetFontObject, sharedMeasureProbe, fontObj)
        sharedMeasureProbe:SetText(prevText)
        local uW = sharedMeasureProbe.GetUnboundedStringWidth and math.ceil(sharedMeasureProbe:GetUnboundedStringWidth() or 0) or 0
        local sW = math.ceil(sharedMeasureProbe:GetStringWidth() or 0)
        probeW = math.max(uW, sW)
    end
    local measured = math.max(directW, probeW)
    if measured > 0 then
        btn._scMeasuredText = prevText
        btn._scMeasuredFont = fontObj
        btn._scMeasuredFontRev = fontRev
        btn._scMeasuredScale = scale
        btn._scMeasuredW = measured
    end
    return measured
end

function Theme:MeasureTextWidth(btn)
    return MeasureLabelWidth(btn)
end

local function EnsureBlizzButtonVisual(btn, isTab)
    if not isTab then
        if btn._blizzTabFrame then
            btn._blizzTabFrame:Hide()
        end
        return nil, nil
    end

    if not btn._blizzTabFrame then
        local tab = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        tab:SetAllPoints(btn)
        tab:EnableMouse(false)
        tab._topAccent = tab:CreateTexture(nil, "OVERLAY")
        tab._topAccent:SetPoint("TOPLEFT", tab, "TOPLEFT", 2, -1)
        tab._topAccent:SetPoint("TOPRIGHT", tab, "TOPRIGHT", -2, -1)
        tab._topAccent:SetHeight(2)

        tab._bottomBridge = tab:CreateTexture(nil, "OVERLAY")
        tab._bottomBridge:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 1, 0)
        tab._bottomBridge:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -1, 0)
        tab._bottomBridge:SetHeight(2)

        tab._scIsInternalBtnLayer = true
        btn._blizzTabFrame = tab
    end
    return btn._blizzTabFrame, "tab"
end

--- Keep internal button plate and text layers cleanly ordered above parent card backgrounds.
function Theme:SyncButtonLayers(btn)
    if not btn or not btn.GetFrameLevel then
        return
    end
    local bLvl = math.max(1, math.min(9990, btn:GetFrameLevel() or 1))
    if btn._blizzTabFrame and btn._blizzTabFrame.SetFrameLevel then
        btn._blizzTabFrame:SetFrameLevel(bLvl + 1)
    end
    if btn._textLayer and btn._textLayer.SetFrameLevel then
        btn._textLayer:SetFrameLevel(bLvl + 4)
    end
end

local function SafeIsForbidden(obj)
    if not (obj and obj.IsForbidden) then
        return false
    end
    local okF, forb = pcall(obj.IsForbidden, obj)
    return (not okF) or (forb == true)
end

local function SyncThemeSubtreeChildren(visitFn, baseLvl, depth, ...)
    local n = select("#", ...)
    for i = 1, n do
        local child = select(i, ...)
        if child
            and not SafeIsForbidden(child)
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
            visitFn(Theme, child, depth)
        end
    end
end

--- Recursively synchronize frame levels across cards, inputs, scroll lists, and button text layers.
function Theme:SyncSubtreeLayers(root, depth)
    depth = depth or 10
    if not root or depth <= 0 or SafeIsForbidden(root) then
        return
    end
    if root._scSkipLayerSync
        or root._scIsInternalBtnLayer
        or root._scIsInputBackdrop
    then
        return
    end
    local baseLvl = math.max(1, math.min(9980, (root.GetFrameLevel and root:GetFrameLevel()) or 1))
    if root._textLayer or root._blizzTabFrame then
        self:SyncButtonLayers(root)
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
        SyncThemeSubtreeChildren(self.SyncSubtreeLayers, baseLvl, depth - 1, root:GetChildren())
    end
end

local function EnsureToggleSquareRing(btn)
    if btn._scToggleRing then
        return btn._scToggleRing
    end
    local layer = btn._textLayer or btn
    local ring = {
        top = layer:CreateTexture(nil, "OVERLAY", nil, 5),
        bottom = layer:CreateTexture(nil, "OVERLAY", nil, 5),
        left = layer:CreateTexture(nil, "OVERLAY", nil, 5),
        right = layer:CreateTexture(nil, "OVERLAY", nil, 5),
    }
    ring.top:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    ring.top:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    ring.top:SetHeight(2)
    ring.bottom:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    ring.bottom:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    ring.bottom:SetHeight(2)
    ring.left:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -2)
    ring.left:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 2)
    ring.left:SetWidth(2)
    ring.right:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, -2)
    ring.right:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 2)
    ring.right:SetWidth(2)
    btn._scToggleRing = ring
    return ring
end

local function SetToggleSquareRingColor(ring, r, g, b, a)
    if not ring then return end
    for _, edge in pairs(ring) do
        edge:SetColorTexture(r, g, b, a or 1)
        edge:Show()
    end
end

local function ApplyButtonSurfaceGradient(frame, r, g, b, a, hovered, active, isWarm, isTab)
    if not frame then return end
    local alphaVal = a or 1
    local hovFlag = hovered and true or false
    local actFlag = active and true or false
    local warmFlag = isWarm and true or false
    local tabFlag = isTab and true or false
    if frame._scGradBg
        and frame._scGradBg:IsShown()
        and frame._scBtnShadow
        and frame._scBtnShadow:IsShown()
        and frame._scGradR == r
        and frame._scGradG == g
        and frame._scGradB == b
        and frame._scGradA == alphaVal
        and frame._scGradHov == hovFlag
        and frame._scGradAct == actFlag
        and frame._scGradWarm == warmFlag
        and frame._scGradTab == tabFlag
    then
        return
    end
    frame._scGradR = r
    frame._scGradG = g
    frame._scGradB = b
    frame._scGradA = alphaVal
    frame._scGradHov = hovFlag
    frame._scGradAct = actFlag
    frame._scGradWarm = warmFlag
    frame._scGradTab = tabFlag
    if not frame._scGradBg then
        local gbg = frame:CreateTexture(nil, "ARTWORK", nil, -2)
        gbg:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        gbg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        frame._scGradBg = gbg
    end
    local topBoost = actFlag and 0.08 or (hovFlag and 0.07 or 0.045)
    if tabFlag then
        topBoost = actFlag and 0.09 or (hovFlag and 0.06 or 0.03)
    end
    local botShade = actFlag and 0.025 or 0.04
    local rTop = math.min(1, r + (warmFlag and topBoost * 1.1 or topBoost))
    local gTop = math.min(1, g + topBoost)
    local bTop = math.min(1, b + (warmFlag and topBoost * 0.7 or topBoost * 1.15))
    local rBot = math.max(0, r - botShade)
    local gBot = math.max(0, g - botShade)
    local bBot = math.max(0, b - botShade)
    ApplySafeGradient(frame._scGradBg, "VERTICAL", rBot, gBot, bBot, alphaVal * 0.92, rTop, gTop, bTop, alphaVal * 0.96)
    frame._scGradBg:Show()

    if not frame._scBtnShadow then
        local sh = frame:CreateTexture(nil, "ARTWORK", nil, 0)
        sh:SetHeight(1)
        sh:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 1)
        sh:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 1)
        frame._scBtnShadow = sh
    end
    frame._scBtnShadow:SetColorTexture(0, 0, 0, (actFlag and 0.48 or 0.36) * alphaVal)
    frame._scBtnShadow:Show()
end

local function HideBlizzRedButton(btn)
    local sl = btn and btn._blizzRedSlices
    if not sl then return end
    if sl._shown ~= false then
        sl._shown = false
        if sl.left then sl.left:Hide() end
        if sl.center then sl.center:Hide() end
        if sl.right then sl.right:Hide() end
        if sl.hl then sl.hl:Hide() end
    end
end

local function ApplyBlizzRedButton(btn, p, variant, hovered, pushed, enabled, bgOp, bw, active)
    if btn and btn._scIsDropdown then
        HideBlizzRedButton(btn)
        return false
    end
    if not (HasAtlas("128-RedButton-Left") and HasAtlas("128-RedButton-Center") and HasAtlas("128-RedButton-Right")) then
        HideBlizzRedButton(btn)
        return false
    end
    local sl = btn._blizzRedSlices
    if not sl then
        sl = {
            left = btn:CreateTexture(nil, "ARTWORK", nil, -3),
            center = btn:CreateTexture(nil, "ARTWORK", nil, -3),
            right = btn:CreateTexture(nil, "ARTWORK", nil, -3),
            hl = btn:CreateTexture(nil, "HIGHLIGHT"),
        }
        sl.hl:SetBlendMode("ADD")
        if HasAtlas("128-RedButton-Highlight") then
            sl.hl:SetAtlas("128-RedButton-Highlight", false)
        else
            sl.hl:SetTexture(WHITE8X8)
            sl.hl:SetVertexColor(1.0, 0.88, 0.45, 0.16)
        end
        sl.hl:SetAllPoints(btn)
        btn._blizzRedSlices = sl
    end
    local capW = math.max(5, math.min(12, math.floor((bw or btn:GetWidth() or 60) * 0.25)))
    if btn._scRedCapW ~= capW then
        btn._scRedCapW = capW
        sl.left:ClearAllPoints()
        sl.left:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        sl.left:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        sl.left:SetWidth(capW)
        sl.right:ClearAllPoints()
        sl.right:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
        sl.right:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        sl.right:SetWidth(capW)
        sl.center:ClearAllPoints()
        sl.center:SetPoint("TOPLEFT", sl.left, "TOPRIGHT", 0, 0)
        sl.center:SetPoint("BOTTOMRIGHT", sl.right, "BOTTOMLEFT", 0, 0)
    end
    local usePressed = pushed and HasAtlas("128-RedButton-Left-Pressed") and HasAtlas("128-RedButton-Center-Pressed") and HasAtlas("128-RedButton-Right-Pressed")
    local suffix = usePressed and "-Pressed" or ""
    if sl._suffix ~= suffix then
        sl._suffix = suffix
        sl.left:SetAtlas("128-RedButton-Left" .. suffix, false)
        sl.center:SetAtlas("128-RedButton-Center" .. suffix, false)
        sl.right:SetAtlas("128-RedButton-Right" .. suffix, false)
    end
    local isCrimson = (variant == "primary" or variant == "danger")
    local desat = (not enabled) or (not isCrimson)
    local alpha = bgOp or 1.0
    local vr, vg, vb = 1.0, 1.0, 1.0
    if not enabled then
        vr, vg, vb, alpha = 0.55, 0.55, 0.55, alpha * 0.85
    elseif variant == "danger" then
        vr, vg, vb = hovered and 1.0 or 0.96, hovered and 0.86 or 0.72, hovered and 0.84 or 0.72
    elseif variant == "primary" then
        vr, vg, vb = hovered and 1.0 or 0.95, hovered and 1.0 or 0.92, hovered and 1.0 or 0.92
    elseif active then
        vr, vg, vb = hovered and 1.0 or 0.98, hovered and 0.90 or 0.82, hovered and 0.56 or 0.42
    elseif variant == "subtle" then
        vr, vg, vb = hovered and 0.84 or 0.66, hovered and 0.78 or 0.60, hovered and 0.66 or 0.52
        alpha = alpha * (hovered and 0.96 or 0.88)
    else
        vr, vg, vb = hovered and 0.98 or 0.80, hovered and 0.92 or 0.74, hovered and 0.80 or 0.63
    end
    if sl._shown ~= true then
        sl._shown = true
        sl.left:Show()
        sl.center:Show()
        sl.right:Show()
    end
    local visSig = (desat and "D:" or "C:") .. tostring(math.floor(vr * 100 + 0.5)) .. ":" .. tostring(math.floor(vg * 100 + 0.5)) .. ":" .. tostring(math.floor(vb * 100 + 0.5)) .. ":" .. tostring(math.floor(alpha * 100 + 0.5)) .. ":" .. tostring(sl._suffix or "")
    if sl._visSig ~= visSig then
        sl._visSig = visSig
        if sl.left.SetDesaturated then sl.left:SetDesaturated(desat) end
        if sl.center.SetDesaturated then sl.center:SetDesaturated(desat) end
        if sl.right.SetDesaturated then sl.right:SetDesaturated(desat) end
        sl.left:SetVertexColor(vr, vg, vb, alpha)
        sl.center:SetVertexColor(vr, vg, vb, alpha)
        sl.right:SetVertexColor(vr, vg, vb, alpha)
    end
    if sl.hl then
        sl.hl:SetShown(enabled)
        if sl.hl.SetAlpha then
            sl.hl:SetAlpha(isCrimson and 0.32 or 0.24)
        end
    end
    if btn._scAppliedBackdrop ~= nil then
        btn:SetBackdrop(nil)
        btn._scAppliedBackdrop = nil
    end
    if btn._scGradBg then btn._scGradBg:Hide() end
    if btn._scBtnShadow then btn._scBtnShadow:Hide() end
    if btn._scBtnGloss then btn._scBtnGloss:Hide() end
    if btn._scNavIndicator then btn._scNavIndicator:Hide() end
    if btn._blizzTabFrame then
        btn._blizzTabFrame:Hide()
        if btn._blizzTabFrame._blizzFolderSlices and btn._blizzTabFrame._blizzFolderSlices.hl then
            btn._blizzTabFrame._blizzFolderSlices.hl:Hide()
        end
    end
    if pushed and enabled then
        SyncBlizzTextOffset(btn, 1, -1)
    else
        SyncBlizzTextOffset(btn, 0, 0)
    end
    if btn.label then
        if not enabled then
            local dc = p.textDim or { 0.58, 0.55, 0.49 }
            btn.label:SetTextColor(dc[1], dc[2], dc[3])
        elseif hovered then
            btn.label:SetTextColor(1.0, 0.96, 0.70)
        elseif variant == "danger" then
            btn.label:SetTextColor(1.0, 0.88, 0.78)
        elseif active then
            btn.label:SetTextColor(1.0, 0.95, 0.72)
        elseif variant == "subtle" then
            btn.label:SetTextColor(0.92, 0.86, 0.72)
        elseif variant == "default" then
            btn.label:SetTextColor(1.0, 0.85, 0.26)
        else
            btn.label:SetTextColor(1.0, 0.84, 0.0)
        end
        if not btn._scHasCustomShadow then
            if btn.label.SetShadowColor then btn.label:SetShadowColor(0, 0, 0, 0.95) end
            if btn.label.SetShadowOffset then btn.label:SetShadowOffset(1, -1) end
        end
    end
    Theme:_SyncDropdownArrowVisual(btn, p, pushed, enabled, hovered)
    return true
end

local function ApplyButtonColors(btn, hovered)
    local p = Theme:GetPalette()
    if btn._scIsCloseButton then
        return
    end
    if btn._scIsHelpBtn then
        SyncHelpButtonVisual(btn, p, hovered)
        if btn._scLiteHelpBtn or (Theme:IsBlizzard(p) and (not IsChatExcludedVisual(btn))) then
            return
        end
    end
    if not btn.SetBackdrop then
        return
    end
    local variant = btn._scVariant or "default"
    local active = btn._scActive and true or false
    local isHovered = hovered and true or false
    local isPushed = btn._scPushed and true or false
    local isEnabled = (not btn.IsEnabled) or (btn:IsEnabled() == true)
    local isIconToggle = (btn._scIconToggle == true)
    local isQuietInactive = (btn._scQuietInactive == true)
    local isHelpRing = (btn._scHelpRing == true)
    local hasNavIcon = (btn._scNavIcon ~= nil)
    local bw = btn:GetWidth() or 0
    local bh = btn:GetHeight() or 0
    local bwInt = math.floor(bw + 0.5)
    local isWideGloss = (bw >= 28 and bh >= 18)
    local ac = isIconToggle and btn._scToggleActiveCol or nil
    local acR = ac and ac[1] or -1
    local acG = ac and ac[2] or -1
    local acB = ac and ac[3] or -1
    local icoOpts = btn._scIconOpts
    local icoCol = icoOpts and icoOpts.color or nil
    local icoR = icoCol and icoCol[1] or -1
    local icoG = icoCol and icoCol[2] or -1
    local icoB = icoCol and icoCol[3] or -1
    local icoA = icoCol and (icoCol[4] or 1) or -1
    local icoKeep = (icoOpts and icoOpts.keepColorWhenInactive == true) or false
    local hasIco = (btn.ico ~= nil)
    local bgOp = (btn._scBgOpacity ~= nil) and math.max(0, math.min(1, btn._scBgOpacity)) or 1.0
    local brOp = (btn._scBorderOpacity ~= nil) and math.max(0, math.min(1, btn._scBorderOpacity)) or bgOp
    local ghostSig = (variant == "ghost" and btn._scGhostSig) or ""

    if btn._scBtnColorClean
        and btn._scThemeKey == p.key
        and btn._scColVar == variant
        and btn._scColAct == active
        and btn._scColHov == isHovered
        and btn._scColPush == isPushed
        and btn._scColEn == isEnabled
        and btn._scColW == bwInt
        and btn._scColToggle == isIconToggle
        and btn._scColQuiet == isQuietInactive
        and btn._scColHelpRing == isHelpRing
        and btn._scColNavIco == hasNavIcon
        and btn._scColWide == isWideGloss
        and btn._scColAcR == acR and btn._scColAcG == acG and btn._scColAcB == acB
        and btn._scColHasIco == hasIco
        and btn._scColIcoKeep == icoKeep
        and btn._scColIcoR == icoR and btn._scColIcoG == icoG and btn._scColIcoB == icoB and btn._scColIcoA == icoA
        and btn._scColBgOp == bgOp and btn._scColBrOp == brOp
        and btn._scColGhostSig == ghostSig
    then
        Theme:SyncButtonLayers(btn)
        return
    end

    btn._scBtnColorClean = true
    btn._scColVar = variant
    btn._scColAct = active
    btn._scColHov = isHovered
    btn._scColPush = isPushed
    btn._scColEn = isEnabled
    btn._scColW = bwInt
    btn._scColToggle = isIconToggle
    btn._scColQuiet = isQuietInactive
    btn._scColHelpRing = isHelpRing
    btn._scColNavIco = hasNavIcon
    btn._scColWide = isWideGloss
    btn._scColAcR, btn._scColAcG, btn._scColAcB = acR, acG, acB
    btn._scColHasIco = hasIco
    btn._scColIcoKeep = icoKeep
    btn._scColIcoR, btn._scColIcoG, btn._scColIcoB, btn._scColIcoA = icoR, icoG, icoB, icoA
    btn._scColBgOp = bgOp
    btn._scColBrOp = brOp
    btn._scColGhostSig = ghostSig

    local isBlizz = Theme:IsBlizzard(p)
    btn._scThemeKey = p.key

    Theme:SyncButtonLayers(btn)
    SyncBlizzTextOffset(btn, 0, 0)

    local useBlizzPlate = isBlizz and (variant == "tab")
    local isChatExclBtn = IsChatExcludedVisual(btn)
    if useBlizzPlate then
        HideBlizzRedButton(btn)
        local vis = EnsureBlizzButtonVisual(btn, true)
        if vis then
            if btn._scNavIndicator then btn._scNavIndicator:Hide() end
            if btn._scGradBg then btn._scGradBg:Hide() end
            if btn._scBtnShadow then btn._scBtnShadow:Hide() end
            if btn._scAppliedBackdrop ~= nil then
                btn:SetBackdrop(nil)
                btn._scAppliedBackdrop = nil
            end
            Theme:SyncButtonLayers(btn)
            vis:ClearAllPoints()
            vis:SetAllPoints(btn)
            if isChatExclBtn then
                if vis._blizzFolderSlices then
                    for _, seg in pairs(vis._blizzFolderSlices) do
                        if type(seg) == "table" and seg.Hide then seg:Hide() end
                    end
                end
                local tabSpec = BACKDROP_SPEC
                if vis._scAppliedBackdrop ~= tabSpec then
                    vis:SetBackdrop(tabSpec)
                    vis._scAppliedBackdrop = tabSpec
                end
                if active then
                    local actAccentOp = math.max(0.45, brOp)
                    vis:SetBackdropColor(0.16, 0.135, 0.095, 0.98 * bgOp)
                    vis:SetBackdropBorderColor(0.90, 0.72, 0.28, brOp)
                    if bgOp > 0.02 then
                        ApplyButtonSurfaceGradient(vis, 0.16, 0.135, 0.095, 0.98 * bgOp, hovered, true, true, true)
                    else
                        if vis._scGradBg then vis._scGradBg:Hide() end
                        if vis._scBtnShadow then vis._scBtnShadow:Hide() end
                    end
                    vis._topAccent:SetColorTexture(0.98, 0.80, 0.28, 0.98 * actAccentOp)
                    vis._topAccent:Show()
                    vis._bottomBridge:SetHeight(2)
                    vis._bottomBridge:SetColorTexture(0.085, 0.078, 0.070, bgOp)
                    vis._bottomBridge:Show()
                    SyncBlizzTextOffset(btn, 0, 0)
                    if btn.label then btn.label:SetTextColor(1.0, 1.0, 1.0) end
                elseif hovered then
                    vis:SetBackdropColor(0.12, 0.105, 0.09, 0.96 * bgOp)
                    vis:SetBackdropBorderColor(0.76, 0.60, 0.26, brOp)
                    if bgOp > 0.02 then
                        ApplyButtonSurfaceGradient(vis, 0.12, 0.105, 0.088, 0.96 * bgOp, true, false, true, true)
                    else
                        if vis._scGradBg then vis._scGradBg:Hide() end
                        if vis._scBtnShadow then vis._scBtnShadow:Hide() end
                    end
                    vis._topAccent:SetColorTexture(0.84, 0.66, 0.24, 0.72 * brOp)
                    vis._topAccent:Show()
                    vis._bottomBridge:SetHeight(2)
                    vis._bottomBridge:SetColorTexture(0.42, 0.34, 0.18, 0.92 * bgOp)
                    vis._bottomBridge:Show()
                    SyncBlizzTextOffset(btn, 0, -1)
                    if btn.label then btn.label:SetTextColor(1.0, 0.94, 0.68) end
                else
                    vis:SetBackdropColor(0.075, 0.07, 0.075, 0.92 * bgOp)
                    vis:SetBackdropBorderColor(0.48, 0.39, 0.22, 0.95 * brOp)
                    if bgOp > 0.02 then
                        ApplyButtonSurfaceGradient(vis, 0.08, 0.075, 0.075, 0.92 * bgOp, false, false, true, true)
                    else
                        if vis._scGradBg then vis._scGradBg:Hide() end
                        if vis._scBtnShadow then vis._scBtnShadow:Hide() end
                    end
                    vis._topAccent:SetColorTexture(0.55, 0.44, 0.18, 0.34 * brOp)
                    vis._topAccent:Show()
                    vis._bottomBridge:SetHeight(2)
                    vis._bottomBridge:SetColorTexture(0.32, 0.25, 0.13, 0.85 * bgOp)
                    vis._bottomBridge:Show()
                    SyncBlizzTextOffset(btn, 0, -1)
                    if btn.label then
                        local g = p.textGold or p.text
                        btn.label:SetTextColor(g[1], g[2], g[3])
                    end
                end
            else
                if vis._scAppliedBackdrop ~= nil then
                    vis:SetBackdrop(nil)
                    vis._scAppliedBackdrop = nil
                end
                if vis._scGradBg then vis._scGradBg:Hide() end
                if vis._scBtnShadow then vis._scBtnShadow:Hide() end
                if vis._topAccent then vis._topAccent:Hide() end
                if vis._bottomBridge then vis._bottomBridge:Hide() end
                local probe = Theme:_ResolveBlizzFrameAtlases()
                local fsl = vis._blizzFolderSlices
                if not fsl then
                    fsl = {
                        left = vis:CreateTexture(nil, "ARTWORK", nil, -2),
                        center = vis:CreateTexture(nil, "ARTWORK", nil, -2),
                        right = vis:CreateTexture(nil, "ARTWORK", nil, -2),
                        hl = btn:CreateTexture(nil, "HIGHLIGHT"),
                    }
                    fsl.hl:SetBlendMode("ADD")
                    fsl.hl:SetAllPoints(btn)
                    vis._blizzFolderSlices = fsl
                end
                local capW = math.max(8, math.min(13, math.floor((bw > 0 and bw or 68) * 0.20)))
                if fsl._capW ~= capW then
                    fsl._capW = capW
                    fsl.left:ClearAllPoints()
                    fsl.left:SetPoint("TOPLEFT", vis, "TOPLEFT", 0, 0)
                    fsl.left:SetPoint("BOTTOMLEFT", vis, "BOTTOMLEFT", 0, 0)
                    fsl.left:SetWidth(capW)
                    fsl.right:ClearAllPoints()
                    fsl.right:SetPoint("TOPRIGHT", vis, "TOPRIGHT", 0, 0)
                    fsl.right:SetPoint("BOTTOMRIGHT", vis, "BOTTOMRIGHT", 0, 0)
                    fsl.right:SetWidth(capW)
                    fsl.center:ClearAllPoints()
                    fsl.center:SetPoint("TOPLEFT", fsl.left, "TOPRIGHT", 0, 0)
                    fsl.center:SetPoint("BOTTOMRIGHT", fsl.right, "BOTTOMLEFT", 0, 0)
                end
                if probe.hasFolderTabs then
                    local tState = active and "act" or "inact"
                    if fsl._tState ~= tState or fsl._tMode ~= "atlas" then
                        fsl._tState = tState
                        fsl._tMode = "atlas"
                        if active then
                            fsl.left:SetAtlas("uiframe-activetab-left", false)
                            fsl.center:SetAtlas("_uiframe-activetab-center", false)
                            fsl.right:SetAtlas("uiframe-activetab-right", false)
                        else
                            fsl.left:SetAtlas("uiframe-tab-left", false)
                            fsl.center:SetAtlas("_uiframe-tab-center", false)
                            fsl.right:SetAtlas("uiframe-tab-right", false)
                        end
                        if fsl.center.SetHorizTile then fsl.center:SetHorizTile(false) end
                        if fsl.center.SetVertTile then fsl.center:SetVertTile(false) end
                        Theme:_FlipTexVertical(fsl.left)
                        Theme:_FlipTexVertical(fsl.center)
                        Theme:_FlipTexVertical(fsl.right)
                        fsl.hl:ClearAllPoints()
                        fsl.hl:SetPoint("TOPLEFT", vis, "TOPLEFT", 4, -4)
                        fsl.hl:SetPoint("BOTTOMRIGHT", vis, "BOTTOMRIGHT", -4, 1)
                        fsl.hl:SetTexture(WHITE8X8)
                        fsl.hl:SetVertexColor(1.0, 0.88, 0.45, 0.16)
                    end
                    local vr, vg, vb, va = 1.0, 0.98, 0.94, bgOp
                    if not active then
                        vr, vg, vb = hovered and 0.94 or 0.66, hovered and 0.88 or 0.62, hovered and 0.78 or 0.56
                        va = (hovered and 0.98 or 0.90) * bgOp
                    end
                    fsl.left:SetVertexColor(vr, vg, vb, va)
                    fsl.center:SetVertexColor(vr, vg, vb, va)
                    fsl.right:SetVertexColor(vr, vg, vb, va)
                else
                    local tState = active and "act" or "inact"
                    if fsl._tState ~= tState or fsl._tMode ~= "tex" then
                        fsl._tState = tState
                        fsl._tMode = "tex"
                        local tabTex = active and "Interface\\PaperDollInfoFrame\\UI-Character-ActiveTab" or "Interface\\PaperDollInfoFrame\\UI-Character-InactiveTab"
                        fsl.left:SetTexture(tabTex)
                        fsl.center:SetTexture(tabTex)
                        fsl.right:SetTexture(tabTex)
                        fsl.left:SetTexCoord(0.06, 0.22, 0.72, 0.04)
                        fsl.center:SetTexCoord(0.22, 0.78, 0.72, 0.04)
                        fsl.right:SetTexCoord(0.78, 0.94, 0.72, 0.04)
                        fsl.hl:SetTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
                    end
                    local vr, vg, vb, va = 0.36, 0.32, 0.27, bgOp
                    if not active then
                        vr, vg, vb = hovered and 0.30 or 0.21, hovered and 0.27 or 0.19, hovered and 0.22 or 0.17
                        va = (hovered and 0.96 or 0.92) * bgOp
                    end
                    fsl.left:SetVertexColor(vr, vg, vb, va)
                    fsl.center:SetVertexColor(vr, vg, vb, va)
                    fsl.right:SetVertexColor(vr, vg, vb, va)
                end
                fsl.left:Show()
                fsl.center:Show()
                fsl.right:Show()
                if fsl.hl and fsl.hl.SetAlpha then
                    fsl.hl:SetAlpha(active and 0.12 or 0.24)
                    fsl.hl:Show()
                end
                SyncBlizzTextOffset(btn, 0, active and 0 or -1)
                if btn.label then
                    if active then
                        btn.label:SetTextColor(1.0, 0.84, 0.0)
                    elseif hovered then
                        btn.label:SetTextColor(1.0, 0.95, 0.72)
                    else
                        btn.label:SetTextColor(0.84, 0.80, 0.72)
                    end
                    if not btn._scHasCustomShadow then
                        btn._scHasCustomShadow = true
                        if btn.label.SetShadowColor then btn.label:SetShadowColor(0, 0, 0, 0.95) end
                        if btn.label.SetShadowOffset then btn.label:SetShadowOffset(1, -1) end
                    end
                end
            end
            vis:Show()
            if btn._scBtnGloss then btn._scBtnGloss:Hide() end
            return
        end
    end

    if btn._blizzTabFrame then
        btn._blizzTabFrame:Hide()
        if btn._blizzTabFrame._blizzFolderSlices and btn._blizzTabFrame._blizzFolderSlices.hl then
            btn._blizzTabFrame._blizzFolderSlices.hl:Hide()
        end
    end
    if isBlizz and btn._scIsDropdown and (not isIconToggle) and (not IsChatExcludedVisual(btn)) then
        HideBlizzRedButton(btn)
        Theme:_ApplyBlizzDropdown(btn, p, isHovered, isPushed, isEnabled, bgOp, active)
        return
    end
    if btn._scDropHilite then btn._scDropHilite:Hide() end
    local isActionRedSized = ((variant == "primary" or variant == "danger") and (bw >= 24 and bh >= 16))
        or ((bw >= 26 and bh >= 17) and ((not hasIco) or (btn.label and (btn.label:GetText() or "") ~= "")))
    local canBlizzRed = isBlizz
        and (not isIconToggle)
        and (not hasNavIcon)
        and (not btn._scIsDropdown)
        and (not btn._scNoBlizzRed)
        and (variant == "primary" or variant == "danger" or variant == "default" or variant == "subtle")
        and isActionRedSized
        and ((not hasIco) or (btn.label and (btn.label:GetText() or "") ~= ""))
        and (not IsChatExcludedVisual(btn))
    if canBlizzRed and ApplyBlizzRedButton(btn, p, variant, isHovered, isPushed, isEnabled, bgOp, bw, active) then
        return
    end
    HideBlizzRedButton(btn)
    if variant == "nav" then
        local parent = btn._textLayer or btn
        if btn.label then
            btn.label:ClearAllPoints()
            btn.label:SetPoint("LEFT", parent, "LEFT", btn._scNavIcon and 28 or 12, 0)
            btn.label:SetPoint("RIGHT", parent, "RIGHT", -8, 0)
            btn.label:SetJustifyH("LEFT")
            btn.label:SetWordWrap(false)
        end
        if not btn._scNavIndicator then
            local ind = btn:CreateTexture(nil, "OVERLAY", nil, 2)
            ind:SetWidth(3)
            ind:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -3)
            ind:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 3)
            btn._scNavIndicator = ind
        end
        local isBlizzNav = isBlizz and (not IsChatExcludedVisual(btn))
        local hasBlizzBarTex = isBlizzNav and (HasAtlas("groupfinder-highlightbar-yellow") or HasAtlas("groupfinder-highlightbar-blue"))
        if isBlizzNav and (not btn._scNavBlizzTex) then
            local btex = btn:CreateTexture(nil, "ARTWORK", nil, -2)
            btex:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
            btex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
            btn._scNavBlizzTex = btex
        end
        local sc = Theme._SC
        local bgNav, brNav, txtNav
        if not btn:IsEnabled() then
            bgNav = sc.navDisBg
            brNav = sc.navDisBr
            txtNav = p.textDim
            btn._scNavIndicator:Hide()
            if btn._scNavBlizzTex then btn._scNavBlizzTex:Hide() end
        elseif active then
            bgNav = isBlizz and sc.navActBg or p.accentDim
            brNav = isBlizz and sc.navActBr or p.accentBorder
            txtNav = sc.navActTxt
            if hasBlizzBarTex and btn._scNavBlizzTex then
                if HasAtlas("groupfinder-highlightbar-yellow") then
                    btn._scNavBlizzTex:SetAtlas("groupfinder-highlightbar-yellow", false)
                    btn._scNavBlizzTex:SetVertexColor(0.98, 0.88, 0.56, 0.52)
                else
                    btn._scNavBlizzTex:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
                    btn._scNavBlizzTex:SetVertexColor(0.95, 0.78, 0.28, 0.42)
                end
                btn._scNavBlizzTex:Show()
                btn._scNavIndicator:Hide()
            else
                if btn._scNavBlizzTex then btn._scNavBlizzTex:Hide() end
                local ic = isBlizz and sc.navActInd or (p.accentBorder or sc.defAccentBorder)
                btn._scNavIndicator:SetColorTexture(ic[1], ic[2], ic[3], 1.0)
                btn._scNavIndicator:Show()
            end
        elseif hovered then
            bgNav = isBlizz and sc.navHovBg or p.rowHoverBg
            brNav = isBlizz and sc.navHovBr or p.surfaceBorder
            txtNav = sc.navHovTxt
            if hasBlizzBarTex and btn._scNavBlizzTex then
                if HasAtlas("groupfinder-highlightbar-blue") then
                    btn._scNavBlizzTex:SetAtlas("groupfinder-highlightbar-blue", false)
                    btn._scNavBlizzTex:SetVertexColor(0.96, 0.88, 0.64, 0.34)
                else
                    btn._scNavBlizzTex:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
                    btn._scNavBlizzTex:SetVertexColor(0.88, 0.72, 0.30, 0.26)
                end
                btn._scNavBlizzTex:Show()
                btn._scNavIndicator:Hide()
            else
                if btn._scNavBlizzTex then btn._scNavBlizzTex:Hide() end
                btn._scNavIndicator:SetColorTexture(0.75, 0.60, 0.24, 0.55)
                btn._scNavIndicator:Show()
            end
        else
            bgNav = isBlizz and sc.navBlizzBg or sc.navDarkBg
            brNav = isBlizz and { 0.28, 0.24, 0.17, 0.65 } or sc.navDarkBr
            txtNav = isBlizz and sc.navBlizzTxt or p.textMuted
            btn._scNavIndicator:Hide()
            if btn._scNavBlizzTex then btn._scNavBlizzTex:Hide() end
        end
        ApplyBackdropSpec(btn, BACKDROP_SPEC, bgNav, brNav, false)
        if btn:IsEnabled() and (not (isBlizzNav and (active or hovered) and hasBlizzBarTex)) then
            ApplyButtonSurfaceGradient(btn, bgNav[1], bgNav[2], bgNav[3], bgNav[4] or 0.9, hovered, active, isBlizz or p.key == "native", false)
        else
            if btn._scGradBg then btn._scGradBg:Hide() end
            if btn._scBtnShadow then btn._scBtnShadow:Hide() end
        end
        if btn.label then
            btn.label:SetTextColor(txtNav[1], txtNav[2], txtNav[3])
        end
        if btn._scBtnGloss then btn._scBtnGloss:Hide() end
        return
    else
        if btn._scNavIndicator then btn._scNavIndicator:Hide() end
        if btn._scNavBlizzTex then btn._scNavBlizzTex:Hide() end
    end

    SyncBlizzTextOffset(btn, 0, 0)

    local sc = Theme._SC
    local bg, border, textColor
    local isIconToggle = (btn._scIconToggle == true)
    if isIconToggle then
        local enabled = btn:IsEnabled()
        local ac = btn._scToggleActiveCol or sc.togDefAc
        if not enabled then
            if btn._scToggleRing then
                for _, edge in pairs(btn._scToggleRing) do edge:Hide() end
            end
            if isQuietInactive then
                bg = sc.clearCol
                border = sc.clearCol
                textColor = p.textDim
            else
                bg = sc.togDisBg
                border = sc.togDisBr
                textColor = p.textDim
            end
        elseif active then
            local mult = hovered and 0.34 or 0.24
            bg = sc.togScratchBg
            bg[1], bg[2], bg[3], bg[4] = ac[1] * mult, ac[2] * mult, ac[3] * mult, hovered and 0.98 or 0.96
            border = sc.togScratchBr
            border[1], border[2], border[3], border[4] = ac[1], ac[2], ac[3], 1.0
            textColor = sc.togActTxt
            SetToggleSquareRingColor(EnsureToggleSquareRing(btn), ac[1], ac[2], ac[3], 1.0)
        elseif isQuietInactive then
            if btn._scToggleRing then
                for _, edge in pairs(btn._scToggleRing) do
                    edge:Hide()
                end
            end
            if hovered then
                bg = isBlizz and sc.ghostHovBlizzBg or p.rowHoverBg
                border = isBlizz and sc.ghostHovBlizzBr or p.surfaceBorder
                textColor = p.text
            else
                bg = sc.clearCol
                border = sc.clearCol
                textColor = p.textMuted
            end
        else
            if btn._scToggleRing then
                for _, edge in pairs(btn._scToggleRing) do
                    edge:Hide()
                end
            end
            bg = hovered and sc.togOffHovBg or sc.togOffBg
            border = hovered and (p.accentBorder or sc.togOffHovBr) or sc.togOffBr
            textColor = p.textMuted
        end
        if btn.ico then
            local inactiveDesat = not (btn._scIconOpts and btn._scIconOpts.keepColorWhenInactive == true)
            local desat = (not enabled) or (not active and inactiveDesat)
            if btn.ico.SetDesaturated then
                btn.ico:SetDesaturated(desat)
            end
            local col = btn._scIconOpts and btn._scIconOpts.color
            if not enabled then
                btn.ico:SetVertexColor(0.55, 0.55, 0.58, 0.45)
            elseif active then
                if col then
                    btn.ico:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
                else
                    btn.ico:SetVertexColor(1, 1, 1, 1)
                end
            else
                if col and not inactiveDesat then
                    btn.ico:SetVertexColor(col[1], col[2], col[3], hovered and 0.92 or 0.72)
                elseif desat then
                    btn.ico:SetVertexColor(0.72, 0.74, 0.78, hovered and 0.92 or 0.78)
                else
                    btn.ico:SetVertexColor(0.85, 0.87, 0.90, hovered and 0.92 or 0.78)
                end
            end
        end
    else
        if btn._scToggleRing then
            for _, edge in pairs(btn._scToggleRing) do
                edge:Hide()
            end
        end
        if not btn:IsEnabled() then
            bg = isBlizz and sc.btnDisBlizzBg or p.insetBg
            border = isBlizz and sc.btnDisBlizzBr or p.surfaceBorder
            textColor = p.textDim
        elseif variant == "primary" or (active and not isBlizz) then
            bg = hovered and p.accent or p.accentDim
            border = p.accentBorder
            textColor = (isBlizz and hovered) and sc.whiteTxt or p.text
        elseif active and isBlizz then
            bg = hovered and sc.btnActHovBlizzBg or sc.btnActBlizzBg
            border = sc.btnActBlizzBr
            textColor = sc.btnActBlizzTxt
        elseif variant == "danger" then
            bg = hovered and p.dangerHoverBg or p.dangerBg
            border = p.dangerBorder
            textColor = isBlizz and (hovered and sc.whiteTxt or sc.btnDangerBlizzTxt) or p.text
        elseif variant == "tab" then
            bg = hovered and p.rowHoverBg or p.surfaceBg
            border = p.surfaceBorder
            textColor = hovered and p.text or p.textMuted
        elseif variant == "ghost" then
            if btn._scHelpRing then
                bg = sc.clearCol
                border = sc.clearCol
                textColor = hovered and sc.helpHovTxt or sc.helpTxt
            elseif btn._scGhostSig and btn._scGhostSig ~= "" then
                bg = (hovered and btn._scGhostHovBg) or btn._scGhostBg or (hovered and (isBlizz and sc.ghostHovBlizzBg or p.rowHoverBg) or sc.clearCol)
                border = (hovered and btn._scGhostHovBr) or btn._scGhostBr or (hovered and (isBlizz and sc.ghostHovBlizzBr or p.surfaceBorder) or sc.clearCol)
                textColor = (hovered and btn._scGhostHovText) or btn._scGhostText or (hovered and (isBlizz and sc.ghostHovBlizzTxt or p.text) or p.textMuted)
            else
                bg = hovered and (isBlizz and sc.ghostHovBlizzBg or p.rowHoverBg) or sc.clearCol
                border = hovered and (isBlizz and sc.ghostHovBlizzBr or p.surfaceBorder) or sc.clearCol
                textColor = hovered and (isBlizz and sc.ghostHovBlizzTxt or p.text) or p.textMuted
            end
        elseif isBlizz then
            -- Sleek Modern Blizzard Charcoal-Bronze Matte Button (replaces archaic red boxes on default utility buttons)
            bg = hovered and sc.btnDefHovBlizzBg or sc.btnDefBlizzBg
            border = hovered and sc.btnDefHovBlizzBr or sc.btnDefBlizzBr
            textColor = hovered and sc.navActTxt or sc.btnDefBlizzTxt
        else
            bg = hovered and p.btnHoverBg or p.btnBg
            border = hovered and p.accentBorder or p.btnBorder
            textColor = p.text
        end
    end

    btn._scBgOpacity = bgOp
    btn._scBorderOpacity = brOp
    local useCarvedDefault = isBlizz
        and (not isChatExclBtn)
        and (not isIconToggle)
        and (not hasNavIcon)
        and (variant == "default" or active)
        and (variant ~= "ghost")
        and bw >= 32 and bh >= 18
    if useCarvedDefault and (not hovered) and btn:IsEnabled() then
        border = active and sc.btnActBlizzBr or { 0.64, 0.53, 0.30, 0.96 }
    end
    ApplyBackdropSpec(btn, useCarvedDefault and BLIZZ_INPUT_BACKDROP or BACKDROP_SPEC, bg, border, false)
    if useCarvedDefault and isPushed and isEnabled then
        SyncBlizzTextOffset(btn, 1, -1)
    end
    if variant ~= "ghost" and btn:IsEnabled() and bg and ((bg[4] or 1) * bgOp) > 0.04 then
        ApplyButtonSurfaceGradient(btn, bg[1], bg[2], bg[3], (bg[4] or 1) * bgOp, hovered, active, isBlizz or p.key == "native", variant == "tab")
    else
        btn._scGradR = nil
        if btn._scGradBg then btn._scGradBg:Hide() end
        if btn._scBtnShadow then btn._scBtnShadow:Hide() end
    end
    local suppressGloss = isIconToggle and isQuietInactive and not active and not hovered
    local glossScale = (variant == "tab" and active) and math.max(0.45, brOp) or bgOp
    if variant ~= "ghost" and (not suppressGloss) and btn:IsEnabled() and bw >= 28 and bh >= 18 and glossScale > 0.02 then
        if not btn._scBtnGloss then
            local gloss = btn:CreateTexture(nil, "ARTWORK", nil, 1)
            gloss:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -1)
            gloss:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -2, -1)
            btn._scBtnGloss = gloss
        end
        if variant == "tab" and active then
            btn._scBtnGloss:SetHeight(2)
            local ac = p.accentBorder or sc.defAccentBorder
            btn._scBtnGloss:SetColorTexture(ac[1], ac[2], ac[3], 0.96 * glossScale)
        else
            btn._scBtnGloss:SetHeight(1)
            btn._scBtnGloss:SetColorTexture(1, 0.96, 0.86, ((variant == "primary" or hovered) and 0.24 or 0.11) * glossScale)
        end
        btn._scBtnGloss:Show()
    elseif btn._scBtnGloss then
        btn._scBtnGloss:Hide()
    end
    if btn.label then
        btn.label:SetTextColor(textColor[1], textColor[2], textColor[3])
        if (useCarvedDefault or (btn._scBgOpacity ~= nil and btn._scBgOpacity < 0.65)) and not btn._scHasCustomShadow then
            btn._scHasCustomShadow = true
            if btn.label.SetShadowColor then btn.label:SetShadowColor(0, 0, 0, 0.95) end
            if btn.label.SetShadowOffset then btn.label:SetShadowOffset(1, -1) end
        end
    end
    Theme:_SyncDropdownArrowVisual(btn, p, isPushed, isEnabled, isHovered)
end

--- Scales a button's background/border fill opacity without dimming its text or icon.
function Theme:SetButtonBackgroundOpacity(btn, bgAlpha, borderAlpha)
    if not btn then
        return
    end
    local nextBg = math.max(0, math.min(1, tonumber(bgAlpha) or 1.0))
    local nextBr = (borderAlpha ~= nil) and math.max(0, math.min(1, tonumber(borderAlpha) or nextBg)) or nextBg
    if btn._scBgOpacity ~= nil
        and math.abs(btn._scBgOpacity - nextBg) < 0.004
        and math.abs((btn._scBorderOpacity or btn._scBgOpacity) - nextBr) < 0.004
    then
        return
    end
    btn._scBgOpacity = nextBg
    btn._scBorderOpacity = nextBr
    ApplyButtonColors(btn, btn._scColHov == true)
end

--- Resize a button to comfortably fit its localized text label without clipping.
function Theme:AutoFitButton(btn, minWidth, padding, maxWidth)
    if not btn or not btn.label then
        return 0
    end
    btn._scAutoMin = minWidth or btn._scAutoMin or 0
    if padding ~= nil then
        btn._scAutoPadCustom = padding
    end
    if maxWidth ~= nil then
        btn._scAutoMax = maxWidth
    end
    btn._scAutoFit = true
    autoFitButtons[btn] = true
    local fontRev = self._fontScaleRev or 0
    local pal = self:GetPalette()
    local curText = btn.label:GetText() or ""
    local curScale = (btn.GetEffectiveScale and btn:GetEffectiveScale()) or 1
    if btn._scLastAutoFitW
        and btn._scLastAutoText == curText
        and btn._scLastAutoDd == (btn._scIsDropdown and true or false)
        and btn._scLastAutoTheme == (pal and pal.key or "dark")
        and btn._scLastAutoScale == curScale
        and btn._scLastAutoFontRev == fontRev
        and btn._scLastAutoMin == btn._scAutoMin
        and btn._scLastAutoPad == (btn._scAutoPadCustom or -1)
        and btn._scLastAutoMax == (btn._scAutoMax or -1)
        and btn._scAutoFitW > 0
        and math.abs((btn:GetWidth() or 0) - btn._scAutoFitW) < 1
    then
        ApplyButtonColors(btn, false)
        return btn._scAutoFitW
    end
    btn._scLastAutoText = curText
    btn._scLastAutoDd = btn._scIsDropdown and true or false
    btn._scLastAutoTheme = pal and pal.key or "dark"
    btn._scLastAutoScale = curScale
    btn._scLastAutoFontRev = fontRev
    btn._scLastAutoMin = btn._scAutoMin
    btn._scLastAutoPad = btn._scAutoPadCustom or -1
    btn._scLastAutoMax = btn._scAutoMax or -1
    local isBlizz = self:IsBlizzard(pal)
    local isTab = (btn._scVariant == "tab")
    local textW = MeasureLabelWidth(btn)
    local minSafePad = (textW <= 12) and (isBlizz and 12 or 10)
        or (isTab and (isBlizz and 18 or 14) or (isBlizz and 20 or 16))
    local rawPad = btn._scAutoPadCustom or (isBlizz and 22 or 16)
    local pad = math.max(rawPad, minSafePad) + (btn._scIsDropdown and 14 or 0)
    local w = math.max(btn._scAutoMin, textW + pad)
    if btn._scAutoMax and w > btn._scAutoMax then
        w = btn._scAutoMax
    end
    w = math.floor(w + 0.5)
    btn._scAutoFitW = w
    btn._scLastAutoFitW = w
    if w > 0 and math.abs((btn:GetWidth() or 0) - w) >= 1 then
        btn:SetWidth(w)
    end
    ApplyButtonColors(btn, false)
    return btn._scAutoFitW or btn:GetWidth() or w
end

--- Arrange visible buttons/chips inside container width, wrapping onto new rows cleanly without clipping labels.
function Theme:FlowButtonGroup(container, btnList, gapX, gapY, startY)
    if not container or not btnList or #btnList == 0 then
        return startY or 0
    end
    local avail = math.floor((container:GetWidth() or 0) + 0.5)
    if avail <= 20 then
        avail = 320
    end
    local gx = gapX or 5
    local gy = gapY or 4
    local x, y, curRowH = 0, math.floor((startY or 0) + 0.5), 22
    local rowUsedH = 0
    for _, b in ipairs(btnList) do
        if b and b:IsShown() then
            local bw = math.floor((b._scFlowWidth or b._scAutoFitW or b:GetWidth() or 60) + 0.5)
            local bh = math.floor((b:GetHeight() or 22) + 0.5)
            if bh < 18 then bh = 22 end
            local helpExtra = b._pairedHelp and (math.floor((b._pairedHelp:GetWidth() or 18) + 0.5) + 4) or 0
            local unitW = bw + helpExtra
            if x > 0 and (x + unitW) > avail then
                x = 0
                y = y - (math.max(curRowH, rowUsedH > 0 and rowUsedH or curRowH) + gy)
                rowUsedH = 0
            end
            if bh > rowUsedH then rowUsedH = bh end
            if bh > curRowH then curRowH = bh end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", container, "TOPLEFT", x, y)
            if b._pairedHelp then
                b._pairedHelp:ClearAllPoints()
                b._pairedHelp:SetPoint("LEFT", b, "RIGHT", 4, 0)
            end
            x = x + unitW + gx
        end
    end
    local lastH = rowUsedH > 0 and rowUsedH or curRowH
    return math.abs(y) + lastH
end

--- Clear icon-button texture/tooltip state before restoring text mode.
function Theme:ClearButtonIcon(btn)
    if not btn then return end
    btn._scIconOpts = nil
    btn._scIconToggle = nil
    btn._scToggleActiveCol = nil
    btn._scBtnColorClean = nil
    if btn._scToggleRing then
        for _, edge in pairs(btn._scToggleRing) do
            edge:Hide()
        end
    end
    if btn.ico then
        btn.ico:Hide()
    end
end

--- Toggle colored-square (active) vs gray-square (inactive) state on an icon filter/toggle button.
function Theme:SetIconToggle(btn, active, activeColor)
    if not btn then return end
    btn._scIconToggle = true
    btn._scActive = (active == true)
    if activeColor ~= nil then
        btn._scToggleActiveCol = activeColor
    end
    local over = MouseIsOver and MouseIsOver(btn) or false
    local enabled = (not btn.IsEnabled) or btn:IsEnabled()
    ApplyButtonColors(btn, over and enabled)
end

local ICON_TEXCOORD_EXACT = {
    ["Interface\\PaperDollInfoFrame\\Character-Plus"] = { 0.14, 0.86, 0.14, 0.86 },
    ["Interface\\ChatFrame\\UI-ChatIcon-Chat-Up"] = { 0.15, 0.85, 0.15, 0.85 },
    ["Interface\\ChatFrame\\UI-ChatIcon-BattleNet"] = { 0.14, 0.86, 0.14, 0.86 },
    ["Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"] = { 0.18, 0.82, 0.18, 0.82 },
    ["Interface\\Buttons\\UI-GuildButton-PublicNote-Up"] = { 0.10, 0.88, 0.10, 0.88 },
    ["Interface\\Buttons\\UI-GuildButton-MOTD-Up"] = { 0.10, 0.88, 0.10, 0.88 },
    ["Interface\\Buttons\\UI-RefreshButton"] = { 0.14, 0.86, 0.14, 0.86 },
    ["Interface\\Buttons\\UI-OptionsButton"] = { 0.14, 0.86, 0.14, 0.86 },
    ["Interface\\Buttons\\UI-GroupLoot-Pass-Up"] = { 0.14, 0.86, 0.14, 0.86 },
    ["Interface\\Buttons\\UI-GroupLoot-Dice-Up"] = { 0.12, 0.88, 0.12, 0.88 },
    ["Interface\\GroupFrame\\UI-Group-LeaderIcon"] = { 0.12, 0.88, 0.12, 0.88 },
    ["Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon"] = { 0.14, 0.86, 0.14, 0.86 },
    ["Interface\\AddOns\\SocialCentral\\Media\\bell-on"] = { 0.04, 0.96, 0.00, 0.97 },
    ["Interface\\AddOns\\SocialCentral\\Media\\bell-on.tga"] = { 0.04, 0.96, 0.00, 0.97 },
    ["Interface\\AddOns\\SocialCentral\\Media\\bell-off"] = { 0.02, 0.98, 0.00, 1.00 },
    ["Interface\\AddOns\\SocialCentral\\Media\\bell-off.tga"] = { 0.02, 0.98, 0.00, 1.00 },
    ["Interface\\AddOns\\SocialCentral\\Media\\lock-closed"] = { 0.12, 0.88, 0.05, 0.95 },
    ["Interface\\AddOns\\SocialCentral\\Media\\lock-closed.tga"] = { 0.12, 0.88, 0.05, 0.95 },
    ["Interface\\AddOns\\SocialCentral\\Media\\lock-open"] = { 0.06, 0.79, 0.02, 0.95 },
    ["Interface\\AddOns\\SocialCentral\\Media\\lock-open.tga"] = { 0.06, 0.79, 0.02, 0.95 },
    ["Interface\\AddOns\\SocialCentral\\Media\\toast-party"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\toast-party.tga"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\toast-mail"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\toast-mail.tga"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\toast-online"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\toast-online.tga"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\icon"] = { 0.04, 0.96, 0.04, 0.96 },
    ["Interface\\AddOns\\SocialCentral\\Media\\icon.tga"] = { 0.04, 0.96, 0.04, 0.96 },
}
local TC_SPELL_ICON = { 0.08, 0.92, 0.08, 0.92 }
local TC_READY_ICON = { 0.12, 0.88, 0.12, 0.88 }
local TC_STATUS_ICON = { 0.10, 0.90, 0.10, 0.90 }
local TC_BNET_ICON = { 0.14, 0.86, 0.14, 0.86 }
local TC_CHAT_ICON = { 0.15, 0.85, 0.15, 0.85 }
local TC_MEDIA_ICON = { 0.04, 0.96, 0.04, 0.96 }
local TC_BELL_ICON = { 0.04, 0.96, 0.00, 0.97 }

function Theme:ResolveIconTexCoord(tex)
    if type(tex) == "number" then
        return TC_SPELL_ICON
    end
    if type(tex) ~= "string" then
        return nil
    end
    local exact = ICON_TEXCOORD_EXACT[tex]
    if exact then
        return exact
    end
    if tex:find("Interface\\Icons\\", 1, true) then
        return TC_SPELL_ICON
    elseif tex:find("ReadyCheck-", 1, true) then
        return TC_READY_ICON
    elseif tex:find("StatusIcon-", 1, true) then
        return TC_STATUS_ICON
    end
    return nil
end

function Theme:ResolveThreadIcon(kind, classFile, generalTarget)
    if (kind == "WHISPER" or kind == "BN_WHISPER") and classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile] then
        local cc = CLASS_ICON_TCOORDS[classFile]
        return "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES",
            { cc[1] + 0.03, cc[2] - 0.03, cc[3] + 0.03, cc[4] - 0.03 },
            1, 1, 1
    elseif kind == "BN_WHISPER" then
        return "Interface\\ChatFrame\\UI-ChatIcon-BattleNet", TC_BNET_ICON, 1, 1, 1
    elseif kind == "WHISPER" then
        return "Interface\\Icons\\INV_Letter_15", TC_SPELL_ICON, 1, 1, 1
    elseif kind == "GUILD" then
        return "Interface\\Icons\\INV_Shirt_GuildTabard_01", TC_SPELL_ICON, 1, 1, 1
    elseif kind == "OFFICER" then
        return "Interface\\Icons\\INV_Crown_01", TC_SPELL_ICON, 1.0, 0.92, 0.65
    elseif kind == "ALLIANCE" then
        return "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", TC_SPELL_ICON, 1, 1, 1
    elseif kind == "RAID" then
        return "Interface\\AddOns\\SocialCentral\\Media\\toast-party", TC_MEDIA_ICON, 1.0, 0.62, 0.24
    elseif kind == "PARTY" or kind == "INSTANCE_CHAT" then
        return "Interface\\AddOns\\SocialCentral\\Media\\toast-party", TC_MEDIA_ICON, 0.58, 0.82, 1.0
    elseif kind == "ROOM" then
        return "Interface\\AddOns\\SocialCentral\\Media\\icon", TC_MEDIA_ICON, 1, 1, 1
    elseif kind == "NOTES" then
        return "Interface\\Icons\\INV_Misc_Note_01", TC_SPELL_ICON, 1, 1, 1
    elseif kind == "MENTIONS" then
        return "Interface\\AddOns\\SocialCentral\\Media\\bell-on", TC_BELL_ICON, 1.0, 0.84, 0.28
    elseif kind == "ADDONS" then
        return "Interface\\Icons\\INV_Misc_Gear_01", TC_SPELL_ICON, 1.0, 0.86, 0.45
    elseif kind == "WORLD" then
        return "Interface\\Icons\\INV_Misc_Note_01", TC_SPELL_ICON, 0.45, 0.90, 0.78
    elseif kind == "LOOT_LOG" then
        return "Interface\\Icons\\INV_Misc_Bag_10_Blue", TC_SPELL_ICON, 0.86, 1.0, 0.88
    elseif kind == "SC_LOG" then
        return "Interface\\AddOns\\SocialCentral\\Media\\icon", TC_MEDIA_ICON, 1, 1, 1
    elseif kind == "LOCAL_YELL" or (kind == "GENERAL" and generalTarget and generalTarget.isYell) then
        return "Interface\\Icons\\Ability_Warrior_BattleShout", TC_SPELL_ICON, 1.0, 0.68, 0.68
    elseif kind == "PUB_CHANNEL" or (kind == "GENERAL" and generalTarget and generalTarget.channelId) then
        return "Interface\\Icons\\INV_Misc_Map_01", TC_SPELL_ICON, 1.0, 0.90, 0.84
    end
    return "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", TC_CHAT_ICON, 0.84, 0.92, 1.0
end

--- Configure or update an icon-only button with cropped game textures, disabled dimming, and hover tooltip.
function Theme:ConfigureIconButton(btn, width, height, tex, opts)
    if not btn then return end
    opts = type(opts) == "table" and opts or {}
    btn._scBtnColorClean = nil
    self:SyncButtonLayers(btn)
    btn._scAutoFit = false
    if width and height then
        btn:SetSize(width, height)
        btn._scAutoFitW = width
    end
    self:SetButtonText(btn, "")
    local layer = btn._textLayer or btn
    if not btn.ico then
        btn.ico = layer:CreateTexture(nil, "OVERLAY", nil, 2)
    else
        btn.ico:SetParent(layer)
    end
    btn.ico:ClearAllPoints()
    btn.ico:SetPoint("CENTER", layer, "CENTER", opts.offX or 0, opts.offY or 0)
    local minSide = math.min(width or (btn.GetWidth and btn:GetWidth()) or 20, height or (btn.GetHeight and btn:GetHeight()) or 20)
    local sz = opts.size or math.max(15, math.floor(minSide - 3))
    btn.ico:SetSize(sz, sz)
    if opts.atlas and self.HasAtlas and self:HasAtlas(opts.atlas) and btn.ico.SetAtlas then
        btn.ico:SetAtlas(opts.atlas, false)
    else
        btn.ico:SetTexture(tex)
        local tc = opts.texCoord or self:ResolveIconTexCoord(tex)
        if tc then
            btn.ico:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        else
            btn.ico:SetTexCoord(0, 1, 0, 1)
        end
    end
    local isDis = (opts.disabled == true) or (btn.IsEnabled and not btn:IsEnabled())
    if btn.ico.SetDesaturated then
        btn.ico:SetDesaturated(isDis)
    end
    local col = opts.color
    if col then
        btn.ico:SetVertexColor(col[1], col[2], col[3], isDis and 0.50 or (col[4] or 1))
    else
        btn.ico:SetVertexColor(1, 1, 1, isDis and 0.50 or 1)
    end
    btn.ico:Show()
    btn._scIconOpts = opts
    btn._scQuietInactive = (opts.quietInactive == true)
    if opts.toggle or opts.active ~= nil or btn._scIconToggle then
        self:SetIconToggle(btn, opts.active, opts.activeColor)
    elseif btn._scToggleRing then
        for _, edge in pairs(btn._scToggleRing) do
            edge:Hide()
        end
    end
    if not btn._scIconTipHooked then
        btn._scIconTipHooked = true
        if btn.SetMotionScriptsWhileDisabled then
            btn:SetMotionScriptsWhileDisabled(true)
        end
        btn:HookScript("OnEnter", function(selfBtn)
            local cur = selfBtn._scIconOpts
            if not (cur and GameTooltip) then return end
            local title, desc
            if type(cur.tooltipFn) == "function" then
                title, desc = cur.tooltipFn(selfBtn)
            else
                title, desc = cur.title, cur.desc
            end
            if title and title ~= "" then
                GameTooltip:SetOwner(selfBtn, cur.anchor or "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(title, 1.0, 0.88, 0.35, true)
                if desc and desc ~= "" then
                    GameTooltip:AddLine(desc, 0.85, 0.88, 0.94, true)
                end
                GameTooltip:Show()
            end
        end)
        btn:HookScript("OnLeave", function(selfBtn)
            if GameTooltip and GameTooltip:IsOwned(selfBtn) then
                GameTooltip:Hide()
            end
        end)
    end
end

local ORB_COL_OFFLINE = { 0.95, 0.32, 0.32 }
local ORB_COL_ONLINE = { 0.25, 0.88, 0.45 }
local function OnlineOfflineOrbTooltipFn(selfBtn)
    local L = ns.L
    local offOn = (selfBtn._scShowOffline == true)
    if offOn then
        return "|cfff54747" .. L["Showing Offline"] .. "|r",
            L["Click to show online players only"] .. "\n" .. L["Green = Online Only · Red = Showing Offline"]
    end
    return "|cff3fb950" .. L["Online Only"] .. "|r",
        L["Click to show offline players"] .. "\n" .. L["Green = Online Only · Red = Showing Offline"]
end

--- Apply green (Online Only) vs red (Showing Offline) orb visual to an online/offline toggle button.
function Theme:ApplyOnlineOfflineOrb(btn, showOffline, width, height)
    if not btn then return end
    local isShowOff = (showOffline == true)
    btn._scShowOffline = isShowOff
    local w = width or 24
    local h = height or 22
    local palKey = (self.GetThemeName and self:GetThemeName()) or "blizzard"
    local orbSig = (isShowOff and "1:" or "0:") .. tostring(w) .. "x" .. tostring(h) .. ":" .. palKey
    if btn._scOrbSig == orbSig then
        return
    end
    btn._scOrbSig = orbSig
    local tex = isShowOff
        and (FRIENDS_TEXTURE_DND or "Interface\\FriendsFrame\\StatusIcon-DnD")
        or (FRIENDS_TEXTURE_ONLINE or "Interface\\FriendsFrame\\StatusIcon-Online")
    local ringCol = isShowOff and ORB_COL_OFFLINE or ORB_COL_ONLINE
    self:ConfigureIconButton(btn, w, h, tex, {
        size = 15,
        toggle = true,
        active = true,
        activeColor = ringCol,
        tooltipFn = OnlineOfflineOrbTooltipFn,
    })
end

--- Create a compact hoverable 'Legend' pill that lists all icons and meanings for a toolbar.
function Theme:CreateLegendTag(parent, getItemsFn)
    local L = ns.L
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(78, 20)
    self:ApplyBackdrop(btn, "surface")
    local pip = btn:CreateTexture(nil, "OVERLAY", nil, 1)
    pip:SetSize(5, 5)
    pip:SetPoint("LEFT", btn, "LEFT", 7, 0)
    pip:SetColorTexture(0.95, 0.78, 0.28, 0.92)
    btn._pip = pip
    local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", pip, "RIGHT", 4, 0)
    lbl:SetText(L["Legend"])
    lbl:SetTextColor(0.94, 0.84, 0.50)
    btn.label = lbl
    local tw = math.ceil((lbl:GetStringWidth() or 48) + 22)
    btn:SetWidth(math.max(66, tw))
    btn._scAutoFitW = math.max(66, tw)
    btn:SetScript("OnEnter", function(selfBtn)
        local p = Theme:GetPalette()
        if selfBtn.SetBackdropBorderColor then
            local ac = p.accentBorder or { 0.96, 0.76, 0.22 }
            selfBtn:SetBackdropBorderColor(ac[1], ac[2], ac[3], 1.0)
        end
        pip:SetColorTexture(1.0, 0.88, 0.42, 1.0)
        lbl:SetTextColor(1.0, 0.95, 0.74)
        if not GameTooltip then return end
        local items = type(getItemsFn) == "function" and getItemsFn() or getItemsFn
        if type(items) ~= "table" or #items == 0 then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Icon Legend"], 1.0, 0.85, 0.25)
        for _, it in ipairs(items) do
            if it.tex then
                local ico = "|T" .. tostring(it.tex) .. ":14:14:0:0|t "
                if it.desc and it.desc ~= "" then
                    GameTooltip:AddDoubleLine(ico .. tostring(it.title or ""), tostring(it.desc), 0.96, 0.96, 0.98, 0.76, 0.82, 0.90)
                else
                    GameTooltip:AddLine(ico .. tostring(it.title or ""), 0.94, 0.95, 0.98, true)
                end
            elseif it.title then
                if it.desc and it.desc ~= "" then
                    GameTooltip:AddDoubleLine(tostring(it.title), tostring(it.desc), 0.96, 0.96, 0.98, 0.76, 0.82, 0.90)
                else
                    GameTooltip:AddLine(tostring(it.title), 0.85, 0.88, 0.94, true)
                end
            end
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        local p = Theme:GetPalette()
        if selfBtn.SetBackdropBorderColor then
            local br = (Theme:IsBlizzard(p) and { 0.44, 0.36, 0.22, 1.0 }) or (p and p.surfaceBorder) or { 0.35, 0.35, 0.35, 1.0 }
            selfBtn:SetBackdropBorderColor(br[1], br[2], br[3], 1.0)
        end
        pip:SetColorTexture(0.95, 0.78, 0.28, 0.92)
        lbl:SetTextColor(0.94, 0.84, 0.50)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
    end)
    return btn
end

local function SetNativeCloseRegionAlpha(btn, alphaVal)
    local getters = { btn.GetNormalTexture, btn.GetPushedTexture, btn.GetHighlightTexture, btn.GetDisabledTexture }
    for _, getter in ipairs(getters) do
        if getter then
            local okT, tex = pcall(getter, btn)
            if okT and tex and tex.SetAlpha then
                tex:SetAlpha(alphaVal)
            end
        end
    end
    if btn.GetRegions then
        local nReg = select("#", btn:GetRegions())
        for i = 1, nReg do
            local reg = select(i, btn:GetRegions())
            if reg and (not reg._scIsFlatClose) and reg.SetAlpha then
                reg:SetAlpha(alphaVal)
            end
        end
    end
end

local function SyncCloseButtonVisual(btn, pal, hovered)
    if not btn then return end
    local p = pal or Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    if isBlizz and btn._scNativeCloseTpl then
        SetNativeCloseRegionAlpha(btn, 1)
        if btn._scFlatCloseBox then
            btn._scFlatCloseBox:Hide()
        end
        return
    end
    if btn._scNativeCloseTpl then
        SetNativeCloseRegionAlpha(btn, 0)
    end
    local box = btn._scFlatCloseBox
    if not box then
        box = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        box:SetAllPoints(btn)
        box:EnableMouse(false)
        box._scIsInternalBtnLayer = true
        local fs = box:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("control"))
        fs:SetPoint("CENTER", box, "CENTER", 0, 0)
        fs:SetText("X")
        fs._scIsFlatClose = true
        box._fs = fs
        btn._scFlatCloseBox = box
        btn.label = btn.label or fs
    end
    if box.SetFrameLevel then
        box:SetFrameLevel(math.min(9990, (btn:GetFrameLevel() or 1) + 1))
    end
    local isHov = (hovered == true) or (btn._scCloseHovered == true)
    local bg = isHov and p.dangerHoverBg or p.btnBg
    local br = isHov and p.dangerBorder or p.btnBorder
    local tc = isHov and Theme._SC.whiteTxt or p.textMuted
    ApplyBackdropSpec(box, BACKDROP_SPEC, bg, br, false)
    if box._fs then
        box._fs:SetTextColor(tc[1], tc[2], tc[3])
    end
    box:Show()
end

local function SyncOfficialPortraitVisual(portBox, pal)
    if not portBox then return end
    local p = pal or Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    local isNat = (p and p.key == "native")
    if portBox._ring then
        if isBlizz then
            portBox._ring:SetVertexColor(0.95, 0.84, 0.56, 1.0)
        elseif isNat then
            portBox._ring:SetVertexColor(0.92, 0.76, 0.34, 1.0)
        else
            local ac = p.accentBorder or { 0.34, 0.76, 1.0 }
            portBox._ring:SetVertexColor(ac[1], ac[2], ac[3], 0.92)
        end
    end
    if portBox._bg then
        local ib = p.insetBg or { 0.04, 0.04, 0.05 }
        portBox._bg:SetVertexColor(ib[1], ib[2], ib[3], 1.0)
    end
end

--- Create a native Blizzard circular portrait medallion with metallic ring bezel.
function Theme:CreateOfficialPortrait(parent, texturePath, size, opts)
    opts = opts or {}
    local sz = size or 36
    local port = CreateFrame("Frame", opts.name, parent)
    port:SetSize(sz, sz)
    if port.EnableMouse then
        port:EnableMouse(false)
    end

    local bg = port:CreateTexture(nil, "BACKGROUND", nil, 0)
    bg:SetSize(sz - 4, sz - 4)
    bg:SetPoint("CENTER", port, "CENTER", 0, 0)
    bg:SetTexture(WHITE8X8)
    port._bg = bg

    local icon = port:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetSize(sz - 4, sz - 4)
    icon:SetPoint("CENTER", port, "CENTER", 0, 0)
    port._icon = icon
    port.icon = icon

    if port.CreateMaskTexture and icon.AddMaskTexture then
        local maskBg = port:CreateMaskTexture()
        maskBg:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        maskBg:SetAllPoints(bg)
        bg:AddMaskTexture(maskBg)

        local maskIco = port:CreateMaskTexture()
        maskIco:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        maskIco:SetAllPoints(icon)
        icon:AddMaskTexture(maskIco)
    end

    local ring = port:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetPoint("CENTER", port, "CENTER", 0, 0)
    local ringScale = 1.24
    if HasAtlas("Artifacts-PerkRing-Final") then
        ring:SetAtlas("Artifacts-PerkRing-Final", false)
        ringScale = 1.24
    elseif HasAtlas("common-ring-gold") then
        ring:SetAtlas("common-ring-gold", false)
        ringScale = 1.18
    else
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ring:SetTexCoord(0.03, 0.84, 0.03, 0.84)
        ringScale = 1.26
    end
    ring:SetSize(math.floor(sz * ringScale + 0.5), math.floor(sz * ringScale + 0.5))
    port._ring = ring
    port._ringScale = ringScale
    port:HookScript("OnSizeChanged", function(selfPort, w, h)
        local d = math.max(12, math.min(w or sz, h or sz))
        local inner = math.max(8, d - 4)
        if selfPort._bg then selfPort._bg:SetSize(inner, inner) end
        if selfPort._icon then selfPort._icon:SetSize(inner, inner) end
        if selfPort._ring then
            local rs = selfPort._ringScale or 1.24
            local rSz = math.floor(d * rs + 0.5)
            selfPort._ring:SetSize(rSz, rSz)
        end
    end)

    function port:SetPortraitTexture(nextTex, isAtlas)
        if isAtlas and nextTex and HasAtlas(nextTex) and self._icon.SetAtlas then
            self._icon:SetAtlas(nextTex, false)
            return
        end
        local src = nextTex or "Interface\\AddOns\\SocialCentral\\Media\\icon"
        if _G.SetPortraitToTexture then
            pcall(_G.SetPortraitToTexture, self._icon, src)
        else
            self._icon:SetTexture(src)
            self._icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end

    port:SetPortraitTexture(opts.atlas or texturePath, opts.atlas ~= nil)
    port._scSyncPortraitFn = SyncOfficialPortraitVisual
    officialPortraits[port] = true
    SyncOfficialPortraitVisual(port, self:GetPalette())
    return port
end

--- Create a native Blizzard UIPanelCloseButton that cleanly adapts across Blizzard, Classic Gold, and Dark themes.
function Theme:CreateCloseButton(parent, opts)
    opts = opts or {}
    local size = opts.size or 24
    local ok, btn = pcall(CreateFrame, "Button", opts.name, parent, "UIPanelCloseButton")
    if (not ok) or not btn then
        btn = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    else
        btn._scNativeCloseTpl = true
    end
    btn._scIsCloseButton = true
    btn._scLevelOffset = opts.levelOffset or 12
    btn:SetSize(size, size)
    local hitPad = opts.hitInset or -3
    if btn.SetHitRectInsets then
        btn:SetHitRectInsets(hitPad, hitPad, hitPad, hitPad)
    end
    if type(opts.onClick) == "function" then
        btn:SetScript("OnClick", opts.onClick)
    end
    if not btn._scCloseHooked then
        btn._scCloseHooked = true
        btn:HookScript("OnEnter", function(selfBtn)
            selfBtn._scCloseHovered = true
            SyncCloseButtonVisual(selfBtn, nil, true)
        end)
        btn:HookScript("OnLeave", function(selfBtn)
            selfBtn._scCloseHovered = false
            SyncCloseButtonVisual(selfBtn, nil, false)
        end)
        btn:HookScript("OnShow", function(selfBtn)
            SyncCloseButtonVisual(selfBtn)
        end)
    end
    btn._scSyncCloseFn = SyncCloseButtonVisual
    closeButtons[btn] = true
    SyncCloseButtonVisual(btn, self:GetPalette())
    return btn
end

--- Style an existing BackdropTemplate button with hover/disabled visuals.
function Theme:StyleButton(btn, variant)
    if not btn then
        return
    end
    if btn._scIsCloseButton then
        SyncCloseButtonVisual(btn)
        return
    end
    if btn._scIsMuteBtn then
        if btn.RefreshTheme then btn:RefreshTheme() end
        return
    end
    if btn._scIsHelpBtn then
        SyncHelpButtonVisual(btn)
        if btn._scLiteHelpBtn or (self:IsBlizzard() and (not IsChatExcludedVisual(btn))) then
            return
        end
    end
    btn._scVariant = variant or "default"
    if not btn._scHooksInstalled then
        btn._scHooksInstalled = true
        btn:HookScript("OnEnter", function(self)
            ApplyButtonColors(self, true)
        end)
        btn:HookScript("OnLeave", function(self)
            self._scPushed = false
            ApplyButtonColors(self, false)
        end)
        btn:HookScript("OnMouseDown", function(self)
            if self:IsEnabled() then
                self._scPushed = true
                ApplyButtonColors(self, true)
            end
        end)
        btn:HookScript("OnMouseUp", function(self)
            self._scPushed = false
            ApplyButtonColors(self, MouseIsOver and MouseIsOver(self) or false)
        end)
        btn:HookScript("OnEnable", function(self)
            ApplyButtonColors(self, false)
        end)
        btn:HookScript("OnDisable", function(self)
            self._scPushed = false
            ApplyButtonColors(self, false)
        end)
        btn:HookScript("OnShow", function(self)
            Theme:SyncButtonLayers(self)
            local curScale = (self.GetEffectiveScale and self:GetEffectiveScale()) or 1
            if self._scAutoFit and ((not self._scShownMeasured) or self._scMeasuredScale ~= curScale or self._scThemeKey ~= Theme:GetPalette().key) then
                self._scShownMeasured = true
                self._scMeasuredText = nil
                Theme:AutoFitButton(self)
            elseif self._scThemeKey ~= Theme:GetPalette().key then
                if self._scAutoFit then
                    Theme:AutoFitButton(self)
                else
                    ApplyButtonColors(self, false)
                end
            end
        end)
        btn:HookScript("OnSizeChanged", function(self)
            SyncBlizzTextOffset(self, 0, 0)
        end)
    end
    if btn._scAutoFit then
        local isBlizz = self:IsBlizzard()
        local isTab = (btn._scVariant == "tab")
        local textW = MeasureLabelWidth(btn)
        local minSafePad = (textW <= 12) and (isBlizz and 12 or 10)
            or (isTab and (isBlizz and 18 or 14) or (isBlizz and 20 or 16))
        local pad = math.max(btn._scAutoPadCustom or (isBlizz and 22 or 16), minSafePad)
        local w = math.max(btn._scAutoMin or 0, textW + pad)
        if btn._scAutoMax and w > btn._scAutoMax then
            w = btn._scAutoMax
        end
        w = math.floor(w + 0.5)
        btn._scAutoFitW = w
        if w > 0 and math.abs((btn:GetWidth() or 0) - w) >= 1 then
            btn:SetWidth(w)
        end
    end
    ApplyButtonColors(btn, false)
end

--- Create a themed button with centered clamped label.
function Theme:CreateButton(parent, width, height, text, variant)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 80, height or 24)
    btn._textLayer = CreateFrame("Frame", nil, btn)
    btn._textLayer:SetAllPoints()
    btn._textLayer._scIsInternalBtnLayer = true
    btn._textLayer:SetFrameLevel(math.max(1, btn:GetFrameLevel() + 4))
    local dispTxt, isDd = self:_ExtractDropdownLabel(text or "")
    btn._scIsDropdown = isDd
    btn.label = btn._textLayer:CreateFontString(nil, "OVERLAY", self:GetFontObject("control"))
    btn.label:SetText(dispTxt)
    self:StyleButton(btn, variant)
    return btn
end

--- Update button text while preserving padding/variant.
function Theme:SetButtonText(btn, text)
    if btn and btn.label then
        self:SyncButtonLayers(btn)
        local cleanText, isDd = self:_ExtractDropdownLabel(text or "")
        if cleanText ~= "" and btn._scIconOpts ~= nil then
            self:ClearButtonIcon(btn)
        end
        local p = self:GetPalette()
        if btn._scLastBtnText == cleanText and btn._scIsDropdown == isDd and btn._scThemeKey == p.key and btn.label:GetText() == cleanText then
            return
        end
        btn._scIsDropdown = isDd
        btn._scLastBtnText = cleanText
        btn._scMeasuredText = nil
        btn.label:SetText(cleanText)
        if btn._scAutoFit then
            self:AutoFitButton(btn)
        else
            ApplyButtonColors(btn, false)
        end
    end
end

--- Configure optional custom resting/hover colors for a "ghost" button (e.g. minimalist chat tabs).
function Theme:SetGhostAppearance(btn, opts)
    if not btn then
        return
    end
    if type(opts) == "table" then
        btn._scGhostBg = opts.bg
        btn._scGhostHovBg = opts.hovBg
        btn._scGhostBr = opts.br
        btn._scGhostHovBr = opts.hovBr
        btn._scGhostText = opts.text
        btn._scGhostHovText = opts.hovText
        btn._scGhostSig = tostring(opts.sig or "custom")
    else
        btn._scGhostBg = nil
        btn._scGhostHovBg = nil
        btn._scGhostBr = nil
        btn._scGhostHovBr = nil
        btn._scGhostText = nil
        btn._scGhostHovText = nil
        btn._scGhostSig = ""
    end
    btn._scBtnColorClean = nil
end

--- Update active toggle state on a tab or filter button.
function Theme:SetButtonActive(btn, active, variant)
    if not btn then
        return
    end
    self:SyncButtonLayers(btn)
    local nextActive = active and true or false
    local nextVariant = variant or btn._scVariant
    local p = self:GetPalette()
    if btn._scActive == nextActive and btn._scVariant == nextVariant and btn._scThemeKey == p.key then
        return
    end
    btn._scActive = nextActive
    if variant then
        btn._scVariant = variant
    end
    ApplyButtonColors(btn, false)
end

local STATUS_AWAY_RGB = { 0.96, 0.76, 0.22 }
local STATUS_BUSY_RGB = { 0.92, 0.36, 0.36 }
local STATUS_APP_RGB  = { 0.44, 0.70, 0.96 }

--- Update a ColorTexture or circular dot texture for a character state.
function Theme:ApplyStatusColor(tex, status)
    if not tex then
        return
    end
    local p = self:GetPalette()
    local c = p.unknown
    if status == "online" then
        c = p.online
    elseif status == "offline" then
        c = p.offline
    elseif status == "nearby" then
        c = p.nearby
    elseif status == "away" then
        c = STATUS_AWAY_RGB
    elseif status == "busy" then
        c = STATUS_BUSY_RGB
    elseif status == "app" then
        c = STATUS_APP_RGB
    end
    if tex._scKeepTexture then
        tex:SetVertexColor(c[1], c[2], c[3], 1)
    else
        tex:SetColorTexture(c[1], c[2], c[3], 1)
    end
end

local function ApplyInputBackdrop(target, focused, hovered, textTarget)
    if not target or not target.SetBackdrop then
        return
    end
    local p = Theme:GetPalette()
    local isBlizz = Theme:IsBlizzard(p)
    local isChatExcl = IsChatExcludedVisual(target)
    local wantBlizzTrim = isBlizz and (not isChatExcl)
    local desiredSpec = wantBlizzTrim and BLIZZ_INPUT_BACKDROP or BACKDROP_SPEC
    local bg, border, textColor
    local styleSig = tostring(p and p.key or "dark") .. ":" .. (focused and "F" or "_") .. (hovered and "H" or "_") .. (wantBlizzTrim and "B" or "_")
    if target._scAppliedBackdrop ~= desiredSpec then
        target:SetBackdrop(desiredSpec)
        target._scAppliedBackdrop = desiredSpec
        target._scInputStyleSig = nil
    end
    if target._scInputStyleSig == styleSig then
        return
    end
    target._scInputStyleSig = styleSig
    if isBlizz then
        local sc = Theme._SC
        bg = wantBlizzTrim and { 0.048, 0.044, 0.038, 1.0 } or sc.inBlizzBg
        if focused then
            border = wantBlizzTrim and { 1.0, 0.82, 0.28, 1.0 } or sc.inBlizzFocBr
        elseif hovered then
            border = wantBlizzTrim and { 0.78, 0.65, 0.34, 1.0 } or sc.inBlizzHovBr
        else
            border = wantBlizzTrim and { 0.46, 0.39, 0.25, 1.0 } or sc.inBlizzDefBr
        end
        textColor = sc.inBlizzTxt
    else
        bg = p.insetBg
        if focused then
            border = p.accentBorder
        elseif hovered then
            border = p.btnBorder
        else
            border = p.surfaceBorder
        end
        textColor = p.text
    end

    target:SetBackdropColor(bg[1], bg[2], bg[3], 1.0)
    target:SetBackdropBorderColor(border[1], border[2], border[3], 1.0)
    if not target._scNoInputShade and target.CreateTexture then
        if not target._scInputTopShade then
            local sh = target:CreateTexture(nil, "ARTWORK", nil, -1)
            sh:SetHeight(2)
            sh:SetPoint("TOPLEFT", target, "TOPLEFT", 1, -1)
            sh:SetPoint("TOPRIGHT", target, "TOPRIGHT", -1, -1)
            target._scInputTopShade = sh
        end
        target._scInputTopShade:SetColorTexture(0, 0, 0, focused and 0.32 or 0.50)
        target._scInputTopShade:Show()
        if wantBlizzTrim then
            if not target._scInputBotBevel then
                local bh = target:CreateTexture(nil, "ARTWORK", nil, -1)
                bh:SetHeight(1)
                bh:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", 1, 1)
                bh:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", -1, 1)
                target._scInputBotBevel = bh
            end
            target._scInputBotBevel:SetColorTexture(0.45, 0.39, 0.26, focused and 0.35 or 0.20)
            target._scInputBotBevel:Show()
        elseif target._scInputBotBevel then
            target._scInputBotBevel:Hide()
        end
    end
    if textTarget and textTarget.SetTextColor then
        textTarget:SetTextColor(textColor[1], textColor[2], textColor[3])
    end
end

function Theme:ApplyInputBackdrop(target, focused, hovered, textTarget)
    return ApplyInputBackdrop(target, focused, hovered, textTarget)
end

--- Apply responsive theme visuals and placeholder updates to a Theme EditBox.
function Theme:StyleEditBox(box)
    if not box then
        return
    end
    local p = self:GetPalette()
    local isBlizz = self:IsBlizzard(p)
    local isChatExcl = IsChatExcludedVisual(box)
    if not box._scNoBackdrop then
        ApplyInputBackdrop(box, box._scFocused, box._scHovered, box)
    end
    if box.placeholder then
        box.placeholder:SetTextColor(p.textDim[1], p.textDim[2], p.textDim[3])
    end
    if box._scSearchIco then
        if isBlizz and (not isChatExcl) then
            if box._scFocused then
                box._scSearchIco:SetVertexColor(0.98, 0.82, 0.28, 1.0)
            else
                box._scSearchIco:SetVertexColor(0.78, 0.72, 0.56, 0.95)
            end
        elseif box._scFocused then
            local ac = p.accentBorder or { 0.35, 0.78, 1.0 }
            box._scSearchIco:SetVertexColor(ac[1], ac[2], ac[3], 1.0)
        else
            local mc = p.textMuted or { 0.68, 0.74, 0.82 }
            box._scSearchIco:SetVertexColor(mc[1], mc[2], mc[3], 0.90)
        end
    end
    if box._scClearBtn and box._scClearBtn._blizzIco then
        local useBlizzClr = isBlizz and (not isChatExcl)
        box._scClearBtn._blizzIco:SetShown(useBlizzClr)
        if box._scClearBtn.label then
            box._scClearBtn.label:SetShown(not useBlizzClr)
        end
    end
end

function Theme:SetLastActiveWindow(ctx)
    self._lastActiveWindow = ctx or "external"
    self._lastActiveWindowAt = (_G.GetTime and _G.GetTime()) or 0
end

function Theme:GetLastActiveWindow()
    return self._lastActiveWindow or "external", self._lastActiveWindowAt or 0
end

function Theme:IsFrameMouseOverSafe(frm)
    if type(frm) ~= "table" or (ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(frm)) then
        return false
    end
    local safeMethodBool = ns.Safe and ns.Safe.MethodBool
    if safeMethodBool then
        if frm.IsForbidden and safeMethodBool(frm, "IsForbidden") ~= false then
            return false
        end
        if safeMethodBool(frm, "IsVisible") ~= true then
            return false
        end
        return safeMethodBool(frm, "IsMouseOver") == true
    end
    return false
end

function Theme:IsExternalLinkTargetHovered()
    return self:IsFrameMouseOverSafe(_G.AuctionFrame)
        or self:IsFrameMouseOverSafe(_G.AuctionHouseFrame)
        or self:IsFrameMouseOverSafe(_G.MailFrame)
        or self:IsFrameMouseOverSafe(_G.BankFrame)
        or self:IsFrameMouseOverSafe(_G.GuildBankFrame)
        or self:IsFrameMouseOverSafe(_G.ProfessionsFrame)
        or self:IsFrameMouseOverSafe(_G.TradeSkillFrame)
        or self:IsFrameMouseOverSafe(_G.CraftFrame)
end

--- Create a crisp, theme-aware, responsively padded EditBox (replaces inconsistent InputBoxTemplate 9-slices).
function Theme:InstallEditBoxLinkHook()
    if self._hookedChatEditInsertLink and (not (_G.ChatFrameUtil and type(_G.ChatFrameUtil.InsertLink) == "function") or self._hookedChatFrameUtilInsertLink) then
        return
    end
    local HandleChatEditInsertLink = self._handleChatEditInsertLinkFn
    if not HandleChatEditInsertLink then
        HandleChatEditInsertLink = function(text)
        if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
            Theme._explicitChatLinkOnce = nil
            return
        end
        if ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(text) then
            Theme._explicitChatLinkOnce = nil
            return
        end
        local explicitOnce = Theme._explicitChatLinkOnce == true
        Theme._explicitChatLinkOnce = nil
        if type(text) ~= "string" or text == "" then
            return
        end
        local monoNow = (GetTime and GetTime()) or 0
        if Theme._lastInsertLinkText == text and Theme._lastInsertLinkAt and (monoNow - Theme._lastInsertLinkAt) < 0.03 then
            return
        end
        Theme._lastInsertLinkText = text
        Theme._lastInsertLinkAt = monoNow

        local blizzBox = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
            or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
            or nil
        if blizzBox and blizzBox.HasFocus and blizzBox:HasFocus() then
            local chatActiveNow = (not ns.Compat or not ns.Compat.IsAddonModuleLoaded or ns.Compat.IsAddonModuleLoaded("chat"))
                and (not ns.db or not ns.db.settings or ns.db.settings.moduleChatEnabled ~= false)
                and (not ns.Compat or not ns.Compat.IsOfficialChatMode or not ns.Compat.IsOfficialChatMode())
            if not chatActiveNow then
                return
            end
            if ns.QuickReply and ns.QuickReply.IsDockedOfficialFocused and ns.QuickReply:IsDockedOfficialFocused() then
                if ns.QuickReply.ShowActiveOfficialEditBox then
                    ns.QuickReply:ShowActiveOfficialEditBox(blizzBox)
                end
                Theme:SetLastActiveWindow("quick_reply")
                ns.QuickReply.interactedOutside = false
                ns.QuickReply.lastInputAt = monoNow
                ns.QuickReply._lastOpaqueActivityAt = monoNow
                ns.QuickReply.idleCountdown = nil
            else
                Theme:SetLastActiveWindow("blizz_chat")
            end
            if _G.StackSplitFrame and _G.StackSplitFrame.IsShown and _G.StackSplitFrame:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
                pcall(_G.StackSplitFrame.Hide, _G.StackSplitFrame)
            end
            return
        end
        local box = Theme._focusedEditBox
        local kbFocus = _G.GetCurrentKeyBoardFocus and _G.GetCurrentKeyBoardFocus() or nil
        local qrInBox = ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame.inputBox or nil
        if kbFocus then
            local okForb, isForb = pcall(kbFocus.IsForbidden, kbFocus)
            if not okForb or isForb then
                return
            end
            local okVis, kbVis = pcall(kbFocus.IsVisible, kbFocus)
            if okVis and kbVis then
                if kbFocus == Theme._focusedEditBox or kbFocus == qrInBox or kbFocus == Theme._activeChatReplyBox then
                    box = kbFocus
                elseif not explicitOnce then
                    -- Respect external focused EditBoxes (Auction House search, Mail, Bags search, etc.) without hijacking focus.
                    return
                end
            end
        end
        local useQrOfficial = false
        local focusQrInput = false
        if not (box and box.HasFocus and box:HasFocus() and box:IsVisible() and (not box.IsEnabled or box:IsEnabled())) then
            box = nil
            local lastWin = Theme:GetLastActiveWindow()
            local extPanelHovered = (not explicitOnce) and Theme:IsExternalLinkTargetHovered()
            local isShiftMod = ((IsShiftKeyDown and IsShiftKeyDown() == true)
                or (IsModifiedClick and IsModifiedClick("CHATLINK") == true)) == true
            local isAddonChatMode = (ns.Compat and ns.Compat.IsAddonChatMode and ns.Compat.IsAddonChatMode()) == true
            -- Non-Shift InsertLink calls come from explicit Blizzard UI buttons (e.g. Dressing Room "Link Custom Set").
            -- When exclusive SC Chat is active and no external box/vendor panel owns the click, route straight to SC Chat.
            local allowUiLinkAutoTarget = (not isShiftMod) and (not extPanelHovered) and (explicitOnce or isAddonChatMode)
            local hubChatVisible = (ns.UI and ns.UI.IsChatTabVisible and ns.UI:IsChatTabVisible()
                and Theme._activeChatReplyBox and Theme._activeChatReplyBox.IsVisible and Theme._activeChatReplyBox:IsVisible()
                and (not Theme._activeChatReplyBox.IsEnabled or Theme._activeChatReplyBox:IsEnabled())) == true
            local qr = ns.QuickReply and ns.QuickReply.frame
            local qrVisible = (qr and qr.IsVisible and qr:IsVisible() and (not ns.QuickReply._combatFaded)) == true
            if (not qrVisible) and (not hubChatVisible) and allowUiLinkAutoTarget and isAddonChatMode
                and ns.QuickReply and ns.QuickReply.OpenThread
                and not (InCombatLockdown and InCombatLockdown())
                and (not ns.db or not ns.db.settings or ns.db.settings.quickReplyEnabled ~= false)
                and (not ns.Compat or not ns.Compat.IsModuleEnabled or ns.Compat.IsModuleEnabled("chat"))
            then
                local fallbackKey = (ns.QuickReply.IsWritableThreadKey and ns.QuickReply:IsWritableThreadKey(ns.QuickReply.activeKey) and ns.QuickReply.activeKey)
                    or (ns.QuickReply.GetPreservedThreadKey and ns.QuickReply:GetPreservedThreadKey())
                    or "ch:general"
                if ns.Chat and ns.Chat.threads and ns.Chat.threads[fallbackKey] then
                    ns.QuickReply:OpenThread(fallbackKey, false)
                elseif ns.QuickReply.OpenLatest then
                    ns.QuickReply:OpenLatest(false, false, true)
                end
                qr = ns.QuickReply and ns.QuickReply.frame
                qrVisible = (qr and qr.IsVisible and qr:IsVisible() and (not ns.QuickReply._combatFaded)) == true
            elseif qrVisible and allowUiLinkAutoTarget and ns.QuickReply
                and ns.QuickReply.IsWritableThreadKey and not ns.QuickReply:IsWritableThreadKey(ns.QuickReply.activeKey)
                and ns.QuickReply.SelectThread
                and not (InCombatLockdown and InCombatLockdown())
            then
                local fallbackKey = (ns.QuickReply.GetEnterTargetThreadKey and ns.QuickReply:GetEnterTargetThreadKey())
                    or (ns.QuickReply.GetPreservedThreadKey and ns.QuickReply:GetPreservedThreadKey())
                    or "ch:general"
                if fallbackKey and ns.Chat and ns.Chat.threads and ns.Chat.threads[fallbackKey] then
                    ns.QuickReply:SelectThread(fallbackKey, false)
                end
            end
            local qrOpaqueReady = (qrVisible and (not qr.GetAlpha or qr:GetAlpha() >= 0.85)) == true
            local qrSelected = (not extPanelHovered) and qrVisible and (
                explicitOnce
                or allowUiLinkAutoTarget
                or (qrOpaqueReady and lastWin == "quick_reply" and (not ns.QuickReply.interactedOutside))
            )
            local hubSelected = (not extPanelHovered) and hubChatVisible and (explicitOnce or allowUiLinkAutoTarget or lastWin == "hub_chat")
            local qrHovered = (qrVisible and qr.IsMouseOver and qr:IsMouseOver()) == true
            if qrSelected and ((not hubSelected) or lastWin == "quick_reply" or qrHovered) then
                if ns.QuickReply.IsOfficialOnlyThread and ns.QuickReply:IsOfficialOnlyThread() then
                    useQrOfficial = true
                elseif qr.inputBox and qr.inputBox.IsVisible and qr.inputBox:IsVisible()
                    and (not qr.inputBox.IsEnabled or qr.inputBox:IsEnabled())
                then
                    box = qr.inputBox
                    focusQrInput = true
                end
            elseif hubSelected then
                box = Theme._activeChatReplyBox
            end
        end
        if useQrOfficial and ns.QuickReply and ns.QuickReply.ActivateDockedOfficialInput then
            Theme._lastUiAutoInsertedText = text
            Theme._lastUiAutoInsertedAt = monoNow
            ns.QuickReply.interactedOutside = false
            ns.QuickReply.lastInputAt = monoNow
            ns.QuickReply._lastOpaqueActivityAt = monoNow
            ns.QuickReply.idleCountdown = nil
            if ns.QuickReply:ActivateDockedOfficialInput("") then
                local activeEb = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
                    or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
                    or _G.ChatFrame1EditBox
                if activeEb and activeEb.Insert then
                    local ins = text
                    if activeEb.GetText and activeEb.GetCursorPosition then
                        local cur = activeEb:GetText() or ""
                        local pos = activeEb:GetCursorPosition() or #cur
                        if pos > 0 and cur:sub(pos, pos) ~= " " then
                            ins = " " .. ins
                        end
                    end
                    if ins:sub(-1) ~= " " then
                        ins = ins .. " "
                    end
                    pcall(activeEb.Insert, activeEb, ins)
                end
                if ns.QuickReply.ShowActiveOfficialEditBox and activeEb then
                    ns.QuickReply:ShowActiveOfficialEditBox(activeEb)
                end
                if _G.StackSplitFrame and _G.StackSplitFrame.IsShown and _G.StackSplitFrame:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
                    pcall(_G.StackSplitFrame.Hide, _G.StackSplitFrame)
                end
            end
            return
        end
        if not box then
            return
        end
        local inserted = text
        if box._scInsertLinkMode ~= "full" then
            inserted = text:gsub("|cn[%a%d_]+:", "")
                :gsub("|c%x%x%x%x%x%x%x%x", "")
                :gsub("|r", "")
                :gsub("|H[^|]+|h%[?([^%]]*)%]?|h", "%1")
                :gsub("|T.-|t", "")
                :gsub("|A.-|a", "")
                :gsub("^%s+", "")
                :gsub("%s+$", "")
        elseif box.GetText and box.GetCursorPosition then
            local cur = box:GetText() or ""
            local pos = box:GetCursorPosition() or #cur
            if pos > 0 and cur:sub(pos, pos) ~= " " then
                inserted = " " .. inserted
            end
            if inserted:sub(-1) ~= " " then
                inserted = inserted .. " "
            end
        end
        if inserted ~= "" and box.Insert then
            local isQrTarget = (box == (ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame.inputBox))
            local isHubTarget = (box == Theme._activeChatReplyBox)
            if isQrTarget or isHubTarget then
                Theme._lastUiAutoInsertedText = text
                Theme._lastUiAutoInsertedAt = monoNow
                Theme._lastUiAutoInsertedTarget = isQrTarget and "qr" or "hub"
            end
            box:Insert(inserted)
            if focusQrInput and ns.QuickReply and ns.QuickReply.FocusInputBox then
                ns.QuickReply:FocusInputBox(nil, { fromDirectClick = true, deferOfficialDeactivate = true })
                if box.SetCursorPosition then
                    box:SetCursorPosition(#(box:GetText() or ""))
                end
            elseif box.SetFocus and not (box.HasFocus and box:HasFocus()) and not (InCombatLockdown and InCombatLockdown()) then
                pcall(box.SetFocus, box)
            end
            if box._scInsertLinkMode == "full" and _G.StackSplitFrame and _G.StackSplitFrame.IsShown and _G.StackSplitFrame:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
                pcall(_G.StackSplitFrame.Hide, _G.StackSplitFrame)
            end
        end
    end
        self._handleChatEditInsertLinkFn = HandleChatEditInsertLink
    end
    self._editBoxLinkHooked = true
    if type(_G.ChatEdit_InsertLink) == "function" and not self._hookedChatEditInsertLink then
        self._hookedChatEditInsertLink = true
        hooksecurefunc("ChatEdit_InsertLink", HandleChatEditInsertLink)
    end
    if _G.ChatFrameUtil and type(_G.ChatFrameUtil.InsertLink) == "function" and not self._hookedChatFrameUtilInsertLink then
        self._hookedChatFrameUtilInsertLink = true
        hooksecurefunc(_G.ChatFrameUtil, "InsertLink", HandleChatEditInsertLink)
    end
end

--- Populates GameTooltip with a group session's date, zone, member roster, and optional hint lines.
function Theme:PopulateGroupSnapshotTooltip(owner, snap, hintLines)
    if not (GameTooltip and snap and snap.roster and type(snap.roster.members) == "table") then
        return false
    end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    local count = snap.roster.size or #snap.roster.members
    local refTs = snap.startedAt or snap.msgTs
    local whenStr = (refTs and ns.Chat and ns.Chat.FormatWhenLabel) and ns.Chat:FormatWhenLabel(refTs, true) or ""
    local hdr = (whenStr ~= "")
        and ((count == 1) and string.format(L["Group · %s (1 player)"], whenStr) or string.format(L["Group · %s (%d players)"], whenStr, count))
        or ((count == 1) and L["Group (1 player)"] or string.format(L["Group (%d players)"], count))
    if snap.roster.zone and snap.roster.zone ~= "" then
        hdr = hdr .. " · " .. snap.roster.zone
    end
    GameTooltip:AddLine(hdr, 0.48, 0.72, 1.0, true)
    for _, mem in ipairs(snap.roster.members) do
        local cHex = (mem.c and ns.Compat and ns.Compat.ClassHex and ns.Compat.ClassHex(mem.c)) or "|cffe6edf3"
        local roleLbl = nil
        if mem.r == "TANK" then roleLbl = L["Tank"]
        elseif mem.r == "HEALER" then roleLbl = L["Healer"]
        elseif mem.r == "DAMAGER" then roleLbl = L["DPS"]
        end
        local isSelf = ns.Compat and ns.Compat.IsMe and ns.Compat.IsMe(mem.n)
        local leftTxt = cHex .. tostring(mem.n or "?") .. "|r" .. (isSelf and (" |cff8cc2ff(" .. L["You"] .. ")|r") or "")
        if roleLbl then
            GameTooltip:AddDoubleLine(leftTxt, roleLbl, 1, 1, 1, 0.72, 0.78, 0.86)
        else
            GameTooltip:AddLine(leftTxt, 1, 1, 1, true)
        end
    end
    GameTooltip:AddLine(" ")
    if type(hintLines) == "table" and #hintLines > 0 then
        for _, line in ipairs(hintLines) do
            if type(line) == "string" and line ~= "" then
                GameTooltip:AddLine(line, 0.65, 0.78, 0.92, true)
            end
        end
    else
        GameTooltip:AddLine(L["Click to whisper or invite members from this group"], 0.65, 0.78, 0.92, true)
    end
    GameTooltip:Show()
    return true
end

function Theme:ShowHyperlinkTooltip(owner, link)
    if not owner or type(link) ~= "string" or link == "" then
        return false
    end
    owner._scHoveredHyperlink = link
    if not GameTooltip then return false end
    if link:find("addon:SCentral:npc:", 1, true) then
        local npcName = link:match("addon:SCentral:npc:([^|]+)") or "?"
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("|cffffa040" .. npcName .. "|r", 1.0, 0.63, 0.25, true)
        GameTooltip:AddLine(L["NPC / World Speaker"], 0.80, 0.85, 0.92, true)
        GameTooltip:AddLine(L["Click: Copy Name · Shift+Click: Insert in Chat"], 0.65, 0.75, 0.86, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:w:", 1, true) or link:find("addon:SCentral:whisper:", 1, true) then
        local who = link:match("addon:SCentral:w:([^|]+)") or link:match("addon:SCentral:whisper:([^|]+)") or "?"
        local shownWho = who
        if ns.Compat and ns.Compat.IsStreamerMode and ns.Compat.IsStreamerMode() and shownWho:find("#", 1, true) and ns.Compat.MaskStreamerBNetName then
            shownWho = ns.Compat.MaskStreamerBNetName(shownWho)
        end
        local lk = (ns.Compat and ns.Compat.ParseCharacterFields and ns.Compat.ParseCharacterFields(who)) or who:lower()
        local sRow = (lk and ns.Store and ((ns.Store.socialByLookup and ns.Store.socialByLookup[lk])
            or (ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[lk]))) or nil
        local wl = (lk and ns.Watchlist and ns.Watchlist.GetEntry) and ns.Watchlist:GetEntry(lk) or nil
        local meta = (lk and ns.Store) and ((ns.Store.GetResolvedSocialMeta and ns.Store:GetResolvedSocialMeta(lk)) or (ns.Store.GetSocialMeta and ns.Store:GetSocialMeta(lk))) or nil
        local clsFile = (sRow and sRow.classFile) or (wl and wl.classFile)
        local lvl = (sRow and tonumber(sRow.level)) or (wl and tonumber(wl.level)) or 0
        local guildName = (sRow and sRow.guild) or (wl and wl.guild)
        local zoneName = (sRow and sRow.area) or (wl and wl.area)
        local clsHex = (clsFile and ns.Compat and ns.Compat.ClassHex) and ns.Compat.ClassHex(clsFile) or "|cffffe066"
        local headStr = clsHex .. shownWho .. "|r" .. ((lvl and lvl > 0) and (" |cff9da7b5[" .. L["Lv."] .. tostring(math.floor(lvl)) .. "]|r") or "")
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(headStr, 1.0, 0.88, 0.35, true)
        if guildName and guildName ~= "" then
            GameTooltip:AddLine("<" .. guildName .. ">", 0.35, 0.90, 0.48, true)
        end
        if zoneName and zoneName ~= "" then
            GameTooltip:AddLine(zoneName, 0.78, 0.84, 0.92, true)
        end
        if meta and meta.flag == "AVOID" then
            GameTooltip:AddLine("|cfff54747" .. L["AVOID"] .. "|r" .. ((meta.note and meta.note ~= "") and (" — " .. meta.note) or ""), 1.0, 0.40, 0.40, true)
        elseif meta and meta.note and meta.note ~= "" then
            GameTooltip:AddLine(L["Note"] .. ": " .. meta.note, 1.0, 0.88, 0.50, true)
        elseif wl and wl.note and wl.note ~= "" then
            GameTooltip:AddLine(L["Note"] .. ": " .. wl.note, 1.0, 0.88, 0.50, true)
        end
        GameTooltip:AddLine(L["Click: Whisper · Alt+Click: Invite · Ctrl+Click: Social Card · Right-click: Options"], 0.76, 0.84, 0.94, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:lootroll:", 1, true) then
        local rollResultId = link:match("addon:SCentral:lootroll:([^|]+)")
        local rec = (ns.LootRoll and ns.LootRoll.GetResultById and rollResultId) and ns.LootRoll:GetResultById(rollResultId) or nil
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Loot Roll Results"], 1.0, 0.85, 0.25, true)
        if rec then
            GameTooltip:AddLine(tostring(rec.name or "?"), 1.0, 1.0, 1.0, true)
            if rec.winnerName then
                local rVal = rec.winnerRoll and (" [" .. tostring(rec.winnerRoll) .. "]") or ""
                GameTooltip:AddLine(string.format(L["Winner: %s"], tostring(rec.winnerName)) .. rVal, 0.45, 0.94, 0.55, true)
            end
        end
        GameTooltip:AddLine(L["Click Results to inspect all teammate rolls"], 0.80, 0.88, 0.96, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:grp:", 1, true) then
        local idxStr, tKey = link:match("addon:SCentral:grp:(%d+):([^|]+)")
        local snap = (ns.Chat and ns.Chat.GetThreadGroupSnapshot) and ns.Chat:GetThreadGroupSnapshot(tKey, tonumber(idxStr)) or nil
        if snap and snap.roster and type(snap.roster.members) == "table" then
            return self:PopulateGroupSnapshotTooltip(owner, snap)
        end
        return false
    elseif link:find("addon:SCentral:msgact:", 1, true) then
        local idxStr, tKey = link:match("addon:SCentral:msgact:(%d+):?([^|]*)")
        if (not tKey or tKey == "") and ns.Chat then
            tKey = (ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() and ns.QuickReply.activeKey) or ns.Chat.activeThreadKey
        end
        local thr = tKey and ns.Chat and ns.Chat.threads and ns.Chat.threads[tKey]
        local entry = idxStr and thr and thr.messages and thr.messages[tonumber(idxStr) or -1]
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        if entry and tonumber(entry.ts) and tonumber(entry.ts) > 0 and ns.Chat and ns.Chat.FormatRelativeWhenText then
            GameTooltip:AddLine(ns.Chat:FormatRelativeWhenText(entry.ts), 1.0, 0.88, 0.35, true)
        else
            GameTooltip:AddLine(L["Message Actions"], 1.0, 0.88, 0.35, true)
        end
        if entry and entry.groupRosterId and ns.Chat and ns.Chat.GetThreadGroupSnapshot then
            local gSnap = ns.Chat:GetThreadGroupSnapshot(tKey, tonumber(idxStr))
            if gSnap and gSnap.roster then
                local gCnt = math.max(1, gSnap.roster.size or (gSnap.roster.members and #gSnap.roster.members) or 0)
                local gInfoLine = (gCnt == 1) and L["1 player in group"] or string.format(L["%d players in group"], gCnt)
                if gSnap.roster.zone and gSnap.roster.zone ~= "" then
                    gInfoLine = gSnap.roster.zone .. " · " .. gInfoLine
                end
                GameTooltip:AddLine(gInfoLine, 0.48, 0.76, 1.0, true)
            end
        end
        GameTooltip:AddLine(L["Click to quote, copy, or save to notes."], 0.82, 0.88, 0.94, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:guildact:", 1, true) then
        local idxStr, tKey = link:match("addon:SCentral:guildact:(%d+):?([^|]*)")
        if (not tKey or tKey == "") and ns.Chat then
            tKey = (ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() and ns.QuickReply.activeKey) or ns.Chat.activeThreadKey
        end
        local thr = tKey and ns.Chat and ns.Chat.threads and ns.Chat.threads[tKey]
        local entry = idxStr and thr and thr.messages and thr.messages[tonumber(idxStr) or -1]
        if type(entry) == "table" and entry.guildEventKind and ns.Chat and ns.Chat.BuildGuildMilestoneReplyText then
            GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
            GameTooltip:ClearLines()
            local isPromo = (entry.guildEventKind == "PROMOTE")
            GameTooltip:AddLine(isPromo and L["Congratulate Guild Member"] or L["Welcome Guild Member"], 0.30, 0.92, 0.48, true)
            GameTooltip:AddLine('"' .. ns.Chat:BuildGuildMilestoneReplyText(entry) .. '"', 1.0, 1.0, 1.0, true)
            GameTooltip:AddLine(L["Click: send in Guild chat · Right-click: edit before sending"], 0.78, 0.86, 0.94, true)
            GameTooltip:Show()
            return true
        end
        return false
    elseif link:find("addon:SCentral:url:", 1, true) then
        local encoded = link:match("addon:SCentral:url:([^|]+)")
        local decoded = (encoded and encoded ~= "" and ns.Chat and ns.Chat.DecodeUrlLink) and ns.Chat:DecodeUrlLink(encoded) or encoded
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        local host = type(decoded) == "string" and (decoded:match("^https?://([^/%?:]+)") or decoded:match("^([^/%?:]+)")) or nil
        if host and host ~= "" then
            GameTooltip:AddLine(host, 0.40, 0.78, 1.0, true)
        else
            GameTooltip:AddLine(L["Copy Link"], 0.40, 0.74, 1.0, true)
        end
        if decoded and decoded ~= "" then
            GameTooltip:AddLine(decoded, 1.0, 1.0, 1.0, true)
        end
        GameTooltip:AddLine(L["External link · Click to copy full URL"], 0.82, 0.88, 0.94, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:jump:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Jump to Message"], 0.45, 0.82, 1.0, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:react:", 1, true) then
        local tKey, idxStr, reactId = link:match("addon:SCentral:react:(.+):(%d+):([^:|]+)")
        if (not tKey or tKey == "") and ns.Chat then
            tKey = (ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() and ns.QuickReply.activeKey) or ns.Chat.activeThreadKey
        end
        local thr = tKey and ns.Chat and ns.Chat.threads and ns.Chat.threads[tKey]
        local entry = idxStr and thr and thr.messages and thr.messages[tonumber(idxStr) or -1]
        local rDef = nil
        if reactId and ns.Chat and ns.Chat.GetReactionCatalog then
            for _, def in ipairs(ns.Chat:GetReactionCatalog()) do
                if def and def.id == reactId then
                    rDef = def
                    break
                end
            end
        end
        local actors = entry and type(entry.reactions) == "table" and reactId and entry.reactions[reactId]
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        if rDef then
            local cnt = (type(actors) == "table") and #actors or 0
            local head = "|T" .. rDef.icon .. ":13:13:0:-1|t " .. rDef.label .. ((cnt > 0) and (" (" .. tostring(cnt) .. ")") or "")
            GameTooltip:AddLine(head, 0.96, 0.84, 0.35, true)
        else
            GameTooltip:AddLine(L["React"], 0.96, 0.84, 0.35, true)
        end
        if type(actors) == "table" and #actors > 0 then
            local streamerOn = ns.Compat and ns.Compat.IsStreamerMode and ns.Compat.IsStreamerMode()
            local shown = {}
            for i = 1, #actors do
                local a = tostring(actors[i] or "")
                if a ~= "" then
                    if streamerOn and a:find("#", 1, true) and ns.Compat.MaskStreamerBNetName then
                        a = ns.Compat.MaskStreamerBNetName(a)
                    end
                    shown[#shown + 1] = a
                end
            end
            if #shown > 0 then
                GameTooltip:AddLine(table.concat(shown, ", "), 0.90, 0.94, 0.98, true)
            end
        end
        GameTooltip:AddLine(L["Click to toggle this reaction."], 0.65, 0.75, 0.86, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:delnote:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Delete"], 1.0, 0.42, 0.42, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:spoiler:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Spoiler"], 0.82, 0.66, 1.0, true)
        GameTooltip:AddLine(L["Click to reveal or hide hidden text."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:chk:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Checklist"], 1.0, 0.84, 0.35, true)
        GameTooltip:AddLine(L["Click to toggle this item."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:poll:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Poll"], 1.0, 0.84, 0.35, true)
        GameTooltip:AddLine(L["Click to cast or change your vote."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:sched:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Scheduled Message"], 0.40, 0.78, 1.0, true)
        GameTooltip:AddLine(L["Click to send this scheduled message now."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:charhist:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["History by Character"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Click to switch character history."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:genfilter:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Filter General"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Click to adjust visible messages in General."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:tabfilter:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Filter"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Click to reset this tab's category filter."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("addon:SCentral:thread:", 1, true) then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Open Tab"], 0.45, 0.82, 1.0, true)
        GameTooltip:AddLine(L["Click to jump straight to this tab."], 0.78, 0.84, 0.92, true)
        GameTooltip:Show()
        return true
    elseif link:find("^addon:") or link:find("^player") or link:find("^BNplayer") or link:find("^channel:") then
        return false
    end

    if GameTooltip.SetHyperlink then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        if ok and GameTooltip:NumLines() and GameTooltip:NumLines() > 0 then
            if (IsModifiedClick and IsModifiedClick("COMPAREITEMS")) or (IsShiftKeyDown and IsShiftKeyDown()) then
                if _G.GameTooltip_ShowCompareItem then
                    pcall(_G.GameTooltip_ShowCompareItem, GameTooltip)
                end
            else
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["Click to view · Shift+Click to link"], 0.62, 0.72, 0.84, true)
                GameTooltip:AddLine(L["Hold Shift to compare"], 0.54, 0.64, 0.74, true)
            end
            GameTooltip:Show()
            return true
        else
            GameTooltip:Hide()
        end
    end
    return false
end

function Theme:HideHyperlinkTooltip(owner)
    if owner then
        owner._scHoveredHyperlink = nil
    end
    if GameTooltip and (not owner or GameTooltip:IsOwned(owner)) then
        GameTooltip:Hide()
    end
    if _G.ShoppingTooltip1 and _G.ShoppingTooltip1.Hide then _G.ShoppingTooltip1:Hide() end
    if _G.ShoppingTooltip2 and _G.ShoppingTooltip2.Hide then _G.ShoppingTooltip2:Hide() end
end

function Theme:OpenGroupSnapshotMenu(owner, threadKey, msgIdx)
    if not (owner and MenuUtil and MenuUtil.CreateContextMenu and ns.Chat and ns.Chat.GetThreadGroupSnapshot) then
        return false
    end
    local snap = ns.Chat:GetThreadGroupSnapshot(threadKey, tonumber(msgIdx))
    if not (snap and snap.roster and type(snap.roster.members) == "table") then
        return false
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        local count = snap.roster.size or #snap.roster.members
        local refTs = snap.startedAt or snap.msgTs
        local whenStr = (refTs and ns.Chat and ns.Chat.FormatWhenLabel) and ns.Chat:FormatWhenLabel(refTs, true) or ""
        local hdr = (whenStr ~= "")
            and ((count == 1) and string.format(L["Group · %s (1 player)"], whenStr) or string.format(L["Group · %s (%d players)"], whenStr, count))
            or ((count == 1) and L["Group (1 player)"] or string.format(L["Group (%d players)"], count))
        if snap.roster.zone and snap.roster.zone ~= "" then
            hdr = hdr .. " · " .. snap.roster.zone
        end
        local titleDesc = root:CreateTitle(hdr)
        if self.AttachMenuElevationInitializer then
            self:AttachMenuElevationInitializer(titleDesc, owner)
        end
        for _, mem in ipairs(snap.roster.members) do
            if mem.n and mem.n ~= "" then
                local isSelf = ns.Compat and ns.Compat.IsMe and ns.Compat.IsMe(mem.n)
                local roleSuffix = ""
                if mem.r == "TANK" then roleSuffix = " (" .. L["Tank"] .. ")"
                elseif mem.r == "HEALER" then roleSuffix = " (" .. L["Healer"] .. ")"
                elseif mem.r == "DAMAGER" then roleSuffix = " (" .. L["DPS"] .. ")"
                end
                if isSelf then
                    root:CreateTitle(mem.n .. " (" .. L["You"] .. ")" .. roleSuffix)
                else
                    local sub = root:CreateButton(mem.n .. roleSuffix)
                    local bLookup = mem.n:lower()
                    if ns.Compat and ns.Compat.ParseCharacterFields then
                        local lkRes = ns.Compat.ParseCharacterFields(mem.n)
                        if lkRes and lkRes ~= "" then
                            bLookup = lkRes
                        end
                    end
                    local bInfo = ns.Social and ns.Social.GetBNetLinkInfo and ns.Social:GetBNetLinkInfo(bLookup) or nil
                    local bAcc = bInfo and bInfo.bnetAccountID or nil
                    local bName = bInfo and bInfo.bnetName or nil
                    sub:CreateButton(L["Whisper"], function()
                        local chatModOn = (not ns.Compat or not ns.Compat.IsOfficialChatMode or not ns.Compat.IsOfficialChatMode())
                            and (not ns.Compat or not ns.Compat.IsModuleEnabled or ns.Compat.IsModuleEnabled("chat"))
                        local myFac = ns.Compat and ns.Compat.PlayerFaction and ns.Compat.PlayerFaction() or nil
                        local tgtFac = ns.Compat and ns.Compat.ResolveCharacterFaction and ns.Compat.ResolveCharacterFaction(mem.n, nil, bAcc) or nil
                        local isOppFac = (myFac and tgtFac and tgtFac ~= myFac) and true or false
                        local scConfirmed = ns.Chat and ns.Chat.IsPlayerAddonConfirmed and ns.Chat:IsPlayerAddonConfirmed(mem.n, bAcc)
                        if isOppFac and (not bName) and (not scConfirmed) then
                            if ns.Chat and ns.Chat.NotifyChatInlineFeedback then
                                ns.Chat:NotifyChatInlineFeedback(L["Cannot whisper opposing-faction targets unless they are Battle.net friends."], { threadKey = threadKey })
                            end
                            return
                        end
                        if chatModOn and ns.Chat and ns.Chat.OpenDirectConversation then
                            local openKey = ns.Chat:OpenDirectConversation({
                                targetName = mem.n,
                                bnetAccountID = bAcc,
                                bnetName = bName,
                                autoProbe = true,
                            })
                            if type(openKey) == "table" then
                                openKey = openKey.key
                            end
                            if openKey then
                                if ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown() and ns.QuickReply.SelectThread then
                                    ns.QuickReply:SaveCurrentDraft()
                                    ns.QuickReply:SelectThread(openKey, true)
                                elseif ns.UI and ns.UI.Refresh then
                                    ns.UI:Refresh()
                                end
                                return
                            end
                        end
                        if isOppFac and bName and ns.Compat and ns.Compat.BNetWhisper then
                            ns.Compat.BNetWhisper(bName, mem.n)
                        elseif (not isOppFac) and ns.Compat and ns.Compat.Whisper then
                            ns.Compat.Whisper(mem.n)
                        end
                    end)
                    if not (ns.Compat and ns.Compat.IsInMyGroup and ns.Compat.IsInMyGroup(mem.n)) then
                        sub:CreateButton(L["Invite to Group"], function()
                            if InCombatLockdown and InCombatLockdown() then
                                ns:Print("%s", L["Unavailable during combat."])
                            elseif ns.Compat and ns.Compat.Invite then
                                ns.Compat.Invite(mem.n, bAcc)
                            end
                        end)
                    end
                end
            end
        end
    end)
    return true
end

--- Creates a compact clickable sticky section header bar for chat message viewports.
function Theme:CreateStickySectionBar(parent, onAfterJump)
    if not parent then
        return nil
    end
    local bar = CreateFrame("Button", nil, parent)
    bar:SetHeight(20)
    bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bar:Hide()

    local bgTex = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    bgTex:SetAllPoints()
    bgTex:SetTexture(WHITE8X8)
    bgTex:SetVertexColor(0.09, 0.11, 0.15, 0.94)
    bar.bgTex = bgTex

    local hoverTex = bar:CreateTexture(nil, "HIGHLIGHT")
    hoverTex:SetAllPoints()
    hoverTex:SetTexture(WHITE8X8)
    hoverTex:SetVertexColor(1.0, 1.0, 1.0, 0.08)
    bar.hoverTex = hoverTex

    local accentBar = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    accentBar:SetWidth(2)
    accentBar:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -2)
    accentBar:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 1, 2)
    accentBar:SetTexture(WHITE8X8)
    accentBar:SetVertexColor(0.48, 0.68, 1.0, 0.95)
    bar.accentBar = accentBar

    local bottomLine = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    bottomLine:SetHeight(1)
    bottomLine:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bottomLine:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    bottomLine:SetTexture(WHITE8X8)
    bottomLine:SetVertexColor(0.32, 0.42, 0.56, 0.42)
    bar.bottomLine = bottomLine

    local jumpIco = bar:CreateTexture(nil, "OVERLAY", nil, 2)
    jumpIco:SetSize(12, 12)
    jumpIco:SetPoint("RIGHT", bar, "RIGHT", -5, 0)
    jumpIco:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up")
    jumpIco:SetVertexColor(0.75, 0.85, 0.98, 0.9)
    jumpIco:Hide()
    bar.jumpIco = jumpIco

    local labelFs = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelFs:SetPoint("LEFT", accentBar, "RIGHT", 6, 0)
    labelFs:SetPoint("RIGHT", jumpIco, "LEFT", -4, 0)
    labelFs:SetJustifyH("LEFT")
    labelFs:SetWordWrap(false)
    if labelFs.SetShadowColor then labelFs:SetShadowColor(0, 0, 0, 0.95) end
    if labelFs.SetShadowOffset then labelFs:SetShadowOffset(1, -1) end
    bar.labelFs = labelFs

    local function ShowBarTooltip(selfBar)
        if not GameTooltip then return end
        local sec = selfBar._activeSec
        if not sec then return end
        if sec.kind == "GROUP" and sec.threadKey and sec.msgIdx and ns.Chat and ns.Chat.GetThreadGroupSnapshot then
            local snap = ns.Chat:GetThreadGroupSnapshot(sec.threadKey, sec.msgIdx)
            if snap then
                local jumpHint = selfBar._canJump
                    and (selfBar._wouldJumpPrev and L["Left-click: Jump to the previous group"] or L["Left-click: Jump to the start of this group"])
                    or L["All messages in this view are already visible."]
                Theme:PopulateGroupSnapshotTooltip(selfBar, snap, {
                    jumpHint,
                    L["Right-click: Whisper or invite members"],
                })
                return
            end
        end
        GameTooltip:SetOwner(selfBar, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(sec.plainTitle or sec.label or "?", 0.85, 0.90, 0.98, true)
        GameTooltip:AddLine(
            selfBar._canJump and L["Left-click: Jump to the start of this section"] or L["All messages in this view are already visible."],
            0.65, 0.78, 0.92, true
        )
        GameTooltip:Show()
    end

    bar:SetScript("OnEnter", ShowBarTooltip)
    bar:SetScript("OnLeave", function(selfBar)
        if GameTooltip and GameTooltip:IsOwned(selfBar) then
            GameTooltip:Hide()
        end
    end)
    bar:SetScript("OnClick", function(selfBar, mouseBtn)
        local sec = selfBar._activeSec
        if not sec then return end
        if mouseBtn == "RightButton" then
            if sec.kind == "GROUP" and sec.threadKey and sec.msgIdx then
                Theme:OpenGroupSnapshotMenu(selfBar, sec.threadKey, sec.msgIdx)
            end
            return
        end
        if mouseBtn == "LeftButton" and selfBar._msgFrame and selfBar._trackState and ns.Chat and ns.Chat.JumpToStickySectionStart then
            local jumped = ns.Chat:JumpToStickySectionStart(selfBar._msgFrame, selfBar._trackState)
            if jumped and type(onAfterJump) == "function" then
                onAfterJump(selfBar)
            end
            if GameTooltip and GameTooltip:IsOwned(selfBar) then
                ShowBarTooltip(selfBar)
            end
        end
    end)

    return bar
end

--- Updates a sticky section bar from `msgFrame` scroll state and returns whether it is shown.
function Theme:SyncStickySectionBar(bar, msgFrame, trackState, isGroupThread, palette)
    if not (bar and msgFrame and trackState and ns.Chat and ns.Chat.ResolveStickySection) then
        if bar then
            bar._activeSec = nil
            bar:Hide()
        end
        return false
    end
    local activeSec, activeIdx, topIdx, _, offset, _, maxRange = ns.Chat:ResolveStickySection(msgFrame, trackState)
    if not activeSec then
        bar._activeSec = nil
        bar:Hide()
        return false
    end
    local isOffSticky = (bar._scOfficialMinimal == true)
    local wantShow
    if isOffSticky then
        wantShow = (offset > 2) and (maxRange > 2)
    else
        wantShow = (isGroupThread and (activeSec.kind == "GROUP" or maxRange > 0))
            or ((not isGroupThread) and maxRange > 0)
    end
    if not wantShow then
        bar._activeSec = nil
        bar:Hide()
        return false
    end

    local labelText = activeSec.label or ""
    local rgb = activeSec.rgb or { 0.50, 0.56, 0.64 }

    local atVeryTop = (offset >= math.max(0, maxRange - 1)) and (activeIdx <= 1) and ((activeSec.bannerLineIdx or 0) <= topIdx)
    local canJump = (maxRange > 0) and (not atVeryTop)
    local wouldJumpPrev = canJump and ((activeSec.bannerLineIdx or 0) >= topIdx) and (activeIdx > 1)

    bar._activeSec = activeSec
    bar._msgFrame = msgFrame
    bar._trackState = trackState
    bar._canJump = canJump
    bar._wouldJumpPrev = wouldJumpPrev

    local pal = palette or self:GetPalette()
    local sBg = (pal and pal.surfaceBg) or { 0.09, 0.11, 0.15 }
    local stickyBgA = isOffSticky and (0.58 * (bar._scStickyBgOpacity or 1.0)) or 0.94
    bar.bgTex:SetVertexColor(sBg[1], sBg[2], sBg[3], stickyBgA)
    bar.accentBar:SetVertexColor(rgb[1], rgb[2], rgb[3], isOffSticky and 0.85 or 0.95)
    bar.bottomLine:SetVertexColor(rgb[1], rgb[2], rgb[3], isOffSticky and 0.28 or 0.36)
    bar.jumpIco:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.92)
    bar.jumpIco:SetShown(canJump)
    if bar._lastLabel ~= labelText then
        bar._lastLabel = labelText
        bar.labelFs:SetText(labelText)
    end
    bar:Show()
    return true
end

function Theme:HandleGameHyperlinkClick(link, text, button, ownerFrame, insertBox)
    if type(link) ~= "string" or link == "" or link:find("^addon:") then
        return false
    end
    if link:sub(1, 16) == "censoredmessage:" then
        local clickBtn = button or "LeftButton"
        if ns.Chat and ns.Chat.HandleCensoredMessageHyperlink then
            return ns.Chat:HandleCensoredMessageHyperlink(link, text, clickBtn, false)
        end
        local blizzFrame = _G.DEFAULT_CHAT_FRAME or _G.ChatFrame1 or ownerFrame
        if _G.ChatFrame_OnHyperlinkShow then
            pcall(_G.ChatFrame_OnHyperlinkShow, blizzFrame, link, text, clickBtn)
            return true
        elseif _G.SetItemRef and not (InCombatLockdown and InCombatLockdown()) then
            pcall(_G.SetItemRef, link, text, clickBtn, blizzFrame)
            return true
        end
        return false
    end
    local isShiftOnly = (button == "LeftButton")
        and (IsShiftKeyDown and IsShiftKeyDown())
        and not (IsAltKeyDown and IsAltKeyDown())
        and not (IsControlKeyDown and IsControlKeyDown())
    if isShiftOnly and link:sub(1, 7) == "player:" then
        local rawTarget = link:match("^player:([^:]+)")
        local parsed = (rawTarget and rawTarget ~= "" and ns.Compat and ns.Compat.ParseCharacterName)
            and ns.Compat.ParseCharacterName(rawTarget) or nil
        local disp = (parsed and parsed.displayName) or rawTarget
        if disp and disp ~= "" then
            local blizzFocused = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
                or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
                or nil
            if blizzFocused and ((blizzFocused.IsVisible and not blizzFocused:IsVisible()) or (blizzFocused.HasFocus and not blizzFocused:HasFocus())) then
                blizzFocused = nil
            end
            local qrDockedFocused = (ns.QuickReply and ns.QuickReply.IsDockedOfficialFocused and ns.QuickReply:IsDockedOfficialFocused())
                and (_G.ChatFrame1EditBox) or nil
            local activeInput = blizzFocused
                or qrDockedFocused
                or ((insertBox and insertBox.IsVisible and insertBox:IsVisible() and insertBox.HasFocus and insertBox:HasFocus()) and insertBox)
                or nil
            if activeInput and activeInput.Insert and (not activeInput.IsEnabled or activeInput:IsEnabled()) then
                local cur = (activeInput.GetText and activeInput:GetText()) or ""
                local pos = (activeInput.GetCursorPosition and activeInput:GetCursorPosition()) or #cur
                local ins = ((pos > 0 and cur:sub(pos, pos) ~= " ") and " " or "") .. disp .. " "
                pcall(activeInput.Insert, activeInput, ins)
                return true
            end
            if not (ns.Compat and ns.Compat.IsMe and ns.Compat.IsMe(disp)) then
                local qrShown = (ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown()) == true
                local hubShown = (ns.SocialPanels and ns.SocialPanels._chatPanel and ns.SocialPanels._chatPanel:IsShown()) == true
                local fromHub = (insertBox ~= nil and insertBox == Theme._activeChatReplyBox)
                    or (hubShown and not qrShown)
                if ns.QuickReply and ns.QuickReply.TriggerWhoByName then
                    local tgtThread = fromHub
                        and (ns.Chat and ns.Chat.activeThreadKey)
                        or ((qrShown and ns.QuickReply.activeKey) or (ns.Chat and ns.Chat.activeThreadKey))
                    ns.QuickReply:TriggerWhoByName(disp, {
                        inlineChatOnly = true,
                        threadKey = tgtThread,
                        fromMessageClick = true,
                        preferHubFeedback = fromHub,
                    })
                    return true
                elseif ns.Watchlist and ns.Watchlist.CheckCharacter then
                    ns.Watchlist:CheckCharacter(disp, false)
                    return true
                elseif ns.Chat and ns.Chat.ExecuteSlashCommand then
                    ns.Chat:ExecuteSlashCommand('/who n-"' .. disp .. '"', true)
                    return true
                end
            end
        end
    end
    local isLinkMod = (IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown())
    if isLinkMod and type(text) == "string" and text ~= "" then
        local blizzBox = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
            or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
            or nil
        if blizzBox and blizzBox.IsVisible and blizzBox:IsVisible() and ((not blizzBox.HasFocus) or blizzBox:HasFocus()) then
            if _G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink then
                pcall(_G.ChatFrameUtil.InsertLink, text)
                return true
            elseif _G.ChatEdit_InsertLink then
                pcall(_G.ChatEdit_InsertLink, text)
                return true
            end
        end
        local isQrMsgSource = (insertBox ~= nil and ns.QuickReply and ns.QuickReply.frame and insertBox == ns.QuickReply.frame.inputBox)
        local isHubMsgSource = (insertBox ~= nil and insertBox == Theme._activeChatReplyBox)
        if isQrMsgSource
            and ns.QuickReply and ns.QuickReply.frame and ns.QuickReply.frame:IsShown()
            and ns.QuickReply.IsOfficialOnlyThread and ns.QuickReply:IsOfficialOnlyThread()
            and ns.QuickReply.ActivateDockedOfficialInput
        then
            Theme:SetLastActiveWindow("quick_reply")
            if ns.QuickReply:ActivateDockedOfficialInput("") then
                local activeEb = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
                    or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
                    or _G.ChatFrame1EditBox
                if activeEb and activeEb.Insert then
                    local ins = text
                    if activeEb.GetText and activeEb.GetCursorPosition then
                        local cur = activeEb:GetText() or ""
                        local pos = activeEb:GetCursorPosition() or #cur
                        if pos > 0 and cur:sub(pos, pos) ~= " " then
                            ins = " " .. ins
                        end
                    end
                    if ins:sub(-1) ~= " " then
                        ins = ins .. " "
                    end
                    pcall(activeEb.Insert, activeEb, ins)
                end
                return true
            end
        end
        if insertBox and insertBox.IsVisible and insertBox:IsVisible() and (not insertBox.IsEnabled or insertBox:IsEnabled()) and insertBox.Insert then
            if isQrMsgSource then
                Theme:SetLastActiveWindow("quick_reply")
            elseif isHubMsgSource then
                Theme:SetLastActiveWindow("hub_chat")
            end
            local cur = insertBox.GetText and insertBox:GetText() or ""
            local pos = insertBox.GetCursorPosition and insertBox:GetCursorPosition() or #cur
            local ins = ((pos > 0 and cur:sub(pos, pos) ~= " ") and " " or "") .. text .. " "
            insertBox:Insert(ins)
            if ns.QuickReply and ns.QuickReply.frame and insertBox == ns.QuickReply.frame.inputBox and ns.QuickReply.FocusInputBox then
                ns.QuickReply:FocusInputBox()
                if insertBox.SetCursorPosition then
                    insertBox:SetCursorPosition(#(insertBox:GetText() or ""))
                end
            elseif insertBox.SetFocus and not (InCombatLockdown and InCombatLockdown()) then
                pcall(insertBox.SetFocus, insertBox)
            end
            return true
        end
        if _G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink then
            pcall(_G.ChatFrameUtil.InsertLink, text)
            return true
        elseif _G.ChatEdit_InsertLink then
            pcall(_G.ChatEdit_InsertLink, text)
            return true
        end
    end
    local isDressMod = (IsModifiedClick and IsModifiedClick("DRESSUP"))
        or ((IsControlKeyDown and IsControlKeyDown()) and not (IsShiftKeyDown and IsShiftKeyDown()) and not (IsAltKeyDown and IsAltKeyDown()))
    if isDressMod and (link:find("^item:") or link:find("^transmog")) then
        local fullLink = link
        if type(text) == "string" and text:find("|H", 1, true) then
            fullLink = text
        else
            local nameTxt = (type(text) == "string" and text ~= "") and text or ""
            if not nameTxt:find("^%[") then
                nameTxt = "[" .. nameTxt .. "]"
            end
            fullLink = "|H" .. link .. "|h" .. nameTxt .. "|h"
        end
        local done = false
        if _G.DressUpItemLink then
            local ok, res = pcall(_G.DressUpItemLink, fullLink)
            done = ok and res ~= false
            if not done then
                ok, res = pcall(_G.DressUpItemLink, link)
                done = ok and res ~= false
            end
        end
        if not done and _G.DressUpLink then
            local ok = pcall(_G.DressUpLink, fullLink)
            done = ok
        end
        if not done and _G.HandleModifiedItemClick then
            local ok = pcall(_G.HandleModifiedItemClick, fullLink)
            done = ok
        end
        return true
    end
    if _G.ChatFrame_OnHyperlinkShow then
        pcall(_G.ChatFrame_OnHyperlinkShow, ownerFrame, link, text, button)
        return true
    elseif _G.SetItemRef and not (InCombatLockdown and InCombatLockdown()) then
        pcall(_G.SetItemRef, link, text, button, ownerFrame)
        return true
    end
    return false
end

--- Synchronize a native or custom CheckButton label and visual styling with the active theme palette.
function Theme:StyleCheckbox(cb, label)
    if not cb then return end
    local p = self:GetPalette()
    local lbl = label or cb.Text or cb.text or cb.label
    if lbl and lbl.SetTextColor then
        local enabled = (not cb.IsEnabled) or cb:IsEnabled()
        local tc = enabled and p.text or (p.textDim or p.textMuted)
        lbl:SetTextColor(tc[1], tc[2], tc[3])
    end
end

function Theme:CreateEditBox(parent, opts, optHeight, optPlaceholder)
    if type(opts) ~= "table" then
        if type(opts) == "number" then
            opts = { width = opts, height = type(optHeight) == "number" and optHeight or nil, placeholder = type(optPlaceholder) == "string" and optPlaceholder or nil }
        else
            opts = {}
        end
    end
    self:InstallEditBoxLinkHook()
    local box = CreateFrame("EditBox", opts.name, parent, "BackdropTemplate")
    box._scInsertLinkMode = opts.insertLinkMode or "name"
    box:SetSize(opts.width or 180, opts.height or 24)
    box:SetAutoFocus(opts.autoFocus == true)
    box:SetFontObject(opts.font or GameFontHighlight)
    local leftInset = opts.searchIcon and 23 or 9
    local rightInset = opts.clearButton and 22 or 9
    box:SetTextInsets(leftInset, rightInset, 2, 2)
    box:SetJustifyH("LEFT")
    if opts.maxLetters then
        box:SetMaxLetters(opts.maxLetters)
    end
    if opts.numeric then
        box:SetNumeric(true)
    end

    if opts.searchIcon then
        local sIco = box:CreateTexture(nil, "ARTWORK")
        sIco:SetSize(12, 12)
        sIco:SetPoint("LEFT", box, "LEFT", 7, 0)
        if HasAtlas("common-search-magnifyingglass") and sIco.SetAtlas then
            sIco:SetAtlas("common-search-magnifyingglass", false)
        else
            sIco:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
        end
        box._scSearchIco = sIco
    end

    local placeholder = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholder:SetPoint("LEFT", box, "LEFT", leftInset, 0)
    placeholder:SetPoint("RIGHT", box, "RIGHT", -rightInset, 0)
    placeholder:SetJustifyH("LEFT")
    placeholder:SetWordWrap(false)
    placeholder:SetText(opts.placeholder or "")
    box.placeholder = placeholder

    if opts.clearButton then
        local clearBtn = CreateFrame("Button", nil, box)
        clearBtn:SetSize(16, 16)
        clearBtn:SetPoint("RIGHT", box, "RIGHT", -4, 0)
        clearBtn._scLevelOffset = 4
        clearBtn:SetFrameLevel((box:GetFrameLevel() or 1) + 4)
        local xText = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        xText:SetPoint("CENTER", 0, 0)
        xText:SetText("x")
        clearBtn.label = xText
        local bIco = clearBtn:CreateTexture(nil, "ARTWORK")
        bIco:SetSize(14, 14)
        bIco:SetPoint("CENTER", 0, 0)
        if HasAtlas("common-search-clearbutton") and bIco.SetAtlas then
            bIco:SetAtlas("common-search-clearbutton", false)
        else
            bIco:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
        end
        bIco:SetVertexColor(0.85, 0.82, 0.74, 0.72)
        bIco:Hide()
        clearBtn._blizzIco = bIco
        clearBtn:SetScript("OnEnter", function()
            xText:SetFontObject(GameFontHighlightSmall)
            bIco:SetVertexColor(1.0, 0.96, 0.84, 1.0)
        end)
        clearBtn:SetScript("OnLeave", function()
            xText:SetFontObject(GameFontDisableSmall)
            bIco:SetVertexColor(0.85, 0.82, 0.74, 0.72)
        end)
        clearBtn:SetScript("OnClick", function()
            box:SetText("")
        end)
        clearBtn:Hide()
        box._scClearBtn = clearBtn
    end

    function box:UpdateClearButton()
        if not self._scClearBtn then
            return
        end
        local txt = self:GetText() or ""
        self._scClearBtn:SetShown(txt ~= "")
    end

    function box:UpdatePlaceholder()
        if not self.placeholder then
            return
        end
        local txt = self:GetText() or ""
        local hint = self.placeholder:GetText() or ""
        self.placeholder:SetShown(hint ~= "" and txt == "" and not self:HasFocus())
    end

    function box:SetPlaceholder(text)
        if self.placeholder then
            self.placeholder:SetText(text or "")
            self:UpdatePlaceholder()
        end
    end

    box:SetScript("OnEditFocusGained", function(self)
        self._scFocused = true
        Theme._focusedEditBox = self
        if self == Theme._activeChatReplyBox then
            Theme:SetLastActiveWindow("hub_chat")
        elseif ns.QuickReply and ns.QuickReply.frame and self == ns.QuickReply.frame.inputBox then
            Theme:SetLastActiveWindow("quick_reply")
        end
        self:UpdatePlaceholder()
        Theme:StyleEditBox(self)
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self._scFocused = false
        if Theme._focusedEditBox == self then
            Theme._focusedEditBox = nil
        end
        self:UpdatePlaceholder()
        Theme:StyleEditBox(self)
    end)
    box:SetScript("OnTextChanged", function(self)
        self:UpdatePlaceholder()
        self:UpdateClearButton()
    end)
    box:SetScript("OnEnter", function(self)
        self._scHovered = true
        Theme:StyleEditBox(self)
    end)
    box:SetScript("OnLeave", function(self)
        self._scHovered = false
        Theme:StyleEditBox(self)
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    self:RegisterListener(function()
        Theme:StyleEditBox(box)
    end)
    self:StyleEditBox(box)
    box:UpdatePlaceholder()
    return box
end

--- Enhance a Blizzard SearchBoxTemplate input with clean text insets, clipped instructions, and themed borders.
function Theme:StyleSearchBox(searchBox)
    if not searchBox then
        return
    end
    for _, regName in ipairs({ "Left", "Middle", "Right", "Mid" }) do
        local tex = searchBox[regName]
        if tex and tex.Hide then
            tex:Hide()
        end
    end

    searchBox._scLevelOffset = 2
    if not searchBox._scBg then
        local bg = CreateFrame("Frame", nil, searchBox:GetParent(), "BackdropTemplate")
        bg:SetPoint("TOPLEFT", searchBox, "TOPLEFT", 0, 0)
        bg:SetPoint("BOTTOMRIGHT", searchBox, "BOTTOMRIGHT", 0, 0)
        bg:SetFrameLevel(math.max(0, (searchBox:GetFrameLevel() or 1) - 1))
        bg:EnableMouse(false)
        bg._scIsInputBackdrop = true
        searchBox._scBg = bg

        searchBox:HookScript("OnEditFocusGained", function(self)
            self._scFocused = true
            ApplyInputBackdrop(self._scBg, true, self._scHovered, self)
        end)
        searchBox:HookScript("OnEditFocusLost", function(self)
            self._scFocused = false
            ApplyInputBackdrop(self._scBg, false, self._scHovered, self)
        end)
        searchBox:HookScript("OnEnter", function(self)
            self._scHovered = true
            ApplyInputBackdrop(self._scBg, self._scFocused, true, self)
        end)
        searchBox:HookScript("OnLeave", function(self)
            self._scHovered = false
            ApplyInputBackdrop(self._scBg, self._scFocused, false, self)
        end)
        self:RegisterListener(function()
            ApplyInputBackdrop(searchBox._scBg, searchBox._scFocused, searchBox._scHovered, searchBox)
            if searchBox.searchIcon then
                if Theme:IsBlizzard() and not IsChatExcludedVisual(searchBox) then
                    searchBox.searchIcon:SetVertexColor(0.88, 0.80, 0.52, 0.96)
                else
                    local pal = Theme:GetPalette()
                    local dim = (pal and pal.textMuted) or { 0.65, 0.72, 0.80 }
                    searchBox.searchIcon:SetVertexColor(dim[1], dim[2], dim[3], 0.90)
                end
            end
        end)
    end

    searchBox:SetTextInsets(22, 22, 2, 2)
    if searchBox.searchIcon then
        searchBox.searchIcon:ClearAllPoints()
        searchBox.searchIcon:SetPoint("LEFT", searchBox, "LEFT", 7, 0)
        if Theme:IsBlizzard() and not IsChatExcludedVisual(searchBox) then
            searchBox.searchIcon:SetVertexColor(0.88, 0.80, 0.52, 0.96)
        else
            local pal = Theme:GetPalette()
            local dim = (pal and pal.textMuted) or { 0.65, 0.72, 0.80 }
            searchBox.searchIcon:SetVertexColor(dim[1], dim[2], dim[3], 0.90)
        end
    end
    if searchBox.Instructions then
        searchBox.Instructions:ClearAllPoints()
        searchBox.Instructions:SetPoint("LEFT", searchBox, "LEFT", 22, 0)
        searchBox.Instructions:SetPoint("RIGHT", searchBox, "RIGHT", -22, 0)
        searchBox.Instructions:SetJustifyH("LEFT")
        searchBox.Instructions:SetWordWrap(false)
    end
    ApplyInputBackdrop(searchBox._scBg, searchBox._scFocused, searchBox._scHovered, searchBox)
end

local helpPopup
local guideSpotlight
local updatePopup
local movableRegistry = {}

local function CanDragWindow(win, opts)
    if not win then return false end
    if win.IsShown and not win:IsShown() then return false end
    if win._scLocked or win._scSizing then return false end
    if UIParent and win.GetParent and win:GetParent() ~= UIParent then
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        if not inCombat and win.SetParent then
            pcall(win.SetParent, win, UIParent)
        end
        if win:GetParent() ~= UIParent then
            return false
        end
    end
    if opts and type(opts.locked) == "function" and opts.locked() then return false end
    if opts and opts.combatLock and InCombatLockdown and InCombatLockdown() then
        return false
    end
    return true
end

local function GetRelativeScaleToUIParent(win)
    local scale = (win and win.GetScale and win:GetScale()) or 1
    if win and UIParent and win.GetParent and win:GetParent() == UIParent and win.GetEffectiveScale and UIParent.GetEffectiveScale then
        local we = win:GetEffectiveScale()
        local ue = UIParent:GetEffectiveScale()
        if we and ue and ue > 0 then
            scale = we / ue
        end
    end
    if not scale or scale <= 0 then
        scale = 1
    end
    return scale
end

Theme._viewportListeners = Theme._viewportListeners or {}

function Theme:GetScreenDimensions()
    local uw, uh
    if UIParent and UIParent.GetSize then
        uw, uh = UIParent:GetSize()
    end
    uw = tonumber(uw)
    uh = tonumber(uh)
    if not uw or not uh or uw < 300 or uh < 200 then
        if GetPhysicalScreenSize then
            local okP, pw, ph = pcall(GetPhysicalScreenSize)
            if okP and tonumber(pw) and tonumber(ph) and pw >= 300 and ph >= 200 then
                uw, uh = pw, ph
            end
        end
    end
    uw = math.floor((uw or 1280) + 0.5)
    uh = math.floor((uh or 720) + 0.5)
    return uw, uh, tostring(uw) .. "x" .. tostring(uh)
end

function Theme:GetScreenProfileKey()
    local _, _, key = self:GetScreenDimensions()
    return key
end

function Theme:ResolveResolutionBucket(rootTbl, createIfMissing)
    if type(rootTbl) ~= "table" then
        return nil, nil, false
    end
    local uw, uh, curKey = self:GetScreenDimensions()
    if type(rootTbl[curKey]) == "table" then
        return rootTbl[curKey], curKey, false
    end
    if not createIfMissing then
        local bestKey, bestBucket, bestDist = nil, nil, 999999
        for k, v in pairs(rootTbl) do
            if type(k) == "string" and type(v) == "table" then
                local bw, bh = k:match("^(%d+)x(%d+)$")
                bw = tonumber(bw)
                bh = tonumber(bh)
                if bw and bh then
                    local dw = math.abs(bw - uw)
                    local dh = math.abs(bh - uh)
                    if dw <= 24 and dh <= 24 then
                        local dist = dw + dh
                        if dist < bestDist then
                            bestDist = dist
                            bestKey = k
                            bestBucket = v
                        end
                    end
                end
            end
        end
        if bestBucket then
            return bestBucket, bestKey, true
        end
        return nil, curKey, false
    end
    rootTbl[curKey] = {}
    return rootTbl[curKey], curKey, false
end

function Theme:EnsureResolutionPositionsMigrated()
    if not ns.db or ns.db.windowPositionsMigratedToRes == true then
        return
    end
    local uw, uh, curKey = self:GetScreenDimensions()
    if uw < 300 or uh < 200 then
        return
    end
    if type(ns.db.windowPositionsByRes) ~= "table" then
        ns.db.windowPositionsByRes = {}
    end
    local bucket = ns.db.windowPositionsByRes[curKey]
    if type(bucket) ~= "table" then
        bucket = {}
        ns.db.windowPositionsByRes[curKey] = bucket
    end
    if type(ns.db.windowPositions) == "table" then
        for posKey, posData in pairs(ns.db.windowPositions) do
            if type(posKey) == "string" and type(posData) == "table" and bucket[posKey] == nil then
                bucket[posKey] = {
                    anchor = posData.anchor,
                    dx = posData.dx,
                    dy = posData.dy,
                    width = posData.width,
                    height = posData.height,
                }
            end
        end
    end
    if type(ns.db.window) == "table" then
        local winW = tonumber(ns.db.window.width)
        local winH = tonumber(ns.db.window.height)
        if (winW and winW > 0 and winW ~= 790) or (winH and winH > 0 and winH ~= 520) or bucket["main"] ~= nil then
            if type(bucket["main"]) ~= "table" then
                bucket["main"] = {}
            end
            if winW and winW > 0 and bucket["main"].width == nil then
                bucket["main"].width = math.floor(winW + 0.5)
            end
            if winH and winH > 0 and bucket["main"].height == nil then
                bucket["main"].height = math.floor(winH + 0.5)
            end
        end
    end
    ns.db.windowPositionsMigratedToRes = true
end

function Theme:GetSavedWindowPosition(posKey)
    if not (posKey and ns.db) then return nil end
    self:EnsureResolutionPositionsMigrated()
    local byRes = ns.db.windowPositionsByRes
    local bucket = type(byRes) == "table" and self:ResolveResolutionBucket(byRes, false) or nil
    local rec = type(bucket) == "table" and bucket[posKey] or nil
    if type(rec) == "table" and rec.dx ~= nil and rec.dy ~= nil then
        return rec
    end
    return nil
end

function Theme:HasSavedWindowPosition(posKey)
    return self:GetSavedWindowPosition(posKey) ~= nil
end

function Theme:SetSavedWindowPosition(posKey, data)
    if not (posKey and ns.db and type(data) == "table") then return end
    self:EnsureResolutionPositionsMigrated()
    if type(ns.db.windowPositionsByRes) ~= "table" then
        ns.db.windowPositionsByRes = {}
    end
    if type(ns.db.windowPositions) ~= "table" then
        ns.db.windowPositions = {}
    end
    local bucket = self:ResolveResolutionBucket(ns.db.windowPositionsByRes, true)
    local prev = type(bucket[posKey]) == "table" and bucket[posKey] or nil
    local rec = {
        anchor = data.anchor or (prev and prev.anchor) or "CENTER",
        dx = data.dx,
        dy = data.dy,
        width = data.width or (prev and prev.width) or nil,
        height = data.height or (prev and prev.height) or nil,
    }
    bucket[posKey] = rec
    ns.db.windowPositions[posKey] = {
        anchor = rec.anchor,
        dx = rec.dx,
        dy = rec.dy,
    }
end

function Theme:SaveWindowSize(posKey, w, h)
    if not (posKey and ns.db and tonumber(w) and tonumber(h)) then return end
    self:EnsureResolutionPositionsMigrated()
    if type(ns.db.windowPositionsByRes) ~= "table" then
        ns.db.windowPositionsByRes = {}
    end
    local bucket = self:ResolveResolutionBucket(ns.db.windowPositionsByRes, true)
    if type(bucket[posKey]) ~= "table" then
        bucket[posKey] = {}
    end
    bucket[posKey].width = math.floor(tonumber(w) + 0.5)
    bucket[posKey].height = math.floor(tonumber(h) + 0.5)
end

function Theme:GetSavedWindowSize(posKey)
    if not (posKey and ns.db) then return nil, nil end
    self:EnsureResolutionPositionsMigrated()
    local byRes = ns.db.windowPositionsByRes
    local bucket = type(byRes) == "table" and self:ResolveResolutionBucket(byRes, false) or nil
    local rec = type(bucket) == "table" and bucket[posKey] or nil
    if type(rec) == "table" and tonumber(rec.width) and tonumber(rec.height) then
        return tonumber(rec.width), tonumber(rec.height)
    end
    return nil, nil
end

function Theme:ClearSavedWindowPosition(posKey, clearSizeAlso)
    if not (posKey and ns.db) then return end
    self:EnsureResolutionPositionsMigrated()
    local byRes = ns.db.windowPositionsByRes
    if type(byRes) == "table" then
        local bucket, _, _ = self:ResolveResolutionBucket(byRes, false)
        if type(bucket) == "table" and type(bucket[posKey]) == "table" then
            if clearSizeAlso ~= false or (bucket[posKey].width == nil and bucket[posKey].height == nil) then
                bucket[posKey] = nil
            else
                bucket[posKey].dx = nil
                bucket[posKey].dy = nil
                bucket[posKey].anchor = nil
            end
        end
    end
    if type(ns.db.windowPositions) == "table" then
        ns.db.windowPositions[posKey] = nil
    end
end

function Theme:RegisterViewportListener(ownerKey, fn)
    if not ownerKey or type(fn) ~= "function" then return end
    self._viewportListeners = self._viewportListeners or {}
    self._viewportListeners[ownerKey] = fn
end

local function ResolveMoveAnchor(win, opts)
    local raw = opts and opts.anchor or "CENTER"
    if type(raw) == "function" then
        local ok, res = pcall(raw, win)
        if ok and (res == "TOP" or res == "BOTTOM" or res == "CENTER") then
            return res
        end
        return "CENTER"
    elseif raw == "AUTO_VERTICAL" and win and UIParent then
        local top = win.GetTop and win:GetTop() or nil
        local bot = win.GetBottom and win:GetBottom() or nil
        local utop = UIParent.GetTop and UIParent:GetTop() or nil
        local ubot = (UIParent.GetBottom and UIParent:GetBottom()) or 0
        if top and bot and utop and top == top and bot == bot then
            local scale = GetRelativeScaleToUIParent(win)
            local topGap = utop - (top * scale)
            local botGap = (bot * scale) - ubot
            return (botGap < topGap) and "BOTTOM" or "TOP"
        end
        return "TOP"
    end
    return raw
end

local function SaveWindowCenterOffset(win, posKey, opts)
    if not (win and posKey and ns.db) then return end
    if UIParent and win.GetParent and win:GetParent() ~= UIParent then return end
    local scale = GetRelativeScaleToUIParent(win)
    local cx, cy = win:GetCenter()
    local ux, uy
    if UIParent then
        ux, uy = UIParent:GetCenter()
    end
    local anchor = ResolveMoveAnchor(win, opts)
    local isAutoVert = (opts and opts.anchor == "AUTO_VERTICAL") or nil

    if anchor == "TOP" then
        local top = win:GetTop()
        local utop = UIParent and UIParent:GetTop()
        if cx and top and ux and utop and cx == cx and top == top then
            Theme:SetSavedWindowPosition(posKey, {
                anchor = "TOP",
                autoVert = isAutoVert,
                dx = math.floor((cx * scale - ux) + 0.5),
                dy = math.floor((top * scale - utop) + 0.5),
            })
        end
    elseif anchor == "BOTTOM" then
        local bot = win:GetBottom()
        local ubot = (UIParent and UIParent:GetBottom()) or 0
        if cx and bot and ux and bot == bot then
            Theme:SetSavedWindowPosition(posKey, {
                anchor = "BOTTOM",
                autoVert = isAutoVert,
                dx = math.floor((cx * scale - ux) + 0.5),
                dy = math.floor((bot * scale - ubot) + 0.5),
            })
        end
    else
        if cx and cy and ux and uy and cx == cx and cy == cy then
            Theme:SetSavedWindowPosition(posKey, {
                anchor = "CENTER",
                dx = math.floor((cx * scale - ux) + 0.5),
                dy = math.floor((cy * scale - uy) + 0.5),
            })
        end
    end
end

function Theme:SaveWindowPosition(win, posKey, opts)
    SaveWindowCenterOffset(win, posKey, opts)
end

function Theme:RestoreWindowPosition(win, posKey, combatLock, opts)
    if not win or (win._scLocked and not (opts and opts.allowLockedRestore)) then
        return false
    end
    if UIParent and win.GetParent and win:GetParent() ~= UIParent then
        return false
    end
    if not (posKey and ns.db) then
        return false
    end
    local saved = self:GetSavedWindowPosition(posKey)
    if type(saved) ~= "table" or saved.dx == nil or saved.dy == nil then
        return false
    end
    if combatLock and InCombatLockdown and InCombatLockdown() then
        return false
    end
    local uw, uh
    if UIParent then
        uw, uh = UIParent:GetSize()
    end
    local ww, wh = win:GetSize()
    local scale = GetRelativeScaleToUIParent(win)
    local dx = tonumber(saved.dx)
    local dy = tonumber(saved.dy)
    if not (dx and dy and dx == dx and dy == dy) then
        return false
    end
    local anchor = saved.anchor or ResolveMoveAnchor(win, opts)

    if anchor == "TOP" then
        if uw and ww and ww > 0 then
            local maxX = math.max(0, (uw - ww * scale) * 0.5)
            dx = math.max(-maxX, math.min(maxX, dx))
        end
        if uh and uh > 0 then
            dy = math.max(-uh + 40, math.min(0, dy))
        end
        win:ClearAllPoints()
        win:SetPoint("TOP", UIParent, "TOP", dx / scale, dy / scale)
        if opts and opts.anchor == "AUTO_VERTICAL" and not saved.autoVert then
            local resolved = ResolveMoveAnchor(win, opts)
            if resolved ~= anchor then
                SaveWindowCenterOffset(win, posKey, opts)
                return self:RestoreWindowPosition(win, posKey, combatLock, opts)
            end
            saved.autoVert = true
        end
        return true
    elseif anchor == "BOTTOM" then
        if uw and ww and ww > 0 then
            local maxX = math.max(0, (uw - ww * scale) * 0.5)
            dx = math.max(-maxX, math.min(maxX, dx))
        end
        if uh and uh > 0 then
            dy = math.max(0, math.min(uh - 40, dy))
        end
        win:ClearAllPoints()
        win:SetPoint("BOTTOM", UIParent, "BOTTOM", dx / scale, dy / scale)
        saved.autoVert = (opts and opts.anchor == "AUTO_VERTICAL") or saved.autoVert
        return true
    else
        if uw and uh and ww and wh and ww > 0 and wh > 0 then
            local maxX = math.max(0, (uw - ww * scale) * 0.5)
            local maxY = math.max(0, (uh - wh * scale) * 0.5)
            dx = math.max(-maxX, math.min(maxX, dx))
            dy = math.max(-maxY, math.min(maxY, dy))
        end
        win:ClearAllPoints()
        win:SetPoint("CENTER", UIParent, "CENTER", dx / scale, dy / scale)
        return true
    end
end

--- Return true when a movable window sits in / is anchored to the lower half of UIParent so it expands upwards.
function Theme:IsWindowBottomAnchored(win, posKey)
    if not (win and UIParent) then
        return false
    end
    local saved = posKey and self.GetSavedWindowPosition and self:GetSavedWindowPosition(posKey) or nil
    if type(saved) == "table" and (saved.anchor == "BOTTOM" or saved.anchor == "TOP") and saved.autoVert then
        return saved.anchor == "BOTTOM"
    end
    local top = win.GetTop and win:GetTop() or nil
    local bot = win.GetBottom and win:GetBottom() or nil
    local utop = UIParent.GetTop and UIParent:GetTop() or nil
    local ubot = (UIParent.GetBottom and UIParent:GetBottom()) or 0
    if top and bot and utop and top == top and bot == bot then
        local scale = GetRelativeScaleToUIParent(win)
        local topGap = utop - (top * scale)
        local botGap = (bot * scale) - ubot
        return botGap < topGap
    end
    if type(saved) == "table" then
        if saved.anchor == "BOTTOM" then
            return true
        elseif saved.anchor == "TOP" and utop and saved.dy ~= nil then
            return (utop + (tonumber(saved.dy) or 0) - 90) < (utop * 0.5)
        end
    end
    return false
end

--- Re-anchor a frame in place to its active TOP or BOTTOM growth edge before resizing dynamically.
function Theme:SyncVerticalAutoAnchor(win, posKey)
    if not (win and UIParent) or win._scDragging then
        return "TOP"
    end
    local anchor = self:IsWindowBottomAnchored(win, posKey) and "BOTTOM" or "TOP"
    local cx = win.GetCenter and win:GetCenter() or nil
    local top = win.GetTop and win:GetTop() or nil
    local bot = win.GetBottom and win:GetBottom() or nil
    local ux = UIParent.GetCenter and UIParent:GetCenter() or nil
    local utop = UIParent.GetTop and UIParent:GetTop() or nil
    local ubot = (UIParent.GetBottom and UIParent:GetBottom()) or 0
    if cx and top and bot and ux and utop and cx == cx and top == top and bot == bot and (not win.GetParent or win:GetParent() == UIParent) then
        local scale = GetRelativeScaleToUIParent(win)
        local offX = cx - (ux / scale)
        local offY = (anchor == "BOTTOM") and (bot - (ubot / scale)) or (top - (utop / scale))
        win:ClearAllPoints()
        win:SetPoint(anchor, UIParent, anchor, offX, offY)
    end
    return anchor
end

--- Keep any floating frame strictly inside visible UIParent bounds after dynamic resize or rotation.
function Theme:ClampFrameToScreen(win, margin)
    if not (win and UIParent) or win._scDragging then
        return
    end
    if win.GetParent and win:GetParent() ~= UIParent then
        return
    end
    local pad = tonumber(margin) or 6
    local uw, uh = UIParent:GetSize()
    local ww, wh = win:GetSize()
    local left = win.GetLeft and win:GetLeft() or nil
    local top = win.GetTop and win:GetTop() or nil
    local bot = win.GetBottom and win:GetBottom() or nil
    local right = win.GetRight and win:GetRight() or nil
    if not (uw and uh and ww and wh and left and top and bot and right and uw > 0 and uh > 0) then
        return
    end
    local scale = GetRelativeScaleToUIParent(win)
    local effW = ww * scale
    local effH = wh * scale
    local dxShift, dyShift = 0, 0
    if right * scale > (uw - pad) then
        dxShift = (uw - pad) - (right * scale)
    elseif left * scale < pad then
        dxShift = pad - (left * scale)
    end
    if top * scale > (uh - pad) then
        dyShift = (uh - pad) - (top * scale)
    elseif bot * scale < pad then
        dyShift = pad - (bot * scale)
    end
    if math.abs(dxShift) >= 1 or math.abs(dyShift) >= 1 then
        local cx = win:GetCenter()
        local ux = UIParent:GetCenter() or (uw * 0.5)
        if cx then
            local wantBot = self:IsWindowBottomAnchored(win)
            local anchor = wantBot and "BOTTOM" or "TOP"
            local uEdge = wantBot and ((UIParent.GetBottom and UIParent:GetBottom()) or 0) or (UIParent.GetTop and UIParent:GetTop() or uh)
            local fEdge = wantBot and bot or top
            local offX = ((cx * scale + dxShift) - ux) / scale
            local offY = ((fEdge * scale + dyShift) - uEdge) / scale
            win:ClearAllPoints()
            win:SetPoint(anchor, UIParent, anchor, offX, offY)
        end
    end
end

--- Choose ANCHOR_TOP / ANCHOR_BOTTOM / ANCHOR_LEFT / ANCHOR_RIGHT away from the nearest screen edge.
function Theme:GetResponsiveTooltipAnchor(owner, axis)
    if not (owner and owner.GetCenter and UIParent and UIParent.GetSize) then
        return (axis == "horizontal") and "ANCHOR_RIGHT" or "ANCHOR_TOP"
    end
    local cx, cy = owner:GetCenter()
    local uw, uh = UIParent:GetSize()
    if not (cx and cy and uw and uh and uw > 0 and uh > 0) then
        return (axis == "horizontal") and "ANCHOR_RIGHT" or "ANCHOR_TOP"
    end
    local scale = GetRelativeScaleToUIParent(owner)
    local scX, scY = cx * scale, cy * scale
    if axis == "horizontal" then
        return (scX >= (uw * 0.5)) and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
    end
    return (scY >= (uh * 0.5)) and "ANCHOR_BOTTOM" or "ANCHOR_TOP"
end

local function IsHandleAttachedToWindow(handle, win)
    if not (handle and win) then return false end
    if win.IsVisible and not win:IsVisible() then return false end
    if handle == win then return true end
    local parent = handle.GetParent and handle:GetParent() or nil
    if not parent or (UIParent and parent == UIParent) then
        return handle._scDragWin == win
    end
    local cur = parent
    for _ = 1, 12 do
        if cur == win then
            return true
        end
        if not cur or (UIParent and cur == UIParent) or (WorldFrame and cur == WorldFrame) then
            break
        end
        cur = cur.GetParent and cur:GetParent() or nil
    end
    return false
end

local function ShouldStartInstantDragOnMouseDown(obj)
    if not obj then return false end
    if obj._scHoveredHyperlink ~= nil then
        return false
    end
    if obj.GetObjectType and obj:GetObjectType() == "Button" and obj.GetScript and obj.GetScript(obj, "OnClick") then
        return false
    end
    return true
end

function Theme:AttachWheelForwarder(widget, scrollTarget)
    if not widget or not scrollTarget or not widget.EnableMouseWheel then
        return
    end
    local enableNow = (scrollTarget._mouseEnabled ~= false)
    if enableNow and scrollTarget.IsMouseWheelEnabled then
        local okW, wEn = pcall(scrollTarget.IsMouseWheelEnabled, scrollTarget)
        if okW and (wEn == false or wEn == 0) then
            enableNow = false
        end
    end
    pcall(widget.EnableMouseWheel, widget, enableNow)
    widget._scWheelEnabledState = enableNow
    if widget._scWheelFwdTarget == scrollTarget then
        return
    end
    widget._scWheelFwdTarget = scrollTarget
    local function ForwardWheel(_, delta)
        if scrollTarget._mouseEnabled == false then
            return
        end
        if scrollTarget.IsMouseWheelEnabled then
            local okW, wEn = pcall(scrollTarget.IsMouseWheelEnabled, scrollTarget)
            if okW and (wEn == false or wEn == 0) then
                return
            end
        end
        local fn = scrollTarget.GetScript and scrollTarget:GetScript("OnMouseWheel")
        if fn then
            fn(scrollTarget, delta)
        end
    end
    local existing = widget.GetScript and widget:GetScript("OnMouseWheel") or nil
    if existing and widget.HookScript then
        widget:HookScript("OnMouseWheel", ForwardWheel)
    elseif widget.SetScript then
        widget:SetScript("OnMouseWheel", ForwardWheel)
    elseif widget.HookScript then
        widget:HookScript("OnMouseWheel", ForwardWheel)
    end
end

function Theme:AttachDragHandle(handle, win)
    if not (handle and handle.EnableMouse and handle.RegisterForDrag and win and win._scBeginDrag and win._scEndDrag) then
        return
    end
    if handle == win and win._scMovableHooked then
        return
    end
    handle._scDragWin = win
    if not win._scLocked then
        handle:EnableMouse(true)
    end
    handle:RegisterForDrag("LeftButton")
    if handle.HookScript and not handle._scHandleHooked then
        handle._scHandleHooked = true
        handle:HookScript("OnMouseDown", function(selfHandle, btn)
            if btn == "LeftButton" and IsHandleAttachedToWindow(selfHandle, win) and ShouldStartInstantDragOnMouseDown(selfHandle) then
                if win._scPrepareDrag then
                    win._scPrepareDrag()
                end
            end
        end)
        handle:HookScript("OnMouseUp", function(_, btn)
            if btn == "LeftButton" then
                if win._scDragging then
                    win._scEndDrag()
                elseif win._scDisarmDragWatch then
                    win._scDisarmDragWatch()
                end
            end
        end)
        handle:HookScript("OnDragStart", function(selfHandle)
            if selfHandle._scHoveredHyperlink == nil and IsHandleAttachedToWindow(selfHandle, win) then
                win._scBeginDrag(true)
            end
        end)
        handle:HookScript("OnDragStop", function() win._scEndDrag() end)
        handle:HookScript("OnHide", function()
            if win._scDragging then
                win._scEndDrag()
            end
        end)
    end
end

--- Make any SocialCentral frame/modal smoothly draggable across the entire screen with LibWindow-style position saving.
function Theme:MakeMovable(win, opts)
    if not win then return win end
    opts = opts or {}

    win:SetMovable(true)
    win:SetClampedToScreen(true)
    if win.SetDontSavePosition then
        pcall(win.SetDontSavePosition, win, true)
    end
    if win.SetUserPlaced then
        pcall(win.SetUserPlaced, win, false)
    end

    local function EndDrag()
        if win._scDragWatch then
            win._scDragWatch:SetScript("OnUpdate", nil)
            win._scDragWatch:Hide()
        end
        win._scDragState = nil
        if not win._scDragging then
            if win._scSizing then
                win._scSizing = false
                pcall(win.StopMovingOrSizing, win)
            end
            return
        end
        win._scDragging = false
        win._scJustDraggedAt = (GetTime and GetTime()) or 0
        if win.StopMovingOrSizing then
            pcall(win.StopMovingOrSizing, win)
        end
        if win.SetUserPlaced then
            pcall(win.SetUserPlaced, win, false)
        end
        SaveWindowCenterOffset(win, opts.key, opts)
        if opts.key and UIParent and win.GetParent and win:GetParent() == UIParent then
            Theme:RestoreWindowPosition(win, opts.key, opts.combatLock, opts)
        end
        if type(opts.onStop) == "function" then
            pcall(opts.onStop, win)
        end
    end

    local function EnsureDragWatch()
        if not win._scDragWatch then
            -- Anchor a 1x1 watchdog directly to UIParent so win:ClearAllPoints() or 0x0 culling never stops OnUpdate in 16001.
            local dw = CreateFrame("Frame", nil, UIParent or win)
            dw:SetSize(1, 1)
            dw:SetPoint("TOPLEFT", UIParent or win, "TOPLEFT", 0, 0)
            if dw.SetFrameStrata then
                dw:SetFrameStrata("LOW")
            end
            dw:Hide()
            win._scDragWatch = dw
        end
        return win._scDragWatch
    end

    local function DisarmDragWatch()
        if not win._scDragging and win._scDragWatch then
            win._scDragWatch:SetScript("OnUpdate", nil)
            win._scDragWatch:Hide()
        end
    end

    local function PrepareDragOnMouseDown()
        if not CanDragWindow(win, opts) then
            return
        end
        win:SetMovable(true)
        win:SetClampedToScreen(true)
    end

    local function BeginDrag(fromDragStart)
        if fromDragStart == nil then
            fromDragStart = true
        end
        if win._scDragging then
            return
        end
        if not CanDragWindow(win, opts) then
            return
        end
        win:SetMovable(true)
        win:SetClampedToScreen(true)
        local nPts = (win.GetNumPoints and win:GetNumPoints()) or 0
        local winScale = (win.GetEffectiveScale and win:GetEffectiveScale()) or 1
        if not (winScale and winScale > 0) then
            winScale = 1
        end
        local uiScale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        if not (uiScale and uiScale > 0) then
            uiScale = 1
        end
        local relScale = winScale / uiScale
        local anchor = ResolveMoveAnchor(win, opts)
        local cx, cy = win:GetCenter()
        local ux, uy
        if UIParent then
            ux, uy = UIParent:GetCenter()
        end
        local startOffX, startOffY = 0, 0
        if anchor == "TOP" then
            local top = win:GetTop()
            local utop = UIParent and UIParent:GetTop()
            if cx and top and ux and utop and cx == cx and top == top then
                startOffX = cx - (ux / relScale)
                startOffY = top - (utop / relScale)
            end
        elseif anchor == "BOTTOM" then
            local bot = win:GetBottom()
            local ubot = (UIParent and UIParent:GetBottom()) or 0
            if cx and bot and ux and bot == bot then
                startOffX = cx - (ux / relScale)
                startOffY = bot - (ubot / relScale)
            end
        else
            if cx and cy and ux and uy and cx == cx and cy == cy then
                startOffX = cx - (ux / relScale)
                startOffY = cy - (uy / relScale)
            end
        end
        -- Only normalize multi-point/unanchored frames; leave single-anchor windows untouched for native StartMoving() (like chatButton).
        if (nPts == 0 or nPts > 1) and UIParent and win.GetParent and win:GetParent() == UIParent then
            win:ClearAllPoints()
            win:SetPoint(anchor, UIParent, anchor, startOffX, startOffY)
        end
        if not (opts.combatLock and InCombatLockdown and InCombatLockdown()) and win.Raise then
            pcall(win.Raise, win)
        end
        if type(opts.onStart) == "function" then
            pcall(opts.onStart, win)
        end
        -- Use WoW's native StartMoving() directly from OnDragStart (identical to SocialCentralChatShortcutButton),
        -- never interrupting it with StopMovingOrSizing() in OnUpdate while dragging.
        local usedNativeMove = false
        if win.StartMoving then
            usedNativeMove = (pcall(win.StartMoving, win) == true)
        end
        local rawX, rawY
        if GetCursorPosition then
            rawX, rawY = GetCursorPosition()
        end
        local uw, uh
        if UIParent then
            uw, uh = UIParent:GetSize()
        end
        local ww, wh = win:GetSize()
        local minOffX, maxOffX, minOffY, maxOffY
        if uw and ww and ww > 0 then
            local limX = math.max(0, (uw - ww * relScale) * 0.5 / relScale)
            minOffX, maxOffX = -limX, limX
        end
        if anchor == "TOP" then
            if uh and uh > 0 then
                minOffY = (-uh + 40) / relScale
                maxOffY = 0
            end
        elseif anchor == "BOTTOM" then
            if uh and uh > 0 then
                minOffY = 0
                maxOffY = (uh - 40) / relScale
            end
        elseif uh and wh and wh > 0 then
            local limY = math.max(0, (uh - wh * relScale) * 0.5 / relScale)
            minOffY, maxOffY = -limY, limY
        end
        win._scDragState = {
            anchor = anchor,
            startedAt = (GetTime and GetTime()) or 0,
            startRawX = rawX or 0,
            startRawY = rawY or 0,
            lastRawX = rawX or 0,
            lastRawY = rawY or 0,
            startOffX = startOffX,
            startOffY = startOffY,
            winScale = winScale,
            minOffX = minOffX,
            maxOffX = maxOffX,
            minOffY = minOffY,
            maxOffY = maxOffY,
            usedNativeMove = usedNativeMove,
        }
        win._scDragging = true
        local dw = EnsureDragWatch()
        if not dw._scDragOnUpdateFn then
            dw._scDragOnUpdateFn = function()
                if not win._scDragging or not win:IsVisible() then
                    EndDrag()
                    return
                end
                local ds = win._scDragState
                if not ds then
                    EndDrag()
                    return
                end
                if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") and ((GetTime and GetTime() or 0) - (ds.startedAt or 0)) > 0.08 then
                    EndDrag()
                    return
                end
                if ds.usedNativeMove then
                    return
                end
                local curX, curY
                if GetCursorPosition then
                    curX, curY = GetCursorPosition()
                end
                if not (curX and curY and curX == curX and curY == curY) then
                    return
                end
                if curX == ds.lastRawX and curY == ds.lastRawY then
                    return
                end
                ds.lastRawX = curX
                ds.lastRawY = curY
                local newX = ds.startOffX + ((curX - ds.startRawX) / ds.winScale)
                local newY = ds.startOffY + ((curY - ds.startRawY) / ds.winScale)
                if ds.minOffX and ds.maxOffX then
                    newX = math.max(ds.minOffX, math.min(ds.maxOffX, newX))
                end
                if ds.minOffY and ds.maxOffY then
                    newY = math.max(ds.minOffY, math.min(ds.maxOffY, newY))
                end
                if UIParent and win.GetParent and win:GetParent() == UIParent then
                    win:ClearAllPoints()
                    win:SetPoint(ds.anchor, UIParent, ds.anchor, newX, newY)
                end
            end
        end
        dw:Show()
        dw:SetScript("OnUpdate", dw._scDragOnUpdateFn)
    end

    win._scCombatLock = opts.combatLock and true or false
    win._scBeginDrag = BeginDrag
    win._scEndDrag = EndDrag
    win._scPrepareDrag = PrepareDragOnMouseDown
    win._scDisarmDragWatch = DisarmDragWatch
    win._scSavePosition = function()
        SaveWindowCenterOffset(win, opts.key, opts)
    end

    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    if not win._scMovableHooked then
        win._scMovableHooked = true
        win:HookScript("OnMouseDown", function(f, btn)
            if btn ~= "LeftButton" then return end
            if ShouldStartInstantDragOnMouseDown(f) then
                PrepareDragOnMouseDown()
            end
        end)
        win:HookScript("OnMouseUp", function(_, btn)
            if btn == "LeftButton" then
                if win._scDragging then
                    EndDrag()
                else
                    DisarmDragWatch()
                end
            end
        end)
        win:HookScript("OnDragStart", function()
            BeginDrag(true)
        end)
        win:HookScript("OnDragStop", EndDrag)
        win:HookScript("OnHide", EndDrag)
        win:HookScript("OnShow", function(f)
            if opts.key and not opts.skipAutoRestore then
                Theme:RestoreWindowPosition(f, opts.key, opts.combatLock, opts)
            end
        end)
    end

    if type(opts.handles) == "table" then
        for _, h in ipairs(opts.handles) do
            self:AttachDragHandle(h, win)
        end
    end

    if opts.key then
        self:RestoreWindowPosition(win, opts.key, opts.combatLock, opts)
        movableRegistry[opts.key] = {
            win = win,
            combatLock = opts.combatLock,
            onReset = opts.onReset,
            opts = opts,
            skipAutoRestore = opts.skipAutoRestore == true,
        }
    end
    return win
end

function Theme:ResetWindowPosition(key, silent)
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L["In Combat"])
        return false
    end
    if not key or key == "" then return false end
    if ns.db then
        self:ClearSavedWindowPosition(key, true)
        if key == "main" and type(ns.db.window) == "table" then
            ns.db.window.point = nil
            ns.db.window.relativePoint = nil
            ns.db.window.x = nil
            ns.db.window.y = nil
            ns.db.window.width = nil
            ns.db.window.height = nil
        end
    end
    local entry = movableRegistry[key]
    if entry and entry.win then
        local w = entry.win
        w:ClearAllPoints()
        w:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        if type(entry.onReset) == "function" then
            pcall(entry.onReset, w)
        end
    end
    if not silent then
        ns:Print(L["Position reset to default."])
    end
    return true
end

function Theme:ResetAllWindowPositions()
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L["In Combat"])
        return false
    end
    if ns.db then
        self:EnsureResolutionPositionsMigrated()
        local curKey = self:GetScreenProfileKey()
        if type(ns.db.windowPositionsByRes) == "table" then
            ns.db.windowPositionsByRes[curKey] = {}
        end
        ns.db.windowPositions = {}
        if type(ns.db.settings) == "table" then
            ns.db.settings.chatButtonCustomPos = nil
            if type(ns.db.settings.chatButtonPositionsByRes) == "table" then
                ns.db.settings.chatButtonPositionsByRes[curKey] = nil
            end
        end
        if type(ns.db.window) == "table" then
            ns.db.window.point = nil
            ns.db.window.relativePoint = nil
            ns.db.window.x = nil
            ns.db.window.y = nil
            ns.db.window.width = nil
            ns.db.window.height = nil
        end
        if ns.db.settings and type(ns.db.settings.minimap) == "table" then
            if type(ns.db.settings.minimap.anglesByRes) == "table" then
                ns.db.settings.minimap.anglesByRes[curKey] = nil
            end
            if type(ns.db.settings.minimap.anglesByRes) ~= "table" or next(ns.db.settings.minimap.anglesByRes) == nil then
                ns.db.settings.minimap.angle = 215
            end
        end
    end
    for key in pairs(movableRegistry) do
        self:ResetWindowPosition(key, true)
    end
    if ns.db and type(ns.db.settings) == "table" then
        ns.db.settings.quickReplyPreSnapLayout = nil
    end
    if ns.MinimapPreview and ns.MinimapPreview.ResetPosition then
        local okMp, errMp = pcall(ns.MinimapPreview.ResetPosition, ns.MinimapPreview, true)
        if not okMp and geterrorhandler then geterrorhandler()(errMp) end
    end
    if ns.Minimap and ns.Minimap.Update then
        local okMm, errMm = pcall(ns.Minimap.Update, ns.Minimap)
        if not okMm and geterrorhandler then geterrorhandler()(errMm) end
    end
    ns:Print(L["All window positions reset to center."])
    return true
end

function Theme:HandleViewportChanged()
    local curKey = self:GetScreenProfileKey()
    for key, entry in pairs(movableRegistry) do
        if type(entry) == "table" and entry.win and not entry.skipAutoRestore then
            local win = entry.win
            if not (win.GetParent and UIParent and win:GetParent() ~= UIParent) then
                local ok = self:RestoreWindowPosition(win, key, entry.combatLock, entry.opts)
                if not ok then
                    if not (entry.combatLock and InCombatLockdown and InCombatLockdown()) then
                        if type(entry.onReset) == "function" then
                            pcall(entry.onReset, win)
                        else
                            win:ClearAllPoints()
                            win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
                        end
                    end
                end
            end
        end
    end
    if type(self._viewportListeners) == "table" then
        for _, fn in pairs(self._viewportListeners) do
            pcall(fn, curKey)
        end
    end
end

function Theme:QueueViewportChanged()
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return
    end
    if self._viewportTimerPending then return end
    self._viewportTimerPending = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.08, function()
            Theme._viewportTimerPending = false
            Theme:HandleViewportChanged()
        end)
    else
        self._viewportTimerPending = false
        self:HandleViewportChanged()
    end
end

--- Configure any shared modal/popup to sit above all native & World Map hosts with a 100% opaque backing.
function Theme:PrepareTopOverlayModal(m, minLevel, opts)
    if not m then return end
    if not self._overlayModals then
        self._overlayModals = setmetatable({}, { __mode = "k" })
    end
    self._overlayModals[m] = true
    if m.GetParent and m:GetParent() ~= UIParent then
        m:SetParent(UIParent)
    end
    local mapShown = _G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown()
    local targetLevel = mapShown and math.max(minLevel or 850, 2750) or math.max(minLevel or 850, 840)
    local stackAbove = (type(opts) == "table" and opts.aboveShownModals == true) or (helpPopup ~= nil and m == helpPopup)
    if stackAbove then
        local maxOther = 0
        for otherM in pairs(self._overlayModals) do
            if otherM and otherM ~= m and otherM.IsShown and otherM:IsShown()
                and otherM.GetFrameStrata and otherM:GetFrameStrata() == "FULLSCREEN_DIALOG"
                and otherM.GetFrameLevel
            then
                local okLvl, oLvl = pcall(otherM.GetFrameLevel, otherM)
                if okLvl and type(oLvl) == "number" and oLvl > maxOther then
                    maxOther = oLvl
                end
            end
        end
        if maxOther > 0 then
            targetLevel = math.max(targetLevel, maxOther + 35)
        end
        targetLevel = math.min(9350, targetLevel)
    else
        targetLevel = math.min(9200, targetLevel)
    end
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(targetLevel)
    if m.SetToplevel then m:SetToplevel(true) end
    if m.SetClampedToScreen then m:SetClampedToScreen(true) end
    m:EnableMouse(true)
    if not m._solidOpaqueBg and m.CreateTexture then
        local bg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints(m)
        bg:SetTexture(WHITE8X8)
        m._solidOpaqueBg = bg
    end
    local pal = self:GetPalette()
    if m._solidOpaqueBg then
        local wBg = (pal and pal.windowBg) or { 0.08, 0.075, 0.07, 1.0 }
        m._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        m._solidOpaqueBg:Show()
    end
    if not m._scModalTopRim and m.CreateTexture then
        local rim = m:CreateTexture(nil, "BORDER", nil, 2)
        rim:SetHeight(1)
        rim:SetPoint("TOPLEFT", m, "TOPLEFT", 2, -2)
        rim:SetPoint("TOPRIGHT", m, "TOPRIGHT", -2, -2)
        m._scModalTopRim = rim
    end
    if m._scModalTopRim then
        local hasHeaderBand = (pal and self:IsBlizzard(pal)) and (m._scBlizzWinKit and m._scBlizzWinKit.headerBand and m._scBlizzWinKit.headerBand:IsShown())
        if hasHeaderBand then
            m._scModalTopRim:Hide()
        else
            local isWarm = pal and (pal.key == "blizzard" or pal.key == "native")
            local rc = (isWarm and { 0.96, 0.80, 0.34 }) or (pal and pal.accentBorder) or { 0.35, 0.78, 1.0 }
            m._scModalTopRim:SetColorTexture(rc[1], rc[2], rc[3], isWarm and 0.42 or 0.32)
            m._scModalTopRim:Show()
        end
    end
    local closeKeys = self._CLOSE_BTN_KEYS
    if not closeKeys then
        closeKeys = { "topCloseBtn", "closeBtn", "topClose" }
        self._CLOSE_BTN_KEYS = closeKeys
    end
    for _, closeKey in ipairs(closeKeys) do
        local cb = m[closeKey]
        if cb and cb.SetFrameLevel then
            cb._scLevelOffset = 12
            cb:SetFrameLevel(targetLevel + 12)
        end
    end
    self:SyncSubtreeLayers(m, 8)
    if m.Raise then m:Raise() end
end

local CHROMIE_NPC_ID = 10667
local CHROMIE_DISPLAY_ID = 10008
local CHROMIE_FALLBACK_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_02"
local CHROMIE_RESUME_KEYS = {
    "ChromieResume1", "ChromieResume2", "ChromieResume3", "ChromieResume4",
    "ChromieResume5", "ChromieResume6", "ChromieResume7", "ChromieResume8",
}
local CHROMIE_FLAVOR_KEYS = {
    "ChromieFlavor1", "ChromieFlavor2", "ChromieFlavor3",
    "ChromieFlavor4", "ChromieFlavor5", "ChromieFlavor6",
}
local CHROMIE_TOUR_ASK_KEYS = {
    "ChromieTourAsk1", "ChromieTourAsk2", "ChromieTourAsk3",
}
local CHROMIE_PORTRAIT_ANIMS = { 67, 60, 68, 66 }
local ADAPTED_HEX_CACHE = {}
local ADAPTED_HEX_COUNT = 0

local function AdaptHexColor(hex)
    local cached = ADAPTED_HEX_CACHE[hex]
    if cached then
        return cached
    end
    local r = tonumber(hex:sub(1, 2), 16) or 0
    local g = tonumber(hex:sub(3, 4), 16) or 0
    local b = tonumber(hex:sub(5, 6), 16) or 0
    local lum = (0.299 * r) + (0.587 * g) + (0.114 * b)
    local out
    if lum > 125 then
        out = string.format("|cff%02x%02x%02x", math.floor(r * 0.42), math.floor(g * 0.42), math.floor(b * 0.42))
    else
        out = "|cff" .. hex
    end
    if ADAPTED_HEX_COUNT >= 64 then
        ADAPTED_HEX_CACHE = {}
        ADAPTED_HEX_COUNT = 0
    end
    ADAPTED_HEX_CACHE[hex] = out
    ADAPTED_HEX_COUNT = ADAPTED_HEX_COUNT + 1
    return out
end

local function IsGuideTargetForbidden(obj)
    if obj and obj.IsForbidden then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if not okF or forb then
            return true
        end
    end
    return false
end

local function CollectGuideTargetObjs(rawTarget, outList, seen)
    if not rawTarget then return end
    local rType = type(rawTarget)
    if rType == "function" then
        local ok, res = pcall(rawTarget)
        if ok and res then
            CollectGuideTargetObjs(res, outList, seen)
        end
        return
    end
    if rType ~= "table" or IsGuideTargetForbidden(rawTarget) then return end
    if rawTarget.GetLeft then
        if not seen[rawTarget] then
            seen[rawTarget] = true
            outList[#outList + 1] = rawTarget
        end
        return
    end
    for _, sub in ipairs(rawTarget) do
        CollectGuideTargetObjs(sub, outList, seen)
    end
end

local guideObjsScratch = {}
local guideSeenScratch = {}

local function ComputeGuideTargetsRect(rawTarget)
    wipe(guideObjsScratch)
    wipe(guideSeenScratch)
    CollectGuideTargetObjs(rawTarget, guideObjsScratch, guideSeenScratch)
    if #guideObjsScratch == 0 then return nil end

    local uiScale = (_G.UIParent and _G.UIParent.GetEffectiveScale and _G.UIParent:GetEffectiveScale()) or 1
    if not uiScale or uiScale <= 0 then uiScale = 1 end

    local minL, minB, maxR, maxT = nil, nil, nil, nil
    for i = 1, #guideObjsScratch do
        local obj = guideObjsScratch[i]
        local vis = (not obj.IsVisible) or obj:IsVisible()
        local effA = (not obj.GetEffectiveAlpha) and 1 or (obj:GetEffectiveAlpha() or 1)
        if vis and effA > 0.05 and obj.GetLeft and obj.GetRight and obj.GetBottom and obj.GetTop then
            local l = obj:GetLeft()
            local r = obj:GetRight()
            local b = obj:GetBottom()
            local t = obj:GetTop()
            if l and r and b and t and r > l and t > b then
                local oScale = (obj.GetEffectiveScale and obj:GetEffectiveScale()) or uiScale
                local ratio = oScale / uiScale
                l, r, b, t = l * ratio, r * ratio, b * ratio, t * ratio
                if not minL or l < minL then minL = l end
                if not minB or b < minB then minB = b end
                if not maxR or r > maxR then maxR = r end
                if not maxT or t > maxT then maxT = t end
            end
        end
    end
    if not minL then return nil end
    return minL, minB, maxR, maxT
end

local function CreateGuideAlphaPulseAg(targetFrame, fromAlpha, toAlpha, duration, looping)
    if not (targetFrame and targetFrame.CreateAnimationGroup) then return nil, nil end
    local okAg, ag = pcall(targetFrame.CreateAnimationGroup, targetFrame)
    if not okAg or not ag then return nil, nil end
    if looping then
        pcall(ag.SetLooping, ag, looping)
    end
    local okA, anim = pcall(ag.CreateAnimation, ag, "Alpha")
    if okA and anim then
        if anim.SetFromAlpha then anim:SetFromAlpha(fromAlpha) end
        if anim.SetToAlpha then anim:SetToAlpha(toAlpha) end
        if anim.SetDuration then anim:SetDuration(duration) end
        if anim.SetSmoothing then anim:SetSmoothing(looping and "IN_OUT" or "OUT") end
        return ag, anim
    end
    return ag, nil
end

local function EnsureGuideSpotlight()
    if guideSpotlight then
        return guideSpotlight
    end
    local spot = CreateFrame("Frame", "SocialCentralNpcGuideSpotlight", UIParent)
    spot:Hide()
    spot:SetFrameStrata("FULLSCREEN_DIALOG")
    spot:SetFrameLevel(862)
    spot:EnableMouse(false)

    local pulseLayer = CreateFrame("Frame", nil, spot)
    pulseLayer:SetAllPoints(spot)
    pulseLayer:EnableMouse(false)
    spot.pulseLayer = pulseLayer

    local fill = pulseLayer:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetTexture(WHITE8X8)
    fill:SetVertexColor(1.0, 0.84, 0.26, 0.14)
    spot.fill = fill

    local eTop = pulseLayer:CreateTexture(nil, "OVERLAY", nil, 6)
    eTop:SetPoint("TOPLEFT", 0, 0)
    eTop:SetPoint("TOPRIGHT", 0, 0)
    eTop:SetHeight(2)
    eTop:SetColorTexture(1.0, 0.84, 0.26, 0.98)
    local eBot = pulseLayer:CreateTexture(nil, "OVERLAY", nil, 6)
    eBot:SetPoint("BOTTOMLEFT", 0, 0)
    eBot:SetPoint("BOTTOMRIGHT", 0, 0)
    eBot:SetHeight(2)
    eBot:SetColorTexture(1.0, 0.84, 0.26, 0.98)
    local eLeft = pulseLayer:CreateTexture(nil, "OVERLAY", nil, 6)
    eLeft:SetPoint("TOPLEFT", 0, 0)
    eLeft:SetPoint("BOTTOMLEFT", 0, 0)
    eLeft:SetWidth(2)
    eLeft:SetColorTexture(1.0, 0.84, 0.26, 0.98)
    local eRight = pulseLayer:CreateTexture(nil, "OVERLAY", nil, 6)
    eRight:SetPoint("TOPRIGHT", 0, 0)
    eRight:SetPoint("BOTTOMRIGHT", 0, 0)
    eRight:SetWidth(2)
    eRight:SetColorTexture(1.0, 0.84, 0.26, 0.98)
    spot.edges = { eTop, eBot, eLeft, eRight }
    spot.pulseAg = CreateGuideAlphaPulseAg(pulseLayer, 0.58, 1.0, 0.55, "BOUNCE")

    local arrow = CreateFrame("Frame", nil, spot)
    arrow:SetSize(36, 36)
    arrow:EnableMouse(false)

    local arrowBody = CreateFrame("Frame", nil, arrow)
    arrowBody:SetAllPoints(arrow)
    arrowBody:EnableMouse(false)
    arrow.body = arrowBody

    local bobAg, bobAnim
    if arrowBody.CreateAnimationGroup then
        local okAg, ag = pcall(arrowBody.CreateAnimationGroup, arrowBody)
        if okAg and ag then
            pcall(ag.SetLooping, ag, "BOUNCE")
            local okT, tr = pcall(ag.CreateAnimation, ag, "Translation")
            if okT and tr then
                if tr.SetDuration then tr:SetDuration(0.48) end
                if tr.SetSmoothing then tr:SetSmoothing("IN_OUT") end
                if tr.SetOffset then tr:SetOffset(0, -5) end
                bobAnim = tr
            end
            bobAg = ag
        end
    end
    arrow.bobAg = bobAg
    arrow.bobAnim = bobAnim

    local clipBox = CreateFrame("Frame", nil, arrowBody)
    clipBox:SetSize(34, 18)
    if clipBox.SetClipsChildren then
        clipBox:SetClipsChildren(true)
    end
    clipBox:EnableMouse(false)

    local headBorder = clipBox:CreateTexture(nil, "ARTWORK", nil, 1)
    headBorder:SetSize(22, 22)
    headBorder:SetTexture(WHITE8X8)
    headBorder:SetRotation(math.pi * 0.25)
    headBorder:SetVertexColor(0.14, 0.12, 0.10, 1.0)

    local headShoulder = clipBox:CreateTexture(nil, "ARTWORK", nil, 2)
    headShoulder:SetTexture(WHITE8X8)
    headShoulder:SetVertexColor(0.14, 0.12, 0.10, 1.0)

    local headFill = clipBox:CreateTexture(nil, "ARTWORK", nil, 3)
    headFill:SetSize(18, 18)
    headFill:SetTexture(WHITE8X8)
    headFill:SetRotation(math.pi * 0.25)
    headFill:SetVertexColor(0.995, 0.99, 0.975, 1.0)

    local shaftBorder = arrowBody:CreateTexture(nil, "ARTWORK", nil, 1)
    shaftBorder:SetTexture(WHITE8X8)
    shaftBorder:SetVertexColor(0.14, 0.12, 0.10, 1.0)

    local shaftFrame = CreateFrame("Frame", nil, arrowBody)
    shaftFrame:SetAllPoints(arrowBody)
    shaftFrame:SetFrameLevel((clipBox:GetFrameLevel() or 864) + 1)
    shaftFrame:EnableMouse(false)

    local shaftFill = shaftFrame:CreateTexture(nil, "ARTWORK", nil, 4)
    shaftFill:SetTexture(WHITE8X8)
    shaftFill:SetVertexColor(0.995, 0.99, 0.975, 1.0)

    function arrow:SetDirection(dir)
        if self._dir == dir then return end
        self._dir = dir
        clipBox:ClearAllPoints()
        headBorder:ClearAllPoints()
        headShoulder:ClearAllPoints()
        headFill:ClearAllPoints()
        shaftBorder:ClearAllPoints()
        shaftFill:ClearAllPoints()

        if dir == "DOWN" then
            clipBox:SetSize(34, 18)
            clipBox:SetPoint("BOTTOM", arrowBody, "BOTTOM", 0, 1)
            headBorder:SetPoint("CENTER", clipBox, "TOP", 0, 0)
            headShoulder:SetSize(31, 2.5)
            headShoulder:SetPoint("TOP", clipBox, "TOP", 0, 0)
            headFill:SetPoint("CENTER", clipBox, "TOP", 0, 1)
            shaftBorder:SetSize(12, 14)
            shaftBorder:SetPoint("BOTTOM", clipBox, "TOP", 0, -2)
            shaftFill:SetSize(7, 13)
            shaftFill:SetPoint("BOTTOM", clipBox, "TOP", 0, -3.5)
            if bobAnim and bobAnim.SetOffset then bobAnim:SetOffset(0, -5) end
        elseif dir == "UP" then
            clipBox:SetSize(34, 18)
            clipBox:SetPoint("TOP", arrowBody, "TOP", 0, -1)
            headBorder:SetPoint("CENTER", clipBox, "BOTTOM", 0, 0)
            headShoulder:SetSize(31, 2.5)
            headShoulder:SetPoint("BOTTOM", clipBox, "BOTTOM", 0, 0)
            headFill:SetPoint("CENTER", clipBox, "BOTTOM", 0, -1)
            shaftBorder:SetSize(12, 14)
            shaftBorder:SetPoint("TOP", clipBox, "BOTTOM", 0, 2)
            shaftFill:SetSize(7, 13)
            shaftFill:SetPoint("TOP", clipBox, "BOTTOM", 0, 3.5)
            if bobAnim and bobAnim.SetOffset then bobAnim:SetOffset(0, 5) end
        elseif dir == "LEFT" then
            clipBox:SetSize(18, 34)
            clipBox:SetPoint("LEFT", arrowBody, "LEFT", 1, 0)
            headBorder:SetPoint("CENTER", clipBox, "RIGHT", 0, 0)
            headShoulder:SetSize(2.5, 31)
            headShoulder:SetPoint("RIGHT", clipBox, "RIGHT", 0, 0)
            headFill:SetPoint("CENTER", clipBox, "RIGHT", -1, 0)
            shaftBorder:SetSize(14, 12)
            shaftBorder:SetPoint("LEFT", clipBox, "RIGHT", -2, 0)
            shaftFill:SetSize(13, 7)
            shaftFill:SetPoint("LEFT", clipBox, "RIGHT", -3.5, 0)
            if bobAnim and bobAnim.SetOffset then bobAnim:SetOffset(-5, 0) end
        else -- RIGHT
            clipBox:SetSize(18, 34)
            clipBox:SetPoint("RIGHT", arrowBody, "RIGHT", -1, 0)
            headBorder:SetPoint("CENTER", clipBox, "LEFT", 0, 0)
            headShoulder:SetSize(2.5, 31)
            headShoulder:SetPoint("LEFT", clipBox, "LEFT", 0, 0)
            headFill:SetPoint("CENTER", clipBox, "LEFT", 1, 0)
            shaftBorder:SetSize(14, 12)
            shaftBorder:SetPoint("RIGHT", clipBox, "LEFT", 2, 0)
            shaftFill:SetSize(13, 7)
            shaftFill:SetPoint("RIGHT", clipBox, "LEFT", 3.5, 0)
            if bobAnim and bobAnim.SetOffset then bobAnim:SetOffset(5, 0) end
        end
        if bobAg and spot:IsShown() then
            if bobAg.Stop then pcall(bobAg.Stop, bobAg) end
            if bobAg.Play then pcall(bobAg.Play, bobAg) end
        end
    end
    arrow:SetDirection("DOWN")
    spot.arrow = arrow

    spot:HookScript("OnShow", function()
        if spot.pulseAg and spot.pulseAg.Play then pcall(spot.pulseAg.Play, spot.pulseAg) end
        if arrow.bobAg and arrow.bobAg.Play then pcall(arrow.bobAg.Play, arrow.bobAg) end
    end)
    spot:HookScript("OnHide", function()
        if spot.pulseAg and spot.pulseAg.Stop then pcall(spot.pulseAg.Stop, spot.pulseAg) end
        if arrow.bobAg and arrow.bobAg.Stop then pcall(arrow.bobAg.Stop, arrow.bobAg) end
    end)

    guideSpotlight = spot
    return spot
end

local function SyncNpcGuideSpotlightAndDock(m, spec, stepSpec)
    local spot = EnsureGuideSpotlight()
    if not (m and m:IsShown() and stepSpec) then
        spot:Hide()
        return
    end
    local rawTarget = (stepSpec.target ~= nil) and stepSpec.target or (spec and spec.defaultTarget)
    local tl, tb, tr, tt = ComputeGuideTargetsRect(rawTarget)
    local uiW = (_G.UIParent and _G.UIParent.GetWidth and _G.UIParent:GetWidth()) or 1280
    local uiH = (_G.UIParent and _G.UIParent.GetHeight and _G.UIParent:GetHeight()) or 720
    local mw = m:GetWidth() or 520
    local mh = m:GetHeight() or 190

    if tl then
        tl = math.max(4, tl)
        tb = math.max(4, tb)
        tr = math.min(uiW - 4, tr)
        tt = math.min(uiH - 4, tt)
        if tr <= tl or tt <= tb then
            tl = nil
        end
    end

    if not tl then
        spot:Hide()
        spot._lastTl = nil
        local wantDock = (stepSpec and stepSpec.dockPosition) or (spec and spec.dockPosition) or "center"
        if not m._userDragged and m._lastDockMode ~= wantDock then
            m._lastDockMode = wantDock
            m._lastDockDx = nil
            m._lastDockDy = nil
            m._lastDockMw = nil
            m._lastDockMh = nil
            m:ClearAllPoints()
            if wantDock == "top" then
                m:SetPoint("TOP", _G.UIParent, "TOP", 0, -18)
            else
                m:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 60)
            end
        end
        return
    end

    local spotLvl = math.max(862, (m.GetFrameLevel and m:GetFrameLevel() or 865) - 3)
    local qtl = math.floor(tl * 10 + 0.5)
    local qtb = math.floor(tb * 10 + 0.5)
    local qtr = math.floor(tr * 10 + 0.5)
    local qtt = math.floor(tt * 10 + 0.5)
    local qmw = math.floor(mw * 10 + 0.5)
    local qmh = math.floor(mh * 10 + 0.5)
    local rectChanged = spot._lastTl ~= qtl or spot._lastTb ~= qtb or spot._lastTr ~= qtr or spot._lastTt ~= qtt or spot._lastLvl ~= spotLvl
    local sizeChanged = m._lastDockMw ~= qmw or m._lastDockMh ~= qmh
    if rectChanged or not spot:IsShown() then
        spot._lastTl, spot._lastTb, spot._lastTr, spot._lastTt, spot._lastLvl = qtl, qtb, qtr, qtt, spotLvl
        spot:ClearAllPoints()
        spot:SetFrameLevel(spotLvl)
        spot:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", tl - 4, tb - 4)
        spot:SetPoint("TOPRIGHT", _G.UIParent, "BOTTOMLEFT", tr + 4, tt + 4)
        if not spot:IsShown() then
            spot:Show()
        end
    elseif not rectChanged and not sizeChanged and not m._userDragged and m._lastDockMode == "spot" then
        return
    end

    local canAbove = (tt + 42 + mh) <= (uiH - 12)
    local canBelow = (tb - 42 - mh) >= 12
    local canRight = (tr + 42 + mw) <= (uiW - 12)
    local canLeft = (tl - 42 - mw) >= 12

    local arrow = spot.arrow
    local dx, dy = nil, nil
    local cx = (tl + tr) * 0.5
    local cy = (tb + tt) * 0.5
    local wantDir
    local preferBelow = ((stepSpec and stepSpec.preferredSide) or (spec and spec.preferredSide)) == "below"

    if preferBelow and canBelow then
        wantDir = "UP_BELOW"
        if arrow._lastArrowPtDir ~= wantDir then
            arrow._lastArrowPtDir = wantDir
            arrow:SetDirection("UP")
            arrow:ClearAllPoints()
            arrow:SetPoint("TOP", spot, "BOTTOM", 0, -17)
        end
        dx = math.max(12, math.min(uiW - mw - 12, cx - mw * 0.5))
        dy = math.max(12, math.min(uiH - mh - 12, tb - mh - 52))
    elseif canAbove then
        wantDir = "DOWN"
        if arrow._lastArrowPtDir ~= wantDir then
            arrow._lastArrowPtDir = wantDir
            arrow:SetDirection("DOWN")
            arrow:ClearAllPoints()
            arrow:SetPoint("BOTTOM", spot, "TOP", 0, 7)
        end
        dx = math.max(12, math.min(uiW - mw - 12, cx - mw * 0.5))
        dy = math.max(12, math.min(uiH - mh - 12, tt + 42))
    elseif canRight then
        wantDir = "LEFT"
        if arrow._lastArrowPtDir ~= wantDir then
            arrow._lastArrowPtDir = wantDir
            arrow:SetDirection("LEFT")
            arrow:ClearAllPoints()
            arrow:SetPoint("LEFT", spot, "RIGHT", 7, 0)
        end
        dx = math.max(12, math.min(uiW - mw - 12, tr + 42))
        dy = math.max(12, math.min(uiH - mh - 12, cy - mh * 0.5))
    elseif canLeft then
        wantDir = "RIGHT"
        if arrow._lastArrowPtDir ~= wantDir then
            arrow._lastArrowPtDir = wantDir
            arrow:SetDirection("RIGHT")
            arrow:ClearAllPoints()
            arrow:SetPoint("RIGHT", spot, "LEFT", -7, 0)
        end
        dx = math.max(12, math.min(uiW - mw - 12, tl - mw - 42))
        dy = math.max(12, math.min(uiH - mh - 12, cy - mh * 0.5))
    elseif canBelow then
        wantDir = "UP"
        if arrow._lastArrowPtDir ~= wantDir then
            arrow._lastArrowPtDir = wantDir
            arrow:SetDirection("UP")
            arrow:ClearAllPoints()
            arrow:SetPoint("TOP", spot, "BOTTOM", 0, -7)
        end
        dx = math.max(12, math.min(uiW - mw - 12, cx - mw * 0.5))
        dy = math.max(12, math.min(uiH - mh - 12, tb - mh - 42))
    else
        wantDir = "DOWN_CLAMP"
        if arrow._lastArrowPtDir ~= wantDir then
            arrow._lastArrowPtDir = wantDir
            arrow:SetDirection("DOWN")
            arrow:ClearAllPoints()
            arrow:SetPoint("BOTTOM", spot, "TOP", 0, 7)
        end
        dx = math.max(12, math.min(uiW - mw - 12, cx - mw * 0.5))
        dy = math.max(12, math.min(uiH - mh - 12, uiH - mh - 16))
    end
    if not arrow:IsShown() then
        arrow:Show()
    end

    if not m._userDragged and dx and dy then
        local qdx = math.floor(dx * 10 + 0.5)
        local qdy = math.floor(dy * 10 + 0.5)
        if m._lastDockMode ~= "spot" or m._lastDockDx ~= qdx or m._lastDockDy ~= qdy or sizeChanged then
            m._lastDockMode = "spot"
            m._lastDockDx = qdx
            m._lastDockDy = qdy
            m._lastDockMw = qmw
            m._lastDockMh = qmh
            m:ClearAllPoints()
            m:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", dx, dy)
        end
    end
end

local function StopNpcPortraitSpeech(m)
    if not m then return end
    m._talkPulseAt = nil
    m._talkEndAt = nil
    if m.portTalkAg and m.portTalkAg.Stop then
        pcall(m.portTalkAg.Stop, m.portTalkAg)
    end
    if m.portTalkGlow then
        m.portTalkGlow:Hide()
    end
    if m.model and m.model.SetAnimation then
        pcall(m.model.SetAnimation, m.model, 0)
    end
end

local function TriggerNpcPortraitSpeech(m, animId)
    if not m then return end
    local now = (GetTime and GetTime()) or 0
    m._talkPulseAt = now + 1.80
    m._talkEndAt = now + 3.85
    local mod = m.model
    if mod then
        if not mod._loadedOk and mod.SetDisplayInfo then
            pcall(mod.SetDisplayInfo, mod, CHROMIE_DISPLAY_ID)
        end
        if mod.SetAnimation then
            pcall(mod.SetAnimation, mod, animId or 60)
        end
    end
    if m.portTalkGlow then
        m.portTalkGlow:Show()
        if m.portTalkAg and m.portTalkAg.Play then
            pcall(m.portTalkAg.Play, m.portTalkAg)
        end
    end
    if C_Timer and C_Timer.After then
        if not m._talkPulseFn then
            m._talkPulseFn = function()
                if not m:IsShown() or not m._talkPulseAt or not m._talkEndAt then return end
                local cur = (GetTime and GetTime()) or 0
                if cur >= (m._talkPulseAt - 0.05) and cur < (m._talkEndAt - 0.1) then
                    m._talkPulseAt = nil
                    if m.model and m.model.SetAnimation then
                        pcall(m.model.SetAnimation, m.model, 60)
                    end
                end
            end
        end
        if not m._talkEndFn then
            m._talkEndFn = function()
                if not m._talkEndAt then return end
                local cur = (GetTime and GetTime()) or 0
                if cur >= (m._talkEndAt - 0.05) then
                    StopNpcPortraitSpeech(m)
                end
            end
        end
        C_Timer.After(1.85, m._talkPulseFn)
        C_Timer.After(3.9, m._talkEndFn)
    end
end

local function ResolveHelpTargetFrame(helpBtn, opts)
    if opts and opts.target ~= nil then
        return opts.target
    end
    if helpBtn then
        if helpBtn._scGuideTarget ~= nil then
            return helpBtn._scGuideTarget
        end
        if helpBtn.GetPoint then
            local _, relTo = helpBtn:GetPoint(1)
            local parent = helpBtn:GetParent()
            if relTo and relTo ~= UIParent and relTo ~= parent then
                if relTo._scGuideGroup then
                    return relTo._scGuideGroup
                end
                return relTo
            end
        end
    end
    return nil
end

local function IsNpcGuideInCombat()
    return (InCombatLockdown and InCombatLockdown() == true)
        or (UnitAffectingCombat and UnitAffectingCombat("player") == true)
        or false
end

local function AdaptBubbleTextForWhiteBg(text)
    if type(text) ~= "string" or text == "" then
        return text
    end
    if not text:find("|cff", 1, true) then
        return text
    end
    return (text:gsub("|cff(%x%x%x%x%x%x)", AdaptHexColor))
end

--- Convert bright dark-theme hex color tags into high-contrast sepia-safe inks for parchment speech bubbles.
function Theme:AdaptTextForParchment(text)
    return AdaptBubbleTextForWhiteBg(text)
end

local function ApplyCircleMaskToTexture(parent, tex)
    if not (parent and parent.CreateMaskTexture and tex and tex.AddMaskTexture) then
        return
    end
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
end

local function CreateRoundedBubbleLayer(parent, layerName, subLevel, radius, inset, r, g, b, a)
    local effR = math.max(4, radius - inset)
    local diam = effR * 2
    local corners = {
        { "TOPLEFT", "TOPLEFT", inset, -inset },
        { "TOPRIGHT", "TOPRIGHT", -inset, -inset },
        { "BOTTOMLEFT", "BOTTOMLEFT", inset, inset },
        { "BOTTOMRIGHT", "BOTTOMRIGHT", -inset, inset },
    }
    for _, c in ipairs(corners) do
        local tex = parent:CreateTexture(nil, layerName, nil, subLevel)
        tex:SetSize(diam, diam)
        tex:SetPoint(c[1], parent, c[2], c[3], c[4])
        tex:SetTexture(WHITE8X8)
        tex:SetVertexColor(r, g, b, a)
        ApplyCircleMaskToTexture(parent, tex)
    end
    local hBar = parent:CreateTexture(nil, layerName, nil, subLevel)
    hBar:SetPoint("TOPLEFT", parent, "TOPLEFT", inset + effR, -inset)
    hBar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -(inset + effR), inset)
    hBar:SetTexture(WHITE8X8)
    hBar:SetVertexColor(r, g, b, a)

    local vBar = parent:CreateTexture(nil, layerName, nil, subLevel)
    vBar:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -(inset + effR))
    vBar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset + effR)
    vBar:SetTexture(WHITE8X8)
    vBar:SetVertexColor(r, g, b, a)
end

local function SyncParchmentRuledLines(bubble, ruledLines)
    if not (bubble and ruledLines) then return end
    local bh = (bubble.GetHeight and bubble:GetHeight()) or 180
    local bottomMargin = bubble._scRuledBottomMargin or 54
    local startY = bubble._scRuledStartY or 26
    local spacing = bubble._scRuledSpacing or 24
    local maxLineY = bh - bottomMargin
    for i = 1, #ruledLines do
        ruledLines[i]:SetShown((startY + i * spacing) < maxLineY)
    end
end

--- Style any frame as SocialCentral's iconic rounded aged-parchment Chromie speech bubble (with optional tail & ruled lines).
function Theme:ApplyComicParchmentBubble(bubble, opts)
    if not bubble or bubble._scComicParchmentReady then
        return bubble
    end
    bubble._scComicParchmentReady = true
    opts = type(opts) == "table" and opts or {}
    local radius = opts.radius or 20
    local borderCol = opts.borderColor or { 0.25, 0.17, 0.08, 1.0 }
    local fillCol = opts.fillColor or { 0.905, 0.835, 0.690, 1.0 }
    local grainAlpha = opts.grainAlpha or 0.72
    if bubble.SetBackdrop then bubble:SetBackdrop(nil) end
    CreateRoundedBubbleLayer(bubble, "BACKGROUND", 0, radius, 0, borderCol[1], borderCol[2], borderCol[3], borderCol[4] or 1.0)
    CreateRoundedBubbleLayer(bubble, "BACKGROUND", 2, radius, 2.5, fillCol[1], fillCol[2], fillCol[3], fillCol[4] or 1.0)

    local paperGrain = bubble:CreateTexture(nil, "BACKGROUND", nil, 3)
    paperGrain:SetPoint("TOPLEFT", bubble, "TOPLEFT", 14, -12)
    paperGrain:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT", -14, 12)
    paperGrain:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\parchment.tga")
    paperGrain:SetVertexColor(0.96, 0.91, 0.82, grainAlpha)
    bubble.paperGrain = paperGrain

    CreateRoundedBubbleLayer(bubble, "BACKGROUND", 4, math.max(8, radius - 3), 5.5, 0.930, 0.865, 0.730, 0.28)

    local ruledLines = {}
    local startY = opts.ruledStartY or 26
    local spacing = opts.ruledSpacing or 24
    local count = opts.ruledCount or 12
    bubble._scRuledStartY = startY
    bubble._scRuledSpacing = spacing
    bubble._scRuledBottomMargin = opts.ruledBottomMargin or 54
    for lineIdx = 1, count do
        local ruled = bubble:CreateTexture(nil, "BACKGROUND", nil, 5)
        ruled:SetHeight(1)
        ruled:SetPoint("TOPLEFT", bubble, "TOPLEFT", 20, -(startY + lineIdx * spacing))
        ruled:SetPoint("TOPRIGHT", bubble, "TOPRIGHT", -20, -(startY + lineIdx * spacing))
        ruled:SetTexture(WHITE8X8)
        ruled:SetVertexColor(0.68, 0.57, 0.40, 0.14)
        ruledLines[lineIdx] = ruled
    end
    bubble.ruledLines = ruledLines
    bubble.SyncRuledLines = function(selfB)
        SyncParchmentRuledLines(selfB, ruledLines)
    end
    bubble:HookScript("OnSizeChanged", function(selfB)
        SyncParchmentRuledLines(selfB, ruledLines)
    end)

    if opts.showTail ~= false then
        local tailY = opts.tailY or -52
        local tailBorder = bubble:CreateTexture(nil, "ARTWORK", nil, 1)
        tailBorder:SetSize(20, 20)
        tailBorder:SetPoint("CENTER", bubble, "TOPLEFT", 0, tailY)
        tailBorder:SetTexture(WHITE8X8)
        tailBorder:SetRotation(math.pi * 0.25)
        tailBorder:SetVertexColor(borderCol[1], borderCol[2], borderCol[3], 1.0)
        bubble.tailBorder = tailBorder

        local tailFill = bubble:CreateTexture(nil, "ARTWORK", nil, 2)
        tailFill:SetSize(16, 16)
        tailFill:SetPoint("CENTER", bubble, "TOPLEFT", 2, tailY)
        tailFill:SetTexture(WHITE8X8)
        tailFill:SetRotation(math.pi * 0.25)
        tailFill:SetVertexColor(fillCol[1], fillCol[2], fillCol[3], 1.0)
        bubble.tailFill = tailFill

        local tailPatch = bubble:CreateTexture(nil, "ARTWORK", nil, 3)
        tailPatch:SetSize(14, 24)
        tailPatch:SetPoint("LEFT", bubble, "TOPLEFT", 2.5, tailY)
        tailPatch:SetTexture(WHITE8X8)
        tailPatch:SetVertexColor(fillCol[1], fillCol[2], fillCol[3], 1.0)
        bubble.tailPatch = tailPatch
    end
    SyncParchmentRuledLines(bubble, ruledLines)
    return bubble
end

--- Create SocialCentral's signature floating circular Chromie golden medallion portrait (3D model + talk glow + nameplate).
function Theme:CreateChromiePortraitMedallion(parent, opts)
    opts = type(opts) == "table" and opts or {}
    local sz = opts.size or 86
    local portBox = CreateFrame("Button", nil, parent)
    portBox:SetSize(sz, sz)
    portBox:EnableMouse(opts.interactive ~= false)
    if opts.interactive ~= false then
        portBox:RegisterForClicks("LeftButtonUp")
    end

    local glowSz = math.floor(sz * 1.23)
    local portTalkGlow = portBox:CreateTexture(nil, "BACKGROUND", nil, -2)
    portTalkGlow:SetSize(glowSz, glowSz)
    portTalkGlow:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portTalkGlow:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\toast-glow")
    portTalkGlow:SetVertexColor(1.0, 0.84, 0.34, 0.42)
    portTalkGlow:Hide()
    portBox.portTalkGlow = portTalkGlow
    portBox.portTalkAg = CreateGuideAlphaPulseAg(portTalkGlow, 0.20, 0.68, 0.85, "BOUNCE")

    local portGoldRing = portBox:CreateTexture(nil, "BACKGROUND", nil, 1)
    portGoldRing:SetSize(sz - 2, sz - 2)
    portGoldRing:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portGoldRing:SetTexture(WHITE8X8)
    portGoldRing:SetVertexColor(0.88, 0.70, 0.24, 1.0)
    ApplyCircleMaskToTexture(portBox, portGoldRing)

    local portDarkRing = portBox:CreateTexture(nil, "BACKGROUND", nil, 2)
    portDarkRing:SetSize(sz - 8, sz - 8)
    portDarkRing:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portDarkRing:SetTexture(WHITE8X8)
    portDarkRing:SetVertexColor(0.15, 0.13, 0.11, 1.0)
    ApplyCircleMaskToTexture(portBox, portDarkRing)

    local portInnerBg = portBox:CreateTexture(nil, "ARTWORK", nil, 1)
    portInnerBg:SetSize(sz - 12, sz - 12)
    portInnerBg:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portInnerBg:SetTexture(WHITE8X8)
    portInnerBg:SetVertexColor(0.11, 0.10, 0.09, 1.0)
    ApplyCircleMaskToTexture(portBox, portInnerBg)

    local portRing = portBox:CreateTexture(nil, "OVERLAY", nil, 6)
    portRing:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    if Theme:HasAtlas("Artifacts-PerkRing-Final") then
        portRing:SetSize(math.floor(sz * 1.125), math.floor(sz * 1.125))
        portRing:SetAtlas("Artifacts-PerkRing-Final", false)
        portRing:SetVertexColor(0.95, 0.84, 0.52, 0.95)
    elseif Theme:HasAtlas("common-ring-gold") then
        portRing:SetSize(math.floor(sz * 1.06), math.floor(sz * 1.06))
        portRing:SetAtlas("common-ring-gold", false)
        portRing:SetVertexColor(0.98, 0.88, 0.56, 0.95)
    else
        portRing:SetAlpha(0)
    end
    portBox.portRing = portRing

    local fallbackIco = portBox:CreateTexture(nil, "ARTWORK", nil, 2)
    fallbackIco:SetSize(sz - 20, sz - 20)
    fallbackIco:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    fallbackIco:SetTexture(CHROMIE_FALLBACK_ICON)
    fallbackIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ApplyCircleMaskToTexture(portBox, fallbackIco)
    portBox.fallbackIco = fallbackIco

    local model = CreateFrame("PlayerModel", nil, portBox)
    model:SetSize(sz - 14, sz - 14)
    model:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    model._scSkipLayerSync = true
    model._loadedOk = false
    if model.EnableMouse then model:EnableMouse(false) end
    local function ApplyCam(selfMod)
        if selfMod.SetPortraitZoom then pcall(selfMod.SetPortraitZoom, selfMod, 0.66) end
        if selfMod.SetCamDistanceScale then pcall(selfMod.SetCamDistanceScale, selfMod, 1.06) end
        if selfMod.SetPosition then pcall(selfMod.SetPosition, selfMod, 0, 0, -0.04) end
        if selfMod.SetFacing then pcall(selfMod.SetFacing, selfMod, 0.28) end
        if selfMod.RefreshCamera then pcall(selfMod.RefreshCamera, selfMod) end
    end
    model:SetScript("OnModelLoaded", function(selfMod)
        selfMod._loadedOk = true
        fallbackIco:Hide()
        ApplyCam(selfMod)
        if selfMod.SetAnimation then pcall(selfMod.SetAnimation, selfMod, 60) end
    end)
    portBox.model = model

    if opts.showNamePill ~= false then
        local namePill = CreateFrame("Frame", nil, portBox, "BackdropTemplate")
        namePill:SetHeight(16)
        namePill:SetPoint("TOP", portBox, "BOTTOM", 0, 12)
        namePill:SetFrameLevel((portBox:GetFrameLevel() or 20) + 4)
        namePill:EnableMouse(false)
        if namePill.SetBackdrop then
            namePill:SetBackdrop({
                bgFile = WHITE8X8,
                edgeFile = WHITE8X8,
                edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            namePill:SetBackdropColor(0.11, 0.08, 0.05, 0.96)
            namePill:SetBackdropBorderColor(0.76, 0.58, 0.22, 0.95)
        end
        local namePillFs = namePill:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        namePillFs:SetPoint("CENTER", namePill, "CENTER", 0, 0)
        namePillFs:SetText(L["Chromie"])
        namePillFs:SetTextColor(0.98, 0.84, 0.36)
        namePill:SetWidth(math.max(54, math.ceil((namePillFs:GetStringWidth() or 42) + 14)))
        portBox.namePill = namePill
        portBox.namePillFs = namePillFs
    end

    portBox.SyncLevels = function(selfPort)
        local baseLvl = (selfPort.GetFrameLevel and selfPort:GetFrameLevel()) or 20
        if selfPort.model and selfPort.model.SetFrameLevel then
            selfPort.model:SetFrameLevel(baseLvl + 2)
        end
        if selfPort.namePill and selfPort.namePill.SetFrameLevel then
            selfPort.namePill:SetFrameLevel(baseLvl + 5)
        end
    end

    portBox.LoadModel = function(selfPort)
        if not selfPort.model then return end
        selfPort:SyncLevels()
        selfPort.model._loadedOk = false
        selfPort.fallbackIco:Show()
        if selfPort.model.ClearModel then pcall(selfPort.model.ClearModel, selfPort.model) end
        if selfPort.model.SetDisplayInfo then pcall(selfPort.model.SetDisplayInfo, selfPort.model, CHROMIE_DISPLAY_ID) end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.08, function()
                if selfPort:IsVisible() and selfPort.model and not selfPort.model._loadedOk then
                    local fid = selfPort.model.GetModelFileID and tonumber(selfPort.model:GetModelFileID()) or 0
                    if fid <= 0 and selfPort.model.SetCreature then
                        pcall(selfPort.model.SetCreature, selfPort.model, CHROMIE_NPC_ID, CHROMIE_DISPLAY_ID)
                    end
                end
            end)
        end
    end

    portBox.Clear = function(selfPort)
        StopNpcPortraitSpeech(selfPort)
        if selfPort.model then
            selfPort.model._loadedOk = false
            if selfPort.model.ClearModel then pcall(selfPort.model.ClearModel, selfPort.model) end
        end
        if selfPort.fallbackIco then
            selfPort.fallbackIco:Show()
        end
    end

    portBox.PlayTalk = function(selfPort, animId)
        TriggerNpcPortraitSpeech(selfPort, animId or 60)
    end

    if opts.interactive ~= false then
        local function RenderMedTooltip(selfPort)
            if not GameTooltip then return end
            local fIdx = selfPort._flavorIdx or 1
            local fKey = CHROMIE_FLAVOR_KEYS[fIdx] or "ChromieFlavor1"
            GameTooltip:SetOwner(selfPort, "ANCHOR_TOP")
            GameTooltip:SetText(L["Chromie"], 1.0, 0.85, 0.28)
            GameTooltip:AddLine(L["SocialCentral Interactive Guide"], 0.85, 0.90, 0.96, true)
            GameTooltip:AddLine(L[fKey], 0.96, 0.84, 0.52, true)
            GameTooltip:AddLine(L["Click portrait to replay greeting."], 0.58, 0.72, 0.88, true)
            GameTooltip:Show()
        end
        portBox:SetScript("OnClick", function(selfPort)
            local nextA = ((selfPort._portraitAnimIdx or 0) % #CHROMIE_PORTRAIT_ANIMS) + 1
            selfPort._portraitAnimIdx = nextA
            selfPort._flavorIdx = ((selfPort._flavorIdx or 0) % #CHROMIE_FLAVOR_KEYS) + 1
            TriggerNpcPortraitSpeech(selfPort, CHROMIE_PORTRAIT_ANIMS[nextA])
            if GameTooltip and GameTooltip:IsOwned(selfPort) then
                RenderMedTooltip(selfPort)
            end
        end)
        portBox:SetScript("OnEnter", RenderMedTooltip)
        portBox:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
    end

    return portBox
end

local function EnsureNpcGuidePopup()
    if helpPopup then
        return helpPopup
    end

    local m = CreateFrame("Frame", "SocialCentralHelpPopup", UIParent)
    m:Hide()
    m:SetSize(520, 174)
    m:SetPoint("CENTER")
    Theme:PrepareTopOverlayModal(m, 865)
    m:EnableMouse(false)
    if m._solidOpaqueBg then m._solidOpaqueBg:Hide() end
    table.insert(UISpecialFrames, "SocialCentralHelpPopup")

    -- Floating circular medallion portrait for Chromie (no outer dark backdrop box)
    local portBox = CreateFrame("Button", nil, m)
    portBox:SetSize(96, 96)
    portBox:SetPoint("TOPLEFT", m, "TOPLEFT", 4, -8)
    portBox:EnableMouse(true)
    portBox:RegisterForClicks("LeftButtonUp")
    m.portBox = portBox

    local portTalkGlow = portBox:CreateTexture(nil, "BACKGROUND", nil, -2)
    portTalkGlow:SetSize(118, 118)
    portTalkGlow:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portTalkGlow:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\toast-glow")
    portTalkGlow:SetVertexColor(1.0, 0.84, 0.34, 0.42)
    portTalkGlow:Hide()
    m.portTalkGlow = portTalkGlow
    m.portTalkAg = CreateGuideAlphaPulseAg(portTalkGlow, 0.20, 0.68, 0.85, "BOUNCE")

    local portGoldRing = portBox:CreateTexture(nil, "BACKGROUND", nil, 1)
    portGoldRing:SetSize(94, 94)
    portGoldRing:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portGoldRing:SetTexture(WHITE8X8)
    portGoldRing:SetVertexColor(0.88, 0.70, 0.24, 1.0)
    ApplyCircleMaskToTexture(portBox, portGoldRing)

    local portDarkRing = portBox:CreateTexture(nil, "BACKGROUND", nil, 2)
    portDarkRing:SetSize(88, 88)
    portDarkRing:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portDarkRing:SetTexture(WHITE8X8)
    portDarkRing:SetVertexColor(0.15, 0.13, 0.11, 1.0)
    ApplyCircleMaskToTexture(portBox, portDarkRing)

    local portInnerBg = portBox:CreateTexture(nil, "ARTWORK", nil, 1)
    portInnerBg:SetSize(84, 84)
    portInnerBg:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    portInnerBg:SetTexture(WHITE8X8)
    portInnerBg:SetVertexColor(0.11, 0.10, 0.09, 1.0)
    ApplyCircleMaskToTexture(portBox, portInnerBg)

    local portRing = portBox:CreateTexture(nil, "OVERLAY", nil, 6)
    portRing:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    if Theme:HasAtlas("Artifacts-PerkRing-Final") then
        portRing:SetSize(108, 108)
        portRing:SetAtlas("Artifacts-PerkRing-Final", false)
        portRing:SetVertexColor(0.95, 0.84, 0.52, 0.95)
    elseif Theme:HasAtlas("common-ring-gold") then
        portRing:SetSize(102, 102)
        portRing:SetAtlas("common-ring-gold", false)
        portRing:SetVertexColor(0.98, 0.88, 0.56, 0.95)
    else
        portRing:SetAlpha(0)
    end
    m.portRing = portRing

    local fallbackIco = portBox:CreateTexture(nil, "ARTWORK", nil, 2)
    fallbackIco:SetSize(74, 74)
    fallbackIco:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    fallbackIco:SetTexture(CHROMIE_FALLBACK_ICON)
    fallbackIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ApplyCircleMaskToTexture(portBox, fallbackIco)
    m.fallbackIco = fallbackIco

    local model = CreateFrame("PlayerModel", nil, portBox)
    model:SetSize(82, 82)
    model:SetPoint("CENTER", portBox, "CENTER", 0, 0)
    model._scSkipLayerSync = true
    model._loadedOk = false
    if model.EnableMouse then model:EnableMouse(false) end
    local function ApplyChromieCamera(selfMod)
        if selfMod.SetPortraitZoom then pcall(selfMod.SetPortraitZoom, selfMod, 0.66) end
        if selfMod.SetCamDistanceScale then pcall(selfMod.SetCamDistanceScale, selfMod, 1.06) end
        if selfMod.SetPosition then pcall(selfMod.SetPosition, selfMod, 0, 0, -0.04) end
        if selfMod.SetFacing then pcall(selfMod.SetFacing, selfMod, 0.28) end
        if selfMod.RefreshCamera then pcall(selfMod.RefreshCamera, selfMod) end
    end
    model:SetScript("OnModelLoaded", function(selfMod)
        selfMod._loadedOk = true
        fallbackIco:Hide()
        ApplyChromieCamera(selfMod)
        if selfMod.SetAnimation then pcall(selfMod.SetAnimation, selfMod, 60) end
    end)
    m.model = model

    local namePill = CreateFrame("Frame", nil, portBox, "BackdropTemplate")
    namePill:SetHeight(16)
    namePill:SetPoint("TOP", portBox, "BOTTOM", 0, 12)
    namePill:SetFrameLevel((portBox:GetFrameLevel() or 866) + 4)
    namePill:EnableMouse(false)
    if namePill.SetBackdrop then
        namePill:SetBackdrop({
            bgFile = WHITE8X8,
            edgeFile = WHITE8X8,
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        namePill:SetBackdropColor(0.11, 0.08, 0.05, 0.96)
        namePill:SetBackdropBorderColor(0.76, 0.58, 0.22, 0.95)
    end
    local namePillFs = namePill:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    namePillFs:SetPoint("CENTER", namePill, "CENTER", 0, 0)
    namePillFs:SetText(L["Chromie"])
    namePillFs:SetTextColor(0.98, 0.84, 0.36)
    namePill:SetWidth(math.max(54, math.ceil((namePillFs:GetStringWidth() or 42) + 14)))
    m.namePill = namePill

    local function RenderChromieTooltip(selfPort)
        if not GameTooltip then return end
        local fIdx = m._flavorIdx or 1
        local fKey = CHROMIE_FLAVOR_KEYS[fIdx] or "ChromieFlavor1"
        GameTooltip:SetOwner(selfPort, "ANCHOR_TOP")
        GameTooltip:SetText(L["Chromie"], 1.0, 0.85, 0.28)
        GameTooltip:AddLine(L["SocialCentral Interactive Guide"], 0.85, 0.90, 0.96, true)
        GameTooltip:AddLine(L[fKey], 0.96, 0.84, 0.52, true)
        GameTooltip:AddLine(L["Click portrait to replay greeting."], 0.58, 0.72, 0.88, true)
        GameTooltip:Show()
    end

    portBox:SetScript("OnClick", function(selfPort)
        local nextA = ((m._portraitAnimIdx or 0) % #CHROMIE_PORTRAIT_ANIMS) + 1
        m._portraitAnimIdx = nextA
        m._flavorIdx = ((m._flavorIdx or 0) % #CHROMIE_FLAVOR_KEYS) + 1
        TriggerNpcPortraitSpeech(m, CHROMIE_PORTRAIT_ANIMS[nextA])
        if GameTooltip and GameTooltip:IsOwned(selfPort) then
            RenderChromieTooltip(selfPort)
        end
    end)
    portBox:SetScript("OnEnter", RenderChromieTooltip)
    portBox:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local npcName = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    npcName:SetText("|cffffd24d" .. L["Chromie"] .. "|r")
    npcName:Hide()
    m.npcName = npcName

    local npcRole = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    npcRole:SetText(L["WoW Guide"])
    npcRole:Hide()
    m.npcRole = npcRole

    -- Super-rounded warm aged-parchment Speech Bubble with seamless parchment grain & sepia tail toward Chromie
    local bubble = CreateFrame("Frame", nil, m)
    bubble:SetPoint("TOPLEFT", portBox, "TOPRIGHT", 22, 4)
    bubble:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -4, 4)
    bubble:EnableMouse(true)
    Theme:ApplyComicParchmentBubble(bubble, {
        radius = 20,
        ruledCount = 11,
        ruledStartY = 26,
        ruledSpacing = 24,
        tailY = -52,
        showTail = true,
    })
    m.ruledLines = bubble.ruledLines
    m.bubble = bubble
    m.popupFadeAg = CreateGuideAlphaPulseAg(m, 0.0, 1.0, 0.16, nil)

    m.tailBorder = bubble.tailBorder
    m.tailFill = bubble.tailFill
    m.tailPatch = bubble.tailPatch

    local topCloseBtn = Theme:CreateButton(bubble, 20, 18, "X", "default")
    topCloseBtn:SetPoint("TOPRIGHT", -12, -10)
    topCloseBtn:SetScript("OnClick", function() m:Hide() end)
    m.topCloseBtn = topCloseBtn

    local stepPill = bubble:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    stepPill:SetPoint("RIGHT", topCloseBtn, "LEFT", -8, 0)
    stepPill:SetJustifyH("RIGHT")
    stepPill:SetShadowColor(0, 0, 0, 0)
    stepPill:SetTextColor(0.36, 0.42, 0.50)
    m.stepPill = stepPill

    m.stepDots = {}
    for dIdx = 1, 8 do
        local dot = bubble:CreateTexture(nil, "OVERLAY", nil, 3)
        dot:SetSize(6, 6)
        dot:Hide()
        dot:SetTexture(WHITE8X8)
        m.stepDots[dIdx] = dot
    end

    m.title = bubble:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    m.title:SetPoint("TOPLEFT", 18, -12)
    m.title:SetPoint("RIGHT", stepPill, "LEFT", -6, 0)
    m.title:SetJustifyH("LEFT")
    m.title:SetWordWrap(false)
    m.title:SetShadowColor(0, 0, 0, 0)

    local textFadeLayer = CreateFrame("Frame", nil, bubble)
    textFadeLayer:SetAllPoints(bubble)
    textFadeLayer:EnableMouse(false)
    m.textFadeLayer = textFadeLayer
    m.textFadeAg = CreateGuideAlphaPulseAg(textFadeLayer, 0.0, 1.0, 0.16, nil)

    local tagFs = textFadeLayer:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    tagFs:SetPoint("TOPLEFT", m.title, "BOTTOMLEFT", 0, -4)
    tagFs:SetPoint("RIGHT", bubble, "RIGHT", -18, 0)
    tagFs:SetJustifyH("LEFT")
    tagFs:SetWordWrap(false)
    tagFs:SetShadowColor(0, 0, 0, 0)
    m.tagFs = tagFs

    m.body = textFadeLayer:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
    m.body:SetPoint("TOPLEFT", tagFs, "BOTTOMLEFT", 0, -5)
    m.body:SetPoint("RIGHT", bubble, "RIGHT", -18, 0)
    m.body:SetWidth(356)
    m.body:SetJustifyH("LEFT")
    m.body:SetJustifyV("TOP")
    m.body:SetWordWrap(true)
    m.body:SetSpacing(3)
    m.body:SetShadowColor(0, 0, 0, 0)

    local bubbleDivider = bubble:CreateTexture(nil, "ARTWORK", nil, 1)
    bubbleDivider:SetHeight(1)
    bubbleDivider:SetPoint("BOTTOMLEFT", 16, 40)
    bubbleDivider:SetPoint("BOTTOMRIGHT", -16, 40)
    bubbleDivider:SetTexture(WHITE8X8)
    bubbleDivider:SetVertexColor(0.86, 0.85, 0.81, 1.0)
    m.bubbleDivider = bubbleDivider

    local function MarkGuideAcknowledged(specRef)
        if type(specRef) ~= "table" then return end
        if type(specRef.tutorialKey) == "string" and specRef.tutorialKey ~= "" and ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown(specRef.tutorialKey, true)
        end
        if type(specRef.onAcknowledge) == "function" then
            pcall(specRef.onAcknowledge)
        end
    end

    local askChromieBtn = Theme:CreateButton(m, 96, 18, L["Ask Chromie"], "default")
    askChromieBtn:SetPoint("TOP", namePill, "BOTTOM", 0, -4)
    askChromieBtn:SetFrameLevel((portBox:GetFrameLevel() or 866) + 6)
    if askChromieBtn.label then
        askChromieBtn.label:SetFontObject(Theme:GetFontObject("meta"))
    end
    Theme:AutoFitButton(askChromieBtn, 82, 12, 114)
    askChromieBtn:SetScript("OnClick", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
        local spec = m._guideSpec
        local topicHint = m._guideAskTopic
            or (spec and (spec.guideTopic or spec.helpTitleHint or spec.key or spec.title))
            or nil
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        m._suppressOnClose = true
        m:Hide()
        m._suppressOnClose = false
        if ns and ns.OpenChromieGuide then
            ns:OpenChromieGuide(topicHint)
        end
    end)
    askChromieBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOM")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Open Chromie's Encyclopedia"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Ask Chromie anything about SocialCentral, browse topics, search slash commands, or jump straight to the right window."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    askChromieBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    m.askChromieBtn = askChromieBtn

    m.skipBtn = Theme:CreateButton(bubble, 74, 22, L["Close"], "default")
    m.skipBtn:SetPoint("BOTTOMLEFT", 16, 12)
    m.skipBtn:SetScript("OnClick", function()
        local spec = m._guideSpec
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        if spec and type(spec.onSkip) == "function" then
            pcall(spec.onSkip)
        end
        m:Hide()
    end)

    m.skipAllBtn = Theme:CreateButton(bubble, 152, 22, "", "default")
    m.skipAllBtn:SetPoint("LEFT", m.skipBtn, "RIGHT", 6, 0)
    m.skipAllBtn:Hide()
    m.skipAllBtn:SetScript("OnClick", function()
        local spec = m._guideSpec
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        if spec and type(spec.onSkipAll) == "function" then
            pcall(spec.onSkipAll)
        end
        m:Hide()
    end)

    m.nextBtn = Theme:CreateButton(bubble, 114, 22, L["Next"], "primary")
    m.nextBtn:SetPoint("BOTTOMRIGHT", -16, 12)

    m.backBtn = Theme:CreateButton(bubble, 78, 22, L["Back"], "default")
    m.backBtn:SetPoint("RIGHT", m.nextBtn, "LEFT", -6, 0)
    m.closeBtn = m.nextBtn

    m.actionBtn = Theme:CreateButton(bubble, 146, 22, L["Open Options"], "primary")
    m.actionBtn:SetPoint("LEFT", m.skipBtn, "RIGHT", 6, 0)
    m.actionBtn:Hide()
    m.actionBtn:SetScript("OnClick", function()
        local spec = m._guideSpec
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        local steps = spec and spec.steps
        local st = steps and steps[m._guideStep or 1]
        local fn = (st and st.onAction) or (spec and spec.onAction)
        if type(fn) == "function" then
            pcall(fn)
        end
    end)

    m.midActionBtn = Theme:CreateButton(bubble, 120, 22, L["Open Options"], "default")
    m.midActionBtn:SetPoint("BOTTOM", bubble, "BOTTOM", 0, 12)
    m.midActionBtn:Hide()
    m.midActionBtn:SetScript("OnClick", function()
        local spec = m._guideSpec
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        local steps = spec and spec.steps
        local st = steps and steps[m._guideStep or 1]
        local fn = (st and st.onMidAction) or (spec and spec.onMidAction)
        if type(fn) == "function" then
            pcall(fn)
        end
    end)

    m.moreInfoBtn = Theme:CreateButton(bubble, 240, 20, L["Continue reading more info >"], "default")
    m.moreInfoBtn:SetPoint("BOTTOMLEFT", bubble, "BOTTOMLEFT", 16, 46)
    m.moreInfoBtn:Hide()
    m.moreInfoBtn:SetScript("OnClick", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
        local spec = m._guideSpec
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        local steps = spec and spec.steps
        local st = steps and steps[m._guideStep or 1]
        local det = (st and type(st.detailSteps) == "table" and #st.detailSteps > 0 and st.detailSteps)
            or (spec and type(spec.detailSteps) == "table" and #spec.detailSteps > 0 and spec.detailSteps)
        if not det then return end
        m._combatResumeQuip = nil
        m._inDetailMode = true
        m._detailStep = 1
        m.RenderCurrentStep()
    end)
    m.moreInfoBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["More Details & Tips"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Click to read full details, shortcuts, and practical tips for this feature without losing your choices."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    m.moreInfoBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    m.disableAllBtn = Theme:CreateButton(bubble, 208, 20, L["Disable all tips"], "default")
    m.disableAllBtn:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT", -16, 46)
    m.disableAllBtn:Hide()
    m.disableAllBtn:SetScript("OnClick", function(selfBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
        local spec = m._guideSpec
        if spec and m._guideInteracted == true then
            MarkGuideAcknowledged(spec)
        end
        Theme:DismissAllTutorials(spec)
        m._suppressOnClose = true
        m:Hide()
        m._suppressOnClose = false
    end)
    m.disableAllBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Disable All Chromie Tips"], 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(L["Silences automatic Chromie tips and first-time popups across all areas without changing your addon settings.\nManual [?] help buttons and Chromie's Q&A chat remain available anytime, and you can re-enable automatic guides by right-clicking (or Shift+Clicking) the Quick Access Bar's Chromie button or in Settings -> General & Tools."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    m.disableAllBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    Theme:MakeMovable(m, {
        key = "helpPopup",
        skipAutoRestore = true,
        handles = { portBox, bubble },
        onStop = function() m._userDragged = true end,
    })

    local function NpcGuideOnUpdate(selfFrame, elapsed)
        selfFrame._spotTickAccum = (selfFrame._spotTickAccum or 0) + (elapsed or 0)
        if selfFrame._spotTickAccum < 0.15 then
            return
        end
        selfFrame._spotTickAccum = 0
        local spec = selfFrame._guideSpec
        if spec and spec.dropIfHiddenInQueue == true and type(spec.isAnchorVisible) == "function" then
            local okVis, vis = pcall(spec.isAnchorVisible)
            if okVis and vis == false and Theme and Theme.DismissNpcGuideSilently then
                Theme:DismissNpcGuideSilently(spec.key)
                return
            end
        end
        local st = spec and spec.steps and spec.steps[selfFrame._guideStep or 1]
        if selfFrame._inDetailMode then
            local det = (st and type(st.detailSteps) == "table" and #st.detailSteps > 0 and st.detailSteps)
                or (spec and type(spec.detailSteps) == "table" and #spec.detailSteps > 0 and spec.detailSteps)
            if det and #det > 0 then
                st = det[math.max(1, math.min(#det, selfFrame._detailStep or 1))]
            end
        end
        SyncNpcGuideSpotlightAndDock(selfFrame, spec, st)
    end

    local function SyncNpcGuideOnUpdate(selfFrame, spec, st)
        local hasTarget = (st and st.target ~= nil) or (spec and spec.defaultTarget ~= nil)
        local hasAnchorWatch = spec and spec.dropIfHiddenInQueue == true and type(spec.isAnchorVisible) == "function"
        if (hasTarget or hasAnchorWatch) and selfFrame:IsShown() then
            selfFrame._spotTickAccum = 0
            selfFrame:SetScript("OnUpdate", NpcGuideOnUpdate)
        else
            selfFrame:SetScript("OnUpdate", nil)
        end
    end

    local function RenderCurrentStep()
        local spec = m._guideSpec
        local rawSteps = spec and spec.steps
        if not (rawSteps and #rawSteps > 0) then return end
        local baseIdx = math.max(1, math.min(#rawSteps, tonumber(m._guideStep) or 1))
        m._guideStep = baseIdx
        local baseSt = rawSteps[baseIdx]
        local detSteps = (baseSt and type(baseSt.detailSteps) == "table" and #baseSt.detailSteps > 0 and baseSt.detailSteps)
            or (spec and type(spec.detailSteps) == "table" and #spec.detailSteps > 0 and spec.detailSteps)
            or nil
        local inDetail = (m._inDetailMode == true) and (detSteps ~= nil)
        if not detSteps then
            m._inDetailMode = false
            m._detailStep = 1
        end
        local steps = inDetail and detSteps or rawSteps
        local total = #steps
        local idx = inDetail and math.max(1, math.min(total, tonumber(m._detailStep) or 1)) or baseIdx
        if inDetail then
            m._detailStep = idx
        end
        local st = steps[idx]

        m.title:SetText(st.title or spec.title or L["Help"])
        m.title:ClearAllPoints()
        m.title:SetPoint("TOPLEFT", 18, -12)
        local showDots = (total > 1 and total <= #m.stepDots)
        if total > 1 or inDetail then
            if inDetail then
                m.stepPill:SetText((total > 1) and L["Details %d/%d"]:format(idx, total) or L["Details"])
            else
                m.stepPill:SetText(L["Step %d/%d"]:format(idx, total))
            end
            m.stepPill:Show()
            if showDots then
                local prevDot = m.stepPill
                for dIdx = 1, #m.stepDots do
                    local dot = m.stepDots[dIdx]
                    local revIdx = total - dIdx + 1
                    if revIdx >= 1 and dIdx <= total then
                        dot:ClearAllPoints()
                        dot:SetPoint("RIGHT", prevDot, "LEFT", (dIdx == 1) and -7 or -3, 0)
                        if revIdx == idx then
                            dot:SetSize(8, 6)
                            dot:SetColorTexture(0.76, 0.44, 0.08, 1.0)
                        elseif revIdx < idx then
                            dot:SetSize(5, 5)
                            dot:SetColorTexture(0.54, 0.36, 0.16, 0.78)
                        else
                            dot:SetSize(5, 5)
                            dot:SetColorTexture(0.56, 0.48, 0.38, 0.38)
                        end
                        dot:Show()
                        prevDot = dot
                    else
                        dot:Hide()
                    end
                end
                m.title:SetPoint("RIGHT", prevDot, "LEFT", -6, 0)
            else
                for dIdx = 1, #m.stepDots do m.stepDots[dIdx]:Hide() end
                m.title:SetPoint("RIGHT", m.stepPill, "LEFT", -6, 0)
            end
        else
            m.stepPill:SetText("")
            m.stepPill:Hide()
            for dIdx = 1, #m.stepDots do m.stepDots[dIdx]:Hide() end
            m.title:SetPoint("RIGHT", m.topCloseBtn, "LEFT", -6, 0)
        end

        if st.tag and st.tag ~= "" then
            m.tagFs:SetText(AdaptBubbleTextForWhiteBg(st.tag))
            m.tagFs:Show()
            m.body:ClearAllPoints()
            m.body:SetPoint("TOPLEFT", m.tagFs, "BOTTOMLEFT", 0, -5)
            m.body:SetPoint("RIGHT", m.bubble, "RIGHT", -18, 0)
        else
            m.tagFs:SetText("")
            m.tagFs:Hide()
            m.body:ClearAllPoints()
            m.body:SetPoint("TOPLEFT", m.title, "BOTTOMLEFT", 0, -6)
            m.body:SetPoint("RIGHT", m.bubble, "RIGHT", -18, 0)
        end
        local hasSkip = (not inDetail) and ((idx < total) or (spec.showSkipOnLast == true) or (type(st.skipLabel or spec.skipLabel) == "string"))
        local hasSkipAll = (not inDetail) and (type(spec.skipAllLabel) == "string" and spec.skipAllLabel ~= "")
        local actLbl = (st and st.actionLabel) or (spec and spec.actionLabel)
        local actFn = (st and st.onAction) or (spec and spec.onAction)
        local hasAction = (not inDetail) and (type(actFn) == "function" and type(actLbl) == "string" and actLbl ~= "")
        local midActLbl = (st and st.midActionLabel) or (spec and spec.midActionLabel)
        local midActFn = (st and st.onMidAction) or (spec and spec.onMidAction)
        local midActVariant = (st and st.midActionVariant) or (spec and spec.midActionVariant) or "default"
        local hasMidAction = (not inDetail) and (type(midActFn) == "function" and type(midActLbl) == "string" and midActLbl ~= "")
        local showMoreInfo = (not inDetail) and (detSteps ~= nil) and (#detSteps > 0)
        local showDisableAll = (spec.hideDisableAllBtn ~= true)
            and not (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
        local showBack = inDetail and (total > 1) or ((not inDetail) and idx > 1)
        m.backBtn:SetShown(showBack)
        m.skipBtn:SetShown(hasSkip)
        m.skipAllBtn:SetShown(hasSkipAll and hasSkip)
        m.actionBtn:SetShown(hasAction)
        m.midActionBtn:SetShown(hasMidAction)
        m.moreInfoBtn:SetShown(showMoreInfo)
        if m.disableAllBtn then m.disableAllBtn:SetShown(showDisableAll) end
        if m.askChromieBtn then m.askChromieBtn:SetShown(spec.hideAskButton ~= true) end
        Theme:SetButtonText(m.skipBtn, st.skipLabel or spec.skipLabel or L["Close"])
        if hasSkipAll then
            Theme:SetButtonText(m.skipAllBtn, spec.skipAllLabel)
            Theme:AutoFitButton(m.skipAllBtn, 110, 16, 260)
        end
        m.backBtn:ClearAllPoints()
        if inDetail then
            local backSummaryText = (type(spec.detailBackLabel) == "string" and spec.detailBackLabel ~= "")
                and spec.detailBackLabel
                or L["< Back to options"]
            m.backBtn:SetPoint("BOTTOMLEFT", bubble, "BOTTOMLEFT", 16, 12)
            Theme:SetButtonText(m.backBtn, (idx == 1) and backSummaryText or L["< Previous"])
            Theme:SetButtonText(m.nextBtn, (idx < total) and L["Next >"] or backSummaryText)
        else
            m.backBtn:SetPoint("RIGHT", m.nextBtn, "LEFT", -6, 0)
            Theme:SetButtonText(m.backBtn, L["Back"])
            if idx >= total then
                Theme:SetButtonText(m.nextBtn, spec.doneLabel or L["Got it!"])
            else
                Theme:SetButtonText(m.nextBtn, st.nextLabel or L["Next"])
            end
        end
        local skipW = hasSkip and Theme:AutoFitButton(m.skipBtn, 64, 16, 280) or 0
        local skipAllW = 0
        if hasSkip and hasSkipAll then
            skipAllW = m.skipAllBtn._scAutoFitW or m.skipAllBtn:GetWidth() or 160
        end
        local actionW = 0
        if hasAction then
            Theme:SetButtonText(m.actionBtn, actLbl)
            actionW = Theme:AutoFitButton(m.actionBtn, 110, 16, 290)
            m.actionBtn:ClearAllPoints()
            if hasSkip and hasSkipAll then
                m.actionBtn:SetPoint("LEFT", m.skipAllBtn, "RIGHT", 6, 0)
            elseif hasSkip then
                m.actionBtn:SetPoint("LEFT", m.skipBtn, "RIGHT", 6, 0)
            else
                m.actionBtn:SetPoint("BOTTOMLEFT", bubble, "BOTTOMLEFT", 16, 12)
            end
        end
        local midActionW = 0
        if hasMidAction then
            m.midActionBtn._scNpcVariant = midActVariant
            Theme:StyleButton(m.midActionBtn, midActVariant)
            Theme:SetButtonText(m.midActionBtn, midActLbl)
            midActionW = Theme:AutoFitButton(m.midActionBtn, 96, 16, 290)
        end
        local moreInfoW = 0
        if showMoreInfo then
            Theme:StyleButton(m.moreInfoBtn, "default")
            Theme:SetButtonText(m.moreInfoBtn, spec.moreInfoLabel or st.moreInfoLabel or L["Continue reading more info >"])
            moreInfoW = Theme:AutoFitButton(m.moreInfoBtn, 160, 16, 360)
            m.moreInfoBtn:SetHeight(20)
        end
        local disableAllW = 0
        if showDisableAll and m.disableAllBtn then
            Theme:StyleButton(m.disableAllBtn, "default")
            Theme:SetButtonText(m.disableAllBtn, L["Disable all tips"])
            disableAllW = Theme:AutoFitButton(m.disableAllBtn, 140, 16, 280)
            m.disableAllBtn:SetHeight(20)
        end
        local backW = showBack and Theme:AutoFitButton(m.backBtn, 64, 16, 220) or 0
        local nextW = Theme:AutoFitButton(m.nextBtn, 86, 16, 280)
        local leftGroupW = inDetail and backW or (skipW
            + ((skipW > 0 and skipAllW > 0) and (6 + skipAllW) or 0)
            + ((actionW > 0) and (((skipW > 0 or skipAllW > 0) and 6 or 0) + actionW) or 0))
        local rightGroupW = nextW + (((not inDetail) and backW > 0) and (6 + backW) or 0)
        local midNeedW = (midActionW > 0) and (midActionW + 18) or 0
        local singleRowBottomNeed = leftGroupW + midNeedW + rightGroupW + 52
        local wrapMidRow = hasMidAction and (singleRowBottomNeed > 684)
        local bottomRowNeedW = wrapMidRow and math.max(leftGroupW + rightGroupW + 52, midActionW + 46) or singleRowBottomNeed
        local utilityRowNeedW = 0
        if showMoreInfo and showDisableAll then
            utilityRowNeedW = moreInfoW + 14 + disableAllW + 40
        elseif showMoreInfo then
            utilityRowNeedW = moreInfoW + 46
        elseif showDisableAll then
            utilityRowNeedW = disableAllW + 46
        end
        local neededBubbleW = math.max(396, bottomRowNeedW, utilityRowNeedW)
        local popupW = math.max(520, math.min(880, neededBubbleW + ((midActionW > 0) and 126 or 122)))
        m:SetWidth(popupW)
        local utilBottomY = wrapMidRow and 72 or 46
        if m.moreInfoBtn then
            m.moreInfoBtn:ClearAllPoints()
            m.moreInfoBtn:SetPoint("BOTTOMLEFT", bubble, "BOTTOMLEFT", 16, utilBottomY)
        end
        if m.disableAllBtn then
            m.disableAllBtn:ClearAllPoints()
            m.disableAllBtn:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT", -16, utilBottomY)
        end
        if hasMidAction then
            m.midActionBtn:ClearAllPoints()
            if wrapMidRow then
                m.midActionBtn:SetPoint("BOTTOMLEFT", bubble, "BOTTOMLEFT", 16, 42)
            else
                local leftUsed = 16 + leftGroupW
                local rightUsed = 16 + rightGroupW
                local centerOffsetX = math.floor(((leftUsed - rightUsed) * 0.5) + 0.5)
                m.midActionBtn:SetPoint("BOTTOM", bubble, "BOTTOM", centerOffsetX, 12)
            end
        end
        local bodyW = popupW - 164
        m.body:SetWidth(bodyW)

        local bodyStr = AdaptBubbleTextForWhiteBg(st.text or "")
        if type(m._combatResumeQuip) == "string" and m._combatResumeQuip ~= "" then
            bodyStr = "|TInterface\\Icons\\INV_Misc_PocketWatch_02:13:13:0:-1|t |cff7c2d12" .. m._combatResumeQuip .. "|r\n\n" .. bodyStr
        end
        m.body:SetText(bodyStr)
        local bodyH = math.ceil((m.body.GetStringHeight and m.body:GetStringHeight()) or 60)
        local titleH = math.max(14, math.ceil((m.title.GetStringHeight and m.title:GetStringHeight()) or 16))
        local tagH = (st.tag and st.tag ~= "") and (math.max(12, math.ceil((m.tagFs.GetStringHeight and m.tagFs:GetStringHeight()) or 14)) + 9) or 6
        local extraTop = math.max(38, 12 + titleH + tagH + 4)
        local moreInfoH = ((showMoreInfo or showDisableAll) and 30 or 0) + (wrapMidRow and 28 or 0)
        local bubbleNeedH = math.max(146, math.min(520, extraTop + bodyH + moreInfoH + 52))
        local totalH = math.max(154, bubbleNeedH + 8)
        m:SetHeight(totalH)
        if m.ruledLines then
            local maxLineY = bubbleNeedH - ((showMoreInfo or showDisableAll) and (wrapMidRow and 98 or 72) or (wrapMidRow and 72 or 46))
            for i = 1, #m.ruledLines do
                m.ruledLines[i]:SetShown((26 + i * 24) < maxLineY)
            end
        end
        if m.textFadeAg and not (m.popupFadeAg and m.popupFadeAg.IsPlaying and m.popupFadeAg:IsPlaying()) then
            if m.textFadeAg.Stop then pcall(m.textFadeAg.Stop, m.textFadeAg) end
            if m.textFadeLayer then m.textFadeLayer:SetAlpha(1) end
            if m.textFadeAg.Play then pcall(m.textFadeAg.Play, m.textFadeAg) end
        elseif m.textFadeLayer then
            m.textFadeLayer:SetAlpha(1)
        end

        TriggerNpcPortraitSpeech(m, ((idx == 1 and not inDetail) and 67) or 60)
        SyncNpcGuideSpotlightAndDock(m, spec, st)
        SyncNpcGuideOnUpdate(m, spec, st)
    end
    m.RenderCurrentStep = RenderCurrentStep

    m.backBtn:SetScript("OnClick", function()
        m._combatResumeQuip = nil
        m._guideInteracted = true
        if m._inDetailMode then
            if (m._detailStep or 1) <= 1 then
                m._inDetailMode = false
                m._detailStep = 1
            else
                m._detailStep = math.max(1, (m._detailStep or 1) - 1)
            end
        else
            m._guideStep = math.max(1, (m._guideStep or 1) - 1)
        end
        RenderCurrentStep()
    end)
    m.nextBtn:SetScript("OnClick", function()
        m._combatResumeQuip = nil
        local spec = m._guideSpec
        m._guideInteracted = true
        MarkGuideAcknowledged(spec)
        if m._inDetailMode then
            local rawSt = spec and spec.steps and spec.steps[m._guideStep or 1]
            local det = (rawSt and type(rawSt.detailSteps) == "table" and #rawSt.detailSteps > 0 and rawSt.detailSteps)
                or (spec and type(spec.detailSteps) == "table" and #spec.detailSteps > 0 and spec.detailSteps)
            local detTotal = (det and #det) or 0
            local curD = m._detailStep or 1
            if curD >= detTotal then
                m._inDetailMode = false
                m._detailStep = 1
            else
                m._detailStep = curD + 1
            end
            RenderCurrentStep()
            return
        end
        local total = (spec and spec.steps and #spec.steps) or 1
        local cur = m._guideStep or 1
        if cur >= total then
            if spec and type(spec.onComplete) == "function" then
                pcall(spec.onComplete)
            end
            m:Hide()
        else
            m._guideStep = cur + 1
            RenderCurrentStep()
        end
    end)

    local function ApplyNpcGuideTheme()
        local bubbleBorder = { 0.25, 0.17, 0.08, 1.0 }
        local bubbleParchment = { 0.905, 0.835, 0.690, 1.0 }
        if m.SetBackdrop then m:SetBackdrop(nil) end
        if m._solidOpaqueBg then m._solidOpaqueBg:Hide() end
        m:EnableMouse(false)
        if m.model and m.portBox then
            m.model:SetFrameLevel((m.portBox:GetFrameLevel() or 866) + 2)
        end
        if m.namePill then
            m.namePill:SetFrameLevel((m.portBox:GetFrameLevel() or 866) + 5)
        end
        if m.title then
            m.title:SetTextColor(0.28, 0.14, 0.03)
            if m.title.SetShadowColor then m.title:SetShadowColor(0, 0, 0, 0) end
        end
        if m.tagFs then
            m.tagFs:SetTextColor(0.45, 0.23, 0.04)
            if m.tagFs.SetShadowColor then m.tagFs:SetShadowColor(0, 0, 0, 0) end
        end
        if m.body then
            m.body:SetTextColor(0.16, 0.11, 0.06)
            if m.body.SetShadowColor then m.body:SetShadowColor(0, 0, 0, 0) end
        end
        if m.stepPill then
            m.stepPill:SetTextColor(0.44, 0.34, 0.22)
            if m.stepPill.SetShadowColor then m.stepPill:SetShadowColor(0, 0, 0, 0) end
        end
        m.tailBorder:SetVertexColor(bubbleBorder[1], bubbleBorder[2], bubbleBorder[3], 1.0)
        m.tailFill:SetVertexColor(bubbleParchment[1], bubbleParchment[2], bubbleParchment[3], 1.0)
        if m.tailPatch then
            m.tailPatch:SetVertexColor(bubbleParchment[1], bubbleParchment[2], bubbleParchment[3], 1.0)
        end
        if m.bubbleDivider then
            m.bubbleDivider:SetVertexColor(0.70, 0.59, 0.42, 1.0)
        end
        Theme:StyleButton(m.topCloseBtn, "default")
        Theme:StyleButton(m.skipBtn, "default")
        if m.actionBtn then Theme:StyleButton(m.actionBtn, "primary") end
        if m.midActionBtn then Theme:StyleButton(m.midActionBtn, m.midActionBtn._scNpcVariant or "default") end
        if m.moreInfoBtn then Theme:StyleButton(m.moreInfoBtn, "default") end
        if m.disableAllBtn then Theme:StyleButton(m.disableAllBtn, "default") end
        if m.skipAllBtn then Theme:StyleButton(m.skipAllBtn, "default") end
        if m.askChromieBtn then
            if m.askChromieBtn.label then m.askChromieBtn.label:SetFontObject(Theme:GetFontObject("meta")) end
            Theme:StyleButton(m.askChromieBtn, "default")
            Theme:AutoFitButton(m.askChromieBtn, 82, 12, 114)
            m.askChromieBtn:SetHeight(18)
            m.askChromieBtn:SetFrameLevel((m.portBox and m.portBox:GetFrameLevel() or 866) + 6)
        end
        Theme:StyleButton(m.backBtn, "default")
        Theme:StyleButton(m.nextBtn, "primary")
    end
    m.ApplyNpcGuideTheme = ApplyNpcGuideTheme

    m:HookScript("OnShow", function(selfFrame)
        if selfFrame.popupFadeAg then
            if selfFrame.popupFadeAg.Stop then pcall(selfFrame.popupFadeAg.Stop, selfFrame.popupFadeAg) end
            if selfFrame.popupFadeAg.Play then pcall(selfFrame.popupFadeAg.Play, selfFrame.popupFadeAg) end
        end
    end)
    local function SchedulePendingTutorialFlush(selfFrame, delaySec)
        if (ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled())
            or (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
        then
            Theme._pendingNpcInterventions = nil
            Theme._pendingTutorialPrompts = nil
            return
        end
        local hasTut = (Theme._pendingTutorialPrompts and next(Theme._pendingTutorialPrompts) ~= nil)
        local hasInt = (Theme._pendingNpcInterventions and #Theme._pendingNpcInterventions > 0)
        if not hasTut and not hasInt then
            return
        end
        selfFrame._combatPromptToken = (selfFrame._combatPromptToken or 0) + 1
        local pTok = selfFrame._combatPromptToken
        local function FlushPendingPrompts()
            if selfFrame._combatPromptToken ~= pTok or IsNpcGuideInCombat() then return end
            if (ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled())
                or (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
            then
                Theme._pendingNpcInterventions = nil
                Theme._pendingTutorialPrompts = nil
                return
            end
            if Theme.IsFirstLoadOnboardingActive and Theme:IsFirstLoadOnboardingActive() then return end
            if Theme:IsNpcGuideShown() or selfFrame._combatSuspended then return end
            local q = Theme._pendingNpcInterventions
            if type(q) == "table" and #q > 0 then
                local idx = 1
                while idx <= #q do
                    local qSpec = q[idx]
                    local valid = true
                    if qSpec and type(qSpec.isStillValid) == "function" then
                        local okS, resS = pcall(qSpec.isStillValid)
                        if okS and resS == false then
                            valid = false
                        end
                    end
                    if qSpec and (not (qSpec.manual == true)) and qSpec.tutorialKey and ns.IsAccountTutorialShown and ns:IsAccountTutorialShown(qSpec.tutorialKey) then
                        valid = false
                    end
                    if not valid or not qSpec then
                        table.remove(q, idx)
                    else
                        local visOk = true
                        if type(qSpec.isAnchorVisible) == "function" then
                            local okV, v = pcall(qSpec.isAnchorVisible)
                            visOk = (okV and v == true)
                        end
                        if visOk then
                            table.remove(q, idx)
                            Theme:ShowNpcGuide(qSpec)
                            return
                        elseif qSpec.dropIfHiddenInQueue == true then
                            table.remove(q, idx)
                        else
                            idx = idx + 1
                        end
                    end
                end
            end
            local pending = Theme._pendingTutorialPrompts
            if type(pending) ~= "table" then return end
            for k, pSpec in pairs(pending) do
                pending[k] = nil
                if pSpec and not (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown(pSpec.tutorialKey)) then
                    local visOk = true
                    if type(pSpec.isWindowVisible) == "function" then
                        local okV, v = pcall(pSpec.isWindowVisible)
                        visOk = (okV and v == true)
                    end
                    if visOk then
                        Theme:PromptWindowTutorial(pSpec)
                        break
                    end
                end
            end
        end
        if delaySec and delaySec > 0 and C_Timer and C_Timer.After then
            C_Timer.After(delaySec, FlushPendingPrompts)
        else
            FlushPendingPrompts()
        end
    end

    m:HookScript("OnHide", function(selfFrame)
        selfFrame:SetScript("OnUpdate", nil)
        StopNpcPortraitSpeech(selfFrame)
        if guideSpotlight then
            guideSpotlight._lastTl = nil
            guideSpotlight:Hide()
        end
        -- Release Chromie 3D model from GPU VRAM whenever the bubble is hidden.
        if selfFrame.model then
            selfFrame.model._loadedOk = false
            if selfFrame.model.ClearModel then
                pcall(selfFrame.model.ClearModel, selfFrame.model)
            end
        end
        if selfFrame.fallbackIco then
            selfFrame.fallbackIco:Show()
        end
        if selfFrame._hidingForCombat then
            return
        end
        selfFrame._combatSuspended = false
        selfFrame._suspendedSpec = nil
        selfFrame._suspendedInDetail = false
        selfFrame._suspendedDetailStep = 1
        selfFrame._inDetailMode = false
        selfFrame._detailStep = 1
        selfFrame._lastDockMode = nil
        selfFrame._lastDockDx = nil
        selfFrame._lastDockDy = nil
        selfFrame._lastDockMw = nil
        selfFrame._lastDockMh = nil
        selfFrame._combatResumeToken = (selfFrame._combatResumeToken or 0) + 1
        local spec = selfFrame._guideSpec
        selfFrame._guideSpec = nil
        if (not selfFrame._suppressOnClose) and spec and type(spec.onClose) == "function" then
            pcall(spec.onClose)
        end
        SchedulePendingTutorialFlush(selfFrame, 0.7)
        if not (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
            and ns.Chat and ns.Chat._pendingOtherAddonPrompt
            and (not spec or spec.key ~= "other_addon_chat_prompt")
            and ns.QuickReply and ns.QuickReply.MaybeShowOtherAddonChatIntervention
            and C_Timer and C_Timer.After
        then
            C_Timer.After(0.75, function()
                if ns.QuickReply and ns.QuickReply.MaybeShowOtherAddonChatIntervention then
                    ns.QuickReply:MaybeShowOtherAddonChatIntervention()
                end
            end)
        end
    end)

    m:RegisterEvent("PLAYER_REGEN_DISABLED")
    m:RegisterEvent("PLAYER_REGEN_ENABLED")
    m:HookScript("OnEvent", function(selfFrame, eventName)
        if eventName == "PLAYER_REGEN_DISABLED" then
            selfFrame._combatResumeToken = (selfFrame._combatResumeToken or 0) + 1
            if selfFrame:IsShown() and selfFrame._guideSpec then
                selfFrame._combatSuspended = true
                selfFrame._suspendedSpec = selfFrame._guideSpec
                selfFrame._suspendedStep = selfFrame._guideStep or 1
                selfFrame._suspendedInDetail = selfFrame._inDetailMode == true
                selfFrame._suspendedDetailStep = selfFrame._detailStep or 1
                selfFrame._suspendedDragged = selfFrame._userDragged == true
                selfFrame._hidingForCombat = true
                selfFrame:Hide()
                selfFrame._hidingForCombat = false
            end
        elseif eventName == "PLAYER_REGEN_ENABLED" then
            if selfFrame._combatSuspended and selfFrame._suspendedSpec then
                selfFrame._combatResumeToken = (selfFrame._combatResumeToken or 0) + 1
                local tok = selfFrame._combatResumeToken
                local function TryResumeAfterCombat()
                    if selfFrame._combatResumeToken ~= tok then return end
                    if not (selfFrame._combatSuspended and selfFrame._suspendedSpec) then return end
                    if IsNpcGuideInCombat() then return end
                    local spec = selfFrame._suspendedSpec
                    if Theme:IsTutorialsDismissedAll() and not (spec.manual == true or spec.key == "help_popup") then
                        selfFrame._combatSuspended = false
                        selfFrame._suspendedSpec = nil
                        selfFrame._suspendedInDetail = false
                        selfFrame._suspendedDetailStep = 1
                        SchedulePendingTutorialFlush(selfFrame, 0.5)
                        return
                    end
                    if type(spec.isStillValid) == "function" then
                        local okVal, isVal = pcall(spec.isStillValid)
                        if okVal and isVal == false then
                            selfFrame._combatSuspended = false
                            selfFrame._suspendedSpec = nil
                            SchedulePendingTutorialFlush(selfFrame, 0.5)
                            return
                        end
                    end
                    if type(spec.isAnchorVisible) == "function" then
                        local okVis, vis = pcall(spec.isAnchorVisible)
                        if okVis and vis == false then
                            selfFrame._combatSuspended = false
                            selfFrame._suspendedSpec = nil
                            if type(spec.onCombatAbandoned) == "function" then
                                pcall(spec.onCombatAbandoned)
                            end
                            SchedulePendingTutorialFlush(selfFrame, 0.5)
                            return
                        end
                    end
                    local resumeStep = selfFrame._suspendedStep or 1
                    local resumeInDetail = selfFrame._suspendedInDetail == true
                    local resumeDetailStep = selfFrame._suspendedDetailStep or 1
                    local keepDragged = selfFrame._suspendedDragged == true
                    selfFrame._combatSuspended = false
                    selfFrame._suspendedSpec = nil
                    selfFrame._suspendedInDetail = false
                    selfFrame._suspendedDetailStep = 1
                    Theme:ShowNpcGuide(spec, {
                        resumeStep = resumeStep,
                        resumeInDetail = resumeInDetail,
                        resumeDetailStep = resumeDetailStep,
                        keepDragged = keepDragged,
                        fromCombatResume = true,
                    })
                end
                if C_Timer and C_Timer.After then
                    C_Timer.After(2.5, TryResumeAfterCombat)
                else
                    TryResumeAfterCombat()
                end
            elseif (Theme._pendingTutorialPrompts and next(Theme._pendingTutorialPrompts) ~= nil)
                or (Theme._pendingNpcInterventions and #Theme._pendingNpcInterventions > 0)
            then
                SchedulePendingTutorialFlush(selfFrame, 2.2)
            end
        end
    end)

    m._schedulePendingFlushFn = SchedulePendingTutorialFlush

    Theme:RegisterListener(function()
        if m:IsShown() then
            ApplyNpcGuideTheme()
        end
    end)

    ApplyNpcGuideTheme()
    helpPopup = m
    return m
end

function Theme:IsNpcGuideShown(key)
    if not (helpPopup and helpPopup:IsShown()) then return false end
    if key == nil then return true end
    return helpPopup._guideSpec and helpPopup._guideSpec.key == key
end

function Theme:GetActiveNpcGuideStep()
    if not (helpPopup and helpPopup:IsShown() and helpPopup._guideSpec) then
        return nil, nil
    end
    return helpPopup._guideSpec.key, helpPopup._guideStep
end

function Theme:HideNpcGuide(key)
    if not helpPopup then return end
    if helpPopup._combatSuspended and helpPopup._suspendedSpec and (key == nil or helpPopup._suspendedSpec.key == key) then
        helpPopup._combatSuspended = false
        helpPopup._suspendedSpec = nil
        helpPopup._combatResumeToken = (helpPopup._combatResumeToken or 0) + 1
    end
    if not helpPopup:IsShown() then return end
    if key == nil or (helpPopup._guideSpec and helpPopup._guideSpec.key == key) then
        helpPopup._suppressOnClose = false
        helpPopup:Hide()
    end
end

function Theme:IsChromieAddonEnabled()
    return (not ns.Compat or not ns.Compat.IsAddonModuleLoaded) or ns.Compat.IsAddonModuleLoaded("chromie")
end

function Theme:IsTutorialsDismissedAll()
    if not self:IsChromieAddonEnabled() then
        return true
    end
    return (ns.db and ns.db.settings and ns.db.settings.tutorialDismissAll == true)
        or (ns._accountSettings and ns._accountSettings.tutorialDismissAll == true)
        or (SocialCentralDB and SocialCentralDB.settings and SocialCentralDB.settings.tutorialDismissAll == true)
        or (SocialCentralCharDB and SocialCentralCharDB.settings and SocialCentralCharDB.settings.tutorialDismissAll == true)
end

function Theme:SetTutorialsDismissedAll(dismissed, opts)
    local isDismiss = (dismissed == true)
    if ns.db and ns.db.settings then
        ns.db.settings.tutorialDismissAll = isDismiss
    end
    if type(ns._accountSettings) == "table" then
        ns._accountSettings.tutorialDismissAll = isDismiss
    end
    if SocialCentralDB and SocialCentralDB.settings then
        SocialCentralDB.settings.tutorialDismissAll = isDismiss
    end
    if SocialCentralCharDB and SocialCentralCharDB.settings then
        SocialCentralCharDB.settings.tutorialDismissAll = isDismiss
    end
    if isDismiss then
        self._pendingNpcInterventions = nil
        self._pendingTutorialPrompts = nil
        if helpPopup then
            helpPopup._combatSuspended = false
            helpPopup._suspendedSpec = nil
            helpPopup._suspendedInDetail = false
            helpPopup._suspendedDetailStep = 1
            helpPopup._combatResumeToken = (helpPopup._combatResumeToken or 0) + 1
        end
    else
        if ns.GatherHighlightUI then
            ns.GatherHighlightUI._pendingTradeoffTutorial = nil
            ns.GatherHighlightUI._pendingInteractTipGuide = nil
        end
    end
    if ns.Chat then
        ns.Chat._pendingOtherAddonPrompt = isDismiss and nil or ns.Chat._pendingOtherAddonPrompt
        ns.Chat._pendingAntiSpamPrompt = isDismiss and nil or ns.Chat._pendingAntiSpamPrompt
        ns.Chat._antiSpamPromptQueued = nil
        ns.Chat._pendingMentionsPrompt = isDismiss and nil or ns.Chat._pendingMentionsPrompt
        ns.Chat._pendingErrorOriginPrompt = isDismiss and nil or ns.Chat._pendingErrorOriginPrompt
    end
    if ns.Social then
        ns.Social._blizzardToastPromptQueued = nil
    end
    if ns.WorldChatBubbles then
        ns.WorldChatBubbles._promptQueuedThisSession = nil
    end
    if isDismiss and type(opts) == "table" and type(opts.onDismissAll) == "function" then
        pcall(opts.onDismissAll, opts)
    end
    if isDismiss and type(opts) == "table" and opts.silent == true and helpPopup and helpPopup:IsShown() then
        local activeSpec = helpPopup._guideSpec
        if activeSpec and not (activeSpec.manual == true or activeSpec.key == "help_popup") then
            self:DismissNpcGuideSilently(nil)
        elseif helpPopup.RenderCurrentStep then
            helpPopup.RenderCurrentStep()
        end
    elseif (not isDismiss) and helpPopup and helpPopup:IsShown() and helpPopup.RenderCurrentStep then
        helpPopup.RenderCurrentStep()
    end
    if ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
    end
    if ns.Settings and ns.Settings.Refresh then
        ns.Settings:Refresh()
    end
    if ns.QuickBar and ns.QuickBar.Refresh then
        ns.QuickBar:Refresh()
    end
    if not (type(opts) == "table" and opts.silent == true) and ns.Print then
        if isDismiss then
            if ns.BuildSettingsLink then
                ns:Print("%s %s", L["Chromie auto-guides off. Click [?] anytime."], ns:BuildSettingsLink("general", "guides"))
            else
                ns:Print("%s", L["Chromie auto-guides off. Click [?] anytime."])
            end
        else
            ns:Print("%s", L["Chromie auto-guides re-enabled. Already completed or seen tips stay saved."])
        end
    end
end

function Theme:EnableAllTutorials(opts)
    self:SetTutorialsDismissedAll(false, opts)
end

function Theme:DismissAllTutorials(specOrOpts)
    self:SetTutorialsDismissedAll(true, specOrOpts)
end

function Theme:MarkPromptAnswered(settingKey, guideKey)
    if type(settingKey) == "string" and settingKey ~= "" then
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown(settingKey, true)
        elseif ns.db and ns.db.settings then
            ns.db.settings[settingKey] = true
        end
    end
    if type(guideKey) == "string" and guideKey ~= "" and self.DismissNpcGuideSilently then
        self:DismissNpcGuideSilently(guideKey)
    end
end

function Theme:DismissNpcGuideSilently(key)
    if type(self._pendingNpcInterventions) == "table" and key ~= nil then
        for i = #self._pendingNpcInterventions, 1, -1 do
            if self._pendingNpcInterventions[i] and self._pendingNpcInterventions[i].key == key then
                table.remove(self._pendingNpcInterventions, i)
            end
        end
    end
    if not helpPopup then return end
    if helpPopup._combatSuspended and helpPopup._suspendedSpec and (key == nil or helpPopup._suspendedSpec.key == key) then
        helpPopup._combatSuspended = false
        helpPopup._suspendedSpec = nil
        helpPopup._combatResumeToken = (helpPopup._combatResumeToken or 0) + 1
    end
    if not helpPopup:IsShown() then return end
    if key == nil or (helpPopup._guideSpec and helpPopup._guideSpec.key == key) then
        helpPopup._suppressOnClose = true
        helpPopup:Hide()
        helpPopup._suppressOnClose = false
    end
end

function Theme:FlushPendingNpcGuides(delaySec)
    local m = EnsureNpcGuidePopup()
    if m and m._schedulePendingFlushFn then
        m._schedulePendingFlushFn(m, delaySec or 0.35)
    end
end

function Theme:QueueNpcIntervention(spec)
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return false
    end
    if type(spec) ~= "table" or not spec.key or type(spec.steps) ~= "table" or #spec.steps == 0 then
        return false
    end
    if not (spec.manual == true) and self.IsTutorialsDismissedAll and self:IsTutorialsDismissedAll() then
        return false
    end
    if type(spec.isStillValid) == "function" then
        local okS, valid = pcall(spec.isStillValid)
        if okS and valid == false then
            return false
        end
    end
    local m = EnsureNpcGuidePopup()
    local blockedNow = IsNpcGuideInCombat()
        or (self.IsFirstLoadOnboardingActive and self:IsFirstLoadOnboardingActive())
        or self:IsNpcGuideShown()
        or (m and m._combatSuspended == true)
    if not blockedNow then
        local visOk = true
        if type(spec.isAnchorVisible) == "function" then
            local okV, v = pcall(spec.isAnchorVisible)
            visOk = (okV and v == true)
        end
        if visOk then
            if type(self._pendingNpcInterventions) == "table" then
                for i = #self._pendingNpcInterventions, 1, -1 do
                    if self._pendingNpcInterventions[i] and self._pendingNpcInterventions[i].key == spec.key then
                        table.remove(self._pendingNpcInterventions, i)
                    end
                end
            end
            return self:ShowNpcGuide(spec) ~= nil
        end
        return false
    end
    self._pendingNpcInterventions = self._pendingNpcInterventions or {}
    local q = self._pendingNpcInterventions
    for i = 1, #q do
        if q[i] and q[i].key == spec.key then
            q[i] = spec
            return false
        end
    end
    if #q >= 12 then
        table.remove(q, 1)
    end
    q[#q + 1] = spec
    return false
end

--- Display Chromie NPC speech-bubble guide with smart multi-target spotlight pointing (never during combat).
function Theme:ShowNpcGuide(spec, opts)
    if IsNpcGuideInCombat() or not self:IsChromieAddonEnabled() then
        return nil
    end
    if type(spec) ~= "table" or type(spec.steps) ~= "table" or #spec.steps == 0 then
        return nil
    end
    if not (spec.manual == true or spec.key == "help_popup") and ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return nil
    end
    if not (spec.manual == true or spec.key == "help_popup") and self.IsTutorialsDismissedAll and self:IsTutorialsDismissedAll() then
        return nil
    end
    local m = EnsureNpcGuidePopup()
    m._guideInteracted = false
    if not (opts and opts.fromCombatResume) then
        m._combatSuspended = false
        m._suspendedSpec = nil
        m._combatResumeToken = (m._combatResumeToken or 0) + 1
        m._combatResumeQuip = nil
    else
        local pickIdx = math.random(1, #CHROMIE_RESUME_KEYS)
        if m._lastQuipIdx and #CHROMIE_RESUME_KEYS > 1 and pickIdx == m._lastQuipIdx then
            pickIdx = (pickIdx % #CHROMIE_RESUME_KEYS) + 1
        end
        m._lastQuipIdx = pickIdx
        m._combatResumeQuip = L[CHROMIE_RESUME_KEYS[pickIdx]]
    end
    m._suppressOnClose = false
    m._guideSpec = spec
    m._guideAskTopic = spec.guideTopic or spec.helpTitleHint or spec.key or spec.title
    m._guideStep = (opts and opts.resumeStep) and tonumber(opts.resumeStep) or 1
    m._inDetailMode = (opts and opts.resumeInDetail == true) and true or false
    m._detailStep = (opts and opts.resumeDetailStep) and tonumber(opts.resumeDetailStep) or 1
    m._userDragged = (opts and opts.keepDragged == true) and true or false
    if not m._userDragged then
        m._lastDockMode = nil
        m._lastDockDx = nil
        m._lastDockDy = nil
        m._lastDockMw = nil
        m._lastDockMh = nil
    end
    self:PrepareTopOverlayModal(m, 865)
    m:EnableMouse(false)
    if m.SetBackdrop then m:SetBackdrop(nil) end
    if m._solidOpaqueBg then m._solidOpaqueBg:Hide() end
    m.ApplyNpcGuideTheme()

    if m.model then
        m.model._loadedOk = false
        m.fallbackIco:Show()
        if m.model.ClearModel then pcall(m.model.ClearModel, m.model) end
        if m.model.SetDisplayInfo then pcall(m.model.SetDisplayInfo, m.model, CHROMIE_DISPLAY_ID) end
        if C_Timer and C_Timer.After then
            m._modelLoadToken = (m._modelLoadToken or 0) + 1
            if not m._modelFallbackFn then
                m._modelFallbackFn = function()
                    local modRef = m.model
                    if not m:IsShown() or not modRef or modRef._loadedOk then return end
                    local fid = modRef.GetModelFileID and tonumber(modRef:GetModelFileID()) or 0
                    if fid <= 0 and modRef.SetCreature then
                        pcall(modRef.SetCreature, modRef, CHROMIE_NPC_ID, CHROMIE_DISPLAY_ID)
                    end
                end
            end
            C_Timer.After(0.08, m._modelFallbackFn)
        end
    end

    m:Show()
    m.RenderCurrentStep()
    if m.Raise then m:Raise() end
    if (not (opts and opts.fromCombatResume)) and type(spec.onDisplay) == "function" then
        pcall(spec.onDisplay)
    end
    return m
end

function Theme:PromptWindowTutorial(spec)
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return nil
    end
    if type(spec) ~= "table" or not spec.tutorialKey or not spec.guideSpec then
        return nil
    end
    if self:IsTutorialsDismissedAll() then
        return nil
    end
    if ns.IsAccountTutorialShown and ns:IsAccountTutorialShown(spec.tutorialKey) then
        return nil
    end
    if IsNpcGuideInCombat() then
        self._pendingTutorialPrompts = self._pendingTutorialPrompts or {}
        self._pendingTutorialPrompts[spec.tutorialKey] = spec
        EnsureNpcGuidePopup()
        return nil
    end
    if self:IsNpcGuideShown() then
        return nil
    end
    if type(spec.isWindowVisible) == "function" then
        local okV, vis = pcall(spec.isWindowVisible)
        if okV and vis == false then
            return nil
        end
    end
    local accepted = false
    local winTitle = spec.title or (spec.guideSpec and spec.guideSpec.title) or "SocialCentral"
    local askKey = CHROMIE_TOUR_ASK_KEYS[math.random(1, #CHROMIE_TOUR_ASK_KEYS)] or "ChromieTourAsk1"
    local askBody = spec.askText or string.format(L[askKey], winTitle)
    local guideTopicHint = (spec.guideSpec and spec.guideSpec.guideTopic) or spec.tutorialKey
    local promptSpec = {
        key = "prompt_" .. tostring(spec.tutorialKey),
        guideTopic = guideTopicHint,
        title = string.format(L["Chromie — %s"], winTitle),
        skipLabel = L["Maybe later"],
        doneLabel = L["Show me!"],
        showSkipOnLast = true,
        defaultTarget = spec.guideSpec.defaultTarget,
        isAnchorVisible = spec.isWindowVisible,
        steps = {
            {
                title = string.format(L["Chromie — %s"], winTitle),
                tag = "|cff6b3b09" .. L["Quick Tour"] .. "|r",
                text = askBody .. "\n|cff5c4a35" .. L["Click [?] anytime for help."] .. "|r",
            },
        },
        onDisplay = function()
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown(spec.tutorialKey, true)
            end
        end,
        onSkip = function()
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown(spec.tutorialKey, true)
            end
            if type(spec.onSkip) == "function" then
                pcall(spec.onSkip)
            end
        end,
        onDismissAll = function()
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown(spec.tutorialKey, true)
            end
            if type(spec.onSkip) == "function" then
                pcall(spec.onSkip)
            end
        end,
        onClose = function()
            if not accepted then
                if ns.SetAccountTutorialShown then
                    ns:SetAccountTutorialShown(spec.tutorialKey, true)
                end
                if type(spec.onSkip) == "function" then
                    pcall(spec.onSkip)
                end
            end
        end,
        onComplete = function()
            accepted = true
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown(spec.tutorialKey, true)
            end
            if type(spec.onAccept) == "function" then
                pcall(spec.onAccept)
            end
            local launch = function()
                if not IsNpcGuideInCombat() and type(spec.guideSpec) == "table" then
                    local guideCopy = {}
                    for k, v in pairs(spec.guideSpec) do
                        guideCopy[k] = v
                    end
                    guideCopy.manual = true
                    if not guideCopy.guideTopic then
                        guideCopy.guideTopic = guideTopicHint
                    end
                    Theme:ShowNpcGuide(guideCopy)
                end
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, launch)
            else
                launch()
            end
        end,
    }
    if type(spec.disableLabel) == "string" and spec.disableLabel ~= "" and type(spec.onDisable) == "function" then
        promptSpec.midActionLabel = spec.disableLabel
        promptSpec.midActionVariant = "default"
        promptSpec.onMidAction = function()
            accepted = true
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown(spec.tutorialKey, true)
            end
            if Theme.DismissNpcGuideSilently then
                Theme:DismissNpcGuideSilently(promptSpec.key)
            end
            pcall(spec.onDisable)
        end
    end
    return self:ShowNpcGuide(promptSpec)
end

--- Show a friendly Chromie speech-bubble tip explaining how to re-enable a bar, tab, button, or window
--- whenever the player hides/disables it — strictly respecting Chromie tips (`tutorialDismissAll`) and combat lockdown.
function Theme:NotifyElementHiddenByChromie(opts)
    if type(opts) ~= "table" or not opts.howText or opts.howText == "" then
        return false
    end
    if self.IsTutorialsDismissedAll and self:IsTutorialsDismissedAll() then
        return false
    end
    local key = tostring(opts.key or ("hidden_tip_" .. tostring(opts.title or "panel")))
    local elemTitle = opts.title or "SocialCentral"
    local stepTitle = string.format(L["%s Hidden"], elemTitle)
    local function PrintMinimalHiddenNotice()
        if opts.silentRepeatNotice == true or not ns.Print then
            return
        end
        local link = (opts.settingsTab and ns.BuildSettingsLink) and ns:BuildSettingsLink(opts.settingsTab, opts.settingsSection) or nil
        if link then
            ns:Print("%s — %s", stepTitle, link)
        else
            ns:Print("%s", stepTitle)
        end
    end
    if self.IsChromieAddonEnabled and not self:IsChromieAddonEnabled() then
        PrintMinimalHiddenNotice()
        return true
    end
    local acctTut = (type(SocialCentralDB) == "table") and SocialCentralDB.accountTutorials or nil
    local hiddenTips = (type(acctTut) == "table" and type(acctTut.hiddenTips) == "table") and acctTut.hiddenTips or nil
    local function MarkHiddenTipShown()
        if type(SocialCentralDB) ~= "table" then return end
        if type(SocialCentralDB.accountTutorials) ~= "table" then
            SocialCentralDB.accountTutorials = {}
        end
        if type(SocialCentralDB.accountTutorials.hiddenTips) ~= "table" then
            SocialCentralDB.accountTutorials.hiddenTips = {}
        end
        SocialCentralDB.accountTutorials.hiddenTips[key] = true
    end
    if hiddenTips and hiddenTips[key] == true then
        PrintMinimalHiddenNotice()
        return true
    end
    local targetRef = opts.target
    if targetRef == nil then
        targetRef = function()
            local mb = _G.SocialCentralMinimapButton
            if mb and mb.IsShown and mb:IsShown() then
                return mb
            end
            return nil
        end
    end
    local spec = {
        key = key,
        title = string.format(L["Chromie — %s"], elemTitle),
        doneLabel = L["Got it!"],
        defaultTarget = targetRef,
        onDisplay = MarkHiddenTipShown,
        onClose = MarkHiddenTipShown,
        isStillValid = function()
            if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
                return false
            end
            if type(opts.isStillHidden) == "function" then
                local okH, stillHid = pcall(opts.isStillHidden)
                if okH and stillHid == false then
                    return false
                end
            end
            return true
        end,
        steps = {
            {
                title = stepTitle,
                tag = "|cff1d4ed8" .. L["How to Re-enable"] .. "|r",
                text = opts.howText,
                target = targetRef,
            },
        },
    }
    if type(opts.onReenable) == "function" then
        spec.skipLabel = L["Restore Now"]
        spec.showSkipOnLast = true
        spec.onSkip = function()
            MarkHiddenTipShown()
            pcall(opts.onReenable)
        end
    end
    if opts.settingsTab and ns.Settings and ns.Settings.Open then
        local stTab = opts.settingsTab
        local stSec = opts.settingsSection
        spec.midActionLabel = L["Open Settings"]
        spec.midActionVariant = "default"
        spec.onMidAction = function()
            MarkHiddenTipShown()
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open(stTab, stSec)
            end
        end
    end
    local function DispatchTip()
        if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
            return
        end
        if Theme.IsChromieAddonEnabled and not Theme:IsChromieAddonEnabled() then
            return
        end
        if type(opts.isStillHidden) == "function" then
            local okH, stillHid = pcall(opts.isStillHidden)
            if okH and stillHid == false then
                return
            end
        end
        if Theme:QueueNpcIntervention(spec) then
            MarkHiddenTipShown()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.06, DispatchTip)
    else
        DispatchTip()
    end
    return true
end

--- Display interactive Chromie speech-bubble help card with smart spotlight pointing.
local staticHelpBox

local function ShowStaticHelpBox(title, whatText, howText)
    if not staticHelpBox then
        local box = CreateFrame("Frame", "SocialCentralStaticHelpBox", UIParent, "BackdropTemplate")
        box:SetSize(390, 220)
        box:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        box:SetClampedToScreen(true)
        box:Hide()
        tinsert(UISpecialFrames, "SocialCentralStaticHelpBox")

        local titleLbl = box:CreateFontString(nil, "ARTWORK", Theme:GetFontObject("heading"))
        titleLbl:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -12)
        titleLbl:SetPoint("TOPRIGHT", box, "TOPRIGHT", -36, -12)
        titleLbl:SetJustifyH("LEFT")
        titleLbl:SetWordWrap(true)
        box.titleLbl = titleLbl

        local closeBtn = Theme:CreateCloseButton(box, { size = 22, onClick = function() box:Hide() end })
        closeBtn:SetPoint("TOPRIGHT", box, "TOPRIGHT", -8, -8)
        box.closeBtn = closeBtn

        local bodyLbl = box:CreateFontString(nil, "ARTWORK", Theme:GetFontObject("body"))
        bodyLbl:SetPoint("TOPLEFT", titleLbl, "BOTTOMLEFT", 0, -10)
        bodyLbl:SetPoint("RIGHT", box, "RIGHT", -14, 0)
        bodyLbl:SetJustifyH("LEFT")
        bodyLbl:SetWordWrap(true)
        box.bodyLbl = bodyLbl

        local noteLbl = box:CreateFontString(nil, "ARTWORK", Theme:GetFontObject("meta"))
        noteLbl:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 14, 14)
        noteLbl:SetPoint("RIGHT", box, "RIGHT", -104, 0)
        noteLbl:SetJustifyH("LEFT")
        noteLbl:SetWordWrap(true)
        box.noteLbl = noteLbl

        local okBtn = Theme:CreateButton(box, 78, 22, L["OK"] or "OK", "primary")
        okBtn:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -14, 12)
        okBtn:SetScript("OnClick", function() box:Hide() end)
        box.okBtn = okBtn

        Theme:MakeMovable(box, { handles = { box }, key = "static_help_box" })
        staticHelpBox = box
    end

    Theme:PrepareTopOverlayModal(staticHelpBox, 865)
    Theme:ApplyBackdrop(staticHelpBox, "window")
    Theme:StyleButton(staticHelpBox.closeBtn, "default")
    Theme:StyleButton(staticHelpBox.okBtn, "primary")

    staticHelpBox.titleLbl:SetText(title or L["Help"])
    local parts = {}
    if type(whatText) == "string" and whatText ~= "" then
        parts[#parts + 1] = "|cff58a6ff" .. L["What it does:"] .. "|r " .. whatText
    end
    if type(howText) == "string" and howText ~= "" then
        parts[#parts + 1] = "|cff4ade80" .. L["How to use:"] .. "|r " .. howText
    end
    staticHelpBox.bodyLbl:SetText(table.concat(parts, "\n\n"))
    staticHelpBox.noteLbl:SetText("|cff9da7b5" .. L["Chromie is disabled in WoW's AddOn list."] .. "|r")

    local th = staticHelpBox.titleLbl:GetStringHeight() or 18
    local bh = staticHelpBox.bodyLbl:GetStringHeight() or 40
    local nh = staticHelpBox.noteLbl:GetStringHeight() or 14
    staticHelpBox:SetHeight(math.max(150, math.ceil(th + bh + nh + 56)))
    staticHelpBox:Show()
    if staticHelpBox.Raise then staticHelpBox:Raise() end
    return staticHelpBox
end

function Theme:ShowHelpPopup(title, whatText, howText, opts)
    if not self:IsChromieAddonEnabled() then
        return ShowStaticHelpBox(title, whatText, howText)
    end
    local guideSteps = opts and opts.steps
    if type(guideSteps) ~= "table" or #guideSteps == 0 then
        guideSteps = {}
        local wTxt = tostring(whatText or "")
        local hTxt = tostring(howText or "")
        local tTarget = opts and opts.target or nil
        if wTxt ~= "" and hTxt ~= "" and (#wTxt + #hTxt) <= 340 then
            guideSteps[1] = {
                title = title or L["Help"],
                text = "|cff1d4ed8" .. L["What it does:"] .. "|r " .. wTxt
                    .. "\n\n|cff15803d" .. L["How to use:"] .. "|r " .. hTxt,
                target = tTarget,
            }
        else
            if wTxt ~= "" then
                guideSteps[#guideSteps + 1] = {
                    title = title or L["Help"],
                    tag = "|cff1d4ed8" .. L["What it does:"] .. "|r",
                    text = wTxt,
                    nextLabel = (hTxt ~= "" and L["How to use >"] or nil),
                    target = tTarget,
                }
            end
            if hTxt ~= "" then
                guideSteps[#guideSteps + 1] = {
                    title = title or L["Help"],
                    tag = "|cff15803d" .. L["How to use:"] .. "|r",
                    text = hTxt,
                    target = tTarget,
                }
            end
        end
        if #guideSteps == 0 then
            guideSteps[1] = {
                title = title or L["Help"],
                text = title or L["Help"],
                target = tTarget,
            }
        end
    end
    return self:ShowNpcGuide({
        key = (opts and opts.key) or "help_popup",
        guideTopic = (opts and opts.guideTopic) or nil,
        helpTitleHint = title,
        manual = (not opts or opts.manual ~= false) and true or false,
        title = title or L["Help"],
        defaultTarget = opts and opts.target or nil,
        steps = guideSteps,
        detailSteps = opts and opts.detailSteps or nil,
        moreInfoLabel = opts and opts.moreInfoLabel or nil,
        detailBackLabel = opts and opts.detailBackLabel or nil,
    })
end

local visibleHelpButtons = setmetatable({}, { __mode = "k" })
local allHelpButtons = setmetatable({}, { __mode = "k" })
local helpCombatListenerRegistered = false
local helpThemeListenerRegistered = false

local function EnsureHelpButtonNativePulse(btn)
    if not btn or btn._scHelpPulseAg then return btn and btn._scHelpPulseAg end
    local aura = btn._scHelpAura
    if not (aura and aura.CreateAnimationGroup) then return nil end
    local okAg, ag = pcall(aura.CreateAnimationGroup, aura)
    if not okAg or not ag then return nil end
    pcall(ag.SetLooping, ag, "BOUNCE")
    local okAnim, alphaAnim = pcall(ag.CreateAnimation, ag, "Alpha")
    if okAnim and alphaAnim then
        if alphaAnim.SetFromAlpha then alphaAnim:SetFromAlpha(0.18) end
        if alphaAnim.SetToAlpha then alphaAnim:SetToAlpha(1.0) end
        if alphaAnim.SetDuration then alphaAnim:SetDuration(1.75) end
        if alphaAnim.SetSmoothing then alphaAnim:SetSmoothing("IN_OUT") end
    end
    btn._scHelpPulseAg = ag
    return ag
end

local function RefreshHelpButtonPulseState(btn)
    if not btn then return end
    local aura = btn._scHelpAura
    local ag = btn._scHelpPulseAg or EnsureHelpButtonNativePulse(btn)
    if not (btn.IsVisible and btn:IsVisible()) then
        if ag and ag.Stop then pcall(ag.Stop, ag) end
        return
    end
    if btn._scHelpHovered then
        if ag and ag.Stop then pcall(ag.Stop, ag) end
        if aura then
            aura:SetAlpha(1)
            aura:SetVertexColor(0.98, 0.80, 0.28, 0.28)
        end
        return
    end
    if IsNpcGuideInCombat() then
        if ag and ag.Stop then pcall(ag.Stop, ag) end
        if aura then
            aura:SetAlpha(1)
            aura:SetVertexColor(0.96, 0.78, 0.28, 0.04)
        end
        return
    end
    if aura then
        aura:SetVertexColor(0.96, 0.78, 0.28, 0.14)
    end
    if ag and ag.IsPlaying and not ag:IsPlaying() then
        pcall(ag.Play, ag)
    end
end

local function SyncHelpButtonPulseDriver(btn, shown)
    if not btn then return end
    if not helpCombatListenerRegistered and ns.RegisterEvent then
        helpCombatListenerRegistered = true
        local helpCombatHost = {}
        local function OnHelpCombatChange()
            for b in pairs(visibleHelpButtons) do
                if b and b.IsVisible and b:IsVisible() then
                    RefreshHelpButtonPulseState(b)
                else
                    visibleHelpButtons[b] = nil
                end
            end
        end
        ns.RegisterEvent(helpCombatHost, "PLAYER_REGEN_DISABLED", OnHelpCombatChange)
        ns.RegisterEvent(helpCombatHost, "PLAYER_REGEN_ENABLED", OnHelpCombatChange)
    end
    if shown then
        visibleHelpButtons[btn] = true
        RefreshHelpButtonPulseState(btn)
    else
        visibleHelpButtons[btn] = nil
        if btn._scHelpPulseAg and btn._scHelpPulseAg.Stop then
            pcall(btn._scHelpPulseAg.Stop, btn._scHelpPulseAg)
        end
    end
end

local function HelpBtn_OnShow(selfBtn)
    SyncHelpButtonPulseDriver(selfBtn, true)
end

local function HelpBtn_OnHide(selfBtn)
    selfBtn._scHelpHovered = false
    SyncHelpButtonPulseDriver(selfBtn, false)
end

local function HelpBtn_OnEnter(selfBtn)
    selfBtn._scHelpHovered = true
    if selfBtn._scLiteHelpBtn then
        SyncHelpButtonVisual(selfBtn, nil, true)
    end
    RefreshHelpButtonPulseState(selfBtn)
    if selfBtn.ico then
        selfBtn.ico:SetVertexColor(1.0, 1.0, 1.0, 1)
    end
    GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(selfBtn._scHelpTitle or L["Help"], 0.35, 0.72, 1.0, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cff58a6ff" .. L["What it does:"] .. "|r " .. (selfBtn._scHelpWhat or ""), 0.92, 0.94, 0.98, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cff4ade80" .. L["How to use:"] .. "|r " .. (selfBtn._scHelpHow or ""), 0.85, 0.92, 0.88, true)
    GameTooltip:AddLine(" ")
    if IsNpcGuideInCombat() then
        GameTooltip:AddLine("|cffff7b72" .. L["In Combat"] .. ":|r " .. L["Chromie's interactive guide pauses during combat."], 1.0, 0.72, 0.68, true)
    elseif not Theme:IsChromieAddonEnabled() then
        GameTooltip:AddLine(L["Click ? to view help details."], 0.58, 0.65, 0.74, true)
    else
        GameTooltip:AddLine(L["Click ? to ask Chromie and highlight this control."], 0.58, 0.65, 0.74, true)
    end
    GameTooltip:Show()
end

local function HelpBtn_OnLeave(selfBtn)
    selfBtn._scHelpHovered = false
    if selfBtn._scLiteHelpBtn then
        SyncHelpButtonVisual(selfBtn, nil, false)
    end
    if selfBtn.ico then
        selfBtn.ico:SetVertexColor(0.94, 0.90, 0.80, 1)
    end
    RefreshHelpButtonPulseState(selfBtn)
    GameTooltip:Hide()
end

local function HelpBtn_OnClick(selfBtn)
    if IsNpcGuideInCombat() then
        return
    end
    GameTooltip:Hide()
    local curOpts = selfBtn._scHelpOpts
    local targetRef = ResolveHelpTargetFrame(selfBtn, curOpts)
    Theme:ShowHelpPopup(selfBtn._scHelpTitle, selfBtn._scHelpWhat, selfBtn._scHelpHow, {
        key = curOpts and curOpts.key or nil,
        guideTopic = curOpts and curOpts.guideTopic or nil,
        target = targetRef,
        steps = curOpts and curOpts.steps or nil,
        detailSteps = curOpts and curOpts.detailSteps or nil,
        moreInfoLabel = curOpts and curOpts.moreInfoLabel or nil,
        detailBackLabel = curOpts and curOpts.detailBackLabel or nil,
        manual = true,
    })
end

local function HelpBtn_OnThemeChanged()
    for b in pairs(allHelpButtons) do
        if b and b.IsVisible and b:IsVisible() then
            Theme:StyleButton(b, "default")
        elseif b then
            b._scThemeKey = nil
        end
    end
end

--- Create a standardized native-icon '?' help button beside an option or feature bar.
function Theme:CreateHelpButton(parent, title, whatText, howText, size, opts)
    local sz = size or 16
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(sz, sz)
    btn._scVariant = "default"
    btn._scIsHelpBtn = true
    btn._scLiteHelpBtn = true
    btn:SetHitRectInsets(-2, -2, -2, -2)

    local aura = btn:CreateTexture(nil, "BACKGROUND", nil, -4)
    aura:SetSize(sz + 6, sz + 6)
    aura:SetPoint("CENTER", btn, "CENTER", 0, 0)
    aura:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\toast-glow")
    aura:SetVertexColor(0.96, 0.78, 0.28, 0.06)
    btn._scHelpAura = aura
    btn._scHelpPhase = ((sz * 0.37) + (#tostring(title or "") * 0.53)) % (math.pi * 2)

    self:ConfigureIconButton(btn, sz, sz, "Interface\\Icons\\INV_Misc_QuestionMark", {
        size = math.max(12, sz - 3),
        color = { 0.94, 0.90, 0.80 },
    })
    SyncHelpButtonVisual(btn, self:GetPalette(), false)
    btn._scHelpTitle = title
    btn._scHelpWhat = whatText
    btn._scHelpHow = howText
    btn._scHelpOpts = opts
    if opts and opts.target ~= nil then
        btn._scGuideTarget = opts.target
    end
    local anc = parent
    for _ = 1, 6 do
        if not anc or anc == UIParent then break end
        if anc.GetObjectType and anc:GetObjectType() == "ScrollFrame" then
            btn._scScrollViewport = anc
            break
        end
        anc = anc.GetParent and anc:GetParent() or nil
    end

    btn:HookScript("OnShow", HelpBtn_OnShow)
    btn:HookScript("OnHide", HelpBtn_OnHide)
    if btn:IsVisible() then
        SyncHelpButtonPulseDriver(btn, true)
    end

    btn:HookScript("OnEnter", HelpBtn_OnEnter)
    btn:HookScript("OnLeave", HelpBtn_OnLeave)
    btn:SetScript("OnClick", HelpBtn_OnClick)
    btn.RefreshTheme = function(selfBtn)
        Theme:StyleButton(selfBtn, "default")
    end
    allHelpButtons[btn] = true
    if not helpThemeListenerRegistered then
        helpThemeListenerRegistered = true
        self:RegisterListener(HelpBtn_OnThemeChanged)
    end
    return btn
end

function Theme:SetHelpButtonInfo(btn, title, whatText, howText, opts)
    if not btn then return end
    btn._scHelpTitle = title
    btn._scHelpWhat = whatText
    btn._scHelpHow = howText
    btn._scHelpOpts = opts
    if opts and opts.target ~= nil then
        btn._scGuideTarget = opts.target
    end
    local anc = btn.GetParent and btn:GetParent() or nil
    for _ = 1, 6 do
        if not anc or anc == UIParent then break end
        if anc.GetObjectType and anc:GetObjectType() == "ScrollFrame" then
            btn._scScrollViewport = anc
            break
        end
        anc = anc.GetParent and anc:GetParent() or nil
    end
end

--- Display a copyable GitHub Releases URL & Windows updater popup (Blizzard HTTP-sandbox safe).
function Theme:ShowUpdatePopup(localVer, remoteVer, url)
    local releaseUrl = url or ns.RELEASE_URL or "https://github.com/raphaelredes/SocialCentral-Releases/releases/latest"
    local psCmd = "powershell -NoProfile -ExecutionPolicy Bypass -File update-socialcentral.ps1"

    if not updatePopup then
        local m = CreateFrame("Frame", "SocialCentralUpdatePopup", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(470, 225)
        m._scBlizzHeaderH = 34
        m:SetPoint("CENTER")
        self:PrepareTopOverlayModal(m, 865)
        self:MakeMovable(m, { key = "updatePopup" })
        table.insert(UISpecialFrames, "SocialCentralUpdatePopup")

        m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        m.title:SetPoint("TOPLEFT", 16, -14)
        m.title:SetPoint("TOPRIGHT", -36, -14)
        m.title:SetJustifyH("LEFT")

        local topCloseBtn = self:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.input then m.input:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.desc = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        m.desc:SetPoint("TOPLEFT", 16, -42)
        m.desc:SetPoint("TOPRIGHT", -16, -42)
        m.desc:SetJustifyH("LEFT")
        m.desc:SetWordWrap(true)

        m.input = self:CreateEditBox(m, { height = 24 })
        m.input:SetPoint("TOPLEFT", 16, -112)
        m.input:SetPoint("TOPRIGHT", -16, -112)
        m.input:SetScript("OnEscapePressed", function() m:Hide() end)

        m.hint = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        m.hint:SetPoint("TOPLEFT", 16, -146)
        m.hint:SetPoint("TOPRIGHT", -16, -146)
        m.hint:SetJustifyH("LEFT")
        m.hint:SetText(L["Press Ctrl+C to copy the link or Windows updater command."])

        m.btnUrl = self:CreateButton(m, 130, 24, L["GitHub Releases"], "default")
        self:AutoFitButton(m.btnUrl, 124, 20)
        m.btnUrl:SetPoint("BOTTOMLEFT", 16, 14)

        m.btnCmd = self:CreateButton(m, 165, 24, L["Updater Script"], "default")
        self:AutoFitButton(m.btnCmd, 150, 20)
        m.btnCmd:SetPoint("LEFT", m.btnUrl, "RIGHT", 8, 0)

        m.btnClose = self:CreateButton(m, 92, 24, L["Close"], "primary")
        self:AutoFitButton(m.btnClose, 88, 20)
        m.btnClose:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnClose:SetScript("OnClick", function() m:Hide() end)

        self:RegisterListener(function()
            if m:IsShown() then
                local p = self:GetPalette()
                self:ApplyBackdrop(m, "window", p)
                if m.title and p.textGold then
                    m.title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
                end
                self:StyleButton(m.topCloseBtn, "default")
                self:StyleButton(m.btnUrl, "default")
                self:StyleButton(m.btnCmd, "default")
                self:StyleButton(m.btnClose, "primary")
            end
        end)

        updatePopup = m
    end

    self:PrepareTopOverlayModal(updatePopup, 865)
    local upPal = self:GetPalette()
    self:ApplyBackdrop(updatePopup, "window", upPal)
    if updatePopup.title and upPal.textGold then
        updatePopup.title:SetTextColor(upPal.textGold[1], upPal.textGold[2], upPal.textGold[3])
    end
    self:StyleButton(updatePopup.topCloseBtn, "default")
    self:StyleButton(updatePopup.btnUrl, "default")
    self:StyleButton(updatePopup.btnCmd, "default")
    self:StyleButton(updatePopup.btnClose, "primary")

    updatePopup.title:SetText(L["SocialCentral Update & GitHub"])
    local hasNewer = remoteVer and ns.Compat and ns.Compat.CompareSemVer(remoteVer, localVer or "0.0.0") > 0
    if hasNewer then
        updatePopup.desc:SetText(
            "|cff4ade80" .. L["Newer version detected in-game:"] .. " v" .. remoteVer .. "|r  (" .. L["Installed:"] .. " v" .. (localVer or ns.version or "0.0.0") .. ")\n\n" ..
            L["WoW addons cannot open websites or download files directly inside the game. Copy the public GitHub Releases URL or run the Windows updater script."]
        )
    else
        updatePopup.desc:SetText(
            L["Installed:"] .. " v" .. (localVer or ns.version or "0.0.0") .. "\n\n" ..
            L["Copy the public GitHub Releases URL below to check for newer releases or download updates with the Windows updater script."]
        )
    end

    local function SelectValue(val)
        updatePopup.input:SetText(val)
        updatePopup.input:SetFocus()
        updatePopup.input:HighlightText()
    end

    updatePopup.btnUrl:SetScript("OnClick", function() SelectValue(releaseUrl) end)
    updatePopup.btnCmd:SetScript("OnClick", function() SelectValue(psCmd) end)
    updatePopup:Show()
    if updatePopup.Raise then updatePopup:Raise() end
    SelectValue(releaseUrl)
end

local reloadPopup

--- Prompt the user with a safe, hardware-click Reload UI confirmation after changing language.
function Theme:ShowReloadPrompt(langLabel)
    if not reloadPopup then
        local m = CreateFrame("Frame", "SocialCentralReloadPopup", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(410, 160)
        m._scBlizzHeaderH = 34
        m:SetPoint("CENTER")
        self:PrepareTopOverlayModal(m, 870)
        self:MakeMovable(m, { key = "reloadPopup" })
        table.insert(UISpecialFrames, "SocialCentralReloadPopup")

        m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        m.title:SetPoint("TOPLEFT", 16, -14)
        m.title:SetPoint("TOPRIGHT", -36, -14)
        m.title:SetJustifyH("LEFT")

        local topCloseBtn = self:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.desc = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        m.desc:SetPoint("TOPLEFT", 16, -42)
        m.desc:SetPoint("BOTTOMRIGHT", -16, 48)
        m.desc:SetJustifyH("LEFT")
        m.desc:SetJustifyV("TOP")
        m.desc:SetWordWrap(true)

        m.btnLater = self:CreateButton(m, 98, 24, L["Later"], "default")
        self:AutoFitButton(m.btnLater, 88, 20)
        m.btnLater:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnLater:SetScript("OnClick", function() m:Hide() end)

        m.btnReload = self:CreateButton(m, 130, 24, L["Reload UI"], "primary")
        self:AutoFitButton(m.btnReload, 118, 20)
        m.btnReload:SetPoint("RIGHT", m.btnLater, "LEFT", -8, 0)
        m.btnReload:SetScript("OnClick", function()
            if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
                ns:Print(L["In Combat"])
                return
            end
            if ReloadUI then
                ReloadUI()
            elseif C_UI and C_UI.Reload then
                C_UI.Reload()
            end
        end)

        self:RegisterListener(function()
            if m:IsShown() then
                local p = self:GetPalette()
                self:ApplyBackdrop(m, "window", p)
                if m.title and p.textGold then
                    m.title:SetTextColor(p.textGold[1], p.textGold[2], p.textGold[3])
                end
                self:StyleButton(m.topCloseBtn, "default")
                self:StyleButton(m.btnLater, "default")
                self:StyleButton(m.btnReload, "primary")
            end
        end)

        reloadPopup = m
    end

    self:PrepareTopOverlayModal(reloadPopup, 870)
    local rlPal = self:GetPalette()
    self:ApplyBackdrop(reloadPopup, "window", rlPal)
    if reloadPopup.title and rlPal.textGold then
        reloadPopup.title:SetTextColor(rlPal.textGold[1], rlPal.textGold[2], rlPal.textGold[3])
    end
    self:StyleButton(reloadPopup.topCloseBtn, "default")
    self:StyleButton(reloadPopup.btnLater, "default")
    self:StyleButton(reloadPopup.btnReload, "primary")
    reloadPopup.title:SetText(L["Language Changed"])
    reloadPopup.desc:SetText(L["Language saved as %s. Reload UI now to apply the new language across all SocialCentral panels?"]:format(langLabel or "Auto"))
    reloadPopup:Show()
    if reloadPopup.Raise then reloadPopup:Raise() end
end

local welcomeSetupPopup

local WELCOME_FEATURE_ITEMS = {
    {
        id = "chat_sc",
        titleKey = "SC Chat (Quick Reply & Conversations)",
        descKey = "Replaces official chat with quick tabs, whispers & mentions.",
        defaultOn = true,
        getter = function(s)
            local official = (ns.Compat and ns.Compat.HasChosenChatUiMode and ns.Compat.HasChosenChatUiMode() and ns.Compat.IsOfficialChatMode and ns.Compat.IsOfficialChatMode()) == true
            return (not official) and (not s or s.moduleChatEnabled ~= false)
        end,
    },
    {
        id = "chat_official",
        titleKey = "Official Chat Enhancements",
        descKey = "Short channel names, player tags, history, links & Copy Chat.",
        defaultOn = true,
        getter = function(s) return not s or s.embedOfficialChat ~= false end,
    },
    {
        id = "msg_preview",
        titleKey = "Minimap Message Previews",
        descKey = "Compact pop-out capsules for new whispers and private rooms.",
        defaultOn = true,
        getter = function(s) return not s or s.msgPreviewEnabled ~= false end,
    },
    {
        id = "chat_antispam",
        titleKey = "Public Chat Anti-Spam Shield",
        descKey = "Hides repeated ads, carry spam & boost sellers in public chat.",
        defaultOn = false,
        getter = function(s) return s ~= nil and s.chatAntiSpamEnabled == true end,
    },
    {
        id = "social_watch",
        titleKey = "Social, Watchlist (/who) & Nearby (O)",
        descKey = "Friends directory, player notes, alerts & nearby list.",
        defaultOn = true,
        getter = function(s)
            return (not s or s.embedSocialWindow ~= false)
                and (not s or s.moduleWatchlistEnabled ~= false)
        end,
    },
    {
        id = "lfg_group",
        titleKey = "Group Finder & Dungeon Log (I)",
        descKey = "Guild/Ally/Global LFG feed and dungeon & raid run log.",
        defaultOn = true,
        getter = function(s)
            return (not s or s.embedLfgWindow ~= false)
                and (not s or s.moduleGroupEnabled ~= false)
        end,
    },
    {
        id = "loot_roll",
        titleKey = "Group Loot Roll & /roll Helper",
        descKey = "Need/Greed card with item stats, class fit & BoP safety.",
        defaultOn = false,
        getter = function(s) return s ~= nil and s.lootRollHelperEnabled == true end,
    },
    {
        id = "guild_hub",
        titleKey = "Guild Hub & Alliance Diplomacy (J)",
        descKey = "Guild events, professions, allied chat & roster tools.",
        defaultOn = true,
        getter = function(s) return not s or s.embedGuildWindow ~= false end,
    },
    {
        id = "alts_vault",
        titleKey = "My Alts, Vault & Mail Picker (C)",
        descKey = "Alt gold/bags/bank inventory, recipes & mail selector.",
        defaultOn = true,
        getter = function(s) return not s or s.embedCharacterWindow ~= false end,
    },
    {
        id = "radar",
        titleKey = "Screen Target Radar",
        descKey = "Alerts for enemies, allies, friends & watchlist targets nearby.",
        defaultOn = true,
        getter = function(s) return not s or s.spotterEnabled ~= false end,
    },
    {
        id = "gather",
        titleKey = "Collectibles Highlight (Herbs & Ore)",
        descKey = "Highlights nearby herbs, ore veins, fish & treasures.",
        defaultOn = false,
        getter = function(s) return s ~= nil and s.gatherHighlightEnabled == true end,
    },
    {
        id = "quickbar",
        titleKey = "Quick Access Bar",
        descKey = "Movable 1-click bar for Quick Reply, Radar, DND & shortcuts.",
        defaultOn = true,
        getter = function(s) return not s or s.quickBarEnabled ~= false end,
    },
    {
        id = "flight_times",
        titleKey = "Flight Map Times & Countdown Bar",
        descKey = "Flight duration tooltips and live arrival bar while flying.",
        defaultOn = true,
        getter = function(s)
            return (not s or s.flightMapTimesEnabled ~= false)
                or (not s or s.flightTimerBarEnabled ~= false)
        end,
    },
    {
        id = "tooltips",
        titleKey = "Enhanced Item & Player Tooltips",
        descKey = "Alt stock counts, crafter hints & saved player notes on hover.",
        defaultOn = true,
        getter = function(s)
            return (not s or s.tooltipItemAlts ~= false)
                and (not s or s.tooltipPlayerNotes ~= false)
        end,
    },
    {
        id = "keeptracking",
        titleKey = "Keep Tracking Auto-Reapply",
        descKey = "Keeps your selected minimap tracking spell active after login or zone changes.",
        defaultOn = true,
        getter = function(s) return not s or s.keepTrackingEnabled ~= false end,
    },
    {
        id = "skillcombo",
        titleKey = "Skill Combiner & Combo Bar",
        descKey = "Smart multi-ability combiner, floating combo bar & bar badges.",
        defaultOn = true,
        getter = function(s) return not s or s.skillComboEnabled ~= false end,
    },
    {
        id = "talentguide",
        titleKey = "Chromie Talent Guide",
        descKey = "Recommended talent suggestions & highlight inside the Talents window.",
        defaultOn = true,
        getter = function(s) return not s or s.talentGuideEnabled ~= false end,
    },
}

--- Return true when first-load Welcome Setup modal still needs to finish before other onboarding prompts open.
function Theme:IsWelcomeSetupPending()
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return false
    end
    local done = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("welcomeMenuShown"))
        or (ns.db and ns.db.settings and ns.db.settings.welcomeMenuShown == true)
    return not done
end

--- Return true whenever Welcome Setup or Visual Theme Picker is actively blocking secondary tutorials.
function Theme:IsFirstLoadOnboardingActive()
    if welcomeSetupPopup and welcomeSetupPopup:IsShown() then
        return true
    end
    if self:IsWelcomeSetupPending() then
        return true
    end
    if _G.SocialCentralThemePicker and _G.SocialCentralThemePicker:IsShown() then
        return true
    end
    return false
end

--- Run serialized first-load onboarding cleanly (Features Welcome Menu first, then Visual Theme Picker if needed).
function Theme:RunFirstLoadOnboarding()
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        if ns.RunAfterCombat then
            ns:RunAfterCombat("first_load_onboarding", function()
                Theme:RunFirstLoadOnboarding()
            end, false)
        end
        return
    end
    if self:IsWelcomeSetupPending() then
        self:ShowWelcomeSetupMenu(true)
        return
    end
    if not ((ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("themeChosen")) or (ns.db and ns.db.settings and ns.db.settings.themeChosen == true)) then
        self:ShowThemeWelcomePicker()
    end
end

local function MarkWelcomeSetupDone()
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("welcomeMenuShown", true)
    end
    if ns.db and ns.db.settings then
        ns.db.settings.welcomeMenuShown = true
    end
    if SocialCentralDB and type(SocialCentralDB.settings) == "table" then
        SocialCentralDB.settings.welcomeMenuShown = true
    end
    if SocialCentralCharDB and type(SocialCentralCharDB.settings) == "table" then
        SocialCentralCharDB.settings.welcomeMenuShown = true
    end
end

local function ContinueOnboardingAfterWelcome(fromFirstLoad)
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
    if inCombat then
        if ns.RunAfterCombat then
            ns:RunAfterCombat("post_welcome_onboarding", function()
                ContinueOnboardingAfterWelcome(fromFirstLoad)
            end, false)
        end
        return
    end
    if not ((ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("themeChosen")) or (ns.db and ns.db.settings and ns.db.settings.themeChosen == true)) then
        Theme:ShowThemeWelcomePicker()
        return
    end
    if ns.Minimap and ns.Minimap.MaybeShowChatModePrompt then
        ns.Minimap:MaybeShowChatModePrompt()
    end
    if fromFirstLoad and ns.QuickReply and ns.QuickReply.SyncInstanceAutoMode then
        ns.QuickReply:SyncInstanceAutoMode(true)
    end
    if Theme.FlushPendingNpcGuides then
        Theme:FlushPendingNpcGuides(0.9)
    end
    if not (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
        and ns.Chat and ns.Chat._pendingOtherAddonPrompt
        and ns.QuickReply and ns.QuickReply.MaybeShowOtherAddonChatIntervention
        and C_Timer and C_Timer.After
    then
        C_Timer.After(1.1, function()
            if ns.QuickReply and ns.QuickReply.MaybeShowOtherAddonChatIntervention then
                ns.QuickReply:MaybeShowOtherAddonChatIntervention()
            end
        end)
    end
end

local function ApplyWelcomeSelections(draftMap)
    local s = ns.db and ns.db.settings
    if not s or type(draftMap) ~= "table" then
        return
    end
    local function pick(id, defVal)
        if draftMap[id] ~= nil then
            return draftMap[id] == true
        end
        return defVal == true
    end

    local wantAddonChat = pick("chat_sc", true)
    s.moduleChatEnabled = wantAddonChat
    s.chatUiMode = wantAddonChat and "addon" or "official"
    s.embedOfficialChat = pick("chat_official", true)
    s.msgPreviewEnabled = pick("msg_preview", true)
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("msgPreviewPromptAnswered", true)
    end
    s.msgPreviewPromptAnswered = true
    s.chatAntiSpamEnabled = pick("chat_antispam", false)

    local socialOn = pick("social_watch", true)
    s.embedSocialWindow = socialOn
    s.moduleWatchlistEnabled = socialOn
    s.moduleNearbyEnabled = socialOn

    local lfgOn = pick("lfg_group", true)
    s.embedLfgWindow = lfgOn
    s.moduleGroupEnabled = lfgOn
    s.dungeonRunLogEnabled = lfgOn

    local lootOn = pick("loot_roll", false)
    if ns.LootRoll and ns.LootRoll.SetEnabledFromPrompt then
        ns.LootRoll:SetEnabledFromPrompt(lootOn, s.lootRollHideOfficial ~= false)
    else
        s.lootRollHelperEnabled = lootOn
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown("lootRollPromptAnswered", true)
        end
        s.lootRollPromptAnswered = true
    end
    if ns.LootRollUI and ns.LootRollUI.SyncResultsButton then
        ns.LootRollUI:SyncResultsButton()
    end

    s.embedGuildWindow = pick("guild_hub", true)

    local altsOn = pick("alts_vault", true)
    s.embedCharacterWindow = altsOn
    s.embedProfessionWindow = altsOn
    s.embedMailPicker = altsOn

    s.spotterEnabled = pick("radar", true)

    local gatherOn = pick("gather", false)
    if ns.GatherHighlight and ns.GatherHighlight.SetEnabled then
        ns.GatherHighlight:SetEnabled(gatherOn, true)
    else
        s.gatherHighlightEnabled = gatherOn
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown("gatherHighlightPromptAnswered", true)
        end
        s.gatherHighlightPromptAnswered = true
    end
    if ns.GatherHighlightUI and ns.GatherHighlightUI.SyncToggleButton then
        ns.GatherHighlightUI:SyncToggleButton()
    end

    local qbOn = pick("quickbar", true)
    if ns.QuickBar and ns.QuickBar.SetEnabled then
        ns.QuickBar:SetEnabled(qbOn)
    else
        s.quickBarEnabled = qbOn
    end

    local flightOn = pick("flight_times", true)
    s.flightMapTimesEnabled = flightOn
    s.flightTimerBarEnabled = flightOn
    if ns.FlightTimes and ns.FlightTimes.RefreshTimerVisibility then
        ns.FlightTimes:RefreshTimerVisibility()
    end

    local tipOn = pick("tooltips", true)
    s.tooltipItemAlts = tipOn
    s.tooltipRecipeAlts = tipOn
    s.tooltipPlayerNotes = tipOn
    s.tooltipSocialHistory = tipOn

    local keepTrackOn = pick("keeptracking", true)
    s.keepTrackingEnabled = keepTrackOn
    if ns.KeepTracking and ns.KeepTracking.Evaluate then
        pcall(ns.KeepTracking.Evaluate, ns.KeepTracking)
    end

    local comboOn = pick("skillcombo", true)
    s.skillComboEnabled = comboOn
    s.skillComboBarEnabled = comboOn
    s.skillComboShowActionBarBadges = comboOn
    if ns.SkillComboUI and ns.SkillComboUI.SyncAll then
        pcall(ns.SkillComboUI.SyncAll, ns.SkillComboUI)
    end

    local talentOn = pick("talentguide", true)
    s.talentGuideEnabled = talentOn
    if ns.TalentGuideUI and ns.TalentGuideUI.RefreshOfficialWindow then
        pcall(ns.TalentGuideUI.RefreshOfficialWindow, ns.TalentGuideUI)
    end

    if ns.Minimap and ns.Minimap.SetChatUiMode then
        ns.Minimap:SetChatUiMode(wantAddonChat and "addon" or "official", true, { skipDesignPrompt = true })
    elseif ns.Minimap and ns.Minimap.ApplyExclusiveChatMode then
        ns.Minimap:ApplyExclusiveChatMode()
    end
    if ns.Clan and ns.Clan.SyncOfficialLfgEvents then
        ns.Clan:SyncOfficialLfgEvents()
    end
    for _, ev in ipairs({
        "SETTINGS_UPDATED",
        "CHAT_UPDATED",
        "CLAN_UPDATED",
        "WATCHLIST_UPDATED",
        "NEARBY_UPDATED",
        "GROUP_UPDATED",
        "ALTS_UPDATED",
        "SOCIAL_UPDATED",
        "LOOT_ROLL_UPDATED",
    }) do
        ns:Emit(ev)
    end
    if ns.Minimap and ns.Minimap.Update then ns.Minimap:Update() end
    if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
    if ns.UI and ns.UI.QueueRefresh then ns.UI:QueueRefresh(true) end
end

--- Show the concise First-Load Welcome Feature Checklist allowing users to toggle core features immediately.
function Theme:ShowWelcomeSetupMenu(fromFirstLoad)
    local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight())
        or (GetScreenHeight and GetScreenHeight())
        or 768
    local modalW = 620
    local modalH = math.min(620, math.max(390, math.floor(screenH - 110)))

    if not welcomeSetupPopup then
        local m = CreateFrame("Frame", "SocialCentralWelcomeMenu", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(modalW, modalH)
        m:SetPoint("CENTER")
        m._scBlizzHeaderH = 38
        local solidBg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        solidBg:SetAllPoints()
        solidBg:SetTexture(WHITE8X8)
        solidBg:SetVertexColor(0.08, 0.08, 0.08, 1.0)
        m._solidOpaqueBg = solidBg
        self:PrepareTopOverlayModal(m, 885)
        table.insert(UISpecialFrames, "SocialCentralWelcomeMenu")

        local hdr = CreateFrame("Frame", nil, m)
        hdr:SetPoint("TOPLEFT", 16, -12)
        hdr:SetPoint("TOPRIGHT", -14, -12)
        hdr:SetHeight(24)
        m.hdr = hdr

        local hIco = hdr:CreateTexture(nil, "ARTWORK")
        hIco:SetSize(18, 18)
        hIco:SetPoint("LEFT", hdr, "LEFT", 0, 0)
        hIco:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\icon")

        local closeBtn = self:CreateCloseButton(hdr, { size = 22 })
        closeBtn:SetPoint("RIGHT", hdr, "RIGHT", 2, 0)
        m.closeBtn = closeBtn

        local helpBtn = self:CreateHelpButton(
            hdr,
            L["Help: Initial Setup"],
            L["Lets you quickly enable or disable each main SocialCentral feature the first time you load the addon, or choose 'Leave Disabled' to keep everything off in-game."],
            L["Check or uncheck any feature, then click 'Save & Start' — or click 'Leave Disabled' to hide all SocialCentral UI untouched. Everything remains changeable anytime via /sc or Esc -> Options -> AddOns -> SocialCentral."],
            20,
            { target = m }
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
        m.helpBtn = helpBtn

        local title = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("LEFT", hIco, "RIGHT", 8, 0)
        title:SetPoint("RIGHT", helpBtn, "LEFT", -8, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Welcome to SocialCentral"])
        m.title = title

        self:MakeMovable(m, { key = "welcomeMenu", handles = { hdr, m }, skipAutoRestore = true })

        local sub = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, -6)
        sub:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        sub:SetJustifyH("LEFT")
        sub:SetWordWrap(true)
        sub:SetText(L["Choose which features you want active. You can change any option anytime in Settings."])
        m.sub = sub
        m._sub = sub

        local utilBar = CreateFrame("Frame", nil, m)
        utilBar:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -8)
        utilBar:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        utilBar:SetHeight(24)

        local countLbl = utilBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        countLbl:SetPoint("LEFT", utilBar, "LEFT", 2, 0)
        countLbl:SetJustifyH("LEFT")
        m.countLbl = countLbl

        local recBtn = self:CreateButton(utilBar, 114, 20, L["Recommended"], "default")
        self:AutoFitButton(recBtn, 96, 16, 160)
        recBtn:SetPoint("RIGHT", utilBar, "RIGHT", 0, 0)
        m.recBtn = recBtn

        local allBtn = self:CreateButton(utilBar, 96, 20, L["Enable All"], "default")
        self:AutoFitButton(allBtn, 84, 16, 148)
        allBtn:SetPoint("RIGHT", recBtn, "LEFT", -6, 0)
        m.allBtn = allBtn

        m._draftState = {}

        local function RefreshSummaryCount()
            local onCnt = 0
            for _, spec in ipairs(WELCOME_FEATURE_ITEMS) do
                if m._draftState[spec.id] then
                    onCnt = onCnt + 1
                end
            end
            countLbl:SetText((onCnt == 1)
                and string.format(L["1 of %d active"], #WELCOME_FEATURE_ITEMS)
                or string.format(L["%d of %d active"], onCnt, #WELCOME_FEATURE_ITEMS))
        end

        local list = self:CreateScrollList(m, 38, function(vp)
            local row = CreateFrame("Button", nil, vp, "BackdropTemplate")
            row:EnableMouse(true)
            row:RegisterForClicks("LeftButtonUp")

            local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
            cb:SetSize(22, 22)
            cb:SetPoint("LEFT", row, "LEFT", 8, 0)
            row.cb = cb

            local hoverTex = row:CreateTexture(nil, "ARTWORK", nil, 1)
            hoverTex:SetAllPoints(row)
            hoverTex:SetColorTexture(1, 0.94, 0.78, 0.08)
            hoverTex:Hide()
            row._scHoverTex = hoverTex

            local tFs = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            tFs:SetPoint("TOPLEFT", row, "TOPLEFT", 38, -5)
            tFs:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -5)
            tFs:SetJustifyH("LEFT")
            tFs:SetWordWrap(false)
            row.titleFs = tFs

            local dFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            dFs:SetPoint("TOPLEFT", row, "TOPLEFT", 38, -21)
            dFs:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 4)
            dFs:SetJustifyH("LEFT")
            dFs:SetWordWrap(false)
            row.descFs = dFs

            local function ToggleItem()
                local item = row._itemSpec
                if not item then return end
                m._draftState[item.id] = not (m._draftState[item.id] == true)
                RefreshSummaryCount()
                m.list:Render()
            end

            local function SyncRowHover()
                local isOver = (row.IsMouseOver and row:IsMouseOver()) or (cb.IsMouseOver and cb:IsMouseOver())
                hoverTex:SetShown(isOver == true)
            end

            row:SetScript("OnClick", ToggleItem)
            cb:SetScript("OnClick", ToggleItem)
            row:SetScript("OnEnter", SyncRowHover)
            row:SetScript("OnLeave", SyncRowHover)
            cb:HookScript("OnEnter", SyncRowHover)
            cb:HookScript("OnLeave", SyncRowHover)
            return row
        end, function(row, item, dataIdx, p)
            row._itemSpec = item
            row._dataIdx = dataIdx
            if row._scHoverTex then
                local isOver = (row.IsMouseOver and row:IsMouseOver()) or (row.cb and row.cb.IsMouseOver and row.cb:IsMouseOver())
                row._scHoverTex:SetShown(isOver == true)
            end
            local active = (m._draftState[item.id] == true)
            row.cb:SetChecked(active)
            Theme:StyleCheckbox(row.cb)
            row.titleFs:SetText(L[item.titleKey] or item.titleKey)
            row.descFs:SetText(L[item.descKey] or item.descKey)
            if active then
                local tx = (p and p.text) or { 0.94, 0.96, 0.99 }
                local mu = (p and p.textMuted) or { 0.72, 0.76, 0.82 }
                row.titleFs:SetTextColor(tx[1], tx[2], tx[3])
                row.descFs:SetTextColor(mu[1], mu[2], mu[3])
            else
                local dm = (p and p.textDim) or { 0.48, 0.52, 0.58 }
                row.titleFs:SetTextColor(dm[1], dm[2], dm[3])
                row.descFs:SetTextColor(dm[1] * 0.88, dm[2] * 0.88, dm[3] * 0.88)
            end
        end)
        m.list = list
        list.container:SetPoint("TOPLEFT", utilBar, "BOTTOMLEFT", 0, -6)
        list.container:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 48)

        local footSep = m:CreateTexture(nil, "ARTWORK")
        footSep:SetHeight(1)
        footSep:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 42)
        footSep:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 42)
        m.footSep = footSep

        local keepBtn = self:CreateButton(m, 140, 24, L["Keep Defaults"], "default")
        self:AutoFitButton(keepBtn, 118, 16, 195)
        keepBtn:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 12)
        m.keepBtn = keepBtn

        local disableAllBtn = self:CreateButton(m, 152, 24, L["Leave Disabled"], "default")
        self:AutoFitButton(disableAllBtn, 124, 16, 200)
        disableAllBtn:SetPoint("BOTTOM", m, "BOTTOM", -6, 12)
        m.disableAllBtn = disableAllBtn

        local saveBtn = self:CreateButton(m, 160, 24, L["Save & Start"], "primary")
        self:AutoFitButton(saveBtn, 134, 16, 205)
        saveBtn:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 12)
        m.saveBtn = saveBtn

        allBtn:SetScript("OnClick", function()
            for _, spec in ipairs(WELCOME_FEATURE_ITEMS) do
                m._draftState[spec.id] = true
            end
            RefreshSummaryCount()
            m.list:Render()
        end)

        recBtn:SetScript("OnClick", function()
            for _, spec in ipairs(WELCOME_FEATURE_ITEMS) do
                m._draftState[spec.id] = (spec.defaultOn == true)
            end
            RefreshSummaryCount()
            m.list:Render()
        end)

        local function FinishWelcome(saveSelection)
            m._handledChoice = true
            MarkWelcomeSetupDone()
            if saveSelection then
                ApplyWelcomeSelections(m._draftState)
            end
            m:Hide()
            local nextFromFirst = m._fromFirstLoad == true
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, function()
                    ContinueOnboardingAfterWelcome(nextFromFirst)
                end)
            else
                ContinueOnboardingAfterWelcome(nextFromFirst)
            end
        end

        disableAllBtn:SetScript("OnClick", function()
            m._handledChoice = true
            MarkWelcomeSetupDone()
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown("themeChosen", true)
            end
            if ns.db and ns.db.settings then
                ns.db.settings.themeChosen = true
            end
            m:Hide()
            if ns.Compat and ns.Compat.SetAddonEnabled then
                ns.Compat.SetAddonEnabled(false)
            elseif ns.db and ns.db.settings then
                ns.db.settings.addonEnabled = false
            end
            if ns.Print then
                ns._allowPrintWhileDisabled = true
                ns:Print("|cffff9b3d%s|r", L["SocialCentral disabled inside the game. Official windows and chat are untouched. Type /sc on or use Esc -> Options -> AddOns -> SocialCentral anytime to re-enable."])
                ns._allowPrintWhileDisabled = nil
            end
        end)

        saveBtn:SetScript("OnClick", function()
            FinishWelcome(true)
        end)
        keepBtn:SetScript("OnClick", function()
            FinishWelcome(false)
        end)
        closeBtn:SetScript("OnClick", function()
            FinishWelcome(false)
        end)
        m:HookScript("OnHide", function()
            if not m._handledChoice then
                m._handledChoice = true
                MarkWelcomeSetupDone()
                local nextFromFirst = m._fromFirstLoad == true
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.05, function()
                        ContinueOnboardingAfterWelcome(nextFromFirst)
                    end)
                end
            end
        end)

        m.ResetAndSync = function(firstLoadFlag)
            m._fromFirstLoad = firstLoadFlag and true or false
            m._handledChoice = false
            local s = ns.db and ns.db.settings
            for _, spec in ipairs(WELCOME_FEATURE_ITEMS) do
                m._draftState[spec.id] = spec.getter(s) and true or false
            end
            RefreshSummaryCount()
            m.list:SetData(WELCOME_FEATURE_ITEMS, nil, true)
        end

        self:RegisterListener(function()
            if m:IsShown() then
                local p = Theme:GetPalette()
                if m._solidOpaqueBg and p and p.windowBg then
                    m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
                end
                Theme:ApplyBackdrop(m, "window", p)
                if m.title and p then
                    local tg = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
                    m.title:SetTextColor(tg[1], tg[2], tg[3])
                end
                if m.sub and p and p.textMuted then
                    m.sub:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
                end
                if m.countLbl and p then
                    local cm = p.textDim or p.textMuted or { 0.60, 0.64, 0.70 }
                    m.countLbl:SetTextColor(cm[1], cm[2], cm[3])
                end
                Theme:StyleButton(m.closeBtn, "default")
                Theme:StyleButton(m.allBtn, "default")
                Theme:StyleButton(m.recBtn, "default")
                Theme:StyleButton(m.keepBtn, "default")
                if m.disableAllBtn then Theme:StyleButton(m.disableAllBtn, "default") end
                Theme:StyleButton(m.saveBtn, "primary")
                if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
                local br = (p and p.surfaceBorder) or { 0.30, 0.36, 0.44, 0.5 }
                m.footSep:SetColorTexture(br[1], br[2], br[3], 0.42)
                m.list:RefreshTheme()
                m.list:Render()
            end
        end)

        welcomeSetupPopup = m
    end

    welcomeSetupPopup:SetSize(modalW, modalH)
    welcomeSetupPopup.ResetAndSync(fromFirstLoad)
    self:PrepareTopOverlayModal(welcomeSetupPopup, 885)
    local p = self:GetPalette()
    if welcomeSetupPopup._solidOpaqueBg and p and p.windowBg then
        welcomeSetupPopup._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
    end
    self:ApplyBackdrop(welcomeSetupPopup, "window", p)
    if welcomeSetupPopup.title and p then
        local tg = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        welcomeSetupPopup.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    if welcomeSetupPopup.sub and p and p.textMuted then
        welcomeSetupPopup.sub:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    if welcomeSetupPopup.countLbl and p then
        local cm = p.textDim or p.textMuted or { 0.60, 0.64, 0.70 }
        welcomeSetupPopup.countLbl:SetTextColor(cm[1], cm[2], cm[3])
    end
    self:StyleButton(welcomeSetupPopup.closeBtn, "default")
    self:StyleButton(welcomeSetupPopup.allBtn, "default")
    self:StyleButton(welcomeSetupPopup.recBtn, "default")
    self:StyleButton(welcomeSetupPopup.keepBtn, "default")
    if welcomeSetupPopup.disableAllBtn then self:StyleButton(welcomeSetupPopup.disableAllBtn, "default") end
    self:StyleButton(welcomeSetupPopup.saveBtn, "primary")
    if welcomeSetupPopup.helpBtn and welcomeSetupPopup.helpBtn.RefreshTheme then
        welcomeSetupPopup.helpBtn:RefreshTheme()
    end
    local br = (p and p.surfaceBorder) or { 0.30, 0.36, 0.44, 0.5 }
    welcomeSetupPopup.footSep:SetColorTexture(br[1], br[2], br[3], 0.42)
    welcomeSetupPopup.list:RefreshTheme()
    welcomeSetupPopup:ClearAllPoints()
    welcomeSetupPopup:SetPoint("CENTER")
    welcomeSetupPopup:Show()
    welcomeSetupPopup.list:Render()
    if welcomeSetupPopup.Raise then welcomeSetupPopup:Raise() end
end

local themeWelcomePopup

--- First-run & settings visual theme chooser showing live miniature previews for all 3 SocialCentral styles.
function Theme:ShowThemeWelcomePicker()
    if not themeWelcomePopup then
        local m = CreateFrame("Frame", "SocialCentralThemePicker", UIParent, "BackdropTemplate")
        m:Hide()
        m:SetSize(928, 480)
        m:SetPoint("CENTER")
        self:PrepareTopOverlayModal(m, 880)
        self:MakeMovable(m, { key = "themePicker" })
        table.insert(UISpecialFrames, "SocialCentralThemePicker")

        local closeBtn = self:CreateCloseButton(m, { size = 22 })
        closeBtn:SetPoint("TOPRIGHT", -10, -10)
        m.closeBtn = closeBtn

        m.helpBtn = self:CreateHelpButton(
            m,
            L["Help: Choose Visual Style"],
            L["Lets you pick between Blizzard Official (dark charcoal & bronze-gold), Classic Gold (warm obsidian-gold frames), and Modern Theme (high-contrast dark slate) for every SocialCentral window."],
            L["Click any of the three preview cards to apply that visual style right away, or switch themes anytime later in Settings."],
            20,
            { target = m }
        )
        m.helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)

        local function FinishChoice(chosenKey)
            if m._finishingChoice then
                return
            end
            m._finishingChoice = true
            local wasFirstRun = not ((ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("themeChosen")) or (ns.db and ns.db.settings and ns.db.settings.themeChosen == true))
            if ns.SetAccountTutorialShown then
                ns:SetAccountTutorialShown("themeChosen", true)
            end
            if ns.db and ns.db.settings then
                if chosenKey then
                    ns.db.settings.theme = chosenKey
                elseif not ns.db.settings.theme then
                    ns.db.settings.theme = "blizzard"
                end
                ns.db.settings.themeChosen = true
            end
            Theme:NotifyChanged()
            m:Hide()
            m._finishingChoice = false
            local settingsOpen = (_G.SettingsPanel and _G.SettingsPanel.IsShown and _G.SettingsPanel:IsShown())
                or (_G.InterfaceOptionsFrame and _G.InterfaceOptionsFrame.IsShown and _G.InterfaceOptionsFrame:IsShown())
            if wasFirstRun and not settingsOpen and ns.UI and ns.UI.Show then
                ns.UI:Show()
            end
            if wasFirstRun then
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.25, function()
                        if ns.Minimap and ns.Minimap.MaybeShowChatModePrompt then
                            ns.Minimap:MaybeShowChatModePrompt()
                        end
                        if ns.QuickReply and ns.QuickReply.SyncInstanceAutoMode then
                            ns.QuickReply:SyncInstanceAutoMode(true)
                        end
                        if Theme.FlushPendingNpcGuides then
                            Theme:FlushPendingNpcGuides(0.7)
                        end
                    end)
                else
                    if Theme.FlushPendingNpcGuides then
                        Theme:FlushPendingNpcGuides(0.7)
                    end
                end
            end
        end

        closeBtn:SetScript("OnClick", function()
            FinishChoice(nil)
        end)
        m:HookScript("OnHide", function()
            if not m._finishingChoice and (not ns.Compat or not ns.Compat.IsAddonEnabled or ns.Compat.IsAddonEnabled()) then
                FinishChoice(nil)
            end
        end)

        m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        m.title:SetPoint("TOPLEFT", 20, -16)
        m.title:SetPoint("TOPRIGHT", m.helpBtn, "LEFT", -8, 0)
        m.title:SetJustifyH("LEFT")
        m.title:SetWordWrap(false)
        m.title:SetText(L["Choose Your SocialCentral Design"])

        m.sub = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        m.sub:SetPoint("TOPLEFT", 20, -40)
        m.sub:SetPoint("TOPRIGHT", -20, -40)
        m.sub:SetJustifyH("LEFT")
        m.sub:SetWordWrap(true)
        m.sub:SetText(L["Select any of the three themes below as your visual style. You can switch anytime in Settings -> General & Tools."])

        local function BuildSampleCard(kind, xOffset)
            local isBlizzSample = (kind == "blizzard")
            local isNativeSample = (kind == "native")
            local card = CreateFrame("Frame", nil, m, "BackdropTemplate")
            card:SetSize(284, 366)
            card:SetPoint("TOPLEFT", m, "TOPLEFT", xOffset, -78)
            card:EnableMouse(true)
            card._themeKind = kind

            local cardBg = isBlizzSample and { 0.10, 0.09, 0.075, 1.0 }
                or (isNativeSample and { 0.12, 0.105, 0.085, 1.0 } or { 0.07, 0.08, 0.11, 1.0 })
            local baseBorder = isBlizzSample and { 0.62, 0.52, 0.28, 1.0 }
                or (isNativeSample and { 0.58, 0.48, 0.28, 1.0 } or { 0.24, 0.34, 0.46, 0.95 })
            local hoverBorder = isBlizzSample and { 1.0, 0.82, 0.22, 1.0 }
                or (isNativeSample and { 0.96, 0.78, 0.28, 1.0 } or { 0.35, 0.78, 1.0, 1.0 })
            card._baseBorder = baseBorder
            card._hoverBorder = hoverBorder
            card:SetBackdrop(BACKDROP_SPEC)
            card:SetBackdropColor(cardBg[1], cardBg[2], cardBg[3], cardBg[4])
            card:SetBackdropBorderColor(baseBorder[1], baseBorder[2], baseBorder[3], baseBorder[4])

            local sheen = card:CreateTexture(nil, "BACKGROUND", nil, -4)
            sheen:SetPoint("TOPLEFT", 1, -1)
            sheen:SetPoint("TOPRIGHT", -1, -1)
            sheen:SetHeight(62)
            ApplySafeGradient(sheen, "VERTICAL", 0, 0, 0, 0,
                hoverBorder[1] * 0.25 + 0.05, hoverBorder[2] * 0.25 + 0.05, hoverBorder[3] * 0.25 + 0.05, 0.22)

            local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            title:SetPoint("TOPLEFT", 14, -12)
            title:SetJustifyH("LEFT")
            title:SetWordWrap(false)
            if isBlizzSample then
                title:SetText(L["Blizzard Official"])
                title:SetTextColor(1.0, 0.82, 0.0)
            elseif isNativeSample then
                title:SetText(L["Classic Gold"])
                title:SetTextColor(0.96, 0.78, 0.28)
            else
                title:SetText(L["Modern Theme"])
                title:SetTextColor(0.38, 0.80, 1.0)
            end

            local badge = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            badge:SetPoint("TOPRIGHT", -14, -15)
            badge:SetJustifyH("RIGHT")
            card.badge = badge
            title:SetPoint("RIGHT", badge, "LEFT", -6, 0)

            local sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            sub:SetPoint("TOPLEFT", 14, -34)
            sub:SetPoint("TOPRIGHT", -14, -34)
            sub:SetJustifyH("LEFT")
            sub:SetWordWrap(false)
            sub:SetText(isBlizzSample and L["Default - Blizzard Portrait & Stone"]
                or (isNativeSample and L["Optional - Warm Obsidian & Gold"] or L["Optional - Sleek Dark Minimalist UI"]))
            sub:SetTextColor(0.84, 0.86, 0.90)

            -- Visual miniature preview
            local preview = CreateFrame("Frame", nil, card, "BackdropTemplate")
            preview:SetPoint("TOPLEFT", 12, -56)
            preview:SetPoint("TOPRIGHT", -12, -56)
            preview:SetHeight(196)

            if isBlizzSample then
                preview:SetBackdrop(BLIZZ_MODERN_WIN_BACKDROP)
                preview:SetBackdropColor(0.085, 0.08, 0.072, 1.0)
                preview:SetBackdropBorderColor(0.56, 0.48, 0.30, 1.0)
                preview._scNoBlizzHeader = true

                local pHdr = preview:CreateTexture(nil, "ARTWORK")
                pHdr:SetPoint("TOPLEFT", 1, -1)
                pHdr:SetPoint("TOPRIGHT", -1, -1)
                pHdr:SetHeight(24)
                if HasAtlas("groupfinder-Stat-StoneBG") then
                    pHdr:SetAtlas("groupfinder-Stat-StoneBG", false)
                else
                    pHdr:SetColorTexture(0.08, 0.07, 0.06, 1.0)
                end

                local port = preview:CreateTexture(nil, "OVERLAY")
                port:SetSize(24, 24)
                port:SetPoint("TOPLEFT", 5, -3)
                if SetPortraitToTexture then
                    pcall(SetPortraitToTexture, port, "Interface\\AddOns\\SocialCentral\\Media\\icon")
                else
                    port:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\icon")
                end
                local pRing = preview:CreateTexture(nil, "OVERLAY", nil, 3)
                pRing:SetSize(30, 30)
                pRing:SetPoint("CENTER", port, "CENTER", 0, 0)
                if HasAtlas("Artifacts-PerkRing-Final") then
                    pRing:SetAtlas("Artifacts-PerkRing-Final", false)
                elseif HasAtlas("common-ring-gold") then
                    pRing:SetAtlas("common-ring-gold", false)
                else
                    pRing:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
                    pRing:SetTexCoord(0.03, 0.84, 0.03, 0.84)
                end
                pRing:SetVertexColor(0.95, 0.84, 0.56, 1.0)

                local pTitle = preview:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                pTitle:SetPoint("LEFT", port, "RIGHT", 7, 0)
                pTitle:SetText("SocialCentral")
                pTitle:SetTextColor(1.0, 0.82, 0.0)

                local pClose = CreateFrame("Frame", nil, preview)
                pClose:SetSize(19, 19)
                pClose:SetPoint("TOPRIGHT", -4, -4)
                local pCloseTex = pClose:CreateTexture(nil, "ARTWORK")
                pCloseTex:SetAllPoints()
                pCloseTex:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
                pCloseTex:SetTexCoord(0.18, 0.82, 0.18, 0.82)

                local pTab1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pTab1:SetSize(58, 19)
                pTab1:SetPoint("TOPLEFT", 8, -31)
                if HasAtlas("uiframe-activetab-left") and HasAtlas("_uiframe-activetab-center") and HasAtlas("uiframe-activetab-right") then
                    local t1L = pTab1:CreateTexture(nil, "ARTWORK", nil, -1); t1L:SetPoint("TOPLEFT"); t1L:SetPoint("BOTTOMLEFT"); t1L:SetWidth(9); t1L:SetAtlas("uiframe-activetab-left", false); self:_FlipTexVertical(t1L)
                    local t1R = pTab1:CreateTexture(nil, "ARTWORK", nil, -1); t1R:SetPoint("TOPRIGHT"); t1R:SetPoint("BOTTOMRIGHT"); t1R:SetWidth(9); t1R:SetAtlas("uiframe-activetab-right", false); self:_FlipTexVertical(t1R)
                    local t1M = pTab1:CreateTexture(nil, "ARTWORK", nil, -1); t1M:SetPoint("TOPLEFT", t1L, "TOPRIGHT"); t1M:SetPoint("BOTTOMRIGHT", t1R, "BOTTOMLEFT"); t1M:SetAtlas("_uiframe-activetab-center", false); if t1M.SetHorizTile then t1M:SetHorizTile(false) end; if t1M.SetVertTile then t1M:SetVertTile(false) end; self:_FlipTexVertical(t1M)
                else
                    pTab1:SetBackdrop(BLIZZ_TAB_BACKDROP)
                    pTab1:SetBackdropColor(0.16, 0.135, 0.095, 1.0)
                    pTab1:SetBackdropBorderColor(0.90, 0.72, 0.28, 1.0)
                end
                local pTab1Txt = pTab1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pTab1Txt:SetPoint("CENTER")
                pTab1Txt:SetText(L["Social"])
                pTab1Txt:SetTextColor(1.0, 0.84, 0.0)

                local pTab2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pTab2:SetSize(56, 19)
                pTab2:SetPoint("LEFT", pTab1, "RIGHT", 3, 0)
                if HasAtlas("uiframe-tab-left") and HasAtlas("_uiframe-tab-center") and HasAtlas("uiframe-tab-right") then
                    local t2L = pTab2:CreateTexture(nil, "ARTWORK", nil, -1); t2L:SetPoint("TOPLEFT"); t2L:SetPoint("BOTTOMLEFT"); t2L:SetWidth(9); t2L:SetAtlas("uiframe-tab-left", false); self:_FlipTexVertical(t2L); t2L:SetVertexColor(0.78, 0.74, 0.68)
                    local t2R = pTab2:CreateTexture(nil, "ARTWORK", nil, -1); t2R:SetPoint("TOPRIGHT"); t2R:SetPoint("BOTTOMRIGHT"); t2R:SetWidth(9); t2R:SetAtlas("uiframe-tab-right", false); self:_FlipTexVertical(t2R); t2R:SetVertexColor(0.78, 0.74, 0.68)
                    local t2M = pTab2:CreateTexture(nil, "ARTWORK", nil, -1); t2M:SetPoint("TOPLEFT", t2L, "TOPRIGHT"); t2M:SetPoint("BOTTOMRIGHT", t2R, "BOTTOMLEFT"); t2M:SetAtlas("_uiframe-tab-center", false); if t2M.SetHorizTile then t2M:SetHorizTile(false) end; if t2M.SetVertTile then t2M:SetVertTile(false) end; self:_FlipTexVertical(t2M); t2M:SetVertexColor(0.68, 0.64, 0.58)
                else
                    pTab2:SetBackdrop(BLIZZ_TAB_BACKDROP)
                    pTab2:SetBackdropColor(0.075, 0.07, 0.075, 1.0)
                    pTab2:SetBackdropBorderColor(0.48, 0.39, 0.22, 1.0)
                end
                local pTab2Txt = pTab2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pTab2Txt:SetPoint("CENTER")
                pTab2Txt:SetText(L["Chat"])
                pTab2Txt:SetTextColor(0.84, 0.80, 0.72)

                local pWell = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pWell:SetPoint("TOPLEFT", 8, -50)
                pWell:SetPoint("BOTTOMRIGHT", -8, 32)
                pWell:SetBackdrop(BLIZZ_INPUT_BACKDROP)
                pWell:SetBackdropColor(0.048, 0.045, 0.042, 1.0)
                pWell:SetBackdropBorderColor(0.36, 0.30, 0.20, 1.0)
                if HasAtlas("common-insideframe") then
                    local pIns = pWell:CreateTexture(nil, "BORDER", nil, 3)
                    pIns:SetAllPoints()
                    pIns:SetAtlas("common-insideframe", false)
                    pIns:SetVertexColor(0.72, 0.65, 0.54, 0.48)
                end

                local r1 = CreateFrame("Frame", nil, pWell, "BackdropTemplate")
                r1:SetPoint("TOPLEFT", 5, -5)
                r1:SetPoint("TOPRIGHT", -14, -5)
                r1:SetHeight(32)
                r1:SetBackdrop(FLAT_BACKDROP_SPEC)
                r1:SetBackdropColor(0.30, 0.23, 0.08, 0.45)
                local d1 = r1:CreateTexture(nil, "OVERLAY")
                d1:SetSize(6, 6)
                d1:SetPoint("LEFT", 6, 4)
                d1:SetColorTexture(0.20, 0.90, 0.42, 1)
                local n1 = r1:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                n1:SetPoint("TOPLEFT", 16, -4)
                n1:SetText("Valkur Maul")
                n1:SetTextColor(1.0, 0.82, 0.0)
                local s1 = r1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                s1:SetPoint("BOTTOMLEFT", 16, 4)
                s1:SetText(L["Online"] .. " - Stormwind")
                s1:SetTextColor(0.84, 0.80, 0.72)

                local r2 = CreateFrame("Frame", nil, pWell, "BackdropTemplate")
                r2:SetPoint("TOPLEFT", r1, "BOTTOMLEFT", 0, -2)
                r2:SetPoint("TOPRIGHT", r1, "BOTTOMRIGHT", 0, -2)
                r2:SetHeight(32)
                r2:SetBackdrop(FLAT_BACKDROP_SPEC)
                r2:SetBackdropColor(0.02, 0.02, 0.02, 0.45)
                local d2 = r2:CreateTexture(nil, "OVERLAY")
                d2:SetSize(6, 6)
                d2:SetPoint("LEFT", 6, 4)
                d2:SetColorTexture(0.20, 0.90, 0.42, 1)
                local n2 = r2:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                n2:SetPoint("TOPLEFT", 16, -4)
                n2:SetText("Elune")
                n2:SetTextColor(1.0, 0.82, 0.0)
                local s2 = r2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                s2:SetPoint("BOTTOMLEFT", 16, 4)
                s2:SetText(L["Online"] .. " - Dalaran")
                s2:SetTextColor(0.78, 0.74, 0.66)

                local pScroll = pWell:CreateTexture(nil, "ARTWORK")
                pScroll:SetWidth(5)
                pScroll:SetPoint("TOPRIGHT", -5, -6)
                pScroll:SetPoint("BOTTOMRIGHT", -5, 6)
                pScroll:SetColorTexture(0.56, 0.45, 0.24, 0.88)

                local bPri = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                bPri:SetSize(66, 20)
                bPri:SetPoint("BOTTOMLEFT", 8, 7)
                if HasAtlas("128-RedButton-Left") and HasAtlas("128-RedButton-Center") and HasAtlas("128-RedButton-Right") then
                    local pL = bPri:CreateTexture(nil, "ARTWORK", nil, -1); pL:SetPoint("TOPLEFT"); pL:SetPoint("BOTTOMLEFT"); pL:SetWidth(9); pL:SetAtlas("128-RedButton-Left", false)
                    local pR = bPri:CreateTexture(nil, "ARTWORK", nil, -1); pR:SetPoint("TOPRIGHT"); pR:SetPoint("BOTTOMRIGHT"); pR:SetWidth(9); pR:SetAtlas("128-RedButton-Right", false)
                    local pM = bPri:CreateTexture(nil, "ARTWORK", nil, -1); pM:SetPoint("TOPLEFT", pL, "TOPRIGHT"); pM:SetPoint("BOTTOMRIGHT", pR, "BOTTOMLEFT"); pM:SetAtlas("128-RedButton-Center", false)
                else
                    bPri:SetBackdrop(BLIZZ_INPUT_BACKDROP)
                    bPri:SetBackdropColor(0.54, 0.11, 0.09, 1.0)
                    bPri:SetBackdropBorderColor(0.94, 0.78, 0.24, 1.0)
                end
                local bPriTxt = bPri:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                bPriTxt:SetPoint("CENTER")
                bPriTxt:SetText(L["Add"])
                bPriTxt:SetTextColor(1.0, 0.84, 0.0)

                local bChar1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                bChar1:SetSize(76, 20)
                bChar1:SetPoint("LEFT", bPri, "RIGHT", 5, 0)
                if HasAtlas("128-RedButton-Left") and HasAtlas("128-RedButton-Center") and HasAtlas("128-RedButton-Right") then
                    local s1L = bChar1:CreateTexture(nil, "ARTWORK", nil, -1); s1L:SetPoint("TOPLEFT"); s1L:SetPoint("BOTTOMLEFT"); s1L:SetWidth(9); s1L:SetAtlas("128-RedButton-Left", false); if s1L.SetDesaturated then s1L:SetDesaturated(true) end; s1L:SetVertexColor(0.70, 0.65, 0.56)
                    local s1R = bChar1:CreateTexture(nil, "ARTWORK", nil, -1); s1R:SetPoint("TOPRIGHT"); s1R:SetPoint("BOTTOMRIGHT"); s1R:SetWidth(9); s1R:SetAtlas("128-RedButton-Right", false); if s1R.SetDesaturated then s1R:SetDesaturated(true) end; s1R:SetVertexColor(0.70, 0.65, 0.56)
                    local s1M = bChar1:CreateTexture(nil, "ARTWORK", nil, -1); s1M:SetPoint("TOPLEFT", s1L, "TOPRIGHT"); s1M:SetPoint("BOTTOMRIGHT", s1R, "BOTTOMLEFT"); s1M:SetAtlas("128-RedButton-Center", false); if s1M.SetDesaturated then s1M:SetDesaturated(true) end; s1M:SetVertexColor(0.70, 0.65, 0.56)
                else
                    bChar1:SetBackdrop(BLIZZ_INPUT_BACKDROP)
                    bChar1:SetBackdropColor(0.14, 0.125, 0.10, 1.0)
                    bChar1:SetBackdropBorderColor(0.64, 0.53, 0.30, 1.0)
                end
                local bChar1Txt = bChar1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                bChar1Txt:SetPoint("CENTER")
                bChar1Txt:SetText(L["Whisper"])
                bChar1Txt:SetTextColor(1.0, 0.85, 0.26)

                local bChar2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                bChar2:SetSize(68, 20)
                bChar2:SetPoint("LEFT", bChar1, "RIGHT", 5, 0)
                if HasAtlas("128-RedButton-Left") and HasAtlas("128-RedButton-Center") and HasAtlas("128-RedButton-Right") then
                    local s2L = bChar2:CreateTexture(nil, "ARTWORK", nil, -1); s2L:SetPoint("TOPLEFT"); s2L:SetPoint("BOTTOMLEFT"); s2L:SetWidth(9); s2L:SetAtlas("128-RedButton-Left", false); if s2L.SetDesaturated then s2L:SetDesaturated(true) end; s2L:SetVertexColor(0.70, 0.65, 0.56)
                    local s2R = bChar2:CreateTexture(nil, "ARTWORK", nil, -1); s2R:SetPoint("TOPRIGHT"); s2R:SetPoint("BOTTOMRIGHT"); s2R:SetWidth(9); s2R:SetAtlas("128-RedButton-Right", false); if s2R.SetDesaturated then s2R:SetDesaturated(true) end; s2R:SetVertexColor(0.70, 0.65, 0.56)
                    local s2M = bChar2:CreateTexture(nil, "ARTWORK", nil, -1); s2M:SetPoint("TOPLEFT", s2L, "TOPRIGHT"); s2M:SetPoint("BOTTOMRIGHT", s2R, "BOTTOMLEFT"); s2M:SetAtlas("128-RedButton-Center", false); if s2M.SetDesaturated then s2M:SetDesaturated(true) end; s2M:SetVertexColor(0.70, 0.65, 0.56)
                else
                    bChar2:SetBackdrop(BLIZZ_INPUT_BACKDROP)
                    bChar2:SetBackdropColor(0.14, 0.125, 0.10, 1.0)
                    bChar2:SetBackdropBorderColor(0.64, 0.53, 0.30, 1.0)
                end
                local bChar2Txt = bChar2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                bChar2Txt:SetPoint("CENTER")
                bChar2Txt:SetText(L["Invite"])
                bChar2Txt:SetTextColor(1.0, 0.85, 0.26)
            else
                local winC = isNativeSample and { 0.11, 0.10, 0.09, 1.0 } or { 0.06, 0.07, 0.09, 1.0 }
                local winBr = isNativeSample and { 0.56, 0.48, 0.31, 1.0 } or { 0.20, 0.24, 0.30, 1.0 }
                local hdrC = isNativeSample and { 0.16, 0.14, 0.11, 1.0 } or { 0.09, 0.11, 0.14, 1.0 }
                local tabActBg = isNativeSample and { 0.44, 0.33, 0.11, 0.96 } or { 0.13, 0.36, 0.56, 0.95 }
                local tabActBr = isNativeSample and { 0.92, 0.76, 0.31, 1.0 } or { 0.30, 0.72, 1.0, 1.0 }
                local surfBg = isNativeSample and { 0.14, 0.13, 0.11, 1.0 } or { 0.09, 0.11, 0.15, 1.0 }
                local surfBr = isNativeSample and { 0.45, 0.39, 0.26, 1.0 } or { 0.18, 0.22, 0.28, 1.0 }
                local wellBg = isNativeSample and { 0.08, 0.07, 0.06, 0.96 } or { 0.05, 0.06, 0.08, 0.96 }
                local row1Bg = isNativeSample and { 0.33, 0.26, 0.13, 0.90 } or { 0.14, 0.27, 0.42, 0.90 }
                local row2Bg = isNativeSample and { 0.12, 0.11, 0.09, 0.75 } or { 0.10, 0.12, 0.16, 0.75 }
                local txtMain = isNativeSample and { 0.98, 0.94, 0.84 } or { 0.93, 0.95, 0.98 }
                local txtMuted = isNativeSample and { 0.76, 0.70, 0.58 } or { 0.62, 0.68, 0.76 }
                local btnBg = isNativeSample and { 0.22, 0.18, 0.13, 0.96 } or { 0.14, 0.17, 0.22, 0.95 }
                local btnBr = isNativeSample and { 0.58, 0.49, 0.31, 0.95 } or { 0.28, 0.33, 0.41, 0.95 }
                local thumbC = isNativeSample and { 0.52, 0.44, 0.28, 0.92 } or { 0.30, 0.37, 0.48, 0.90 }

                preview:SetBackdrop(BACKDROP_SPEC)
                preview:SetBackdropColor(winC[1], winC[2], winC[3], 1.0)
                preview:SetBackdropBorderColor(winBr[1], winBr[2], winBr[3], 1.0)

                local pHdr = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pHdr:SetPoint("TOPLEFT", 1, -1)
                pHdr:SetPoint("TOPRIGHT", -1, -1)
                pHdr:SetHeight(24)
                pHdr:SetBackdrop(FLAT_BACKDROP_SPEC)
                pHdr:SetBackdropColor(hdrC[1], hdrC[2], hdrC[3], 1.0)

                local pIcon = pHdr:CreateTexture(nil, "ARTWORK")
                pIcon:SetSize(15, 15)
                pIcon:SetPoint("LEFT", 8, 0)
                pIcon:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\icon")

                local pTitle = pHdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pTitle:SetPoint("LEFT", pIcon, "RIGHT", 6, 0)
                pTitle:SetText("SocialCentral")
                pTitle:SetTextColor(txtMain[1], txtMain[2], txtMain[3])

                local pTab1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pTab1:SetSize(58, 17)
                pTab1:SetPoint("TOPLEFT", 8, -29)
                pTab1:SetBackdrop(BACKDROP_SPEC)
                pTab1:SetBackdropColor(tabActBg[1], tabActBg[2], tabActBg[3], 0.95)
                pTab1:SetBackdropBorderColor(tabActBr[1], tabActBr[2], tabActBr[3], 1.0)
                local pTab1Txt = pTab1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pTab1Txt:SetPoint("CENTER")
                pTab1Txt:SetText(L["Social"])

                local pTab2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pTab2:SetSize(54, 17)
                pTab2:SetPoint("LEFT", pTab1, "RIGHT", 4, 0)
                pTab2:SetBackdrop(BACKDROP_SPEC)
                pTab2:SetBackdropColor(surfBg[1], surfBg[2], surfBg[3], 1.0)
                pTab2:SetBackdropBorderColor(surfBr[1], surfBr[2], surfBr[3], 1.0)
                local pTab2Txt = pTab2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pTab2Txt:SetPoint("CENTER")
                pTab2Txt:SetText(L["Chat"])
                pTab2Txt:SetTextColor(txtMuted[1], txtMuted[2], txtMuted[3])

                local pTab3 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pTab3:SetSize(54, 17)
                pTab3:SetPoint("LEFT", pTab2, "RIGHT", 4, 0)
                pTab3:SetBackdrop(BACKDROP_SPEC)
                pTab3:SetBackdropColor(surfBg[1], surfBg[2], surfBg[3], 1.0)
                pTab3:SetBackdropBorderColor(surfBr[1], surfBr[2], surfBr[3], 1.0)
                local pTab3Txt = pTab3:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pTab3Txt:SetPoint("CENTER")
                pTab3Txt:SetText(L["Clan"])
                pTab3Txt:SetTextColor(txtMuted[1], txtMuted[2], txtMuted[3])

                local pWell = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                pWell:SetPoint("TOPLEFT", 8, -50)
                pWell:SetPoint("BOTTOMRIGHT", -8, 32)
                pWell:SetBackdrop(BACKDROP_SPEC)
                pWell:SetBackdropColor(wellBg[1], wellBg[2], wellBg[3], 0.96)
                pWell:SetBackdropBorderColor(surfBr[1], surfBr[2], surfBr[3], 0.90)

                local r1 = CreateFrame("Frame", nil, pWell, "BackdropTemplate")
                r1:SetPoint("TOPLEFT", 4, -4)
                r1:SetPoint("TOPRIGHT", -14, -4)
                r1:SetHeight(32)
                r1:SetBackdrop(FLAT_BACKDROP_SPEC)
                r1:SetBackdropColor(row1Bg[1], row1Bg[2], row1Bg[3], 0.90)
                local d1 = r1:CreateTexture(nil, "OVERLAY")
                d1:SetSize(6, 6)
                d1:SetPoint("LEFT", 6, 4)
                d1:SetColorTexture(0.24, 0.85, 0.45, 1)
                local n1 = r1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                n1:SetPoint("TOPLEFT", 16, -4)
                n1:SetText("Valkur Maul")
                n1:SetTextColor(txtMain[1], txtMain[2], txtMain[3])
                local s1 = r1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                s1:SetPoint("BOTTOMLEFT", 16, 4)
                s1:SetText(L["Online"] .. " - Stormwind")
                s1:SetTextColor(tabActBr[1], tabActBr[2], tabActBr[3])

                local r2 = CreateFrame("Frame", nil, pWell, "BackdropTemplate")
                r2:SetPoint("TOPLEFT", r1, "BOTTOMLEFT", 0, -2)
                r2:SetPoint("TOPRIGHT", r1, "BOTTOMRIGHT", 0, -2)
                r2:SetHeight(32)
                r2:SetBackdrop(FLAT_BACKDROP_SPEC)
                r2:SetBackdropColor(row2Bg[1], row2Bg[2], row2Bg[3], 0.75)
                local d2 = r2:CreateTexture(nil, "OVERLAY")
                d2:SetSize(6, 6)
                d2:SetPoint("LEFT", 6, 4)
                d2:SetColorTexture(0.24, 0.85, 0.45, 1)
                local n2 = r2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                n2:SetPoint("TOPLEFT", 16, -4)
                n2:SetText("Elune")
                n2:SetTextColor(txtMain[1], txtMain[2], txtMain[3])
                local s2 = r2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                s2:SetPoint("BOTTOMLEFT", 16, 4)
                s2:SetText(L["Online"] .. " - Dalaran")
                s2:SetTextColor(txtMuted[1], txtMuted[2], txtMuted[3])

                local pScroll = pWell:CreateTexture(nil, "ARTWORK")
                pScroll:SetWidth(5)
                pScroll:SetPoint("TOPRIGHT", -4, -6)
                pScroll:SetPoint("BOTTOMRIGHT", -4, 6)
                pScroll:SetColorTexture(thumbC[1], thumbC[2], thumbC[3], thumbC[4])

                local bPri = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                bPri:SetSize(66, 20)
                bPri:SetPoint("BOTTOMLEFT", 8, 7)
                bPri:SetBackdrop(BACKDROP_SPEC)
                bPri:SetBackdropColor(tabActBg[1], tabActBg[2], tabActBg[3], 0.95)
                bPri:SetBackdropBorderColor(tabActBr[1], tabActBr[2], tabActBr[3], 0.95)
                local bPriTxt = bPri:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                bPriTxt:SetPoint("CENTER")
                bPriTxt:SetText(L["Add"])
                bPriTxt:SetTextColor(txtMain[1], txtMain[2], txtMain[3])

                local bSec1 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                bSec1:SetSize(76, 20)
                bSec1:SetPoint("LEFT", bPri, "RIGHT", 5, 0)
                bSec1:SetBackdrop(BACKDROP_SPEC)
                bSec1:SetBackdropColor(btnBg[1], btnBg[2], btnBg[3], 0.95)
                bSec1:SetBackdropBorderColor(btnBr[1], btnBr[2], btnBr[3], 0.95)
                local bSec1Txt = bSec1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                bSec1Txt:SetPoint("CENTER")
                bSec1Txt:SetText(L["Whisper"])
                bSec1Txt:SetTextColor(txtMain[1], txtMain[2], txtMain[3])

                local bSec2 = CreateFrame("Frame", nil, preview, "BackdropTemplate")
                bSec2:SetSize(68, 20)
                bSec2:SetPoint("LEFT", bSec1, "RIGHT", 5, 0)
                bSec2:SetBackdrop(BACKDROP_SPEC)
                bSec2:SetBackdropColor(btnBg[1], btnBg[2], btnBg[3], 0.95)
                bSec2:SetBackdropBorderColor(btnBr[1], btnBr[2], btnBr[3], 0.95)
                local bSec2Txt = bSec2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                bSec2Txt:SetPoint("CENTER")
                bSec2Txt:SetText(L["Invite"])
                bSec2Txt:SetTextColor(txtMain[1], txtMain[2], txtMain[3])
            end

            local cap = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cap:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 2, -10)
            cap:SetPoint("TOPRIGHT", preview, "BOTTOMRIGHT", -2, -10)
            cap:SetJustifyH("LEFT")
            cap:SetWordWrap(true)
            cap:SetText(isBlizzSample
                and L["Blizzard frame, folder tabs, stone panels & bronze game buttons"]
                or (isNativeSample
                    and L["Warm obsidian-bronze surface, gold accents & amber glow"]
                    or L["Dark slate surface, sky-blue accents & flat buttons"]))
            cap:SetTextColor(0.76, 0.80, 0.86)

            local cta = CreateFrame("Button", nil, card, "BackdropTemplate")
            cta:SetHeight(28)
            cta:SetPoint("BOTTOMLEFT", 14, 12)
            cta:SetPoint("BOTTOMRIGHT", -14, 12)
            if isBlizzSample and HasAtlas("128-RedButton-Left") and HasAtlas("128-RedButton-Center") and HasAtlas("128-RedButton-Right") then
                local cL = cta:CreateTexture(nil, "ARTWORK", nil, -1)
                cL:SetPoint("TOPLEFT", 0, 0)
                cL:SetPoint("BOTTOMLEFT", 0, 0)
                cL:SetWidth(12)
                cL:SetAtlas("128-RedButton-Left", false)
                local cR = cta:CreateTexture(nil, "ARTWORK", nil, -1)
                cR:SetPoint("TOPRIGHT", 0, 0)
                cR:SetPoint("BOTTOMRIGHT", 0, 0)
                cR:SetWidth(12)
                cR:SetAtlas("128-RedButton-Right", false)
                local cM = cta:CreateTexture(nil, "ARTWORK", nil, -1)
                cM:SetPoint("TOPLEFT", cL, "TOPRIGHT", 0, 0)
                cM:SetPoint("BOTTOMRIGHT", cR, "BOTTOMLEFT", 0, 0)
                cM:SetAtlas("128-RedButton-Center", false)
            else
                cta:SetBackdrop(isBlizzSample and BLIZZ_INPUT_BACKDROP or BACKDROP_SPEC)
                if isBlizzSample then
                    cta:SetBackdropColor(0.48, 0.10, 0.08, 1.0)
                    cta:SetBackdropBorderColor(0.94, 0.78, 0.24, 1.0)
                elseif isNativeSample then
                    cta:SetBackdropColor(0.44, 0.33, 0.11, 1.0)
                    cta:SetBackdropBorderColor(0.92, 0.76, 0.31, 1.0)
                else
                    cta:SetBackdropColor(0.14, 0.38, 0.60, 1.0)
                    cta:SetBackdropBorderColor(0.32, 0.74, 1.0, 1.0)
                end
            end
            cta.lbl = cta:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cta.lbl:SetPoint("LEFT", 8, 0)
            cta.lbl:SetPoint("RIGHT", -8, 0)
            cta.lbl:SetJustifyH("CENTER")
            cta.lbl:SetWordWrap(false)
            cta.lbl:SetText(isBlizzSample
                and L["Use Blizzard Official (Default)"]
                or (isNativeSample and L["Use Classic Gold"] or L["Use Modern Theme"]))
            cta.lbl:SetTextColor(
                (isBlizzSample or isNativeSample) and 1.0 or 0.96,
                isBlizzSample and 0.92 or (isNativeSample and 0.94 or 0.98),
                isBlizzSample and 0.56 or (isNativeSample and 0.66 or 1.0)
            )

            card:SetScript("OnEnter", function(selfCard)
                selfCard:SetBackdropBorderColor(hoverBorder[1], hoverBorder[2], hoverBorder[3], 1.0)
            end)
            card:SetScript("OnLeave", function(selfCard)
                local curTheme = Theme:GetThemeName()
                local br = (curTheme == kind) and hoverBorder or baseBorder
                selfCard:SetBackdropBorderColor(br[1], br[2], br[3], br[4] or 1.0)
            end)
            card:SetScript("OnMouseUp", function()
                FinishChoice(kind)
            end)
            cta:SetScript("OnEnter", function()
                card:SetBackdropBorderColor(hoverBorder[1], hoverBorder[2], hoverBorder[3], 1.0)
            end)
            cta:SetScript("OnLeave", function()
                local curTheme = Theme:GetThemeName()
                local br = (curTheme == kind) and hoverBorder or baseBorder
                card:SetBackdropBorderColor(br[1], br[2], br[3], br[4] or 1.0)
            end)
            cta:SetScript("OnClick", function()
                FinishChoice(kind)
            end)
            return card
        end

        m.cardBlizz = BuildSampleCard("blizzard", 20)
        m.cardNative = BuildSampleCard("native", 322)
        m.cardModern = BuildSampleCard("dark", 624)

        local function SyncPickerState()
            local curTheme = Theme:GetThemeName()
            local cards = { m.cardBlizz, m.cardNative, m.cardModern }
            for _, c in ipairs(cards) do
                if c then
                    local active = (c._themeKind == curTheme)
                    local br = active and c._hoverBorder or c._baseBorder
                    c:SetBackdropBorderColor(br[1], br[2], br[3], br[4] or 1.0)
                    if c.badge then
                        if active then
                            c.badge:SetText("[" .. L["In Use"] .. "]")
                            c.badge:SetTextColor(0.30, 0.92, 0.45)
                        elseif c._themeKind == "blizzard" then
                            c.badge:SetText("[" .. L["Default"] .. "]")
                            c.badge:SetTextColor(0.96, 0.80, 0.28)
                        else
                            c.badge:SetText("[" .. L["Optional"] .. "]")
                            c.badge:SetTextColor(0.62, 0.72, 0.86)
                        end
                    end
                end
            end
        end
        m.SyncPickerState = SyncPickerState
        SyncPickerState()

        self:RegisterListener(function()
            if m:IsShown() then
                self:ApplyBackdrop(m, "window")
                self:StyleButton(m.closeBtn, "default")
                if m.SyncPickerState then m.SyncPickerState() end
            end
        end)

        themeWelcomePopup = m
    end

    if themeWelcomePopup.SyncPickerState then
        themeWelcomePopup.SyncPickerState()
    end
    self:PrepareTopOverlayModal(themeWelcomePopup, 880)
    self:ApplyBackdrop(themeWelcomePopup, "window")
    self:StyleButton(themeWelcomePopup.closeBtn, "default")
    themeWelcomePopup:Show()
    if themeWelcomePopup.Raise then themeWelcomePopup:Raise() end
end

--- Create a reusable clipped virtual scroll list with mouse wheel and slim thumb.
function Theme:CreateScrollList(parent, rowHeight, createRowFn, updateRowFn)
    local container = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    self:ApplyBackdrop(container, "inset")

    local viewport = CreateFrame("Frame", nil, container)
    viewport:SetPoint("TOPLEFT", 2, -2)
    viewport:SetPoint("BOTTOMRIGHT", -14, 2)
    viewport:SetClipsChildren(true)
    viewport:EnableMouse(true)
    viewport:EnableMouseWheel(true)
    viewport._scLevelOffset = 1

    local track = CreateFrame("Frame", nil, container, "BackdropTemplate")
    track:SetWidth(10)
    track:SetPoint("TOPRIGHT", -3, -4)
    track:SetPoint("BOTTOMRIGHT", -3, 4)
    track:EnableMouse(true)
    track._scLevelOffset = 2

    local upOk, scrollUpBtn = pcall(CreateFrame, "Button", nil, container, "UIPanelScrollUpButtonTemplate")
    if upOk and scrollUpBtn then
        scrollUpBtn:SetSize(14, 14)
        scrollUpBtn:SetPoint("TOPRIGHT", -3, -4)
        scrollUpBtn:Hide()
    else
        scrollUpBtn = nil
    end

    local dnOk, scrollDownBtn = pcall(CreateFrame, "Button", nil, container, "UIPanelScrollDownButtonTemplate")
    if dnOk and scrollDownBtn then
        scrollDownBtn:SetSize(14, 14)
        scrollDownBtn:SetPoint("BOTTOMRIGHT", -3, 4)
        scrollDownBtn:Hide()
    else
        scrollDownBtn = nil
    end

    local thumb = CreateFrame("Button", nil, track, "BackdropTemplate")
    thumb:SetWidth(6)
    thumb:SetHeight(32)
    thumb:SetPoint("TOP", 0, 0)
    thumb._scLevelOffset = 1
    thumb.tex = thumb:CreateTexture(nil, "ARTWORK")
    thumb.tex:SetAllPoints()

    local list = {
        container = container,
        viewport = viewport,
        track = track,
        thumb = thumb,
        rowHeight = rowHeight or 30,
        rows = {},
        items = {},
        offset = 0,
        emptyText = nil,
    }

    local emptyRule = viewport:CreateTexture(nil, "ARTWORK")
    emptyRule:SetSize(84, 1)
    emptyRule:SetPoint("TOPLEFT", viewport, "TOPLEFT", 12, -10)
    emptyRule:Hide()
    list.emptyRule = emptyRule

    local emptyLabel = viewport:CreateFontString(nil, "OVERLAY", self:GetFontObject("body"))
    emptyLabel:SetPoint("TOPLEFT", viewport, "TOPLEFT", 12, -12)
    emptyLabel:SetPoint("TOPRIGHT", viewport, "TOPRIGHT", -12, -12)
    emptyLabel:SetJustifyH("LEFT")
    emptyLabel:SetWordWrap(true)
    emptyLabel:Hide()
    list.emptyLabel = emptyLabel

    local function UpdateTrackColors(hovered)
        local p = Theme:GetPalette()
        local isBlizz = Theme:IsBlizzard(p)
        local isChatExclList = IsChatExcludedVisual(container)
        local useBlizzScroll = isBlizz and (not isChatExclList)
        local themeKey = tostring(p and p.key or "dark") .. (useBlizzScroll and ":B" or "")
        local hoverSig = themeKey .. (hovered and ":1" or ":0")

        -- Structural geometry, backdrop, empty rule, and row hairline separators only run on theme switch.
        if list._scTrackThemeSig ~= themeKey then
            list._scTrackThemeSig = themeKey
            list._useBlizzScroll = useBlizzScroll
            viewport:ClearAllPoints()
            track:ClearAllPoints()
            if useBlizzScroll and scrollUpBtn and scrollDownBtn then
                scrollUpBtn:ClearAllPoints()
                scrollUpBtn:SetSize(16, 16)
                scrollUpBtn:SetPoint("TOPRIGHT", container, "TOPRIGHT", -3, -3)
                scrollDownBtn:ClearAllPoints()
                scrollDownBtn:SetSize(16, 16)
                scrollDownBtn:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -3, 3)
                if not container._scHideScrollArrows then
                    scrollUpBtn:Show()
                    scrollDownBtn:Show()
                end
                viewport:SetPoint("TOPLEFT", 3, -3)
                viewport:SetPoint("BOTTOMRIGHT", -20, 3)
                track:SetWidth(14)
                track:SetPoint("TOP", scrollUpBtn, "BOTTOM", 0, -1)
                track:SetPoint("BOTTOM", scrollDownBtn, "TOP", 0, 1)
                thumb:SetWidth(13)
            elseif isBlizz then
                if scrollUpBtn then scrollUpBtn:Hide() end
                if scrollDownBtn then scrollDownBtn:Hide() end
                viewport:SetPoint("TOPLEFT", 3, -3)
                viewport:SetPoint("BOTTOMRIGHT", -13, 3)
                track:SetWidth(6)
                track:SetPoint("TOPRIGHT", -4, -4)
                track:SetPoint("BOTTOMRIGHT", -4, 4)
                thumb:SetWidth(6)
            else
                if scrollUpBtn then scrollUpBtn:Hide() end
                if scrollDownBtn then scrollDownBtn:Hide() end
                viewport:SetPoint("TOPLEFT", 2, -2)
                viewport:SetPoint("BOTTOMRIGHT", -12, 2)
                track:SetWidth(6)
                track:SetPoint("TOPRIGHT", -3, -4)
                track:SetPoint("BOTTOMRIGHT", -3, 4)
                thumb:SetWidth(6)
            end
            if track.SetBackdrop then
                if track._scAppliedBackdrop ~= BACKDROP_SPEC then
                    track:SetBackdrop(BACKDROP_SPEC)
                    track._scAppliedBackdrop = BACKDROP_SPEC
                end
                track:SetBackdropColor(p.scrollTrack[1], p.scrollTrack[2], p.scrollTrack[3], p.scrollTrack[4])
            end
            emptyLabel:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            local ac = (isBlizz or p.key == "native") and { 0.88, 0.72, 0.28 } or (p.accentBorder or { 0.35, 0.78, 1.0 })
            emptyRule:SetColorTexture(ac[1], ac[2], ac[3], 0.35)
            local sepR, sepG, sepB, sepA = 0.55, 0.78, 1.0, 0.06
            if isBlizz or p.key == "native" then
                sepR, sepG, sepB, sepA = 0.78, 0.64, 0.28, 0.085
            end
            for _, r in ipairs(list.rows) do
                if r._scRowSep then
                    r._scRowSep:SetColorTexture(sepR, sepG, sepB, sepA)
                end
            end
        end

        if list._scThumbHoverSig ~= hoverSig then
            list._scThumbHoverSig = hoverSig
            if track.SetBackdropBorderColor then
                local br = hovered and (p.accentBorder or p.surfaceBorder) or (p.surfaceBorder or { 0.25, 0.25, 0.25, 0.4 })
                track:SetBackdropBorderColor(br[1], br[2], br[3], hovered and 0.82 or 0.42)
            end
            local c = hovered and p.scrollThumbHover or p.scrollThumb
            if useBlizzScroll and HasAtlas("minimal-scrollbar-thumb-top") and HasAtlas("minimal-scrollbar-thumb-middle") and HasAtlas("minimal-scrollbar-thumb-bottom") then
                if not thumb._blizzTop then
                    thumb._blizzTop = thumb:CreateTexture(nil, "ARTWORK", nil, 1)
                    thumb._blizzTop:SetHeight(6)
                    thumb._blizzTop:SetPoint("TOPLEFT", 1, 0)
                    thumb._blizzTop:SetPoint("TOPRIGHT", -1, 0)
                    thumb._blizzTop:SetAtlas("minimal-scrollbar-thumb-top", false)
                    thumb._blizzBot = thumb:CreateTexture(nil, "ARTWORK", nil, 1)
                    thumb._blizzBot:SetHeight(6)
                    thumb._blizzBot:SetPoint("BOTTOMLEFT", 1, 0)
                    thumb._blizzBot:SetPoint("BOTTOMRIGHT", -1, 0)
                    thumb._blizzBot:SetAtlas("minimal-scrollbar-thumb-bottom", false)
                    thumb._blizzMid = thumb:CreateTexture(nil, "ARTWORK", nil, 1)
                    thumb._blizzMid:SetPoint("TOPLEFT", thumb._blizzTop, "BOTTOMLEFT", 0, 0)
                    thumb._blizzMid:SetPoint("BOTTOMRIGHT", thumb._blizzBot, "TOPRIGHT", 0, 0)
                    thumb._blizzMid:SetAtlas("minimal-scrollbar-thumb-middle", false)
                end
                local vr, vg, vb = hovered and 1.0 or 0.90, hovered and 0.90 or 0.78, hovered and 0.62 or 0.48
                if thumb._blizzColSig ~= (hovered and "H" or "R") or thumb._blizzShown ~= true then
                    thumb._blizzColSig = hovered and "H" or "R"
                    thumb._blizzShown = true
                    thumb._blizzTop:SetVertexColor(vr, vg, vb, 1.0)
                    thumb._blizzMid:SetVertexColor(vr, vg, vb, 1.0)
                    thumb._blizzBot:SetVertexColor(vr, vg, vb, 1.0)
                    thumb._blizzTop:Show()
                    thumb._blizzMid:Show()
                    thumb._blizzBot:Show()
                end
                thumb.tex:Hide()
                if thumb.SetBackdrop then thumb:SetBackdrop(nil) end
                if thumb._topGloss then thumb._topGloss:Hide() end
            else
                thumb._blizzShown = false
                if thumb._blizzTop then thumb._blizzTop:Hide() end
                if thumb._blizzMid then thumb._blizzMid:Hide() end
                if thumb._blizzBot then thumb._blizzBot:Hide() end
                if useBlizzScroll and thumb.SetBackdrop then
                    thumb:SetBackdrop(BLIZZ_INPUT_BACKDROP)
                    thumb:SetBackdropColor(c[1] * 0.45, c[2] * 0.45, c[3] * 0.45, 0.95)
                    thumb:SetBackdropBorderColor(c[1], c[2], c[3], 1.0)
                elseif thumb.SetBackdrop then
                    thumb:SetBackdrop(nil)
                end
                thumb.tex:Show()
                local cTopR, cTopG, cTopB = math.min(1, c[1] + 0.14), math.min(1, c[2] + 0.14), math.min(1, c[3] + 0.14)
                ApplySafeGradient(thumb.tex, "VERTICAL", c[1], c[2], c[3], c[4] or 0.92, cTopR, cTopG, cTopB, c[4] or 0.96)
                if not thumb._topGloss then
                    local tg = thumb:CreateTexture(nil, "OVERLAY", nil, 1)
                    tg:SetHeight(1)
                    tg:SetPoint("TOPLEFT", 0, 0)
                    tg:SetPoint("TOPRIGHT", 0, 0)
                    thumb._topGloss = tg
                end
                thumb._topGloss:SetColorTexture(1, 0.96, 0.88, hovered and 0.48 or 0.26)
                thumb._topGloss:Show()
            end
        end
    end

    thumb:SetScript("OnEnter", function() UpdateTrackColors(true) end)
    thumb:SetScript("OnLeave", function() UpdateTrackColors(false) end)

    local function GetMaxOffset()
        local vpH = viewport:GetHeight() or 0
        if vpH <= 0 then
            return 0
        end
        local totalH = #list.items * list.rowHeight
        return math.max(0, totalH - vpH)
    end

    local function AttachRowChildrenWheel(vpTarget, ...)
        local nKids = select("#", ...)
        for ci = 1, nKids do
            local ch = select(ci, ...)
            if ch then
                local okF, isF = true, false
                if ch.IsForbidden then okF, isF = pcall(ch.IsForbidden, ch) end
                if okF and not isF and ch.EnableMouseWheel and not (ch.GetScript and ch:GetScript("OnMouseWheel")) then
                    Theme:AttachWheelForwarder(ch, vpTarget)
                end
            end
        end
    end

    local function EnsureRowPool()
        local vpH = viewport:GetHeight() or 0
        if vpH <= 0 then
            vpH = 280
        end
        local needed = math.max(1, math.ceil(vpH / list.rowHeight) + 1)
        if #list.rows >= needed then
            return
        end
        local p = Theme:GetPalette()
        local isWarm = (p and (p.key == "blizzard" or p.key == "native"))
        local sepR, sepG, sepB, sepA = 0.55, 0.78, 1.0, 0.06
        if isWarm then
            sepR, sepG, sepB, sepA = 0.78, 0.64, 0.28, 0.085
        end
        while #list.rows < needed do
            local idx = #list.rows + 1
            local row = createRowFn(viewport, idx, list.rowHeight)
            row:SetHeight(list.rowHeight)
            row._scIndex = idx
            row._scIsListRow = true
            if row.CreateTexture and not row._scRowSep then
                local rSep = row:CreateTexture(nil, "ARTWORK", nil, 0)
                rSep:SetHeight(1)
                rSep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 0)
                rSep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 0)
                rSep:SetColorTexture(sepR, sepG, sepB, sepA)
                row._scRowSep = rSep
            end
            if not (row.GetScript and row:GetScript("OnMouseWheel")) then
                Theme:AttachWheelForwarder(row, viewport)
            end
            if row.GetChildren then
                AttachRowChildrenWheel(viewport, row:GetChildren())
            end
            list.rows[idx] = row
        end
    end

    local function SyncScrollListLayers()
        local cLvl = math.max(1, math.min(9960, (container.GetFrameLevel and container:GetFrameLevel()) or 1))
        if list._scLastContainerLvl == cLvl then
            return cLvl
        end
        list._scLastContainerLvl = cLvl
        if viewport.SetFrameLevel and (viewport:GetFrameLevel() or 0) ~= (cLvl + 1) then
            viewport:SetFrameLevel(cLvl + 1)
        end
        if track.SetFrameLevel and (track:GetFrameLevel() or 0) ~= (cLvl + 2) then
            track:SetFrameLevel(cLvl + 2)
        end
        if thumb.SetFrameLevel and (thumb:GetFrameLevel() or 0) ~= (cLvl + 3) then
            thumb:SetFrameLevel(cLvl + 3)
        end
        return cLvl
    end

    function list:RefreshTheme()
        list._scTrackThemeSig = nil
        list._scThumbHoverSig = nil
        list._scLastContainerLvl = nil
        Theme:ApplyBackdrop(container, "inset")
        SyncScrollListLayers()
        UpdateTrackColors(false)
        for _, row in ipairs(self.rows) do
            if row.RefreshTheme then
                row:RefreshTheme()
            end
        end
    end

    --- Dynamically update scroll row height and re-pool rows to support compact/standard density modes.
    function list:SetRowHeight(newHeight)
        local h = math.max(16, tonumber(newHeight) or 30)
        if not h or h < 16 or self.rowHeight == h then
            return
        end
        self.rowHeight = h
        for _, row in ipairs(self.rows) do
            if row.SetHeight then
                row:SetHeight(h)
            end
            row._scRenderedY = nil
        end
        local maxOffset = GetMaxOffset()
        if (self.offset or 0) > maxOffset then
            self.offset = maxOffset
        end
        self:Render()
    end

    function list:Render()
        local cLvl = SyncScrollListLayers()
        EnsureRowPool()
        local p = Theme:GetPalette()
        local vpH = viewport:GetHeight() or 0
        local maxOffset = GetMaxOffset()
        if self.offset > maxOffset then
            self.offset = maxOffset
        end
        if self.offset < 0 then
            self.offset = 0
        end

        local total = #self.items
        if total == 0 then
            local hasEmpty = (self.emptyText ~= nil and self.emptyText ~= "")
            local emptyTxt = self.emptyText or ""
            if list._scEmptyTxt ~= emptyTxt then
                list._scEmptyTxt = emptyTxt
                emptyLabel:SetText(emptyTxt)
            end
            if emptyLabel:IsShown() ~= hasEmpty then
                emptyLabel:SetShown(hasEmpty)
            end
            if emptyRule:IsShown() then
                emptyRule:Hide()
            end
        else
            if emptyLabel:IsShown() then
                emptyLabel:Hide()
            end
            if emptyRule:IsShown() then
                emptyRule:Hide()
            end
        end

        local firstIndex = math.floor(self.offset / self.rowHeight) + 1
        local subOffset = self.offset % self.rowHeight

        for poolIdx, row in ipairs(self.rows) do
            local dataIdx = firstIndex + poolIdx - 1
            local item = self.items[dataIdx]
            if item then
                local rowTargetLvl = math.min(9970, cLvl + 2)
                if row.SetFrameLevel and (row:GetFrameLevel() or 0) ~= rowTargetLvl then
                    row:SetFrameLevel(rowTargetLvl)
                    Theme:SyncSubtreeLayers(row, 4)
                elseif not row._scRowLayerInit then
                    row._scRowLayerInit = true
                    Theme:SyncSubtreeLayers(row, 4)
                end
                local y = -((poolIdx - 1) * self.rowHeight) + subOffset
                if row._scRenderedY ~= y then
                    row._scRenderedY = y
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", viewport, "TOPLEFT", 0, y)
                    row:SetPoint("TOPRIGHT", viewport, "TOPRIGHT", 0, y)
                end
                if not row._scCustomBackdrop then
                    Theme:ApplyBackdrop(row, (dataIdx % 2 == 1) and "row" or "rowAlt", p)
                end
                updateRowFn(row, item, dataIdx, p)
                if not row:IsShown() then
                    row:Show()
                end
            else
                if row:IsShown() then
                    row:Hide()
                end
            end
        end

        local trackH = track:GetHeight() or 0
        if maxOffset <= 0 or trackH <= 0 or total == 0 then
            if thumb:IsShown() then
                thumb:Hide()
            end
            if scrollUpBtn and scrollUpBtn.SetEnabled and scrollUpBtn._scEnabledState ~= false then
                scrollUpBtn._scEnabledState = false
                scrollUpBtn:SetEnabled(false)
            end
            if scrollDownBtn and scrollDownBtn.SetEnabled and scrollDownBtn._scEnabledState ~= false then
                scrollDownBtn._scEnabledState = false
                scrollDownBtn:SetEnabled(false)
            end
            list._scThumbH = nil
            list._scThumbPos = nil
        else
            local upEn = (self.offset > 0.5)
            local dnEn = (self.offset < (maxOffset - 0.5))
            if scrollUpBtn and scrollUpBtn.SetEnabled and scrollUpBtn._scEnabledState ~= upEn then
                scrollUpBtn._scEnabledState = upEn
                scrollUpBtn:SetEnabled(upEn)
            end
            if scrollDownBtn and scrollDownBtn.SetEnabled and scrollDownBtn._scEnabledState ~= dnEn then
                scrollDownBtn._scEnabledState = dnEn
                scrollDownBtn:SetEnabled(dnEn)
            end
            if not thumb:IsShown() then
                thumb:Show()
            end
            local totalH = total * self.rowHeight
            local ratio = math.min(1, vpH / totalH)
            local thumbH = math.min(trackH, math.max(24, math.floor(trackH * ratio)))
            if list._scThumbH ~= thumbH then
                list._scThumbH = thumbH
                thumb:SetHeight(thumbH)
            end
            local travel = math.max(1, trackH - thumbH)
            local pos = math.floor(((self.offset / maxOffset) * travel) + 0.5)
            if list._scThumbPos ~= pos then
                list._scThumbPos = pos
                thumb:ClearAllPoints()
                thumb:SetPoint("TOP", track, "TOP", 0, -pos)
            end
        end
    end

    function list:SetData(items, emptyText, resetScroll)
        self.items = items or {}
        self.emptyText = emptyText
        if resetScroll then
            self.offset = 0
            for _, r in ipairs(self.rows) do
                r._scRenderedY = nil
            end
        end
        self:Render()
    end

    if scrollUpBtn then
        scrollUpBtn:SetScript("OnClick", function()
            list.offset = math.max(0, list.offset - list.rowHeight)
            list:Render()
        end)
    end
    if scrollDownBtn then
        scrollDownBtn:SetScript("OnClick", function()
            list.offset = math.min(GetMaxOffset(), list.offset + list.rowHeight)
            list:Render()
        end)
    end

    viewport:SetScript("OnMouseWheel", function(_, delta)
        local step = list.rowHeight * 2
        local newOffset = math.max(0, math.min(GetMaxOffset(), list.offset - delta * step))
        if newOffset == list.offset then
            return
        end
        list.offset = newOffset
        list:Render()
    end)

    viewport:SetScript("OnSizeChanged", function(selfVp, w, h)
        if not (container:IsVisible() and selfVp:IsVisible()) then
            return
        end
        local nw = math.floor((w or selfVp:GetWidth() or 0) + 0.5)
        local nh = math.floor((h or selfVp:GetHeight() or 0) + 0.5)
        if list._lastVpW == nw and list._lastVpH == nh then
            return
        end
        list._lastVpW = nw
        list._lastVpH = nh
        list:Render()
    end)

    local dragging = false
    local dragStartY = 0
    local dragStartOffset = 0
    local function OnThumbUpdate()
        if not dragging or not IsMouseButtonDown("LeftButton") then
            dragging = false
            thumb:SetScript("OnUpdate", nil)
            return
        end
        local maxOffset = GetMaxOffset()
        local trackH = track:GetHeight() or 0
        local thumbH = thumb:GetHeight() or 24
        local travel = math.max(1, trackH - thumbH)
        local _, cursorY = GetCursorPosition()
        local scale = thumb:GetEffectiveScale() or 1
        local dy = dragStartY - (cursorY / scale)
        local newOffset = math.max(0, math.min(maxOffset, dragStartOffset + (dy / travel) * maxOffset))
        if math.abs(newOffset - list.offset) < 0.5 then
            return
        end
        list.offset = newOffset
        list:Render()
    end
    local function StopThumbDrag()
        dragging = false
        thumb:SetScript("OnUpdate", nil)
    end
    thumb:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then
            return
        end
        dragging = true
        local _, cursorY = GetCursorPosition()
        local scale = thumb:GetEffectiveScale() or 1
        dragStartY = cursorY / scale
        dragStartOffset = list.offset
        thumb:SetScript("OnUpdate", OnThumbUpdate)
    end)
    thumb:SetScript("OnMouseUp", StopThumbDrag)
    thumb:SetScript("OnHide", StopThumbDrag)

    UpdateTrackColors(false)
    return list
end

--- Sleek theme-aware reskin for native UIPanelScrollFrameTemplate scrollbars across Settings and modals.
function Theme:StyleScrollFrame(sf)
    if not sf then return end
    local p = self:GetPalette()
    local isBlizz = self:IsBlizzard(p)
    local useBlizzBar = isBlizz and (not IsChatExcludedVisual(sf))
    local sbName = sf.GetName and sf:GetName() or nil
    local sb = sf.ScrollBar or (sbName and _G[sbName .. "ScrollBar"]) or nil
    if not sb then return end
    local sig = tostring(p and p.key or "dark") .. (useBlizzBar and ":B" or "")
    if sb._scStyledSig == sig then
        return
    end
    sb._scStyledSig = sig

    if not sb._scBgStrip then
        local bg = sb:CreateTexture(nil, "BACKGROUND", nil, -6)
        bg:SetWidth(8)
        bg:SetPoint("TOP", sb, "TOP", 0, -16)
        bg:SetPoint("BOTTOM", sb, "BOTTOM", 0, 16)
        sb._scBgStrip = bg
    end
    local tr = p.scrollTrack or { 0.06, 0.07, 0.09, 0.78 }
    if useBlizzBar then
        sb._scBgStrip:SetColorTexture(0.045, 0.042, 0.036, 0.82)
        sb._scBgStrip:Show()
    else
        sb._scBgStrip:SetColorTexture(tr[1], tr[2], tr[3], tr[4] or 0.80)
        sb._scBgStrip:Show()
    end

    local thumb = (sb.GetThumbTexture and sb:GetThumbTexture())
        or sb.ThumbTexture
        or (sbName and _G[sbName .. "ScrollBarThumbTexture"])
        or nil
    local hasMinScroll = HasAtlas("minimal-scrollbar-thumb-top")
        and HasAtlas("minimal-scrollbar-thumb-middle")
        and HasAtlas("minimal-scrollbar-thumb-bottom")
    if thumb and thumb.SetTexture then
        if not thumb._scSavedOrig then
            thumb._scSavedOrig = true
            local oTex = thumb.GetTexture and thumb:GetTexture() or nil
            thumb._scOrigTex = (type(oTex) == "string" and oTex ~= WHITE8X8) and oTex or "Interface\\Buttons\\UI-ScrollBar-Knob"
        end
        if useBlizzBar and hasMinScroll then
            thumb:SetAtlas("minimal-scrollbar-thumb-middle", false)
            thumb:SetVertexColor(0.76, 0.66, 0.44, 0.94)
            thumb:SetSize(8, 28)
            if not sb._scMinCapTop then
                local capTop = sb:CreateTexture(nil, "ARTWORK", nil, 1)
                capTop:SetAtlas("minimal-scrollbar-thumb-top", false)
                capTop:SetSize(8, 6)
                capTop:SetPoint("BOTTOM", thumb, "TOP", 0, 0)
                sb._scMinCapTop = capTop
                local capBot = sb:CreateTexture(nil, "ARTWORK", nil, 1)
                capBot:SetAtlas("minimal-scrollbar-thumb-bottom", false)
                capBot:SetSize(8, 6)
                capBot:SetPoint("TOP", thumb, "BOTTOM", 0, 0)
                sb._scMinCapBot = capBot
            end
            sb._scMinCapTop:SetVertexColor(0.76, 0.66, 0.44, 0.94)
            sb._scMinCapBot:SetVertexColor(0.76, 0.66, 0.44, 0.94)
            sb._scMinCapTop:Show()
            sb._scMinCapBot:Show()
        elseif useBlizzBar then
            if sb._scMinCapTop then sb._scMinCapTop:Hide() end
            if sb._scMinCapBot then sb._scMinCapBot:Hide() end
            thumb:SetTexture(thumb._scOrigTex or "Interface\\Buttons\\UI-ScrollBar-Knob")
            thumb:SetVertexColor(1, 1, 1, 1)
            thumb:SetSize(16, 24)
        else
            if sb._scMinCapTop then sb._scMinCapTop:Hide() end
            if sb._scMinCapBot then sb._scMinCapBot:Hide() end
            local tc = p.scrollThumb or { 0.35, 0.42, 0.55, 0.90 }
            thumb:SetTexture(WHITE8X8)
            thumb:SetVertexColor(tc[1], tc[2], tc[3], tc[4] or 0.92)
            thumb:SetWidth(8)
        end
    end

    local upBtn = sb.ScrollUpButton or (sbName and _G[sbName .. "ScrollBarScrollUpButton"])
    local dnBtn = sb.ScrollDownButton or (sbName and _G[sbName .. "ScrollBarScrollDownButton"])
    local tintA = useBlizzBar and 0.95 or (isBlizz and 0.92 or 0.72)
    if upBtn and upBtn.SetAlpha then upBtn:SetAlpha(tintA) end
    if dnBtn and dnBtn.SetAlpha then dnBtn:SetAlpha(tintA) end

    local nReg = sb.GetNumRegions and sb:GetNumRegions() or 0
    for i = 1, nReg do
        local reg = select(i, sb:GetRegions())
        if reg and reg ~= sb._scBgStrip and reg ~= thumb and reg ~= sb._scMinCapTop and reg ~= sb._scMinCapBot and reg.GetObjectType and reg:GetObjectType() == "Texture" then
            if useBlizzBar and hasMinScroll then
                reg:SetAlpha(0.0)
            elseif useBlizzBar then
                reg:SetAlpha(1.0)
            elseif isBlizz then
                reg:SetAlpha(0.75)
            else
                reg:SetAlpha(0.18)
            end
        end
    end
end

local BADGE_CIRCLE_TEX = "Interface\\AddOns\\SocialCentral\\Media\\dot"
local BADGE_GLOW_TEX = "Interface\\AddOns\\SocialCentral\\Media\\toast-glow"
local BADGE_MASK_TEX = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local activeCounterBadges = setmetatable({}, { __mode = "k" })
local counterFontHooksInstalled = false
local counterFontEventFrame

local function RefreshAllCounterBadges()
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return
    end
    for badge in pairs(activeCounterBadges) do
        if badge and badge.IsShown and badge:IsShown() and (badge._count or 0) > 0 then
            if badge._isMulti and badge.SetCountMulti and badge._multiTones then
                badge:SetCountMulti(badge._count, badge._multiTones, false)
            elseif badge.SetCount then
                badge:SetCount(badge._count, badge._tone)
            end
        end
    end
end

local function EnsureCounterBadgeFontSync()
    if counterFontHooksInstalled then
        return
    end
    counterFontHooksInstalled = true
    if not counterFontEventFrame and CreateFrame then
        counterFontEventFrame = CreateFrame("Frame")
        if ns and ns.RegisterEvent then
            ns.RegisterEvent(counterFontEventFrame, "PLAYER_ENTERING_WORLD", RefreshAllCounterBadges)
            ns.RegisterEvent(counterFontEventFrame, "UPDATE_CHAT_WINDOWS", RefreshAllCounterBadges)
            ns.RegisterEvent(counterFontEventFrame, "UI_SCALE_CHANGED", RefreshAllCounterBadges)
        end
    end
    if type(_G.FCF_SetChatWindowFontSize) == "function" and type(hooksecurefunc) == "function" then
        hooksecurefunc("FCF_SetChatWindowFontSize", RefreshAllCounterBadges)
    end
end

local BADGE_TONES = {
    whisper = {
        rimTop = { 1.00, 0.88, 0.42, 1.0 },
        rimBot = { 0.80, 0.56, 0.14, 1.0 },
        coreTop = { 0.94, 0.34, 0.90, 1.0 },
        coreBot = { 0.60, 0.12, 0.62, 1.0 },
        lobe = { 1.00, 0.34, 0.92 },
        halo = { 1.00, 0.46, 0.96 },
        accent = { 1.00, 0.50, 1.00 },
        cardBgTop = { 0.30, 0.10, 0.29, 1.0 },
        cardBgBot = { 0.17, 0.04, 0.18, 1.0 },
        cardBorder = { 0.90, 0.40, 0.90, 1.0 },
    },
    bnet = {
        rimTop = { 1.00, 0.88, 0.42, 1.0 },
        rimBot = { 0.78, 0.56, 0.16, 1.0 },
        coreTop = { 0.08, 0.72, 0.96, 1.0 },
        coreBot = { 0.03, 0.40, 0.68, 1.0 },
        lobe = { 0.08, 0.82, 1.00 },
        halo = { 0.14, 0.86, 1.00 },
        accent = { 0.10, 0.82, 1.00 },
        cardBgTop = { 0.06, 0.21, 0.31, 1.0 },
        cardBgBot = { 0.03, 0.11, 0.19, 1.0 },
        cardBorder = { 0.18, 0.76, 0.98, 1.0 },
    },
    group = {
        rimTop = { 1.00, 0.88, 0.42, 1.0 },
        rimBot = { 0.78, 0.56, 0.16, 1.0 },
        coreTop = { 0.32, 0.54, 1.00, 1.0 },
        coreBot = { 0.14, 0.28, 0.72, 1.0 },
        lobe = { 0.30, 0.58, 1.00 },
        halo = { 0.44, 0.68, 1.00 },
        accent = { 0.48, 0.68, 1.00 },
        cardBgTop = { 0.11, 0.17, 0.36, 1.0 },
        cardBgBot = { 0.06, 0.09, 0.22, 1.0 },
        cardBorder = { 0.44, 0.64, 1.00, 1.0 },
    },
    raid = {
        rimTop = { 1.00, 0.88, 0.42, 1.0 },
        rimBot = { 0.80, 0.54, 0.14, 1.0 },
        coreTop = { 0.94, 0.46, 0.08, 1.0 },
        coreBot = { 0.62, 0.24, 0.03, 1.0 },
        lobe = { 1.00, 0.52, 0.14 },
        halo = { 1.00, 0.58, 0.20 },
        accent = { 1.00, 0.54, 0.18 },
        cardBgTop = { 0.32, 0.15, 0.04, 1.0 },
        cardBgBot = { 0.18, 0.07, 0.02, 1.0 },
        cardBorder = { 0.96, 0.52, 0.18, 1.0 },
    },
    guild = {
        rimTop = { 1.00, 0.90, 0.44, 1.0 },
        rimBot = { 0.80, 0.56, 0.14, 1.0 },
        coreTop = { 0.18, 0.78, 0.26, 1.0 },
        coreBot = { 0.08, 0.46, 0.14, 1.0 },
        lobe = { 0.22, 0.94, 0.36 },
        halo = { 0.30, 0.98, 0.42 },
        accent = { 0.28, 0.94, 0.40 },
        cardBgTop = { 0.07, 0.26, 0.10, 1.0 },
        cardBgBot = { 0.03, 0.15, 0.06, 1.0 },
        cardBorder = { 0.30, 0.88, 0.40, 1.0 },
    },
    room = {
        rimTop = { 1.00, 0.88, 0.42, 1.0 },
        rimBot = { 0.78, 0.56, 0.16, 1.0 },
        coreTop = { 0.60, 0.32, 0.96, 1.0 },
        coreBot = { 0.36, 0.14, 0.68, 1.0 },
        lobe = { 0.68, 0.38, 1.00 },
        halo = { 0.74, 0.46, 1.00 },
        accent = { 0.74, 0.50, 1.00 },
        cardBgTop = { 0.19, 0.10, 0.33, 1.0 },
        cardBgBot = { 0.10, 0.05, 0.20, 1.0 },
        cardBorder = { 0.70, 0.46, 0.98, 1.0 },
    },
    alert = {
        rimTop = { 1.00, 0.86, 0.34, 1.0 },
        rimBot = { 0.78, 0.56, 0.14, 1.0 },
        coreTop = { 0.90, 0.14, 0.18, 1.0 },
        coreBot = { 0.62, 0.04, 0.08, 1.0 },
        lobe = { 0.96, 0.20, 0.24 },
        halo = { 1.00, 0.26, 0.24 },
        accent = { 1.00, 0.30, 0.32 },
        cardBgTop = { 0.28, 0.07, 0.09, 1.0 },
        cardBgBot = { 0.15, 0.03, 0.05, 1.0 },
        cardBorder = { 0.92, 0.30, 0.32, 1.0 },
    },
    say = {
        rimTop = { 0.92, 0.90, 0.78, 1.0 },
        rimBot = { 0.68, 0.66, 0.54, 1.0 },
        coreTop = { 0.88, 0.90, 0.94, 1.0 },
        coreBot = { 0.58, 0.62, 0.68, 1.0 },
        lobe = { 0.92, 0.94, 0.98 },
        halo = { 0.96, 0.98, 1.00 },
        accent = { 0.94, 0.96, 0.98 },
        cardBgTop = { 0.20, 0.21, 0.24, 1.0 },
        cardBgBot = { 0.11, 0.12, 0.14, 1.0 },
        cardBorder = { 0.78, 0.82, 0.88, 1.0 },
    },
    general = {
        rimTop = { 0.86, 0.78, 0.54, 1.0 },
        rimBot = { 0.58, 0.52, 0.34, 1.0 },
        coreTop = { 0.62, 0.78, 0.98, 1.0 },
        coreBot = { 0.34, 0.48, 0.70, 1.0 },
        lobe = { 0.74, 0.86, 1.00 },
        halo = { 0.78, 0.88, 1.00 },
        accent = { 0.80, 0.90, 1.00 },
        cardBgTop = { 0.15, 0.20, 0.28, 1.0 },
        cardBgBot = { 0.08, 0.11, 0.17, 1.0 },
        cardBorder = { 0.62, 0.78, 0.98, 1.0 },
    },
    pub = {
        rimTop = { 1.00, 0.82, 0.76, 1.0 },
        rimBot = { 0.78, 0.54, 0.48, 1.0 },
        coreTop = { 1.00, 0.75, 0.75, 1.0 },
        coreBot = { 0.72, 0.44, 0.44, 1.0 },
        lobe = { 1.00, 0.78, 0.78 },
        halo = { 1.00, 0.82, 0.82 },
        accent = { 1.00, 0.76, 0.76 },
        cardBgTop = { 0.24, 0.14, 0.14, 1.0 },
        cardBgBot = { 0.14, 0.08, 0.08, 1.0 },
        cardBorder = { 0.96, 0.68, 0.68, 1.0 },
    },
    addons = {
        rimTop = { 1.00, 0.82, 0.36, 1.0 },
        rimBot = { 0.72, 0.52, 0.16, 1.0 },
        coreTop = { 0.96, 0.74, 0.28, 1.0 },
        coreBot = { 0.68, 0.46, 0.12, 1.0 },
        lobe = { 0.98, 0.78, 0.34 },
        halo = { 1.00, 0.82, 0.40 },
        accent = { 0.98, 0.78, 0.38 },
        cardBgTop = { 0.24, 0.17, 0.08, 1.0 },
        cardBgBot = { 0.14, 0.09, 0.04, 1.0 },
        cardBorder = { 0.92, 0.70, 0.28, 1.0 },
    },
    world = {
        rimTop = { 0.42, 0.90, 0.76, 1.0 },
        rimBot = { 0.18, 0.58, 0.48, 1.0 },
        coreTop = { 0.36, 0.84, 0.70, 1.0 },
        coreBot = { 0.14, 0.50, 0.40, 1.0 },
        lobe = { 0.44, 0.90, 0.78 },
        halo = { 0.50, 0.94, 0.82 },
        accent = { 0.44, 0.90, 0.76 },
        cardBgTop = { 0.09, 0.20, 0.18, 1.0 },
        cardBgBot = { 0.05, 0.12, 0.11, 1.0 },
        cardBorder = { 0.36, 0.80, 0.68, 1.0 },
    },
    loot = {
        rimTop = { 0.34, 0.94, 0.50, 1.0 },
        rimBot = { 0.14, 0.58, 0.26, 1.0 },
        coreTop = { 0.28, 0.88, 0.46, 1.0 },
        coreBot = { 0.10, 0.48, 0.20, 1.0 },
        lobe = { 0.36, 0.92, 0.52 },
        halo = { 0.46, 0.96, 0.60 },
        accent = { 0.28, 0.90, 0.46 },
        cardBgTop = { 0.08, 0.19, 0.11, 1.0 },
        cardBgBot = { 0.04, 0.11, 0.06, 1.0 },
        cardBorder = { 0.26, 0.80, 0.42, 1.0 },
    },
    sc = {
        rimTop = { 0.44, 0.72, 1.00, 1.0 },
        rimBot = { 0.18, 0.42, 0.78, 1.0 },
        coreTop = { 0.36, 0.66, 0.98, 1.0 },
        coreBot = { 0.14, 0.36, 0.70, 1.0 },
        lobe = { 0.45, 0.74, 1.00 },
        halo = { 0.56, 0.80, 1.00 },
        accent = { 0.35, 0.66, 1.00 },
        cardBgTop = { 0.08, 0.14, 0.24, 1.0 },
        cardBgBot = { 0.04, 0.08, 0.15, 1.0 },
        cardBorder = { 0.32, 0.60, 0.96, 1.0 },
    },
}

Theme.CHAT_TONES = BADGE_TONES

function Theme:GetChatToneSpec(toneKey)
    local key = type(toneKey) == "string" and toneKey:lower() or "whisper"
    return BADGE_TONES[key] or BADGE_TONES.whisper
end

function Theme:GetChatToneForKind(kind)
    local k = type(kind) == "string" and kind:upper() or ""
    if k == "GENERAL" then
        return "general"
    elseif k == "PUB_CHANNEL" then
        return "pub"
    elseif k == "BN_WHISPER" or k == "BNET" then
        return "bnet"
    elseif k == "GUILD" or k == "OFFICER" then
        return "guild"
    elseif k == "RAID" then
        return "raid"
    elseif k == "PARTY" or k == "GROUP" or k == "INSTANCE_CHAT" or k == "INSTANCE" then
        return "group"
    elseif k == "ROOM" or k == "ALLIANCE" then
        return "room"
    elseif k == "LOCAL_SAY" then
        return "say"
    elseif k == "LOCAL_YELL" then
        return "alert"
    elseif k == "ADDONS" then
        return "addons"
    elseif k == "WORLD" then
        return "world"
    elseif k == "LOOT_LOG" then
        return "loot"
    elseif k == "SC_LOG" then
        return "sc"
    elseif k == "WHISPER" or k == "DIRECT" then
        return "whisper"
    end
    return "whisper"
end

local function ResolveReadableCounterFontSpec(minSize, maxSize, sizeOffset)
    local chatPath, chatSize
    local cf = _G.ChatFrame1
    if cf and cf.GetFont then
        local ok, p, sz = pcall(cf.GetFont, cf)
        if ok and type(p) == "string" and p ~= "" and type(sz) == "number" and sz > 0 then
            chatPath = p
            chatSize = sz
        end
    end
    if not chatSize and _G.ChatFontNormal and _G.ChatFontNormal.GetFont then
        local ok, p, sz = pcall(_G.ChatFontNormal.GetFont, _G.ChatFontNormal)
        if ok then
            if type(p) == "string" and p ~= "" then
                chatPath = chatPath or p
            end
            if type(sz) == "number" and sz > 0 then
                chatSize = sz
            end
        end
    end
    local baseChat = chatSize or 14
    local floorSz = minSize or 14
    local ceilSz = maxSize or 20
    local target = math.floor(baseChat + (sizeOffset or 0) + 0.5)
    if target < floorSz then target = floorSz end
    if target > ceilSz then target = ceilSz end

    -- Prefer Blizzard's wider standard text typeface so thin digits like '1' stay bright white
    -- instead of getting darkened by outline compression on condensed narrow fonts.
    local stdPath = _G.STANDARD_TEXT_FONT
    if (not stdPath or stdPath == "") and _G.GameFontNormal and _G.GameFontNormal.GetFont then
        local ok, p = pcall(_G.GameFontNormal.GetFont, _G.GameFontNormal)
        if ok and type(p) == "string" and p ~= "" then
            stdPath = p
        end
    end
    local fontPath = (type(stdPath) == "string" and stdPath ~= "") and stdPath or chatPath
    if (not fontPath or fontPath == "") and _G.NumberFontNormal and _G.NumberFontNormal.GetFont then
        local ok, p = pcall(_G.NumberFontNormal.GetFont, _G.NumberFontNormal)
        if ok and type(p) == "string" and p ~= "" then
            fontPath = p
        end
    end
    return fontPath, target, baseChat
end

--- Return (fontPath, targetSize, rawChatSize) scaled to be at least WoW chat font size.
function Theme:GetReadableCounterFont(minSize, maxSize, sizeOffset)
    return ResolveReadableCounterFontSpec(minSize, maxSize, sizeOffset)
end

--- Apply crisp, high-contrast chat-scale typography to a notification/queue FontString.
function Theme:ApplyReadableCounterFont(fs, minSize, maxSize, sizeOffset, useOutline)
    if not fs then return end
    local fontPath, targetSz = ResolveReadableCounterFontSpec(minSize, maxSize, sizeOffset)
    local flags = (useOutline ~= false) and "OUTLINE" or ""
    if fontPath and fs.SetFont then
        pcall(fs.SetFont, fs, fontPath, targetSz, flags)
    end
    if fs.SetShadowColor then
        fs:SetShadowColor(0, 0, 0, useOutline == false and 0.85 or 0.45)
        fs:SetShadowOffset(0, -1)
    end
    return targetSz
end

local function CreateCounterPillBand(animFrame, layer, subLevel, inset)
    local capL = animFrame:CreateTexture(nil, layer, nil, subLevel)
    capL:SetTexture(BADGE_CIRCLE_TEX)
    capL:SetTexCoord(0, 0.5, 0, 1)

    local capR = animFrame:CreateTexture(nil, layer, nil, subLevel)
    capR:SetTexture(BADGE_CIRCLE_TEX)
    capR:SetTexCoord(0.5, 1, 0, 1)

    local mid = animFrame:CreateTexture(nil, layer, nil, subLevel)
    mid:SetTexture(WHITE8X8)

    local band = {}
    function band:SetSizeForBadge(totalW, totalH)
        local effThick = math.max(8, (totalH or 24) - (inset or 0))
        local bw = math.max(effThick, (totalW or effThick) - (inset or 0))
        local capW = effThick * 0.5
        local midW = bw - effThick
        capL:SetSize(capW, effThick)
        capL:ClearAllPoints()
        capL:SetPoint("LEFT", animFrame, "CENTER", -bw * 0.5, 0)

        capR:SetSize(capW, effThick)
        capR:ClearAllPoints()
        capR:SetPoint("RIGHT", animFrame, "CENTER", bw * 0.5, 0)

        if midW > 0.25 then
            mid:SetSize(midW + 0.8, effThick)
            mid:ClearAllPoints()
            mid:SetPoint("CENTER", animFrame, "CENTER", 0, 0)
            mid:Show()
        else
            mid:Hide()
        end
    end

    function band:SetSolidColor(r, g, b, a)
        capL:SetVertexColor(r, g, b, a or 1)
        capR:SetVertexColor(r, g, b, a or 1)
        mid:SetVertexColor(r, g, b, a or 1)
    end

    function band:SetVerticalGradient(cTop, cBot)
        if capL.SetGradient and CreateColor then
            if not gradColorA then gradColorA = CreateColor(0, 0, 0, 1) end
            if not gradColorB then gradColorB = CreateColor(0, 0, 0, 1) end
            gradColorA:SetRGBA(cBot[1], cBot[2], cBot[3], cBot[4] or 1)
            gradColorB:SetRGBA(cTop[1], cTop[2], cTop[3], cTop[4] or 1)
            capL:SetVertexColor(1, 1, 1, 1)
            capR:SetVertexColor(1, 1, 1, 1)
            mid:SetVertexColor(1, 1, 1, 1)
            pcall(capL.SetGradient, capL, "VERTICAL", gradColorA, gradColorB)
            pcall(capR.SetGradient, capR, "VERTICAL", gradColorA, gradColorB)
            pcall(mid.SetGradient, mid, "VERTICAL", gradColorA, gradColorB)
        else
            local r = (cTop[1] + cBot[1]) * 0.5
            local g = (cTop[2] + cBot[2]) * 0.5
            local b = (cTop[3] + cBot[3]) * 0.5
            local a = ((cTop[4] or 1) + (cBot[4] or 1)) * 0.5
            band:SetSolidColor(r, g, b, a)
        end
    end

    return band
end

--- Create a high-contrast, chat-font-scaled pill/circle notification counter badge.
function Theme:CreateCounterBadge(parent, opts)
    opts = opts or {}
    local minFontSize = opts.minFontSize or 14
    local maxFontSize = opts.maxFontSize or 20
    local fontScaleOffset = opts.fontScaleOffset or 0
    local _, initialFontSz = ResolveReadableCounterFontSpec(minFontSize, maxFontSize, fontScaleOffset)
    local h = math.max(opts.height or 24, initialFontSz + 8)
    local maxNum = opts.maxNum or 99
    local baseHaloAlpha = opts.haloAlpha or 0.48
    local allowPulse = opts.noPulse ~= true

    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(h, h)
    b:EnableMouse(false)
    if b.SetClipsChildren then
        b:SetClipsChildren(false)
    end
    b._baseHeight = h
    b._maxNum = maxNum
    b._minFontSize = minFontSize
    b._maxFontSize = maxFontSize
    b._fontScaleOffset = fontScaleOffset
    b._tone = "whisper"
    b._count = 0
    b._isMulti = false
    b._multiTones = nil
    b._pulseEnabled = allowPulse
    b._popUntil = 0
    b._fusionBurstUntil = 0
    b._pulsePhase = 0
    b._swirlAngle = 0.55
    b._curW = h
    b._curH = h

    local anim = CreateFrame("Frame", nil, b)
    anim:SetSize(h, h)
    anim:SetPoint("CENTER", b, "CENTER", 0, 0)
    anim:EnableMouse(false)
    b.anim = anim

    local halo = anim:CreateTexture(nil, "BACKGROUND", nil, -2)
    halo:SetTexture(BADGE_GLOW_TEX)
    halo:SetBlendMode("ADD")
    halo:SetPoint("CENTER", anim, "CENTER", 0, 0)
    halo:SetSize(h + 12, h + 12)
    halo:SetAlpha(baseHaloAlpha)
    b.halo = halo

    local shadowBand = CreateCounterPillBand(anim, "BACKGROUND", -1, -2)
    shadowBand:SetSolidColor(0.04, 0.03, 0.04, 0.96)
    b.shadowBand = shadowBand

    local rimBand = CreateCounterPillBand(anim, "ARTWORK", 0, 0)
    b.rimBand = rimBand

    local coreBand = CreateCounterPillBand(anim, "ARTWORK", 2, 3)
    b.coreBand = coreBand

    local txt = anim:CreateFontString(nil, "OVERLAY")
    if txt.SetDrawLayer then
        txt:SetDrawLayer("OVERLAY", 7)
    end
    txt:SetPoint("CENTER", anim, "CENTER", 0.5, 0)
    txt:SetJustifyH("CENTER")
    if txt.SetJustifyV then
        txt:SetJustifyV("MIDDLE")
    end
    txt:SetWordWrap(false)
    txt:SetTextColor(1, 1, 1, 1)
    b.text = txt

    local function SyncFont(charLen)
        local drop = (charLen and charLen >= 3) and 1 or 0
        local floorSz = math.max(13, minFontSize - drop)
        local fontPath, targetSz = ResolveReadableCounterFontSpec(floorSz, maxFontSize, fontScaleOffset - drop)
        if b._curFontPath ~= fontPath or b._curFontSize ~= targetSz then
            b._curFontPath = fontPath
            b._curFontSize = targetSz
            if fontPath and txt.SetFont then
                pcall(txt.SetFont, txt, fontPath, targetSz, "OUTLINE")
            end
            if txt.SetShadowColor then
                txt:SetShadowColor(0, 0, 0, 0.45)
                txt:SetShadowOffset(0, -1)
            end
        end
        return targetSz
    end

    local function ApplyToneColors(toneKey)
        local spec = BADGE_TONES[toneKey] or BADGE_TONES.whisper
        rimBand:SetVerticalGradient(spec.rimTop, spec.rimBot)
        coreBand:SetVerticalGradient(spec.coreTop, spec.coreBot)
        halo:SetVertexColor(spec.halo[1], spec.halo[2], spec.halo[3], 1)
    end

    local function EnsureFusionVisuals()
        if b._fusion then
            return b._fusion
        end
        local mask = anim.CreateMaskTexture and anim:CreateMaskTexture() or nil
        if mask then
            mask:SetTexture(BADGE_MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetPoint("CENTER", anim, "CENTER", 0, 0)
            mask:SetSize(math.max(12, h - 3), math.max(12, h - 3))
        end
        local lobes = {}
        for i = 1, 6 do
            local outer = anim:CreateTexture(nil, "ARTWORK", nil, 3)
            outer:SetTexture(BADGE_GLOW_TEX)
            outer:SetBlendMode("BLEND")
            if mask then outer:AddMaskTexture(mask) end
            outer:Hide()

            local inner = anim:CreateTexture(nil, "ARTWORK", nil, 4)
            inner:SetTexture(BADGE_GLOW_TEX)
            inner:SetBlendMode("BLEND")
            if mask then inner:AddMaskTexture(mask) end
            inner:Hide()

            local aura = anim:CreateTexture(nil, "BACKGROUND", nil, -2)
            aura:SetTexture(BADGE_GLOW_TEX)
            aura:SetBlendMode("ADD")
            aura:Hide()

            lobes[i] = { outer = outer, inner = inner, aura = aura }
        end

        local vignette = anim:CreateTexture(nil, "ARTWORK", nil, 6)
        vignette:SetTexture(BADGE_GLOW_TEX)
        vignette:SetBlendMode("BLEND")
        vignette:SetVertexColor(0.03, 0.02, 0.05, 0.36)
        vignette:SetPoint("CENTER", anim, "CENTER", 0, 0)
        if mask then vignette:AddMaskTexture(mask) end
        vignette:Hide()

        local flash = anim:CreateTexture(nil, "OVERLAY", nil, 5)
        flash:SetTexture(BADGE_GLOW_TEX)
        flash:SetBlendMode("ADD")
        flash:SetVertexColor(1.0, 0.96, 0.86, 0)
        flash:SetPoint("CENTER", anim, "CENTER", 0, 0)
        flash:Hide()

        b._fusion = {
            mask = mask,
            lobes = lobes,
            vignette = vignette,
            flash = flash,
        }
        return b._fusion
    end

    local function HideFusionVisuals()
        local fz = b._fusion
        if not fz then return end
        for i = 1, 6 do
            local lb = fz.lobes[i]
            lb._vis = false
            lb._auraVis = false
            lb.outer:Hide()
            lb.inner:Hide()
            lb.aura:Hide()
        end
        fz._vigVis = false
        fz.vignette:Hide()
        fz.flash:Hide()
    end

    local function PositionFusionLobes(angleOffset)
        local fz = b._fusion
        local tones = b._multiTones
        if not (fz and b._isMulti and tones and #tones >= 2) then
            return
        end
        local bw = b._curW or h
        local bh = b._curH or h
        local coreW = math.max(12, bw - 3)
        local coreH = math.max(12, bh - 3)
        local sizeDirty = (fz._lastW ~= bw or fz._lastH ~= bh or fz._lastPulse ~= b._pulseEnabled)
        if sizeDirty then
            fz._lastW = bw
            fz._lastH = bh
            fz._lastPulse = b._pulseEnabled
            if fz.mask then
                fz.mask:SetSize(coreW, coreH)
            end
            fz.vignette:SetSize(coreW * 0.78, coreH * 0.78)
        end

        local count = math.min(6, #tones)
        local step = (math.pi * 2) / count
        local rx = coreW * 0.36
        local ry = coreH * 0.36
        local outerW, outerH = coreW * 1.92, coreH * 1.92
        local innerW, innerH = coreW * 1.36, coreH * 1.36
        local auraW, auraH = bw + 12, bh + 12
        local auraAlpha = b._pulseEnabled and (baseHaloAlpha * 0.72) or (baseHaloAlpha * 0.42)

        for i = 1, 6 do
            local lb = fz.lobes[i]
            if i <= count then
                local ang = angleOffset + (i - 1) * step
                local cosA = math.cos(ang)
                local sinA = math.sin(ang)
                local ox = math.floor(cosA * rx + 0.5)
                local oy = math.floor(sinA * ry + 0.5)
                if sizeDirty then
                    lb.outer:SetSize(outerW, outerH)
                    lb.inner:SetSize(innerW, innerH)
                end
                if sizeDirty or lb._lastOx ~= ox or lb._lastOy ~= oy then
                    lb._lastOx = ox
                    lb._lastOy = oy
                    -- Update single CENTER anchor in-place without rebuilding layout anchors.
                    lb.outer:SetPoint("CENTER", anim, "CENTER", ox, oy)
                    lb.inner:SetPoint("CENTER", anim, "CENTER", ox, oy)
                end
                if not lb._vis then
                    lb._vis = true
                    lb.outer:Show()
                    lb.inner:Show()
                end

                if b._pulseEnabled then
                    if sizeDirty then
                        lb.aura:SetSize(auraW, auraH)
                        lb.aura:SetAlpha(auraAlpha)
                    end
                    local ax = math.floor(cosA * 4.5 + 0.5)
                    local ay = math.floor(sinA * 4.5 + 0.5)
                    if sizeDirty or lb._lastAx ~= ax or lb._lastAy ~= ay then
                        lb._lastAx = ax
                        lb._lastAy = ay
                        lb.aura:SetPoint("CENTER", anim, "CENTER", ax, ay)
                    end
                    if not lb._auraVis then
                        lb._auraVis = true
                        lb.aura:Show()
                    end
                elseif lb._auraVis ~= false then
                    lb._auraVis = false
                    lb.aura:Hide()
                end
            elseif lb._vis ~= false or lb._auraVis ~= false then
                lb._vis = false
                lb._auraVis = false
                lb.outer:Hide()
                lb.inner:Hide()
                lb.aura:Hide()
            end
        end
        if not fz._vigVis then
            fz._vigVis = true
            fz.vignette:Show()
        end
    end

    local function EnsureHaloNativePulse()
        if b._haloPulseAg then return b._haloPulseAg end
        if not (halo and halo.CreateAnimationGroup) then return nil end
        local okAg, ag = pcall(halo.CreateAnimationGroup, halo)
        if not okAg or not ag then return nil end
        pcall(ag.SetLooping, ag, "BOUNCE")
        local okAnim, alphaAnim = pcall(ag.CreateAnimation, ag, "Alpha")
        if okAnim and alphaAnim then
            if alphaAnim.SetFromAlpha then alphaAnim:SetFromAlpha(0.28) end
            if alphaAnim.SetToAlpha then alphaAnim:SetToAlpha(1.0) end
            if alphaAnim.SetDuration then alphaAnim:SetDuration(0.85) end
            if alphaAnim.SetSmoothing then alphaAnim:SetSmoothing("IN_OUT") end
        end
        local okS, scaleAnim = pcall(ag.CreateAnimation, ag, "Scale")
        if okS and scaleAnim then
            if scaleAnim.SetScaleFrom then
                pcall(scaleAnim.SetScaleFrom, scaleAnim, 0.94, 0.94)
            elseif scaleAnim.SetFromScale then
                pcall(scaleAnim.SetFromScale, scaleAnim, 0.94, 0.94)
            end
            if scaleAnim.SetScaleTo then
                pcall(scaleAnim.SetScaleTo, scaleAnim, 1.22, 1.22)
            elseif scaleAnim.SetToScale then
                pcall(scaleAnim.SetToScale, scaleAnim, 1.22, 1.22)
            end
            if scaleAnim.SetOrigin then pcall(scaleAnim.SetOrigin, scaleAnim, "CENTER", 0, 0) end
            if scaleAnim.SetDuration then scaleAnim:SetDuration(0.85) end
            if scaleAnim.SetSmoothing then scaleAnim:SetSmoothing("IN_OUT") end
        end
        b._haloPulseAg = ag
        return ag
    end

    local function StopHaloNativePulse()
        if b._haloPulseAg and b._haloPulseAg.Stop then
            pcall(b._haloPulseAg.Stop, b._haloPulseAg)
        end
    end

    local function StopAnimLoop()
        anim:SetScript("OnUpdate", nil)
        b._animAccum = 0
        anim:SetScale(1)
        if b._fusion and b._fusion.flash then
            b._fusion.flash:Hide()
        end
        if b._isMulti then
            StopHaloNativePulse()
            halo:Hide()
            PositionFusionLobes(b._swirlAngle or 0.55)
        elseif b:IsVisible() and b._count > 0 and b._pulseEnabled then
            halo:SetAlpha(math.max(0.32, math.min(0.96, baseHaloAlpha * 1.45)))
            halo:Show()
            local ag = EnsureHaloNativePulse()
            if ag and ag.IsPlaying and not ag:IsPlaying() then
                pcall(ag.Play, ag)
            end
        else
            StopHaloNativePulse()
            halo:SetAlpha(b._pulseEnabled and baseHaloAlpha or (baseHaloAlpha * 0.65))
        end
    end

    local function DriveAnimLoop(_, dt)
        if not (b:IsVisible() and b._count > 0) then
            StopAnimLoop()
            return
        end
        local now = (GetTime and GetTime()) or 0
        local popping = (b._popUntil or 0) > now
        local bursting = (b._fusionBurstUntil or 0) > now
        local swirling = (b._isMulti == true) and (b._pulseEnabled == true)
        if not popping and not bursting and not swirling then
            StopAnimLoop()
            return
        end
        local stepDt = dt or 0
        b._animAccum = (b._animAccum or 0) + stepDt
        local minStep = (popping or bursting) and 0.033 or 0.15
        if b._animAccum < minStep then
            return
        end
        stepDt = b._animAccum
        b._animAccum = 0
        local delta = math.min(stepDt, 0.10)

        if popping then
            local popDur = bursting and 0.34 or 0.24
            local rem = math.max(0, math.min(1, (b._popUntil - now) / popDur))
            local amp = bursting and 0.24 or 0.14
            anim:SetScale(1 + amp * math.sin(rem * math.pi))
        else
            anim:SetScale(1)
        end

        if swirling then
            StopHaloNativePulse()
            local spinSpeed = 0.42
            if bursting then
                local bRem = math.max(0, math.min(1, (b._fusionBurstUntil - now) / 0.56))
                spinSpeed = spinSpeed + 4.8 * (bRem * bRem)
                if b._fusion and b._fusion.flash then
                    local prog = 1 - bRem
                    local fSize = ((b._curW or h) * (0.65 + 1.85 * prog))
                    b._fusion.flash:SetSize(fSize, fSize)
                    b._fusion.flash:SetAlpha(math.max(0, (1 - prog) * 0.92))
                    b._fusion.flash:Show()
                end
            elseif b._fusion and b._fusion.flash then
                b._fusion.flash:Hide()
            end
            b._swirlAngle = ((b._swirlAngle or 0.55) + delta * spinSpeed) % (math.pi * 2)
            PositionFusionLobes(b._swirlAngle)
            halo:Hide()
        else
            if b._fusion and b._fusion.flash then
                b._fusion.flash:Hide()
            end
            if b._pulseEnabled then
                halo:SetAlpha(math.max(0.32, math.min(0.96, baseHaloAlpha * 1.45)))
                halo:Show()
                local ag = EnsureHaloNativePulse()
                if ag and ag.IsPlaying and not ag:IsPlaying() then
                    pcall(ag.Play, ag)
                end
            else
                StopHaloNativePulse()
                halo:SetAlpha(baseHaloAlpha * 0.65)
            end
        end
    end

    local function RefreshAnimLoop()
        local now = (GetTime and GetTime()) or 0
        local needsScriptDrive = b:IsVisible() and b._count > 0 and (
            (b._isMulti and b._pulseEnabled)
            or ((b._popUntil or 0) > now)
            or ((b._fusionBurstUntil or 0) > now)
        )
        if needsScriptDrive then
            if b._isMulti then
                StopHaloNativePulse()
            end
            if not anim:GetScript("OnUpdate") then
                anim:SetScript("OnUpdate", DriveAnimLoop)
            end
        else
            StopAnimLoop()
        end
    end

    b:HookScript("OnShow", RefreshAnimLoop)
    b:HookScript("OnHide", StopAnimLoop)

    local function ApplyMetricLayout(lbl)
        local targetSz = SyncFont(#lbl) or 14
        local effH = math.max(b._baseHeight, targetSz + 9)
        txt:SetText(lbl)

        local strW = 0
        if txt.GetUnboundedStringWidth then
            strW = txt:GetUnboundedStringWidth() or 0
        elseif txt.GetStringWidth then
            strW = txt:GetStringWidth() or 0
        end

        local w
        if #lbl <= 1 then
            w = math.max(effH, math.ceil(strW + 10))
        else
            w = math.max(effH + ((#lbl == 2) and 8 or 14), math.ceil(strW + 13))
        end

        b._curW = w
        b._curH = effH
        b:SetSize(w, effH)
        anim:SetSize(w, effH)
        halo:SetSize(w + 12, effH + 12)
        shadowBand:SetSizeForBadge(w, effH)
        rimBand:SetSizeForBadge(w, effH)
        coreBand:SetSizeForBadge(w, effH)
        return w, effH
    end

    function b:SetTone(toneKey)
        local key = type(toneKey) == "string" and toneKey:lower() or "whisper"
        local clean = BADGE_TONES[key] and key or "whisper"
        self._tone = clean
        if not self._isMulti then
            ApplyToneColors(clean)
        end
    end

    function b:SetPulseEnabled(enabled)
        self._pulseEnabled = allowPulse and (enabled ~= false)
        if not self._pulseEnabled then
            halo:Hide()
        elseif not self._isMulti then
            halo:Show()
        end
        if self._isMulti then
            PositionFusionLobes(self._swirlAngle or 0.55)
        end
        RefreshAnimLoop()
    end

    function b:TriggerFusionBurst()
        if not GetTime then return end
        local now = GetTime()
        self._fusionBurstUntil = now + 0.56
        self._popUntil = now + 0.34
        RefreshAnimLoop()
    end

    function b:SetCount(count, toneKey)
        local n = math.floor(tonumber(count) or 0)
        local resolvedTone = toneKey and (type(toneKey) == "string" and BADGE_TONES[toneKey:lower()] and toneKey:lower() or "whisper") or (self._tone or "whisper")
        if n <= 0 and not self._isMulti and (self._count or 0) == 0 and not self:IsShown() then
            return
        end
        if n > 0 and not self._isMulti and self._count == n and self._tone == resolvedTone and self:IsShown() then
            return
        end
        self._isMulti = false
        self._multiTones = nil
        HideFusionVisuals()
        if self._pulseEnabled then
            halo:Show()
        end
        if toneKey then
            self:SetTone(toneKey)
        else
            ApplyToneColors(self._tone or "whisper")
        end
        if n <= 0 then
            self._count = 0
            self._popUntil = 0
            self._fusionBurstUntil = 0
            txt:SetText("")
            StopAnimLoop()
            self:Hide()
            return
        end

        local prev = self._count or 0
        self._count = n
        local lbl = (n > self._maxNum) and (tostring(self._maxNum) .. "+") or tostring(n)
        ApplyMetricLayout(lbl)

        self:Show()
        if n > prev and prev >= 0 and self:IsVisible() and GetTime then
            self._popUntil = GetTime() + 0.24
        end
        RefreshAnimLoop()
    end

    function b:SetCountMulti(count, tonesList, triggerBurst)
        local cleanTones = {}
        local seen = {}
        if type(tonesList) == "table" then
            for _, rawTone in ipairs(tonesList) do
                local key = type(rawTone) == "string" and rawTone:lower() or nil
                if key and BADGE_TONES[key] and not seen[key] then
                    seen[key] = true
                    cleanTones[#cleanTones + 1] = key
                    if #cleanTones >= 6 then break end
                end
            end
        end

        if #cleanTones <= 1 then
            self:SetCount(count, cleanTones[1] or self._tone or "whisper")
            return
        end

        local n = math.floor(tonumber(count) or 0)
        if n <= 0 then
            self:SetCount(0)
            return
        end

        local prev = self._count or 0
        self._isMulti = true
        self._multiTones = cleanTones
        self._tone = cleanTones[1]
        self._count = n

        local fz = EnsureFusionVisuals()
        rimBand:SetVerticalGradient({ 1.00, 0.90, 0.46, 1.0 }, { 0.80, 0.56, 0.14, 1.0 })
        coreBand:SetSolidColor(0.11, 0.10, 0.15, 1.0)
        halo:Hide()

        for i = 1, 6 do
            local lb = fz.lobes[i]
            local tKey = cleanTones[i]
            if tKey then
                local spec = BADGE_TONES[tKey] or BADGE_TONES.whisper
                local lc = spec.lobe or spec.accent
                local hc = spec.halo or lc
                lb.outer:SetVertexColor(lc[1], lc[2], lc[3], 1.0)
                lb.inner:SetVertexColor(lc[1], lc[2], lc[3], 0.96)
                lb.aura:SetVertexColor(hc[1], hc[2], hc[3], 1.0)
            else
                lb.outer:Hide()
                lb.inner:Hide()
                lb.aura:Hide()
            end
        end

        local lbl = (n > self._maxNum) and (tostring(self._maxNum) .. "+") or tostring(n)
        ApplyMetricLayout(lbl)
        PositionFusionLobes(self._swirlAngle or 0.55)

        self:Show()
        if triggerBurst then
            self:TriggerFusionBurst()
        elseif n > prev and prev >= 0 and self:IsVisible() and GetTime then
            self._popUntil = GetTime() + 0.24
        end
        RefreshAnimLoop()
    end

    ApplyToneColors("whisper")
    if not allowPulse then
        halo:Hide()
        b._pulseEnabled = false
    end
    activeCounterBadges[b] = true
    EnsureCounterBadgeFontSync()
    SyncFont(1)
    b:Hide()
    return b
end

--- Standardized compact [SC] quick-control button anchored beside or inside official Blizzard windows.
function Theme:CreateOfficialQuickButton(parent, opts)
    opts = opts or {}
    local sz = math.max(16, math.min(26, tonumber(opts.size) or 20))
    local btn = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    btn:SetSize(sz, sz)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if btn.SetClipsChildren then
        btn:SetClipsChildren(false)
    end

    local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetAllPoints()
    bg:SetTexture(WHITE8X8)
    bg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    btn._solidBg = bg

    local icon = btn:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    icon:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\icon")
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    btn.icon = icon

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    hl:SetAlpha(0.45)
    btn.hl = hl

    local dot = btn:CreateTexture(nil, "OVERLAY", nil, 3)
    dot:SetSize(math.max(6, math.floor(sz * 0.36)), math.max(6, math.floor(sz * 0.36)))
    dot:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, -1)
    dot:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\dot")
    btn.statusDot = dot

    function btn:SetStatusState(state)
        local nextSt = state or "active"
        if self._statusState == nextSt then
            return
        end
        self._statusState = nextSt
        if self._statusState == "off" then
            self.statusDot:SetVertexColor(0.55, 0.58, 0.64, 1.0)
            self.icon:SetDesaturated(true)
            self.icon:SetAlpha(0.72)
        elseif self._statusState == "partial" then
            self.statusDot:SetVertexColor(0.98, 0.76, 0.22, 1.0)
            self.icon:SetDesaturated(false)
            self.icon:SetAlpha(0.94)
        else
            self.statusDot:SetVertexColor(0.24, 0.88, 0.46, 1.0)
            self.icon:SetDesaturated(false)
            self.icon:SetAlpha(1.0)
        end
    end

    function btn:RefreshTheme()
        local p = Theme:GetPalette()
        local pKey = tostring(p and p.key or "dark")
        if self._scQuickThemeKey ~= pKey or self._scHoveredBorder then
            self._scQuickThemeKey = pKey
            self._scHoveredBorder = nil
            local sc = Theme._SC
            local gold = p.textGold or p.accent or sc.quickGoldFb
            local wbg = p.windowBg or sc.quickBgFb
            self._solidBg:SetVertexColor(wbg[1], wbg[2], wbg[3], 1.0)
            if self.SetBackdrop then
                if self._scAppliedBackdrop ~= BACKDROP_SPEC then
                    self:SetBackdrop(BACKDROP_SPEC)
                    self._scAppliedBackdrop = BACKDROP_SPEC
                end
                self:SetBackdropColor(wbg[1], wbg[2], wbg[3], 1.0)
                self:SetBackdropBorderColor(gold[1], gold[2], gold[3], 0.92)
            end
        end
        if type(opts.getStatusState) == "function" then
            self:SetStatusState(opts.getStatusState())
        else
            self:SetStatusState(self._statusState or "active")
        end
    end

    btn:SetScript("OnEnter", function(selfBtn)
        local p = Theme:GetPalette()
        local gold = p.textGold or p.accent or { 0.95, 0.78, 0.35 }
        if selfBtn.SetBackdropBorderColor then
            selfBtn._scHoveredBorder = true
            selfBtn:SetBackdropBorderColor(1.0, 0.88, 0.42, 1.0)
        end
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, opts.tooltipAnchor or "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("SocialCentral — " .. tostring(opts.title or L["Official Window"]), gold[1], gold[2], gold[3])
        if type(opts.getTooltipLines) == "function" then
            local lines = opts.getTooltipLines()
            if type(lines) == "table" then
                for _, ln in ipairs(lines) do
                    if type(ln) == "table" then
                        if ln.right ~= nil then
                            GameTooltip:AddDoubleLine(tostring(ln.left or ""), tostring(ln.right or ""), ln.lr or 0.78, ln.lg or 0.84, ln.lb or 0.92, ln.rr or 0.92, ln.rg or 0.96, ln.rb or 1.0)
                        else
                            GameTooltip:AddLine(tostring(ln.text or ln[1] or ""), ln.r or 0.85, ln.g or 0.88, ln.b or 0.94, true)
                        end
                    elseif type(ln) == "string" and ln ~= "" then
                        GameTooltip:AddLine(ln, 0.85, 0.88, 0.94, true)
                    end
                end
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Click: Toggle features or disable here"], 0.48, 0.86, 1.0, true)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function(selfBtn)
        selfBtn:RefreshTheme()
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
    end)

    btn:SetScript("OnClick", function(selfBtn, mouseBtn)
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
        if MenuUtil and MenuUtil.CreateContextMenu and type(opts.buildMenu) == "function" then
            local menuObj = MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                opts.buildMenu(root, selfBtn, mouseBtn)
                if Theme.AttachMenuElevationToRoot then
                    Theme:AttachMenuElevationToRoot(root, selfBtn)
                end
            end)
            if Theme.ElevateMenuObject then
                Theme:ElevateMenuObject(menuObj, selfBtn)
            end
        elseif type(opts.onFallbackClick) == "function" then
            opts.onFallbackClick(selfBtn, mouseBtn)
        elseif ns.Settings and ns.Settings.Open then
            ns.Settings:Open()
        end
    end)

    btn:RefreshTheme()
    Theme:RegisterListener(function()
        if btn and btn.RefreshTheme then
            btn:RefreshTheme()
        end
    end)
    return btn
end

local hookedBlizzMenuFrames = setmetatable({}, { __mode = "k" })

local function IsSocialCentralFrame(frame)
    if not frame then
        return false
    end
    if frame.IsForbidden then
        local okF, forb = pcall(frame.IsForbidden, frame)
        if not okF or forb then
            return false
        end
    end
    if Theme._overlayModals and Theme._overlayModals[frame] == true then
        return true
    end
    if frame.GetName then
        local okN, name = pcall(frame.GetName, frame)
        if okN and type(name) == "string" and name:sub(1, 13) == "SocialCentral" then
            return true
        end
    end
    if frame == _G.SocialCentralFrame
        or frame == _G.SocialCentralQuickReplyFrame
        or frame == _G.SocialCentralLFGStandaloneHost
        or frame == _G.SocialCentralSettingsFrame
    then
        return true
    end
    return false
end

local function IsSocialCentralMenuOwner(owner)
    local cur = owner
    local depth = 0
    while cur and depth < 16 do
        depth = depth + 1
        if cur.IsForbidden then
            local okF, forb = pcall(cur.IsForbidden, cur)
            if not okF or forb then
                return false
            end
        end
        if IsSocialCentralFrame(cur) then
            return true
        end
        cur = cur.GetParent and cur:GetParent() or nil
    end
    return false
end

local function IsSafeAccessibleMenuFrame(frame, allowProtected)
    if type(frame) ~= "table" or (ns.Safe and ns.Safe.IsSecret and ns.Safe.IsSecret(frame)) then
        return false
    end
    local safeMethodBool = ns.Safe and ns.Safe.MethodBool
    if frame.IsForbidden and safeMethodBool and safeMethodBool(frame, "IsForbidden") ~= false then
        return false
    end
    if (not allowProtected) and frame.IsProtected and safeMethodBool and safeMethodBool(frame, "IsProtected") ~= false then
        return false
    end
    return true
end

local function IsSafeFrameShown(frame, allowProtected)
    if not IsSafeAccessibleMenuFrame(frame, allowProtected) then
        return false
    end
    return ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(frame, "IsShown") == true or false
end

local function IsRealUiFrame(obj)
    if type(obj) ~= "table" or not obj.GetObjectType then
        return false
    end
    local okT, objType = pcall(obj.GetObjectType, obj)
    return okT and type(objType) == "string" and objType ~= ""
end

local function SafeReadMenuField(tbl, key)
    return tbl[key]
end

local function ExtractRealMenuFrame(obj)
    if not obj then
        return nil
    end
    if IsRealUiFrame(obj) then
        return obj
    end
    if type(obj) == "table" then
        if type(obj.GetMenu) == "function" then
            local okM, m = pcall(obj.GetMenu, obj)
            if okM and IsRealUiFrame(m) then
                return m
            end
        end
        if type(obj.GetFrame) == "function" then
            local okF, f = pcall(obj.GetFrame, obj)
            if okF and IsRealUiFrame(f) then
                return f
            end
        end
        local okV, cand = pcall(SafeReadMenuField, obj, "menu")
        if okV and IsRealUiFrame(cand) then return cand end
        okV, cand = pcall(SafeReadMenuField, obj, "frame")
        if okV and IsRealUiFrame(cand) then return cand end
        okV, cand = pcall(SafeReadMenuField, obj, "rootMenu")
        if okV and IsRealUiFrame(cand) then return cand end
        okV, cand = pcall(SafeReadMenuField, obj, "menuFrame")
        if okV and IsRealUiFrame(cand) then return cand end
    end
    return nil
end

local function GetOwnerOverlayLevel(owner)
    local cur = owner
    local depth = 0
    local best = 0
    while cur and depth < 16 do
        depth = depth + 1
        if cur.IsForbidden then
            local okF, forb = pcall(cur.IsForbidden, cur)
            if not okF or forb then
                break
            end
        end
        if cur.IsShown and cur.GetFrameStrata and cur.GetFrameLevel then
            local okSh, sh = pcall(cur.IsShown, cur)
            local okSt, st = pcall(cur.GetFrameStrata, cur)
            local safeSh = okSh and ((ns.Safe and ns.Safe.Bool and ns.Safe.Bool(sh)) == true)
            local safeSt = okSt and ((ns.Safe and ns.Safe.String and ns.Safe.String(st)) == "FULLSCREEN_DIALOG")
            if safeSh and safeSt then
                local okLvl, lvl = pcall(cur.GetFrameLevel, cur)
                local safeLvl = okLvl and (ns.Safe and ns.Safe.Number and ns.Safe.Number(lvl)) or nil
                if safeLvl and safeLvl > best then
                    best = safeLvl
                end
            end
        end
        if cur == _G.UIParent then
            break
        end
        cur = cur.GetParent and cur:GetParent() or nil
    end
    return best
end

function Theme:GetHighestShownOverlayLevel(owner)
    local best = owner and GetOwnerOverlayLevel(owner) or 0
    if self._overlayModals then
        for m in pairs(self._overlayModals) do
            if IsSafeFrameShown(m, true) and m.GetFrameStrata and m.GetFrameLevel then
                local okSt, strata = pcall(m.GetFrameStrata, m)
                if okSt and strata == "FULLSCREEN_DIALOG" then
                    local okLvl, lvl = pcall(m.GetFrameLevel, m)
                    if okLvl and type(lvl) == "number" and lvl > best then
                        best = lvl
                    end
                end
            end
        end
    end
    return best
end

local function IsAnyBlizzardMenuOpenNow()
    local mgr = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager() or nil
    if mgr then
        if ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(mgr, "IsAnyMenuOpen") == true then
            return true
        end
        if mgr.GetOpenMenu then
            local okG, om = pcall(mgr.GetOpenMenu, mgr)
            if okG and om ~= nil then
                return true
            end
        end
    end
    if Theme._knownBlizzMenuFrames then
        for mf in pairs(Theme._knownBlizzMenuFrames) do
            if IsSafeFrameShown(mf, true) then
                return true
            end
        end
    end
    for i = 1, 3 do
        local ddl = _G["DropDownList" .. i]
        if IsSafeFrameShown(ddl, true) then
            return true
        end
    end
    return false
end

local function RestoreYieldedOverlayModals()
    local yielded = Theme._yieldedOverlayModals
    if not yielded then
        return
    end
    if Theme._menuYieldWatcher and Theme._menuYieldWatcher.SetScript then
        Theme._menuYieldWatcher:SetScript("OnUpdate", nil)
        Theme._menuYieldWatcher:Hide()
    end
    local inCombat = _G.InCombatLockdown and _G.InCombatLockdown()
    if inCombat then
        return
    end
    for m, saved in pairs(yielded) do
        yielded[m] = nil
        if IsSafeAccessibleMenuFrame(m, false) then
            if saved.strata and m.SetFrameStrata then
                pcall(m.SetFrameStrata, m, saved.strata)
            end
            if saved.level and m.SetFrameLevel then
                pcall(m.SetFrameLevel, m, saved.level)
            end
        end
    end
end

local function YieldOverlayModalsForOpaqueMenu(owner, targetYieldStrata)
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        return false
    end
    if not Theme._yieldedOverlayModals then
        Theme._yieldedOverlayModals = setmetatable({}, { __mode = "k" })
    end
    local yieldStrata = targetYieldStrata or "HIGH"
    local yieldedAny = false
    local function YieldOne(m)
        if not (m and IsSafeFrameShown(m, false)) then
            return
        end
        if m == _G.WorldMapFrame or m == _G.UIParent then
            return
        end
        local okSt, st = pcall(m.GetFrameStrata, m)
        if not (okSt and st == "FULLSCREEN_DIALOG") then
            return
        end
        local okLvl, lvl = pcall(m.GetFrameLevel, m)
        if not Theme._yieldedOverlayModals[m] then
            Theme._yieldedOverlayModals[m] = {
                strata = st,
                level = (okLvl and type(lvl) == "number") and lvl or 850,
            }
        end
        if m.SetFrameStrata then
            pcall(m.SetFrameStrata, m, yieldStrata)
        end
        if m.SetFrameLevel then
            pcall(m.SetFrameLevel, m, 500)
        end
        yieldedAny = true
    end

    if Theme._overlayModals then
        for m in pairs(Theme._overlayModals) do
            YieldOne(m)
        end
    end
    if owner then
        local cur = owner
        local depth = 0
        while cur and depth < 16 do
            depth = depth + 1
            if cur.IsForbidden then
                local okF, forb = pcall(cur.IsForbidden, cur)
                if not okF or forb then break end
            end
            local parent = cur.GetParent and cur:GetParent() or nil
            if parent == _G.UIParent then
                if IsSocialCentralFrame(cur) then
                    YieldOne(cur)
                end
                break
            end
            cur = parent
        end
    end

    if yieldedAny then
        if not Theme._menuYieldWatcher and _G.CreateFrame and _G.UIParent then
            local wf = _G.CreateFrame("Frame", nil, _G.UIParent)
            wf:SetSize(1, 1)
            wf:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", -10, 10)
            wf:Hide()
            wf._onUpdateFn = function(selfW, elapsed)
                selfW._acc = (selfW._acc or 0) + (elapsed or 0)
                if selfW._acc < 0.08 then
                    return
                end
                selfW._acc = 0
                local now = (_G.GetTime and _G.GetTime()) or 0
                if (now - (selfW._startedAt or 0)) > 12 or (_G.InCombatLockdown and _G.InCombatLockdown()) or (not IsAnyBlizzardMenuOpenNow()) then
                    RestoreYieldedOverlayModals()
                end
            end
            Theme._menuYieldWatcher = wf
        end
        local wf = Theme._menuYieldWatcher
        if wf then
            wf._startedAt = (_G.GetTime and _G.GetTime()) or 0
            wf._acc = 0
            wf:Show()
            if wf:GetScript("OnUpdate") ~= wf._onUpdateFn then
                wf:SetScript("OnUpdate", wf._onUpdateFn)
            end
        end
    end
    return yieldedAny
end

local function RestoreElevatedMenuFrame(mf)
    if not (mf and mf._scMenuElevated) then
        return
    end
    mf._scMenuElevated = nil
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        return
    end
    if not IsSafeAccessibleMenuFrame(mf, false) then
        return
    end
    if mf._scMenuOrigFixedStrata ~= nil and mf.SetFixedFrameStrata then
        pcall(mf.SetFixedFrameStrata, mf, mf._scMenuOrigFixedStrata)
    end
    if mf._scMenuOrigFixedLevel ~= nil and mf.SetFixedFrameLevel then
        pcall(mf.SetFixedFrameLevel, mf, mf._scMenuOrigFixedLevel)
    end
    if mf._scMenuOrigStrata and mf.SetFrameStrata then
        pcall(mf.SetFrameStrata, mf, mf._scMenuOrigStrata)
    end
    if type(mf._scMenuOrigLevel) == "number" and mf.SetFrameLevel then
        pcall(mf.SetFrameLevel, mf, mf._scMenuOrigLevel)
    end
    mf._scMenuOrigStrata = nil
    mf._scMenuOrigLevel = nil
    mf._scMenuOrigFixedStrata = nil
    mf._scMenuOrigFixedLevel = nil
end

local function ElevateDirectMenuChildrenVararg(minLevel, ...)
    local n = select("#", ...)
    for i = 1, n do
        local child = select(i, ...)
        if child and IsSafeFrameShown(child, false) and child.GetFrameLevel and child.SetFrameLevel then
            local okL, lvl = pcall(child.GetFrameLevel, child)
            if okL and type(lvl) == "number" and lvl < minLevel then
                if child.SetFixedFrameLevel then
                    pcall(child.SetFixedFrameLevel, child, false)
                end
                pcall(child.SetFrameLevel, child, minLevel + 1)
            end
        end
    end
end

local function ElevateSingleMenuFrame(mf, minLevel, topOverlay, depth)
    if not IsSafeFrameShown(mf, false) then
        return false
    end
    if IsSocialCentralFrame(mf) then
        return false
    end
    if not Theme._knownBlizzMenuFrames then
        Theme._knownBlizzMenuFrames = setmetatable({}, { __mode = "k" })
    end
    Theme._knownBlizzMenuFrames[mf] = true

    if not mf._scMenuElevated then
        local okSt, origSt = pcall(mf.GetFrameStrata, mf)
        local okLvl, origLvl = pcall(mf.GetFrameLevel, mf)
        mf._scMenuOrigStrata = okSt and origSt or nil
        mf._scMenuOrigLevel = (okLvl and type(origLvl) == "number") and origLvl or nil
        if mf.HasFixedFrameStrata then
            local okFs, fs = pcall(mf.HasFixedFrameStrata, mf)
            mf._scMenuOrigFixedStrata = okFs and fs or nil
        end
        if mf.HasFixedFrameLevel then
            local okFl, fl = pcall(mf.HasFixedFrameLevel, mf)
            mf._scMenuOrigFixedLevel = okFl and fl or nil
        end
    end
    mf._scMenuElevated = true

    if mf.SetFixedFrameStrata then
        pcall(mf.SetFixedFrameStrata, mf, false)
    end
    if mf.SetFixedFrameLevel then
        pcall(mf.SetFixedFrameLevel, mf, false)
    end

    local useTooltipStrata = (topOverlay or 0) >= 9450
    if not useTooltipStrata then
        if mf.SetFrameStrata then
            pcall(mf.SetFrameStrata, mf, "FULLSCREEN_DIALOG")
        end
        if mf.SetFrameLevel then
            pcall(mf.SetFrameLevel, mf, minLevel)
        end
        if mf.SetToplevel then
            pcall(mf.SetToplevel, mf, true)
        end
        if mf.Raise then
            pcall(mf.Raise, mf)
        end
        if mf.GetChildren then
            ElevateDirectMenuChildrenVararg(minLevel, mf:GetChildren())
        end
        local okSt2, curSt = pcall(mf.GetFrameStrata, mf)
        local okL2, curLvl = pcall(mf.GetFrameLevel, mf)
        if not (okSt2 and curSt == "FULLSCREEN_DIALOG" and okL2 and type(curLvl) == "number" and curLvl > (topOverlay or 0)) then
            useTooltipStrata = true
        end
    end

    if useTooltipStrata then
        if mf.SetFrameStrata then
            pcall(mf.SetFrameStrata, mf, "TOOLTIP")
        end
        if mf.SetFrameLevel then
            pcall(mf.SetFrameLevel, mf, 1 + ((depth or 0) * 5))
        end
        if mf.Raise then
            pcall(mf.Raise, mf)
        end
        if _G.GameTooltip and IsSafeFrameShown(_G.GameTooltip, false) and _G.GameTooltip.Raise then
            pcall(_G.GameTooltip.Raise, _G.GameTooltip)
        end
    end

    if not hookedBlizzMenuFrames[mf] and mf.HookScript then
        hookedBlizzMenuFrames[mf] = true
        mf:HookScript("OnShow", function(selfMf)
            local mgr = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager() or nil
            local anyOverlay = Theme:GetHighestShownOverlayLevel() > 0
            if Theme._lastMenuWasSocialCentral or anyOverlay or ((ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(mgr, "IsAnyMenuOpen") == true) and (Theme._menuElevationUntil or 0) >= ((_G.GetTime and _G.GetTime()) or 0)) then
                Theme:ElevateOpenBlizzardMenus()
            end
        end)
        mf:HookScript("OnHide", function(selfMf)
            RestoreElevatedMenuFrame(selfMf)
            if Theme._yieldedOverlayModals and not IsAnyBlizzardMenuOpenNow() then
                RestoreYieldedOverlayModals()
            end
        end)
    end

    local okVfSt, vfSt = pcall(mf.GetFrameStrata, mf)
    local okVfL, vfLvl = pcall(mf.GetFrameLevel, mf)
    if okVfSt and vfSt == "TOOLTIP" then
        return true
    end
    return okVfSt and vfSt == "FULLSCREEN_DIALOG" and okVfL and type(vfLvl) == "number" and vfLvl > (topOverlay or 0)
end

local function LooksLikeBlizzardMenuContainer(frame, openMenu)
    if not IsSafeAccessibleMenuFrame(frame, false) then
        return false
    end
    if IsSocialCentralFrame(frame) then
        return false
    end
    if Theme._knownBlizzMenuFrames and Theme._knownBlizzMenuFrames[frame] == true then
        return true
    end
    if openMenu and frame == openMenu then
        return true
    end
    if type(frame.GetMenuDescription) == "function"
        or frame.menuDescription ~= nil
        or type(frame.SetMenuDescription) == "function"
        or type(frame.SendMenuClosed) == "function"
        or type(frame.ReinitializeAll) == "function"
        or type(frame.GetOwnerRegion) == "function"
        or type(frame.GetRootMenu) == "function"
        or type(frame.OpenSubmenu) == "function"
        or type(frame.CloseSubmenu) == "function"
        or (frame.compositor ~= nil and type(frame.Close) == "function")
    then
        return true
    end
    if frame.GetName then
        local okN, name = pcall(frame.GetName, frame)
        if okN and type(name) == "string" then
            if name:match("^DropDownList%d+$") then
                return true
            end
            return false
        end
        if okN and name == nil and frame.ScrollBox ~= nil and (frame.Background ~= nil or type(frame.Close) == "function") then
            local okSt, st = pcall(frame.GetFrameStrata, frame)
            if okSt and (st == "FULLSCREEN_DIALOG" or st == "DIALOG" or st == "TOOLTIP") then
                return true
            end
        end
    end
    return false
end

Theme._elevateMenuSubtreeChildrenVararg = Theme._elevateMenuSubtreeChildrenVararg or function(baseLevel, topOverlay, depth, seen, ...)
    local n = select("#", ...)
    local count = 0
    for i = 1, n do
        local child = select(i, ...)
        if child and not seen[child] and IsSafeFrameShown(child, false) and LooksLikeBlizzardMenuContainer(child, nil) and Theme._elevateMenuSubtree then
            count = count + Theme._elevateMenuSubtree(child, baseLevel, topOverlay, depth + 1, seen)
        end
    end
    return count
end

Theme._callElevateMenuSubtreeChildren = Theme._callElevateMenuSubtreeChildren or function(rootFrame, baseLevel, topOverlay, depth, seen)
    return Theme._elevateMenuSubtreeChildrenVararg(baseLevel, topOverlay, depth, seen, rootFrame:GetChildren())
end

local function ElevateMenuSubtree(rootFrame, baseLevel, topOverlay, depth, seen)
    if not IsSafeAccessibleMenuFrame(rootFrame, false) or seen[rootFrame] or depth > 6 then
        return 0
    end
    seen[rootFrame] = true
    local count = ElevateSingleMenuFrame(rootFrame, baseLevel + (depth * 25), topOverlay, depth) and 1 or 0
    if rootFrame.GetChildren then
        local okC, subCount = pcall(Theme._callElevateMenuSubtreeChildren, rootFrame, baseLevel, topOverlay, depth, seen)
        if okC and type(subCount) == "number" then
            count = count + subCount
        end
    end
    return count
end
Theme._elevateMenuSubtree = ElevateMenuSubtree

local function ElevateUiParentChildrenVararg(seen, openMenu, baseLevel, topOverlay, depth, ...)
    local n = select("#", ...)
    local count = 0
    for i = 1, n do
        local child = select(i, ...)
        if child and not seen[child] and IsSafeFrameShown(child, false) and LooksLikeBlizzardMenuContainer(child, openMenu) then
            count = count + ElevateMenuSubtree(child, baseLevel, topOverlay, depth, seen)
            depth = depth + 1
        end
    end
    return count
end

--- Walk up from any live Blizzard Menu child widget (from AddInitializer) to its top-level menu container and elevate it.
function Theme:ElevateMenuFromChild(childFrame, owner)
    if not childFrame then
        return false
    end
    local cur = childFrame
    local container = nil
    local depth = 0
    while cur and depth < 18 do
        depth = depth + 1
        if cur.IsForbidden then
            local okF, forb = pcall(cur.IsForbidden, cur)
            if not okF or forb then
                return false
            end
        end
        local parent = cur.GetParent and cur:GetParent() or nil
        if parent == _G.UIParent or parent == nil then
            container = cur
            break
        end
        cur = parent
    end
    if not (container and IsRealUiFrame(container) and not IsSocialCentralFrame(container)) then
        return false
    end
    if not self._knownBlizzMenuFrames then
        self._knownBlizzMenuFrames = setmetatable({}, { __mode = "k" })
    end
    self._knownBlizzMenuFrames[container] = true
    local topOverlay = self:GetHighestShownOverlayLevel(owner)
    if topOverlay <= 0 then
        return false
    end
    local baseLevel = math.min(9750, math.max(9500, topOverlay + 150))
    local ok = ElevateSingleMenuFrame(container, baseLevel, topOverlay, 0)
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, function()
            if IsSafeFrameShown(container, false) then
                local liveTop = Theme:GetHighestShownOverlayLevel(owner)
                if liveTop > 0 then
                    ElevateSingleMenuFrame(container, math.min(9750, math.max(9500, liveTop + 150)), liveTop, 0)
                end
            end
        end)
    end
    return ok
end

--- Attach a zero-taint Blizzard_Menu initializer so the live menu container is discovered and elevated directly.
function Theme:AttachMenuElevationInitializer(elemDesc, owner)
    if not (elemDesc and type(elemDesc.AddInitializer) == "function") then
        return
    end
    pcall(elemDesc.AddInitializer, elemDesc, function(frame, _desc, menuObj)
        if frame then
            Theme:ElevateMenuFromChild(frame, owner)
        end
        if menuObj then
            local realMenu = ExtractRealMenuFrame(menuObj)
            if realMenu then
                Theme:ElevateMenuFromChild(realMenu, owner)
            end
        end
    end)
end

--- Attach elevation initializer directly to a MenuUtil rootDescription when supported.
function Theme:AttachMenuElevationToRoot(root, owner)
    if not root then
        return
    end
    if type(root.AddInitializer) == "function" then
        self:AttachMenuElevationInitializer(root, owner)
    end
    if type(root.EnumerateElementDescriptions) == "function" then
        local okE, firstElem = pcall(function()
            for _, elem in root:EnumerateElementDescriptions() do
                return elem
            end
            return nil
        end)
        if okE and firstElem then
            self:AttachMenuElevationInitializer(firstElem, owner)
        end
    end
end

--- Elevate a menu object returned by MenuUtil.CreateContextMenu and run the full menu pass.
function Theme:ElevateMenuObject(menuObj, owner)
    local realMenu = ExtractRealMenuFrame(menuObj)
    if realMenu then
        if not self._knownBlizzMenuFrames then
            self._knownBlizzMenuFrames = setmetatable({}, { __mode = "k" })
        end
        self._knownBlizzMenuFrames[realMenu] = true
    end
    self:ElevateOpenBlizzardMenus(owner)
end

--- Raise open Blizzard Menu / DropDownList popups (and submenus) above all SocialCentral modals.
function Theme:ElevateOpenBlizzardMenus(owner)
    local topOverlay = self:GetHighestShownOverlayLevel(owner)
    if topOverlay <= 0 then
        return 0
    end
    local baseLevel = math.min(9750, math.max(9500, topOverlay + 150))
    local seen = {}
    local elevatedCount = 0
    local detectedMenuStrata = nil
    local mgr = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager() or nil
    local rawOpenMenu = nil
    if mgr and type(mgr.GetOpenMenu) == "function" then
        local okG, resG = pcall(mgr.GetOpenMenu, mgr)
        if okG then rawOpenMenu = resG end
    end
    local openMenu = ExtractRealMenuFrame(rawOpenMenu)
    local rawMgrField = nil
    if mgr then
        local okF, resF = pcall(SafeReadMenuField, mgr, "openMenu")
        if okF then rawMgrField = resF end
    end
    local mgrFieldMenu = ExtractRealMenuFrame(rawMgrField)
    local rawRootMenu = nil
    if mgr and type(mgr.GetOpenRootMenu) == "function" then
        local okR, resR = pcall(mgr.GetOpenRootMenu, mgr)
        if okR then rawRootMenu = resR end
    end
    local rootMenu = ExtractRealMenuFrame(rawRootMenu)

    local function RecordStrataIfKnown(f)
        if detectedMenuStrata or not (f and IsSafeFrameShown(f, true) and f.GetFrameStrata) then
            return
        end
        local okSt, st = pcall(f.GetFrameStrata, f)
        if okSt and type(st) == "string" then
            detectedMenuStrata = st
        end
    end

    if self._knownBlizzMenuFrames then
        local depth = 0
        for mf in pairs(self._knownBlizzMenuFrames) do
            if IsSafeFrameShown(mf, false) and not seen[mf] then
                elevatedCount = elevatedCount + ElevateMenuSubtree(mf, baseLevel, topOverlay, depth, seen)
                depth = depth + 1
            else
                RecordStrataIfKnown(mf)
            end
        end
    end

    if openMenu then
        if IsSafeFrameShown(openMenu, false) and not seen[openMenu] then
            elevatedCount = elevatedCount + ElevateMenuSubtree(openMenu, baseLevel, topOverlay, 0, seen)
        else
            RecordStrataIfKnown(openMenu)
        end
    end
    if mgrFieldMenu then
        if IsSafeFrameShown(mgrFieldMenu, false) and not seen[mgrFieldMenu] then
            elevatedCount = elevatedCount + ElevateMenuSubtree(mgrFieldMenu, baseLevel, topOverlay, 0, seen)
        else
            RecordStrataIfKnown(mgrFieldMenu)
        end
    end
    if rootMenu then
        if IsSafeFrameShown(rootMenu, false) and not seen[rootMenu] then
            elevatedCount = elevatedCount + ElevateMenuSubtree(rootMenu, baseLevel, topOverlay, 0, seen)
        else
            RecordStrataIfKnown(rootMenu)
        end
    end

    local okList, mgrOpenMenus = false, nil
    if mgr then
        okList, mgrOpenMenus = pcall(SafeReadMenuField, mgr, "openMenus")
    end
    if okList and type(mgrOpenMenus) == "table" then
        for idx, rawOm in ipairs(mgrOpenMenus) do
            local om = ExtractRealMenuFrame(rawOm)
            if om and IsSafeFrameShown(om, false) and not seen[om] then
                elevatedCount = elevatedCount + ElevateMenuSubtree(om, baseLevel, topOverlay, math.max(0, idx - 1), seen)
            elseif om then
                RecordStrataIfKnown(om)
            end
        end
    end

    if _G.UIParent and _G.UIParent.GetChildren then
        local depth = (elevatedCount > 0 and 1) or 0
        elevatedCount = elevatedCount + ElevateUiParentChildrenVararg(seen, openMenu or mgrFieldMenu or rootMenu, baseLevel, topOverlay, depth, _G.UIParent:GetChildren())
    end

    for i = 1, 3 do
        local ddl = _G["DropDownList" .. i]
        if IsSafeFrameShown(ddl, false) and not seen[ddl] then
            if ElevateSingleMenuFrame(ddl, baseLevel + ((i - 1) * 25), topOverlay, i - 1) then
                elevatedCount = elevatedCount + 1
            end
        end
    end

    -- Tier-2 fail-safe: if a Blizzard menu is open over our FULLSCREEN_DIALOG modal and could not be raised
    -- (e.g., protected/opaque MenuProxy frame), temporarily yield our unprotected modal below the menu until it closes.
    if elevatedCount == 0 and IsAnyBlizzardMenuOpenNow() then
        local yieldStrata = (detectedMenuStrata == "FULLSCREEN_DIALOG") and "FULLSCREEN" or "HIGH"
        YieldOverlayModalsForOpaqueMenu(owner, yieldStrata)
    elseif elevatedCount > 0 and self._yieldedOverlayModals then
        RestoreYieldedOverlayModals()
    end

    return elevatedCount
end

local function OnBlizzardMenuTriggered(owner)
    if ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return
    end
    local isSC = IsSocialCentralMenuOwner(owner) or (Theme:GetHighestShownOverlayLevel(owner) > 0)
    Theme._lastMenuWasSocialCentral = isSC and true or false
    if not isSC then
        Theme._menuElevationUntil = nil
        return
    end
    Theme._menuElevationUntil = ((_G.GetTime and _G.GetTime()) or 0) + 2.5
    Theme:ElevateOpenBlizzardMenus(owner)
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, function()
            if Theme._lastMenuWasSocialCentral or Theme:GetHighestShownOverlayLevel(owner) > 0 then
                Theme:ElevateOpenBlizzardMenus(owner)
            end
        end)
    end
end

function Theme:InstallGlobalMenuElevationHooks()
    if self._menuHooksInstalled then
        return
    end
    self._menuHooksInstalled = true
    if type(_G.hooksecurefunc) ~= "function" then
        return
    end
    if _G.MenuUtil and type(_G.MenuUtil.CreateContextMenu) == "function" then
        self._hookedCreateContextMenu = true
        _G.hooksecurefunc(_G.MenuUtil, "CreateContextMenu", function(owner)
            OnBlizzardMenuTriggered(owner)
        end)
    end
    local mgr = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager() or nil
    if mgr then
        if type(mgr.OpenContextMenu) == "function" then
            self._hookedMgrOpenContextMenu = true
            _G.hooksecurefunc(mgr, "OpenContextMenu", function(_, owner)
                OnBlizzardMenuTriggered(owner)
            end)
        end
        if type(mgr.OpenMenu) == "function" then
            self._hookedMgrOpenMenu = true
            _G.hooksecurefunc(mgr, "OpenMenu", function(_, owner)
                OnBlizzardMenuTriggered(owner)
            end)
        end
    end
    if type(_G.ToggleDropDownMenu) == "function" then
        self._hookedToggleDropDownMenu = true
        _G.hooksecurefunc("ToggleDropDownMenu", function(_, _, dropDownFrame)
            OnBlizzardMenuTriggered(dropDownFrame)
        end)
    end
end

Theme:InstallGlobalMenuElevationHooks()

if ns.RegisterEvent then
    ns.RegisterEvent(Theme, "PLAYER_LOGIN", function()
        if not Theme._hookedCreateContextMenu and _G.MenuUtil and type(_G.MenuUtil.CreateContextMenu) == "function" and type(_G.hooksecurefunc) == "function" then
            Theme._hookedCreateContextMenu = true
            _G.hooksecurefunc(_G.MenuUtil, "CreateContextMenu", function(owner)
                OnBlizzardMenuTriggered(owner)
            end)
        end
        local mgr = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager() or nil
        if mgr and type(_G.hooksecurefunc) == "function" then
            if not Theme._hookedMgrOpenContextMenu and type(mgr.OpenContextMenu) == "function" then
                Theme._hookedMgrOpenContextMenu = true
                _G.hooksecurefunc(mgr, "OpenContextMenu", function(_, owner)
                    OnBlizzardMenuTriggered(owner)
                end)
            end
            if not Theme._hookedMgrOpenMenu and type(mgr.OpenMenu) == "function" then
                Theme._hookedMgrOpenMenu = true
                _G.hooksecurefunc(mgr, "OpenMenu", function(_, owner)
                    OnBlizzardMenuTriggered(owner)
                end)
            end
        end
    end)
    ns.RegisterEvent(Theme, "DISPLAY_SIZE_CHANGED", function()
        Theme:QueueViewportChanged()
    end)
    ns.RegisterEvent(Theme, "UI_SCALE_CHANGED", function()
        Theme:QueueViewportChanged()
    end)
    ns.RegisterEvent(Theme, "PLAYER_REGEN_ENABLED", function()
        if Theme._yieldedOverlayModals and not IsAnyBlizzardMenuOpenNow() then
            RestoreYieldedOverlayModals()
        end
    end)
end

function Theme:GetChatVisualStyle()
    local raw = ns and ns.db and ns.db.settings and ns.db.settings.chatVisualStyle
    if raw == "bubbles" or raw == "compact" or raw == "official" then
        return raw
    end
    return "official"
end

function Theme:IsOfficialChatVisualStyle()
    return self:GetChatVisualStyle() == "official"
end

function Theme:SetChatVisualStyle(styleKey)
    local nextStyle = (styleKey == "bubbles" and "bubbles")
        or (styleKey == "compact" and "compact")
        or "official"
    if ns and ns.db and ns.db.settings then
        ns.db.settings.chatVisualStyle = nextStyle
    end
    self:NotifyChanged()
    if ns and ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
        ns:Emit("CHAT_UPDATED")
    end
end

function Theme:BuildOfficialChatInlineLine(opts)
    if type(opts) ~= "table" then
        return ""
    end
    local tsPart = tostring(opts.tsPart or "")
    local genTag = tostring(opts.genTagPart or "")
    local delLink = tostring(opts.delLink or "")
    local mentionBadges = tostring(opts.mentionBadges or "")
    local senderLbl = tostring(opts.senderLbl or "")
    local senderSuffix = tostring(opts.senderSuffix or "")
    local bodyTxt = tostring(opts.bodyTxt or "")
    local tickPart = tostring(opts.tickPart or "")
    local tKind = opts.threadKind
    local gTag = tostring(opts.generalTag or "")

    local bodyHex = "|cffffffff"
    if tKind == "WHISPER" then
        bodyHex = opts.isIncoming and "|cffff80ff" or "|cffffaaff"
    elseif tKind == "BN_WHISPER" then
        bodyHex = opts.isIncoming and "|cff4cebff" or "|cff9cf4ff"
    elseif tKind == "PARTY" or tKind == "INSTANCE_CHAT" then
        bodyHex = "|cffaaaaff"
    elseif tKind == "RAID" then
        bodyHex = "|cffff7f00"
    elseif tKind == "GUILD" then
        bodyHex = "|cff40ff40"
    elseif tKind == "OFFICER" then
        bodyHex = "|cff40c040"
    elseif tKind == "ALLIANCE" or tKind == "ROOM" then
        bodyHex = "|cffc9a6ff"
    elseif tKind == "LOCAL_YELL" or opts.msgKind == "LOCAL_YELL" or opts.msgKind == "YELL" then
        bodyHex = "|cffff4040"
    elseif opts.msgKind == "EMOTE" then
        bodyHex = "|cffff8040"
    elseif tKind == "GENERAL" and gTag ~= "" then
        local tagCol = gTag:match("^(|c%x%x%x%x%x%x%x%x)")
        if tagCol and tagCol ~= "|cff6e7681" and tagCol ~= "|cff8b949e" and tagCol ~= "|cff7f8a9c" then
            bodyHex = tagCol
        end
    end
    local coloredBody = (ns.Chat and ns.Chat.WrapColorPreservingResets)
        and ns.Chat:WrapColorPreservingResets(bodyTxt, bodyHex)
        or bodyTxt
    local senderFormatted
    if opts.skipSenderBrackets or tKind == "NOTES" or senderLbl == "" then
        senderFormatted = senderLbl .. senderSuffix
    else
        senderFormatted = bodyHex .. "[|r" .. senderLbl .. bodyHex .. "]|r" .. senderSuffix
    end

    local sepColon = (senderFormatted ~= "") and (bodyHex .. ": |r") or ""
    return tsPart .. genTag .. delLink .. mentionBadges .. senderFormatted .. sepColon .. coloredBody .. tickPart
end

do
    local STREAM_TEXT_X_HEAD = 11
    local STREAM_TEXT_X_CONT = 11
    local STREAM_TEXT_PAD_RIGHT = 11
    local STREAM_TURN_PAD_TOP = 6
    local STREAM_TURN_PAD_BOT = 6
    local STREAM_HEADER_GAP = 3
    local STREAM_LINE_GAP = 2
    local STREAM_TURN_GAP = 7
    local STREAM_DIVIDER_GAP = 3
    local STREAM_BUBBLE_MARGIN_X = 9
    local BUBBLE_RIM_PX = 1
    local BUBBLE_TAIL_W = 7
    local BUBBLE_TAIL_H = 9
    local BUBBLE_CORNER_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bubble-corner"
    local BUBBLE_RIM_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bubble-rim-corner"
    local BUBBLE_TAIL_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bubble-tail"
    local EMPTY_DIV_OPTS = {}

    local function ResolveStreamStyleMetrics(styleKey)
        if styleKey == "official" then
            -- padTop, padBot, lineGap, headerGap, turnGap, textX, padRight, isInline, useBubbles
            return 1, 1, 1, 1, 2, 4, 4, true, false
        elseif styleKey == "compact" then
            return 4, 4, 2, 2, 5, 10, 8, true, false
        end
        return STREAM_TURN_PAD_TOP, STREAM_TURN_PAD_BOT, STREAM_LINE_GAP, STREAM_HEADER_GAP, STREAM_TURN_GAP, STREAM_TEXT_X_HEAD, STREAM_TEXT_PAD_RIGHT, false, true
    end

    local function SetBubbleChromeShown(c, show)
        if not c or c._scChromeShown == show then
            return
        end
        c._scChromeShown = show
        local fn = show and "Show" or "Hide"
        if c.fills then
            for i = 1, 3 do
                if c.fills[i] and c.fills[i][fn] then c.fills[i][fn](c.fills[i]) end
            end
        end
        if c.edges then
            for i = 1, 4 do
                if c.edges[i] and c.edges[i][fn] then c.edges[i][fn](c.edges[i]) end
            end
        end
        if c.rimCorners then
            for i = 1, 4 do
                if c.rimCorners[i] and c.rimCorners[i][fn] then c.rimCorners[i][fn](c.rimCorners[i]) end
            end
        end
        if c.cornerFills then
            for i = 1, 4 do
                if c.cornerFills[i] and c.cornerFills[i][fn] then c.cornerFills[i][fn](c.cornerFills[i]) end
            end
        end
        if c.tailTex and c.tailTex[fn] then c.tailTex[fn](c.tailTex) end
        if c.sheenStrip and c.sheenStrip[fn] then c.sheenStrip[fn](c.sheenStrip) end
    end

    local function ReleaseStreamItem(vp, it)
        if type(it) ~= "table" then return end
        if it.lines and vp._linesArrPool then
            local lines = it.lines
            local ePool = vp._lineEntryPool
            for j = 1, #lines do
                local ln = lines[j]
                if ln then
                    ln.msgIdx, ln.threadKey, ln.ts, ln.text = nil, nil, nil, nil
                    ln.isHeader, ln.isContinuation, ln.xOffset, ln.textWidth, ln.naturalTextW, ln.yOffset, ln.height, ln.wrappedRows = nil, nil, nil, nil, nil, nil, nil, nil
                    if ePool and #ePool < 48 then
                        ePool[#ePool + 1] = ln
                    end
                    lines[j] = nil
                end
            end
            if #vp._linesArrPool < 24 then
                vp._linesArrPool[#vp._linesArrPool + 1] = lines
            end
        end
        it.kind, it.isSelf, it.hasMention, it.barColor, it.senderKey, it.startTs, it.lines = nil, nil, nil, nil, nil, nil, nil
        it.text, it.isGroup, it.isUnread, it.isNotice, it.accentRgb, it.r, it.g, it.b = nil, nil, nil, nil, nil, nil, nil, nil
        it.isOtherAddon, it.sourceAddon = nil, nil
        it.yTop, it.yBottom, it.height, it.textHeight, it.bubbleW, it.bubbleTextW = nil, nil, nil, nil, nil, nil
        if vp._itemPool and #vp._itemPool < 24 then
            vp._itemPool[#vp._itemPool + 1] = it
        end
    end

    local function ComputeStreamLineMetrics(fs, rawText, maxInnerWidth, fontSize, cacheTbl, cacheBucketKey)
        local txt = rawText or ""
        local maxW = math.max(80, math.floor(maxInnerWidth or 80))
        if cacheTbl and cacheBucketKey then
            local bucket = cacheTbl[cacheBucketKey]
            local hit = bucket and bucket[txt]
            if hit then
                return hit[1], hit[2], hit[3]
            end
        end
        if fs._scLastWordWrap ~= false and fs.SetWordWrap then
            fs._scLastWordWrap = false
            fs:SetWordWrap(false)
        end
        if fs.SetHeight and fs._scLastHZero ~= true then
            fs._scLastHZero = true
            fs:SetHeight(0)
        end
        if fs._scLastSetW ~= 2048 then
            fs._scLastSetW = 2048
            fs:SetWidth(2048)
        end
        fs:SetText(txt)
        local naturalW = math.ceil((fs.GetStringWidth and fs:GetStringWidth()) or 0)
        local effW = math.max(24, math.min(maxW, naturalW + 4))
        local measuredH
        local linePx = math.max(10, math.ceil(fontSize or 12))
        if (naturalW + 4) < maxW and not txt:find("\n", 1, true) then
            measuredH = (fs.GetStringHeight and fs:GetStringHeight()) or fontSize or 12
        else
            if fs._scLastWordWrap ~= true and fs.SetWordWrap then
                fs._scLastWordWrap = true
                fs:SetWordWrap(true)
            end
            -- Measure 1px narrower when wrapping at max width so subpixel UI scaling cannot add an extra uncounted line.
            local wrapMeasW = (effW >= maxW) and math.max(24, effW - 1) or effW
            if fs._scLastSetW ~= wrapMeasW then
                fs._scLastSetW = wrapMeasW
                fs:SetWidth(wrapMeasW)
            end
            fs:SetText(txt)
            measuredH = (fs.GetStringHeight and fs:GetStringHeight()) or fontSize or 12
        end
        local totalPx = math.max(linePx, math.ceil(measuredH))
        local wrappedRows = math.max(1, math.floor((totalPx / math.max(1, linePx)) + 0.35))
        if cacheTbl and cacheBucketKey then
            local bucket = cacheTbl[cacheBucketKey]
            if not bucket then
                local bCount = cacheTbl._bucketCount or 0
                if bCount >= 2 then
                    for oldKey in pairs(cacheTbl) do
                        cacheTbl[oldKey] = nil
                    end
                    bCount = 0
                end
                bucket = {}
                cacheTbl[cacheBucketKey] = bucket
                cacheTbl._bucketCount = bCount + 1
                cacheTbl._counts = cacheTbl._counts or {}
                cacheTbl._counts[cacheBucketKey] = 0
            end
            local cnt = cacheTbl._counts[cacheBucketKey] or 0
            if cnt >= 80 then
                bucket = {}
                cacheTbl[cacheBucketKey] = bucket
                cnt = 0
            end
            if not bucket[txt] then
                cnt = cnt + 1
                cacheTbl._counts[cacheBucketKey] = cnt
            end
            bucket[txt] = { totalPx, wrappedRows, effW }
        end
        return totalPx, wrappedRows, effW
    end

    local function CreateChatBubbleChrome(bubbleBox)
        local c = {}
        -- Non-overlapping interior fill bands (zero double-alpha seams during idle fade)
        local topFill = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 2)
        topFill:SetTexture(WHITE8X8)
        local botFill = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 2)
        botFill:SetTexture(WHITE8X8)
        local midFill = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 2)
        midFill:SetTexture(WHITE8X8)
        c.fills = { topFill, botFill, midFill }
        c.topFill = topFill
        c.botFill = botFill
        c.midFill = midFill

        -- Subtle Chromie-inspired inner top cushion sheen
        local sheenStrip = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 3)
        sheenStrip:SetTexture(WHITE8X8)
        c.sheenStrip = sheenStrip

        -- Soft 1px outer contour edges (strictly outside interior fill, zero harsh border)
        local topEdge = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 0)
        topEdge:SetTexture(WHITE8X8)
        local botEdge = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 0)
        botEdge:SetTexture(WHITE8X8)
        local leftEdge = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 0)
        leftEdge:SetTexture(WHITE8X8)
        local rightEdge = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 0)
        rightEdge:SetTexture(WHITE8X8)
        c.edges = { topEdge, botEdge, leftEdge, rightEdge }
        c.topEdge = topEdge
        c.botEdge = botEdge
        c.leftEdge = leftEdge
        c.rightEdge = rightEdge

        -- 4 pixel-clean quarter-circle corners & matching 1px outer rim arcs (no nested SetClipsChildren)
        local cornerSpecs = {
            { anc = "TOPLEFT",    ox = -1, oy =  1, tc = { 0, 1, 0, 1 } },
            { anc = "TOPRIGHT",   ox =  1, oy =  1, tc = { 1, 0, 0, 1 } },
            { anc = "BOTTOMLEFT", ox = -1, oy = -1, tc = { 0, 1, 1, 0 } },
            { anc = "BOTTOMRIGHT",ox =  1, oy = -1, tc = { 1, 0, 1, 0 } },
        }
        c.cornerFills = {}
        c.rimCorners = {}
        for i = 1, 4 do
            local sp = cornerSpecs[i]
            local cfTex = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 2)
            cfTex:SetPoint(sp.anc, bubbleBox, sp.anc, 0, 0)
            cfTex:SetTexture(BUBBLE_CORNER_TEX)
            cfTex:SetTexCoord(sp.tc[1], sp.tc[2], sp.tc[3], sp.tc[4])

            local rcTex = bubbleBox:CreateTexture(nil, "BACKGROUND", nil, 0)
            rcTex:SetPoint(sp.anc, bubbleBox, sp.anc, sp.ox * BUBBLE_RIM_PX, sp.oy * BUBBLE_RIM_PX)
            rcTex:SetTexture(BUBBLE_RIM_TEX)
            rcTex:SetTexCoord(sp.tc[1], sp.tc[2], sp.tc[3], sp.tc[4])

            c.cornerFills[i] = cfTex
            c.rimCorners[i] = rcTex
        end

        -- Seamless Chromie-style curved comic speech tail (mirrored cleanly for self vs incoming)
        local tailTex = bubbleBox:CreateTexture(nil, "ARTWORK", nil, 1)
        tailTex:SetSize(BUBBLE_TAIL_W, BUBBLE_TAIL_H)
        tailTex:SetTexture(BUBBLE_TAIL_TEX)
        c.tailTex = tailTex

        return c
    end

    local function LayoutChatBubbleChrome(c, bubbleBox, bubbleW, bubbleH, isSelfTurn)
        if not c then return end
        local r = math.max(5, math.min(10, math.floor((bubbleH - BUBBLE_TAIL_H) * 0.5), math.floor(bubbleW * 0.28)))
        local sideKey = isSelfTurn and "R" or "L"
        local rChanged = (c._lastR ~= r)
        local sideChanged = (c._lastTailSide ~= sideKey)
        if rChanged then
            c._lastR = r
            local rimSize = r + BUBBLE_RIM_PX
            for i = 1, 4 do
                c.cornerFills[i]:SetSize(r, r)
                c.rimCorners[i]:SetSize(rimSize, rimSize)
            end
            c.topEdge:ClearAllPoints()
            c.topEdge:SetPoint("TOPLEFT", bubbleBox, "TOPLEFT", r, BUBBLE_RIM_PX)
            c.topEdge:SetPoint("BOTTOMRIGHT", bubbleBox, "TOPRIGHT", -r, 0)

            c.botEdge:ClearAllPoints()
            c.botEdge:SetPoint("TOPLEFT", bubbleBox, "BOTTOMLEFT", r, 0)
            c.botEdge:SetPoint("BOTTOMRIGHT", bubbleBox, "BOTTOMRIGHT", -r, -BUBBLE_RIM_PX)

            c.topFill:ClearAllPoints()
            c.topFill:SetPoint("TOPLEFT", bubbleBox, "TOPLEFT", r, 0)
            c.topFill:SetPoint("BOTTOMRIGHT", bubbleBox, "TOPRIGHT", -r, -r)

            c.botFill:ClearAllPoints()
            c.botFill:SetPoint("TOPLEFT", bubbleBox, "BOTTOMLEFT", r, r)
            c.botFill:SetPoint("BOTTOMRIGHT", bubbleBox, "BOTTOMRIGHT", -r, 0)

            c.midFill:ClearAllPoints()
            c.midFill:SetPoint("TOPLEFT", bubbleBox, "TOPLEFT", 0, -r)
            c.midFill:SetPoint("BOTTOMRIGHT", bubbleBox, "BOTTOMRIGHT", 0, r)

            c.sheenStrip:ClearAllPoints()
            c.sheenStrip:SetPoint("TOPLEFT", bubbleBox, "TOPLEFT", r + 1, -1)
            c.sheenStrip:SetPoint("TOPRIGHT", bubbleBox, "TOPRIGHT", -(r + 1), -1)
            c.sheenStrip:SetHeight(1)
        end
        if rChanged or sideChanged then
            c._lastTailSide = sideKey
            c.leftEdge:ClearAllPoints()
            c.rightEdge:ClearAllPoints()
            c.tailTex:ClearAllPoints()
            if isSelfTurn then
                c.leftEdge:SetPoint("TOPLEFT", bubbleBox, "TOPLEFT", -BUBBLE_RIM_PX, -r)
                c.leftEdge:SetPoint("BOTTOMLEFT", bubbleBox, "BOTTOMLEFT", 0, r)
                c.rightEdge:SetPoint("TOPLEFT", bubbleBox, "TOPRIGHT", 0, -(r + BUBBLE_TAIL_H))
                c.rightEdge:SetPoint("BOTTOMRIGHT", bubbleBox, "BOTTOMRIGHT", BUBBLE_RIM_PX, r)
                c.tailTex:SetTexCoord(1, 0, 0, 1)
                c.tailTex:SetPoint("TOPLEFT", bubbleBox, "TOPRIGHT", 0, -r)
            else
                c.leftEdge:SetPoint("TOPLEFT", bubbleBox, "TOPLEFT", -BUBBLE_RIM_PX, -(r + BUBBLE_TAIL_H))
                c.leftEdge:SetPoint("BOTTOMLEFT", bubbleBox, "BOTTOMLEFT", 0, r)
                c.rightEdge:SetPoint("TOPLEFT", bubbleBox, "TOPRIGHT", 0, -r)
                c.rightEdge:SetPoint("BOTTOMRIGHT", bubbleBox, "BOTTOMRIGHT", BUBBLE_RIM_PX, r)
                c.tailTex:SetTexCoord(0, 1, 0, 1)
                c.tailTex:SetPoint("TOPRIGHT", bubbleBox, "TOPLEFT", 0, -r)
            end
        end
    end

    local function ResolveBubbleColors(item, palette, isHovering)
        local key = (palette and palette.key) or "dark"
        local isSelf = (item and item.isSelf == true)
        local hasMention = (item and item.hasMention == true)
        local fr, fg, fb
        local sr, sg, sb
        local br, bg, bb
        local borderA = 0.24
        local sheenA = 0.14
        if isSelf then
            -- Warm Chromie bronze-amber sculpted bubble
            if key == "native" then
                fr, fg, fb = 0.205, 0.108, 0.115
                sr, sg, sb = 0.46, 0.26, 0.27
                br, bg, bb = 0.08, 0.04, 0.04
            elseif key == "blizzard" then
                fr, fg, fb = 0.190, 0.142, 0.095
                sr, sg, sb = 0.44, 0.34, 0.22
                br, bg, bb = 0.08, 0.05, 0.03
            else
                fr, fg, fb = 0.195, 0.144, 0.092
                sr, sg, sb = 0.46, 0.35, 0.22
                br, bg, bb = 0.08, 0.05, 0.03
            end
        else
            -- Deep velvety Chromie slate bubble with subtle class warmth on sheen/hover
            if key == "dark" then
                fr, fg, fb = 0.105, 0.128, 0.184
                sr, sg, sb = 0.28, 0.34, 0.48
                br, bg, bb = 0.03, 0.04, 0.07
            elseif key == "native" then
                fr, fg, fb = 0.122, 0.130, 0.154
                sr, sg, sb = 0.30, 0.33, 0.40
                br, bg, bb = 0.04, 0.04, 0.06
            else
                fr, fg, fb = 0.120, 0.128, 0.156
                sr, sg, sb = 0.30, 0.33, 0.40
                br, bg, bb = 0.04, 0.04, 0.06
            end
            if item and type(item.barColor) == "table" and item.barColor[1] then
                local cr, cg, cb = item.barColor[1], item.barColor[2] or sg, item.barColor[3] or sb
                sr = (sr * 0.72) + (cr * 0.28)
                sg = (sg * 0.72) + (cg * 0.28)
                sb = (sb * 0.72) + (cb * 0.28)
                br = (br * 0.80) + (cr * 0.20)
                bg = (bg * 0.80) + (cg * 0.20)
                bb = (bb * 0.80) + (cb * 0.20)
            end
        end
        local isFlashing = item and item._flashUntil and ((GetTime and GetTime() or 0) < item._flashUntil)
        if isFlashing then
            fr = math.min(1.0, fr + 0.14)
            fg = math.min(1.0, fg + 0.11)
            fb = math.min(1.0, fb + 0.05)
            br, bg, bb = 1.0, 0.85, 0.32
            borderA = 0.80
        elseif hasMention then
            fr = math.min(1.0, fr + 0.05)
            fg = math.min(1.0, fg + 0.04)
            br, bg, bb = 0.96, 0.74, 0.26
            borderA = 0.62
        elseif isHovering then
            fr = math.min(1.0, fr + 0.032)
            fg = math.min(1.0, fg + 0.032)
            fb = math.min(1.0, fb + 0.035)
            br = math.min(1.0, (sr * 0.85))
            bg = math.min(1.0, (sg * 0.85))
            bb = math.min(1.0, (sb * 0.85))
            borderA = 0.46
            sheenA = 0.22
        end
        return fr, fg, fb, sr, sg, sb, br, bg, bb, borderA, sheenA
    end

    local function ApplyDarkTurnBlockFade(block, item, bAlpha, cAlpha, palette, isHovering, streamStyle)
        local effStyle = streamStyle or (Theme.GetChatVisualStyle and Theme:GetChatVisualStyle()) or "official"
        local isInlineStyle = (effStyle == "official" or effStyle == "compact")
        local c = block.bubbleChrome
        if isInlineStyle then
            if c then
                SetBubbleChromeShown(c, false)
            end
            local isFlashing = item and item._flashUntil and ((GetTime and GetTime() or 0) < item._flashUntil)
            local hasMention = item and (item.hasMention == true)
            local pal = palette or Theme:GetPalette()
            local barCol = item and item.barColor
            local ar, ag, ab
            if isFlashing then
                ar, ag, ab = 1.0, 0.85, 0.32
            elseif hasMention then
                ar, ag, ab = 0.96, 0.74, 0.26
            elseif barCol and barCol[1] then
                ar, ag, ab = barCol[1], barCol[2] or 0.72, barCol[3] or 0.30
            else
                local acc = (pal and pal.accent) or { 0.78, 0.64, 0.32 }
                ar, ag, ab = acc[1] or 0.78, acc[2] or 0.64, acc[3] or 0.32
            end
            if block.inlineWash then
                if effStyle == "official" then
                    if isFlashing or hasMention or isHovering then
                        local wCol = (pal and pal.surfaceBg) or { 0.14, 0.14, 0.16 }
                        local wr = isFlashing and 0.42 or (hasMention and 0.32 or (wCol[1] + 0.08))
                        local wg = isFlashing and 0.34 or (hasMention and 0.24 or (wCol[2] + 0.08))
                        local wb = isFlashing and 0.12 or (hasMention and 0.08 or (wCol[3] + 0.10))
                        local washA = (isFlashing and 0.22 or (hasMention and 0.15 or 0.11)) * math.max(0.28, bAlpha)
                        block.inlineWash:SetVertexColor(wr, wg, wb, washA)
                        block.inlineWash:Show()
                    else
                        block.inlineWash:Hide()
                    end
                else
                    local fr, fg, fb = ResolveBubbleColors(item, pal, isHovering)
                    local washA = (isFlashing and 0.36 or (hasMention and 0.28 or (isHovering and 0.26 or 0.18))) * math.max(0.18, bAlpha)
                    block.inlineWash:SetVertexColor(fr, fg, fb, washA)
                    block.inlineWash:Show()
                end
            end
            if block.inlineAccent then
                if effStyle == "official" then
                    if isFlashing or hasMention or isHovering then
                        block.inlineAccent:SetVertexColor(ar, ag, ab, (isFlashing and 0.96 or 0.78) * math.max(0.32, bAlpha))
                        block.inlineAccent:Show()
                    else
                        block.inlineAccent:Hide()
                    end
                else
                    block.inlineAccent:SetVertexColor(ar, ag, ab, (isHovering and 0.92 or 0.70) * math.max(0.25, bAlpha))
                    block.inlineAccent:Show()
                end
            end
        else
            if block.inlineWash then block.inlineWash:Hide() end
            if block.inlineAccent then block.inlineAccent:Hide() end
            local fr, fg, fb, sr, sg, sb, br, bg, bb, borderA, sheenA = ResolveBubbleColors(item, palette, isHovering)
            if c then
                SetBubbleChromeShown(c, true)
                local fillA = ((bAlpha >= 0.99) and 0.96 or 0.76) * bAlpha
                local effBorderA = (borderA or 0.24) * bAlpha
                local effSheenA = (sheenA or 0.14) * bAlpha
                for i = 1, 3 do
                    c.fills[i]:SetVertexColor(fr, fg, fb, fillA)
                end
                for i = 1, 4 do
                    c.edges[i]:SetVertexColor(br, bg, bb, effBorderA)
                    c.rimCorners[i]:SetVertexColor(br, bg, bb, effBorderA)
                    c.cornerFills[i]:SetVertexColor(fr, fg, fb, fillA)
                end
                c.tailTex:SetVertexColor(fr, fg, fb, fillA)
                c.sheenStrip:SetVertexColor(sr, sg, sb, effSheenA)
            end
        end
        if block.hoverTimePill and block.hoverTimePill:IsShown() then
            block.hoverTimePill:SetAlpha(cAlpha)
        end
        for i = 1, #block.linePool do
            local lf = block.linePool[i]
            if lf and lf:IsShown() then
                if lf.fs then
                    lf.fs:SetAlpha(cAlpha)
                end
            end
        end
    end

    local function ApplyDarkDividerFade(row, bAlpha, cAlpha)
        if row.noticeBg then
            row.noticeBg:SetAlpha(0.60 * bAlpha)
        end
        if row.accentBar then
            row.accentBar:SetAlpha(0.88 * bAlpha)
        end
        if row.ruleTex then
            row.ruleTex:SetAlpha(0.28 * bAlpha)
        end
        if row.fs then
            row.fs:SetAlpha(cAlpha)
        end
    end

    local function SyncDarkHoverTimePill(vp, block, lineFrame, showHover, palette)
        local pill = block and block.hoverTimePill
        if not pill then
            return
        end
        if (not showHover) or (not lineFrame) or not lineFrame._hoverTimeStr or lineFrame._hoverTimeStr == "" then
            pill:Hide()
            return
        end
        local pal = palette or Theme:GetPalette()
        local sBg = (pal and pal.surfaceBg) or { 0.08, 0.10, 0.14 }
        local sBd = (pal and (pal.surfaceBorder or pal.windowBorder)) or { 0.30, 0.38, 0.50 }
        local mutedCol = (pal and pal.textMuted) or { 0.76, 0.84, 0.94 }
        if pill._bg then
            pill._bg:SetColorTexture(sBg[1], sBg[2], sBg[3], 0.95)
        end
        if pill._border then
            pill._border:SetColorTexture(sBd[1] or 0.30, sBd[2] or 0.38, sBd[3] or 0.50, 0.85)
        end
        pill.fs:SetTextColor(mutedCol[1] or 0.76, mutedCol[2] or 0.84, mutedCol[3] or 0.94, 1.0)
        pill.fs:SetWidth(0)
        pill.fs:SetText(lineFrame._hoverTimeStr)
        local tw = math.max(38, math.ceil((pill.fs:GetStringWidth() or 32) + 10))
        pill:SetWidth(tw)
        pill:ClearAllPoints()
        local isInlineStyle = (vp and (vp._streamStyle == "official" or vp._streamStyle == "compact")) == true
        local blockW = (block.GetWidth and block:GetWidth()) or 0
        local bubbleW = (block.bubbleBox and block.bubbleBox.GetWidth and block.bubbleBox:GetWidth()) or blockW
        local gutterW = blockW - bubbleW - (STREAM_BUBBLE_MARGIN_X + 6)
        local isSelf = (not isInlineStyle) and (block._item and block._item.isSelf == true)
        if isInlineStyle then
            pill:SetPoint("TOPRIGHT", lineFrame, "TOPRIGHT", -2, 0)
        elseif block.bubbleBox and gutterW >= (tw + 4) then
            if isSelf then
                pill:SetPoint("RIGHT", block.bubbleBox, "LEFT", -4, 0)
            else
                pill:SetPoint("LEFT", block.bubbleBox, "RIGHT", 4, 0)
            end
        elseif isSelf then
            pill:SetPoint("TOPLEFT", lineFrame, "TOPLEFT", 0, 0)
        else
            pill:SetPoint("BOTTOMRIGHT", lineFrame, "BOTTOMRIGHT", 0, 0)
        end
        pill:SetAlpha(vp and vp._contentAlpha or 1.0)
        pill:Show()
    end

    --- Creates a virtualized dark-theme proximity message stream (`Discord Compact` / `Chattynator` style)
    --- grouping consecutive same-author turns tightly (`2px`), separating speakers cleanly (`8px`),
    --- linking multi-line bursts with a subtle `2px` left bar, and preserving all hyperlinks and idle fade.
    function Theme:CreateChatStreamViewport(parent, opts)
        opts = opts or {}
        local vp = CreateFrame("Frame", nil, parent)
        vp:SetClipsChildren(true)
        vp:EnableMouse(true)
        vp:EnableMouseWheel(true)
        if vp.SetHyperlinksEnabled then
            pcall(vp.SetHyperlinksEnabled, vp, true)
        end

        vp._isStreamViewport = true
        vp._items = {}
        vp._totalHeight = 0
        vp._pxFromBottom = 0
        vp._backdropAlpha = 1.0
        vp._contentAlpha = 1.0
        vp._mouseEnabled = true
        vp._defaultWidth = opts.defaultWidth or 380
        vp._shadowColor = { 0, 0, 0, 0.95 }
        vp._shadowOffset = { 1, -1 }
        vp._onInteract = opts.onInteract
        vp._onBubbleDoubleClick = opts.onBubbleDoubleClick
        vp._onHoverUpdate = opts.onHoverUpdate
        vp._onLayoutChanged = opts.onLayoutChanged
        vp._onWheelScroll = opts.onWheelScroll
        vp._dragScrollEnabled = (opts.dragScroll == true)
        vp._onDragScrollUpdate = opts.onDragScrollUpdate
        vp._fixedStreamStyle = opts.streamStyle
        vp._streamStyle = opts.streamStyle or Theme:GetChatVisualStyle()
        vp._palette = self:GetPalette()

        local baseFontObj = opts.fontObj
        local initPath, initSize, initFlags
        if baseFontObj and baseFontObj.GetFont then
            initPath, initSize, initFlags = baseFontObj:GetFont()
        else
            initPath, initSize, initFlags = self:GetOfficialChatFontSpec()
        end
        vp._fontPath = initPath or "Fonts\\FRIZQT__.TTF"
        vp._fontSize = initSize or 14
        vp._fontFlags = initFlags or ""
        vp._fontSig = tostring(vp._fontPath) .. ":" .. tostring(vp._fontSize) .. ":" .. tostring(vp._fontFlags)
        vp._measureCache = {}

        local measureFs = vp:CreateFontString(nil, "ARTWORK")
        measureFs:SetAlpha(0)
        measureFs:SetPoint("TOPLEFT", vp, "TOPLEFT", 0, 0)
        measureFs:SetJustifyH("LEFT")
        measureFs:SetJustifyV("TOP")
        measureFs:SetWordWrap(true)
        if measureFs.SetNonSpaceWrap then
            measureFs:SetNonSpaceWrap(true)
        end
        measureFs:SetFont(vp._fontPath, vp._fontSize, vp._fontFlags)
        if measureFs.SetShadowColor then
            measureFs:SetShadowColor(vp._shadowColor[1], vp._shadowColor[2], vp._shadowColor[3], vp._shadowColor[4])
        end
        if measureFs.SetShadowOffset then
            measureFs:SetShadowOffset(vp._shadowOffset[1], vp._shadowOffset[2])
        end
        vp._measureFs = measureFs

        local turnPool = {}
        local dividerPool = {}
        vp._turnPool = turnPool
        vp._dividerPool = dividerPool
        vp._itemPool = {}
        vp._linesArrPool = {}
        vp._lineEntryPool = {}
        Theme._streamViewports = Theme._streamViewports or setmetatable({}, { __mode = "k" })
        Theme._streamViewports[vp] = true

        local dragScrollActive = false
        local dragLastY = 0

        local function NotifyInteract()
            if type(vp._onInteract) == "function" then
                vp._onInteract()
            end
        end

        local function GetActiveStreamStyle()
            return vp._fixedStreamStyle or Theme:GetChatVisualStyle()
        end

        local function GetStreamInnerWidths()
            local styleKey = GetActiveStreamStyle()
            vp._streamStyle = styleKey
            local _, _, _, _, _, textX, padRight, isInline = ResolveStreamStyleMetrics(styleKey)
            local rawVpW = vp:GetWidth()
            local hasRealWidth = (rawVpW ~= nil and rawVpW >= 60)
            if not hasRealWidth then
                local pW = parent and parent.GetWidth and parent:GetWidth() or nil
                rawVpW = (pW and pW >= 80) and (pW - 22) or vp._defaultWidth
            end
            -- Turn blocks and divider rows are inset +1/-1 inside vp (blockW = vpW - 2).
            local vpW = math.max(120, math.floor(rawVpW or 380))
            local blockW = math.max(100, vpW - 2)
            local maxBubbleW = isInline and blockW or math.max(110, math.min(math.floor(blockW * 0.80), blockW - 24))
            local headTextW = math.max(80, maxBubbleW - textX - padRight)
            local contTextW = headTextW
            local divTextW = math.max(80, blockW - textX - 4)
            return vpW, headTextW, contTextW, divTextW, blockW, hasRealWidth
        end

        local function MeasureTurnItem(item, headTextW, _contTextW)
            local styleKey = GetActiveStreamStyle()
            local padTop, padBot, lineGap, headerGap, _, textX, padRight, isInline = ResolveStreamStyleMetrics(styleKey)
            local yAcc = padTop
            local lineCount = #item.lines
            local maxLineW = 24
            local bodyFontSize = vp._fontSize or 12
            local hdrFontSize = math.max(10, bodyFontSize - 1)
            local fontSig = vp._fontSig or ""
            local maxW = math.max(80, math.floor(headTextW or 80))
            for li = 1, lineCount do
                local ln = item.lines[li]
                local useSize = ln.isHeader and hdrFontSize or bodyFontSize
                local mBucketKey = fontSig .. ":" .. styleKey .. ":" .. tostring(useSize) .. ":" .. tostring(maxW)
                local bucket = vp._measureCache and vp._measureCache[mBucketKey]
                local hit = bucket and bucket[ln.text or ""]
                local lh, wrappedRows, effW
                if hit then
                    lh, wrappedRows, effW = hit[1], hit[2], hit[3]
                else
                    if ln.isHeader and vp._measureFs and hdrFontSize ~= bodyFontSize then
                        vp._measureFs:SetFont(vp._fontPath, hdrFontSize, vp._fontFlags)
                    end
                    lh, wrappedRows, effW = ComputeStreamLineMetrics(vp._measureFs, ln.text, headTextW, useSize, vp._measureCache, mBucketKey)
                    if ln.isHeader and vp._measureFs and hdrFontSize ~= bodyFontSize then
                        vp._measureFs:SetFont(vp._fontPath, bodyFontSize, vp._fontFlags)
                    end
                end
                if effW > maxLineW then
                    maxLineW = effW
                end
                ln.isContinuation = (li > 1)
                ln.xOffset = textX
                ln.naturalTextW = effW
                ln.yOffset = yAcc
                ln.height = lh
                ln.wrappedRows = wrappedRows
                yAcc = yAcc + lh
                if li < lineCount then
                    yAcc = yAcc + (ln.isHeader and headerGap or lineGap)
                end
            end
            if isInline then
                for li = 1, lineCount do
                    item.lines[li].textWidth = maxW
                end
                item.bubbleTextW = maxW
                item.bubbleW = maxW + textX + padRight
                item.height = math.max(14, yAcc + padBot)
            else
                local bubbleTextW = math.min(headTextW, maxLineW)
                for li = 1, lineCount do
                    item.lines[li].textWidth = bubbleTextW
                end
                item.bubbleTextW = bubbleTextW
                item.bubbleW = bubbleTextW + textX + padRight
                item.height = math.max(20, yAcc + padBot)
            end
        end

        local function MeasureDividerItem(item, divTextW)
            -- AcquireDividerRow insets row.fs by -2 top and +2 bottom (4px total).
            local padY = 4
            local mBucketKey = (vp._fontSig or "") .. ":D:" .. tostring(math.max(80, math.floor(divTextW or 80)))
            local lh = ComputeStreamLineMetrics(vp._measureFs, item.text, divTextW, vp._fontSize, vp._measureCache, mBucketKey)
            item.textHeight = lh
            item.height = math.max(item.isNotice and 17 or 15, lh + padY)
        end

        local function RecomputeYOffsets()
            local y = 0
            local items = vp._items
            local total = #items
            local _, _, _, _, turnGap = ResolveStreamStyleMetrics(GetActiveStreamStyle())
            for i = 1, total do
                local it = items[i]
                it.yTop = y
                it.yBottom = y + (it.height or 16)
                local gap = (i < total) and ((it.kind == "TURN" and items[i + 1].kind == "TURN") and turnGap or STREAM_DIVIDER_GAP) or 0
                y = it.yBottom + gap
            end
            vp._totalHeight = y
        end

        local function IsCursorInsideViewport(frame)
            if not (frame and GetCursorPosition and frame.GetLeft and frame.GetRight and frame.GetBottom and frame.GetTop) then
                return true
            end
            if frame.IsVisible and not frame:IsVisible() then
                return false
            end
            local cx, cy = GetCursorPosition()
            local scale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
            if not (cx and cy and scale and scale > 0) then
                return true
            end
            cx = cx / scale
            cy = cy / scale
            local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
            if not (left and right and bottom and top) then
                return true
            end
            return (cx >= left and cx <= right and cy >= bottom and cy <= top)
        end

        local function ForwardHyperlinkEnter(sourceObj, link, text, region, left, bottom, width, height)
            if not IsCursorInsideViewport(vp) then
                sourceObj._scHoveredHyperlink = nil
                vp._scHoveredHyperlink = nil
                return
            end
            sourceObj._scHoveredHyperlink = link
            vp._scHoveredHyperlink = link
            NotifyInteract()
            local fn = vp:GetScript("OnHyperlinkEnter")
            if fn then
                fn(vp, link, text, region, left, bottom, width, height)
            end
        end

        local function ForwardHyperlinkLeave(sourceObj)
            sourceObj._scHoveredHyperlink = nil
            vp._scHoveredHyperlink = nil
            local fn = vp:GetScript("OnHyperlinkLeave")
            if fn then
                fn(vp)
            end
        end

        local function ForwardHyperlinkClick(sourceObj, link, text, button, region, left, bottom, width, height)
            if not IsCursorInsideViewport(vp) then
                return
            end
            NotifyInteract()
            local fn = vp:GetScript("OnHyperlinkClick")
            if fn then
                fn(vp, link, text, button, region, left, bottom, width, height)
            end
        end

        local dragScrollOnUpdate = nil
        if vp._dragScrollEnabled then
            dragScrollOnUpdate = function()
                if not dragScrollActive then
                    vp:SetScript("OnUpdate", nil)
                    return
                end
                if not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then
                    dragScrollActive = false
                    vp:SetScript("OnUpdate", nil)
                    return
                end
                local _, cy = GetCursorPosition()
                local sc = (vp.GetEffectiveScale and vp:GetEffectiveScale()) or 1
                local curY = cy / sc
                local dy = curY - dragLastY
                if math.abs(dy) >= 2 then
                    dragLastY = curY
                    vp:ScrollByPixels(-dy)
                    if type(vp._onDragScrollUpdate) == "function" then
                        vp._onDragScrollUpdate()
                    end
                end
            end
        end

        local function AttachDragOrScrollHandlers(obj)
            if vp._dragWin and Theme and Theme.AttachDragHandle then
                Theme:AttachDragHandle(obj, vp._dragWin)
            end
            if Theme and Theme.AttachWheelForwarder then
                Theme:AttachWheelForwarder(obj, vp)
            end
            if not obj._scStreamHooked then
                obj._scStreamHooked = true
                obj:HookScript("OnMouseDown", function(selfObj, btn)
                    NotifyInteract()
                    if vp._dragScrollEnabled and btn == "LeftButton" and selfObj._scHoveredHyperlink == nil and vp._scHoveredHyperlink == nil then
                        local _, cy = GetCursorPosition()
                        local sc = (vp.GetEffectiveScale and vp:GetEffectiveScale()) or 1
                        dragLastY = cy / sc
                        dragScrollActive = true
                        if dragScrollOnUpdate then
                            vp:SetScript("OnUpdate", dragScrollOnUpdate)
                        end
                    end
                end)
                obj:HookScript("OnMouseUp", function()
                    if dragScrollActive then
                        dragScrollActive = false
                        if vp._dragScrollEnabled then
                            vp:SetScript("OnUpdate", nil)
                        end
                    end
                end)
                obj:HookScript("OnHide", function()
                    if dragScrollActive then
                        dragScrollActive = false
                        if vp._dragScrollEnabled then
                            vp:SetScript("OnUpdate", nil)
                        end
                    end
                end)
            end
        end

        if opts.handleWheel == true then
            vp:SetScript("OnMouseWheel", function(selfVp, delta)
                local mult = math.max(1, math.min(6, math.abs(tonumber(delta) or 1)))
                if IsShiftKeyDown and IsShiftKeyDown() then
                    if delta > 0 then selfVp:ScrollToTop() else selfVp:ScrollToBottom() end
                elseif IsControlKeyDown and IsControlKeyDown() then
                    if delta > 0 then selfVp:PageUp() else selfVp:PageDown() end
                else
                    if delta > 0 then selfVp:ScrollUp(mult) else selfVp:ScrollDown(mult) end
                end
                if type(vp._onWheelScroll) == "function" then
                    vp._onWheelScroll(delta)
                end
                if type(vp._onLayoutChanged) == "function" then
                    vp._onLayoutChanged()
                end
            end)
        end

        local function EnsureLineFrame(block, linePoolIdx)
            local lf = block.linePool[linePoolIdx]
            if lf then
                return lf
            end
            lf = CreateFrame("Frame", nil, block)
            lf:EnableMouse(vp._mouseEnabled ~= false)
            if lf.SetHyperlinksEnabled then
                pcall(lf.SetHyperlinksEnabled, lf, true)
            end

            local fs = lf:CreateFontString(nil, "OVERLAY")
            fs:SetPoint("TOPLEFT", lf, "TOPLEFT", 0, 0)
            fs:SetPoint("TOPRIGHT", lf, "TOPRIGHT", 0, 0)
            fs:SetJustifyH("LEFT")
            fs:SetJustifyV("TOP")
            fs:SetWordWrap(true)
            if fs.SetNonSpaceWrap then
                fs:SetNonSpaceWrap(true)
            end
            fs:SetFont(vp._fontPath, vp._fontSize, vp._fontFlags)
            fs:SetTextColor(0.93, 0.95, 0.98, 1.0)
            if fs.SetShadowColor then
                fs:SetShadowColor(vp._shadowColor[1], vp._shadowColor[2], vp._shadowColor[3], vp._shadowColor[4])
            end
            if fs.SetShadowOffset then
                fs:SetShadowOffset(vp._shadowOffset[1], vp._shadowOffset[2])
            end
            lf.fs = fs

            lf:SetScript("OnHyperlinkEnter", ForwardHyperlinkEnter)
            lf:SetScript("OnHyperlinkLeave", ForwardHyperlinkLeave)
            lf:SetScript("OnHyperlinkClick", ForwardHyperlinkClick)
            lf:HookScript("OnEnter", function(selfLine)
                if not IsCursorInsideViewport(vp) then
                    return
                end
                block._isHovering = true
                ApplyDarkTurnBlockFade(block, block._item, vp._backdropAlpha, vp._contentAlpha, vp._palette, true, vp._streamStyle)
                SyncDarkHoverTimePill(vp, block, selfLine, true, vp._palette)
                if type(vp._onHoverUpdate) == "function" then
                    vp._onHoverUpdate(true)
                end
            end)
            lf:HookScript("OnLeave", function(selfLine)
                block._isHovering = false
                ApplyDarkTurnBlockFade(block, block._item, vp._backdropAlpha, vp._contentAlpha, vp._palette, false, vp._streamStyle)
                SyncDarkHoverTimePill(vp, block, selfLine, false, vp._palette)
                if type(vp._onHoverUpdate) == "function" then
                    vp._onHoverUpdate(false)
                end
            end)
            lf:HookScript("OnMouseUp", function(selfLine, btn)
                if not IsCursorInsideViewport(vp) then
                    return
                end
                if btn == "RightButton"
                    and selfLine._scHoveredHyperlink == nil
                    and selfLine.IsMouseOver and selfLine:IsMouseOver()
                    and selfLine._msgIdx and selfLine._threadKey
                then
                    ForwardHyperlinkClick(selfLine, "addon:SCentral:msgact:" .. tostring(selfLine._msgIdx) .. ":" .. tostring(selfLine._threadKey), "", "RightButton")
                elseif btn == "LeftButton"
                    and selfLine._scHoveredHyperlink == nil
                    and selfLine.IsMouseOver and selfLine:IsMouseOver()
                    and selfLine._msgIdx and selfLine._threadKey
                    and type(vp._onBubbleDoubleClick) == "function"
                    and not (IsShiftKeyDown and IsShiftKeyDown())
                    and not (IsAltKeyDown and IsAltKeyDown())
                    and not (IsControlKeyDown and IsControlKeyDown())
                then
                    local now = (GetTime and GetTime()) or 0
                    local dWin = vp._dragWin
                    if dWin and (dWin._scDragging or (dWin._scJustDraggedAt and (now - dWin._scJustDraggedAt) < 0.25)) then
                        return
                    end
                    if vp._lastBubbleClickAt and (now - vp._lastBubbleClickAt) <= 0.38
                        and vp._lastBubbleClickIdx == selfLine._msgIdx
                        and vp._lastBubbleClickKey == selfLine._threadKey
                    then
                        vp._lastBubbleClickAt = 0
                        vp._onBubbleDoubleClick(selfLine._msgIdx, selfLine._threadKey)
                    else
                        vp._lastBubbleClickAt = now
                        vp._lastBubbleClickIdx = selfLine._msgIdx
                        vp._lastBubbleClickKey = selfLine._threadKey
                    end
                end
            end)
            AttachDragOrScrollHandlers(lf)
            block.linePool[linePoolIdx] = lf
            return lf
        end

        local function AcquireTurnBlock(poolIdx)
            local block = turnPool[poolIdx]
            if block then
                return block
            end
            block = CreateFrame("Frame", nil, vp)
            block:EnableMouse(vp._mouseEnabled ~= false)

            local inlineWash = block:CreateTexture(nil, "BACKGROUND", nil, 0)
            inlineWash:SetAllPoints(block)
            inlineWash:SetTexture(WHITE8X8)
            inlineWash:Hide()
            block.inlineWash = inlineWash

            local inlineAccent = block:CreateTexture(nil, "ARTWORK", nil, 1)
            inlineAccent:SetWidth(2)
            inlineAccent:SetPoint("TOPLEFT", block, "TOPLEFT", 1, -1)
            inlineAccent:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT", 1, 1)
            inlineAccent:SetTexture(WHITE8X8)
            inlineAccent:Hide()
            block.inlineAccent = inlineAccent

            local bubbleBox = CreateFrame("Frame", nil, block)
            bubbleBox:EnableMouse(false)
            if bubbleBox.SetClipsChildren then bubbleBox:SetClipsChildren(false) end
            block.bubbleChrome = CreateChatBubbleChrome(bubbleBox)
            block.bubbleBox = bubbleBox

            local pill = CreateFrame("Frame", nil, block)
            pill:SetHeight(14)
            pill:SetWidth(42)
            pill:SetFrameLevel((block:GetFrameLevel() or 3) + 4)
            pill:EnableMouse(false)
            if pill.EnableMouseWheel then
                pcall(pill.EnableMouseWheel, pill, false)
            end
            pill._border = pill:CreateTexture(nil, "BACKGROUND", nil, 0)
            pill._border:SetAllPoints(pill)
            pill._bg = pill:CreateTexture(nil, "BACKGROUND", nil, 1)
            pill._bg:SetPoint("TOPLEFT", pill, "TOPLEFT", 1, -1)
            pill._bg:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -1, 1)
            local pFs = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            pFs:SetPoint("CENTER", pill, "CENTER", 0, 0)
            if pFs.SetShadowColor then pFs:SetShadowColor(0, 0, 0, 0.95) end
            if pFs.SetShadowOffset then pFs:SetShadowOffset(1, -1) end
            pill.fs = pFs
            pill:Hide()
            block.hoverTimePill = pill

            block.linePool = {}
            block:HookScript("OnEnter", function()
                local effStyle = GetActiveStreamStyle()
                local isInlineHover = (effStyle == "official" or effStyle == "compact")
                local overBubble = isInlineHover or (not block.bubbleBox) or (block.bubbleBox.IsMouseOver and block.bubbleBox:IsMouseOver() == true)
                block._isHovering = overBubble
                if overBubble then
                    ApplyDarkTurnBlockFade(block, block._item, vp._backdropAlpha, vp._contentAlpha, vp._palette, true, effStyle)
                end
                if type(vp._onHoverUpdate) == "function" then
                    vp._onHoverUpdate(true)
                end
            end)
            block:HookScript("OnLeave", function()
                block._isHovering = false
                if block.hoverTimePill then block.hoverTimePill:Hide() end
                ApplyDarkTurnBlockFade(block, block._item, vp._backdropAlpha, vp._contentAlpha, vp._palette, false, vp._streamStyle)
                if type(vp._onHoverUpdate) == "function" then
                    vp._onHoverUpdate(false)
                end
            end)
            AttachDragOrScrollHandlers(block)
            turnPool[poolIdx] = block
            return block
        end

        local function AcquireDividerRow(poolIdx)
            local row = dividerPool[poolIdx]
            if row then
                return row
            end
            row = CreateFrame("Frame", nil, vp)
            row:EnableMouse(vp._mouseEnabled ~= false)
            if row.SetHyperlinksEnabled then
                pcall(row.SetHyperlinksEnabled, row, true)
            end

            local nBg = row:CreateTexture(nil, "BACKGROUND", nil, 0)
            nBg:SetAllPoints()
            nBg:SetTexture(WHITE8X8)
            nBg:Hide()
            row.noticeBg = nBg

            local acc = row:CreateTexture(nil, "ARTWORK", nil, 1)
            acc:SetWidth(2)
            acc:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -2)
            acc:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 1, 2)
            acc:SetTexture(WHITE8X8)
            acc:Hide()
            row.accentBar = acc

            local rule = row:CreateTexture(nil, "BACKGROUND", nil, 1)
            rule:SetHeight(1)
            rule:SetTexture(WHITE8X8)
            rule:Hide()
            row.ruleTex = rule

            local fs = row:CreateFontString(nil, "OVERLAY")
            fs:SetPoint("TOPLEFT", row, "TOPLEFT", STREAM_TEXT_X_HEAD, -2)
            fs:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, 2)
            fs:SetJustifyH("LEFT")
            fs:SetJustifyV("MIDDLE")
            fs:SetWordWrap(true)
            if fs.SetNonSpaceWrap then
                fs:SetNonSpaceWrap(true)
            end
            fs:SetFont(vp._fontPath, vp._fontSize, vp._fontFlags)
            if fs.SetShadowColor then
                fs:SetShadowColor(vp._shadowColor[1], vp._shadowColor[2], vp._shadowColor[3], vp._shadowColor[4])
            end
            if fs.SetShadowOffset then
                fs:SetShadowOffset(vp._shadowOffset[1], vp._shadowOffset[2])
            end
            row.fs = fs

            row:SetScript("OnHyperlinkEnter", ForwardHyperlinkEnter)
            row:SetScript("OnHyperlinkLeave", ForwardHyperlinkLeave)
            row:SetScript("OnHyperlinkClick", ForwardHyperlinkClick)
            row:HookScript("OnEnter", function()
                if type(vp._onHoverUpdate) == "function" then
                    vp._onHoverUpdate(true)
                end
            end)
            row:HookScript("OnLeave", function()
                if type(vp._onHoverUpdate) == "function" then
                    vp._onHoverUpdate(false)
                end
            end)
            AttachDragOrScrollHandlers(row)
            dividerPool[poolIdx] = row
            return row
        end

        function vp:GetMaxScrollRange()
            local vpH = (self.GetHeight and self:GetHeight()) or 0
            return math.max(0, (self._totalHeight or 0) - vpH)
        end

        function vp:GetTotalHeight()
            return self._totalHeight or 0
        end

        function vp:GetNumMessages()
            return #(self._items or {})
        end

        function vp:GetScrollOffset()
            return self._pxFromBottom or 0
        end

        function vp:GetScrollMetrics()
            local vpH = (self.GetHeight and self:GetHeight()) or 0
            local totalH = self._totalHeight or 0
            local maxRange = math.max(0, totalH - vpH)
            return self._pxFromBottom or 0, maxRange, vpH, totalH
        end

        function vp:AtBottom()
            return (self._pxFromBottom or 0) <= 1
        end

        function vp:RenderVisible()
            local curVpW, headTextW, contTextW, _, blockW, hasRealWidth = GetStreamInnerWidths()
            local items = self._items
            if hasRealWidth and curVpW ~= (self._lastMeasureWidth or 0) and #(items or {}) > 0 and not self._inAutoReflow then
                self._inAutoReflow = true
                self:ReflowAllWidths()
                self._inAutoReflow = false
                return
            end
            local vpH = (self.GetHeight and self:GetHeight()) or 0
            local maxRange = math.max(0, (self._totalHeight or 0) - vpH)
            local pxBottom = math.max(0, math.min(maxRange, self._pxFromBottom or 0))
            self._pxFromBottom = pxBottom

            local viewTop = maxRange - pxBottom
            local viewBot = viewTop + vpH
            local baseLvl = math.max(1, (self.GetFrameLevel and self:GetFrameLevel()) or 2)
            local pal = self._palette or Theme:GetPalette()

            local usedTurns = 0
            local usedDividers = 0
            local needHeightRepair = false
            local canRepair = (not self._inHeightRepair)
            local linePx = math.max(10, math.ceil(self._fontSize or 12))
            local totalItems = #items
            local firstVisIdx = 1
            if totalItems > 8 then
                local lo, hi = 1, totalItems
                firstVisIdx = totalItems + 1
                local targetTop = viewTop - 2
                while lo <= hi do
                    local mid = math.floor((lo + hi) * 0.5)
                    if (items[mid].yBottom or 0) >= targetTop then
                        firstVisIdx = mid
                        hi = mid - 1
                    else
                        lo = mid + 1
                    end
                end
            end
            for idx = firstVisIdx, totalItems do
                local it = items[idx]
                local iTop = it.yTop or 0
                if iTop > (viewBot + 2) then
                    break
                end
                local iBot = it.yBottom or 0
                if iBot >= (viewTop - 2) then
                    local relY = -(iTop - viewTop)
                    if it.kind == "TURN" then
                        usedTurns = usedTurns + 1
                        local block = AcquireTurnBlock(usedTurns)
                        local wantWheelNow = (self._mouseEnabled ~= false)
                        if block._scWheelEnabledState ~= wantWheelNow and block.EnableMouseWheel then
                            block._scWheelEnabledState = wantWheelNow
                            pcall(block.EnableMouseWheel, block, wantWheelNow)
                        end
                        if (block:GetFrameLevel() or 0) ~= (baseLvl + 1) then
                            block:SetFrameLevel(baseLvl + 1)
                        end
                        if block.bubbleBox and (block.bubbleBox:GetFrameLevel() or 0) ~= (baseLvl + 1) then
                            block.bubbleBox:SetFrameLevel(baseLvl + 1)
                        end
                        if block.hoverTimePill and (block.hoverTimePill:GetFrameLevel() or 0) ~= (baseLvl + 5) then
                            block.hoverTimePill:SetFrameLevel(baseLvl + 5)
                        end
                        local wantBlockH = it.height or 18
                        if block._scRelY ~= relY then
                            block._scRelY = relY
                            block:ClearAllPoints()
                            block:SetPoint("TOPLEFT", self, "TOPLEFT", 1, relY)
                            block:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, relY)
                        end
                        if block._scBlockH ~= wantBlockH then
                            block._scBlockH = wantBlockH
                            block:SetHeight(wantBlockH)
                        end
                        block._item = it

                        local styleKey = GetActiveStreamStyle()
                        local padTop, _, _, _, _, textX, padRight, isInline = ResolveStreamStyleMetrics(styleKey)
                        local isSelfTurn = (not isInline) and (it.isSelf == true)
                        local bubbleH = math.max(isInline and 14 or 20, it.height or 20)
                        local bubbleW = isInline and blockW or math.max(44, math.min(blockW - (STREAM_BUBBLE_MARGIN_X * 2), it.bubbleW or blockW))
                        local bubbleAnchorTarget = isInline and block or (block.bubbleBox or block)
                        if block.bubbleBox then
                            if isInline then
                                if block._scBubbleSig ~= "INLINE" then
                                    block._scBubbleSig = "INLINE"
                                    block.bubbleBox:Hide()
                                    if block.bubbleChrome then
                                        SetBubbleChromeShown(block.bubbleChrome, false)
                                    end
                                end
                            else
                                if not block.bubbleBox:IsShown() then
                                    block.bubbleBox:Show()
                                end
                                local bubbleSig = (isSelfTurn and "R:" or "L:") .. tostring(bubbleW) .. ":" .. tostring(bubbleH)
                                if block._scBubbleSig ~= bubbleSig then
                                    block._scBubbleSig = bubbleSig
                                    block.bubbleBox:ClearAllPoints()
                                    if isSelfTurn then
                                        block.bubbleBox:SetPoint("TOPRIGHT", block, "TOPRIGHT", -STREAM_BUBBLE_MARGIN_X, 0)
                                        block.bubbleBox:SetPoint("BOTTOMRIGHT", block, "BOTTOMRIGHT", -STREAM_BUBBLE_MARGIN_X, 0)
                                    else
                                        block.bubbleBox:SetPoint("TOPLEFT", block, "TOPLEFT", STREAM_BUBBLE_MARGIN_X, 0)
                                        block.bubbleBox:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT", STREAM_BUBBLE_MARGIN_X, 0)
                                    end
                                    block.bubbleBox:SetWidth(bubbleW)
                                    if block.bubbleChrome then
                                        SetBubbleChromeShown(block.bubbleChrome, true)
                                        LayoutChatBubbleChrome(block.bubbleChrome, block.bubbleBox, bubbleW, bubbleH, isSelfTurn)
                                    end
                                end
                            end
                        end

                        local checkHover = (self._mouseEnabled ~= false) and (self.IsVisible and self:IsVisible()) and (self.IsMouseOver and self:IsMouseOver())
                        local hoveredLine = nil
                        local lines = it.lines
                        for li = 1, #lines do
                            local ln = lines[li]
                            local lf = EnsureLineFrame(block, li)
                            if lf._scWheelEnabledState ~= wantWheelNow and lf.EnableMouseWheel then
                                lf._scWheelEnabledState = wantWheelNow
                                pcall(lf.EnableMouseWheel, lf, wantWheelNow)
                            end
                            if (lf:GetFrameLevel() or 0) ~= (baseLvl + 2) then
                                lf:SetFrameLevel(baseLvl + 2)
                            end
                            local expTextW = ln.textWidth or it.bubbleTextW or headTextW
                            lf._lineIdx = li
                            lf._msgIdx = ln.msgIdx
                            lf._threadKey = ln.threadKey
                            lf._wrappedRows = ln.wrappedRows or 1
                            lf._hoverTimeStr = (not ln.isHeader and ln.ts and ln.ts > 0) and date("%H:%M:%S", ln.ts) or nil
                            local lineYOff = ln.yOffset or padTop
                            local lineH = ln.height or 14
                            local anchorSig = styleKey .. ":" .. tostring(textX) .. ":" .. tostring(padRight)
                            if lf._scYOff ~= lineYOff or lf._scAnchorTarget ~= bubbleAnchorTarget or lf._scAnchorStyleSig ~= anchorSig then
                                lf._scYOff = lineYOff
                                lf._scAnchorTarget = bubbleAnchorTarget
                                lf._scAnchorStyleSig = anchorSig
                                lf:ClearAllPoints()
                                lf:SetPoint("TOPLEFT", bubbleAnchorTarget, "TOPLEFT", textX, -lineYOff)
                                lf:SetPoint("TOPRIGHT", bubbleAnchorTarget, "TOPRIGHT", -padRight, -lineYOff)
                            end
                            if lf._scLineH ~= lineH then
                                lf._scLineH = lineH
                                lf:SetHeight(lineH)
                            end
                            if lf.fs then
                                local lineFontSize = ln.isHeader and math.max(10, (self._fontSize or 12) - 1) or (self._fontSize or 12)
                                local wantFontSig = tostring(self._fontSig or "") .. (ln.isHeader and ":H" or ":B")
                                if lf.fs._scFontSig ~= wantFontSig then
                                    lf.fs._scFontSig = wantFontSig
                                    lf.fs:SetFont(self._fontPath, lineFontSize, self._fontFlags)
                                end
                                if lf.fs._scLastSetW ~= expTextW then
                                    lf.fs._scLastSetW = expTextW
                                    lf.fs:SetWidth(expTextW)
                                end
                                local wantTxt = ln.text or ""
                                if lf.fs._scLastText ~= wantTxt then
                                    lf.fs._scLastText = wantTxt
                                    lf.fs:SetText(wantTxt)
                                end
                                if canRepair and lf.fs.GetStringHeight then
                                    local verifySig = wantFontSig .. ":" .. tostring(expTextW)
                                    if ln._scHeightVerifiedSig ~= verifySig then
                                        local lfW = (lf.GetWidth and lf:GetWidth()) or 0
                                        if lfW >= 24 and math.abs(lfW - expTextW) <= 4 then
                                            ln._scHeightVerifiedSig = verifySig
                                            local renderedH = math.ceil(lf.fs:GetStringHeight() or 0)
                                            if renderedH > (ln.height or 0) then
                                                ln.height = renderedH
                                                ln.wrappedRows = math.max(1, math.floor((renderedH / linePx) + 0.35))
                                                it._needsTurnRelayout = true
                                                needHeightRepair = true
                                            end
                                        end
                                    end
                                end
                            end
                            if not lf:IsShown() then
                                lf:Show()
                            end
                            local lineHovered = checkHover and (lf.IsMouseOver and lf:IsMouseOver() == true)
                            if lineHovered then
                                hoveredLine = lf
                            end
                        end
                        for li = #lines + 1, #block.linePool do
                            if block.linePool[li]:IsShown() then
                                block.linePool[li]:Hide()
                            end
                        end
                        local boxHoverTarget = isInline and block or block.bubbleBox
                        local bubbleHovered = checkHover and boxHoverTarget and boxHoverTarget.IsMouseOver and (boxHoverTarget:IsMouseOver() == true)
                        block._isHovering = (hoveredLine ~= nil) or (bubbleHovered == true)
                        SyncDarkHoverTimePill(self, block, hoveredLine, hoveredLine ~= nil, pal)
                        ApplyDarkTurnBlockFade(block, it, self._backdropAlpha, self._contentAlpha, pal, block._isHovering, styleKey)
                        if not block:IsShown() then
                            block:Show()
                        end
                    else
                        usedDividers = usedDividers + 1
                        local row = AcquireDividerRow(usedDividers)
                        local wantDivWheel = (self._mouseEnabled ~= false)
                        if row._scWheelEnabledState ~= wantDivWheel and row.EnableMouseWheel then
                            row._scWheelEnabledState = wantDivWheel
                            pcall(row.EnableMouseWheel, row, wantDivWheel)
                        end
                        if (row:GetFrameLevel() or 0) ~= (baseLvl + 1) then
                            row:SetFrameLevel(baseLvl + 1)
                        end
                        local wantDivH = it.height or 18
                        if row._scRelY ~= relY then
                            row._scRelY = relY
                            row:ClearAllPoints()
                            row:SetPoint("TOPLEFT", self, "TOPLEFT", 1, relY)
                            row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, relY)
                        end
                        if row._scDivH ~= wantDivH then
                            row._scDivH = wantDivH
                            row:SetHeight(wantDivH)
                        end
                        row._item = it
                        if row.fs then
                            local _, _, _, _, _, divTextX = ResolveStreamStyleMetrics(GetActiveStreamStyle())
                            if row._scDivTextX ~= divTextX then
                                row._scDivTextX = divTextX
                                row.fs:ClearAllPoints()
                                row.fs:SetPoint("TOPLEFT", row, "TOPLEFT", divTextX, -2)
                                row.fs:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, 2)
                            end
                            if row.fs._scFontSig ~= self._fontSig then
                                row.fs._scFontSig = self._fontSig
                                row.fs:SetFont(self._fontPath, self._fontSize, self._fontFlags)
                            end
                            local tr = it.r or (pal and pal.text and pal.text[1]) or 0.85
                            local tg = it.g or (pal and pal.text and pal.text[2]) or 0.90
                            local tb = it.b or (pal and pal.text and pal.text[3]) or 0.96
                            local colSig = tostring(tr) .. ":" .. tostring(tg) .. ":" .. tostring(tb)
                            if row.fs._scTextColSig ~= colSig then
                                row.fs._scTextColSig = colSig
                                row.fs:SetTextColor(tr, tg, tb, 1.0)
                            end
                            local divTxt = it.text or ""
                            if row.fs._scLastText ~= divTxt then
                                row.fs._scLastText = divTxt
                                row.fs:SetText(divTxt)
                            end
                            if canRepair and row.fs.GetStringHeight then
                                local dVerifySig = tostring(self._fontSig or "") .. ":" .. tostring(blockW)
                                if it._scDivHeightVerifiedSig ~= dVerifySig then
                                    local rowW = (row.GetWidth and row:GetWidth()) or 0
                                    if rowW >= 60 and math.abs(rowW - blockW) <= 4 then
                                        it._scDivHeightVerifiedSig = dVerifySig
                                        local renderedDivH = math.max(it.isNotice and 17 or 15, math.ceil(row.fs:GetStringHeight() or 0) + 4)
                                        if renderedDivH > (it.height or 0) then
                                            it.textHeight = renderedDivH - 4
                                            it.height = renderedDivH
                                            needHeightRepair = true
                                        end
                                    end
                                end
                            end
                        end
                        local ac = it.accentRgb
                        local styleSig = tostring(pal and pal.key or "")
                            .. ":" .. (it.isNotice and "N" or (it.isGroup and "G" or (it.isUnread and "U" or (it.hideRule and "H" or "R"))))
                            .. ":" .. (ac and (tostring(ac[1]) .. "," .. tostring(ac[2]) .. "," .. tostring(ac[3])) or "")
                        if row._scDivStyleSig ~= styleSig then
                            row._scDivStyleSig = styleSig
                            if it.isNotice then
                                local sBg = (pal and pal.surfaceBg) or { 0.08, 0.10, 0.14 }
                                row.noticeBg:SetVertexColor(sBg[1], sBg[2], sBg[3], 1.0)
                                row.noticeBg:Show()
                                local nac = ac or { 0.82, 0.62, 0.24 }
                                row.accentBar:SetVertexColor(nac[1], nac[2], nac[3], 1.0)
                                row.accentBar:Show()
                                row.ruleTex:Hide()
                            else
                                row.noticeBg:Hide()
                                row.accentBar:Hide()
                                if it.isGroup or it.isUnread then
                                    local gac = ac or (it.isUnread and { 1.0, 0.78, 0.24 } or { 0.48, 0.68, 1.0 })
                                    row.accentBar:SetVertexColor(gac[1], gac[2], gac[3], 1.0)
                                    row.accentBar:Show()
                                    row.ruleTex:Hide()
                                elseif it.hideRule then
                                    row.ruleTex:Hide()
                                else
                                    local borderCol = (pal and (pal.surfaceBorder or pal.border)) or { 0.42, 0.50, 0.62 }
                                    row.ruleTex:ClearAllPoints()
                                    row.ruleTex:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 1)
                                    row.ruleTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 1)
                                    row.ruleTex:SetVertexColor(borderCol[1] or 0.42, borderCol[2] or 0.50, borderCol[3] or 0.62, 1.0)
                                    row.ruleTex:Show()
                                end
                            end
                        end
                        ApplyDarkDividerFade(row, self._backdropAlpha, self._contentAlpha)
                        if not row:IsShown() then
                            row:Show()
                        end
                    end
                end
            end
            for i = usedTurns + 1, #turnPool do
                turnPool[i]._item = nil
                turnPool[i]:Hide()
            end
            for i = usedDividers + 1, #dividerPool do
                dividerPool[i]._item = nil
                dividerPool[i]:Hide()
            end
            if needHeightRepair and canRepair then
                local padTop, padBot, lineGap, headerGap = ResolveStreamStyleMetrics(GetActiveStreamStyle())
                for idx = 1, #items do
                    local it = items[idx]
                    if it and it._needsTurnRelayout then
                        it._needsTurnRelayout = nil
                        if it.kind == "TURN" and it.lines then
                            local yAcc = padTop
                            local lc = #it.lines
                            for li = 1, lc do
                                local ln = it.lines[li]
                                ln.yOffset = yAcc
                                yAcc = yAcc + (ln.height or 14)
                                if li < lc then
                                    yAcc = yAcc + (ln.isHeader and headerGap or lineGap)
                                end
                            end
                            it.height = math.max(12, yAcc + padBot)
                        end
                    end
                end
                RecomputeYOffsets()
                self._inHeightRepair = true
                self:RenderVisible()
                self._inHeightRepair = false
            end
        end

        function vp:TrimMemory()
            if self._itemPool and #self._itemPool > 0 then
                self._itemPool = {}
            end
            if self._linesArrPool and #self._linesArrPool > 0 then
                self._linesArrPool = {}
            end
            if self._lineEntryPool and #self._lineEntryPool > 0 then
                self._lineEntryPool = {}
            end
            if self._measureCache and next(self._measureCache) ~= nil then
                self._measureCache = {}
            end
        end

        if vp.HookScript then
            vp:HookScript("OnHide", function(selfVp)
                if selfVp and selfVp.TrimMemory then
                    selfVp:TrimMemory()
                end
            end)
        end

        function vp:Clear()
            for i = 1, #self._turnPool do
                self._turnPool[i]._item = nil
                self._turnPool[i]:Hide()
            end
            for i = 1, #self._dividerPool do
                self._dividerPool[i]._item = nil
                self._dividerPool[i]:Hide()
            end
            local items = self._items
            for i = 1, #items do
                ReleaseStreamItem(self, items[i])
                items[i] = nil
            end
            self._totalHeight = 0
            self._pxFromBottom = 0
        end

        function vp:TrimOldestItems(maxItems)
            local cap = tonumber(maxItems) or 200
            local items = self._items
            local total = #items
            if total <= cap then
                return 0, 0
            end
            local drop = total - cap
            local keptFirst = items[drop + 1]
            local shiftY = (keptFirst and keptFirst.yTop) or 0
            for i = 1, #self._turnPool do
                self._turnPool[i]._item = nil
            end
            for i = 1, #self._dividerPool do
                self._dividerPool[i]._item = nil
            end
            for i = 1, drop do
                ReleaseStreamItem(self, items[i])
                items[i] = nil
            end
            for i = 1, cap do
                local it = items[i + drop]
                items[i] = it
                if it then
                    it.yTop = math.max(0, (it.yTop or 0) - shiftY)
                    it.yBottom = math.max(0, (it.yBottom or 0) - shiftY)
                end
            end
            for i = total, cap + 1, -1 do
                items[i] = nil
            end
            self._totalHeight = math.max(0, (self._totalHeight or 0) - shiftY)
            return drop, shiftY
        end

        function vp:AddStreamDivider(text, divOpts, forceNotice)
            divOpts = divOpts or EMPTY_DIV_OPTS
            local vpW, _, _, divTextW, _, hasRealWidth = GetStreamInnerWidths()
            if hasRealWidth then
                self._lastMeasureWidth = vpW
            end
            local item = table.remove(self._itemPool) or {}
            item.kind = ((forceNotice == true) or divOpts.isNotice) and "NOTICE" or "DIVIDER"
            item.text = tostring(text or "")
            item.isGroup = (divOpts.isGroup == true)
            item.isUnread = (divOpts.isUnread == true)
            item.isNotice = ((forceNotice == true) or (divOpts.isNotice == true))
            item.isOtherAddon = (divOpts.isOtherAddon == true)
            item.sourceAddon = divOpts.sourceAddon
            item.hideRule = (divOpts.hideRule == true)
            item.accentRgb = divOpts.accentRgb
            item.r = divOpts.r
            item.g = divOpts.g
            item.b = divOpts.b
            MeasureDividerItem(item, divTextW)
            local items = self._items
            local prevIdx = #items
            if prevIdx > 0 then
                local prev = items[prevIdx]
                item.yTop = (prev.yBottom or 0) + STREAM_DIVIDER_GAP
            else
                item.yTop = 0
            end
            item.yBottom = item.yTop + item.height
            items[prevIdx + 1] = item
            self._totalHeight = item.yBottom
            return prevIdx + 1
        end

        function vp:AddNoticeStrip(text, noticeOpts)
            return self:AddStreamDivider(text, noticeOpts, true)
        end

        function vp:FindVisibleOtherAddonNoticeRows()
            local pool = self._dividerPool
            if type(pool) ~= "table" then
                return nil
            end
            local out = self._otherAddonRowsScratch
            if not out then
                out = {}
                self._otherAddonRowsScratch = out
            else
                wipe(out)
            end
            for i = 1, #pool do
                local row = pool[i]
                if row and row.IsShown and row:IsShown() and row._item and row._item.isOtherAddon == true then
                    out[#out + 1] = row
                end
            end
            if #out > 0 then
                return out
            end
            return nil
        end

        function vp:AddMessage(text, r, g, b)
            local optsScratch = self._addMsgOptsScratch
            if not optsScratch then
                optsScratch = { isNotice = false, hideRule = true }
                self._addMsgOptsScratch = optsScratch
            end
            optsScratch.hideRule = true
            optsScratch.r, optsScratch.g, optsScratch.b = r, g, b
            return self:AddStreamDivider(text, optsScratch, false)
        end

        function vp:PushChatMessage(spec)
            if type(spec) ~= "table" then return 0 end
            local styleKey = GetActiveStreamStyle()
            local padTop, padBot, lineGap, headerGap, turnGap, textX, padRight, isInline = ResolveStreamStyleMetrics(styleKey)
            local vpW, headTextW, contTextW, _, _, hasRealWidth = GetStreamInnerWidths()
            if hasRealWidth then
                self._lastMeasureWidth = vpW
            end
            local isOfficialInline = (styleKey == "official") and (type(spec.inlineText) == "string") and (spec.inlineText ~= "")
            local rawTxt = isOfficialInline and spec.inlineText or tostring(spec.text or "")
            local lineEntry = table.remove(self._lineEntryPool) or {}
            lineEntry.isHeader = nil
            lineEntry.msgIdx = spec.msgIdx
            lineEntry.threadKey = spec.threadKey
            lineEntry.ts = tonumber(spec.ts) or 0
            lineEntry.text = rawTxt
            local items = self._items
            local lastItem = items[#items]
            if (not isOfficialInline) and spec.appendToLastTurn and lastItem and lastItem.kind == "TURN" then
                local oldH = lastItem.height or 18
                local prevLine = lastItem.lines[#lastItem.lines]
                local gap = (prevLine and prevLine.isHeader) and headerGap or lineGap
                local newY = prevLine and ((prevLine.yOffset or padTop) + (prevLine.height or 14) + gap) or padTop
                local maxW = math.max(80, math.floor(headTextW or 80))
                local mBucketKey = (self._fontSig or "") .. ":" .. styleKey .. ":" .. tostring(self._fontSize or 12) .. ":" .. tostring(maxW)
                local lh, wrappedRows, effW = ComputeStreamLineMetrics(self._measureFs, rawTxt, headTextW, self._fontSize, self._measureCache, mBucketKey)
                local bubbleTextW = isInline and maxW or math.min(headTextW, math.max(lastItem.bubbleTextW or 24, effW or 24))
                lineEntry.isContinuation = true
                lineEntry.xOffset = textX
                lineEntry.naturalTextW = effW
                lineEntry.textWidth = bubbleTextW
                lineEntry.yOffset = newY
                lineEntry.height = lh
                lineEntry.wrappedRows = wrappedRows
                lastItem.lines[#lastItem.lines + 1] = lineEntry
                if bubbleTextW > (lastItem.bubbleTextW or 0) then
                    lastItem.bubbleTextW = bubbleTextW
                    lastItem.bubbleW = bubbleTextW + textX + padRight
                    for li = 1, #lastItem.lines do
                        lastItem.lines[li].textWidth = bubbleTextW
                    end
                end
                if spec.hasMention then lastItem.hasMention = true end
                if not lastItem.barColor and spec.barColor then lastItem.barColor = spec.barColor end
                local newH = math.max(isInline and 14 or 18, newY + lh + padBot)
                lastItem.height = newH
                lastItem.yBottom = (lastItem.yTop or 0) + newH
                self._totalHeight = (self._totalHeight or 0) + (newH - oldH)
                return #items
            end

            local linesArr = table.remove(self._linesArrPool) or {}
            local bodyIdx = 1
            if (not isOfficialInline) and type(spec.headerText) == "string" and spec.headerText ~= "" then
                local hdrEntry = table.remove(self._lineEntryPool) or {}
                hdrEntry.isHeader = true
                hdrEntry.msgIdx = spec.msgIdx
                hdrEntry.threadKey = spec.threadKey
                hdrEntry.ts = tonumber(spec.ts) or 0
                hdrEntry.text = spec.headerText
                linesArr[1] = hdrEntry
                bodyIdx = 2
            end
            linesArr[bodyIdx] = lineEntry
            local item = table.remove(self._itemPool) or {}
            item.kind = "TURN"
            item.isSelf = (spec.isSelf == true)
            item.hasMention = (spec.hasMention == true)
            item.barColor = spec.barColor
            item.senderKey = spec.senderKey
            item.startTs = lineEntry.ts
            item.lines = linesArr
            MeasureTurnItem(item, headTextW, contTextW)
            local prevIdx = #items
            if prevIdx > 0 then
                local prev = items[prevIdx]
                local gap = (prev.kind == "TURN") and turnGap or STREAM_DIVIDER_GAP
                item.yTop = (prev.yBottom or 0) + gap
            else
                item.yTop = 0
            end
            item.yBottom = item.yTop + item.height
            items[prevIdx + 1] = item
            self._totalHeight = item.yBottom
            return prevIdx + 1
        end

        function vp:FinalizeRender()
            self:RenderVisible()
        end

        function vp:ReflowAllWidths()
            local vpW, headTextW, contTextW, divTextW, _, hasRealWidth = GetStreamInnerWidths()
            self._lastMeasureWidth = hasRealWidth and vpW or nil
            local wasAtBottom = self:AtBottom()
            local prevAnchorMsgIdx = nil
            local prevAnchorItem = nil
            if not wasAtBottom then
                local topIdx = self:GetVisibleItemBounds()
                local topIt = self._items[topIdx]
                prevAnchorItem = topIt
                if topIt and topIt.kind == "TURN" and topIt.lines and topIt.lines[1] then
                    prevAnchorMsgIdx = topIt.lines[1].msgIdx
                end
            end
            local items = self._items
            for i = 1, #items do
                local it = items[i]
                if it.kind == "TURN" then
                    MeasureTurnItem(it, headTextW, contTextW)
                else
                    MeasureDividerItem(it, divTextW)
                end
            end
            RecomputeYOffsets()
            if wasAtBottom then
                self._pxFromBottom = 0
            elseif prevAnchorMsgIdx or prevAnchorItem then
                local maxR = self:GetMaxScrollRange()
                local matched = false
                for i = 1, #items do
                    local it = items[i]
                    if prevAnchorMsgIdx and it.kind == "TURN" and it.lines then
                        for li = 1, #it.lines do
                            if it.lines[li].msgIdx == prevAnchorMsgIdx then
                                self._pxFromBottom = math.max(0, math.min(maxR, maxR - (it.yTop or 0)))
                                matched = true
                                break
                            end
                        end
                    elseif prevAnchorItem and it == prevAnchorItem then
                        self._pxFromBottom = math.max(0, math.min(maxR, maxR - (it.yTop or 0)))
                        matched = true
                    end
                    if matched then break end
                end
            end
            self:RenderVisible()
        end

        function vp:SetScrollOffset(px)
            local maxR = self:GetMaxScrollRange()
            self._pxFromBottom = math.max(0, math.min(maxR, tonumber(px) or 0))
            self:RenderVisible()
        end

        function vp:ScrollByPixels(deltaPx)
            self:SetScrollOffset((self._pxFromBottom or 0) + (tonumber(deltaPx) or 0))
        end

        function vp:ScrollToBottom()
            self:SetScrollOffset(0)
        end

        function vp:ScrollToTop()
            self:SetScrollOffset(self:GetMaxScrollRange())
        end

        function vp:ScrollUp(mult)
            local step = math.max(54, math.floor(((self._fontSize or 14) * 4.2) + 0.5)) * math.max(1, tonumber(mult) or 1)
            self:ScrollByPixels(step)
        end

        function vp:ScrollDown(mult)
            local step = math.max(54, math.floor(((self._fontSize or 14) * 4.2) + 0.5)) * math.max(1, tonumber(mult) or 1)
            self:ScrollByPixels(-step)
        end

        function vp:PageUp()
            local step = math.max(80, math.floor(((self:GetHeight() or 220) * 0.85) + 0.5))
            self:ScrollByPixels(step)
        end

        function vp:PageDown()
            local step = math.max(80, math.floor(((self:GetHeight() or 220) * 0.85) + 0.5))
            self:ScrollByPixels(-step)
        end

        function vp:GetVisibleItemBounds()
            local vpH = (self.GetHeight and self:GetHeight()) or 0
            local totalH = self._totalHeight or 0
            local maxRange = math.max(0, totalH - vpH)
            local offset = math.max(0, math.min(maxRange, self._pxFromBottom or 0))
            local items = self._items
            local total = #items
            if total <= 0 then
                return 1, 0, offset, vpH, maxRange
            end
            local viewTop = maxRange - offset
            local viewBot = viewTop + vpH
            local topLimit = viewTop + 2
            local botLimit = viewBot - 2
            local lo, hi = 1, total
            local topIdx = total
            while lo <= hi do
                local mid = math.floor((lo + hi) * 0.5)
                if (items[mid].yBottom or 0) > topLimit then
                    topIdx = mid
                    hi = mid - 1
                else
                    lo = mid + 1
                end
            end
            local bottomIdx = 1
            for i = topIdx, total do
                if (items[i].yTop or 0) < botLimit then
                    bottomIdx = i
                else
                    break
                end
            end
            return topIdx, bottomIdx, offset, vpH, maxRange
        end

        function vp:ComputeSectionScrollOffset(anchorIdx)
            local items = self._items
            local it = anchorIdx and items[anchorIdx]
            local maxRange = self:GetMaxScrollRange()
            if not it or anchorIdx <= 1 then
                return maxRange
            end
            local peekPx = (anchorIdx > 1) and 22 or 0
            local targetTop = math.max(0, (it.yTop or 0) - peekPx)
            return math.max(0, math.min(maxRange, maxRange - targetTop))
        end

        function vp:SetFont(path, size, flags)
            local np = path or self._fontPath or "Fonts\\FRIZQT__.TTF"
            local nsSize = tonumber(size) or self._fontSize or 12
            local nf = flags or ""
            local sig = tostring(np) .. ":" .. tostring(nsSize) .. ":" .. tostring(nf)
            if self._fontSig == sig then
                return
            end
            self._fontSig = sig
            self._fontPath = np
            self._fontSize = nsSize
            self._fontFlags = nf
            self._measureFs:SetFont(np, nsSize, nf)
            if self._measureCache then
                self._measureCache = {}
            end
            if #(self._items or {}) > 0 then
                self:ReflowAllWidths()
            end
        end

        function vp:SetFontObject(fontObj)
            if (not fontObj) or fontObj == _G.ChatFontNormal then
                local p, s, f = Theme:GetOfficialChatFontSpec()
                self:SetFont(p, s, f or "")
                return
            end
            if fontObj and fontObj.GetFont then
                local p, s, f = fontObj:GetFont()
                self:SetFont(p, s, f or "")
            end
        end

        function vp:GetFont()
            return self._fontPath, self._fontSize, self._fontFlags
        end

        function vp:SetShadowColor(r, g, b, a)
            local nr, ng, nb, na = r or 0, g or 0, b or 0, a or 0.95
            local cur = self._shadowColor
            if cur and cur[1] == nr and cur[2] == ng and cur[3] == nb and cur[4] == na then
                return
            end
            if cur then
                cur[1], cur[2], cur[3], cur[4] = nr, ng, nb, na
            else
                self._shadowColor = { nr, ng, nb, na }
            end
            if self._measureFs and self._measureFs.SetShadowColor then
                self._measureFs:SetShadowColor(nr, ng, nb, na)
            end
            for i = 1, #self._turnPool do
                local blk = self._turnPool[i]
                for j = 1, #blk.linePool do
                    local fs = blk.linePool[j].fs
                    if fs and fs.SetShadowColor then
                        fs:SetShadowColor(nr, ng, nb, na)
                    end
                end
            end
            for i = 1, #self._dividerPool do
                local fs = self._dividerPool[i].fs
                if fs and fs.SetShadowColor then
                    fs:SetShadowColor(nr, ng, nb, na)
                end
            end
        end

        function vp:SetShadowOffset(x, y)
            local nx, ny = x or 1, y or -1
            local cur = self._shadowOffset
            if cur and cur[1] == nx and cur[2] == ny then
                return
            end
            if cur then
                cur[1], cur[2] = nx, ny
            else
                self._shadowOffset = { nx, ny }
            end
            if self._measureFs and self._measureFs.SetShadowOffset then
                self._measureFs:SetShadowOffset(nx, ny)
            end
            for i = 1, #self._turnPool do
                local blk = self._turnPool[i]
                for j = 1, #blk.linePool do
                    local fs = blk.linePool[j].fs
                    if fs and fs.SetShadowOffset then
                        fs:SetShadowOffset(nx, ny)
                    end
                end
            end
            for i = 1, #self._dividerPool do
                local fs = self._dividerPool[i].fs
                if fs and fs.SetShadowOffset then
                    fs:SetShadowOffset(nx, ny)
                end
            end
        end

        function vp:SetThemePalette(pal)
            self._palette = pal or Theme:GetPalette()
            local nextStyle = self._fixedStreamStyle or Theme:GetChatVisualStyle()
            local styleChanged = (self._streamStyle ~= nextStyle)
            self._streamStyle = nextStyle
            if styleChanged and self._measureCache then
                self._measureCache = {}
            end
            if #(self._items or {}) > 0 then
                if styleChanged then
                    self:ReflowAllWidths()
                else
                    self:RenderVisible()
                end
            end
        end

        function vp:SetVisualFade(backdropAlpha, contentAlpha)
            local bA = tonumber(backdropAlpha) or 1.0
            local cA = tonumber(contentAlpha) or 1.0
            if self._backdropAlpha == bA and self._contentAlpha == cA then
                return
            end
            self._backdropAlpha = bA
            self._contentAlpha = cA
            local styleKey = GetActiveStreamStyle()
            for i = 1, #self._turnPool do
                local blk = self._turnPool[i]
                if blk:IsShown() then
                    ApplyDarkTurnBlockFade(blk, blk._item, bA, cA, self._palette, blk._isHovering, styleKey)
                end
            end
            for i = 1, #self._dividerPool do
                local row = self._dividerPool[i]
                if row:IsShown() then
                    ApplyDarkDividerFade(row, bA, cA)
                end
            end
        end

        function vp:SetDragWindow(win)
            if not win or self._dragWin == win then return end
            self._dragWin = win
            if Theme and Theme.AttachDragHandle then
                Theme:AttachDragHandle(self, win)
                for i = 1, #self._turnPool do
                    local blk = self._turnPool[i]
                    Theme:AttachDragHandle(blk, win)
                    for j = 1, #blk.linePool do
                        Theme:AttachDragHandle(blk.linePool[j], win)
                    end
                end
                for i = 1, #self._dividerPool do
                    Theme:AttachDragHandle(self._dividerPool[i], win)
                end
            end
        end

        function vp:SetOnBubbleDoubleClick(fn)
            self._onBubbleDoubleClick = type(fn) == "function" and fn or nil
        end

        function vp:ScrollToMessageIndex(targetMsgIdx)
            if not targetMsgIdx or type(self._items) ~= "table" then return false end
            local targetItem = nil
            for i = #self._items, 1, -1 do
                local it = self._items[i]
                if it and not it.isDivider and type(it.lines) == "table" then
                    for j = 1, #it.lines do
                        if it.lines[j] and it.lines[j].msgIdx == targetMsgIdx then
                            targetItem = it
                            break
                        end
                    end
                    if targetItem then break end
                end
            end
            if not targetItem then return false end
            local vpH = math.max(40, math.floor((self.GetHeight and self:GetHeight()) or 0))
            local totalH = self._totalHeight or 0
            local maxRange = math.max(0, totalH - vpH)
            local desiredTop = math.max(0, (targetItem.yTop or 0) - math.floor(vpH * 0.28))
            self._pxFromBottom = math.max(0, math.min(maxRange, maxRange - desiredTop))
            targetItem._flashUntil = (GetTime and GetTime() or 0) + 1.4
            self:RenderVisible()
            if C_Timer and C_Timer.After then
                local flashRef = targetItem
                C_Timer.After(1.45, function()
                    if flashRef then flashRef._flashUntil = nil end
                    if self.RenderVisible and self:IsVisible() then
                        self:RenderVisible()
                    end
                end)
            end
            return true
        end

        function vp:SetMousePassThrough(passThrough)
            local mouseOn = not passThrough
            if self._mouseEnabled == mouseOn then return end
            self._mouseEnabled = mouseOn
            pcall(self.EnableMouse, self, mouseOn)
            pcall(self.EnableMouseWheel, self, mouseOn)
            for i = 1, #self._turnPool do
                local blk = self._turnPool[i]
                pcall(blk.EnableMouse, blk, mouseOn)
                if blk.EnableMouseWheel then
                    blk._scWheelEnabledState = mouseOn
                    pcall(blk.EnableMouseWheel, blk, mouseOn)
                end
                for j = 1, #blk.linePool do
                    local lf = blk.linePool[j]
                    pcall(lf.EnableMouse, lf, mouseOn)
                    if lf.EnableMouseWheel then
                        lf._scWheelEnabledState = mouseOn
                        pcall(lf.EnableMouseWheel, lf, mouseOn)
                    end
                end
            end
            for i = 1, #self._dividerPool do
                local row = self._dividerPool[i]
                pcall(row.EnableMouse, row, mouseOn)
                if row.EnableMouseWheel then
                    row._scWheelEnabledState = mouseOn
                    pcall(row.EnableMouseWheel, row, mouseOn)
                end
            end
        end

        vp:HookScript("OnShow", function(selfVp)
            if #(selfVp._items or {}) > 0 then
                local curW = math.floor(selfVp:GetWidth() or 0)
                if curW >= 60 and curW ~= (selfVp._lastMeasureWidth or 0) then
                    selfVp:ReflowAllWidths()
                else
                    selfVp:RenderVisible()
                end
            end
        end)

        vp:HookScript("OnSizeChanged", function(selfVp, w, h)
            local nw = math.floor(tonumber(w) or selfVp:GetWidth() or 0)
            local nh = math.floor(tonumber(h) or selfVp:GetHeight() or 0)
            if selfVp._inSizeRelayout or nw < 40 or nh < 20 then
                return
            end
            local prevW = selfVp._lastLayoutW or 0
            local prevH = selfVp._lastLayoutH or 0
            local widthChanged = (nw ~= prevW)
            local heightChanged = (nh ~= prevH)
            if not widthChanged and not heightChanged then
                return
            end
            selfVp._inSizeRelayout = true
            selfVp._lastLayoutW = nw
            selfVp._lastLayoutH = nh
            if widthChanged and #(selfVp._items or {}) > 0 then
                selfVp:ReflowAllWidths()
            elseif heightChanged and #(selfVp._items or {}) > 0 then
                selfVp:RenderVisible()
            end
            if type(selfVp._onLayoutChanged) == "function" then
                selfVp._onLayoutChanged()
            end
            selfVp._inSizeRelayout = false
        end)

        vp._fontSig = tostring(vp._fontPath) .. ":" .. tostring(vp._fontSize) .. ":" .. tostring(vp._fontFlags)
        return vp
    end
end

Theme.CHAT_SELF_BAR_COLOR = Theme.CHAT_SELF_BAR_COLOR or { 0.86, 0.64, 0.26 }
Theme.CHAT_SELF_BUBBLE_ACCENT = Theme.CHAT_SELF_BUBBLE_ACCENT or { 0.86, 0.64, 0.26 }
Theme.CHAT_MENTION_BAR_COLOR = Theme.CHAT_MENTION_BAR_COLOR or { 0.96, 0.74, 0.24 }
Theme.CHAT_FALLBACK_BAR_COLOR = Theme.CHAT_FALLBACK_BAR_COLOR or { 0.48, 0.58, 0.72 }
Theme._classBarColorCache = Theme._classBarColorCache or {}

--- Return a cached RGB color table for chat turn bar indicators (zero per-line table allocation).
function Theme:GetClassBarColor(classFile)
    if type(classFile) ~= "string" or classFile == "" then
        return nil
    end
    local cached = self._classBarColorCache[classFile]
    if cached ~= nil then
        return cached ~= false and cached or nil
    end
    if ns.Compat and ns.Compat.ClassColor then
        local cr, cg, cb = ns.Compat.ClassColor(classFile)
        if cr then
            local col = { cr, cg, cb }
            self._classBarColorCache[classFile] = col
            return col
        end
    end
    self._classBarColorCache[classFile] = false
    return nil
end

local SLASH_POPUP_MAX_ROWS = 8
local SLASH_POPUP_ROW_H = 24
local SLASH_POPUP_HEADER_H = 22

local function RefreshSlashPopupLayout(p)
    if not (p and p.rows) then return end
    local pal = Theme:GetPalette()
    if p._solidOpaqueBg and pal and pal.windowBg then
        p._solidOpaqueBg:SetVertexColor(pal.windowBg[1], pal.windowBg[2], pal.windowBg[3], 1.0)
    end
    local items = p._items or {}
    local total = #items
    local visCount = math.min(SLASH_POPUP_MAX_ROWS, total)
    if visCount <= 0 then
        p:Hide()
        return
    end
    local maxOff = math.max(0, total - visCount)
    p._scrollOffset = math.max(0, math.min(maxOff, p._scrollOffset or 0))
    p._selectedIdx = math.max(1, math.min(total, p._selectedIdx or 1))
    if p._selectedIdx <= p._scrollOffset then
        p._scrollOffset = p._selectedIdx - 1
    elseif p._selectedIdx > (p._scrollOffset + visCount) then
        p._scrollOffset = p._selectedIdx - visCount
    end

    local popW = p:GetWidth() or 360
    local maxCmdW = 58
    for slot = 1, visCount do
        local row = p.rows[slot]
        local item = items[p._scrollOffset + slot]
        if row and item then
            local c = item.color
            if c then
                row.cmdText:SetTextColor(c[1] or 0.9, c[2] or 0.85, c[3] or 0.7)
            else
                local txtCol = pal.textBright or { 0.96, 0.96, 0.98 }
                row.cmdText:SetTextColor(txtCol[1], txtCol[2], txtCol[3])
            end
            row.cmdText:SetWidth(0)
            row.cmdText:SetText(tostring(item.cmd or ""))
            local w = row.cmdText.GetStringWidth and row.cmdText:GetStringWidth() or 60
            if w > maxCmdW then maxCmdW = w end
        end
    end
    local colCmdLimit = math.max(72, math.min(math.floor(popW * 0.44), math.ceil(maxCmdW) + 4))
    local descX = 10 + colCmdLimit + 10
    local acc = pal.accent or { 0.85, 0.65, 0.25 }
    local txtBright = pal.textBright or pal.text or { 0.94, 0.94, 0.96 }
    local txtBody = pal.text or { 0.84, 0.84, 0.86 }
    local txtMuted = pal.textMuted or { 0.64, 0.66, 0.70 }
    local txtDim = pal.textDim or txtMuted

    for slot = 1, SLASH_POPUP_MAX_ROWS do
        local row = p.rows[slot]
        local itemIdx = p._scrollOffset + slot
        local item = (slot <= visCount) and items[itemIdx] or nil
        if item then
            local isSel = (itemIdx == p._selectedIdx)
            row._itemIdx = itemIdx

            row.cmdText:SetWidth(colCmdLimit)
            row.tagText:SetWidth(0)
            if isSel then
                row.highlightBg:SetVertexColor(acc[1], acc[2], acc[3], 0.20)
                row.highlightBg:Show()
                row.accentBar:SetVertexColor(acc[1], acc[2], acc[3], 1.0)
                row.accentBar:Show()
                row.tagText:SetText("Tab")
                row.tagText:SetTextColor(acc[1], acc[2], acc[3])
                row.descText:SetTextColor(txtBright[1], txtBright[2], txtBright[3])
            else
                row.highlightBg:Hide()
                row.accentBar:Hide()
                local tagStr = (type(item.tag) == "string" and item.tag ~= "") and item.tag or ""
                row.tagText:SetText(tagStr)
                row.tagText:SetTextColor(txtMuted[1], txtMuted[2], txtMuted[3])
                if item.available == false then
                    row.descText:SetTextColor(txtDim[1], txtDim[2], txtDim[3])
                else
                    row.descText:SetTextColor(txtBody[1], txtBody[2], txtBody[3])
                end
            end

            local tagW = row.tagText.GetStringWidth and math.ceil(row.tagText:GetStringWidth()) or 24
            row.tagText:SetWidth(math.max(1, tagW + 2))
            row.descText:ClearAllPoints()
            row.descText:SetPoint("LEFT", row, "LEFT", descX, 0)
            row.descText:SetPoint("RIGHT", row.tagText, "LEFT", -8, 0)
            row.descText:SetText(tostring(item.desc or ""))
            row:Show()
        else
            row._itemIdx = nil
            row:Hide()
        end
    end

    if p.headerTitle then
        p.headerTitle:SetText(tostring(p._modeTitle or (ns.L and ns.L["Commands"]) or "Commands"))
        local g = pal.textGold or acc
        p.headerTitle:SetTextColor(g[1], g[2], g[3])
    end
    if p.headerHint then
        local L = ns.L or {}
        local hintTxt = p._isBlizzEditBox and (L["Tab · Click"] or "Tab · Click") or (L["↑↓  Tab  Esc"] or "↑↓  Tab  Esc")
        if total > visCount then
            local startN = p._scrollOffset + 1
            local endN = p._scrollOffset + visCount
            hintTxt = string.format("%d-%d/%d · %s", startN, endN, total, hintTxt)
        end
        p.headerHint:SetTextColor(txtMuted[1], txtMuted[2], txtMuted[3])
        p.headerHint:SetText(hintTxt)
    end
    if p.headerDivider then
        local divCol = (pal and (pal.surfaceBorder or pal.accent)) or acc
        p.headerDivider:SetVertexColor(divCol[1], divCol[2], divCol[3], 0.32)
    end
end

local function EnsureSlashAutocomplete(self)
    if self._slashAutocomplete then
        return self._slashAutocomplete
    end
    local L = ns.L or {}
    local p = CreateFrame("Frame", "SocialCentralSlashAutocomplete", UIParent, "BackdropTemplate")
    p:Hide()
    p:EnableMouse(true)
    p:EnableMouseWheel(true)
    p:SetClampedToScreen(true)
    p._scNoBlizzHeader = true
    p._scNoStone = true
    p._scBlizzHeaderH = SLASH_POPUP_HEADER_H + 1
    local solidBg = p:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints()
    solidBg:SetTexture(WHITE8X8)
    solidBg:SetVertexColor(0.08, 0.08, 0.08, 1.0)
    p._solidOpaqueBg = solidBg
    p._lastClickAt = 0
    p._openedAt = 0
    p._focusLostSeq = 0
    p._selectedIdx = 1
    p._scrollOffset = 0
    p._items = {}
    p.rows = {}

    p:SetScript("OnMouseDown", function(selfP)
        selfP._lastClickAt = (GetTime and GetTime()) or 0
    end)

    p:SetScript("OnMouseWheel", function(selfP, delta)
        local items = selfP._items or {}
        local total = #items
        if total <= SLASH_POPUP_MAX_ROWS then return end
        local step = (delta and delta > 0) and -1 or 1
        local curOff = selfP._scrollOffset or 0
        local maxOff = total - SLASH_POPUP_MAX_ROWS
        local newOff = math.max(0, math.min(maxOff, curOff + step))
        if newOff ~= curOff then
            selfP._scrollOffset = newOff
            if selfP._selectedIdx <= newOff then
                selfP._selectedIdx = newOff + 1
            elseif selfP._selectedIdx > (newOff + SLASH_POPUP_MAX_ROWS) then
                selfP._selectedIdx = newOff + SLASH_POPUP_MAX_ROWS
            end
            RefreshSlashPopupLayout(selfP)
        end
    end)

    local fPath, fSize = STANDARD_TEXT_FONT, 11
    local nPath, nSize = STANDARD_TEXT_FONT, 12
    if self.GetReadableCounterFont then
        local p1, s1 = self:GetReadableCounterFont(10, 12, -1)
        if p1 then fPath, fSize = p1, s1 end
        local p2, s2 = self:GetReadableCounterFont(11, 13, 0)
        if p2 then nPath, nSize = p2, s2 end
    end
    local fSzInt = math.max(10, math.floor((fSize or 11) + 0.5))
    local nSzInt = math.max(11, math.floor((nSize or 12) + 0.5))

    local hTitle = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hTitle:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -5)
    hTitle:SetJustifyH("LEFT")
    if fPath and hTitle.SetFont then pcall(hTitle.SetFont, hTitle, fPath, fSzInt, "") end
    p.headerTitle = hTitle

    local hHint = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hHint:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, -5)
    hHint:SetJustifyH("RIGHT")
    hHint:SetTextColor(0.58, 0.65, 0.74)
    if fPath and hHint.SetFont then pcall(hHint.SetFont, hHint, fPath, math.max(10, fSzInt - 1), "") end
    p.headerHint = hHint

    local div = p:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", p, "TOPLEFT", 6, -(SLASH_POPUP_HEADER_H + 1))
    div:SetPoint("TOPRIGHT", p, "TOPRIGHT", -6, -(SLASH_POPUP_HEADER_H + 1))
    div:SetTexture(WHITE8X8)
    p.headerDivider = div
    p._scDecoratedRules = { div }

    for slot = 1, SLASH_POPUP_MAX_ROWS do
        local row = CreateFrame("Button", nil, p)
        row:SetHeight(SLASH_POPUP_ROW_H)
        local rowY = -(SLASH_POPUP_HEADER_H + 3 + (slot - 1) * SLASH_POPUP_ROW_H)
        row:SetPoint("TOPLEFT", p, "TOPLEFT", 5, rowY)
        row:SetPoint("TOPRIGHT", p, "TOPRIGHT", -5, rowY)
        row:EnableMouse(true)
        row:RegisterForClicks("LeftButtonUp")
        row:Hide()

        local hl = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        hl:SetAllPoints(row)
        hl:SetTexture(WHITE8X8)
        hl:Hide()
        row.highlightBg = hl

        local bar = row:CreateTexture(nil, "ARTWORK")
        bar:SetSize(2, SLASH_POPUP_ROW_H - 6)
        bar:SetPoint("LEFT", row, "LEFT", 2, 0)
        bar:SetTexture(WHITE8X8)
        bar:Hide()
        row.accentBar = bar

        local cmdTxt = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cmdTxt:SetPoint("LEFT", row, "LEFT", 10, 0)
        cmdTxt:SetJustifyH("LEFT")
        if cmdTxt.SetWordWrap then cmdTxt:SetWordWrap(false) end
        if nPath and cmdTxt.SetFont then pcall(cmdTxt.SetFont, cmdTxt, nPath, math.max(11, nSzInt - 1), "") end
        row.cmdText = cmdTxt

        local tagTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tagTxt:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        tagTxt:SetJustifyH("RIGHT")
        if tagTxt.SetWordWrap then tagTxt:SetWordWrap(false) end
        if fPath and tagTxt.SetFont then pcall(tagTxt.SetFont, tagTxt, fPath, math.max(10, fSzInt - 1), "") end
        row.tagText = tagTxt

        local descTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        descTxt:SetJustifyH("LEFT")
        if descTxt.SetWordWrap then descTxt:SetWordWrap(false) end
        if fPath and descTxt.SetFont then pcall(descTxt.SetFont, descTxt, fPath, fSzInt, "") end
        row.descText = descTxt

        row:SetScript("OnEnter", function(selfRow)
            if not selfRow._itemIdx then return end
            local nowT = (GetTime and GetTime()) or 0
            if (nowT - (p._openedAt or 0)) < 0.08 then
                return
            end
            if p._selectedIdx ~= selfRow._itemIdx then
                p._selectedIdx = selfRow._itemIdx
                RefreshSlashPopupLayout(p)
            end
        end)
        row:SetScript("OnMouseDown", function()
            p._lastClickAt = (GetTime and GetTime()) or 0
        end)
        row:SetScript("OnClick", function(selfRow)
            p._lastClickAt = (GetTime and GetTime()) or 0
            if selfRow._itemIdx then
                Theme:AcceptSlashAutocomplete(selfRow._itemIdx, "click")
            end
        end)

        p.rows[slot] = row
    end

    p._hintText = L["↑↓  Tab  Esc"]
    self:RegisterListener(function()
        if p:IsShown() then
            Theme:ApplyBackdrop(p, "window")
            RefreshSlashPopupLayout(p)
        end
    end)
    self._slashAutocomplete = p
    return p
end

--- Hide the floating slash command autocomplete popover unconditionally.
function Theme:HideSlashAutocomplete()
    local p = self._slashAutocomplete
    if not p then return end
    p._editBox = nil
    p._anchorFrame = nil
    p._onAccept = nil
    p._isBlizzEditBox = nil
    p._items = {}
    p._exactMatch = false
    p._navigated = false
    p._selectedIdx = 1
    p._scrollOffset = 0
    p._focusLostSeq = (p._focusLostSeq or 0) + 1
    if p:IsShown() then
        p:Hide()
    end
end

--- Hide slash autocomplete on focus loss only after allowing pointer clicks to resolve.
function Theme:HideSlashAutocompleteIfBox(editBox, delayOnFocusLost)
    local p = self._slashAutocomplete
    if not (p and p:IsShown()) then return end
    if editBox and p._editBox ~= editBox then return end
    if delayOnFocusLost and C_Timer and C_Timer.After then
        p._focusLostSeq = (p._focusLostSeq or 0) + 1
        local seq = p._focusLostSeq
        C_Timer.After(0.12, function()
            local nowT = (GetTime and GetTime()) or 0
            if p:IsShown()
                and p._focusLostSeq == seq
                and (not editBox or p._editBox == editBox)
                and (nowT - (p._lastClickAt or 0)) > 0.16
            then
                if not (editBox and editBox.HasFocus and editBox:HasFocus()) then
                    Theme:HideSlashAutocomplete()
                end
            end
        end)
    else
        self:HideSlashAutocomplete()
    end
end

--- Return whether slash autocomplete is currently open (optionally bound to a specific EditBox).
function Theme:IsSlashAutocompleteShown(editBox)
    local p = self._slashAutocomplete
    if not (p and p:IsShown() and type(p._items) == "table" and #p._items > 0) then
        return false
    end
    if editBox and p._editBox ~= editBox then
        return false
    end
    return true
end

--- Return true when pressing Enter should complete the highlighted command instead of submitting immediately.
function Theme:ShouldEnterAcceptSlashAutocomplete(editBox)
    local p = self._slashAutocomplete
    if not self:IsSlashAutocompleteShown(editBox) then
        return false
    end
    if p._navigated == true then
        return true
    end
    if p._isMentionMode == true or p._isPlayerArgMode == true then
        return false
    end
    return p._exactMatch ~= true
end

--- Move the active selection up/down inside the slash autocomplete popover.
function Theme:MoveSlashAutocompleteSelection(delta, editBox)
    local p = self._slashAutocomplete
    if not self:IsSlashAutocompleteShown(editBox) then
        return false
    end
    local total = #p._items
    if total <= 0 then return false end
    local cur = p._selectedIdx or 1
    local nxt = ((cur - 1 + (delta or 1)) % total) + 1
    p._selectedIdx = nxt
    p._navigated = true
    RefreshSlashPopupLayout(p)
    return true
end

--- Complete the chosen slash suggestion inside the bound EditBox.
function Theme:AcceptSlashAutocomplete(idx, triggerKind)
    local p = self._slashAutocomplete
    if not (p and p:IsShown() and p._editBox and type(p._items) == "table") then
        return false
    end
    local item = p._items[idx or p._selectedIdx or 1]
    if not item then
        return false
    end
    local eb = p._editBox
    if p._isBlizzEditBox and ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
        return false
    end
    local threadKey = p._threadKey
    local onAccept = p._onAccept
    local anchorFrame = p._anchorFrame or eb
    local isBlizz = p._isBlizzEditBox
    local insertText = tostring(item.insert or item.cmd or "")
    local keepSuggestions = (item.takesArgs == true)

    p._focusLostSeq = (p._focusLostSeq or 0) + 1
    p._navigated = false
    if not keepSuggestions then
        self:HideSlashAutocomplete()
    end
    if isBlizz then
        if _G.AutoComplete_HideIfAttachedTo then
            pcall(_G.AutoComplete_HideIfAttachedTo, eb)
        elseif _G.AutoCompleteBox and _G.AutoCompleteBox.Hide then
            local okF, forb = false, true
            if _G.AutoCompleteBox.IsForbidden then
                okF, forb = pcall(_G.AutoCompleteBox.IsForbidden, _G.AutoCompleteBox)
            else
                okF, forb = true, false
            end
            if okF and not forb then
                local okP, acPar = ns.Safe.Field(_G.AutoCompleteBox, "parent")
                if okP and (acPar == nil or acPar == eb) then
                    pcall(_G.AutoCompleteBox.Hide, _G.AutoCompleteBox)
                end
            end
        end
    end
    p._accepting = true
    p._acceptingPlayerTarget = (item and item.isPlayerTarget == true) or false
    if eb.SetText then
        eb:SetText(insertText)
    end
    if eb.SetCursorPosition then
        eb:SetCursorPosition(#insertText)
    end
    p._accepting = false
    p._acceptingPlayerTarget = false

    local handledByCallback = false
    if type(onAccept) == "function" then
        local okCb, cbRes = pcall(onAccept, eb, item, triggerKind, insertText)
        if okCb and cbRes == true then
            handledByCallback = true
        end
    end
    if handledByCallback then
        self:HideSlashAutocomplete()
    else
        local ebReady = (eb.IsShown == nil or eb:IsShown() == true)
            and (eb.IsEnabled == nil or eb:IsEnabled() == true)
        if ebReady and eb.SetFocus then
            eb:SetFocus()
        end
        if keepSuggestions and ebReady then
            self:UpdateSlashAutocomplete(eb, threadKey, {
                anchorFrame = anchorFrame,
                onAccept = onAccept,
                isBlizzEditBox = isBlizz,
            })
        elseif not keepSuggestions then
            self:HideSlashAutocomplete()
        end
    end
    return true
end

--- Update and anchor the slash autocomplete popover for the active chat EditBox.
function Theme:UpdateSlashAutocomplete(editBox, threadKey, opts)
    if self._slashAutocomplete and self._slashAutocomplete._accepting then
        return false
    end
    if (ns and ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled())
        or (ns and ns.db and ns.db.settings and ns.db.settings.moduleChatEnabled == false)
    then
        self:HideSlashAutocomplete()
        return false
    end
    if not (editBox and ns.Chat and ns.Chat.GetSlashSuggestions) then
        self:HideSlashAutocomplete()
        return false
    end
    local focused = editBox.HasFocus and editBox:HasFocus()
    if not focused then
        self:HideSlashAutocompleteIfBox(editBox, false)
        return false
    end
    local rawTxt = (ns.Safe and ns.Safe.String and ns.Safe.String(editBox:GetText()))
        or (editBox.GetText and type(editBox:GetText()) == "string" and editBox:GetText())
        or ""
    local items, modeTitle, exactMatch = ns.Chat:GetSlashSuggestions(rawTxt, threadKey, 24)
    local isMentionMode = false
    if (type(items) ~= "table" or #items == 0) and ns.Chat.GetAtMentionSuggestions then
        items, modeTitle, exactMatch = ns.Chat:GetAtMentionSuggestions(rawTxt, threadKey, 10)
        if type(items) == "table" and #items > 0 then
            isMentionMode = true
        end
    end
    if type(items) ~= "table" or #items == 0 then
        self:HideSlashAutocomplete()
        return false
    end

    local p = EnsureSlashAutocomplete(self)
    local wasShown = p:IsShown()
    local prevQuery = p._lastQuery
    p._focusLostSeq = (p._focusLostSeq or 0) + 1
    p._editBox = editBox
    p._threadKey = threadKey
    p._anchorFrame = (opts and opts.anchorFrame) or editBox
    p._onAccept = opts and opts.onAccept or nil
    p._isBlizzEditBox = (opts and opts.isBlizzEditBox == true) or false
    p._items = items
    p._modeTitle = modeTitle
    p._exactMatch = (exactMatch == true)
    p._isMentionMode = isMentionMode
    p._isPlayerArgMode = (not isMentionMode) and (type(items[1]) == "table" and items[1].isPlayerTarget == true) or false

    if (not wasShown) or prevQuery ~= rawTxt then
        p._selectedIdx = 1
        p._scrollOffset = 0
        p._navigated = false
        p._lastQuery = rawTxt
    end
    if not wasShown then
        p._openedAt = (GetTime and GetTime()) or 0
    end

    local anchor = p._anchorFrame
    local aW = (anchor and anchor.GetWidth and anchor:GetWidth()) or 340
    local popW = math.max(330, math.min(440, (aW > 180) and (aW + 18) or 360))
    local visCount = math.min(SLASH_POPUP_MAX_ROWS, #items)
    local popH = SLASH_POPUP_HEADER_H + 8 + (visCount * SLASH_POPUP_ROW_H)
    p:SetSize(popW, popH)

    self:ApplyBackdrop(p, "window")
    if not wasShown then
        self:PrepareTopOverlayModal(p, 910, { aboveShownModals = true })
    else
        local mapShown = _G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown()
        if mapShown then
            self:PrepareTopOverlayModal(p, 2760, { aboveShownModals = true })
        end
    end

    p:ClearAllPoints()
    local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 768
    local topY = (anchor and anchor.GetTop and anchor:GetTop()) or 0
    if (topY + popH + 14) > screenH then
        p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    else
        p:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
    end

    RefreshSlashPopupLayout(p)
    p:Show()
    if p.Raise then p:Raise() end
    return true
end

local function IsSafeBlizzFrameShown(frm)
    if type(frm) ~= "table" or not frm.IsForbidden then
        return false
    end
    if not (ns.Safe and ns.Safe.MethodBool) then
        return false
    end
    if ns.Safe.MethodBool(frm, "IsForbidden") ~= false then
        return false
    end
    return ns.Safe.MethodBool(frm, "IsShown") == true
end

function Theme:ShowBlizzardSocialFilterGuide()
    if not self.ShowNpcGuide then
        return false
    end
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return false
    end
    local function TargetSettingsSearchBox()
        local sp = _G.SettingsPanel
        if not IsSafeBlizzFrameShown(sp) then
            return nil
        end
        local sb = sp.SearchBox
        if IsSafeBlizzFrameShown(sb) then
            return sb
        end
        return sp
    end
    local spRef = _G.SettingsPanel
    if spRef and not self._blizzSocialGuideHideHooked and spRef.HookScript and spRef.IsForbidden then
        local okF, forb = pcall(spRef.IsForbidden, spRef)
        if okF and not forb then
            self._blizzSocialGuideHideHooked = true
            pcall(spRef.HookScript, spRef, "OnHide", function()
                if Theme and Theme.HideNpcGuide then
                    Theme:HideNpcGuide("blizz_social_filter_guide")
                end
            end)
        end
    end
    return self:ShowNpcGuide({
        key = "blizz_social_filter_guide",
        manual = true,
        title = L["Find Mature Language Filter"],
        doneLabel = L["Got it!"],
        defaultTarget = TargetSettingsSearchBox,
        isAnchorVisible = function()
            return IsSafeBlizzFrameShown(_G.SettingsPanel)
        end,
        steps = {
            {
                title = L["Find Mature Language Filter"],
                tag = "|cff1d4ed8" .. L["Settings Search"] .. "|r",
                text = L["Type |cff1d4ed8mature|r or search in Social Options to turn Mature Language Filter on or off."],
                target = TargetSettingsSearchBox,
            },
        },
    }) ~= nil
end

function Theme:OpenBlizzardSocialOptions()
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        if ns.Print then
            ns:Print("%s", L["Unavailable during combat."])
        end
        return false
    end
    local opened = false
    local blizzSettings = _G.Settings
    if blizzSettings and blizzSettings.OpenToCategory then
        local targetId = nil
        if blizzSettings.GetCategory then
            local candidates = {
                _G.SOCIAL_LABEL,
                "Social",
                blizzSettings.SOCIAL_CATEGORY_ID,
            }
            for i = 1, #candidates do
                local cand = candidates[i]
                if cand ~= nil and cand ~= "" then
                    local okCat, cat = pcall(blizzSettings.GetCategory, cand)
                    if okCat and cat and cat.GetID then
                        local okId, cid = pcall(cat.GetID, cat)
                        if okId and cid then
                            targetId = cid
                            break
                        end
                    end
                end
            end
        end
        if not targetId and blizzSettings.GetAllCategories then
            local okAll, cats = pcall(blizzSettings.GetAllCategories)
            if okAll and type(cats) == "table" then
                local want = type(_G.SOCIAL_LABEL) == "string" and _G.SOCIAL_LABEL:lower() or "social"
                local function FindInCatList(list, depth)
                    if type(list) ~= "table" or depth > 3 then
                        return nil
                    end
                    for _, cat in ipairs(list) do
                        if cat and cat.GetName and cat.GetID then
                            local okN, cname = pcall(cat.GetName, cat)
                            if okN and type(cname) == "string" then
                                local clow = cname:lower()
                                if clow == want or clow == "social" then
                                    local okId, cid = pcall(cat.GetID, cat)
                                    if okId and cid then
                                        return cid
                                    end
                                end
                            end
                            if cat.GetSubcategories then
                                local okSub, subs = pcall(cat.GetSubcategories, cat)
                                if okSub and type(subs) == "table" then
                                    local found = FindInCatList(subs, depth + 1)
                                    if found then
                                        return found
                                    end
                                end
                            end
                        end
                    end
                    return nil
                end
                targetId = FindInCatList(cats, 1)
            end
        end
        if not targetId then
            targetId = blizzSettings.SOCIAL_CATEGORY_ID
        end
        if targetId and pcall(blizzSettings.OpenToCategory, targetId) then
            opened = true
        end
    end
    if not opened then
        local sp = _G.SettingsPanel
        if sp and sp.Open and sp.IsForbidden then
            local okF, forb = pcall(sp.IsForbidden, sp)
            if okF and not forb then
                opened = pcall(sp.Open, sp)
            end
        elseif _G.InterfaceOptionsFrame_OpenToCategory then
            opened = pcall(_G.InterfaceOptionsFrame_OpenToCategory, _G.SOCIAL_LABEL or "Social")
        end
    end
    if opened then
        if C_Timer and C_Timer.After then
            C_Timer.After(0.15, function()
                Theme:ShowBlizzardSocialFilterGuide()
            end)
        else
            self:ShowBlizzardSocialFilterGuide()
        end
    end
    return opened
end

local function SyncInlineNoticeProgressBar(overlay)
    local card = overlay and overlay._card
    local bar = card and card._progressBar
    if not (bar and overlay._totalDuration and overlay._totalDuration > 0) then
        return
    end
    local frac = math.max(0.0, math.min(1.0, (overlay._remaining or 0) / overlay._totalDuration))
    local fullW = math.max(8, (card:GetWidth() or 220) - 4)
    bar:SetWidth(math.max(1, math.floor(fullW * frac + 0.5)))
end

local function InlineNoticeOverlayOnUpdate(overlay, elapsed)
    local dt = math.min(0.1, math.max(0, tonumber(elapsed) or 0))
    if (overlay._fadeElapsed or 0) < 0.14 then
        overlay._fadeElapsed = math.min(0.14, (overlay._fadeElapsed or 0) + dt)
        local alphaFrac = math.max(0.05, math.min(1.0, overlay._fadeElapsed / 0.14))
        overlay:SetAlpha(alphaFrac)
    elseif overlay:GetAlpha() < 0.99 then
        overlay:SetAlpha(1.0)
    end
    local card = overlay._card
    local closeBtn = card and card._closeBtn
    local actionBtn = card and card._actionBtn
    local bar = card and card._progressBar
    local isHov = (card and card.IsMouseOver and card:IsMouseOver() == true)
        or (closeBtn and closeBtn.IsMouseOver and closeBtn:IsMouseOver() == true)
        or (actionBtn and actionBtn:IsShown() and actionBtn.IsMouseOver and actionBtn:IsMouseOver() == true)
    if isHov then
        overlay._remaining = math.max(overlay._remaining or 0, 2.2)
        if bar and not overlay._pausedVisual then
            overlay._pausedVisual = true
            bar:SetVertexColor(0.45, 0.78, 1.0, 0.90)
            SyncInlineNoticeProgressBar(overlay)
        end
        return
    end
    if bar and overlay._pausedVisual then
        overlay._pausedVisual = nil
        bar:SetVertexColor(0.96, 0.54, 0.24, 0.92)
    end
    overlay._remaining = (overlay._remaining or 4.0) - dt
    overlay._barAccum = (overlay._barAccum or 0) + dt
    if overlay._barAccum >= 0.033 then
        overlay._barAccum = 0
        SyncInlineNoticeProgressBar(overlay)
    end
    if overlay._remaining <= 0 then
        overlay:Hide()
    end
end

function Theme:RefreshInlineNoticeOverlayTheme(overlay, pal)
    if not (overlay and overlay._card) then
        return
    end
    local p = pal or self:GetPalette()
    local card = overlay._card
    if overlay._scrim then
        overlay._scrim:SetVertexColor(0.01, 0.01, 0.02, 0.80)
    end
    self:ApplyBackdrop(card, "surface", p)
    if card.SetBackdropBorderColor then
        card:SetBackdropBorderColor(0.95, 0.50, 0.28, 0.96)
    end
    if card._solidBg then
        local bg = (p and (p.windowBg or p.surfaceBg)) or { 0.08, 0.08, 0.10, 1.0 }
        card._solidBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
    end
    if card._title then
        local tc = (p and (p.textGold or p.accent)) or { 1.0, 0.85, 0.35 }
        card._title:SetTextColor(tc[1], tc[2], tc[3])
    end
    if card._hdrRule then
        local rc = (p and (p.surfaceBorder or p.windowBorder)) or { 0.45, 0.40, 0.30 }
        card._hdrRule:SetColorTexture(rc[1], rc[2], rc[3], 0.35)
    end
    if card._closeBtn then
        self:StyleButton(card._closeBtn, "default")
    end
    if card._actionBtn and card._actionBtn:IsShown() then
        self:StyleButton(card._actionBtn, overlay._actionVariant or "primary")
    end
    if card._secondaryBtn and card._secondaryBtn:IsShown() then
        self:StyleButton(card._secondaryBtn, overlay._secondaryActionVariant or "default")
    end
end

function Theme:ReflowInlineNoticeOverlay(overlay)
    if not (overlay and overlay._card and overlay._txt) then
        return
    end
    local card = overlay._card
    local txt = overlay._txt
    local pFrm = overlay._parentFrame
    local availW = (overlay.GetWidth and overlay:GetWidth()) or 0
    local availH = (overlay.GetHeight and overlay:GetHeight()) or 0
    if availW <= 40 and pFrm and pFrm.GetWidth then
        availW = math.max(220, (pFrm:GetWidth() or 380) - 8)
    end
    if availH <= 40 and pFrm and pFrm.GetHeight then
        availH = math.max(100, (pFrm:GetHeight() or 220) - 32)
    end
    if availW <= 40 then availW = 360 end
    if availH <= 40 then availH = 180 end

    local maxCardW = overlay._maxWidth or 390
    local hasAction = (overlay._onActionFn ~= nil and card._actionBtn ~= nil)
    local hasSecondary = (overlay._onSecondaryFn ~= nil and card._secondaryBtn ~= nil)
    if hasSecondary and maxCardW < 450 then
        maxCardW = 450
    end
    local cardW = math.max(196, math.min(maxCardW, availW - 24))
    txt:SetWidth(math.max(140, cardW - 24))
    local txtH = math.max(16, math.ceil((txt.GetStringHeight and txt:GetStringHeight()) or 16))
    local btnMaxW = math.max(96, cardW - 24)
    if hasAction then
        self:SetButtonText(card._actionBtn, overlay._actionLabel or L["Settings"])
        self:AutoFitButton(card._actionBtn, 68, 16, btnMaxW)
        card._actionBtn:SetHeight(22)
        self:StyleButton(card._actionBtn, overlay._actionVariant or "primary")
        card._actionBtn:Show()
    elseif card._actionBtn then
        card._actionBtn:Hide()
    end
    if hasSecondary then
        self:SetButtonText(card._secondaryBtn, overlay._secondaryActionLabel or L["Cancel"])
        self:AutoFitButton(card._secondaryBtn, 68, 16, btnMaxW)
        card._secondaryBtn:SetHeight(22)
        self:StyleButton(card._secondaryBtn, overlay._secondaryActionVariant or "default")
        card._secondaryBtn:Show()
    elseif card._secondaryBtn then
        card._secondaryBtn:Hide()
    end
    local actW = hasAction and (card._actionBtn:GetWidth() or 90) or 0
    local secW = hasSecondary and (card._secondaryBtn:GetWidth() or 90) or 0
    local rowBtnW = actW + (hasSecondary and (secW + 6) or 0)
    if (rowBtnW + 24) > cardW and cardW < (availW - 10) then
        cardW = math.min(availW - 10, math.max(cardW, rowBtnW + 24))
        txt:SetWidth(math.max(140, cardW - 24))
        txtH = math.max(16, math.ceil((txt.GetStringHeight and txt:GetStringHeight()) or 16))
        btnMaxW = math.max(96, cardW - 24)
        if hasAction then
            self:AutoFitButton(card._actionBtn, 68, 16, btnMaxW)
            card._actionBtn:SetHeight(22)
            actW = card._actionBtn:GetWidth() or actW
        end
        if hasSecondary then
            self:AutoFitButton(card._secondaryBtn, 68, 16, btnMaxW)
            card._secondaryBtn:SetHeight(22)
            secW = card._secondaryBtn:GetWidth() or secW
        end
        rowBtnW = actW + (hasSecondary and (secW + 6) or 0)
    end
    local twoRowBtns = hasAction and hasSecondary and ((rowBtnW + 22) > cardW)
    local footNeed = (twoRowBtns and 58) or (hasAction and 32) or (hasSecondary and 32) or 24
    local needWithHint = 34 + txtH + footNeed
    if needWithHint > math.max(82, availH - 12) and cardW < (availW - 10) then
        cardW = math.max(cardW, math.floor(availW - 10))
        txt:SetWidth(math.max(140, cardW - 24))
        txtH = math.max(16, math.ceil((txt.GetStringHeight and txt:GetStringHeight()) or 16))
        twoRowBtns = hasAction and hasSecondary and ((rowBtnW + 22) > cardW)
        footNeed = (twoRowBtns and 58) or (hasAction and 32) or (hasSecondary and 32) or 24
        needWithHint = 34 + txtH + footNeed
    end
    if hasAction and card._actionBtn then
        card._actionBtn:ClearAllPoints()
        card._actionBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 7)
    end
    if hasSecondary and card._secondaryBtn then
        card._secondaryBtn:ClearAllPoints()
        if twoRowBtns and hasAction and card._actionBtn then
            card._secondaryBtn:SetPoint("BOTTOMRIGHT", card._actionBtn, "TOPRIGHT", 0, 4)
        elseif hasAction and card._actionBtn then
            card._secondaryBtn:SetPoint("RIGHT", card._actionBtn, "LEFT", -6, 0)
        else
            card._secondaryBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 7)
        end
    end
    local leftMostBtn = (hasSecondary and not twoRowBtns and card._secondaryBtn) or (hasAction and card._actionBtn) or (hasSecondary and card._secondaryBtn)
    local occupiedW = twoRowBtns and math.max(actW, secW) or rowBtnW
    local remHintW = (hasAction or hasSecondary) and (cardW - occupiedW - 28) or (cardW - 24)
    local showHint = (remHintW >= 72) and (((hasAction or hasSecondary) and (needWithHint <= math.max(92, availH - 8))) or ((not hasAction and not hasSecondary) and (needWithHint <= math.max(82, availH - 10))))
    if card._hint then
        card._hint:ClearAllPoints()
        card._hint:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 12, (hasAction or hasSecondary) and 11 or 7)
        if leftMostBtn and (not twoRowBtns) then
            card._hint:SetPoint("RIGHT", leftMostBtn, "LEFT", -8, 0)
        elseif hasAction and card._actionBtn then
            card._hint:SetPoint("RIGHT", card._actionBtn, "LEFT", -8, 0)
        else
            card._hint:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        end
        card._hint:SetShown(showHint)
    end
    local footerReserve = twoRowBtns and 60 or ((hasAction or hasSecondary) and 34 or (showHint and 24 or 8))
    if card._textClip then
        card._textClip:ClearAllPoints()
        card._textClip:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -32)
        card._textClip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, footerReserve)
    end
    local needH = 34 + txtH + (twoRowBtns and 58 or ((hasAction or hasSecondary) and 32 or (showHint and 24 or 10)))
    local cardH = math.min(math.max(66, needH), math.max(66, availH - 10))
    card:SetSize(cardW, cardH)
    SyncInlineNoticeProgressBar(overlay)
end

function Theme:CreateInlineNoticeOverlay(parentFrame, opts)
    opts = opts or {}
    local overlay = CreateFrame("Frame", nil, parentFrame)
    overlay._parentFrame = parentFrame
    overlay._maxWidth = opts.maxWidth or 390
    overlay:SetPoint("TOPLEFT", opts.topAnchor or parentFrame, opts.topPoint or "TOPLEFT", opts.topOffsetX or 2, opts.topOffsetY or -2)
    overlay:SetPoint("BOTTOMRIGHT", opts.bottomAnchor or parentFrame, opts.bottomPoint or "BOTTOMRIGHT", opts.bottomOffsetX or -2, opts.bottomOffsetY or 2)
    overlay:EnableMouse(true)
    if overlay.SetClipsChildren then
        pcall(overlay.SetClipsChildren, overlay, true)
    end

    local scrim = overlay:CreateTexture(nil, "BACKGROUND", nil, -4)
    scrim:SetAllPoints(overlay)
    scrim:SetTexture(WHITE8X8)
    scrim:SetVertexColor(0.01, 0.01, 0.02, 0.80)
    overlay._scrim = scrim

    local card = CreateFrame("Frame", nil, overlay, "BackdropTemplate")
    card:SetPoint("CENTER", overlay, "CENTER", 0, 0)
    card:SetSize(280, 92)
    card:EnableMouse(true)
    if card.SetClipsChildren then
        pcall(card.SetClipsChildren, card, true)
    end
    overlay._card = card

    local solidBg = card:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints(card)
    solidBg:SetTexture(WHITE8X8)
    solidBg:SetVertexColor(0.09, 0.09, 0.11, 1.0)
    card._solidBg = solidBg

    local accent = card:CreateTexture(nil, "OVERLAY", nil, 1)
    accent:SetWidth(3)
    accent:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -2)
    accent:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 4)
    accent:SetTexture(WHITE8X8)
    accent:SetVertexColor(0.96, 0.54, 0.24, 1.0)

    local ico = card:CreateTexture(nil, "OVERLAY", nil, 2)
    ico:SetSize(15, 15)
    ico:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
    ico:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")

    local closeBtn = self:CreateCloseButton(card, { size = 18, hitInset = -2 })
    closeBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -5, -5)
    closeBtn:HookScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(L["Close"], 1.0, 0.85, 0.25, 1, true)
            GameTooltip:Show()
        end
    end)
    closeBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    closeBtn:SetScript("OnClick", function()
        overlay:Hide()
    end)
    card._closeBtn = closeBtn

    local title = card:CreateFontString(nil, "OVERLAY", self:GetFontObject("caption"))
    title:SetPoint("LEFT", ico, "RIGHT", 6, 0)
    title:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetText(L["Notice"])
    card._title = title

    local hdrRule = card:CreateTexture(nil, "ARTWORK", nil, 1)
    hdrRule:SetHeight(1)
    hdrRule:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -26)
    hdrRule:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -26)
    hdrRule:SetColorTexture(0.55, 0.50, 0.38, 0.35)
    card._hdrRule = hdrRule

    local textClip = CreateFrame("Frame", nil, card)
    textClip:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -32)
    textClip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, 10)
    if textClip.SetClipsChildren then
        pcall(textClip.SetClipsChildren, textClip, true)
    end
    card._textClip = textClip

    local txt = textClip:CreateFontString(nil, "OVERLAY", self:GetFontObject("body"))
    txt:SetPoint("TOPLEFT", textClip, "TOPLEFT", 0, 0)
    txt:SetJustifyH("LEFT")
    txt:SetJustifyV("TOP")
    txt:SetWordWrap(true)
    if txt.SetNonSpaceWrap then
        txt:SetNonSpaceWrap(true)
    end
    if txt.SetSpacing then
        txt:SetSpacing(2)
    end
    txt:SetTextColor(0.96, 0.97, 0.99)
    overlay._txt = txt

    local hint = card:CreateFontString(nil, "OVERLAY", self:GetFontObject("meta"))
    hint:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 12, 7)
    hint:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetText(L["Click to dismiss"])
    card._hint = hint

    local actionBtn = self:CreateButton(card, 110, 22, L["Settings"], "primary")
    actionBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 7)
    actionBtn:HookScript("OnEnter", function(selfBtn)
        if GameTooltip and overlay._actionTip and overlay._actionTip ~= "" then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(overlay._actionLabel or L["Settings"], 1.0, 0.85, 0.25, 1, true)
            GameTooltip:AddLine(overlay._actionTip, 0.88, 0.90, 0.94, true)
            GameTooltip:Show()
        end
    end)
    actionBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    actionBtn:SetScript("OnClick", function()
        local fn = overlay._onActionFn
        overlay:Hide()
        if type(fn) == "function" then
            pcall(fn)
        end
    end)
    actionBtn:Hide()
    card._actionBtn = actionBtn

    local secondaryBtn = self:CreateButton(card, 110, 22, L["Cancel"], "default")
    secondaryBtn:SetPoint("RIGHT", actionBtn, "LEFT", -6, 0)
    secondaryBtn:HookScript("OnEnter", function(selfBtn)
        if GameTooltip and overlay._secondaryActionTip and overlay._secondaryActionTip ~= "" then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(overlay._secondaryActionLabel or L["Action"], 1.0, 0.85, 0.25, 1, true)
            GameTooltip:AddLine(overlay._secondaryActionTip, 0.88, 0.90, 0.94, true)
            GameTooltip:Show()
        end
    end)
    secondaryBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    secondaryBtn:SetScript("OnClick", function()
        local fn = overlay._onSecondaryFn
        overlay:Hide()
        if type(fn) == "function" then
            pcall(fn)
        end
    end)
    secondaryBtn:Hide()
    card._secondaryBtn = secondaryBtn

    local progressBar = card:CreateTexture(nil, "OVERLAY", nil, 3)
    progressBar:SetHeight(2)
    progressBar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 2, 1)
    progressBar:SetWidth(200)
    progressBar:SetTexture(WHITE8X8)
    progressBar:SetVertexColor(0.96, 0.54, 0.24, 0.92)
    card._progressBar = progressBar

    local function DismissOverlay()
        overlay:Hide()
    end
    overlay:SetScript("OnMouseUp", DismissOverlay)
    card:SetScript("OnMouseUp", DismissOverlay)
    overlay:SetScript("OnSizeChanged", function(selfOv)
        if selfOv:IsShown() then
            Theme:ReflowInlineNoticeOverlay(selfOv)
        end
    end)
    overlay:SetScript("OnHide", function(selfOv)
        selfOv:SetScript("OnUpdate", nil)
        selfOv._pausedVisual = nil
        if GameTooltip and GameTooltip.IsOwned then
            if (closeBtn and GameTooltip:IsOwned(closeBtn)) or (actionBtn and GameTooltip:IsOwned(actionBtn)) or (secondaryBtn and GameTooltip:IsOwned(secondaryBtn)) then
                GameTooltip:Hide()
            end
        end
        if selfOv._onHideCallback then
            selfOv._onHideCallback()
        end
    end)
    overlay._onUpdateFn = InlineNoticeOverlayOnUpdate
    self:RefreshInlineNoticeOverlayTheme(overlay)
    overlay:Hide()
    return overlay
end

function Theme:ShowInlineNoticeOverlay(overlay, msgText, opts)
    if not (overlay and overlay._txt) then
        return false
    end
    opts = opts or {}
    local clean = type(msgText) == "string" and msgText or tostring(msgText or "")
    overlay._seq = (overlay._seq or 0) + 1
    overlay._txt:SetText(clean)
    local dur = opts.duration or ((#clean <= 65) and 4.0 or math.min(10.5, 4.2 + (#clean / 35)))
    overlay._totalDuration = dur
    overlay._remaining = dur
    overlay._fadeElapsed = 0
    overlay._barAccum = 0
    overlay._pausedVisual = nil
    overlay._actionLabel = opts.actionLabel
    overlay._actionTip = opts.actionTip
    overlay._actionVariant = opts.actionVariant or "primary"
    overlay._onActionFn = opts.onAction
    overlay._secondaryActionLabel = opts.secondaryActionLabel
    overlay._secondaryActionTip = opts.secondaryActionTip
    overlay._secondaryActionVariant = opts.secondaryActionVariant or "default"
    overlay._onSecondaryFn = opts.onSecondaryAction
    self:RefreshInlineNoticeOverlayTheme(overlay)
    if not opts.preserveLevel then
        local pFrm = overlay._parentFrame
        local minLvl = ((pFrm and pFrm.GetFrameLevel and pFrm:GetFrameLevel()) or 2) + (opts.levelOffset or 14)
        overlay:SetFrameLevel(math.max(overlay:GetFrameLevel() or 2, minLvl))
    end
    if overlay._card and overlay._card.SetFrameLevel then
        overlay._card:SetFrameLevel((overlay:GetFrameLevel() or 2) + 2)
    end
    overlay:SetAlpha(0.05)
    overlay:Show()
    if overlay._card then
        overlay._card:Show()
    end
    self:ReflowInlineNoticeOverlay(overlay)
    overlay:SetScript("OnUpdate", overlay._onUpdateFn or InlineNoticeOverlayOnUpdate)
    if overlay.Raise then
        overlay:Raise()
    end
    return true
end

--- Return SC Chat's exact borderless speech-bubble fill and top sheen colors for the active theme palette.
function Theme:GetBubbleStyleSpec(opts)
    opts = opts or {}
    local p = opts.palette or self:GetPalette()
    local key = (p and p.key) or "dark"
    local isSelf = opts.isSelf == true
    local useClass = opts.useClassColors ~= false
    local classFile = useClass and opts.classFile or nil

    local fr, fg, fb
    local sr, sg, sb
    local sheenA = 0.14
    if isSelf then
        if key == "native" then
            fr, fg, fb = 0.205, 0.108, 0.115
            sr, sg, sb = 0.46, 0.26, 0.27
        elseif key == "blizzard" then
            fr, fg, fb = 0.190, 0.142, 0.095
            sr, sg, sb = 0.44, 0.34, 0.22
        else
            fr, fg, fb = 0.195, 0.144, 0.092
            sr, sg, sb = 0.46, 0.35, 0.22
        end
    else
        if key == "dark" then
            fr, fg, fb = 0.105, 0.128, 0.184
            sr, sg, sb = 0.28, 0.34, 0.48
        elseif key == "native" then
            fr, fg, fb = 0.122, 0.130, 0.154
            sr, sg, sb = 0.30, 0.33, 0.40
        else
            fr, fg, fb = 0.120, 0.128, 0.156
            sr, sg, sb = 0.30, 0.33, 0.40
        end
        if classFile and classFile ~= "" then
            local barCol = self.GetClassBarColor and self:GetClassBarColor(classFile) or nil
            local cr, cg, cb
            if barCol and barCol[1] then
                cr, cg, cb = barCol[1], barCol[2] or sg, barCol[3] or sb
            elseif ns.Compat and ns.Compat.ClassColor then
                cr, cg, cb = ns.Compat.ClassColor(classFile)
            end
            if cr and cg and cb then
                sr = (sr * 0.72) + (cr * 0.28)
                sg = (sg * 0.72) + (cg * 0.28)
                sb = (sb * 0.72) + (cb * 0.28)
            end
        end
    end

    return fr, fg, fb, sr, sg, sb, sheenA
end

--- Attach a lightweight, uniform parent-alpha idle/hover/combat fade controller (0ms idle CPU).
function Theme:AttachIdleFadeController(frame, opts)
    if not (frame and type(opts) == "table") then return nil end
    if frame._scIdleFadeCtrl then
        return frame._scIdleFadeCtrl
    end
    local ctrl = {
        frame = frame,
        driver = CreateFrame("Frame", nil, frame),
        idleAlpha = tonumber(opts.idleAlpha) or 0.40,
        delaySec = math.max(0, tonumber(opts.delaySec) or 1.5),
        fadeInSpeed = tonumber(opts.fadeInSpeed) or 8.0,
        fadeOutSpeed = tonumber(opts.fadeOutSpeed) or 2.8,
        curAlpha = 1.0,
        targetAlpha = 1.0,
        lastActiveMono = 0,
        timer = nil,
    }
    ctrl.driver:Hide()

    local function SafeIsMenuOpen()
        local mgr = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager() or nil
        if mgr and ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(mgr, "IsAnyMenuOpen") == true then
            return true
        end
        return false
    end

    local function CancelTimer()
        if ctrl.timer and ctrl.timer.Cancel then
            pcall(ctrl.timer.Cancel, ctrl.timer)
        end
        ctrl.timer = nil
    end

    local function StopDriver()
        ctrl.driver:SetScript("OnUpdate", nil)
        ctrl.driver:Hide()
    end

    local function IsTargetHovered()
        if frame._scDragging or frame._scResizing then return true end
        if ns.Safe and ns.Safe.MethodBool and ns.Safe.MethodBool(frame, "IsMouseOver") == true then
            return true
        end
        return false
    end

    local function ComputeWantOpaque()
        local enabled = (type(opts.isEnabled) ~= "function") or (opts.isEnabled() == true)
        if not enabled then
            return true, false, false
        end
        local menuAnyOpen = SafeIsMenuOpen()
        if (not menuAnyOpen) and type(opts.clearOwnMenu) == "function" then
            opts.clearOwnMenu()
        end
        local hov = IsTargetHovered()
        if hov or (opts.keepOpaqueOnMenu ~= false and menuAnyOpen and opts.isOwnMenuOpen and opts.isOwnMenuOpen() == true) then
            return true, true, hov
        end
        if type(opts.shouldStayOpaque) == "function" and opts.shouldStayOpaque() == true then
            return true, true, false
        end
        return false, true, false
    end

    local function ScheduleCheck(waitSec)
        CancelTimer()
        if not (C_Timer and C_Timer.NewTimer) then return end
        ctrl.timer = C_Timer.NewTimer(math.max(0.08, waitSec), function()
            ctrl.timer = nil
            ctrl:Wake(false)
        end)
    end

    ctrl._onUpdateFn = function(_, elapsed)
        if not (frame.IsShown and frame:IsShown()) then
            StopDriver()
            CancelTimer()
            return
        end
        local dt = math.min(0.10, math.max(0.001, elapsed or 0.016))
        local want = ctrl.targetAlpha
        local cur = ctrl.curAlpha
        if math.abs(cur - want) <= 0.008 then
            cur = want
            ctrl.curAlpha = cur
            frame:SetAlpha(cur)
            StopDriver()
            local _, fadeOn = ComputeWantOpaque()
            if fadeOn and cur >= 0.999 then
                ScheduleCheck(0.25)
            end
            return
        end
        local speed = (cur < want) and ctrl.fadeInSpeed or ctrl.fadeOutSpeed
        local step = math.min(0.20, math.max(0.008, dt * speed))
        if cur < want then
            cur = math.min(want, cur + step)
        else
            cur = math.max(want, cur - step)
        end
        ctrl.curAlpha = cur
        frame:SetAlpha(cur)
    end

    function ctrl:Wake(instant)
        if not (frame.IsShown and frame:IsShown()) then
            CancelTimer()
            StopDriver()
            return
        end
        local now = (GetTime and GetTime()) or 0
        local wantOpaque, fadeOn, isHov = ComputeWantOpaque()
        if not fadeOn then
            CancelTimer()
            self.targetAlpha = 1.0
            if instant or math.abs(self.curAlpha - 1.0) <= 0.008 then
                self.curAlpha = 1.0
                frame:SetAlpha(1.0)
                StopDriver()
            else
                self.driver:Show()
                self.driver:SetScript("OnUpdate", self._onUpdateFn)
            end
            return
        end
        if wantOpaque then
            self.lastActiveMono = now
            self.targetAlpha = 1.0
            if instant or math.abs(self.curAlpha - 1.0) <= 0.008 then
                self.curAlpha = 1.0
                frame:SetAlpha(1.0)
                StopDriver()
            else
                self.driver:Show()
                self.driver:SetScript("OnUpdate", self._onUpdateFn)
            end
            ScheduleCheck(isHov and 0.28 or 0.85)
            return
        end
        if self.lastActiveMono <= 0 then
            self.lastActiveMono = now
        end
        local idleFor = math.max(0, now - self.lastActiveMono)
        local remain = self.delaySec - idleFor
        if (not instant) and remain > 0.02 then
            self.targetAlpha = 1.0
            if math.abs(self.curAlpha - 1.0) > 0.008 then
                self.driver:Show()
                self.driver:SetScript("OnUpdate", self._onUpdateFn)
            end
            ScheduleCheck(remain)
            return
        end
        CancelTimer()
        self.targetAlpha = self.idleAlpha
        if instant or math.abs(self.curAlpha - self.idleAlpha) <= 0.008 then
            self.curAlpha = self.idleAlpha
            frame:SetAlpha(self.idleAlpha)
            StopDriver()
        else
            self.driver:Show()
            self.driver:SetScript("OnUpdate", self._onUpdateFn)
        end
    end

    frame:HookScript("OnHide", function()
        CancelTimer()
        StopDriver()
        ctrl.curAlpha = 1.0
        ctrl.targetAlpha = 1.0
        ctrl.lastActiveMono = 0
        if frame.SetAlpha then
            frame:SetAlpha(1.0)
        end
    end)

    frame:HookScript("OnShow", function()
        ctrl.lastActiveMono = (GetTime and GetTime()) or 0
        ctrl:Wake(false)
    end)

    frame._scIdleFadeCtrl = ctrl
    return ctrl
end

--- Hide all SocialCentral overlays, HUDs, popups, and official-window UI overlays when the user disables the addon in-game.
local muteChoiceModal

--- Create a compact bell-off silence button (consistent across every floating alert HUD).
function Theme:CreateMuteButton(parent, size, tipTitle, tipBody, onClick, opts)
    local sz = size or 18
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(sz, sz)
    btn._scIsMuteBtn = true
    btn:SetHitRectInsets(-3, -3, -3, -3)
    btn:RegisterForClicks("AnyUp")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(WHITE8X8)
    bg:SetVertexColor(0.14, 0.12, 0.08, 0.72)
    btn._bg = bg

    local bdr = btn:CreateTexture(nil, "BORDER")
    bdr:SetAllPoints()
    bdr:SetTexture(WHITE8X8)
    bdr:SetVertexColor(0.68, 0.56, 0.28, 0.45)
    bg:ClearAllPoints()
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    btn._bdr = bdr

    local ico = btn:CreateTexture(nil, "ARTWORK")
    local pad = math.max(2, math.floor(sz * 0.14))
    ico:SetPoint("TOPLEFT", pad, -pad)
    ico:SetPoint("BOTTOMRIGHT", -pad, pad)
    ico:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\bell-off")
    ico:SetTexCoord(0.02, 0.98, 0.00, 1.00)
    ico:SetVertexColor(1.0, 0.76, 0.36, 0.95)
    btn._ico = ico

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture(WHITE8X8)
    hl:SetVertexColor(1.0, 0.80, 0.38, 0.18)

    function btn:RefreshTheme()
        local p = Theme:GetPalette()
        local bgCol = (p and p.windowBg) or { 0.10, 0.10, 0.12 }
        local brCol = (p and p.border) or { 0.68, 0.56, 0.28 }
        btn._bg:SetVertexColor(bgCol[1], bgCol[2], bgCol[3], 0.82)
        btn._bdr:SetVertexColor(brCol[1], brCol[2], brCol[3], 0.65)
        btn._ico:SetVertexColor(1.0, 0.76, 0.36, 0.95)
    end
    btn:RefreshTheme()

    btn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local anchor = (opts and opts.tooltipAnchor) or "ANCHOR_TOP"
        GameTooltip:SetOwner(selfBtn, anchor)
        GameTooltip:SetText(tipTitle or L["Silence Alert"], 1.0, 0.85, 0.30)
        GameTooltip:AddLine(tipBody or L["Choose whether to disable only this alert or all alerts in this area."], 0.90, 0.93, 0.96, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    if type(onClick) == "function" then
        btn:SetScript("OnClick", onClick)
    end
    return btn
end

--- Open a universal opaque modal asking whether to disable only this alert, an optional sub-feature, or all alerts in this area.
function Theme:OpenMuteChoiceModal(opts)
    if type(opts) ~= "table" then return nil end
    if not muteChoiceModal then
        local m = CreateFrame("Frame", "SocialCentralMuteChoiceModal", UIParent, "BackdropTemplate")
        m._scNoBlizzHeader = true
        m:SetSize(356, 210)
        m:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        m:Hide()
        if type(_G.UISpecialFrames) == "table" then
            table.insert(_G.UISpecialFrames, "SocialCentralMuteChoiceModal")
        end

        local solidBg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
        solidBg:SetAllPoints()
        solidBg:SetTexture(WHITE8X8)
        solidBg:SetVertexColor(0.06, 0.06, 0.08, 1.0)
        m._solidOpaqueBg = solidBg

        local ico = m:CreateTexture(nil, "OVERLAY")
        ico:SetSize(18, 18)
        ico:SetPoint("TOPLEFT", 14, -12)
        ico:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\bell-off")
        ico:SetTexCoord(0.02, 0.98, 0.00, 1.00)
        ico:SetVertexColor(1.0, 0.74, 0.32)
        m.ico = ico

        local closeBtn = Theme:CreateCloseButton(m, { size = 20, hitInset = -2, onClick = function() m:Hide() end })
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        m.closeBtn = closeBtn

        local helpBtn = Theme:CreateHelpButton(
            m,
            L["Silence Alert"],
            L["Lets you turn off only this specific alert, a single sub-feature, or every alert in this area without affecting other SocialCentral modules."],
            L["Re-enable any silenced alert anytime in Settings or via Chromie's Restore Now button."],
            18,
            { target = m }
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
        m.helpBtn = helpBtn

        local titleFs = m:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
        titleFs:SetPoint("LEFT", ico, "RIGHT", 7, 0)
        titleFs:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
        titleFs:SetJustifyH("LEFT")
        titleFs:SetWordWrap(false)
        m.titleFs = titleFs

        local msgFs = m:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
        msgFs:SetPoint("TOPLEFT", 14, -38)
        msgFs:SetPoint("TOPRIGHT", -14, -38)
        msgFs:SetJustifyH("LEFT")
        msgFs:SetWordWrap(true)
        m.msgFs = msgFs

        local function MakeRowBtn(variant)
            local b = Theme:CreateButton(m, 328, 24, "", variant or "default")
            b:Hide()
            return b
        end
        m.extraBtn = MakeRowBtn("default")
        m.onlyBtn = MakeRowBtn("primary")
        m.allBtn = MakeRowBtn("danger")

        local cfgBtn = Theme:CreateButton(m, 140, 22, L["Open Settings"], "default")
        m.cfgBtn = cfgBtn

        local cancelBtn = Theme:CreateButton(m, 100, 22, L["Cancel"], "default")
        cancelBtn:SetScript("OnClick", function() m:Hide() end)
        m.cancelBtn = cancelBtn

        Theme:MakeMovable(m, { key = "mute_choice_modal", skipAutoRestore = true, handles = { m } })
        muteChoiceModal = m
    end

    local m = muteChoiceModal
    Theme:PrepareTopOverlayModal(m, 890, { aboveShownModals = true })
    Theme:ApplyBackdrop(m, "window")
    local p = Theme:GetPalette()
    if p then
        if m._solidOpaqueBg and p.windowBg then
            m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
        end
        if m.titleFs then
            local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
            m.titleFs:SetTextColor(gc[1], gc[2], gc[3])
        end
        if m.msgFs and p.text then
            m.msgFs:SetTextColor(p.text[1], p.text[2], p.text[3])
        end
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    Theme:StyleButton(m.closeBtn, "default")
    Theme:StyleButton(m.extraBtn, "default")
    Theme:StyleButton(m.onlyBtn, "primary")
    Theme:StyleButton(m.allBtn, "danger")
    Theme:StyleButton(m.cfgBtn, "default")
    Theme:StyleButton(m.cancelBtn, "default")

    m.titleFs:SetText(opts.title or L["Silence Alert"])
    m.msgFs:SetText(opts.message or L["Choose what you want to disable:"])

    local msgH = math.max(18, math.ceil((m.msgFs.GetStringHeight and m.msgFs:GetStringHeight()) or 20))
    local curY = -(38 + msgH + 12)
    local function PlaceActionBtn(btn, label, fn)
        if type(label) == "string" and label ~= "" and type(fn) == "function" then
            Theme:SetButtonText(btn, label)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", m, "TOPLEFT", 14, curY)
            btn:SetPoint("TOPRIGHT", m, "TOPRIGHT", -14, curY)
            btn:SetScript("OnClick", function()
                m:Hide()
                pcall(fn)
            end)
            btn:Show()
            curY = curY - 30
        else
            btn:Hide()
        end
    end

    PlaceActionBtn(m.extraBtn, opts.extraLabel, opts.extraFn)
    PlaceActionBtn(m.onlyBtn, opts.onlyLabel, opts.onlyFn)
    PlaceActionBtn(m.allBtn, opts.allLabel, opts.allFn)

    m.cfgBtn:ClearAllPoints()
    m.cfgBtn:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 14, 12)
    if opts.settingsTab and ns.Settings and ns.Settings.Open then
        m.cfgBtn:SetScript("OnClick", function()
            m:Hide()
            ns:RunAfterCombat("open_cfg_mute", function()
                if ns.Settings and ns.Settings.Open then
                    ns.Settings:Open(opts.settingsTab, opts.settingsSection)
                end
            end, L["Will finish right after combat ends."])
        end)
        Theme:AutoFitButton(m.cfgBtn, 112, 16, 180)
        m.cfgBtn:Show()
    else
        m.cfgBtn:Hide()
    end

    m.cancelBtn:ClearAllPoints()
    m.cancelBtn:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 12)
    Theme:AutoFitButton(m.cancelBtn, 86, 14, 130)

    local needH = math.abs(curY) + 46
    m:SetHeight(math.max(150, math.ceil(needH)))
    m:Show()
    if m.Raise then m:Raise() end
    return m
end

function Theme:HideAllOverlaysForDisable()
    if self.CancelPendingNpcInterventions then
        self:CancelPendingNpcInterventions()
    end
    if self.HideNpcGuide then
        self:HideNpcGuide(true)
    end
    if ns and ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.HideAllOverlays then
        ns.UtilityAlertsHUD:HideAllOverlays()
    end
    for _, fr in ipairs({ welcomeSetupPopup, themeWelcomePopup, staticHelpBox, reloadPopup, updatePopup }) do
        if fr and fr.IsShown and fr:IsShown() then
            pcall(fr.Hide, fr)
        end
    end
    for _, gName in ipairs({
        "SocialCentralFrame",
        "SocialCentralWelcomeMenu",
        "SocialCentralThemePicker",
        "SocialCentralMinimapButton",
        "SocialCentralMinimapLeftChooser",
        "SocialCentralChatShortcutButton",
        "SocialCentralQuickReplyFrame",
        "SocialCentralQuickReplyCloseConfirm",
        "SocialCentralQuickReplyConfigModal",
        "SocialCentralQuickReplyWhispersPopup",
        "SocialCentralChatModePrompt",
        "SocialCentralChatDesignPicker",
        "SocialCentralMsgPreviewAnchor",
        "SocialCentralMsgPreviewConfirmPopup",
        "SocialCentralMsgPreviewSetupModal",
        "SocialCentralNotificationToastAnchor",
        "SocialCentralToastConfirmPopup",
        "SocialCentralMuteChoiceModal",
        "SocialCentralCombatLogFrame",
        "SocialCentralCommandsModal",
        "SocialCentralGuideFrame",
        "SocialCentralHistoryModal",
        "SocialCentralGroupFramesPreview",
        "SocialCentralGroupFrameHoverSizer",
        "SocialCentralGroupFramesSizerModal",
        "SocialCentralSpotterFrame",
        "SocialCentralSpotterCombatArrow",
        "SocialCentralUtilityAlertsFrame",
        "SocialCentralBackpackQuestBadge",
        "SocialCentralBagHintChip",
        "SocialCentralQuickBarFrame",
        "SocialCentralQuickBarCustomizeModal",
        "SocialCentralSkillComboBar",
        "SocialCentralSkillComboModal",
        "SocialCentralSkillKeyCaptureOverlay",
        "SocialCentralSkillSpellPickerModal",
        "SocialCentralOfficialSlotPickBanner",
        "SocialCentralTalentGuideBar",
        "SocialCentralTalentNextOverlay",
        "SocialCentralTalentTabOverlay",
        "SocialCentralTalentRoleModal",
        "SocialCentralLootRollFrame",
        "SocialCentralLootRollResultsButton",
        "SocialCentralLootRollResultsFrame",
        "SocialCentralLootEpicWinFrame",
        "SocialCentralLootTrackerFrame",
        "SocialCentralFlightTimerFrame",
        "SocialCentralGatherBeaconFrame",
        "SocialCentralGatherToggleButton",
        "SocialCentralGatherPromptModal",
        "SocialCentralKeepTrackingButton",
        "SocialCentralKeepTrackingPicker",
        "SocialCentralMailAltBar",
        "SocialCentralLFGStandaloneHost",
        "SocialCentralLFGSideDrawer",
        "SocialCentralLFGNativeBridgeBar",
        "SocialCentralLFGWhisperTemplateModal",
        "SocialCentralOfficialChatTabToggle",
        "SocialCentralPopupAlertBanner",
        "SocialCentralAfkBanner",
        "SocialCentralHelpPopup",
        "SocialCentralSlashAutocomplete",
        "SocialCentralUpdatePopup",
        "SocialCentralMetaModal",
        "SocialCentralAccountIgnoreModal",
        "SocialCentralAddAvoidModal",
        "SocialCentralAvoidReasonPopup",
        "SocialCentralBNetPickerModal",
        "SocialCentralChatFolderModal",
        "SocialCentralChecklistModal",
        "SocialCentralCreateRoomModal",
        "SocialCentralDeleteThreadModal",
        "SocialCentralDungeonLogPromptModal",
        "SocialCentralExportImportModal",
        "SocialCentralFilteredChatModal",
        "SocialCentralFolderBatchModal",
        "SocialCentralForwardMsgModal",
        "SocialCentralGroupBuffAuditModal",
        "SocialCentralMentionKeywordsModal",
        "SocialCentralNewChatModal",
        "SocialCentralPollModal",
        "SocialCentralProfModal",
        "SocialCentralRemoveAltModal",
        "SocialCentralRoomInvModal",
        "SocialCentralScheduleMsgModal",
        "SocialCentralStarredMsgsModal",
        "SocialCentralAllianceModal",
        "SocialCentralClanAbsenceModal",
        "SocialCentralClanInfoModal",
        "SocialCentralConfirmModal",
        "SocialCentralCreatePollModal",
        "SocialCentralDiplomacyModal",
        "SocialCentralDisambigModal",
        "SocialCentralEventModal",
        "SocialCentralGuildPollsModal",
        "SocialCentralGuildRecruitModal",
        "SocialCentralModal",
        "SocialCentralMyProfileModal",
        "SocialCentralOfflineMailModal",
        "SocialCentralRosterHistoryModal",
    }) do
        local gf = _G[gName]
        if gf and gf.IsShown and gf:IsShown() and gf.Hide then
            pcall(gf.Hide, gf)
        end
    end
    if ns.UI and ns.UI.Hide then
        pcall(ns.UI.Hide, ns.UI)
    end
    if ns.NotificationToast and ns.NotificationToast.DismissAll then
        pcall(ns.NotificationToast.DismissAll, ns.NotificationToast)
    end
    if ns.MinimapPreview and ns.MinimapPreview.ClearAll then
        pcall(ns.MinimapPreview.ClearAll, ns.MinimapPreview)
    end
    if ns.LFGFrameTab and ns.LFGFrameTab.HideAllIntegrations then
        pcall(ns.LFGFrameTab.HideAllIntegrations, ns.LFGFrameTab)
    end
    if ns.FlightTimes and ns.FlightTimes.RefreshTimerVisibility then
        pcall(ns.FlightTimes.RefreshTimerVisibility, ns.FlightTimes)
    end
    if ns.QuickBar and ns.QuickBar.Refresh then
        pcall(ns.QuickBar.Refresh, ns.QuickBar)
    end
    if ns.LootRollUI and ns.LootRollUI.SyncOfficialRollBarVisibility then
        pcall(ns.LootRollUI.SyncOfficialRollBarVisibility, ns.LootRollUI)
    end
    if ns.LootRollUI and ns.LootRollUI.SyncResultsButton then
        pcall(ns.LootRollUI.SyncResultsButton, ns.LootRollUI)
    end
    if ns.LootTrackerUI and ns.LootTrackerUI.SyncAutoVisibility then
        pcall(ns.LootTrackerUI.SyncAutoVisibility, ns.LootTrackerUI)
    end
    if ns.GatherUI and ns.GatherUI.SyncToggleButton then
        pcall(ns.GatherUI.SyncToggleButton, ns.GatherUI)
    end
    if ns.GatherUI and ns.GatherUI.RefreshNodeVisuals then
        pcall(ns.GatherUI.RefreshNodeVisuals, ns.GatherUI, nil)
    end
    if ns.TalentGuideUI and ns.TalentGuideUI.RefreshOfficialWindow then
        pcall(ns.TalentGuideUI.RefreshOfficialWindow, ns.TalentGuideUI)
    end
    if ns.Spotter and ns.Spotter.Clear then
        pcall(ns.Spotter.Clear, ns.Spotter, false)
    end
    if ns.SpotterHUD and ns.SpotterHUD.Hide then
        pcall(ns.SpotterHUD.Hide, ns.SpotterHUD)
    end
    if ns.WorldChatBubbles and ns.WorldChatBubbles.RefreshAll then
        pcall(ns.WorldChatBubbles.RefreshAll, ns.WorldChatBubbles, true)
    end
    if ns.SkillComboUI and ns.SkillComboUI.SyncAll then
        pcall(ns.SkillComboUI.SyncAll, ns.SkillComboUI)
    end
    if ns.SocialPanels and ns.SocialPanels.HideGroupFramesPreview then
        pcall(ns.SocialPanels.HideGroupFramesPreview, ns.SocialPanels)
    end
    if ns.SocialPanels and ns.SocialPanels.HideGroupFrameHoverSizer then
        pcall(ns.SocialPanels.HideGroupFrameHoverSizer, ns.SocialPanels)
    end
    if ns.Group and ns.Group.ApplyOfficialFrameScales then
        pcall(ns.Group.ApplyOfficialFrameScales, ns.Group, true)
    end
    if ns.Group and ns.Group.SyncQuestTrackerAutoCollapse then
        pcall(ns.Group.SyncQuestTrackerAutoCollapse, ns.Group, true)
    end
end

--- Quarantine and clean up an aborted frame construction so zombie empty windows never persist.
function Theme:QuarantineAbortedFrame(candidate, globalName)
    if candidate then
        pcall(candidate.Hide, candidate)
        if candidate.EnableMouse then
            pcall(candidate.EnableMouse, candidate, false)
        end
        if candidate.EnableKeyboard then
            pcall(candidate.EnableKeyboard, candidate, false)
        end
        if candidate.ClearAllPoints then
            pcall(candidate.ClearAllPoints, candidate)
        end
        candidate._scBuiltOk = nil
    end
    if type(globalName) == "string" and globalName ~= "" then
        if candidate == nil or _G[globalName] == candidate then
            _G[globalName] = nil
        end
        if type(UISpecialFrames) == "table" then
            for i = #UISpecialFrames, 1, -1 do
                if UISpecialFrames[i] == globalName then
                    table.remove(UISpecialFrames, i)
                end
            end
        end
    end
end

--- Transactional UI frame builder enforcing the Strong Exception Guarantee (all-or-nothing commit).
function Theme:BuildAtomicFrame(globalName, createFn, buildFn, rollbackFn)
    if type(createFn) ~= "function" or type(buildFn) ~= "function" then
        return nil
    end
    local errHandler = (geterrorhandler and geterrorhandler()) or print
    local okCreate, candidate = xpcall(createFn, errHandler)
    if (not okCreate) or not candidate then
        return nil
    end
    pcall(candidate.Hide, candidate)
    candidate._scBuiltOk = nil
    local okBuild = xpcall(function()
        buildFn(candidate)
    end, errHandler)
    if okBuild then
        candidate._scBuiltOk = true
        return candidate
    end
    self:QuarantineAbortedFrame(candidate, globalName)
    if type(rollbackFn) == "function" then
        pcall(rollbackFn, candidate)
    end
    return nil
end

function Theme:TrimRuntimeCaches(hardTrim)
    if ADAPTED_HEX_COUNT > (hardTrim and 1 or 48) then
        ADAPTED_HEX_CACHE = {}
        ADAPTED_HEX_COUNT = 0
    end
    if hardTrim and type(self._classBarColorCache) == "table" then
        self._classBarColorCache = {}
    end
    if type(self._streamViewports) == "table" then
        for vp in pairs(self._streamViewports) do
            if vp and vp.TrimMemory then
                local shown = false
                if vp.IsShown then
                    local okS, sVal = pcall(vp.IsShown, vp)
                    shown = okS and (sVal == true)
                end
                if (not shown) or hardTrim then
                    vp:TrimMemory()
                end
            end
        end
    end
end
