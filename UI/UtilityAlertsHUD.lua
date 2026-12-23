local _, ns = ...

local Compat = ns.Compat
local Safe = ns.Safe
local Theme = ns.Theme
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })

local UtilityAlertsHUD = {
    frame = nil,
    activeIndex = 1,
    activeId = nil,
    drawerOpen = false,
    _tickTimer = nil,
    _fadeWakeTimer = nil,
    _lastActiveMono = 0,
    _fadeAlpha = 1.0,
    _fadeTarget = 1.0,
    _fadePhase = "opaque",
    _fadeDriverFrame = nil,
    _pendingSecureSync = false,
    _pendingBuild = false,
}

local HUD_WIDTH = 320
local NAV_H = 21
local PILL_H = 44
local ACTION_H = 44
local MAX_NAV_NUMS = 5
local HUD_TRANSPARENT_ALPHA = 0.35

local function ShouldHideInCombat()
    local s = ns.db and ns.db.settings
    return (not s) or s.utilityAlertsHideInCombat ~= false
end

local function MuteCategorySetting(settingKey, titleKey)
    if not settingKey then return end
    if ns.db and ns.db.settings then
        ns.db.settings[settingKey] = false
    end
    if ns.UtilityAlerts and ns.UtilityAlerts.RefreshNow then
        ns.UtilityAlerts:RefreshNow(false)
    end
    if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
    if Theme and Theme.NotifyElementHiddenByChromie then
        Theme:NotifyElementHiddenByChromie({
            key = "utility_mute_" .. settingKey,
            title = L[titleKey or "Alert Type Muted"],
            howText = L["You can re-enable it anytime in Options -> AddOns -> SocialCentral -> Radar & Map -> Utility Alerts Pill."],
            settingsTab = "radar",
            settingsSection = "utilityAlerts",
            isStillHidden = function()
                return ns.db and ns.db.settings and ns.db.settings[settingKey] == false
            end,
            onReenable = function()
                if ns.db and ns.db.settings then
                    ns.db.settings[settingKey] = true
                end
                if ns.UtilityAlerts and ns.UtilityAlerts.RefreshNow then
                    ns.UtilityAlerts:RefreshNow(false)
                end
                if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
            end,
        })
    end
end

local CATEGORY_SETTING_KEY = {
    BUFF_EXPIRING = "utilityBuffAlertsEnabled",
    WEAPON_ENCHANT = "utilityWeaponEnchantAlertsEnabled",
    CRAFT_CD = "utilityCraftAlertsEnabled",
    QUEST_ITEM = "utilityQuestItemAlertsEnabled",
    QUEST_STARTER = "utilityQuestStarterAlertsEnabled",
    DURABILITY = "utilityDurabilityAlertsEnabled",
    BAG_SPACE = "utilityBagSpaceAlertsEnabled",
}

local CATEGORY_TUTORIAL_INFO = {
    BUFF_EXPIRING = {
        flag = "utilityBuffTutorialShown",
        titleKey = "Chromie — Expiring Buff Alert",
        textKey = "This XP or utility buff is about to expire! Cozy Sleeping Bag (Well-Rested) is only tracked when the bag is in your inventory — expand the pill for its Use button (out of combat). Well Fed (+5% bonus XP) reminds you to eat again.",
    },
    WEAPON_ENCHANT = {
        flag = "utilityWeaponEnchantTutorialShown",
        titleKey = "Chromie — Weapon Enchant Alert",
        textKey = "Your temporary weapon oil, sharpening stone, weightstone, poison, or imbue is expiring soon. Reapply it before your next pull!",
    },
    CRAFT_CD = {
        flag = "utilityCraftTutorialShown",
        titleKey = "Chromie — Craft Cooldown Ready",
        textKey = "One of your profession recipes or crafting tools (like Salt Shaker, Mooncloth, Arcanite, Legionite, or Camp Tent) is ready! Click the pill to open My Alts (C) or right-click to dismiss all.",
    },
    QUEST_ITEM = {
        flag = "utilityQuestItemTutorialShown",
        titleKey = "Chromie — Leftover Quest Item",
        textKey = "This item is linked to a quest you already completed or abandoned/failed. I never delete anything automatically — expand the pill to check its bag slot or click Ignore Item if you want to keep it.",
    },
    QUEST_STARTER = {
        flag = "utilityQuestStarterTutorialShown",
        titleKey = "Chromie — Quest Starter in Bag",
        textKey = "You are carrying an item that starts a quest you have not accepted yet! Check the bag and slot shown here so you do not miss out on XP or rewards.",
    },
    DURABILITY = {
        flag = "utilityDurabilityTutorialShown",
        titleKey = "Chromie — Low Gear Durability",
        textKey = "One of your equipped items is running low on durability. Visit a repair vendor before entering your next dungeon or boss fight!",
    },
    BAG_SPACE = {
        flag = "utilityBagSpaceTutorialShown",
        titleKey = "Chromie — Bags Almost Full",
        textKey = "Your normal bags are almost full (specialty bags like quivers and soul bags are excluded). It also triggers if you try to loot with full bags and highlights your cheapest gray junk item so you can review and discard it manually!",
    },
}

local function IsInCombatNow()
    return ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) == true
end

local function GetFadeDelaySec()
    local s = ns.db and ns.db.settings
    local raw = s and tonumber(s.utilityAlertsFadeDelay)
    if raw and raw >= 2 then
        return math.min(30, math.floor(raw + 0.5))
    end
    return 5
end

local function IsTutorialShown(flagKey)
    if ns.IsAccountTutorialShown and ns:IsAccountTutorialShown(flagKey) then
        return true
    end
    return (ns.db and ns.db.settings and ns.db.settings[flagKey] == true) == true
end

local function MarkTutorialShown(flagKey)
    if not flagKey then return end
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown(flagKey, true)
    elseif ns.db and ns.db.settings then
        ns.db.settings[flagKey] = true
    end
end

local function ShowTip(owner, title, line1, line2, extraLines)
    if not (GameTooltip and owner) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(title or "", 1.0, 0.85, 0.28)
    if line1 and line1 ~= "" then
        GameTooltip:AddLine(line1, 0.90, 0.93, 0.96, true)
    end
    if type(extraLines) == "table" then
        for _, ln in ipairs(extraLines) do
            GameTooltip:AddLine(ln, 0.78, 0.92, 0.82, true)
        end
    end
    if line2 and line2 ~= "" then
        GameTooltip:AddLine(line2, 0.65, 0.72, 0.80, true)
    end
    GameTooltip:Show()
end

local function IsHudHovered(selfObj)
    local f = selfObj and selfObj.frame
    if not (f and f.IsShown and f:IsShown()) then
        return false
    end
    if f.IsMouseOver and f:IsMouseOver() then
        return true
    end
    if f.actionPanel and f.actionPanel.IsShown and f.actionPanel:IsShown()
        and f.actionPanel.IsMouseOver and f.actionPanel:IsMouseOver()
    then
        return true
    end
    return false
end

local function CancelFadeWake(selfObj)
    if selfObj and selfObj._fadeWakeTimer and selfObj._fadeWakeTimer.Cancel then
        pcall(selfObj._fadeWakeTimer.Cancel, selfObj._fadeWakeTimer)
    end
    if selfObj then
        selfObj._fadeWakeTimer = nil
    end
end

local function AttachFadeOnUpdate(selfObj, attach, stepFn)
    local drv = selfObj._fadeDriverFrame
    if not drv then
        if not attach then return end
        drv = CreateFrame("Frame", nil, UIParent)
        selfObj._fadeDriverFrame = drv
    end
    if attach then
        if not drv._scAttached then
            drv._scAttached = true
            drv:SetScript("OnUpdate", stepFn)
        end
    elseif drv._scAttached then
        drv._scAttached = false
        drv:SetScript("OnUpdate", nil)
    end
end

local function ApplyHudAlpha(selfObj, a)
    local f = selfObj and selfObj.frame
    if f and f.SetAlpha then
        local clamped = math.max(0.0, math.min(1.0, tonumber(a) or 1.0))
        pcall(f.SetAlpha, f, clamped)
    end
end

local function IsOwnNpcGuideShown()
    if not (Theme and Theme.GetActiveNpcGuideStep) then return false end
    local k = Theme:GetActiveNpcGuideStep()
    return k == "utility_alerts"
        or k == "utility_alerts_intro"
        or (type(k) == "string" and k:sub(1, 12) == "utility_cat_")
end

local function StepFade(selfObj, elapsed, instant)
    local f = selfObj and selfObj.frame
    if not (f and f.IsShown and f:IsShown()) then
        CancelFadeWake(selfObj)
        AttachFadeOnUpdate(selfObj, false)
        selfObj._fadeAlpha = 1.0
        selfObj._fadeTarget = 1.0
        selfObj._fadePhase = "opaque"
        return
    end
    if IsInCombatNow() and ShouldHideInCombat() then
        CancelFadeWake(selfObj)
        AttachFadeOnUpdate(selfObj, false)
        selfObj._fadeAlpha = 0.0
        selfObj._fadeTarget = 0.0
        selfObj._fadePhase = "combat_hidden"
        ApplyHudAlpha(selfObj, 0.0)
        return
    end
    local now = (GetTime and GetTime()) or 0
    local stayOpaque = selfObj.drawerOpen == true
        or (f._scDragging == true)
        or IsHudHovered(selfObj)
        or IsOwnNpcGuideShown()
    local target = 1.0
    if stayOpaque then
        selfObj._lastActiveMono = now
        selfObj._fadePhase = "opaque"
        target = 1.0
    else
        local idleSec = math.max(0, now - (selfObj._lastActiveMono or now))
        local fadeSec = GetFadeDelaySec()
        if idleSec >= fadeSec then
            selfObj._fadePhase = "transparent"
            target = HUD_TRANSPARENT_ALPHA
        else
            selfObj._fadePhase = "opaque"
            target = 1.0
            CancelFadeWake(selfObj)
            if C_Timer and C_Timer.NewTimer then
                selfObj._fadeWakeTimer = C_Timer.NewTimer(math.max(0.1, fadeSec - idleSec + 0.05), function()
                    selfObj._fadeWakeTimer = nil
                    StepFade(selfObj, 0, false)
                end)
            end
        end
    end
    selfObj._fadeTarget = target
    local cur = selfObj._fadeAlpha or 1.0
    if instant or not elapsed or elapsed <= 0 or math.abs(cur - target) <= 0.02 then
        cur = target
    else
        local speed = (target > cur) and 7.0 or 2.2
        cur = cur + (target - cur) * math.min(1.0, elapsed * speed)
    end
    selfObj._fadeAlpha = cur
    ApplyHudAlpha(selfObj, cur)
    if math.abs(cur - target) <= 0.02 then
        AttachFadeOnUpdate(selfObj, false)
    else
        AttachFadeOnUpdate(selfObj, true, function(_, dt)
            StepFade(selfObj, dt, false)
        end)
    end
end

function UtilityAlertsHUD:NoteActivity(instant)
    self._lastActiveMono = (GetTime and GetTime()) or 0
    StepFade(self, 0, instant == true)
end

local function BindHoverWake(widgets)
    if type(widgets) ~= "table" then return end
    for _, w in ipairs(widgets) do
        if w and w.HookScript then
            w:HookScript("OnEnter", function()
                UtilityAlertsHUD:NoteActivity(true)
            end)
            w:HookScript("OnLeave", function()
                UtilityAlertsHUD:NoteActivity(false)
            end)
        end
    end
end

local function HasSavedCustomPosition()
    if Theme and Theme.HasSavedWindowPosition then
        return Theme:HasSavedWindowPosition("utility_alerts")
    end
    local posTbl = ns.db and ns.db.windowPositions
    local saved = type(posTbl) == "table" and posTbl["utility_alerts"] or nil
    return type(saved) == "table" and saved.dx ~= nil and saved.dy ~= nil
end

function UtilityAlertsHUD:SyncAutoAnchor()
    local f = self.frame
    if not f or f._scDragging or IsInCombatNow() then return end
    if HasSavedCustomPosition() then return end
    local spotterF = _G.SocialCentralSpotterFrame
    f:ClearAllPoints()
    if spotterF and spotterF.IsShown and spotterF:IsShown() then
        f:SetPoint("TOP", spotterF, "BOTTOM", 0, -6)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -64)
    end
end

function UtilityAlertsHUD:ShowTutorial(forceShow)
    if not (Theme and Theme.ShowNpcGuide) then return end
    if (not forceShow) and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
        return
    end
    if not forceShow then
        MarkTutorialShown("utilityAlertsTutorialShown")
    end
    local selfObj = self
    Theme:ShowNpcGuide({
        key = "utility_alerts",
        tutorialKey = "utilityAlertsTutorialShown",
        manual = (forceShow == true),
        title = L["Utility Alerts Pill"],
        doneLabel = L["Got it, don't show again"],
        defaultTarget = function() return selfObj.frame end,
        steps = {
            {
                title = L["Utility Alerts Pill"],
                tag = "1/3",
                text = L["This compact Radar-style pill alerts you about ready crafting cooldowns, expiring buffs (Cozy Sleeping Bag & Well Fed), temporary weapon enchants, low gear durability, almost-full bags, quest starters, and leftover quest items."],
                target = function() return selfObj.frame and selfObj.frame.pillBtn or selfObj.frame end,
            },
            {
                title = L["Quick Actions & Navigation"],
                tag = "2/3",
                text = L["Left-click the pill to expand quick actions (Use item out of combat, Open Alts, or Ignore quest item). Right-click to dismiss, mute a category, reset position, or open Settings. Scroll wheel switches multiple alerts."],
                target = function() return selfObj.frame and selfObj.frame.pillBtn or selfObj.frame end,
            },
            {
                title = L["Snooze & Help"],
                tag = "3/3",
                text = L["Drag to move anywhere, hover to restore opacity, click X to snooze the current alert, or click '?' anytime to see this guide again. Configure every alert in Options -> Radar & Map."],
                target = function() return selfObj.frame and selfObj.frame.closeBtn or selfObj.frame end,
            },
        },
        onClose = function()
            MarkTutorialShown("utilityAlertsTutorialShown")
        end,
    })
end

function UtilityAlertsHUD:MaybeShowFirstTimeChromie(alertItem)
    if not (Theme and (Theme.QueueNpcIntervention or Theme.ShowNpcGuide)) then return end
    if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then return end
    if not (self.frame and self.frame:IsShown()) then return end
    local selfObj = self

    -- 1. Introduce the Utility Alerts Pill itself once per account on very first appearance
    --    (including a 3rd step explaining the first alert category so it stays one smooth tour).
    if not IsTutorialShown("utilityAlertsTutorialShown") then
        local firstCat = (alertItem and alertItem.kind) and CATEGORY_TUTORIAL_INFO[alertItem.kind] or nil
        local hasCatStep = (firstCat ~= nil) and (not IsTutorialShown(firstCat.flag))
        local totalTag = hasCatStep and "3" or "2"
        local steps = {
            {
                title = L["Utility Alerts Pill"],
                tag = "1/" .. totalTag,
                text = L["This compact Radar-style pill alerts you about ready crafting cooldowns, expiring buffs (Cozy Sleeping Bag & Well Fed), temporary weapon enchants, low gear durability, almost-full bags, quest starters, and leftover quest items."],
                target = function() return selfObj.frame and selfObj.frame.pillBtn or selfObj.frame end,
            },
            {
                title = L["Quick Actions & Navigation"],
                tag = "2/" .. totalTag,
                text = L["Left-click the pill to expand quick actions (Use item out of combat, Open Alts, or Ignore quest item). Right-click to dismiss, mute a category, reset position, or open Settings. Scroll wheel switches multiple alerts."],
                target = function() return selfObj.frame and selfObj.frame.closeBtn or selfObj.frame end,
            },
        }
        local firstCatFlag = hasCatStep and firstCat.flag or nil
        if hasCatStep then
            steps[3] = {
                title = L[firstCat.titleKey],
                tag = "3/3",
                text = L[firstCat.textKey],
                target = function() return selfObj.frame and selfObj.frame.pillBtn or selfObj.frame end,
            }
        end
        local spec = {
            key = "utility_alerts_intro",
            tutorialKey = "utilityAlertsTutorialShown",
            title = L["Utility Alerts Pill"],
            doneLabel = L["Got it, don't show again"],
            skipLabel = L["Disable Utility Alerts"],
            showSkipOnLast = true,
            defaultTarget = function() return selfObj.frame end,
            isAnchorVisible = function() return (selfObj.frame and selfObj.frame:IsShown()) == true end,
            isStillValid = function()
                return (not IsTutorialShown("utilityAlertsTutorialShown"))
                    and (selfObj.frame and selfObj.frame:IsShown()) == true
                    and not (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
            end,
            steps = steps,
            onSkip = function()
                MarkTutorialShown("utilityAlertsTutorialShown")
                if firstCatFlag then
                    MarkTutorialShown(firstCatFlag)
                end
                MuteCategorySetting("utilityAlertsEnabled", "Utility Alerts Pill")
            end,
            onClose = function()
                MarkTutorialShown("utilityAlertsTutorialShown")
                if firstCatFlag then
                    MarkTutorialShown(firstCatFlag)
                end
            end,
        }
        if Theme.QueueNpcIntervention then
            if Theme:QueueNpcIntervention(spec) then
                MarkTutorialShown("utilityAlertsTutorialShown")
                if firstCatFlag then
                    MarkTutorialShown(firstCatFlag)
                end
            end
        elseif Theme:ShowNpcGuide(spec) then
            MarkTutorialShown("utilityAlertsTutorialShown")
            if firstCatFlag then
                MarkTutorialShown(firstCatFlag)
            end
        end
        return
    end

    -- 2. Introduce each alert category once per account on its very first appearance.
    if not alertItem or not alertItem.kind then return end
    local info = CATEGORY_TUTORIAL_INFO[alertItem.kind]
    if not info or IsTutorialShown(info.flag) then return end
    local catKey = info.flag
    local catSettingKey = (alertItem.isWellFed and "utilityWellFedAlertsEnabled") or CATEGORY_SETTING_KEY[alertItem.kind]
    local catTitleKey = info.titleKey
    local isBagSpaceCat = (alertItem.kind == "BAG_SPACE")
        and (not ns.db or not ns.db.settings or ns.db.settings.utilityBagSpaceShowJunk ~= false)
    local spec = {
        key = "utility_cat_" .. tostring(alertItem.kind),
        tutorialKey = catKey,
        title = L[catTitleKey],
        doneLabel = L["Got it, don't show again"],
        skipLabel = catSettingKey and (isBagSpaceCat and L["Disable Bag Space Alerts"] or L["Disable this alert"]) or nil,
        showSkipOnLast = (catSettingKey ~= nil),
        defaultTarget = function() return selfObj.frame end,
        isAnchorVisible = function() return (selfObj.frame and selfObj.frame:IsShown()) == true end,
        isStillValid = function()
            return (not IsTutorialShown(catKey))
                and (selfObj.frame and selfObj.frame:IsShown()) == true
                and not (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
        end,
        steps = {
            {
                title = L[catTitleKey],
                text = L[info.textKey],
                target = function() return selfObj.frame and selfObj.frame.pillBtn or selfObj.frame end,
            },
        },
        onSkip = catSettingKey and function()
            MarkTutorialShown(catKey)
            MuteCategorySetting(catSettingKey, "Alert Type Muted")
        end or nil,
        onClose = function()
            MarkTutorialShown(catKey)
        end,
    }
    if isBagSpaceCat then
        spec.midActionLabel = L["Only Junk Suggestion"]
        spec.midActionVariant = "default"
        spec.onMidAction = function()
            MarkTutorialShown(catKey)
            if Theme.DismissNpcGuideSilently then
                Theme:DismissNpcGuideSilently(spec.key)
            end
            MuteCategorySetting("utilityBagSpaceShowJunk", "Cheapest Junk Suggestion")
        end
    end
    if Theme.QueueNpcIntervention then
        if Theme:QueueNpcIntervention(spec) then
            MarkTutorialShown(catKey)
        end
    elseif Theme:ShowNpcGuide(spec) then
        MarkTutorialShown(catKey)
    end
end

local function StopCountdownTicker(selfObj)
    if selfObj._tickTimer and selfObj._tickTimer.Cancel then
        pcall(selfObj._tickTimer.Cancel, selfObj._tickTimer)
    end
    selfObj._tickTimer = nil
end

local function EnsureCountdownTicker(selfObj)
    if selfObj._tickTimer or not (C_Timer and C_Timer.NewTicker) then
        return
    end
    selfObj._tickTimer = C_Timer.NewTicker(1.0, function()
        local f = selfObj.frame
        if not (f and f.IsShown and f:IsShown()) then
            StopCountdownTicker(selfObj)
            return
        end
        selfObj:UpdateLiveText()
    end)
end

function UtilityAlertsHUD:UpdateLiveText()
    local f = self.frame
    if not (f and f:IsShown() and ns.UtilityAlerts) then return end
    local alerts = ns.UtilityAlerts:GetAlerts()
    local item = alerts[self.activeIndex]
    if not item or not (f.pillBtn and f.pillBtn.subFs) then return end
    if item.kind == "BUFF_EXPIRING" and item.expirationTime then
        local rem = item.expirationTime - ((GetTime and GetTime()) or 0)
        local subTxt
        if item.isWellFed then
            subTxt = (rem > 0)
                and string.format(L["Expires in %s · eat food"], Compat.FormatDurationShort(math.ceil(rem)))
                or L["Expired · eat food"]
        else
            subTxt = (rem > 0)
                and string.format(L["Expires in %s · in your bag"], Compat.FormatDurationShort(math.ceil(rem)))
                or L["Expired · ready in your bag"]
            if item.itemCdRem and item.itemCdRem > 5 then
                subTxt = subTxt .. " · " .. string.format(L["CD %s"], Compat.FormatDurationShort(math.ceil(item.itemCdRem)))
            end
        end
        f.pillBtn.subFs:SetText(subTxt)
    elseif item.kind == "WEAPON_ENCHANT" and item.expirationTime then
        local rem = item.expirationTime - ((GetTime and GetTime()) or 0)
        local subTxt = (rem > 0)
            and string.format(L["Expires in %s · reapply on weapon"], Compat.FormatDurationShort(math.ceil(rem)))
            or L["Expired · reapply on weapon"]
        f.pillBtn.subFs:SetText(subTxt)
    end
end

local function CycleAlert(delta)
    if not ns.UtilityAlerts then return end
    local alerts = ns.UtilityAlerts:GetAlerts()
    local total = #alerts
    if total <= 1 then return end
    local nxt = ((UtilityAlertsHUD.activeIndex - 1 + delta) % total) + 1
    UtilityAlertsHUD.activeIndex = nxt
    UtilityAlertsHUD.activeId = alerts[nxt] and alerts[nxt].id or nil
    UtilityAlertsHUD:NoteActivity(true)
    UtilityAlertsHUD:Refresh()
end

local function BuildNavBar(f)
    local navBar = CreateFrame("Frame", nil, f)
    navBar:SetHeight(NAV_H)
    navBar:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -3)
    navBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -68, -3)

    local div = navBar:CreateTexture(nil, "ARTWORK", nil, 1)
    div:SetHeight(1)
    div:SetPoint("BOTTOMLEFT", navBar, "BOTTOMLEFT", 0, 0)
    div:SetPoint("BOTTOMRIGHT", navBar, "BOTTOMRIGHT", 0, 0)
    div:SetColorTexture(0.68, 0.56, 0.28, 0.30)
    navBar.div = div

    local prevBtn = Theme:CreateButton(navBar, 20, 17, "<", "default")
    prevBtn:SetPoint("LEFT", navBar, "LEFT", 0, 0)
    prevBtn:RegisterForClicks("AnyUp")
    prevBtn:SetScript("OnClick", function() CycleAlert(-1) end)
    navBar.prevBtn = prevBtn

    local numBtns = {}
    local prevAnchor = prevBtn
    for i = 1, MAX_NAV_NUMS do
        local b = Theme:CreateButton(navBar, 22, 17, tostring(i), "default")
        b:SetPoint("LEFT", prevAnchor, "RIGHT", 2, 0)
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnClick", function(selfBtn)
            if selfBtn._alertIdx and ns.UtilityAlerts then
                local list = ns.UtilityAlerts:GetAlerts()
                if list[selfBtn._alertIdx] then
                    UtilityAlertsHUD.activeIndex = selfBtn._alertIdx
                    UtilityAlertsHUD.activeId = list[selfBtn._alertIdx].id
                    UtilityAlertsHUD:NoteActivity(true)
                    UtilityAlertsHUD:Refresh()
                end
            end
        end)
        b:Hide()
        numBtns[i] = b
        prevAnchor = b
    end
    navBar.numBtns = numBtns

    local nextBtn = Theme:CreateButton(navBar, 20, 17, ">", "default")
    nextBtn:SetPoint("LEFT", prevAnchor, "RIGHT", 2, 0)
    nextBtn:RegisterForClicks("AnyUp")
    nextBtn:SetScript("OnClick", function() CycleAlert(1) end)
    navBar.nextBtn = nextBtn

    local countFs = navBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    countFs:SetPoint("RIGHT", navBar, "RIGHT", -2, 0)
    countFs:SetJustifyH("RIGHT")
    navBar.countFs = countFs

    navBar:Hide()
    return navBar
end

function UtilityAlertsHUD:ApplyTheme()
    local f = self.frame
    if not f then return end
    local p = Theme and Theme.GetPalette and Theme:GetPalette()
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(f, "window", p)
    end
    if f.actionPanel and Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(f.actionPanel, "inset", p)
    end
    if f.pillBtn and f.pillBtn.nameFs and p then
        f.pillBtn.nameFs:SetTextColor(p.text[1], p.text[2], p.text[3])
    end
    if f.pillBtn and f.pillBtn.subFs and p then
        f.pillBtn.subFs:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    if f.actionPanel and f.actionPanel.promptFs and p then
        f.actionPanel.promptFs:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
    if f.actionPanel then
        local ap = f.actionPanel
        local curAlerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
        local curItem = curAlerts[self.activeIndex]
        local priVar = (curItem and curItem.kind == "BAG_SPACE") and "danger" or "primary"
        if ap.primaryBtn and Theme.StyleButton then Theme:StyleButton(ap.primaryBtn, priVar) end
        if ap.secondaryBtn and Theme.StyleButton then Theme:StyleButton(ap.secondaryBtn, "default") end
        if ap.combatLockedBtn and Theme.StyleButton then Theme:StyleButton(ap.combatLockedBtn, "default") end
        if ap.secureUseBtn and Theme.ApplyBackdrop then
            Theme:ApplyBackdrop(ap.secureUseBtn, "button", p)
            if ap.secureUseBtn.textFs and p and p.text then
                ap.secureUseBtn.textFs:SetTextColor(p.text[1], p.text[2], p.text[3])
            end
        end
    end
    if f.navBar and p then
        if f.navBar.prevBtn and Theme.StyleButton then Theme:StyleButton(f.navBar.prevBtn, "default") end
        if f.navBar.nextBtn and Theme.StyleButton then Theme:StyleButton(f.navBar.nextBtn, "default") end
        if type(f.navBar.numBtns) == "table" and Theme.StyleButton then
            for _, nb in ipairs(f.navBar.numBtns) do
                if nb then
                    local isAct = (nb._alertIdx ~= nil and nb._alertIdx == self.activeIndex)
                    Theme:StyleButton(nb, isAct and "primary" or "default")
                    if Theme.SetButtonActive then
                        Theme:SetButtonActive(nb, isAct, isAct and "primary" or "default")
                    end
                end
            end
        end
        if f.navBar.countFs then f.navBar.countFs:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3]) end
    end
    if f.helpBtn and f.helpBtn.RefreshTheme then
        f.helpBtn:RefreshTheme()
    end
    if f.muteBtn and f.muteBtn.RefreshTheme then
        f.muteBtn:RefreshTheme()
    end
    if f.closeBtn and Theme.StyleButton then
        Theme:StyleButton(f.closeBtn, "default")
    end
end

local function OpenUtilityMuteDialog(item)
    if not (Theme and Theme.OpenMuteChoiceModal) then return end
    local settingKey = (item and item.isWellFed and "utilityWellFedAlertsEnabled")
        or (item and item.kind and CATEGORY_SETTING_KEY[item.kind])
        or nil
    local isBagSpaceWithJunk = item and item.kind == "BAG_SPACE"
        and (not ns.db or not ns.db.settings or ns.db.settings.utilityBagSpaceShowJunk ~= false)
    local opts = {
        title = L["Silence Utility Alerts"],
        message = L["Do you want to turn off only this alert or all Utility Alerts?"],
        onlyLabel = isBagSpaceWithJunk and L["Only Bag Space Alerts"] or L["Only This Alert Type"],
        onlyFn = settingKey and function()
            MuteCategorySetting(settingKey, "Alert Type Muted")
        end or nil,
        allLabel = L["Disable ALL Utility Alerts"],
        allFn = function()
            MuteCategorySetting("utilityAlertsEnabled", "Utility Alerts Pill")
        end,
        settingsTab = "radar",
        settingsSection = "utilityAlerts",
    }
    if isBagSpaceWithJunk then
        opts.extraLabel = L["Only Junk Suggestion"]
        opts.extraFn = function()
            MuteCategorySetting("utilityBagSpaceShowJunk", "Cheapest Junk Suggestion")
        end
    end
    Theme:OpenMuteChoiceModal(opts)
end

local function OpenPillContextMenu(anchorBtn, item)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(anchorBtn, function(_, root)
        root:CreateTitle(L["Utility Alerts Pill"])
        if item and item.id and ns.UtilityAlerts then
            root:CreateButton(L["Dismiss"], function()
                ns.UtilityAlerts:DismissAlert(item.id)
            end)
        end
        if ns.UtilityAlerts and ns.UtilityAlerts.GetReadyCraftCount and ns.UtilityAlerts:GetReadyCraftCount() >= 2 then
            root:CreateButton(L["Dismiss All Ready Crafts"], function()
                ns.UtilityAlerts:DismissAllCraftAlerts()
            end)
        end
        root:CreateButton(L["Mute Alerts..."], function()
            OpenUtilityMuteDialog(item)
        end)
        root:CreateDivider()
        root:CreateButton(L["Reset Position"], function()
            if Theme and Theme.ResetWindowPosition then
                Theme:ResetWindowPosition("utility_alerts")
            end
            UtilityAlertsHUD:SyncAutoAnchor()
            if ns.NotificationToast and ns.NotificationToast.LayoutStack then
                ns.NotificationToast:LayoutStack()
            end
        end)
        root:CreateButton(L["Settings"], function()
            ns:RunAfterCombat("open_cfg_utility", function()
                if ns.Settings and ns.Settings.Open then
                    ns.Settings:Open("radar", "utilityAlerts")
                end
            end, L["Will finish right after combat ends."])
        end)
    end)
end

function UtilityAlertsHUD:BuildFrame()
    if self.frame then return self.frame end
    if IsInCombatNow() then
        self._pendingBuild = true
        return nil
    end

    local f = CreateFrame("Frame", "SocialCentralUtilityAlertsFrame", UIParent, "BackdropTemplate")
    f:SetSize(HUD_WIDTH, PILL_H)
    f:SetPoint("TOP", UIParent, "TOP", 0, -64)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(42)
    if f.SetClipsChildren then
        f:SetClipsChildren(true)
    end
    f:EnableMouse(true)

    local accentBar = f:CreateTexture(nil, "OVERLAY", nil, 3)
    accentBar:SetWidth(2.5)
    accentBar:SetPoint("TOPLEFT", f, "TOPLEFT", 5, -5)
    accentBar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 5, 5)
    accentBar:SetColorTexture(0.98, 0.72, 0.22, 1.0)
    f.accentBar = accentBar

    local navBar = BuildNavBar(f)
    f.navBar = navBar

    local pillBtn = CreateFrame("Button", nil, f)
    pillBtn:SetHeight(PILL_H - 6)
    pillBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 5, -3)
    pillBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -68, -3)
    pillBtn:RegisterForClicks("AnyUp")
    pillBtn:RegisterForDrag("LeftButton")

    local glow = pillBtn:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 1, 1, 0.06)

    local iconBox = CreateFrame("Frame", nil, pillBtn)
    iconBox:SetSize(28, 28)
    iconBox:SetPoint("LEFT", pillBtn, "LEFT", 6, 0)
    local iconTex = iconBox:CreateTexture(nil, "ARTWORK")
    iconTex:SetAllPoints()
    iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pillBtn.iconTex = iconTex

    local nameFs = pillBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    nameFs:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 8, 1)
    nameFs:SetPoint("TOPRIGHT", pillBtn, "TOPRIGHT", -4, 1)
    nameFs:SetJustifyH("LEFT")
    nameFs:SetWordWrap(false)
    pillBtn.nameFs = nameFs

    local subFs = pillBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subFs:SetPoint("BOTTOMLEFT", iconBox, "BOTTOMRIGHT", 8, -1)
    subFs:SetPoint("BOTTOMRIGHT", pillBtn, "BOTTOMRIGHT", -4, -1)
    subFs:SetJustifyH("LEFT")
    subFs:SetWordWrap(false)
    pillBtn.subFs = subFs

    pillBtn:EnableMouseWheel(true)
    pillBtn:SetScript("OnMouseWheel", function(_, delta)
        CycleAlert(delta > 0 and -1 or 1)
    end)
    pillBtn:SetScript("OnClick", function(_, mouseBtn)
        if f._scDragging then return end
        if f._scJustDraggedAt and GetTime and (GetTime() - f._scJustDraggedAt) < 0.25 then return end
        local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
        local item = alerts[UtilityAlertsHUD.activeIndex]
        if mouseBtn == "RightButton" then
            OpenPillContextMenu(pillBtn, item)
            return
        end
        UtilityAlertsHUD.drawerOpen = not UtilityAlertsHUD.drawerOpen
        UtilityAlertsHUD:NoteActivity(true)
        UtilityAlertsHUD:Refresh()
    end)
    pillBtn:HookScript("OnMouseDown", function(_, mouseBtn)
        if mouseBtn == "LeftButton" and f._scPrepareDrag then
            f._scPrepareDrag()
        end
    end)
    pillBtn:HookScript("OnDragStart", function()
        if f._scBeginDrag then f._scBeginDrag() end
    end)
    pillBtn:HookScript("OnDragStop", function()
        if f._scEndDrag then f._scEndDrag() end
    end)
    pillBtn:SetScript("OnEnter", function(selfBtn)
        local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
        local item = alerts[UtilityAlertsHUD.activeIndex]
        if item then
            local extras = nil
            if item.kind == "CRAFT_CD" then
                extras = {}
                for _, it in ipairs(alerts) do
                    if it.kind == "CRAFT_CD" and #extras < 6 then
                        extras[#extras + 1] = "· " .. tostring(it.title or "?") .. " — " .. tostring(it.charName or "")
                    end
                end
            elseif item.kind == "BAG_SPACE" and type(item.junkList) == "table" and #item.junkList > 0 then
                extras = { L["Cheapest gray junk items:"] }
                for _, jk in ipairs(item.junkList) do
                    if type(jk) == "table" then
                        local stStr = (jk.stackCount and jk.stackCount > 1) and (" x" .. tostring(jk.stackCount)) or ""
                        local vStr = (jk.totalValue ~= nil)
                            and ((jk.totalValue == 0) and L["0c"] or (Compat and Compat.FormatMoney and Compat.FormatMoney(jk.totalValue) or (tostring(jk.totalValue) .. "c")))
                            or "?"
                        local bLbl = (jk.bag == 0) and L["Backpack"] or string.format(L["Bag %d"], jk.bag or 0)
                        extras[#extras + 1] = "· " .. tostring(jk.name or "?") .. stStr .. " — " .. vStr .. " (" .. bLbl .. ", " .. string.format(L["Slot %d"], jk.slot or 0) .. ")"
                    end
                end
            end
            ShowTip(
                selfBtn,
                item.title,
                item.subText,
                L["Left-click: expand actions · Wheel: cycle · Drag: move · Right-click: options"],
                extras
            )
        end
    end)
    pillBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    f.pillBtn = pillBtn

    local closeBtn = Theme:CreateCloseButton(f, {
        size = 21,
        levelOffset = 50,
        hitInset = -4,
        onClick = function()
            if UtilityAlertsHUD.activeId and ns.UtilityAlerts then
                ns.UtilityAlerts:DismissAlert(UtilityAlertsHUD.activeId)
            end
        end,
    })
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    closeBtn:SetFrameLevel(math.max((f:GetFrameLevel() or 42) + 50, pillBtn:GetFrameLevel() + 50, navBar:GetFrameLevel() + 50))
    closeBtn:SetHitRectInsets(-4, -4, -4, -4)
    closeBtn:RegisterForClicks("AnyUp")
    f.closeBtn = closeBtn

    if Theme and Theme.CreateHelpButton then
        local helpBtn = Theme:CreateHelpButton(
            f,
            L["Utility Alerts Pill"],
            L["Alerts you about ready crafting cooldowns, expiring buffs (Cozy Sleeping Bag & Well Fed), temporary weapon enchants, low gear durability, almost-full bags, quest starters, and leftover quest items."],
            L["Left-click the pill to show quick actions (Use item out of combat, Open Alts, or Ignore quest item). Scroll wheel or numbers cycle multiple alerts; X snoozes the current alert."],
            19,
            { target = f }
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -3, 0)
        helpBtn:SetFrameLevel(closeBtn:GetFrameLevel())
        helpBtn:SetScript("OnClick", function()
            if GameTooltip then GameTooltip:Hide() end
            UtilityAlertsHUD:ShowTutorial(true)
        end)
        f.helpBtn = helpBtn
    end

    if Theme and Theme.CreateMuteButton then
        local muteBtn = Theme:CreateMuteButton(
            f,
            18,
            L["Silence Utility Alerts"],
            L["Choose whether to turn off only this alert (or junk suggestion) or all Utility Alerts."],
            function()
                if GameTooltip then GameTooltip:Hide() end
                local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
                OpenUtilityMuteDialog(alerts[UtilityAlertsHUD.activeIndex])
            end
        )
        muteBtn:SetPoint("RIGHT", f.helpBtn or closeBtn, "LEFT", -3, 0)
        muteBtn:SetFrameLevel(closeBtn:GetFrameLevel())
        f.muteBtn = muteBtn
    end

    local actionPanel = CreateFrame("Frame", nil, f, "BackdropTemplate")
    actionPanel:SetHeight(ACTION_H)
    actionPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -(PILL_H - 1))
    actionPanel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -(PILL_H - 1))

    local promptFs = actionPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    promptFs:SetPoint("TOPLEFT", 8, -4)
    promptFs:SetPoint("TOPRIGHT", -8, -4)
    promptFs:SetHeight(16)
    promptFs:SetJustifyH("LEFT")
    promptFs:SetWordWrap(false)
    actionPanel.promptFs = promptFs

    local primaryBtn = Theme:CreateButton(actionPanel, 130, 20, L["Open Alts"], "primary")
    primaryBtn:SetPoint("BOTTOMLEFT", 6, 4)
    primaryBtn:SetScript("OnClick", function()
        local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
        local item = alerts[UtilityAlertsHUD.activeIndex]
        if not item then return end
        if item.kind == "CRAFT_CD" then
            ns:NavigateToModule("alts")
            UtilityAlertsHUD.drawerOpen = false
            UtilityAlertsHUD:Refresh()
        elseif (item.kind == "QUEST_ITEM" or item.kind == "QUEST_STARTER") and item.itemID and ns.UtilityAlerts then
            UtilityAlertsHUD.drawerOpen = false
            ns.UtilityAlerts:IgnoreQuestItem(item.itemID)
        elseif item.kind == "BAG_SPACE" and item.junk and ns.UtilityAlerts and ns.UtilityAlerts.DiscardJunkItem then
            local jk = item.junk
            local stStr = (jk.stackCount and jk.stackCount > 1) and (" x" .. tostring(jk.stackCount)) or ""
            local vStr = (jk.totalValue ~= nil)
                and ((jk.totalValue == 0) and L["0c"] or (Compat and Compat.FormatMoney and Compat.FormatMoney(jk.totalValue) or (tostring(jk.totalValue) .. "c")))
                or "?"
            local bLbl = (jk.bag == 0) and L["Backpack"] or string.format(L["Bag %d"], jk.bag or 0)
            local msg = string.format(L["Permanently discard %s (%s) from %s, %s?"], tostring(jk.name or "?") .. stStr, vStr, bLbl, string.format(L["Slot %d"], jk.slot or 0))
            UtilityAlertsHUD.drawerOpen = false
            UtilityAlertsHUD:Refresh()
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Discard Junk Item?"],
                    message = msg,
                    confirmText = L["Discard"],
                    confirmVariant = "danger",
                    onConfirm = function()
                        ns.UtilityAlerts:DiscardJunkItem(jk)
                    end,
                })
            end
        end
    end)
    actionPanel.primaryBtn = primaryBtn

    local secureUseBtn = CreateFrame("Button", "SocialCentralUtilityUseItemBtn", actionPanel, "SecureActionButtonTemplate,BackdropTemplate")
    secureUseBtn:SetSize(130, 20)
    secureUseBtn:SetPoint("BOTTOMLEFT", 6, 4)
    secureUseBtn:RegisterForClicks("AnyUp")
    secureUseBtn:SetAttribute("useOnKeyDown", false)
    secureUseBtn:SetAttribute("type", "item")
    secureUseBtn:SetAttribute("item", "item:211527")
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(secureUseBtn, "button", Theme:GetPalette())
    end
    local secGlow = secureUseBtn:CreateTexture(nil, "HIGHLIGHT")
    secGlow:SetAllPoints()
    secGlow:SetColorTexture(1, 0.85, 0.35, 0.16)
    local secTxt = secureUseBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    secTxt:SetPoint("CENTER", 0, 0)
    secTxt:SetText(L["Use Item"])
    secureUseBtn.textFs = secTxt
    secureUseBtn:SetScript("PostClick", function(_, _, down)
        if not down then
            UtilityAlertsHUD.drawerOpen = false
            UtilityAlertsHUD:NoteActivity(false)
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if not IsInCombatNow() then
                        UtilityAlertsHUD:Refresh()
                    end
                end)
            end
        end
    end)
    secureUseBtn:SetScript("OnEnter", function(selfBtn)
        local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
        local item = alerts[UtilityAlertsHUD.activeIndex]
        if item and item.itemName then
            ShowTip(selfBtn, item.itemName, L["Click to use directly from your bags (out of combat only)."])
        end
    end)
    secureUseBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    secureUseBtn:Hide()
    actionPanel.secureUseBtn = secureUseBtn

    local combatLockedBtn = Theme:CreateButton(actionPanel, 130, 20, L["After combat"], "default")
    combatLockedBtn:SetPoint("BOTTOMLEFT", 6, 4)
    combatLockedBtn:Disable()
    combatLockedBtn:Hide()
    actionPanel.combatLockedBtn = combatLockedBtn

    local secondaryBtn = Theme:CreateButton(actionPanel, 98, 20, L["Dismiss"], "default")
    secondaryBtn:SetPoint("BOTTOMRIGHT", -6, 4)
    secondaryBtn:SetScript("OnClick", function()
        if UtilityAlertsHUD.activeId and ns.UtilityAlerts then
            UtilityAlertsHUD.drawerOpen = false
            ns.UtilityAlerts:DismissAlert(UtilityAlertsHUD.activeId)
        end
    end)
    actionPanel.secondaryBtn = secondaryBtn

    actionPanel:Hide()
    f.actionPanel = actionPanel

    Theme:MakeMovable(f, {
        key = "utility_alerts",
        anchor = "AUTO_VERTICAL",
        combatLock = true,
        locked = function()
            return ns.db and ns.db.settings and ns.db.settings.utilityAlertsLockHUD == true
        end,
        handles = { f, navBar, actionPanel },
        onStop = function(win)
            if Theme and Theme.SyncVerticalAutoAnchor then
                Theme:SyncVerticalAutoAnchor(win, "utility_alerts")
            end
            if ns.NotificationToast and ns.NotificationToast.LayoutStack then
                ns.NotificationToast:LayoutStack()
            end
        end,
        onReset = function()
            UtilityAlertsHUD:SyncAutoAnchor()
            if ns.NotificationToast and ns.NotificationToast.LayoutStack then
                ns.NotificationToast:LayoutStack()
            end
        end,
    })

    BindHoverWake({
        f, pillBtn, navBar, actionPanel, closeBtn, f.helpBtn, f.muteBtn,
        navBar.prevBtn, navBar.nextBtn, primaryBtn, secondaryBtn, secureUseBtn, combatLockedBtn,
    })
    BindHoverWake(navBar.numBtns)

    f:HookScript("OnShow", function()
        UtilityAlertsHUD._fadeAlpha = 1.0
        UtilityAlertsHUD._fadeTarget = 1.0
        UtilityAlertsHUD._fadePhase = "opaque"
        ApplyHudAlpha(UtilityAlertsHUD, 1.0)
        UtilityAlertsHUD:NoteActivity(false)
        EnsureCountdownTicker(UtilityAlertsHUD)
        if ns.NotificationToast and ns.NotificationToast.LayoutStack then
            ns.NotificationToast:LayoutStack()
        end
    end)

    f:HookScript("OnHide", function()
        CancelFadeWake(UtilityAlertsHUD)
        AttachFadeOnUpdate(UtilityAlertsHUD, false)
        StopCountdownTicker(UtilityAlertsHUD)
        if ns.NotificationToast and ns.NotificationToast.LayoutStack then
            ns.NotificationToast:LayoutStack()
        end
    end)

    f:Hide()
    self.frame = f
    self:ApplyTheme()
    return f
end

local function SyncSecureUseButton(ap, item, showDrawer)
    local secBtn = ap and ap.secureUseBtn
    if not secBtn then return end
    if IsInCombatNow() then
        UtilityAlertsHUD._pendingSecureSync = true
        return
    end
    UtilityAlertsHUD._pendingSecureSync = false
    if showDrawer and item and item.kind == "BUFF_EXPIRING" and (not item.isWellFed) and item.itemID then
        secBtn:SetAttribute("type", "item")
        secBtn:SetAttribute("item", "item:" .. tostring(item.itemID))
        if secBtn.textFs then
            secBtn.textFs:SetText(string.format(L["Use %s"], item.itemName or L["Item"]))
        end
        local w = 165
        if secBtn.textFs and secBtn.textFs.GetStringWidth then
            w = math.max(118, math.min(188, math.ceil(secBtn.textFs:GetStringWidth() + 24)))
        end
        secBtn:SetWidth(w)
        if Theme and Theme.ApplyBackdrop then
            Theme:ApplyBackdrop(secBtn, "button", Theme:GetPalette())
        end
        secBtn:Show()
    else
        secBtn:Hide()
    end
end

function UtilityAlertsHUD:Refresh()
    local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
    if #alerts == 0 then
        self.activeId = nil
        self.activeIndex = 1
        self.drawerOpen = false
        if self.frame then
            if IsInCombatNow() and self.frame.actionPanel and self.frame.actionPanel.secureUseBtn and self.frame.actionPanel.secureUseBtn:IsShown() then
                ApplyHudAlpha(self, 0.0)
                self._pendingSecureSync = true
            else
                if self.frame.actionPanel and self.frame.actionPanel.secureUseBtn and not IsInCombatNow() then
                    self.frame.actionPanel.secureUseBtn:Hide()
                end
                self.frame:Hide()
            end
        end
        return
    end

    if IsInCombatNow() and ShouldHideInCombat() then
        self._hiddenForCombat = true
        self._pendingBuild = true
        if self.frame and self.frame:IsShown() then
            local secS = (self.frame.actionPanel and self.frame.actionPanel.secureUseBtn and self.frame.actionPanel.secureUseBtn:IsShown()) == true
            ApplyHudAlpha(self, 0.0)
            if not secS then
                self.frame:Hide()
            else
                self._pendingSecureSync = true
            end
        end
        return
    end
    self._hiddenForCombat = nil

    local f = self:BuildFrame()
    if not f then return end

    local resolvedIdx = nil
    if self.activeId then
        for i, it in ipairs(alerts) do
            if it.id == self.activeId then
                resolvedIdx = i
                break
            end
        end
    end
    self.activeIndex = resolvedIdx or math.max(1, math.min(self.activeIndex or 1, #alerts))
    local item = alerts[self.activeIndex]
    self.activeId = item.id

    local showNav = (#alerts > 1)
    local topY = showNav and (NAV_H + 3) or 3
    if showNav then
        f.navBar:Show()
        f.navBar.countFs:SetText(string.format("%d/%d", self.activeIndex, #alerts))
        local startIdx = math.max(1, math.min(self.activeIndex - 2, math.max(1, #alerts - MAX_NAV_NUMS + 1)))
        for i = 1, MAX_NAV_NUMS do
            local btn = f.navBar.numBtns[i]
            local idx = startIdx + i - 1
            if idx <= #alerts then
                btn._alertIdx = idx
                Theme:SetButtonText(btn, tostring(idx))
                local isAct = (idx == self.activeIndex)
                Theme:StyleButton(btn, isAct and "primary" or "default")
                Theme:SetButtonActive(btn, isAct, isAct and "primary" or "default")
                btn:Show()
            else
                btn._alertIdx = nil
                btn:Hide()
            end
        end
        local lastVis = f.navBar.numBtns[math.min(MAX_NAV_NUMS, #alerts)]
        if lastVis then
            f.navBar.nextBtn:ClearAllPoints()
            f.navBar.nextBtn:SetPoint("LEFT", lastVis, "RIGHT", 2, 0)
        end
    else
        f.navBar:Hide()
    end

    f.pillBtn:ClearAllPoints()
    f.pillBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 5, -topY)
    f.pillBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -68, -topY)

    local rgb = item.color or { 0.98, 0.72, 0.22 }
    f.accentBar:SetColorTexture(rgb[1], rgb[2], rgb[3], 1.0)
    f.pillBtn.iconTex:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.pillBtn.nameFs:SetText(item.title or "?")
    f.pillBtn.subFs:SetText(item.subText or "")

    local ap = f.actionPanel
    local baseH = topY + PILL_H - 1
    local inCombat = IsInCombatNow()
    local secShown = (ap and ap.secureUseBtn and ap.secureUseBtn:IsShown()) == true
    if inCombat and ap and ap.secureUseBtn then
        self._pendingSecureSync = true
    end
    if self.drawerOpen then
        if not inCombat then
            ap:ClearAllPoints()
            ap:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -baseH)
            ap:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -baseH)
        end
        if item.kind == "BUFF_EXPIRING" and not item.isWellFed then
            ap.promptFs:SetText(L["Found in your bags. Refresh before it runs out:"])
            if not (inCombat and secShown) then
                ap.primaryBtn:Hide()
                if inCombat then
                    ap.combatLockedBtn:Show()
                else
                    ap.combatLockedBtn:Hide()
                    SyncSecureUseButton(ap, item, true)
                end
            end
        elseif item.kind == "BUFF_EXPIRING" and item.isWellFed then
            if not (inCombat and secShown) then
                ap.combatLockedBtn:Hide()
                SyncSecureUseButton(ap, nil, false)
                ap.primaryBtn:Hide()
            end
            ap.promptFs:SetText(L["Eat cooked food to refresh your Well Fed bonus."])
        elseif item.kind == "WEAPON_ENCHANT" then
            if not (inCombat and secShown) then
                ap.combatLockedBtn:Hide()
                SyncSecureUseButton(ap, nil, false)
                ap.primaryBtn:Hide()
            end
            ap.promptFs:SetText(L["Reapply oil, sharpening stone, poison, or imbue."])
        elseif item.kind == "CRAFT_CD" then
            if not (inCombat and secShown) then
                ap.combatLockedBtn:Hide()
                SyncSecureUseButton(ap, nil, false)
                Theme:StyleButton(ap.primaryBtn, "primary")
                Theme:SetButtonText(ap.primaryBtn, L["Open Alts"])
                if Theme.AutoFitButton then Theme:AutoFitButton(ap.primaryBtn, 108, 16, 172) end
                ap.primaryBtn:Show()
            end
            ap.promptFs:SetText(L["Open My Alts (C) to review profession cooldowns:"])
        elseif item.kind == "QUEST_STARTER" then
            if not (inCombat and secShown) then
                ap.combatLockedBtn:Hide()
                SyncSecureUseButton(ap, nil, false)
                Theme:StyleButton(ap.primaryBtn, "primary")
                Theme:SetButtonText(ap.primaryBtn, L["Ignore Item"])
                if Theme.AutoFitButton then Theme:AutoFitButton(ap.primaryBtn, 108, 16, 172) end
                ap.primaryBtn:Show()
            end
            ap.promptFs:SetText(L["Click this item in your bags to accept its quest:"])
        elseif item.kind == "QUEST_ITEM" then
            if not (inCombat and secShown) then
                ap.combatLockedBtn:Hide()
                SyncSecureUseButton(ap, nil, false)
                Theme:StyleButton(ap.primaryBtn, "primary")
                Theme:SetButtonText(ap.primaryBtn, L["Ignore Item"])
                if Theme.AutoFitButton then Theme:AutoFitButton(ap.primaryBtn, 108, 16, 172) end
                ap.primaryBtn:Show()
            end
            ap.promptFs:SetText(L["Never auto-deleted. Ignore to silence this item:"])
        elseif item.kind == "DURABILITY" then
            if not (inCombat and secShown) then
                ap.combatLockedBtn:Hide()
                SyncSecureUseButton(ap, nil, false)
                ap.primaryBtn:Hide()
            end
            ap.promptFs:SetText(L["Repair your equipped gear before the next pull."])
        else
            if item.junk then
                local jk = item.junk
                local stStr = (jk.stackCount and jk.stackCount > 1) and (" x" .. tostring(jk.stackCount)) or ""
                local vStr = (jk.totalValue ~= nil)
                    and ((jk.totalValue == 0) and L["0c"] or (Compat and Compat.FormatMoney and Compat.FormatMoney(jk.totalValue) or (tostring(jk.totalValue) .. "c")))
                    or "?"
                local bLbl = (jk.bag == 0) and L["Backpack"] or string.format(L["Bag %d"], jk.bag or 0)
                ap.promptFs:SetText(string.format("%s%s · %s · %s, %s", tostring(jk.name or "?"), stStr, vStr, bLbl, string.format(L["Slot %d"], jk.slot or 0)))
                if not (inCombat and secShown) then
                    SyncSecureUseButton(ap, nil, false)
                    if inCombat then
                        ap.primaryBtn:Hide()
                        ap.combatLockedBtn:Show()
                    else
                        ap.combatLockedBtn:Hide()
                        Theme:StyleButton(ap.primaryBtn, "danger")
                        Theme:SetButtonText(ap.primaryBtn, L["Discard Junk"])
                        if Theme.AutoFitButton then Theme:AutoFitButton(ap.primaryBtn, 108, 16, 172) end
                        ap.primaryBtn:Show()
                    end
                end
            else
                if not (inCombat and secShown) then
                    ap.combatLockedBtn:Hide()
                    SyncSecureUseButton(ap, nil, false)
                    ap.primaryBtn:Hide()
                end
                ap.promptFs:SetText(L["Free bag space so you do not miss incoming loot."])
            end
        end
        if not (inCombat and secShown) then
            ap:Show()
        end
        if Theme and Theme.AutoFitButton then
            if ap.secondaryBtn then Theme:AutoFitButton(ap.secondaryBtn, 86, 14, 112) end
            if ap.combatLockedBtn and ap.combatLockedBtn:IsShown() then
                Theme:AutoFitButton(ap.combatLockedBtn, 108, 16, 160)
            end
        end
        if not inCombat then
            f:SetHeight(baseH + ACTION_H + 3)
        end
    else
        if not (inCombat and secShown) then
            ap.combatLockedBtn:Hide()
            SyncSecureUseButton(ap, nil, false)
            ap:Hide()
        end
        if not inCombat then
            f:SetHeight(baseH + 3)
        end
    end

    self:SyncAutoAnchor()
    if not f:IsShown() then
        if not inCombat then
            f:Show()
        else
            self._pendingBuild = true
        end
    end
    self:NoteActivity(true)
    EnsureCountdownTicker(self)
    self:MaybeShowFirstTimeChromie(item)
end

function UtilityAlertsHUD:Init()
    ns.RegisterEvent(self, "PLAYER_REGEN_DISABLED", function()
        local f = self.frame
        if not f or (InCombatLockdown and InCombatLockdown()) then return end
        local ap = f.actionPanel
        local shrunk = false
        if ap and ap.secureUseBtn and ap.secureUseBtn:IsShown() then
            ap.secureUseBtn:Hide()
            self.drawerOpen = false
            ap:Hide()
            local alerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
            local topY = (#alerts > 1) and (NAV_H + 3) or 3
            f:SetHeight(topY + PILL_H + 2)
            shrunk = true
        end
        if ShouldHideInCombat() and f:IsShown() then
            self._hiddenForCombat = true
            self._pendingBuild = true
            CancelFadeWake(self)
            AttachFadeOnUpdate(self, false)
            f:Hide()
            shrunk = true
        end
        if shrunk and ns.NotificationToast and ns.NotificationToast.LayoutStack then
            ns.NotificationToast:LayoutStack()
        end
    end)

    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        if self._hiddenForCombat or self._pendingBuild or self._pendingSecureSync then
            self._hiddenForCombat = nil
            self._pendingBuild = false
            self:Refresh()
        end
    end)

    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            self:ApplyTheme()
        end)
    end
end

ns.UtilityAlertsHUD = UtilityAlertsHUD
table.insert(ns.modules, UtilityAlertsHUD)
