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

local BAG_ARROW_TEX = "Interface\\AddOns\\SocialCentral\\Media\\arrow"
local BAG_CHECK_TEX = "Interface\\Buttons\\UI-CheckBox-Check"
local BAG_CROSS_TEX = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local BAG_HINT_COLORS = {
    starter = { 0.22, 0.78, 1.00 },
    completed = { 0.98, 0.62, 0.18 },
    abandoned = { 0.96, 0.34, 0.30 },
    craft_ready = { 0.28, 0.88, 0.56 },
}
local _hookedBagFrames = setmetatable({}, { __mode = "k" })
local _bagSlotOverlays = {}
local _backpackBadge = nil
local _bagHintChip = nil
local _bagTooltipHooked = false

local BuffGlow = {
    overlays = {},
    hookedFrames = setmetatable({}, { __mode = "k" }),
    hookedGlobals = {},
    refreshQueued = false,
    tickTimer = nil,
    activeCount = 0,
    firstOverlay = nil,
    firstEntry = nil,
    alertFirstShownAt = {},
    alertAutoHidden = {},
    WHITE_TEX = "Interface\\Buttons\\WHITE8X8",
    GLOW_TEX = "Interface\\AddOns\\SocialCentral\\Media\\toast-glow",
    WARN_RGB = { 1.00, 0.72, 0.08 },
    WARN_RIM = { 1.00, 0.96, 0.66 },
    URGENT_RGB = { 1.00, 0.20, 0.10 },
    URGENT_RIM = { 1.00, 0.88, 0.78 },
    ALERT_LEAD_SEC = 120,
}

local function GetBuffAlertBoxDurationSec()
    local s = ns.db and ns.db.settings
    local raw = s and tonumber(s.utilityBuffAlertBoxDurationSec)
    if raw == nil then return 10 end
    if raw <= 0 then return 0 end
    return math.min(120, math.floor(raw + 0.5))
end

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
    ELIXIR_EXPIRING = "utilityElixirAlertsEnabled",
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
        if not selfObj._fadeOnUpdateFn then
            selfObj._fadeOnUpdateFn = function(_, dt)
                StepFade(selfObj, dt, false)
            end
        end
        AttachFadeOnUpdate(selfObj, true, selfObj._fadeOnUpdateFn)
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
                text = L["This compact Radar-style pill alerts you about ready crafting cooldowns. Expiring buffs, weapon enchants, low durability, full bags, unspent talents, off tracking, and bag quest/craft items highlight directly on their icons by default — optional pill mirrors live in Settings."],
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
                text = L["This compact Radar-style pill alerts you about ready crafting cooldowns. Expiring buffs, weapon enchants, low durability, full bags, unspent talents, off tracking, and bag quest/craft items highlight directly on their icons by default — optional pill mirrors live in Settings."],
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
            onDisplay = function()
                MarkTutorialShown("utilityAlertsTutorialShown")
                if firstCatFlag then
                    MarkTutorialShown(firstCatFlag)
                end
            end,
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
    local catKind = alertItem.kind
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
            if IsTutorialShown(catKey)
                or not (selfObj.frame and selfObj.frame:IsShown())
                or (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
            then
                return false
            end
            local curAlerts = ns.UtilityAlerts and ns.UtilityAlerts:GetAlerts() or {}
            for _, it in ipairs(curAlerts) do
                if it.kind == catKind then
                    return true
                end
            end
            return false
        end,
        steps = {
            {
                title = L[catTitleKey],
                text = L[info.textKey],
                target = function() return selfObj.frame and selfObj.frame.pillBtn or selfObj.frame end,
            },
        },
        onDisplay = function()
            MarkTutorialShown(catKey)
        end,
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

local function IsBagObjSafe(obj)
    if obj == nil then return false end
    if Safe.IsSecret(obj) then return false end
    if Safe.MethodBool(obj, "IsForbidden") then return false end
    return true
end

local function ShouldShowBagHints()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and (s.utilityAlertsEnabled == false or s.utilityBagQuestHintsEnabled == false) then
        return false
    end
    if s and s.utilityQuestStarterAlertsEnabled == false and s.utilityQuestItemAlertsEnabled == false then
        return false
    end
    return true
end

local function NotifyBagHintChange(msgKey)
    local cfgLink = (ns.BuildSettingsLink and ns:BuildSettingsLink("radar", "utilityAlerts", L["Settings"])) or L["Settings"]
    if ns.Print then
        ns:Print("%s %s", L[msgKey], cfgLink)
    end
end

local function HideAllBagOverlays()
    for i = 1, #_bagSlotOverlays do
        local ov = _bagSlotOverlays[i]
        if ov then
            if ov._arrowAg and ov._arrowAg.Stop then pcall(ov._arrowAg.Stop, ov._arrowAg) end
            ov:Hide()
            ov:ClearAllPoints()
        end
    end
    if _backpackBadge then
        if _backpackBadge._pulseAg and _backpackBadge._pulseAg.Stop then
            pcall(_backpackBadge._pulseAg.Stop, _backpackBadge._pulseAg)
        end
        _backpackBadge:Hide()
    end
    if _bagHintChip then
        _bagHintChip:Hide()
    end
    if Theme and Theme.DismissNpcGuideSilently then
        Theme:DismissNpcGuideSilently("bag_quest_hints_intro")
    end
end

local function CollectBlizzardBagFrames()
    local list = {}
    local seen = {}
    local function Add(fr)
        if not IsBagObjSafe(fr) or seen[fr] then return end
        seen[fr] = true
        list[#list + 1] = fr
    end
    Add(_G.ContainerFrameCombinedBags)
    local container = _G.ContainerFrameContainer
    if IsBagObjSafe(container) and type(container.ContainerFrames) == "table" then
        for _, fr in ipairs(container.ContainerFrames) do
            Add(fr)
        end
    end
    for i = 1, 6 do
        Add(_G["ContainerFrame" .. tostring(i)])
    end
    return list
end

local function AcquireBagSlotOverlay(idx)
    local ov = _bagSlotOverlays[idx]
    if ov then return ov end

    ov = CreateFrame("Frame", nil, UIParent)
    ov:EnableMouse(false)
    if ov.SetIgnoreParentAlpha then
        ov:SetIgnoreParentAlpha(false)
    end

    local bTop = ov:CreateTexture(nil, "OVERLAY", nil, 4)
    bTop:SetTexture("Interface\\Buttons\\WHITE8X8")
    bTop:SetHeight(2)
    bTop:SetPoint("TOPLEFT", ov, "TOPLEFT", 1, -1)
    bTop:SetPoint("TOPRIGHT", ov, "TOPRIGHT", -1, -1)
    ov.bTop = bTop

    local bBot = ov:CreateTexture(nil, "OVERLAY", nil, 4)
    bBot:SetTexture("Interface\\Buttons\\WHITE8X8")
    bBot:SetHeight(2)
    bBot:SetPoint("BOTTOMLEFT", ov, "BOTTOMLEFT", 1, 1)
    bBot:SetPoint("BOTTOMRIGHT", ov, "BOTTOMRIGHT", -1, 1)
    ov.bBot = bBot

    local bLeft = ov:CreateTexture(nil, "OVERLAY", nil, 4)
    bLeft:SetTexture("Interface\\Buttons\\WHITE8X8")
    bLeft:SetWidth(2)
    bLeft:SetPoint("TOPLEFT", ov, "TOPLEFT", 1, -1)
    bLeft:SetPoint("BOTTOMLEFT", ov, "BOTTOMLEFT", 1, 1)
    ov.bLeft = bLeft

    local bRight = ov:CreateTexture(nil, "OVERLAY", nil, 4)
    bRight:SetTexture("Interface\\Buttons\\WHITE8X8")
    bRight:SetWidth(2)
    bRight:SetPoint("TOPRIGHT", ov, "TOPRIGHT", -1, -1)
    bRight:SetPoint("BOTTOMRIGHT", ov, "BOTTOMRIGHT", -1, 1)
    ov.bRight = bRight

    local badge = CreateFrame("Frame", nil, ov)
    badge:EnableMouse(false)
    badge:SetSize(14, 14)
    badge:SetPoint("TOPLEFT", ov, "TOPLEFT", -1, 1)
    local badgeRim = badge:CreateTexture(nil, "OVERLAY", nil, 5)
    badgeRim:SetTexture("Interface\\Buttons\\WHITE8X8")
    badgeRim:SetAllPoints(badge)
    badge.rim = badgeRim
    local badgeFill = badge:CreateTexture(nil, "OVERLAY", nil, 6)
    badgeFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    badgeFill:SetPoint("TOPLEFT", badge, "TOPLEFT", 1, -1)
    badgeFill:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", -1, 1)
    badgeFill:SetVertexColor(0.06, 0.06, 0.08, 0.94)
    local badgeTxt = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    badgeTxt:SetPoint("CENTER", badge, "CENTER", 0.5, 0)
    badgeTxt:SetText("!")
    badge.txt = badgeTxt
    local badgeIcon = badge:CreateTexture(nil, "OVERLAY", nil, 7)
    badgeIcon:SetSize(12, 12)
    badgeIcon:SetPoint("CENTER", badge, "CENTER", 0, 0)
    badgeIcon:Hide()
    badge.icon = badgeIcon
    ov.badge = badge

    local arrow = ov:CreateTexture(nil, "OVERLAY", nil, 7)
    arrow:SetSize(10, 10)
    arrow:SetPoint("BOTTOM", ov, "TOP", 0, -2)
    arrow:SetTexture(BAG_ARROW_TEX)
    arrow:SetDesaturated(true)
    arrow:SetRotation(math.pi)
    if arrow.CreateAnimationGroup then
        local okAg, ag = pcall(arrow.CreateAnimationGroup, arrow)
        if okAg and ag then
            pcall(ag.SetLooping, ag, "BOUNCE")
            local okT, tr = pcall(ag.CreateAnimation, ag, "Translation")
            if okT and tr then
                if tr.SetOffset then tr:SetOffset(0, 2) end
                if tr.SetDuration then tr:SetDuration(0.65) end
                if tr.SetSmoothing then tr:SetSmoothing("IN_OUT") end
            end
            ov._arrowAg = ag
        end
    end
    ov.arrow = arrow

    ov:Hide()
    _bagSlotOverlays[idx] = ov
    return ov
end

local function StyleBagSlotOverlay(ov, status)
    local rgb = BAG_HINT_COLORS[status] or BAG_HINT_COLORS.completed
    ov.bTop:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.95)
    ov.bBot:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.95)
    ov.bLeft:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.95)
    ov.bRight:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.95)
    ov.badge.rim:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
    ov.arrow:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.98)
    if status == "starter" then
        ov.badge.icon:Hide()
        ov.badge.txt:SetText("!")
        ov.badge.txt:SetTextColor(rgb[1], rgb[2], rgb[3], 1.0)
        ov.badge.txt:Show()
    elseif status == "completed" or status == "craft_ready" then
        ov.badge.txt:Hide()
        ov.badge.icon:SetTexture(BAG_CHECK_TEX)
        ov.badge.icon:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
        ov.badge.icon:Show()
    else
        ov.badge.txt:Hide()
        ov.badge.icon:SetTexture(BAG_CROSS_TEX)
        ov.badge.icon:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
        ov.badge.icon:Show()
    end
end

local function EnsureBackpackBadge()
    if _backpackBadge then return _backpackBadge end
    local b = CreateFrame("Frame", "SocialCentralBackpackQuestBadge", UIParent)
    b:EnableMouse(false)
    b:SetSize(18, 16)
    local rim = b:CreateTexture(nil, "OVERLAY", nil, 4)
    rim:SetTexture("Interface\\Buttons\\WHITE8X8")
    rim:SetAllPoints(b)
    b.rim = rim
    local fill = b:CreateTexture(nil, "OVERLAY", nil, 5)
    fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    fill:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    fill:SetVertexColor(0.06, 0.06, 0.08, 0.95)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER", b, "CENTER", 0.5, 0)
    b.fs = fs
    if b.CreateAnimationGroup then
        local okAg, ag = pcall(b.CreateAnimationGroup, b)
        if okAg and ag then
            pcall(ag.SetLooping, ag, "BOUNCE")
            local okA, a = pcall(ag.CreateAnimation, ag, "Alpha")
            if okA and a then
                if a.SetFromAlpha then a:SetFromAlpha(0.78) end
                if a.SetToAlpha then a:SetToAlpha(1.0) end
                if a.SetDuration then a:SetDuration(1.1) end
                if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
            end
            b._pulseAg = ag
        end
    end
    b:Hide()
    _backpackBadge = b
    return b
end

local function OpenBagHintMenu(anchorBtn)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local hints = (ns.UtilityAlerts and ns.UtilityAlerts.GetBagQuestHints) and ns.UtilityAlerts:GetBagQuestHints() or nil
    local items = (hints and type(hints.list) == "table") and hints.list or {}
    MenuUtil.CreateContextMenu(anchorBtn, function(_, root)
        root:CreateTitle(L["Bag Quest Hints"])
        local maxShow = (#items <= 12) and #items or 10
        for i = 1, maxShow do
            local it = items[i]
            if it and it.itemID then
                local stTag = (it.status == "starter") and L["Starts a quest"]
                    or ((it.status == "completed") and L["Completed"] or L["Abandoned / failed"])
                local hex = (it.status == "starter") and "|cff38c7ff"
                    or ((it.status == "completed") and "|cfff99e2e" or "|cfff5574c")
                local shortNm = (Compat and Compat.TruncateUtf8) and Compat.TruncateUtf8(it.name or "?", 24) or tostring(it.name or "?")
                local lbl = string.format(L["Hide %s"], hex .. shortNm .. "|r") .. " |cff9da7b5(" .. stTag .. ")|r"
                root:CreateButton(lbl, function()
                    if ns.UtilityAlerts and ns.UtilityAlerts.IgnoreQuestItem then
                        ns.UtilityAlerts:IgnoreQuestItem(it.itemID)
                    end
                end)
            end
        end
        if #items > maxShow then
            root:CreateButton(L["Manage all items in Settings..."], function()
                ns:RunAfterCombat("open_cfg_utility", function()
                    if ns.Settings and ns.Settings.Open then
                        ns.Settings:Open("radar", "utilityAlerts")
                    end
                end, L["Will finish right after combat ends."])
            end)
        end
        root:CreateDivider()
        root:CreateCheckbox(
            L["Show quest-starting item hints"],
            function()
                return not ns.db or not ns.db.settings or ns.db.settings.utilityQuestStarterAlertsEnabled ~= false
            end,
            function()
                if ns.db and ns.db.settings then
                    local nextVal = (ns.db.settings.utilityQuestStarterAlertsEnabled == false)
                    ns.db.settings.utilityQuestStarterAlertsEnabled = nextVal
                    if ns.UtilityAlerts and ns.UtilityAlerts.RefreshNow then
                        ns.UtilityAlerts:RefreshNow(false)
                    end
                    if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                    if not nextVal then
                        NotifyBagHintChange("Quest-starting bag hints hidden.")
                    end
                end
            end
        )
        root:CreateCheckbox(
            L["Show leftover quest item hints"],
            function()
                return not ns.db or not ns.db.settings or ns.db.settings.utilityQuestItemAlertsEnabled ~= false
            end,
            function()
                if ns.db and ns.db.settings then
                    local nextVal = (ns.db.settings.utilityQuestItemAlertsEnabled == false)
                    ns.db.settings.utilityQuestItemAlertsEnabled = nextVal
                    if ns.UtilityAlerts and ns.UtilityAlerts.RefreshNow then
                        ns.UtilityAlerts:RefreshNow(false)
                    end
                    if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                    if not nextVal then
                        NotifyBagHintChange("Leftover quest bag hints hidden.")
                    end
                end
            end
        )
        root:CreateDivider()
        root:CreateButton(L["Hide ALL bag quest hints"], function()
            if ns.db and ns.db.settings then
                ns.db.settings.utilityBagQuestHintsEnabled = false
                if ns.UtilityAlerts and ns.UtilityAlerts.RefreshNow then
                    ns.UtilityAlerts:RefreshNow(false)
                end
                if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                NotifyBagHintChange("Bag quest hints hidden.")
            end
        end)
        local ignoredCnt = (ns.UtilityAlerts and ns.UtilityAlerts.GetIgnoredQuestItemsCount) and ns.UtilityAlerts:GetIgnoredQuestItemsCount() or 0
        if ignoredCnt > 0 then
            root:CreateButton(string.format(L["Restore hidden items (%d)"], ignoredCnt), function()
                local function DoReset()
                    if ns.UtilityAlerts and ns.UtilityAlerts.ResetIgnoredQuestItems then
                        ns.UtilityAlerts:ResetIgnoredQuestItems()
                    end
                end
                if ns.UI and ns.UI.OpenConfirmModal then
                    ns.UI:OpenConfirmModal({
                        title = L["Reset Ignored Quest Items"],
                        message = L["Clear your ignored quest-item and quest-starter list so all items can alert again?"],
                        confirmText = L["Reset"],
                        confirmVariant = "danger",
                        onConfirm = DoReset,
                    })
                else
                    DoReset()
                end
            end)
        end
        root:CreateButton(L["Settings"], function()
            ns:RunAfterCombat("open_cfg_utility", function()
                if ns.Settings and ns.Settings.Open then
                    ns.Settings:Open("radar", "utilityAlerts")
                end
            end, L["Will finish right after combat ends."])
        end)
    end)
end

local function ApplyBagHintChipTheme()
    local chip = _bagHintChip
    if not chip then return end
    local p = Theme and Theme.GetPalette and Theme:GetPalette()
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(chip, "window", p)
    end
    if chip.hideBtn and Theme and Theme.StyleButton then
        Theme:StyleButton(chip.hideBtn, "default")
    end
    if chip.helpBtn and chip.helpBtn.RefreshTheme then
        chip.helpBtn:RefreshTheme()
    end
    if chip.countFs and p and p.text then
        chip.countFs:SetTextColor(p.text[1], p.text[2], p.text[3])
    end
end

local function EnsureBagHintChip()
    if _bagHintChip then return _bagHintChip end
    local chip = CreateFrame("Frame", "SocialCentralBagHintChip", UIParent, "BackdropTemplate")
    chip:SetSize(160, 24)
    chip:SetClampedToScreen(true)
    chip:EnableMouse(true)

    local countFs = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    countFs:SetPoint("LEFT", chip, "LEFT", 8, 0)
    countFs:SetJustifyH("LEFT")
    countFs:SetWordWrap(false)
    chip.countFs = countFs

    local helpBtn = nil
    if Theme and Theme.CreateHelpButton then
        helpBtn = Theme:CreateHelpButton(
            chip,
            L["Bag Quest Hints"],
            L["Marks quest-starting items (!) and leftover/abandoned quest items directly on your bags (never auto-deletes)."],
            L["Click Hide to silence one item, a category, or all bag hints. Re-enable anytime in Options -> Radar & Map."],
            18,
            { target = chip }
        )
        helpBtn:SetPoint("RIGHT", chip, "RIGHT", -5, 0)
        chip.helpBtn = helpBtn
    end

    local hideBtn = Theme:CreateButton(chip, 58, 18, L["Hide"], "default")
    hideBtn:SetPoint("RIGHT", helpBtn or chip, helpBtn and "LEFT" or "RIGHT", helpBtn and -4 or -5, 0)
    hideBtn:SetScript("OnClick", function(selfBtn)
        if GameTooltip then GameTooltip:Hide() end
        OpenBagHintMenu(selfBtn)
    end)
    chip.hideBtn = hideBtn

    chip:Hide()
    _bagHintChip = chip
    ApplyBagHintChipTheme()
    return chip
end

local function EnsureBagFrameHooks()
    local frames = CollectBlizzardBagFrames()
    for _, fr in ipairs(frames) do
        if not _hookedBagFrames[fr] then
            _hookedBagFrames[fr] = true
            if type(fr.UpdateItems) == "function" then
                pcall(hooksecurefunc, fr, "UpdateItems", function()
                    if UtilityAlertsHUD and UtilityAlertsHUD.RefreshBagQuestHints then
                        UtilityAlertsHUD:RefreshBagQuestHints()
                    end
                end)
            end
            if fr.HookScript then
                pcall(fr.HookScript, fr, "OnShow", function()
                    if UtilityAlertsHUD and UtilityAlertsHUD.RefreshBagQuestHints then
                        UtilityAlertsHUD:RefreshBagQuestHints()
                    end
                end)
                pcall(fr.HookScript, fr, "OnHide", function()
                    if UtilityAlertsHUD and UtilityAlertsHUD.RefreshBagQuestHints then
                        UtilityAlertsHUD:RefreshBagQuestHints()
                    end
                end)
            end
        end
    end
end

local function AppendBagQuestTooltip(tooltip, data, isLegacyHook)
    if not tooltip or tooltip ~= _G.GameTooltip then return end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    local showQuest = ShouldShowBagHints()
    local hints = showQuest and (ns.UtilityAlerts and ns.UtilityAlerts.GetBagQuestHints) and ns.UtilityAlerts:GetBagQuestHints() or nil
    local hasHints = (hints ~= nil and (hints.total or 0) > 0)
    local readyCraft = (ns.UtilityAlerts and ns.UtilityAlerts.GetReadyCraftItemMap) and ns.UtilityAlerts:GetReadyCraftItemMap() or nil
    local hasReadyCraft = (readyCraft ~= nil and next(readyCraft) ~= nil)
    if (not hasHints) and (not hasReadyCraft) then return end
    local itemID = nil
    if type(data) == "table" and data.id then
        itemID = Safe.Number(data.id)
    end
    if (not itemID) and tooltip.GetItem then
        local okI, _, link = pcall(tooltip.GetItem, tooltip)
        if okI then
            local lnk = Safe.String(link)
            if lnk then
                itemID = tonumber(lnk:match("item:(%d+)"))
            end
        end
    end
    if not itemID or itemID <= 0 then return end
    local entry = hasHints and hints.byItemID and hints.byItemID[itemID] or nil
    if entry then
        if entry.status == "starter" then
            tooltip:AddLine("|cff38c7ff[SocialCentral]|r " .. L["Starts a quest (not accepted yet)."], 0.65, 0.90, 1.0, true)
        elseif entry.status == "completed" then
            tooltip:AddLine("|cfff99e2e[SocialCentral]|r " .. L["Quest completed — leftover item (review before deleting)."], 1.0, 0.85, 0.55, true)
        else
            tooltip:AddLine("|cfff5574c[SocialCentral]|r " .. L["Quest abandoned or failed — review before deleting."], 1.0, 0.65, 0.62, true)
        end
        tooltip:AddLine(L["Use Hide above your bag to hide this item, a category, or all hints."], 0.66, 0.72, 0.80, true)
    elseif hasReadyCraft and readyCraft[itemID] then
        tooltip:AddLine("|cff47e08f[SocialCentral]|r " .. L["Ready to use — cooldown finished."], 0.65, 0.96, 0.78, true)
    else
        return
    end
    if isLegacyHook then
        pcall(tooltip.Show, tooltip)
    end
end

local function InstallBagQuestTooltipHook()
    if _bagTooltipHooked then return end
    _bagTooltipHooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            AppendBagQuestTooltip(tooltip, data, false)
        end)
    elseif GameTooltip and GameTooltip.HookScript and GameTooltip:HasScript("OnTooltipSetItem") then
        GameTooltip:HookScript("OnTooltipSetItem", function(t)
            AppendBagQuestTooltip(t, nil, true)
        end)
    end
end

local function MaybeShowBagQuestHintsChromie(chipFrame)
    if IsTutorialShown("bagQuestHintsTutorialShown") then return end
    if not (Theme and (Theme.QueueNpcIntervention or Theme.ShowNpcGuide)) then return end
    if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then return end
    if not ShouldShowBagHints() then return end
    if not (chipFrame and chipFrame:IsShown()) then return end

    local spec = {
        key = "bag_quest_hints_intro",
        tutorialKey = "bagQuestHintsTutorialShown",
        title = L["Chromie — Quest Hints on Your Bags"],
        doneLabel = L["Got it, don't show again"],
        skipLabel = L["Hide all bag hints"],
        showSkipOnLast = true,
        defaultTarget = function() return chipFrame end,
        isAnchorVisible = function()
            return ShouldShowBagHints() and (chipFrame and chipFrame:IsShown()) == true
        end,
        isStillValid = function()
            if IsTutorialShown("bagQuestHintsTutorialShown")
                or not ShouldShowBagHints()
                or (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
                or not (chipFrame and chipFrame:IsShown())
            then
                return false
            end
            local h = (ns.UtilityAlerts and ns.UtilityAlerts.GetBagQuestHints) and ns.UtilityAlerts:GetBagQuestHints() or nil
            return (h and (h.total or 0) > 0) == true
        end,
        steps = {
            {
                title = L["Chromie — Quest Hints on Your Bags"],
                text = L["Cyan (!) marks items that start a quest (vanishing right when you accept); amber/red marks leftover or abandoned quest items. This tip shows only once per account — afterwards you will only see the clean bag markers! Click Hide above your bag anytime to silence one item, a category, or all hints."],
                target = function() return chipFrame end,
            },
        },
        onDisplay = function()
            MarkTutorialShown("bagQuestHintsTutorialShown")
        end,
        onSkip = function()
            MarkTutorialShown("bagQuestHintsTutorialShown")
            if ns.db and ns.db.settings then
                ns.db.settings.utilityBagQuestHintsEnabled = false
                if ns.UtilityAlerts and ns.UtilityAlerts.RefreshNow then
                    ns.UtilityAlerts:RefreshNow(false)
                end
                if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                NotifyBagHintChange("Bag quest hints hidden.")
            end
        end,
        onClose = function()
            MarkTutorialShown("bagQuestHintsTutorialShown")
        end,
    }
    if Theme.QueueNpcIntervention then
        if Theme:QueueNpcIntervention(spec) then
            MarkTutorialShown("bagQuestHintsTutorialShown")
        end
    elseif Theme:ShowNpcGuide(spec) then
        MarkTutorialShown("bagQuestHintsTutorialShown")
    end
end

function UtilityAlertsHUD:RefreshBagQuestHints()
    local hintsAllowed = ShouldShowBagHints()
    local hints = hintsAllowed and (ns.UtilityAlerts and ns.UtilityAlerts.GetBagQuestHints) and ns.UtilityAlerts:GetBagQuestHints() or nil
    local hasQuestHints = (hints ~= nil and (hints.total or 0) > 0)
    local readyCraft = (ns.UtilityAlerts and ns.UtilityAlerts.GetReadyCraftItemMap) and ns.UtilityAlerts:GetReadyCraftItemMap() or nil
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled()) then
        HideAllBagOverlays()
        return
    end
    local hasReadyCraft = (readyCraft ~= nil and next(readyCraft) ~= nil)
    if (not hasQuestHints) and (not hasReadyCraft) then
        HideAllBagOverlays()
        return
    end
    EnsureBagFrameHooks()

    -- 1. External corner badge on MainMenuBarBackpackButton (strictly for quest hints)
    local bp = _G.MainMenuBarBackpackButton
    if hasQuestHints and IsBagObjSafe(bp) and Safe.MethodBool(bp, "IsVisible") then
        local b = EnsureBackpackBadge()
        local rgb = (hints.starterCount > 0 and BAG_HINT_COLORS.starter)
            or (hints.abandonedCount > 0 and BAG_HINT_COLORS.abandoned)
            or BAG_HINT_COLORS.completed
        b.rim:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
        b.fs:SetTextColor(rgb[1], rgb[2], rgb[3], 1.0)
        b.fs:SetText((hints.total > 9) and "9+" or tostring(hints.total))
        local okS, st = pcall(bp.GetFrameStrata, bp)
        local bpStrata = (okS and Safe.String(st)) or "MEDIUM"
        local okL, lv = pcall(bp.GetFrameLevel, bp)
        local bpLvl = math.min(9900, ((okL and Safe.Number(lv)) or 10) + 12)
        if b._scStrata ~= bpStrata then
            b._scStrata = bpStrata
            b:SetFrameStrata(bpStrata)
        end
        if b._scLvl ~= bpLvl then
            b._scLvl = bpLvl
            b:SetFrameLevel(bpLvl)
        end
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", bp, "TOPRIGHT", 4, 4)
        b:Show()
        if b._pulseAg and b._pulseAg.IsPlaying and not b._pulseAg:IsPlaying() then
            pcall(b._pulseAg.Play, b._pulseAg)
        end
    elseif _backpackBadge then
        if _backpackBadge._pulseAg and _backpackBadge._pulseAg.Stop then
            pcall(_backpackBadge._pulseAg.Stop, _backpackBadge._pulseAg)
        end
        _backpackBadge:Hide()
    end

    -- 2. Non-blocking slot overlays on open Blizzard bag frames (Combined & Split)
    local usedIdx = 0
    local topBagFrame = nil
    local topBagTop = -1
    local frames = CollectBlizzardBagFrames()
    for _, fr in ipairs(frames) do
        if Safe.MethodBool(fr, "IsVisible") then
            local okT, fTop = pcall(fr.GetTop, fr)
            local topVal = (okT and Safe.Number(fTop)) or 0
            if (not topBagFrame) or topVal > topBagTop then
                topBagFrame = fr
                topBagTop = topVal
            end
            local btns = {}
            if type(fr.EnumerateValidItems) == "function" then
                local okE, iter, state, initVal = pcall(fr.EnumerateValidItems, fr)
                if okE and type(iter) == "function" then
                    for btn in iter, state, initVal do
                        btns[#btns + 1] = btn
                    end
                end
            else
                local okNm, fName = pcall(fr.GetName, fr)
                local nm = okNm and Safe.String(fName) or nil
                if nm and nm ~= "" then
                    for sIdx = 1, 36 do
                        local bObj = _G[nm .. "Item" .. tostring(sIdx)]
                        if bObj then btns[#btns + 1] = bObj end
                    end
                end
            end
            local okFid, fBagId = pcall(fr.GetID, fr)
            local fallbackBagId = okFid and Safe.Number(fBagId) or nil
            for _, btn in ipairs(btns) do
                if IsBagObjSafe(btn) and Safe.MethodBool(btn, "IsVisible") then
                    local bagID = nil
                    if type(btn.GetBagID) == "function" then
                        local okB, bVal = pcall(btn.GetBagID, btn)
                        if okB then bagID = Safe.Number(bVal) end
                    end
                    if bagID == nil then bagID = fallbackBagId end
                    local okSl, slVal = pcall(btn.GetID, btn)
                    local slotID = okSl and Safe.Number(slVal) or nil
                    if bagID and slotID and bagID >= 0 and bagID <= 4 and slotID >= 1 and C_Container and C_Container.GetContainerItemID then
                        local okId, rawId = pcall(C_Container.GetContainerItemID, bagID, slotID)
                        local itemID = okId and Safe.Number(rawId) or nil
                        local entry = (hasQuestHints and itemID and hints.byItemID) and hints.byItemID[itemID] or nil
                        local slotStatus = entry and entry.status or ((hasReadyCraft and itemID and readyCraft[itemID]) and "craft_ready" or nil)
                        if slotStatus then
                            usedIdx = usedIdx + 1
                            local ov = AcquireBagSlotOverlay(usedIdx)
                            StyleBagSlotOverlay(ov, slotStatus)
                            local okBs, bStrataRaw = pcall(btn.GetFrameStrata, btn)
                            local bStrata = (okBs and Safe.String(bStrataRaw)) or "HIGH"
                            local okBl, bLvlRaw = pcall(btn.GetFrameLevel, btn)
                            local bLvl = math.min(9900, ((okBl and Safe.Number(bLvlRaw)) or 12) + 12)
                            if ov._scStrata ~= bStrata then
                                ov._scStrata = bStrata
                                ov:SetFrameStrata(bStrata)
                            end
                            if ov._scLvl ~= bLvl then
                                ov._scLvl = bLvl
                                ov:SetFrameLevel(bLvl)
                            end
                            ov:ClearAllPoints()
                            ov:SetAllPoints(btn)
                            ov:Show()
                            if ov._arrowAg and ov._arrowAg.IsPlaying and not ov._arrowAg:IsPlaying() then
                                pcall(ov._arrowAg.Play, ov._arrowAg)
                            end
                        end
                    end
                end
            end
        end
    end
    for i = usedIdx + 1, #_bagSlotOverlays do
        local ov = _bagSlotOverlays[i]
        if ov then
            if ov._arrowAg and ov._arrowAg.Stop then pcall(ov._arrowAg.Stop, ov._arrowAg) end
            ov:Hide()
            ov:ClearAllPoints()
        end
    end

    -- 3. Compact Hide/Help chip above the topmost open bag window (only when quest hints exist)
    if hasQuestHints and topBagFrame then
        local chip = EnsureBagHintChip()
        local parts = {}
        if hints.starterCount > 0 then
            parts[#parts + 1] = "|cff38c7ff! " .. tostring(hints.starterCount) .. "|r"
        end
        local leftoverCnt = (hints.completedCount or 0) + (hints.abandonedCount or 0)
        if leftoverCnt > 0 then
            local hex = (hints.abandonedCount > 0) and "|cfff5574c" or "|cfff99e2e"
            local tex = (hints.abandonedCount > 0) and BAG_CROSS_TEX or BAG_CHECK_TEX
            parts[#parts + 1] = "|T" .. tex .. ":12:12:0:0|t " .. hex .. tostring(leftoverCnt) .. "|r"
        end
        chip.countFs:SetText(table.concat(parts, "  ·  "))
        if Theme and Theme.AutoFitButton and chip.hideBtn then
            Theme:AutoFitButton(chip.hideBtn, 52, 12, 92)
        end
        local textW = (chip.countFs.GetStringWidth and chip.countFs:GetStringWidth()) or 40
        local btnW = (chip.hideBtn and chip.hideBtn.GetWidth and chip.hideBtn:GetWidth()) or 58
        local helpW = chip.helpBtn and 22 or 0
        chip:SetWidth(math.max(122, math.ceil(textW + btnW + helpW + 24)))
        local okCs, cStrataRaw = pcall(topBagFrame.GetFrameStrata, topBagFrame)
        local cStrata = (okCs and Safe.String(cStrataRaw)) or "HIGH"
        local okCl, cLvlRaw = pcall(topBagFrame.GetFrameLevel, topBagFrame)
        local cLvl = math.min(9900, ((okCl and Safe.Number(cLvlRaw)) or 15) + 20)
        if chip._scStrata ~= cStrata then
            chip._scStrata = cStrata
            chip:SetFrameStrata(cStrata)
        end
        if chip._scLvl ~= cLvl then
            chip._scLvl = cLvl
            chip:SetFrameLevel(cLvl)
        end
        chip:ClearAllPoints()
        chip:SetPoint("BOTTOMRIGHT", topBagFrame, "TOPRIGHT", 0, 3)
        chip:Show()
        MaybeShowBagQuestHintsChromie(chip)
    elseif _bagHintChip then
        _bagHintChip:Hide()
        if Theme and Theme.DismissNpcGuideSilently then
            Theme:DismissNpcGuideSilently("bag_quest_hints_intro")
        end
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
            L["Alerts you about ready crafting cooldowns. Expiring buffs, weapon enchants, low durability, full bags, unspent talents, off tracking, and bag quest/craft items highlight directly on their icons by default (optional pill mirrors in Settings)."],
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
                    if not IsInCombatNow() and (not Compat or not Compat.IsAddonEnabled or Compat.IsAddonEnabled()) then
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
    if self.activeId ~= nil and resolvedIdx == nil then
        self.drawerOpen = false
        if IsInCombatNow() then
            self._pendingBuild = true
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

local function StopBuffGlowTicker()
    if BuffGlow.tickTimer and BuffGlow.tickTimer.Cancel then
        pcall(BuffGlow.tickTimer.Cancel, BuffGlow.tickTimer)
    end
    BuffGlow.tickTimer = nil
end

local function IsPlayerDeadOrGhostNow()
    if UnitIsDeadOrGhost and Safe.Bool(Safe.Call(UnitIsDeadOrGhost, "player")) == true then
        return true
    end
    if UnitIsDead and Safe.Bool(Safe.Call(UnitIsDead, "player")) == true then
        return true
    end
    if UnitIsGhost and Safe.Bool(Safe.Call(UnitIsGhost, "player")) == true then
        return true
    end
    return false
end

local function ShouldShowBuffGlows()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if IsPlayerDeadOrGhostNow() then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and (s.utilityAlertsEnabled == false or s.utilityBuffGlowEnabled == false) then
        return false
    end
    return true
end

local function LowerBuffName(raw)
    local str = Safe.String(raw)
    if not str or str == "" then return "" end
    if Compat and Compat.LowerUtf8 then
        return Compat.LowerUtf8(str)
    end
    return str:lower()
end

local function BuffTexturesMatch(a, b)
    if a == nil or b == nil then return false end
    local va = Safe.Value(a)
    local vb = Safe.Value(b)
    if va == nil or vb == nil then return false end
    if va == vb then return true end
    if type(va) == "string" and type(vb) == "string" then
        return va:lower():gsub("/", "\\") == vb:lower():gsub("/", "\\")
    end
    return false
end

local function StopOverlayAnims(ov)
    if not ov then return end
    if type(ov._allAnims) == "table" then
        for i = 1, #ov._allAnims do
            local ag = ov._allAnims[i]
            if ag and ag.Stop then pcall(ag.Stop, ag) end
        end
    end
    if ov.alertAg and ov.alertAg.Stop then
        pcall(ov.alertAg.Stop, ov.alertAg)
    end
end

local function HideAllBuffGlowOverlays()
    StopBuffGlowTicker()
    BuffGlow.activeCount = 0
    BuffGlow.firstOverlay = nil
    BuffGlow.firstEntry = nil
    wipe(BuffGlow.alertFirstShownAt)
    wipe(BuffGlow.alertAutoHidden)
    for i = 1, #BuffGlow.overlays do
        local ov = BuffGlow.overlays[i]
        if ov then
            StopOverlayAnims(ov)
            ov._entry = nil
            ov._targetRegion = nil
            ov._lastUrgent = nil
            ov._lastSpanW = nil
            ov._lastSpanH = nil
            ov._alertShown = nil
            ov._lastAlertSec = nil
            ov._lastAlertPillW = nil
            ov._lastAlertUrg = nil
            ov._lastAlertEntryId = nil
            ov._alertCloseHovered = nil
            if ov.alertCloseBg then ov.alertCloseBg:SetVertexColor(1, 0.35, 0.25, 0.0) end
            if ov.alertCloseBars then
                ov.alertCloseBars[1]:SetVertexColor(0.92, 0.86, 0.76, 0.88)
                ov.alertCloseBars[2]:SetVertexColor(0.92, 0.86, 0.76, 0.88)
            end
            if ov.alertFrame then
                ov.alertFrame:Hide()
                ov.alertFrame:ClearAllPoints()
            end
            ov:Hide()
            ov:ClearAllPoints()
        end
    end
    if Theme and Theme.DismissNpcGuideSilently then
        Theme:DismissNpcGuideSilently("utility_buff_glow_intro")
    end
end

local function FormatBuffShortTime(sec)
    local s = math.max(1, math.floor(tonumber(sec) or 0))
    if s >= 60 then
        local m = math.floor(s / 60)
        local r = s - (m * 60)
        if r > 0 then
            return string.format("%dm %02ds", m, r)
        end
        return string.format("%dm", m)
    end
    return string.format("%ds", s)
end

local function FormatBuffAlertLabel(entry, remSec, urgent)
    local shortName
    if entry and entry.isWeaponEnchant then
        shortName = (entry.invSlot == 17) and L["Off Hand"] or L["Main Hand"]
    else
        local rawName = (entry and entry.buffName) or L["Well Fed"]
        if type(rawName) ~= "string" or rawName == "" then
            rawName = L["Well Fed"]
        end
        if #rawName > 28 and Compat and Compat.TruncateUtf8 then
            shortName = Compat.TruncateUtf8(rawName, 26) .. "..."
        else
            shortName = rawName
        end
    end
    local hex = urgent and "|cffffb4a4" or "|cffffe68a"
    return shortName .. " · " .. hex .. FormatBuffShortTime(remSec) .. "|r"
end

local function FindBuffIconRegion(btn, btnName)
    if not IsBagObjSafe(btn) then return nil end
    local ico = btn.Icon or btn.icon
    if not ico and btnName and btnName ~= "" then
        ico = _G[btnName .. "Icon"]
    end
    if ico and IsBagObjSafe(ico) and ico.GetLeft then
        local okW, rw = pcall(ico.GetWidth, ico)
        local okH, rh = pcall(ico.GetHeight, ico)
        local w = okW and Safe.Number(rw) or 0
        local h = okH and Safe.Number(rh) or 0
        if w >= 12 and h >= 12 then
            return ico, w, h
        end
    end
    local okBw, bw = pcall(btn.GetWidth, btn)
    local okBh, bh = pcall(btn.GetHeight, btn)
    local fw = okBw and Safe.Number(bw) or 30
    local fh = okBh and Safe.Number(bh) or 30
    return btn, fw, math.min(fw, fh)
end

local function CollectBlizzardBuffButtons()
    local list = {}
    local seen = {}
    local collapseBtn = nil
    local bf = _G.BuffFrame
    if IsBagObjSafe(bf) then
        collapseBtn = bf.CollapseAndExpandButton
        if type(bf.auraFrames) == "table" then
            for _, fr in ipairs(bf.auraFrames) do
                if fr ~= collapseBtn and IsBagObjSafe(fr) and not seen[fr] then
                    seen[fr] = true
                    list[#list + 1] = fr
                end
            end
        end
        if type(bf.tempEnchantButtons) == "table" then
            for _, fr in ipairs(bf.tempEnchantButtons) do
                if IsBagObjSafe(fr) and not seen[fr] then
                    seen[fr] = true
                    list[#list + 1] = fr
                end
            end
        end
        local cont = bf.AuraContainer
        if IsBagObjSafe(cont) and type(cont.GetChildren) == "function" then
            local function AddKids(okK, ...)
                if not okK then return end
                local n = select("#", ...)
                for i = 1, n do
                    local ch = select(i, ...)
                    if ch ~= collapseBtn and IsBagObjSafe(ch) and not seen[ch] then
                        seen[ch] = true
                        list[#list + 1] = ch
                    end
                end
            end
            AddKids(pcall(cont.GetChildren, cont))
        end
    end
    for i = 1, 40 do
        local fr = _G["BuffButton" .. tostring(i)]
        if IsBagObjSafe(fr) and not seen[fr] then
            seen[fr] = true
            list[#list + 1] = fr
        end
    end
    for i = 1, 3 do
        local fr = _G["TempEnchant" .. tostring(i)]
        if IsBagObjSafe(fr) and not seen[fr] then
            seen[fr] = true
            list[#list + 1] = fr
        end
    end
    return list
end

local function MatchBuffNameToGlow(nameLow, glows)
    if not nameLow or nameLow == "" then return nil end
    if glows.byName and glows.byName[nameLow] then
        return glows.byName[nameLow]
    end
    for i = 1, #glows.list do
        local entry = glows.list[i]
        if entry and not entry.isWeaponEnchant then
            if entry.buffNameLow and entry.buffNameLow ~= "" and (nameLow == entry.buffNameLow or nameLow:find(entry.buffNameLow, 1, true)) then
                return entry
            end
            if type(entry.matchNames) == "table" then
                for _, mn in ipairs(entry.matchNames) do
                    if mn and mn ~= "" and (nameLow == mn or nameLow:find(mn, 1, true)) then
                        return entry
                    end
                end
            end
        end
    end
    return nil
end

local function MatchBuffButtonToGlow(btn, glows, iconCounts)
    if not (IsBagObjSafe(btn) and Safe.MethodBool(btn, "IsVisible")) then
        return nil
    end
    local okNm, rawNm = pcall(btn.GetName, btn)
    local btnName = okNm and Safe.String(rawNm) or nil
    local info = (type(btn.buttonInfo) == "table") and btn.buttonInfo or nil
    local btnInstId = Safe.Number(btn.auraInstanceID) or (info and Safe.Number(info.auraInstanceID)) or nil
    local btnIdx = (info and Safe.Number(info.index)) or nil
    local btnTex = (info and Safe.Value(info.texture)) or nil
    local btnExp = (info and Safe.Number(info.expirationTime)) or nil
    local iconRegion = btn.Icon or btn.icon or (btnName and btnName ~= "" and _G[btnName .. "Icon"]) or nil
    if (btnTex == nil) and iconRegion and IsBagObjSafe(iconRegion) and type(iconRegion.GetTexture) == "function" then
        local okT, tx = pcall(iconRegion.GetTexture, iconRegion)
        if okT then btnTex = Safe.Value(tx) end
    end

    -- 1. Temporary weapon enchants (Main Hand 16 / Off Hand 17)
    if glows.byWeaponSlot and next(glows.byWeaponSlot) ~= nil then
        local attrSlot = nil
        if type(btn.GetAttribute) == "function" then
            local okA, av = pcall(btn.GetAttribute, btn, "target-slot")
            if okA then attrSlot = Safe.Number(av) end
        end
        local infoAuraType = (info and Safe.String(info.auraType)) or nil
        local isTempBtn = (info and Safe.Bool(info.isTempEnchant) == true)
            or (infoAuraType == "TempEnchant")
            or (btnName ~= nil and btnName:sub(1, 11) == "TempEnchant")
            or (attrSlot == 16 or attrSlot == 17)
            or (info ~= nil and (Safe.Number(info.ID) == 16 or Safe.Number(info.ID) == 17) and btnIdx == nil and btnInstId == nil)
        if isTempBtn then
            local slotId = attrSlot
                or (info and (Safe.Number(info.slotID) or Safe.Number(info.tempEnchantSlot) or Safe.Number(info.tempEnchantIndex) or Safe.Number(info.ID)))
                or nil
            if (not slotId) and type(btn.GetID) == "function" then
                local okId, rawId = pcall(btn.GetID, btn)
                local nid = okId and Safe.Number(rawId) or nil
                if nid == 16 or nid == 17 then slotId = nid end
            end
            if slotId and glows.byWeaponSlot[slotId] then
                return glows.byWeaponSlot[slotId]
            end
            for i = 1, #glows.list do
                local entry = glows.list[i]
                if entry and entry.isWeaponEnchant and btnExp and entry.expirationTime
                    and math.abs(btnExp - entry.expirationTime) <= 2.5
                    and BuffTexturesMatch(btnTex, entry.icon)
                then
                    return entry
                end
            end
            if btnTex ~= nil then
                local texHit = nil
                local texMatches = 0
                for i = 1, #glows.list do
                    local entry = glows.list[i]
                    if entry and entry.isWeaponEnchant and BuffTexturesMatch(btnTex, entry.icon) then
                        texMatches = texMatches + 1
                        texHit = entry
                    end
                end
                if texMatches == 1 then
                    return texHit
                end
            end
            return nil
        end
    end

    -- 2. Exact auraInstanceID match (O(1), safe across shifts & combat when non-secret)
    if btnInstId and btnInstId > 0 and glows.byAuraInstanceID and glows.byAuraInstanceID[btnInstId] then
        return glows.byAuraInstanceID[btnInstId]
    end

    -- 3. Direct metadata on buttonInfo if exposed
    if info then
        local infoSid = Safe.Number(info.spellId) or Safe.Number(info.spellID)
        if infoSid and infoSid ~= 429960 and glows.bySpellID and glows.bySpellID[infoSid] then
            return glows.bySpellID[infoSid]
        end
        local infoName = LowerBuffName(info.name)
        if infoName ~= "" then
            local nmHit = MatchBuffNameToGlow(infoName, glows)
            if nmHit then return nmHit end
        end
    end

    -- 4. Index -> C_UnitAuras.GetAuraDataByIndex lookup (out of combat)
    if (not btnIdx) and btnName and btnName:sub(1, 10) == "BuffButton" and type(btn.GetID) == "function" then
        local okId, rawId = pcall(btn.GetID, btn)
        if okId then btnIdx = Safe.Number(rawId) end
    end
    if (not IsInCombatNow()) and btnIdx and btnIdx > 0 and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local okA, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", btnIdx, "HELPFUL")
        if okA and type(aura) == "table" then
            local sid = Safe.Number(aura.spellId)
            if sid == 429960 then
                return nil
            end
            if sid and glows.bySpellID and glows.bySpellID[sid] then
                return glows.bySpellID[sid]
            end
            local aInst = Safe.Number(aura.auraInstanceID)
            if aInst and glows.byAuraInstanceID and glows.byAuraInstanceID[aInst] then
                return glows.byAuraInstanceID[aInst]
            end
            local nmHit = MatchBuffNameToGlow(LowerBuffName(aura.name), glows)
            if nmHit then return nmHit end
        end
    end

    -- 5. Fallback: exact expirationTime + icon texture match (never guesses ambiguous slots)
    if btnExp and btnExp > 0 and btnTex ~= nil then
        for i = 1, #glows.list do
            local entry = glows.list[i]
            if entry and not entry.isWeaponEnchant and entry.expirationTime
                and math.abs(btnExp - entry.expirationTime) <= 2.5
                and BuffTexturesMatch(btnTex, entry.icon)
            then
                return entry
            end
        end
    end

    -- 6. Combat-safe fallback: match ONLY if icon texture is non-secret and unique across visible buff buttons
    if btnTex ~= nil and type(iconCounts) == "table" then
        local texKey = (type(btnTex) == "string") and btnTex:lower():gsub("/", "\\") or btnTex
        if iconCounts[texKey] == 1 then
            for i = 1, #glows.list do
                local entry = glows.list[i]
                if entry and not entry.isWeaponEnchant and BuffTexturesMatch(btnTex, entry.icon) then
                    return entry
                end
            end
        end
    end
    return nil
end

local function CreateGlowAlphaAg(frame, fromA, toA, dur, looping)
    if not (frame and frame.CreateAnimationGroup) then return nil, nil end
    local okAg, ag = pcall(frame.CreateAnimationGroup, frame)
    if not (okAg and ag) then return nil, nil end
    if looping then pcall(ag.SetLooping, ag, looping) end
    local okA, al = pcall(ag.CreateAnimation, ag, "Alpha")
    if okA and al then
        if al.SetFromAlpha then al:SetFromAlpha(fromA) end
        if al.SetToAlpha then al:SetToAlpha(toA) end
        if al.SetDuration then al:SetDuration(dur) end
        if al.SetSmoothing then al:SetSmoothing("IN_OUT") end
        return ag, al
    end
    return ag, nil
end

local function CreateStreakRunner(parent, isHoriz, texPath)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetTexture(texPath)
    t:SetBlendMode("ADD")
    if isHoriz then
        t:SetSize(20, 7)
    else
        t:SetSize(7, 20)
    end
    local ag, tr = nil, nil
    if t.CreateAnimationGroup then
        local okAg, g = pcall(t.CreateAnimationGroup, t)
        if okAg and g then
            pcall(g.SetLooping, g, "REPEAT")
            local okT, a = pcall(g.CreateAnimation, g, "Translation")
            if okT and a then
                if a.SetDuration then a:SetDuration(1.15) end
                if a.SetSmoothing then a:SetSmoothing("NONE") end
                tr = a
            end
            ag = g
        end
    end
    return { tex = t, ag = ag, anim = tr }
end

local function AcquireBuffGlowOverlay(idx)
    local ov = BuffGlow.overlays[idx]
    if ov then return ov end

    ov = CreateFrame("Frame", nil, UIParent)
    ov:EnableMouse(false)

    -- 1. Exterior halos & 4-corner star blooms (strictly outside the icon so the icon art stays crisp)
    local haloFrame = CreateFrame("Frame", nil, ov)
    haloFrame:SetAllPoints(ov)
    haloFrame:EnableMouse(false)
    local haloTop = haloFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    haloTop:SetTexture(BuffGlow.GLOW_TEX)
    haloTop:SetBlendMode("ADD")
    haloTop:SetPoint("BOTTOM", ov, "TOP", 0, -4)
    local haloBot = haloFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    haloBot:SetTexture(BuffGlow.GLOW_TEX)
    haloBot:SetBlendMode("ADD")
    haloBot:SetPoint("TOP", ov, "BOTTOM", 0, 4)
    local haloLeft = haloFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    haloLeft:SetTexture(BuffGlow.GLOW_TEX)
    haloLeft:SetBlendMode("ADD")
    haloLeft:SetPoint("RIGHT", ov, "LEFT", 4, 0)
    local haloRight = haloFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    haloRight:SetTexture(BuffGlow.GLOW_TEX)
    haloRight:SetBlendMode("ADD")
    haloRight:SetPoint("LEFT", ov, "RIGHT", -4, 0)
    local corners = {}
    for ci, pt in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local c = haloFrame:CreateTexture(nil, "ARTWORK", nil, 2)
        c:SetTexture(BuffGlow.GLOW_TEX)
        c:SetBlendMode("ADD")
        c:SetSize(18, 18)
        c:SetPoint("CENTER", ov, pt, 0, 0)
        corners[ci] = c
    end
    ov.haloFrame = haloFrame
    ov.haloEdges = { haloTop, haloBot, haloLeft, haloRight }
    ov.haloCorners = corners
    local haloAg, haloAl = CreateGlowAlphaAg(haloFrame, 0.45, 1.0, 0.62, "BOUNCE")
    ov.haloAg = haloAg
    ov.haloAl = haloAl

    -- 2. Outer expanding radar-like pulse ripple (impossible to miss in peripheral vision)
    local rippleFrame = CreateFrame("Frame", nil, ov)
    rippleFrame:SetAllPoints(ov)
    rippleFrame:EnableMouse(false)
    local rTop = rippleFrame:CreateTexture(nil, "ARTWORK", nil, 3)
    rTop:SetTexture(BuffGlow.WHITE_TEX)
    rTop:SetHeight(2)
    rTop:SetPoint("TOPLEFT", rippleFrame, "TOPLEFT", 0, 0)
    rTop:SetPoint("TOPRIGHT", rippleFrame, "TOPRIGHT", 0, 0)
    local rBot = rippleFrame:CreateTexture(nil, "ARTWORK", nil, 3)
    rBot:SetTexture(BuffGlow.WHITE_TEX)
    rBot:SetHeight(2)
    rBot:SetPoint("BOTTOMLEFT", rippleFrame, "BOTTOMLEFT", 0, 0)
    rBot:SetPoint("BOTTOMRIGHT", rippleFrame, "BOTTOMRIGHT", 0, 0)
    local rLeft = rippleFrame:CreateTexture(nil, "ARTWORK", nil, 3)
    rLeft:SetTexture(BuffGlow.WHITE_TEX)
    rLeft:SetWidth(2)
    rLeft:SetPoint("TOPLEFT", rippleFrame, "TOPLEFT", 0, 0)
    rLeft:SetPoint("BOTTOMLEFT", rippleFrame, "BOTTOMLEFT", 0, 0)
    local rRight = rippleFrame:CreateTexture(nil, "ARTWORK", nil, 3)
    rRight:SetTexture(BuffGlow.WHITE_TEX)
    rRight:SetWidth(2)
    rRight:SetPoint("TOPRIGHT", rippleFrame, "TOPRIGHT", 0, 0)
    rRight:SetPoint("BOTTOMRIGHT", rippleFrame, "BOTTOMRIGHT", 0, 0)
    ov.rippleEdges = { rTop, rBot, rLeft, rRight }
    local ripAg, ripSc, ripAl = nil, nil, nil
    if rippleFrame.CreateAnimationGroup then
        local okAg, g = pcall(rippleFrame.CreateAnimationGroup, rippleFrame)
        if okAg and g then
            pcall(g.SetLooping, g, "REPEAT")
            local okS, s = pcall(g.CreateAnimation, g, "Scale")
            if okS and s then
                if s.SetScaleFrom then pcall(s.SetScaleFrom, s, 1.0, 1.0)
                elseif s.SetFromScale then pcall(s.SetFromScale, s, 1.0, 1.0) end
                if s.SetScaleTo then pcall(s.SetScaleTo, s, 1.34, 1.34)
                elseif s.SetToScale then pcall(s.SetToScale, s, 1.34, 1.34) end
                if s.SetOrigin then pcall(s.SetOrigin, s, "CENTER", 0, 0) end
                if s.SetDuration then s:SetDuration(1.25) end
                if s.SetSmoothing then s:SetSmoothing("OUT") end
                ripSc = s
            end
            local okA, a = pcall(g.CreateAnimation, g, "Alpha")
            if okA and a then
                if a.SetFromAlpha then a:SetFromAlpha(0.95) end
                if a.SetToAlpha then a:SetToAlpha(0.0) end
                if a.SetDuration then a:SetDuration(1.25) end
                if a.SetSmoothing then a:SetSmoothing("OUT") end
                ripAl = a
            end
            ripAg = g
        end
    end
    ov.rippleFrame = rippleFrame
    ov.ripAg = ripAg
    ov.ripSc = ripSc
    ov.ripAl = ripAl

    -- 3. Crisp dual border (3px vivid outer + 1px hot inner rim)
    local borderFrame = CreateFrame("Frame", nil, ov)
    borderFrame:SetAllPoints(ov)
    borderFrame:EnableMouse(false)
    local bTop = borderFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    bTop:SetTexture(BuffGlow.WHITE_TEX)
    bTop:SetHeight(3)
    bTop:SetPoint("TOPLEFT", 0, 0)
    bTop:SetPoint("TOPRIGHT", 0, 0)
    local bBot = borderFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    bBot:SetTexture(BuffGlow.WHITE_TEX)
    bBot:SetHeight(3)
    bBot:SetPoint("BOTTOMLEFT", 0, 0)
    bBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local bLeft = borderFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    bLeft:SetTexture(BuffGlow.WHITE_TEX)
    bLeft:SetWidth(3)
    bLeft:SetPoint("TOPLEFT", 0, 0)
    bLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local bRight = borderFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    bRight:SetTexture(BuffGlow.WHITE_TEX)
    bRight:SetWidth(3)
    bRight:SetPoint("TOPRIGHT", 0, 0)
    bRight:SetPoint("BOTTOMRIGHT", 0, 0)
    local iTop = borderFrame:CreateTexture(nil, "OVERLAY", nil, 5)
    iTop:SetTexture(BuffGlow.WHITE_TEX)
    iTop:SetHeight(1)
    iTop:SetPoint("TOPLEFT", 1, -1)
    iTop:SetPoint("TOPRIGHT", -1, -1)
    local iBot = borderFrame:CreateTexture(nil, "OVERLAY", nil, 5)
    iBot:SetTexture(BuffGlow.WHITE_TEX)
    iBot:SetHeight(1)
    iBot:SetPoint("BOTTOMLEFT", 1, 1)
    iBot:SetPoint("BOTTOMRIGHT", -1, 1)
    local iLeft = borderFrame:CreateTexture(nil, "OVERLAY", nil, 5)
    iLeft:SetTexture(BuffGlow.WHITE_TEX)
    iLeft:SetWidth(1)
    iLeft:SetPoint("TOPLEFT", 1, -1)
    iLeft:SetPoint("BOTTOMLEFT", 1, 1)
    local iRight = borderFrame:CreateTexture(nil, "OVERLAY", nil, 5)
    iRight:SetTexture(BuffGlow.WHITE_TEX)
    iRight:SetWidth(1)
    iRight:SetPoint("TOPRIGHT", -1, -1)
    iRight:SetPoint("BOTTOMRIGHT", -1, 1)
    ov.borderFrame = borderFrame
    ov.borderEdges = { bTop, bBot, bLeft, bRight }
    ov.rimEdges = { iTop, iBot, iLeft, iRight }
    local brdAg, brdAl = CreateGlowAlphaAg(borderFrame, 0.72, 1.0, 0.62, "BOUNCE")
    ov.brdAg = brdAg
    ov.brdAl = brdAl

    -- 4. 4 clockwise racing luminous streaks around the icon edges
    local streakFrame = CreateFrame("Frame", nil, ov)
    streakFrame:SetAllPoints(ov)
    streakFrame:EnableMouse(false)
    ov.streakFrame = streakFrame
    local sTop = CreateStreakRunner(streakFrame, true, BuffGlow.GLOW_TEX)
    sTop.tex:SetPoint("CENTER", ov, "TOPLEFT", 0, -1)
    local sRight = CreateStreakRunner(streakFrame, false, BuffGlow.GLOW_TEX)
    sRight.tex:SetPoint("CENTER", ov, "TOPRIGHT", -1, 0)
    local sBot = CreateStreakRunner(streakFrame, true, BuffGlow.GLOW_TEX)
    sBot.tex:SetPoint("CENTER", ov, "BOTTOMRIGHT", 0, 1)
    local sLeft = CreateStreakRunner(streakFrame, false, BuffGlow.GLOW_TEX)
    sLeft.tex:SetPoint("CENTER", ov, "BOTTOMLEFT", 1, 0)
    ov.streaks = { sTop, sRight, sBot, sLeft }

    -- 5. Crisp upward arrow + compact opaque alert callout when <= 2 minutes remain (zero Media/arrow.tga reuse)
    local alertFrame = CreateFrame("Frame", nil, ov)
    alertFrame:EnableMouse(false)
    alertFrame:SetSize(24, 40)
    alertFrame:Hide()
    local bounceFrame = CreateFrame("Frame", nil, alertFrame)
    bounceFrame:SetAllPoints(alertFrame)
    bounceFrame:EnableMouse(false)

    local tipClip = CreateFrame("Frame", nil, bounceFrame)
    tipClip:SetSize(16, 9)
    tipClip:SetPoint("TOP", bounceFrame, "TOP", 0, 0)
    tipClip:SetClipsChildren(true)
    tipClip:EnableMouse(false)

    local tipShadow = tipClip:CreateTexture(nil, "OVERLAY", nil, 4)
    tipShadow:SetTexture(BuffGlow.WHITE_TEX)
    tipShadow:SetSize(12, 12)
    tipShadow:SetPoint("CENTER", tipClip, "BOTTOM", 0, -1)
    tipShadow:SetVertexColor(0.06, 0.05, 0.04, 1.0)
    if tipShadow.SetRotation then pcall(tipShadow.SetRotation, tipShadow, math.pi / 4) end

    local tipFill = tipClip:CreateTexture(nil, "OVERLAY", nil, 5)
    tipFill:SetTexture(BuffGlow.WHITE_TEX)
    tipFill:SetSize(9, 9)
    tipFill:SetPoint("CENTER", tipClip, "BOTTOM", 0, -1)
    if tipFill.SetRotation then pcall(tipFill.SetRotation, tipFill, math.pi / 4) end

    local stemFrame = CreateFrame("Frame", nil, bounceFrame)
    stemFrame:SetAllPoints(bounceFrame)
    stemFrame:EnableMouse(false)

    local shaftShadow = stemFrame:CreateTexture(nil, "OVERLAY", nil, 3)
    shaftShadow:SetTexture(BuffGlow.WHITE_TEX)
    shaftShadow:SetWidth(6)
    shaftShadow:SetHeight(7)
    shaftShadow:SetPoint("TOP", tipClip, "BOTTOM", 0, 0)
    shaftShadow:SetVertexColor(0.06, 0.05, 0.04, 1.0)

    local shaftFill = stemFrame:CreateTexture(nil, "OVERLAY", nil, 6)
    shaftFill:SetTexture(BuffGlow.WHITE_TEX)
    shaftFill:SetWidth(2)
    shaftFill:SetHeight(11)
    shaftFill:SetPoint("TOP", tipClip, "BOTTOM", 0, 4)

    local pill = CreateFrame("Frame", nil, bounceFrame)
    pill:EnableMouse(false)
    pill:SetSize(108, 20)
    pill:SetPoint("TOP", bounceFrame, "TOP", 0, -14)
    local pillBg = pill:CreateTexture(nil, "BACKGROUND", nil, -8)
    pillBg:SetAllPoints(pill)
    pillBg:SetTexture(BuffGlow.WHITE_TEX)
    pillBg:SetVertexColor(0.08, 0.065, 0.055, 1.0)
    local pbTop = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbTop:SetTexture(BuffGlow.WHITE_TEX)
    pbTop:SetHeight(1)
    pbTop:SetPoint("TOPLEFT", 0, 0)
    pbTop:SetPoint("TOPRIGHT", 0, 0)
    local pbBot = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbBot:SetTexture(BuffGlow.WHITE_TEX)
    pbBot:SetHeight(1)
    pbBot:SetPoint("BOTTOMLEFT", 0, 0)
    pbBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local pbLeft = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbLeft:SetTexture(BuffGlow.WHITE_TEX)
    pbLeft:SetWidth(1)
    pbLeft:SetPoint("TOPLEFT", 0, 0)
    pbLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local pbRight = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbRight:SetTexture(BuffGlow.WHITE_TEX)
    pbRight:SetWidth(1)
    pbRight:SetPoint("TOPRIGHT", 0, 0)
    pbRight:SetPoint("BOTTOMRIGHT", 0, 0)
    local pillAccent = pill:CreateTexture(nil, "ARTWORK", nil, 2)
    pillAccent:SetTexture(BuffGlow.WHITE_TEX)
    pillAccent:SetWidth(2)
    pillAccent:SetPoint("TOPLEFT", 1, -2)
    pillAccent:SetPoint("BOTTOMLEFT", 1, 2)
    local alertTxt = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alertTxt:SetPoint("LEFT", pill, "LEFT", 7, 0)
    alertTxt:SetJustifyH("LEFT")
    alertTxt:SetWordWrap(false)
    alertTxt:SetTextColor(1.0, 0.96, 0.88)

    local closeSep = pill:CreateTexture(nil, "ARTWORK", nil, 2)
    closeSep:SetTexture(BuffGlow.WHITE_TEX)
    closeSep:SetWidth(1)
    closeSep:SetPoint("TOPRIGHT", pill, "TOPRIGHT", -19, -3)
    closeSep:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -19, 3)
    closeSep:SetVertexColor(1.0, 0.72, 0.08, 0.38)

    local closeBtn = CreateFrame("Button", nil, pill)
    closeBtn:EnableMouse(true)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("RIGHT", pill, "RIGHT", -1, 0)
    closeBtn:RegisterForClicks("LeftButtonUp")
    local closeBg = closeBtn:CreateTexture(nil, "BACKGROUND", nil, 1)
    closeBg:SetAllPoints(closeBtn)
    closeBg:SetTexture(BuffGlow.WHITE_TEX)
    closeBg:SetVertexColor(1.0, 0.35, 0.25, 0.0)
    local xBarA = closeBtn:CreateTexture(nil, "OVERLAY", nil, 3)
    xBarA:SetTexture(BuffGlow.WHITE_TEX)
    xBarA:SetSize(9, 1.5)
    xBarA:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
    xBarA:SetVertexColor(0.92, 0.86, 0.76, 0.88)
    if xBarA.SetRotation then pcall(xBarA.SetRotation, xBarA, math.pi / 4) end
    local xBarB = closeBtn:CreateTexture(nil, "OVERLAY", nil, 3)
    xBarB:SetTexture(BuffGlow.WHITE_TEX)
    xBarB:SetSize(9, 1.5)
    xBarB:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
    xBarB:SetVertexColor(0.92, 0.86, 0.76, 0.88)
    if xBarB.SetRotation then pcall(xBarB.SetRotation, xBarB, -math.pi / 4) end

    local function ResetCloseVisual(selfBtn)
        ov._alertCloseHovered = nil
        closeBg:SetVertexColor(1.0, 0.35, 0.25, 0.0)
        xBarA:SetVertexColor(0.92, 0.86, 0.76, 0.88)
        xBarB:SetVertexColor(0.92, 0.86, 0.76, 0.88)
        if GameTooltip and selfBtn and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
    end

    closeBtn:SetScript("OnEnter", function(selfBtn)
        ov._alertCloseHovered = true
        closeBg:SetVertexColor(1.0, 0.32, 0.22, 0.30)
        xBarA:SetVertexColor(1.0, 0.98, 0.94, 1.0)
        xBarB:SetVertexColor(1.0, 0.98, 0.94, 1.0)
        if ov.alertAg then
            if ov.alertAg.Pause then
                pcall(ov.alertAg.Pause, ov.alertAg)
            elseif ov.alertAg.Stop then
                pcall(ov.alertAg.Stop, ov.alertAg)
            end
        end
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOM")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Dismiss Buff Alert"], 1.0, 0.84, 0.30)
            GameTooltip:AddLine(L["Hides the glow and arrow alert for this buff until you refresh it."], 0.90, 0.88, 0.84, true)
            GameTooltip:Show()
        end
    end)
    closeBtn:SetScript("OnLeave", function(selfBtn)
        ResetCloseVisual(selfBtn)
        if ov._alertShown and ov.alertFrame:IsShown() and ov.alertAg and ov.alertAg.Play then
            pcall(ov.alertAg.Play, ov.alertAg)
        end
    end)
    closeBtn:SetScript("OnHide", ResetCloseVisual)
    closeBtn:SetScript("OnClick", function(selfBtn)
        local entryId = ov._entry and ov._entry.id or nil
        ResetCloseVisual(selfBtn)
        if entryId and ns.UtilityAlerts and ns.UtilityAlerts.DismissAlert then
            ns.UtilityAlerts:DismissAlert(entryId)
        end
        if UtilityAlertsHUD and UtilityAlertsHUD.RefreshExpiringBuffGlows then
            UtilityAlertsHUD:RefreshExpiringBuffGlows()
        end
    end)

    local alertAg, alertTr = nil, nil
    if bounceFrame.CreateAnimationGroup then
        local okAg, g = pcall(bounceFrame.CreateAnimationGroup, bounceFrame)
        if okAg and g then
            pcall(g.SetLooping, g, "BOUNCE")
            local okT, tr = pcall(g.CreateAnimation, g, "Translation")
            if okT and tr then
                if tr.SetOffset then tr:SetOffset(0, -4) end
                if tr.SetDuration then tr:SetDuration(0.55) end
                if tr.SetSmoothing then tr:SetSmoothing("IN_OUT") end
                alertTr = tr
            end
            alertAg = g
        end
    end

    ov.alertFrame = alertFrame
    ov.alertBounce = bounceFrame
    ov.alertTipClip = tipClip
    ov.alertTipFill = tipFill
    ov.alertStemFrame = stemFrame
    ov.alertShaftShadow = shaftShadow
    ov.alertShaftFill = shaftFill
    ov.alertPill = pill
    ov.alertBorderEdges = { pbTop, pbBot, pbLeft, pbRight }
    ov.alertPillAccent = pillAccent
    ov.alertTxt = alertTxt
    ov.alertCloseSep = closeSep
    ov.alertCloseBtn = closeBtn
    ov.alertCloseBg = closeBg
    ov.alertCloseBars = { xBarA, xBarB }
    ov.alertAg = alertAg
    ov.alertTr = alertTr

    ov._allAnims = { haloAg, ripAg, brdAg, sTop.ag, sRight.ag, sBot.ag, sLeft.ag }
    ov:Hide()
    BuffGlow.overlays[idx] = ov
    return ov
end

local function UpdateBuffAlertContent(ov, remSec, urgent)
    if not (ov and ov.alertFrame and ov._entry) then return 108 end
    local rgb = urgent and BuffGlow.URGENT_RGB or BuffGlow.WARN_RGB
    local rim = urgent and BuffGlow.URGENT_RIM or BuffGlow.WARN_RIM
    local secInt = math.max(1, math.floor(tonumber(remSec) or 0))
    local entryId = ov._entry.id
    if ov._lastAlertEntryId ~= entryId or ov._lastAlertSec ~= secInt or ov._lastAlertUrg ~= urgent then
        ov._lastAlertEntryId = entryId
        ov._lastAlertSec = secInt
        ov.alertTxt:SetWidth(0)
        ov.alertTxt:SetText(FormatBuffAlertLabel(ov._entry, remSec, urgent))
        local rawW = (ov.alertTxt.GetStringWidth and Safe.Number(ov.alertTxt:GetStringWidth())) or 88
        local pillW = math.max(96, math.min(238, math.ceil(rawW) + 33))
        if ov._lastAlertPillW ~= pillW then
            ov._lastAlertPillW = pillW
            ov.alertPill:SetWidth(pillW)
        end
    end
    if ov._lastAlertUrg ~= urgent then
        ov._lastAlertUrg = urgent
        ov.alertTipFill:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
        ov.alertShaftFill:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
        ov.alertPillAccent:SetVertexColor(rim[1], rim[2], rim[3], 1.0)
        if ov.alertCloseSep then
            ov.alertCloseSep:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.42)
        end
        for _, e in ipairs(ov.alertBorderEdges) do
            e:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
        end
        if ov.alertTr and ov.alertTr.SetDuration then
            ov.alertTr:SetDuration(urgent and 0.36 or 0.55)
        end
        if (not ov._alertCloseHovered) and ov.alertAg and ov.alertAg.Stop and ov.alertAg.Play then
            pcall(ov.alertAg.Stop, ov.alertAg)
            pcall(ov.alertAg.Play, ov.alertAg)
        end
    end
    return ov._lastAlertPillW or 108
end

local function LayoutBuffGlowAlerts(now)
    local active = {}
    local uiRight = (UIParent and UIParent.GetRight and Safe.Number(Safe.Call(UIParent.GetRight, UIParent))) or 1280
    local uiScale = (UIParent and UIParent.GetEffectiveScale and Safe.Number(Safe.Call(UIParent.GetEffectiveScale, UIParent))) or 1
    if not uiScale or uiScale <= 0 then uiScale = 1 end
    local boxDurSec = GetBuffAlertBoxDurationSec()
    local sharedAlertBaseLvl = 20
    for i = 1, (BuffGlow.activeCount or 0) do
        local ov = BuffGlow.overlays[i]
        local entry = ov and ov._entry
        if ov and ov.alertFrame then
            local rem = (entry and entry.expirationTime) and (entry.expirationTime - now) or 999
            local inWindow = ov:IsShown() and (entry ~= nil) and (rem > 0) and (rem <= (BuffGlow.ALERT_LEAD_SEC or 120))
            local showAlert = false
            if inWindow then
                local eid = entry.id
                local firstAt = eid and BuffGlow.alertFirstShownAt[eid] or nil
                if boxDurSec <= 0 then
                    if eid then BuffGlow.alertAutoHidden[eid] = nil end
                    showAlert = true
                elseif firstAt then
                    if (now - firstAt) < boxDurSec then
                        if eid then BuffGlow.alertAutoHidden[eid] = nil end
                        showAlert = true
                    elseif ov._alertCloseHovered then
                        showAlert = true
                    else
                        if eid then BuffGlow.alertAutoHidden[eid] = true end
                        showAlert = false
                    end
                else
                    if eid then BuffGlow.alertFirstShownAt[eid] = now end
                    showAlert = true
                end
            end
            if showAlert then
                local isUrg = (rem <= 60)
                local pillW = UpdateBuffAlertContent(ov, rem, isUrg)
                if (ov._scLvl or 12) + 8 > sharedAlertBaseLvl then
                    sharedAlertBaseLvl = math.min(9780, (ov._scLvl or 12) + 8)
                end
                local cx = nil
                local tgt = ov._targetRegion
                if tgt and tgt.GetCenter then
                    local okTc, rawTcx = pcall(tgt.GetCenter, tgt)
                    local tcx = okTc and Safe.Number(rawTcx) or nil
                    if tcx then
                        local tScale = (tgt.GetEffectiveScale and Safe.Number(Safe.Call(tgt.GetEffectiveScale, tgt))) or uiScale
                        if not tScale or tScale <= 0 then tScale = uiScale end
                        cx = tcx * (tScale / uiScale)
                    end
                end
                if not cx and ov.GetCenter then
                    local okC, rawCx = pcall(ov.GetCenter, ov)
                    if okC then cx = Safe.Number(rawCx) end
                end
                if not cx then cx = uiRight - 100 end
                local halfW = pillW * 0.5
                local shiftX = 0
                local maxRight = uiRight - 8
                if (cx + halfW) > maxRight then
                    shiftX = math.floor(maxRight - (cx + halfW))
                elseif (cx - halfW) < 8 then
                    shiftX = math.ceil(8 - (cx - halfW))
                end
                local maxShift = math.max(0, math.floor(halfW - 10))
                if shiftX < -maxShift then shiftX = -maxShift end
                if shiftX > maxShift then shiftX = maxShift end
                active[#active + 1] = {
                    ov = ov,
                    cx = cx,
                    left = cx + shiftX - halfW - 4,
                    right = cx + shiftX + halfW + 4,
                    shiftX = shiftX,
                    pillW = pillW,
                }
            else
                if ov._alertShown then
                    ov._alertShown = nil
                    ov._lastAlertSec = nil
                    if ov.alertAg and ov.alertAg.Stop then pcall(ov.alertAg.Stop, ov.alertAg) end
                    ov.alertFrame:Hide()
                    ov.alertFrame:ClearAllPoints()
                end
            end
        end
    end

    if #active == 0 then return end
    if not BuffGlow._sortAlertOverlaysFn then
        BuffGlow._sortAlertOverlaysFn = function(a, b)
            if a.cx ~= b.cx then return a.cx > b.cx end
            return a.pillW > b.pillW
        end
    end
    table.sort(active, BuffGlow._sortAlertOverlaysFn)

    local placed = {}
    for _, rec in ipairs(active) do
        local rowIdx = 0
        while rowIdx < 6 do
            local collides = false
            for _, p in ipairs(placed) do
                if p.rowIdx == rowIdx and rec.left < p.right and rec.right > p.left then
                    collides = true
                    break
                end
            end
            if not collides then break end
            rowIdx = rowIdx + 1
        end
        placed[#placed + 1] = { rowIdx = rowIdx, left = rec.left, right = rec.right }

        local ov = rec.ov
        local stemH = 7 + (rowIdx * 25)
        local pillY = -(14 + (rowIdx * 25))
        -- Keep every opaque pill strictly above every vertical stem regardless of BuffFrame button level.
        ov.alertFrame:SetFrameStrata(ov._scStrata or "LOW")
        ov.alertFrame:SetFrameLevel(sharedAlertBaseLvl)
        ov.alertBounce:SetFrameLevel(sharedAlertBaseLvl)
        ov.alertTipClip:SetFrameLevel(sharedAlertBaseLvl + 1)
        if ov.alertStemFrame then
            ov.alertStemFrame:SetFrameLevel(sharedAlertBaseLvl + 2)
        end
        ov.alertPill:SetFrameLevel(sharedAlertBaseLvl + 10)
        if ov.alertCloseBtn then
            ov.alertCloseBtn:SetFrameLevel(sharedAlertBaseLvl + 12)
        end

        ov.alertFrame:ClearAllPoints()
        ov.alertFrame:SetPoint("TOP", ov, "BOTTOM", 0, -15)
        ov.alertShaftShadow:SetHeight(stemH)
        ov.alertShaftFill:SetHeight(stemH + 3)
        ov.alertPill:ClearAllPoints()
        ov.alertPill:SetPoint("TOP", ov.alertBounce, "TOP", rec.shiftX, pillY)

        if not ov._alertShown then
            ov._alertShown = true
            ov.alertFrame:Show()
            if (not ov._alertCloseHovered) and ov.alertAg and ov.alertAg.Play then
                pcall(ov.alertAg.Play, ov.alertAg)
            end
        elseif not ov.alertFrame:IsShown() then
            ov.alertFrame:Show()
            if (not ov._alertCloseHovered) and ov.alertAg and ov.alertAg.Play then
                pcall(ov.alertAg.Play, ov.alertAg)
            end
        end
    end
end

local function ApplyBuffGlowStyle(ov, urgent, iconW, iconH)
    local rgb = urgent and BuffGlow.URGENT_RGB or BuffGlow.WARN_RGB
    local rim = urgent and BuffGlow.URGENT_RIM or BuffGlow.WARN_RIM
    local spanW = math.max(20, math.floor((iconW or 30) + 6 + 0.5))
    local spanH = math.max(20, math.floor((iconH or 30) + 6 + 0.5))
    local sizeChanged = (ov._lastSpanW ~= spanW) or (ov._lastSpanH ~= spanH)
    local urgChanged = (ov._lastUrgent ~= urgent)

    if sizeChanged then
        ov._lastSpanW = spanW
        ov._lastSpanH = spanH
        ov.haloEdges[1]:SetSize(spanW + 14, 16)
        ov.haloEdges[2]:SetSize(spanW + 14, 16)
        ov.haloEdges[3]:SetSize(14, spanH + 14)
        ov.haloEdges[4]:SetSize(14, spanH + 14)
        if ov.streaks[1].anim and ov.streaks[1].anim.SetOffset then
            ov.streaks[1].anim:SetOffset(spanW, 0)
        end
        if ov.streaks[2].anim and ov.streaks[2].anim.SetOffset then
            ov.streaks[2].anim:SetOffset(0, -spanH)
        end
        if ov.streaks[3].anim and ov.streaks[3].anim.SetOffset then
            ov.streaks[3].anim:SetOffset(-spanW, 0)
        end
        if ov.streaks[4].anim and ov.streaks[4].anim.SetOffset then
            ov.streaks[4].anim:SetOffset(0, spanH)
        end
    end

    if urgChanged then
        ov._lastUrgent = urgent
        for _, t in ipairs(ov.haloEdges) do t:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.92) end
        for _, t in ipairs(ov.haloCorners) do t:SetVertexColor(rim[1], rim[2], rim[3], 0.95) end
        for _, t in ipairs(ov.rippleEdges) do t:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0) end
        for _, t in ipairs(ov.borderEdges) do t:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0) end
        for _, t in ipairs(ov.rimEdges) do t:SetVertexColor(rim[1], rim[2], rim[3], 1.0) end
        for _, s in ipairs(ov.streaks) do s.tex:SetVertexColor(1.0, 1.0, urgent and 0.85 or 0.90, 1.0) end

        local pulseDur = urgent and 0.34 or 0.62
        local ripDur = urgent and 0.68 or 1.25
        local streakDur = urgent and 0.62 or 1.15
        if ov.haloAl and ov.haloAl.SetDuration then ov.haloAl:SetDuration(pulseDur) end
        if ov.brdAl and ov.brdAl.SetDuration then ov.brdAl:SetDuration(pulseDur) end
        if ov.ripSc then
            local toS = urgent and 1.48 or 1.34
            if ov.ripSc.SetScaleTo then pcall(ov.ripSc.SetScaleTo, ov.ripSc, toS, toS)
            elseif ov.ripSc.SetToScale then pcall(ov.ripSc.SetToScale, ov.ripSc, toS, toS) end
            if ov.ripSc.SetDuration then ov.ripSc:SetDuration(ripDur) end
        end
        if ov.ripAl and ov.ripAl.SetDuration then ov.ripAl:SetDuration(ripDur) end
        for _, s in ipairs(ov.streaks) do
            if s.anim and s.anim.SetDuration then s.anim:SetDuration(streakDur) end
        end
    end

    if sizeChanged or urgChanged or not ov:IsShown() then
        StopOverlayAnims(ov)
        if not ov:IsShown() then ov:Show() end
        for i = 1, #ov._allAnims do
            local ag = ov._allAnims[i]
            if ag and ag.Play then pcall(ag.Play, ag) end
        end
    end
end

local function EnsureBuffGlowTicker()
    if BuffGlow.tickTimer or not (C_Timer and C_Timer.NewTicker) then return end
    BuffGlow.tickTimer = C_Timer.NewTicker(1.0, function()
        if (BuffGlow.activeCount or 0) <= 0 or not ShouldShowBuffGlows() then
            StopBuffGlowTicker()
            return
        end
        local now = (GetTime and GetTime()) or 0
        local boxDurSec = GetBuffAlertBoxDurationSec()
        local needAlertLayout = false
        for i = 1, BuffGlow.activeCount do
            local ov = BuffGlow.overlays[i]
            local entry = ov and ov._entry
            if ov and ov:IsShown() and entry then
                if ov._targetRegion and not Safe.MethodBool(ov._targetRegion, "IsVisible") then
                    if UtilityAlertsHUD and UtilityAlertsHUD.RefreshExpiringBuffGlows then
                        UtilityAlertsHUD:RefreshExpiringBuffGlows()
                    end
                    return
                end
                if entry.expirationTime then
                    local rem = entry.expirationTime - now
                    local isUrg = (rem <= 60)
                    if ov._lastUrgent ~= isUrg then
                        ApplyBuffGlowStyle(ov, isUrg, ov._lastIconW, ov._lastIconH)
                    end
                    local eid = entry.id
                    local firstAt = eid and BuffGlow.alertFirstShownAt[eid] or nil
                    local autoExpired = (boxDurSec > 0) and (firstAt ~= nil) and ((now - firstAt) >= boxDurSec) and (not ov._alertCloseHovered)
                    local wantAlert = (rem > 0) and (rem <= (BuffGlow.ALERT_LEAD_SEC or 120)) and (not autoExpired)
                    if wantAlert ~= (ov._alertShown == true) then
                        needAlertLayout = true
                    elseif wantAlert and math.max(1, math.floor(rem)) ~= ov._lastAlertSec then
                        local prevW = ov._lastAlertPillW
                        local newW = UpdateBuffAlertContent(ov, rem, isUrg)
                        if newW ~= prevW then
                            needAlertLayout = true
                        end
                    end
                end
            end
        end
        if needAlertLayout then
            LayoutBuffGlowAlerts(now)
        end
    end)
end

local function MaybeShowBuffGlowChromie()
    if IsTutorialShown("utilityBuffGlowTutorialShown") then return end
    if not (Theme and (Theme.QueueNpcIntervention or Theme.ShowNpcGuide)) then return end
    if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then return end
    if not ShouldShowBuffGlows() then return end
    if not (BuffGlow.firstOverlay and BuffGlow.firstOverlay:IsShown()) then return end

    local spec = {
        key = "utility_buff_glow_intro",
        tutorialKey = "utilityBuffGlowTutorialShown",
        title = L["Chromie — Expiring Buff Glow"],
        preferredSide = "below",
        doneLabel = L["Got it, don't show again"],
        skipLabel = L["Disable buff glow"],
        showSkipOnLast = true,
        defaultTarget = function()
            if BuffGlow.firstOverlay and BuffGlow.firstOverlay:IsShown() then
                return BuffGlow.firstOverlay
            end
            return nil
        end,
        isAnchorVisible = function()
            return ShouldShowBuffGlows() and (BuffGlow.firstOverlay ~= nil and BuffGlow.firstOverlay:IsShown())
        end,
        isStillValid = function()
            return (not IsTutorialShown("utilityBuffGlowTutorialShown"))
                and ShouldShowBuffGlows()
                and not (Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
                and (BuffGlow.activeCount or 0) > 0
        end,
        steps = {
            {
                title = L["Chromie — Expiring Buff Glow"],
                preferredSide = "below",
                text = L["See that glowing buff icon? Whenever a tracked buff (like Well Fed, Cozy Sleeping Bag, Elixirs/Flasks, or a temporary weapon enchant) is about to expire, its icon pulses bright amber-gold — showing a bouncing arrow alert at 2 minutes left (the box auto-hides after 10s or your configured time in Settings while keeping the glow; click [X] to dismiss both until refreshed) and turning fast red-orange in the final minute! Refresh it before it runs out. This tip appears only once per account."],
                target = function()
                    if BuffGlow.firstOverlay and BuffGlow.firstOverlay:IsShown() then
                        return BuffGlow.firstOverlay
                    end
                    return nil
                end,
            },
        },
        onDisplay = function()
            MarkTutorialShown("utilityBuffGlowTutorialShown")
        end,
        onSkip = function()
            MarkTutorialShown("utilityBuffGlowTutorialShown")
            MuteCategorySetting("utilityBuffGlowEnabled", "Expiring Buff Glow")
        end,
        onClose = function()
            MarkTutorialShown("utilityBuffGlowTutorialShown")
        end,
    }
    if Theme.QueueNpcIntervention then
        if Theme:QueueNpcIntervention(spec) then
            MarkTutorialShown("utilityBuffGlowTutorialShown")
        end
    elseif Theme:ShowNpcGuide(spec) then
        MarkTutorialShown("utilityBuffGlowTutorialShown")
    end
end

local NativeAlerts = {
    overlays = {},
    dismissedTalentPts = nil,
    dismissedTrackingId = nil,
    refreshQueued = false,
    hookedDurability = setmetatable({}, { __mode = "k" }),
}

local function GetNativeUnspentTalentPoints()
    local lvl = (UnitLevel and Safe.Number(Safe.Call(UnitLevel, "player"))) or 1
    if lvl < 10 then
        return 0
    end
    if ns.TalentGuide and ns.TalentGuide.GetUnspentPoints then
        local pts = Safe.Number(ns.TalentGuide:GetUnspentPoints()) or 0
        if pts > 0 then return pts end
    end
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeCurrencyInfo then
        local cfg = Safe.Number(Safe.Call(C_ClassTalents.GetActiveConfigID))
        if cfg then
            local info = Safe.TableCall(C_Traits.GetConfigInfo, cfg)
            if info and type(info.treeIDs) == "table" then
                local total = 0
                local seenCur = {}
                for _, treeID in ipairs(info.treeIDs) do
                    local cur = Safe.TableCall(C_Traits.GetTreeCurrencyInfo, cfg, treeID, true)
                    if type(cur) == "table" then
                        for _, ci in ipairs(cur) do
                            if type(ci) == "table" then
                                local cid = Safe.Number(ci.traitCurrencyID)
                                if not (cid and seenCur[cid]) then
                                    if cid then seenCur[cid] = true end
                                    local q = Safe.Number(ci.quantity)
                                    if q and q > 0 then
                                        total = total + q
                                    end
                                end
                            end
                        end
                    end
                end
                if total > 0 then
                    return total
                end
            end
        end
    end
    if type(GetUnspentTalentPoints) == "function" then
        local pts = Safe.Number(Safe.Call(GetUnspentTalentPoints))
        if pts and pts > 0 then return pts end
    end
    if type(UnitCharacterPoints) == "function" then
        local pts = Safe.Number(Safe.Call(UnitCharacterPoints, "player"))
        if pts and pts > 0 then return pts end
    end
    return 0
end

local function FindFirstVisibleGlobalButton(names)
    for _, nm in ipairs(names) do
        local obj = _G[nm]
        if IsBagObjSafe(obj) and Safe.MethodBool(obj, "IsVisible") then
            local okW, rw = pcall(obj.GetWidth, obj)
            local okH, rh = pcall(obj.GetHeight, obj)
            if (okW and (Safe.Number(rw) or 0) >= 12) and (okH and (Safe.Number(rh) or 0) >= 12) then
                return obj
            end
        end
    end
    return nil
end

local function FindTrackingButtonRegion()
    local mc = _G.MinimapCluster
    if IsBagObjSafe(mc) then
        local trk = mc.Tracking
        if IsBagObjSafe(trk) then
            if IsBagObjSafe(trk.Button) and Safe.MethodBool(trk.Button, "IsVisible") then
                return trk.Button
            end
            if Safe.MethodBool(trk, "IsVisible") then
                return trk
            end
        end
        if IsBagObjSafe(mc.TrackingFrame) and Safe.MethodBool(mc.TrackingFrame, "IsVisible") then
            return mc.TrackingFrame
        end
    end
    return FindFirstVisibleGlobalButton({ "MiniMapTrackingButton", "MiniMapTrackingFrame", "MiniMapTracking" })
end

local function AcquireNativeAlertOverlay(key)
    local ov = NativeAlerts.overlays[key]
    if ov then return ov end

    ov = CreateFrame("Frame", nil, UIParent)
    ov:EnableMouse(false)

    -- Soft exterior halo + crisp 2px border (click-through, zero taint)
    local halo = CreateFrame("Frame", nil, ov)
    halo:SetAllPoints(ov)
    halo:EnableMouse(false)
    local hEdges = {}
    for i = 1, 4 do
        local ht = halo:CreateTexture(nil, "BACKGROUND", nil, 1)
        ht:SetTexture(BuffGlow.GLOW_TEX)
        ht:SetBlendMode("ADD")
        hEdges[i] = ht
    end
    hEdges[1]:SetPoint("BOTTOM", ov, "TOP", 0, -4)
    hEdges[2]:SetPoint("TOP", ov, "BOTTOM", 0, 4)
    hEdges[3]:SetPoint("RIGHT", ov, "LEFT", 4, 0)
    hEdges[4]:SetPoint("LEFT", ov, "RIGHT", -4, 0)
    local haloAg, haloAl = CreateGlowAlphaAg(halo, 0.40, 0.95, 0.72, "BOUNCE")

    local brd = CreateFrame("Frame", nil, ov)
    brd:SetAllPoints(ov)
    brd:EnableMouse(false)
    local bTop = brd:CreateTexture(nil, "OVERLAY", nil, 4)
    bTop:SetTexture(BuffGlow.WHITE_TEX); bTop:SetHeight(2); bTop:SetPoint("TOPLEFT", 0, 0); bTop:SetPoint("TOPRIGHT", 0, 0)
    local bBot = brd:CreateTexture(nil, "OVERLAY", nil, 4)
    bBot:SetTexture(BuffGlow.WHITE_TEX); bBot:SetHeight(2); bBot:SetPoint("BOTTOMLEFT", 0, 0); bBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local bLeft = brd:CreateTexture(nil, "OVERLAY", nil, 4)
    bLeft:SetTexture(BuffGlow.WHITE_TEX); bLeft:SetWidth(2); bLeft:SetPoint("TOPLEFT", 0, 0); bLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local bRight = brd:CreateTexture(nil, "OVERLAY", nil, 4)
    bRight:SetTexture(BuffGlow.WHITE_TEX); bRight:SetWidth(2); bRight:SetPoint("TOPRIGHT", 0, 0); bRight:SetPoint("BOTTOMRIGHT", 0, 0)
    local brdAg, brdAl = CreateGlowAlphaAg(brd, 0.68, 1.0, 0.72, "BOUNCE")

    local alertFrame = CreateFrame("Frame", nil, ov)
    alertFrame:EnableMouse(false)
    alertFrame:SetSize(24, 40)
    local bounceFrame = CreateFrame("Frame", nil, alertFrame)
    bounceFrame:SetAllPoints(alertFrame)
    bounceFrame:EnableMouse(false)

    local tipClip = CreateFrame("Frame", nil, bounceFrame)
    tipClip:SetSize(16, 9)
    tipClip:SetClipsChildren(true)
    tipClip:EnableMouse(false)

    local tipShadow = tipClip:CreateTexture(nil, "OVERLAY", nil, 4)
    tipShadow:SetTexture(BuffGlow.WHITE_TEX)
    tipShadow:SetSize(12, 12)
    tipShadow:SetVertexColor(0.06, 0.05, 0.04, 1.0)
    if tipShadow.SetRotation then pcall(tipShadow.SetRotation, tipShadow, math.pi / 4) end

    local tipFill = tipClip:CreateTexture(nil, "OVERLAY", nil, 5)
    tipFill:SetTexture(BuffGlow.WHITE_TEX)
    tipFill:SetSize(9, 9)
    if tipFill.SetRotation then pcall(tipFill.SetRotation, tipFill, math.pi / 4) end

    local stemFrame = CreateFrame("Frame", nil, bounceFrame)
    stemFrame:SetAllPoints(bounceFrame)
    stemFrame:EnableMouse(false)
    local shaftShadow = stemFrame:CreateTexture(nil, "OVERLAY", nil, 3)
    shaftShadow:SetTexture(BuffGlow.WHITE_TEX)
    shaftShadow:SetWidth(6)
    shaftShadow:SetVertexColor(0.06, 0.05, 0.04, 1.0)
    local shaftFill = stemFrame:CreateTexture(nil, "OVERLAY", nil, 6)
    shaftFill:SetTexture(BuffGlow.WHITE_TEX)
    shaftFill:SetWidth(2)

    local pill = CreateFrame("Frame", nil, bounceFrame)
    pill:EnableMouse(false)
    pill:SetSize(112, 20)
    local pillBg = pill:CreateTexture(nil, "BACKGROUND", nil, -8)
    pillBg:SetAllPoints(pill)
    pillBg:SetTexture(BuffGlow.WHITE_TEX)
    pillBg:SetVertexColor(0.08, 0.065, 0.055, 1.0)
    local pbTop = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbTop:SetTexture(BuffGlow.WHITE_TEX); pbTop:SetHeight(1); pbTop:SetPoint("TOPLEFT", 0, 0); pbTop:SetPoint("TOPRIGHT", 0, 0)
    local pbBot = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbBot:SetTexture(BuffGlow.WHITE_TEX); pbBot:SetHeight(1); pbBot:SetPoint("BOTTOMLEFT", 0, 0); pbBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local pbLeft = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbLeft:SetTexture(BuffGlow.WHITE_TEX); pbLeft:SetWidth(1); pbLeft:SetPoint("TOPLEFT", 0, 0); pbLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local pbRight = pill:CreateTexture(nil, "BORDER", nil, 2)
    pbRight:SetTexture(BuffGlow.WHITE_TEX); pbRight:SetWidth(1); pbRight:SetPoint("TOPRIGHT", 0, 0); pbRight:SetPoint("BOTTOMRIGHT", 0, 0)
    local pillAccent = pill:CreateTexture(nil, "ARTWORK", nil, 2)
    pillAccent:SetTexture(BuffGlow.WHITE_TEX); pillAccent:SetWidth(2); pillAccent:SetPoint("TOPLEFT", 1, -2); pillAccent:SetPoint("BOTTOMLEFT", 1, 2)

    local alertTxt = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alertTxt:SetPoint("LEFT", pill, "LEFT", 7, 0)
    alertTxt:SetJustifyH("LEFT")
    alertTxt:SetWordWrap(false)
    alertTxt:SetTextColor(1.0, 0.96, 0.88)

    local closeSep = pill:CreateTexture(nil, "ARTWORK", nil, 2)
    closeSep:SetTexture(BuffGlow.WHITE_TEX); closeSep:SetWidth(1)
    closeSep:SetPoint("TOPRIGHT", pill, "TOPRIGHT", -19, -3)
    closeSep:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -19, 3)

    local closeBtn = CreateFrame("Button", nil, pill)
    closeBtn:EnableMouse(true)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("RIGHT", pill, "RIGHT", -1, 0)
    closeBtn:RegisterForClicks("LeftButtonUp")
    local closeBg = closeBtn:CreateTexture(nil, "BACKGROUND", nil, 1)
    closeBg:SetAllPoints(closeBtn)
    closeBg:SetTexture(BuffGlow.WHITE_TEX)
    closeBg:SetVertexColor(1.0, 0.35, 0.25, 0.0)
    local xBarA = closeBtn:CreateTexture(nil, "OVERLAY", nil, 3)
    xBarA:SetTexture(BuffGlow.WHITE_TEX); xBarA:SetSize(9, 1.5); xBarA:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
    xBarA:SetVertexColor(0.92, 0.86, 0.76, 0.88)
    if xBarA.SetRotation then pcall(xBarA.SetRotation, xBarA, math.pi / 4) end
    local xBarB = closeBtn:CreateTexture(nil, "OVERLAY", nil, 3)
    xBarB:SetTexture(BuffGlow.WHITE_TEX); xBarB:SetSize(9, 1.5); xBarB:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
    xBarB:SetVertexColor(0.92, 0.86, 0.76, 0.88)
    if xBarB.SetRotation then pcall(xBarB.SetRotation, xBarB, -math.pi / 4) end

    local alertAg, alertTr = nil, nil
    if bounceFrame.CreateAnimationGroup then
        local okAg, g = pcall(bounceFrame.CreateAnimationGroup, bounceFrame)
        if okAg and g then
            pcall(g.SetLooping, g, "BOUNCE")
            local okT, tr = pcall(g.CreateAnimation, g, "Translation")
            if okT and tr then
                if tr.SetOffset then tr:SetOffset(0, -4) end
                if tr.SetDuration then tr:SetDuration(0.65) end
                if tr.SetSmoothing then tr:SetSmoothing("IN_OUT") end
                alertTr = tr
            end
            alertAg = g
        end
    end

    local function ResetCloseVisual(selfBtn)
        ov._closeHovered = nil
        closeBg:SetVertexColor(1.0, 0.35, 0.25, 0.0)
        xBarA:SetVertexColor(0.92, 0.86, 0.76, 0.88)
        xBarB:SetVertexColor(0.92, 0.86, 0.76, 0.88)
        if GameTooltip and selfBtn and GameTooltip:IsOwned(selfBtn) then
            GameTooltip:Hide()
        end
    end

    closeBtn:SetScript("OnEnter", function(selfBtn)
        ov._closeHovered = true
        closeBg:SetVertexColor(1.0, 0.32, 0.22, 0.30)
        xBarA:SetVertexColor(1.0, 0.98, 0.94, 1.0)
        xBarB:SetVertexColor(1.0, 0.98, 0.94, 1.0)
        if ov.alertAg then
            if ov.alertAg.Pause then pcall(ov.alertAg.Pause, ov.alertAg)
            elseif ov.alertAg.Stop then pcall(ov.alertAg.Stop, ov.alertAg) end
        end
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, ov._dir == "down" and "ANCHOR_TOP" or "ANCHOR_BOTTOM")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Dismiss Alert"], 1.0, 0.84, 0.30)
            GameTooltip:AddLine(L["Hides this icon glow and arrow until the state changes or resets."], 0.90, 0.88, 0.84, true)
            GameTooltip:Show()
        end
    end)
    closeBtn:SetScript("OnLeave", function(selfBtn)
        ResetCloseVisual(selfBtn)
        if ov:IsShown() and ov.alertAg and ov.alertAg.Play then
            pcall(ov.alertAg.Play, ov.alertAg)
        end
    end)
    closeBtn:SetScript("OnHide", ResetCloseVisual)
    closeBtn:SetScript("OnClick", function(selfBtn)
        local entry = ov._entry
        ResetCloseVisual(selfBtn)
        if entry then
            if (entry.key == "durability" or entry.key == "bagspace") and entry.id and ns.UtilityAlerts and ns.UtilityAlerts.DismissAlert then
                ns.UtilityAlerts:DismissAlert(entry.id)
                return
            elseif entry.key == "talents" then
                NativeAlerts.dismissedTalentPts = entry.unspent
            elseif entry.key == "tracking" then
                NativeAlerts.dismissedTrackingId = entry.spellID
            end
        end
        if UtilityAlertsHUD and UtilityAlertsHUD.RefreshNativeIconAlerts then
            UtilityAlertsHUD:RefreshNativeIconAlerts()
        end
    end)

    ov.halo = halo
    ov.hEdges = hEdges
    ov.haloAg = haloAg
    ov.haloAl = haloAl
    ov.brd = brd
    ov.bEdges = { bTop, bBot, bLeft, bRight }
    ov.brdAg = brdAg
    ov.brdAl = brdAl
    ov.alertFrame = alertFrame
    ov.alertBounce = bounceFrame
    ov.alertTipClip = tipClip
    ov.alertTipShadow = tipShadow
    ov.alertTipFill = tipFill
    ov.alertStemFrame = stemFrame
    ov.alertShaftShadow = shaftShadow
    ov.alertShaftFill = shaftFill
    ov.alertPill = pill
    ov.alertBorderEdges = { pbTop, pbBot, pbLeft, pbRight }
    ov.alertPillAccent = pillAccent
    ov.alertTxt = alertTxt
    ov.alertCloseSep = closeSep
    ov.alertCloseBtn = closeBtn
    ov.alertCloseBg = closeBg
    ov.alertCloseBars = { xBarA, xBarB }
    ov.alertAg = alertAg
    ov.alertTr = alertTr
    ov:Hide()
    NativeAlerts.overlays[key] = ov
    return ov
end

local function HideNativeAlertOverlay(ov)
    if not ov then return end
    if ov.haloAg and ov.haloAg.Stop then pcall(ov.haloAg.Stop, ov.haloAg) end
    if ov.brdAg and ov.brdAg.Stop then pcall(ov.brdAg.Stop, ov.brdAg) end
    if ov.alertAg and ov.alertAg.Stop then pcall(ov.alertAg.Stop, ov.alertAg) end
    ov._entry = nil
    ov._target = nil
    ov._closeHovered = nil
    ov._lastSig = nil
    ov._lastAnimSig = nil
    ov._lastSpanW = nil
    ov._lastSpanH = nil
    if ov.alertCloseBg then ov.alertCloseBg:SetVertexColor(1.0, 0.35, 0.25, 0.0) end
    if ov.alertCloseBars then
        ov.alertCloseBars[1]:SetVertexColor(0.92, 0.86, 0.76, 0.88)
        ov.alertCloseBars[2]:SetVertexColor(0.92, 0.86, 0.76, 0.88)
    end
    ov:Hide()
    ov:ClearAllPoints()
end

local function HideAllNativeIconAlerts()
    for _, ov in pairs(NativeAlerts.overlays) do
        HideNativeAlertOverlay(ov)
    end
end

local ElixirBarGlow = {
    overlays = {},
    activeCount = 0,
    tickTimer = nil,
    refreshQueued = false,
    BARS = {
        { prefix = "ActionButton", base = 0 },
        { prefix = "MultiBarBottomLeftButton", base = 60 },
        { prefix = "MultiBarBottomRightButton", base = 48 },
        { prefix = "MultiBarRightButton", base = 24 },
        { prefix = "MultiBarLeftButton", base = 36 },
        { prefix = "MultiBar5Button", base = 144 },
        { prefix = "MultiBar6Button", base = 156 },
        { prefix = "MultiBar7Button", base = 168 },
    },
}

local function StopElixirBarGlowTicker()
    if ElixirBarGlow.tickTimer and ElixirBarGlow.tickTimer.Cancel then
        pcall(ElixirBarGlow.tickTimer.Cancel, ElixirBarGlow.tickTimer)
    end
    ElixirBarGlow.tickTimer = nil
end

local function ShouldShowElixirBarGlows()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if IsPlayerDeadOrGhostNow() then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and (s.utilityAlertsEnabled == false or s.utilityElixirAlertsEnabled == false) then
        return false
    end
    return true
end

local function HideAllElixirBarGlowOverlays()
    StopElixirBarGlowTicker()
    ElixirBarGlow.activeCount = 0
    for i = 1, #ElixirBarGlow.overlays do
        local ov = ElixirBarGlow.overlays[i]
        if ov then
            StopOverlayAnims(ov)
            ov._rec = nil
            ov._targetBtn = nil
            ov._lastStateSig = nil
            ov._lastBadgeText = nil
            ov._lastSecInt = nil
            ov:Hide()
            ov:ClearAllPoints()
        end
    end
end

local function AcquireElixirBarOverlay(idx)
    local ov = ElixirBarGlow.overlays[idx]
    if ov then return ov end
    ov = CreateFrame("Frame", nil, UIParent)
    ov:EnableMouse(false)
    ov:SetFrameStrata("MEDIUM")
    ov:SetFrameLevel(20)

    local haloFrame = CreateFrame("Frame", nil, ov)
    haloFrame:EnableMouse(false)
    haloFrame:SetAllPoints(ov)
    local haloTop = haloFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    haloTop:SetTexture(BuffGlow.GLOW_TEX); haloTop:SetBlendMode("ADD")
    haloTop:SetPoint("BOTTOM", haloFrame, "TOP", 0, -4)
    local haloBot = haloFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    haloBot:SetTexture(BuffGlow.GLOW_TEX); haloBot:SetBlendMode("ADD")
    haloBot:SetPoint("TOP", haloFrame, "BOTTOM", 0, 4)
    local haloLeft = haloFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    haloLeft:SetTexture(BuffGlow.GLOW_TEX); haloLeft:SetBlendMode("ADD")
    haloLeft:SetPoint("RIGHT", haloFrame, "LEFT", 4, 0)
    local haloRight = haloFrame:CreateTexture(nil, "OVERLAY", nil, 4)
    haloRight:SetTexture(BuffGlow.GLOW_TEX); haloRight:SetBlendMode("ADD")
    haloRight:SetPoint("LEFT", haloFrame, "RIGHT", -4, 0)

    local borderFrame = CreateFrame("Frame", nil, ov)
    borderFrame:EnableMouse(false)
    borderFrame:SetAllPoints(ov)
    local bTop = borderFrame:CreateTexture(nil, "OVERLAY", nil, 6)
    bTop:SetTexture(BuffGlow.WHITE_TEX); bTop:SetHeight(2); bTop:SetPoint("TOPLEFT", 0, 0); bTop:SetPoint("TOPRIGHT", 0, 0)
    local bBot = borderFrame:CreateTexture(nil, "OVERLAY", nil, 6)
    bBot:SetTexture(BuffGlow.WHITE_TEX); bBot:SetHeight(2); bBot:SetPoint("BOTTOMLEFT", 0, 0); bBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local bLeft = borderFrame:CreateTexture(nil, "OVERLAY", nil, 6)
    bLeft:SetTexture(BuffGlow.WHITE_TEX); bLeft:SetWidth(2); bLeft:SetPoint("TOPLEFT", 0, 0); bLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local bRight = borderFrame:CreateTexture(nil, "OVERLAY", nil, 6)
    bRight:SetTexture(BuffGlow.WHITE_TEX); bRight:SetWidth(2); bRight:SetPoint("TOPRIGHT", 0, 0); bRight:SetPoint("BOTTOMRIGHT", 0, 0)

    local iTop = borderFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    iTop:SetTexture(BuffGlow.WHITE_TEX); iTop:SetHeight(1); iTop:SetPoint("TOPLEFT", 1, -1); iTop:SetPoint("TOPRIGHT", -1, -1)
    local iBot = borderFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    iBot:SetTexture(BuffGlow.WHITE_TEX); iBot:SetHeight(1); iBot:SetPoint("BOTTOMLEFT", 1, 1); iBot:SetPoint("BOTTOMRIGHT", -1, 1)
    local iLeft = borderFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    iLeft:SetTexture(BuffGlow.WHITE_TEX); iLeft:SetWidth(1); iLeft:SetPoint("TOPLEFT", 1, -1); iLeft:SetPoint("BOTTOMLEFT", 1, 1)
    local iRight = borderFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    iRight:SetTexture(BuffGlow.WHITE_TEX); iRight:SetWidth(1); iRight:SetPoint("TOPRIGHT", -1, -1); iRight:SetPoint("BOTTOMRIGHT", -1, 1)

    local pill = CreateFrame("Frame", nil, ov)
    pill:EnableMouse(false)
    pill:SetHeight(12)
    pill:SetPoint("BOTTOM", ov, "TOP", 0, 1)
    local pillBg = pill:CreateTexture(nil, "BACKGROUND", nil, -6)
    pillBg:SetTexture(BuffGlow.WHITE_TEX); pillBg:SetAllPoints(pill)
    pillBg:SetVertexColor(0.05, 0.06, 0.09, 0.96)
    local pbTop = pill:CreateTexture(nil, "BORDER", nil, 1)
    pbTop:SetTexture(BuffGlow.WHITE_TEX); pbTop:SetHeight(1); pbTop:SetPoint("TOPLEFT", 0, 0); pbTop:SetPoint("TOPRIGHT", 0, 0)
    local pbBot = pill:CreateTexture(nil, "BORDER", nil, 1)
    pbBot:SetTexture(BuffGlow.WHITE_TEX); pbBot:SetHeight(1); pbBot:SetPoint("BOTTOMLEFT", 0, 0); pbBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local pbLeft = pill:CreateTexture(nil, "BORDER", nil, 1)
    pbLeft:SetTexture(BuffGlow.WHITE_TEX); pbLeft:SetWidth(1); pbLeft:SetPoint("TOPLEFT", 0, 0); pbLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local pbRight = pill:CreateTexture(nil, "BORDER", nil, 1)
    pbRight:SetTexture(BuffGlow.WHITE_TEX); pbRight:SetWidth(1); pbRight:SetPoint("TOPRIGHT", 0, 0); pbRight:SetPoint("BOTTOMRIGHT", 0, 0)
    local badgeTxt = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if badgeTxt.SetFont and STANDARD_TEXT_FONT then
        pcall(badgeTxt.SetFont, badgeTxt, STANDARD_TEXT_FONT, 8, "OUTLINE")
    end
    badgeTxt:SetPoint("CENTER", pill, "CENTER", 0, 0)
    badgeTxt:SetJustifyH("CENTER")
    badgeTxt:SetWordWrap(false)

    local haloAg, haloAl = CreateGlowAlphaAg(haloFrame, 0.35, 0.95, 0.60, "BOUNCE")
    local brdAg, brdAl = CreateGlowAlphaAg(borderFrame, 0.50, 1.0, 0.60, "BOUNCE")

    ov.haloFrame = haloFrame
    ov.haloEdges = { haloTop, haloBot, haloLeft, haloRight }
    ov.borderFrame = borderFrame
    ov.borderEdges = { bTop, bBot, bLeft, bRight }
    ov.rimEdges = { iTop, iBot, iLeft, iRight }
    ov.pill = pill
    ov.pillBorders = { pbTop, pbBot, pbLeft, pbRight }
    ov.badgeTxt = badgeTxt
    ov.haloAl = haloAl
    ov.brdAl = brdAl
    ov._allAnims = { haloAg, brdAg }
    ov:Hide()
    ElixirBarGlow.overlays[idx] = ov
    return ov
end

local function UpdateElixirBarBadge(ov, rec, nowMono)
    if not (ov and rec) then return end
    local isExp = (rec.isExpired == true)
    local rem = (not isExp and rec.expirationTime) and (rec.expirationTime - nowMono) or 0
    local urgent = isExp or (rem <= 60)
    local txt
    local secInt
    if isExp then
        txt = L["Expired"]
        secInt = -1
    else
        secInt = math.max(1, math.floor(rem))
        if secInt >= 60 then
            local m = math.floor(secInt / 60)
            local sc = secInt % 60
            txt = string.format("%d:%02d", m, sc)
        else
            txt = string.format("%ds", secInt)
        end
    end
    local rgb = urgent and BuffGlow.URGENT_RGB or BuffGlow.WARN_RGB
    local rim = urgent and BuffGlow.URGENT_RIM or BuffGlow.WARN_RIM
    if ov._lastBadgeText ~= txt or ov._lastSecInt ~= secInt then
        ov._lastBadgeText = txt
        ov._lastSecInt = secInt
        ov.badgeTxt:SetWidth(0)
        ov.badgeTxt:SetText(txt)
        local rawW = (ov.badgeTxt.GetStringWidth and Safe.Number(ov.badgeTxt:GetStringWidth())) or 28
        ov.pill:SetWidth(math.max(28, math.min(68, math.ceil(rawW) + 8)))
    end
    local sig = (isExp and "X" or (urgent and "U" or "W"))
    if ov._lastStateSig ~= sig then
        ov._lastStateSig = sig
        for _, t in ipairs(ov.haloEdges) do t:SetVertexColor(rgb[1], rgb[2], rgb[3], isExp and 0.85 or 0.78) end
        for _, t in ipairs(ov.borderEdges) do t:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0) end
        for _, t in ipairs(ov.rimEdges) do t:SetVertexColor(rim[1], rim[2], rim[3], 1.0) end
        for _, t in ipairs(ov.pillBorders) do t:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0) end
        ov.badgeTxt:SetTextColor(rim[1], rim[2], rim[3], 1.0)
        local dur = urgent and 0.42 or 0.65
        if ov.haloAl and ov.haloAl.SetDuration then ov.haloAl:SetDuration(dur) end
        if ov.brdAl and ov.brdAl.SetDuration then ov.brdAl:SetDuration(dur) end
        StopOverlayAnims(ov)
        for i = 1, #ov._allAnims do
            local ag = ov._allAnims[i]
            if ag and ag.Play then pcall(ag.Play, ag) end
        end
    end
end

local function EnsureElixirBarGlowTicker()
    if ElixirBarGlow.tickTimer or not (C_Timer and C_Timer.NewTicker) then return end
    ElixirBarGlow.tickTimer = C_Timer.NewTicker(1.0, function()
        if (ElixirBarGlow.activeCount or 0) <= 0 or not ShouldShowElixirBarGlows() then
            StopElixirBarGlowTicker()
            return
        end
        local now = (GetTime and GetTime()) or 0
        for i = 1, ElixirBarGlow.activeCount do
            local ov = ElixirBarGlow.overlays[i]
            local rec = ov and ov._rec
            if ov and ov:IsShown() and rec then
                if ov._targetBtn and not Safe.MethodBool(ov._targetBtn, "IsVisible") then
                    if UtilityAlertsHUD and UtilityAlertsHUD.RefreshElixirBarGlows then
                        UtilityAlertsHUD:RefreshElixirBarGlows()
                    end
                    return
                end
                if (not rec.isExpired and rec.expirationTime and (rec.expirationTime - now) <= 0)
                    or (rec.isExpired and rec.expiresShowAt and now >= rec.expiresShowAt)
                then
                    if ns.UtilityAlerts and ns.UtilityAlerts.RebuildAlerts then
                        ns.UtilityAlerts:RebuildAlerts(false)
                    elseif UtilityAlertsHUD and UtilityAlertsHUD.RefreshElixirBarGlows then
                        UtilityAlertsHUD:RefreshElixirBarGlows()
                    end
                    return
                end
                UpdateElixirBarBadge(ov, rec, now)
            end
        end
    end)
end

function UtilityAlertsHUD:RefreshElixirBarGlows()
    if not ShouldShowElixirBarGlows() then
        HideAllElixirBarGlowOverlays()
        return
    end
    local glows = (ns.UtilityAlerts and ns.UtilityAlerts.GetElixirBarGlows) and ns.UtilityAlerts:GetElixirBarGlows() or nil
    if not glows or (glows.total or 0) <= 0 or not glows.byItemID or not _G.GetActionInfo then
        HideAllElixirBarGlowOverlays()
        return
    end
    local byItem = glows.byItemID
    local now = (GetTime and GetTime()) or 0
    local usedIdx = 0
    for bIdx = 1, #ElixirBarGlow.BARS do
        local barSpec = ElixirBarGlow.BARS[bIdx]
        for slotIdx = 1, 12 do
            local btn = _G[barSpec.prefix .. slotIdx]
            if IsBagObjSafe(btn) and Safe.MethodBool(btn, "IsVisible") then
                local okSlot, rawSlot = Safe.Field(btn, "action")
                local slot = okSlot and Safe.Number(rawSlot) or nil
                if (not slot or slot <= 0) and btn.GetAttribute then
                    local okA, rawA = pcall(btn.GetAttribute, btn, "action")
                    if okA then slot = Safe.Number(rawA) end
                end
                if not slot or slot <= 0 then
                    slot = barSpec.base + slotIdx
                end
                local okI, aType, aId = pcall(_G.GetActionInfo, slot)
                if okI and Safe.String(aType) == "item" then
                    local iid = Safe.Number(aId)
                    local rec = iid and byItem[iid] or nil
                    if rec then
                        usedIdx = usedIdx + 1
                        local ov = AcquireElixirBarOverlay(usedIdx)
                        ov._rec = rec
                        ov._targetBtn = btn
                        local okBs, bStrataRaw = pcall(btn.GetFrameStrata, btn)
                        local bStrata = (okBs and Safe.String(bStrataRaw)) or "MEDIUM"
                        local okBl, bLvlRaw = pcall(btn.GetFrameLevel, btn)
                        local bLvl = math.min(9800, ((okBl and Safe.Number(bLvlRaw)) or 10) + 4)
                        ov:SetFrameStrata(bStrata)
                        ov:SetFrameLevel(bLvl)
                        ov.haloFrame:SetFrameLevel(math.max(1, bLvl - 1))
                        ov.borderFrame:SetFrameLevel(bLvl + 1)
                        ov.pill:SetFrameLevel(bLvl + 3)

                        local okW, rawW = pcall(btn.GetWidth, btn)
                        local okH, rawH = pcall(btn.GetHeight, btn)
                        local bw = (okW and Safe.Number(rawW)) or 36
                        local bh = (okH and Safe.Number(rawH)) or 36
                        ov.haloEdges[1]:SetSize(bw + 12, 10)
                        ov.haloEdges[2]:SetSize(bw + 12, 10)
                        ov.haloEdges[3]:SetSize(10, bh + 12)
                        ov.haloEdges[4]:SetSize(10, bh + 12)

                        ov:ClearAllPoints()
                        ov:SetPoint("TOPLEFT", btn, "TOPLEFT", -2, 2)
                        ov:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
                        if not ov:IsShown() then
                            ov:Show()
                            ov._lastStateSig = nil
                        end
                        UpdateElixirBarBadge(ov, rec, now)
                    end
                end
            end
        end
    end
    ElixirBarGlow.activeCount = usedIdx
    for i = usedIdx + 1, #ElixirBarGlow.overlays do
        local ov = ElixirBarGlow.overlays[i]
        if ov then
            StopOverlayAnims(ov)
            ov._rec = nil
            ov._targetBtn = nil
            ov._lastStateSig = nil
            ov._lastBadgeText = nil
            ov._lastSecInt = nil
            ov:Hide()
            ov:ClearAllPoints()
        end
    end
    if usedIdx > 0 then
        EnsureElixirBarGlowTicker()
    else
        StopElixirBarGlowTicker()
    end
end

local function ScheduleElixirBarGlowRefresh()
    if ElixirBarGlow.refreshQueued then return end
    ElixirBarGlow.refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            ElixirBarGlow.refreshQueued = false
            if UtilityAlertsHUD and UtilityAlertsHUD.RefreshElixirBarGlows then
                UtilityAlertsHUD:RefreshElixirBarGlows()
            end
        end)
    else
        ElixirBarGlow.refreshQueued = false
        if UtilityAlertsHUD and UtilityAlertsHUD.RefreshElixirBarGlows then
            UtilityAlertsHUD:RefreshElixirBarGlows()
        end
    end
end

local TargetThreat = {
    pill = nil,
    unitEventFrame = nil,
    hookedFrames = setmetatable({}, { __mode = "k" }),
    refreshQueued = false,
    _lastAnchorBar = nil,
    _lastScaleRatio = nil,
    _lastStrata = nil,
    _lastLevel = nil,
    _lastZoneKey = nil,
    _lastWidth = nil,
    WHITE_TEX = "Interface\\Buttons\\WHITE8X8",
    ZONES = {
        safe = {
            bg = { 0.03, 0.12, 0.06, 0.90 },
            border = { 0.28, 0.86, 0.44, 0.95 },
            text = { 0.42, 0.96, 0.56 },
        },
        warn = {
            bg = { 0.16, 0.11, 0.02, 0.90 },
            border = { 0.98, 0.78, 0.18, 0.96 },
            text = { 1.00, 0.85, 0.28 },
        },
        danger = {
            bg = { 0.18, 0.03, 0.03, 0.92 },
            border = { 1.00, 0.30, 0.24, 0.98 },
            text = { 1.00, 0.38, 0.32 },
        },
    },
}

local function HideTargetThreatPill()
    local p = TargetThreat.pill
    if p and p:IsShown() then
        p:Hide()
    end
end

local function ShouldShowTargetThreat()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if IsPlayerDeadOrGhostNow() then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and s.utilityTargetThreatEnabled == false then
        return false
    end
    return true
end

local function ResolveTargetHealthBar()
    local tf = _G.TargetFrame
    if not IsBagObjSafe(tf) then return nil, nil end
    if Safe.MethodBool(tf, "IsVisible") ~= true then return nil, tf end

    local hb = nil
    local okContent, content = Safe.Field(tf, "TargetFrameContent")
    if okContent and IsBagObjSafe(content) then
        local okMain, main = Safe.Field(content, "TargetFrameContentMain")
        if okMain and IsBagObjSafe(main) then
            local okHbc, hbc = Safe.Field(main, "HealthBarsContainer")
            if okHbc and IsBagObjSafe(hbc) then
                local okCand, cand = Safe.Field(hbc, "HealthBar")
                if okCand and IsBagObjSafe(cand) and Safe.MethodBool(cand, "IsVisible") == true then
                    hb = cand
                end
            end
        end
    end
    if not hb then
        local okCand, cand = Safe.Field(tf, "healthbar")
        if okCand and IsBagObjSafe(cand) and Safe.MethodBool(cand, "IsVisible") == true then
            hb = cand
        end
    end
    if not hb then
        local cand = _G.TargetFrameHealthBar
        if IsBagObjSafe(cand) and Safe.MethodBool(cand, "IsVisible") == true then
            hb = cand
        end
    end
    if not hb then return nil, tf end

    local okW, rw = pcall(hb.GetWidth, hb)
    local okH, rh = pcall(hb.GetHeight, hb)
    local w = okW and Safe.Number(rw) or 0
    local h = okH and Safe.Number(rh) or 0
    if w < 40 or h < 8 then return nil, tf end
    return hb, tf
end

local function AcquireTargetThreatPill()
    if TargetThreat.pill then return TargetThreat.pill end
    local pill = CreateFrame("Frame", "SocialCentralTargetThreatPill", UIParent)
    pill:SetSize(42, 15)
    pill:EnableMouse(false)
    if pill.SetMouseClickEnabled then pcall(pill.SetMouseClickEnabled, pill, false) end
    if pill.SetMouseMotionEnabled then pcall(pill.SetMouseMotionEnabled, pill, false) end
    pill:Hide()

    local bg = pill:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints(pill)
    bg:SetTexture(TargetThreat.WHITE_TEX)
    pill.bg = bg

    local bTop = pill:CreateTexture(nil, "BORDER", nil, 2)
    bTop:SetTexture(TargetThreat.WHITE_TEX); bTop:SetHeight(1); bTop:SetPoint("TOPLEFT", 0, 0); bTop:SetPoint("TOPRIGHT", 0, 0)
    local bBot = pill:CreateTexture(nil, "BORDER", nil, 2)
    bBot:SetTexture(TargetThreat.WHITE_TEX); bBot:SetHeight(1); bBot:SetPoint("BOTTOMLEFT", 0, 0); bBot:SetPoint("BOTTOMRIGHT", 0, 0)
    local bLeft = pill:CreateTexture(nil, "BORDER", nil, 2)
    bLeft:SetTexture(TargetThreat.WHITE_TEX); bLeft:SetWidth(1); bLeft:SetPoint("TOPLEFT", 0, 0); bLeft:SetPoint("BOTTOMLEFT", 0, 0)
    local bRight = pill:CreateTexture(nil, "BORDER", nil, 2)
    bRight:SetTexture(TargetThreat.WHITE_TEX); bRight:SetWidth(1); bRight:SetPoint("TOPRIGHT", 0, 0); bRight:SetPoint("BOTTOMRIGHT", 0, 0)
    pill.borders = { bTop, bBot, bLeft, bRight }

    local pip = pill:CreateTexture(nil, "ARTWORK", nil, 2)
    pip:SetTexture(TargetThreat.WHITE_TEX)
    pip:SetWidth(2)
    pip:SetPoint("TOPLEFT", pill, "TOPLEFT", 1, -2)
    pip:SetPoint("BOTTOMLEFT", pill, "BOTTOMLEFT", 1, 2)
    pill.pip = pip

    local fs = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local fontPath = nil
    if GameFontHighlightSmall and GameFontHighlightSmall.GetFont then
        local okF, fp = pcall(GameFontHighlightSmall.GetFont, GameFontHighlightSmall)
        if okF then fontPath = Safe.String(fp) end
    end
    fontPath = fontPath or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    pcall(fs.SetFont, fs, fontPath, 10, "OUTLINE")
    fs:SetPoint("CENTER", pill, "CENTER", 1, 0)
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(false)
    fs:SetShadowOffset(1, -1)
    pill.textFs = fs

    TargetThreat.pill = pill
    return pill
end

local function ApplyTargetThreatZone(pill, zoneKey)
    if TargetThreat._lastZoneKey == zoneKey then return end
    TargetThreat._lastZoneKey = zoneKey
    local z = TargetThreat.ZONES[zoneKey] or TargetThreat.ZONES.warn
    pill.bg:SetVertexColor(z.bg[1], z.bg[2], z.bg[3], z.bg[4])
    for i = 1, #pill.borders do
        pill.borders[i]:SetVertexColor(z.border[1], z.border[2], z.border[3], z.border[4])
    end
    pill.pip:SetVertexColor(z.border[1], z.border[2], z.border[3], 1.0)
    pill.textFs:SetTextColor(z.text[1], z.text[2], z.text[3], 1.0)
end

local function SyncTargetThreatAnchor(pill, hb)
    local okS, bStrataRaw = pcall(hb.GetFrameStrata, hb)
    local bStrata = (okS and Safe.String(bStrataRaw)) or "LOW"
    local okL, bLvlRaw = pcall(hb.GetFrameLevel, hb)
    local bLvl = math.min(9750, ((okL and Safe.Number(bLvlRaw)) or 10) + 10)

    local uiScale = (UIParent and UIParent.GetEffectiveScale and Safe.Number(Safe.Call(UIParent.GetEffectiveScale, UIParent))) or 1
    if not uiScale or uiScale <= 0 then uiScale = 1 end
    local hbScale = (hb.GetEffectiveScale and Safe.Number(Safe.Call(hb.GetEffectiveScale, hb))) or uiScale
    if not hbScale or hbScale <= 0 then hbScale = uiScale end
    local ratio = math.max(0.6, math.min(2.0, hbScale / uiScale))

    if TargetThreat._lastScaleRatio == nil or math.abs(ratio - TargetThreat._lastScaleRatio) > 0.01 then
        TargetThreat._lastScaleRatio = ratio
        pill:SetScale(ratio)
    end
    if TargetThreat._lastStrata ~= bStrata then
        TargetThreat._lastStrata = bStrata
        pill:SetFrameStrata(bStrata)
    end
    if TargetThreat._lastLevel ~= bLvl then
        TargetThreat._lastLevel = bLvl
        pill:SetFrameLevel(bLvl)
    end
    if TargetThreat._lastAnchorBar ~= hb then
        TargetThreat._lastAnchorBar = hb
        pill:ClearAllPoints()
        pill:SetPoint("CENTER", hb, "CENTER", 0, 0)
    end
end

local function ScheduleTargetThreatRefresh()
    if TargetThreat.refreshQueued then return end
    TargetThreat.refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, function()
            TargetThreat.refreshQueued = false
            if UtilityAlertsHUD and UtilityAlertsHUD.RefreshTargetThreat then
                UtilityAlertsHUD:RefreshTargetThreat()
            end
        end)
    else
        TargetThreat.refreshQueued = false
        if UtilityAlertsHUD and UtilityAlertsHUD.RefreshTargetThreat then
            UtilityAlertsHUD:RefreshTargetThreat()
        end
    end
end

local function EnsureTargetFrameHooks(tf)
    if not IsBagObjSafe(tf) or TargetThreat.hookedFrames[tf] then return end
    if not tf.HookScript then return end
    TargetThreat.hookedFrames[tf] = true
    pcall(tf.HookScript, tf, "OnShow", ScheduleTargetThreatRefresh)
    pcall(tf.HookScript, tf, "OnHide", HideTargetThreatPill)
end

function UtilityAlertsHUD:RefreshTargetThreat()
    if not ShouldShowTargetThreat() then
        HideTargetThreatPill()
        return
    end
    if not UnitDetailedThreatSituation then
        HideTargetThreatPill()
        return
    end
    if not UnitExists or Safe.Bool(Safe.Call(UnitExists, "target")) ~= true then
        HideTargetThreatPill()
        return
    end
    if UnitIsDeadOrGhost and Safe.Bool(Safe.Call(UnitIsDeadOrGhost, "target")) == true then
        HideTargetThreatPill()
        return
    end
    if UnitIsPlayer and Safe.Bool(Safe.Call(UnitIsPlayer, "target")) == true then
        HideTargetThreatPill()
        return
    end
    if UnitIsFriend and Safe.Bool(Safe.Call(UnitIsFriend, "player", "target")) == true then
        HideTargetThreatPill()
        return
    end
    if UnitCanAttack and Safe.Bool(Safe.Call(UnitCanAttack, "player", "target")) ~= true then
        HideTargetThreatPill()
        return
    end

    local hb, tf = ResolveTargetHealthBar()
    if tf then EnsureTargetFrameHooks(tf) end
    if not hb then
        HideTargetThreatPill()
        return
    end

    -- 5-value pcall: Safe.Call truncates to 3 returns, and threat values may be secret in Forever 16001.
    local ok, isTankingRaw, statusRaw, threatPctRaw, rawThreatPctRaw = pcall(UnitDetailedThreatSituation, "player", "target")
    if not ok then
        HideTargetThreatPill()
        return
    end

    local isTanking = Safe.Bool(isTankingRaw)
    local status = Safe.Number(statusRaw)
    local pctNum = Safe.Number(threatPctRaw)
    local rawPctNum = Safe.Number(rawThreatPctRaw)
    local pctSecret = Safe.IsSecret(threatPctRaw)
    local rawPctSecret = Safe.IsSecret(rawThreatPctRaw)
    local inPlayerCombat = UnitAffectingCombat and Safe.Bool(Safe.Call(UnitAffectingCombat, "player")) == true or false
    local inPetCombat = (UnitExists and Safe.Bool(Safe.Call(UnitExists, "pet")) == true)
        and (UnitAffectingCombat and Safe.Bool(Safe.Call(UnitAffectingCombat, "pet")) == true) or false
    local inMyFight = inPlayerCombat or inPetCombat

    local pill = AcquireTargetThreatPill()
    local isSecretRender = false
    local zoneKey = "safe"

    if pctNum ~= nil or rawPctNum ~= nil then
        local displayPct = (pctNum ~= nil) and pctNum or rawPctNum
        if displayPct <= 0 and isTanking ~= true and (not status or status <= 0) and not inMyFight then
            HideTargetThreatPill()
            return
        end
        local pct = math.max(0, math.min(999, math.floor(displayPct + 0.5)))
        if isTanking == true or status == 3 or pct >= 100 then
            zoneKey = "danger"
        elseif status == 2 or status == 1 or pct >= 80 then
            zoneKey = "warn"
        else
            zoneKey = "safe"
        end
        pill.textFs:SetText(string.format("%d%%", pct))
    elseif pctSecret or rawPctSecret then
        if not inMyFight then
            HideTargetThreatPill()
            return
        end
        local secretVal = pctSecret and threatPctRaw or rawThreatPctRaw
        local okFmt = pcall(pill.textFs.SetFormattedText, pill.textFs, "%.0f%%", secretVal)
        if not okFmt then
            HideTargetThreatPill()
            return
        end
        isSecretRender = true
        if isTanking == true or status == 3 then
            zoneKey = "danger"
        elseif status == 2 or status == 1 then
            zoneKey = "warn"
        elseif status == 0 then
            zoneKey = "safe"
        else
            zoneKey = "warn"
        end
    else
        HideTargetThreatPill()
        return
    end

    ApplyTargetThreatZone(pill, zoneKey)
    local txtW = isSecretRender and nil or Safe.Number(Safe.Call(pill.textFs.GetStringWidth, pill.textFs))
    local desiredW = txtW and math.max(38, math.min(62, math.floor(txtW + 16))) or 46
    if TargetThreat._lastWidth ~= desiredW then
        TargetThreat._lastWidth = desiredW
        pill:SetWidth(desiredW)
    end
    SyncTargetThreatAnchor(pill, hb)
    if not pill:IsShown() then
        pill:Show()
    end
end

function UtilityAlertsHUD:HideAllOverlays()
    HideAllBagOverlays()
    HideAllBuffGlowOverlays()
    HideAllElixirBarGlowOverlays()
    HideAllNativeIconAlerts()
    HideTargetThreatPill()
end

function UtilityAlertsHUD:RefreshNativeIconAlerts()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        HideAllNativeIconAlerts()
        return
    end
    local s = ns.db and ns.db.settings
    if s and s.utilityAlertsEnabled == false then
        HideAllNativeIconAlerts()
        return
    end
    local entries = {}
    local uiScale = (UIParent and UIParent.GetEffectiveScale and Safe.Number(Safe.Call(UIParent.GetEffectiveScale, UIParent))) or 1
    if not uiScale or uiScale <= 0 then uiScale = 1 end
    local uiRight = (UIParent and UIParent.GetRight and Safe.Number(Safe.Call(UIParent.GetRight, UIParent))) or 1280
    local uiHeight = (UIParent and UIParent.GetHeight and Safe.Number(Safe.Call(UIParent.GetHeight, UIParent))) or 720

    -- 1. Durability low (<= 25% amber / <= 10% urgent red-orange)
    local dur = (ns.UtilityAlerts and ns.UtilityAlerts.GetLowDurability) and ns.UtilityAlerts:GetLowDurability() or nil
    if dur then
        local durTarget = FindFirstVisibleGlobalButton({ "DurabilityFrame", "CharacterMicroButton" })
        if durTarget then
            local isCrit = (dur.pct <= 10)
            entries[#entries + 1] = {
                key = "durability",
                id = "durability:" .. (isCrit and "crit" or "low"),
                target = durTarget,
                text = L["Durability"] .. " · " .. (isCrit and "|cffffb4a4" or "|cffffe68a") .. tostring(dur.pct) .. "%|r",
                rgb = isCrit and BuffGlow.URGENT_RGB or BuffGlow.WARN_RGB,
                rim = isCrit and BuffGlow.URGENT_RIM or BuffGlow.WARN_RIM,
                urgent = isCrit,
            }
        end
    end

    -- 2. Bags almost full / full (<= 2 free amber / 0 or error urgent red-orange)
    local bs, bsId
    if ns.UtilityAlerts and ns.UtilityAlerts.GetLowBagSpace then
        bs, bsId = ns.UtilityAlerts:GetLowBagSpace()
    end
    if bs then
        local bpTarget = FindFirstVisibleGlobalButton({ "MainMenuBarBackpackButton" })
        if bpTarget then
            local isFull = (bs.free <= 0) or (bs.forcedByError == true)
            entries[#entries + 1] = {
                key = "bagspace",
                id = bsId,
                target = bpTarget,
                text = isFull
                    and ("|cffffb4a4" .. L["Bags full!"] .. "|r")
                    or (L["Bags"] .. " · |cffffe68a" .. tostring(bs.free) .. "|r"),
                rgb = isFull and BuffGlow.URGENT_RGB or BuffGlow.WARN_RGB,
                rim = isFull and BuffGlow.URGENT_RIM or BuffGlow.WARN_RIM,
                urgent = isFull,
            }
        end
    end

    -- 3. Unspent talent points (Level 10+)
    if (not s) or s.utilityTalentGlowEnabled ~= false then
        local unspent = GetNativeUnspentTalentPoints()
        if unspent <= 0 then
            NativeAlerts.dismissedTalentPts = nil
        elseif unspent > (NativeAlerts.dismissedTalentPts or 0) then
            local tTarget = FindFirstVisibleGlobalButton({ "PlayerSpellsMicroButton", "TalentMicroButton" })
            if tTarget then
                entries[#entries + 1] = {
                    key = "talents",
                    unspent = unspent,
                    target = tTarget,
                    text = L["Talents"] .. " · |cffffe68a+" .. tostring(unspent) .. "|r",
                    rgb = { 1.00, 0.80, 0.22 },
                    rim = { 1.00, 0.96, 0.72 },
                    urgent = false,
                }
            end
        end
    else
        NativeAlerts.dismissedTalentPts = nil
    end

    -- 4. Favorite KeepTracking spell currently turned OFF
    if (not s) or s.utilityTrackingGlowEnabled ~= false then
        local missing = (ns.KeepTracking and ns.KeepTracking.GetMissingFavoriteTracking) and ns.KeepTracking:GetMissingFavoriteTracking() or nil
        if not missing then
            NativeAlerts.dismissedTrackingId = nil
        elseif NativeAlerts.dismissedTrackingId ~= missing.spellID then
            local trkTarget = FindTrackingButtonRegion()
            if trkTarget then
                local rawNm = missing.name or L["Tracking"]
                local shortNm = (#rawNm > 20 and Compat and Compat.TruncateUtf8) and (Compat.TruncateUtf8(rawNm, 18) .. "...") or rawNm
                entries[#entries + 1] = {
                    key = "tracking",
                    spellID = missing.spellID,
                    target = trkTarget,
                    text = shortNm .. " · |cffffe68a" .. L["Off"] .. "|r",
                    rgb = { 0.98, 0.66, 0.16 },
                    rim = { 1.00, 0.92, 0.66 },
                    urgent = false,
                }
            end
        end
    else
        NativeAlerts.dismissedTrackingId = nil
    end

    local activeKeys = {}
    local groups = { up = {}, down = {} }
    local sharedBaseLvl = 25

    for _, entry in ipairs(entries) do
        activeKeys[entry.key] = true
        local ov = AcquireNativeAlertOverlay(entry.key)
        ov._entry = entry
        local tgt = entry.target
        local okW, rw = pcall(tgt.GetWidth, tgt)
        local okH, rh = pcall(tgt.GetHeight, tgt)
        local tScale = (tgt.GetEffectiveScale and Safe.Number(Safe.Call(tgt.GetEffectiveScale, tgt))) or uiScale
        if not tScale or tScale <= 0 then tScale = uiScale end
        local scaleRatio = tScale / uiScale
        local dispW = math.max(18, math.floor(((okW and Safe.Number(rw)) or 30) * scaleRatio + 0.5))
        local dispH = math.max(18, math.floor(((okH and Safe.Number(rh)) or 30) * scaleRatio + 0.5))

        local okC, rawCx, rawCy = pcall(tgt.GetCenter, tgt)
        local nCx = okC and Safe.Number(rawCx) or nil
        local nCy = okC and Safe.Number(rawCy) or nil
        local cx = nCx and (nCx * scaleRatio) or (uiRight - 100)
        local cy = nCy and (nCy * scaleRatio) or (uiHeight * 0.5)
        local dir = (cy < (uiHeight * 0.5)) and "down" or "up"
        ov._dir = dir
        ov._target = tgt

        local okBs, bStrataRaw = pcall(tgt.GetFrameStrata, tgt)
        local bStrata = (okBs and Safe.String(bStrataRaw)) or "MEDIUM"
        local okBl, bLvlRaw = pcall(tgt.GetFrameLevel, tgt)
        local bLvl = math.min(9760, ((okBl and Safe.Number(bLvlRaw)) or 10) + 6)
        if bLvl + 6 > sharedBaseLvl then sharedBaseLvl = math.min(9780, bLvl + 6) end

        ov:SetFrameStrata(bStrata)
        ov:SetFrameLevel(bLvl)
        ov.halo:SetFrameLevel(math.max(1, bLvl - 1))
        ov.brd:SetFrameLevel(bLvl + 1)
        ov:ClearAllPoints()
        ov:SetPoint("TOPLEFT", tgt, "TOPLEFT", -3, 3)
        ov:SetPoint("BOTTOMRIGHT", tgt, "BOTTOMRIGHT", 3, -3)

        local spanW = dispW + 6
        local spanH = dispH + 6
        if ov._lastSpanW ~= spanW or ov._lastSpanH ~= spanH then
            ov._lastSpanW = spanW
            ov._lastSpanH = spanH
            ov.hEdges[1]:SetSize(spanW + 12, 12)
            ov.hEdges[2]:SetSize(spanW + 12, 12)
            ov.hEdges[3]:SetSize(12, spanH + 12)
            ov.hEdges[4]:SetSize(12, spanH + 12)
        end

        local sig = tostring(entry.text) .. ":" .. tostring(entry.urgent) .. ":" .. dir
        local animSig = tostring(entry.urgent) .. ":" .. dir
        local animChanged = (ov._lastAnimSig ~= animSig)
        local wasShown = ov:IsShown()
        if ov._lastSig ~= sig or not wasShown then
            ov._lastSig = sig
            local rgb, rim = entry.rgb, entry.rim
            for _, ht in ipairs(ov.hEdges) do ht:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.85) end
            for _, bt in ipairs(ov.bEdges) do bt:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0) end
            ov.alertTipFill:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
            ov.alertShaftFill:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
            ov.alertPillAccent:SetVertexColor(rim[1], rim[2], rim[3], 1.0)
            ov.alertCloseSep:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.42)
            for _, e in ipairs(ov.alertBorderEdges) do e:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0) end
            ov.alertTxt:SetWidth(0)
            ov.alertTxt:SetText(entry.text)
            local rawTxtW = (ov.alertTxt.GetStringWidth and Safe.Number(ov.alertTxt:GetStringWidth())) or 90
            local pillW = math.max(94, math.min(238, math.ceil(rawTxtW) + 33))
            ov.alertPill:SetWidth(pillW)
            ov._pillW = pillW
        end
        if animChanged or not wasShown then
            ov._lastAnimSig = animSig
            local durSec = entry.urgent and 0.38 or 0.68
            if ov.haloAl and ov.haloAl.SetDuration then ov.haloAl:SetDuration(durSec) end
            if ov.brdAl and ov.brdAl.SetDuration then ov.brdAl:SetDuration(durSec) end
            if ov.alertTr and ov.alertTr.SetDuration then ov.alertTr:SetDuration(durSec) end
            if ov.alertTr and ov.alertTr.SetOffset then
                ov.alertTr:SetOffset(0, (dir == "down") and 4 or -4)
            end
        end

        local pillW = ov._pillW or 112
        local halfW = pillW * 0.5
        local shiftX = 0
        if (cx + halfW) > (uiRight - 8) then
            shiftX = math.floor((uiRight - 8) - (cx + halfW))
        elseif (cx - halfW) < 8 then
            shiftX = math.ceil(8 - (cx - halfW))
        end
        local maxShift = math.max(0, math.floor(halfW - 10))
        if shiftX < -maxShift then shiftX = -maxShift end
        if shiftX > maxShift then shiftX = maxShift end

        groups[dir][#groups[dir] + 1] = {
            ov = ov,
            cx = cx,
            left = cx + shiftX - halfW - 4,
            right = cx + shiftX + halfW + 4,
            shiftX = shiftX,
            pillW = pillW,
            strata = bStrata,
            animChanged = animChanged,
        }
    end

    for key, ov in pairs(NativeAlerts.overlays) do
        if not activeKeys[key] then
            HideNativeAlertOverlay(ov)
        end
    end

    if not NativeAlerts._dirs then
        NativeAlerts._dirs = { "up", "down" }
    end
    if not NativeAlerts._sortGrpFn then
        NativeAlerts._sortGrpFn = function(a, b)
            if a.cx ~= b.cx then return a.cx > b.cx end
            return a.pillW > b.pillW
        end
    end
    for _, dir in ipairs(NativeAlerts._dirs) do
        local grp = groups[dir]
        if #grp > 0 then
            table.sort(grp, NativeAlerts._sortGrpFn)
            local placed = {}
            for _, rec in ipairs(grp) do
                local rowIdx = 0
                while rowIdx < 6 do
                    local collides = false
                    for _, p in ipairs(placed) do
                        if p.rowIdx == rowIdx and rec.left < p.right and rec.right > p.left then
                            collides = true
                            break
                        end
                    end
                    if not collides then break end
                    rowIdx = rowIdx + 1
                end
                placed[#placed + 1] = { rowIdx = rowIdx, left = rec.left, right = rec.right }

                local ov = rec.ov
                local stemH = 7 + (rowIdx * 25)
                local pillStrata = rec.strata
                if not pillStrata or pillStrata == "BACKGROUND" or pillStrata == "LOW" then
                    pillStrata = "MEDIUM"
                end
                local pillBaseLvl = math.max(sharedBaseLvl, 40)
                ov.alertFrame:SetFrameStrata(pillStrata)
                ov.alertFrame:SetFrameLevel(pillBaseLvl)
                ov.alertBounce:SetFrameLevel(pillBaseLvl)
                ov.alertTipClip:SetFrameLevel(pillBaseLvl + 1)
                ov.alertStemFrame:SetFrameLevel(pillBaseLvl + 2)
                ov.alertPill:SetFrameLevel(pillBaseLvl + 10)
                ov.alertCloseBtn:SetFrameLevel(pillBaseLvl + 12)

                ov.alertFrame:ClearAllPoints()
                ov.alertTipClip:ClearAllPoints()
                ov.alertTipShadow:ClearAllPoints()
                ov.alertTipFill:ClearAllPoints()
                ov.alertShaftShadow:ClearAllPoints()
                ov.alertShaftFill:ClearAllPoints()
                ov.alertPill:ClearAllPoints()

                if dir == "down" then
                    ov.alertFrame:SetPoint("BOTTOM", ov, "TOP", 0, 5)
                    ov.alertTipClip:SetPoint("BOTTOM", ov.alertBounce, "BOTTOM", 0, 0)
                    ov.alertTipShadow:SetPoint("CENTER", ov.alertTipClip, "TOP", 0, 1)
                    ov.alertTipFill:SetPoint("CENTER", ov.alertTipClip, "TOP", 0, 1)
                    ov.alertShaftShadow:SetPoint("BOTTOM", ov.alertTipClip, "TOP", 0, 0)
                    ov.alertShaftShadow:SetHeight(stemH)
                    ov.alertShaftFill:SetPoint("BOTTOM", ov.alertTipClip, "TOP", 0, -4)
                    ov.alertShaftFill:SetHeight(stemH + 3)
                    ov.alertPill:SetPoint("BOTTOM", ov.alertBounce, "BOTTOM", rec.shiftX, 14 + (rowIdx * 25))
                else
                    ov.alertFrame:SetPoint("TOP", ov, "BOTTOM", 0, -5)
                    ov.alertTipClip:SetPoint("TOP", ov.alertBounce, "TOP", 0, 0)
                    ov.alertTipShadow:SetPoint("CENTER", ov.alertTipClip, "BOTTOM", 0, -1)
                    ov.alertTipFill:SetPoint("CENTER", ov.alertTipClip, "BOTTOM", 0, -1)
                    ov.alertShaftShadow:SetPoint("TOP", ov.alertTipClip, "BOTTOM", 0, 0)
                    ov.alertShaftShadow:SetHeight(stemH)
                    ov.alertShaftFill:SetPoint("TOP", ov.alertTipClip, "BOTTOM", 0, 4)
                    ov.alertShaftFill:SetHeight(stemH + 3)
                    ov.alertPill:SetPoint("TOP", ov.alertBounce, "TOP", rec.shiftX, -(14 + (rowIdx * 25)))
                end

                if not ov:IsShown() then
                    ov:Show()
                    if ov.haloAg and ov.haloAg.Play then pcall(ov.haloAg.Play, ov.haloAg) end
                    if ov.brdAg and ov.brdAg.Play then pcall(ov.brdAg.Play, ov.brdAg) end
                    if (not ov._closeHovered) and ov.alertAg and ov.alertAg.Play then pcall(ov.alertAg.Play, ov.alertAg) end
                elseif rec.animChanged then
                    if ov.haloAg and ov.haloAg.Stop and ov.haloAg.Play then
                        pcall(ov.haloAg.Stop, ov.haloAg)
                        pcall(ov.haloAg.Play, ov.haloAg)
                    end
                    if ov.brdAg and ov.brdAg.Stop and ov.brdAg.Play then
                        pcall(ov.brdAg.Stop, ov.brdAg)
                        pcall(ov.brdAg.Play, ov.brdAg)
                    end
                    if (not ov._closeHovered) and ov.alertAg and ov.alertAg.Stop and ov.alertAg.Play then
                        pcall(ov.alertAg.Stop, ov.alertAg)
                        pcall(ov.alertAg.Play, ov.alertAg)
                    end
                end
            end
        end
    end
end

local function ScheduleNativeIconAlertsRefresh()
    if NativeAlerts.refreshQueued then return end
    NativeAlerts.refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            NativeAlerts.refreshQueued = false
            if UtilityAlertsHUD and UtilityAlertsHUD.RefreshNativeIconAlerts then
                UtilityAlertsHUD:RefreshNativeIconAlerts()
            end
        end)
    else
        NativeAlerts.refreshQueued = false
        if UtilityAlertsHUD and UtilityAlertsHUD.RefreshNativeIconAlerts then
            UtilityAlertsHUD:RefreshNativeIconAlerts()
        end
    end
end

function UtilityAlertsHUD:RefreshExpiringBuffGlows()
    if not ShouldShowBuffGlows() then
        HideAllBuffGlowOverlays()
        return
    end
    local glows = (ns.UtilityAlerts and ns.UtilityAlerts.GetExpiringBuffGlows) and ns.UtilityAlerts:GetExpiringBuffGlows() or nil
    if not glows or (glows.total or 0) <= 0 then
        HideAllBuffGlowOverlays()
        return
    end

    local buttons = CollectBlizzardBuffButtons()
    -- Build visible icon-texture frequency map for combat-safe unique fallback.
    local iconCounts = BuffGlow._iconCountsScratch
    if not iconCounts then
        iconCounts = {}
        BuffGlow._iconCountsScratch = iconCounts
    else
        wipe(iconCounts)
    end
    for _, btn in ipairs(buttons) do
        if IsBagObjSafe(btn) and Safe.MethodBool(btn, "IsVisible") then
            local info = (type(btn.buttonInfo) == "table") and btn.buttonInfo or nil
            local tx = info and Safe.Value(info.texture) or nil
            if tx == nil then
                local okNm, rawNm = pcall(btn.GetName, btn)
                local bNm = okNm and Safe.String(rawNm) or nil
                local ir = btn.Icon or btn.icon or (bNm and bNm ~= "" and _G[bNm .. "Icon"]) or nil
                if ir and IsBagObjSafe(ir) and type(ir.GetTexture) == "function" then
                    local okT, rv = pcall(ir.GetTexture, ir)
                    if okT then tx = Safe.Value(rv) end
                end
            end
            if tx ~= nil then
                local tk = (type(tx) == "string") and tx:lower():gsub("/", "\\") or tx
                iconCounts[tk] = (iconCounts[tk] or 0) + 1
            end
        end
    end

    local now = (GetTime and GetTime()) or 0
    local uiScale = (UIParent and UIParent.GetEffectiveScale and Safe.Number(Safe.Call(UIParent.GetEffectiveScale, UIParent))) or 1
    if not uiScale or uiScale <= 0 then uiScale = 1 end
    local usedIdx = 0
    local matchedIds = BuffGlow._matchedIdsScratch
    if not matchedIds then
        matchedIds = {}
        BuffGlow._matchedIdsScratch = matchedIds
    else
        wipe(matchedIds)
    end
    BuffGlow.firstOverlay = nil
    BuffGlow.firstEntry = nil

    for _, btn in ipairs(buttons) do
        local entry = MatchBuffButtonToGlow(btn, glows, iconCounts)
        if entry and not matchedIds[entry.id] then
            matchedIds[entry.id] = true
            local okNm, rawNm = pcall(btn.GetName, btn)
            local btnName = okNm and Safe.String(rawNm) or nil
            local targetReg, iconW, iconH = FindBuffIconRegion(btn, btnName)
            if targetReg then
                local tgtScale = (targetReg.GetEffectiveScale and Safe.Number(Safe.Call(targetReg.GetEffectiveScale, targetReg))) or uiScale
                if not tgtScale or tgtScale <= 0 then tgtScale = uiScale end
                local scaleRatio = tgtScale / uiScale
                local isRectFallback = (targetReg == btn and iconH < iconW)
                local dispW = (isRectFallback and iconH or iconW) * scaleRatio
                local dispH = iconH * scaleRatio

                usedIdx = usedIdx + 1
                local ov = AcquireBuffGlowOverlay(usedIdx)
                ov._entry = entry
                ov._targetRegion = targetReg
                ov._lastIconW = dispW
                ov._lastIconH = dispH

                local okBs, bStrataRaw = pcall(btn.GetFrameStrata, btn)
                local bStrata = (okBs and Safe.String(bStrataRaw)) or "LOW"
                local okBl, bLvlRaw = pcall(btn.GetFrameLevel, btn)
                local bLvl = math.min(9800, ((okBl and Safe.Number(bLvlRaw)) or 10) + 2)
                if ov._scStrata ~= bStrata then
                    ov._scStrata = bStrata
                    ov:SetFrameStrata(bStrata)
                end
                if ov._scLvl ~= bLvl then
                    ov._scLvl = bLvl
                    ov:SetFrameLevel(bLvl)
                    ov.haloFrame:SetFrameLevel(math.max(1, bLvl - 1))
                    ov.rippleFrame:SetFrameLevel(bLvl)
                    ov.borderFrame:SetFrameLevel(bLvl + 1)
                    ov.streakFrame:SetFrameLevel(bLvl + 2)
                end

                ov:ClearAllPoints()
                if isRectFallback then
                    ov:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
                    ov:SetPoint("BOTTOMRIGHT", btn, "TOPLEFT", dispH + 3, -(dispH + 3))
                else
                    ov:SetPoint("TOPLEFT", targetReg, "TOPLEFT", -3, 3)
                    ov:SetPoint("BOTTOMRIGHT", targetReg, "BOTTOMRIGHT", 3, -3)
                end

                local isUrg = ((entry.expirationTime and (entry.expirationTime - now)) or 999) <= 60
                ApplyBuffGlowStyle(ov, isUrg, dispW, dispH)
                if not BuffGlow.firstOverlay then
                    BuffGlow.firstOverlay = ov
                    BuffGlow.firstEntry = entry
                end
            end
        end
    end

    BuffGlow.activeCount = usedIdx
    for i = usedIdx + 1, #BuffGlow.overlays do
        local ov = BuffGlow.overlays[i]
        if ov then
            StopOverlayAnims(ov)
            ov._entry = nil
            ov._targetRegion = nil
            ov._lastUrgent = nil
            ov._lastSpanW = nil
            ov._lastSpanH = nil
            ov._alertShown = nil
            ov._lastAlertSec = nil
            ov._lastAlertPillW = nil
            ov._lastAlertUrg = nil
            ov._lastAlertEntryId = nil
            ov._alertCloseHovered = nil
            if ov.alertCloseBg then ov.alertCloseBg:SetVertexColor(1, 0.35, 0.25, 0.0) end
            if ov.alertCloseBars then
                ov.alertCloseBars[1]:SetVertexColor(0.92, 0.86, 0.76, 0.88)
                ov.alertCloseBars[2]:SetVertexColor(0.92, 0.86, 0.76, 0.88)
            end
            if ov.alertFrame then
                ov.alertFrame:Hide()
                ov.alertFrame:ClearAllPoints()
            end
            ov:Hide()
            ov:ClearAllPoints()
        end
    end

    if usedIdx > 0 then
        local validIds = BuffGlow._validIdsScratch
        if not validIds then
            validIds = {}
            BuffGlow._validIdsScratch = validIds
        else
            wipe(validIds)
        end
        for i = 1, #glows.list do
            local ge = glows.list[i]
            if ge and ge.id then validIds[ge.id] = true end
        end
        for id in pairs(BuffGlow.alertFirstShownAt) do
            if not validIds[id] then BuffGlow.alertFirstShownAt[id] = nil end
        end
        for id in pairs(BuffGlow.alertAutoHidden) do
            if not validIds[id] then BuffGlow.alertAutoHidden[id] = nil end
        end
        LayoutBuffGlowAlerts(now)
        EnsureBuffGlowTicker()
        MaybeShowBuffGlowChromie()
    else
        StopBuffGlowTicker()
    end
end

local function ScheduleBuffGlowRefresh()
    if BuffGlow.refreshQueued then return end
    BuffGlow.refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            BuffGlow.refreshQueued = false
            if UtilityAlertsHUD and UtilityAlertsHUD.RefreshExpiringBuffGlows then
                UtilityAlertsHUD:RefreshExpiringBuffGlows()
            end
        end)
    else
        BuffGlow.refreshQueued = false
        if UtilityAlertsHUD and UtilityAlertsHUD.RefreshExpiringBuffGlows then
            UtilityAlertsHUD:RefreshExpiringBuffGlows()
        end
    end
end

local function InstallBuffFrameHooks()
    local bf = _G.BuffFrame
    if IsBagObjSafe(bf) and not BuffGlow.hookedFrames[bf] then
        BuffGlow.hookedFrames[bf] = true
        for _, mName in ipairs({ "UpdateAuraButtons", "Update", "UpdatePlayerBuffs" }) do
            if type(bf[mName]) == "function" then
                pcall(hooksecurefunc, bf, mName, ScheduleBuffGlowRefresh)
            end
        end
        if bf.HookScript then
            pcall(bf.HookScript, bf, "OnShow", ScheduleBuffGlowRefresh)
        end
    end
    for _, gName in ipairs({ "BuffFrame_UpdateAllBuffAnchors", "TemporaryEnchantFrame_Update" }) do
        if (not BuffGlow.hookedGlobals[gName]) and type(_G[gName]) == "function" then
            BuffGlow.hookedGlobals[gName] = true
            pcall(hooksecurefunc, gName, ScheduleBuffGlowRefresh)
        end
    end
end

local function InstallDurabilityFrameHooks()
    local df = _G.DurabilityFrame
    if IsBagObjSafe(df) and not NativeAlerts.hookedDurability[df] then
        NativeAlerts.hookedDurability[df] = true
        if df.HookScript then
            pcall(df.HookScript, df, "OnShow", ScheduleNativeIconAlertsRefresh)
            pcall(df.HookScript, df, "OnHide", ScheduleNativeIconAlertsRefresh)
        end
    end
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
        ScheduleTargetThreatRefresh()
    end)

    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        if self._hiddenForCombat or self._pendingBuild or self._pendingSecureSync then
            self._hiddenForCombat = nil
            self._pendingBuild = false
            self:Refresh()
        end
        ScheduleBuffGlowRefresh()
        ScheduleElixirBarGlowRefresh()
        ScheduleNativeIconAlertsRefresh()
        ScheduleTargetThreatRefresh()
    end)

    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            self:ApplyTheme()
            ApplyBagHintChipTheme()
        end)
    end

    InstallBagQuestTooltipHook()
    EnsureBagFrameHooks()
    InstallBuffFrameHooks()
    InstallDurabilityFrameHooks()
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        EnsureBagFrameHooks()
        InstallBuffFrameHooks()
        InstallDurabilityFrameHooks()
        local tf = _G.TargetFrame
        if tf then EnsureTargetFrameHooks(tf) end
        self:RefreshBagQuestHints()
        ScheduleBuffGlowRefresh()
        ScheduleElixirBarGlowRefresh()
        ScheduleNativeIconAlertsRefresh()
        ScheduleTargetThreatRefresh()
    end)
    ns.RegisterEvent(self, "UI_SCALE_CHANGED", function()
        ScheduleBuffGlowRefresh()
        ScheduleElixirBarGlowRefresh()
        ScheduleNativeIconAlertsRefresh()
        ScheduleTargetThreatRefresh()
    end)
    ns.RegisterEvent(self, "DISPLAY_SIZE_CHANGED", function()
        ScheduleBuffGlowRefresh()
        ScheduleElixirBarGlowRefresh()
        ScheduleNativeIconAlertsRefresh()
        ScheduleTargetThreatRefresh()
    end)
    ns.RegisterEvent(self, "ACTIONBAR_PAGE_CHANGED", ScheduleElixirBarGlowRefresh)
    ns.RegisterEvent(self, "UPDATE_BONUS_ACTIONBAR", ScheduleElixirBarGlowRefresh)
    ns.RegisterEvent(self, "ACTIONBAR_SLOT_CHANGED", ScheduleElixirBarGlowRefresh)
    ns.RegisterEvent(self, "UPDATE_INVENTORY_DURABILITY", ScheduleNativeIconAlertsRefresh)
    ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", function()
        self:RefreshBagQuestHints()
        ScheduleNativeIconAlertsRefresh()
    end)
    ns.RegisterEvent(self, "CHARACTER_POINTS_CHANGED", ScheduleNativeIconAlertsRefresh)
    ns.RegisterEvent(self, "TRAIT_CONFIG_UPDATED", ScheduleNativeIconAlertsRefresh)
    ns.RegisterEvent(self, "TRAIT_TREE_CURRENCY_INFO_UPDATED", ScheduleNativeIconAlertsRefresh)
    ns.RegisterEvent(self, "PLAYER_LEVEL_UP", ScheduleNativeIconAlertsRefresh)
    ns.RegisterEvent(self, "MINIMAP_UPDATE_TRACKING", ScheduleNativeIconAlertsRefresh)
    ns.RegisterEvent(self, "PLAYER_DEAD", function()
        HideAllBuffGlowOverlays()
        HideAllElixirBarGlowOverlays()
        HideTargetThreatPill()
        ScheduleNativeIconAlertsRefresh()
    end)
    ns.RegisterEvent(self, "PLAYER_ALIVE", function()
        ScheduleBuffGlowRefresh()
        ScheduleElixirBarGlowRefresh()
        ScheduleNativeIconAlertsRefresh()
        ScheduleTargetThreatRefresh()
    end)
    ns.RegisterEvent(self, "PLAYER_UNGHOST", function()
        ScheduleBuffGlowRefresh()
        ScheduleElixirBarGlowRefresh()
        ScheduleNativeIconAlertsRefresh()
        ScheduleTargetThreatRefresh()
    end)
    ns.RegisterEvent(self, "PLAYER_TARGET_CHANGED", function()
        self:RefreshTargetThreat()
    end)
    if not TargetThreat.unitEventFrame then
        local uf = CreateFrame("Frame")
        TargetThreat.unitEventFrame = uf
        if uf.RegisterUnitEvent then
            pcall(uf.RegisterUnitEvent, uf, "UNIT_THREAT_SITUATION_UPDATE", "player", "target")
            pcall(uf.RegisterUnitEvent, uf, "UNIT_THREAT_LIST_UPDATE", "target")
            pcall(uf.RegisterUnitEvent, uf, "UNIT_FLAGS", "target")
            pcall(uf.RegisterUnitEvent, uf, "UNIT_FACTION", "target")
            uf:SetScript("OnEvent", function()
                if ShouldShowTargetThreat() then
                    ScheduleTargetThreatRefresh()
                end
            end)
        else
            ns.RegisterEvent(self, "UNIT_THREAT_SITUATION_UPDATE", function(_, _, unit)
                local u = Safe.String(unit)
                if u == nil or u == "player" or u == "target" then
                    ScheduleTargetThreatRefresh()
                end
            end)
            ns.RegisterEvent(self, "UNIT_THREAT_LIST_UPDATE", function(_, _, unit)
                local u = Safe.String(unit)
                if u == nil or u == "target" then
                    ScheduleTargetThreatRefresh()
                end
            end)
            ns.RegisterEvent(self, "UNIT_FLAGS", function(_, _, unit)
                if Safe.String(unit) == "target" then
                    ScheduleTargetThreatRefresh()
                end
            end)
            ns.RegisterEvent(self, "UNIT_FACTION", function(_, _, unit)
                if Safe.String(unit) == "target" then
                    ScheduleTargetThreatRefresh()
                end
            end)
        end
    end
    if ns.On then
        ns:On("SETTINGS_UPDATED", function()
            self:RefreshBagQuestHints()
            ScheduleBuffGlowRefresh()
            ScheduleElixirBarGlowRefresh()
            ScheduleNativeIconAlertsRefresh()
            ScheduleTargetThreatRefresh()
        end)
    end
end

ns.UtilityAlertsHUD = UtilityAlertsHUD
table.insert(ns.modules, UtilityAlertsHUD)
