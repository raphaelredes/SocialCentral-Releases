local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local QuickBar = ns.QuickBar
if not (QuickBar and QuickBar._modalExt) then return end
local _ext = QuickBar._modalExt
local ACTION_BY_ID = _ext.ACTION_BY_ID
local ACTION_CATALOG = _ext.ACTION_CATALOG
local QUICK_PRESETS = _ext.QUICK_PRESETS
local MAX_BUTTONS = _ext.MAX_BUTTONS
local MIN_BUTTONS = _ext.MIN_BUTTONS
local ICON_TEX = _ext.ICON_TEX
local WHITE8X8 = _ext.WHITE8X8
local GetSettingsTable = _ext.GetSettingsTable
local SyncSelectedListToSaved = _ext.SyncSelectedListToSaved

function QuickBar:_ensureCustomizeModalImpl()
    if self.customModal then
        return self.customModal
    end
    local Theme = ns.Theme
    if not Theme then return nil end

    local m = CreateFrame("Frame", "SocialCentralQuickBarCustomizeModal", UIParent, "BackdropTemplate")
    m:Hide()
    m:SetSize(532, 594)
    m:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    m:SetClampedToScreen(true)
    table.insert(UISpecialFrames, "SocialCentralQuickBarCustomizeModal")
    Theme:PrepareTopOverlayModal(m, 855)

    local sBg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
    sBg:SetAllPoints(m)
    sBg:SetTexture(WHITE8X8)
    sBg:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    m._solidOpaqueBg = sBg

    local hdr = CreateFrame("Frame", nil, m, "BackdropTemplate")
    hdr:SetPoint("TOPLEFT", 8, -8)
    hdr:SetPoint("TOPRIGHT", -8, -8)
    hdr:SetHeight(28)
    m.hdr = hdr

    local hIco = Theme:CreateOfficialPortrait(hdr, ICON_TEX, 22)
    hIco:SetPoint("LEFT", hdr, "LEFT", 6, 0)

    local closeBtn = Theme:CreateCloseButton(hdr, { size = 21, onClick = function() m:Hide() end })
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -4, 0)
    m.closeBtn = closeBtn

    local helpBtn = Theme:CreateHelpButton(
        hdr,
        L["Help: Quick Access Bar"],
        L["Lets you pick 5 to 10 1-click buttons and arrange the Quick Access Bar horizontally or vertically anywhere on screen, alongside a fixed Chromie button that stays pinned on the bar."],
        L["Check or uncheck buttons below (5 minimum, 10 maximum), use the Up/Down arrows to reorder, and switch Horizontal/Vertical anytime. Left-click Chromie at the end of the bar to open her Q&A chat, or Shift+Click / right-click her to toggle auto-tips."],
        16,
        { target = m }
    )
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    m.helpBtn = helpBtn

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleFs:SetPoint("LEFT", hIco, "RIGHT", 6, 0)
    titleFs:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)
    titleFs:SetText(L["Customize Quick Access Bar (5-10 Buttons)"])
    m.titleFs = titleFs

    Theme:MakeMovable(m, { key = "quick_bar_customizer", skipAutoRestore = true, handles = { hdr, m } })

    local ctrlBar = CreateFrame("Frame", nil, m, "BackdropTemplate")
    ctrlBar:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, -6)
    ctrlBar:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", 0, -6)
    ctrlBar:SetHeight(34)
    m.ctrlBar = ctrlBar

    local horizBtn = Theme:CreateButton(ctrlBar, 102, 22, L["Horizontal"], "default")
    Theme:AutoFitButton(horizBtn, 86, 14, 130)
    horizBtn:SetPoint("LEFT", ctrlBar, "LEFT", 8, 0)
    horizBtn:SetScript("OnClick", function() QuickBar:SetOrientation("horizontal") end)
    m.horizBtn = horizBtn

    local vertBtn = Theme:CreateButton(ctrlBar, 94, 22, L["Vertical"], "default")
    Theme:AutoFitButton(vertBtn, 78, 14, 120)
    vertBtn:SetPoint("LEFT", horizBtn, "RIGHT", 6, 0)
    vertBtn:SetScript("OnClick", function() QuickBar:SetOrientation("vertical") end)
    m.vertBtn = vertBtn

    local lockCb = CreateFrame("CheckButton", nil, ctrlBar, "UICheckButtonTemplate")
    lockCb:SetSize(22, 22)
    lockCb:SetPoint("LEFT", vertBtn, "RIGHT", 12, 0)
    local lockLbl = ctrlBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lockLbl:SetPoint("LEFT", lockCb, "RIGHT", 3, 0)
    lockLbl:SetPoint("RIGHT", ctrlBar, "RIGHT", -8, 0)
    lockLbl:SetJustifyH("LEFT")
    lockLbl:SetWordWrap(false)
    lockLbl:SetText(L["Lock bar position"])
    lockCb:SetScript("OnClick", function(selfCb)
        local nxt = selfCb:GetChecked() == true
        local s = ns.db and ns.db.settings
        if s then s.quickBarLocked = nxt end
        if SocialCentralDB and SocialCentralDB.settings then
            SocialCentralDB.settings.quickBarLocked = nxt
        end
        QuickBar:Refresh()
        ns:Emit("SETTINGS_UPDATED")
    end)
    m.lockCb = lockCb

    local presetRow = CreateFrame("Frame", nil, m)
    presetRow:SetPoint("TOPLEFT", ctrlBar, "BOTTOMLEFT", 0, -6)
    presetRow:SetPoint("TOPRIGHT", ctrlBar, "BOTTOMRIGHT", 0, -6)
    presetRow:SetHeight(24)
    m.presetBtns = {}
    local gapPre = 6
    local availPreW = 516 - ((#QUICK_PRESETS - 1) * gapPre)
    local perPreMaxW = math.floor(availPreW / math.max(1, #QUICK_PRESETS))
    local prevPreBtn = nil
    for _, pre in ipairs(QUICK_PRESETS) do
        local pid = pre.id
        local pBtn = Theme:CreateButton(presetRow, 140, 22, L[pre.labelKey] or pre.labelKey, "default")
        Theme:AutoFitButton(pBtn, 110, 12, perPreMaxW)
        if not prevPreBtn then
            pBtn:SetPoint("LEFT", presetRow, "LEFT", 0, 0)
        else
            pBtn:SetPoint("LEFT", prevPreBtn, "RIGHT", gapPre, 0)
        end
        pBtn:SetScript("OnClick", function()
            m._limitHint = nil
            QuickBar:ApplyPreset(pid)
        end)
        prevPreBtn = pBtn
        m.presetBtns[#m.presetBtns + 1] = pBtn
    end

    local countFs = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countFs:SetPoint("TOPLEFT", presetRow, "BOTTOMLEFT", 4, -8)
    countFs:SetJustifyH("LEFT")
    m.countFs = countFs

    local limitMsgFs = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    limitMsgFs:SetPoint("LEFT", countFs, "RIGHT", 10, 0)
    limitMsgFs:SetPoint("RIGHT", m, "RIGHT", -12, 0)
    limitMsgFs:SetJustifyH("RIGHT")
    limitMsgFs:SetTextColor(1.0, 0.72, 0.30)
    m.limitMsgFs = limitMsgFs

    local listBox = CreateFrame("Frame", nil, m, "BackdropTemplate")
    listBox:SetPoint("TOPLEFT", countFs, "BOTTOMLEFT", -4, -6)
    listBox:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -8, 42)
    m.listBox = listBox

    local resetBtn = Theme:CreateButton(m, 134, 24, L["Restore Defaults"], "default")
    Theme:AutoFitButton(resetBtn, 112, 16, 212)
    resetBtn:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 10, 10)
    resetBtn:SetScript("OnClick", function()
        m._limitHint = nil
        QuickBar:RestoreDefaultButtons()
        QuickBar:ResetPosition()
    end)
    m.resetBtn = resetBtn

    local doneBtn = Theme:CreateButton(m, 96, 24, L["Close"], "primary")
    Theme:AutoFitButton(doneBtn, 82, 16, 140)
    doneBtn:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -10, 10)
    doneBtn:SetScript("OnClick", function() m:Hide() end)
    m.doneBtn = doneBtn

    m.rows = {}
    local rowH = 26
    for i = 1, #ACTION_CATALOG do
        local r = CreateFrame("Frame", nil, listBox)
        r:SetPoint("TOPLEFT", listBox, "TOPLEFT", 6, -6 - ((i - 1) * (rowH + 1)))
        r:SetPoint("TOPRIGHT", listBox, "TOPRIGHT", -6, -6 - ((i - 1) * (rowH + 1)))
        r:SetHeight(rowH)

        local rBg = r:CreateTexture(nil, "BACKGROUND")
        rBg:SetAllPoints()
        rBg:SetTexture(WHITE8X8)
        rBg:SetVertexColor(1, 1, 1, (i % 2 == 0) and 0.035 or 0.015)

        local cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        cb:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.cb = cb

        local ordFs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ordFs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        ordFs:SetWidth(24)
        ordFs:SetJustifyH("CENTER")
        r.ordFs = ordFs

        local ico = r:CreateTexture(nil, "ARTWORK")
        ico:SetSize(18, 18)
        ico:SetPoint("LEFT", ordFs, "RIGHT", 2, 0)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.ico = ico

        local dnBtn = Theme:CreateButton(r, 22, 20, "v", "default")
        dnBtn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        r.dnBtn = dnBtn

        local upBtn = Theme:CreateButton(r, 22, 20, "^", "default")
        upBtn:SetPoint("RIGHT", dnBtn, "LEFT", -3, 0)
        r.upBtn = upBtn

        local titleTxt = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        titleTxt:SetPoint("TOPLEFT", ico, "TOPRIGHT", 8, 1)
        titleTxt:SetPoint("RIGHT", upBtn, "LEFT", -8, 0)
        titleTxt:SetJustifyH("LEFT")
        titleTxt:SetWordWrap(false)
        r.titleTxt = titleTxt

        local descTxt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        descTxt:SetPoint("BOTTOMLEFT", ico, "BOTTOMRIGHT", 8, -1)
        descTxt:SetPoint("RIGHT", upBtn, "LEFT", -8, 0)
        descTxt:SetJustifyH("LEFT")
        descTxt:SetWordWrap(false)
        descTxt:SetTextColor(0.68, 0.74, 0.82)
        r.descTxt = descTxt

        cb:SetScript("OnClick", function()
            local actId = r._actId
            if not actId then return end
            local cur = QuickBar:GetSelectedIds()
            local foundIdx = nil
            for k, v in ipairs(cur) do
                if v == actId then
                    foundIdx = k
                    break
                end
            end
            if foundIdx then
                if #cur <= MIN_BUTTONS then
                    m._limitHint = string.format(L["Minimum %d buttons required."], MIN_BUTTONS)
                    if m.RefreshRows then m.RefreshRows() end
                    return
                end
                table.remove(cur, foundIdx)
            else
                if #cur >= MAX_BUTTONS then
                    m._limitHint = string.format(L["Maximum %d buttons allowed."], MAX_BUTTONS)
                    if m.RefreshRows then m.RefreshRows() end
                    return
                end
                cur[#cur + 1] = actId
            end
            m._limitHint = nil
            SyncSelectedListToSaved(cur)
            QuickBar:Refresh()
            if m.RefreshRows then m.RefreshRows() end
        end)

        upBtn:SetScript("OnClick", function()
            local sIdx = r._selIdx
            if not (sIdx and sIdx > 1) then return end
            local cur = QuickBar:GetSelectedIds()
            cur[sIdx], cur[sIdx - 1] = cur[sIdx - 1], cur[sIdx]
            m._limitHint = nil
            SyncSelectedListToSaved(cur)
            QuickBar:Refresh()
            if m.RefreshRows then m.RefreshRows() end
        end)

        dnBtn:SetScript("OnClick", function()
            local sIdx = r._selIdx
            local cur = QuickBar:GetSelectedIds()
            if not (sIdx and sIdx < #cur) then return end
            cur[sIdx], cur[sIdx + 1] = cur[sIdx + 1], cur[sIdx]
            m._limitHint = nil
            SyncSelectedListToSaved(cur)
            QuickBar:Refresh()
            if m.RefreshRows then m.RefreshRows() end
        end)

        m.rows[i] = r
    end

    local function RebuildModalLayoutAndState()
        local selIds = QuickBar:GetSelectedIds()
        local posMap = {}
        for idx, id in ipairs(selIds) do
            posMap[id] = idx
        end

        local ordered = {}
        for _, id in ipairs(selIds) do
            if ACTION_BY_ID[id] then
                ordered[#ordered + 1] = ACTION_BY_ID[id]
            end
        end
        for _, act in ipairs(ACTION_CATALOG) do
            if not posMap[act.id] then
                ordered[#ordered + 1] = act
            end
        end

        local isVert = (QuickBar:GetOrientation() == "vertical")
        Theme:StyleButton(m.horizBtn, isVert and "default" or "primary")
        Theme:SetButtonActive(m.horizBtn, not isVert, isVert and "default" or "primary")
        Theme:StyleButton(m.vertBtn, isVert and "primary" or "default")
        Theme:SetButtonActive(m.vertBtn, isVert, isVert and "primary" or "default")

        local s = GetSettingsTable()
        m.lockCb:SetChecked(s and s.quickBarLocked == true)
        m.countFs:SetText(string.format(L["Selected: %d / %d (minimum %d)"], #selIds, MAX_BUTTONS, MIN_BUTTONS))
        m.limitMsgFs:SetText(m._limitHint or "")

        for i, act in ipairs(ordered) do
            local r = m.rows[i]
            local selIdx = posMap[act.id]
            local isSel = (selIdx ~= nil)
            r._actId = act.id
            r._selIdx = selIdx
            r.cb:SetChecked(isSel)
            r.ordFs:SetText(isSel and ("|cff2ecc71#" .. tostring(selIdx) .. "|r") or "|cff666d78--|r")
            r.ico:SetTexture(act.icon)
            local tc = Theme and Theme.ResolveIconTexCoord and Theme:ResolveIconTexCoord(act.icon)
            if tc then
                r.ico:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
            else
                r.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            r.titleTxt:SetText(L[act.nameKey] or act.nameKey)
            r.descTxt:SetText(L[act.descKey] or act.descKey)

            r.upBtn:SetShown(isSel)
            r.dnBtn:SetShown(isSel)
            r.upBtn:SetEnabled(isSel and selIdx > 1)
            r.dnBtn:SetEnabled(isSel and selIdx < #selIds)
            Theme:StyleButton(r.upBtn, "default")
            Theme:StyleButton(r.dnBtn, "default")
        end
    end

    m.RefreshRows = RebuildModalLayoutAndState
    self.customModal = m
    return m
end
