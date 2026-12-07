local ADDON_NAME, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Compat = ns.Compat
local Safe = ns.Safe

-- Group Loot & Split-Piece Tracker UI for SocialCentral (WoW: Forever 16001).
-- Displays every party/raid drop, chest pickup, quest piece & key alongside its current holder,
-- surfaces split combinable item warnings (e.g. Uldaman Shaft of Tsol + Gni'kiv Medallion),
-- and hosts Chromie's first-run opt-in intro dialog.
local LootTrackerUI = {
    initialized = false,
    frame = nil,
    viewMode = "items",     -- "items" | "players"
    filterMode = "important", -- "important" | "all"
    searchQuery = "",
    playerFilterLk = nil,
    playerFilterName = nil,
}
ns.LootTrackerUI = LootTrackerUI
table.insert(ns.modules, LootTrackerUI)

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_TRACKER = "Interface\\Icons\\INV_Misc_Bag_10_Blue"
local ICON_LOCKED = "Interface\\Buttons\\LockButton-Locked-Up"
local ICON_UNLOCKED = "Interface\\Buttons\\LockButton-Unlocked-Up"
local ICON_SETTINGS = "Interface\\Buttons\\UI-OptionsButton"
local ICON_CLEAR = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local ICON_DEFAULT = "Interface\\Icons\\INV_Misc_QuestionMark"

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
    end
    return "|cff9da7b5" .. L["Loot"] .. "|r"
end

local function ApplyDefaultWindowPlacement(win)
    if not (win and UIParent) then return end
    win:ClearAllPoints()
    win:SetPoint("TOP", UIParent, "TOP", 260, -140)
end

local function ShowItemTooltipSafe(owner, itemLink, itemID)
    if not (owner and GameTooltip) then return end
    local ref = (itemLink and itemLink ~= "" and itemLink) or (itemID and ("item:" .. tostring(itemID)))
    if not ref then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    pcall(GameTooltip.SetHyperlink, GameTooltip, ref)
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
                    LootTrackerUI:Refresh()
                end)
            else
                root:CreateButton(string.format(L["Filter drops held by %s"], tostring(rec.holderName or "?")), function()
                    LootTrackerUI.viewMode = "items"
                    LootTrackerUI.playerFilterLk = rec.holderLk
                    LootTrackerUI.playerFilterName = rec.holderName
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

local function UpdateWindowThemeAndFonts(f)
    local Theme = GetTheme()
    if not (f and Theme) then return end
    local p = Theme:GetPalette()
    local wBg = (p and p.windowBg) or { 0.08, 0.08, 0.09, 1.0 }
    if f._solidOpaqueBg then
        f._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
    end
    Theme:ApplyBackdrop(f, "window", p)
    local hdrBg = (p and p.headerBg) or { 0.11, 0.10, 0.09, 1.0 }
    if f.header and f.header._bg then
        f.header._bg:SetVertexColor(hdrBg[1], hdrBg[2], hdrBg[3], 0.94)
    end
    local divC = (p and (p.surfaceBorder or p.windowBorder)) or { 0.35, 0.32, 0.24, 1.0 }
    if f.header and f.header._div then
        f.header._div:SetVertexColor(divC[1], divC[2], divC[3], 0.55)
    end
    if f.alertCard then
        Theme:ApplyBackdrop(f.alertCard, "surface", p)
    end
    if f.disabledCard then
        Theme:ApplyBackdrop(f.disabledCard, "surface", p)
    end

    if f.titleFs then
        f.titleFs:SetFontObject(GetFontObjectSafe("title"))
        local gold = (p and (p.textGold or p.accent)) or { 1.0, 0.84, 0.28 }
        f.titleFs:SetTextColor(gold[1], gold[2], gold[3])
    end
    if f.summaryFs then f.summaryFs:SetFontObject(GetFontObjectSafe("caption")) end
    if f.disabledLbl then f.disabledLbl:SetFontObject(GetFontObjectSafe("body")) end
    if f.emptyLbl then f.emptyLbl:SetFontObject(GetFontObjectSafe("body")) end

    Theme:StyleButton(f.closeBtn, "default")
    Theme:StyleButton(f.lockBtn, "default")
    Theme:StyleButton(f.clearBtn, "default")
    Theme:StyleButton(f.settingsBtn, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    if f.enableNowBtn then
        Theme:StyleButton(f.enableNowBtn, "primary")
        Theme:AutoFitButton(f.enableNowBtn, 118, 18, 220)
    end
    if f.viewItemsBtn then
        Theme:StyleButton(f.viewItemsBtn, "tab")
        Theme:SetButtonActive(f.viewItemsBtn, LootTrackerUI.viewMode ~= "players", "tab")
        Theme:AutoFitButton(f.viewItemsBtn, 72, 16, 150)
    end
    if f.viewPlayersBtn then
        Theme:StyleButton(f.viewPlayersBtn, "tab")
        Theme:SetButtonActive(f.viewPlayersBtn, LootTrackerUI.viewMode == "players", "tab")
        Theme:AutoFitButton(f.viewPlayersBtn, 86, 16, 170)
    end
    if f.filterImpBtn then
        Theme:StyleButton(f.filterImpBtn, "tab")
        Theme:SetButtonActive(f.filterImpBtn, LootTrackerUI.filterMode ~= "all", "tab")
        Theme:AutoFitButton(f.filterImpBtn, 86, 16, 160)
    end
    if f.filterAllBtn then
        Theme:StyleButton(f.filterAllBtn, "tab")
        Theme:SetButtonActive(f.filterAllBtn, LootTrackerUI.filterMode == "all", "tab")
        Theme:AutoFitButton(f.filterAllBtn, 58, 16, 120)
    end
    if f.clearPlayerFilterBtn then
        Theme:StyleButton(f.clearPlayerFilterBtn, "danger")
        Theme:AutoFitButton(f.clearPlayerFilterBtn, 80, 14, 180)
    end
    if f.searchBox and Theme.StyleEditBox then
        Theme:StyleEditBox(f.searchBox, p)
    end
    if f.scroll then
        local scaledRowH = math.max(44, math.ceil(GetActiveBodyFontSize() * 2 + 18))
        if f.scroll.SetRowHeight then
            f.scroll:SetRowHeight(scaledRowH)
        end
        if f.scroll.RefreshTheme then
            f.scroll:RefreshTheme()
        end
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

local function ReflowTopControls(f)
    if not f then return end
    local fSz = GetActiveBodyFontSize()
    local btnH = math.max(22, math.ceil(fSz + 8))
    local ctrlBar = f.ctrlBar
    if not ctrlBar then return end
    local maxW = math.max(280, math.floor((ctrlBar:GetWidth() or f:GetWidth() or 430) - 8))

    if f.viewItemsBtn then f.viewItemsBtn:SetHeight(btnH) end
    if f.viewPlayersBtn then f.viewPlayersBtn:SetHeight(btnH) end
    if f.filterImpBtn then f.filterImpBtn:SetHeight(btnH) end
    if f.filterAllBtn then f.filterAllBtn:SetHeight(btnH) end
    if f.clearPlayerFilterBtn then f.clearPlayerFilterBtn:SetHeight(btnH) end

    local pills = {}
    if f.viewItemsBtn then pills[#pills + 1] = f.viewItemsBtn end
    if f.viewPlayersBtn then pills[#pills + 1] = f.viewPlayersBtn end
    if f.filterImpBtn then pills[#pills + 1] = f.filterImpBtn end
    if f.filterAllBtn then pills[#pills + 1] = f.filterAllBtn end
    if f.clearPlayerFilterBtn and f.clearPlayerFilterBtn:IsShown() then
        pills[#pills + 1] = f.clearPlayerFilterBtn
    end

    local x, y = 0, 0
    for _, btn in ipairs(pills) do
        local bw = math.min(maxW, math.max(54, math.ceil(btn:GetWidth() or 80)))
        if x > 0 and (x + bw) > maxW then
            x = 0
            y = y - (btnH + 4)
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", ctrlBar, "TOPLEFT", x, y)
        x = x + bw + 5
    end
    local searchY = y - (btnH + 6)
    local searchH = math.max(22, math.ceil(fSz + 9))
    if f.searchBox then
        f.searchBox:ClearAllPoints()
        f.searchBox:SetPoint("TOPLEFT", ctrlBar, "TOPLEFT", 0, searchY)
        f.searchBox:SetPoint("TOPRIGHT", ctrlBar, "TOPRIGHT", 0, searchY)
        f.searchBox:SetHeight(searchH)
    end
    ctrlBar:SetHeight(math.abs(searchY) + searchH + 4)
end

local function CreateLedgerRow(parent, _, _, Theme)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local icoBtn = CreateFrame("Button", nil, row)
    icoBtn:SetSize(28, 28)
    icoBtn:SetPoint("LEFT", row, "LEFT", 8, 0)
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
        ShowItemTooltipSafe(selfBtn, row._itemLink, row._itemID)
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

    local div = row:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 0)
    div:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 0)
    div:SetTexture(WHITE8X8)
    div:SetVertexColor(0.28, 0.30, 0.36, 0.35)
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
            ShowItemTooltipSafe(selfRow, selfRow._itemLink, selfRow._itemID)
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

local function UpdateLedgerRow(row, item)
    row.topTitle:SetFontObject(GetFontObjectSafe("body"))
    row.subLine:SetFontObject(GetFontObjectSafe("caption"))
    row.rightMeta:SetFontObject(GetFontObjectSafe("caption"))
    row.subRightMeta:SetFontObject(GetFontObjectSafe("caption"))

    if item and item._isPlayerGroup then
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

        local specTxt = (item.specialCount and item.specialCount > 0) and string.format("|cffffb833%d %s|r  ", item.specialCount, L["Key/Piece"]) or ""
        local countTxt = (item.totalItems == 1) and L["1 item"] or string.format(L["%d items"], item.totalItems or 0)
        row.rightMeta:SetText(specTxt .. "|cff9da7b5" .. countTxt .. "|r")

        local previewNames = {}
        for idx = 1, math.min(3, #(item.items or {})) do
            local it = item.items[idx]
            local qtyS = (it.count and it.count > 1) and (" x" .. tostring(it.count)) or ""
            previewNames[#previewNames + 1] = QualityHex(it.quality) .. tostring(it.itemName or "?") .. "|r" .. qtyS
        end
        if #(item.items or {}) > 3 then
            previewNames[#previewNames + 1] = "|cff9da7b5+" .. tostring(#item.items - 3) .. "|r"
        end
        row.subLine:SetText(table.concat(previewNames, ", "))
        row.subRightMeta:SetText(FormatClockTime(item.latestTs))
        return
    end

    row._isPlayerGroupRow = false
    row._playerData = nil
    row._itemData = item
    row._itemLink = item.itemLink
    row._itemID = item.itemID
    row.icoBtn._tex:SetTexture(item.texture or ICON_DEFAULT)

    local qtyTxt = (item.count and item.count > 1) and (" |cffffffffx" .. tostring(item.count) .. "|r") or ""
    local flagTxt = ""
    if item.isSpecial then
        flagTxt = "|cffffb833[" .. (item.keyZone or L["Key/Piece"]) .. "]|r "
    elseif item.isQuest then
        flagTxt = "|cffffea70[" .. L["Quest"] .. "]|r "
    end
    row.topTitle:SetText(flagTxt .. QualityHex(item.quality) .. tostring(item.itemName or "?") .. "|r" .. qtyTxt)
    row.rightMeta:SetText(SourceBadgeText(item))

    local clsHex = (item.holderClass and Compat and Compat.ClassHex and Compat.ClassHex(item.holderClass)) or "|cffe2e8f0"
    local meTag = item.isSelf and (" |cffffea70(" .. L["You"] .. ")|r") or ""
    local bossPart = (item.bossName and item.bossName ~= "") and (" · |cff9da7b5" .. item.bossName .. "|r") or ""
    row.subLine:SetText("|cff9da7b5" .. L["Held by:"] .. "|r " .. clsHex .. tostring(item.holderName or "?") .. "|r" .. meTag .. bossPart)
    row.subRightMeta:SetText("|cff8b949e" .. FormatClockTime(item.ts) .. "|r")
end

local function EnsureAlertRows(alertCard, Theme)
    if alertCard._rows then return alertCard._rows end
    alertCard._rows = {}
    for idx = 1, 3 do
        local r = CreateFrame("Frame", nil, alertCard, "BackdropTemplate")
        r:SetPoint("TOPLEFT", alertCard, "TOPLEFT", 6, -4)
        r:SetPoint("TOPRIGHT", alertCard, "TOPRIGHT", -6, -4)
        r:SetHeight(42)
        r:Hide()
        local ico = r:CreateTexture(nil, "ARTWORK")
        ico:SetSize(22, 22)
        ico:SetPoint("LEFT", r, "LEFT", 6, 0)
        ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.ico = ico

        local announceBtn = Theme:CreateButton(r, 88, 20, L["Notify /p"], "default")
        Theme:AutoFitButton(announceBtn, 72, 14, 130)
        announceBtn:SetPoint("RIGHT", r, "RIGHT", -6, 0)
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
        hdrFs:SetPoint("TOPLEFT", ico, "TOPRIGHT", 8, -3)
        hdrFs:SetPoint("RIGHT", announceBtn, "LEFT", -8, 0)
        hdrFs:SetJustifyH("LEFT")
        hdrFs:SetWordWrap(false)
        r.hdrFs = hdrFs

        local descFs = r:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
        descFs:SetPoint("BOTTOMLEFT", ico, "BOTTOMRIGHT", 8, 3)
        descFs:SetPoint("RIGHT", announceBtn, "LEFT", -8, 0)
        descFs:SetJustifyH("LEFT")
        descFs:SetWordWrap(true)
        r.descFs = descFs

        alertCard._rows[idx] = r
    end
    return alertCard._rows
end

local function RenderAlertPanel(f, statuses)
    local alertCard = f.alertCard
    local Theme = GetTheme()
    if not (alertCard and Theme) then return 0 end
    if type(statuses) ~= "table" or #statuses == 0 then
        alertCard:Hide()
        alertCard:SetHeight(1)
        return 0
    end
    local rows = EnsureAlertRows(alertCard, Theme)
    local p = Theme:GetPalette()
    local shownCount = math.min(#statuses, 3)
    local totalH = 8
    local prevRow = nil
    local fSz = GetActiveBodyFontSize()
    local availW = math.max(180, (alertCard:GetWidth() or f:GetWidth() or 420) - 135)

    for idx = 1, 3 do
        local r = rows[idx]
        local st = (idx <= shownCount) and statuses[idx] or nil
        if st then
            r.hdrFs:SetFontObject(GetFontObjectSafe("body"))
            r.descFs:SetFontObject(GetFontObjectSafe("caption"))
            Theme:StyleButton(r.announceBtn, st.state == "SPLIT" and "primary" or "default")
            Theme:AutoFitButton(r.announceBtn, 72, 14, 130)
            r.announceBtn._setStatus = st
            r.ico:SetTexture(st.alertIcon or ICON_TRACKER)

            local stateBadge = ""
            if st.state == "SPLIT" then
                stateBadge = "|cffff5555[" .. L["SPLIT!"] .. "]|r "
            elseif st.state == "COMBINED" then
                stateBadge = "|cff4ade80[" .. L["Ready"] .. "]|r "
            elseif st.state == "PARTIAL" then
                stateBadge = string.format("|cffffd24d[%d/%d]|r ", #(st.heldParts or {}), st.totalParts or 2)
            elseif st.state == "KEY_HELD" then
                stateBadge = "|cff58a6ff[" .. L["Key"] .. "]|r "
            end
            r.hdrFs:SetText(stateBadge .. "|cffe6edf3" .. tostring(L[st.titleKey] or st.id) .. "|r")

            local descText = ""
            if st.state == "SPLIT" then
                descText = "|cffffb86c" .. tostring(st.shortBreakdown or "") .. "|r"
            elseif st.state == "COMBINED" then
                local clsHex = (st.soleHolderClass and Compat and Compat.ClassHex and Compat.ClassHex(st.soleHolderClass)) or "|cff4ade80"
                descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r · " .. tostring(L[st.purposeKey] or "")
            elseif st.state == "PARTIAL" then
                local clsHex = (st.soleHolderClass and Compat and Compat.ClassHex and Compat.ClassHex(st.soleHolderClass)) or "|cffffea70"
                descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r: " .. table.concat(st.heldNames or {}, ", ")
                    .. " |cff9da7b5(" .. L["Missing:"] .. " " .. table.concat(st.missingNames or {}, ", ") .. ")|r"
            else
                local clsHex = (st.soleHolderClass and Compat and Compat.ClassHex and Compat.ClassHex(st.soleHolderClass)) or "|cffe6edf3"
                descText = clsHex .. tostring(st.soleHolderName or "?") .. "|r · |cff9da7b5" .. tostring(L[st.purposeKey] or "") .. "|r"
            end
            r.descFs:SetWidth(availW)
            r.descFs:SetText(descText)
            local dH = math.max(14, math.ceil((r.descFs.GetStringHeight and r.descFs:GetStringHeight()) or fSz))
            local rowH = math.max(38, math.ceil(fSz + dH + 14))
            r:SetHeight(rowH)
            r:ClearAllPoints()
            if prevRow then
                r:SetPoint("TOPLEFT", prevRow, "BOTTOMLEFT", 0, -4)
                r:SetPoint("TOPRIGHT", prevRow, "BOTTOMRIGHT", 0, -4)
                totalH = totalH + 4
            else
                r:SetPoint("TOPLEFT", alertCard, "TOPLEFT", 6, -4)
                r:SetPoint("TOPRIGHT", alertCard, "TOPRIGHT", -6, -4)
            end
            Theme:ApplyBackdrop(r, "inset", p)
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

local function ConfigureLootTrackerWindowLayer(f)
    if not f then return end
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(340)
    if f.SetToplevel then
        f:SetToplevel(true)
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
    if f.closeBtn and f.closeBtn.SetFrameLevel then
        f.closeBtn:SetFrameLevel(354)
    end
end

function LootTrackerUI:EnsureWindow()
    if self.frame then return self.frame end
    local Theme = GetTheme()
    if not Theme then return nil end

    local f = CreateFrame("Frame", "SocialCentralLootTrackerFrame", UIParent, "BackdropTemplate")
    f:Hide()
    f:SetSize(442, 430)
    ApplyDefaultWindowPlacement(f)
    f:SetClampedToScreen(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(388, 290, 680, 680)
    elseif f.SetMinResize and f.SetMaxResize then
        f:SetMinResize(388, 290)
        f:SetMaxResize(680, 680)
    end
    f:EnableMouse(true)
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "SocialCentralLootTrackerFrame")
    end
    ConfigureLootTrackerWindowLayer(f)

    local sBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    sBg:SetAllPoints(f)
    sBg:SetTexture(WHITE8X8)
    sBg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    f._solidOpaqueBg = sBg

    local hdr = CreateFrame("Frame", nil, f)
    hdr:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    hdr:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    hdr:SetHeight(32)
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

    local hIco = hdr:CreateTexture(nil, "ARTWORK")
    hIco:SetSize(18, 18)
    hIco:SetPoint("LEFT", hdr, "LEFT", 8, 0)
    hIco:SetTexture(ICON_TRACKER)
    hIco:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local closeBtn = Theme:CreateButton(hdr, 22, 20, "X", "default")
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -6, 0)
    closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)
    f.closeBtn = closeBtn

    local helpBtn = Theme:CreateHelpButton(
        hdr,
        L["Help: Group Loot & Key Item Tracker"],
        L["Shows every drop, chest pickup, quest piece, dungeon key, and trade inside your group together with who currently holds it — and warns right away if combinable items (like Uldaman's Shaft of Tsol + Gni'kiv Medallion) go to different players."],
        L["Switch between 'By Item' and 'By Player', click 'All' if you want common white pickups too, click Notify /p on split alerts to warn your party safely, or disable anytime via Settings or WoW's Esc -> AddOns window."],
        16,
        {
            target = f,
            steps = {
                {
                    title = L["1. Split Piece & Key Alerts"],
                    tag = "1/4 · " .. L["Alerts"],
                    text = L["Automatically highlights combinable quest items (Uldaman, Maraudon, UBRS...) and dungeon keys so the whole party sees who holds each half before anyone gets locked out."],
                    target = function() return (f.alertCard and f.alertCard:IsShown() and f.alertCard) or hdr end,
                },
                {
                    title = L["2. Views, Filters & Search"],
                    tag = "2/4 · " .. L["Filters"],
                    text = L["Switch between By Item and By Player, toggle Important (Quest/Keys/Green+) vs All Drops, or type any player or item name to search live."],
                    target = function() return f.ctrlBar or hdr end,
                },
                {
                    title = L["3. Click Player or Item Actions"],
                    tag = "3/4 · " .. L["Held Loot"],
                    text = L["Hover items for full tooltips, Shift+Click to link in chat, or right-click any row to whisper the current holder or filter to all items they picked up."],
                    target = function() return (f.scroll and f.scroll.container) or f end,
                },
                {
                    title = L["4. Clear, Lock & Module Toggle"],
                    tag = "4/4 · " .. L["Settings"],
                    text = L["Use Clear to reset the current run, Lock to anchor the window, or Settings to adjust alerts or turn this module off."],
                    target = hdr,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -3, 0)
    f.helpBtn = helpBtn

    local lockBtn = Theme:CreateButton(hdr, 22, 20, "", "default")
    lockBtn:SetPoint("RIGHT", helpBtn, "LEFT", -3, 0)
    local lockIco = lockBtn:CreateTexture(nil, "OVERLAY")
    lockIco:SetSize(13, 13)
    lockIco:SetPoint("CENTER")
    lockBtn._ico = lockIco
    lockBtn:SetScript("OnClick", function()
        if ns.db and ns.db.settings then
            ns.db.settings.lootTrackerWindowLock = not (ns.db.settings.lootTrackerWindowLock == true)
            SyncLockVisual(f)
            if ns.Emit then ns:Emit("SETTINGS_UPDATED") end
        end
    end)
    lockBtn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Lock / Unlock Window"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Prevents accidental dragging during dungeon pulls."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    lockBtn:SetScript("OnLeave", HideTooltipSafe)
    f.lockBtn = lockBtn

    local clearBtn = Theme:CreateButton(hdr, 22, 20, "", "default")
    clearBtn:SetPoint("RIGHT", lockBtn, "LEFT", -3, 0)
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
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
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
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["Group Loot Tracker Settings"], 1.0, 0.85, 0.30)
            GameTooltip:AddLine(L["Configure alerts, default filters, or disable this module."], 0.88, 0.92, 0.96, true)
            GameTooltip:Show()
        end
    end)
    settingsBtn:SetScript("OnLeave", HideTooltipSafe)
    f.settingsBtn = settingsBtn

    local summaryFs = hdr:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("caption"))
    summaryFs:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
    summaryFs:SetJustifyH("RIGHT")
    summaryFs:SetWordWrap(false)
    f.summaryFs = summaryFs

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("title"))
    titleFs:SetPoint("LEFT", hIco, "RIGHT", 6, 0)
    titleFs:SetPoint("RIGHT", summaryFs, "LEFT", -6, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)
    titleFs:SetText(L["Group Loot Tracker"])
    f.titleFs = titleFs

    -- Movable window anchored cleanly by TOP (Rule #0: ONLY HookScript!)
    Theme:MakeMovable(f, {
        key = "loot_tracker_window",
        anchor = "TOP",
        handles = { hdr, f },
        allowLockedRestore = true,
        onReset = ApplyDefaultWindowPlacement,
    })

    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 6, -6)
    body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 8)
    f.body = body

    local disabledCard = CreateFrame("Frame", nil, body, "BackdropTemplate")
    disabledCard:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    disabledCard:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    disabledCard:SetHeight(58)
    disabledCard:Hide()
    local enableNowBtn = Theme:CreateButton(disabledCard, 136, 22, L["Enable Tracker"], "primary")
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
        LootTrackerUI:Refresh()
    end)
    local disabledLbl = disabledCard:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("body"))
    disabledLbl:SetPoint("LEFT", disabledCard, "LEFT", 10, 0)
    disabledLbl:SetPoint("RIGHT", enableNowBtn, "LEFT", -10, 0)
    disabledLbl:SetJustifyH("LEFT")
    disabledLbl:SetWordWrap(true)
    disabledLbl:SetText(L["Group Loot Tracker is paused. Click Enable to track who picks up every drop, quest piece, and key."])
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
    ctrlBar:SetPoint("TOPLEFT", alertCard, "BOTTOMLEFT", 0, -6)
    ctrlBar:SetPoint("TOPRIGHT", alertCard, "BOTTOMRIGHT", 0, -6)
    ctrlBar:SetHeight(56)
    f.ctrlBar = ctrlBar

    local viewItemsBtn = Theme:CreateButton(ctrlBar, 82, 22, L["By Item"], "tab")
    viewItemsBtn:SetScript("OnClick", function()
        LootTrackerUI.viewMode = "items"
        LootTrackerUI:Refresh()
    end)
    f.viewItemsBtn = viewItemsBtn

    local viewPlayersBtn = Theme:CreateButton(ctrlBar, 96, 22, L["By Player"], "tab")
    viewPlayersBtn:SetScript("OnClick", function()
        LootTrackerUI.viewMode = "players"
        LootTrackerUI:Refresh()
    end)
    f.viewPlayersBtn = viewPlayersBtn

    local filterImpBtn = Theme:CreateButton(ctrlBar, 102, 22, L["Important"], "tab")
    filterImpBtn:SetScript("OnClick", function()
        LootTrackerUI.filterMode = "important"
        LootTrackerUI:Refresh()
    end)
    f.filterImpBtn = filterImpBtn

    local filterAllBtn = Theme:CreateButton(ctrlBar, 62, 22, L["All"], "tab")
    filterAllBtn:SetScript("OnClick", function()
        LootTrackerUI.filterMode = "all"
        LootTrackerUI:Refresh()
    end)
    f.filterAllBtn = filterAllBtn

    local clearPlayerFilterBtn = Theme:CreateButton(ctrlBar, 112, 22, "", "danger")
    clearPlayerFilterBtn:Hide()
    clearPlayerFilterBtn:SetScript("OnClick", function()
        LootTrackerUI.playerFilterLk = nil
        LootTrackerUI.playerFilterName = nil
        LootTrackerUI:Refresh()
    end)
    f.clearPlayerFilterBtn = clearPlayerFilterBtn

    local searchBox = Theme:CreateEditBox(ctrlBar, 260, 22, L["Search item or player name..."])
    searchBox:HookScript("OnTextChanged", function(selfEd)
        LootTrackerUI.searchQuery = (selfEd.GetText and selfEd:GetText()) or ""
        LootTrackerUI:Refresh()
    end)
    f.searchBox = searchBox

    local listHolder = CreateFrame("Frame", nil, body)
    listHolder:SetPoint("TOPLEFT", ctrlBar, "BOTTOMLEFT", 0, -4)
    listHolder:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 10)
    f.listHolder = listHolder

    local emptyLbl = listHolder:CreateFontString(nil, "OVERLAY", GetFontObjectSafe("body"))
    emptyLbl:SetPoint("TOPLEFT", listHolder, "TOPLEFT", 10, -12)
    emptyLbl:SetPoint("TOPRIGHT", listHolder, "TOPRIGHT", -10, -12)
    emptyLbl:SetJustifyH("LEFT")
    emptyLbl:SetWordWrap(true)
    emptyLbl:Hide()
    f.emptyLbl = emptyLbl

    local scroll = Theme:CreateScrollList(listHolder, 44, CreateLedgerRow, UpdateLedgerRow)
    scroll.container:SetAllPoints(listHolder)
    f.scroll = scroll

    local resizeGrip = CreateFrame("Button", nil, f)
    resizeGrip:SetSize(14, 14)
    resizeGrip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    resizeGrip:SetFrameLevel(365)
    local gripTex = resizeGrip:CreateTexture(nil, "OVERLAY")
    gripTex:SetAllPoints()
    gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeGrip:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" and f.StartSizing then
            f._scResizing = true
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeGrip:SetScript("OnMouseUp", function()
        if f.StopMovingOrSizing then
            f:StopMovingOrSizing()
        end
        f._scResizing = false
        ReflowTopControls(f)
    end)

    f:HookScript("OnSizeChanged", function(selfF)
        ReflowTopControls(selfF)
        if not selfF._scResizing then
            LootTrackerUI:Refresh()
        end
    end)
    f:HookScript("OnShow", function(selfF)
        if Theme and Theme.HasSavedWindowPosition and Theme:HasSavedWindowPosition("loot_tracker_window") then
            Theme:RestoreWindowPosition(selfF, "loot_tracker_window", false, { allowLockedRestore = true })
        end
        SyncLockVisual(selfF)
        UpdateWindowThemeAndFonts(selfF)
        LootTrackerUI:Refresh()
    end)

    self.frame = f
    return f
end

function LootTrackerUI:Refresh()
    local f = self.frame
    if not (f and f:IsShown()) then return end

    SyncLockVisual(f)
    UpdateWindowThemeAndFonts(f)

    local tracker = ns.LootTracker
    local isOn = tracker and tracker.IsEnabled and tracker:IsEnabled() or false

    if f.clearPlayerFilterBtn then
        if self.playerFilterLk and self.playerFilterName then
            local Theme = GetTheme()
            if Theme and Theme.SetButtonText then
                Theme:SetButtonText(f.clearPlayerFilterBtn, string.format(L["Player: %s x"], self.playerFilterName))
                Theme:AutoFitButton(f.clearPlayerFilterBtn, 86, 16, 200)
            end
            f.clearPlayerFilterBtn:Show()
        else
            f.clearPlayerFilterBtn:Hide()
        end
    end

    local topAnchor = nil
    if not isOn then
        local addonOff = Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("loottracker")
        if f.disabledLbl then
            f.disabledLbl:SetText(addonOff
                and L["Disabled in WoW AddOns window (re-check SocialCentral_LootTracker or click the box above to enable & reload)."]
                or L["Group Loot Tracker is paused. Click Enable to track who picks up every drop, quest piece, and key."])
        end
        if f.enableNowBtn then
            f.enableNowBtn:SetHeight(math.max(22, math.ceil(GetActiveBodyFontSize() + 9)))
        end
        f.disabledCard:ClearAllPoints()
        f.disabledCard:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
        f.disabledCard:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
        local lblH = (f.disabledLbl and f.disabledLbl.GetStringHeight and f.disabledLbl:GetStringHeight()) or 32
        f.disabledCard:SetHeight(math.max(58, math.ceil(lblH + 22)))
        f.disabledCard:Show()
        f.alertCard:Hide()
        topAnchor = f.disabledCard
    else
        f.disabledCard:Hide()
        local statuses = (tracker and tracker.GetSplitSetStatuses) and tracker:GetSplitSetStatuses() or {}
        f.alertCard:ClearAllPoints()
        f.alertCard:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
        f.alertCard:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
        local ah = RenderAlertPanel(f, statuses)
        if ah > 0 then
            topAnchor = f.alertCard
        end
    end

    f.ctrlBar:ClearAllPoints()
    if topAnchor then
        f.ctrlBar:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", 0, -6)
        f.ctrlBar:SetPoint("TOPRIGHT", topAnchor, "BOTTOMRIGHT", 0, -6)
    else
        f.ctrlBar:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, 0)
        f.ctrlBar:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, 0)
    end
    ReflowTopControls(f)

    local totalCnt, impCnt = 0, 0
    if tracker and tracker.GetCounts then
        totalCnt, impCnt = tracker:GetCounts()
    end
    if f.summaryFs then
        f.summaryFs:SetText(string.format("|cff9da7b5%d / %d|r", impCnt or 0, totalCnt or 0))
    end

    local data = {}
    if isOn and tracker then
        if self.viewMode == "players" then
            local pRows = tracker:GetPlayerSummaries(self.filterMode, self.searchQuery)
            for _, pRow in ipairs(pRows) do
                local copy = {}
                for k, v in pairs(pRow) do copy[k] = v end
                copy._isPlayerGroup = true
                data[#data + 1] = copy
            end
        else
            data = tracker:GetSessionItems(self.filterMode, self.searchQuery, self.playerFilterLk)
        end
    end

    local bodySz = GetActiveBodyFontSize()
    if f.scroll then
        f.scroll.rowHeight = math.max(42, math.ceil((bodySz * 2) + 18))
        if #data == 0 then
            f.scroll:SetData({}, "", false)
            local emptyTxt
            if not isOn then
                emptyTxt = L["Enable Group Loot Tracker above to record every drop, chest pickup, quest piece, and key in your group."]
            elseif (self.searchQuery or "") ~= "" then
                emptyTxt = L["No drops or players match your current filter."]
            elseif totalCnt > 0 and self.filterMode == "important" then
                emptyTxt = L["No quest pieces, keys, or green+ drops recorded yet in this session (click 'All' to view common white pickups too)."]
            else
                emptyTxt = L["Waiting for group loot drops, chest pickups, or quest pieces in this session..."]
            end
            f.emptyLbl:SetText("|cff9da7b5" .. emptyTxt .. "|r")
            f.emptyLbl:Show()
        else
            f.emptyLbl:Hide()
            f.scroll:SetData(data, "", true)
        end
    end
end

function LootTrackerUI:OpenWindow()
    local f = self:EnsureWindow()
    if not f then return nil end
    ConfigureLootTrackerWindowLayer(f)
    f:Show()
    self:Refresh()
    if f.Raise then f:Raise() end
    return f
end

function LootTrackerUI:CloseWindow()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    end
end

function LootTrackerUI:ToggleWindow()
    if self.frame and self.frame:IsShown() then
        self:CloseWindow()
    else
        self:OpenWindow()
    end
end

function LootTrackerUI:ShowIntroPrompt(ctx)
    local Theme = GetTheme()
    if not (Theme and (Theme.QueueNpcIntervention or Theme.ShowNpcGuide)) then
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
                text = L["Want SocialCentral to track who picked up every item, chest drop, quest piece, and dungeon key in your party — and warn you right away if split combinable pieces (like Uldaman's Shaft of Tsol + Gni'kiv Medallion) go to different players?"]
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
    if ns.On then
        ns:On("LOOT_TRACKER_FIRST_PROMPT", function(ctx)
            LootTrackerUI:ShowIntroPrompt(ctx)
        end)
        ns:On("LOOT_TRACKER_UPDATED", function()
            LootTrackerUI:Refresh()
        end)
        ns:On("THEME_CHANGED", function()
            LootTrackerUI:Refresh()
        end)
        ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
            LootTrackerUI:Refresh()
        end)
        ns:On("SETTINGS_UPDATED", function()
            LootTrackerUI:Refresh()
        end)
    end
end
