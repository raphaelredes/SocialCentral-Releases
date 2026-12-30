local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Compat = ns.Compat
local Safe = ns.Safe

-- Group Loot & Split-Piece Tracker UI for SocialCentral (WoW: Forever 16001).
-- Hosts both a compact fixed HUD (always readable during groups/dungeons, never closed by ESC)
-- and an expandable full view with search, player summary, split alerts & Chromie intro dialog.
local LootTrackerUI = {
    initialized = false,
    frame = nil,
    viewMode = "items",       -- "items" | "players"
    filterMode = "important", -- "important" | "all"
    searchQuery = "",
    playerFilterLk = nil,
    playerFilterName = nil,
    _needsScrollReset = false,
}
ns.LootTrackerUI = LootTrackerUI
table.insert(ns.modules, LootTrackerUI)

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_TRACKER = "Interface\\Icons\\INV_Misc_Bag_10_Blue"
local ICON_LOCKED = "Interface\\AddOns\\SocialCentral\\Media\\lock-closed"
local ICON_UNLOCKED = "Interface\\AddOns\\SocialCentral\\Media\\lock-open"
local ICON_SETTINGS = "Interface\\Buttons\\UI-OptionsButton"
local ICON_CLEAR = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local ICON_ARROW_UP = "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up"
local ICON_ARROW_DOWN = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"
local ICON_DEFAULT = "Interface\\Icons\\INV_Misc_QuestionMark"

local COMPACT_DEFAULT_W = 344
local COMPACT_MAX_AUTO_ROWS = 6
local FULL_DEFAULT_W = 468
local FULL_DEFAULT_H = 440

local QUALITY_COLORS = {
    [0] = "|cff9d9d9d",
    [1] = "|cffffffff",
    [2] = "|cff1eff00",
    [3] = "|cff0070dd",
    [4] = "|cffa335ee",
    [5] = "|cffff8000",
    [6] = "|cffe6cc80",
}

local function GetTheme()
    return ns.Theme
end

local function QualityHex(q)
    return QUALITY_COLORS[tonumber(q) or 1] or "|cffffffff"
end

local function GetActiveBodyFontSize()
    local Theme = GetTheme()
    if Theme and Theme.GetRoleFontSize then
        return tonumber(Theme:GetRoleFontSize("body")) or 13
    end
    return 13
end

local function GetFontObjectSafe(role)
    local Theme = GetTheme()
    if Theme and Theme.GetFontObject then
        return Theme:GetFontObject(role or "body")
    end
    if role == "title" or role == "header" then
        return "GameFontNormal"
    elseif role == "caption" or role == "meta" or role == "tiny" then
        return "GameFontHighlightSmall"
    end
    return "GameFontHighlightSmall"
end

local function IsFixedHudSettingOn()
    local s = ns.db and ns.db.settings
    return (not s) or (s.lootTrackerFixedHud ~= false)
end

local function SetTrackerSettingBoth(key, val)
    if ns.db and ns.db.settings then
        ns.db.settings[key] = val
    end
    if SocialCentralDB and SocialCentralDB.settings then
        SocialCentralDB.settings[key] = val
    end
end

local function FormatClockTime(ts)
    if not ts or ts <= 0 then return "" end
    local ok, str = pcall(date, "%H:%M", ts)
    if ok and type(str) == "string" then
        return str
    end
    return ""
end

local function SourceBadgeText(rec)
    if not rec then return "" end
    local src = rec.source or "LOOT"
    if src == "TRADE" then
        return "|cff60a5fa" .. L["Trade"] .. "|r"
    elseif src == "CREATED" then
        return "|cff4ade80" .. L["Combined"] .. "|r"
    elseif src == "BAG" then
        return "|cff9da7b5" .. L["In Bag"] .. "|r"
    elseif src == "MASTER" then
        return "|cffffd24d" .. L["Master Loot"] .. "|r"
    elseif src == "WON" then
        local c = rec.rollChoice
        if c == "NEED" then return "|cff4ade80" .. L["Roll: Need"] .. "|r"
        elseif c == "GREED" then return "|cffffd24d" .. L["Roll: Greed"] .. "|r"
        elseif c == "DE" then return "|cffc084fc" .. L["Roll: DE"] .. "|r" end
        return "|cffffea70" .. L["Roll Won"] .. "|r"
    end
    if rec.isSpecial then
        return "|cffffb833" .. L["Key/Piece"] .. "|r"
    elseif rec.isQuest then
        return "|cffffea70" .. L["Quest Item"] .. "|r"
    elseif rec.isRecipe then
        return "|cff60a5fa" .. L["Recipe"] .. "|r"
    end
    return "|cff9da7b5" .. L["Loot"] .. "|r"
end

local function ApplyDefaultWindowPlacement(win)
    if not (win and UIParent) then return end
    win:ClearAllPoints()
    win:SetPoint("TOP", UIParent, "TOP", 260, -140)
end

local function ShowItemTooltipSafe(owner, itemLink, itemID, itemRec)
    if not (owner and GameTooltip) then return end
    local ref = (itemLink and itemLink ~= "" and itemLink) or (itemID and ("item:" .. tostring(itemID)))
    if not ref then return end
    local Theme = GetTheme()
    local tipAnchor = (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(owner, "horizontal") or "ANCHOR_RIGHT"
    GameTooltip:SetOwner(owner, tipAnchor)
    GameTooltip:ClearLines()
    pcall(GameTooltip.SetHyperlink, GameTooltip, ref)
    if type(itemRec) == "table" then
        local clsHex = (itemRec.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(itemRec.holderClass)) or "|cffe2e8f0"
        local meTag = itemRec.isSelf and (" |cffffea70(" .. L["You"] .. ")|r") or ""
        local timeTxt = FormatClockTime(itemRec.ts)
        local rightBits = {}
        local srcStr = SourceBadgeText(itemRec)
        if srcStr ~= "" then rightBits[#rightBits + 1] = srcStr end
        if timeTxt ~= "" then rightBits[#rightBits + 1] = "|cff8b949e" .. timeTxt .. "|r" end
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(
            "|cff9da7b5" .. L["Held by:"] .. "|r " .. clsHex .. tostring(itemRec.holderName or "?") .. "|r" .. meTag,
            table.concat(rightBits, " · "),
            1, 1, 1, 0.85, 0.90, 0.96
        )
        if itemRec.keyNote and itemRec.keyNote ~= "" then
            local zPre = (itemRec.keyZone and itemRec.keyZone ~= "") and (tostring(itemRec.keyZone) .. ": ") or ""
            GameTooltip:AddLine("|cffffb833" .. zPre .. tostring(itemRec.keyNote) .. "|r", 1.0, 0.78, 0.32, true)
        end
        if itemRec.bossName and itemRec.bossName ~= "" then
            GameTooltip:AddLine("|cff9da7b5" .. tostring(itemRec.bossName) .. "|r", 0.72, 0.78, 0.86)
        end
        GameTooltip:AddLine("|cff6ec1e4" .. L["Shift+Click to link · Right-click for actions"] .. "|r", 0.43, 0.76, 0.89, true)
    end
    GameTooltip:Show()
end

local function HideTooltipSafe()
    if GameTooltip then
        GameTooltip:Hide()
    end
end

local function HandleItemModifiedClick(itemLink)
    if not itemLink or itemLink == "" then return false end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
        ChatEdit_InsertLink(itemLink)
        return true
    elseif IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
        ChatEdit_InsertLink(itemLink)
        return true
    elseif IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then
        DressUpItemLink(itemLink)
        return true
    elseif IsControlKeyDown and IsControlKeyDown() and DressUpItemLink then
        DressUpItemLink(itemLink)
        return true
    end
    return false
end

local function WhisperPlayer(holderName)
    if not holderName or holderName == "" or holderName == "?" then return end
    if ns.Chat and ns.Chat.OpenPreferredConversation then
        ns.Chat:OpenPreferredConversation({
            targetName = holderName,
            focusInput = true,
        })
    elseif ChatFrameUtil and ChatFrameUtil.SendTell then
        pcall(ChatFrameUtil.SendTell, holderName)
    elseif ChatFrame_SendTell then
        pcall(ChatFrame_SendTell, holderName)
    end
end

local function OpenItemRowContextMenu(owner, rec)
    if not (rec and MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        LootTrackerUI._ownHeaderMenuOpen = true
        LootTrackerUI:WakeIdleFade()
        if root and root.AddMenuClosedCallback then
            root:AddMenuClosedCallback(function()
                LootTrackerUI._ownHeaderMenuOpen = false
                LootTrackerUI:WakeIdleFade()
            end)
        end
        root:CreateTitle(tostring(rec.itemName or "?"))
        if not rec.isSelf and rec.holderName and rec.holderName ~= "" and rec.holderName ~= "?" then
            root:CreateButton(string.format(L["Whisper %s"], rec.holderName), function()
                WhisperPlayer(rec.holderName)
            end)
        end
        if rec.holderLk and rec.holderLk ~= "" then
            if LootTrackerUI.playerFilterLk == rec.holderLk then
                root:CreateButton(L["Show All Players"], function()
                    LootTrackerUI.playerFilterLk = nil
                    LootTrackerUI.playerFilterName = nil
                    LootTrackerUI._needsScrollReset = true
                    LootTrackerUI:Refresh()
                end)
            else
                root:CreateButton(string.format(L["Filter drops held by %s"], tostring(rec.holderName or "?")), function()
                    LootTrackerUI.viewMode = "items"
                    LootTrackerUI.playerFilterLk = rec.holderLk
                    LootTrackerUI.playerFilterName = rec.holderName
                    LootTrackerUI._needsScrollReset = true
                    LootTrackerUI:Refresh()
                end)
            end
        end
        if rec.itemLink and rec.itemLink ~= "" then
            root:CreateButton(L["Link Item in Chat"], function()
                if ns.LootTracker and ns.LootTracker.OpenChatDraft then
                    ns.LootTracker:OpenChatDraft((Compat and Compat.IsInGroup and Compat.IsInGroup() and "/p " or "") .. rec.itemLink .. " -> " .. tostring(rec.holderName or "?"))
                end
            end)
        end
    end)
end

local function OpenHeaderContextMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        LootTrackerUI._ownHeaderMenuOpen = true
        LootTrackerUI:WakeIdleFade()
        if root and root.AddMenuClosedCallback then
            root:AddMenuClosedCallback(function()
                LootTrackerUI._ownHeaderMenuOpen = false
                LootTrackerUI:WakeIdleFade()
            end)
        end
        local isCollapsed = LootTrackerUI:IsCollapsed()
        local isCompact = LootTrackerUI:IsCompactMode()
        root:CreateTitle(L["Group Loot Tracker"])
        root:CreateButton(isCollapsed and L["Expand Who Has What"] or L["Collapse to Mini-Bar"], function()
            LootTrackerUI:ToggleCollapsed()
        end)
        root:CreateButton(isCompact and L["Expand to Full Window"] or L["Shrink to Compact Mini-Window"], function()
            LootTrackerUI:ToggleCompactMode()
        end)
        if root.CreateCheckbox then
            root:CreateCheckbox(L["Keep mini-window fixed on screen (never closes on ESC)"], function()
                return IsFixedHudSettingOn()
            end, function()
                local nextVal = not IsFixedHudSettingOn()
                SetTrackerSettingBoth("lootTrackerFixedHud", nextVal)
                if ns.Emit then
                    ns:Emit("SETTINGS_UPDATED")
                    ns:Emit("LOOT_TRACKER_UPDATED")
                end
                LootTrackerUI:Refresh()
            end)
            root:CreateCheckbox(L["Lock / Unlock Window"], function()
                return ns.db and ns.db.settings and ns.db.settings.lootTrackerWindowLock == true
            end, function()
                local nextLock = not (ns.db and ns.db.settings and ns.db.settings.lootTrackerWindowLock == true)
                SetTrackerSettingBoth("lootTrackerWindowLock", nextLock)
                if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                LootTrackerUI:Refresh()
            end)
            root:CreateCheckbox(L["Fade when idle"], function()
                return (not ns.db) or (not ns.db.settings) or (ns.db.settings.lootTrackerIdleFade ~= false)
            end, function()
                local nextFade = not ((not ns.db) or (not ns.db.settings) or (ns.db.settings.lootTrackerIdleFade ~= false))
                SetTrackerSettingBoth("lootTrackerIdleFade", nextFade)
                LootTrackerUI:WakeIdleFade()
                if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
            end)
        end
        root:CreateDivider()
        if root.CreateRadio then
            root:CreateRadio(L["By Item"], function()
                return LootTrackerUI.viewMode ~= "players"
            end, function()
                LootTrackerUI.viewMode = "items"
                LootTrackerUI._needsScrollReset = true
                LootTrackerUI:Refresh()
            end)
            root:CreateRadio(L["By Player"], function()
                return LootTrackerUI.viewMode == "players"
            end, function()
                LootTrackerUI.viewMode = "players"
                LootTrackerUI._needsScrollReset = true
                LootTrackerUI:Refresh()
            end)
        end
        if ns.LootRollUI and ns.LootRollUI.OpenResultsWindow then
            root:CreateDivider()
            root:CreateButton(L["Open Roll Results (Dice)"], function()
                ns.LootRollUI:OpenResultsWindow()
            end)
        end
        root:CreateDivider()
        if isCompact and ns.db and ns.db.settings and (ns.db.settings.lootTrackerCompactH ~= nil or ns.db.settings.lootTrackerCompactW ~= nil) then
            root:CreateButton(L["Reset Compact Size"], function()
                SetTrackerSettingBoth("lootTrackerCompactW", nil)
                SetTrackerSettingBoth("lootTrackerCompactH", nil)
                LootTrackerUI:Refresh()
            end)
        end
        root:CreateButton(L["Clear Group Loot List"], function()
            if ns.UI and ns.UI.OpenConfirmModal then
                ns.UI:OpenConfirmModal({
                    title = L["Clear Group Loot List"],
                    message = L["Clear all recorded pickups and split-piece tracking for the current group session?"],
                    confirmText = L["Clear"],
                    confirmVariant = "danger",
                    onConfirm = function()
                        if ns.LootTracker and ns.LootTracker.ClearSession then
                            ns.LootTracker:ClearSession()
                        end
                    end,
                })
            elseif ns.LootTracker and ns.LootTracker.ClearSession then
                ns.LootTracker:ClearSession()
            end
        end)
        root:CreateButton(L["Group Loot Tracker Settings"], function()
            if ns.Settings and ns.Settings.Open then
                ns.Settings:Open("general", "loottracker")
            end
        end)
    end)
end

local function SyncSpecialFramesRegistration(isFixed)
    if type(UISpecialFrames) ~= "table" then return end
    local frameName = "SocialCentralLootTrackerFrame"
    local foundIdx = nil
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == frameName then
            foundIdx = i
            if isFixed then
                table.remove(UISpecialFrames, i)
            end
        end
    end
    if not isFixed and not foundIdx then
        table.insert(UISpecialFrames, frameName)
    end
end

local function SyncLockVisual(f)
    if not (f and f.lockBtn and f.lockBtn._ico) then return end
    local locked = ns.db and ns.db.settings and ns.db.settings.lootTrackerWindowLock == true
    f._scLocked = locked and true or false
    f.lockBtn._ico:SetTexture(locked and ICON_LOCKED or ICON_UNLOCKED)
    if locked then
        f.lockBtn._ico:SetVertexColor(1.0, 0.80, 0.25)
    else
        f.lockBtn._ico:SetVertexColor(0.82, 0.88, 0.96)
    end
end

local function GetTargetWindowWidth()
    local compact = LootTrackerUI:IsCompactMode()
    local s = ns.db and ns.db.settings
    if compact then
        local w = (s and tonumber(s.lootTrackerCompactW)) or COMPACT_DEFAULT_W
        return math.max(300, math.min(560, math.floor(w)))
    end
    local w = (s and tonumber(s.lootTrackerFullW)) or FULL_DEFAULT_W
    return math.max(400, math.min(720, math.floor(w)))
end

local function ApplyModeChromeAndLayer(f)
    if not f then return end
    local collapsed = LootTrackerUI:IsCollapsed()
    local compact = LootTrackerUI:IsCompactMode()
    local isFixed = collapsed or compact or IsFixedHudSettingOn()
    SyncSpecialFramesRegistration(isFixed)

    if f.SetResizable then
        pcall(f.SetResizable, f, not collapsed)
    end
    if collapsed then
        local barW = GetTargetWindowWidth()
        local barH = compact and 32 or 36
        f:SetFrameStrata(compact and "MEDIUM" or "DIALOG")
        f:SetFrameLevel(compact and 110 or 340)
        if f.SetToplevel then
            f:SetToplevel(not compact)
        end
        if f.SetResizeBounds then
            f:SetResizeBounds(barW, barH, barW, barH)
        elseif f.SetMinResize and f.SetMaxResize then
            f:SetMinResize(barW, barH)
            f:SetMaxResize(barW, barH)
        end
    elseif compact then
        f:SetFrameStrata("MEDIUM")
        f:SetFrameLevel(110)
        if f.SetToplevel then
            f:SetToplevel(false)
        end
        if f.SetResizeBounds then
            f:SetResizeBounds(300, 128, 560, 540)
        elseif f.SetMinResize and f.SetMaxResize then
            f:SetMinResize(300, 128)
            f:SetMaxResize(560, 540)
        end
    else
        f:SetFrameStrata("DIALOG")
        f:SetFrameLevel(340)
        if f.SetToplevel then
            f:SetToplevel(true)
        end
        if f.SetResizeBounds then
            f:SetResizeBounds(400, 300, 720, 720)
        elseif f.SetMinResize and f.SetMaxResize then
            f:SetMinResize(400, 300)
            f:SetMaxResize(720, 720)
        end
    end

    if f.SetClampedToScreen then
        f:SetClampedToScreen(true)
    end
    if f.SetUserPlaced then
        f:SetUserPlaced(false)
    end
    f:EnableMouse(true)

    local Theme = GetTheme()
    local pal = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(f, "window", pal)
    end
    if f._solidOpaqueBg then
        local wBg = (pal and pal.windowBg) or { 0.08, 0.08, 0.09 }
        f._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        f._solidOpaqueBg:Show()
    end

    local baseLvl = f:GetFrameLevel() or 110
    if f.header and f.header.SetFrameLevel then
        f.header:SetFrameLevel(baseLvl + 6)
    end
    if f.closeBtn and f.closeBtn.SetFrameLevel then
        f.closeBtn:SetFrameLevel(baseLvl + 14)
    end
    if f.resizeGrip and f.resizeGrip.SetFrameLevel then
        f.resizeGrip:SetFrameLevel(baseLvl + 25)
    end
end

local function SyncModeHeaderControls(f)
    if not f then return end
    local collapsed = LootTrackerUI:IsCollapsed()
    local compact = LootTrackerUI:IsCompactMode()
    local Theme = GetTheme()
    local hdrH = compact and 28 or 32
    local btnW, btnH = compact and 20 or 22, compact and 19 or 20

    if f.header then
        f.header:SetHeight(hdrH)
        if f.header._div then
            f.header._div:SetShown(not collapsed)
        end
    end
    if f.hIco then
        local icoSz = compact and 17 or 20
        f.hIco:SetSize(icoSz, icoSz)
    end
    if f.closeBtn then f.closeBtn:SetSize(btnW, btnH) end
    if f.helpBtn then f.helpBtn:SetSize(compact and 15 or 16, compact and 15 or 16) end
    if f.muteBtn then f.muteBtn:SetSize(compact and 15 or 16, compact and 15 or 16) end
    if f.lockBtn then
        f.lockBtn:SetSize(btnW, btnH)
        if f.lockBtn._ico then
            local lSz = compact and 12 or 14
            f.lockBtn._ico:SetSize(lSz, lSz)
        end
    end
    if f.collapseBtn then
        f.collapseBtn:SetSize(btnW, btnH)
        if f.collapseBtn._ico then
            local cSz = compact and 13 or 14
            f.collapseBtn._ico:SetSize(cSz, cSz)
            local expandUp = (Theme and Theme.IsWindowBottomAnchored) and Theme:IsWindowBottomAnchored(f, "loot_tracker_window") or false
            local wantDown = (expandUp and (not collapsed)) or ((not expandUp) and collapsed)
            f.collapseBtn._ico:SetTexture(wantDown and ICON_ARROW_DOWN or ICON_ARROW_UP)
        end
    end
    if f.expandBtn then
        f.expandBtn:SetSize(btnW, btnH)
        if Theme and Theme.SetButtonText then
            Theme:SetButtonText(f.expandBtn, compact and "+" or "-")
        elseif f.expandBtn.SetText then
            f.expandBtn:SetText(compact and "+" or "-")
        end
        f.expandBtn:Show()
    end
    if f.clearBtn then
        f.clearBtn:SetSize(btnW, btnH)
        f.clearBtn:SetShown(not compact)
    end
    if f.settingsBtn then
        f.settingsBtn:SetSize(btnW, btnH)
        f.settingsBtn:SetShown(not compact)
    end

    if f.summaryFs then
        f.summaryFs:ClearAllPoints()
        local rightAnchor = compact and f.expandBtn or f.settingsBtn
        if rightAnchor then
            f.summaryFs:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
        end
    end
    if f.titleFs then
        f.titleFs:SetText(compact and L["Who Has What"] or L["Group Loot Tracker"])
    end
    if f.body then
        f.body:SetShown(not collapsed)
        if not collapsed then
            f.body:ClearAllPoints()
            local pad = compact and 6 or 8
            f.body:SetPoint("TOPLEFT", f.header, "BOTTOMLEFT", pad, compact and -5 or -6)
            f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -pad, compact and 7 or 9)
        end
    end
    if f.resizeGrip then
        f.resizeGrip:SetShown(not collapsed)
    end
    if f.listHolder and not collapsed then
        f.listHolder:ClearAllPoints()
        f.listHolder:SetPoint("TOPLEFT", f.ctrlBar, "BOTTOMLEFT", 0, compact and -5 or -6)
        f.listHolder:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, compact and 9 or 11)
    end
end

local function UpdateWindowThemeAndFonts(f)
    local Theme = GetTheme()
    if not (f and Theme) then return end
    local compact = LootTrackerUI:IsCompactMode()
    local p = Theme:GetPalette()
    local wBg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
    if f._solidOpaqueBg then
        f._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
    end
    f._scBlizzHeaderH = 29
    Theme:ApplyBackdrop(f, "window", p)
    local isBlizz = Theme.IsBlizzard and Theme:IsBlizzard(p)
    local hdrBg = (p and p.headerBg) or { 0.11, 0.10, 0.09, 1.0 }
    if f.header and f.header._bg then
        if isBlizz then
            f.header._bg:Hide()
        else
            f.header._bg:SetVertexColor(hdrBg[1], hdrBg[2], hdrBg[3], 0.94)
            f.header._bg:Show()
        end
    end
    local divC = (p and (p.surfaceBorder or p.windowBorder)) or { 0.35, 0.32, 0.24, 1.0 }
    if f.header and f.header._div then
        if isBlizz then
            f.header._div:Hide()
        else
            f.header._div:SetVertexColor(divC[1], divC[2], divC[3], 0.55)
            f.header._div:Show()
        end
    end
    if f.alertCard then
        Theme:ApplyBackdrop(f.alertCard, "surface", p)
    end
    if f.disabledCard then
        Theme:ApplyBackdrop(f.disabledCard, "surface", p)
    end
    if f.listHolder then
        Theme:ApplyBackdrop(f.listHolder, "inset", p)
    end

    if f.titleFs then
        f.titleFs:SetFontObject(GetFontObjectSafe(compact and "body" or "title"))
        local gold = (p and (p.textGold or p.accent)) or { 1.0, 0.84, 0.28 }
        f.titleFs:SetTextColor(gold[1], gold[2], gold[3])
    end
    if f.summaryFs then f.summaryFs:SetFontObject(GetFontObjectSafe("caption")) end
    if f.disabledLbl then f.disabledLbl:SetFontObject(GetFontObjectSafe("body")) end
    if f.emptyLbl then f.emptyLbl:SetFontObject(GetFontObjectSafe(compact and "caption" or "body")) end

    Theme:StyleButton(f.closeBtn, "default")
    Theme:StyleButton(f.collapseBtn, "default")
    Theme:StyleButton(f.expandBtn, "default")
    Theme:StyleButton(f.lockBtn, "default")
    Theme:StyleButton(f.clearBtn, "default")
    Theme:StyleButton(f.settingsBtn, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    if f.muteBtn and f.muteBtn.RefreshTheme then f.muteBtn:RefreshTheme() end
    if f.enableNowBtn then
        Theme:StyleButton(f.enableNowBtn, "primary")
        Theme:AutoFitButton(f.enableNowBtn, 108, 16, 220)
    end

    local padX = compact and 8 or 14
    if f.viewItemsBtn then
        Theme:StyleButton(f.viewItemsBtn, "tab")
        Theme:SetButtonActive(f.viewItemsBtn, LootTrackerUI.viewMode ~= "players", "tab")
        Theme:AutoFitButton(f.viewItemsBtn, compact and 48 or 72, padX, 150)
    end
    if f.viewPlayersBtn then
        Theme:StyleButton(f.viewPlayersBtn, "tab")
        Theme:SetButtonActive(f.viewPlayersBtn, LootTrackerUI.viewMode == "players", "tab")
        Theme:AutoFitButton(f.viewPlayersBtn, compact and 58 or 86, padX, 170)
    end
    if f.clearPlayerFilterBtn then
        Theme:StyleButton(f.clearPlayerFilterBtn, "danger")
        Theme:AutoFitButton(f.clearPlayerFilterBtn, 72, 12, 180)
    end
    if f.searchBox and Theme.StyleEditBox then
        Theme:StyleEditBox(f.searchBox, p)
    end
    if f.scroll then
        local bodySz = GetActiveBodyFontSize()
        local scaledRowH
        if compact then
            if LootTrackerUI.viewMode == "players" then
                scaledRowH = math.max(36, math.ceil(bodySz * 2 + 10))
            else
                scaledRowH = math.max(25, math.ceil(bodySz + 11))
            end
        else
            scaledRowH = math.max(44, math.ceil(bodySz * 2 + 18))
        end
        if f.scroll.SetRowHeight then
            f.scroll:SetRowHeight(scaledRowH)
        end
        if f.scroll.RefreshTheme then
            f.scroll:RefreshTheme()
        end
    end
end

local function ReflowTopControls(f)
    if not f then return end
    local compact = LootTrackerUI:IsCompactMode()
    local fSz = GetActiveBodyFontSize()
    local btnH = compact and math.max(20, math.ceil(fSz + 6)) or math.max(22, math.ceil(fSz + 8))
    local ctrlBar = f.ctrlBar
    if not ctrlBar then return end
    local pad = compact and 6 or 8
    local measuredCtrlW = ctrlBar.GetWidth and ctrlBar:GetWidth() or 0
    if measuredCtrlW < 60 then
        measuredCtrlW = ((f.GetWidth and f:GetWidth()) or COMPACT_DEFAULT_W) - (pad * 2)
    end
    local maxW = math.max(240, math.floor(measuredCtrlW))

    if f.viewItemsBtn then f.viewItemsBtn:SetHeight(btnH) end
    if f.viewPlayersBtn then f.viewPlayersBtn:SetHeight(btnH) end
    if f.clearPlayerFilterBtn then f.clearPlayerFilterBtn:SetHeight(btnH) end

    local rowBottomY = 0
    if f.viewItemsBtn then
        f.viewItemsBtn:ClearAllPoints()
        f.viewItemsBtn:SetPoint("TOPLEFT", ctrlBar, "TOPLEFT", 0, 0)
    end
    if f.viewPlayersBtn and f.viewItemsBtn then
        f.viewPlayersBtn:ClearAllPoints()
        f.viewPlayersBtn:SetPoint("LEFT", f.viewItemsBtn, "RIGHT", compact and 3 or 4, 0)
    end

    if f.clearPlayerFilterBtn and f.clearPlayerFilterBtn:IsShown() then
        rowBottomY = rowBottomY - (btnH + 4)
        f.clearPlayerFilterBtn:ClearAllPoints()
        f.clearPlayerFilterBtn:SetPoint("TOPLEFT", ctrlBar, "TOPLEFT", 0, rowBottomY)
    end

    if f.searchBox then
        if compact then
            f.searchBox:Hide()
            ctrlBar:SetHeight(math.abs(rowBottomY) + btnH + 2)
        else
            local searchY = rowBottomY - (btnH + 6)
            local searchH = math.max(22, math.ceil(fSz + 9))
            f.searchBox:Show()
            f.searchBox:ClearAllPoints()
            f.searchBox:SetPoint("TOPLEFT", ctrlBar, "TOPLEFT", 0, searchY)
            f.searchBox:SetPoint("TOPRIGHT", ctrlBar, "TOPRIGHT", 0, searchY)
            f.searchBox:SetHeight(searchH)
            ctrlBar:SetHeight(math.abs(searchY) + searchH + 4)
        end
    else
        ctrlBar:SetHeight(math.abs(rowBottomY) + btnH + 2)
    end
end

local function CreateLedgerRow(parent, _, _, Theme)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local icoBtn = CreateFrame("Button", nil, row)
    icoBtn:SetSize(24, 24)
    icoBtn:SetPoint("LEFT", row, "LEFT", 6, 0)
    local icoTex = icoBtn:CreateTexture(nil, "ARTWORK")
    icoTex:SetAllPoints()
    icoTex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icoBtn._tex = icoTex
    icoBtn:SetScript("OnEnter", function(selfBtn)
        if row._isPlayerGroupRow and row._playerData then
            if not GameTooltip then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            local pd = row._playerData
            local hex = (pd.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(pd.holderClass)) or "|cffffffff"
            GameTooltip:AddLine(hex .. tostring(pd.holderName or "?") .. "|r")
            for _, it in ipairs(pd.items or {}) do
                local qHex = QualityHex(it.quality)
                local qQty = (it.count and it.count > 1) and (" x" .. tostring(it.count)) or ""
                GameTooltip:AddDoubleLine(qHex .. tostring(it.itemName or "?") .. "|r" .. qQty, FormatClockTime(it.ts), 1, 1, 1, 0.72, 0.78, 0.86)
            end
            GameTooltip:Show()
            return
        end
        ShowItemTooltipSafe(selfBtn, row._itemLink, row._itemID, row._itemData)
    end)
    icoBtn:SetScript("OnLeave", HideTooltipSafe)
    icoBtn:SetScript("OnClick", function()
        if row._itemLink then
            HandleItemModifiedClick(row._itemLink)
        end
    end)
    row.icoBtn = icoBtn

    local rightMeta = row:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
    rightMeta:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -5)
    rightMeta:SetJustifyH("RIGHT")
    rightMeta:SetWordWrap(false)
    row.rightMeta = rightMeta

    local subRightMeta = row:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
    subRightMeta:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 5)
    subRightMeta:SetJustifyH("RIGHT")
    subRightMeta:SetWordWrap(false)
    row.subRightMeta = subRightMeta

    local topTitle = row:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("body"))
    topTitle:SetPoint("TOPLEFT", row, "TOPLEFT", 44, -5)
    topTitle:SetPoint("RIGHT", rightMeta, "LEFT", -8, 0)
    topTitle:SetJustifyH("LEFT")
    topTitle:SetWordWrap(false)
    row.topTitle = topTitle

    local subLine = row:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
    subLine:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 44, 5)
    subLine:SetPoint("RIGHT", subRightMeta, "LEFT", -8, 0)
    subLine:SetJustifyH("LEFT")
    subLine:SetWordWrap(false)
    row.subLine = subLine

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture(WHITE8X8)
    hl:SetVertexColor(1, 1, 1, 0.05)

    local div = row:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 0)
    div:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 0)
    div:SetTexture(WHITE8X8)
    div:SetVertexColor(0.28, 0.30, 0.36, 0.32)
    row._div = div

    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(row, "row")
    end

    row:SetScript("OnEnter", function(selfRow)
        if selfRow._isPlayerGroupRow and selfRow._playerData then
            if not GameTooltip then return end
            GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            local pd = selfRow._playerData
            local hex = (pd.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(pd.holderClass)) or "|cffffffff"
            GameTooltip:AddDoubleLine(hex .. tostring(pd.holderName or "?") .. "|r", string.format(L["%d items"], pd.totalItems or 0), 1, 1, 1, 0.82, 0.88, 0.96)
            for idx, it in ipairs(pd.items or {}) do
                if idx > 15 then
                    GameTooltip:AddLine("+" .. tostring(#pd.items - 15) .. " ...", 0.7, 0.75, 0.82)
                    break
                end
                local qHex = QualityHex(it.quality)
                local qQty = (it.count and it.count > 1) and (" x" .. tostring(it.count)) or ""
                GameTooltip:AddDoubleLine(qHex .. tostring(it.itemName or "?") .. "|r" .. qQty, SourceBadgeText(it), 1, 1, 1, 0.8, 0.85, 0.9)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Click to filter all drops held by this player."], 0.45, 0.85, 1.0, true)
            GameTooltip:Show()
        elseif selfRow._itemData then
            ShowItemTooltipSafe(selfRow, selfRow._itemLink, selfRow._itemID, selfRow._itemData)
        end
    end)
    row:SetScript("OnLeave", HideTooltipSafe)
    row:SetScript("OnClick", function(selfRow, btn)
        if selfRow._isPlayerGroupRow and selfRow._playerData then
            if btn == "RightButton" then
                WhisperPlayer(selfRow._playerData.holderName)
            else
                LootTrackerUI.viewMode = "items"
                LootTrackerUI.playerFilterLk = selfRow._playerData.holderLk
                LootTrackerUI.playerFilterName = selfRow._playerData.holderName
                LootTrackerUI._needsScrollReset = true
                LootTrackerUI:Refresh()
            end
            return
        end
        local rec = selfRow._itemData
        if not rec then return end
        if btn == "RightButton" then
            OpenItemRowContextMenu(selfRow, rec)
        elseif HandleItemModifiedClick(rec.itemLink) then
            return
        else
            OpenItemRowContextMenu(selfRow, rec)
        end
    end)
    return row
end

local function ApplyRowGeometry(row, isCompactSingleLine)
    local modeTag = isCompactSingleLine and "compact1" or (LootTrackerUI:IsCompactMode() and "compact2" or "full")
    if row._scGeomTag == modeTag then
        return
    end
    row._scGeomTag = modeTag
    row.icoBtn:ClearAllPoints()
    row.rightMeta:ClearAllPoints()
    row.subRightMeta:ClearAllPoints()
    row.topTitle:ClearAllPoints()
    row.subLine:ClearAllPoints()

    if modeTag == "compact1" then
        row.icoBtn:SetSize(18, 18)
        row.icoBtn:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.rightMeta:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.topTitle:SetPoint("LEFT", row, "LEFT", 29, 0)
        row.topTitle:SetPoint("RIGHT", row.rightMeta, "LEFT", -6, 0)
        row.subLine:Hide()
        row.subRightMeta:Hide()
    elseif modeTag == "compact2" then
        row.icoBtn:SetSize(20, 20)
        row.icoBtn:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.rightMeta:SetWidth(0)
        row.rightMeta:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -4)
        row.subRightMeta:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 4)
        row.topTitle:SetPoint("TOPLEFT", row, "TOPLEFT", 32, -4)
        row.topTitle:SetPoint("RIGHT", row.rightMeta, "LEFT", -6, 0)
        row.subLine:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 32, 4)
        row.subLine:SetPoint("RIGHT", row.subRightMeta, "LEFT", -6, 0)
        row.subLine:Show()
        row.subRightMeta:Show()
    else
        row.icoBtn:SetSize(28, 28)
        row.icoBtn:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.rightMeta:SetWidth(0)
        row.rightMeta:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -5)
        row.subRightMeta:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 5)
        row.topTitle:SetPoint("TOPLEFT", row, "TOPLEFT", 44, -5)
        row.topTitle:SetPoint("RIGHT", row.rightMeta, "LEFT", -8, 0)
        row.subLine:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 44, 5)
        row.subLine:SetPoint("RIGHT", row.subRightMeta, "LEFT", -8, 0)
        row.subLine:Show()
        row.subRightMeta:Show()
    end
end

local function UpdateLedgerRow(row, item)
    local compact = LootTrackerUI:IsCompactMode()
    row.topTitle:SetFontObject(GetFontObjectSafe("body"))
    row.subLine:SetFontObject(GetFontObjectSafe("caption"))
    row.rightMeta:SetFontObject(GetFontObjectSafe(compact and "caption" or "caption"))
    row.subRightMeta:SetFontObject(GetFontObjectSafe("caption"))

    if item and item._isPlayerGroup then
        ApplyRowGeometry(row, false)
        row._isPlayerGroupRow = true
        row._playerData = item
        row._itemData = nil
        row._itemLink = nil
        row._itemID = nil
        local clsHex = (item.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(item.holderClass)) or "|cffffffff"
        local meTag = item.isSelf and (" |cffffea70(" .. L["You"] .. ")|r") or ""
        local firstTex = (item.items and item.items[1] and item.items[1].texture) or ICON_TRACKER
        row.icoBtn._tex:SetTexture(firstTex)
        row.topTitle:SetText(clsHex .. tostring(item.holderName or "?") .. "|r" .. meTag)

        local specTxt = (not compact and item.specialCount and item.specialCount > 0) and string.format("|cffffb833%d %s|r  ", item.specialCount, L["Key/Piece"]) or ""
        local countTxt = (item.totalItems == 1) and L["1 item"] or string.format(L["%d items"], item.totalItems or 0)
        row.rightMeta:SetWidth(0)
        row.rightMeta:SetText(specTxt .. "|cff9da7b5" .. countTxt .. "|r")

        local previewNames = {}
        for idx = 1, math.min(4, #(item.items or {})) do
            local it = item.items[idx]
            local qtyS = (it.count and it.count > 1) and (" x" .. tostring(it.count)) or ""
            previewNames[#previewNames + 1] = QualityHex(it.quality) .. tostring(it.itemName or "?") .. "|r" .. qtyS
        end
        if #(item.items or {}) > 4 then
            previewNames[#previewNames + 1] = "|cff9da7b5+" .. tostring(#item.items - 4) .. "|r"
        end
        row.subLine:SetText(table.concat(previewNames, ", "))
        row.subRightMeta:SetText("|cff8b949e" .. FormatClockTime(item.latestTs) .. "|r")
        return
    end

    row._isPlayerGroupRow = false
    row._playerData = nil
    row._itemData = item
    row._itemLink = item.itemLink
    row._itemID = item.itemID
    local tex = item.texture
    if (not tex or tex == "" or tex == 0 or tex == ICON_DEFAULT) and item.itemID and C_Item and C_Item.GetItemIconByID then
        local okI, liveTex = pcall(C_Item.GetItemIconByID, item.itemID)
        if okI and liveTex and liveTex ~= 0 and liveTex ~= "" then
            tex = liveTex
            item.texture = liveTex
        end
    end
    row.icoBtn._tex:SetTexture((tex and tex ~= 0 and tex ~= "") and tex or ICON_DEFAULT)

    local qtyTxt = (item.count and item.count > 1) and (" |cffffffffx" .. tostring(item.count) .. "|r") or ""
    local clsHex = (item.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(item.holderClass)) or "|cffe2e8f0"
    local meTag = item.isSelf and (" |cffffea70(" .. L["You"] .. ")|r") or ""

    if compact then
        ApplyRowGeometry(row, true)
        local flagTxt = ""
        if item.isSpecial or item.isKey then
            flagTxt = "|cffffb833[" .. L["Key"] .. "]|r "
        elseif item.isQuest then
            flagTxt = "|cffffea70!|r "
        elseif item.isRecipe then
            flagTxt = "|cff60a5fa[" .. L["Recipe"] .. "]|r "
        end
        local holderDisp = item.isSelf and L["You"] or tostring(item.holderName or "?")
        row.rightMeta:SetWidth(0)
        row.rightMeta:SetText("|cff9da7b5->|r " .. clsHex .. holderDisp .. "|r")
        local rowW = (row.GetWidth and row:GetWidth()) or 0
        if rowW <= 40 then
            rowW = ((LootTrackerUI.frame and LootTrackerUI.frame:GetWidth()) or COMPACT_DEFAULT_W) - 30
        end
        local maxHolderW = math.max(96, math.floor(rowW * 0.44))
        local measuredW = math.ceil(row.rightMeta:GetStringWidth() or 60) + 2
        row.rightMeta:SetWidth(math.min(maxHolderW, measuredW))
        row.topTitle:SetText(flagTxt .. QualityHex(item.quality) .. tostring(item.itemName or "?") .. "|r" .. qtyTxt)
        return
    end

    ApplyRowGeometry(row, false)
    local flagTxt = ""
    if item.isSpecial then
        flagTxt = "|cffffb833[" .. (item.keyZone or L["Key/Piece"]) .. "]|r "
    elseif item.isKey then
        flagTxt = "|cffffb833[" .. L["Key"] .. "]|r "
    elseif item.isQuest then
        flagTxt = "|cffffea70[" .. L["Quest"] .. "]|r "
    elseif item.isRecipe then
        flagTxt = "|cff60a5fa[" .. L["Recipe"] .. "]|r "
    end
    row.topTitle:SetText(flagTxt .. QualityHex(item.quality) .. tostring(item.itemName or "?") .. "|r" .. qtyTxt)
    row.rightMeta:SetWidth(0)
    row.rightMeta:SetText(SourceBadgeText(item))

    local bossPart = (item.bossName and item.bossName ~= "") and (" · |cff9da7b5" .. item.bossName .. "|r") or ""
    row.subLine:SetText("|cff9da7b5" .. L["Held by:"] .. "|r " .. clsHex .. tostring(item.holderName or "?") .. "|r" .. meTag .. bossPart)
    row.subRightMeta:SetText("|cff8b949e" .. FormatClockTime(item.ts) .. "|r")
end

local function OpenAlertStatusTooltip(owner, st)
    if not (owner and st and GameTooltip) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(tostring(L[st.titleKey] or st.id), 1.0, 0.85, 0.30)
    if st.purposeKey and L[st.purposeKey] then
        GameTooltip:AddLine(L[st.purposeKey], 0.86, 0.90, 0.96, true)
    end
    if type(st.heldParts) == "table" and #st.heldParts > 0 then
        GameTooltip:AddLine(" ")
        for _, hp in ipairs(st.heldParts) do
            local clsHex = (hp.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(hp.holderClass)) or "|cffe6edf3"
            GameTooltip:AddDoubleLine(
                "|cff4ade80+ " .. tostring(hp.name or "?") .. "|r",
                clsHex .. tostring(hp.holderName or "?") .. "|r",
                1, 1, 1, 1, 1, 1
            )
        end
    end
    if type(st.missingParts) == "table" and #st.missingParts > 0 then
        GameTooltip:AddLine(" ")
        for _, mp in ipairs(st.missingParts) do
            local srcTxt = (mp.source and mp.source ~= "") and ("|cff9da7b5" .. mp.source .. "|r") or ""
            GameTooltip:AddDoubleLine("|cff9da7b5- " .. tostring(mp.name or "?") .. "|r", srcTxt, 0.72, 0.76, 0.84, 0.65, 0.72, 0.80)
        end
    end
    GameTooltip:Show()
end

local function EnsureAlertRows(alertCard, Theme)
    if alertCard._rows then return alertCard._rows end
    alertCard._rows = {}
    for idx = 1, 3 do
        local r = CreateFrame("Frame", nil, alertCard)
        r:SetPoint("TOPLEFT", alertCard, "TOPLEFT", 2, -2)
        r:SetPoint("TOPRIGHT", alertCard, "TOPRIGHT", -2, -2)
        r:SetHeight(46)
        r:EnableMouse(true)
        r:Hide()

        local rBg = r:CreateTexture(nil, "BACKGROUND", nil, -1)
        rBg:SetAllPoints()
        rBg:SetTexture(WHITE8X8)
        r._bg = rBg

        local accent = r:CreateTexture(nil, "ARTWORK", nil, 1)
        accent:SetWidth(3)
        accent:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -3)
        accent:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 2, 3)
        accent:SetTexture(WHITE8X8)
        r._accent = accent

        local div = r:CreateTexture(nil, "ARTWORK", nil, 2)
        div:SetHeight(1)
        div:SetPoint("TOPLEFT", r, "TOPLEFT", 6, 0)
        div:SetPoint("TOPRIGHT", r, "TOPRIGHT", -6, 0)
        div:SetTexture(WHITE8X8)
        div:SetVertexColor(0.32, 0.35, 0.42, 0.45)
        r._div = div

        local ico = r:CreateTexture(nil, "ARTWORK")
        ico:SetSize(18, 18)
        ico:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -7)
        ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.ico = ico

        local announceBtn = Theme:CreateButton(r, 80, 19, L["Notify /p"], "default")
        Theme:AutoFitButton(announceBtn, 62, 12, 130)
        announceBtn:SetPoint("TOPRIGHT", r, "TOPRIGHT", -6, -6)
        announceBtn:SetScript("OnClick", function(selfBtn)
            if selfBtn._setStatus and ns.LootTracker then
                local draft = ns.LootTracker:BuildPartyNoticeDraft(selfBtn._setStatus)
                if draft then
                    ns.LootTracker:OpenChatDraft(draft)
                end
            end
        end)
        r.announceBtn = announceBtn

        local hdrFs = r:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("body"))
        hdrFs:SetPoint("TOPLEFT", ico, "TOPRIGHT", 7, 0)
        hdrFs:SetPoint("RIGHT", announceBtn, "LEFT", -6, 0)
        hdrFs:SetJustifyH("LEFT")
        hdrFs:SetJustifyV("TOP")
        hdrFs:SetWordWrap(true)
        r.hdrFs = hdrFs

        local descFs = r:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
        descFs:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -29)
        descFs:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -29)
        descFs:SetJustifyH("LEFT")
        descFs:SetJustifyV("TOP")
        descFs:SetWordWrap(true)
        r.descFs = descFs

        r:SetScript("OnEnter", function(selfR)
            OpenAlertStatusTooltip(selfR, selfR._setStatus)
        end)
        r:SetScript("OnLeave", HideTooltipSafe)

        alertCard._rows[idx] = r
    end
    return alertCard._rows
end

local function RenderAlertPanel(f, statuses, targetWinW)
    local alertCard = f.alertCard
    local Theme = GetTheme()
    if not (alertCard and Theme) then return 0 end
    if type(statuses) ~= "table" or #statuses == 0 then
        alertCard:Hide()
        alertCard:SetHeight(1)
        return 0
    end
    local compact = LootTrackerUI:IsCompactMode()
    local rows = EnsureAlertRows(alertCard, Theme)
    local p = Theme:GetPalette()
    local maxShown = compact and 2 or 3
    local shownCount = math.min(#statuses, maxShown)
    local pad = compact and 6 or 8
    local winW = targetWinW or (f:GetWidth() or COMPACT_DEFAULT_W)
    local cardW = math.max(220, math.floor(winW - (pad * 2)))
    local totalH = 4
    local prevRow = nil
    local fSz = GetActiveBodyFontSize()
    local hdrFont = compact and "caption" or "body"

    for idx = 1, 3 do
        local r = rows[idx]
        local st = (idx <= shownCount) and statuses[idx] or nil
        if st then
            r._setStatus = st
            r.hdrFs:SetFontObject(GetFontObjectSafe(hdrFont))
            r.descFs:SetFontObject(GetFontObjectSafe("caption"))
            Theme:StyleButton(r.announceBtn, st.state == "SPLIT" and "danger" or "default")
            Theme:AutoFitButton(r.announceBtn, compact and 62 or 72, compact and 10 or 14, 128)
            local btnH = compact and 19 or 21
            local btnW = math.ceil(r.announceBtn:GetWidth() or 76)
            r.announceBtn:SetHeight(btnH)
            r.announceBtn._setStatus = st

            local icoSz = compact and 17 or 21
            r.ico:SetSize(icoSz, icoSz)
            r.ico:SetTexture(st.alertIcon or ICON_TRACKER)

            local stateBadge = ""
            local aR, aG, aB = 0.95, 0.74, 0.22
            if st.state == "SPLIT" then
                stateBadge = "|cffff5555[" .. L["SPLIT!"] .. "]|r "
                aR, aG, aB = 0.94, 0.30, 0.28
            elseif st.state == "COMBINED" then
                stateBadge = "|cff4ade80[" .. L["Ready"] .. "]|r "
                aR, aG, aB = 0.24, 0.80, 0.48
            elseif st.state == "READY" then
                stateBadge = "|cff4ade80[" .. L["Ready"] .. "]|r "
                aR, aG, aB = 0.24, 0.80, 0.48
            elseif st.state == "PARTIAL" then
                stateBadge = string.format("|cffffd24d[%d/%d]|r ", #(st.heldParts or {}), st.totalParts or 2)
                aR, aG, aB = 0.95, 0.75, 0.24
            elseif st.state == "KEY_HELD" then
                stateBadge = "|cff58a6ff[" .. L["Key"] .. "]|r "
                aR, aG, aB = 0.35, 0.65, 0.98
            end
            r._accent:SetVertexColor(aR, aG, aB, 0.95)
            if r._bg then
                local bgA = (st.state == "SPLIT") and 0.10 or 0.04
                r._bg:SetVertexColor(aR, aG, aB, bgA)
            end
            if r._div then
                r._div:SetShown(idx > 1)
            end

            local hdrAvailW = math.max(96, cardW - 14 - icoSz - 7 - btnW - 10)
            r.hdrFs:SetWidth(hdrAvailW)
            r.hdrFs:SetText(stateBadge .. "|cffe6edf3" .. tostring(L[st.titleKey] or st.id) .. "|r")
            local hdrTxtH = math.max(fSz, math.ceil((r.hdrFs.GetStringHeight and r.hdrFs:GetStringHeight()) or fSz))
            local hdrBlockH = math.max(icoSz, btnH, hdrTxtH)

            local descText = ""
            if st.state == "SPLIT" then
                descText = "|cffffb86c" .. tostring(st.shortBreakdown or "") .. "|r"
            elseif st.state == "COMBINED" or st.state == "READY" then
                local clsHex = (st.soleHolderClass and Compat and Compat.ClassHex and Compat.ClassHex(st.soleHolderClass)) or "|cff4ade80"
                local pTxt = (st.purposeKey and L[st.purposeKey]) and (" · |cff9da7b5" .. L[st.purposeKey] .. "|r") or ""
                descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r" .. pTxt
            elseif st.state == "PARTIAL" then
                local clsHex = (st.soleHolderClass and Compat and Compat.ClassHex and Compat.ClassHex(st.soleHolderClass)) or "|cffffea70"
                local heldStr = table.concat(st.heldNames or {}, ", ")
                local missStr = table.concat(st.missingNames or {}, ", ")
                if missStr ~= "" then
                    descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r: " .. heldStr
                        .. " |cff9da7b5(" .. L["Missing:"] .. " " .. missStr .. ")|r"
                else
                    descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r: " .. heldStr
                end
            else
                local clsHex = (st.soleHolderClass and Compat and Compat.ClassHex and Compat.ClassHex(st.soleHolderClass)) or "|cffe6edf3"
                local pTxt = (st.purposeKey and L[st.purposeKey]) and (" · |cff9da7b5" .. L[st.purposeKey] .. "|r") or ""
                descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r" .. pTxt
            end

            local descW = math.max(160, cardW - 22)
            local descTop = 7 + hdrBlockH + 4
            r.descFs:ClearAllPoints()
            r.descFs:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -descTop)
            r.descFs:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -descTop)
            r.descFs:SetWidth(descW)
            r.descFs:SetText(descText)
            local dH = (descText ~= "") and math.max(12, math.ceil((r.descFs.GetStringHeight and r.descFs:GetStringHeight()) or fSz)) or 0
            local rowH = 7 + hdrBlockH + (dH > 0 and (4 + dH) or 0) + 7
            r:SetHeight(rowH)
            r:ClearAllPoints()
            if prevRow then
                r:SetPoint("TOPLEFT", prevRow, "BOTTOMLEFT", 0, -2)
                r:SetPoint("TOPRIGHT", prevRow, "BOTTOMRIGHT", 0, -2)
                totalH = totalH + 2
            else
                r:SetPoint("TOPLEFT", alertCard, "TOPLEFT", 2, -2)
                r:SetPoint("TOPRIGHT", alertCard, "TOPRIGHT", -2, -2)
            end
            r:Show()
            prevRow = r
            totalH = totalH + rowH
        else
            r:Hide()
        end
    end
    alertCard:SetHeight(totalH)
    alertCard:Show()
    return totalH
end

local function ApplyModeWindowWidth(f)
    if not f then return end
    local Theme = GetTheme()
    if Theme and Theme.SyncVerticalAutoAnchor then
        Theme:SyncVerticalAutoAnchor(f, "loot_tracker_window")
    end
    local targetW = GetTargetWindowWidth()
    local curW = math.floor((f:GetWidth() or 0) + 0.5)
    if math.abs(curW - targetW) > 1 then
        f._scApplyingLayout = true
        f:SetWidth(targetW)
        f._scApplyingLayout = false
    end
end

local function ApplyModeWindowSize(f, topSectionH, dataCount, rowH)
    if not f then return end
    local Theme = GetTheme()
    if Theme and Theme.SyncVerticalAutoAnchor then
        Theme:SyncVerticalAutoAnchor(f, "loot_tracker_window")
    end
    if LootTrackerUI:IsCollapsed() then
        local hdrH = (f.header and f.header:GetHeight()) or 28
        local targetW = GetTargetWindowWidth()
        local targetH = math.ceil(hdrH + 4)
        local curW = math.floor((f:GetWidth() or 0) + 0.5)
        local curH = math.floor((f:GetHeight() or 0) + 0.5)
        if math.abs(curW - targetW) > 1 or math.abs(curH - targetH) > 1 then
            f._scApplyingLayout = true
            f:SetSize(targetW, targetH)
            f._scApplyingLayout = false
        end
        return
    end
    local compact = LootTrackerUI:IsCompactMode()
    local s = ns.db and ns.db.settings
    local targetW = GetTargetWindowWidth()
    local hdrH = (f.header and f.header:GetHeight()) or 28
    local ctrlH = (f.ctrlBar and f.ctrlBar:GetHeight()) or 24
    local topPad = (topSectionH and topSectionH > 0) and (topSectionH + 5) or 0
    local minListNeed = (dataCount == 0) and 48 or math.max(48, math.min(2, dataCount) * (rowH or 25) + 12)
    local minRequiredH = math.ceil(hdrH + topPad + ctrlH + minListNeed + 24)

    local targetH
    if compact then
        local savedH = s and tonumber(s.lootTrackerCompactH)
        if savedH then
            targetH = math.max(math.min(540, minRequiredH), math.min(540, math.floor(savedH)))
        else
            local visRows = math.max(2, math.min(COMPACT_MAX_AUTO_ROWS, dataCount or 0))
            local listH = (dataCount == 0) and 50 or (visRows * (rowH or 25) + 14)
            targetH = math.max(134, math.min(360, math.ceil(hdrH + topPad + ctrlH + listH + 24)))
        end
    else
        targetH = (s and tonumber(s.lootTrackerFullH)) or FULL_DEFAULT_H
        targetH = math.max(math.min(720, math.max(300, minRequiredH)), math.min(720, math.floor(targetH)))
    end

    local curW = math.floor((f:GetWidth() or 0) + 0.5)
    local curH = math.floor((f:GetHeight() or 0) + 0.5)
    if math.abs(curW - targetW) > 1 or math.abs(curH - targetH) > 1 then
        f._scApplyingLayout = true
        f:SetSize(targetW, targetH)
        f._scApplyingLayout = false
    end
end

local function RelayoutOnLiveResize(f)
    if not f or LootTrackerUI:IsCollapsed() then return end
    local curW = f.GetWidth and f:GetWidth() or COMPACT_DEFAULT_W
    if f._lastStatuses and f.alertCard and f.alertCard:IsShown() then
        local ah = RenderAlertPanel(f, f._lastStatuses, curW)
        f.ctrlBar:ClearAllPoints()
        if ah > 0 then
            local compact = LootTrackerUI:IsCompactMode()
            f.ctrlBar:SetPoint("TOPLEFT", f.alertCard, "BOTTOMLEFT", 0, compact and -5 or -6)
            f.ctrlBar:SetPoint("TOPRIGHT", f.alertCard, "BOTTOMRIGHT", 0, compact and -5 or -6)
        else
            f.ctrlBar:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
            f.ctrlBar:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
        end
    end
    ReflowTopControls(f)
    if f.scroll and f.scroll.Update then
        f.scroll:Update()
    end
end

local function NotifyFixedHudHiddenByUser(f)
    local Theme = GetTheme()
    if not (IsFixedHudSettingOn() and Theme and Theme.NotifyElementHiddenByChromie) then
        return
    end
    Theme:NotifyElementHiddenByChromie({
        key = "hidden_loot_tracker_hud",
        title = L["Group Loot Tracker"],
        howText = L["To bring back the fixed Who-Has-What window anytime, type /sc drops, right-click the Minimap button -> Group Loot Tracker, click it on the Quick Access Bar, or adjust it in Settings -> General & Tools."],
        settingsTab = "general",
        settingsSection = "loottracker",
        isStillHidden = function()
            return (not f) or (not f:IsShown())
        end,
        onReenable = function()
            LootTrackerUI:OpenWindow(false)
        end,
    })
end

function LootTrackerUI:IsCollapsed()
    local s = ns.db and ns.db.settings
    return (s and s.lootTrackerCollapsed == true) or false
end

function LootTrackerUI:SetCollapsed(collapsed)
    local val = collapsed and true or false
    SetTrackerSettingBoth("lootTrackerCollapsed", val)
    if not val then
        self._needsScrollReset = true
    end
    if ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
    end
    if self.frame and self.frame:IsShown() then
        self:Refresh(not val)
    end
end

function LootTrackerUI:ToggleCollapsed()
    self:SetCollapsed(not self:IsCollapsed())
end

function LootTrackerUI:IsCompactMode()
    local s = ns.db and ns.db.settings
    return (not s) or (s.lootTrackerCompactMode ~= false)
end

function LootTrackerUI:SetCompactMode(compact)
    local val = compact and true or false
    SetTrackerSettingBoth("lootTrackerCollapsed", false)
    SetTrackerSettingBoth("lootTrackerCompactMode", val)
    self._needsScrollReset = true
    if ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
    end
    if self.frame and self.frame:IsShown() then
        self:Refresh(true)
    end
end

function LootTrackerUI:ToggleCompactMode()
    self:SetCompactMode(not self:IsCompactMode())
end

function LootTrackerUI:EnsureWindow()
    if self.frame then return self.frame end
    local Theme = GetTheme()
    if not Theme then return nil end

    local existing = _G.SocialCentralLootTrackerFrame
    if existing and existing._scBuiltOk == true then
        self.frame = existing
        return existing
    end

    local function CreateWindowFrame()
        local frameObj = existing or CreateFrame("Frame", "SocialCentralLootTrackerFrame", UIParent, "BackdropTemplate")
        frameObj:Hide()
        frameObj:SetSize(LootTrackerUI:IsCompactMode() and COMPACT_DEFAULT_W or FULL_DEFAULT_W, LootTrackerUI:IsCompactMode() and 150 or FULL_DEFAULT_H)
        ApplyDefaultWindowPlacement(frameObj)
        frameObj:SetClampedToScreen(true)
        frameObj:SetResizable(true)
        frameObj:EnableMouse(true)
        return frameObj
    end

    local function BuildWindowFrame(f)

    local sBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    sBg:SetAllPoints(f)
    sBg:SetTexture(WHITE8X8)
    sBg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    f._solidOpaqueBg = sBg

    local hdr = CreateFrame("Frame", nil, f)
    hdr:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    hdr:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    hdr:SetHeight(26)
    hdr:EnableMouse(true)
    f.header = hdr

    local hdrBg = hdr:CreateTexture(nil, "BACKGROUND", nil, -1)
    hdrBg:SetAllPoints()
    hdrBg:SetTexture(WHITE8X8)
    hdr._bg = hdrBg
    local hdrDiv = hdr:CreateTexture(nil, "ARTWORK", nil, 1)
    hdrDiv:SetHeight(1)
    hdrDiv:SetPoint("BOTTOMLEFT", hdr, "BOTTOMLEFT", 0, 0)
    hdrDiv:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", 0, 0)
    hdrDiv:SetTexture(WHITE8X8)
    hdr._div = hdrDiv

    local hIco = Theme:CreateOfficialPortrait(hdr, ICON_TRACKER, 20)
    hIco:SetPoint("LEFT", hdr, "LEFT", 7, 0)
    f.hIco = hIco

    local closeBtn = Theme:CreateCloseButton(hdr, {
        size = 19,
        hitInset = -2,
        onClick = function() LootTrackerUI:CloseWindow(true) end,
    })
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -4, 0)
    closeBtn:HookScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Hide for this session"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Fixed mini-window never closes with ESC. Reopen anytime with /sc drops or Minimap menu."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    closeBtn:HookScript("OnLeave", HideTooltipSafe)
    f.closeBtn = closeBtn

    local helpBtn = Theme:CreateHelpButton(
        hdr,
        L["Help: Group Loot & Key Item Tracker"],
        L["Appears automatically only when your group holds or picks up combinable progression items (such as Uldaman's Staff of Prehistoria), map/boss-interactive items, or dungeon/raid keys — leaving equipment and dice rolls exclusively in the Dice Roll Results window."],
        L["Switch between By Item and By Player, hover any item to see which door or boss it activates, click Notify /p on split alerts, or right-click the header for Roll Results (Dice) and Settings."],
        15,
        {
            target = f,
            steps = {
                {
                    title = L["1. Fixed Mini-Window & Split Alerts"],
                    tag = "1/4 · " .. L["Alerts"],
                    text = L["Automatically appears only when your party holds or loots combinable progression items, map/boss-interactive items, or dungeon keys (normal gear drops stay in the Dice Roll Results window)."],
                    target = function() return (f.alertCard and f.alertCard:IsShown() and f.alertCard) or hdr end,
                },
                {
                    title = L["2. Views, Filters & Compact Toggle"],
                    tag = "2/4 · " .. L["Filters"],
                    text = L["Switch between By Item and By Player to see who carries each progression piece or key, or click '+' in the title bar anytime to expand to the full searchable window."],
                    target = function() return f.ctrlBar or hdr end,
                },
                {
                    title = L["3. Click Player or Item Actions"],
                    tag = "3/4 · " .. L["Held Loot"],
                    text = L["Hover items to inspect which dungeon door, map mechanism, or boss they trigger, Shift+Click to link in chat, or right-click any row to whisper the holder."],
                    target = function() return (f.scroll and f.scroll.container) or f end,
                },
                {
                    title = L["4. Lock, Clear & Fixed HUD Options"],
                    tag = "4/4 · " .. L["Settings"],
                    text = L["Click the arrow button (or double-click the title bar) to collapse to a small bar, use the padlock to lock movement, drag the bottom-right corner to resize, or right-click the header for Roll Results (Dice), Clear, and Settings."],
                    target = hdr,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -3, 0)
    f.helpBtn = helpBtn

    local lockAnchor = helpBtn
    if Theme and Theme.CreateMuteButton then
        local muteBtn = Theme:CreateMuteButton(
            hdr,
            16,
            L["Silence Loot Tracker"],
            L["Choose whether to mute split/key alerts or turn off the Who Has What tracker completely."],
            function()
                if GameTooltip then GameTooltip:Hide() end
                if not (Theme and Theme.OpenMuteChoiceModal) then return end
                Theme:OpenMuteChoiceModal({
                    title = L["Silence Loot Tracker"],
                    message = L["Do you want to turn off only split/key popup alerts or disable the Who Has What tracker?"],
                    onlyLabel = L["Only Split/Key Toast Alerts"],
                    onlyFn = function()
                        if ns.db and ns.db.settings then ns.db.settings.lootTrackerAlertSplitToast = false end
                        if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                    end,
                    allLabel = L["Disable Who Has What Tracker"],
                    allFn = function()
                        if ns.db and ns.db.settings then ns.db.settings.lootTrackerEnabled = false end
                        LootTrackerUI:CloseWindow(true)
                        if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                        if Theme and Theme.NotifyElementHiddenByChromie then
                            Theme:NotifyElementHiddenByChromie({
                                key = "loot_tracker_disabled_tip",
                                title = L["Who Has What"],
                                howText = L["You can re-enable it anytime in Options -> AddOns -> SocialCentral -> General & Tools -> Who Has What."],
                                settingsTab = "general",
                                settingsSection = "loottracker",
                                isStillHidden = function() return ns.db and ns.db.settings and ns.db.settings.lootTrackerEnabled == false end,
                                onReenable = function()
                                    if ns.db and ns.db.settings then ns.db.settings.lootTrackerEnabled = true end
                                    if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
                                end,
                            })
                        end
                    end,
                    settingsTab = "general",
                    settingsSection = "loottracker",
                })
            end
        )
        muteBtn:SetPoint("RIGHT", helpBtn, "LEFT", -3, 0)
        f.muteBtn = muteBtn
        lockAnchor = muteBtn
    end

    local lockBtn = Theme:CreateButton(hdr, 19, 18, "", "default")
    lockBtn:SetPoint("RIGHT", lockAnchor, "LEFT", -3, 0)
    local lockIco = lockBtn:CreateTexture(nil, "OVERLAY")
    lockIco:SetSize(12, 12)
    lockIco:SetPoint("CENTER")
    lockBtn._ico = lockIco
    lockBtn:SetScript("OnClick", function()
        if ns.db and ns.db.settings then
            local nextVal = not (ns.db.settings.lootTrackerWindowLock == true)
            SetTrackerSettingBoth("lootTrackerWindowLock", nextVal)
            SyncLockVisual(f)
            if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
        end
    end)
    lockBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Lock / Unlock Window"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Prevents accidental dragging during dungeon pulls."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    lockBtn:SetScript("OnLeave", HideTooltipSafe)
    f.lockBtn = lockBtn

    local collapseBtn = Theme:CreateButton(hdr, 19, 18, "", "default")
    collapseBtn:SetPoint("RIGHT", lockBtn, "LEFT", -3, 0)
    local collapseIco = collapseBtn:CreateTexture(nil, "OVERLAY")
    collapseIco:SetSize(13, 13)
    collapseIco:SetPoint("CENTER")
    collapseIco:SetTexture(ICON_ARROW_UP)
    collapseBtn._ico = collapseIco
    collapseBtn:SetScript("OnClick", function()
        LootTrackerUI:ToggleCollapsed()
    end)
    collapseBtn:HookScript("OnEnter", function(selfBtn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
        GameTooltip:ClearLines()
        if LootTrackerUI:IsCollapsed() then
            GameTooltip:AddLine(L["Expand Who Has What"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Restores the loot list and split-piece alerts from the mini-bar."], 0.88, 0.92, 0.96, true)
            if type(f._collapsedStatuses) == "table" and #f._collapsedStatuses > 0 then
                GameTooltip:AddLine(" ")
                for _, st in ipairs(f._collapsedStatuses) do
                    local stTag = (st.state == "SPLIT" and "|cffff5555[" .. L["SPLIT!"] .. "]|r ")
                        or ((st.state == "READY" or st.state == "COMBINED") and "|cff4ade80[" .. L["Ready"] .. "]|r ")
                        or "|cff58a6ff[" .. L["Key"] .. "]|r "
                    GameTooltip:AddLine(stTag .. tostring(L[st.titleKey] or st.id), 1, 1, 1, true)
                end
            end
        else
            GameTooltip:AddLine(L["Collapse to Mini-Bar"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Shrinks Who Has What to a compact header bar keeping only the title and drop count."], 0.88, 0.92, 0.96, true)
        end
        GameTooltip:Show()
    end)
    collapseBtn:HookScript("OnLeave", HideTooltipSafe)
    f.collapseBtn = collapseBtn

    local expandBtn = Theme:CreateButton(hdr, 19, 18, "+", "default")
    expandBtn:SetPoint("RIGHT", collapseBtn, "LEFT", -3, 0)
    expandBtn:SetScript("OnClick", function()
        LootTrackerUI:ToggleCompactMode()
    end)
    expandBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
            GameTooltip:ClearLines()
            local compactNow = LootTrackerUI:IsCompactMode()
            GameTooltip:AddLine(compactNow and L["Expand to Full Window"] or L["Shrink to Compact Mini-Window"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Switches between the small fixed mini-window and the full searchable loot tracker."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    expandBtn:SetScript("OnLeave", HideTooltipSafe)
    f.expandBtn = expandBtn

    local clearBtn = Theme:CreateButton(hdr, 22, 20, "", "default")
    clearBtn:SetPoint("RIGHT", expandBtn, "LEFT", -3, 0)
    local clearIco = clearBtn:CreateTexture(nil, "OVERLAY")
    clearIco:SetSize(13, 13)
    clearIco:SetPoint("CENTER")
    clearIco:SetTexture(ICON_CLEAR)
    clearBtn._ico = clearIco
    clearBtn:SetScript("OnClick", function()
        if ns.UI and ns.UI.OpenConfirmModal then
            ns.UI:OpenConfirmModal({
                title = L["Clear Group Loot List"],
                message = L["Clear all recorded pickups and split-piece tracking for the current group session?"],
                confirmText = L["Clear"],
                confirmVariant = "danger",
                onConfirm = function()
                    if ns.LootTracker and ns.LootTracker.ClearSession then
                        ns.LootTracker:ClearSession()
                    end
                end,
            })
        elseif ns.LootTracker and ns.LootTracker.ClearSession then
            ns.LootTracker:ClearSession()
        end
    end)
    clearBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Clear Group Loot List"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Starts a fresh tracking list for your current run."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    clearBtn:SetScript("OnLeave", HideTooltipSafe)
    f.clearBtn = clearBtn

    local settingsBtn = Theme:CreateButton(hdr, 22, 20, "", "default")
    settingsBtn:SetPoint("RIGHT", clearBtn, "LEFT", -3, 0)
    local setIco = settingsBtn:CreateTexture(nil, "OVERLAY")
    setIco:SetSize(14, 14)
    setIco:SetPoint("CENTER")
    setIco:SetTexture(ICON_SETTINGS)
    settingsBtn:SetScript("OnClick", function()
        if ns.Settings and ns.Settings.Open then
            ns.Settings:Open("general", "loottracker")
        end
    end)
    settingsBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfBtn, "vertical") or "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Group Loot Tracker Settings"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Configure alerts, default filters, or disable this module."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    settingsBtn:SetScript("OnLeave", HideTooltipSafe)
    f.settingsBtn = settingsBtn

    local summaryFs = hdr:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
    summaryFs:SetPoint("RIGHT", expandBtn, "LEFT", -5, 0)
    summaryFs:SetJustifyH("RIGHT")
    summaryFs:SetWordWrap(false)
    f.summaryFs = summaryFs

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("body"))
    titleFs:SetPoint("LEFT", hIco, "RIGHT", 6, 0)
    titleFs:SetPoint("RIGHT", summaryFs, "LEFT", -6, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)
    titleFs:SetText(L["Who Has What"])
    f.titleFs = titleFs

    -- Movable window anchored cleanly by TOP in upper screen / BOTTOM in lower screen (Rule #0: ONLY HookScript!)
    Theme:MakeMovable(f, {
        key = "loot_tracker_window",
        anchor = "AUTO_VERTICAL",
        handles = { hdr, f },
        allowLockedRestore = true,
        onReset = ApplyDefaultWindowPlacement,
        onStop = function(win)
            SyncModeHeaderControls(win)
            LootTrackerUI:Refresh()
        end,
    })

    hdr:HookScript("OnMouseDown", function(selfHdr, mouseBtn)
        if mouseBtn == "LeftButton" then
            selfHdr._downLeft = f.GetLeft and f:GetLeft() or nil
            selfHdr._downTop = f.GetTop and f:GetTop() or nil
        end
    end)
    hdr:HookScript("OnMouseUp", function(selfHdr, mouseBtn)
        if mouseBtn == "RightButton" and not f._scDragging then
            OpenHeaderContextMenu(selfHdr)
            return
        end
        if mouseBtn == "LeftButton" and not f._scDragging then
            local nowT = (GetTime and GetTime()) or 0
            local draggedRecently = f._scJustDraggedAt and ((nowT - f._scJustDraggedAt) < 0.35)
            local curL = f.GetLeft and f:GetLeft() or nil
            local curTop = f.GetTop and f:GetTop() or nil
            local moved = (selfHdr._downLeft and curL and math.abs(curL - selfHdr._downLeft) > 3)
                or (selfHdr._downTop and curTop and math.abs(curTop - selfHdr._downTop) > 3)
            if (not draggedRecently) and (not moved) then
                if selfHdr._lastLeftClickAt and (nowT - selfHdr._lastLeftClickAt) <= 0.34 then
                    selfHdr._lastLeftClickAt = nil
                    LootTrackerUI:ToggleCollapsed()
                else
                    selfHdr._lastLeftClickAt = nowT
                end
            else
                selfHdr._lastLeftClickAt = nil
            end
        end
    end)
    hdr:HookScript("OnEnter", function(selfHdr)
        if not (GameTooltip and LootTrackerUI:IsCollapsed()) then return end
        GameTooltip:SetOwner(selfHdr, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(selfHdr, "vertical") or "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["Who Has What"], 1.0, 0.85, 0.30)
        local cInfo = f._collapsedCounts
        if cInfo and cInfo.isOn == false then
            GameTooltip:AddLine(L["Key & Map Item Tracker is paused. Click Enable to track progression pieces, boss items, and dungeon keys."], 0.88, 0.92, 0.96, true)
        elseif cInfo then
            GameTooltip:AddLine(string.format(L["Tracked progression & key items: %d"], cInfo.total or 0), 0.90, 0.94, 0.98)
        end
        if type(f._collapsedStatuses) == "table" and #f._collapsedStatuses > 0 then
            for _, st in ipairs(f._collapsedStatuses) do
                local stTag = (st.state == "SPLIT" and "|cffff5555[" .. L["SPLIT!"] .. "]|r ")
                    or ((st.state == "READY" or st.state == "COMBINED") and "|cff4ade80[" .. L["Ready"] .. "]|r ")
                    or "|cff58a6ff[" .. L["Key"] .. "]|r "
                GameTooltip:AddLine(stTag .. tostring(L[st.titleKey] or st.id), 1, 1, 1, true)
            end
        end
        GameTooltip:AddLine(L["Click arrow or double-click bar to expand · Right-click for options"], 0.45, 0.85, 1.0, true)
        GameTooltip:Show()
    end)
    hdr:HookScript("OnLeave", HideTooltipSafe)

    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 5, -4)
    body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, 6)
    f.body = body

    local disabledCard = CreateFrame("Frame", nil, body, "BackdropTemplate")
    disabledCard:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    disabledCard:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    disabledCard:SetHeight(58)
    disabledCard:Hide()
    local enableNowBtn = Theme:CreateButton(disabledCard, 128, 22, L["Enable Tracker"], "primary")
    enableNowBtn:SetPoint("RIGHT", disabledCard, "RIGHT", -8, 0)
    enableNowBtn:SetScript("OnClick", function()
        if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("loottracker") then
            if Compat.SetAddonModuleEnabledInList then
                Compat.SetAddonModuleEnabledInList("loottracker", true)
            end
            if ns.LootTracker and ns.LootTracker.SetEnabled then
                ns.LootTracker:SetEnabled(true, true)
            end
            if ns.Theme and ns.Theme.ShowReloadPrompt then
                ns.Theme:ShowReloadPrompt(L["Group Loot Tracker"])
            end
            return
        end
        if ns.LootTracker and ns.LootTracker.SetEnabled then
            ns.LootTracker:SetEnabled(true, true)
        end
        LootTrackerUI:Refresh(true)
    end)
    local disabledLbl = disabledCard:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("body"))
    disabledLbl:SetPoint("LEFT", disabledCard, "LEFT", 10, 0)
    disabledLbl:SetPoint("RIGHT", enableNowBtn, "LEFT", -10, 0)
    disabledLbl:SetJustifyH("LEFT")
    disabledLbl:SetWordWrap(true)
    disabledLbl:SetText(L["Key & Map Item Tracker is paused. Click Enable to track progression pieces, boss items, and dungeon keys."])
    f.disabledCard = disabledCard
    f.enableNowBtn = enableNowBtn
    f.disabledLbl = disabledLbl

    local alertCard = CreateFrame("Frame", nil, body, "BackdropTemplate")
    alertCard:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    alertCard:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    alertCard:SetHeight(1)
    alertCard:Hide()
    f.alertCard = alertCard

    local ctrlBar = CreateFrame("Frame", nil, body)
    ctrlBar:SetPoint("TOPLEFT", alertCard, "BOTTOMLEFT", 0, -4)
    ctrlBar:SetPoint("TOPRIGHT", alertCard, "BOTTOMRIGHT", 0, -4)
    ctrlBar:SetHeight(24)
    f.ctrlBar = ctrlBar

    local viewItemsBtn = Theme:CreateButton(ctrlBar, 72, 20, L["By Item"], "tab")
    viewItemsBtn:SetScript("OnClick", function()
        LootTrackerUI.viewMode = "items"
        LootTrackerUI._needsScrollReset = true
        LootTrackerUI:Refresh()
    end)
    f.viewItemsBtn = viewItemsBtn

    local viewPlayersBtn = Theme:CreateButton(ctrlBar, 86, 20, L["By Player"], "tab")
    viewPlayersBtn:SetScript("OnClick", function()
        LootTrackerUI.viewMode = "players"
        LootTrackerUI._needsScrollReset = true
        LootTrackerUI:Refresh()
    end)
    f.viewPlayersBtn = viewPlayersBtn

    local clearPlayerFilterBtn = Theme:CreateButton(ctrlBar, 102, 20, "", "danger")
    clearPlayerFilterBtn:Hide()
    clearPlayerFilterBtn:SetScript("OnClick", function()
        LootTrackerUI.playerFilterLk = nil
        LootTrackerUI.playerFilterName = nil
        LootTrackerUI._needsScrollReset = true
        LootTrackerUI:Refresh()
    end)
    f.clearPlayerFilterBtn = clearPlayerFilterBtn

    local searchBox = Theme:CreateEditBox(ctrlBar, { width = 260, height = 22, clearButton = true, searchIcon = true, placeholder = L["Search item or player name..."] })
    searchBox:HookScript("OnTextChanged", function(selfEd)
        LootTrackerUI.searchQuery = (selfEd.GetText and selfEd:GetText()) or ""
        LootTrackerUI._needsScrollReset = true
        LootTrackerUI:Refresh()
    end)
    f.searchBox = searchBox

    local listHolder = CreateFrame("Frame", nil, body, "BackdropTemplate")
    listHolder:SetPoint("TOPLEFT", ctrlBar, "BOTTOMLEFT", 0, -5)
    listHolder:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 9)
    f.listHolder = listHolder

    local emptyLbl = listHolder:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
    emptyLbl:SetPoint("TOPLEFT", listHolder, "TOPLEFT", 10, -10)
    emptyLbl:SetPoint("TOPRIGHT", listHolder, "TOPRIGHT", -10, -10)
    emptyLbl:SetJustifyH("LEFT")
    emptyLbl:SetWordWrap(true)
    emptyLbl:Hide()
    f.emptyLbl = emptyLbl

    local scroll = Theme:CreateScrollList(listHolder, 25, CreateLedgerRow, UpdateLedgerRow)
    scroll.container:SetPoint("TOPLEFT", listHolder, "TOPLEFT", 3, -3)
    scroll.container:SetPoint("BOTTOMRIGHT", listHolder, "BOTTOMRIGHT", -3, 3)
    f.scroll = scroll

    local resizeGrip = CreateFrame("Button", nil, f)
    resizeGrip:SetSize(13, 13)
    resizeGrip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    resizeGrip:SetFrameLevel(145)
    local gripTex = resizeGrip:CreateTexture(nil, "OVERLAY")
    gripTex:SetAllPoints()
    gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    f.resizeGrip = resizeGrip

    local function FinishResize()
        if not f._scResizing then return end
        f._scResizing = false
        resizeGrip:SetScript("OnUpdate", nil)
        if f.StopMovingOrSizing then
            pcall(f.StopMovingOrSizing, f)
        end
        local w = math.floor((f:GetWidth() or COMPACT_DEFAULT_W) + 0.5)
        local h = math.floor((f:GetHeight() or 150) + 0.5)
        if LootTrackerUI:IsCompactMode() then
            SetTrackerSettingBoth("lootTrackerCompactW", w)
            SetTrackerSettingBoth("lootTrackerCompactH", h)
        else
            SetTrackerSettingBoth("lootTrackerFullW", w)
            SetTrackerSettingBoth("lootTrackerFullH", h)
        end
        if Theme and Theme.SaveWindowPosition then
            Theme:SaveWindowPosition(f, "loot_tracker_window", { anchor = "AUTO_VERTICAL" })
            Theme:RestoreWindowPosition(f, "loot_tracker_window", false, { anchor = "AUTO_VERTICAL", allowLockedRestore = true })
        end
        ReflowTopControls(f)
        LootTrackerUI:Refresh()
    end

    local function ResizeWatch()
        if not f._scResizing or not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then
            FinishResize()
        end
    end

    resizeGrip:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" and f.StartSizing and not f._scDragging then
            local left, top = f:GetLeft(), f:GetTop()
            if left and top and UIParent then
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            end
            f._scResizing = true
            f:StartSizing("BOTTOMRIGHT")
            resizeGrip:SetScript("OnUpdate", ResizeWatch)
        end
    end)
    resizeGrip:SetScript("OnMouseUp", FinishResize)
    resizeGrip:HookScript("OnHide", FinishResize)

    f:HookScript("OnSizeChanged", function(selfF)
        RelayoutOnLiveResize(selfF)
        if not selfF._scResizing and not selfF._scApplyingLayout then
            LootTrackerUI:Refresh()
        end
    end)
    f:HookScript("OnShow", function(selfF)
        ApplyModeChromeAndLayer(selfF)
        if Theme and Theme.HasSavedWindowPosition and Theme:HasSavedWindowPosition("loot_tracker_window") then
            Theme:RestoreWindowPosition(selfF, "loot_tracker_window", false, { anchor = "AUTO_VERTICAL", allowLockedRestore = true })
        end
        SyncLockVisual(selfF)
        SyncModeHeaderControls(selfF)
        UpdateWindowThemeAndFonts(selfF)
        LootTrackerUI:Refresh()
        LootTrackerUI:WakeIdleFade()
    end)
    if Theme and Theme.AttachIdleFadeController then
        Theme:AttachIdleFadeController(f, {
            idleAlpha = 0.45,
            delaySec = 2.0,
            isEnabled = function()
                return (not ns.db) or (not ns.db.settings) or (ns.db.settings.lootTrackerIdleFade ~= false)
            end,
            isOwnMenuOpen = function()
                return LootTrackerUI._ownHeaderMenuOpen == true
            end,
            clearOwnMenu = function()
                LootTrackerUI._ownHeaderMenuOpen = false
            end,
            shouldStayOpaque = function()
                if (not LootTrackerUI:IsCompactMode()) and (not LootTrackerUI:IsCollapsed()) then
                    return true
                end
                local stList = LootTrackerUI:IsCollapsed() and f._collapsedStatuses or f._lastStatuses
                if type(stList) == "table" then
                    for _, st in ipairs(stList) do
                        if st.state == "SPLIT" then
                            return true
                        end
                    end
                end
                return false
            end,
        })
    end
    f:HookScript("OnEnter", function() LootTrackerUI:WakeIdleFade() end)
    f:HookScript("OnLeave", function() LootTrackerUI:WakeIdleFade() end)
    hdr:HookScript("OnEnter", function() LootTrackerUI:WakeIdleFade() end)
    hdr:HookScript("OnLeave", function() LootTrackerUI:WakeIdleFade() end)
    end

    local built = Theme.BuildAtomicFrame
        and Theme:BuildAtomicFrame("SocialCentralLootTrackerFrame", CreateWindowFrame, BuildWindowFrame)
        or nil
    if not built and not Theme.BuildAtomicFrame then
        built = CreateWindowFrame()
        BuildWindowFrame(built)
    end
    if not built then
        return nil
    end
    self.frame = built
    if (not LootTrackerUI._scThemeReg) and Theme.RegisterListener then
        LootTrackerUI._scThemeReg = true
        Theme:RegisterListener(function()
            local frm = LootTrackerUI.frame
            if frm and frm:IsShown() then
                ApplyModeChromeAndLayer(frm)
                UpdateWindowThemeAndFonts(frm)
                LootTrackerUI:Refresh(false)
            end
        end)
    end
    return built
end

function LootTrackerUI:WakeIdleFade()
    local f = self.frame
    if f and f._scIdleFadeCtrl then
        f._scIdleFadeCtrl:Wake(false)
    end
end

function LootTrackerUI:Refresh(forceResetScroll)
    local f = self.frame
    if not (f and f:IsShown()) then return end

    local collapsed = self:IsCollapsed()
    local compact = self:IsCompactMode()
    ApplyModeChromeAndLayer(f)
    if not f._scResizing then
        ApplyModeWindowWidth(f)
    end
    SyncLockVisual(f)
    SyncModeHeaderControls(f)
    UpdateWindowThemeAndFonts(f)

    local tracker = ns.LootTracker
    local isOn = tracker and tracker.IsEnabled and tracker:IsEnabled() or false

    if collapsed then
        local totalCnt = 0
        if tracker and tracker.GetCounts then
            totalCnt = tracker:GetCounts()
        end
        local statuses = (isOn and tracker and tracker.GetSplitSetStatuses) and tracker:GetSplitSetStatuses() or {}
        local hasSplit, hasReady = false, false
        for _, st in ipairs(statuses) do
            if st.state == "SPLIT" then
                hasSplit = true
            elseif st.state == "READY" or st.state == "COMBINED" then
                hasReady = true
            end
        end
        f._collapsedStatuses = statuses
        f._collapsedCounts = { isOn = isOn, total = totalCnt or 0 }
        if f.collapseBtn and f.collapseBtn._ico then
            if hasSplit then
                f.collapseBtn._ico:SetVertexColor(1.0, 0.42, 0.36)
            elseif hasReady then
                f.collapseBtn._ico:SetVertexColor(0.40, 0.92, 0.58)
            else
                f.collapseBtn._ico:SetVertexColor(1.0, 1.0, 1.0)
            end
        end
        if f.summaryFs then
            if not isOn then
                f.summaryFs:SetText("|cffff6b6b" .. L["QuickBarOffTag"] .. "|r")
            else
                local prefix = hasSplit and "|cffff5555!|r " or (hasReady and "|cff4ade80*|r " or "")
                f.summaryFs:SetText(prefix .. string.format("|cff9da7b5(%d)|r", totalCnt or 0))
            end
        end
        if not f._scResizing then
            ApplyModeWindowSize(f, 0, 0, 25)
        end
        self:WakeIdleFade()
        return
    end

    f._collapsedStatuses = nil
    f._collapsedCounts = nil
    if f.collapseBtn and f.collapseBtn._ico then
        f.collapseBtn._ico:SetVertexColor(1.0, 1.0, 1.0)
    end

    if f.clearPlayerFilterBtn then
        if self.playerFilterLk and self.playerFilterName then
            local Theme = GetTheme()
            if Theme and Theme.SetButtonText then
                Theme:SetButtonText(f.clearPlayerFilterBtn, string.format(L["Player: %s x"], self.playerFilterName))
                Theme:AutoFitButton(f.clearPlayerFilterBtn, 76, 12, 200)
            end
            f.clearPlayerFilterBtn:Show()
        else
            f.clearPlayerFilterBtn:Hide()
        end
    end

    local topAnchor = nil
    local topSectionH = 0
    local targetWinW = f._scResizing and (f:GetWidth() or GetTargetWindowWidth()) or GetTargetWindowWidth()
    if not isOn then
        local addonOff = Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("loottracker")
        if f.disabledLbl then
            f.disabledLbl:SetText(addonOff
                and L["Disabled in WoW AddOns window (re-check Group Loot or click the box above to enable & reload)."]
                or L["Key & Map Item Tracker is paused. Click Enable to track progression pieces, boss items, and dungeon keys."])
        end
        if f.enableNowBtn then
            f.enableNowBtn:SetHeight(math.max(22, math.ceil(GetActiveBodyFontSize() + 9)))
        end
        f.disabledCard:ClearAllPoints()
        f.disabledCard:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
        f.disabledCard:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
        local lblH = (f.disabledLbl and f.disabledLbl.GetStringHeight and f.disabledLbl:GetStringHeight()) or 32
        local dcH = math.max(54, math.ceil(lblH + 20))
        f.disabledCard:SetHeight(dcH)
        f.disabledCard:Show()
        f.alertCard:Hide()
        f._lastStatuses = nil
        topAnchor = f.disabledCard
        topSectionH = dcH
    else
        f.disabledCard:Hide()
        local statuses = (tracker and tracker.GetSplitSetStatuses) and tracker:GetSplitSetStatuses() or {}
        f._lastStatuses = statuses
        f.alertCard:ClearAllPoints()
        f.alertCard:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
        f.alertCard:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
        local ah = RenderAlertPanel(f, statuses, targetWinW)
        if ah > 0 then
            topAnchor = f.alertCard
            topSectionH = ah
        end
    end

    f.ctrlBar:ClearAllPoints()
    if topAnchor then
        f.ctrlBar:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", 0, compact and -5 or -6)
        f.ctrlBar:SetPoint("TOPRIGHT", topAnchor, "BOTTOMRIGHT", 0, compact and -5 or -6)
    else
        f.ctrlBar:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
        f.ctrlBar:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
    end
    ReflowTopControls(f)

    local totalCnt = 0
    if tracker and tracker.GetCounts then
        totalCnt = tracker:GetCounts()
    end
    if f.summaryFs then
        f.summaryFs:SetText(string.format("|cff9da7b5(%d)|r", totalCnt or 0))
    end

    local activeQuery = compact and "" or self.searchQuery
    local data = {}
    if isOn and tracker then
        if self.viewMode == "players" then
            local pRows = tracker:GetPlayerSummaries(self.filterMode, activeQuery)
            for _, pRow in ipairs(pRows) do
                local copy = {}
                for k, v in pairs(pRow) do copy[k] = v end
                copy._isPlayerGroup = true
                data[#data + 1] = copy
            end
        else
            data = tracker:GetSessionItems(self.filterMode, activeQuery, self.playerFilterLk)
        end
    end

    local bodySz = GetActiveBodyFontSize()
    local targetRowH
    if compact then
        targetRowH = (self.viewMode == "players")
            and math.max(36, math.ceil(bodySz * 2 + 10))
            or math.max(24, math.ceil(bodySz + 10))
    else
        targetRowH = math.max(42, math.ceil((bodySz * 2) + 18))
    end

    if not f._scResizing then
        ApplyModeWindowSize(f, topSectionH, #data, targetRowH)
    end

    local shouldResetScroll = (forceResetScroll == true) or (self._needsScrollReset == true)
    self._needsScrollReset = false

    if f.scroll then
        f.scroll:SetRowHeight(targetRowH)
        if #data == 0 then
            f.scroll:SetData({}, "", true)
            local emptyTxt
            if not isOn then
                emptyTxt = L["Enable Who Has What above to track combinable progression items, map/boss-interactive items, and keys (dice rolls appear in the Dice Roll Results window)."]
            elseif (activeQuery or "") ~= "" then
                emptyTxt = L["No drops or players match your current filter."]
            else
                emptyTxt = L["No combinable progression items, map/boss-interactive items, or dungeon keys held or dropped yet (dice rolls appear in the Dice Roll Results window)."]
            end
            f.emptyLbl:SetText("|cff9da7b5" .. emptyTxt .. "|r")
            f.emptyLbl:Show()
        else
            f.emptyLbl:Hide()
            f.scroll:SetData(data, "", shouldResetScroll)
        end
    end
    self:WakeIdleFade()
end

function LootTrackerUI:OpenWindow(silentAuto, expandIfCollapsed)
    local tracker = ns.LootTracker
    if not silentAuto then
        self._openedManually = true
        if tracker and tracker.SetHudDismissed then
            tracker:SetHudDismissed(false)
        end
    end
    if expandIfCollapsed and self:IsCollapsed() then
        SetTrackerSettingBoth("lootTrackerCollapsed", false)
    end
    local f = self:EnsureWindow()
    if not f then return nil end
    ApplyModeChromeAndLayer(f)
    if not f:IsShown() then
        f:Show()
    end
    self:Refresh(not silentAuto)
    if not silentAuto and f.Raise then
        f:Raise()
    end
    return f
end

function LootTrackerUI:HideWindowAuto()
    self._openedManually = false
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    end
end

function LootTrackerUI:CloseWindow(byUser)
    self._openedManually = false
    if byUser and ns.LootTracker and ns.LootTracker.SetHudDismissed then
        ns.LootTracker:SetHudDismissed(true)
    end
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
        if byUser then
            NotifyFixedHudHiddenByUser(self.frame)
        end
    end
end

function LootTrackerUI:ToggleWindow()
    if self.frame and self.frame:IsShown() then
        self:CloseWindow(true)
    else
        self:OpenWindow(false)
    end
end

function LootTrackerUI:SyncAutoVisibility()
    local tracker = ns.LootTracker
    if not (tracker and tracker.ShouldAutoShowHud) then
        return
    end
    if tracker:ShouldAutoShowHud() then
        if not (self.frame and self.frame:IsShown()) then
            self._openedManually = false
            self:OpenWindow(true)
        end
    elseif self.frame and self.frame:IsShown() and not self._openedManually then
        self:HideWindowAuto()
    end
end

function LootTrackerUI:ShowIntroPrompt(ctx)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    local Theme = GetTheme()
    if not (Theme and (Theme.QueueNpcIntervention or Theme.ShowNpcGuide)) then
        return
    end
    if Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll() then
        return
    end
    local tracker = ns.LootTracker
    if not tracker or (tracker.IsFeatureAddonLoaded and not tracker:IsFeatureAddonLoaded()) then
        return
    end
    if tracker.HasAnsweredPrompt and tracker:HasAnsweredPrompt() then
        return
    end

    local tagStr
    if type(ctx) == "table" and ctx.itemName then
        local ico = tostring(ctx.texture or ICON_DEFAULT)
        tagStr = "|T" .. ico .. ":14:14:0:-1|t " .. QualityHex(ctx.quality) .. tostring(ctx.itemName) .. "|r"
    elseif type(ctx) == "table" and ctx.zoneName and ctx.zoneName ~= "" then
        tagStr = "|cff1d4ed8" .. tostring(ctx.zoneName) .. "|r"
    else
        tagStr = "|cff1d4ed8" .. L["Group Loot Tracker"] .. "|r"
    end

    local decided = false
    local spec = {
        key = "loot_tracker_prompt",
        title = L["New Feature: Who Has Each Group Drop?"],
        doneLabel = L["Enable Tracker"],
        skipLabel = L["Keep Disabled"],
        showSkipOnLast = true,
        isStillValid = function()
            return tracker and tracker.IsFeatureAddonLoaded and tracker:IsFeatureAddonLoaded()
                and not (tracker.HasAnsweredPrompt and tracker:HasAnsweredPrompt())
        end,
        isAnchorVisible = function()
            return true
        end,
        steps = {
            {
                title = L["New Feature: Who Has Each Group Drop?"],
                tag = tagStr,
                text = L["Want SocialCentral to track who holds combinable progression items (like Uldaman's Shaft of Tsol + Gni'kiv Medallion), map/boss-interactive items, and dungeon keys in your party — automatically appearing only when needed (while dice rolls stay in the Dice Roll Results window)?"]
                    .. "\n|cff5c4a35" .. L["You can disable this anytime in SocialCentral Settings or in WoW's Esc -> AddOns list."] .. "|r",
            },
        },
        onSkip = function()
            decided = true
            if ns.LootTracker and ns.LootTracker.SetEnabledFromPrompt then
                ns.LootTracker:SetEnabledFromPrompt(false)
            end
        end,
        onComplete = function()
            decided = true
            if ns.LootTracker and ns.LootTracker.SetEnabledFromPrompt then
                ns.LootTracker:SetEnabledFromPrompt(true)
            end
        end,
        onClose = function()
            if not decided and ns.LootTracker and ns.LootTracker.SetEnabledFromPrompt then
                ns.LootTracker:SetEnabledFromPrompt(false)
            end
        end,
    }
    if Theme.QueueNpcIntervention then
        Theme:QueueNpcIntervention(spec)
    else
        Theme:ShowNpcGuide(spec)
    end
end

function LootTrackerUI:Init()
    if self.initialized then return end
    self.initialized = true
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("loottracker") then
        return
    end
    local s = ns.db and ns.db.settings
    if s and type(s.lootTrackerImportantOnlyDefault) == "boolean" then
        self.filterMode = s.lootTrackerImportantOnlyDefault and "important" or "all"
    end
    if ns.RegisterEvent then
        ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
            LootTrackerUI:SyncAutoVisibility()
        end)
    end
    if ns.On then
        ns:On("LOOT_TRACKER_FIRST_PROMPT", function(ctx)
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            LootTrackerUI:ShowIntroPrompt(ctx)
        end)
        ns:On("LOOT_TRACKER_UPDATED", function(reason)
            if reason == "CLEARED" then
                LootTrackerUI._needsScrollReset = true
            end
            LootTrackerUI:SyncAutoVisibility()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            LootTrackerUI:Refresh(reason == "CLEARED")
        end)
        ns:On("THEME_CHANGED", function()
            if self.frame and self.frame:IsShown() then
                LootTrackerUI:Refresh()
            end
        end)
        ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
            if self.frame and self.frame:IsShown() then
                LootTrackerUI:Refresh()
            end
        end)
        ns:On("SETTINGS_UPDATED", function()
            LootTrackerUI:SyncAutoVisibility()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            LootTrackerUI:Refresh()
        end)
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function()
            LootTrackerUI:SyncAutoVisibility()
        end)
    else
        self:SyncAutoVisibility()
    end
end
