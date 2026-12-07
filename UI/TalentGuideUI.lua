local _, ns = ...

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Theme = ns.Theme

local TalentGuideUI = {
    initialized = false,
    roleModal = nil,
    talentBar = nil,
    nextOverlay = nil,
    tabOverlay = nil,
    _hookedFrame = nil,
    _hookedScroll = nil,
    _hookedUpdate = false,
    _hookedTooltip = false,
    _awaitingOfficialOpen = false,
    _lastSpentSnapshot = nil,
}
ns.TalentGuideUI = TalentGuideUI
table.insert(ns.modules, TalentGuideUI)

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_CHROMIE = "Interface\\Icons\\INV_Misc_PocketWatch_02"
local ICON_DEFAULT = "Interface\\Icons\\INV_Misc_QuestionMark"

local function IsCombatLocked()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end

local function IsSafeObj(obj)
    if not obj or type(obj) ~= "table" then
        return false
    end
    if obj.IsForbidden then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if not okF or forb then
            return false
        end
    end
    return true
end

local function IsObjShown(obj)
    if not IsSafeObj(obj) or not obj.IsShown then
        return false
    end
    local ok, vis = pcall(obj.IsShown, obj)
    return ok and vis == true
end

local function GetOfficialTalentFrame()
    local f = _G.PlayerTalentFrame or _G.TalentFrame
    if IsSafeObj(f) then
        return f
    end
    return nil
end

local function GetOfficialTalentScrollFrame()
    local sf = _G.PlayerTalentFrameScrollFrame or _G.TalentFrameScrollFrame
    if IsSafeObj(sf) then
        return sf
    end
    return nil
end

local function FindTalentMicroButton()
    local candidates = {
        _G.TalentMicroButton,
        _G.PlayerTalentMicroButton,
    }
    for _, btn in ipairs(candidates) do
        if IsObjShown(btn) then
            return btn
        end
    end
    return nil
end

local function GetOfficialSelectedTab(frame)
    if not IsSafeObj(frame) then
        return 1
    end
    if type(PanelTemplates_GetSelectedTab) == "function" then
        local ok, tab = pcall(PanelTemplates_GetSelectedTab, frame)
        local n = ok and Safe.Number(tab) or nil
        if n and n >= 1 then
            return n
        end
    end
    local sel = Safe.Number(frame.selectedTab)
    if sel and sel >= 1 then
        return sel
    end
    return 1
end

local function FindOfficialTreeTabButton(tabIdx)
    local names = {
        "PlayerTalentFrameTab" .. tostring(tabIdx),
        "TalentFrameTab" .. tostring(tabIdx),
    }
    for _, nm in ipairs(names) do
        local btn = _G[nm]
        if IsObjShown(btn) then
            return btn
        end
    end
    return nil
end

local function FindOfficialTalentButton(talentIdx)
    local names = {
        "PlayerTalentFrameTalent" .. tostring(talentIdx),
        "TalentFrameTalent" .. tostring(talentIdx),
    }
    for _, nm in ipairs(names) do
        local btn = _G[nm]
        if IsObjShown(btn) then
            return btn
        end
    end
    return nil
end

local function CheckTalentButtonInScrollViewport(tBtn)
    local sf = GetOfficialTalentScrollFrame()
    if not (IsObjShown(sf) and IsObjShown(tBtn)) then
        return "visible"
    end
    local okST, sfTop = pcall(sf.GetTop, sf)
    local okSB, sfBot = pcall(sf.GetBottom, sf)
    local okBT, bTop = pcall(tBtn.GetTop, tBtn)
    local okBB, bBot = pcall(tBtn.GetBottom, tBtn)
    sfTop = okST and Safe.Number(sfTop) or nil
    sfBot = okSB and Safe.Number(sfBot) or nil
    bTop = okBT and Safe.Number(bTop) or nil
    bBot = okBB and Safe.Number(bBot) or nil
    if not (sfTop and sfBot and bTop and bBot) then
        return "visible"
    end
    if bBot < (sfBot - 4) then
        return "below"
    end
    if bTop > (sfTop + 4) then
        return "above"
    end
    return "visible"
end

local function BuildAllClassDetailSteps()
    local TG = ns.TalentGuide
    local all = (TG and TG.GetAllClassSummaries) and TG:GetAllClassSummaries() or {}
    local steps = {}
    local idx = 1
    while idx <= #all do
        local lines = {}
        local endIdx = math.min(#all, idx + 2)
        for i = idx, endIdx do
            local entry = all[i]
            local cName = L[entry.classNameKey] or entry.classNameKey
            local cSum = L[entry.summaryKey] or entry.summaryKey
            lines[#lines + 1] = "|cffffd24d" .. cName .. ":|r " .. cSum
        end
        steps[#steps + 1] = {
            title = L["Talent Examples by Class"],
            tag = L["All 9 WoW Forever Classes"],
            text = table.concat(lines, "\n\n"),
        }
        idx = endIdx + 1
    end
    return steps
end

local function HideAllChromieTalentGuides()
    if not (Theme and Theme.HideNpcGuide) then return end
    Theme:HideNpcGuide("talent_guide_level10_intro")
    Theme:HideNpcGuide("talent_guide_open_menu")
    Theme:HideNpcGuide("talent_guide_window")
    Theme:HideNpcGuide("talent_guide_complete")
    Theme:HideNpcGuide("talent_guide_celebrate")
end

local function EnsureNextOverlay()
    if TalentGuideUI.nextOverlay then
        return TalentGuideUI.nextOverlay
    end
    local f = CreateFrame("Frame", "SocialCentralTalentNextOverlay", UIParent)
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(false)

    -- Purely visual pass-through border frame (never blocks clicks on official talent icons).
    local top = f:CreateTexture(nil, "OVERLAY")
    top:SetTexture(WHITE8X8)
    top:SetVertexColor(0.24, 0.92, 0.56, 0.96)
    top:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
    top:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
    top:SetHeight(2.5)

    local bot = f:CreateTexture(nil, "OVERLAY")
    bot:SetTexture(WHITE8X8)
    bot:SetVertexColor(0.24, 0.92, 0.56, 0.96)
    bot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -2, -2)
    bot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
    bot:SetHeight(2.5)

    local left = f:CreateTexture(nil, "OVERLAY")
    left:SetTexture(WHITE8X8)
    left:SetVertexColor(0.24, 0.92, 0.56, 0.96)
    left:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
    left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -2, -2)
    left:SetWidth(2.5)

    local right = f:CreateTexture(nil, "OVERLAY")
    right:SetTexture(WHITE8X8)
    right:SetVertexColor(0.24, 0.92, 0.56, 0.96)
    right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
    right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
    right:SetWidth(2.5)

    local glow = f:CreateTexture(nil, "ARTWORK")
    glow:SetTexture(WHITE8X8)
    glow:SetVertexColor(0.20, 0.88, 0.52, 0.16)
    glow:SetAllPoints(f)

    local pillBg = f:CreateTexture(nil, "OVERLAY", nil, 2)
    pillBg:SetTexture(WHITE8X8)
    pillBg:SetVertexColor(0.08, 0.24, 0.16, 0.96)
    pillBg:SetPoint("TOP", f, "TOP", 0, 12)
    pillBg:SetSize(48, 13)

    local pillFs = f:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    pillFs:SetPoint("CENTER", pillBg, "CENTER", 0, 0)
    pillFs:SetTextColor(0.45, 1.0, 0.72, 1)
    pillFs:SetText(L["NEXT"])
    f.pillBg = pillBg
    f.pillFs = pillFs

    local ag = f:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a1 = ag:CreateAnimation("Alpha")
    a1:SetFromAlpha(0.62)
    a1:SetToAlpha(1.0)
    a1:SetDuration(0.75)
    a1:SetSmoothing("IN_OUT")
    f._pulseAg = ag

    TalentGuideUI.nextOverlay = f
    return f
end

local function EnsureTabOverlay()
    if TalentGuideUI.tabOverlay then
        return TalentGuideUI.tabOverlay
    end
    local f = CreateFrame("Frame", "SocialCentralTalentTabOverlay", UIParent)
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(false)

    local bg = f:CreateTexture(nil, "OVERLAY")
    bg:SetTexture(WHITE8X8)
    bg:SetVertexColor(0.10, 0.30, 0.20, 0.95)
    bg:SetAllPoints(f)

    local lbl = f:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    lbl:SetPoint("CENTER", f, "CENTER", 0, 0)
    lbl:SetTextColor(0.48, 1.0, 0.72, 1)
    lbl:SetText(L["CLICK HERE"])
    f.lbl = lbl

    local ag = f:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a1 = ag:CreateAnimation("Alpha")
    a1:SetFromAlpha(0.65)
    a1:SetToAlpha(1.0)
    a1:SetDuration(0.70)
    a1:SetSmoothing("IN_OUT")
    f._pulseAg = ag

    TalentGuideUI.tabOverlay = f
    return f
end

local function HideOverlays()
    if TalentGuideUI.nextOverlay then
        if TalentGuideUI.nextOverlay._pulseAg then
            pcall(TalentGuideUI.nextOverlay._pulseAg.Stop, TalentGuideUI.nextOverlay._pulseAg)
        end
        TalentGuideUI.nextOverlay:Hide()
    end
    if TalentGuideUI.tabOverlay then
        if TalentGuideUI.tabOverlay._pulseAg then
            pcall(TalentGuideUI.tabOverlay._pulseAg.Stop, TalentGuideUI.tabOverlay._pulseAg)
        end
        TalentGuideUI.tabOverlay:Hide()
    end
end

local function StyleTalentGuideBar(bar, force)
    if not bar then return end
    local p = Theme and Theme.GetPalette and Theme:GetPalette() or {}
    local fontRev = (Theme and Theme._uiFontRev) or 0
    local sig = tostring(p.key or "dark") .. ":" .. tostring(fontRev)
    if (not force) and bar._lastStyleSig == sig then
        return
    end
    bar._lastStyleSig = sig
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(bar, "surface")
    end
    local bg = p.windowBg or p.surfaceBg or { 0.08, 0.09, 0.12 }
    if bar._solidOpaqueBg then
        bar._solidOpaqueBg:SetVertexColor(bg[1] or 0.08, bg[2] or 0.09, bg[3] or 0.12, 1.0)
    end
    if bar.borderTop then
        local ac = p.accentBorder or p.accent or { 0.72, 0.56, 0.28, 0.95 }
        bar.borderTop:SetVertexColor(ac[1] or 0.72, ac[2] or 0.56, ac[3] or 0.28, 0.95)
    end
    local fontSz = 13
    if bar.statusFs and bar.statusFs.GetFont then
        local okF, _, sz = pcall(bar.statusFs.GetFont, bar.statusFs)
        local nSz = okF and Safe.Number(sz) or nil
        if nSz and nSz > 0 then
            fontSz = nSz
        end
    end
    local barH = math.max(30, math.min(44, math.ceil(fontSz + 15)))
    bar:SetHeight(barH)
    local btnH = math.max(20, math.min(30, barH - 8))
    if bar.roleBtn then
        bar.roleBtn:SetHeight(btnH)
        Theme:StyleButton(bar.roleBtn, "default")
        Theme:AutoFitButton(bar.roleBtn, 52, 12, 112)
    end
    if bar.chromieBtn then
        bar.chromieBtn:SetHeight(btnH)
        Theme:StyleButton(bar.chromieBtn, "primary")
        Theme:AutoFitButton(bar.chromieBtn, 58, 12, 112)
    end
    if bar.helpBtn and bar.helpBtn.RefreshTheme then
        bar.helpBtn:RefreshTheme()
    end
end

local function EnsureTalentGuideBar(host)
    if TalentGuideUI.talentBar then
        return TalentGuideUI.talentBar
    end
    local bar = CreateFrame("Frame", "SocialCentralTalentGuideBar", UIParent, "BackdropTemplate")
    bar:Hide()
    bar:SetSize(300, 30)
    bar:SetFrameStrata("HIGH")
    bar:EnableMouse(true)

    local solid = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetTexture(WHITE8X8)
    solid:SetAllPoints(bar)
    bar._solidOpaqueBg = solid

    local borderTop = bar:CreateTexture(nil, "BORDER")
    borderTop:SetTexture(WHITE8X8)
    borderTop:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    borderTop:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    borderTop:SetHeight(1.5)
    bar.borderTop = borderTop

    local ico = bar:CreateTexture(nil, "ARTWORK")
    ico:SetSize(18, 18)
    ico:SetPoint("LEFT", bar, "LEFT", 7, 0)
    ico:SetTexture(ICON_CHROMIE)
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bar.ico = ico

    local statusFs = bar:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    statusFs:SetPoint("LEFT", ico, "RIGHT", 6, 0)
    statusFs:SetJustifyH("LEFT")
    statusFs:SetWordWrap(false)
    bar.statusFs = statusFs

    local helpBtn = Theme:CreateHelpButton(
        bar,
        L["Help: Chromie Talent Guide"],
        L["Highlights the next recommended talent for your chosen class role without changing or locking Blizzard's official Talents window."],
        L["Click 'Role' to switch specialization anytime, or click 'Chromie' for a step-by-step spotlight explanation."]
    )
    helpBtn:SetPoint("RIGHT", bar, "RIGHT", -6, 0)
    bar.helpBtn = helpBtn

    local chromieBtn = Theme:CreateButton(bar, 68, 20, L["Chromie"], "primary")
    Theme:AutoFitButton(chromieBtn, 58, 12, 108)
    chromieBtn:SetPoint("RIGHT", helpBtn, "LEFT", -4, 0)
    chromieBtn:SetScript("OnClick", function()
        TalentGuideUI:ShowInWindowChromieGuide(true)
    end)
    bar.chromieBtn = chromieBtn

    local roleBtn = Theme:CreateButton(bar, 62, 20, L["Role"], "default")
    Theme:AutoFitButton(roleBtn, 52, 12, 108)
    roleBtn:SetPoint("RIGHT", chromieBtn, "LEFT", -4, 0)
    roleBtn:SetScript("OnClick", function()
        TalentGuideUI:OpenRolePickerModal()
    end)
    bar.roleBtn = roleBtn

    statusFs:SetPoint("RIGHT", roleBtn, "LEFT", -6, 0)

    bar:SetScript("OnEnter", function(selfBar)
        if not GameTooltip then return end
        local TG = ns.TalentGuide
        if not TG then return end
        GameTooltip:SetOwner(selfBar, "ANCHOR_TOP")
        GameTooltip:SetText(L["Chromie's Talent Guide"], 1.0, 0.84, 0.30)
        local role = TG:GetSelectedRole()
        if not role then
            GameTooltip:AddLine(L["Choose your role to highlight talents"], 0.88, 0.92, 0.96, true)
        else
            local roleName = L[role.labelKey] or role.labelKey
            GameTooltip:AddLine(roleName, 0.40, 0.78, 1.0, true)
            local rec = TG:GetNextRecommendation()
            if rec then
                GameTooltip:AddLine(
                    L["Next Talent: %s"]:format(rec.name or "")
                        .. " (" .. tostring(rec.rank or 0) .. "/" .. tostring(rec.maxRank or 1)
                        .. " · " .. (rec.tabName or "") .. ")",
                    0.30, 0.95, 0.62, true
                )
                if rec.reasonKey then
                    GameTooltip:AddLine(L[rec.reasonKey] or rec.reasonKey, 0.88, 0.92, 0.96, true)
                end
            else
                GameTooltip:AddLine(L["Build complete!"], 0.30, 0.95, 0.62, true)
            end
        end
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    StyleTalentGuideBar(bar)
    TalentGuideUI.talentBar = bar
    if IsSafeObj(host) then
        bar:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 62, 2)
        bar:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -6, 2)
    end
    return bar
end

function TalentGuideUI:ShowInWindowChromieGuide(force)
    if IsCombatLocked() then
        ns:Print("%s", L["Finish combat first to open Chromie's Talent Guide."])
        return
    end
    local TG = ns.TalentGuide
    if not TG then return end
    if not TG:IsChromieAvailable() then
        self:OpenRolePickerModal()
        return
    end
    local host = GetOfficialTalentFrame()
    if not IsObjShown(host) then
        self:ShowOpenMenuGuide(force)
        return
    end
    local role = TG:GetSelectedRole()
    if not role then
        self:OpenRolePickerModal()
        return
    end
    local rec = TG:GetNextRecommendation()
    if not rec then
        Theme:ShowNpcGuide({
            key = "talent_guide_complete",
            manual = (force == true),
            doneLabel = L["Got it!"],
            steps = {
                {
                    title = L["Chromie's Talent Guide"],
                    tag = L[role.labelKey] or role.labelKey,
                    text = L["Your talent tree is up to date! Whenever you level up and gain a new talent point, open this window and I will highlight your next pick."],
                },
            },
        })
        return
    end

    local curTab = GetOfficialSelectedTab(host)
    local unspent = rec.unspent or 0
    local roleTitle = L[role.labelKey] or role.labelKey
    local steps = {}

    if curTab ~= rec.tab then
        steps[#steps + 1] = {
            title = L["Open the Recommended Tree"],
            tag = roleTitle,
            target = function() return FindOfficialTreeTabButton(rec.tab) end,
            text = L["For |cffffd24d%s|r, your next talent belongs in the |cff58a6ff%s|r tree.\n\nClick the highlighted tab below first, then click |cffffd24d%s|r!"]
                :format(roleTitle, rec.tabName or "", rec.name or ""),
        }
    else
        local ptsLine = (unspent > 0)
            and L["You have |cff22c55e%d|r unspent talent point(s). Click the highlighted icon to learn it!"]
                :format(unspent)
            or L["You have no unspent points right now — this will be your next pick when you level up!"]
        steps[#steps + 1] = {
            title = L["Next Talent: %s"]:format(rec.name or ""),
            tag = roleTitle .. " · " .. (rec.tabName or ""),
            target = function()
                local btn = FindOfficialTalentButton(rec.index)
                if btn and CheckTalentButtonInScrollViewport(btn) == "visible" then
                    return btn
                end
                return GetOfficialTalentScrollFrame() or host
            end,
            text = L["Recommended rank: |cffffd24d%d/%d|r -> |cff22c55e%d/%d|r\n\n%s\n\n%s"]
                :format(
                    rec.rank or 0,
                    rec.maxRank or 1,
                    math.min((rec.rank or 0) + 1, rec.maxRank or 1),
                    rec.maxRank or 1,
                    L[rec.reasonKey] or rec.reasonKey or "",
                    ptsLine
                ),
            actionLabel = L["Change Role"],
            onAction = function()
                Theme:HideNpcGuide("talent_guide_window")
                TalentGuideUI:OpenRolePickerModal()
            end,
        }
    end

    Theme:ShowNpcGuide({
        key = "talent_guide_window",
        manual = (force == true),
        doneLabel = L["Got it!"],
        steps = steps,
    })
end

function TalentGuideUI:RefreshScrollOverlaysOnly()
    local TG = ns.TalentGuide
    local host = GetOfficialTalentFrame()
    if not TG or not TG:IsEnabled() or not IsObjShown(host) then
        HideOverlays()
        return
    end
    local rec = TG:GetNextRecommendation()
    if not rec or not TG:IsGlowEnabled() or (rec.unspent or 0) <= 0 then
        HideOverlays()
        return
    end
    local curTab = GetOfficialSelectedTab(host)
    if curTab ~= rec.tab then
        return
    end
    local tBtn = FindOfficialTalentButton(rec.index)
    local clipState = tBtn and CheckTalentButtonInScrollViewport(tBtn) or "missing"
    local scrollHint = ""
    if tBtn and clipState == "visible" then
        local ov = EnsureNextOverlay()
        if (not ov:IsShown()) or ov._lastBtn ~= tBtn then
            ov._lastBtn = tBtn
            local lvl = (tBtn.GetFrameLevel and Safe.Number(Safe.Call(tBtn.GetFrameLevel, tBtn)) or 30) + 12
            ov:ClearAllPoints()
            ov:SetFrameLevel(lvl)
            ov:SetPoint("TOPLEFT", tBtn, "TOPLEFT", 0, 0)
            ov:SetPoint("BOTTOMRIGHT", tBtn, "BOTTOMRIGHT", 0, 0)
            ov.pillFs:SetText(L["NEXT"])
            local pw = math.max(44, math.ceil((ov.pillFs:GetStringWidth() or 36) + 10))
            ov.pillBg:SetWidth(pw)
            ov:Show()
            if ov._pulseAg then
                pcall(ov._pulseAg.Play, ov._pulseAg)
            end
        end
    else
        HideOverlays()
        if clipState == "below" then
            scrollHint = " · |cffffb833" .. L["Scroll down"] .. "|r"
        elseif clipState == "above" then
            scrollHint = " · |cffffb833" .. L["Scroll up"] .. "|r"
        end
    end
    local bar = self.talentBar
    if bar and bar:IsShown() and bar.statusFs then
        bar.statusFs:SetText("|cffffd24d" .. L["Next:"] .. "|r |cff22c55e" .. (rec.name or "") .. "|r (" .. tostring(rec.rank or 0) .. "/" .. tostring(rec.maxRank or 1) .. ") · " .. tostring(rec.unspent or 0) .. " " .. L["pt"] .. scrollHint)
    end
end

function TalentGuideUI:RefreshOfficialWindow()
    local TG = ns.TalentGuide
    local host = GetOfficialTalentFrame()
    if not TG or not TG:IsEnabled() or not IsObjShown(host) then
        HideOverlays()
        if self.talentBar then
            self.talentBar:Hide()
        end
        return
    end

    local bar = EnsureTalentGuideBar(host)
    StyleTalentGuideBar(bar, false)
    if bar._lastHost ~= host then
        bar._lastHost = host
        bar:ClearAllPoints()
        -- Offset left by 62px so the bar never overlaps Blizzard's circular top-left portrait.
        bar:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 62, 2)
        bar:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -6, 2)
    end
    bar:SetFrameLevel(math.max(40, (host.GetFrameLevel and Safe.Number(Safe.Call(host.GetFrameLevel, host)) or 20) + 20))
    if not bar:IsShown() then
        bar:Show()
    end

    local role = TG:GetSelectedRole()
    if not role then
        bar.statusFs:SetText("|cffffd24d" .. L["Talent Guide:"] .. "|r " .. L["Choose your role to highlight talents"])
        HideOverlays()
        return
    end

    local rec = TG:GetNextRecommendation()
    local roleName = L[role.labelKey] or role.labelKey
    if not rec then
        bar.statusFs:SetText("|cff22c55e" .. roleName .. "|r · " .. L["Build complete!"])
        HideOverlays()
        return
    end

    local unspent = rec.unspent or 0
    local scrollHint = ""
    local curTab = GetOfficialSelectedTab(host)

    if TG:IsGlowEnabled() and unspent > 0 then
        if curTab == rec.tab then
            local tBtn = FindOfficialTalentButton(rec.index)
            if self.tabOverlay then
                if self.tabOverlay._pulseAg then
                    pcall(self.tabOverlay._pulseAg.Stop, self.tabOverlay._pulseAg)
                end
                self.tabOverlay:Hide()
            end
            local clipState = tBtn and CheckTalentButtonInScrollViewport(tBtn) or "missing"
            if tBtn and clipState == "visible" then
                local ov = EnsureNextOverlay()
                ov._lastBtn = tBtn
                local lvl = (tBtn.GetFrameLevel and Safe.Number(Safe.Call(tBtn.GetFrameLevel, tBtn)) or 30) + 12
                ov:ClearAllPoints()
                ov:SetFrameLevel(lvl)
                ov:SetPoint("TOPLEFT", tBtn, "TOPLEFT", 0, 0)
                ov:SetPoint("BOTTOMRIGHT", tBtn, "BOTTOMRIGHT", 0, 0)
                ov.pillFs:SetText(L["NEXT"])
                local pw = math.max(44, math.ceil((ov.pillFs:GetStringWidth() or 36) + 10))
                ov.pillBg:SetWidth(pw)
                ov:Show()
                if ov._pulseAg then
                    pcall(ov._pulseAg.Play, ov._pulseAg)
                end
            else
                HideOverlays()
                if clipState == "below" then
                    scrollHint = " · |cffffb833" .. L["Scroll down"] .. "|r"
                elseif clipState == "above" then
                    scrollHint = " · |cffffb833" .. L["Scroll up"] .. "|r"
                end
            end
        else
            if self.nextOverlay then
                if self.nextOverlay._pulseAg then
                    pcall(self.nextOverlay._pulseAg.Stop, self.nextOverlay._pulseAg)
                end
                self.nextOverlay:Hide()
            end
            local tabBtn = FindOfficialTreeTabButton(rec.tab)
            if tabBtn then
                local tov = EnsureTabOverlay()
                local lvl = (tabBtn.GetFrameLevel and Safe.Number(Safe.Call(tabBtn.GetFrameLevel, tabBtn)) or 30) + 12
                tov:ClearAllPoints()
                tov:SetFrameLevel(lvl)
                tov:SetPoint("BOTTOM", tabBtn, "TOP", 0, 2)
                tov.lbl:SetText(L["CLICK HERE"])
                local tw = math.max(58, math.ceil((tov.lbl:GetStringWidth() or 46) + 12))
                tov:SetSize(tw, 15)
                tov:Show()
                if tov._pulseAg then
                    pcall(tov._pulseAg.Play, tov._pulseAg)
                end
            else
                HideOverlays()
            end
        end
    else
        HideOverlays()
    end

    if unspent > 0 then
        bar.statusFs:SetText("|cffffd24d" .. L["Next:"] .. "|r |cff22c55e" .. (rec.name or "") .. "|r (" .. tostring(rec.rank or 0) .. "/" .. tostring(rec.maxRank or 1) .. ") · " .. tostring(unspent) .. " " .. L["pt"] .. scrollHint)
    else
        bar.statusFs:SetText("|cffcbd5e1" .. roleName .. "|r · " .. L["Next:"] .. " " .. (rec.name or ""))
    end
end

function TalentGuideUI:ShowOpenMenuGuide(force)
    if IsCombatLocked() then return end
    local TG = ns.TalentGuide
    if not TG then return end
    local role = TG:GetSelectedRole()
    if not role then return end

    local keyTxt = TG:GetTalentKeybind()
    local roleLbl = L[role.labelKey] or role.labelKey
    if not TG:IsChromieAvailable() then
        ns:Print("|cff22c55e%s|r", L["Role saved! Press [%s] to open Talents and follow the highlights."]:format(keyTxt))
        return
    end

    self._awaitingOfficialOpen = true
    local host = GetOfficialTalentFrame()
    if IsObjShown(host) then
        self._awaitingOfficialOpen = false
        self:RefreshOfficialWindow()
        self:ShowInWindowChromieGuide(force)
        return
    end

    Theme:ShowNpcGuide({
        key = "talent_guide_open_menu",
        manual = (force == true),
        doneLabel = L["Got it!"],
        steps = {
            {
                title = L["Open the Official Talents Menu"],
                tag = roleLbl,
                target = function() return FindTalentMicroButton() end,
                text = L["Awesome choice: |cffffd24d%s|r!\n\nOpen your official Talents window by clicking the highlighted Talents button on the menu bar below — or simply press your shortcut key: |cff22c55e[%s]|r.\n\nAs soon as you open it, I will highlight the exact tree and talent for you to pick!"]
                    :format(roleLbl, keyTxt),
                actionLabel = L["Change Role"],
                onAction = function()
                    Theme:HideNpcGuide("talent_guide_open_menu")
                    TalentGuideUI:OpenRolePickerModal()
                end,
            },
        },
    })
end

local function ApplyRoleModalTheme(m)
    if not m then return end
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(m, "window")
    end
    local p = Theme and Theme.GetPalette and Theme:GetPalette() or {}
    local hdr = p.headerBg or p.surfaceBg or { 0.12, 0.14, 0.18 }
    local gold = p.textGold or p.accent or { 0.96, 0.78, 0.34 }
    local txt = p.text or { 0.94, 0.95, 0.97 }
    local muted = p.textMuted or { 0.68, 0.72, 0.78 }

    if m.headerBg then
        m.headerBg:SetVertexColor(hdr[1] or 0.12, hdr[2] or 0.14, hdr[3] or 0.18, 1.0)
    end
    if m.titleFs then
        m.titleFs:SetTextColor(gold[1] or 0.96, gold[2] or 0.78, gold[3] or 0.34, 1.0)
    end
    if m.summaryFs then
        m.summaryFs:SetTextColor(txt[1] or 0.94, txt[2] or 0.95, txt[3] or 0.97, 1.0)
    end
    if m.hintFs then
        m.hintFs:SetTextColor(muted[1] or 0.68, muted[2] or 0.72, muted[3] or 0.78, 1.0)
    end
    if m.topClose then Theme:StyleButton(m.topClose, "default") end
    if m.closeBtn then
        Theme:StyleButton(m.closeBtn, "default")
        Theme:AutoFitButton(m.closeBtn, 72, 14, 140)
    end
    if m.allClassesBtn then
        Theme:StyleButton(m.allClassesBtn, "default")
        Theme:AutoFitButton(m.allClassesBtn, 140, 14, 260)
    end
    if m.clearBtn then
        Theme:StyleButton(m.clearBtn, "default")
        Theme:AutoFitButton(m.clearBtn, 86, 14, 170)
    end
    if m.helpBtn and m.helpBtn.RefreshTheme then
        m.helpBtn:RefreshTheme()
    end
end

local function PopulateRoleModal(m)
    local TG = ns.TalentGuide
    if not m or not TG then return end
    local cf, locClass = TG:GetPlayerClass()
    local prof = TG:GetClassProfile(cf)
    if not prof then return end

    local classDisp = locClass or (L[prof.classNameKey] or prof.classNameKey or "")
    local lvl = TG:GetPlayerLevel()
    local unspent = TG:GetUnspentPoints()
    local keyTxt = TG:GetTalentKeybind()
    local selectedId = TG:GetSelectedRoleId()

    local allW = (m.allClassesBtn and Theme:AutoFitButton(m.allClassesBtn, 140, 14, 260)) or 160
    local clearW = (m.clearBtn and Theme:AutoFitButton(m.clearBtn, 86, 14, 170)) or 110
    local closeW = (m.closeBtn and Theme:AutoFitButton(m.closeBtn, 72, 14, 140)) or 80
    local showClear = (selectedId ~= nil and selectedId ~= "")
    local bottomNeedW = allW + (showClear and (6 + clearW) or 0) + 18 + closeW + 32
    local modalW = math.max(508, math.min(680, bottomNeedW))
    m:SetWidth(modalW)
    local textW = modalW - 32

    m.titleFs:SetText(L["Chromie's Talent Guide — %s"]:format(classDisp))
    local titleFontSz = 15
    if m.titleFs.GetFont then
        local okTF, _, tSz = pcall(m.titleFs.GetFont, m.titleFs)
        local nTSz = okTF and Safe.Number(tSz) or nil
        if nTSz and nTSz > 0 then
            titleFontSz = nTSz
        end
    end
    local titleH = math.max(18, math.ceil(titleFontSz + 3), math.ceil(m.titleFs:GetStringHeight() or 18))
    local headerH = math.max(34, titleH + 14)
    if m.header then
        m.header:SetHeight(headerH)
    end
    local btnH = math.max(22, math.min(30, math.ceil(titleH + 4)))
    if m.allClassesBtn then m.allClassesBtn:SetHeight(btnH) end
    if m.clearBtn then m.clearBtn:SetHeight(btnH) end
    if m.closeBtn then m.closeBtn:SetHeight(btnH) end

    m.summaryFs:SetWidth(textW)
    m.summaryFs:SetText(L[prof.summaryKey] or prof.summaryKey or "")
    m.hintFs:SetWidth(textW)
    if lvl < 10 then
        m.hintFs:SetText(L["You are level %d — you can already choose your planned role now, and Chromie will guide your first point at level 10 (key: [%s])."]:format(lvl, keyTxt))
    else
        m.hintFs:SetText(L["Level %d · %d unspent point(s) · Official Talents shortcut: [%s]. Choose the role you want to play:"]:format(lvl, unspent, keyTxt))
    end

    local sumH = math.max(18, math.ceil(m.summaryFs:GetStringHeight() or 28))
    local hintH = math.max(16, math.ceil(m.hintFs:GetStringHeight() or 18))
    local yCursor = -(headerH + 12 + sumH + 8 + hintH + 12)

    local roles = prof.roles or {}
    local p = Theme and Theme.GetPalette and Theme:GetPalette() or {}
    local cardBg = p.surfaceBg or p.headerBg or { 0.13, 0.15, 0.20 }
    local accent = p.accentBorder or p.accent or { 0.86, 0.64, 0.26 }
    local gap = 8
    local cardTextW = modalW - 32 - 68

    for i = 1, 4 do
        local card = m.roleCards[i]
        local role = roles[i]
        if role and card then
            card._roleId = role.id
            card.ico:SetTexture(role.icon or ICON_DEFAULT)
            local isSel = (selectedId == role.id)
            local tInfo = TG:GetLiveTreeInfo(role.primaryTab or 1)
            local treeTag = (tInfo and tInfo.name) or (L["Tree %d"]:format(role.primaryTab or 1))
            card.nameFs:SetWidth(cardTextW)
            card.descFs:SetWidth(cardTextW)
            if isSel then
                card.nameFs:SetText("|cff22c55e" .. (L[role.labelKey] or role.labelKey) .. "  (" .. L["Active"] .. ")|r")
                card.bg:SetVertexColor(0.11, 0.22, 0.16, 1.0)
                card.stripe:SetVertexColor(0.22, 0.86, 0.52, 1.0)
            else
                card.nameFs:SetText("|cffffd24d" .. (L[role.labelKey] or role.labelKey) .. "|r  |cff94a3b8(" .. treeTag .. ")|r")
                card.bg:SetVertexColor(cardBg[1] or 0.13, cardBg[2] or 0.15, cardBg[3] or 0.20, 1.0)
                card.stripe:SetVertexColor(accent[1] or 0.86, accent[2] or 0.64, accent[3] or 0.26, 0.85)
            end
            card.descFs:SetText(L[role.descKey] or role.descKey or "")

            local nameH = math.max(15, math.ceil(card.nameFs:GetStringHeight() or 16))
            local descH = math.max(16, math.ceil(card.descFs:GetStringHeight() or 24))
            local cardH = math.max(54, nameH + descH + 20)

            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", m, "TOPLEFT", 16, yCursor)
            card:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, yCursor)
            card:SetHeight(cardH)
            card:Show()
            yCursor = yCursor - (cardH + gap)
        elseif card then
            card:Hide()
        end
    end

    local totalH = math.abs(yCursor) + btnH + 26
    m:SetHeight(math.max(300, math.min(640, totalH)))
    if m.clearBtn then
        m.clearBtn:SetShown(showClear)
    end
end

local function EnsureRolePickerModal()
    if TalentGuideUI.roleModal then
        return TalentGuideUI.roleModal
    end
    local m = CreateFrame("Frame", "SocialCentralTalentRoleModal", UIParent, "BackdropTemplate")
    m:Hide()
    m:SetSize(508, 360)
    m:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(835)
    m:SetToplevel(true)
    m:EnableMouse(true)

    if type(_G.UISpecialFrames) == "table" then
        local exists = false
        for _, nm in ipairs(_G.UISpecialFrames) do
            if nm == "SocialCentralTalentRoleModal" then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(_G.UISpecialFrames, "SocialCentralTalentRoleModal")
        end
    end

    local solid = m:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetTexture(WHITE8X8)
    solid:SetAllPoints(m)
    m._solidOpaqueBg = solid

    local header = CreateFrame("Frame", nil, m)
    header:SetPoint("TOPLEFT", m, "TOPLEFT", 2, -2)
    header:SetPoint("TOPRIGHT", m, "TOPRIGHT", -2, -2)
    header:SetHeight(34)
    m.header = header
    local hBg = header:CreateTexture(nil, "BACKGROUND")
    hBg:SetTexture(WHITE8X8)
    hBg:SetAllPoints(header)
    m.headerBg = hBg

    local hIco = header:CreateTexture(nil, "ARTWORK")
    hIco:SetSize(20, 20)
    hIco:SetPoint("LEFT", header, "LEFT", 10, 0)
    hIco:SetTexture(ICON_CHROMIE)
    hIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local titleFs = header:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("title"))
    titleFs:SetPoint("LEFT", hIco, "RIGHT", 8, 0)
    titleFs:SetJustifyH("LEFT")
    m.titleFs = titleFs

    local topClose = Theme:CreateButton(header, 24, 22, "X", "default")
    topClose:SetPoint("RIGHT", header, "RIGHT", -8, 0)
    topClose:SetScript("OnClick", function() m:Hide() end)
    m.topClose = topClose

    local helpBtn = Theme:CreateHelpButton(
        header,
        L["Help: Choose Your Class Role"],
        L["Tells Chromie which role you want to play with this character so she can highlight your next talent step by step inside the official Talents menu."],
        L["Pick any role below — you can switch roles anytime without losing points. Chromie never spends points automatically; you always click the official talent icon yourself."]
    )
    helpBtn:SetPoint("RIGHT", topClose, "LEFT", -6, 0)
    m.helpBtn = helpBtn
    titleFs:SetPoint("RIGHT", helpBtn, "LEFT", -8, 0)

    local summaryFs = m:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    summaryFs:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 14, -10)
    summaryFs:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -14, -10)
    summaryFs:SetJustifyH("LEFT")
    summaryFs:SetWordWrap(true)
    m.summaryFs = summaryFs

    local hintFs = m:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    hintFs:SetPoint("TOPLEFT", summaryFs, "BOTTOMLEFT", 0, -8)
    hintFs:SetPoint("TOPRIGHT", summaryFs, "BOTTOMRIGHT", 0, -8)
    hintFs:SetJustifyH("LEFT")
    hintFs:SetWordWrap(true)
    m.hintFs = hintFs

    m.roleCards = {}
    for i = 1, 4 do
        local card = CreateFrame("Button", nil, m)
        card:Hide()
        local bg = card:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(WHITE8X8)
        bg:SetAllPoints(card)
        card.bg = bg

        local stripe = card:CreateTexture(nil, "ARTWORK")
        stripe:SetTexture(WHITE8X8)
        stripe:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
        stripe:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
        stripe:SetWidth(4)
        card.stripe = stripe

        local hi = card:CreateTexture(nil, "HIGHLIGHT")
        hi:SetTexture(WHITE8X8)
        hi:SetVertexColor(1, 1, 1, 0.08)
        hi:SetAllPoints(card)

        local ico = card:CreateTexture(nil, "ARTWORK")
        ico:SetSize(34, 34)
        ico:SetPoint("LEFT", card, "LEFT", 12, 0)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.ico = ico

        local nameFs = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
        nameFs:SetPoint("TOPLEFT", card, "TOPLEFT", 56, -7)
        nameFs:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        nameFs:SetJustifyH("LEFT")
        nameFs:SetWordWrap(true)
        card.nameFs = nameFs

        local descFs = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
        descFs:SetPoint("TOPLEFT", nameFs, "BOTTOMLEFT", 0, -3)
        descFs:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        descFs:SetJustifyH("LEFT")
        descFs:SetWordWrap(true)
        card.descFs = descFs

        card:SetScript("OnClick", function(selfBtn)
            local rid = selfBtn._roleId
            if rid and ns.TalentGuide then
                ns.TalentGuide:SetSelectedRole(rid)
                m:Hide()
                if ns.TalentGuide:GetPlayerLevel() >= 10 then
                    TalentGuideUI:ShowOpenMenuGuide(true)
                else
                    local keyTxt = ns.TalentGuide:GetTalentKeybind()
                    ns:Print("|cff22c55e%s|r", L["Role saved! At level 10, press [%s] to open Talents and follow Chromie's highlights."]:format(keyTxt))
                end
            end
        end)

        m.roleCards[i] = card
    end

    local allClassesBtn = Theme:CreateButton(m, 160, 22, L["All 9 Classes Examples"], "default")
    Theme:AutoFitButton(allClassesBtn, 140, 14, 240)
    allClassesBtn:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 16, 12)
    allClassesBtn:SetScript("OnClick", function()
        m:Hide()
        TalentGuideUI:ShowAllClassesGuide()
    end)
    m.allClassesBtn = allClassesBtn

    local clearBtn = Theme:CreateButton(m, 110, 22, L["Clear Role"], "default")
    Theme:AutoFitButton(clearBtn, 86, 14, 150)
    clearBtn:SetPoint("LEFT", allClassesBtn, "RIGHT", 6, 0)
    clearBtn:SetScript("OnClick", function()
        if ns.TalentGuide then
            ns.TalentGuide:SetSelectedRole(nil)
        end
        PopulateRoleModal(m)
        TalentGuideUI:RefreshOfficialWindow()
    end)
    m.clearBtn = clearBtn

    local closeBtn = Theme:CreateButton(m, 80, 22, L["Close"], "default")
    Theme:AutoFitButton(closeBtn, 72, 14, 130)
    closeBtn:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 12)
    closeBtn:SetScript("OnClick", function() m:Hide() end)
    m.closeBtn = closeBtn

    Theme:MakeMovable(m, {
        key = "talent_role_modal",
        handles = { header, m },
    })

    ApplyRoleModalTheme(m)
    TalentGuideUI.roleModal = m
    return m
end

function TalentGuideUI:OpenRolePickerModal()
    if IsCombatLocked() then
        ns:Print("%s", L["Finish combat first to choose your Talent Guide role."])
        return
    end
    local m = EnsureRolePickerModal()
    ApplyRoleModalTheme(m)
    PopulateRoleModal(m)
    m:SetParent(UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(835)
    m:Show()
    m:Raise()
end

function TalentGuideUI:ShowAllClassesGuide()
    if IsCombatLocked() then return end
    local TG = ns.TalentGuide
    if not (TG and TG:IsChromieAvailable()) then
        self:OpenRolePickerModal()
        return
    end
    local detailSteps = BuildAllClassDetailSteps()
    if #detailSteps == 0 then return end
    Theme:ShowNpcGuide({
        key = "talent_guide_all_classes",
        manual = true,
        doneLabel = L["Choose My Role"],
        steps = detailSteps,
        onComplete = function()
            TalentGuideUI:OpenRolePickerModal()
        end,
    })
end

function TalentGuideUI:ShowLevel10Welcome(force)
    if IsCombatLocked() then return end
    local TG = ns.TalentGuide
    if not TG then return end
    if not TG:IsChromieAvailable() then
        TG:MarkIntroShown()
        self:OpenRolePickerModal()
        return
    end

    local cf, locClass = TG:GetPlayerClass()
    local prof = TG:GetClassProfile(cf)
    local classDisp = locClass or (prof and (L[prof.classNameKey] or prof.classNameKey)) or ""
    local classSum = (prof and (L[prof.summaryKey] or prof.summaryKey)) or ""
    local keyTxt = TG:GetTalentKeybind()
    local unspent = TG:GetUnspentPoints()
    local lvl = TG:GetPlayerLevel()

    local titleStr = (lvl >= 10)
        and L["Level %d! You Have Talents Available!"]:format(lvl)
        or L["How Talents Work in WoW Forever"]

    local introBody = L["You now have |cff22c55e%d|r talent point(s) to spend! From level 10 to 60 you earn 1 point every level (51 points total) to invest across 3 talent trees.\n\n|cffffd24dWhat talents do:|r They unlock unique abilities, enhance your spells, and define your role in solo play, dungeons, raids, and PvP.\n\n|cff58a6ffFor %s:|r %s\n\nOfficial menu shortcut: |cff22c55e[%s]|r. Ready to pick the role you want to play?"]
        :format(math.max(1, unspent), classDisp, classSum, keyTxt)

    Theme:ShowNpcGuide({
        key = "talent_guide_level10_intro",
        manual = (force == true),
        doneLabel = L["Choose My Role"],
        skipLabel = L["Later"],
        showSkipOnLast = true,
        moreInfoLabel = L["See examples for all 9 classes >"],
        steps = {
            {
                title = titleStr,
                tag = L["Chromie's Talent Guide · Level 10+"],
                text = introBody,
                detailSteps = BuildAllClassDetailSteps(),
            },
        },
        onComplete = function()
            TG:MarkIntroShown()
            TalentGuideUI:OpenRolePickerModal()
        end,
        onSkip = function()
            TG:MarkIntroShown()
        end,
        onClose = function()
            TG:MarkIntroShown()
        end,
    })
end

local function InstallTalentTooltipHook()
    if TalentGuideUI._hookedTooltip then return end
    if not (_G.GameTooltip and type(_G.GameTooltip.SetTalent) == "function") then
        return
    end
    TalentGuideUI._hookedTooltip = true
    hooksecurefunc(_G.GameTooltip, "SetTalent", function(tip, tabIdx, talIdx, isInspect, isPet)
        if not IsSafeObj(tip) then return end
        if Safe.Value(isInspect) or Safe.Value(isPet) then return end
        local TG = ns.TalentGuide
        if not (TG and TG:IsEnabled()) then return end
        local rec = TG:GetNextRecommendation()
        if not rec then return end
        local tNum = Safe.Number(tabIdx)
        local iNum = Safe.Number(talIdx)
        if tNum == rec.tab and iNum == rec.index then
            local roleLbl = (rec.role and (L[rec.role.labelKey] or rec.role.labelKey)) or ""
            tip:AddLine(" ")
            tip:AddLine("|T" .. ICON_CHROMIE .. ":14:14:0:-1|t |cff22c55e" .. L["SocialCentral — Recommended Next Talent (%s)"]:format(roleLbl) .. "|r", 0.30, 0.95, 0.62, true)
            if rec.reasonKey then
                tip:AddLine(L[rec.reasonKey] or rec.reasonKey, 0.88, 0.92, 0.96, true)
            end
            tip:Show()
        end
    end)
end

local function AttachOfficialTalentHooks()
    local host = GetOfficialTalentFrame()
    if not host then return end

    if TalentGuideUI._hookedFrame ~= host then
        TalentGuideUI._hookedFrame = host
        host:HookScript("OnShow", function()
            local TG = ns.TalentGuide
            if TG then
                TG:InvalidateCache()
                local _, spent = TG:GetAllLiveTrees()
                TalentGuideUI._lastSpentSnapshot = spent
            end
            TalentGuideUI:RefreshOfficialWindow()
            if TalentGuideUI._awaitingOfficialOpen then
                TalentGuideUI._awaitingOfficialOpen = false
                if Theme and Theme.HideNpcGuide then
                    Theme:HideNpcGuide("talent_guide_open_menu")
                end
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.12, function()
                        TalentGuideUI:RefreshOfficialWindow()
                        TalentGuideUI:ShowInWindowChromieGuide(true)
                    end)
                else
                    TalentGuideUI:ShowInWindowChromieGuide(true)
                end
            end
        end)

        host:HookScript("OnHide", function()
            HideOverlays()
            if TalentGuideUI.talentBar then
                TalentGuideUI.talentBar:Hide()
            end
            if Theme and Theme.HideNpcGuide then
                Theme:HideNpcGuide("talent_guide_window")
                Theme:HideNpcGuide("talent_guide_celebrate")
            end
        end)

        for t = 1, 3 do
            local tabBtn = _G["PlayerTalentFrameTab" .. tostring(t)] or _G["TalentFrameTab" .. tostring(t)]
            if IsSafeObj(tabBtn) and tabBtn.HookScript then
                tabBtn:HookScript("OnClick", function()
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0.05, function()
                            TalentGuideUI:RefreshOfficialWindow()
                            if Theme and Theme.IsNpcGuideShown and Theme:IsNpcGuideShown("talent_guide_window") then
                                TalentGuideUI:ShowInWindowChromieGuide(true)
                            end
                        end)
                    else
                        TalentGuideUI:RefreshOfficialWindow()
                    end
                end)
            end
        end
    end

    local sf = GetOfficialTalentScrollFrame()
    if sf and TalentGuideUI._hookedScroll ~= sf and sf.HookScript then
        TalentGuideUI._hookedScroll = sf
        sf:HookScript("OnVerticalScroll", function()
            TalentGuideUI:RefreshScrollOverlaysOnly()
        end)
    end

    if not TalentGuideUI._hookedUpdate then
        TalentGuideUI._hookedUpdate = true
        if type(_G.PlayerTalentFrame_Update) == "function" then
            hooksecurefunc("PlayerTalentFrame_Update", function()
                TalentGuideUI:RefreshOfficialWindow()
            end)
        elseif type(_G.TalentFrame_Update) == "function" then
            hooksecurefunc("TalentFrame_Update", function()
                TalentGuideUI:RefreshOfficialWindow()
            end)
        end
    end
end

function TalentGuideUI:Init()
    if self.initialized then return end
    self.initialized = true

    AttachOfficialTalentHooks()
    InstallTalentTooltipHook()

    local ev = CreateFrame("Frame")
    ns.RegisterEvent(ev, "ADDON_LOADED", function(_, _, loaded)
        if loaded == "Blizzard_TalentUI" then
            AttachOfficialTalentHooks()
        end
    end)
    self._eventFrame = ev

    ns:On("TALENT_GUIDE_UPDATED", function()
        AttachOfficialTalentHooks()
        TalentGuideUI:RefreshOfficialWindow()
        local host = GetOfficialTalentFrame()
        local TG = ns.TalentGuide
        if IsObjShown(host) and TG then
            local _, curSpent = TG:GetAllLiveTrees()
            local spentIncreased = (TalentGuideUI._lastSpentSnapshot ~= nil) and (curSpent > TalentGuideUI._lastSpentSnapshot)
            TalentGuideUI._lastSpentSnapshot = curSpent
            if Theme and Theme.IsNpcGuideShown and Theme:IsNpcGuideShown("talent_guide_window") then
                local unspent = TG:GetUnspentPoints()
                if unspent > 0 then
                    TalentGuideUI:ShowInWindowChromieGuide(true)
                elseif spentIncreased and TG:IsChromieAvailable() then
                    local keyTxt = TG:GetTalentKeybind()
                    Theme:ShowNpcGuide({
                        key = "talent_guide_celebrate",
                        manual = true,
                        doneLabel = L["Got it!"],
                        steps = {
                            {
                                title = L["Great job! You learned a new talent!"],
                                tag = L["Chromie's Talent Guide"],
                                text = L["Every time you level up and earn a new talent point, open Talents ([%s]) and I will highlight your next pick automatically."]:format(keyTxt),
                            },
                        },
                    })
                else
                    Theme:HideNpcGuide("talent_guide_window")
                end
            end
        end
    end)

    ns:On("SETTINGS_UPDATED", function()
        local TG = ns.TalentGuide
        if TG and (not TG:IsEnabled() or not TG:IsAutoLevel10Enabled()) then
            HideAllChromieTalentGuides()
        end
        TalentGuideUI:RefreshOfficialWindow()
        if TalentGuideUI.roleModal and TalentGuideUI.roleModal:IsShown() then
            ApplyRoleModalTheme(TalentGuideUI.roleModal)
            PopulateRoleModal(TalentGuideUI.roleModal)
        end
    end)

    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            if TalentGuideUI.talentBar then
                StyleTalentGuideBar(TalentGuideUI.talentBar, true)
            end
            if TalentGuideUI.roleModal then
                ApplyRoleModalTheme(TalentGuideUI.roleModal)
                if TalentGuideUI.roleModal:IsShown() then
                    PopulateRoleModal(TalentGuideUI.roleModal)
                end
            end
        end)
    end

    ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
        if TalentGuideUI.talentBar then
            StyleTalentGuideBar(TalentGuideUI.talentBar, true)
        end
        if TalentGuideUI.roleModal and TalentGuideUI.roleModal:IsShown() then
            ApplyRoleModalTheme(TalentGuideUI.roleModal)
            PopulateRoleModal(TalentGuideUI.roleModal)
        end
    end)
end
