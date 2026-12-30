local _, ns = ...

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat

local SkillCombo = {
    initialized = false,
    classFile = nil,
    className = nil,
    knownById = {},
    knownByNorm = {},
    knownList = {},
    slotCache = {},
    cursorSnap = nil,
    _baselineKnown = nil,
    _restoringSlots = false,
    _trainerOpen = false,
    _trainerPendingSuggest = false,
    _lastDropHandledAt = 0,
    _pendingAutoSuggest = nil,
    _prevCursorSnap = nil,
    _prevCursorAt = 0,
    _lastVacatedSlot = nil,
}
ns.SkillCombo = SkillCombo
table.insert(ns.modules, SkillCombo)

local MAX_COMBOS = 18
local MAX_COMBO_STEPS = 8
local MAX_MACRO_CHARS = 255
local MAX_BAR_SLOTS = 180

local NEXT_MELEE_SPELL_IDS = {
    [78] = true,    -- Heroic Strike
    [845] = true,   -- Cleave
    [6807] = true,  -- Maul
    [2973] = true,  -- Raptor Strike
}

local OFF_GCD_KNOWN_IDS = {
    [20572] = true, -- Blood Fury (AP)
    [33697] = true, -- Blood Fury (Hybrid)
    [20554] = true, -- Berserking
    [26297] = true, -- Berserking
    [2565] = true,  -- Shield Block
    [14177] = true, -- Cold Blood
    [14185] = true, -- Preparation
    [12043] = true, -- Presence of Mind
    [12042] = true, -- Arcane Power
    [3045] = true,  -- Rapid Fire
    [16188] = true, -- Nature's Swiftness (Shaman)
    [17116] = true, -- Nature's Swiftness (Druid)
    [14751] = true, -- Inner Focus
    [5384] = true,  -- Feign Death
    [2687] = true,  -- Bloodrage
    [12292] = true, -- Death Wish
    [1719] = true,  -- Recklessness
    [871] = true,   -- Shield Wall
    [12328] = true, -- Sweeping Strikes
    [12472] = true, -- Icy Veins
    [16166] = true, -- Elemental Mastery
}

local ACTION_STEP_DEFS = {
    {
        actionId = "startattack",
        nameKey = "Start Auto-Attack",
        icon = "Interface\\Icons\\Ability_MeleeDamage",
        cmdLines = { "/targetenemy [noharm][dead]", "/startattack" },
        descKey = "Targets nearest living enemy and begins Auto-Attack instantaneously (Off-GCD).",
    },
    {
        actionId = "petattack",
        nameKey = "Send Pet",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
        cmdLines = { "/petattack [harm,nodead]" },
        descKey = "Commands your active pet to attack your enemy target instantaneously (Off-GCD).",
    },
    {
        actionId = "stopcasting",
        nameKey = "Stop current cast first",
        icon = "Interface\\Icons\\Spell_Shadow_Teleport",
        cmdLines = { "/stopcasting" },
        descKey = "Cancels any spell currently casting immediately so urgent reactive skills fire without delay.",
    },
    {
        actionId = "dismount",
        nameKey = "Dismount",
        icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
        cmdLines = { "/dismount [mounted]" },
        descKey = "Dismounts instantly when mounted before casting your combat opener (Off-GCD).",
    },
}

local EQUIP_SLOT_DEFS = {
    { slot = 13, labelKey = "Trinket 1 (Equipped Slot)", fallbackIcon = "Interface\\Icons\\INV_Jewelry_Talisman_07" },
    { slot = 14, labelKey = "Trinket 2 (Equipped Slot)", fallbackIcon = "Interface\\Icons\\INV_Jewelry_Talisman_08" },
    { slot = 10, labelKey = "Gloves (Equipped Slot)", fallbackIcon = "Interface\\Icons\\INV_Gauntlets_04" },
    { slot = 6,  labelKey = "Belt (Equipped Slot)", fallbackIcon = "Interface\\Icons\\INV_Belt_01" },
    { slot = 16, labelKey = "Main Hand (Equipped Slot)", fallbackIcon = "Interface\\Icons\\INV_Sword_04" },
    { slot = 1,  labelKey = "Helm (Equipped Slot)", fallbackIcon = "Interface\\Icons\\INV_Helmet_03" },
}

local ACCENT_ASCII = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
    ["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
    ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
    ["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
    ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
    ["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
    ["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
    ["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

local function NormalizeSpellName(name)
    local s = Safe.String(name)
    if not s then return "" end
    s = s:gsub("[%z\1-\31|]", " ")
    s = s:gsub("%s*%b()", "")
    s = s:gsub("[\195][\128-\191]", function(seq)
        return ACCENT_ASCII[seq] or seq
    end)
    s = s:lower():gsub("^%s*(.-)%s*$", "%1"):gsub("%s+", " ")
    return s
end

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

local function GetCharRoot()
    if type(_G.SocialCentralCharDB) ~= "table" then
        _G.SocialCentralCharDB = {}
    end
    local db = _G.SocialCentralCharDB
    if type(db.skillCombos) ~= "table" then
        db.skillCombos = {}
    end
    if type(db.skillComboDismissed) ~= "table" then
        db.skillComboDismissed = {}
    end
    return db
end

local function SafeSpellName(spellID)
    local sid = Safe.Number(spellID)
    if not sid or sid <= 0 then return nil end
    if C_Spell and C_Spell.GetSpellName then
        return Safe.String(Safe.Call(C_Spell.GetSpellName, sid))
    end
    return nil
end

local function SafeSpellIcon(spellID, spellName)
    local sid = Safe.Number(spellID)
    if sid and sid > 0 and C_Spell and C_Spell.GetSpellTexture then
        local tex = Safe.Value(Safe.Call(C_Spell.GetSpellTexture, sid))
        if tex then return tex end
    end
    if type(spellName) == "string" and spellName ~= "" and C_Spell and C_Spell.GetSpellTexture then
        local tex = Safe.Value(Safe.Call(C_Spell.GetSpellTexture, spellName))
        if tex then return tex end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function SafeGetActionInfo(slot)
    if not GetActionInfo then return nil end
    local ok, kind, id, subType = pcall(GetActionInfo, slot)
    if not ok then return nil end
    return Safe.String(kind), Safe.Value(id), Safe.Value(subType)
end

local function SafeGetCursorInfo()
    if not GetCursorInfo then return nil end
    local ok, kind, a, b, c = pcall(GetCursorInfo)
    if not ok then return nil end
    return Safe.String(kind), Safe.Value(a), Safe.Value(b), Safe.Value(c)
end

local function SafeHasAction(slot)
    if C_ActionBar and C_ActionBar.HasAction then
        return Safe.Value(Safe.Call(C_ActionBar.HasAction, slot)) == true
    end
    if HasAction then
        return Safe.Value(Safe.Call(HasAction, slot)) == true
    end
    return false
end

local function SafePlaceAction(slot)
    if IsCombatLocked() then return false end
    local fn = PlaceAction or (C_ActionBar and C_ActionBar.PutActionInSlot)
    if type(fn) ~= "function" then return false end
    local ok = pcall(fn, slot)
    return ok and true or false
end

local function SafeClearCursor()
    if IsCombatLocked() then return end
    if ClearCursor then
        pcall(ClearCursor)
    end
end

local function SafePickupSpellByData(spellData)
    if IsCombatLocked() then return false end
    if type(spellData) ~= "table" then return false end
    local slot = Safe.Number(spellData.bookSlot)
    local sid = Safe.Number(spellData.spellID)
    if (not slot or slot <= 0) and ns.SkillCombo then
        local known = (sid and sid > 0 and ns.SkillCombo.knownById and ns.SkillCombo.knownById[sid])
            or (spellData.normName and ns.SkillCombo.knownByNorm and ns.SkillCombo.knownByNorm[spellData.normName])
        if known then
            slot = Safe.Number(known.bookSlot)
            if not sid or sid <= 0 then
                sid = Safe.Number(known.spellID)
            end
        end
    end
    if slot and slot > 0 and C_SpellBook and C_SpellBook.PickupSpellBookItem then
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        pcall(C_SpellBook.PickupSpellBookItem, slot, bank)
        local kind = SafeGetCursorInfo()
        if kind == "spell" then return true end
        SafeClearCursor()
    end
    if sid and sid > 0 then
        if C_Spell and C_Spell.PickupSpell then
            pcall(C_Spell.PickupSpell, sid)
            local kind = SafeGetCursorInfo()
            if kind == "spell" then return true end
            SafeClearCursor()
        elseif PickupSpell then
            pcall(PickupSpell, sid)
            local kind = SafeGetCursorInfo()
            if kind == "spell" then return true end
            SafeClearCursor()
        end
    end
    return false
end

local function GetActionStepDef(actionId)
    for _, def in ipairs(ACTION_STEP_DEFS) do
        if def.actionId == actionId then
            return def
        end
    end
    return nil
end

local function GetEquipSlotDef(slotId)
    local num = tonumber(slotId)
    for _, def in ipairs(EQUIP_SLOT_DEFS) do
        if def.slot == num then
            return def
        end
    end
    return nil
end

local function SafeItemIcon(itemID, itemLink)
    local iid = Safe.Number(itemID)
    if iid and iid > 0 and C_Item and C_Item.GetItemIconByID then
        local tex = Safe.Value(Safe.Call(C_Item.GetItemIconByID, iid))
        if tex then return tex end
    end
    local ref = (type(itemLink) == "string" and itemLink ~= "") and itemLink or iid
    if ref and C_Item and C_Item.GetItemInfoInstant then
        local okIc, _, _, _, _, icon = pcall(C_Item.GetItemInfoInstant, ref)
        if okIc and Safe.Value(icon) then return icon end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function SafeItemName(itemID, itemLink)
    if type(itemLink) == "string" then
        local br = itemLink:match("%[(.-)%]")
        if br and br ~= "" then return br end
    end
    local iid = Safe.Number(itemID)
    if iid and iid > 0 and C_Item and C_Item.GetItemNameByID then
        local nm = Safe.String(Safe.Call(C_Item.GetItemNameByID, iid))
        if nm and nm ~= "" then return nm end
    end
    return nil
end

local function GetOrCreateMetaScanTip()
    local tip = _G.SocialCentralSkillMetaTip
    if not tip and CreateFrame and UIParent then
        tip = CreateFrame("GameTooltip", "SocialCentralSkillMetaTip", UIParent, "GameTooltipTemplate")
        tip:Hide()
    end
    return tip
end

local function ParseDurationSecondsFromLine(lowLine)
    if type(lowLine) ~= "string" or lowLine == "" then return nil end
    local clean = lowLine:gsub(",", ".")
    local minNum = clean:match("(%d+%.?%d*)%s*min")
    if minNum then
        local v = tonumber(minNum)
        if v and v > 0 then return v * 60 end
    end
    local secNum = clean:match("(%d+%.?%d*)%s*sec")
        or clean:match("(%d+%.?%d*)%s*seg")
        or clean:match("(%d+%.?%d*)%s*s[%s%.]")
        or clean:match("(%d+%.?%d*)%s*s$")
    if secNum then
        local v = tonumber(secNum)
        if v and v >= 0 then return v end
    end
    return nil
end

local function InspectSpellTimingRaw(sid, name)
    SkillCombo._spellMetaCache = SkillCombo._spellMetaCache or {}
    local cacheKey = (sid and sid > 0) and ("id:" .. tostring(sid)) or ("nm:" .. NormalizeSpellName(name))
    local cached = SkillCombo._spellMetaCache[cacheKey]
    if cached and (not cached._partial) then
        return cached
    end

    local out = {
        isOffGcd = false,
        isNextSwing = false,
        castSec = 0,
        baseCdSec = 0,
        gcdSec = 1.5,
        _partial = false,
    }

    if sid and NEXT_MELEE_SPELL_IDS[sid] then
        out.isOffGcd = true
        out.isNextSwing = true
        out.gcdSec = 0
    elseif sid and OFF_GCD_KNOWN_IDS[sid] then
        out.isOffGcd = true
        out.gcdSec = 0
    end

    local baseCdFn = (C_Spell and C_Spell.GetSpellBaseCooldown) or _G.GetSpellBaseCooldown
    if sid and sid > 0 and type(baseCdFn) == "function" then
        local okB, cdMs, gcdMs = pcall(baseCdFn, sid)
        if okB then
            local cNum = Safe.Number(cdMs)
            local gNum = Safe.Number(gcdMs)
            if cNum and cNum > 0 then
                out.baseCdSec = cNum / 1000
            end
            if gNum ~= nil then
                out.gcdSec = gNum / 1000
                if gNum == 0 then
                    out.isOffGcd = true
                elseif not (NEXT_MELEE_SPELL_IDS[sid] or OFF_GCD_KNOWN_IDS[sid]) then
                    out.isOffGcd = false
                end
            end
        end
    end

    if sid and sid > 0 and C_Spell and C_Spell.GetSpellCharges then
        local okC, chInfo = pcall(C_Spell.GetSpellCharges, sid)
        if okC and type(chInfo) == "table" then
            local maxC = Safe.Number(chInfo.maxCharges) or 0
            local cDur = Safe.Number(chInfo.cooldownDuration) or 0
            if maxC > 0 and cDur > 0 and (out.baseCdSec <= 0 or cDur < out.baseCdSec) then
                out.baseCdSec = cDur
            end
        end
    end

    if sid and sid > 0 and not IsCombatLocked() then
        local tip = GetOrCreateMetaScanTip()
        if tip and tip.SetOwner and tip.SetSpellByID then
            tip:SetOwner(UIParent, "ANCHOR_NONE")
            tip:ClearLines()
            local okT = pcall(tip.SetSpellByID, tip, sid)
            if okT then
                local okNum, numL = pcall(tip.NumLines, tip)
                local nLines = (okNum and Safe.Number(numL)) or 0
                local prefix = tip:GetName() or "SocialCentralSkillMetaTip"
                for li = 2, math.min(6, nLines) do
                    for _, side in ipairs({ "TextLeft", "TextRight" }) do
                        local fs = _G[prefix .. side .. tostring(li)]
                        local okTxt, txtVal
                        if fs and fs.GetText then
                            okTxt, txtVal = pcall(fs.GetText, fs)
                        end
                        local rawTxt = (okTxt and txtVal ~= nil) and Safe.String(txtVal) or nil
                        if rawTxt and rawTxt ~= "" then
                            local low = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(rawTxt)) or rawTxt:lower()
                            if low:find("cooldown", 1, true) or low:find("recarga", 1, true) or low:find("reutilizaci", 1, true) then
                                local cdVal = ParseDurationSecondsFromLine(low)
                                if cdVal and cdVal > (out.baseCdSec or 0) then
                                    out.baseCdSec = cdVal
                                end
                            elseif low:find("next melee", 1, true) or low:find("proximo ataque", 1, true) or low:find("próximo ataque", 1, true) or low:find("siguiente ataque", 1, true) then
                                out.isNextSwing = true
                                out.isOffGcd = true
                                out.gcdSec = 0
                            elseif low:find("instant", 1, true) then
                                out.castSec = 0
                            elseif low:find("cast", 1, true) or low:find("conjur", 1, true) or low:find("lanzam", 1, true) or low:find("channel", 1, true) or low:find("canaliz", 1, true) then
                                local cVal = ParseDurationSecondsFromLine(low)
                                if cVal and cVal > 0 then
                                    out.castSec = cVal
                                end
                            end
                        end
                    end
                end
            end
            tip:Hide()
        end
    elseif IsCombatLocked() then
        out._partial = true
    end

    if sid and sid > 0 and C_Spell and C_Spell.GetSpellCooldown then
        local okLive, liveInfo = pcall(C_Spell.GetSpellCooldown, sid)
        if okLive and type(liveInfo) == "table" then
            local d = Safe.Number(liveInfo.duration) or 0
            if d > 1.65 and d > (out.baseCdSec or 0) then
                out.baseCdSec = math.floor(d + 0.5)
            end
        end
    end

    SkillCombo._spellMetaCache[cacheKey] = out
    return out
end

local function IsBandageItemName(rawName)
    local nmLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(rawName or "")) or (rawName or ""):lower()
    return nmLow:find("bandage", 1, true) ~= nil or nmLow:find("atadura", 1, true) ~= nil or nmLow:find("venda", 1, true) ~= nil
end

local function NormalizeStepRecord(raw, outRec)
    if type(raw) ~= "table" then return nil end
    local kind = raw.kind
    local rec = type(outRec) == "table" and outRec or {}
    if kind == "action" and raw.actionId then
        local def = GetActionStepDef(raw.actionId)
        if not def then return nil end
        rec.kind = "action"
        rec.actionId = def.actionId
        rec.name = L[def.nameKey] or def.nameKey
        rec.normName = "action:" .. def.actionId
        rec.icon = def.icon
        rec.equipSlot = nil
        rec.slotLabel = nil
        rec.itemID = nil
        rec.spellID = nil
        rec.bookSlot = nil
        return rec
    elseif kind == "equip_slot" and raw.equipSlot then
        local sNum = tonumber(raw.equipSlot)
        local def = GetEquipSlotDef(sNum)
        if not def then return nil end
        local liveLink = GetInventoryItemLink and Safe.String(Safe.Call(GetInventoryItemLink, "player", sNum)) or nil
        local liveTex = GetInventoryItemTexture and Safe.Value(Safe.Call(GetInventoryItemTexture, "player", sNum)) or nil
        local liveNm = SafeItemName(nil, liveLink)
        local dispName = (liveNm and liveNm ~= "") and liveNm or (L[def.labelKey] or def.labelKey)
        rec.kind = "equip_slot"
        rec.equipSlot = sNum
        rec.name = dispName
        rec.slotLabel = L[def.labelKey] or def.labelKey
        rec.normName = "equip:" .. tostring(sNum)
        rec.icon = liveTex or def.fallbackIcon
        rec.actionId = nil
        rec.itemID = nil
        rec.spellID = nil
        rec.bookSlot = nil
        return rec
    elseif kind == "item" and (raw.itemID or raw.name) then
        local iid = Safe.Number(raw.itemID) or 0
        local nm = Safe.String(raw.name) or (iid > 0 and SafeItemName(iid, raw.link)) or "?"
        nm = nm:gsub("[%c|;]", " ")
        rec.kind = "item"
        rec.itemID = iid
        rec.name = nm
        rec.normName = "item:" .. ((iid > 0) and tostring(iid) or NormalizeSpellName(nm))
        rec.icon = raw.icon or SafeItemIcon(iid, raw.link)
        rec.actionId = nil
        rec.equipSlot = nil
        rec.slotLabel = nil
        rec.spellID = nil
        rec.bookSlot = nil
        return rec
    end
    local nm = Safe.String(raw.name) or ""
    nm = nm:gsub("[%c|;]", " ")
    if nm == "" and Safe.Number(raw.spellID) then
        nm = SafeSpellName(raw.spellID) or ""
    end
    if nm == "" then return nil end
    local sid = Safe.Number(raw.spellID) or 0
    rec.kind = "spell"
    rec.spellID = sid
    rec.name = nm
    rec.normName = NormalizeSpellName(nm)
    rec.icon = raw.icon or SafeSpellIcon(sid, nm)
    rec.bookSlot = raw.bookSlot
    rec.actionId = nil
    rec.equipSlot = nil
    rec.slotLabel = nil
    rec.itemID = nil
    return rec
end

local function ResolveSpellDisplayFromAction(kind, id, subType)
    if kind == "spell" then
        local sid = Safe.Number(id)
        local name = sid and SafeSpellName(sid) or nil
        if name and name ~= "" then
            return {
                kind = "spell",
                spellID = sid,
                name = name,
                normName = NormalizeSpellName(name),
                icon = SafeSpellIcon(sid, name),
            }
        end
    elseif kind == "item" then
        local iid = Safe.Number(id)
        local name = iid and SafeItemName(iid) or nil
        if name and name ~= "" then
            return {
                kind = "item",
                itemID = iid,
                name = name,
                normName = "item:" .. tostring(iid),
                icon = SafeItemIcon(iid),
            }
        end
    elseif kind == "macro" and id and GetMacroSpell then
        local mSpellId = Safe.Number(Safe.Call(GetMacroSpell, id))
        if mSpellId and mSpellId > 0 then
            local name = SafeSpellName(mSpellId)
            if name and name ~= "" then
                return {
                    kind = "macro",
                    macroId = id,
                    spellID = mSpellId,
                    name = name,
                    normName = NormalizeSpellName(name),
                    icon = SafeSpellIcon(mSpellId, name),
                }
            end
        end
    end
    return nil
end

-- Curated WoW Forever (16001) ability synergy catalog across all 9 classic classes.
-- Authored strictly around native WoW Forever mechanics; zero third-party site mentions.
-- Note: Spell IDs auto-localize via C_Spell.GetSpellName; localized fallback names also cover custom Forever spell IDs.
local CLASS_COMBO_CATALOG = {
    PALADIN = {
        {
            id = "pal_crusader_judge",
            a = { spellIDs = { 21082 }, names = { "Seal of the Crusader", "Selo do Cruzado", "Sello del cruzado" } },
            b = { spellIDs = { 20271 }, names = { "Judgement", "Julgamento", "Sentencia" } },
            defaultMode = "sequence",
            defaultResetSec = 6,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Seal of the Crusader + Judgement",
            whyKey = "Retribution Opener: 1st press applies Seal of the Crusader and 2nd press casts Judgement to put the Holy damage debuff on the target. Because Judgement never removes your Seal in Forever (and Holy Strike refreshes debuffs via Sacred Arbiter), apply this once and swap straight to Seal of Command!",
            foreverNoteKey = "1st press sets Seal of the Crusader; 2nd press judges Holy vulnerability onto the target (resets in 6s or target change).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "pal_judge_holystrike",
            a = { spellIDs = { 20271 }, names = { "Judgement", "Julgamento", "Sentencia" } },
            b = { spellIDs = { 25956, 35395 }, names = { "Holy Strike", "Golpe Sagrado" } },
            defaultMode = "smart_cycle",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Judgement + Holy Strike",
            whyKey = "Retribution Core Loop: Holy Strike (10s CD) deals physical + Holy damage and automatically refreshes your active Judgement debuffs via Sacred Arbiter, while Judgement (8s CD) keeps pressure rolling without ever consuming your Seal. Pressing this casts whichever is ready!",
            foreverNoteKey = "Smart Cycle alternates Judgement and Holy Strike automatically on every click without ever locking up when one is on cooldown!",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "pal_seal_cmd_right",
            a = { spellIDs = { 20375 }, names = { "Seal of Command", "Selo de Comando", "Sello de orden" } },
            b = { spellIDs = { 21084 }, names = { "Seal of Righteousness", "Selo da Retidão", "Sello de rectitud" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Seal of Command + Seal of Righteousness",
            whyKey = "How Unsealed Wrath works in Forever: each melee auto-attack while Seal of Command is active stores 1 Seal Echo stack (up to 3 stacks, 15s duration). After around 3 swings, hold Shift to swap to Seal of Righteousness — your next hit consumes all 3 stored Echoes at once for 3 independent burst procs + Holy hit, then swap back to Command!",
            foreverNoteKey = "Normal press keeps Seal of Command up to build 3 Echo stacks (around 3 melee swings); hold Shift to swap to Seal of Righteousness and cash in all 3 Echoes on your next swing!",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "pal_holystrike_exorcism",
            a = { spellIDs = { 25956, 35395 }, names = { "Holy Strike", "Golpe Sagrado" } },
            b = { spellIDs = { 879 }, names = { "Exorcism", "Exorcismo" } },
            defaultMode = "modifier",
            defaultResetSec = 10,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Holy Strike + Exorcism",
            whyKey = "Undead/Demon Melee Burst: pairs your low-CD Holy Strike (scales with Holy/Spell Power via Champion of the Light) with instant Exorcism on one key so you weave ranged Holy spikes cleanly between melee swings.",
            foreverNoteKey = "Normal press uses Holy Strike; hold Shift to fire Exorcism against Undead, Demons, or moving targets.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "pal_judge_hammer",
            a = { spellIDs = { 20271 }, names = { "Judgement", "Julgamento", "Sentencia" } },
            b = { spellIDs = { 24275 }, names = { "Hammer of Wrath", "Martelo da Ira", "Martillo de cólera" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Judgement + Hammer of Wrath",
            whyKey = "Execute Finisher Pairing: opens or maintains Judgement normally, and once any enemy falls below 20% HP hold Shift to launch Hammer of Wrath on the exact same key without hunting another bar slot.",
            foreverNoteKey = "Normal press fires Judgement; hold Shift when target is <20% HP to execute with Hammer of Wrath.",
            sourceTag = "WoW Forever · Execute",
        },
        {
            id = "pal_judge_holyshock",
            a = { spellIDs = { 20271 }, names = { "Judgement", "Julgamento", "Sentencia" } },
            b = { spellIDs = { 20473 }, names = { "Holy Shock", "Choque Sagrado", "Choque Sagrado" } },
            defaultMode = "smart_target",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = false,
            roleTag = "HEALER",
            titleKey = "Judgement + Holy Shock",
            whyKey = "Shockadin & Hybrid Utility: Champion of the Light converts Intellect into Spell Power/Healing in Forever, making instant Holy Shock lethal or life-saving. Smart Target automatically Judges enemies or heals allies/mouseover in one bind!",
            foreverNoteKey = "Targeting an enemy fires Judgement; targeting (or hovering) an ally fires instant Holy Shock.",
            sourceTag = "WoW Forever · Hybrid",
        },
        {
            id = "pal_fury_holystrike",
            a = { spellIDs = { 25780 }, names = { "Seal of Fury", "Selo da Fúria", "Sello de furia", "Righteous Fury", "Fúria Íntegra", "Furia recta" } },
            b = { spellIDs = { 25956, 35395 }, names = { "Holy Strike", "Golpe Sagrado" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "TANK",
            titleKey = "Seal of Fury + Holy Strike",
            whyKey = "Protection Threat Anchor: Seal of Fury establishes high Holy threat generation for Forever tanking, while Holy Strike delivers steady snap threat and keeps Judgement debuffs refreshed on pull.",
            foreverNoteKey = "Normal press uses Holy Strike for snap threat; hold Shift to activate or refresh Seal of Fury.",
            sourceTag = "WoW Forever · Tank",
        },
        {
            id = "pal_consecration_holyshield",
            a = { spellIDs = { 26573 }, names = { "Consecration", "Consagração", "Consagración" } },
            b = { spellIDs = { 20925 }, names = { "Holy Shield", "Escudo Sagrado", "Escudo Sagrado" } },
            defaultMode = "sequence",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "TANK",
            titleKey = "Consecration + Holy Shield",
            whyKey = "Protection Tank Core: Consecration is baseline at Lv.20 for AoE threat, while Holy Shield increases block chance and triggers spell-block mitigation + mana return (pair with Seal of Fury & two Holy Strikes per window!).",
            foreverNoteKey = "1st press drops Consecration; 2nd press raises Holy Shield (resets after 8s, target switch, or leaving combat).",
            sourceTag = "WoW Forever · Tank",
        },
        {
            id = "pal_flash_holylight",
            a = { spellIDs = { 19750 }, names = { "Flash of Light", "Clarão de Luz", "Destello de Luz" } },
            b = { spellIDs = { 635 }, names = { "Holy Light", "Luz Sagrada", "Luz Sagrada" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = false,
            roleTag = "HEALER",
            titleKey = "Flash of Light + Holy Light",
            whyKey = "Holy Paladin Healing Core: spam mana-efficient Flash of Light for light damage while Oath of Light ticks on the tank, then hold Shift for heavy Holy Light whenever spikes threaten a tank.",
            foreverNoteKey = "Normal press casts fast Flash of Light; hold Shift for heavy Holy Light.",
            sourceTag = "WoW Forever · Healer",
        },
    },
    WARRIOR = {
        {
            id = "war_charge_hamstring",
            a = { spellIDs = { 100 }, names = { "Charge", "Investida", "Cargar" } },
            b = { spellIDs = { 1715 }, names = { "Hamstring", "Cortar Tendão", "Seccionar" } },
            defaultMode = "sequence",
            defaultResetSec = 6,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Charge + Hamstring",
            whyKey = "Warrior Pull Opener: Charge closes the gap and builds starting Rage (Normalized Rage in Forever grants 2x Rage on crits!), and the 2nd press immediately snares the mob or player so they cannot kite you.",
            foreverNoteKey = "1st press charges and starts Auto-Attack; 2nd press applies Hamstring (resets on target change or 6s).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "war_rend_overpower",
            a = { spellIDs = { 772 }, names = { "Rend", "Dilacerar", "Desgarrar" } },
            b = { spellIDs = { 7384 }, names = { "Overpower", "Sobrepujar", "Abrumar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Rend + Overpower",
            whyKey = "Arms Bleed-Proc Loop: Rend scales with Attack Power and crits in Forever, and the Bloodthrill talent causes Rend ticks to trigger frequent Overpower procs. Keep Rend ticking normally and snap Shift whenever Overpower lights up!",
            foreverNoteKey = "Normal press keeps Rend active; hold Shift immediately whenever a dodge/Bloodthrill proc unlocks Overpower.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "war_sweeping_whirlwind",
            a = { spellIDs = { 12328 }, names = { "Sweeping Strikes", "Golpes Amplos", "Golpes de barrido" } },
            b = { spellIDs = { 1680 }, names = { "Whirlwind", "Redemoinho", "Torbellino" } },
            defaultMode = "sequence",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Sweeping Strikes + Whirlwind",
            whyKey = "Multi-Target Cleave Burst: Sweeping Strikes copies your next melee hits onto a nearby foe — following straight into Whirlwind multiplies damage across dungeon packs (baseline Tactical Mastery lets you swap stances smoothly!).",
            foreverNoteKey = "1st press activates Sweeping Strikes; 2nd press unleashes Whirlwind into stacked enemies.",
            sourceTag = "WoW Forever · AoE",
        },
        {
            id = "war_bloodrage_bloodthirst",
            a = { spellIDs = { 2687 }, names = { "Bloodrage", "Fúria Sangrenta", "Ira sangrienta", "Raiva Sanguinária" } },
            b = { spellIDs = { 23881 }, names = { "Bloodthirst", "Sede de Sangue", "Sed de sangre" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Bloodrage + Bloodthirst",
            whyKey = "Fury Rage Burst: Bloodrage is completely off the Global Cooldown — pressing once generates instant Rage AND triggers Bloodthirst together, and keeps casting Bloodthirst on cooldown whenever Bloodrage is recovering.",
            foreverNoteKey = "Fires Bloodrage + Bloodthirst together on pull, then casts Bloodthirst on CD while Bloodrage is on cooldown.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "war_bloodrage_mortal",
            a = { spellIDs = { 2687 }, names = { "Bloodrage", "Fúria Sangrenta", "Ira sangrienta", "Raiva Sanguinária" } },
            b = { spellIDs = { 12294 }, names = { "Mortal Strike", "Golpe Mortal", "Golpe mortal" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Bloodrage + Mortal Strike",
            whyKey = "Arms Instant Opener: pairs off-GCD Bloodrage with your hardest 2H strike so you immediately have Rage for Mortal Strike on pull without losing a single melee swing.",
            foreverNoteKey = "Simultaneous pops Bloodrage and casts Mortal Strike in 1 click (keeps firing Mortal Strike while Bloodrage recovers).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "war_mortal_execute",
            a = { spellIDs = { 12294 }, names = { "Mortal Strike", "Golpe Mortal", "Golpe mortal" } },
            b = { spellIDs = { 5308 }, names = { "Execute", "Executar", "Ejecutar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Mortal Strike + Execute",
            whyKey = "Arms Execute Integration: keep Mortal Strike on cooldown above 20% HP, and the instant the boss drops below 20% HP hold Shift to chain high-Rage Executes on the exact same key.",
            foreverNoteKey = "Normal = Mortal Strike; Shift = Execute (<20% target HP).",
            sourceTag = "WoW Forever · Execute",
        },
        {
            id = "war_bloodthirst_execute",
            a = { spellIDs = { 23881 }, names = { "Bloodthirst", "Sede de Sangue", "Sed de sangre" } },
            b = { spellIDs = { 5308 }, names = { "Execute", "Executar", "Ejecutar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Bloodthirst + Execute",
            whyKey = "Fury Single-Target Priority: keep Bloodthirst rolling every cooldown for top AP scaling + healing, then hold Shift below 20% HP to unleash Execute bursts (also pairs with Reckless Swings rage spikes).",
            foreverNoteKey = "Normal = Bloodthirst; Shift = Execute (<20% target HP).",
            sourceTag = "WoW Forever · Execute",
        },
        {
            id = "war_heroic_cleave",
            a = { spellIDs = { 78 }, names = { "Heroic Strike", "Golpe Heroico", "Golpe heroico", "Golpe Heróico" } },
            b = { spellIDs = { 845 }, names = { "Cleave", "Cutilada", "Rajar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "ANY",
            titleKey = "Heroic Strike + Cleave",
            whyKey = "Rage Dump Control: spend excess Rage (>50-60) safely without starving Whirlwind/Bloodthirst/Mortal Strike — Heroic Strike on bosses and Shift + Cleave whenever 2+ mobs stack up.",
            foreverNoteKey = "Normal = Heroic Strike (1 target); Shift = Cleave (2+ enemies).",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "war_shieldslam_revenge",
            a = { spellIDs = { 23922 }, names = { "Shield Slam", "Escudada", "Embate con escudo" } },
            b = { spellIDs = { 6572 }, names = { "Revenge", "Revanche", "Revancha" } },
            defaultMode = "smart_cycle",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "TANK",
            titleKey = "Shield Slam + Revenge",
            whyKey = "Protection Tank Core: Revenge lights up after any block, dodge, or parry for huge threat at tiny Rage cost, while Shield Slam is your highest-threat cooldown. One button triggers whichever threat nuke is ready!",
            foreverNoteKey = "Smart Cycle alternates Shield Slam and Revenge on every press without ever stalling on Shield Slam's cooldown.",
            sourceTag = "WoW Forever · Tank",
        },
        {
            id = "war_block_revenge",
            a = { spellIDs = { 2565 }, names = { "Shield Block", "Bloquear com Escudo", "Bloquear con escudo" } },
            b = { spellIDs = { 6572 }, names = { "Revenge", "Revanche", "Revancha" } },
            defaultMode = "simultaneous",
            defaultResetSec = 6,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "TANK",
            titleKey = "Shield Block + Revenge",
            whyKey = "Protection Mitigation Engine: Shield Block sits off the Global Cooldown — pressing once raises active block mitigation AND immediately cashes in any active Revenge proc on the same keypress.",
            foreverNoteKey = "1 click triggers off-GCD Shield Block + Revenge together whenever ready.",
            sourceTag = "WoW Forever · Tank",
        },
        {
            id = "war_overpower_victory",
            a = { spellIDs = { 7384 }, names = { "Overpower", "Sobrepujar", "Abrumar" } },
            b = { spellIDs = { 34428 }, names = { "Victory Rush", "Ímpeto da Vitória", "Ataque de la victoria" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Overpower + Victory Rush",
            whyKey = "Solo Leveling & Sustain: pairs reactive Overpower dodge crits with WoW Forever's baseline Lv.20 Victory Rush self-heal after every kill so you chain mobs with almost zero downtime.",
            foreverNoteKey = "Normal = Overpower; Shift = Victory Rush right after defeating an enemy for free damage + healing.",
            sourceTag = "WoW Forever · Leveling",
        },
    },
    ROGUE = {
        {
            id = "rog_sinister_shank",
            a = { spellIDs = { 1752 }, names = { "Sinister Strike", "Golpe Sinistro", "Golpe siniestro", "Ataque Sinistro" } },
            b = { spellIDs = { 398196 }, names = { "Shank", "Estocada", "Punzada", "Esfaquear", "Esfaqueada", "Puñalada" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Sinister Strike + Shank",
            whyKey = "Core WoW Forever Energy Engine: Shank (Lv.24) is an unmissable off-hand strike that costs only 5 Energy and GENERATES 15-25 Energy + procs Poisons via Venom! Use Shift + Shank on CD whenever below 75 Energy so you never waste energy cap!",
            foreverNoteKey = "Normal = Sinister Strike (combo builder); Shift = Shank on cooldown while below 75 Energy for free Energy + Poison procs!",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "rog_mutilate_shank",
            a = { spellIDs = { 1329 }, names = { "Mutilate", "Mutilar" } },
            b = { spellIDs = { 398196 }, names = { "Shank", "Estocada", "Punzada", "Esfaquear", "Esfaqueada", "Puñalada" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Mutilate + Shank",
            whyKey = "Assassination Dual-Dagger Loop: Mutilate strikes with both daggers for rapid Combo Points and Poison uptime, while Shift + Shank refills Energy whenever you dip below 75 Energy.",
            foreverNoteKey = "Normal = Mutilate (dual-dagger builder); Shift = Shank on cooldown for quick Energy + Poison procs.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "rog_rupture_deathmark",
            a = { spellIDs = { 1943 }, names = { "Rupture", "Ruptura" } },
            b = { spellIDs = { 360194 }, names = { "Death Mark", "Marca da Morte", "Marca de la muerte" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Rupture + Death Mark",
            whyKey = "Subtlety Bleed Detonation: keep Rupture bleeding continuously, then hold Shift to unleash Death Mark — storing a chunk of all damage you deal for 6 seconds before violently detonating on the target!",
            foreverNoteKey = "Normal = Rupture bleed finisher; Shift = Death Mark burst finisher.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "rog_riposte_sinister",
            a = { spellIDs = { 14251 }, names = { "Riposte", "Ripostar", "Contragolpe" } },
            b = { spellIDs = { 1752 }, names = { "Sinister Strike", "Golpe Sinistro", "Golpe siniestro", "Ataque Sinistro" } },
            defaultMode = "smart_cycle",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Riposte + Sinister Strike",
            whyKey = "Combat Parry Priority: Riposte only unlocks right after you parry an attack, dealing massive damage for almost zero Energy and disarming the target. Placing Riposte first fires it automatically whenever you parry, otherwise using Sinister Strike!",
            foreverNoteKey = "Smart Cycle prioritizes Sinister Strike continuously while weaving Riposte cleanly whenever parry unlocks without stalling!",
            sourceTag = "WoW Forever · Leveling",
        },
        {
            id = "rog_cheapshot_sinister",
            a = { spellIDs = { 1833 }, names = { "Cheap Shot", "Golpe Baixo", "Golpe bajo" } },
            b = { spellIDs = { 1752 }, names = { "Sinister Strike", "Ataque Sinistro", "Golpe siniestro" } },
            defaultMode = "sequence",
            defaultResetSec = 4,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Cheap Shot + Sinister Strike",
            whyKey = "Stealth Stun Opener: opens from Stealth with a 4s Cheap Shot stun (2 Combo Points) while keeping you safe from melee retaliation, then 2nd press follows straight into Sinister Strike.",
            foreverNoteKey = "1st press opens with Cheap Shot (in Stealth); 2nd press fires Sinister Strike (resets in 4s).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "rog_snd_eviscerate",
            a = { spellIDs = { 5171 }, names = { "Slice and Dice", "Retalhar", "Hacer picadillo" } },
            b = { spellIDs = { 2098 }, names = { "Eviscerate", "Eviscerar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Slice and Dice + Eviscerate",
            whyKey = "Rogue Finisher Loop: keep Slice and Dice up throughout combat (scales white hits + poison procs + Combat energy!), then hold Shift at 5 Combo Points (or 3+ if mob is dying) to cash in Eviscerate.",
            foreverNoteKey = "Normal = maintain Slice and Dice; Shift = burst with Eviscerate at 5 Combo Points.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "rog_coldblood_evis",
            a = { spellIDs = { 14177 }, names = { "Cold Blood", "Sangue Frio", "Sangre fría" } },
            b = { spellIDs = { 2098 }, names = { "Eviscerate", "Eviscerar" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Cold Blood + Eviscerate",
            whyKey = "Guaranteed Crit Execute: Cold Blood is off the Global Cooldown — pressing once buffs you with +100% crit chance and fires 5-CP Eviscerate at the exact same instant (keeps firing Eviscerate while Cold Blood cools down!).",
            foreverNoteKey = "1 click activates Cold Blood + Eviscerate together for guaranteed massive crit burst.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "rog_kick_gouge",
            a = { spellIDs = { 1766 }, names = { "Kick", "Chute", "Patada" } },
            b = { spellIDs = { 1776 }, names = { "Gouge", "Esgoelar", "Gubia", "Esfaquear Olhos" } },
            defaultMode = "modifier",
            defaultResetSec = 6,
            defaultMod = "shift",
            autoAttack = false,
            roleTag = "DPS",
            titleKey = "Kick + Gouge",
            whyKey = "Enemy Spell Control: instant off-GCD Kick interrupts enemy casts without losing Auto-Attacks; if Kick is on cooldown, hold Shift for Gouge to stop dangerous abilities or bandages.",
            foreverNoteKey = "Normal = instant Kick interrupt; Shift = Gouge incapacitate.",
            sourceTag = "WoW Forever · Control / PvP",
        },
        {
            id = "rog_adrenaline_flurry",
            a = { spellIDs = { 13750 }, names = { "Adrenaline Rush", "Adrenalina", "Subidón de adrenalina" } },
            b = { spellIDs = { 13877 }, names = { "Blade Flurry", "Rajada de Lâminas", "Aluvión de acero" } },
            defaultMode = "sequence",
            defaultResetSec = 10,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Adrenaline Rush + Blade Flurry",
            whyKey = "Combat Burst Window: chains your two biggest Combat cooldowns — Adrenaline Rush doubles Energy regen while Blade Flurry cleaves Shank/Sinister/white swings onto an adjacent target.",
            foreverNoteKey = "1st press pops Adrenaline Rush; 2nd press activates Blade Flurry cleave.",
            sourceTag = "WoW Forever · Burst",
        },
    },
    HUNTER = {
        {
            id = "hun_mark_serpent",
            a = { spellIDs = { 1130 }, names = { "Hunter's Mark", "Marca do Caçador", "Marca del cazador" } },
            b = { spellIDs = { 1978 }, names = { "Serpent Sting", "Picada de Serpente", "Picadura de serpiente" } },
            defaultMode = "sequence",
            defaultResetSec = 8,
            defaultMod = "shift",
            petAttack = true,
            roleTag = "DPS",
            titleKey = "Hunter's Mark + Serpent Sting",
            whyKey = "Hunter Pull Opener: 1st click places Hunter's Mark (+ranged AP) and commands your pet to engage immediately, while 2nd click applies Serpent Sting DoT before settling into your shot priority.",
            foreverNoteKey = "1st press applies Hunter's Mark & sends pet; 2nd press fires Serpent Sting (resets on new target).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "hun_sniper_aimed",
            a = { spellIDs = { 203155 }, names = { "Sniper Shot", "Tiro de Franco-atirador", "Disparo de francotirador" } },
            b = { spellIDs = { 19434 }, names = { "Aimed Shot", "Tiro Certo", "Disparo de puntería" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            petAttack = true,
            roleTag = "DPS",
            titleKey = "Sniper Shot + Aimed Shot",
            whyKey = "Marksmanship Heavy Ranged Burst: open from long range with your Marksmanship Sniper Shot capstone, then hold Shift to keep Aimed Shot rolling cleanly in your shot priority.",
            foreverNoteKey = "Normal = Sniper Shot opener/burst; Shift = Aimed Shot core nuke.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "hun_aimed_multi",
            a = { spellIDs = { 19434 }, names = { "Aimed Shot", "Tiro Certo", "Disparo de puntería" } },
            b = { spellIDs = { 2643 }, names = { "Multi-Shot", "Tiro Múltiplo", "Multidisparo" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            petAttack = true,
            roleTag = "DPS",
            titleKey = "Aimed Shot + Multi-Shot",
            whyKey = "Marksmanship & BM Shot Core: weaves your heaviest single-target nuke (Aimed Shot) with Multi-Shot AoE/cooldown burst while keeping Auto-Shot weaving smooth.",
            foreverNoteKey = "Normal = Aimed Shot; Shift = Multi-Shot (weave between Auto-Shots without delaying white hits).",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "hun_rapid_arcane",
            a = { spellIDs = { 3045 }, names = { "Rapid Fire", "Tiro Rápido", "Fuego rápido", "Fogo Rápido" } },
            b = { spellIDs = { 3044 }, names = { "Arcane Shot", "Tiro Arcano", "Disparo Arcano" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            petAttack = true,
            roleTag = "DPS",
            titleKey = "Rapid Fire + Arcane Shot",
            whyKey = "Off-GCD Haste Burst: Rapid Fire has no Global Cooldown — pressing once fires +40% haste burst AND instant Arcane Shot together (watch your mana bar during long boss fights!).",
            foreverNoteKey = "Pops Rapid Fire + Arcane Shot in 1 press when Rapid Fire is ready; fires Arcane Shot normally on CD.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "hun_freeze_explosive",
            a = { spellIDs = { 1499 }, names = { "Freezing Trap", "Armadilha Congelante", "Trampa congelante" } },
            b = { spellIDs = { 13813 }, names = { "Explosive Trap", "Armadilha Explosiva", "Trampa explosiva" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Freezing Trap + Explosive Trap",
            whyKey = "In-Combat Trap Utility: WoW Forever allows Hunters to drop Traps directly in combat! Keep Freezing Trap ready on normal press for instant crowd control, and hold Shift for Explosive Trap AoE damage.",
            foreverNoteKey = "Normal = Freezing Trap (crowd control even mid-combat); Shift = Explosive Trap (AoE damage).",
            sourceTag = "WoW Forever · Control / PvP",
        },
        {
            id = "hun_strider_raptor",
            a = { spellIDs = { 2973 }, names = { "Raptor Strike", "Golpe do Raptor", "Golpe de raptor", "Ataque do Raptor" } },
            b = { spellIDs = { 415398 }, names = { "Strider Kick", "Chute do Andarilho", "Patada de zancudo" } },
            defaultMode = "modifier",
            defaultResetSec = 6,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Raptor Strike + Strider Kick",
            whyKey = "Survival Melee Tempo: pairs Raptor Strike with Forever's Strider Kick (heavy melee strike + 30% movement speed burst for 3s to weave in and out cleanly).",
            foreverNoteKey = "Normal = Raptor Strike; Shift = Strider Kick for burst + speed boost.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "hun_raptor_mongoose",
            a = { spellIDs = { 2973 }, names = { "Raptor Strike", "Golpe do Raptor", "Golpe de raptor", "Ataque do Raptor" } },
            b = { spellIDs = { 1495 }, names = { "Mongoose Bite", "Mordida do Mangusto", "Mordedura de mangosta", "Mordida de Mangusto" } },
            defaultMode = "modifier",
            defaultResetSec = 6,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Raptor Strike + Mongoose Bite",
            whyKey = "Survival Melee-Weaving: Forever's Survival tree empowers melee weaving alongside Strider Kick and Traps — use Raptor Strike normally on CD and press Shift whenever dodging activates Mongoose Bite!",
            foreverNoteKey = "Normal = Raptor Strike; Shift = Mongoose Bite whenever a dodge lights up the proc.",
            sourceTag = "WoW Forever · Leveling",
        },
        {
            id = "hun_hawk_cheetah",
            a = { spellIDs = { 13165 }, names = { "Aspect of the Hawk", "Aspecto do Falcão", "Aspecto del halcón" } },
            b = { spellIDs = { 5118 }, names = { "Aspect of the Cheetah", "Aspecto do Guepardo", "Aspecto del guepardo" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Aspect of the Hawk + Aspect of the Cheetah",
            whyKey = "Aspect Switching (Deadly Aspects): pairs your combat AP boost with travel movement speed on one key so you switch instantly between pulls without getting dazed.",
            foreverNoteKey = "Normal = Aspect of the Hawk (combat); Shift = Aspect of the Cheetah (travel).",
            sourceTag = "WoW Forever · Utility",
        },
    },
    MAGE = {
        {
            id = "mag_ffb_icelance",
            a = { spellIDs = { 44614 }, names = { "Frostfire Bolt", "Seta de Fogofrio", "Saeta de Fuego y Escarcha", "Raio de Fogo Gelado" } },
            b = { spellIDs = { 30455 }, names = { "Ice Lance", "Lança de Gelo", "Lanza de hielo" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Frostfire Bolt + Ice Lance",
            whyKey = "WoW Forever Hybrid Synergy (Lv.40): Frostfire Bolt counts as BOTH Fire & Frost (scales with your highest school + hits lowest resistance) and chills by 40% to trigger Shatter & Fingers of Frost! Cast Frostfire normally and tap Shift + Ice Lance on FoF procs or while moving!",
            foreverNoteKey = "Normal casts Frostfire Bolt; hold Shift whenever Fingers of Frost procs (or while running) to snap-cast Ice Lance for full Shatter bonus!",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "mag_icyveins_frostbolt",
            a = { spellIDs = { 12472 }, names = { "Icy Veins", "Veias Gélidas", "Venas heladas" } },
            b = { spellIDs = { 116 }, names = { "Frostbolt", "Seta de Gelo", "Descarga de Escarcha" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Icy Veins + Frostbolt",
            whyKey = "Frost Haste Burst: Icy Veins sits off the Global Cooldown — one click pops your spell-haste cooldown and immediately launches Frostbolt without losing cast time.",
            foreverNoteKey = "1 click activates Icy Veins + starts Frostbolt (keeps casting Frostbolt normally while Icy Veins recovers).",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "mag_scorch_fireblast",
            a = { spellIDs = { 2948 }, names = { "Scorch", "Calcinar", "Agostar" } },
            b = { spellIDs = { 2136 }, names = { "Fire Blast", "Impacto de Fogo", "Explosión de Fuego" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Scorch + Fire Blast",
            whyKey = "Fire Debuff & Heating Up Engine: build and refresh Improved Scorch vulnerability normally, and weave Shift + Fire Blast on cooldown to stack Heating Up quickly.",
            foreverNoteKey = "Normal = Scorch (vulnerability stacker); Shift = Fire Blast (instant Heating Up builder).",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "mag_fireblast_pyro",
            a = { spellIDs = { 2136 }, names = { "Fire Blast", "Impacto de Fogo", "Explosión de Fuego" } },
            b = { spellIDs = { 11366 }, names = { "Pyroblast", "Ignimpacto", "Piroexplosión" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Fire Blast + Pyroblast",
            whyKey = "Fire & Arcane-Fire Loop: in WoW Forever, Fire Blast builds Heating Up stacks on cooldown (after maintaining 5x Improved Scorch); the instant you hit 3 Heating Up stacks, hold Shift to fire a fast/instant Pyroblast!",
            foreverNoteKey = "Normal casts Fire Blast on CD to stack Heating Up; hold Shift at 3 Heating Up stacks to launch Pyroblast!",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "mag_pom_pyro",
            a = { spellIDs = { 12043 }, names = { "Presence of Mind", "Presença de Espírito", "Presencia mental" } },
            b = { spellIDs = { 11366 }, names = { "Pyroblast", "Ignimpacto", "Piroexplosión" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Presence of Mind + Pyroblast",
            whyKey = "Instant Pyroblast Burst: Presence of Mind is off the Global Cooldown — one press activates Presence of Mind and launches a zero-cast-time Pyroblast immediately (great for pull/PvP/movement!).",
            foreverNoteKey = "1 click consumes Presence of Mind to fire an instant Pyroblast.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "mag_ap_frostbolt",
            a = { spellIDs = { 12042 }, names = { "Arcane Power", "Poder Arcano", "Poder Arcano" } },
            b = { spellIDs = { 116 }, names = { "Frostbolt", "Seta de Gelo", "Descarga de Escarcha" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Arcane Power + Frostbolt",
            whyKey = "Frost/Arcane Burst: Arcane Power sits off the Global Cooldown — clicking once pops your +spell damage cooldown and immediately starts casting Frostbolt without dropping a single millisecond!",
            foreverNoteKey = "Fires Arcane Power + Frostbolt in 1 click (continues casting Frostbolt normally while AP is on cooldown).",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "mag_nova_coc",
            a = { spellIDs = { 122 }, names = { "Frost Nova", "Nova Congelante", "Nova de Escarcha" } },
            b = { spellIDs = { 120 }, names = { "Cone of Cold", "Cone de Frio", "Cono de frío" } },
            defaultMode = "sequence",
            defaultResetSec = 6,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Frost Nova + Cone of Cold",
            whyKey = "Shatter & Winter's Chill Combo: 1st press locks mobs in place with Frost Nova (activating Shatter critical strike bonus), and 2nd press blasts them with Cone of Cold (best at 5 Winter's Chill stacks!).",
            foreverNoteKey = "1st tap freezes enemies; 2nd tap delivers a Shatter-crit Cone of Cold (resets in 6s).",
            sourceTag = "WoW Forever · AoE",
        },
        {
            id = "mag_counter_poly",
            a = { spellIDs = { 2139 }, names = { "Counterspell", "Contrafeitiço", "Contrahechizo" } },
            b = { spellIDs = { 118 }, names = { "Polymorph", "Polimorfia", "Polimorfia" } },
            defaultMode = "modifier",
            defaultResetSec = 6,
            defaultMod = "shift",
            stopCasting = true,
            roleTag = "DPS",
            titleKey = "Counterspell + Polymorph",
            whyKey = "Instant Interrupt & Crowd Control: Stopcasting is enabled automatically so pressing this cancels your current cast and locks out enemy spells on the exact server tick, with Sheep on Shift.",
            foreverNoteKey = "Normal = interrupts your cast and lands instant Counterspell; Shift = Polymorph.",
            sourceTag = "WoW Forever · Control / PvP",
        },
    },
    WARLOCK = {
        {
            id = "wlk_immolate_incinerate",
            a = { spellIDs = { 348 }, names = { "Immolate", "Imolação", "Inmolar" } },
            b = { spellIDs = { 29722 }, names = { "Incinerate", "Incinerar" } },
            defaultMode = "modifier",
            defaultResetSec = 12,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Immolate + Incinerate",
            whyKey = "Destruction Core Loop: Incinerate deals heavy bonus Fire damage ONLY while your Immolate DoT is burning on the target (also weaves with Shadow instants via Shadow and Flame!). Keep Immolate up normally and burst with Shift + Incinerate!",
            foreverNoteKey = "Normal maintains Immolate; hold Shift to spam Incinerate while Immolate is active (swap order anytime if you prefer normal = Incinerate).",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "wlk_havoc_incinerate",
            a = { spellIDs = { 80240 }, names = { "Bane of Havoc", "Ruína da Devastação", "Aterrar de estrago", "Maldição da Devastação" } },
            b = { spellIDs = { 29722 }, names = { "Incinerate", "Incinerar" } },
            defaultMode = "modifier",
            defaultResetSec = 10,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Bane of Havoc + Incinerate",
            whyKey = "Destruction Multi-Target Cleave: WoW Forever separates Banes from Curses — mark a priority boss with Bane of Havoc so every Incinerate cast on adds passively replicates cleave damage back onto it!",
            foreverNoteKey = "Normal = Incinerate; Shift = place Bane of Havoc on your cleave target.",
            sourceTag = "WoW Forever · AoE",
        },
        {
            id = "wlk_immolate_conflag",
            a = { spellIDs = { 348 }, names = { "Immolate", "Imolação", "Inmolar" } },
            b = { spellIDs = { 17962 }, names = { "Conflagrate", "Conflagrar" } },
            defaultMode = "modifier",
            defaultResetSec = 10,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Immolate + Conflagrate",
            whyKey = "Destruction Instant Burst: Conflagrate requires an active Immolate on the target and fires instant high Fire burst on cooldown — ideal for finishers, movement, or triggering Shadow and Flame cycles.",
            foreverNoteKey = "Normal = Immolate; Shift = instant Conflagrate on cooldown.",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "wlk_corr_agony",
            a = { spellIDs = { 172 }, names = { "Corruption", "Corrupção", "Corrupción" } },
            b = { spellIDs = { 980 }, names = { "Curse of Agony", "Maldição da Agonia", "Maldición de agonía", "Bane of Agony", "Ruína da Agonia" } },
            defaultMode = "sequence",
            defaultResetSec = 10,
            defaultMod = "shift",
            petAttack = true,
            roleTag = "DPS",
            titleKey = "Corruption + Curse of Agony",
            whyKey = "Affliction DoT Opener: rapidly stacks your two core DoTs while sending your demon in (Bane/Curse separation lets Warlocks stack utility cleanly, and Affliction's Wrack channels make your active DoTs tick 2x faster!).",
            foreverNoteKey = "1st click applies Corruption + sends Demon; 2nd click applies Agony (resets on target change or 10s).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "wlk_corr_wrack",
            a = { spellIDs = { 172 }, names = { "Corruption", "Corrupção", "Corrupción" } },
            b = { spellIDs = { 415376 }, names = { "Wrack", "Suplício", "Tormento", "Atormentar" } },
            defaultMode = "modifier",
            defaultResetSec = 10,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Corruption + Wrack",
            whyKey = "Affliction DoT Accelerator: once your DoTs are rolling, channeling Wrack doubles the tick speed of Corruption, Agony, and Siphon Life — turning sustained pressure into heavy boss melt!",
            foreverNoteKey = "Normal = keep Corruption active; Shift = channel Wrack to accelerate all active DoTs.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "wlk_shadowbolt_drainsoul",
            a = { spellIDs = { 686 }, names = { "Shadow Bolt", "Seta Sombria", "Descarga de las Sombras" } },
            b = { spellIDs = { 1120 }, names = { "Drain Soul", "Drenar Alma", "Drenar alma" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Shadow Bolt + Drain Soul",
            whyKey = "Shadow Nuke & Shard Execute: pairs primary Shadow Bolt filler/Nightfall procs with Drain Soul execute finishing to replenish Soul Shards seamlessly.",
            foreverNoteKey = "Normal = Shadow Bolt; Shift = Drain Soul as targets near death for Soul Shards.",
            sourceTag = "WoW Forever · Leveling",
        },
        {
            id = "wlk_lifetap_drainlife",
            a = { spellIDs = { 1454 }, names = { "Life Tap", "Conversão de Vida", "Transfusión de vida" } },
            b = { spellIDs = { 689 }, names = { "Drain Life", "Drenar Vida", "Drenar vida" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Life Tap + Drain Life",
            whyKey = "Zero-Downtime Mana & HP Engine: convert HP to Mana between casts with Life Tap, then hold Shift to drain HP right back safely alongside Soul/Healthstone management.",
            foreverNoteKey = "Normal = Life Tap (HP -> Mana); Shift = Drain Life (siphon HP back).",
            sourceTag = "WoW Forever · Leveling",
        },
    },
    PRIEST = {
        {
            id = "pri_penance_flash",
            a = { spellIDs = { 47540 }, names = { "Penance", "Penitência", "Penitencia" } },
            b = { spellIDs = { 2061 }, names = { "Flash Heal", "Cura Célere", "Sanación relámpago" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Penance + Flash Heal",
            whyKey = "Discipline Core Loop: Penance channels 3 rapid bolts that burst enemies (converting damage to healing via Atonement!) or heal allies, while Shift + Flash Heal covers urgent single-target triage when Penance is on cooldown.",
            foreverNoteKey = "Normal casts Penance (offense or heal); Shift casts Flash Heal on allies or mouseover.",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "pri_pws_penance",
            a = { spellIDs = { 17 }, names = { "Power Word: Shield", "Palavra de Poder: Escudo", "Palabra de poder: escudo" } },
            b = { spellIDs = { 47540 }, names = { "Penance", "Penitência", "Penitencia" } },
            defaultMode = "sequence",
            defaultResetSec = 6,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Power Word: Shield + Penance",
            whyKey = "Discipline Mitigation & Burst Heal: 1st press prevents incoming spike damage immediately with Power Word: Shield, and 2nd press follows straight into Penance to top off the target.",
            foreverNoteKey = "1st press shields the ally; 2nd press channels Penance (resets on target switch or 6s).",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "pri_pws_renew",
            a = { spellIDs = { 17 }, names = { "Power Word: Shield", "Palavra de Poder: Escudo", "Palabra de poder: escudo" } },
            b = { spellIDs = { 139 }, names = { "Renew", "Renovar" } },
            defaultMode = "sequence",
            defaultResetSec = 6,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Power Word: Shield + Renew",
            whyKey = "Proactive Shield + HoT Layer: pre-shielding tanks or damaged allies absorbs incoming hits immediately (and fuels Discipline mitigation), while the 2nd press starts rolling Renew over time.",
            foreverNoteKey = "1st press shields with Power Word: Shield; 2nd press applies Renew (resets on target change or 6s).",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "pri_pom_renew",
            a = { spellIDs = { 33076 }, names = { "Prayer of Mending", "Prece da Recomposição", "Rezo de alivio" } },
            b = { spellIDs = { 139 }, names = { "Renew", "Renovar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Prayer of Mending + Renew",
            whyKey = "Dungeon & Raid Bounce Healing: keeps Prayer of Mending bouncing across damaged party members on cooldown while giving quick Shift + Renew access for rolling HoT coverage.",
            foreverNoteKey = "Normal = Prayer of Mending; Shift = Renew.",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "pri_swp_mindblast",
            a = { spellIDs = { 589 }, names = { "Shadow Word: Pain", "Palavra Sombria: Dor", "Palabra de las Sombras: dolor" } },
            b = { spellIDs = { 8092 }, names = { "Mind Blast", "Impacto Mental", "Explosión mental" } },
            defaultMode = "sequence",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Shadow Word: Pain + Mind Blast",
            whyKey = "Shadow Opener Priority: buffed Shadow Weaving in WoW Forever increases all Shadow damage as you stack casts — open with Shadow Word: Pain on pull, blast with Mind Blast on CD, then fill with Mind Flay!",
            foreverNoteKey = "1st press applies Shadow Word: Pain (Shadow Weaving stack); 2nd press casts Mind Blast.",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "pri_swp_mindflay",
            a = { spellIDs = { 589 }, names = { "Shadow Word: Pain", "Palavra Sombria: Dor", "Palabra de las Sombras: dolor" } },
            b = { spellIDs = { 15407 }, names = { "Mind Flay", "Açoite Mental", "Tortura mental" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Shadow Word: Pain + Mind Flay",
            whyKey = "Shadow Weaving & Slow Control: keeps Shadow Word: Pain ticking while letting you hold Shift to channel Mind Flay filler — slowing quest mobs and stacking Shadow damage rapidly.",
            foreverNoteKey = "Normal = Shadow Word: Pain; Shift = Mind Flay channel.",
            sourceTag = "WoW Forever · Leveling",
        },
        {
            id = "pri_smite_flash",
            a = { spellIDs = { 585 }, names = { "Smite", "Punição", "Punición" } },
            b = { spellIDs = { 2061 }, names = { "Flash Heal", "Cura Célere", "Sanación relámpago" } },
            defaultMode = "smart_target",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Smite + Flash Heal",
            whyKey = "Discipline Atonement Utility: Discipline Priests convert Smite damage into healing for shielded/Atonement allies! Smart Target lets one button Smite bosses OR directly Flash Heal a friendly mouseover/target!",
            foreverNoteKey = "Enemy target = casts Smite (triggers Atonement healing); friendly target/mouseover = casts Flash Heal.",
            sourceTag = "WoW Forever · Hybrid",
        },
        {
            id = "pri_innerfocus_mindblast",
            a = { spellIDs = { 14751 }, names = { "Inner Focus", "Foco Interior", "Enfoque interno" } },
            b = { spellIDs = { 8092 }, names = { "Mind Blast", "Impacto Mental", "Explosión mental" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Inner Focus + Mind Blast",
            whyKey = "Free +25% Crit Burst: Inner Focus sits completely off the Global Cooldown — pressing once makes your next Mind Blast cost 0 mana and gain +25% critical strike chance (keep firing Mind Blast while IF cools down!).",
            foreverNoteKey = "Simultaneous triggers Inner Focus + Mind Blast in 1 press when ready.",
            sourceTag = "WoW Forever · Burst",
        },
    },
    SHAMAN = {
        {
            id = "sha_flameshock_lavaburst",
            a = { spellIDs = { 8050 }, names = { "Flame Shock", "Choque Flamejante", "Choque de llamas", "Choque de Chamas" } },
            b = { spellIDs = { 51505 }, names = { "Lava Burst", "Estouro de Lava", "Ráfaga de lava", "Estalo de Lava" } },
            defaultMode = "sequence",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Flame Shock + Lava Burst",
            whyKey = "Elemental Core Loop: Lava Burst scores a GUARANTEED critical strike whenever your Flame Shock DoT is active on the target! Maintain Flame Shock (1st press), then blast Lava Burst (2nd press) before weaving Lightning Bolt!",
            foreverNoteKey = "1st click applies Flame Shock; 2nd click guarantees a crit Lava Burst (resets on target change).",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "sha_em_lavaburst",
            a = { spellIDs = { 16166 }, names = { "Elemental Mastery", "Maestria Elemental", "Maestría elemental" } },
            b = { spellIDs = { 51505 }, names = { "Lava Burst", "Estouro de Lava", "Ráfaga de lava", "Estalo de Lava" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Elemental Mastery + Lava Burst",
            whyKey = "Elemental Burst Window: Elemental Mastery triggers off the Global Cooldown — one press empowers your next cast and launches Lava Burst immediately for explosive pressure.",
            foreverNoteKey = "1 click activates Elemental Mastery + Lava Burst together (fires Lava Burst normally while EM cools down).",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "sha_stormstrike_earthshock",
            a = { spellIDs = { 17364 }, names = { "Stormstrike", "Ataque da Tempestade", "Golpe de tormenta", "Golpe da Tempestade", "Ataque Tempestuoso" } },
            b = { spellIDs = { 8042 }, names = { "Earth Shock", "Choque Terreno", "Choque de tierra" } },
            defaultMode = "sequence",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Stormstrike + Earth Shock",
            whyKey = "Enhancement Melee Loop: Stormstrike (8s CD in Forever) hits with both weapons and leaves a Nature damage debuff on the enemy — follow immediately with Earth Shock (2nd click) to amplify its hit, then weave 5-stack Maelstrom Weapon!",
            foreverNoteKey = "1st click strikes with Stormstrike (applies Nature debuff); 2nd click bursts with boosted Earth Shock.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "sha_riptide_lhw",
            a = { spellIDs = { 61295 }, names = { "Riptide", "Contracorrente", "Marea viva", "Maré Viva" } },
            b = { spellIDs = { 8004 }, names = { "Lesser Healing Wave", "Onda Curativa Menor", "Ola de sanación inferior" } },
            defaultMode = "sequence",
            defaultResetSec = 6,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Riptide + Lesser Healing Wave",
            whyKey = "Restoration Shaman Core: Riptide (12s CD) drops an instant heal + HoT and empowers your follow-up direct heals (Tidal Waves / Riptide synergy) so your 2nd press heals much harder and faster!",
            foreverNoteKey = "1st click casts instant Riptide; 2nd click fires empowered Lesser Healing Wave.",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "sha_earthshield_riptide",
            a = { spellIDs = { 974 }, names = { "Earth Shield", "Escudo de Terra", "Escudo de tierra" } },
            b = { spellIDs = { 61295 }, names = { "Riptide", "Contracorrente", "Marea viva", "Maré Viva" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Earth Shield + Riptide",
            whyKey = "Tank Protection & Spot Healing: keep Earth Shield charges active on the tank on Shift, while normal press drops instant Riptide + HoT on whoever needs immediate stabilization.",
            foreverNoteKey = "Normal = instant Riptide; Shift = apply or refresh Earth Shield on your tank.",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "sha_lightning_chain",
            a = { spellIDs = { 403 }, names = { "Lightning Bolt", "Raio", "Descarga de relámpagos" } },
            b = { spellIDs = { 421 }, names = { "Chain Lightning", "Cadeia de Raios", "Cadena de relámpagos" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Lightning Bolt + Chain Lightning",
            whyKey = "Elemental Overload & Enhancement Maelstrom: Elemental uses Lightning Bolt filler (+Lightning Overload duplications) and Chain Lightning cleave; Enhancement snaps either spell instantaneously at 5 Maelstrom Weapon melee stacks!",
            foreverNoteKey = "Normal = Lightning Bolt (also at 5 Maelstrom stacks); Shift = Chain Lightning cleave.",
            sourceTag = "WoW Forever · AoE",
        },
        {
            id = "sha_ns_healingwave",
            a = { spellIDs = { 16188 }, names = { "Nature's Swiftness", "Rapidez da Natureza", "Presteza de la Naturaleza" } },
            b = { spellIDs = { 331 }, names = { "Healing Wave", "Onda Curativa", "Ola de sanación" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Nature's Swiftness + Healing Wave",
            whyKey = "Restoration Panic Save: Nature's Swiftness is off the Global Cooldown — one button press instantly drops a full-power Healing Wave with zero cast time whenever a tank or teammate drops dangerously low!",
            foreverNoteKey = "Simultaneous casts an instant full Healing Wave in 1 press when NS is up (normal Healing Wave otherwise).",
            sourceTag = "WoW Forever · Healer",
        },
    },
    DRUID = {
        {
            id = "dru_moonfire_swarm",
            a = { spellIDs = { 8921 }, names = { "Moonfire", "Fogo Lunar", "Fuego lunar" } },
            b = { spellIDs = { 5570 }, names = { "Insect Swarm", "Enxame de Insetos", "Enjambre de insectos" } },
            defaultMode = "sequence",
            defaultResetSec = 10,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Moonfire + Insect Swarm",
            whyKey = "Balance DoT Opener: keep both Moonfire and Insect Swarm ticking before casting Wrath/Starfire (reduces enemy hit chance and fishes for Forever's baseline Omen of Clarity free-spell procs!).",
            foreverNoteKey = "1st click applies Moonfire; 2nd click applies Insect Swarm (resets on target change).",
            sourceTag = "WoW Forever · Opener",
        },
        {
            id = "dru_wrath_starfire",
            a = { spellIDs = { 5176 }, names = { "Wrath", "Ira", "Cólera" } },
            b = { spellIDs = { 2912 }, names = { "Starfire", "Fogo Estelar", "Fuego estelar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "DPS",
            titleKey = "Wrath + Starfire",
            whyKey = "How Eclipse works in WoW Forever: instead of a toggling bar, your Eclipse talent boosts Wrath crit AND each Wrath cast builds charges that speed up the cast time of Starfire! Spam Wrath normally to stack Eclipse charges, then hold Shift to unleash rapid empowered Starfires!",
            foreverNoteKey = "Normal casts Wrath to stack Eclipse cast-speed charges; hold Shift to fire fast, heavy-hitting Starfires!",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "dru_rejuv_swiftmend",
            a = { spellIDs = { 774 }, names = { "Rejuvenation", "Rejuvenescer", "Rejuvenecimiento" } },
            b = { spellIDs = { 18562 }, names = { "Swiftmend", "Recomposição Rápida", "Alivio presto" } },
            defaultMode = "modifier",
            defaultResetSec = 6,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Rejuvenation + Swiftmend",
            whyKey = "Restoration Druid Triage: keep Rejuvenation rolling proactively on tanks and allies, then hold Shift for instant Swiftmend burst healing — in WoW Forever, Swiftmend no longer consumes your active HoT!",
            foreverNoteKey = "Normal = rolling Rejuvenation HoT; Shift = instant Swiftmend burst heal (keeps HoT active in Forever!).",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "dru_wildgrowth_rejuv",
            a = { spellIDs = { 48438 }, names = { "Wild Growth", "Crescimento Silvestre", "Crecimiento salvaje" } },
            b = { spellIDs = { 774 }, names = { "Rejuvenation", "Rejuvenescer", "Rejuvenecimiento" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            roleTag = "HEALER",
            titleKey = "Wild Growth + Rejuvenation",
            whyKey = "Raid & Party AoE HoT Layering: layers Forever's smart multi-target Wild Growth over heavy raid damage while keeping instant Shift + Rejuvenation ready to cover stray targets.",
            foreverNoteKey = "Normal = Wild Growth (AoE party/raid); Shift = single-target Rejuvenation.",
            sourceTag = "WoW Forever · Healer",
        },
        {
            id = "dru_berserk_rake",
            a = { spellIDs = { 50334 }, names = { "Berserk", "Frenesi", "Rabia" } },
            b = { spellIDs = { 1822 }, names = { "Rake", "Estripamento", "Arañazo", "Estraçalhar" } },
            defaultMode = "simultaneous",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Berserk + Rake",
            whyKey = "Feral Burst Window: activates Berserk's explosive energy window and immediately applies Rake bleed to kick off high-tempo Cat damage.",
            foreverNoteKey = "1 click fires Berserk + Rake together (keeps applying Rake normally while Berserk is on cooldown).",
            sourceTag = "WoW Forever · Burst",
        },
        {
            id = "dru_rake_bite",
            a = { spellIDs = { 1822 }, names = { "Rake", "Estripamento", "Arañazo", "Estraçalhar" } },
            b = { spellIDs = { 22568 }, names = { "Ferocious Bite", "Mordida Feroz", "Mordedura feroz" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "DPS",
            titleKey = "Rake + Ferocious Bite",
            whyKey = "Feral Cat Loop: keeps Rake bleed ticking while building Combo Points smoothly (assisted by Forever's Shifting Power energy/shift improvements), then hold Shift to dump excess Combo Points with Ferocious Bite once Rip is rolling.",
            foreverNoteKey = "Normal = Rake bleed builder; Shift = Ferocious Bite combo finisher.",
            sourceTag = "WoW Forever · PvE Core",
        },
        {
            id = "dru_maul_lacerate",
            a = { spellIDs = { 6807 }, names = { "Maul", "Espancar", "Magullar" } },
            b = { spellIDs = { 33745 }, names = { "Lacerate", "Dilacerar", "Lacerar" } },
            defaultMode = "modifier",
            defaultResetSec = 8,
            defaultMod = "shift",
            autoAttack = true,
            roleTag = "TANK",
            titleKey = "Maul + Lacerate",
            whyKey = "Bear Tank Threat: in WoW Forever, Lacerate scales directly with weapon damage on top of bleed threat! Keep Lacerate stacked up and weave next-swing Maul whenever you have extra Rage!",
            foreverNoteKey = "Normal = Maul (next-swing threat sink); Shift = Lacerate bleed stacker.",
            sourceTag = "WoW Forever · Tank",
        },
    },
}

if UnitClass then
    local okC, _, playerClassEng = pcall(UnitClass, "player")
    if okC and (not issecretvalue or not issecretvalue(playerClassEng)) and type(playerClassEng) == "string" and playerClassEng ~= "" then
        for classKey in pairs(CLASS_COMBO_CATALOG) do
            if classKey ~= playerClassEng then
                CLASS_COMBO_CATALOG[classKey] = nil
            end
        end
    end
end

local function GetSlotBindingCommand(slot)
    local s = tonumber(slot)
    if not s or s < 1 then return nil end
    if (s >= 1 and s <= 24) or (s >= 73 and s <= 144) then
        return "ACTIONBUTTON" .. tostring(((s - 1) % 12) + 1)
    elseif s >= 61 and s <= 72 then
        return "MULTIACTIONBAR1BUTTON" .. tostring(s - 60)
    elseif s >= 49 and s <= 60 then
        return "MULTIACTIONBAR2BUTTON" .. tostring(s - 48)
    elseif s >= 25 and s <= 36 then
        return "MULTIACTIONBAR3BUTTON" .. tostring(s - 24)
    elseif s >= 37 and s <= 48 then
        return "MULTIACTIONBAR4BUTTON" .. tostring(s - 36)
    elseif s >= 145 and s <= 156 then
        return "MULTIACTIONBAR5BUTTON" .. tostring(s - 144)
    elseif s >= 157 and s <= 168 then
        return "MULTIACTIONBAR6BUTTON" .. tostring(s - 156)
    elseif s >= 169 and s <= 180 then
        return "MULTIACTIONBAR7BUTTON" .. tostring(s - 168)
    end
    return nil
end

function SkillCombo:GetBindingForActionSlot(slot)
    local cmd = GetSlotBindingCommand(slot)
    if not cmd or not GetBindingKey then return nil end
    local k1 = Safe.String(Safe.Call(GetBindingKey, cmd))
    if k1 and k1 ~= "" then
        return k1
    end
    return nil
end

function SkillCombo:GetPlayerClass()
    if self.classFile and self.className then
        return self.classFile, self.className
    end
    if UnitClass then
        local ok, loc, eng = pcall(UnitClass, "player")
        if ok then
            loc = Safe.String(loc)
            eng = Safe.String(eng)
            if eng and eng ~= "" then
                self.classFile = eng
                self.className = loc or eng
                return self.classFile, self.className
            end
        end
    end
    return nil, nil
end

function SkillCombo:ScanSpellbook()
    local byId = {}
    local byNorm = {}
    local list = {}

    local function RecordSpell(spellID, name, slot)
        local cleanName = Safe.String(name)
        if not cleanName or cleanName == "" then return end
        local norm = NormalizeSpellName(cleanName)
        if norm == "" then return end
        local sid = Safe.Number(spellID) or 0
        local icon = SafeSpellIcon(sid, cleanName)
        local rec = {
            spellID = sid,
            name = cleanName,
            normName = norm,
            icon = icon,
            bookSlot = slot,
        }
        if sid > 0 then
            byId[sid] = rec
        end
        if not byNorm[norm] then
            byNorm[norm] = rec
            list[#list + 1] = rec
        elseif sid > (byNorm[norm].spellID or 0) then
            byNorm[norm].spellID = sid
            byNorm[norm].icon = icon
            byNorm[norm].bookSlot = slot or byNorm[norm].bookSlot
        end
    end

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo and (C_SpellBook.GetSpellBookItemInfo or C_SpellBook.GetSpellBookItemName) then
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        local spellType = (Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell) or 1
        local futureType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell or nil
        local flyoutType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Flyout or nil
        local numLines = Safe.Number(Safe.Call(C_SpellBook.GetNumSpellBookSkillLines)) or 0
        for li = 1, numLines do
            local info = Safe.Call(C_SpellBook.GetSpellBookSkillLineInfo, li)
            if type(info) == "table" then
                local offset = Safe.Number(info.itemIndexOffset) or 0
                local count = Safe.Number(info.numSpellBookItems) or 0
                local skip = (info.shouldHide == true) or (info.isGuild == true) or (info.offSpecID ~= nil)
                if not skip and count > 0 then
                    for slot = offset + 1, offset + count do
                        local item = C_SpellBook.GetSpellBookItemInfo and Safe.Call(C_SpellBook.GetSpellBookItemInfo, slot, bank) or nil
                        local itType = type(item) == "table" and Safe.Value(item.itemType) or nil
                        local isPass = (type(item) == "table" and Safe.Value(item.isPassive) == true)
                            or (C_SpellBook.IsSpellBookItemPassive and Safe.Value(Safe.Call(C_SpellBook.IsSpellBookItemPassive, slot, bank)) == true)
                        local isOff = (type(item) == "table" and Safe.Value(item.isOffSpec) == true)
                        local sid = type(item) == "table" and (Safe.Number(item.spellID) or Safe.Number(item.actionID)) or nil
                        local nm = type(item) == "table" and Safe.String(item.name) or nil
                        if (not nm or nm == "") and C_SpellBook.GetSpellBookItemName then
                            nm = Safe.String(Safe.Call(C_SpellBook.GetSpellBookItemName, slot, bank))
                        end
                        if (not nm or nm == "") and sid and sid > 0 then
                            nm = SafeSpellName(sid)
                        end
                        local isAllowedType = (itType == nil or itType == spellType)
                            and (futureType == nil or itType ~= futureType)
                            and (flyoutType == nil or itType ~= flyoutType)
                        if isAllowedType and not isPass and not isOff and nm and nm ~= "" then
                            RecordSpell(sid, nm, slot)
                        end
                    end
                end
            end
        end
    end
    if #list == 0 and GetSpellBookItemName then
        local bookSpell = _G.BOOKTYPE_SPELL or "spell"
        for slot = 1, 240 do
            local nm = Safe.String(Safe.Call(GetSpellBookItemName, slot, bookSpell))
            if not nm then break end
            local isPass = IsPassiveSpell and (Safe.Value(Safe.Call(IsPassiveSpell, slot, bookSpell)) == true)
            if nm ~= "" and not isPass then
                local sid
                if GetSpellBookItemInfo then
                    local okI, _, sIdRaw = pcall(GetSpellBookItemInfo, slot, bookSpell)
                    if okI then sid = Safe.Number(sIdRaw) end
                end
                RecordSpell(sid, nm, slot)
            end
        end
    end

    table.sort(list, function(a, b)
        return (a.name or "") < (b.name or "")
    end)

    self.knownById = byId
    self.knownByNorm = byNorm
    self.knownList = list
    return list
end

function SkillCombo:MatchSpellFromBook(spec)
    if type(spec) ~= "table" then return nil end
    if type(spec.spellIDs) == "table" then
        for _, sid in ipairs(spec.spellIDs) do
            if self.knownById[sid] then
                return self.knownById[sid]
            end
            local locName = SafeSpellName(sid)
            if locName and locName ~= "" then
                local hit = self.knownByNorm[NormalizeSpellName(locName)]
                if hit then return hit end
            end
        end
    end
    if type(spec.names) == "table" then
        for _, nm in ipairs(spec.names) do
            local hit = self.knownByNorm[NormalizeSpellName(nm)]
            if hit then return hit end
        end
    end
    return nil
end

function SkillCombo:GetFallbackSpellDisplay(spec)
    if type(spec) ~= "table" then return { name = "?", icon = "Interface\\Icons\\INV_Misc_QuestionMark" } end
    local sid = (type(spec.spellIDs) == "table") and spec.spellIDs[1] or nil
    local nm = sid and SafeSpellName(sid) or nil
    if not nm or nm == "" then
        local loc = GetLocale and GetLocale() or "enUS"
        if loc == "ptBR" or loc == "ptPT" then
            nm = (spec.names and (spec.names[2] or spec.names[1])) or "?"
        elseif loc == "esES" or loc == "esMX" then
            nm = (spec.names and (spec.names[3] or spec.names[2] or spec.names[1])) or "?"
        else
            nm = (spec.names and spec.names[1]) or "?"
        end
    end
    return {
        spellID = sid or 0,
        name = nm,
        normName = NormalizeSpellName(nm),
        icon = SafeSpellIcon(sid, nm),
    }
end

function SkillCombo:GetCombos()
    local db = GetCharRoot()
    return db.skillCombos
end

function SkillCombo:IsPairSaved(normA, normB)
    if not normA or not normB or normA == "" or normB == "" then return false end
    for _, rec in ipairs(self:GetCombos()) do
        if type(rec) == "table" then
            local steps = self:GetComboSteps(rec)
            if #steps >= 2 then
                local hasA, hasB = false, false
                for _, st in ipairs(steps) do
                    local sn = st.normName or NormalizeSpellName(st.name)
                    if sn == normA then hasA = true end
                    if sn == normB then hasB = true end
                end
                if hasA and hasB then
                    return true, rec
                end
            end
        end
    end
    return false
end

function SkillCombo:GetActionStepDefs()
    local out = {}
    for _, def in ipairs(ACTION_STEP_DEFS) do
        out[#out + 1] = {
            kind = "action",
            actionId = def.actionId,
            name = L[def.nameKey] or def.nameKey,
            normName = "action:" .. def.actionId,
            icon = def.icon,
            desc = L[def.descKey] or def.descKey,
        }
    end
    return out
end

function SkillCombo:GetEquipSlotActions()
    local out = {}
    local itemSpellFn = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
    for _, def in ipairs(EQUIP_SLOT_DEFS) do
        local link = GetInventoryItemLink and Safe.String(Safe.Call(GetInventoryItemLink, "player", def.slot)) or nil
        local tex = GetInventoryItemTexture and Safe.Value(Safe.Call(GetInventoryItemTexture, "player", def.slot)) or nil
        local itemName = SafeItemName(nil, link)
        local hasUse = false
        if link and type(itemSpellFn) == "function" then
            local okS, sp = pcall(itemSpellFn, link)
            hasUse = okS and Safe.String(sp) ~= nil and Safe.String(sp) ~= ""
        end
        local slotLbl = L[def.labelKey] or def.labelKey
        out[#out + 1] = {
            kind = "equip_slot",
            equipSlot = def.slot,
            name = (itemName and itemName ~= "") and itemName or slotLbl,
            slotLabel = slotLbl,
            hasUse = hasUse,
            equipped = (link ~= nil and link ~= ""),
            normName = "equip:" .. tostring(def.slot),
            icon = tex or def.fallbackIcon,
        }
    end
    return out
end

function SkillCombo:ScanUsableBagItems()
    local out = {}
    local seenId = {}
    local getSlots = C_Container and C_Container.GetContainerNumSlots
    local getInfo = C_Container and C_Container.GetContainerItemInfo
    local itemSpellFn = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
    if type(getSlots) ~= "function" or type(getInfo) ~= "function" or type(itemSpellFn) ~= "function" then
        return out
    end
    for bag = 0, 4 do
        local nSlots = Safe.Number(Safe.Call(getSlots, bag)) or 0
        for sl = 1, nSlots do
            local info = Safe.Call(getInfo, bag, sl)
            if type(info) == "table" then
                local iid = Safe.Number(info.itemID)
                local lnk = Safe.String(info.hyperlink)
                if iid and iid > 0 and not seenId[iid] then
                    local okSp, spName = pcall(itemSpellFn, iid)
                    if okSp and Safe.String(spName) and Safe.String(spName) ~= "" then
                        seenId[iid] = true
                        local nm = SafeItemName(iid, lnk) or Safe.String(spName)
                        if nm and nm ~= "" then
                            out[#out + 1] = {
                                kind = "item",
                                itemID = iid,
                                name = nm,
                                normName = "item:" .. tostring(iid),
                                icon = Safe.Value(info.iconFileID) or SafeItemIcon(iid, lnk),
                                spellEffect = Safe.String(spName),
                            }
                        end
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return (a.name or "") < (b.name or "") end)
    return out
end

function SkillCombo:FillComboSteps(combo, outSteps, slotPool)
    local out = type(outSteps) == "table" and outSteps or {}
    local n = 0
    if type(combo) == "table" then
        if type(combo.steps) == "table" and #combo.steps > 0 then
            for _, raw in ipairs(combo.steps) do
                local slotIdx = n + 1
                local slotRec = slotPool and (slotPool[slotIdx] or {})
                local norm = NormalizeStepRecord(raw, slotRec)
                if norm then
                    n = slotIdx
                    if slotPool then slotPool[n] = norm end
                    out[n] = norm
                    if n >= MAX_COMBO_STEPS then break end
                end
            end
        end
        if n == 0 then
            if type(combo.spellA) == "table" then
                local slotIdx = n + 1
                local slotRec = slotPool and (slotPool[slotIdx] or {})
                local a = NormalizeStepRecord(combo.spellA, slotRec)
                if a then
                    n = slotIdx
                    if slotPool then slotPool[n] = a end
                    out[n] = a
                end
            end
            if type(combo.spellB) == "table" then
                local slotIdx = n + 1
                local slotRec = slotPool and (slotPool[slotIdx] or {})
                local b = NormalizeStepRecord(combo.spellB, slotRec)
                if b then
                    n = slotIdx
                    if slotPool then slotPool[n] = b end
                    out[n] = b
                end
            end
        end
    end
    for k = n + 1, #out do
        out[k] = nil
    end
    return out
end

function SkillCombo:GetComboSteps(combo)
    return self:FillComboSteps(combo, {})
end

function SkillCombo:GetStepTimingMeta(step)
    local norm = NormalizeStepRecord(step)
    if not norm then
        return { isOffGcd = false, isNextSwing = false, castSec = 0, baseCdSec = 0, gcdSec = 1.5, blocksSamePress = true, isLongCd = false }
    end
    if norm.kind == "action" then
        return { isOffGcd = true, isNextSwing = false, castSec = 0, baseCdSec = 0, gcdSec = 0, blocksSamePress = false, isLongCd = false }
    elseif norm.kind == "equip_slot" then
        local liveDur = 0
        if GetInventoryItemCooldown then
            local ok, _, d = pcall(GetInventoryItemCooldown, "player", norm.equipSlot)
            if ok then
                local dv = Safe.Number(d) or 0
                if dv > 1.65 then liveDur = math.floor(dv + 0.5) end
            end
        end
        return { isOffGcd = true, isNextSwing = false, castSec = 0, baseCdSec = liveDur, gcdSec = 0, blocksSamePress = false, isLongCd = false }
    elseif norm.kind == "item" then
        local isBandage = IsBandageItemName(norm.name)
        local liveDur = 0
        local itemCdFn = (C_Container and C_Container.GetItemCooldown) or (C_Item and C_Item.GetItemCooldown) or _G.GetItemCooldown
        if norm.itemID and norm.itemID > 0 and type(itemCdFn) == "function" then
            local ok, _, d = pcall(itemCdFn, norm.itemID)
            if ok then
                local dv = Safe.Number(d) or 0
                if dv > 1.65 then liveDur = math.floor(dv + 0.5) end
            end
        end
        return {
            isOffGcd = not isBandage,
            isNextSwing = false,
            castSec = isBandage and 8 or 0,
            baseCdSec = liveDur,
            gcdSec = isBandage and 1.5 or 0,
            blocksSamePress = isBandage,
            isLongCd = false,
        }
    end
    local meta = InspectSpellTimingRaw(norm.spellID, norm.name)
    local isOff = (meta.isOffGcd == true)
    local baseCd = tonumber(meta.baseCdSec) or 0
    local castS = tonumber(meta.castSec) or 0
    return {
        isOffGcd = isOff,
        isNextSwing = (meta.isNextSwing == true),
        castSec = castS,
        hasCastTime = (castS > 0.05),
        baseCdSec = baseCd,
        gcdSec = isOff and 0 or (meta.gcdSec or 1.5),
        blocksSamePress = not isOff,
        isLongCd = (not isOff) and (baseCd >= 18),
    }
end

function SkillCombo:AnalyzeComboSteps(comboOrState)
    local steps = self:GetComboSteps(comboOrState)
    local mode = (type(comboOrState) == "table" and comboOrState.mode) or "smart_cycle"
    local stepsMeta = {}
    local offGcdSteps = {}
    local onGcdSteps = {}
    local longCdSteps = {}
    local castTimeSteps = {}

    for i, st in ipairs(steps) do
        local tm = self:GetStepTimingMeta(st)
        local badgeKind, badgeText
        if st.kind == "action" then
            badgeKind = "action"
            badgeText = L["Action · Off-GCD"]
        elseif st.kind == "equip_slot" or (st.kind == "item" and tm.isOffGcd) then
            badgeKind = "offgcd"
            badgeText = L["Instant · Off-GCD"]
        elseif tm.isNextSwing then
            badgeKind = "nextswing"
            badgeText = (tm.baseCdSec >= 1) and string.format(L["Next Swing · %ds CD"], math.ceil(tm.baseCdSec)) or L["Next Swing · Off-GCD"]
        elseif tm.isOffGcd then
            badgeKind = "offgcd"
            badgeText = (tm.baseCdSec >= 1) and string.format(L["Off-GCD · %ds CD"], math.ceil(tm.baseCdSec)) or L["Instant · Off-GCD"]
        elseif tm.hasCastTime then
            badgeKind = "cast"
            badgeText = (tm.baseCdSec >= 1)
                and string.format(L["Cast %.1fs · %ds CD"], tm.castSec, math.ceil(tm.baseCdSec))
                or string.format(L["Cast %.1fs · GCD"], tm.castSec)
        elseif tm.isLongCd then
            badgeKind = "longcd"
            badgeText = string.format(L["GCD · %ds Long CD"], math.ceil(tm.baseCdSec))
        elseif tm.baseCdSec >= 1.8 then
            badgeKind = "gcd"
            badgeText = string.format(L["GCD · %ds CD"], math.ceil(tm.baseCdSec))
        else
            badgeKind = "gcd"
            badgeText = L["GCD (1.5s) · Core"]
        end

        if tm.isOffGcd then
            offGcdSteps[#offGcdSteps + 1] = st
        else
            onGcdSteps[#onGcdSteps + 1] = st
        end
        if tm.isLongCd then
            longCdSteps[#longCdSteps + 1] = st
        end
        if tm.hasCastTime then
            castTimeSteps[#castTimeSteps + 1] = st
        end

        stepsMeta[i] = {
            step = st,
            timing = tm,
            badgeKind = badgeKind,
            badgeText = badgeText,
            blocksNextInSimultaneous = false,
        }
    end

    if #onGcdSteps >= 2 then
        for i = 1, #stepsMeta do
            if stepsMeta[i].timing.blocksSamePress then
                stepsMeta[i].blocksNextInSimultaneous = true
            end
        end
    end

    local recommendedMode = (#onGcdSteps >= 2) and "smart_cycle" or "simultaneous"
    local tone = "good"
    local title = ""
    local detail = ""
    local showSwitchBtn = false

    if #steps < 2 then
        tone = "info"
        title = L["Add at least 2 abilities or actions"]
        detail = L["Mix instant Off-GCD buffs/trinkets with multiple GCD abilities — SocialCentral inspects cooldowns and prevents blocking automatically."]
    elseif mode == "simultaneous" and #onGcdSteps >= 2 then
        tone = "warn"
        showSwitchBtn = true
        local firstGcd = onGcdSteps[1] and onGcdSteps[1].name or "?"
        local secondGcd = onGcdSteps[2] and onGcdSteps[2].name or "?"
        title = string.format(L["GCD Block Detected: %s blocks %s on the same press"], firstGcd, secondGcd)
        detail = L["Both abilities trigger the 1.5s Global Cooldown, so WoW stops after the first one in Simultaneous mode. Switch to Smart Cycle (Keep Clicking) so every press fires ready instant buffs + rotates smoothly without ever getting stuck!"]
    elseif mode == "sequence" and #longCdSteps >= 1 and #onGcdSteps >= 2 then
        tone = "warn"
        showSwitchBtn = true
        local lc = longCdSteps[1]
        title = string.format(L["Long Cooldown Warning: %s may stall a strict sequence"], lc and lc.name or "?")
        detail = L["In Strict Sequence, WoW waits for every spell in exact order — if a long cooldown isn't ready yet, the button freezes there. Smart Cycle (Keep Clicking) skips any stall automatically while keeping instant buffs rolling."]
    elseif #castTimeSteps >= 1 and type(comboOrState) == "table" and comboOrState.includeStopCasting == true then
        tone = "warn"
        title = L["Stop Casting Warning"]
        detail = L["'Stop current cast first' is enabled alongside a cast-time spell — double-tapping the shortcut will cancel your own cast mid-bar unless intended for interrupts."]
    elseif mode == "smart_cycle" and #onGcdSteps >= 2 then
        tone = "good"
        if #offGcdSteps > 0 then
            title = string.format(L["Smart Anti-Stall Active: %d instant + %d rotating abilities"], #offGcdSteps, #onGcdSteps)
            detail = L["Instant Off-GCD items/buffs fire together automatically on every press, while Global-Cooldown skills rotate on each click without ever jamming on cooldowns or resources!"]
        else
            title = string.format(L["Smart Anti-Stall Active: %d rotating abilities"], #onGcdSteps)
            detail = L["Just keep clicking or pressing the shortcut! Each click advances smoothly to the next ability without ever getting stuck if one is still on cooldown."]
        end
    elseif #onGcdSteps <= 1 and #offGcdSteps >= 1 then
        tone = "good"
        title = L["1-Click Instant Burst Ready (Zero Blocking)"]
        detail = L["Only one Global-Cooldown spell is present alongside Off-GCD actions/trinkets — everything fires together simultaneously on a single click!"]
    else
        tone = "good"
        title = string.format(L["%d steps configured cleanly"], #steps)
        detail = L["Ready to save and bind or drag onto your action bars."]
    end

    return {
        steps = steps,
        stepsMeta = stepsMeta,
        offGcdSteps = offGcdSteps,
        onGcdSteps = onGcdSteps,
        longCdSteps = longCdSteps,
        castTimeSteps = castTimeSteps,
        recommendedMode = recommendedMode,
        showSwitchBtn = showSwitchBtn,
        tone = tone,
        title = title,
        detail = detail,
    }
end

function SkillCombo:AutoOrderStepsSmartly(steps)
    local list = {}
    for idx, raw in ipairs(steps or {}) do
        local norm = NormalizeStepRecord(raw)
        if norm then
            local tm = self:GetStepTimingMeta(norm)
            local tier = 3
            if norm.kind == "action" then
                tier = 1
            elseif tm.isOffGcd then
                tier = 2
            elseif tm.isLongCd then
                tier = 4
            end
            list[#list + 1] = {
                step = norm,
                tier = tier,
                cd = tm.baseCdSec or 0,
                orig = idx,
            }
        end
    end
    table.sort(list, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        if a.tier >= 3 and a.cd ~= b.cd then return a.cd < b.cd end
        return a.orig < b.orig
    end)
    local out = {}
    for _, item in ipairs(list) do
        out[#out + 1] = item.step
    end
    return out
end

local function BuildWeightedGcdCycle(onGcdItems, timingByNorm, smartWeight)
    local out = {}
    for _, st in ipairs(onGcdItems) do
        out[#out + 1] = st
    end
    if not smartWeight or #onGcdItems < 2 then
        return out
    end
    local fastOnes = {}
    local hasMediumOrLong = false
    for _, st in ipairs(onGcdItems) do
        local tm = timingByNorm[st] or {}
        local cd = tonumber(tm.baseCdSec) or 0
        if cd <= 2.5 then
            fastOnes[#fastOnes + 1] = st
        elseif cd >= 8 then
            hasMediumOrLong = true
        end
    end
    if #fastOnes > 0 and hasMediumOrLong then
        local weighted = {}
        for _, st in ipairs(onGcdItems) do
            weighted[#weighted + 1] = st
            local tm = timingByNorm[st] or {}
            if (tonumber(tm.baseCdSec) or 0) >= 8 and #weighted < 10 then
                for _, f in ipairs(fastOnes) do
                    if f ~= st and #weighted < 10 then
                        weighted[#weighted + 1] = f
                        break
                    end
                end
            end
        end
        return weighted
    end
    return out
end

function SkillCombo:BuildComboExecution(combo)
    local steps = self:GetComboSteps(combo)
    if #steps < 1 then
        return { primaryMacro = "", exportMacro = "", stepMacros = {}, stepSequence = {}, isMultiStepCycle = false, macroChars = 0 }
    end

    local mode = combo.mode or "simultaneous"
    local timingByStep = {}
    local helperLines = {}
    local seenHelper = {}
    local function PushHelper(ln)
        if type(ln) == "string" and ln ~= "" and not seenHelper[ln] then
            seenHelper[ln] = true
            helperLines[#helperLines + 1] = ln
        end
    end

    if combo.includeStopCasting == true then
        PushHelper("/stopcasting")
    end

    local offGcdCmds = {}
    local offGcdSteps = {}
    local onGcdSteps = {}
    local allCastSteps = {}
    for _, st in ipairs(steps) do
        local tm = self:GetStepTimingMeta(st)
        timingByStep[st] = tm
        if st.kind == "action" then
            local def = GetActionStepDef(st.actionId)
            if def and type(def.cmdLines) == "table" then
                for _, cl in ipairs(def.cmdLines) do
                    if mode == "smart_target" and cl == "/targetenemy [noharm][dead]" then
                        PushHelper("/startattack [harm,nodead]")
                    elseif mode == "smart_target" and cl == "/startattack" then
                        PushHelper("/startattack [harm,nodead]")
                    else
                        PushHelper(cl)
                    end
                end
            end
        elseif st.kind == "equip_slot" then
            local line = "/use " .. tostring(st.equipSlot)
            offGcdCmds[#offGcdCmds + 1] = line
            offGcdSteps[#offGcdSteps + 1] = st
            allCastSteps[#allCastSteps + 1] = st
        elseif st.kind == "item" then
            local line = "/use " .. tostring(st.name)
            if tm.isOffGcd then
                offGcdCmds[#offGcdCmds + 1] = line
                offGcdSteps[#offGcdSteps + 1] = st
            else
                onGcdSteps[#onGcdSteps + 1] = st
            end
            allCastSteps[#allCastSteps + 1] = st
        else
            allCastSteps[#allCastSteps + 1] = st
            if tm.isOffGcd then
                offGcdCmds[#offGcdCmds + 1] = "/cast " .. tostring(st.name)
                offGcdSteps[#offGcdSteps + 1] = st
            else
                onGcdSteps[#onGcdSteps + 1] = st
            end
        end
    end

    if combo.includeAutoAttack == true and mode ~= "smart_target" then
        PushHelper("/targetenemy [noharm][dead]")
        PushHelper("/startattack")
    elseif combo.includeAutoAttack == true and mode == "smart_target" then
        PushHelper("/startattack [harm,nodead]")
    end
    if combo.includePetAttack == true then
        PushHelper("/petattack [harm,nodead]")
    end

    local function AssembleLines(showName, tailLines)
        local lines = {}
        lines[#lines + 1] = (showName and showName ~= "") and ("#showtooltip " .. showName) or "#showtooltip"
        for _, hl in ipairs(helperLines) do lines[#lines + 1] = hl end
        for _, oc in ipairs(offGcdCmds) do lines[#lines + 1] = oc end
        for _, tl in ipairs(tailLines or {}) do lines[#lines + 1] = tl end
        local body = table.concat(lines, "\n")
        if #body > MAX_MACRO_CHARS and seenHelper["/targetenemy [noharm][dead]"] then
            local compact = {}
            for _, ln in ipairs(lines) do
                if ln ~= "/targetenemy [noharm][dead]" then
                    compact[#compact + 1] = ln
                end
            end
            body = table.concat(compact, "\n")
        end
        return body
    end

    if mode == "smart_cycle" then
        if #onGcdSteps == 0 then
            local oneBody = AssembleLines(allCastSteps[1] and allCastSteps[1].name, {})
            return {
                primaryMacro = oneBody,
                exportMacro = oneBody,
                stepMacros = { oneBody },
                stepSequence = allCastSteps,
                isMultiStepCycle = false,
                macroChars = #oneBody,
            }
        end
        local activeCycle = BuildWeightedGcdCycle(onGcdSteps, timingByStep, combo.smartWeight ~= false)
        local stepMacros = {}
        for _, st in ipairs(activeCycle) do
            local cmdLine = (st.kind == "item") and ("/use " .. tostring(st.name))
                or ((st.kind == "equip_slot") and ("/use " .. tostring(st.equipSlot)) or ("/cast " .. tostring(st.name)))
            stepMacros[#stepMacros + 1] = AssembleLines(st.name, { cmdLine })
        end
        if #stepMacros == 0 then
            stepMacros[1] = AssembleLines(nil, {})
        end
        local namesOnly = {}
        for _, st in ipairs(onGcdSteps) do
            if st.kind == "spell" then namesOnly[#namesOnly + 1] = st.name end
        end
        local exportTail = {}
        if #namesOnly >= 2 then
            local resetParts = {}
            local sec = tonumber(combo.resetSec)
            if sec and sec > 0 then resetParts[#resetParts + 1] = tostring(math.floor(sec)) end
            if combo.resetTarget ~= false then resetParts[#resetParts + 1] = "target" end
            if combo.resetCombat ~= false then resetParts[#resetParts + 1] = "combat" end
            local resetStr = (#resetParts > 0) and ("reset=" .. table.concat(resetParts, "/") .. " ") or ""
            exportTail[1] = "/castsequence " .. resetStr .. table.concat(namesOnly, ", ")
        elseif #namesOnly == 1 then
            exportTail[1] = "/cast " .. namesOnly[1]
        end
        local exportBody = AssembleLines(namesOnly[1], exportTail)
        return {
            primaryMacro = stepMacros[1] or "",
            exportMacro = exportBody,
            stepMacros = stepMacros,
            stepSequence = activeCycle,
            isMultiStepCycle = (#stepMacros > 1),
            macroChars = #exportBody,
        }
    elseif mode == "sequence" then
        local seqTargets = (#onGcdSteps > 0) and onGcdSteps or allCastSteps
        local resetParts = {}
        local sec = tonumber(combo.resetSec)
        if sec and sec > 0 then resetParts[#resetParts + 1] = tostring(math.floor(sec)) end
        if combo.resetTarget ~= false then resetParts[#resetParts + 1] = "target" end
        if combo.resetCombat ~= false then resetParts[#resetParts + 1] = "combat" end
        local resetStr = (#resetParts > 0) and ("reset=" .. table.concat(resetParts, "/") .. " ") or ""
        local seqNames = {}
        for _, st in ipairs(seqTargets) do
            if st.kind == "equip_slot" then
                seqNames[#seqNames + 1] = tostring(st.equipSlot)
            else
                seqNames[#seqNames + 1] = tostring(st.name)
            end
        end
        local tail = (#seqNames > 0) and { "/castsequence " .. resetStr .. table.concat(seqNames, ", ") } or {}
        local body = AssembleLines(seqTargets[1] and seqTargets[1].name, tail)
        return {
            primaryMacro = body,
            exportMacro = body,
            stepMacros = { body },
            stepSequence = seqTargets,
            isMultiStepCycle = false,
            macroChars = #body,
        }
    elseif mode == "modifier" then
        local targetSteps = (#onGcdSteps >= 2) and onGcdSteps or ((#allCastSteps >= 2) and allCastSteps or steps)
        local mk = tostring(combo.modifierKey or "shift"):lower()
        if mk ~= "shift" and mk ~= "ctrl" and mk ~= "alt" then mk = "shift" end
        local otherMods = {}
        for _, candidate in ipairs({ mk, "shift", "ctrl", "alt" }) do
            local dup = false
            for _, ex in ipairs(otherMods) do if ex == candidate then dup = true break end end
            if not dup then otherMods[#otherMods + 1] = candidate end
        end
        local castClauses = {}
        local itemLines = {}
        local modIdx = 1
        local baseSpellName = nil
        local baseItemTarget = nil
        local hasBaseStep = false
        for _, st in ipairs(targetSteps) do
            if st.kind == "spell" then
                if not hasBaseStep then
                    hasBaseStep = true
                    baseSpellName = st.name
                else
                    local mKey = otherMods[modIdx]
                    modIdx = modIdx + 1
                    if mKey then
                        castClauses[#castClauses + 1] = "[mod:" .. mKey .. "] " .. st.name
                    end
                end
            elseif st.kind == "equip_slot" or st.kind == "item" then
                if not timingByStep[st].isOffGcd then
                    local useTarget = (st.kind == "equip_slot") and tostring(st.equipSlot) or st.name
                    if not hasBaseStep then
                        hasBaseStep = true
                        baseItemTarget = useTarget
                    else
                        local mKey = otherMods[modIdx]
                        modIdx = modIdx + 1
                        if mKey then
                            itemLines[#itemLines + 1] = "/use [mod:" .. mKey .. "] " .. useTarget
                        end
                    end
                end
            end
        end
        local tail = {}
        for _, il in ipairs(itemLines) do tail[#tail + 1] = il end
        if #castClauses > 0 and baseSpellName then
            tail[#tail + 1] = "/cast " .. table.concat(castClauses, "; ") .. "; " .. baseSpellName
        elseif #castClauses > 0 then
            tail[#tail + 1] = "/cast " .. table.concat(castClauses, "; ")
        elseif baseSpellName then
            tail[#tail + 1] = "/cast " .. baseSpellName
        end
        if baseItemTarget then
            if #castClauses > 0 or #itemLines > 0 then
                tail[#tail + 1] = "/use [nomod] " .. baseItemTarget
            else
                tail[#tail + 1] = "/use " .. baseItemTarget
            end
        end
        local body = AssembleLines(nil, tail)
        return {
            primaryMacro = body,
            exportMacro = body,
            stepMacros = { body },
            stepSequence = targetSteps,
            isMultiStepCycle = false,
            macroChars = #body,
        }
    elseif mode == "smart_target" then
        local hostileStep = onGcdSteps[1] or allCastSteps[1]
        local friendlyStep = onGcdSteps[2] or onGcdSteps[1] or allCastSteps[2] or allCastSteps[1]
        local tail = {}
        if hostileStep and friendlyStep and hostileStep.kind == "spell" and friendlyStep.kind == "spell" then
            tail[1] = "/cast [help,nodead] " .. friendlyStep.name .. "; [harm,nodead] " .. hostileStep.name .. "; [@mouseover,help,nodead][@player] " .. friendlyStep.name
        else
            if hostileStep and hostileStep.kind == "spell" then
                tail[#tail + 1] = "/cast [harm,nodead] " .. hostileStep.name
            elseif hostileStep and hostileStep.kind == "item" then
                tail[#tail + 1] = "/use [harm,nodead] " .. hostileStep.name
            end
            if friendlyStep and friendlyStep ~= hostileStep then
                if friendlyStep.kind == "spell" then
                    tail[#tail + 1] = "/cast [help,nodead][@mouseover,help,nodead][@player] " .. friendlyStep.name
                elseif friendlyStep.kind == "item" then
                    tail[#tail + 1] = "/use [help,nodead][@mouseover,help,nodead][@player] " .. friendlyStep.name
                end
            end
        end
        local body = AssembleLines(nil, tail)
        return {
            primaryMacro = body,
            exportMacro = body,
            stepMacros = { body },
            stepSequence = allCastSteps,
            isMultiStepCycle = false,
            macroChars = #body,
        }
    else
        -- simultaneous / instant stack
        local tail = {}
        for _, st in ipairs(onGcdSteps) do
            if st.kind == "item" then
                tail[#tail + 1] = "/use " .. tostring(st.name)
            elseif st.kind == "spell" then
                tail[#tail + 1] = "/cast " .. tostring(st.name)
            end
        end
        local body = AssembleLines(allCastSteps[1] and allCastSteps[1].name, tail)
        return {
            primaryMacro = body,
            exportMacro = body,
            stepMacros = { body },
            stepSequence = allCastSteps,
            isMultiStepCycle = false,
            macroChars = #body,
        }
    end
end

function SkillCombo:BuildMacroBody(combo, forClipboard)
    local exec = self:BuildComboExecution(combo)
    if forClipboard then
        return exec.exportMacro or exec.primaryMacro or ""
    end
    return exec.primaryMacro or ""
end

function SkillCombo:SaveCombo(spec)
    if IsCombatLocked() then
        return false, "combat"
    end
    if type(spec) ~= "table" then
        return false, "invalid"
    end
    local steps = self:GetComboSteps(spec)
    if #steps < 2 then
        return false, "missing_spells"
    end
    local uniqueNorms = {}
    local uniqueCount = 0
    for _, st in ipairs(steps) do
        local n = st.normName or NormalizeSpellName(st.name)
        if n ~= "" and not uniqueNorms[n] then
            uniqueNorms[n] = true
            uniqueCount = uniqueCount + 1
        end
    end
    if uniqueCount < 2 then
        return false, "same_spell"
    end

    local exec = self:BuildComboExecution(spec)
    local mode = spec.mode or "simultaneous"
    if mode == "smart_cycle" then
        for _, sm in ipairs(exec.stepMacros or {}) do
            if #sm > MAX_MACRO_CHARS then
                return false, "too_long"
            end
        end
    elseif #(exec.primaryMacro or "") > MAX_MACRO_CHARS then
        return false, "too_long"
    end

    local list = self:GetCombos()
    local editId = tonumber(spec.id)
    local targetIdx = nil
    if editId then
        for i, item in ipairs(list) do
            if tonumber(item.id) == editId then
                targetIdx = i
                break
            end
        end
    end
    if not targetIdx and #list >= MAX_COMBOS then
        return false, "limit_reached"
    end

    local nextId = editId
    if not nextId then
        local maxId = 0
        for _, item in ipairs(list) do
            local iid = tonumber(item.id)
            if iid and iid > maxId then
                maxId = iid
            end
        end
        nextId = maxId + 1
    end

    local cleanKey = Compat and Compat.Trim and Compat.Trim(tostring(spec.keybind or "")) or tostring(spec.keybind or "")
    cleanKey = (cleanKey ~= "") and cleanKey:upper() or nil
    if cleanKey then
        for _, item in ipairs(list) do
            if tonumber(item.id) ~= nextId and item.keybind == cleanKey then
                item.keybind = nil
            end
        end
    end

    local linkedSlot = tonumber(spec.linkedSlot)
    if linkedSlot and (linkedSlot < 1 or linkedSlot > MAX_BAR_SLOTS) then
        linkedSlot = nil
    end

    local savedSteps = {}
    for _, st in ipairs(steps) do
        savedSteps[#savedSteps + 1] = {
            kind = st.kind,
            spellID = st.spellID,
            itemID = st.itemID,
            equipSlot = st.equipSlot,
            actionId = st.actionId,
            name = st.name,
            normName = st.normName,
            icon = st.icon,
            bookSlot = st.bookSlot,
        }
    end

    local primaryDisp = savedSteps[1]
    local secondaryDisp = savedSteps[2]
    for _, st in ipairs(savedSteps) do
        if st.kind == "spell" and st ~= primaryDisp and primaryDisp.kind ~= "spell" then
            primaryDisp = st
            break
        end
    end
    for _, st in ipairs(savedSteps) do
        if st ~= primaryDisp then
            secondaryDisp = st
            break
        end
    end

    local entry = {
        id = nextId,
        steps = savedSteps,
        spellA = primaryDisp,
        spellB = secondaryDisp,
        mode = mode,
        smartWeight = (spec.smartWeight ~= false),
        modifierKey = spec.modifierKey or "shift",
        resetSec = tonumber(spec.resetSec) or 8,
        resetTarget = (spec.resetTarget ~= false),
        resetCombat = (spec.resetCombat ~= false),
        includeAutoAttack = (spec.includeAutoAttack == true),
        includePetAttack = (spec.includePetAttack == true),
        includeStopCasting = (spec.includeStopCasting == true),
        keybind = cleanKey,
        linkedSlot = linkedSlot,
        catalogId = spec.catalogId,
        enabled = (spec.enabled ~= false),
    }

    if targetIdx then
        list[targetIdx] = entry
    else
        list[#list + 1] = entry
    end

    ns:Emit("SKILL_COMBO_UPDATED")
    return true, entry
end

function SkillCombo:LinkComboToOfficialSlot(comboId, slotNum)
    if IsCombatLocked() then
        return false, "combat"
    end
    local targetId = tonumber(comboId)
    local sNum = tonumber(slotNum)
    if not targetId or not sNum or sNum < 1 or sNum > MAX_BAR_SLOTS then
        return false, "invalid"
    end
    local list = self:GetCombos()
    local targetItem = nil
    for _, item in ipairs(list) do
        if tonumber(item.id) == targetId then
            targetItem = item
            break
        end
    end
    if not targetItem then
        return false, "not_found"
    end

    -- Populate empty official slot with primary spell safely out of combat so Blizzard's bar displays it cleanly
    if not SafeHasAction(sNum) then
        local steps = self:GetComboSteps(targetItem)
        local visualSpell = nil
        for _, st in ipairs(steps) do
            if st.kind == "spell" then
                visualSpell = st
                break
            end
        end
        if not visualSpell then visualSpell = targetItem.spellA end
        if visualSpell and SafePickupSpellByData(visualSpell) then
            SafePlaceAction(sNum)
        end
        SafeClearCursor()
        self:RefreshActionSlotCache()
    end

    local slotBind = self:GetBindingForActionSlot(sNum)
    targetItem.linkedSlot = sNum
    if slotBind and slotBind ~= "" then
        local upKey = slotBind:upper()
        for _, item in ipairs(list) do
            if tonumber(item.id) ~= targetId and item.keybind == upKey then
                item.keybind = nil
            end
        end
        targetItem.keybind = upKey
    end

    ns:Emit("SKILL_COMBO_UPDATED")
    return true, slotBind, targetItem
end

local function ReadSpellTimingAndUsable(spellRec, now)
    if type(spellRec) ~= "table" then
        return 0, 0, 0, 0, true, false
    end
    local key = Safe.Number(spellRec.spellID)
    if not key or key <= 0 then
        key = (type(spellRec.name) == "string" and spellRec.name ~= "") and spellRec.name or nil
    end
    if not key then
        return 0, 0, 0, 0, true, false
    end

    local st, dur, en = 0, 0, true
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, key)
        if ok and type(info) == "table" then
            st = Safe.Number(info.startTime) or 0
            dur = Safe.Number(info.duration) or 0
            local enRaw = Safe.Value(info.isEnabled)
            en = (enRaw ~= false and enRaw ~= 0)
        end
    elseif GetSpellCooldown then
        local ok, s, d, e = pcall(GetSpellCooldown, key)
        if ok then
            st = Safe.Number(s) or 0
            dur = Safe.Number(d) or 0
            en = (Safe.Value(e) ~= 0)
        end
    end

    local usable, noMana = true, false
    if C_Spell and C_Spell.IsSpellUsable then
        local okU, u, m = pcall(C_Spell.IsSpellUsable, key)
        if okU then
            usable = (Safe.Value(u) ~= false)
            noMana = (Safe.Value(m) == true)
        end
    elseif IsUsableSpell then
        local okU, u, m = pcall(IsUsableSpell, key)
        if okU then
            usable = (Safe.Value(u) ~= false and Safe.Value(u) ~= 0)
            noMana = (Safe.Value(m) == true or Safe.Value(m) == 1)
        end
    end

    local realRem, gcdRem = 0, 0
    if en and st > 0 and dur > 0 then
        local left = (st + dur) - now
        if left > 0.05 then
            if dur > 1.65 then
                realRem = left
            else
                gcdRem = left
            end
        else
            st, dur = 0, 0
        end
    end
    return realRem, st, dur, gcdRem, usable, noMana
end

local function FillStepLiveTiming(norm, now, outInfo)
    local info = type(outInfo) == "table" and outInfo or {}
    if not norm then
        info.rem = 0
        info.st = 0
        info.dur = 0
        info.gcd = 0
        info.usable = true
        info.noMana = false
        info.isOffGcd = false
        info.kind = "spell"
        info.name = "?"
        info.icon = "Interface\\Icons\\INV_Misc_QuestionMark"
        info.step = nil
        return info
    end
    if norm.kind == "action" then
        info.rem = 0
        info.st = 0
        info.dur = 0
        info.gcd = 0
        info.usable = true
        info.noMana = false
        info.isOffGcd = true
        info.kind = "action"
        info.name = norm.name
        info.icon = norm.icon
        info.step = norm
        return info
    elseif norm.kind == "equip_slot" then
        local st, dur, en = 0, 0, true
        if GetInventoryItemCooldown then
            local ok, s, d, e = pcall(GetInventoryItemCooldown, "player", norm.equipSlot)
            if ok then
                st = Safe.Number(s) or 0
                dur = Safe.Number(d) or 0
                en = (Safe.Value(e) ~= 0 and Safe.Value(e) ~= false)
            end
        end
        local rem = 0
        if en and st > 0 and dur > 1.65 then
            local left = (st + dur) - now
            if left > 0.05 then rem = left else st, dur = 0, 0 end
        end
        info.rem = rem
        info.st = st
        info.dur = dur
        info.gcd = 0
        info.usable = true
        info.noMana = false
        info.isOffGcd = true
        info.kind = "equip_slot"
        info.name = norm.name
        info.icon = norm.icon
        info.step = norm
        return info
    elseif norm.kind == "item" then
        local st, dur, en = 0, 0, true
        local itemCdFn = (C_Container and C_Container.GetItemCooldown) or (C_Item and C_Item.GetItemCooldown) or _G.GetItemCooldown
        if norm.itemID and norm.itemID > 0 and type(itemCdFn) == "function" then
            local ok, s, d, e = pcall(itemCdFn, norm.itemID)
            if ok then
                st = Safe.Number(s) or 0
                dur = Safe.Number(d) or 0
                en = (Safe.Value(e) ~= 0 and Safe.Value(e) ~= false)
            end
        end
        local rem = 0
        if en and st > 0 and dur > 1.65 then
            local left = (st + dur) - now
            if left > 0.05 then rem = left else st, dur = 0, 0 end
        end
        local hasCount = true
        if norm.itemID and norm.itemID > 0 and C_Item and C_Item.GetItemCount then
            local cnt = Safe.Number(Safe.Call(C_Item.GetItemCount, norm.itemID)) or 0
            hasCount = (cnt > 0)
        end
        info.rem = rem
        info.st = st
        info.dur = dur
        info.gcd = 0
        info.usable = hasCount
        info.noMana = not hasCount
        info.isOffGcd = not IsBandageItemName(norm.name)
        info.kind = "item"
        info.name = norm.name
        info.icon = norm.icon
        info.step = norm
        return info
    end
    local rem, st, dur, gcd, usable, noMana = ReadSpellTimingAndUsable(norm, now)
    local rawMeta = InspectSpellTimingRaw(norm.spellID, norm.name)
    info.rem = rem
    info.st = st
    info.dur = dur
    info.gcd = gcd
    info.usable = usable
    info.noMana = noMana
    info.isOffGcd = (rawMeta and rawMeta.isOffGcd == true)
    info.kind = "spell"
    info.name = norm.name
    info.icon = norm.icon
    info.step = norm
    return info
end

function SkillCombo:InspectStepLiveTiming(step, now)
    local norm = NormalizeStepRecord(step)
    return FillStepLiveTiming(norm, now, nil)
end

local EMPTY_STEP_TIMING = { rem = 0, st = 0, dur = 0, gcd = 0, usable = true, noMana = false }

function SkillCombo:ReadComboCooldownStateInto(combo, outState, outSteps, stepSlotPool)
    local now = (GetTime and GetTime()) or 0
    local steps = self:FillComboSteps(combo, outSteps or {}, stepSlotPool)
    local stOut = type(outState) == "table" and outState or {}
    local stepsState = stOut.stepsState
    if type(stepsState) ~= "table" then
        stepsState = {}
        stOut.stepsState = stepsState
    end
    local statePool = stOut._stepInfoPool
    if type(statePool) ~= "table" then
        statePool = {}
        stOut._stepInfoPool = statePool
    end

    local readyCount, coolingCount = 0, 0
    local minRem, minSt, minDur = nil, 0, 0
    local nSteps = #steps
    for i = 1, nSteps do
        local slotTbl = statePool[i]
        if not slotTbl then
            slotTbl = {}
            statePool[i] = slotTbl
        end
        local info = FillStepLiveTiming(steps[i], now, slotTbl)
        stepsState[i] = info
        if info.rem > 0 then
            coolingCount = coolingCount + 1
            if not minRem or info.rem < minRem then
                minRem = info.rem
                minSt = info.st
                minDur = info.dur
            end
        else
            readyCount = readyCount + 1
        end
    end
    for k = nSteps + 1, #stepsState do
        stepsState[k] = nil
    end

    local s1 = stepsState[1] or EMPTY_STEP_TIMING
    local s2 = stepsState[2] or EMPTY_STEP_TIMING

    local status = "ALL_READY"
    if nSteps > 0 and readyCount == 0 then
        status = "ALL_CD"
    elseif coolingCount > 0 then
        status = "PARTIAL_CD"
    end

    stOut.status = status
    stOut.stepsState = stepsState
    stOut.readyCount = readyCount
    stOut.coolingCount = coolingCount
    stOut.totalSteps = nSteps
    stOut.minRem = minRem or 0
    stOut.minSt = minSt
    stOut.minDur = minDur
    stOut.remA = s1.rem; stOut.stA = s1.st; stOut.durA = s1.dur; stOut.gcdA = s1.gcd; stOut.usableA = s1.usable; stOut.noManaA = s1.noMana
    stOut.remB = s2.rem; stOut.stB = s2.st; stOut.durB = s2.dur; stOut.gcdB = s2.gcd; stOut.usableB = s2.usable; stOut.noManaB = s2.noMana
    return stOut, steps
end

function SkillCombo:GetComboCooldownState(combo)
    local now = (GetTime and GetTime()) or 0
    local steps = self:GetComboSteps(combo)
    local stepsState = {}
    local readyCount, coolingCount = 0, 0
    local minRem, minSt, minDur = nil, 0, 0

    for i, stRec in ipairs(steps) do
        local info = FillStepLiveTiming(stRec, now, nil)
        stepsState[i] = info
        if info.rem > 0 then
            coolingCount = coolingCount + 1
            if not minRem or info.rem < minRem then
                minRem = info.rem
                minSt = info.st
                minDur = info.dur
            end
        else
            readyCount = readyCount + 1
        end
    end

    local s1 = stepsState[1] or { rem = 0, st = 0, dur = 0, gcd = 0, usable = true, noMana = false }
    local s2 = stepsState[2] or { rem = 0, st = 0, dur = 0, gcd = 0, usable = true, noMana = false }

    local status = "ALL_READY"
    if #stepsState > 0 and readyCount == 0 then
        status = "ALL_CD"
    elseif coolingCount > 0 then
        status = "PARTIAL_CD"
    end

    return {
        status = status,
        stepsState = stepsState,
        readyCount = readyCount,
        coolingCount = coolingCount,
        totalSteps = #stepsState,
        minRem = minRem or 0,
        minSt = minSt,
        minDur = minDur,
        remA = s1.rem, stA = s1.st, durA = s1.dur, gcdA = s1.gcd, usableA = s1.usable, noManaA = s1.noMana,
        remB = s2.rem, stB = s2.st, durB = s2.dur, gcdB = s2.gcd, usableB = s2.usable, noManaB = s2.noMana,
    }
end

function SkillCombo:DeleteCombo(comboId)
    if IsCombatLocked() then
        return false, "combat"
    end
    local targetId = tonumber(comboId)
    if not targetId then return false end
    local list = self:GetCombos()
    for i = #list, 1, -1 do
        if tonumber(list[i].id) == targetId then
            table.remove(list, i)
            ns:Emit("SKILL_COMBO_UPDATED")
            return true
        end
    end
    return false
end

function SkillCombo:ToggleComboEnabled(comboId)
    if IsCombatLocked() then
        return false, "combat"
    end
    local targetId = tonumber(comboId)
    if not targetId then return false end
    local list = self:GetCombos()
    for _, item in ipairs(list) do
        if tonumber(item.id) == targetId then
            item.enabled = (item.enabled == false)
            ns:Emit("SKILL_COMBO_UPDATED")
            return true, item.enabled
        end
    end
    return false
end

function SkillCombo:SetComboKeybind(comboId, newKey)
    if IsCombatLocked() then
        return false, "combat"
    end
    local targetId = tonumber(comboId)
    if not targetId then return false end
    local cleanKey = Compat and Compat.Trim and Compat.Trim(tostring(newKey or "")) or tostring(newKey or "")
    cleanKey = (cleanKey ~= "") and cleanKey:upper() or nil
    local list = self:GetCombos()
    local targetItem = nil
    for _, item in ipairs(list) do
        if tonumber(item.id) == targetId then
            targetItem = item
        elseif cleanKey and item.keybind == cleanKey then
            item.keybind = nil
        end
    end
    if not targetItem then return false end
    targetItem.keybind = cleanKey
    targetItem.linkedSlot = nil
    ns:Emit("SKILL_COMBO_UPDATED")
    return true, targetItem
end

function SkillCombo:MoveCombo(comboId, delta)
    if IsCombatLocked() then
        return false, "combat"
    end
    local targetId = tonumber(comboId)
    if not targetId then return false end
    local list = self:GetCombos()
    for i = 1, #list do
        if tonumber(list[i].id) == targetId then
            local dest = i + (tonumber(delta) or 0)
            if dest >= 1 and dest <= #list and dest ~= i then
                local tmp = list[i]
                list[i] = list[dest]
                list[dest] = tmp
                ns:Emit("SKILL_COMBO_UPDATED")
                return true
            end
            return false
        end
    end
    return false
end

function SkillCombo:GetClassSuggestions()
    if #self.knownList == 0 then
        self:ScanSpellbook()
    end
    local classFile, className = self:GetPlayerClass()
    local rawCatalog = (classFile and CLASS_COMBO_CATALOG[classFile]) or {}
    local ready = {}
    local upcoming = {}

    local preferredRole = (ns.TalentGuide and ns.TalentGuide.GetPreferredComboRole and ns.TalentGuide:GetPreferredComboRole()) or nil

    for _, item in ipairs(rawCatalog) do
        local hitA = self:MatchSpellFromBook(item.a)
        local hitB = self:MatchSpellFromBook(item.b)
        local dispA = hitA or self:GetFallbackSpellDisplay(item.a)
        local dispB = hitB or self:GetFallbackSpellDisplay(item.b)
        local normA = dispA.normName or NormalizeSpellName(dispA.name)
        local normB = dispB.normName or NormalizeSpellName(dispB.name)
        local isSaved, savedRec = self:IsPairSaved(normA, normB)
        local roleMatch = (preferredRole ~= nil and (item.roleTag == preferredRole or item.roleTag == "ANY"))
        local row = {
            id = item.id,
            spellA = dispA,
            spellB = dispB,
            knownA = (hitA ~= nil),
            knownB = (hitB ~= nil),
            alreadySaved = (isSaved == true),
            savedRec = savedRec,
            defaultMode = item.defaultMode,
            defaultResetSec = item.defaultResetSec or 8,
            defaultMod = item.defaultMod or "shift",
            autoAttack = (item.autoAttack == true),
            petAttack = (item.petAttack == true),
            stopCasting = (item.stopCasting == true),
            titleKey = item.titleKey,
            whyKey = item.whyKey,
            foreverNoteKey = item.foreverNoteKey,
            sourceTag = item.sourceTag,
            roleTag = item.roleTag,
            roleMatch = roleMatch,
        }
        if hitA and hitB then
            ready[#ready + 1] = row
        else
            upcoming[#upcoming + 1] = row
        end
    end

    table.sort(ready, function(a, b)
        local sa = (a.alreadySaved == true)
        local sb = (b.alreadySaved == true)
        if sa ~= sb then
            return not sa
        end
        local ra = (a.roleMatch == true)
        local rb = (b.roleMatch == true)
        if ra ~= rb then
            return ra
        end
        return (a.titleKey or "") < (b.titleKey or "")
    end)

    table.sort(upcoming, function(a, b)
        local ra = (a.roleMatch == true)
        local rb = (b.roleMatch == true)
        if ra ~= rb then
            return ra
        end
        return (a.titleKey or "") < (b.titleKey or "")
    end)

    return ready, upcoming, classFile, className
end

function SkillCombo:IsSuggestionDismissed(suggestId)
    if not suggestId then return false end
    local sid = tostring(suggestId)
    local db = GetCharRoot()
    if db and type(db.skillComboDismissed) == "table" and db.skillComboDismissed[sid] == true then
        return true
    end
    local acct = (type(SocialCentralDB) == "table") and SocialCentralDB.accountTutorials or nil
    if type(acct) == "table" and type(acct.skillComboDismissed) == "table" and acct.skillComboDismissed[sid] == true then
        return true
    end
    return false
end

function SkillCombo:HasSuggestionAutoShown(suggestId)
    if not suggestId then return false end
    local sid = tostring(suggestId)
    local acct = (type(SocialCentralDB) == "table") and SocialCentralDB.accountTutorials or nil
    return (type(acct) == "table" and type(acct.skillComboShown) == "table" and acct.skillComboShown[sid] == true) and true or false
end

function SkillCombo:MarkSuggestionAutoShown(suggestId)
    if not suggestId or type(SocialCentralDB) ~= "table" then return end
    if type(SocialCentralDB.accountTutorials) ~= "table" then
        SocialCentralDB.accountTutorials = {}
    end
    if type(SocialCentralDB.accountTutorials.skillComboShown) ~= "table" then
        SocialCentralDB.accountTutorials.skillComboShown = {}
    end
    SocialCentralDB.accountTutorials.skillComboShown[tostring(suggestId)] = true
end

function SkillCombo:DismissSuggestion(suggestId)
    if not suggestId then return end
    local sid = tostring(suggestId)
    local db = GetCharRoot()
    db.skillComboDismissed[sid] = true
    if type(SocialCentralDB) == "table" then
        if type(SocialCentralDB.accountTutorials) ~= "table" then
            SocialCentralDB.accountTutorials = {}
        end
        if type(SocialCentralDB.accountTutorials.skillComboDismissed) ~= "table" then
            SocialCentralDB.accountTutorials.skillComboDismissed = {}
        end
        SocialCentralDB.accountTutorials.skillComboDismissed[sid] = true
    end
    ns:Emit("SKILL_COMBO_UPDATED")
end

function SkillCombo:GetSuggestionNoteKey(catalogId)
    if not catalogId then return nil end
    local classFile = self:GetPlayerClass()
    local rawCatalog = (classFile and CLASS_COMBO_CATALOG[classFile]) or {}
    for _, item in ipairs(rawCatalog) do
        if item.id == catalogId then
            return item.foreverNoteKey
        end
    end
    return nil
end

function SkillCombo:ResetDismissedSuggestions()
    local db = GetCharRoot()
    db.skillComboDismissed = {}
    ns:Emit("SKILL_COMBO_UPDATED")
end

function SkillCombo:IsModifierMatch()
    local s = GetSettings()
    local mod = (s and s.skillComboModifier) or "ALT"
    local alt = IsAltKeyDown and IsAltKeyDown() == true
    local ctrl = IsControlKeyDown and IsControlKeyDown() == true
    local shift = IsShiftKeyDown and IsShiftKeyDown() == true
    if mod == "CTRL" then
        return ctrl
    elseif mod == "ALT_SHIFT" then
        return alt and shift
    elseif mod == "CTRL_ALT" then
        return ctrl and alt
    end
    return alt
end

function SkillCombo:RefreshActionSlotCache()
    if IsCombatLocked() then return end
    local cache = {}
    for slot = 1, MAX_BAR_SLOTS do
        if SafeHasAction(slot) then
            local kind, id, subType = SafeGetActionInfo(slot)
            local resolved = ResolveSpellDisplayFromAction(kind, id, subType)
            if resolved then
                cache[slot] = resolved
            elseif kind then
                cache[slot] = { kind = kind, id = id, subType = subType }
            end
        end
    end
    self.slotCache = cache
end

function SkillCombo:SnapshotCursor()
    local nowMono = (GetTime and GetTime()) or 0
    if self.cursorSnap and self.cursorSnap.kind == "spell" then
        self._prevCursorSnap = self.cursorSnap
        self._prevCursorAt = nowMono
    end

    local kind, a, b, c = SafeGetCursorInfo()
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
        local name = sid and SafeSpellName(sid) or nil
        if (not name or name == "") and bookSlot and C_SpellBook and C_SpellBook.GetSpellBookItemName then
            local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
            name = Safe.String(Safe.Call(C_SpellBook.GetSpellBookItemName, bookSlot, bank))
        end
        if name and name ~= "" then
            local norm = NormalizeSpellName(name)
            local prevSource = (self.cursorSnap and self.cursorSnap.normName == norm) and self.cursorSnap.sourceSlot or nil
            if not prevSource and self._lastVacatedSlot and (nowMono - (self._lastVacatedSlot.at or 0)) <= 0.35 then
                local vacated = self._lastVacatedSlot
                if vacated.prev and vacated.prev.normName == norm then
                    prevSource = vacated.slot
                end
            end
            self.cursorSnap = {
                kind = "spell",
                spellID = sid or 0,
                bookSlot = bookSlot,
                name = name,
                normName = norm,
                icon = SafeSpellIcon(sid, name),
                sourceSlot = prevSource,
                capturedAt = nowMono,
            }
            return
        end
    elseif kind == "item" and a then
        local resolved = ResolveSpellDisplayFromAction("item", a, b)
        if resolved then
            resolved.capturedAt = nowMono
            self.cursorSnap = resolved
            return
        end
    elseif kind == "macro" and a then
        local resolved = ResolveSpellDisplayFromAction("macro", a, b)
        if resolved then
            resolved.capturedAt = nowMono
            self.cursorSnap = resolved
            return
        end
    end
    if not kind then
        self.cursorSnap = nil
    end
end

function SkillCombo:CancelCursorKeepingSource()
    if IsCombatLocked() then return end
    local snap = self.cursorSnap
    local src = snap and tonumber(snap.sourceSlot)
    if src and src >= 1 and src <= MAX_BAR_SLOTS and not SafeHasAction(src) then
        local curKind = SafeGetCursorInfo()
        if curKind then
            SafePlaceAction(src)
        end
    end
    SafeClearCursor()
    self.cursorSnap = nil
end

function SkillCombo:RestoreSlotAfterDrop(targetSlot, oldAction, sourceSlot, droppedSpell)
    if IsCombatLocked() then return end
    self._restoringSlots = true
    -- PlaceAction swaps the cursor back into targetSlot, restoring whatever Blizzard moved to the cursor
    local curKind = SafeGetCursorInfo()
    if curKind then
        SafePlaceAction(targetSlot)
    elseif oldAction and oldAction.kind == "spell" then
        if SafePickupSpellByData(oldAction) then
            SafePlaceAction(targetSlot)
        end
    end
    if sourceSlot and sourceSlot ~= targetSlot then
        local nowAtSource = SafeHasAction(sourceSlot)
        if not nowAtSource then
            local afterKind = SafeGetCursorInfo()
            if afterKind then
                SafePlaceAction(sourceSlot)
            elseif droppedSpell and droppedSpell.kind == "spell" and SafePickupSpellByData(droppedSpell) then
                SafePlaceAction(sourceSlot)
            end
        end
    end
    SafeClearCursor()
    self.cursorSnap = nil
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, function()
            SkillCombo._restoringSlots = false
            SkillCombo:RefreshActionSlotCache()
        end)
    else
        self._restoringSlots = false
        self:RefreshActionSlotCache()
    end
end

function SkillCombo:TryHandleLockedBarDrop(targetSlot)
    local s = GetSettings()
    if s and (s.skillComboEnabled == false or s.skillComboDragDropEnabled == false) then
        return false
    end
    if IsCombatLocked() or self._restoringSlots then
        return false
    end
    local nowMono = (GetTime and GetTime()) or 0
    if (nowMono - (self._lastDropHandledAt or 0)) < 0.25 then
        return false
    end
    if not self:IsModifierMatch() then
        return false
    end
    local dropSpell = self.cursorSnap
    if not (dropSpell and dropSpell.kind == "spell" and dropSpell.name and dropSpell.name ~= "") then
        self:SnapshotCursor()
        dropSpell = self.cursorSnap
    end
    if not (dropSpell and dropSpell.kind == "spell" and dropSpell.name and dropSpell.name ~= "") then
        if self._prevCursorSnap and (nowMono - (self._prevCursorAt or 0)) <= 0.6 then
            dropSpell = self._prevCursorSnap
        end
    end
    if not (dropSpell and dropSpell.kind == "spell" and dropSpell.name and dropSpell.name ~= "") then
        return false
    end
    local slotNum = tonumber(targetSlot)
    if not slotNum or slotNum < 1 or slotNum > MAX_BAR_SLOTS then
        return false
    end
    local prevSlot = self.slotCache[slotNum]
    if not (prevSlot and prevSlot.name and prevSlot.name ~= "") then
        return false
    end
    if NormalizeSpellName(prevSlot.name) == NormalizeSpellName(dropSpell.name) then
        return false
    end

    self._lastDropHandledAt = nowMono
    SafeClearCursor()
    self.cursorSnap = nil
    ns:Emit("SKILL_COMBO_DROP_DETECTED", {
        spellA = dropSpell,
        spellB = prevSlot,
        targetSlot = slotNum,
        suggestedKeybind = self:GetBindingForActionSlot(slotNum),
    })
    return true
end

function SkillCombo:HandleActionSlotChanged(slot)
    if self._restoringSlots or IsCombatLocked() then
        return
    end
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local slotNum = tonumber(slot)
    if not slotNum or slotNum < 1 or slotNum > MAX_BAR_SLOTS then
        return
    end

    local s = GetSettings()
    local prevSlot = self.slotCache[slotNum]
    local hasNow = SafeHasAction(slotNum)
    local nowMono = (GetTime and GetTime()) or 0

    -- Track pickup origin when dragging off an unlocked bar slot (even if ACTIONBAR_SLOT_CHANGED fires before CURSOR_CHANGED)
    if not hasNow and prevSlot then
        self._lastVacatedSlot = { slot = slotNum, prev = prevSlot, at = nowMono }
        if self.cursorSnap and not self.cursorSnap.sourceSlot then
            if prevSlot.normName and self.cursorSnap.normName == prevSlot.normName then
                self.cursorSnap.sourceSlot = slotNum
            end
        end
    end

    local candDrop = (self.cursorSnap and self.cursorSnap.kind == "spell") and self.cursorSnap or nil
    if (not candDrop or (prevSlot and candDrop.normName == NormalizeSpellName(prevSlot.name)))
        and self._prevCursorSnap and (nowMono - (self._prevCursorAt or 0)) <= 0.6
    then
        candDrop = self._prevCursorSnap
    end

    if s and s.skillComboEnabled ~= false and s.skillComboDragDropEnabled ~= false
        and self:IsModifierMatch() and candDrop and candDrop.kind == "spell"
        and prevSlot and prevSlot.name and prevSlot.name ~= ""
    then
        local kind, id, subType = SafeGetActionInfo(slotNum)
        local nowAction = ResolveSpellDisplayFromAction(kind, id, subType)
        if nowAction and nowAction.normName == candDrop.normName and nowAction.normName ~= NormalizeSpellName(prevSlot.name) then
            local srcSlot = candDrop.sourceSlot
            if not srcSlot and self._lastVacatedSlot and (nowMono - (self._lastVacatedSlot.at or 0)) <= 0.6 then
                if self._lastVacatedSlot.prev and self._lastVacatedSlot.prev.normName == candDrop.normName then
                    srcSlot = self._lastVacatedSlot.slot
                end
            end
            self._lastDropHandledAt = nowMono
            self._prevCursorSnap = nil
            self._lastVacatedSlot = nil
            self:RestoreSlotAfterDrop(slotNum, prevSlot, srcSlot, candDrop)
            ns:Emit("SKILL_COMBO_DROP_DETECTED", {
                spellA = candDrop,
                spellB = prevSlot,
                targetSlot = slotNum,
                suggestedKeybind = self:GetBindingForActionSlot(slotNum),
            })
            return
        end
    end

    if hasNow then
        local kind, id, subType = SafeGetActionInfo(slotNum)
        local resolved = ResolveSpellDisplayFromAction(kind, id, subType)
        if resolved then
            self.slotCache[slotNum] = resolved
        elseif kind then
            self.slotCache[slotNum] = { kind = kind, id = id, subType = subType }
        end
    else
        self.slotCache[slotNum] = nil
    end
end

function SkillCombo:CheckForNewlyLearnedSuggestions()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local s = GetSettings()
    if s and (s.skillComboEnabled == false or s.skillComboAutoSuggest == false) then
        return
    end
    self:ScanSpellbook()
    if #self.knownList == 0 then
        return
    end
    if self._baselineKnown == nil or not next(self._baselineKnown) then
        self._baselineKnown = {}
        for norm in pairs(self.knownByNorm) do
            self._baselineKnown[norm] = true
        end
        return
    end

    local newlyLearned = {}
    for norm, rec in pairs(self.knownByNorm) do
        if not self._baselineKnown[norm] then
            self._baselineKnown[norm] = true
            newlyLearned[norm] = rec
        end
    end
    if not next(newlyLearned) then
        return
    end

    local db = GetCharRoot()
    local dismissed = db.skillComboDismissed or {}
    local ready = self:GetClassSuggestions()
    for _, sug in ipairs(ready) do
        if not sug.alreadySaved
            and not dismissed[sug.id]
            and not self:IsSuggestionDismissed(sug.id)
            and not self:HasSuggestionAutoShown(sug.id)
            and sug.spellA and sug.spellB
        then
            local nA = NormalizeSpellName(sug.spellA.name)
            local nB = NormalizeSpellName(sug.spellB.name)
            if newlyLearned[nA] or newlyLearned[nB] then
                self._pendingAutoSuggest = {
                    suggestion = sug,
                    learnedName = (newlyLearned[nA] and sug.spellA.name) or sug.spellB.name,
                }
                ns:Emit("SKILL_COMBO_NEW_SUGGESTION", self._pendingAutoSuggest)
                return
            end
        end
    end
end

function SkillCombo:ConsumePendingAutoSuggest()
    local item = self._pendingAutoSuggest
    self._pendingAutoSuggest = nil
    return item
end

function SkillCombo:Init()
    if self.initialized then
        return
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("skillcombo") then
        self.initialized = true
        return
    end
    self.initialized = true

    self:GetPlayerClass()
    self:ScanSpellbook()
    if #self.knownList > 0 then
        self._baselineKnown = {}
        for norm in pairs(self.knownByNorm) do
            self._baselineKnown[norm] = true
        end
    else
        self._baselineKnown = nil
    end
    self:RefreshActionSlotCache()

    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        SkillCombo:GetPlayerClass()
        SkillCombo:ScanSpellbook()
        if (SkillCombo._baselineKnown == nil or not next(SkillCombo._baselineKnown)) and #SkillCombo.knownList > 0 then
            SkillCombo._baselineKnown = {}
            for norm in pairs(SkillCombo.knownByNorm) do
                SkillCombo._baselineKnown[norm] = true
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.4, function()
                if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                    or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
                then
                    return
                end
                SkillCombo:ScanSpellbook()
                if (SkillCombo._baselineKnown == nil or not next(SkillCombo._baselineKnown)) and #SkillCombo.knownList > 0 then
                    SkillCombo._baselineKnown = {}
                    for norm in pairs(SkillCombo.knownByNorm) do
                        SkillCombo._baselineKnown[norm] = true
                    end
                end
                SkillCombo:RefreshActionSlotCache()
            end)
        else
            SkillCombo:RefreshActionSlotCache()
        end
    end)

    ns.RegisterEvent(self, "CURSOR_CHANGED", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        SkillCombo:SnapshotCursor()
    end)

    ns.RegisterEvent(self, "ACTIONBAR_SLOT_CHANGED", function(_, _, slot)
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        SkillCombo:HandleActionSlotChanged(slot)
    end)

    ns.RegisterEvent(self, "ACTIONBAR_PAGE_CHANGED", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                SkillCombo:RefreshActionSlotCache()
                ns:Emit("SKILL_COMBO_SLOTS_REFRESHED")
            end)
        else
            SkillCombo:RefreshActionSlotCache()
            ns:Emit("SKILL_COMBO_SLOTS_REFRESHED")
        end
    end)

    ns.RegisterEvent(self, "UPDATE_BONUS_ACTIONBAR", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, function()
                if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
                SkillCombo:RefreshActionSlotCache()
                ns:Emit("SKILL_COMBO_SLOTS_REFRESHED")
            end)
        else
            SkillCombo:RefreshActionSlotCache()
            ns:Emit("SKILL_COMBO_SLOTS_REFRESHED")
        end
    end)

    ns.RegisterEvent(self, "TRAINER_SHOW", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        SkillCombo._trainerOpen = true
        SkillCombo._trainerPendingSuggest = false
    end)

    ns.RegisterEvent(self, "TRAINER_CLOSED", function()
        if not SkillCombo._trainerOpen then return end
        SkillCombo._trainerOpen = false
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            SkillCombo._trainerPendingSuggest = false
            return
        end
        if SkillCombo._trainerPendingSuggest then
            SkillCombo._trainerPendingSuggest = false
            if C_Timer and C_Timer.After then
                C_Timer.After(0.45, function()
                    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                        or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
                    then
                        return
                    end
                    SkillCombo:CheckForNewlyLearnedSuggestions()
                end)
            else
                SkillCombo:CheckForNewlyLearnedSuggestions()
            end
        end
    end)

    local function OnSpellLearned()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        if SkillCombo._trainerOpen then
            SkillCombo._trainerPendingSuggest = true
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.35, function()
                if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                    or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
                then
                    return
                end
                SkillCombo:CheckForNewlyLearnedSuggestions()
            end)
        else
            SkillCombo:CheckForNewlyLearnedSuggestions()
        end
    end

    ns.RegisterEvent(self, "LEARNED_SPELL_IN_SKILL_LINE", OnSpellLearned)
    ns.RegisterEvent(self, "LEARNED_SPELL_IN_TAB", OnSpellLearned)
    ns.RegisterEvent(self, "SPELLS_CHANGED", function()
        if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
            or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
        then
            return
        end
        if SkillCombo._trainerOpen then
            SkillCombo._trainerPendingSuggest = true
            return
        end
        if not SkillCombo._spellsDebounce then
            SkillCombo._spellsDebounce = true
            if C_Timer and C_Timer.After then
                C_Timer.After(0.45, function()
                    SkillCombo._spellsDebounce = false
                    if (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled())
                        or (ns.db and ns.db.settings and ns.db.settings.skillComboEnabled == false)
                    then
                        return
                    end
                    SkillCombo:CheckForNewlyLearnedSuggestions()
                end)
            else
                SkillCombo._spellsDebounce = false
                SkillCombo:CheckForNewlyLearnedSuggestions()
            end
        end
    end)
end

function SkillCombo:TrimRuntimeCaches(hardTrim)
    local cache = self._spellMetaCache
    if type(cache) ~= "table" then return end
    local lim = hardTrim and 1 or 80
    local c = 0
    for _ in pairs(cache) do
        c = c + 1
        if c >= lim then
            self._spellMetaCache = {}
            break
        end
    end
end
