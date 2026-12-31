local ADDON_NAME, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Compat = ns.Compat
local Safe = ns.Safe

-- Keep Tracking engine integrated natively for WoW: Forever (16001).
-- Maintains the character's chosen spell-based minimap tracking (Find Herbs,
-- Find Minerals, Find Fish, Find Treasure, Hunter tracks, Sense Demons/Undead)
-- without touching Blizzard's built-in town filters.
local KeepTracking = {
    initialized = false,
    loading = true,
    blocked = false,
    tries = 0,
    ours = {},
    lastCall = nil,
    timerToken = 0,
    picker = nil,
    pickerRows = {},
    recoveryBtn = nil,
    recoverySpellID = nil,
    slashAliasRegistered = false,
}
ns.KeepTracking = KeepTracking
table.insert(ns.modules, KeepTracking)

local CHECK_DELAY = 2.0
local MAX_TRIES = 4
local ROW_BASE_H = 30
local ICON_QUESTION = 134400
local ICON_DEFAULT = "Interface\\Icons\\INV_Misc_Map_01"

local eventHost = {}
local unitEventFrame = nil
local unitEventsBound = false

local function IsInCombatNow()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end

local function SafeIsExternalLoaded()
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "KeepTracking")
        return ok and loaded == true
    end
    if IsAddOnLoaded then
        local ok, loaded = pcall(IsAddOnLoaded, "KeepTracking")
        return ok and loaded == true
    end
    return false
end

function KeepTracking:IsExternalAddonLoaded()
    return SafeIsExternalLoaded()
end

function KeepTracking:IsEnabled()
    if Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("keeptracking") then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and s.keepTrackingEnabled == false then
        return false
    end
    return true
end

function KeepTracking:IsAutoModeEnabled()
    local s = ns.db and ns.db.settings
    return (not s) or s.keepTrackingAutoMode ~= false
end

function KeepTracking:IsAnnounceEnabled()
    local s = ns.db and ns.db.settings
    return (not s) or s.keepTrackingAnnounce ~= false
end

function KeepTracking:GetCharData()
    if type(_G.SocialCentralCharDB) ~= "table" then
        return nil
    end
    if type(_G.SocialCentralCharDB.keepTracking) ~= "table" then
        _G.SocialCentralCharDB.keepTracking = { kept = {}, seeded = false }
    end
    local kt = _G.SocialCentralCharDB.keepTracking
    if type(kt.kept) ~= "table" then
        kt.kept = {}
    end
    return kt
end

local function ScanTrackingSpells()
    local list = {}
    local count = 0
    local anyActiveSpell = nil
    local numTypes = 0
    if C_Minimap and C_Minimap.GetNumTrackingTypes then
        local okN, n = pcall(C_Minimap.GetNumTrackingTypes)
        if okN then
            numTypes = Safe.Number(n) or 0
        end
    elseif GetNumTrackingTypes then
        local okN, n = pcall(GetNumTrackingTypes)
        if okN then
            numTypes = Safe.Number(n) or 0
        end
    end

    for idx = 1, numTypes do
        local infoTbl
        if C_Minimap and C_Minimap.GetTrackingInfo then
            local okI, r1, r2, r3, r4, r5, r6 = pcall(C_Minimap.GetTrackingInfo, idx)
            if okI then
                if type(r1) == "table" then
                    infoTbl = r1
                elseif type(r1) == "string" then
                    infoTbl = {
                        name = r1,
                        texture = r2,
                        active = r3,
                        category = r4,
                        subType = r5,
                        spellID = r6,
                    }
                end
            end
        elseif GetTrackingInfo then
            local okI, rawName, tex, active, cat, subType, spId = pcall(GetTrackingInfo, idx)
            local name = okI and Safe.String(rawName) or nil
            if name then
                infoTbl = {
                    name = name,
                    texture = tex,
                    active = active,
                    category = cat,
                    subType = subType,
                    spellID = spId,
                }
            end
        end

        if type(infoTbl) == "table" then
            local spellID = Safe.Number(infoTbl.spellID)
            if not spellID and C_Minimap and C_Minimap.GetTrackingFilter then
                local okF, filterTbl = pcall(C_Minimap.GetTrackingFilter, idx)
                if okF and type(filterTbl) == "table" then
                    spellID = Safe.Number(filterTbl.spellID)
                end
            end
            local rawName = Safe.String(infoTbl.name) or (spellID and ("#" .. tostring(spellID)) or "")
            local rawTex = Safe.Value(infoTbl.texture) or ICON_QUESTION
            local isActive = (Safe.Value(infoTbl.active) == true)
            local rawCat = Safe.String(infoTbl.category) or Safe.String(infoTbl.type) or ""
            local isSpellTrack = (spellID ~= nil and spellID > 0) or (rawCat:lower() == "spell")
            if spellID and spellID > 0 then
                list[spellID] = {
                    index = idx,
                    spellID = spellID,
                    name = rawName,
                    texture = rawTex,
                    active = isActive,
                }
                count = count + 1
            end
            if isActive and isSpellTrack and not anyActiveSpell then
                anyActiveSpell = {
                    index = idx,
                    spellID = (spellID and spellID > 0) and spellID or nil,
                    name = rawName,
                    texture = rawTex,
                    active = true,
                }
            end
        end
    end
    return list, count, anyActiveSpell
end

local function SortedSpellIDs(list)
    local ids = {}
    for spellID in pairs(list) do
        ids[#ids + 1] = spellID
    end
    table.sort(ids, function(a, b)
        local na = (list[a] and list[a].name) or ""
        local nb = (list[b] and list[b].name) or ""
        if na ~= nb then
            return na < nb
        end
        return a < b
    end)
    return ids
end

local function FirstMissingSpellID(list, kept)
    local found
    for spellID in pairs(kept) do
        local entry = list[spellID]
        if entry and not entry.active and (not found or spellID < found) then
            found = spellID
        end
    end
    return found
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

local function CanCastTracking()
    if IsPlayerDeadOrGhostNow() then
        return false
    end
    if IsInCombatNow() then
        return false
    end
    if UnitOnTaxi and Safe.Value(UnitOnTaxi("player")) == true then
        return false
    end
    if UnitCastingInfo and Safe.Value(UnitCastingInfo("player")) ~= nil then
        return false
    end
    if UnitChannelInfo and Safe.Value(UnitChannelInfo("player")) ~= nil then
        return false
    end
    return true
end

local function HideRecoveryButton()
    local btn = KeepTracking.recoveryBtn
    if btn and btn:IsShown() and not IsInCombatNow() then
        btn:Hide()
    end
end

local function ShowRecoveryTooltip(btn)
    local spellID = KeepTracking.recoverySpellID
    if not (btn and spellID and GameTooltip) then
        return
    end
    local kt = KeepTracking:GetCharData()
    local fallbackName = (kt and kt.kept and kt.kept[spellID]) or "?"
    GameTooltip:SetOwner(btn, (ns.Theme and ns.Theme.GetResponsiveTooltipAnchor) and ns.Theme:GetResponsiveTooltipAnchor(btn, "horizontal") or "ANCHOR_RIGHT")
    if not (GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, spellID)) then
        GameTooltip:SetText(fallbackName, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Left-click: turn tracking back on"], 0.35, 0.85, 1.0)
    GameTooltip:AddLine(L["Right-click: stop keeping this tracking"], 0.35, 0.85, 1.0)
    GameTooltip:AddLine(L["Drag (when unlocked): move this button"], 0.65, 0.72, 0.80)
    GameTooltip:Show()
end

local function ApplyRecoveryButtonTheme(btn)
    if not btn then return end
    local Theme = ns.Theme
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(btn, "surface")
    end
    local p = Theme and Theme.GetPalette and Theme:GetPalette()
    local isBlizz = Theme and Theme.IsBlizzard and Theme:IsBlizzard(p)
    if Theme and Theme.ApplyBlizzSlotBevel then
        Theme:ApplyBlizzSlotBevel(btn)
    end
    if btn._accentRing then
        if isBlizz then
            btn._accentRing:Hide()
        elseif p and p.accent then
            btn._accentRing:SetColorTexture(p.accent[1], p.accent[2], p.accent[3], 0.85)
            btn._accentRing:Show()
        end
    end
end

local function ScheduleEvaluate(delaySec)
    if not (KeepTracking:IsEnabled() and not KeepTracking:IsExternalAddonLoaded()) then
        KeepTracking.timerToken = (KeepTracking.timerToken or 0) + 1
        KeepTracking:Evaluate()
        return
    end
    if not (C_Timer and C_Timer.After) then
        return
    end
    KeepTracking.timerToken = (KeepTracking.timerToken or 0) + 1
    local token = KeepTracking.timerToken
    C_Timer.After(math.max(0.05, tonumber(delaySec) or 0.5), function()
        if KeepTracking.timerToken ~= token then
            return
        end
        KeepTracking:Evaluate()
    end)
end

function KeepTracking:SetSpellKept(spellID, spellName)
    local kt = self:GetCharData()
    if not (kt and spellID) then
        return
    end
    kt.kept[spellID] = spellName or nil
    self.tries = 0
    self.lastCall = nil
    if spellName then
        self.explicitSpellID = spellID
    else
        if self.explicitSpellID == spellID then
            self.explicitSpellID = nil
        end
        self.ours[spellID] = nil
    end
    self:Evaluate()
    self:RefreshPicker()
    if ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
    end
end

local function EnsureRecoveryButton()
    if KeepTracking.recoveryBtn then
        return KeepTracking.recoveryBtn
    end
    if IsInCombatNow() then
        return nil
    end
    local btn = CreateFrame("Button", "SocialCentralKeepTrackingButton", UIParent, "SecureActionButtonTemplate,BackdropTemplate")
    btn:SetSize(44, 44)
    btn:SetFrameStrata("MEDIUM")
    btn:SetPoint("CENTER", UIParent, "CENTER", 0, 170)
    btn:Hide()

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 4, -4)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -4, 4)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    btn.icon = icon

    local accentRing = btn:CreateTexture(nil, "OVERLAY")
    accentRing:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 3, 2)
    accentRing:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 2)
    accentRing:SetHeight(2)
    btn._accentRing = accentRing

    btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    btn:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")

    -- Rule #11 compliance: AnyUp + useOnKeyDown=false on SecureActionButtonTemplate
    btn:RegisterForClicks("AnyUp")
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetAttribute("type", "spell")
    btn:SetAttribute("type1", "spell")

    btn:HookScript("PostClick", function(_, mouseButton, down)
        if mouseButton == "RightButton" and not down and KeepTracking.recoverySpellID then
            local kt = KeepTracking:GetCharData()
            local nm = kt and kt.kept and kt.kept[KeepTracking.recoverySpellID]
            if nm and ns.Print then
                ns:Print("%s", (L["%s won't be kept active anymore."]):format(nm))
            end
            KeepTracking:SetSpellKept(KeepTracking.recoverySpellID, nil)
        end
        ScheduleEvaluate(CHECK_DELAY)
    end)

    if ns.Theme and ns.Theme.MakeMovable then
        ns.Theme:MakeMovable(btn, {
            key = "keep_tracking_btn",
            combatLock = true,
            handles = { btn },
            locked = function()
                return ns.db and ns.db.settings and ns.db.settings.keepTrackingButtonLock == true
            end,
        })
    else
        btn:SetMovable(true)
        btn:SetClampedToScreen(true)
        if btn.SetDontSavePosition then btn:SetDontSavePosition(true) end
        if btn.SetUserPlaced then btn:SetUserPlaced(false) end
        btn:RegisterForDrag("LeftButton")
        btn:HookScript("OnDragStart", function(selfBtn)
            local locked = ns.db and ns.db.settings and ns.db.settings.keepTrackingButtonLock == true
            if not locked and not IsInCombatNow() then
                selfBtn._scDragging = true
                selfBtn:StartMoving()
            end
        end)
        btn:HookScript("OnDragStop", function(selfBtn)
            if selfBtn._scDragging then
                selfBtn._scDragging = nil
                selfBtn:StopMovingOrSizing()
            end
        end)
    end
    btn:HookScript("OnEnter", ShowRecoveryTooltip)
    btn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    ApplyRecoveryButtonTheme(btn)
    KeepTracking.recoveryBtn = btn
    return btn
end

local function IsKtTutorialShown(flagKey)
    if ns.IsAccountTutorialShown and ns:IsAccountTutorialShown(flagKey) then
        return true
    end
    return (ns.db and ns.db.settings and ns.db.settings[flagKey] == true) == true
end

local function MarkKtTutorialShown(flagKey)
    if not flagKey then return end
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown(flagKey, true)
    elseif ns.db and ns.db.settings then
        ns.db.settings[flagKey] = true
    end
end

local function DisableKeepTrackingWithNotice()
    if ns.db and ns.db.settings then
        ns.db.settings.keepTrackingEnabled = false
    end
    HideRecoveryButton()
    if KeepTracking.picker and KeepTracking.picker:IsShown() then
        KeepTracking.picker:Hide()
    end
    if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
    if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
        ns.Theme:NotifyElementHiddenByChromie({
            key = "keep_tracking_disabled_tip",
            title = L["Keep Tracking"],
            howText = L["You can re-enable it anytime in Options -> AddOns -> SocialCentral -> Radar & Map -> Keep Tracking."],
            settingsTab = "radar",
            settingsSection = "keepTracking",
            isStillHidden = function()
                return ns.db and ns.db.settings and ns.db.settings.keepTrackingEnabled == false
            end,
            onReenable = function()
                if ns.db and ns.db.settings then
                    ns.db.settings.keepTrackingEnabled = true
                end
                KeepTracking.tries = 0
                KeepTracking:Evaluate()
                if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
            end,
        })
    end
end

local function MaybeShowKeepTrackingBtnChromie(btn)
    local themeRef = ns.Theme
    if not (btn and themeRef and themeRef.QueueNpcIntervention) then return end
    if themeRef.IsTutorialsDismissedAll and themeRef:IsTutorialsDismissedAll() then return end
    if IsKtTutorialShown("keepTrackingBtnTutorialShown") then return end
    local spec = {
        key = "keep_tracking_btn_intro",
        tutorialKey = "keepTrackingBtnTutorialShown",
        title = L["Chromie — Keep Tracking Button"],
        doneLabel = L["Got it, don't show again"],
        skipLabel = L["Disable Keep Tracking"],
        showSkipOnLast = true,
        defaultTarget = function() return KeepTracking.recoveryBtn end,
        isAnchorVisible = function() return (KeepTracking.recoveryBtn and KeepTracking.recoveryBtn:IsShown()) == true end,
        isStillValid = function()
            return (not IsKtTutorialShown("keepTrackingBtnTutorialShown"))
                and (KeepTracking.recoveryBtn and KeepTracking.recoveryBtn:IsShown()) == true
                and not (themeRef.IsTutorialsDismissedAll and themeRef:IsTutorialsDismissedAll())
        end,
        steps = {
            {
                title = L["Chromie — Keep Tracking Button"],
                text = L["Your chosen tracking dropped and appears here as a 1-click button. Left-click to turn it back on, right-click to stop keeping it, or drag to move it anywhere."],
                target = function() return KeepTracking.recoveryBtn end,
            },
        },
        onDisplay = function()
            MarkKtTutorialShown("keepTrackingBtnTutorialShown")
        end,
        onSkip = function()
            MarkKtTutorialShown("keepTrackingBtnTutorialShown")
            DisableKeepTrackingWithNotice()
        end,
        onClose = function()
            MarkKtTutorialShown("keepTrackingBtnTutorialShown")
        end,
    }
    if themeRef:QueueNpcIntervention(spec) then
        MarkKtTutorialShown("keepTrackingBtnTutorialShown")
    end
end

local function MaybeShowKeepTrackingPickerChromie(win)
    local themeRef = ns.Theme
    if not (win and themeRef and themeRef.QueueNpcIntervention) then return end
    if themeRef.IsTutorialsDismissedAll and themeRef:IsTutorialsDismissedAll() then return end
    if IsKtTutorialShown("keepTrackingPickerTutorialShown") then return end
    local spec = {
        key = "keep_tracking_picker_intro",
        tutorialKey = "keepTrackingPickerTutorialShown",
        title = L["Help: Keep Tracking"],
        doneLabel = L["Got it, don't show again"],
        skipLabel = L["Disable Keep Tracking"],
        showSkipOnLast = true,
        defaultTarget = function() return win end,
        isAnchorVisible = function() return (KeepTracking.picker and KeepTracking.picker:IsShown()) == true end,
        isStillValid = function()
            return (not IsKtTutorialShown("keepTrackingPickerTutorialShown"))
                and (KeepTracking.picker and KeepTracking.picker:IsShown()) == true
                and not (themeRef.IsTutorialsDismissedAll and themeRef:IsTutorialsDismissedAll())
        end,
        steps = {
            {
                title = L["Help: Keep Tracking"],
                tag = "1/2 · " .. L["Tracking Spells"],
                text = L["Pick which tracking spell this character wants kept alive (Find Herbs, Minerals, Fish, Hunter tracks...) — death, portals, and loading screens won't make you forget it again!"],
                target = function() return (KeepTracking.picker and KeepTracking.picker._listHolder) or KeepTracking.picker end,
            },
            {
                title = L["Help: Keep Tracking"],
                tag = "2/2 · " .. L["Re-apply Mode"],
                text = L["Choose automatic restoration after death/zoning or use a handy 1-click reminder button whenever your chosen track drops."],
                target = function() return (KeepTracking.picker and KeepTracking.picker._optionsBar) or KeepTracking.picker end,
            },
        },
        onDisplay = function()
            MarkKtTutorialShown("keepTrackingPickerTutorialShown")
        end,
        onSkip = function()
            MarkKtTutorialShown("keepTrackingPickerTutorialShown")
            DisableKeepTrackingWithNotice()
        end,
        onClose = function()
            MarkKtTutorialShown("keepTrackingPickerTutorialShown")
        end,
    }
    if themeRef:QueueNpcIntervention(spec) then
        MarkKtTutorialShown("keepTrackingPickerTutorialShown")
    end
end

local function ShowRecoveryButton(entry, spellID)
    if IsInCombatNow() or IsPlayerDeadOrGhostNow() then
        HideRecoveryButton()
        return
    end
    local btn = EnsureRecoveryButton()
    if not btn then
        return
    end
    if KeepTracking.recoverySpellID ~= spellID then
        KeepTracking.recoverySpellID = spellID
        btn:SetAttribute("spell", spellID)
        btn:SetAttribute("spell1", spellID)
    end
    btn.icon:SetTexture((entry and entry.texture) or ICON_QUESTION)
    ApplyRecoveryButtonTheme(btn)
    btn:Show()
    MaybeShowKeepTrackingBtnChromie(btn)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(btn) then
        ShowRecoveryTooltip(btn)
    end
end

local function RestoreMissingTracking(list, spellID)
    local entry = list[spellID]
    if not (entry and CanCastTracking()) then
        return
    end
    if (not KeepTracking:IsAutoModeEnabled()) or KeepTracking.blocked or KeepTracking.tries >= MAX_TRIES then
        ShowRecoveryButton(entry, spellID)
        return
    end
    HideRecoveryButton()
    KeepTracking.tries = (KeepTracking.tries or 0) + 1
    KeepTracking.ours[spellID] = true

    local kt = KeepTracking:GetCharData()
    local before = {}
    if kt then
        for id in pairs(kt.kept) do
            if list[id] and list[id].active then
                before[id] = true
            end
        end
    end
    KeepTracking.lastCall = { spellID = spellID, before = before }

    if C_Minimap and C_Minimap.SetTracking then
        Safe.Call(C_Minimap.SetTracking, entry.index, true)
    elseif SetTracking then
        Safe.Call(SetTracking, entry.index, true)
    end
    ScheduleEvaluate(CHECK_DELAY)
end

function KeepTracking:Evaluate()
    if self.loading or not self.initialized then
        return
    end
    if not self:IsEnabled() or self:IsExternalAddonLoaded() then
        HideRecoveryButton()
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
            ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
        end
        return
    end
    local kt = self:GetCharData()
    if not kt then
        return
    end
    if IsPlayerDeadOrGhostNow() then
        HideRecoveryButton()
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
            ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
        end
        return
    end
    local list, count, anyActiveSpell = ScanTrackingSpells()
    if count == 0 then
        HideRecoveryButton()
        if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
            ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
        end
        return
    end

    if not kt.seeded then
        kt.seeded = true
        for spellID, entry in pairs(list) do
            if entry.active then
                kt.kept[spellID] = entry.name
            end
        end
    end

    if self.lastCall then
        local nowEntry = list[self.lastCall.spellID]
        if nowEntry and nowEntry.active then
            for prevId in pairs(self.lastCall.before or {}) do
                local prevEntry = list[prevId]
                if kt.kept[prevId] and prevEntry and not prevEntry.active then
                    kt.kept[prevId] = nil
                    if ns.Print then
                        ns:Print("%s", (L["Only one tracking can stay active at a time: %s stopped being kept, %s stays active."]):format(prevEntry.name, nowEntry.name))
                    end
                end
            end
            self.lastCall = nil
            self.explicitSpellID = nil
            self:RefreshPicker()
        end
    end

    for spellID in pairs(self.ours) do
        local entry = list[spellID]
        if entry and entry.active then
            self.ours[spellID] = nil
            if self:IsAnnounceEnabled() and ns.Print then
                ns:Print("%s", (L["%s re-enabled."]):format(entry.name))
            end
        end
    end

    local explicitId = self.explicitSpellID
    if explicitId then
        if kt.kept[explicitId] and list[explicitId] and not list[explicitId].active then
            if not CanCastTracking() then
                -- Keep explicit picker selection pending until combat/casting/taxi ends
                -- so Evaluate() doesn't overwrite it with the previously active tracking spell.
                if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
                    ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
                end
                return
            end
            self.explicitSpellID = nil
            RestoreMissingTracking(list, explicitId)
            if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
                ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
            end
            return
        end
        self.explicitSpellID = nil
    end

    local activeKeptId = nil
    for spellID in pairs(kt.kept) do
        if list[spellID] and list[spellID].active then
            activeKeptId = spellID
            break
        end
    end

    if activeKeptId then
        self.tries = 0
        wipe(self.ours)
        HideRecoveryButton()
    elseif anyActiveSpell then
        -- Player manually switched to another spell-based tracking (e.g. Track Humanoids):
        -- never overwrite it or nag with "Off"; follow the player's manual selection cleanly.
        self.tries = 0
        wipe(self.ours)
        self.lastCall = nil
        HideRecoveryButton()
        if next(kt.kept) ~= nil and anyActiveSpell.spellID and anyActiveSpell.spellID > 0 and not kt.kept[anyActiveSpell.spellID] then
            local replacedNames = {}
            for oldId, oldName in pairs(kt.kept) do
                if oldId ~= anyActiveSpell.spellID then
                    replacedNames[#replacedNames + 1] = tostring((list[oldId] and list[oldId].name) or oldName or ("#" .. tostring(oldId)))
                end
            end
            kt.kept = { [anyActiveSpell.spellID] = anyActiveSpell.name }
            self:RefreshPicker()
            if self:IsAnnounceEnabled() and #replacedNames > 0 and ns.Print then
                ns:Print("%s", (L["Tracking switched to %s (replacing %s)."]):format(anyActiveSpell.name, table.concat(replacedNames, ", ")))
            end
        end
    else
        local missing = FirstMissingSpellID(list, kt.kept)
        if missing then
            RestoreMissingTracking(list, missing)
        else
            self.tries = 0
            wipe(self.ours)
            HideRecoveryButton()
        end
    end
    if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
        ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
    end
end

function KeepTracking:GetMissingFavoriteTracking()
    if self.loading or not self.initialized then
        return nil
    end
    if not self:IsEnabled() or self:IsExternalAddonLoaded() or IsPlayerDeadOrGhostNow() then
        return nil
    end
    local kt = self:GetCharData()
    if not (kt and kt.kept and next(kt.kept) ~= nil) then
        return nil
    end
    local list, count, anyActiveSpell = ScanTrackingSpells()
    if count == 0 then
        return nil
    end
    -- Never show "X · Off" alert when the player actively has another tracking spell turned on.
    if anyActiveSpell then
        return nil
    end
    local missing = FirstMissingSpellID(list, kt.kept)
    if not missing then
        return nil
    end
    local entry = list[missing]
    if not entry then
        return nil
    end
    return {
        spellID = missing,
        name = entry.name or kt.kept[missing] or L["Tracking"],
        texture = entry.texture or ICON_QUESTION,
    }
end

function KeepTracking:GetStatusSummary()
    local kt = self:GetCharData()
    local list = ScanTrackingSpells()
    if not (kt and kt.kept) then
        return {}, list
    end
    local items = {}
    local ids = {}
    for spellID in pairs(kt.kept) do
        ids[#ids + 1] = spellID
    end
    table.sort(ids)
    for _, spellID in ipairs(ids) do
        local entry = list[spellID]
        local name = (entry and entry.name) or kt.kept[spellID] or ("#" .. tostring(spellID))
        items[#items + 1] = {
            spellID = spellID,
            name = name,
            active = entry and entry.active == true or false,
            known = entry ~= nil,
            texture = entry and entry.texture or ICON_QUESTION,
        }
    end
    return items, list
end

function KeepTracking:PrintStatus()
    if not self:IsEnabled() then
        ns:PrintDisabledModuleNotice("radar", "keepTracking")
        return
    end
    local items = self:GetStatusSummary()
    if #items == 0 then
        if ns.Print then
            ns:Print("%s", L["Nothing is kept active right now. Type /sc tracking to choose."])
        end
        return
    end
    local parts = {}
    for _, item in ipairs(items) do
        local stateWord = item.active and L["active"] or L["off"]
        parts[#parts + 1] = string.format("%s (%s)", item.name, stateWord)
    end
    if ns.Print then
        ns:Print("%s", (L["Keep Tracking: %s."]):format(table.concat(parts, ", ")))
    end
end

function KeepTracking:SwitchFromExternalAddon()
    if IsInCombatNow() then
        if ns.Print then
            ns:Print("%s", L["Finish combat first before changing add-ons."])
        end
        return
    end
    local function DoSwitch()
        local pName = UnitName and UnitName("player")
        if C_AddOns and C_AddOns.DisableAddOn then
            pcall(C_AddOns.DisableAddOn, "KeepTracking", pName)
        elseif DisableAddOn then
            pcall(DisableAddOn, "KeepTracking", pName)
        end
        if ReloadUI then
            ReloadUI()
        elseif C_UI and C_UI.Reload then
            C_UI.Reload()
        end
    end
    if ns.UI and ns.UI.OpenConfirmModal then
        ns.UI:OpenConfirmModal({
            title = L["Use SocialCentral Keep Tracking Only"],
            message = L["This will disable the standalone Keep Tracking addon for this character and reload the UI so SocialCentral manages your tracking without conflicts."],
            confirmText = L["Confirm"],
            confirmVariant = "primary",
            onConfirm = DoSwitch,
        })
    else
        DoSwitch()
    end
end

local function ApplyPickerThemeAndScale(win)
    if not win then return end
    local Theme = ns.Theme
    local p = Theme and Theme.GetPalette and Theme:GetPalette()
    local isBlizz = Theme and Theme.IsBlizzard and Theme:IsBlizzard(p)
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(win, "window", p)
    end
    if win._headerFrame and Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(win._headerFrame, isBlizz and "none" or "header", p)
    end
    if win._conflictBox and Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(win._conflictBox, isBlizz and "inset" or "surface", p)
    end
    if win._optionsBar and Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(win._optionsBar, isBlizz and "inset" or "surface", p)
    end
    if win._settingsBtn and Theme and Theme.StyleButton then
        Theme:StyleButton(win._settingsBtn, "default")
        Theme:AutoFitButton(win._settingsBtn, 112, 16, 210)
    end
    if win._switchExtBtn and Theme and Theme.StyleButton then
        Theme:StyleButton(win._switchExtBtn, "primary")
        Theme:AutoFitButton(win._switchExtBtn, 120, 14, 240)
    end
    if win._closeBtn and Theme and Theme.StyleButton then
        Theme:StyleButton(win._closeBtn, "default")
    end
    if win._textSizeBtn and Theme and Theme.StyleButton then
        Theme:StyleButton(win._textSizeBtn, "default")
        if Theme.AutoFitButton then
            Theme:AutoFitButton(win._textSizeBtn, 26, 8, 42)
        end
    end
    if Theme and Theme.StyleCheckbox then
        if win._autoCb then Theme:StyleCheckbox(win._autoCb, win._autoCb._lbl) end
        if win._announceCb then Theme:StyleCheckbox(win._announceCb, win._announceCb._lbl) end
        for _, row in ipairs(KeepTracking.pickerRows or {}) do
            if row and row.label then
                Theme:StyleCheckbox(row, row.label)
            end
        end
    end
    if win._emptyText and p and p.textMuted then
        win._emptyText:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
    end
end

local function EnsurePickerRow(win, idx)
    local row = KeepTracking.pickerRows[idx]
    if row then
        return row
    end
    row = CreateFrame("CheckButton", nil, win._listHolder, "UICheckButtonTemplate")
    row:SetSize(24, 24)

    local ico = row:CreateTexture(nil, "ARTWORK")
    ico:SetSize(20, 20)
    ico:SetPoint("LEFT", row, "RIGHT", 4, 0)
    ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.ico = ico

    local label = row:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("highlight"))
    label:SetPoint("LEFT", ico, "RIGHT", 8, 0)
    label:SetPoint("RIGHT", win._listHolder, "RIGHT", -68, 0)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    row.label = label

    local stateLbl = row:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("meta"))
    stateLbl:SetPoint("RIGHT", win._listHolder, "RIGHT", -4, 0)
    stateLbl:SetJustifyH("RIGHT")
    row.stateLbl = stateLbl

    row:SetScript("OnClick", function(selfBtn)
        if not selfBtn._spellID then
            return
        end
        KeepTracking:SetSpellKept(selfBtn._spellID, selfBtn:GetChecked() and selfBtn._spellName or nil)
    end)
    row:HookScript("OnEnter", function(selfBtn)
        if not (selfBtn._spellID and GameTooltip) then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        if not (GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, selfBtn._spellID)) then
            GameTooltip:SetText(selfBtn._spellName or "?", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    row:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    KeepTracking.pickerRows[idx] = row
    return row
end

function KeepTracking:RefreshPicker()
    local win = self.picker
    if not (win and win:IsShown()) then
        return
    end
    ApplyPickerThemeAndScale(win)

    local list = ScanTrackingSpells()
    local ids = SortedSpellIDs(list)
    local kt = self:GetCharData()
    local kept = (kt and kt.kept) or {}
    local extLoaded = self:IsExternalAddonLoaded()
    local modEnabled = self:IsEnabled()

    local fontSz = (ns.Theme and ns.Theme.GetRoleFontSize and ns.Theme:GetRoleFontSize("highlight")) or 13
    local rowStep = math.max(ROW_BASE_H, math.ceil(fontSz + 16))
    local pickerW = math.max(360, math.min(500, 310 + math.max(0, (fontSz - 13) * 16)))
    win:SetWidth(pickerW)

    if win._helpBtn and win._textSizeBtn and win._closeBtn then
        win._helpBtn:ClearAllPoints()
        win._helpBtn:SetPoint("RIGHT", win._closeBtn, "LEFT", -4, 0)
        win._textSizeBtn:ClearAllPoints()
        win._textSizeBtn:SetPoint("RIGHT", win._helpBtn, "LEFT", -4, 0)
    end

    local topY = -6
    if extLoaded then
        win._conflictText:SetText(L["Standalone Keep Tracking addon is active — switch below to avoid conflicts."])
        local cH = math.max(54, math.ceil((win._conflictText:GetStringHeight() or 28) + 38))
        win._conflictBox:SetHeight(cH)
        win._conflictBox:Show()
        topY = -(cH + 10)
    elseif not modEnabled then
        win._conflictText:SetText(L["Keep Tracking is currently disabled inside SocialCentral."])
        local cH = math.max(36, math.ceil((win._conflictText:GetStringHeight() or 18) + 18))
        win._conflictBox:SetHeight(cH)
        win._switchExtBtn:Hide()
        win._conflictBox:Show()
        topY = -(cH + 10)
    else
        win._conflictBox:Hide()
    end
    if extLoaded then
        win._switchExtBtn:Show()
    end

    win._listHolder:ClearAllPoints()
    win._listHolder:SetPoint("TOPLEFT", win._body, "TOPLEFT", 10, topY)
    win._listHolder:SetPoint("TOPRIGHT", win._body, "TOPRIGHT", -10, topY)

    for i, spellID in ipairs(ids) do
        local entry = list[spellID]
        local row = EnsurePickerRow(win, i)
        row._spellID = spellID
        row._spellName = entry.name
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", win._listHolder, "TOPLEFT", 2, -((i - 1) * rowStep))
        row:SetChecked(kept[spellID] ~= nil)
        row:SetEnabled(modEnabled and not extLoaded)
        row:SetAlpha((modEnabled and not extLoaded) and 1.0 or 0.45)
        row.ico:SetTexture(entry.texture or ICON_QUESTION)
        row.label:SetText(entry.name)
        if entry.active then
            row.stateLbl:SetText("|cff4ade80" .. L["Active"] .. "|r")
        else
            row.stateLbl:SetText("|cff9da7b5" .. L["Off"] .. "|r")
        end
        row:Show()
    end
    for i = #ids + 1, #self.pickerRows do
        self.pickerRows[i]:Hide()
    end

    local listH
    if #ids > 0 then
        win._emptyText:Hide()
        listH = (#ids * rowStep) + 6
    else
        win._emptyText:Show()
        listH = math.max(52, math.ceil((win._emptyText:GetStringHeight() or 32) + 18))
    end
    win._listHolder:SetHeight(listH)

    win._autoCb:SetChecked(self:IsAutoModeEnabled())
    win._announceCb:SetChecked(self:IsAnnounceEnabled())
    local optH = math.max(66, math.ceil((win._autoCb._lbl:GetStringHeight() or 14) + (win._announceCb._lbl:GetStringHeight() or 14) + 32))
    win._optionsBar:SetHeight(optH)

    local totalH = 54 + math.abs(topY) + listH + optH + 46
    win:SetHeight(math.max(210, totalH))
end

local function EnsurePickerWindow()
    if KeepTracking.picker then
        return KeepTracking.picker
    end
    local win = CreateFrame("Frame", "SocialCentralKeepTrackingPicker", UIParent, "BackdropTemplate")
    win:SetSize(380, 270)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    win:SetClampedToScreen(true)
    win._scBlizzHeaderH = 34
    win:Hide()
    tinsert(UISpecialFrames, "SocialCentralKeepTrackingPicker")

    local hdr = CreateFrame("Frame", nil, win, "BackdropTemplate")
    hdr:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -1)
    hdr:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -1)
    hdr:SetHeight(34)
    win._headerFrame = hdr

    local icon = ns.Theme:CreateOfficialPortrait(hdr, ICON_DEFAULT, 24)
    icon:SetPoint("LEFT", hdr, "LEFT", 8, 0)

    local title = hdr:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("heading"))
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText(L["Keep Tracking"])
    win._title = title

    local closeBtn = ns.Theme:CreateCloseButton(hdr, { size = 22, onClick = function() win:Hide() end })
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -7, 0)
    win._closeBtn = closeBtn

    local helpBtn = ns.Theme:CreateHelpButton(
        hdr,
        L["Help: Keep Tracking"],
        L["Keeps your chosen tracking spell (Find Herbs, Find Minerals, Find Fish, Hunter tracks...) turned on automatically whenever it drops on death, ghost form, or loading screens."],
        L["Check which tracking spell to maintain for this character. You can switch between instant automatic re-apply or a 1-click floating button anytime."],
        20,
        {
            key = "keep_tracking_help",
            guideTopic = "keeptracking",
            target = win,
            steps = {
                {
                    title = L["Help: Keep Tracking"],
                    tag = "1/2 · " .. L["Tracking Spells"],
                    text = L["Pick which tracking spell this character wants kept alive (Find Herbs, Minerals, Fish, Hunter tracks...) — death, portals, and loading screens won't make you forget it again!"],
                    target = function() return win._listHolder or win end,
                },
                {
                    title = L["Help: Keep Tracking"],
                    tag = "2/2 · " .. L["Re-apply Mode"],
                    text = L["Choose automatic restoration after death/zoning or use a handy 1-click reminder button whenever your chosen track drops."],
                    target = function() return win._optionsBar or win end,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    win._helpBtn = helpBtn

    if ns.Theme and ns.Theme.CreateHeaderTextSizeButton then
        local aaBtn = ns.Theme:CreateHeaderTextSizeButton(hdr, {
            height = 20,
            onPick = function()
                KeepTracking:RefreshPicker()
            end,
        })
        if aaBtn then
            aaBtn:SetPoint("RIGHT", helpBtn, "LEFT", -4, 0)
            win._textSizeBtn = aaBtn
        end
    end

    local sub = win:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("caption"))
    sub:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 12, -8)
    sub:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", -12, -8)
    sub:SetJustifyH("LEFT")
    sub:SetText(L["Keep this tracking active for the current character:"])

    local body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", -2, -4)
    body:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 38)
    win._body = body

    local conflictBox = CreateFrame("Frame", nil, body, "BackdropTemplate")
    conflictBox:SetPoint("TOPLEFT", body, "TOPLEFT", 10, -4)
    conflictBox:SetPoint("TOPRIGHT", body, "TOPRIGHT", -10, -4)
    conflictBox:SetHeight(56)
    conflictBox:Hide()
    win._conflictBox = conflictBox

    local conflictText = conflictBox:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("caption"))
    conflictText:SetPoint("TOPLEFT", conflictBox, "TOPLEFT", 8, -7)
    conflictText:SetPoint("TOPRIGHT", conflictBox, "TOPRIGHT", -8, -7)
    conflictText:SetJustifyH("LEFT")
    conflictText:SetWordWrap(true)
    conflictText:SetTextColor(1.0, 0.78, 0.25)
    win._conflictText = conflictText

    local switchExtBtn = ns.Theme:CreateButton(conflictBox, 190, 20, L["Use SocialCentral Only"], "primary")
    switchExtBtn:SetPoint("BOTTOMLEFT", conflictBox, "BOTTOMLEFT", 8, 6)
    switchExtBtn:SetScript("OnClick", function() KeepTracking:SwitchFromExternalAddon() end)
    win._switchExtBtn = switchExtBtn

    local listHolder = CreateFrame("Frame", nil, body)
    listHolder:SetPoint("TOPLEFT", body, "TOPLEFT", 10, -6)
    listHolder:SetPoint("TOPRIGHT", body, "TOPRIGHT", -10, -6)
    listHolder:SetHeight(80)
    win._listHolder = listHolder

    local emptyText = listHolder:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("meta"))
    emptyText:SetPoint("TOPLEFT", listHolder, "TOPLEFT", 4, -6)
    emptyText:SetPoint("TOPRIGHT", listHolder, "TOPRIGHT", -4, -6)
    emptyText:SetJustifyH("LEFT")
    emptyText:SetWordWrap(true)
    emptyText:SetText(L["This character knows no tracking spells yet (Find Herbs requires Herbalism, Find Minerals requires Mining)."])
    emptyText:Hide()
    win._emptyText = emptyText

    local optionsBar = CreateFrame("Frame", nil, body, "BackdropTemplate")
    optionsBar:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 10, 4)
    optionsBar:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -10, 4)
    optionsBar:SetHeight(66)
    win._optionsBar = optionsBar

    local autoCb = CreateFrame("CheckButton", nil, optionsBar, "UICheckButtonTemplate")
    autoCb:SetSize(22, 22)
    autoCb:SetPoint("TOPLEFT", optionsBar, "TOPLEFT", 8, -8)
    autoCb._lbl = autoCb:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("caption"))
    autoCb._lbl:SetPoint("LEFT", autoCb, "RIGHT", 6, 0)
    autoCb._lbl:SetPoint("RIGHT", optionsBar, "RIGHT", -8, 0)
    autoCb._lbl:SetJustifyH("LEFT")
    autoCb._lbl:SetText(L["Turn tracking back on automatically"])
    autoCb:SetScript("OnClick", function(selfBtn)
        if ns.db and ns.db.settings then
            ns.db.settings.keepTrackingAutoMode = selfBtn:GetChecked() and true or false
        end
        KeepTracking.tries = 0
        KeepTracking:Evaluate()
        if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
    end)
    win._autoCb = autoCb

    local announceCb = CreateFrame("CheckButton", nil, optionsBar, "UICheckButtonTemplate")
    announceCb:SetSize(22, 22)
    announceCb:SetPoint("TOPLEFT", autoCb, "BOTTOMLEFT", 0, -4)
    announceCb._lbl = announceCb:CreateFontString(nil, "ARTWORK", ns.Theme:GetFontObject("caption"))
    announceCb._lbl:SetPoint("LEFT", announceCb, "RIGHT", 6, 0)
    announceCb._lbl:SetPoint("RIGHT", optionsBar, "RIGHT", -8, 0)
    announceCb._lbl:SetJustifyH("LEFT")
    announceCb._lbl:SetText(L["Announce in chat when re-enabled"])
    announceCb:SetScript("OnClick", function(selfBtn)
        if ns.db and ns.db.settings then
            ns.db.settings.keepTrackingAnnounce = selfBtn:GetChecked() and true or false
        end
        if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
    end)
    win._announceCb = announceCb

    local settingsBtn = ns.Theme:CreateButton(win, 140, 22, L["Settings"], "default")
    settingsBtn:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 10, 10)
    settingsBtn:SetScript("OnClick", function()
        win:Hide()
        if ns.Settings and ns.Settings.Open then
            ns.Settings:Open("radar", "keepTracking")
        end
    end)
    win._settingsBtn = settingsBtn

    if ns.Theme and ns.Theme.MakeMovable then
        ns.Theme:MakeMovable(win, {
            handles = { win, hdr, listHolder, optionsBar },
            key = "keep_tracking_picker",
        })
    end
    win:HookScript("OnShow", function()
        KeepTracking:RefreshPicker()
    end)

    KeepTracking.picker = win
    if (not KeepTracking._scThemeReg) and ns.Theme and ns.Theme.RegisterListener then
        KeepTracking._scThemeReg = true
        ns.Theme:RegisterListener(function()
            if KeepTracking.picker and KeepTracking.picker:IsShown() then
                KeepTracking:RefreshPicker()
            end
        end)
    end
    return win
end

function KeepTracking:OpenPicker()
    if ns.Theme and ns.Theme.PrepareTopOverlayModal then
        local win = EnsurePickerWindow()
        ns.Theme:PrepareTopOverlayModal(win, 845)
        win:Show()
        self:RefreshPicker()
        if win.Raise then win:Raise() end
        MaybeShowKeepTrackingPickerChromie(win)
        return win
    end
    local win = EnsurePickerWindow()
    win:Show()
    self:RefreshPicker()
    MaybeShowKeepTrackingPickerChromie(win)
    return win
end

function KeepTracking:TogglePicker()
    if self.picker and self.picker:IsShown() then
        self.picker:Hide()
    else
        self:OpenPicker()
    end
end

local function EnsureSlashAlias()
    if KeepTracking.slashAliasRegistered then
        return
    end
    if KeepTracking:IsExternalAddonLoaded() then
        return
    end
    if type(_G.SlashCmdList) ~= "table" or _G.SlashCmdList.KEEPTRACKING ~= nil then
        return
    end
    _G.SLASH_SCKEEPTRACKING1 = "/ktr"
    _G.SlashCmdList.SCKEEPTRACKING = function(msg)
        if Compat and Compat.IsModuleEnabled and not Compat.IsModuleEnabled("keeptracking") then
            if ns.PrintDisabledModuleNotice and Compat.IsAddonEnabled and Compat.IsAddonEnabled() then
                ns:PrintDisabledModuleNotice("radar", "keepTracking")
            elseif ns.Print then
                ns._allowPrintWhileDisabled = true
                ns:Print("|cffff9b3d%s|r", L["SocialCentral is currently disabled in-game. Type /sc on or open Esc -> Options -> AddOns -> SocialCentral to re-enable."])
                ns._allowPrintWhileDisabled = nil
            end
            return
        end
        local sub = (type(msg) == "string") and msg:lower():match("^%s*(%S*)") or ""
        if sub == "status" then
            KeepTracking:PrintStatus()
        elseif sub == "config" or sub == "options" or sub == "settings" then
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("radar", "keepTracking")
            end
        elseif sub == "help" or sub == "?" then
            if ns.Print then
                ns:Print("/sc tracking [status|config]")
            end
        else
            KeepTracking:TogglePicker()
        end
    end
    KeepTracking.slashAliasRegistered = true
end

local function SyncUnitSpellcastEvents()
    local want = KeepTracking:IsEnabled() and not KeepTracking:IsExternalAddonLoaded()
    if CreateFrame and not unitEventFrame then
        unitEventFrame = CreateFrame("Frame")
        if unitEventFrame and unitEventFrame.RegisterUnitEvent then
            unitEventFrame:SetScript("OnEvent", function(_, _, unit)
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                if unit == "player" then
                    ScheduleEvaluate(0.45)
                end
            end)
        else
            unitEventFrame = nil
        end
    end
    if unitEventFrame then
        if want and not unitEventsBound then
            unitEventsBound = true
            pcall(unitEventFrame.RegisterUnitEvent, unitEventFrame, "UNIT_SPELLCAST_STOP", "player")
            pcall(unitEventFrame.RegisterUnitEvent, unitEventFrame, "UNIT_SPELLCAST_CHANNEL_STOP", "player")
        elseif (not want) and unitEventsBound then
            unitEventsBound = false
            pcall(unitEventFrame.UnregisterAllEvents, unitEventFrame)
        end
    elseif want and not unitEventsBound and ns.RegisterEvent then
        unitEventsBound = true
        ns.RegisterEvent(eventHost, "UNIT_SPELLCAST_STOP", function(_, _, unit)
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            if unit == "player" then
                ScheduleEvaluate(0.45)
            end
        end)
        ns.RegisterEvent(eventHost, "UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit)
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            if unit == "player" then
                ScheduleEvaluate(0.45)
            end
        end)
    elseif (not want) and unitEventsBound and ns.UnregisterEvent then
        unitEventsBound = false
        ns.UnregisterEvent(eventHost, "UNIT_SPELLCAST_STOP")
        ns.UnregisterEvent(eventHost, "UNIT_SPELLCAST_CHANNEL_STOP")
    end
end

function KeepTracking:Init()
    if self.initialized then
        return
    end
    self.initialized = true

    if not Compat.IsAddonModuleLoaded or Compat.IsAddonModuleLoaded("keeptracking") then
        EnsureSlashAlias()
    end

    if ns.RegisterEvent then
        ns.RegisterEvent(eventHost, "PLAYER_ENTERING_WORLD", function()
            KeepTracking.loading = false
            KeepTracking.tries = 0
            ScheduleEvaluate(1.0)
        end)
        ns.RegisterEvent(eventHost, "PLAYER_LEAVING_WORLD", function()
            KeepTracking.loading = true
        end)
        ns.RegisterEvent(eventHost, "MINIMAP_UPDATE_TRACKING", function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            ScheduleEvaluate(0.45)
            KeepTracking:RefreshPicker()
        end)
        ns.RegisterEvent(eventHost, "SPELLS_CHANGED", function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            ScheduleEvaluate(0.45)
            KeepTracking:RefreshPicker()
        end)
        ns.RegisterEvent(eventHost, "PLAYER_DEAD", function()
            KeepTracking.timerToken = (KeepTracking.timerToken or 0) + 1
            KeepTracking.tries = 0
            HideRecoveryButton()
            if ns.UtilityAlertsHUD and ns.UtilityAlertsHUD.RefreshNativeIconAlerts then
                ns.UtilityAlertsHUD:RefreshNativeIconAlerts()
            end
        end)
        ns.RegisterEvent(eventHost, "PLAYER_ALIVE", function()
            KeepTracking.tries = 0
            ScheduleEvaluate(0.45)
        end)
        ns.RegisterEvent(eventHost, "PLAYER_UNGHOST", function()
            KeepTracking.tries = 0
            ScheduleEvaluate(0.45)
        end)
        ns.RegisterEvent(eventHost, "PLAYER_REGEN_ENABLED", function()
            KeepTracking.tries = 0
            ScheduleEvaluate(0.45)
        end)
        ns.RegisterEvent(eventHost, "PLAYER_CONTROL_GAINED", function()
            KeepTracking.tries = 0
            ScheduleEvaluate(0.45)
        end)
        SyncUnitSpellcastEvents()
        ns.RegisterEvent(eventHost, "ADDON_ACTION_BLOCKED", function(_, _, culprit)
            if culprit == ADDON_NAME and not KeepTracking.blocked and KeepTracking.tries > 0 then
                KeepTracking.blocked = true
                if ns.Print then
                    ns:Print("%s", L["WoW blocked automatic tracking re-apply; showing the 1-click button until /reload."])
                end
                ScheduleEvaluate(0.45)
            end
        end)
        ns.RegisterEvent(eventHost, "ADDON_ACTION_FORBIDDEN", function(_, _, culprit)
            if culprit == ADDON_NAME and not KeepTracking.blocked and KeepTracking.tries > 0 then
                KeepTracking.blocked = true
                if ns.Print then
                    ns:Print("%s", L["WoW blocked automatic tracking re-apply; showing the 1-click button until /reload."])
                end
                ScheduleEvaluate(0.45)
            end
        end)
    end

    if ns.On then
        ns:On("SETTINGS_UPDATED", function()
            SyncUnitSpellcastEvents()
            KeepTracking.tries = 0
            ScheduleEvaluate(0.25)
            KeepTracking:RefreshPicker()
        end)
        ns:On("THEME_CHANGED", function()
            ApplyRecoveryButtonTheme(KeepTracking.recoveryBtn)
            KeepTracking:RefreshPicker()
        end)
        ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
            KeepTracking:RefreshPicker()
        end)
    end

    if not IsInCombatNow() then
        self.loading = false
        ScheduleEvaluate(0.8)
    end
end
