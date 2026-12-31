local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat
local Theme = ns.Theme

local SkillComboUI = {
    initialized = false,
    managerModal = nil,
    pickerModal = nil,
    keyCaptureFrame = nil,
    comboBar = nil,
    comboBtns = {},
    barBadges = setmetatable({}, { __mode = "k" }),
    _seqStepByCombo = {},
    _bindOwner = nil,
    _appliedBindSig = nil,
    _ownBindDepth = 0,
    _suppressBindUntil = 0,
    _bindingsPending = false,
    _barSyncPending = false,
    _suggestPending = false,
    _badgeSyncPending = false,
}
ns.SkillComboUI = SkillComboUI
table.insert(ns.modules, SkillComboUI)

local MAX_COMBO_BTNS = 18
local SLOT_SIZE = 34
local SLOT_GAP = 5
local PAD = 6
local GRIP_SIZE = 16

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_DEFAULT = "Interface\\Icons\\INV_Misc_QuestionMark"
local ICON_CHROMIE = "Interface\\Icons\\INV_Misc_PocketWatch_02"
local ICON_PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local ICON_LOCK_CLOSED = "Interface\\AddOns\\SocialCentral\\Media\\lock-closed.tga"
local ICON_LOCK_OPEN = "Interface\\AddOns\\SocialCentral\\Media\\lock-open.tga"

local CLASS_HEX = {
    PALADIN = "fff58cba",
    WARRIOR = "ffc79c6e",
    ROGUE = "fffff569",
    HUNTER = "ffabd473",
    MAGE = "ff69ccf0",
    WARLOCK = "ff9482c9",
    PRIEST = "ffffffff",
    SHAMAN = "ff0070de",
    DRUID = "ffff7d0a",
}

local ACTION_BAR_PREFIXES = {
    { prefix = "ActionButton", base = 0 },
    { prefix = "MultiBarBottomLeftButton", base = 60 },
    { prefix = "MultiBarBottomRightButton", base = 48 },
    { prefix = "MultiBarRightButton", base = 24 },
    { prefix = "MultiBarLeftButton", base = 36 },
    { prefix = "MultiBar5Button", base = 144 },
    { prefix = "MultiBar6Button", base = 156 },
    { prefix = "MultiBar7Button", base = 168 },
}

local function IsCombatLocked()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end

local function GetSettings()
    return (ns.db and type(ns.db.settings) == "table") and ns.db.settings or nil
end

local function GetModifierLabel(modKey)
    if modKey == "CTRL" then
        return "Ctrl"
    elseif modKey == "ALT_SHIFT" then
        return "Alt + Shift"
    elseif modKey == "CTRL_ALT" then
        return "Ctrl + Alt"
    end
    return "Alt"
end

local function FormatCompactKey(key)
    if type(key) ~= "string" or key == "" then return "" end
    local s = key:upper()
    s = s:gsub("SHIFT%-", "S-")
    s = s:gsub("CTRL%-", "C-")
    s = s:gsub("ALT%-", "A-")
    s = s:gsub("BUTTON(%d+)", "M%1")
    s = s:gsub("NUMPAD", "N")
    s = s:gsub("MOUSEWHEELUP", "MWU")
    s = s:gsub("MOUSEWHEELDOWN", "MWD")
    s = s:gsub("BACKSPACE", "BSP")
    s = s:gsub("SPACE", "SPC")
    s = s:gsub("DELETE", "DEL")
    s = s:gsub("INSERT", "INS")
    return s
end

local function FormatComboTitle(rec, maxShown)
    local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or {}
    if #steps == 0 then
        local a = rec and rec.spellA and rec.spellA.name
        local b = rec and rec.spellB and rec.spellB.name
        if a and b then return a .. " + " .. b end
        return a or b or "?"
    end
    local limit = maxShown or 3
    local names = {}
    for i = 1, math.min(limit, #steps) do
        names[#names + 1] = steps[i].name or "?"
    end
    local out = table.concat(names, " + ")
    if #steps > limit then
        out = out .. " (+" .. tostring(#steps - limit) .. ")"
    end
    return out
end

local function GetModeDisplayName(mode)
    if mode == "smart_cycle" then
        return L["Smart Cycle (Keep Clicking)"]
    elseif mode == "sequence" then
        return L["Strict Sequence (1 -> 2 -> 3)"]
    elseif mode == "modifier" then
        return L["Modifier Key (Normal / Mod)"]
    elseif mode == "smart_target" then
        return L["Smart Target (Enemy / Ally)"]
    end
    return L["Simultaneous (Same Press)"]
end

local function GetModeShortTag(mode)
    if mode == "smart_cycle" then
        return "CIC"
    elseif mode == "sequence" then
        return "SEQ"
    elseif mode == "modifier" then
        return "MOD"
    elseif mode == "smart_target" then
        return "TGT"
    end
    return "SIM"
end

local function GetModeColor(mode)
    if mode == "smart_cycle" then
        return 0.26, 0.88, 0.60
    elseif mode == "sequence" then
        return 0.36, 0.76, 1.00
    elseif mode == "modifier" then
        return 0.96, 0.76, 0.24
    elseif mode == "smart_target" then
        return 0.34, 0.88, 0.56
    end
    return 0.98, 0.54, 0.28
end

local function SafeReadCursorSpell()
    if not GetCursorInfo then return nil end
    local ok, kind, a, b, c = pcall(GetCursorInfo)
    if not ok then return nil end
    kind = Safe.String(kind)
    a = Safe.Value(a)
    b = Safe.Value(b)
    c = Safe.Value(c)
    if kind == "spell" then
        local sid = Safe.Number(c) or Safe.Number(a)
        local bookSlot = Safe.Number(a)
        if (not sid or sid <= 0) and bookSlot and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
            local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
            local info = Safe.Call(C_SpellBook.GetSpellBookItemInfo, bookSlot, bank)
            if type(info) == "table" then
                sid = Safe.Number(info.spellID) or Safe.Number(info.actionID)
            end
        end
        local name
        if sid and sid > 0 and C_Spell and C_Spell.GetSpellName then
            name = Safe.String(Safe.Call(C_Spell.GetSpellName, sid))
        end
        if (not name or name == "") and bookSlot and C_SpellBook and C_SpellBook.GetSpellBookItemName then
            local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
            name = Safe.String(Safe.Call(C_SpellBook.GetSpellBookItemName, bookSlot, bank))
        end
        if name and name ~= "" then
            local icon = ICON_DEFAULT
            if sid and sid > 0 and C_Spell and C_Spell.GetSpellTexture then
                icon = Safe.Value(Safe.Call(C_Spell.GetSpellTexture, sid)) or ICON_DEFAULT
            end
            return {
                kind = "spell",
                spellID = sid or 0,
                bookSlot = bookSlot,
                name = name,
                icon = icon,
            }
        end
    elseif kind == "item" then
        local iid = Safe.Number(a)
        local lnk = Safe.String(b)
        local nm = lnk and lnk:match("%[(.-)%]") or nil
        if (not nm or nm == "") and iid and iid > 0 and C_Item and C_Item.GetItemNameByID then
            nm = Safe.String(Safe.Call(C_Item.GetItemNameByID, iid))
        end
        if nm and nm ~= "" then
            local icon = (iid and iid > 0 and C_Item and C_Item.GetItemIconByID and Safe.Value(Safe.Call(C_Item.GetItemIconByID, iid))) or ICON_DEFAULT
            return { kind = "item", itemID = iid or 0, name = nm, icon = icon }
        end
    elseif kind == "macro" and a and GetMacroSpell then
        local sid = Safe.Number(Safe.Call(GetMacroSpell, a))
        if sid and sid > 0 and C_Spell and C_Spell.GetSpellName then
            local name = Safe.String(Safe.Call(C_Spell.GetSpellName, sid))
            if name and name ~= "" then
                local icon = (C_Spell.GetSpellTexture and Safe.Value(Safe.Call(C_Spell.GetSpellTexture, sid))) or ICON_DEFAULT
                return { kind = "spell", spellID = sid, name = name, icon = icon }
            end
        end
    end
    return nil
end

local function IsSafeFrameObj(obj)
    if not obj or type(obj) ~= "table" then return false end
    if obj.IsForbidden then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if not okF or forb then return false end
    end
    return true
end

local function ResolveHoveredActionSlot()
    local foci
    if GetMouseFoci then
        local ok, res = pcall(GetMouseFoci)
        if ok and Safe.Value(res) and type(res) == "table" then
            foci = res
        end
    elseif GetMouseFocus then
        local ok, f = pcall(GetMouseFocus)
        if ok and IsSafeFrameObj(f) then
            foci = { f }
        end
    end
    if not foci then return nil end

    for _, focus in ipairs(foci) do
        local cur = focus
        for _ = 1, 5 do
            if not IsSafeFrameObj(cur) then break end
            local fName = cur.GetName and Safe.String(Safe.Call(cur.GetName, cur)) or nil
            if fName then
                for _, barInfo in ipairs(ACTION_BAR_PREFIXES) do
                    local idxStr = fName:match("^" .. barInfo.prefix .. "(%d+)$")
                    if idxStr then
                        local actVal = Safe.Number(cur.action)
                        if not actVal and cur.GetAttribute then
                            actVal = Safe.Number(Safe.Call(cur.GetAttribute, cur, "action"))
                        end
                        if actVal and actVal >= 1 and actVal <= 180 then
                            return actVal
                        end
                        local btnIdx = tonumber(idxStr)
                        if btnIdx and btnIdx >= 1 and btnIdx <= 12 then
                            return barInfo.base + btnIdx
                        end
                    end
                end
            end
            local actAttr = Safe.Number(cur.action)
            if not actAttr and cur.GetAttribute then
                actAttr = Safe.Number(Safe.Call(cur.GetAttribute, cur, "action"))
            end
            if actAttr and actAttr >= 1 and actAttr <= 180 then
                local tpAttr = cur.GetAttribute and Safe.String(Safe.Call(cur.GetAttribute, cur, "type"))
                if tpAttr == "action" or (fName and (fName:find("BT4Button", 1, true) or fName:find("ElvUI_Bar", 1, true) or fName:find("DominosActionButton", 1, true))) then
                    return actAttr
                end
            end
            local parent = cur.GetParent and Safe.Call(cur.GetParent, cur) or nil
            cur = parent
        end
    end
    return nil
end

local function FormatCooldownShort(sec)
    local s = tonumber(sec) or 0
    if s <= 0.05 then return "" end
    if s >= 3600 then
        return tostring(math.ceil(s / 3600)) .. "h"
    elseif s >= 60 then
        return tostring(math.ceil(s / 60)) .. "m"
    elseif s >= 3.0 then
        return tostring(math.ceil(s)) .. "s"
    end
    return string.format("%.1fs", s)
end

local function IsComboModifierHeld(modKey)
    local mk = tostring(modKey or "shift"):lower()
    if mk == "ctrl" then
        return (IsControlKeyDown and IsControlKeyDown() == true)
    elseif mk == "alt" then
        return (IsAltKeyDown and IsAltKeyDown() == true)
    end
    return (IsShiftKeyDown and IsShiftKeyDown() == true)
end

local function ClearActiveKeyboardFocusSafe()
    if GetCurrentKeyBoardFocus then
        local okF, foc = pcall(GetCurrentKeyBoardFocus)
        if okF and IsSafeFrameObj(foc) and foc.ClearFocus then
            pcall(foc.ClearFocus, foc)
        end
    end
end

local function BeginOwnBindingMutation()
    SkillComboUI._ownBindDepth = (SkillComboUI._ownBindDepth or 0) + 1
end

local function EndOwnBindingMutation()
    local d = (SkillComboUI._ownBindDepth or 1) - 1
    if d < 0 then d = 0 end
    SkillComboUI._ownBindDepth = d
    local now = (GetTime and GetTime()) or 0
    SkillComboUI._suppressBindUntil = math.max(SkillComboUI._suppressBindUntil or 0, now + 0.08)
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            if (SkillComboUI._ownBindDepth or 0) <= 0 then
                SkillComboUI._suppressBindUntil = (GetTime and GetTime() or 0) + 0.04
            end
        end)
    end
end

function SkillComboUI:EnsureCycleHeader()
    if self._cycleHeader then
        return self._cycleHeader
    end
    if IsCombatLocked() then
        return nil
    end
    local ok, hdr = pcall(CreateFrame, "Frame", "SocialCentralSkillCycleHeader", UIParent, "SecureHandlerBaseTemplate")
    if ok and hdr then
        hdr:Hide()
        self._cycleHeader = hdr
        return hdr
    end
    return nil
end

function SkillComboUI:ApplyComboAttributesToButton(btn, rec)
    if not btn or IsCombatLocked() then
        return
    end
    local isDisabled = (type(rec) ~= "table") or (rec.enabled == false)
    local exec = (not isDisabled and ns.SkillCombo and ns.SkillCombo.BuildComboExecution)
        and ns.SkillCombo:BuildComboExecution(rec)
        or { primaryMacro = "", stepMacros = {}, stepSequence = {}, isMultiStepCycle = false }

    btn:RegisterForClicks("AnyUp")
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetAttribute("type", nil)
    btn:SetAttribute("macrotext", nil)
    btn:SetAttribute("type2", nil)
    btn:SetAttribute("macrotext2", nil)
    btn._stepSequence = exec.stepSequence

    if isDisabled or not exec.primaryMacro or exec.primaryMacro == "" then
        btn:SetAttribute("scCycleCount", 0)
        btn:SetAttribute("scCycleStep", 1)
        for si = 1, 12 do
            btn:SetAttribute("scStepMacro" .. tostring(si), nil)
        end
        btn:SetAttribute("type1", nil)
        btn:SetAttribute("macrotext1", nil)
        return
    end

    if exec.isMultiStepCycle and type(exec.stepMacros) == "table" and #exec.stepMacros > 1 then
        local cnt = math.min(12, #exec.stepMacros)
        btn:SetAttribute("scCycleCount", cnt)
        btn:SetAttribute("scCycleStep", 1)
        for si = 1, 12 do
            btn:SetAttribute("scStepMacro" .. tostring(si), (si <= cnt) and exec.stepMacros[si] or nil)
        end
        btn:SetAttribute("type1", "macro")
        btn:SetAttribute("macrotext1", exec.stepMacros[1])
    else
        btn:SetAttribute("scCycleCount", 0)
        btn:SetAttribute("scCycleStep", 1)
        for si = 1, 12 do
            btn:SetAttribute("scStepMacro" .. tostring(si), nil)
        end
        btn:SetAttribute("type1", "macro")
        btn:SetAttribute("macrotext1", exec.primaryMacro)
    end
end

function SkillComboUI:SyncComboBindings()
    if IsCombatLocked() then
        self._bindingsPending = true
        return
    end
    self._bindingsPending = false
    if not SetOverrideBindingClick then
        return
    end

    local s = GetSettings()
    local addonOn = (not Compat or not Compat.IsAddonEnabled or Compat.IsAddonEnabled())
    local masterOn = addonOn and ((not s) or (s.skillComboEnabled ~= false))
    local combos = (masterOn and ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or {}

    local sigParts = {}
    local activeEntries = {}
    local explicitKeys = {}
    local function BuildKeyWithAddedModifier(baseBind, addMod)
        if type(baseBind) ~= "string" or baseBind == "" or type(addMod) ~= "string" or addMod == "" then
            return nil
        end
        local parts = {}
        local rest = baseBind:upper()
        local hasAlt, hasCtrl, hasShift = false, false, false
        while true do
            if rest:sub(1, 4) == "ALT-" then
                hasAlt = true
                rest = rest:sub(5)
            elseif rest:sub(1, 5) == "CTRL-" then
                hasCtrl = true
                rest = rest:sub(6)
            elseif rest:sub(1, 6) == "SHIFT-" then
                hasShift = true
                rest = rest:sub(7)
            else
                break
            end
        end
        if rest == "" then return nil end
        if addMod == "ALT" then
            if hasAlt then return nil end
            hasAlt = true
        elseif addMod == "CTRL" then
            if hasCtrl then return nil end
            hasCtrl = true
        elseif addMod == "SHIFT" then
            if hasShift then return nil end
            hasShift = true
        end
        if hasAlt then parts[#parts + 1] = "ALT" end
        if hasCtrl then parts[#parts + 1] = "CTRL" end
        if hasShift then parts[#parts + 1] = "SHIFT" end
        parts[#parts + 1] = rest
        return table.concat(parts, "-")
    end
    if masterOn then
        for idx = 1, math.min(MAX_COMBO_BTNS, #combos) do
            local rec = combos[idx]
            if type(rec) == "table" and rec.enabled ~= false and type(rec.keybind) == "string" and rec.keybind ~= "" then
                local exec = ns.SkillCombo:BuildComboExecution(rec)
                local body = exec and exec.primaryMacro or ""
                if body ~= "" then
                    local kb = rec.keybind:upper()
                    explicitKeys[kb] = true
                    local modKeys = {}
                    if rec.mode == "modifier" then
                        local mk = tostring(rec.modifierKey or "shift"):upper()
                        if mk ~= "SHIFT" and mk ~= "CTRL" and mk ~= "ALT" then
                            mk = "SHIFT"
                        end
                        local modOrder = {}
                        for _, cand in ipairs({ mk, "SHIFT", "CTRL", "ALT" }) do
                            local dup = false
                            for _, ex in ipairs(modOrder) do if ex == cand then dup = true break end end
                            if not dup then modOrder[#modOrder + 1] = cand end
                        end
                        local seqCount = (exec.stepSequence and #exec.stepSequence) or 2
                        local neededMods = math.max(1, math.min(3, seqCount - 1))
                        for mi = 1, neededMods do
                            local mComp = BuildKeyWithAddedModifier(kb, modOrder[mi])
                            if mComp then
                                modKeys[#modKeys + 1] = mComp
                            end
                        end
                    end
                    local stepSig = (exec.isMultiStepCycle and exec.stepMacros) and table.concat(exec.stepMacros, "~") or body
                    activeEntries[#activeEntries + 1] = { idx = idx, rec = rec, body = body, key = kb, modKeys = modKeys }
                    sigParts[#sigParts + 1] = tostring(idx) .. ":" .. tostring(rec.id) .. ":" .. kb .. ":" .. table.concat(modKeys, ",") .. ":" .. stepSig
                end
            end
        end
    end

    local desiredSig = (#sigParts > 0) and table.concat(sigParts, "|") or "NONE"
    if self._appliedBindSig == desiredSig then
        return
    end
    self._appliedBindSig = desiredSig

    if not self._bindOwner then
        self._bindOwner = CreateFrame("Frame", nil, UIParent)
    end

    BeginOwnBindingMutation()
    if ClearOverrideBindings then
        pcall(ClearOverrideBindings, self._bindOwner)
    end
    if desiredSig ~= "NONE" then
        for _, item in ipairs(activeEntries) do
            local btn = self:EnsureSecureComboButton(item.idx)
            if btn then
                self:ApplyComboAttributesToButton(btn, item.rec)
                pcall(SetOverrideBindingClick, self._bindOwner, true, item.key, btn:GetName(), "LeftButton")
                for _, mComp in ipairs(item.modKeys or {}) do
                    if not explicitKeys[mComp] then
                        pcall(SetOverrideBindingClick, self._bindOwner, true, mComp, btn:GetName(), "LeftButton")
                    end
                end
            end
        end
    end
    EndOwnBindingMutation()
end

function SkillComboUI:StopKeybindCapture()
    local cap = self.keyCaptureFrame
    if not cap then return end
    cap._onResult = nil
    if cap.EnableKeyboard then pcall(cap.EnableKeyboard, cap, false) end
    if cap.SetPropagateKeyboardInput and not IsCombatLocked() then
        pcall(cap.SetPropagateKeyboardInput, cap, true)
    end
    cap:Hide()
end

function SkillComboUI:StartKeybindCapture(labelText, currentKey, onResult)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to edit ability shortcuts."])
        return
    end
    ClearActiveKeyboardFocusSafe()

    if not self.keyCaptureFrame then
        local cap = CreateFrame("Frame", "SocialCentralSkillKeyCaptureOverlay", UIParent, "BackdropTemplate")
        cap:Hide()
        cap:SetAllPoints(UIParent)
        cap:SetFrameStrata("FULLSCREEN_DIALOG")
        cap:SetFrameLevel(995)
        cap:EnableMouse(true)
        cap:EnableMouseWheel(true)
        cap:EnableKeyboard(false)

        local dim = cap:CreateTexture(nil, "BACKGROUND")
        dim:SetAllPoints()
        dim:SetTexture(WHITE8X8)
        dim:SetVertexColor(0.02, 0.03, 0.05, 0.58)

        local box = CreateFrame("Frame", nil, cap, "BackdropTemplate")
        box._scNoBlizzHeader = true
        box:SetSize(410, 168)
        box:SetPoint("CENTER")
        box:EnableMouse(true)
        cap.box = box

        local titleFs = box:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("title"))
        titleFs:SetPoint("TOPLEFT", 16, -14)
        titleFs:SetPoint("TOPRIGHT", -16, -14)
        titleFs:SetJustifyH("CENTER")
        cap.titleFs = titleFs

        local curFs = box:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
        curFs:SetPoint("TOPLEFT", titleFs, "BOTTOMLEFT", 0, -10)
        curFs:SetPoint("TOPRIGHT", titleFs, "BOTTOMRIGHT", 0, -10)
        curFs:SetJustifyH("CENTER")
        cap.curFs = curFs

        local promptFs = box:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
        promptFs:SetPoint("TOPLEFT", curFs, "BOTTOMLEFT", 0, -10)
        promptFs:SetPoint("TOPRIGHT", curFs, "BOTTOMRIGHT", 0, -10)
        promptFs:SetJustifyH("CENTER")
        promptFs:SetWordWrap(true)
        promptFs:SetText(L["Press any key, mouse button (Middle/M4/M5), or scroll wheel now.\nPress Esc to cancel · Delete/Backspace to clear."])
        cap.promptFs = promptFs

        local clearBtn = Theme:CreateButton(box, 128, 24, L["Clear Keybind"], "danger")
        Theme:AutoFitButton(clearBtn, 110, 14, 160)
        clearBtn:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 20, 14)
        clearBtn:SetScript("OnClick", function()
            local cb = cap._onResult
            SkillComboUI:StopKeybindCapture()
            if type(cb) == "function" then cb(nil) end
        end)
        cap.clearBtn = clearBtn

        local cancelBtn = Theme:CreateButton(box, 110, 24, L["Cancel"], "default")
        Theme:AutoFitButton(cancelBtn, 94, 14, 140)
        cancelBtn:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -20, 14)
        cancelBtn:SetScript("OnClick", function()
            SkillComboUI:StopKeybindCapture()
        end)
        cap.cancelBtn = cancelBtn

        local function BuildMods()
            local mods = ""
            if IsAltKeyDown and IsAltKeyDown() then mods = mods .. "ALT-" end
            if IsControlKeyDown and IsControlKeyDown() then mods = mods .. "CTRL-" end
            if IsShiftKeyDown and IsShiftKeyDown() then mods = mods .. "SHIFT-" end
            return mods
        end

        local function CompleteWithKey(fullKey)
            local cb = cap._onResult
            SkillComboUI:StopKeybindCapture()
            if type(cb) == "function" then
                cb(fullKey)
            end
        end

        cap:SetScript("OnKeyDown", function(_, key)
            local k = tostring(key or ""):upper()
            if k == "" or k == "LSHIFT" or k == "RSHIFT" or k == "LCTRL" or k == "RCTRL" or k == "LALT" or k == "RALT" or k == "UNKNOWN" then
                return
            end
            if k == "ESCAPE" then
                SkillComboUI:StopKeybindCapture()
                return
            end
            if k == "DELETE" or k == "BACKSPACE" then
                CompleteWithKey(nil)
                return
            end
            CompleteWithKey(BuildMods() .. k)
        end)

        cap:SetScript("OnMouseDown", function(_, mouseBtn)
            local mb = tostring(mouseBtn or "")
            if mb == "LeftButton" or mb == "RightButton" then
                return
            end
            local norm = mb:upper()
            if norm == "MIDDLEBUTTON" then norm = "BUTTON3" end
            if norm ~= "" then
                CompleteWithKey(BuildMods() .. norm)
            end
        end)

        cap:SetScript("OnMouseWheel", function(_, delta)
            local wk = (tonumber(delta) or 0) > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"
            CompleteWithKey(BuildMods() .. wk)
        end)

        cap:HookScript("OnHide", function()
            cap._onResult = nil
            if cap.EnableKeyboard then pcall(cap.EnableKeyboard, cap, false) end
            if cap.SetPropagateKeyboardInput and not IsCombatLocked() then
                pcall(cap.SetPropagateKeyboardInput, cap, true)
            end
        end)

        self.keyCaptureFrame = cap
    end

    local cap = self.keyCaptureFrame
    local p = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(cap.box, "window", p)
    end
    if cap.titleFs and p then
        local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
        cap.titleFs:SetTextColor(gc[1], gc[2], gc[3])
    end
    Theme:StyleButton(cap.clearBtn, "danger")
    Theme:StyleButton(cap.cancelBtn, "default")

    cap.titleFs:SetText(string.format(L["Bind Key: %s"], tostring(labelText or L["Shortcut"])))
    cap.curFs:SetText((currentKey and currentKey ~= "")
        and ("|cff3fb950" .. string.format(L["Current keybind: %s"], currentKey) .. "|r")
        or ("|cff9da7b5" .. L["Current keybind: None"] .. "|r"))
    cap._onResult = onResult
    cap:SetFrameStrata("FULLSCREEN_DIALOG")
    cap:SetFrameLevel(995)
    cap:EnableKeyboard(true)
    if cap.SetPropagateKeyboardInput and not IsCombatLocked() then
        pcall(cap.SetPropagateKeyboardInput, cap, false)
    end
    cap:Show()
    cap:Raise()
end

function SkillComboUI:CompleteLinkToOfficialSlot(rec, targetSlot)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to drag or place shortcuts on official action bars."])
        return false
    end
    if not (rec and targetSlot and ns.SkillCombo and ns.SkillCombo.LinkComboToOfficialSlot) then
        return false
    end
    local ok, slotBind, updatedRec = ns.SkillCombo:LinkComboToOfficialSlot(rec.id, targetSlot)
    if not ok then
        return false
    end
    local comboTitle = FormatComboTitle(rec, 2)
    if slotBind and slotBind ~= "" then
        ns:Print(string.format(L["%s linked to Official Slot #%d (Key: %s)! Press %s anytime to cast the combo."], comboTitle, targetSlot, slotBind, slotBind))
    else
        ns:Print(string.format(L["%s linked to Official Slot #%d! Bind a key now so pressing it fires your combo."], comboTitle, targetSlot))
        SkillComboUI:StartKeybindCapture(comboTitle, updatedRec and updatedRec.keybind, function(newKey)
            if newKey and ns.SkillCombo and ns.SkillCombo.SetComboKeybind then
                ns.SkillCombo:SetComboKeybind(rec.id, newKey)
            end
        end)
    end
    return true
end

function SkillComboUI:EnsureDragGhost()
    if self._dragGhost then
        return self._dragGhost
    end
    local g = CreateFrame("Frame", nil, UIParent)
    g:Hide()
    g:SetSize(34, 34)
    g:SetFrameStrata("TOOLTIP")
    g:SetFrameLevel(200)
    g:EnableMouse(false)

    local icoA = g:CreateTexture(nil, "ARTWORK")
    icoA:SetAllPoints()
    icoA:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icoA:SetAlpha(0.92)
    g.icoA = icoA

    local icoB = g:CreateTexture(nil, "OVERLAY")
    icoB:SetSize(15, 15)
    icoB:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 2, -2)
    icoB:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    g.icoB = icoB

    local tag = g:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    tag:SetPoint("TOPLEFT", g, "TOPLEFT", 1, -1)
    tag:SetText("2x")
    tag:SetTextColor(1.0, 0.86, 0.30)
    g.tag = tag

    self._dragGhost = g
    return g
end

function SkillComboUI:StartDragComboToOfficialBar(rec)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to drag or place shortcuts on official action bars."])
        return
    end
    if not rec then return end
    self._draggingCombo = rec
    local g = self:EnsureDragGhost()
    local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or {}
    local firstSt = steps[1] or rec.spellA
    local secondSt = steps[2] or rec.spellB or firstSt
    g.icoA:SetTexture((firstSt and firstSt.icon) or ICON_DEFAULT)
    g.icoB:SetTexture((secondSt and secondSt.icon) or ICON_DEFAULT)
    if g.tag then
        g.tag:SetText(tostring(math.max(2, #steps)) .. "x")
    end
    if not self._dragGhostOnUpdateFn then
        self._dragGhostOnUpdateFn = function(selfG)
            if not GetCursorPosition then return end
            local cx, cy = GetCursorPosition()
            local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
            if scale <= 0 then scale = 1 end
            selfG:ClearAllPoints()
            selfG:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (cx or 0) / scale, (cy or 0) / scale)
        end
    end
    g:SetScript("OnUpdate", self._dragGhostOnUpdateFn)
    g:Show()
end

function SkillComboUI:FinishComboBarDrag(cancelOnly)
    local rec = self._draggingCombo
    self._draggingCombo = nil
    if self._dragGhost then
        self._dragGhost:SetScript("OnUpdate", nil)
        self._dragGhost:Hide()
    end
    if cancelOnly or not rec or IsCombatLocked() then
        return
    end
    local targetSlot = ResolveHoveredActionSlot()
    if targetSlot then
        self:CompleteLinkToOfficialSlot(rec, targetSlot)
    end
end

function SkillComboUI:StopOfficialSlotPick()
    self._slotPickCombo = nil
    if self._slotPickBanner then
        if self._slotPickBanner.EnableKeyboard then
            pcall(self._slotPickBanner.EnableKeyboard, self._slotPickBanner, false)
        end
        if self._slotPickBanner.SetPropagateKeyboardInput and not IsCombatLocked() then
            pcall(self._slotPickBanner.SetPropagateKeyboardInput, self._slotPickBanner, true)
        end
        self._slotPickBanner:Hide()
    end
    if self._slotPickReopenModal and self.managerModal then
        self._slotPickReopenModal = nil
        if not IsCombatLocked() then
            self.managerModal:Show()
            self.managerModal:Raise()
            self.managerModal:RefreshCombineState()
            self.managerModal:RefreshMyList()
        end
    end
end

function SkillComboUI:StartOfficialSlotPick(rec, reopenModal)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to drag or place shortcuts on official action bars."])
        return
    end
    if not rec then return end
    self._slotPickCombo = rec
    self._slotPickReopenModal = (reopenModal == true)
    if reopenModal and self.managerModal and self.managerModal:IsShown() then
        self.managerModal:Hide()
    end

    if not self._slotPickBanner then
        local b = CreateFrame("Frame", "SocialCentralOfficialSlotPickBanner", UIParent, "BackdropTemplate")
        b:Hide()
        b:SetSize(460, 56)
        b:SetPoint("TOP", UIParent, "TOP", 0, -90)
        b:SetFrameStrata("FULLSCREEN_DIALOG")
        b:SetFrameLevel(990)
        b:EnableKeyboard(false)

        local lbl = b:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
        lbl:SetPoint("LEFT", b, "LEFT", 14, 0)
        lbl:SetPoint("RIGHT", b, "RIGHT", -104, 0)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(true)
        b.lbl = lbl

        local cancelBtn = Theme:CreateButton(b, 78, 24, L["Cancel"], "default")
        cancelBtn:SetPoint("RIGHT", b, "RIGHT", -12, 0)
        cancelBtn:SetScript("OnClick", function()
            SkillComboUI:StopOfficialSlotPick()
        end)
        b.cancelBtn = cancelBtn

        b:SetScript("OnKeyDown", function(_, key)
            if tostring(key or ""):upper() == "ESCAPE" then
                SkillComboUI:StopOfficialSlotPick()
            end
        end)
        b:HookScript("OnHide", function()
            if b.EnableKeyboard then pcall(b.EnableKeyboard, b, false) end
            if b.SetPropagateKeyboardInput and not IsCombatLocked() then
                pcall(b.SetPropagateKeyboardInput, b, true)
            end
        end)
        self._slotPickBanner = b
    end

    local b = self._slotPickBanner
    local p = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(b, "window", p)
    end
    Theme:StyleButton(b.cancelBtn, "default")
    b.lbl:SetText(string.format(L["Click any Blizzard Action Bar slot now to place %s (Esc cancels)."], FormatComboTitle(rec, 2)))
    local lblH = math.ceil((b.lbl.GetStringHeight and b.lbl:GetStringHeight()) or 18)
    b:SetHeight(math.max(56, lblH + 24))
    b:EnableKeyboard(true)
    if b.SetPropagateKeyboardInput and not IsCombatLocked() then
        pcall(b.SetPropagateKeyboardInput, b, false)
    end
    b:Show()
    b:Raise()
end

function SkillComboUI:EnsureSecureComboButton(idx)
    if self.comboBtns[idx] then
        return self.comboBtns[idx]
    end
    if IsCombatLocked() then
        self._barSyncPending = true
        return nil
    end

    local bar = self:EnsureComboBar()
    if not bar then
        return nil
    end
    local bName = "SocialCentralSkillComboBtn" .. tostring(idx)
    local btn = CreateFrame("Button", bName, bar, "SecureActionButtonTemplate")
    btn:SetSize(SLOT_SIZE, SLOT_SIZE)
    btn:RegisterForClicks("AnyUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetAttribute("type1", "macro")
    btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    btn:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(WHITE8X8)
    bg:SetVertexColor(0.06, 0.08, 0.11, 0.94)
    btn.bg = bg

    local bTop = btn:CreateTexture(nil, "BORDER")
    bTop:SetHeight(1)
    bTop:SetPoint("TOPLEFT", 0, 0)
    bTop:SetPoint("TOPRIGHT", 0, 0)
    bTop:SetTexture(WHITE8X8)
    btn.bTop = bTop

    local bBot = btn:CreateTexture(nil, "BORDER")
    bBot:SetHeight(1)
    bBot:SetPoint("BOTTOMLEFT", 0, 0)
    bBot:SetPoint("BOTTOMRIGHT", 0, 0)
    bBot:SetTexture(WHITE8X8)
    btn.bBot = bBot

    local bLeft = btn:CreateTexture(nil, "BORDER")
    bLeft:SetWidth(1)
    bLeft:SetPoint("TOPLEFT", 0, 0)
    bLeft:SetPoint("BOTTOMLEFT", 0, 0)
    bLeft:SetTexture(WHITE8X8)
    btn.bLeft = bLeft

    local bRight = btn:CreateTexture(nil, "BORDER")
    bRight:SetWidth(1)
    bRight:SetPoint("TOPRIGHT", 0, 0)
    bRight:SetPoint("BOTTOMRIGHT", 0, 0)
    bRight:SetTexture(WHITE8X8)
    btn.bRight = bRight

    local icoA = btn:CreateTexture(nil, "ARTWORK", nil, 0)
    icoA:SetPoint("TOPLEFT", 2, -2)
    icoA:SetPoint("BOTTOMRIGHT", -2, 2)
    icoA:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icoA = icoA

    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetAllPoints(icoA)
    cd:SetDrawEdge(false)
    btn.cooldown = cd

    local fontPath = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local cdOverlay = CreateFrame("Frame", nil, btn)
    cdOverlay:SetAllPoints(btn)
    cdOverlay:SetFrameLevel(math.min(9999, ((cd.GetFrameLevel and cd:GetFrameLevel()) or 10) + 5))
    cdOverlay:EnableMouse(false)
    btn.cdOverlay = cdOverlay

    local cdText = cdOverlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cdText:SetPoint("CENTER", btn, "CENTER", 0, 1)
    pcall(cdText.SetFont, cdText, fontPath, 12, "OUTLINE")
    cdText:SetText("")
    btn.cdText = cdText

    local subBg = cdOverlay:CreateTexture(nil, "ARTWORK", nil, 1)
    subBg:SetSize(16, 16)
    subBg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    subBg:SetTexture(WHITE8X8)
    subBg:SetVertexColor(0.05, 0.05, 0.07, 0.96)
    btn.subBg = subBg

    local icoB = cdOverlay:CreateTexture(nil, "OVERLAY", nil, 2)
    icoB:SetSize(14, 14)
    icoB:SetPoint("CENTER", subBg, "CENTER", 0, 0)
    icoB:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icoB = icoB

    local subCdShade = cdOverlay:CreateTexture(nil, "OVERLAY", nil, 3)
    subCdShade:SetAllPoints(icoB)
    subCdShade:SetTexture(WHITE8X8)
    subCdShade:SetVertexColor(0.02, 0.03, 0.05, 0.68)
    subCdShade:Hide()
    btn.subCdShade = subCdShade

    local subCdText = cdOverlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subCdText:SetPoint("CENTER", icoB, "CENTER", 0, 0)
    pcall(subCdText.SetFont, subCdText, fontPath, 8, "OUTLINE")
    subCdText:SetTextColor(1.0, 0.84, 0.28)
    subCdText:Hide()
    btn.subCdText = subCdText

    local keyFs = cdOverlay:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    keyFs:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    keyFs:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -2, -2)
    keyFs:SetJustifyH("RIGHT")
    keyFs:SetWordWrap(false)
    btn.keyFs = keyFs

    local modeFs = cdOverlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    modeFs:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 2, 2)
    pcall(modeFs.SetFont, modeFs, fontPath, 8, "OUTLINE")
    btn.modeFs = modeFs

    btn:SetScript("OnDragStart", function(selfBtn)
        local rec = selfBtn._comboData
        if not rec then return end
        if GameTooltip and GameTooltip:IsOwned(selfBtn) then GameTooltip:Hide() end
        SkillComboUI:StartDragComboToOfficialBar(rec)
    end)

    btn:SetScript("OnDragStop", function()
        SkillComboUI:FinishComboBarDrag(false)
    end)

    btn:HookScript("OnMouseUp", function(selfBtn, mouseBtn)
        if mouseBtn == "RightButton" and not IsCombatLocked() then
            SkillComboUI:OpenComboContextMenu(selfBtn, selfBtn._comboData)
        end
    end)
    btn:HookScript("PostClick", function()
        SkillComboUI:UpdateComboCooldowns()
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        if SkillComboUI.WakeIdleFade then SkillComboUI:WakeIdleFade() end
        local rec = selfBtn._comboData
        if not (rec and GameTooltip) then return end
        GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
        GameTooltip:ClearLines()
        local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or {}
        GameTooltip:AddLine(FormatComboTitle(rec, 4), 1.0, 0.85, 0.25, true)
        GameTooltip:AddLine(GetModeDisplayName(rec.mode), 0.45, 0.82, 1.0)
        if ns.SkillCombo and ns.SkillCombo.GetComboCooldownState then
            local st = ns.SkillCombo:GetComboCooldownState(rec)
            local cycCount = tonumber(selfBtn:GetAttribute("scCycleCount")) or 0
            local cycIdx = tonumber(selfBtn:GetAttribute("scCycleStep")) or 1
            local nextSeqStep = (rec.mode == "smart_cycle" and cycCount > 1 and selfBtn._stepSequence) and selfBtn._stepSequence[cycIdx] or nil
            for si, stRec in ipairs(steps) do
                local sState = st.stepsState and st.stepsState[si]
                local lblSt
                if not sState or sState.rem <= 0 then
                    lblSt = (sState and sState.noMana) and ("|cff58b8ff" .. L["Not enough resource"] .. "|r") or ("|cff3fb950" .. L["Ready"] .. "|r")
                else
                    lblSt = "|cffff9b3d" .. string.format(L["Cooldown: %s"], FormatCooldownShort(sState.rem)) .. "|r"
                end
                local nextTag = (nextSeqStep and nextSeqStep.normName == stRec.normName) and ("  |cff3fb950< " .. L["Next"] .. "|r") or ""
                GameTooltip:AddDoubleLine(tostring(si) .. ". " .. (stRec.name or "?"), lblSt .. nextTag, 0.86, 0.90, 0.96, 1, 1, 1)
            end
            if st.status == "PARTIAL_CD" then
                GameTooltip:AddLine(string.format(L["Smart Status: %d of %d ready — keep clicking!"], st.readyCount or 0, st.totalSteps or #steps), 1.0, 0.84, 0.30, true)
            elseif st.status == "ALL_CD" then
                GameTooltip:AddLine(string.format(L["Smart Status: All on cooldown — usable again in %s."], FormatCooldownShort(st.minRem)), 1.0, 0.48, 0.38, true)
            end
        end
        if rec.keybind and rec.keybind ~= "" then
            GameTooltip:AddLine(string.format(L["Keybind: %s"], rec.keybind), 0.35, 0.92, 0.55)
        else
            GameTooltip:AddLine(L["Keybind: Right-click -> Bind Key..."], 0.72, 0.76, 0.82, true)
        end
        if rec.enabled == false then
            GameTooltip:AddLine(L["Status: Paused"], 1.0, 0.45, 0.35)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Drag icon onto Blizzard official Action Bars to place & link its keybind"], 0.45, 0.85, 1.0, true)
        GameTooltip:AddLine(L["Left-click or press keybind: Fire / advance combo"], 0.85, 0.88, 0.92)
        GameTooltip:AddLine(L["Right-click: Bind Key, Place on Official Bar, Edit, or Split"], 0.65, 0.70, 0.76, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        if SkillComboUI.WakeIdleFade then SkillComboUI:WakeIdleFade() end
        if GameTooltip then GameTooltip:Hide() end
    end)

    if SecureHandlerWrapScript and not btn._scCycleWrapped then
        local hdr = SkillComboUI:EnsureCycleHeader()
        if hdr then
            local okWrap = pcall(SecureHandlerWrapScript, btn, "OnClick", hdr, [[
                if button ~= "LeftButton" then return end
                local cnt = self:GetAttribute("scCycleCount") or 0
                if cnt <= 1 then return end
                local idx = self:GetAttribute("scCycleStep") or 1
                if idx < 1 or idx > cnt then idx = 1 end
                local m = self:GetAttribute("scStepMacro" .. idx)
                if m and m ~= "" then
                    self:SetAttribute("type1", "macro")
                    self:SetAttribute("macrotext1", m)
                end
                local nxt = idx + 1
                if nxt > cnt then nxt = 1 end
                self:SetAttribute("scCycleStep", nxt)
            ]])
            if okWrap then
                btn._scCycleWrapped = true
            end
        end
    end

    self.comboBtns[idx] = btn
    return btn
end

function SkillComboUI:OpenComboContextMenu(anchorFrame, rec)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to edit ability shortcuts."])
        return
    end
    if not (MenuUtil and MenuUtil.CreateContextMenu and type(rec) == "table") then
        return
    end
    MenuUtil.CreateContextMenu(anchorFrame, function(_, root)
        local titleStr = FormatComboTitle(rec, 3)
        root:CreateTitle(titleStr)
        root:CreateButton("|cff3fb950" .. L["Bind Shortcut Key..."] .. "|r", function()
            SkillComboUI:StartKeybindCapture(titleStr, rec.keybind, function(newKey)
                if ns.SkillCombo and ns.SkillCombo.SetComboKeybind then
                    ns.SkillCombo:SetComboKeybind(rec.id, newKey)
                end
            end)
        end)
        root:CreateButton("|cff58b8ff" .. L["Place on Official Bar..."] .. "|r", function()
            SkillComboUI:StartOfficialSlotPick(rec, false)
        end)
        root:CreateDivider()
        root:CreateButton(L["Edit Combo..."], function()
            SkillComboUI:OpenManager({ editCombo = rec })
        end)
        root:CreateButton(L["Swap Spell Order (1 <-> 2)"], function()
            local copy = {}
            for k, v in pairs(rec) do copy[k] = v end
            local steps = ns.SkillCombo:GetComboSteps(rec)
            if #steps >= 2 then
                local nextSteps = {}
                for i, st in ipairs(steps) do nextSteps[i] = st end
                nextSteps[1], nextSteps[2] = nextSteps[2], nextSteps[1]
                copy.steps = nextSteps
                copy.spellA = nextSteps[1]
                copy.spellB = nextSteps[2]
            else
                copy.spellA = rec.spellB
                copy.spellB = rec.spellA
            end
            ns.SkillCombo:SaveCombo(copy)
        end)
        root:CreateButton(L["Copy Macro"], function()
            if ns.UI and ns.UI.OpenCopyModal and ns.SkillCombo then
                local body = ns.SkillCombo:BuildMacroBody(rec, true)
                ns.UI:OpenCopyModal(body, L["Copy Macro"], L["Press Ctrl+C to copy this macro if you also want to paste it into Blizzard's /macro window."])
            end
        end)
        local toggleLbl = (rec.enabled == false) and L["Enable Shortcut"] or L["Pause Shortcut"]
        root:CreateButton(toggleLbl, function()
            ns.SkillCombo:ToggleComboEnabled(rec.id)
        end)
        root:CreateButton("|cffff6b6b" .. L["Split / Delete Combo"] .. "|r", function()
            ns.SkillCombo:DeleteCombo(rec.id)
        end)
        root:CreateDivider()
        root:CreateButton(L["Class Suggestions"] .. "...", function()
            SkillComboUI:OpenManager({ tab = "suggest" })
        end)
        root:CreateButton(L["Skill Combiner Settings"], function()
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("general", "skillcombo")
            end
        end)
    end)
end

function SkillComboUI:OpenBarContextMenu(anchorFrame)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to edit ability shortcuts."])
        return
    end
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        return
    end
    local s = GetSettings()
    MenuUtil.CreateContextMenu(anchorFrame, function(_, root)
        SkillComboUI._ownBarMenuOpen = true
        SkillComboUI:WakeIdleFade()
        if root and root.AddMenuClosedCallback then
            root:AddMenuClosedCallback(function()
                SkillComboUI._ownBarMenuOpen = false
                SkillComboUI:WakeIdleFade()
            end)
        end
        root:CreateTitle(L["Skill Combo Bar"])
        root:CreateButton("+ " .. L["New Combo..."], function()
            SkillComboUI:OpenManager({ tab = "combine", fresh = true })
        end)
        root:CreateButton(L["Class Suggestions"] .. "...", function()
            SkillComboUI:OpenManager({ tab = "suggest" })
        end)
        root:CreateButton(L["Ask Chromie for Class Tips"], function()
            SkillComboUI:ShowClassGuideWithChromie(true)
        end)
        root:CreateDivider()
        local isVert = (s and s.skillComboBarOrientation == "vertical")
        root:CreateButton(isVert and L["Switch to Horizontal"] or L["Switch to Vertical"], function()
            if s then
                s.skillComboBarOrientation = isVert and "horizontal" or "vertical"
            end
            SkillComboUI:RefreshComboBar()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end)
        local isLocked = (s and s.skillComboBarLocked == true)
        root:CreateButton(isLocked and L["Unlock Bar Position"] or L["Lock Bar Position"], function()
            if s then
                s.skillComboBarLocked = not isLocked
            end
            SkillComboUI:RefreshComboBar()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end)
        if root.CreateCheckbox then
            root:CreateCheckbox(L["Fade out of combat"], function()
                return (not s) or (s.skillComboIdleFade ~= false)
            end, function()
                if s then
                    s.skillComboIdleFade = not (s.skillComboIdleFade ~= false)
                end
                SkillComboUI:WakeIdleFade()
                ns:Emit("SETTINGS_UPDATED")
                if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            end)
        end
        root:CreateButton(L["Hide Combo Bar"], function()
            if s then
                s.skillComboBarEnabled = false
            end
            SkillComboUI:RefreshComboBar()
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            if ns.Theme and ns.Theme.NotifyElementHiddenByChromie then
                ns.Theme:NotifyElementHiddenByChromie({
                    key = "hidden_combobar",
                    title = L["Skill Combo Bar"],
                    howText = L["To show the Skill Combo Bar again anytime, type /sc combos, click Skill Combiner on the Quick Access Bar, or re-enable it in Settings -> General & Tools -> Skill Combiner."],
                    settingsTab = "general",
                    settingsSection = "skillcombo",
                    isStillHidden = function()
                        return ns.db and ns.db.settings and ns.db.settings.skillComboBarEnabled == false
                    end,
                    onReenable = function()
                        if ns.db and ns.db.settings then
                            ns.db.settings.skillComboBarEnabled = true
                        end
                        SkillComboUI:RefreshComboBar()
                        ns:Emit("SETTINGS_UPDATED")
                        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
                    end,
                })
            end
        end)
        root:CreateButton(L["Skill Combiner Settings"], function()
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("general", "skillcombo")
            end
        end)
    end)
end

local function BuildComboBarUnsafe(bar)
    bar:SetSize(140, 46)
    bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 128)
    bar:SetFrameStrata("MEDIUM")
    bar:SetFrameLevel(45)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)

    local grip = CreateFrame("Frame", nil, bar)
    grip:SetSize(GRIP_SIZE, SLOT_SIZE)
    grip:SetPoint("LEFT", bar, "LEFT", PAD, 0)
    grip:EnableMouse(true)
    bar.grip = grip

    local gripDot1 = grip:CreateTexture(nil, "OVERLAY")
    gripDot1:SetSize(4, 4)
    gripDot1:SetPoint("CENTER", grip, "CENTER", 0, 6)
    gripDot1:SetTexture(WHITE8X8)
    grip.d1 = gripDot1

    local gripDot2 = grip:CreateTexture(nil, "OVERLAY")
    gripDot2:SetSize(4, 4)
    gripDot2:SetPoint("CENTER", grip, "CENTER", 0, 0)
    gripDot2:SetTexture(WHITE8X8)
    grip.d2 = gripDot2

    local gripDot3 = grip:CreateTexture(nil, "OVERLAY")
    gripDot3:SetSize(4, 4)
    gripDot3:SetPoint("CENTER", grip, "CENTER", 0, -6)
    gripDot3:SetTexture(WHITE8X8)
    grip.d3 = gripDot3

    local addBtn = Theme:CreateButton(bar, SLOT_SIZE, SLOT_SIZE, "+", "default")
    addBtn:SetPoint("LEFT", grip, "RIGHT", SLOT_GAP, 0)
    addBtn:SetScript("OnClick", function()
        if IsCombatLocked() then
            ns:Print(L["Leave combat to edit ability shortcuts."])
            return
        end
        local held = SafeReadCursorSpell()
        if held then
            if ns.SkillCombo and ns.SkillCombo.CancelCursorKeepingSource then
                ns.SkillCombo:CancelCursorKeepingSource()
            elseif ClearCursor and not IsCombatLocked() then
                pcall(ClearCursor)
            end
            SkillComboUI:OpenManager({ tab = "combine", spellA = held })
        else
            SkillComboUI:OpenManager({ tab = "combine", fresh = true })
        end
    end)
    addBtn:SetScript("OnReceiveDrag", function()
        if IsCombatLocked() then return end
        local held = SafeReadCursorSpell()
        if held then
            if ns.SkillCombo and ns.SkillCombo.CancelCursorKeepingSource then
                ns.SkillCombo:CancelCursorKeepingSource()
            elseif ClearCursor and not IsCombatLocked() then
                pcall(ClearCursor)
            end
            SkillComboUI:OpenManager({ tab = "combine", spellA = held })
        end
    end)
    addBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Combine Abilities / Class Suggestions"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Click to build multi-ability smart combos or view WoW Forever suggestions for your class."], 0.90, 0.93, 0.96, true)
        GameTooltip:AddLine(L["Tip: You can also drop a spell directly here, or hold Alt + drag one spell onto another on your official action bars."], 0.55, 0.82, 1.0, true)
        GameTooltip:Show()
    end)
    addBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    bar.addBtn = addBtn

    local lockBtn = Theme:CreateButton(bar, 16, 16, "", "default")
    lockBtn:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -3, -3)
    local lockIco = (lockBtn._textLayer or lockBtn):CreateTexture(nil, "OVERLAY", nil, 2)
    lockIco:SetSize(11, 11)
    lockIco:SetPoint("CENTER", 0, 0)
    lockIco:SetTexture(ICON_LOCK_OPEN)
    lockBtn.ico = lockIco
    lockBtn:SetScript("OnClick", function()
        if IsCombatLocked() then
            ns:Print(L["Leave combat to edit ability shortcuts."])
            return
        end
        local s = GetSettings()
        if s then
            s.skillComboBarLocked = not (s.skillComboBarLocked == true)
        end
        SkillComboUI:RefreshComboBar()
        ns:Emit("SETTINGS_UPDATED")
    end)
    lockBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local s = GetSettings()
        local isLk = s and s.skillComboBarLocked == true
        GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
        GameTooltip:SetText(isLk and L["Unlock Bar Position"] or L["Lock Bar Position"])
        GameTooltip:Show()
    end)
    lockBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    bar.lockBtn = lockBtn

    local helpBtn = Theme:CreateHelpButton(
        bar,
        L["Skill Combo Bar"],
        L["Holds your multi-ability smart shortcuts with instant cooldown detection, automatic anti-stall cycling, keyboard shortcuts, and drag-to-official-bar support."],
        L["Drag any combo icon directly onto Blizzard's official action bars, right-click an icon to bind any key quickly, or click '+' to combine spells, trinkets, and actions."],
        16,
        {
            target = function() return (bar and bar:IsShown()) and bar or nil end,
        }
    )
    helpBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -3, 3)
    bar.helpBtn = helpBtn

    grip:HookScript("OnMouseUp", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            SkillComboUI:OpenBarContextMenu(bar)
        end
    end)
    bar:HookScript("OnMouseUp", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            SkillComboUI:OpenBarContextMenu(bar)
        end
    end)

    Theme:MakeMovable(bar, {
        key = "skill_combo_bar",
        allowLockedRestore = true,
        handles = { bar, grip },
    })

    if Theme and Theme.AttachIdleFadeController then
        Theme:AttachIdleFadeController(bar, {
            idleAlpha = 0.42,
            delaySec = 1.5,
            isEnabled = function()
                local curS = GetSettings()
                return (not curS) or (curS.skillComboIdleFade ~= false)
            end,
            isOwnMenuOpen = function()
                return SkillComboUI._ownBarMenuOpen == true
            end,
            clearOwnMenu = function()
                SkillComboUI._ownBarMenuOpen = false
            end,
            shouldStayOpaque = function()
                return IsCombatLocked() or ((SkillComboUI.managerModal and SkillComboUI.managerModal:IsShown()) == true)
            end,
        })
    end
    bar:HookScript("OnEnter", function() SkillComboUI:WakeIdleFade() end)
    bar:HookScript("OnLeave", function() SkillComboUI:WakeIdleFade() end)
    grip:HookScript("OnEnter", function() SkillComboUI:WakeIdleFade() end)
    grip:HookScript("OnLeave", function() SkillComboUI:WakeIdleFade() end)
    lockBtn:HookScript("OnEnter", function() SkillComboUI:WakeIdleFade() end)
    lockBtn:HookScript("OnLeave", function() SkillComboUI:WakeIdleFade() end)
    addBtn:HookScript("OnEnter", function() SkillComboUI:WakeIdleFade() end)
    addBtn:HookScript("OnLeave", function() SkillComboUI:WakeIdleFade() end)
    helpBtn:HookScript("OnEnter", function() SkillComboUI:WakeIdleFade() end)
    helpBtn:HookScript("OnLeave", function() SkillComboUI:WakeIdleFade() end)

    bar:HookScript("OnShow", function()
        if not IsCombatLocked() then
            SkillComboUI:RefreshComboBar()
        end
        SkillComboUI:WakeIdleFade()
    end)
    bar:HookScript("OnHide", function(selfBar)
        if selfBar.GetScript and selfBar:GetScript("OnUpdate") then
            selfBar:SetScript("OnUpdate", nil)
        end
    end)
end

function SkillComboUI:WakeIdleFade()
    local bar = self.comboBar
    if bar and bar._scIdleFadeCtrl then
        bar._scIdleFadeCtrl:Wake(false)
    end
end

function SkillComboUI:EnsureComboBar()
    if self.comboBar and self.comboBar._scBuiltOk then
        return self.comboBar
    end
    local built = Theme and Theme.BuildAtomicFrame and Theme:BuildAtomicFrame("SocialCentralSkillComboBar", function()
        return CreateFrame("Frame", "SocialCentralSkillComboBar", UIParent, "BackdropTemplate")
    end, BuildComboBarUnsafe, function()
        self.comboBar = nil
    end)
    self.comboBar = built
    return built
end

local EMPTY_STEP_STATE = { rem = 0, st = 0, dur = 0, gcd = 0, noMana = false }

local function SyncComboIconVisual(btn, isFirst, tex, desat, colorKey, r, g, b, a)
    local texObj = isFirst and btn.icoA or btn.icoB
    if not texObj then return end
    local kTex = isFirst and "_visTexA" or "_visTexB"
    local kDesat = isFirst and "_visDesatA" or "_visDesatB"
    local kCol = isFirst and "_visColA" or "_visColB"
    if btn[kTex] ~= tex then
        btn[kTex] = tex
        texObj:SetTexture(tex)
    end
    local dBool = (desat == true)
    if btn[kDesat] ~= dBool then
        btn[kDesat] = dBool
        if texObj.SetDesaturated then
            texObj:SetDesaturated(dBool)
        end
    end
    if btn[kCol] ~= colorKey then
        btn[kCol] = colorKey
        texObj:SetVertexColor(r, g, b, a)
    end
end

local function SyncComboCooldownSwipe(btn, show, st, dur)
    local cd = btn.cooldown
    if not cd then return end
    if show and cd.SetCooldown and st > 0 and dur > 0 then
        if btn._visCdShown ~= true or btn._visCdSt ~= st or btn._visCdDur ~= dur then
            btn._visCdShown = true
            btn._visCdSt = st
            btn._visCdDur = dur
            pcall(cd.SetCooldown, cd, st, dur)
            cd:Show()
        end
    elseif btn._visCdShown ~= false then
        btn._visCdShown = false
        btn._visCdSt = 0
        btn._visCdDur = 0
        cd:Hide()
    end
end

local function SyncComboTextLabel(btn, fs, keyPrefix, textVal, colorKey, r, g, b)
    if not fs then return end
    local kTxt = keyPrefix .. "Txt"
    local kCol = keyPrefix .. "Col"
    local kShown = keyPrefix .. "Show"
    if textVal == nil then
        if btn[kShown] ~= false then
            btn[kShown] = false
            fs:Hide()
        end
        return
    end
    if btn[kShown] ~= true then
        btn[kShown] = true
        fs:Show()
    end
    if btn[kTxt] ~= textVal then
        btn[kTxt] = textVal
        fs:SetText(textVal)
    end
    if colorKey and btn[kCol] ~= colorKey then
        btn[kCol] = colorKey
        fs:SetTextColor(r, g, b)
    end
end

function SkillComboUI:UpdateComboCooldowns()
    local bar = self.comboBar
    if not (bar and bar:IsShown()) then return end
    local combos = (ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or {}
    local needsTick = false
    local needsFastTick = false
    local sc = ns.SkillCombo
    local hasPooled = (sc and sc.ReadComboCooldownStateInto ~= nil)
    for i = 1, math.min(MAX_COMBO_BTNS, #combos) do
        local btn = self.comboBtns[i]
        local rec = combos[i]
        if btn and btn:IsShown() and rec then
            if btn._visDirty then
                btn._visDirty = nil
                btn._visTexA = nil
                btn._visTexB = nil
                btn._visDesatA = nil
                btn._visDesatB = nil
                btn._visColA = nil
                btn._visColB = nil
                btn._visCdShown = nil
                btn._visCdSt = nil
                btn._visCdDur = nil
                btn._visCdTxt = nil
                btn._visCdCol = nil
                btn._visCdShow = nil
                btn._visSubShade = nil
                btn._visSubTxt = nil
                btn._visSubShow = nil
                btn._visModeTxt = nil
                btn._visModeCol = nil
                btn._visModeShow = nil
            end

            local steps, st
            local isDisabled = (rec.enabled == false)
            if hasPooled then
                btn._cdStepsScratch = btn._cdStepsScratch or {}
                btn._cdStepSlotPool = btn._cdStepSlotPool or {}
                if not isDisabled then
                    btn._cdStateScratch = btn._cdStateScratch or { stepsState = {} }
                    st, steps = sc:ReadComboCooldownStateInto(rec, btn._cdStateScratch, btn._cdStepsScratch, btn._cdStepSlotPool)
                else
                    steps = sc:FillComboSteps(rec, btn._cdStepsScratch, btn._cdStepSlotPool)
                end
            else
                steps = (sc and sc.GetComboSteps and sc:GetComboSteps(rec)) or {}
                st = (not isDisabled and #steps > 0 and sc and sc.GetComboCooldownState) and sc:GetComboCooldownState(rec) or nil
            end
            if #steps == 0 then
                isDisabled = true
            end

            local iconA = (steps[1] and steps[1].icon) or (rec.spellA and rec.spellA.icon) or ICON_DEFAULT
            local iconB = (steps[2] and steps[2].icon) or (rec.spellB and rec.spellB.icon) or iconA
            if isDisabled or not st then
                SyncComboCooldownSwipe(btn, false, 0, 0)
                SyncComboTextLabel(btn, btn.cdText, "_visCd", "", nil)
                if btn.subCdShade and btn._visSubShade ~= false then
                    btn._visSubShade = false
                    btn.subCdShade:Hide()
                end
                SyncComboTextLabel(btn, btn.subCdText, "_visSub", nil, nil)
                local cKey = isDisabled and "dis" or "en"
                local aVal = isDisabled and 0.45 or 1.0
                SyncComboIconVisual(btn, true, iconA, isDisabled, cKey, 1, 1, 1, aVal)
                SyncComboIconVisual(btn, false, iconB, isDisabled, cKey, 1, 1, 1, aVal)
            else
                local states = st.stepsState or {}
                for _, ss in ipairs(states) do
                    if ss.rem > 0 or ss.gcd > 0 then
                        needsTick = true
                        if ss.gcd > 0 or (ss.rem > 0 and ss.rem < 3.5) then
                            needsFastTick = true
                        end
                    end
                end
                local pIdx = 1
                local sIdx = math.min(#states, 2)
                if rec.mode == "smart_cycle" and (tonumber(btn:GetAttribute("scCycleCount")) or 0) > 1 and btn._stepSequence then
                    local cycIdx = tonumber(btn:GetAttribute("scCycleStep")) or 1
                    local nextSeqSt = btn._stepSequence[cycIdx]
                    if nextSeqSt then
                        for si, stRec in ipairs(steps) do
                            if stRec.normName == nextSeqSt.normName then
                                pIdx = si
                                break
                            end
                        end
                    end
                    local afterIdx = (cycIdx < #btn._stepSequence) and (cycIdx + 1) or 1
                    local afterSt = btn._stepSequence[afterIdx]
                    if afterSt then
                        for si, stRec in ipairs(steps) do
                            if stRec.normName == afterSt.normName then
                                sIdx = si
                                break
                            end
                        end
                    end
                elseif rec.mode == "modifier" and IsComboModifierHeld(rec.modifierKey) and #states >= 2 then
                    pIdx = 2
                    sIdx = 1
                elseif rec.mode == "sequence" and #states >= 2 then
                    local curSeq = math.max(1, math.min(#states, self._seqStepByCombo[tonumber(rec.id) or 0] or 1))
                    pIdx = curSeq
                    sIdx = (curSeq < #states) and (curSeq + 1) or 1
                end

                local pState = states[pIdx] or states[1] or EMPTY_STEP_STATE
                local sState = states[sIdx] or states[2] or pState
                local texA = pState.icon or iconA
                local texB = sState.icon or iconB

                local mr, mg, mb = GetModeColor(rec.mode)
                local modeTag = GetModeShortTag(rec.mode)

                if st.status == "ALL_CD" then
                    SyncComboIconVisual(btn, true, texA, true, "allcdA", 0.55, 0.55, 0.58, 0.72)
                    SyncComboIconVisual(btn, false, texB, true, "allcdB", 0.65, 0.65, 0.68, 0.75)
                    if btn.subCdShade and btn._visSubShade ~= true then
                        btn._visSubShade = true
                        btn.subCdShade:Show()
                    end
                    SyncComboTextLabel(btn, btn.subCdText, "_visSub", nil, nil)
                    SyncComboCooldownSwipe(btn, true, st.minSt, st.minDur)
                    if btn.cdText then
                        local cdStr = FormatCooldownShort(st.minRem)
                        if st.minRem < 3.0 then
                            SyncComboTextLabel(btn, btn.cdText, "_visCd", cdStr, "near", 1.0, 0.85, 0.28)
                        else
                            SyncComboTextLabel(btn, btn.cdText, "_visCd", cdStr, "cd", 1.0, 0.42, 0.35)
                        end
                    end
                    SyncComboTextLabel(btn, btn.modeFs, "_visMode", "CD", "cd", 0.95, 0.42, 0.35)
                elseif st.status == "PARTIAL_CD" then
                    local pCooling = (pState.rem > 0)
                    local sCooling = (sState.rem > 0)
                    if pCooling then
                        SyncComboIconVisual(btn, true, texA, true, "pcd", 0.58, 0.60, 0.66, 0.78)
                    elseif pState.noMana then
                        SyncComboIconVisual(btn, true, texA, false, "pnomana", 0.45, 0.58, 1.0, 1.0)
                    else
                        SyncComboIconVisual(btn, true, texA, false, "pok", 1, 1, 1, 1.0)
                    end
                    if sCooling then
                        SyncComboIconVisual(btn, false, texB, true, "scd", 0.65, 0.65, 0.70, 0.75)
                    elseif sState.noMana then
                        SyncComboIconVisual(btn, false, texB, false, "snomana", 0.45, 0.58, 1.0, 1.0)
                    else
                        SyncComboIconVisual(btn, false, texB, false, "sok", 1, 1, 1, 1.0)
                    end
                    if btn.subCdShade and btn._visSubShade ~= sCooling then
                        btn._visSubShade = sCooling
                        btn.subCdShade:SetShown(sCooling)
                    end
                    if btn.subCdText then
                        if sCooling then
                            SyncComboTextLabel(btn, btn.subCdText, "_visSub", tostring(math.ceil(sState.rem)), nil)
                        else
                            SyncComboTextLabel(btn, btn.subCdText, "_visSub", nil, nil)
                        end
                    end
                    if pCooling then
                        SyncComboCooldownSwipe(btn, true, pState.st, pState.dur)
                        SyncComboTextLabel(btn, btn.cdText, "_visCd", FormatCooldownShort(pState.rem), "pcd", 1.0, 0.82, 0.30)
                    else
                        SyncComboCooldownSwipe(btn, pState.gcd > 0, pState.st, pState.dur)
                        SyncComboTextLabel(btn, btn.cdText, "_visCd", "", nil)
                    end
                    local pModeStr = (rec.mode == "modifier") and modeTag or (tostring(st.readyCount or 1) .. "/" .. tostring(st.totalSteps or 2))
                    SyncComboTextLabel(btn, btn.modeFs, "_visMode", pModeStr, "partial", 1.0, 0.80, 0.25)
                else
                    SyncComboIconVisual(btn, true, texA, false, pState.noMana and "nomana" or "ok", pState.noMana and 0.45 or 1, pState.noMana and 0.58 or 1, 1, 1.0)
                    SyncComboIconVisual(btn, false, texB, false, sState.noMana and "nomana" or "ok", sState.noMana and 0.45 or 1, sState.noMana and 0.58 or 1, 1, 1.0)
                    if btn.subCdShade and btn._visSubShade ~= false then
                        btn._visSubShade = false
                        btn.subCdShade:Hide()
                    end
                    SyncComboTextLabel(btn, btn.subCdText, "_visSub", nil, nil)
                    SyncComboCooldownSwipe(btn, pState.gcd > 0, pState.st, pState.dur)
                    SyncComboTextLabel(btn, btn.cdText, "_visCd", "", nil)
                    if btn.modeFs then
                        local mTxt
                        if rec.mode == "smart_cycle" and (tonumber(btn:GetAttribute("scCycleCount")) or 0) > 1 then
                            mTxt = tostring(tonumber(btn:GetAttribute("scCycleStep")) or 1) .. "/" .. tostring(tonumber(btn:GetAttribute("scCycleCount")) or #states)
                        elseif rec.mode == "sequence" and #steps >= 2 then
                            local curSeq = math.max(1, math.min(#steps, self._seqStepByCombo[tonumber(rec.id) or 0] or 1))
                            mTxt = (curSeq > 1) and (tostring(curSeq) .. "/" .. tostring(#steps)) or modeTag
                        else
                            mTxt = modeTag
                        end
                        SyncComboTextLabel(btn, btn.modeFs, "_visMode", mTxt, rec.mode or "default", mr, mg, mb)
                    end
                end
            end
        end
    end

    if needsTick then
        bar._cdTickInterval = needsFastTick and 0.08 or 0.20
        if not bar._cdUpdateFn then
            bar._cdUpdateFn = function(selfBar, elapsed)
                selfBar._cdTickAcc = (selfBar._cdTickAcc or 0) + (elapsed or 0)
                if selfBar._cdTickAcc >= (selfBar._cdInterval or 0.08) then
                    selfBar._cdTickAcc = 0
                    SkillComboUI:UpdateComboCooldowns()
                end
            end
        end
        bar._cdInterval = bar._cdTickInterval
        if bar:GetScript("OnUpdate") ~= bar._cdUpdateFn then
            bar._cdTickAcc = 0
            bar:SetScript("OnUpdate", bar._cdUpdateFn)
        end
    else
        if bar:GetScript("OnUpdate") then
            bar:SetScript("OnUpdate", nil)
        end
    end
end

function SkillComboUI:RefreshComboBar()
    if IsCombatLocked() then
        self._barSyncPending = true
        return
    end
    self._barSyncPending = false

    local s = GetSettings()
    local addonOn = (not Compat or not Compat.IsAddonEnabled or Compat.IsAddonEnabled())
    local modOn = addonOn and ((not s) or (s.skillComboEnabled ~= false))
    local barOn = modOn and ((not s) or (s.skillComboBarEnabled ~= false))
    if not barOn then
        if self.comboBar and self.comboBar:IsShown() then
            self.comboBar:Hide()
        end
        return
    end
    local bar = self:EnsureComboBar()
    if not bar then
        return
    end

    local combos = (ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or {}
    local isVert = (s and s.skillComboBarOrientation == "vertical")
    local isLocked = (s and s.skillComboBarLocked == true)
    bar._scLocked = isLocked

    local p = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(bar, "window", p)
    end
    local gc = (p and (p.textGold or p.accent)) or { 0.96, 0.78, 0.28 }
    local bc = (p and p.surfaceBorder) or { 0.28, 0.30, 0.36, 1.0 }
    if bar.grip then
        local dotAlpha = isLocked and 0.30 or 0.85
        bar.grip.d1:SetVertexColor(gc[1], gc[2], gc[3], dotAlpha)
        bar.grip.d2:SetVertexColor(gc[1], gc[2], gc[3], dotAlpha)
        bar.grip.d3:SetVertexColor(gc[1], gc[2], gc[3], dotAlpha)
    end
    if bar.lockBtn and bar.lockBtn.ico then
        bar.lockBtn.ico:SetTexture(isLocked and ICON_LOCK_CLOSED or ICON_LOCK_OPEN)
        Theme:StyleButton(bar.lockBtn, isLocked and "primary" or "default")
    end
    if bar.addBtn then
        Theme:StyleButton(bar.addBtn, "default")
    end
    if bar.helpBtn then
        if Theme and Theme.SetHelpButtonInfo then
            local modLbl = GetModifierLabel(s and s.skillComboModifier)
            Theme:SetHelpButtonInfo(
                bar.helpBtn,
                L["Skill Combo Bar"],
                L["Holds your multi-ability smart shortcuts with instant cooldown detection, automatic anti-stall cycling, keyboard shortcuts, and drag-to-official-bar support."],
                string.format(L["Out of combat, hold %s and drag any spell onto another occupied slot on your action bar (or click '+' on the Combo Bar) to merge multiple skills, trinkets, and actions."], modLbl),
                bar.helpBtn._scHelpOpts
            )
        end
        if bar.helpBtn.RefreshTheme then
            bar.helpBtn:RefreshTheme()
        end
    end

    local count = math.min(MAX_COMBO_BTNS, #combos)

    for i = 1, MAX_COMBO_BTNS do
        local rec = (i <= count) and combos[i] or nil
        local btn = self.comboBtns[i]
        if rec then
            btn = self:EnsureSecureComboButton(i)
            btn._comboData = rec
            btn._visDirty = true
            local isDisabled = (rec.enabled == false)
            self:ApplyComboAttributesToButton(btn, rec)

            local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or {}
            local firstSt = steps[1] or rec.spellA
            local secondSt = steps[2] or rec.spellB or firstSt
            btn.icoA:SetTexture((firstSt and firstSt.icon) or ICON_DEFAULT)
            btn.icoB:SetTexture((secondSt and secondSt.icon) or ICON_DEFAULT)
            if btn.icoA.SetDesaturated then btn.icoA:SetDesaturated(isDisabled) end
            if btn.icoB.SetDesaturated then btn.icoB:SetDesaturated(isDisabled) end
            btn.icoA:SetAlpha(isDisabled and 0.45 or 1.0)
            btn.icoB:SetAlpha(isDisabled and 0.45 or 1.0)

            btn.keyFs:SetText(FormatCompactKey(rec.keybind))
            local mr, mg, mb = GetModeColor(rec.mode)
            btn.modeFs:SetText(GetModeShortTag(rec.mode))
            btn.modeFs:SetTextColor(mr, mg, mb)

            local defaultAlpha = bc[4] or 1.0
            local br, bg, bb, ba = bc[1], bc[2], bc[3], defaultAlpha
            if not isDisabled then
                br, bg, bb, ba = mr * 0.72, mg * 0.72, mb * 0.72, 0.95
            end
            local isBlizzBar = Theme and Theme.IsBlizzard and Theme:IsBlizzard()
            if isBlizzBar and Theme.ApplyBlizzSlotBevel then
                btn.bTop:Hide(); btn.bBot:Hide(); btn.bLeft:Hide(); btn.bRight:Hide()
                if not isDisabled then
                    Theme:ApplyBlizzSlotBevel(btn, math.min(1, mr * 0.85 + 0.15), math.min(1, mg * 0.85 + 0.15), math.min(1, mb * 0.85 + 0.15))
                else
                    Theme:ApplyBlizzSlotBevel(btn, 0.45, 0.42, 0.38)
                end
            else
                if btn._scSlotRing then btn._scSlotRing:Hide() end
                btn.bTop:Show(); btn.bBot:Show(); btn.bLeft:Show(); btn.bRight:Show()
                btn.bTop:SetVertexColor(br, bg, bb, ba)
                btn.bBot:SetVertexColor(br, bg, bb, ba)
                btn.bLeft:SetVertexColor(br, bg, bb, ba)
                btn.bRight:SetVertexColor(br, bg, bb, ba)
            end

            btn:ClearAllPoints()
            if isVert then
                local yOff = -(PAD + GRIP_SIZE + SLOT_GAP + ((i - 1) * (SLOT_SIZE + SLOT_GAP)))
                btn:SetPoint("TOP", bar, "TOP", 0, yOff)
            else
                local xOff = PAD + GRIP_SIZE + SLOT_GAP + ((i - 1) * (SLOT_SIZE + SLOT_GAP))
                btn:SetPoint("LEFT", bar, "LEFT", xOff, 0)
            end
            btn:Show()
        elseif btn then
            btn._comboData = nil
            btn:Hide()
        end
    end

    local utilReserve = 22
    if isVert then
        bar.grip:SetSize(SLOT_SIZE, GRIP_SIZE)
        bar.grip:ClearAllPoints()
        bar.grip:SetPoint("TOP", bar, "TOP", 0, -PAD)
        bar.grip.d1:ClearAllPoints(); bar.grip.d1:SetPoint("CENTER", bar.grip, "CENTER", -6, 0)
        bar.grip.d2:ClearAllPoints(); bar.grip.d2:SetPoint("CENTER", bar.grip, "CENTER", 0, 0)
        bar.grip.d3:ClearAllPoints(); bar.grip.d3:SetPoint("CENTER", bar.grip, "CENTER", 6, 0)

        bar.addBtn:ClearAllPoints()
        bar.addBtn:SetPoint("TOP", bar, "TOP", 0, -(PAD + GRIP_SIZE + SLOT_GAP + (count * (SLOT_SIZE + SLOT_GAP))))
        bar.lockBtn:ClearAllPoints(); bar.lockBtn:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 4, 3)
        bar.helpBtn:ClearAllPoints(); bar.helpBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 3)

        local totalH = PAD + GRIP_SIZE + SLOT_GAP + ((count + 1) * (SLOT_SIZE + SLOT_GAP)) + utilReserve + PAD
        bar:SetSize(SLOT_SIZE + (PAD * 2), totalH)
    else
        bar.grip:SetSize(GRIP_SIZE, SLOT_SIZE)
        bar.grip:ClearAllPoints()
        bar.grip:SetPoint("LEFT", bar, "LEFT", PAD, 0)
        bar.grip.d1:ClearAllPoints(); bar.grip.d1:SetPoint("CENTER", bar.grip, "CENTER", 0, 6)
        bar.grip.d2:ClearAllPoints(); bar.grip.d2:SetPoint("CENTER", bar.grip, "CENTER", 0, 0)
        bar.grip.d3:ClearAllPoints(); bar.grip.d3:SetPoint("CENTER", bar.grip, "CENTER", 0, -6)

        bar.addBtn:ClearAllPoints()
        bar.addBtn:SetPoint("LEFT", bar, "LEFT", PAD + GRIP_SIZE + SLOT_GAP + (count * (SLOT_SIZE + SLOT_GAP)), 0)
        bar.lockBtn:ClearAllPoints(); bar.lockBtn:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -3, -3)
        bar.helpBtn:ClearAllPoints(); bar.helpBtn:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -3, 3)

        local totalW = PAD + GRIP_SIZE + SLOT_GAP + ((count + 1) * (SLOT_SIZE + SLOT_GAP)) + utilReserve + PAD
        bar:SetSize(totalW, SLOT_SIZE + (PAD * 2))
    end

    if Theme and Theme.RestoreWindowPosition then
        Theme:RestoreWindowPosition(bar, "skill_combo_bar", false, { allowLockedRestore = true })
    end
    bar:Show()
    if Theme and Theme.ClampFrameToScreen and not bar._scDragging then
        Theme:ClampFrameToScreen(bar, 6)
    end
    self:UpdateComboCooldowns()
    self:WakeIdleFade()
end

function SkillComboUI:RefreshActionBarBadges()
    if IsCombatLocked() then
        self._badgeSyncPending = true
        return
    end
    self._badgeSyncPending = false

    for _, badge in pairs(self.barBadges) do
        if badge and badge.Hide then
            badge:Hide()
        end
    end

    local s = GetSettings()
    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
        or (s and (s.skillComboEnabled == false or s.skillComboShowActionBarBadges == false))
    then
        return
    end

    local combos = (ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or {}
    local bySlot = {}
    local byKey = {}
    for _, rec in ipairs(combos) do
        if type(rec) == "table" and rec.enabled ~= false then
            local ls = tonumber(rec.linkedSlot)
            local rk = (type(rec.keybind) == "string" and rec.keybind ~= "") and rec.keybind:upper() or nil
            if rk then
                byKey[rk] = rec
            end
            if ls then
                if not rk or not ns.SkillCombo or not ns.SkillCombo.GetBindingForActionSlot then
                    bySlot[ls] = rec
                else
                    local slotBind = ns.SkillCombo:GetBindingForActionSlot(ls)
                    if not slotBind or slotBind:upper() == rk then
                        bySlot[ls] = rec
                    end
                end
            end
        end
    end
    if not next(bySlot) and not next(byKey) then
        return
    end

    for _, barInfo in ipairs(ACTION_BAR_PREFIXES) do
        for i = 1, 12 do
            local btn = _G[barInfo.prefix .. tostring(i)]
            if IsSafeFrameObj(btn) then
                local slotNum = Safe.Number(btn.action) or (barInfo.base + i)
                local rec = bySlot[slotNum]
                if not rec and next(byKey) and ns.SkillCombo and ns.SkillCombo.GetBindingForActionSlot then
                    local slotBind = ns.SkillCombo:GetBindingForActionSlot(slotNum)
                    if slotBind and slotBind ~= "" then
                        rec = byKey[slotBind:upper()]
                    end
                end
                if rec then
                    local badge = self.barBadges[btn]
                    if not badge then
                        badge = CreateFrame("Frame", nil, btn)
                        badge:SetSize(16, 16)
                        badge:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1)
                        badge:EnableMouse(false)
                        local bg = badge:CreateTexture(nil, "BACKGROUND")
                        bg:SetAllPoints()
                        bg:SetTexture(WHITE8X8)
                        bg:SetVertexColor(0.06, 0.08, 0.12, 0.92)
                        local ico = badge:CreateTexture(nil, "ARTWORK")
                        ico:SetPoint("TOPLEFT", 1, -1)
                        ico:SetPoint("BOTTOMRIGHT", -1, 1)
                        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                        badge.ico = ico
                        local tag = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        tag:SetPoint("TOP", badge, "TOP", 0, 2)
                        local fp = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
                        pcall(tag.SetFont, tag, fp, 7, "OUTLINE")
                        tag:SetText("2x")
                        tag:SetTextColor(1.0, 0.86, 0.30)
                        badge.tag = tag
                        self.barBadges[btn] = badge
                    end
                    local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or {}
                    if badge.tag then
                        badge.tag:SetText(tostring(math.max(2, #steps)) .. "x")
                    end
                    badge:SetFrameLevel(math.min(9999, ((btn.GetFrameLevel and btn:GetFrameLevel()) or 5) + 8))
                    local subStep = steps[2] or rec.spellB or steps[1] or rec.spellA
                    badge.ico:SetTexture((subStep and subStep.icon) or ICON_DEFAULT)
                    badge:Show()
                end
            end
        end
    end
end

local function BuildSpellPickerUnsafe(pm)
    pm:SetSize(470, 480)
    pm:SetPoint("CENTER")
    table.insert(UISpecialFrames, "SocialCentralSkillSpellPickerModal")
    Theme:PrepareTopOverlayModal(pm, 870)

        local hdr = CreateFrame("Frame", nil, pm)
        hdr:SetPoint("TOPLEFT", 12, -10)
        hdr:SetPoint("TOPRIGHT", -12, -10)
        hdr:SetHeight(24)

        local titleFs = hdr:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
        titleFs:SetPoint("LEFT", hdr, "LEFT", 0, 0)
        titleFs:SetText(L["Add Ability, Item or Action"])
        pm.titleFs = titleFs

        local closeBtn = Theme:CreateCloseButton(hdr, { size = 22, onClick = function() pm:Hide() end })
        closeBtn:SetPoint("RIGHT", hdr, "RIGHT", 2, 0)
        pm.closeBtn = closeBtn

        local helpBtn = Theme:CreateHelpButton(
            hdr,
            L["Add Ability, Item or Action"],
            L["Pick learned spells, equipped trinkets/gear, bag consumables, or tactical combat actions to add into your combo."],
            L["Switch tabs below to browse Spells (with live GCD/Cooldown tags), Trinkets & Items, or Combat Actions, then click any row."],
            18,
            { target = pm }
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
        pm.helpBtn = helpBtn
        titleFs:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
        titleFs:SetJustifyH("LEFT")

        Theme:MakeMovable(pm, { key = "skill_spell_picker", skipAutoRestore = true, handles = { hdr, pm } })

        pm._pickerTab = "spells"
        local tabWrap = CreateFrame("Frame", nil, pm)
        tabWrap:SetPoint("TOPLEFT", pm, "TOPLEFT", 14, -40)
        tabWrap:SetPoint("TOPRIGHT", pm, "TOPRIGHT", -14, -40)
        tabWrap:SetHeight(24)
        pm._tabWrap = tabWrap

        local pTabSpells = Theme:CreateButton(tabWrap, 118, 22, L["Abilities"], "tab")
        Theme:AutoFitButton(pTabSpells, 84, 14, 150)

        local pTabItems = Theme:CreateButton(tabWrap, 144, 22, L["Trinkets & Items"], "tab")
        Theme:AutoFitButton(pTabItems, 104, 14, 178)

        local pTabActions = Theme:CreateButton(tabWrap, 108, 22, L["Actions"], "tab")
        Theme:AutoFitButton(pTabActions, 80, 14, 140)
        pm._tabBtns = { spells = pTabSpells, items = pTabItems, actions = pTabActions }
        pm._tabOrder = { pTabSpells, pTabItems, pTabActions }
        local initTabH = math.max(24, Theme:FlowButtonGroup(tabWrap, pm._tabOrder, 6, 4, 0))
        tabWrap:SetHeight(initTabH)

        local searchBox = Theme:CreateEditBox(pm, { width = 442, height = 24, maxLetters = 64, clearButton = true, searchIcon = true, placeholder = L["Filter abilities, items or actions..."] })
        searchBox:SetPoint("TOPLEFT", tabWrap, "BOTTOMLEFT", 0, -6)
        searchBox:SetPoint("RIGHT", pm, "RIGHT", -14, 0)
        pm.searchBox = searchBox

        local listWrap = CreateFrame("Frame", nil, pm, "BackdropTemplate")
        listWrap:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -8)
        listWrap:SetPoint("BOTTOMRIGHT", pm, "BOTTOMRIGHT", -14, 14)
        pm.listWrap = listWrap

        local listObj = Theme:CreateScrollList(listWrap, 34, function(rowParent, _, rowHeight)
            local row = CreateFrame("Button", nil, rowParent)
            row:SetHeight(rowHeight)
            row:RegisterForClicks("AnyUp")
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetTexture(WHITE8X8)
            hl:SetVertexColor(0.35, 0.72, 1.0, 0.14)

            local ico = row:CreateTexture(nil, "ARTWORK")
            ico:SetSize(24, 24)
            ico:SetPoint("LEFT", row, "LEFT", 6, 0)
            ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.ico = ico

            local tagFs = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
            tagFs:SetPoint("RIGHT", row, "RIGHT", -8, 0)
            tagFs:SetJustifyH("RIGHT")
            tagFs:SetWordWrap(false)
            row.tagFs = tagFs

            local nameFs = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
            nameFs:SetPoint("LEFT", ico, "RIGHT", 8, 0)
            nameFs:SetPoint("RIGHT", tagFs, "LEFT", -8, 0)
            nameFs:SetJustifyH("LEFT")
            nameFs:SetWordWrap(false)
            row.nameFs = nameFs

            row:SetScript("OnClick", function(rBtn)
                local sp = rBtn._spellRec
                if sp and type(pm._onPick) == "function" then
                    local cb = pm._onPick
                    pm:Hide()
                    cb(sp)
                end
            end)
            return row
        end, function(row, item)
            row._spellRec = item
            row.ico:SetTexture(item.icon or ICON_DEFAULT)
            local disp = item.displayTitle or item.name or "?"
            row.nameFs:SetText(disp)
            row.tagFs:SetText(item.pickerBadge or "")
        end)
        listObj.container:SetAllPoints(listWrap)
        pm.listObj = listObj

        local function RefreshPickerList()
            local hlSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("highlight")) or 13
            if listObj.SetRowHeight then
                listObj:SetRowHeight(math.max(32, math.ceil(hlSz + 18)))
            end
            for tk, tb in pairs(pm._tabBtns) do
                Theme:AutoFitButton(tb, 80, 14, 178)
                Theme:StyleButton(tb, "tab")
                Theme:SetButtonActive(tb, pm._pickerTab == tk, "tab")
            end
            if pm._tabWrap and pm._tabOrder then
                local flowH = math.max(24, Theme:FlowButtonGroup(pm._tabWrap, pm._tabOrder, 6, 4, 0))
                pm._tabWrap:SetHeight(flowH)
            end
            local pool = {}
            if pm._pickerTab == "actions" then
                for _, act in ipairs(ns.SkillCombo:GetActionStepDefs()) do
                    pool[#pool + 1] = {
                        kind = "action",
                        actionId = act.actionId,
                        name = act.name,
                        normName = act.normName,
                        icon = act.icon,
                        displayTitle = act.name,
                        pickerBadge = "|cff3fb950" .. L["Action · Off-GCD"] .. "|r",
                    }
                end
            elseif pm._pickerTab == "items" then
                for _, eq in ipairs(ns.SkillCombo:GetEquipSlotActions()) do
                    pool[#pool + 1] = {
                        kind = "equip_slot",
                        equipSlot = eq.equipSlot,
                        name = eq.name,
                        normName = eq.normName,
                        icon = eq.icon,
                        displayTitle = (eq.equipped and eq.slotLabel and eq.name ~= eq.slotLabel) and (eq.slotLabel .. ": " .. eq.name) or eq.name,
                        pickerBadge = "|cff3fb950" .. L["Off-GCD · Slot"] .. "|r",
                    }
                end
                for _, bi in ipairs(ns.SkillCombo:ScanUsableBagItems()) do
                    local tm = ns.SkillCombo:GetStepTimingMeta(bi)
                    pool[#pool + 1] = {
                        kind = "item",
                        itemID = bi.itemID,
                        name = bi.name,
                        normName = bi.normName,
                        icon = bi.icon,
                        displayTitle = bi.name,
                        pickerBadge = tm.isOffGcd and ("|cff3fb950" .. L["Instant · Off-GCD"] .. "|r") or ("|cff58b8ff" .. L["Item"] .. "|r"),
                    }
                end
            else
                for _, sp in ipairs(ns.SkillCombo:ScanSpellbook()) do
                    local tm = ns.SkillCombo:GetStepTimingMeta(sp)
                    local badge
                    if tm.isNextSwing then
                        badge = "|cff3fb950" .. L["Next Swing"] .. "|r"
                    elseif tm.isOffGcd then
                        badge = "|cff3fb950" .. L["Off-GCD"] .. "|r"
                    elseif tm.hasCastTime then
                        badge = "|cff58b8ff" .. string.format(L["Cast %.1fs"], tm.castSec) .. "|r"
                    elseif tm.isLongCd then
                        badge = "|cffffa633" .. string.format(L["%ds CD"], math.ceil(tm.baseCdSec)) .. "|r"
                    elseif tm.baseCdSec >= 1.8 then
                        badge = "|cff9da7b5" .. string.format(L["%ds CD"], math.ceil(tm.baseCdSec)) .. "|r"
                    else
                        badge = "|cff9da7b5GCD|r"
                    end
                    pool[#pool + 1] = {
                        kind = "spell",
                        spellID = sp.spellID,
                        name = sp.name,
                        normName = sp.normName,
                        icon = sp.icon,
                        bookSlot = sp.bookSlot,
                        pickerBadge = badge,
                    }
                end
            end

            local q = Compat and Compat.LowerUtf8 and Compat.LowerUtf8(Compat.Trim(searchBox:GetText() or "")) or (searchBox:GetText() or ""):lower()
            local filtered = {}
            for _, item in ipairs(pool) do
                local nmLow = Compat and Compat.LowerUtf8 and Compat.LowerUtf8(item.displayTitle or item.name or "") or (item.displayTitle or item.name or ""):lower()
                if q == "" or nmLow:find(q, 1, true) then
                    filtered[#filtered + 1] = item
                end
            end
            listObj:SetData(filtered)
        end
        pm.RefreshPickerList = RefreshPickerList

        pTabSpells:SetScript("OnClick", function() pm._pickerTab = "spells"; RefreshPickerList() end)
        pTabItems:SetScript("OnClick", function() pm._pickerTab = "items"; RefreshPickerList() end)
        pTabActions:SetScript("OnClick", function() pm._pickerTab = "actions"; RefreshPickerList() end)

        searchBox:HookScript("OnTextChanged", function()
            RefreshPickerList()
        end)

        pm.ApplyTheme = function()
            local p = Theme:GetPalette()
            pm._scBlizzHeaderH = 34
            Theme:ApplyBackdrop(pm, "window", p)
            if pm._solidOpaqueBg then
                local bg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
                pm._solidOpaqueBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
            end
            Theme:ApplyBackdrop(listWrap, "inset", p)
            if pm.titleFs and p then
                local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
                pm.titleFs:SetTextColor(gc[1], gc[2], gc[3])
            end
            Theme:StyleButton(closeBtn, "default")
            if helpBtn and helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
            if Theme.StyleEditBox then Theme:StyleEditBox(searchBox) end
            if listObj and listObj.RefreshTheme then listObj:RefreshTheme() end
            RefreshPickerList()
        end
end

function SkillComboUI:OpenSpellPicker(onPick, opts)
    if not (self.pickerModal and self.pickerModal._scBuiltOk) then
        local built = Theme and Theme.BuildAtomicFrame and Theme:BuildAtomicFrame("SocialCentralSkillSpellPickerModal", function()
            return CreateFrame("Frame", "SocialCentralSkillSpellPickerModal", UIParent, "BackdropTemplate")
        end, BuildSpellPickerUnsafe, function()
            self.pickerModal = nil
        end)
        self.pickerModal = built
    end

    local pm = self.pickerModal
    if not pm then
        return
    end
    pm._onPick = onPick
    pm._pickerTab = (type(opts) == "table" and opts.defaultTab) or "spells"
    Theme:PrepareTopOverlayModal(pm, 870, { aboveShownModals = true })
    pm.ApplyTheme()
    pm.searchBox:SetText("")
    pm.RefreshPickerList()
    pm:Show()
    pm:Raise()
end

local function MakeInlineCheckBox(parent, labelText)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    local lbl = cb:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    lbl:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    lbl:SetText(labelText or "")
    local lw = (lbl.GetStringWidth and math.ceil(lbl:GetStringWidth() or 0)) or 0
    if lw <= 0 then
        lw = math.max(60, #(labelText or "") * 7)
    end
    if cb.SetHitRectInsets then
        cb:SetHitRectInsets(0, -(lw + 8), 0, 0)
    end
    cb._scLbl = lbl
    if Theme and Theme.StyleCheckbox then
        Theme:StyleCheckbox(cb, lbl)
        cb:HookScript("OnShow", function()
            Theme:StyleCheckbox(cb, lbl)
        end)
        if Theme.RegisterListener then
            Theme:RegisterListener(function()
                if cb and cb.IsVisible and cb:IsVisible() then
                    Theme:StyleCheckbox(cb, lbl)
                end
            end)
        end
    end
    return cb
end

local MAX_EDITOR_STEPS = 8

local function SyncStateMirrorFields(st)
    if type(st) ~= "table" then return end
    if type(st.steps) ~= "table" then
        st.steps = {}
        if st.spellA then st.steps[#st.steps + 1] = st.spellA end
        if st.spellB then st.steps[#st.steps + 1] = st.spellB end
    end
    st.spellA = st.steps[1]
    st.spellB = st.steps[2]
end

local function EnsureCombineStepRow(m, idx)
    m._stepRows = m._stepRows or {}
    if m._stepRows[idx] then
        return m._stepRows[idx]
    end
    local row = CreateFrame("Frame", nil, m._pipelineCard, "BackdropTemplate")
    row:SetHeight(38)

    local numFs = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    numFs:SetPoint("LEFT", row, "LEFT", 8, 0)
    numFs:SetWidth(18)
    numFs:SetJustifyH("CENTER")
    numFs:SetText(tostring(idx) .. ".")
    row.numFs = numFs

    local slotBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    slotBtn:SetSize(28, 28)
    slotBtn:SetPoint("LEFT", numFs, "RIGHT", 4, 0)
    slotBtn:RegisterForClicks("AnyUp")
    local ico = slotBtn:CreateTexture(nil, "ARTWORK")
    ico:SetAllPoints()
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slotBtn.ico = ico
    row.slotBtn = slotBtn

    local remBtn = Theme:CreateButton(row, 24, 22, "X", "danger")
    remBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.remBtn = remBtn

    local dnBtn = Theme:CreateButton(row, 24, 22, "v", "default")
    dnBtn:SetPoint("RIGHT", remBtn, "LEFT", -4, 0)
    row.dnBtn = dnBtn

    local upBtn = Theme:CreateButton(row, 24, 22, "^", "default")
    upBtn:SetPoint("RIGHT", dnBtn, "LEFT", -4, 0)
    row.upBtn = upBtn

    local badgeFs = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    badgeFs:SetPoint("RIGHT", upBtn, "LEFT", -8, 0)
    badgeFs:SetJustifyH("RIGHT")
    badgeFs:SetWordWrap(false)
    row.badgeFs = badgeFs

    local nameFs = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    nameFs:SetPoint("LEFT", slotBtn, "RIGHT", 8, 0)
    nameFs:SetPoint("RIGHT", badgeFs, "LEFT", -8, 0)
    nameFs:SetJustifyH("LEFT")
    nameFs:SetWordWrap(false)
    row.nameFs = nameFs

    local function AssignOrChange(mouseBtn)
        SyncStateMirrorFields(m._state)
        local held = SafeReadCursorSpell()
        if held then
            if ns.SkillCombo and ns.SkillCombo.CancelCursorKeepingSource then
                ns.SkillCombo:CancelCursorKeepingSource()
            elseif ClearCursor and not IsCombatLocked() then
                pcall(ClearCursor)
            end
            m._state.steps[idx] = held
            SyncStateMirrorFields(m._state)
            m:RefreshCombineState()
            return
        end
        if mouseBtn == "RightButton" then
            if m._state.steps[idx] then
                table.remove(m._state.steps, idx)
                SyncStateMirrorFields(m._state)
                m:RefreshCombineState()
            end
            return
        end
        SkillComboUI:OpenSpellPicker(function(picked)
            m._state.steps[idx] = picked
            SyncStateMirrorFields(m._state)
            m:RefreshCombineState()
        end)
    end
    slotBtn:SetScript("OnClick", function(_, mouseBtn) AssignOrChange(mouseBtn) end)
    slotBtn:SetScript("OnReceiveDrag", function() AssignOrChange("LeftButton") end)
    slotBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        local st = m._state and m._state.steps and m._state.steps[idx]
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        if st and st.name then
            GameTooltip:AddLine(st.name, 1.0, 0.85, 0.25)
            GameTooltip:AddLine(L["Left-click: replace · Drag & drop here · Right-click: remove"], 0.85, 0.88, 0.92, true)
        else
            GameTooltip:AddLine(L["Choose Ability, Item or Action"], 1.0, 0.85, 0.25)
        end
        GameTooltip:Show()
    end)
    slotBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    upBtn:SetScript("OnClick", function()
        SyncStateMirrorFields(m._state)
        if idx > 1 and m._state.steps[idx] then
            m._state.steps[idx], m._state.steps[idx - 1] = m._state.steps[idx - 1], m._state.steps[idx]
            SyncStateMirrorFields(m._state)
            m:RefreshCombineState()
        end
    end)
    dnBtn:SetScript("OnClick", function()
        SyncStateMirrorFields(m._state)
        if m._state.steps[idx] and idx < #m._state.steps then
            m._state.steps[idx], m._state.steps[idx + 1] = m._state.steps[idx + 1], m._state.steps[idx]
            SyncStateMirrorFields(m._state)
            m:RefreshCombineState()
        end
    end)
    remBtn:SetScript("OnClick", function()
        SyncStateMirrorFields(m._state)
        if m._state.steps[idx] then
            table.remove(m._state.steps, idx)
            SyncStateMirrorFields(m._state)
            m:RefreshCombineState()
        end
    end)

    m._stepRows[idx] = row
    return row
end

local function BuildCombinePipelineSection(m, content)
    local pipelineCard = CreateFrame("Frame", nil, content, "BackdropTemplate")
    pipelineCard:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    pipelineCard:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 0)
    pipelineCard:SetHeight(110)
    m._pipelineCard = pipelineCard

    local pipeTitle = pipelineCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
    pipeTitle:SetPoint("TOPLEFT", pipelineCard, "TOPLEFT", 10, -8)
    pipeTitle:SetPoint("TOPRIGHT", pipelineCard, "TOPRIGHT", -10, -8)
    pipeTitle:SetJustifyH("LEFT")
    pipeTitle:SetWordWrap(true)
    pipeTitle:SetText(L["Abilities & Actions in this Shortcut"])
    m._pipeTitle = pipeTitle

    local pipeBtnBar = CreateFrame("Frame", nil, pipelineCard)
    pipeBtnBar:SetPoint("TOPLEFT", pipeTitle, "BOTTOMLEFT", 0, -6)
    pipeBtnBar:SetPoint("TOPRIGHT", pipelineCard, "TOPRIGHT", -10, 0)
    pipeBtnBar:SetHeight(24)
    m._pipeBtnBar = pipeBtnBar

    local addSpellBtn = Theme:CreateButton(pipeBtnBar, 124, 22, "+ " .. L["Ability"], "primary")
    Theme:AutoFitButton(addSpellBtn, 102, 16, 210)
    addSpellBtn:SetScript("OnClick", function()
        SyncStateMirrorFields(m._state)
        local held = SafeReadCursorSpell()
        if held then
            if ns.SkillCombo and ns.SkillCombo.CancelCursorKeepingSource then
                ns.SkillCombo:CancelCursorKeepingSource()
            elseif ClearCursor and not IsCombatLocked() then
                pcall(ClearCursor)
            end
            if #m._state.steps < MAX_EDITOR_STEPS then
                m._state.steps[#m._state.steps + 1] = held
                SyncStateMirrorFields(m._state)
                m:RefreshCombineState()
            end
            return
        end
        SkillComboUI:OpenSpellPicker(function(picked)
            SyncStateMirrorFields(m._state)
            if #m._state.steps < MAX_EDITOR_STEPS then
                m._state.steps[#m._state.steps + 1] = picked
                local ana = ns.SkillCombo and ns.SkillCombo.AnalyzeComboSteps and ns.SkillCombo:AnalyzeComboSteps(m._state)
                if ana and #m._state.steps >= 2 and m._state.mode == "simultaneous" and #(ana.onGcdSteps or {}) >= 2 and not m._state.id then
                    m._state.mode = "smart_cycle"
                end
                SyncStateMirrorFields(m._state)
                m:RefreshCombineState()
            end
        end, { defaultTab = "spells" })
    end)
    addSpellBtn:SetScript("OnReceiveDrag", function()
        local held = SafeReadCursorSpell()
        if held then
            if ns.SkillCombo and ns.SkillCombo.CancelCursorKeepingSource then
                ns.SkillCombo:CancelCursorKeepingSource()
            elseif ClearCursor and not IsCombatLocked() then
                pcall(ClearCursor)
            end
            SyncStateMirrorFields(m._state)
            if #m._state.steps < MAX_EDITOR_STEPS then
                m._state.steps[#m._state.steps + 1] = held
                SyncStateMirrorFields(m._state)
                m:RefreshCombineState()
            end
        end
    end)
    m._addSpellBtn = addSpellBtn

    local addItemBtn = Theme:CreateButton(pipeBtnBar, 138, 22, "+ " .. L["Item / Action"], "default")
    Theme:AutoFitButton(addItemBtn, 112, 16, 220)
    addItemBtn:SetScript("OnClick", function()
        SkillComboUI:OpenSpellPicker(function(picked)
            SyncStateMirrorFields(m._state)
            if #m._state.steps < MAX_EDITOR_STEPS then
                m._state.steps[#m._state.steps + 1] = picked
                SyncStateMirrorFields(m._state)
                m:RefreshCombineState()
            end
        end, { defaultTab = "items" })
    end)
    m._addItemBtn = addItemBtn

    local autoOrderBtn = Theme:CreateButton(pipeBtnBar, 128, 22, L["Auto-Order"], "default")
    Theme:AutoFitButton(autoOrderBtn, 102, 16, 200)
    autoOrderBtn:SetScript("OnClick", function()
        SyncStateMirrorFields(m._state)
        if ns.SkillCombo and ns.SkillCombo.AutoOrderStepsSmartly then
            m._state.steps = ns.SkillCombo:AutoOrderStepsSmartly(m._state.steps)
            SyncStateMirrorFields(m._state)
            m:RefreshCombineState()
        end
    end)
    autoOrderBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Smart Auto-Order"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Automatically sorts instant Off-GCD actions, trinkets, and buffs first, followed by short-cooldown core skills, then longer cooldowns."], 0.88, 0.92, 0.96, true)
        GameTooltip:Show()
    end)
    autoOrderBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    m._autoOrderBtn = autoOrderBtn
    m._pipeToolbarBtns = { addSpellBtn, addItemBtn, autoOrderBtn }

    local pipeEmptyFs = pipelineCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    pipeEmptyFs:SetPoint("TOPLEFT", pipeBtnBar, "BOTTOMLEFT", 2, -8)
    pipeEmptyFs:SetPoint("TOPRIGHT", pipelineCard, "TOPRIGHT", -12, -8)
    pipeEmptyFs:SetJustifyH("LEFT")
    pipeEmptyFs:SetWordWrap(true)
    pipeEmptyFs:SetText(L["Click '+ Ability' or '+ Item / Action' above (or drop spells here) to combine 2 to 8 skills, trinkets, potions, and tactical actions."])
    m._pipeEmptyFs = pipeEmptyFs

    for i = 1, MAX_EDITOR_STEPS do
        local r = EnsureCombineStepRow(m, i)
        r:Hide()
    end

    local diagCard = CreateFrame("Frame", nil, content, "BackdropTemplate")
    diagCard:SetPoint("TOPLEFT", pipelineCard, "BOTTOMLEFT", 0, -8)
    diagCard:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -8)
    diagCard:SetHeight(56)
    m._diagCard = diagCard

    local diagStripe = diagCard:CreateTexture(nil, "ARTWORK", nil, 1)
    diagStripe:SetWidth(3)
    diagStripe:SetPoint("TOPLEFT", diagCard, "TOPLEFT", 1, -1)
    diagStripe:SetPoint("BOTTOMLEFT", diagCard, "BOTTOMLEFT", 1, 1)
    diagStripe:SetTexture(WHITE8X8)
    m._diagStripe = diagStripe

    local switchRecBtn = Theme:CreateButton(diagCard, 178, 22, L["Use Smart Cycle"], "primary")
    Theme:AutoFitButton(switchRecBtn, 136, 14, 240)
    switchRecBtn:SetPoint("TOPRIGHT", diagCard, "TOPRIGHT", -10, -8)
    switchRecBtn:SetScript("OnClick", function()
        local ana = ns.SkillCombo and ns.SkillCombo.AnalyzeComboSteps and ns.SkillCombo:AnalyzeComboSteps(m._state)
        m._state.mode = (ana and ana.recommendedMode) or "smart_cycle"
        m:RefreshCombineState()
    end)
    switchRecBtn:Hide()
    m._switchRecBtn = switchRecBtn

    local diagTitleFs = diagCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
    diagTitleFs:SetPoint("TOPLEFT", diagCard, "TOPLEFT", 12, -8)
    diagTitleFs:SetJustifyH("LEFT")
    diagTitleFs:SetWordWrap(true)
    m._diagTitleFs = diagTitleFs

    local diagBodyFs = diagCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    diagBodyFs:SetPoint("TOPLEFT", diagTitleFs, "BOTTOMLEFT", 0, -4)
    diagBodyFs:SetJustifyH("LEFT")
    diagBodyFs:SetWordWrap(true)
    if diagBodyFs.SetSpacing then diagBodyFs:SetSpacing(2) end
    m._diagBodyFs = diagBodyFs
end

local function BuildCombineModeSection(m, content)
    local modeHdr = content:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
    modeHdr:SetPoint("TOPLEFT", m._diagCard, "BOTTOMLEFT", 2, -10)
    modeHdr:SetText(L["How should the combined shortcut work?"])
    m._modeHdr = modeHdr

    local modeWrap = CreateFrame("Frame", nil, content)
    modeWrap:SetPoint("TOPLEFT", modeHdr, "BOTTOMLEFT", 0, -6)
    modeWrap:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -6)
    modeWrap:SetHeight(24)
    m._modeWrap = modeWrap

    local modeSpecs = {
        { id = "smart_cycle", label = L["Smart Cycle (Keep Clicking)"] },
        { id = "simultaneous", label = L["Simultaneous (1 Press)"] },
        { id = "sequence", label = L["Strict Sequence (1 -> 2 -> 3)"] },
        { id = "modifier", label = L["Modifier Key"] },
        { id = "smart_target", label = L["Enemy / Ally"] },
    }
    m._modeBtns = {}
    for i, ms in ipairs(modeSpecs) do
        local mb = Theme:CreateButton(modeWrap, 148, 24, ms.label, "default")
        Theme:AutoFitButton(mb, 118, 14, 280)
        mb._modeId = ms.id
        mb:SetScript("OnClick", function()
            m._state.mode = ms.id
            m:RefreshCombineState()
        end)
        m._modeBtns[i] = mb
    end
    local mh = Theme:FlowButtonGroup(modeWrap, m._modeBtns, 6, 6, 0)
    modeWrap:SetHeight(math.max(24, mh))

    local modeExplainFs = content:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    modeExplainFs:SetPoint("TOPLEFT", modeWrap, "BOTTOMLEFT", 2, -8)
    modeExplainFs:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)
    modeExplainFs:SetJustifyH("LEFT")
    modeExplainFs:SetWordWrap(true)
    if modeExplainFs.SetSpacing then modeExplainFs:SetSpacing(2) end
    m._modeExplainFs = modeExplainFs

    local subOptRow = CreateFrame("Frame", nil, content)
    subOptRow:SetPoint("TOPLEFT", modeExplainFs, "BOTTOMLEFT", -2, -8)
    subOptRow:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    subOptRow:SetHeight(26)
    m._subOptRow = subOptRow

    local seqResetChoices = { 0, 6, 8, 10, 12 }
    m._seqBtns = {}
    local seqLbl = subOptRow:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    seqLbl:SetPoint("LEFT", subOptRow, "LEFT", 2, 0)
    seqLbl:SetText(L["Reset timer:"])
    m._seqLbl = seqLbl
    local prevSeq = seqLbl
    for i, sec in ipairs(seqResetChoices) do
        local sb = Theme:CreateButton(subOptRow, 42, 22, (sec == 0) and L["Off"] or (tostring(sec) .. "s"), "default")
        Theme:AutoFitButton(sb, 34, 10, 92)
        sb:SetPoint("LEFT", prevSeq, "RIGHT", 5, 0)
        sb._secVal = sec
        sb:SetScript("OnClick", function()
            m._state.resetSec = sec
            m:RefreshCombineState()
        end)
        m._seqBtns[i] = sb
        prevSeq = sb
    end

    local weightCb = MakeInlineCheckBox(subOptRow, L["Prioritize fast cooldowns"])
    weightCb:SetScript("OnClick", function(selfCb)
        m._state.smartWeight = selfCb:GetChecked() and true or false
        m:RefreshCombineState()
    end)
    m._weightCb = weightCb

    local seqTargetCb = MakeInlineCheckBox(subOptRow, L["Target change"])
    seqTargetCb:SetScript("OnClick", function(selfCb)
        m._state.resetTarget = selfCb:GetChecked() and true or false
        m:RefreshCombineState()
    end)
    m._seqTargetCb = seqTargetCb

    local seqCombatCb = MakeInlineCheckBox(subOptRow, L["Leave combat"])
    seqCombatCb:SetScript("OnClick", function(selfCb)
        m._state.resetCombat = selfCb:GetChecked() and true or false
        m:RefreshCombineState()
    end)
    m._seqCombatCb = seqCombatCb

    local modChoiceSpecs = {
        { id = "shift", label = "Shift" },
        { id = "ctrl", label = "Ctrl" },
        { id = "alt", label = "Alt" },
    }
    m._modKeyBtns = {}
    local modLbl = subOptRow:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    modLbl:SetPoint("LEFT", subOptRow, "LEFT", 2, 0)
    modLbl:SetText(L["Hold key for extra steps:"])
    m._modLbl = modLbl
    local prevMk = modLbl
    for i, mc in ipairs(modChoiceSpecs) do
        local mkb = Theme:CreateButton(subOptRow, 66, 22, mc.label, "default")
        Theme:AutoFitButton(mkb, 64, 16, 104)
        mkb:SetPoint("LEFT", prevMk, "RIGHT", 8, 0)
        mkb._mk = mc.id
        mkb:SetScript("OnClick", function()
            m._state.modifierKey = mc.id
            m:RefreshCombineState()
        end)
        m._modKeyBtns[i] = mkb
        prevMk = mkb
    end
end

local function BuildCombineHelpersAndPreviewSection(m, content)
    local helpersRow = CreateFrame("Frame", nil, content)
    helpersRow:SetPoint("TOPLEFT", m._subOptRow, "BOTTOMLEFT", 0, -6)
    helpersRow:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    helpersRow:SetHeight(24)
    m._helpersRow = helpersRow

    local cbAutoAtk = MakeInlineCheckBox(helpersRow, L["Start Auto-Attack"])
    cbAutoAtk:SetScript("OnClick", function(selfCb)
        m._state.includeAutoAttack = selfCb:GetChecked() and true or false
        m:RefreshCombineState()
    end)
    m._cbAutoAtk = cbAutoAtk

    local cbPetAtk = MakeInlineCheckBox(helpersRow, L["Send Pet"])
    cbPetAtk:SetScript("OnClick", function(selfCb)
        m._state.includePetAttack = selfCb:GetChecked() and true or false
        m:RefreshCombineState()
    end)
    m._cbPetAtk = cbPetAtk

    local cbStopCast = MakeInlineCheckBox(helpersRow, L["Stop current cast first"])
    cbStopCast:SetScript("OnClick", function(selfCb)
        m._state.includeStopCasting = selfCb:GetChecked() and true or false
        m:RefreshCombineState()
    end)
    m._cbStopCast = cbStopCast

    local bindRow = CreateFrame("Frame", nil, content)
    bindRow:SetPoint("TOPLEFT", helpersRow, "BOTTOMLEFT", 0, -8)
    bindRow:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    bindRow:SetHeight(26)
    m._bindRow = bindRow

    local bindLbl = bindRow:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("highlight"))
    bindLbl:SetPoint("TOPLEFT", bindRow, "TOPLEFT", 2, -5)
    bindLbl:SetText(L["Shortcut keybind:"])
    m._bindLbl = bindLbl

    local keyBtn = Theme:CreateButton(bindRow, 128, 24, L["Set Key..."], "default")
    Theme:AutoFitButton(keyBtn, 114, 14, 186)
    keyBtn:SetPoint("LEFT", bindLbl, "RIGHT", 8, 0)
    keyBtn:RegisterForClicks("AnyUp")
    keyBtn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            m._state.keybind = nil
            m._state.linkedSlot = nil
            if m._state.id and ns.SkillCombo and ns.SkillCombo.SetComboKeybind then
                ns.SkillCombo:SetComboKeybind(m._state.id, nil)
            end
            m:RefreshCombineState()
            return
        end
        SkillComboUI:StartKeybindCapture(FormatComboTitle(m._state, 3), m._state.keybind, function(newKey)
            m._state.keybind = newKey
            m._state.linkedSlot = nil
            if m._state.id and ns.SkillCombo and ns.SkillCombo.SetComboKeybind then
                ns.SkillCombo:SetComboKeybind(m._state.id, newKey)
            end
            m:RefreshCombineState()
        end)
    end)
    m._keyBtn = keyBtn

    local clearKeyBtn = Theme:CreateButton(bindRow, 62, 22, L["Clear"], "default")
    Theme:AutoFitButton(clearKeyBtn, 58, 14, 122)
    clearKeyBtn:SetPoint("LEFT", keyBtn, "RIGHT", 6, 0)
    clearKeyBtn:SetScript("OnClick", function()
        m._state.keybind = nil
        m._state.linkedSlot = nil
        if m._state.id and ns.SkillCombo and ns.SkillCombo.SetComboKeybind then
            ns.SkillCombo:SetComboKeybind(m._state.id, nil)
        end
        m:RefreshCombineState()
    end)
    m._clearKeyBtn = clearKeyBtn

    local toBarBtn = Theme:CreateButton(bindRow, 134, 22, L["Place on Bar"], "default")
    Theme:AutoFitButton(toBarBtn, 116, 16, 206)
    toBarBtn:SetPoint("LEFT", clearKeyBtn, "RIGHT", 6, 0)
    toBarBtn:SetScript("OnClick", function()
        local okSave, resOrErr = ns.SkillCombo:SaveCombo(m._state)
        if okSave and resOrErr then
            m._state.id = resOrErr.id
            m:RefreshCombineState()
            m:RefreshMyList()
            m:RefreshSuggestionsList()
            SkillComboUI:StartOfficialSlotPick(resOrErr, true)
        elseif resOrErr == "same_spell" then
            m._statusFs:SetText("|cffffd24d" .. L["Pick at least two different abilities or actions to combine."] .. "|r")
        elseif resOrErr == "too_long" then
            m._statusFs:SetText("|cffff6b6b" .. L["Macro step exceeds Blizzard's 255-character limit. Remove an ability or helper."] .. "|r")
        else
            m._statusFs:SetText("|cffffd24d" .. L["Add at least 2 abilities or actions first."] .. "|r")
        end
    end)
    toBarBtn:SetScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Place on Official Action Bar"], 1.0, 0.85, 0.25)
        GameTooltip:AddLine(L["Saves this combo and lets you click any slot on Blizzard's official action bars to link that slot's keybind to this combo (you can also drag any icon straight from the Combo Bar!)."], 0.88, 0.92, 0.96, true)
        GameTooltip:Show()
    end)
    toBarBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    m._toBarBtn = toBarBtn

    local slotLinkFs = bindRow:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    slotLinkFs:SetPoint("LEFT", toBarBtn, "RIGHT", 8, 0)
    slotLinkFs:SetPoint("RIGHT", bindRow, "RIGHT", -2, 0)
    slotLinkFs:SetJustifyH("LEFT")
    slotLinkFs:SetWordWrap(false)
    m._slotLinkFs = slotLinkFs

    local prevCard = CreateFrame("Frame", nil, content, "BackdropTemplate")
    prevCard:SetPoint("TOPLEFT", bindRow, "BOTTOMLEFT", 0, -10)
    prevCard:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -10)
    prevCard:SetHeight(110)
    m._prevCard = prevCard

    local prevTitleFs = prevCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("caption"))
    prevTitleFs:SetPoint("TOPLEFT", prevCard, "TOPLEFT", 10, -8)
    prevTitleFs:SetText(L["Generated Combat-Safe Macro Preview"])
    m._prevTitleFs = prevTitleFs

    local prevCountFs = prevCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    prevCountFs:SetPoint("TOPRIGHT", prevCard, "TOPRIGHT", -10, -8)
    prevCountFs:SetText("0 / 255")
    m._prevCountFs = prevCountFs

    local prevBodyFs = prevCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    prevBodyFs:SetPoint("TOPLEFT", prevTitleFs, "BOTTOMLEFT", 0, -6)
    prevBodyFs:SetPoint("TOPRIGHT", prevCard, "TOPRIGHT", -10, -6)
    prevBodyFs:SetJustifyH("LEFT")
    prevBodyFs:SetJustifyV("TOP")
    prevBodyFs:SetWordWrap(true)
    if prevBodyFs.SetSpacing then prevBodyFs:SetSpacing(2) end
    m._prevBodyFs = prevBodyFs
end

local function BuildCombineTab(m, pCombine)
    m._pCombine = pCombine

    local sf = CreateFrame("ScrollFrame", "SocialCentralSkillComboCombineScroll", pCombine, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", pCombine, "TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", pCombine, "BOTTOMRIGHT", -22, 54)
    sf:EnableMouseWheel(true)
    if Theme and Theme.StyleScrollFrame then
        Theme:StyleScrollFrame(sf)
    end
    m._combineScroll = sf

    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(690, 520)
    sf:SetScrollChild(content)
    m._combineContent = content
    sf:SetScript("OnMouseWheel", function(selfSf, delta)
        local cur = selfSf:GetVerticalScroll() or 0
        local maxS = math.max(0, (content:GetHeight() or 0) - (selfSf:GetHeight() or 0))
        selfSf:SetVerticalScroll(math.max(0, math.min(maxS, cur - delta * 38)))
    end)
    sf:HookScript("OnSizeChanged", function()
        if m:IsShown() and m._activeTab == "combine" and m.RefreshCombineState then
            m:RefreshCombineState()
        end
    end)

    BuildCombinePipelineSection(m, content)
    BuildCombineModeSection(m, content)
    BuildCombineHelpersAndPreviewSection(m, content)

    local statusFs = pCombine:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    statusFs:SetPoint("BOTTOMLEFT", pCombine, "BOTTOMLEFT", 2, 32)
    statusFs:SetPoint("BOTTOMRIGHT", pCombine, "BOTTOMRIGHT", -2, 32)
    statusFs:SetJustifyH("LEFT")
    statusFs:SetWordWrap(true)
    m._statusFs = statusFs

    local cancelBtn = Theme:CreateButton(pCombine, 96, 26, L["Cancel"], "default")
    Theme:AutoFitButton(cancelBtn, 86, 16, 136)
    cancelBtn:SetPoint("BOTTOMLEFT", pCombine, "BOTTOMLEFT", 0, 0)
    cancelBtn:SetScript("OnClick", function() m:Hide() end)
    m._cancelBtn = cancelBtn

    local copyMacroBtn = Theme:CreateButton(pCombine, 130, 26, L["Copy Macro"], "default")
    Theme:AutoFitButton(copyMacroBtn, 110, 16, 170)
    copyMacroBtn:SetPoint("LEFT", cancelBtn, "RIGHT", 8, 0)
    copyMacroBtn:SetScript("OnClick", function()
        local body = ns.SkillCombo:BuildMacroBody(m._state, true)
        if body ~= "" and ns.UI and ns.UI.OpenCopyModal then
            ns.UI:OpenCopyModal(body, L["Copy Macro"], L["Press Ctrl+C to copy this macro if you also want to paste it into Blizzard's /macro window."])
        end
    end)
    m._copyMacroBtn = copyMacroBtn

    local deleteBtn = Theme:CreateButton(pCombine, 96, 26, L["Delete"], "danger")
    Theme:AutoFitButton(deleteBtn, 86, 14, 130)
    deleteBtn:SetPoint("LEFT", copyMacroBtn, "RIGHT", 8, 0)
    deleteBtn:SetScript("OnClick", function()
        if m._state.id then
            local ok = ns.SkillCombo:DeleteCombo(m._state.id)
            if ok then
                m._state.id = nil
                m:SelectTab("list")
            end
        end
    end)
    m._deleteBtn = deleteBtn

    local saveBtn = Theme:CreateButton(pCombine, 164, 26, L["Save Shortcut"], "primary")
    Theme:AutoFitButton(saveBtn, 140, 18, 236)
    saveBtn:SetPoint("BOTTOMRIGHT", pCombine, "BOTTOMRIGHT", 0, 0)
    saveBtn:SetScript("OnClick", function()
        local ok, errOrRec = ns.SkillCombo:SaveCombo(m._state)
        if ok then
            statusFs:SetText("|cff3fb950" .. L["Combined shortcut saved and ready!"] .. "|r")
            m._state.id = errOrRec and errOrRec.id or m._state.id
            m:RefreshCombineState()
            m:RefreshMyList()
            m:RefreshSuggestionsList()
            if C_Timer and C_Timer.After then
                C_Timer.After(0.55, function()
                    if m:IsShown() and m._activeTab == "combine" then
                        m:Hide()
                    end
                end)
            end
        elseif errOrRec == "combat" then
            statusFs:SetText("|cffff6b6b" .. L["Leave combat to edit ability shortcuts."] .. "|r")
        elseif errOrRec == "same_spell" then
            statusFs:SetText("|cffffd24d" .. L["Pick at least two different abilities or actions to combine."] .. "|r")
        elseif errOrRec == "limit_reached" then
            statusFs:SetText("|cffff6b6b" .. L["Maximum of 18 saved combos reached. Delete an unused one first."] .. "|r")
        elseif errOrRec == "too_long" then
            statusFs:SetText("|cffff6b6b" .. L["Macro step exceeds Blizzard's 255-character limit. Remove an ability or helper."] .. "|r")
        else
            statusFs:SetText("|cffffd24d" .. L["Add at least 2 abilities or actions first."] .. "|r")
        end
    end)
    m._saveBtn = saveBtn
end

local function BuildSuggestTab(m, pSuggest)
    local sugHdrCard = CreateFrame("Frame", nil, pSuggest, "BackdropTemplate")
    sugHdrCard:SetPoint("TOPLEFT", pSuggest, "TOPLEFT", 0, 0)
    sugHdrCard:SetPoint("TOPRIGHT", pSuggest, "TOPRIGHT", 0, 0)
    sugHdrCard:SetHeight(64)
    m._sugHdrCard = sugHdrCard

    local sugTitleFs = sugHdrCard:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    sugTitleFs:SetPoint("TOPLEFT", sugHdrCard, "TOPLEFT", 12, -10)
    sugTitleFs:SetPoint("TOPRIGHT", sugHdrCard, "TOPRIGHT", -12, -10)
    sugTitleFs:SetJustifyH("LEFT")
    sugTitleFs:SetWordWrap(true)
    m._sugTitleFs = sugTitleFs

    local sugAutoCb = MakeInlineCheckBox(sugHdrCard, L["Let Chromie suggest combos automatically as I train new spells"])
    sugAutoCb:SetPoint("TOPLEFT", sugTitleFs, "BOTTOMLEFT", -4, -6)
    if sugAutoCb._scLbl then
        sugAutoCb._scLbl:SetWordWrap(true)
    end
    sugAutoCb:SetScript("OnClick", function(selfCb)
        local s = GetSettings()
        if s then
            s.skillComboAutoSuggest = selfCb:GetChecked() and true or false
        end
        ns:Emit("SETTINGS_UPDATED")
        if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
    end)
    m._sugAutoCb = sugAutoCb

    local sugListWrap = CreateFrame("Frame", nil, pSuggest, "BackdropTemplate")
    sugListWrap:SetPoint("TOPLEFT", sugHdrCard, "BOTTOMLEFT", 0, -8)
    sugListWrap:SetPoint("BOTTOMRIGHT", pSuggest, "BOTTOMRIGHT", 0, 0)
    m._sugListWrap = sugListWrap

    local sf = CreateFrame("ScrollFrame", "SocialCentralSkillComboSugScroll", sugListWrap, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", sugListWrap, "TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", sugListWrap, "BOTTOMRIGHT", -22, 4)
    sf:EnableMouseWheel(true)
    if Theme and Theme.StyleScrollFrame then
        Theme:StyleScrollFrame(sf)
    end

    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(646, 1)
    sf:SetScrollChild(content)

    sf:SetScript("OnMouseWheel", function(selfSf, delta)
        local cur = selfSf:GetVerticalScroll() or 0
        local maxS = math.max(0, (content:GetHeight() or 0) - (selfSf:GetHeight() or 0))
        local nextS = math.max(0, math.min(maxS, cur - delta * 36))
        selfSf:SetVerticalScroll(nextS)
    end)

    local emptyRule = content:CreateTexture(nil, "ARTWORK")
    emptyRule:SetSize(84, 1)
    emptyRule:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -12)
    emptyRule:Hide()

    local emptyLabel = content:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    emptyLabel:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -18)
    emptyLabel:SetPoint("TOPRIGHT", content, "TOPRIGHT", -12, -18)
    emptyLabel:SetJustifyH("LEFT")
    emptyLabel:SetWordWrap(true)
    emptyLabel:Hide()

    local sugCards = {}
    local sugList = {
        container = sugListWrap,
        sf = sf,
        content = content,
        items = {},
        emptyText = nil,
    }

    local function CreateSugCard()
        local card = CreateFrame("Frame", nil, content, "BackdropTemplate")
        card:SetSize(644, 86)

        local stripe = card:CreateTexture(nil, "ARTWORK", nil, 1)
        stripe:SetWidth(3)
        stripe:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        stripe:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
        stripe:SetTexture(WHITE8X8)
        card.stripe = stripe

        local icoFrameA = card:CreateTexture(nil, "ARTWORK", nil, 0)
        icoFrameA:SetSize(30, 30)
        icoFrameA:SetPoint("TOPLEFT", card, "TOPLEFT", 11, -11)
        icoFrameA:SetTexture(WHITE8X8)
        icoFrameA:SetVertexColor(0.08, 0.09, 0.12, 0.92)

        local icoA = card:CreateTexture(nil, "ARTWORK", nil, 1)
        icoA:SetSize(28, 28)
        icoA:SetPoint("CENTER", icoFrameA, "CENTER", 0, 0)
        icoA:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.icoA = icoA

        local plusBadge = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
        plusBadge:SetPoint("LEFT", icoFrameA, "RIGHT", 2, 0)
        plusBadge:SetText("+")

        local icoFrameB = card:CreateTexture(nil, "ARTWORK", nil, 0)
        icoFrameB:SetSize(30, 30)
        icoFrameB:SetPoint("LEFT", plusBadge, "RIGHT", 2, 0)
        icoFrameB:SetTexture(WHITE8X8)
        icoFrameB:SetVertexColor(0.08, 0.09, 0.12, 0.92)

        local icoB = card:CreateTexture(nil, "ARTWORK", nil, 1)
        icoB:SetSize(28, 28)
        icoB:SetPoint("CENTER", icoFrameB, "CENTER", 0, 0)
        icoB:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.icoB = icoB

        local useBtn = Theme:CreateButton(card, 118, 24, L["Use Combo"], "primary")
        Theme:AutoFitButton(useBtn, 96, 18, 176)
        useBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -10)
        card.useBtn = useBtn

        local titleTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
        titleTxt:SetPoint("TOPLEFT", card, "TOPLEFT", 92, -10)
        titleTxt:SetJustifyH("LEFT")
        titleTxt:SetWordWrap(true)
        card.titleTxt = titleTxt

        local whyTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
        whyTxt:SetPoint("TOPLEFT", titleTxt, "BOTTOMLEFT", 0, -4)
        whyTxt:SetJustifyH("LEFT")
        whyTxt:SetWordWrap(true)
        if whyTxt.SetSpacing then whyTxt:SetSpacing(2) end
        card.whyTxt = whyTxt

        local metaTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
        metaTxt:SetPoint("TOPLEFT", whyTxt, "BOTTOMLEFT", 0, -6)
        metaTxt:SetJustifyH("LEFT")
        metaTxt:SetWordWrap(true)
        card.metaTxt = metaTxt

        useBtn:SetScript("OnClick", function()
            local sug = card._sugData
            if not sug then return end
            SkillComboUI:LoadSuggestionIntoModal(sug)
        end)
        return card
    end

    local function LayoutSuggestionsCards(resetScroll)
        local p = Theme:GetPalette()
        local isWarm = (p and (p.key == "blizzard" or p.key == "native"))
        local wrapW = sugListWrap:GetWidth() or 676
        if wrapW < 360 then wrapW = 676 end
        local cw = math.max(360, math.floor(wrapW - 30))
        content:SetWidth(cw)

        local ac = isWarm and { 0.88, 0.72, 0.28 } or (p and p.accentBorder or { 0.35, 0.78, 1.0 })
        emptyRule:SetColorTexture(ac[1], ac[2], ac[3], 0.35)
        if p and p.textMuted then
            emptyLabel:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
        end

        local items = sugList.items or {}
        if #items == 0 then
            for _, c in ipairs(sugCards) do
                c:Hide()
            end
            local hasEmpty = (sugList.emptyText ~= nil and sugList.emptyText ~= "")
            emptyLabel:SetText(sugList.emptyText or "")
            emptyRule:SetShown(hasEmpty)
            emptyLabel:SetShown(hasEmpty)
            content:SetHeight(math.max(120, math.floor((sugListWrap:GetHeight() or 200) - 10)))
            if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
            sf:SetVerticalScroll(0)
            return
        end

        emptyRule:Hide()
        emptyLabel:Hide()

        local yCursor = 2
        for idx, item in ipairs(items) do
            local card = sugCards[idx]
            if not card then
                card = CreateSugCard()
                sugCards[idx] = card
            end
            card._sugData = item
            Theme:ApplyBackdrop(card, (idx % 2 == 1) and "row" or "rowAlt", p)
            card.icoA:SetTexture((item.spellA and item.spellA.icon) or ICON_DEFAULT)
            card.icoB:SetTexture((item.spellB and item.spellB.icon) or ICON_DEFAULT)
            if card.icoA.SetDesaturated then card.icoA:SetDesaturated(not item.knownA) end
            if card.icoB.SetDesaturated then card.icoB:SetDesaturated(not item.knownB) end

            local statusTag = ""
            if item.alreadySaved then
                statusTag = "  |cff3fb950[" .. L["Active"] .. "]|r"
                card.stripe:SetVertexColor(0.25, 0.72, 0.31, 0.90)
            elseif item.isReady then
                statusTag = "  |cff58a6ff[" .. L["Ready"] .. "]|r"
                card.stripe:SetVertexColor(0.35, 0.65, 1.00, 0.90)
            else
                statusTag = "  |cff9da7b5[" .. L["Train missing spell"] .. "]|r"
                card.stripe:SetVertexColor(0.50, 0.54, 0.60, 0.50)
            end

            Theme:SetButtonText(card.useBtn, item.alreadySaved and L["Edit"] or L["Use Combo"])
            local btnW = Theme:AutoFitButton(card.useBtn, 96, 18, 176) or 116
            Theme:StyleButton(card.useBtn, item.alreadySaved and "default" or "primary")
            card.useBtn:SetEnabled(item.isReady == true or item.alreadySaved == true)

            local cardW = cw - 4
            local textW = math.max(180, cardW - 92 - btnW - 24)
            local metaW = math.max(220, cardW - 92 - 14)
            card.titleTxt:SetWidth(textW)
            card.whyTxt:SetWidth(textW)
            card.metaTxt:SetWidth(metaW)

            card.titleTxt:SetText((item.spellA.name or "?") .. " + " .. (item.spellB.name or "?") .. statusTag)
            card.whyTxt:SetText(L[item.whyKey] or item.whyKey or "")
            card.metaTxt:SetText(GetModeDisplayName(item.defaultMode) .. "  ·  " .. (L[item.sourceTag] or item.sourceTag or "WoW Forever"))

            local titleH = math.max(14, math.ceil((card.titleTxt.GetStringHeight and card.titleTxt:GetStringHeight()) or 14))
            local whyH = math.max(14, math.ceil((card.whyTxt.GetStringHeight and card.whyTxt:GetStringHeight()) or 14))
            local metaH = math.max(12, math.ceil((card.metaTxt.GetStringHeight and card.metaTxt:GetStringHeight()) or 12))
            local cardH = math.max(82, 10 + titleH + 4 + whyH + 6 + metaH + 10)

            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -yCursor)
            card:SetSize(cardW, cardH)
            card:Show()
            yCursor = yCursor + cardH + 6
        end
        for idx = #items + 1, #sugCards do
            sugCards[idx]:Hide()
        end

        content:SetHeight(math.max(1, yCursor))
        if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
        local maxS = math.max(0, yCursor - (sf:GetHeight() or 0))
        if resetScroll then
            sf:SetVerticalScroll(0)
        elseif (sf:GetVerticalScroll() or 0) > maxS then
            sf:SetVerticalScroll(maxS)
        end
    end

    function sugList:SetData(items, emptyText, resetScroll)
        self.items = items or {}
        self.emptyText = emptyText
        LayoutSuggestionsCards(resetScroll)
    end

    function sugList:RefreshTheme()
        local sb = sf.ScrollBar or (sf.GetName and sf:GetName() and _G[sf:GetName() .. "ScrollBar"]) or nil
        if sb then sb._scStyledSig = nil end
        if Theme and Theme.StyleScrollFrame then
            Theme:StyleScrollFrame(sf)
        end
        LayoutSuggestionsCards(false)
    end

    sugListWrap:HookScript("OnShow", function()
        LayoutSuggestionsCards(false)
    end)
    sugListWrap:HookScript("OnSizeChanged", function()
        if sugListWrap:IsVisible() then
            LayoutSuggestionsCards(false)
        end
    end)

    m._sugList = sugList
end

local function BuildMyListTab(m, pList)
    local listWrap = CreateFrame("Frame", nil, pList, "BackdropTemplate")
    listWrap:SetPoint("TOPLEFT", pList, "TOPLEFT", 0, 0)
    listWrap:SetPoint("BOTTOMRIGHT", pList, "BOTTOMRIGHT", 0, 34)
    m._listWrap = listWrap

    local myList = Theme:CreateScrollList(listWrap, 58, function(rowParent, _, rowHeight)
        local row = CreateFrame("Frame", nil, rowParent)
        row:SetHeight(rowHeight)
        local rBg = row:CreateTexture(nil, "BACKGROUND")
        rBg:SetAllPoints()
        rBg:SetTexture(WHITE8X8)
        rBg:SetVertexColor(1, 1, 1, 0.03)

        local icoA = row:CreateTexture(nil, "ARTWORK")
        icoA:SetSize(28, 28)
        icoA:SetPoint("LEFT", row, "LEFT", 8, 0)
        icoA:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icoA = icoA

        local icoB = row:CreateTexture(nil, "ARTWORK")
        icoB:SetSize(28, 28)
        icoB:SetPoint("LEFT", icoA, "RIGHT", 4, 0)
        icoB:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icoB = icoB

        local extraBadge = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
        extraBadge:SetPoint("BOTTOMRIGHT", icoB, "BOTTOMRIGHT", 2, -1)
        extraBadge:SetText("")
        row.extraBadge = extraBadge

        local delB = Theme:CreateButton(row, 26, 22, "X", "danger")
        delB:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.delB = delB

        local editB = Theme:CreateButton(row, 64, 22, L["Edit"], "default")
        Theme:AutoFitButton(editB, 56, 14, 96)
        editB:SetPoint("RIGHT", delB, "LEFT", -6, 0)
        row.editB = editB

        local keyRowB = Theme:CreateButton(row, 70, 22, L["Bind Key"], "default")
        Theme:AutoFitButton(keyRowB, 58, 14, 126)
        keyRowB:SetPoint("RIGHT", editB, "LEFT", -6, 0)
        row.keyRowB = keyRowB

        local togB = Theme:CreateButton(row, 70, 22, L["Active"], "primary")
        Theme:AutoFitButton(togB, 62, 14, 108)
        togB:SetPoint("RIGHT", keyRowB, "LEFT", -6, 0)
        row.togB = togB

        local titleTxt = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
        titleTxt:SetPoint("TOPLEFT", row, "TOPLEFT", 78, -10)
        titleTxt:SetPoint("RIGHT", togB, "LEFT", -8, 0)
        titleTxt:SetJustifyH("LEFT")
        titleTxt:SetWordWrap(false)
        row.titleTxt = titleTxt

        local subTxt = row:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
        subTxt:SetPoint("TOPLEFT", titleTxt, "BOTTOMLEFT", 0, -4)
        subTxt:SetPoint("RIGHT", togB, "LEFT", -8, 0)
        subTxt:SetJustifyH("LEFT")
        subTxt:SetWordWrap(false)
        row.subTxt = subTxt

        editB:SetScript("OnClick", function()
            if row._comboRec then
                SkillComboUI:LoadComboIntoModal(row._comboRec)
            end
        end)
        keyRowB:SetScript("OnClick", function()
            local rec = row._comboRec
            if not rec then return end
            local titleStr = FormatComboTitle(rec, 3)
            SkillComboUI:StartKeybindCapture(titleStr, rec.keybind, function(newKey)
                if ns.SkillCombo and ns.SkillCombo.SetComboKeybind then
                    ns.SkillCombo:SetComboKeybind(rec.id, newKey)
                end
            end)
        end)
        togB:SetScript("OnClick", function()
            if row._comboRec then
                ns.SkillCombo:ToggleComboEnabled(row._comboRec.id)
            end
        end)
        delB:SetScript("OnClick", function()
            if row._comboRec then
                ns.SkillCombo:DeleteCombo(row._comboRec.id)
            end
        end)
        return row
    end, function(row, item)
        row._comboRec = item
        local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(item)) or {}
        local stA = steps[1] or item.spellA
        local stB = steps[2] or item.spellB or stA
        row.icoA:SetTexture((stA and stA.icon) or ICON_DEFAULT)
        row.icoB:SetTexture((stB and stB.icon) or ICON_DEFAULT)
        if row.extraBadge then
            row.extraBadge:SetText((#steps > 2) and ("|cffffd24d+" .. tostring(#steps - 2) .. "|r") or "")
        end
        local keyBadge = (item.keybind and item.keybind ~= "") and ("  |cff3fb950[" .. item.keybind .. "]|r") or ""
        row.titleTxt:SetText(FormatComboTitle(item, 4) .. keyBadge)
        row.subTxt:SetText(GetModeDisplayName(item.mode))
        local on = (item.enabled ~= false)
        Theme:SetButtonText(row.togB, on and L["Active"] or L["Paused"])
        Theme:AutoFitButton(row.togB, 62, 14, 108)
        Theme:StyleButton(row.togB, on and "primary" or "default")
        Theme:SetButtonText(row.keyRowB, (item.keybind and item.keybind ~= "") and FormatCompactKey(item.keybind) or L["Bind Key"])
        Theme:AutoFitButton(row.keyRowB, 58, 14, 126)
        Theme:StyleButton(row.keyRowB, (item.keybind and item.keybind ~= "") and "primary" or "default")
        Theme:AutoFitButton(row.editB, 56, 14, 96)
        Theme:StyleButton(row.editB, "default")
        Theme:StyleButton(row.delB, "danger")
    end)
    myList.container:SetAllPoints(listWrap)
    m._myList = myList

    local newFromListBtn = Theme:CreateButton(pList, 170, 26, "+ " .. L["New Combined Shortcut"], "primary")
    Theme:AutoFitButton(newFromListBtn, 150, 18, 240)
    newFromListBtn:SetPoint("BOTTOMLEFT", pList, "BOTTOMLEFT", 0, 0)
    newFromListBtn:SetScript("OnClick", function()
        SkillComboUI:ResetModalToBlank()
        m:SelectTab("combine")
    end)
    m._newFromListBtn = newFromListBtn
end

local function BuildManagerModalUnsafe(m)
    m:SetSize(788, 668)
    m:SetPoint("CENTER")
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    table.insert(UISpecialFrames, "SocialCentralSkillComboModal")
    Theme:PrepareTopOverlayModal(m, 855, { aboveShownModals = true })

    local hdr = CreateFrame("Frame", nil, m)
    hdr:SetPoint("TOPLEFT", 14, -10)
    hdr:SetPoint("TOPRIGHT", -14, -10)
    hdr:SetHeight(26)

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("title"))
    titleFs:SetPoint("LEFT", hdr, "LEFT", 0, 0)
    titleFs:SetText(L["Skill Combiner & Class Advisor"])
    m.titleFs = titleFs

    local closeBtn = Theme:CreateCloseButton(hdr, { size = 22, onClick = function() m:Hide() end })
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", 2, 0)
    m.closeBtn = closeBtn

    local helpBtn = Theme:CreateHelpButton(
        hdr,
        L["Skill Combiner & Class Advisor"],
        L["Combine 2 to 8 abilities, trinkets, consumables, and tactical actions into one smart shortcut, automatically detecting cooldown conflicts and cycling without getting stuck when you keep clicking."],
        L["Add spells, trinkets, or actions in 'Combine / Edit', pick 'Smart Cycle (Keep Clicking)' for multi-skill rotations or 'Simultaneous' for Off-GCD bursts, bind any key or drag the Combo Bar icon onto your official bars."],
        18,
        {
            target = m,
            steps = {
                {
                    title = L["Multi-Skill & Item Builder"],
                    tag = "1/3 · " .. L["Spells, Trinkets & Actions"],
                    text = L["Combine up to 8 abilities, equipped trinkets/gear, bag consumables, and instant combat actions (Auto-Attack, Pet Attack, Stop Cast) — or hold Alt and drag spells together on your official bars."],
                    target = m,
                },
                {
                    title = L["Smart Cooldowns & Anti-Stall Cycle"],
                    tag = "2/3 · " .. L["Keep Clicking Without Jamming"],
                    text = L["SocialCentral checks each spell's cooldown & Global Cooldown, warns when abilities block each other on one press, fires Off-GCD buffs automatically, and rotates GCD skills cleanly on every click without stalling!"],
                    target = m,
                },
                {
                    title = L["Class Advisor & Chromie"],
                    tag = "3/3 · " .. L["WoW Forever Rotations"],
                    text = L["As you train new spells, Chromie identifies your class, explains the exact WoW Forever mechanic & synergy, and lets you set up proven rotations in 1 click."],
                    target = m,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    m.helpBtn = helpBtn
    local textSizeBtn = Theme.CreateHeaderTextSizeButton and Theme:CreateHeaderTextSizeButton(hdr, {
        minWidth = 26,
        height = 22,
        maxWidth = 38,
        tooltipAnchor = "ANCHOR_BOTTOMLEFT",
    }) or nil
    if textSizeBtn then
        textSizeBtn:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
        m._textSizeBtn = textSizeBtn
    end
    titleFs:SetPoint("RIGHT", textSizeBtn or helpBtn, "LEFT", -8, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)

    Theme:MakeMovable(m, {
        key = "skill_combo_modal",
        skipAutoRestore = true,
        handles = { hdr, m },
    })

    local tabCombine = Theme:CreateButton(m, 148, 24, L["Combine / Edit"], "tab")
    Theme:AutoFitButton(tabCombine, 126, 16, 200)
    tabCombine:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -40)

    local tabSuggest = Theme:CreateButton(m, 168, 24, L["Class Suggestions"], "tab")
    Theme:AutoFitButton(tabSuggest, 140, 16, 224)
    tabSuggest:SetPoint("LEFT", tabCombine, "RIGHT", 6, 0)

    local tabList = Theme:CreateButton(m, 134, 24, L["My Combos"], "tab")
    Theme:AutoFitButton(tabList, 112, 16, 215)
    tabList:SetPoint("LEFT", tabSuggest, "RIGHT", 6, 0)

    local chromieBtn = Theme:CreateButton(m, 124, 22, "   " .. L["Ask Chromie"], "default")
    Theme:AutoFitButton(chromieBtn, 108, 16, 178)
    chromieBtn:SetPoint("TOPRIGHT", m, "TOPRIGHT", -14, -41)
    local cIco = (chromieBtn._textLayer or chromieBtn):CreateTexture(nil, "OVERLAY", nil, 2)
    cIco:SetSize(14, 14)
    cIco:SetPoint("LEFT", chromieBtn, "LEFT", 6, 0)
    cIco:SetTexture(ICON_CHROMIE)
    cIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    chromieBtn:SetScript("OnClick", function()
        SkillComboUI:ShowClassGuideWithChromie(true)
    end)

    local pCombine = CreateFrame("Frame", nil, m)
    pCombine:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -72)
    pCombine:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 14)

    local pSuggest = CreateFrame("Frame", nil, m)
    pSuggest:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -72)
    pSuggest:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 14)
    pSuggest:Hide()

    local pList = CreateFrame("Frame", nil, m)
    pList:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -72)
    pList:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 14)
    pList:Hide()

    m._state = {
        id = nil,
        steps = {},
        spellA = nil,
        spellB = nil,
        mode = "smart_cycle",
        smartWeight = true,
        modifierKey = "shift",
        resetSec = 8,
        resetTarget = true,
        resetCombat = true,
        includeAutoAttack = false,
        includePetAttack = false,
        includeStopCasting = false,
        keybind = nil,
        linkedSlot = nil,
        catalogId = nil,
        foreverNote = nil,
    }

    BuildCombineTab(m, pCombine)
    BuildSuggestTab(m, pSuggest)
    BuildMyListTab(m, pList)

    function m:RefreshCombineState()
        local p = Theme:GetPalette()
        local st = m._state
        SyncStateMirrorFields(st)
        local steps = st.steps or {}
        local cw = math.max(420, (m._combineScroll and (m._combineScroll:GetWidth() or 690)) or 690)
        if m._combineContent then
            m._combineContent:SetWidth(cw)
        end

        if m._pipeTitle then
            m._pipeTitle:SetWidth(math.max(240, cw - 20))
            m._pipeTitle:SetText(string.format(L["Abilities & Actions (%d / %d)"], #steps, MAX_EDITOR_STEPS))
        end
        Theme:AutoFitButton(m._addSpellBtn, 102, 16, 210)
        Theme:AutoFitButton(m._addItemBtn, 112, 16, 220)
        Theme:AutoFitButton(m._autoOrderBtn, 102, 16, 200)
        if m._addSpellBtn then m._addSpellBtn:SetEnabled(#steps < MAX_EDITOR_STEPS) end
        if m._addItemBtn then m._addItemBtn:SetEnabled(#steps < MAX_EDITOR_STEPS) end
        if m._autoOrderBtn then m._autoOrderBtn:SetEnabled(#steps >= 2) end
        local pipeTitleH = math.max(14, math.ceil((m._pipeTitle and m._pipeTitle.GetStringHeight and m._pipeTitle:GetStringHeight()) or 16))
        local btnBarH = 24
        if m._pipeBtnBar and m._pipeToolbarBtns then
            m._pipeBtnBar:SetWidth(math.max(240, cw - 20))
            btnBarH = math.max(24, Theme:FlowButtonGroup(m._pipeBtnBar, m._pipeToolbarBtns, 6, 6, 0))
            m._pipeBtnBar:SetHeight(btnBarH)
        end
        local topHeaderUsed = 8 + pipeTitleH + 6 + btnBarH + 8

        local ana = (ns.SkillCombo and ns.SkillCombo.AnalyzeComboSteps)
            and ns.SkillCombo:AnalyzeComboSteps(st)
            or { stepsMeta = {}, offGcdSteps = {}, onGcdSteps = {}, tone = "info", title = "", detail = "" }

        local yPipe = topHeaderUsed
        local hRoleSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("heading")) or 14
        local stepRowH = math.max(36, math.ceil(hRoleSz + 20))
        if #steps == 0 then
            if m._pipeEmptyFs then m._pipeEmptyFs:Show() end
            for i = 1, MAX_EDITOR_STEPS do
                if m._stepRows and m._stepRows[i] then m._stepRows[i]:Hide() end
            end
            local emptyH = math.max(20, math.ceil((m._pipeEmptyFs and m._pipeEmptyFs.GetStringHeight and m._pipeEmptyFs:GetStringHeight()) or 20))
            yPipe = topHeaderUsed + emptyH + 8
        else
            if m._pipeEmptyFs then m._pipeEmptyFs:Hide() end
            for i = 1, MAX_EDITOR_STEPS do
                local row = m._stepRows and m._stepRows[i]
                local item = steps[i]
                if row and item then
                    local meta = ana.stepsMeta and ana.stepsMeta[i]
                    row.slotBtn.ico:SetTexture(item.icon or ICON_DEFAULT)
                    row.nameFs:SetText(item.name or "?")
                    local bTxt = meta and meta.badgeText or ""
                    if meta and meta.badgeKind == "action" or (meta and meta.badgeKind == "offgcd") or (meta and meta.badgeKind == "nextswing") then
                        row.badgeFs:SetText("|cff3fb950" .. bTxt .. "|r")
                    elseif meta and meta.badgeKind == "longcd" then
                        row.badgeFs:SetText("|cffffa633" .. bTxt .. "|r")
                    elseif meta and meta.badgeKind == "cast" then
                        row.badgeFs:SetText("|cff58b8ff" .. bTxt .. "|r")
                    else
                        row.badgeFs:SetText("|cff9da7b5" .. bTxt .. "|r")
                    end
                    local bW = math.ceil((row.badgeFs.GetStringWidth and row.badgeFs:GetStringWidth()) or 76)
                    row.badgeFs:SetWidth(math.max(60, math.min(200, bW + 6)))
                    Theme:ApplyBackdrop(row, (i % 2 == 1) and "row" or "rowAlt", p)
                    row.upBtn:SetEnabled(i > 1)
                    row.dnBtn:SetEnabled(i < #steps)
                    Theme:StyleButton(row.upBtn, "default")
                    Theme:StyleButton(row.dnBtn, "default")
                    Theme:StyleButton(row.remBtn, "danger")
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", m._pipelineCard, "TOPLEFT", 8, -yPipe)
                    row:SetPoint("TOPRIGHT", m._pipelineCard, "TOPRIGHT", -8, -yPipe)
                    row:SetHeight(stepRowH)
                    row:Show()
                    yPipe = yPipe + stepRowH + 4
                elseif row then
                    row:Hide()
                end
            end
        end
        m._pipelineCard:SetHeight(math.max(topHeaderUsed + 30, yPipe + 6))

        if m._diagCard and m._diagTitleFs and m._diagBodyFs and m._diagStripe then
            local showSw = (ana.showSwitchBtn == true)
            if m._switchRecBtn then
                m._switchRecBtn:SetShown(showSw)
                if showSw then
                    local recLbl = (ana.recommendedMode == "smart_cycle") and L["Use Smart Cycle"] or L["Use Simultaneous"]
                    Theme:SetButtonText(m._switchRecBtn, recLbl)
                    Theme:AutoFitButton(m._switchRecBtn, 136, 14, 240)
                    Theme:StyleButton(m._switchRecBtn, "primary")
                end
            end
            local swReserve = showSw and ((m._switchRecBtn:GetWidth() or 160) + 18) or 12
            m._diagTitleFs:SetWidth(math.max(220, cw - 20 - swReserve))
            m._diagBodyFs:SetWidth(math.max(240, cw - 24))
            m._diagTitleFs:SetText(ana.title or "")
            m._diagBodyFs:SetText(ana.detail or "")
            if ana.tone == "warn" then
                m._diagStripe:SetVertexColor(0.98, 0.72, 0.22, 0.95)
                m._diagTitleFs:SetTextColor(1.0, 0.80, 0.30)
            elseif ana.tone == "good" then
                m._diagStripe:SetVertexColor(0.25, 0.78, 0.42, 0.95)
                m._diagTitleFs:SetTextColor(0.38, 0.88, 0.54)
            else
                m._diagStripe:SetVertexColor(0.35, 0.68, 1.0, 0.90)
                m._diagTitleFs:SetTextColor(0.55, 0.82, 1.0)
            end
            if p and p.text then
                m._diagBodyFs:SetTextColor(p.text[1], p.text[2], p.text[3])
            end
            local dtH = math.max(14, math.ceil((m._diagTitleFs.GetStringHeight and m._diagTitleFs:GetStringHeight()) or 14))
            local dbH = math.max(14, math.ceil((m._diagBodyFs.GetStringHeight and m._diagBodyFs:GetStringHeight()) or 14))
            m._diagCard:SetHeight(math.max(54, 8 + dtH + 4 + dbH + 10))
        end

        for _, mb in ipairs(m._modeBtns) do
            Theme:AutoFitButton(mb, 118, 14, 280)
            Theme:StyleButton(mb, (mb._modeId == st.mode) and "primary" or "default")
        end
        if m._modeWrap then
            local mh = Theme:FlowButtonGroup(m._modeWrap, m._modeBtns, 6, 6, 0)
            m._modeWrap:SetHeight(math.max(24, mh))
        end

        if st.mode == "smart_cycle" then
            m._modeExplainFs:SetText("|cff8ab4f8" .. L["Fires all Off-GCD buffs, trinkets, and actions simultaneously on every press, while automatically cycling through Global-Cooldown abilities click-by-click without ever freezing if one skill is on cooldown!"] .. "|r")
        elseif st.mode == "sequence" then
            m._modeExplainFs:SetText("|cff8ab4f8" .. L["Strict order (/castsequence): 1st click casts Step 1, 2nd casts Step 2, etc. Waits cleanly if Step 1 isn't ready yet — ideal for deliberate openers."] .. "|r")
        elseif st.mode == "modifier" then
            m._modeExplainFs:SetText("|cff8ab4f8" .. L["Normal press casts Step 1; holding the chosen modifier key casts Step 2 (extra steps automatically map to Shift, Ctrl, Alt on the exact same shortcut)."] .. "|r")
        elseif st.mode == "smart_target" then
            m._modeExplainFs:SetText("|cff8ab4f8" .. L["Automatically casts Step 1 on enemy targets and Step 2 on friendly targets (or mouseover/yourself), alongside all Off-GCD buffs."] .. "|r")
        else
            local simNote = L["Attempts all steps together on 1 press. Works instantaneously when at most ONE spell triggers the 1.5s Global Cooldown (e.g. Trinket + Berserking + Mortal Strike)."]
            if type(st.foreverNote) == "string" and st.foreverNote ~= "" then
                simNote = L[st.foreverNote] or st.foreverNote
            end
            m._modeExplainFs:SetText("|cff8ab4f8" .. simNote .. "|r")
        end

        local isCyc = (st.mode == "smart_cycle")
        local isSeq = (st.mode == "sequence")
        local isMod = (st.mode == "modifier")
        local showSub = (isCyc or isSeq or isMod)
        m._subOptRow:SetShown(showSub)

        m._seqLbl:SetShown(isSeq)
        for _, sb in ipairs(m._seqBtns) do
            sb:SetShown(isSeq)
            Theme:StyleButton(sb, (sb._secVal == (tonumber(st.resetSec) or 0)) and "primary" or "default")
        end
        m._weightCb:SetShown(isCyc)
        m._weightCb:SetChecked(st.smartWeight ~= false)
        m._seqTargetCb:SetShown(isCyc or isSeq)
        m._seqTargetCb:SetChecked(st.resetTarget ~= false)
        m._seqCombatCb:SetShown(isCyc or isSeq)
        m._seqCombatCb:SetChecked(st.resetCombat ~= false)
        m._modLbl:SetShown(isMod)
        for _, mkb in ipairs(m._modKeyBtns) do
            mkb:SetShown(isMod)
            Theme:StyleButton(mkb, (mkb._mk == (st.modifierKey or "shift")) and "primary" or "default")
        end

        local subH = 26
        if isCyc then
            local cbs = { m._weightCb, m._seqTargetCb, m._seqCombatCb }
            local sx, sy = 0, -2
            for _, cbItem in ipairs(cbs) do
                local lw = (cbItem._scLbl and cbItem._scLbl.GetStringWidth and cbItem._scLbl:GetStringWidth()) or 90
                local cwItem = math.ceil(lw + 32)
                if sx > 0 and (sx + cwItem) > cw then sx = 0; sy = sy - 24 end
                cbItem:ClearAllPoints()
                cbItem:SetPoint("TOPLEFT", m._subOptRow, "TOPLEFT", sx, sy)
                if cbItem.SetHitRectInsets then cbItem:SetHitRectInsets(0, -(lw + 8), 0, 0) end
                sx = sx + cwItem + 12
            end
            subH = math.abs(sy) + 22
        elseif isSeq then
            local sx, sy = 0, -2
            local lastItem = m._seqLbl
            m._seqLbl:ClearAllPoints()
            m._seqLbl:SetPoint("TOPLEFT", m._subOptRow, "TOPLEFT", 2, -4)
            sx = math.ceil((m._seqLbl.GetStringWidth and m._seqLbl:GetStringWidth()) or 70) + 8
            for _, sb in ipairs(m._seqBtns) do
                Theme:AutoFitButton(sb, 34, 10, 92)
                sb:ClearAllPoints()
                sb:SetPoint("LEFT", lastItem, "RIGHT", 5, 0)
                lastItem = sb
                sx = sx + (sb:GetWidth() or 42) + 5
            end
            for _, cbItem in ipairs({ m._seqTargetCb, m._seqCombatCb }) do
                local lw = (cbItem._scLbl and cbItem._scLbl.GetStringWidth and cbItem._scLbl:GetStringWidth()) or 80
                local cwItem = math.ceil(lw + 32)
                if sx > 0 and (sx + cwItem) > cw then sx = 0; sy = sy - 24 end
                cbItem:ClearAllPoints()
                cbItem:SetPoint("TOPLEFT", m._subOptRow, "TOPLEFT", sx, sy)
                if cbItem.SetHitRectInsets then cbItem:SetHitRectInsets(0, -(lw + 8), 0, 0) end
                sx = sx + cwItem + 12
            end
            subH = math.abs(sy) + 24
        elseif isMod then
            local mx, my = 2, -2
            m._modLbl:ClearAllPoints()
            m._modLbl:SetPoint("TOPLEFT", m._subOptRow, "TOPLEFT", 2, -4)
            local modLblW = math.ceil((m._modLbl.GetStringWidth and m._modLbl:GetStringWidth()) or 140)
            mx = modLblW + 10
            for _, mkb in ipairs(m._modKeyBtns) do
                Theme:AutoFitButton(mkb, 64, 16, 114)
                local mw = mkb:GetWidth() or 68
                if mx > 2 and (mx + mw) > cw then
                    mx = 2
                    my = my - 26
                end
                mkb:ClearAllPoints()
                mkb:SetPoint("TOPLEFT", m._subOptRow, "TOPLEFT", mx, my)
                mx = mx + mw + 8
            end
            subH = math.abs(my) + 24
        end
        m._subOptRow:SetHeight(showSub and subH or 1)

        if m._helpersRow then
            local cbs = { m._cbAutoAtk, m._cbPetAtk, m._cbStopCast }
            local hx, hy, rowH = 0, 0, 22
            for _, cbItem in ipairs(cbs) do
                if cbItem then
                    local lw = (cbItem._scLbl and cbItem._scLbl.GetStringWidth and cbItem._scLbl:GetStringWidth()) or 90
                    local cwItem = math.ceil(lw + 32)
                    if hx > 0 and (hx + cwItem) > cw then hx = 0; hy = hy - 24 end
                    cbItem:ClearAllPoints()
                    cbItem:SetPoint("TOPLEFT", m._helpersRow, "TOPLEFT", hx, hy)
                    if cbItem.SetHitRectInsets then cbItem:SetHitRectInsets(0, -(lw + 8), 0, 0) end
                    hx = hx + cwItem + 14
                end
            end
            m._helpersRow:SetHeight(math.abs(hy) + rowH)
            m._helpersRow:ClearAllPoints()
            m._helpersRow:SetPoint("TOPLEFT", m._subOptRow, "BOTTOMLEFT", 0, showSub and -6 or 0)
            m._helpersRow:SetPoint("RIGHT", m._combineContent, "RIGHT", 0, 0)
        end

        if m._bindRow and m._bindLbl and m._keyBtn and m._clearKeyBtn and m._toBarBtn and m._slotLinkFs then
            local lblW = math.ceil((m._bindLbl.GetStringWidth and m._bindLbl:GetStringWidth()) or 110)
            local kw = Theme:AutoFitButton(m._keyBtn, 114, 14, 186) or 128
            local clw = Theme:AutoFitButton(m._clearKeyBtn, 58, 14, 122) or 68
            local tbw = Theme:AutoFitButton(m._toBarBtn, 116, 16, 206) or 140
            local usedW = lblW + 8 + kw + 6 + clw + 6 + tbw + 10
            m._slotLinkFs:ClearAllPoints()
            if (cw - usedW) >= 130 then
                m._slotLinkFs:SetPoint("LEFT", m._toBarBtn, "RIGHT", 8, 0)
                m._slotLinkFs:SetPoint("RIGHT", m._bindRow, "RIGHT", -2, 0)
                m._bindRow:SetHeight(26)
            else
                m._slotLinkFs:SetPoint("TOPLEFT", m._bindRow, "TOPLEFT", 2, -30)
                m._slotLinkFs:SetPoint("RIGHT", m._bindRow, "RIGHT", -2, 0)
                m._bindRow:SetHeight(48)
            end
        end

        m._cbAutoAtk:SetChecked(st.includeAutoAttack == true)
        m._cbPetAtk:SetChecked(st.includePetAttack == true)
        m._cbStopCast:SetChecked(st.includeStopCasting == true)

        Theme:SetButtonText(m._keyBtn, (st.keybind and st.keybind ~= "") and st.keybind or L["Set Key..."])
        Theme:StyleButton(m._keyBtn, (st.keybind and st.keybind ~= "") and "primary" or "default")

        if st.linkedSlot and st.keybind and st.keybind ~= "" then
            m._slotLinkFs:SetText("|cff3fb950" .. string.format(L["Linked to Slot #%d"], st.linkedSlot) .. "|r")
        elseif st.keybind and st.keybind ~= "" then
            m._slotLinkFs:SetText("|cff3fb950" .. L["Active in combat"] .. "|r")
        else
            m._slotLinkFs:SetText("|cff9da7b5" .. L["Drag on Combo Bar or bind key"] .. "|r")
        end

        local exec = (ns.SkillCombo and ns.SkillCombo.BuildComboExecution)
            and ns.SkillCombo:BuildComboExecution(st)
            or { primaryMacro = "", exportMacro = "", stepMacros = {}, stepSequence = {}, isMultiStepCycle = false, macroChars = 0 }
        local previewText = ""
        local maxByteLen = #(exec.primaryMacro or "")
        if #steps < 2 then
            previewText = "|cff7a828e" .. L["Add at least 2 abilities or actions above to preview."] .. "|r"
        elseif st.mode == "smart_cycle" and exec.isMultiStepCycle then
            local linesOut = {}
            for si, seqSt in ipairs(exec.stepSequence or {}) do
                linesOut[#linesOut + 1] = string.format("|cff3fb950%s %d:|r %s", L["Click"], si, tostring(seqSt.name or "?"))
                if exec.stepMacros[si] and #exec.stepMacros[si] > maxByteLen then
                    maxByteLen = #exec.stepMacros[si]
                end
            end
            if #(ana.offGcdSteps or {}) > 0 then
                local oNames = {}
                for _, os in ipairs(ana.offGcdSteps) do oNames[#oNames + 1] = os.name end
                linesOut[#linesOut + 1] = "|cff58b8ff" .. L["Every click (Off-GCD):"] .. "|r " .. table.concat(oNames, ", ")
            end
            previewText = table.concat(linesOut, "\n") .. "\n\n|cff9da7b5" .. L["Step 1 Macro:"] .. "|r\n" .. (exec.primaryMacro or "")
        else
            previewText = exec.primaryMacro or ""
        end
        m._prevBodyFs:SetWidth(math.max(240, cw - 22))
        m._prevBodyFs:SetText(previewText)
        m._prevCountFs:SetText(string.format("%d / 255", maxByteLen))
        if maxByteLen > 255 then
            m._prevCountFs:SetTextColor(1.0, 0.35, 0.35)
        else
            m._prevCountFs:SetTextColor(0.65, 0.72, 0.80)
        end
        local pbH = math.max(44, math.ceil((m._prevBodyFs.GetStringHeight and m._prevBodyFs:GetStringHeight()) or 44))
        m._prevCard:SetHeight(36 + pbH + 10)

        if m._combineContent and m._combineScroll then
            local totalH = (m._pipelineCard:GetHeight() or 88) + 8
                + (m._diagCard:GetHeight() or 54) + 10
                + (m._modeHdr:GetHeight() or 18) + 6
                + (m._modeWrap:GetHeight() or 24) + 8
                + (m._modeExplainFs:GetStringHeight() or 20) + 8
                + (m._subOptRow:GetHeight() or 24) + 6
                + (m._helpersRow:GetHeight() or 24) + 8
                + (m._bindRow:GetHeight() or 26) + 10
                + (m._prevCard:GetHeight() or 100) + 16
            m._combineContent:SetHeight(math.max(420, math.ceil(totalH)))
            if m._combineScroll.UpdateScrollChildRect then
                m._combineScroll:UpdateScrollChildRect()
            end
        end

        m._deleteBtn:SetShown(st.id ~= nil)
        Theme:SetButtonText(m._saveBtn, (st.id ~= nil) and L["Update Shortcut"] or L["Save Shortcut"])
        Theme:AutoFitButton(m._saveBtn, 140, 20, 236)
    end

    function m:RefreshSuggestionsList()
        local s = GetSettings()
        m._sugAutoCb:SetChecked((not s) or (s.skillComboAutoSuggest ~= false))
        local ready, upcoming, classFile, className = ns.SkillCombo:GetClassSuggestions()
        local hex = (classFile and CLASS_HEX[classFile]) or "ffffd24d"
        local readyBadge = (#ready == 1) and L["1 ready now"] or string.format(L["%d ready now"], #ready)
        m._sugTitleFs:SetText(string.format(L["WoW Forever Rotations for |c%s%s|r  (%s)"], hex, className or "?", readyBadge))

        local hdrW = math.max(360, (m._sugHdrCard and m._sugHdrCard:GetWidth()) or 720)
        if m._sugAutoCb and m._sugAutoCb._scLbl then
            local lblW = math.max(240, hdrW - 48)
            m._sugAutoCb._scLbl:SetWidth(lblW)
            local rw = math.ceil((m._sugAutoCb._scLbl.GetStringWidth and m._sugAutoCb._scLbl:GetStringWidth()) or lblW)
            if m._sugAutoCb.SetHitRectInsets then
                m._sugAutoCb:SetHitRectInsets(0, -(math.min(lblW, rw) + 8), 0, 0)
            end
        end
        local tH = math.max(16, math.ceil((m._sugTitleFs.GetStringHeight and m._sugTitleFs:GetStringHeight()) or 16))
        local cH = math.max(16, math.ceil((m._sugAutoCb and m._sugAutoCb._scLbl and m._sugAutoCb._scLbl.GetStringHeight and m._sugAutoCb._scLbl:GetStringHeight()) or 16))
        if m._sugHdrCard then
            m._sugHdrCard:SetHeight(math.max(66, 10 + tH + 8 + cH + 10))
        end

        local rows = {}
        for _, r in ipairs(ready) do
            r.isReady = true
            rows[#rows + 1] = r
        end
        for _, u in ipairs(upcoming) do
            u.isReady = false
            rows[#rows + 1] = u
        end
        m._sugList:SetData(rows, L["No class suggestions available yet."])
    end

    function m:RefreshMyList()
        local list = ns.SkillCombo:GetCombos()
        Theme:SetButtonText(tabList, string.format(L["My Combos (%d)"], #list))
        Theme:AutoFitButton(tabList, 112, 16, 215)
        local hSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("heading")) or 14
        local bSz = (Theme.GetRoleFontSize and Theme:GetRoleFontSize("body")) or 13
        if m._myList and m._myList.SetRowHeight then
            m._myList:SetRowHeight(math.max(58, math.ceil(hSz + bSz + 30)))
        end
        m._myList:SetData(list, L["No combined shortcuts yet. Hold Alt + drag an ability onto another on your bars, or pick one from Class Suggestions!"])
    end

    function m:SelectTab(tabId)
        m._activeTab = tabId or "combine"
        if m._statusFs then
            m._statusFs:SetText("")
        end
        if m._keyBtn then
            SkillComboUI:StopKeybindCapture()
        end
        pCombine:SetShown(m._activeTab == "combine")
        pSuggest:SetShown(m._activeTab == "suggest")
        pList:SetShown(m._activeTab == "list")
        Theme:StyleButton(tabCombine, "tab")
        Theme:SetButtonActive(tabCombine, m._activeTab == "combine", "tab")
        Theme:StyleButton(tabSuggest, "tab")
        Theme:SetButtonActive(tabSuggest, m._activeTab == "suggest", "tab")
        Theme:StyleButton(tabList, "tab")
        Theme:SetButtonActive(tabList, m._activeTab == "list", "tab")
        if m._activeTab == "combine" then
            m:RefreshCombineState()
        elseif m._activeTab == "suggest" then
            m:RefreshSuggestionsList()
        else
            m:RefreshMyList()
        end
    end
    tabCombine:SetScript("OnClick", function() m:SelectTab("combine") end)
    tabSuggest:SetScript("OnClick", function() m:SelectTab("suggest") end)
    tabList:SetScript("OnClick", function() m:SelectTab("list") end)

    function m:ApplyTheme()
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(m, "window", p)
        if m._solidOpaqueBg then
            local bg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
            m._solidOpaqueBg:SetVertexColor(bg[1], bg[2], bg[3], 1.0)
        end
        if m.titleFs and p then
            local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
            m.titleFs:SetTextColor(gc[1], gc[2], gc[3])
        end
        Theme:ApplyBackdrop(m._pipelineCard, "surface", p)
        Theme:ApplyBackdrop(m._diagCard, "inset", p)
        Theme:ApplyBackdrop(m._prevCard, "inset", p)
        Theme:ApplyBackdrop(m._sugHdrCard, "surface", p)
        Theme:ApplyBackdrop(m._sugListWrap, "inset", p)
        Theme:ApplyBackdrop(m._listWrap, "inset", p)
        if m._combineScroll then
            local sb = m._combineScroll.ScrollBar or (m._combineScroll.GetName and m._combineScroll:GetName() and _G[m._combineScroll:GetName() .. "ScrollBar"]) or nil
            if sb then sb._scStyledSig = nil end
            if Theme.StyleScrollFrame then Theme:StyleScrollFrame(m._combineScroll) end
        end
        if m._sugList and m._sugList.RefreshTheme then m._sugList:RefreshTheme() end
        if m._myList and m._myList.RefreshTheme then m._myList:RefreshTheme() end
        if m.RefreshCombineState then m:RefreshCombineState() end
        if m.RefreshSuggestionsList then m:RefreshSuggestionsList() end
        if m.RefreshMyList then m:RefreshMyList() end
        Theme:StyleButton(closeBtn, "default")
        if m._textSizeBtn then
            Theme:StyleButton(m._textSizeBtn, "default")
            Theme:AutoFitButton(m._textSizeBtn, 26, 8, 38)
            m._textSizeBtn:SetHeight(22)
        end
        Theme:StyleButton(chromieBtn, "default")
        Theme:StyleButton(tabCombine, "tab")
        Theme:SetButtonActive(tabCombine, m._activeTab == "combine", "tab")
        Theme:StyleButton(tabSuggest, "tab")
        Theme:SetButtonActive(tabSuggest, m._activeTab == "suggest", "tab")
        Theme:StyleButton(tabList, "tab")
        Theme:SetButtonActive(tabList, m._activeTab == "list", "tab")
        if m._keyBtn then
            local hasKb = (m._state and m._state.keybind and m._state.keybind ~= "")
            Theme:StyleButton(m._keyBtn, hasKb and "primary" or "default")
        end
        Theme:StyleButton(m._addSpellBtn, "primary")
        Theme:StyleButton(m._addItemBtn, "default")
        Theme:StyleButton(m._autoOrderBtn, "default")
        Theme:StyleButton(m._clearKeyBtn, "default")
        if m._toBarBtn then Theme:StyleButton(m._toBarBtn, "default") end
        Theme:StyleButton(m._cancelBtn, "default")
        Theme:StyleButton(m._copyMacroBtn, "default")
        Theme:StyleButton(m._deleteBtn, "danger")
        Theme:StyleButton(m._saveBtn, "primary")
        Theme:StyleButton(m._newFromListBtn, "primary")
        if helpBtn then
            if Theme.SetHelpButtonInfo then
                local s = GetSettings()
                local modLbl = GetModifierLabel(s and s.skillComboModifier)
                local hOpts = helpBtn._scHelpOpts
                if hOpts and hOpts.steps and hOpts.steps[1] then
                    hOpts.steps[1].text = string.format(L["Combine up to 8 abilities, equipped trinkets/gear, bag consumables, and instant combat actions (Auto-Attack, Pet Attack, Stop Cast) — or hold %s and drag spells together on your official bars."], modLbl)
                end
                Theme:SetHelpButtonInfo(
                    helpBtn,
                    L["Skill Combiner & Class Advisor"],
                    L["Combine 2 to 8 abilities, trinkets, consumables, and tactical actions into one smart shortcut, automatically detecting cooldown conflicts and cycling without getting stuck when you keep clicking."],
                    string.format(L["Hold %s + drag one spell onto another on your official bars, or add abilities, trinkets, and actions directly here."], modLbl),
                    hOpts
                )
            end
            if helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
        end
        m:RefreshCombineState()
    end

    m:HookScript("OnHide", function()
        m._statusFs:SetText("")
        SkillComboUI:StopKeybindCapture()
    end)
end

function SkillComboUI:EnsureManagerModal()
    if self.managerModal and self.managerModal._scBuiltOk then
        return self.managerModal
    end
    local built = Theme and Theme.BuildAtomicFrame and Theme:BuildAtomicFrame("SocialCentralSkillComboModal", function()
        return CreateFrame("Frame", "SocialCentralSkillComboModal", UIParent, "BackdropTemplate")
    end, BuildManagerModalUnsafe, function()
        self.managerModal = nil
    end)
    self.managerModal = built
    return built
end

function SkillComboUI:ResetModalToBlank()
    local m = self:EnsureManagerModal()
    if not m then return end
    local classFile = ns.SkillCombo and ns.SkillCombo:GetPlayerClass()
    m._state = {
        id = nil,
        steps = {},
        spellA = nil,
        spellB = nil,
        mode = "smart_cycle",
        smartWeight = true,
        modifierKey = "shift",
        resetSec = 8,
        resetTarget = true,
        resetCombat = true,
        includeAutoAttack = (classFile == "PALADIN" or classFile == "WARRIOR" or classFile == "ROGUE"),
        includePetAttack = (classFile == "HUNTER" or classFile == "WARLOCK"),
        includeStopCasting = false,
        keybind = nil,
        linkedSlot = nil,
        catalogId = nil,
        foreverNote = nil,
    }
end

function SkillComboUI:LoadComboIntoModal(rec)
    if type(rec) ~= "table" then return end
    local m = self:EnsureManagerModal()
    if not m then return end
    local steps = (ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or {}
    local copiedSteps = {}
    for _, st in ipairs(steps) do
        local c = {}
        for k, v in pairs(st) do c[k] = v end
        copiedSteps[#copiedSteps + 1] = c
    end
    m._state = {
        id = rec.id,
        steps = copiedSteps,
        spellA = copiedSteps[1] or rec.spellA,
        spellB = copiedSteps[2] or rec.spellB,
        mode = rec.mode or "simultaneous",
        smartWeight = (rec.smartWeight ~= false),
        modifierKey = rec.modifierKey or "shift",
        resetSec = tonumber(rec.resetSec) or 8,
        resetTarget = (rec.resetTarget ~= false),
        resetCombat = (rec.resetCombat ~= false),
        includeAutoAttack = (rec.includeAutoAttack == true),
        includePetAttack = (rec.includePetAttack == true),
        includeStopCasting = (rec.includeStopCasting == true),
        keybind = rec.keybind,
        linkedSlot = rec.linkedSlot,
        catalogId = rec.catalogId,
        foreverNote = (rec.catalogId and ns.SkillCombo and ns.SkillCombo.GetSuggestionNoteKey) and ns.SkillCombo:GetSuggestionNoteKey(rec.catalogId) or nil,
    }
    self:OpenManager({ tab = "combine", keepState = true })
end

function SkillComboUI:LoadSuggestionIntoModal(sug)
    if type(sug) ~= "table" then return end
    if sug.alreadySaved and sug.savedRec then
        self:LoadComboIntoModal(sug.savedRec)
        return
    end
    local m = self:EnsureManagerModal()
    if not m then return end
    local steps = {}
    if sug.spellA then steps[#steps + 1] = sug.spellA end
    if sug.spellB then steps[#steps + 1] = sug.spellB end
    m._state = {
        id = nil,
        steps = steps,
        spellA = sug.spellA,
        spellB = sug.spellB,
        mode = sug.defaultMode or "smart_cycle",
        smartWeight = true,
        modifierKey = sug.defaultMod or "shift",
        resetSec = sug.defaultResetSec or 8,
        resetTarget = true,
        resetCombat = true,
        includeAutoAttack = (sug.autoAttack == true),
        includePetAttack = (sug.petAttack == true),
        includeStopCasting = (sug.stopCasting == true),
        keybind = nil,
        linkedSlot = nil,
        catalogId = sug.id,
        foreverNote = sug.foreverNoteKey,
    }
    self:OpenManager({ tab = "combine", keepState = true })
end

function SkillComboUI:OpenManager(opts)
    if IsCombatLocked() then
        ns:Print(L["Leave combat to edit ability shortcuts."])
        return
    end
    local m = self:EnsureManagerModal()
    if not m then
        return
    end
    if type(opts) == "table" then
        if opts.editCombo then
            self:LoadComboIntoModal(opts.editCombo)
            return
        elseif opts.suggestion then
            self:LoadSuggestionIntoModal(opts.suggestion)
            return
        elseif not opts.keepState then
            if opts.spellA or opts.spellB then
                self:ResetModalToBlank()
                if opts.spellA then m._state.steps[#m._state.steps + 1] = opts.spellA end
                if opts.spellB then m._state.steps[#m._state.steps + 1] = opts.spellB end
                SyncStateMirrorFields(m._state)
                local ana = ns.SkillCombo and ns.SkillCombo.AnalyzeComboSteps and ns.SkillCombo:AnalyzeComboSteps(m._state)
                if ana and ana.recommendedMode then
                    m._state.mode = ana.recommendedMode
                end
                if opts.targetSlot then m._state.linkedSlot = opts.targetSlot end
                if opts.suggestedKeybind then m._state.keybind = opts.suggestedKeybind end
            elseif opts.fresh == true or (not m._state.steps or #m._state.steps == 0) then
                self:ResetModalToBlank()
            end
        end
    end

    Theme:PrepareTopOverlayModal(m, 855, { aboveShownModals = true })
    m:ApplyTheme()
    m:RefreshMyList()
    m:RefreshSuggestionsList()
    m:SelectTab((opts and opts.tab) or "combine")
    m:Show()
    m:Raise()
end

function SkillComboUI:ShowSuggestionWithChromie(payload)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if type(payload) ~= "table" or type(payload.suggestion) ~= "table" then return end
    if IsCombatLocked() then
        self._suggestPending = payload
        return
    end
    local s = GetSettings()
    if s and (s.skillComboEnabled == false or s.skillComboAutoSuggest == false) then
        return
    end
    if Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
        return
    end
    if Theme and Theme.IsNpcGuideShown and Theme:IsNpcGuideShown() then
        self._suggestPending = payload
        if C_Timer and C_Timer.After and not self._suggestRetryQueued then
            self._suggestRetryQueued = true
            C_Timer.After(4.0, function()
                SkillComboUI._suggestRetryQueued = nil
                if SkillComboUI._suggestPending then
                    local p = SkillComboUI._suggestPending
                    SkillComboUI._suggestPending = nil
                    SkillComboUI:ShowSuggestionWithChromie(p)
                end
            end)
        end
        return
    end

    local sug = payload.suggestion
    if sug.id and ns.SkillCombo and ns.SkillCombo.IsSuggestionDismissed and ns.SkillCombo:IsSuggestionDismissed(sug.id) then
        return
    end
    if sug.id and _G.SocialCentralCharDB and type(_G.SocialCentralCharDB.skillComboDismissed) == "table" and _G.SocialCentralCharDB.skillComboDismissed[tostring(sug.id)] then
        return
    end
    if ns.SkillCombo and ns.SkillCombo.IsPairSaved and sug.spellA and sug.spellB then
        local already = ns.SkillCombo:IsPairSaved(
            sug.spellA.normName or (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(sug.spellA.name or "")) or "",
            sug.spellB.normName or (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(sug.spellB.name or "")) or ""
        )
        if already then
            return
        end
    end
    local nameA = (sug.spellA and sug.spellA.name) or "?"
    local nameB = (sug.spellB and sug.spellB.name) or "?"
    if sug.id and ns.SkillCombo and ns.SkillCombo.HasSuggestionAutoShown and ns.SkillCombo:HasSuggestionAutoShown(sug.id) then
        if ns.Print then
            ns:Print(L["New combo available: %s + %s"], nameA, nameB)
        end
        return
    end
    local _, className = ns.SkillCombo:GetPlayerClass()
    local learnedTxt = payload.learnedName or (sug.spellB and sug.spellB.name) or "?"
    local whyStr = L[sug.whyKey] or sug.whyKey or ""
    local foreverStr = L[sug.foreverNoteKey] or sug.foreverNoteKey or ""

    local bodyText = string.format(
        L["You just learned |cffffd24d%s|r! Since you already know |cffffd24d%s|r, here is why this WoW Forever combo works for your %s:\n\n%s\n\n|cff58a6ffHow to execute:|r %s\nRecommended: |cff3fb950%s|r"],
        learnedTxt,
        (learnedTxt == nameA) and nameB or nameA,
        className or L["character"],
        whyStr,
        foreverStr,
        GetModeDisplayName(sug.defaultMode)
    )

    local function MarkSugShown()
        if sug.id and ns.SkillCombo and ns.SkillCombo.MarkSuggestionAutoShown then
            ns.SkillCombo:MarkSuggestionAutoShown(sug.id)
        end
    end
    local spec = {
        key = "skill_combo_suggest_" .. tostring(sug.id),
        title = string.format(L["Chromie — %s Advisor"], className or "SocialCentral"),
        skipLabel = L["Later"],
        midActionLabel = L["Ignore pair"],
        actionLabel = L["Disable suggestions"],
        doneLabel = L["Configure Now"],
        showSkipOnLast = true,
        defaultTarget = function()
            return (SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown()) and SkillComboUI.comboBar or nil
        end,
        isStillValid = function()
            if ns.SkillCombo and ns.SkillCombo.IsSuggestionDismissed and ns.SkillCombo:IsSuggestionDismissed(sug.id) then
                return false
            end
            if ns.SkillCombo and ns.SkillCombo.HasSuggestionAutoShown and ns.SkillCombo:HasSuggestionAutoShown(sug.id) then
                return false
            end
            return true
        end,
        onDisplay = MarkSugShown,
        onSkip = MarkSugShown,
        onClose = MarkSugShown,
        onAction = function()
            MarkSugShown()
            if s then s.skillComboAutoSuggest = false end
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            if Theme.HideNpcGuide then Theme:HideNpcGuide() end
            ns:Print(L["Automatic Chromie skill combo suggestions disabled. Re-enable anytime in Settings -> General & Tools."])
        end,
        onMidAction = function()
            MarkSugShown()
            ns.SkillCombo:DismissSuggestion(sug.id)
            if Theme.HideNpcGuide then Theme:HideNpcGuide() end
        end,
        onComplete = function()
            MarkSugShown()
            SkillComboUI:LoadSuggestionIntoModal(sug)
        end,
        steps = {
            {
                title = nameA .. "  +  " .. nameB,
                tag = "|cff92400e" .. (L[sug.sourceTag] or sug.sourceTag or "WoW Forever") .. "|r",
                text = bodyText,
            },
        },
        detailSteps = {
            {
                title = L["Bars, Keybinds & Smart Cooldowns"],
                tag = "|cff1d4ed8" .. GetModeDisplayName(sug.defaultMode) .. "|r",
                text = string.format(L["You can drag any saved combo straight onto Blizzard's official action bars, right-click it to bind a key, or hold %s and drag spells together anytime (out of combat)."], GetModifierLabel(s and s.skillComboModifier)),
            },
        },
    }
    if Theme.QueueNpcIntervention then
        if Theme:QueueNpcIntervention(spec) then
            MarkSugShown()
        end
    elseif Theme:ShowNpcGuide(spec) then
        MarkSugShown()
    end
end

function SkillComboUI:ShowClassGuideWithChromie(manual)
    if IsCombatLocked() then
        if manual ~= false then
            ns:Print(L["Leave combat to open Chromie's guide."])
        else
            self._pendingIntroTutorial = true
        end
        return nil
    end
    local isManual = (manual == true)
    local ready, upcoming, _, className = ns.SkillCombo:GetClassSuggestions()
    local s = GetSettings()
    local modLabel = GetModifierLabel(s and s.skillComboModifier)
    local summary
    if #ready > 0 then
        local first = ready[1]
        local readyPart = (#ready == 1) and L["|cff3fb9501 ready combo|r"] or string.format(L["|cff3fb950%d ready combos|r"], #ready)
        local upcomingClause = ""
        if #upcoming == 1 then
            upcomingClause = " " .. L["(plus 1 upcoming as you level up)"]
        elseif #upcoming > 1 then
            upcomingClause = " " .. string.format(L["(plus %d upcoming as you level up)"], #upcoming)
        end
        summary = string.format(
            L["I detected you are playing |cffffd24d%s|r and found %s in your spellbook right now%s.\n\nTop pick: |cffffd24d%s + %s|r\n%s\n\n|cff58a6ffHow to execute:|r %s"],
            className or "?",
            readyPart,
            upcomingClause,
            first.spellA.name or "?",
            first.spellB.name or "?",
            L[first.whyKey] or "",
            L[first.foreverNoteKey] or ""
        )
    else
        summary = string.format(
            L["I detected you are playing |cffffd24d%s|r! As you buy new spells from your class trainer, I can recommend proven WoW Forever combos — or you can combine multiple abilities, trinkets, and actions manually right now."],
            className or "?"
        )
    end
    local fullSummary = summary .. "\n\n" .. string.format(
        L["Manual shortcut anytime: Hold %s and drag one ability over another on your action bars (out of combat)."],
        modLabel
    )

    local acked = false
    local function MarkIntroAcked()
        if acked then return end
        acked = true
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown("skillComboIntroAck", true)
        end
    end

    local shown = Theme:ShowNpcGuide({
        key = "skill_combo_class_guide",
        tutorialKey = "skillComboIntroAck",
        manual = isManual,
        title = string.format(L["Chromie — %s Advisor"], className or "SocialCentral"),
        skipLabel = isManual and L["Close"] or L["Later"],
        midActionLabel = (not isManual) and L["Disable suggestions"] or nil,
        actionLabel = (#ready > 0) and L["View Suggestions"] or L["Combine / Edit"],
        doneLabel = L["Got it!"],
        showSkipOnLast = true,
        defaultTarget = function()
            if SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown() then
                return SkillComboUI.comboBar
            end
            if ns.QuickBar and ns.QuickBar.frame and ns.QuickBar.frame:IsShown() then
                return ns.QuickBar.frame
            end
            return nil
        end,
        onDisplay = (not isManual) and MarkIntroAcked or nil,
        onAcknowledge = MarkIntroAcked,
        onSkip = MarkIntroAcked,
        onDismissAll = MarkIntroAcked,
        onClose = MarkIntroAcked,
        onComplete = MarkIntroAcked,
        onMidAction = (not isManual) and function()
            MarkIntroAcked()
            if s then s.skillComboAutoSuggest = false end
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
            if Theme.HideNpcGuide then Theme:HideNpcGuide("skill_combo_class_guide") end
            ns:Print(L["Automatic Chromie skill combo suggestions disabled. Re-enable anytime in Settings -> General & Tools."])
        end or nil,
        onAction = function()
            MarkIntroAcked()
            if Theme.HideNpcGuide then Theme:HideNpcGuide("skill_combo_class_guide") end
            SkillComboUI:OpenManager({ tab = (#ready > 0) and "suggest" or "combine" })
        end,
        steps = {
            {
                title = string.format(L["%s · WoW Forever Combo Guide"], className or "?"),
                tag = "|cff1d4ed8" .. L["Class Advisor"] .. "|r",
                text = fullSummary,
            },
        },
        detailSteps = {
            {
                title = L["Official Bars, Keybinds & Smart Cooldowns"],
                tag = "|cff15803d" .. L["Drag & Drop"] .. "|r",
                text = string.format(L["Drag any saved combo straight onto Blizzard's official action bars (or right-click it on the Combo Bar to bind any key/mouse button quickly), or hold %s and drag one spell over another on your bars out of combat."], modLabel),
            },
        },
    })
    return shown
end

function SkillComboUI:SyncAll()
    self:SyncComboBindings()
    self:RefreshComboBar()
    self:RefreshActionBarBadges()
end

function SkillComboUI:MaybeShowIntroTutorial()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local s = GetSettings()
    if s and (s.skillComboEnabled == false or s.skillComboAutoSuggest == false) then
        return
    end
    if Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
        return
    end
    if ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("skillComboIntroAck") then
        return
    end
    if IsCombatLocked() then
        self._pendingIntroTutorial = true
        return
    end
    local blockedByBusy = (Theme and Theme.IsFirstLoadOnboardingActive and Theme:IsFirstLoadOnboardingActive())
        or (Theme and Theme.IsNpcGuideShown and Theme:IsNpcGuideShown())
    if blockedByBusy then
        self._pendingIntroTutorial = true
        if C_Timer and C_Timer.After and not self._introRetryQueued then
            self._introRetryQueued = true
            C_Timer.After(4.0, function()
                SkillComboUI._introRetryQueued = nil
                SkillComboUI:MaybeShowIntroTutorial()
            end)
        end
        return
    end
    self._pendingIntroTutorial = nil
    local shown = self:ShowClassGuideWithChromie(false)
    if not shown and not (Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll()) then
        self._pendingIntroTutorial = true
        if C_Timer and C_Timer.After and not self._introRetryQueued then
            self._introRetryQueued = true
            C_Timer.After(4.0, function()
                SkillComboUI._introRetryQueued = nil
                SkillComboUI:MaybeShowIntroTutorial()
            end)
        end
    end
end

function SkillComboUI:Init()
    if self.initialized then
        return
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("skillcombo") then
        self.initialized = true
        return
    end
    self.initialized = true

    -- Handle active Combo Bar drag-to-official-bar / slot-pick AND locked-bar spell merge drop
    ns.RegisterEvent(self, "GLOBAL_MOUSE_UP", function(_, _, mouseBtn)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            if SkillComboUI._slotPickCombo then
                SkillComboUI:StopOfficialSlotPick()
            end
            if SkillComboUI._draggingCombo then
                SkillComboUI:FinishComboBarDrag(true)
            end
            return
        end
        if mouseBtn == "RightButton" then
            if SkillComboUI._slotPickCombo then
                SkillComboUI:StopOfficialSlotPick()
            end
            if SkillComboUI._draggingCombo then
                SkillComboUI:FinishComboBarDrag(true)
            end
            return
        end
        if mouseBtn ~= "LeftButton" or IsCombatLocked() then return end

        if SkillComboUI._draggingCombo then
            SkillComboUI:FinishComboBarDrag(false)
            return
        end

        if SkillComboUI._slotPickCombo then
            local rec = SkillComboUI._slotPickCombo
            local pickedSlot = ResolveHoveredActionSlot()
            if pickedSlot then
                SkillComboUI:StopOfficialSlotPick()
                SkillComboUI:CompleteLinkToOfficialSlot(rec, pickedSlot)
            end
            return
        end

        local s = GetSettings()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (s and (s.skillComboEnabled == false or s.skillComboDragDropEnabled == false))
        then
            return
        end
        if not (ns.SkillCombo and ns.SkillCombo:IsModifierMatch()) then
            return
        end
        local held = SafeReadCursorSpell()
        if not held and not (ns.SkillCombo.cursorSnap and ns.SkillCombo.cursorSnap.kind == "spell") then
            return
        end
        local targetSlot = ResolveHoveredActionSlot()
        if not targetSlot then return end

        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                ns.SkillCombo:TryHandleLockedBarDrop(targetSlot)
            end)
        else
            ns.SkillCombo:TryHandleLockedBarDrop(targetSlot)
        end
    end)

    ns.RegisterEvent(self, "UPDATE_BINDINGS", function()
        if (SkillComboUI._ownBindDepth or 0) > 0 then return end
        local now = (GetTime and GetTime()) or 0
        if now < (SkillComboUI._suppressBindUntil or 0) then return end
        SkillComboUI._appliedBindSig = nil
        SkillComboUI:SyncComboBindings()
        SkillComboUI:RefreshComboBar()
    end)

    ns.RegisterEvent(self, "PLAYER_REGEN_DISABLED", function()
        SkillComboUI:StopKeybindCapture()
        SkillComboUI:FinishComboBarDrag(true)
        SkillComboUI:StopOfficialSlotPick()
        SkillComboUI:WakeIdleFade()
    end)

    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        SkillComboUI._appliedBindSig = nil
        SkillComboUI:WakeIdleFade()
        local canMutate = not IsCombatLocked()
        for idx, rec in ipairs((ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or {}) do
            if rec.id and rec.resetCombat ~= false then
                SkillComboUI._seqStepByCombo[tonumber(rec.id) or 0] = 1
                if canMutate then
                    local btn = SkillComboUI.comboBtns[idx]
                    if btn and rec.mode == "smart_cycle" and (tonumber(btn:GetAttribute("scCycleCount")) or 0) > 1 then
                        btn:SetAttribute("scCycleStep", 1)
                        local m1 = btn:GetAttribute("scStepMacro1")
                        if m1 and m1 ~= "" then
                            btn:SetAttribute("macrotext1", m1)
                        end
                    end
                end
            end
        end
        if SkillComboUI._bindingsPending then
            SkillComboUI:SyncComboBindings()
        end
        if SkillComboUI._barSyncPending then
            SkillComboUI:RefreshComboBar()
        end
        if SkillComboUI._badgeSyncPending then
            SkillComboUI:RefreshActionBarBadges()
        end
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            SkillComboUI._suggestPending = nil
            SkillComboUI._pendingIntroTutorial = nil
            return
        end
        SkillComboUI:UpdateComboCooldowns()
        if SkillComboUI._suggestPending then
            local p = SkillComboUI._suggestPending
            SkillComboUI._suggestPending = nil
            if C_Timer and C_Timer.After then
                C_Timer.After(1.0, function()
                    SkillComboUI:ShowSuggestionWithChromie(p)
                end)
            else
                SkillComboUI:ShowSuggestionWithChromie(p)
            end
        elseif SkillComboUI._pendingIntroTutorial then
            SkillComboUI._pendingIntroTutorial = nil
            if C_Timer and C_Timer.After then
                C_Timer.After(1.2, function()
                    SkillComboUI:MaybeShowIntroTutorial()
                end)
            else
                SkillComboUI:MaybeShowIntroTutorial()
            end
        end
    end)

    ns.RegisterEvent(self, "SPELL_UPDATE_COOLDOWN", function()
        if not (SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown()) then return end
        local nowMono = (GetTime and GetTime()) or 0
        if SkillComboUI._lastSpellCdFlushAt == nowMono then
            if not SkillComboUI._spellCdBurstQueued and C_Timer and C_Timer.After then
                SkillComboUI._spellCdBurstQueued = true
                if not SkillComboUI._spellCdBurstFn then
                    SkillComboUI._spellCdBurstFn = function()
                        SkillComboUI._spellCdBurstQueued = false
                        if SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown() then
                            SkillComboUI:UpdateComboCooldowns()
                        end
                    end
                end
                C_Timer.After(0, SkillComboUI._spellCdBurstFn)
            end
            return
        end
        SkillComboUI._lastSpellCdFlushAt = nowMono
        SkillComboUI:UpdateComboCooldowns()
    end)

    ns.RegisterEvent(self, "SPELL_UPDATE_USABLE", function()
        if SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown() then
            SkillComboUI:UpdateComboCooldowns()
        end
    end)

    ns.RegisterEvent(self, "MODIFIER_STATE_CHANGED", function()
        if SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown() then
            SkillComboUI:UpdateComboCooldowns()
        end
    end)

    ns.RegisterEvent(self, "PLAYER_TARGET_CHANGED", function()
        local sTgt = GetSettings()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled()) or (sTgt and sTgt.skillComboEnabled == false) then
            return
        end
        local canMutate = not IsCombatLocked()
        for idx, rec in ipairs((ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or {}) do
            if rec.id and rec.resetTarget ~= false then
                SkillComboUI._seqStepByCombo[tonumber(rec.id) or 0] = 1
                if canMutate then
                    local btn = SkillComboUI.comboBtns[idx]
                    if btn and rec.mode == "smart_cycle" and (tonumber(btn:GetAttribute("scCycleCount")) or 0) > 1 then
                        btn:SetAttribute("scCycleStep", 1)
                        local m1 = btn:GetAttribute("scStepMacro1")
                        if m1 and m1 ~= "" then
                            btn:SetAttribute("macrotext1", m1)
                        end
                    end
                end
            end
        end
        if SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown() then
            SkillComboUI:UpdateComboCooldowns()
        end
    end)

    if not SkillComboUI._playerCastFrame then
        local cf = CreateFrame("Frame")
        if cf.RegisterUnitEvent then
            cf:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        else
            cf:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        end
        cf:SetScript("OnEvent", function(_, _, unitTarget, _, spellID)
            if unitTarget ~= "player" then return end
            local sCast = GetSettings()
            if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled()) or (sCast and sCast.skillComboEnabled == false) then
                return
            end
            local combos = (ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or nil
            if type(combos) ~= "table" or #combos == 0 then return end
            local hasSeq = false
            for ci = 1, #combos do
                local cr = combos[ci]
                if cr and cr.id and cr.mode == "sequence" then
                    hasSeq = true
                    break
                end
            end
            if not hasSeq then return end
            local sid = Safe.Number(spellID)
            if not sid then return end
            local spName = (C_Spell and C_Spell.GetSpellName) and Safe.String(Safe.Call(C_Spell.GetSpellName, sid)) or nil
            local stepsBuf = SkillComboUI._castStepsBuf
            if not stepsBuf then
                stepsBuf = {}
                SkillComboUI._castStepsBuf = stepsBuf
            end
            local slotPool = SkillComboUI._castSlotPool
            if not slotPool then
                slotPool = {}
                SkillComboUI._castSlotPool = slotPool
            end
            local changed = false
            for ci = 1, #combos do
                local rec = combos[ci]
                if rec and rec.id and rec.mode == "sequence" then
                    local cid = tonumber(rec.id) or 0
                    local steps = (ns.SkillCombo and ns.SkillCombo.FillComboSteps and ns.SkillCombo:FillComboSteps(rec, stepsBuf, slotPool))
                        or ((ns.SkillCombo and ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(rec)) or nil)
                    if steps and #steps >= 2 then
                        local cur = math.max(1, math.min(#steps, SkillComboUI._seqStepByCombo[cid] or 1))
                        local stCur = steps[cur]
                        local stId = stCur and Safe.Number(stCur.spellID)
                        local isMatch = stCur and ((stId and stId > 0 and stId == sid) or (spName and spName == stCur.name))
                        if isMatch then
                            local nxt = (cur < #steps) and (cur + 1) or 1
                            SkillComboUI._seqStepByCombo[cid] = nxt
                            changed = true
                            local rSec = tonumber(rec.resetSec) or 0
                            if nxt > 1 and rSec > 0 and C_Timer and C_Timer.After then
                                SkillComboUI._seqResetCounter = (SkillComboUI._seqResetCounter or 0) + 1
                                local seqToken = SkillComboUI._seqResetCounter
                                SkillComboUI._seqResetTokens = SkillComboUI._seqResetTokens or {}
                                SkillComboUI._seqResetTokens[cid] = seqToken
                                C_Timer.After(rSec, function()
                                    if SkillComboUI._seqResetTokens and SkillComboUI._seqResetTokens[cid] == seqToken then
                                        SkillComboUI._seqStepByCombo[cid] = 1
                                        SkillComboUI:UpdateComboCooldowns()
                                    end
                                end)
                            end
                        end
                    end
                end
            end
            if changed and SkillComboUI.comboBar and SkillComboUI.comboBar:IsShown() then
                SkillComboUI:UpdateComboCooldowns()
            end
        end)
        SkillComboUI._playerCastFrame = cf
    end

    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        SkillComboUI._appliedBindSig = nil
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            SkillComboUI:SyncAll()
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, function()
                SkillComboUI:SyncComboBindings()
                SkillComboUI:RefreshComboBar()
                SkillComboUI:RefreshActionBarBadges()
            end)
            C_Timer.After(4.2, function()
                SkillComboUI:MaybeShowIntroTutorial()
            end)
        else
            SkillComboUI:SyncComboBindings()
            SkillComboUI:RefreshComboBar()
            SkillComboUI:RefreshActionBarBadges()
        end
    end)

    ns:On("SKILL_COMBO_DROP_DETECTED", function(payload)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
        if type(payload) ~= "table" then return end
        SkillComboUI:OpenManager({
            tab = "combine",
            spellA = payload.spellA,
            spellB = payload.spellB,
            targetSlot = payload.targetSlot,
            suggestedKeybind = payload.suggestedKeybind,
        })
    end)

    ns:On("SKILL_COMBO_NEW_SUGGESTION", function(payload)
        SkillComboUI:ShowSuggestionWithChromie(payload)
    end)

    ns:On("SKILL_COMBO_UPDATED", function()
        SkillComboUI:SyncComboBindings()
        SkillComboUI:RefreshComboBar()
        SkillComboUI:RefreshActionBarBadges()
        if SkillComboUI.managerModal and SkillComboUI.managerModal:IsShown() then
            local modal = SkillComboUI.managerModal
            if modal._state and modal._state.id and ns.SkillCombo and ns.SkillCombo.GetCombos then
                local list = ns.SkillCombo:GetCombos()
                for i = 1, #list do
                    local c = list[i]
                    if c.id == modal._state.id then
                        modal._state.keybind = c.keybind
                        modal._state.linkedSlot = c.linkedSlot
                        modal._state.steps = (ns.SkillCombo.GetComboSteps and ns.SkillCombo:GetComboSteps(c)) or modal._state.steps
                        modal._state.spellA = c.spellA
                        modal._state.spellB = c.spellB
                        break
                    end
                end
                if modal.RefreshCombineState then
                    modal:RefreshCombineState()
                end
            end
            modal:RefreshMyList()
            modal:RefreshSuggestionsList()
        end
    end)

    ns:On("SKILL_COMBO_SLOTS_REFRESHED", function()
        SkillComboUI:RefreshActionBarBadges()
    end)

    ns:On("SETTINGS_UPDATED", function()
        SkillComboUI:SyncComboBindings()
        SkillComboUI:RefreshComboBar()
        SkillComboUI:RefreshActionBarBadges()
        local scOn = ((not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled())
            and (not ns.db or not ns.db.settings or ns.db.settings.skillComboEnabled ~= false)
            and (not Theme or not Theme.IsTutorialsDismissedAll or not Theme:IsTutorialsDismissedAll())
        if scOn and not (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("skillComboIntroAck")) then
            if C_Timer and C_Timer.After and not SkillComboUI._introSettingsQueued then
                SkillComboUI._introSettingsQueued = true
                C_Timer.After(0.8, function()
                    SkillComboUI._introSettingsQueued = nil
                    SkillComboUI:MaybeShowIntroTutorial()
                end)
            end
        end
    end)

    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            SkillComboUI:RefreshComboBar()
            if SkillComboUI.managerModal and SkillComboUI.managerModal:IsShown() then
                SkillComboUI.managerModal:ApplyTheme()
            end
            if SkillComboUI.pickerModal and SkillComboUI.pickerModal:IsShown() then
                SkillComboUI.pickerModal:ApplyTheme()
            end
        end)
    end

    ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
        if SkillComboUI.managerModal and SkillComboUI.managerModal:IsShown() then
            local modal = SkillComboUI.managerModal
            if modal.RefreshCombineState then modal:RefreshCombineState() end
            if modal.RefreshSuggestionsList then modal:RefreshSuggestionsList() end
            if modal.RefreshMyList then modal:RefreshMyList() end
        end
        if SkillComboUI.pickerModal and SkillComboUI.pickerModal:IsShown() and SkillComboUI.pickerModal.RefreshPickerList then
            SkillComboUI.pickerModal.RefreshPickerList()
        end
    end)
end
