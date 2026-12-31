local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Theme = ns.Theme
if not (Theme and Theme._modalExt) then return end
local _ext = Theme._modalExt
local WHITE8X8 = _ext.WHITE8X8
local HasAtlas = _ext.HasAtlas
local BACKDROP_SPEC = _ext.BACKDROP_SPEC
local FLAT_BACKDROP_SPEC = _ext.FLAT_BACKDROP_SPEC
local BLIZZ_MODERN_WIN_BACKDROP = _ext.BLIZZ_MODERN_WIN_BACKDROP
local BLIZZ_INPUT_BACKDROP = _ext.BLIZZ_INPUT_BACKDROP
local BLIZZ_TAB_BACKDROP = _ext.BLIZZ_TAB_BACKDROP
local ApplySafeGradient = _ext.ApplySafeGradient
local CHROMIE_FALLBACK_ICON = _ext.CHROMIE_FALLBACK_ICON
local CHROMIE_FLAVOR_KEYS = _ext.CHROMIE_FLAVOR_KEYS
local CHROMIE_PORTRAIT_ANIMS = _ext.CHROMIE_PORTRAIT_ANIMS
local CreateGuideAlphaPulseAg = _ext.CreateGuideAlphaPulseAg
local SyncNpcGuideSpotlightAndDock = _ext.SyncNpcGuideSpotlightAndDock
local StopNpcPortraitSpeech = _ext.StopNpcPortraitSpeech
local TriggerNpcPortraitSpeech = _ext.TriggerNpcPortraitSpeech
local IsNpcGuideInCombat = _ext.IsNpcGuideInCombat
local AdaptBubbleTextForWhiteBg = _ext.AdaptBubbleTextForWhiteBg
local ApplyCircleMaskToTexture = _ext.ApplyCircleMaskToTexture
local WELCOME_FEATURE_ITEMS = _ext.WELCOME_FEATURE_ITEMS
local MarkWelcomeSetupDone = _ext.MarkWelcomeSetupDone
local ContinueOnboardingAfterWelcome = _ext.ContinueOnboardingAfterWelcome

function Theme:_ensureNpcGuidePopupImpl()
    if Theme._npcGuidePopup then
        return Theme._npcGuidePopup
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
        local sp = _ext.guideSpotlight and _ext.guideSpotlight()
        if sp then
            sp._lastTl = nil
            sp:Hide()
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
                if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                    return
                end
                if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
                    return
                end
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
    Theme._npcGuidePopup = m
    return m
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
function Theme:_showWelcomeSetupMenuImpl(fromFirstLoad)
    local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight())
        or (GetScreenHeight and GetScreenHeight())
        or 768
    local modalW = 620
    local modalH = math.min(620, math.max(390, math.floor(screenH - 110)))

    if not Theme._welcomeSetupPopup then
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

        Theme._welcomeSetupPopup = m
    end

    Theme._welcomeSetupPopup:SetSize(modalW, modalH)
    Theme._welcomeSetupPopup.ResetAndSync(fromFirstLoad)
    self:PrepareTopOverlayModal(Theme._welcomeSetupPopup, 885)
    local p = self:GetPalette()
    if Theme._welcomeSetupPopup._solidOpaqueBg and p and p.windowBg then
        Theme._welcomeSetupPopup._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
    end
    self:ApplyBackdrop(Theme._welcomeSetupPopup, "window", p)
    if Theme._welcomeSetupPopup.title and p then
        local tg = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        Theme._welcomeSetupPopup.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    if Theme._welcomeSetupPopup.sub and p and p.textMuted then
        Theme._welcomeSetupPopup.sub:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    if Theme._welcomeSetupPopup.countLbl and p then
        local cm = p.textDim or p.textMuted or { 0.60, 0.64, 0.70 }
        Theme._welcomeSetupPopup.countLbl:SetTextColor(cm[1], cm[2], cm[3])
    end
    self:StyleButton(Theme._welcomeSetupPopup.closeBtn, "default")
    self:StyleButton(Theme._welcomeSetupPopup.allBtn, "default")
    self:StyleButton(Theme._welcomeSetupPopup.recBtn, "default")
    self:StyleButton(Theme._welcomeSetupPopup.keepBtn, "default")
    if Theme._welcomeSetupPopup.disableAllBtn then self:StyleButton(Theme._welcomeSetupPopup.disableAllBtn, "default") end
    self:StyleButton(Theme._welcomeSetupPopup.saveBtn, "primary")
    if Theme._welcomeSetupPopup.helpBtn and Theme._welcomeSetupPopup.helpBtn.RefreshTheme then
        Theme._welcomeSetupPopup.helpBtn:RefreshTheme()
    end
    local br = (p and p.surfaceBorder) or { 0.30, 0.36, 0.44, 0.5 }
    Theme._welcomeSetupPopup.footSep:SetColorTexture(br[1], br[2], br[3], 0.42)
    Theme._welcomeSetupPopup.list:RefreshTheme()
    Theme._welcomeSetupPopup:ClearAllPoints()
    Theme._welcomeSetupPopup:SetPoint("CENTER")
    Theme._welcomeSetupPopup:Show()
    Theme._welcomeSetupPopup.list:Render()
    if Theme._welcomeSetupPopup.Raise then Theme._welcomeSetupPopup:Raise() end
end


--- First-run & settings visual theme chooser showing live miniature previews for all 3 SocialCentral styles.
function Theme:_showThemeWelcomePickerImpl()
    if not Theme._themeWelcomePopup then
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
            local sp = _G.SettingsPanel
            local iof = _G.InterfaceOptionsFrame
            local settingsOpen = (sp ~= nil and ns.Safe.MethodBool(sp, "IsForbidden") ~= true and ns.Safe.MethodBool(sp, "IsShown") == true)
                or (iof ~= nil and ns.Safe.MethodBool(iof, "IsForbidden") ~= true and ns.Safe.MethodBool(iof, "IsShown") == true)
            if wasFirstRun and not settingsOpen and ns.UI and ns.UI.Show then
                ns.UI:Show()
            end
            if wasFirstRun then
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.25, function()
                        if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
                            return
                        end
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

        Theme._themeWelcomePopup = m
    end

    if Theme._themeWelcomePopup.SyncPickerState then
        Theme._themeWelcomePopup.SyncPickerState()
    end
    self:PrepareTopOverlayModal(Theme._themeWelcomePopup, 880)
    self:ApplyBackdrop(Theme._themeWelcomePopup, "window")
    self:StyleButton(Theme._themeWelcomePopup.closeBtn, "default")
    Theme._themeWelcomePopup:Show()
    if Theme._themeWelcomePopup.Raise then Theme._themeWelcomePopup:Raise() end
end

function Theme:_openMuteChoiceModalImpl(opts)
    if type(opts) ~= "table" then return nil end
    if not Theme._muteChoiceModal then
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
        Theme._muteChoiceModal = m
    end

    local m = Theme._muteChoiceModal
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
