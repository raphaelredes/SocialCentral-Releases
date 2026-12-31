local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local Compat = ns.Compat
local Safe = ns.Safe
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Theme = ns.Theme
local UI = ns.UI
if not (UI and UI._modalExt) then return end
local _ext = UI._modalExt
local WHITE8X8 = _ext.WHITE8X8
local AddHelp = _ext.AddHelp
local PrepareTopOverlayModal = _ext.PrepareTopOverlayModal
local CAT_LABELS = _ext.CAT_LABELS
local ROLE_LABELS = _ext.ROLE_LABELS
local FlowButtonGroup = _ext.FlowButtonGroup
local PrefillCommandInActiveChat = _ext.PrefillCommandInActiveChat

local function ReflowEventModal()
    if not UI._eventModalFrame or not UI._eventModalFrame._catHolder then return end
    local m = UI._eventModalFrame
    local catsH = FlowButtonGroup(m._catHolder, m._catBtnOrder or {}, 5, 4, 0)
    m._catHolder:SetHeight(math.max(22, catsH))
    local presH = m._presetHolder and FlowButtonGroup(m._presetHolder, m._presetBtns or {}, 5, 4, 0) or 22
    if m._presetHolder then
        m._presetHolder:SetHeight(math.max(22, presH))
    end
end

function UI:_openEventModalImpl(prefillTitle, prefillWhen, prefillCat)
    if not UI._eventModalFrame then
        local m = CreateFrame("Frame", "SocialCentralEventModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(536, 472)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_event" })
        table.insert(UISpecialFrames, "SocialCentralEventModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Create Clan Event Call"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.titleInput then m.titleInput:ClearFocus() end
                if m.whenInput then m.whenInput:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Create Clan Event Call"],
            L["Schedules a Guild or Allied Clan event with presets, role slots (Tank/Healer/DPS), and optional in-game Blizzard Guild Calendar sync."],
            L["Pick a category or quick preset, enter title & date/time, set slot caps or Alliance sharing, and click Publish Event."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)

        local catLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        catLbl:SetPoint("TOPLEFT", 16, -42)
        catLbl:SetPoint("TOPRIGHT", -16, -42)
        catLbl:SetJustifyH("LEFT")
        catLbl:SetText(L["Category:"])

        local catHolder = CreateFrame("Frame", nil, m)
        catHolder:SetPoint("TOPLEFT", catLbl, "BOTTOMLEFT", 0, -4)
        catHolder:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        catHolder:SetHeight(24)
        m._catHolder = catHolder

        m._cat = "DUNGEON"
        m._catBtns = {}
        m._catBtnOrder = {}
        local cats = { "DUNGEON", "QUEST", "RAID", "BOSS", "PVP", "GUILD" }
        for _, cId in ipairs(cats) do
            local btn = Theme:CreateButton(catHolder, 72, 22, CAT_LABELS[cId] or cId, "default")
            Theme:AutoFitButton(btn, 58, 12, 130)
            btn:SetScript("OnClick", function()
                m._cat = cId
                for _, item in ipairs(m._catBtns) do
                    Theme:SetButtonActive(item.btn, m._cat == item.id, "default")
                end
            end)
            table.insert(m._catBtns, { id = cId, btn = btn })
            table.insert(m._catBtnOrder, btn)
        end

        local presetLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        presetLbl:SetPoint("TOPLEFT", catHolder, "BOTTOMLEFT", 0, -8)
        presetLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        presetLbl:SetJustifyH("LEFT")
        presetLbl:SetText(L["Quick Activity Presets (from Game / Dungeon):"])

        local presetHolder = CreateFrame("Frame", nil, m)
        presetHolder:SetPoint("TOPLEFT", presetLbl, "BOTTOMLEFT", 0, -4)
        presetHolder:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        presetHolder:SetHeight(24)
        m._presetHolder = presetHolder
        m._presetBtns = {}

        local titleLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        titleLbl:SetPoint("TOPLEFT", presetHolder, "BOTTOMLEFT", 0, -8)
        titleLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        titleLbl:SetJustifyH("LEFT")
        titleLbl:SetWordWrap(false)
        titleLbl:SetText(L["Event Title (e.g. Blackrock Depths, Molten Core):"])

        local titleInput = Theme:CreateEditBox(m, { height = 24, maxLetters = 40 })
        titleInput:SetPoint("TOPLEFT", titleLbl, "BOTTOMLEFT", 0, -4)
        titleInput:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        m.titleInput = titleInput

        local whenLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        whenLbl:SetPoint("TOPLEFT", titleInput, "BOTTOMLEFT", 0, -8)
        whenLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        whenLbl:SetJustifyH("LEFT")
        whenLbl:SetWordWrap(false)
        whenLbl:SetText(L["When (e.g. Now, Today 21:00):"])

        local whenInput = Theme:CreateEditBox(m, { width = 148, height = 24, maxLetters = 24 })
        whenInput:SetPoint("TOPLEFT", whenLbl, "BOTTOMLEFT", 0, -4)
        m.whenInput = whenInput

        m._timeBtns = {}
        local prevTB = whenInput
        for _, tm in ipairs({
            { label = L["Now"], val = L["Now"], h = 20 },
            { label = "20:00", val = "20:00", h = 20 },
            { label = "21:00", val = "21:00", h = 21 },
            { label = "22:00", val = "22:00", h = 22 },
            { label = L["Tomorrow"], val = L["Tomorrow 20:00"], h = 20 },
        }) do
            local tb = Theme:CreateButton(m, 50, 22, tm.label, "default")
            Theme:AutoFitButton(tb, 44, 16, 150)
            tb:SetPoint("LEFT", prevTB, "RIGHT", 4, 0)
            tb:SetScript("OnClick", function()
                whenInput:SetText(tm.val)
                m._calHour = tm.h
            end)
            table.insert(m._timeBtns, tb)
            prevTB = tb
        end

        local slotsLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slotsLbl:SetPoint("TOPLEFT", whenInput, "BOTTOMLEFT", 0, -10)
        slotsLbl:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        slotsLbl:SetJustifyH("LEFT")
        slotsLbl:SetWordWrap(false)
        slotsLbl:SetText(L["Role Slots & Min Level (optional):"])

        local slotsRow = CreateFrame("Frame", nil, m)
        slotsRow:SetPoint("TOPLEFT", slotsLbl, "BOTTOMLEFT", 0, -4)
        slotsRow:SetPoint("TOPRIGHT", m, "TOPRIGHT", -16, 0)
        slotsRow:SetHeight(24)

        local function MakeSmallNumInput(anchorTo, lblText)
            local l = slotsRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            if anchorTo then
                l:SetPoint("LEFT", anchorTo, "RIGHT", 12, 0)
            else
                l:SetPoint("LEFT", slotsRow, "LEFT", 0, 0)
            end
            l:SetText(lblText)
            local box = Theme:CreateEditBox(slotsRow, { width = 38, height = 22, numeric = true, maxLetters = 2 })
            box:SetJustifyH("CENTER")
            box:SetPoint("LEFT", l, "RIGHT", 5, 0)
            box:SetScript("OnEscapePressed", function() m:Hide() end)
            return box
        end

        m.tankIn = MakeSmallNumInput(nil, "T:")
        m.healIn = MakeSmallNumInput(m.tankIn, "H:")
        m.dpsIn = MakeSmallNumInput(m.healIn, "D:")
        m.lvlIn = MakeSmallNumInput(m.dpsIn, L["Min Lv:"])

        local roleLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        roleLbl:SetPoint("TOPLEFT", slotsRow, "BOTTOMLEFT", 0, -10)
        roleLbl:SetText(L["My Role:"])
        m._myRole = "DPS"
        m._roleBtns = {}
        local prevRB = roleLbl
        for _, rId in ipairs({ "TANK", "HEALER", "DPS" }) do
            local rb = Theme:CreateButton(m, 64, 20, ROLE_LABELS[rId] or rId, "default")
            Theme:AutoFitButton(rb, 54, 12, 92)
            rb:SetPoint("LEFT", prevRB, "RIGHT", 6, 0)
            rb:SetScript("OnClick", function()
                m._myRole = rId
                for _, item in ipairs(m._roleBtns) do
                    Theme:SetButtonActive(item.btn, m._myRole == item.id, "default")
                end
            end)
            table.insert(m._roleBtns, { id = rId, btn = rb })
            prevRB = rb
        end

        local calCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        calCb:SetSize(22, 22)
        calCb:SetPoint("TOPLEFT", roleLbl, "BOTTOMLEFT", -2, -8)
        local calLbl = calCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        calLbl:SetPoint("LEFT", calCb, "RIGHT", 4, 0)
        calLbl:SetText(L["Also post to WoW Guild Calendar (Officers)"])
        calCb._label = calLbl
        m.calCheck = calCb
        AddHelp(m, calLbl, L["Help: WoW Guild Calendar"], L["Attempts to register a guild signup event in Blizzard's native in-game Calendar if your guild rank allows it."], L["All SocialCentral Clan events sync safely in the addon even without officer calendar permission."])

        local gchatCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        gchatCb:SetSize(22, 22)
        gchatCb:SetPoint("TOPLEFT", calCb, "BOTTOMLEFT", 0, -2)
        local gchatLbl = gchatCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        gchatLbl:SetPoint("LEFT", gchatCb, "RIGHT", 4, 0)
        gchatLbl:SetText(L["Also pre-fill Guild Chat (/g) on Save"])
        gchatCb._label = gchatLbl
        m.gchatCheck = gchatCb

        local allyCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        allyCb:SetSize(22, 22)
        allyCb:SetPoint("TOPLEFT", gchatCb, "BOTTOMLEFT", 0, -2)
        local allyLbl = allyCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        allyLbl:SetPoint("LEFT", allyCb, "RIGHT", 4, 0)
        allyLbl:SetText(L["Also share with mutually authorized Allied Guilds"])
        allyCb._label = allyLbl
        m.allyShareCheck = allyCb
        m.allyShareLbl = allyLbl
        AddHelp(
            m,
            allyLbl,
            L["Help: Shared Allied Guild Events"],
            L["Shares this Event Call and its Tank/Healer/DPS signups with Allied Guilds that have mutually authorized event sharing."],
            L["Requires both your guild leadership (or delegated Alliance Manager) and the Allied Guild's leadership to enable event sharing in Diplomacy."]
        )

        local syncTip = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        syncTip:SetPoint("BOTTOMLEFT", 16, 18)
        syncTip:SetJustifyH("LEFT")
        syncTip:SetWordWrap(true)
        m.syncTip = syncTip

        local btnSave = Theme:CreateButton(m, 96, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 90, 20)
        btnSave:SetPoint("BOTTOMRIGHT", -16, 14)
        m.btnSave = btnSave

        local btnCancel = Theme:CreateButton(m, 96, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 90, 20)
        btnCancel:SetPoint("RIGHT", btnSave, "LEFT", -8, 0)
        m.btnCancel = btnCancel
        syncTip:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)

        btnCancel:SetScript("OnClick", function()
            titleInput:ClearFocus()
            whenInput:ClearFocus()
            m:Hide()
        end)
        titleInput:SetScript("OnEscapePressed", function() m:Hide() end)
        whenInput:SetScript("OnEscapePressed", function() m:Hide() end)

        local function SubmitEvent()
            if ns.Clan then
                local titleStr = titleInput:GetText() or ""
                local whenStr = whenInput:GetText() or ""
                local allowAllies = (not m.allyShareCheck or m.allyShareCheck:GetChecked()) and true or false
                local ok, createdEvt = ns.Clan:CreateEventCall(
                    m._cat,
                    titleStr,
                    whenStr,
                    m.tankIn:GetText(),
                    m.healIn:GetText(),
                    m.dpsIn:GetText(),
                    m.lvlIn:GetText(),
                    m._myRole,
                    allowAllies
                )
                if ok then
                    if m.calCheck and m.calCheck:GetChecked() then
                        local dayOff, calH, calM = 0, (m._calHour or 20), 0
                        if ns.Clan.ParseEventWhenDateTime then
                            local parsedOff, parsedH, parsedM = ns.Clan:ParseEventWhenDateTime(whenStr)
                            dayOff = parsedOff or 0
                            calH = parsedH or calH
                            calM = parsedM or 0
                        else
                            calH = tonumber(whenStr:match("^(%d+)%s*:")) or calH
                        end
                        local calOk, calErr = ns.Clan:PublishGameCalendarEvent(m._cat, titleStr, whenStr, dayOff, calH, calM)
                        if calOk then
                            ns:Print(L["Posted event to both SocialCentral Clan and WoW Guild Calendar."])
                        elseif calErr then
                            ns:Print(calErr)
                        end
                    end
                    local shareGchat = m.gchatCheck and m.gchatCheck:GetChecked()
                    titleInput:ClearFocus()
                    whenInput:ClearFocus()
                    m:Hide()
                    if shareGchat and createdEvt and ns.Clan.ShareEventToGuildChat then
                        ns.Clan:ShareEventToGuildChat(createdEvt)
                    end
                end
            end
        end
        btnSave:SetScript("OnClick", SubmitEvent)
        whenInput:SetScript("OnEnterPressed", SubmitEvent)

        UI._eventModalFrame = m
    end

    -- Refresh dynamic Quick Presets from live Game Summary (reusing pooled buttons)
    UI._eventModalFrame._presetPool = UI._eventModalFrame._presetPool or {}
    for _, b in ipairs(UI._eventModalFrame._presetPool) do
        b:Hide()
    end
    wipe(UI._eventModalFrame._presetBtns)
    if ns.Clan then
        local presets = ns.Clan:GetDungeonQuickPresets()
        for idx = 1, math.min(5, #presets) do
            local pr = presets[idx]
            local pb = UI._eventModalFrame._presetPool[idx]
            if not pb then
                pb = Theme:CreateButton(UI._eventModalFrame._presetHolder, 90, 20, pr.label, "default")
                UI._eventModalFrame._presetPool[idx] = pb
            else
                Theme:SetButtonText(pb, pr.label)
                Theme:StyleButton(pb, "default")
                pb:Show()
            end
            Theme:AutoFitButton(pb, 60, 12, 170)
            pb:SetScript("OnClick", function()
                UI._eventModalFrame._cat = pr.category or "DUNGEON"
                UI._eventModalFrame.titleInput:SetText(pr.label)
                if pr.category == "DUNGEON" then
                    if UI._eventModalFrame.tankIn:GetText() == "" then UI._eventModalFrame.tankIn:SetText("1") end
                    if UI._eventModalFrame.healIn:GetText() == "" then UI._eventModalFrame.healIn:SetText("1") end
                    if UI._eventModalFrame.dpsIn:GetText() == "" then UI._eventModalFrame.dpsIn:SetText("3") end
                elseif pr.category == "QUEST" then
                    local sg = tonumber(pr.suggestedGroup) or 0
                    if sg >= 2 and UI._eventModalFrame.dpsIn:GetText() == "" then
                        UI._eventModalFrame.dpsIn:SetText(tostring(sg))
                    end
                elseif pr.category == "RAID" then
                    if UI._eventModalFrame.tankIn:GetText() == "" then UI._eventModalFrame.tankIn:SetText("2") end
                    if UI._eventModalFrame.healIn:GetText() == "" then UI._eventModalFrame.healIn:SetText("4") end
                    if UI._eventModalFrame.dpsIn:GetText() == "" then UI._eventModalFrame.dpsIn:SetText("14") end
                end
                for _, item in ipairs(UI._eventModalFrame._catBtns) do
                    Theme:SetButtonActive(item.btn, UI._eventModalFrame._cat == item.id, "default")
                end
            end)
            table.insert(UI._eventModalFrame._presetBtns, pb)
        end
    end

    PrepareTopOverlayModal(UI._eventModalFrame, 840)
    local evPal = Theme:GetPalette()
    Theme:ApplyBackdrop(UI._eventModalFrame, "window", evPal)
    if UI._eventModalFrame.title and evPal then
        local tg = evPal.textGold or evPal.accent or { 1.0, 0.85, 0.30 }
        UI._eventModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    Theme:StyleButton(UI._eventModalFrame.topCloseBtn, "default")
    if UI._eventModalFrame.helpBtn and UI._eventModalFrame.helpBtn.RefreshTheme then
        UI._eventModalFrame.helpBtn:RefreshTheme()
    end
    Theme:StyleButton(UI._eventModalFrame.btnSave, "primary")
    Theme:StyleButton(UI._eventModalFrame.btnCancel, "default")
    for _, pb in ipairs(UI._eventModalFrame._presetBtns or {}) do
        Theme:StyleButton(pb, "default")
    end
    if type(prefillCat) == "string" and CAT_LABELS[prefillCat] then
        UI._eventModalFrame._cat = prefillCat
    end
    for _, item in ipairs(UI._eventModalFrame._catBtns) do
        Theme:StyleButton(item.btn, "default")
        Theme:SetButtonActive(item.btn, UI._eventModalFrame._cat == item.id, "default")
    end
    for _, tb in ipairs(UI._eventModalFrame._timeBtns or {}) do
        Theme:StyleButton(tb, "default")
    end

    local defaultRole = ns.Clan and ns.Clan:GetMySpecAndRole() or "DPS"
    UI._eventModalFrame._myRole = defaultRole
    for _, item in ipairs(UI._eventModalFrame._roleBtns or {}) do
        Theme:StyleButton(item.btn, "default")
        Theme:SetButtonActive(item.btn, UI._eventModalFrame._myRole == item.id, "default")
    end

    local sum = ns.Clan and ns.Clan:GetPlayerGameSummary()
    UI._eventModalFrame.calCheck:SetChecked(false)
    UI._eventModalFrame.calCheck:SetEnabled((sum and sum.canEditCalendar) and true or false)
    if UI._eventModalFrame.gchatCheck then
        UI._eventModalFrame.gchatCheck:SetChecked(false)
    end
    local mutualList = (ns.Clan and ns.Clan.GetMutuallyAuthorizedAlliedGuilds) and ns.Clan:GetMutuallyAuthorizedAlliedGuilds() or {}
    if UI._eventModalFrame.allyShareCheck then
        UI._eventModalFrame.allyShareCheck:SetChecked(true)
    end
    if Theme.StyleCheckbox then
        Theme:StyleCheckbox(UI._eventModalFrame.calCheck, UI._eventModalFrame.calCheck._label)
        Theme:StyleCheckbox(UI._eventModalFrame.gchatCheck, UI._eventModalFrame.gchatCheck and UI._eventModalFrame.gchatCheck._label)
        Theme:StyleCheckbox(UI._eventModalFrame.allyShareCheck, UI._eventModalFrame.allyShareLbl)
    end
    if UI._eventModalFrame.allyShareLbl then
        UI._eventModalFrame.allyShareLbl:SetText((#mutualList == 1)
            and L["Also share with mutually authorized Allied Guilds (1 active)"]
            or string.format(L["Also share with mutually authorized Allied Guilds (%d active)"], #mutualList))
    end
    if UI._eventModalFrame.syncTip then
        local syncOn = ns.db and ns.db.settings and ns.db.settings.clanSync == true
        UI._eventModalFrame.syncTip:SetText(syncOn
            and ("|cff3fb950" .. L["Guild Sync is ON — shares automatically with [SC] peers."] .. "|r")
            or ("|cffffd24d" .. L["Guild Sync is OFF — saved locally (use '/g' below to announce to everyone)."] .. "|r"))
    end
    UI._eventModalFrame._calHour = 20
    UI._eventModalFrame.titleInput:SetText(type(prefillTitle) == "string" and prefillTitle or "")
    UI._eventModalFrame.whenInput:SetText((type(prefillWhen) == "string" and prefillWhen ~= "") and prefillWhen or L["Now"])
    UI._eventModalFrame.tankIn:SetText("")
    UI._eventModalFrame.healIn:SetText("")
    UI._eventModalFrame.dpsIn:SetText("")
    UI._eventModalFrame.lvlIn:SetText("")
    UI._eventModalFrame:Show()
    if UI._eventModalFrame.Raise then UI._eventModalFrame:Raise() end
    ReflowEventModal()
    UI._eventModalFrame.titleInput:SetFocus()
end

function UI:_openClanInfoModalImpl()
    if not UI._clanInfoModalFrame then
        local m = CreateFrame("Frame", "SocialCentralClanInfoModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(590, 424)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_clan_info" })
        table.insert(UISpecialFrames, "SocialCentralClanInfoModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Clan Management & Info"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.sumIn then m.sumIn:ClearFocus() end
                if m.schIn then m.schIn:ClearFocus() end
                if m.rulIn then m.rulIn:ClearFocus() end
                if m.conIn then m.conIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Clan Management & Info"],
            L["Stores your guild's shared identity card — focus, raid schedule, loot & comms rules, contacts, and who can edit or announce diplomacy."],
            L["Fill out your guild details and click Save to sync them with guildmates who have Guild Sync active."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)

        local metaLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        metaLbl:SetPoint("TOPLEFT", 16, -40)
        metaLbl:SetPoint("TOPRIGHT", -16, -40)
        metaLbl:SetJustifyH("LEFT")
        metaLbl:SetWordWrap(false)
        m.metaLbl = metaLbl

        local sumLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sumLbl:SetPoint("TOPLEFT", 16, -64)
        sumLbl:SetText(L["Clan Focus / Summary:"])
        local sumIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 160, placeholder = L["e.g. Progression Guild · Dungeons & Raids nightly"] })
        sumIn:SetPoint("TOPLEFT", 16, -82)
        sumIn:SetPoint("TOPRIGHT", -16, -82)
        m.sumIn = sumIn

        local schLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        schLbl:SetPoint("TOPLEFT", 16, -118)
        schLbl:SetText(L["Event Schedule / Core Hours:"])
        local schIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 120, placeholder = L["e.g. Tue/Thu/Sun 20:30 Server Time"] })
        schIn:SetPoint("TOPLEFT", 16, -136)
        schIn:SetPoint("TOPRIGHT", -16, -136)
        m.schIn = schIn

        local rulLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rulLbl:SetPoint("TOPLEFT", 16, -172)
        rulLbl:SetText(L["Clan Rules / Loot & Comms:"])
        local rulIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 160, placeholder = L["e.g. Respect everyone · Discord required for raids"] })
        rulIn:SetPoint("TOPLEFT", 16, -190)
        rulIn:SetPoint("TOPRIGHT", -16, -190)
        m.rulIn = rulIn

        local conLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        conLbl:SetPoint("TOPLEFT", 16, -226)
        conLbl:SetText(L["Officers / Recruitment Contacts:"])
        local conIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 120, placeholder = L["e.g. GM / Raid Lead / Class Officers"] })
        conIn:SetPoint("TOPLEFT", 16, -244)
        conIn:SetPoint("TOPRIGHT", -16, -244)
        m.conIn = conIn

        local editModeLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        editModeLbl:SetPoint("TOPLEFT", 16, -284)
        editModeLbl:SetText(L["Who can edit & broadcast Clan Info / Diplomacy:"])

        m._editMode = "OFFICERS"
        m._modeBtns = {}
        local btnLeader = Theme:CreateButton(m, 140, 22, L["Guild Leader Only"], "default")
        local wLeader = Theme:AutoFitButton(btnLeader, 114, 14, 202)
        btnLeader:SetPoint("TOPLEFT", 16, -304)
        btnLeader:SetScript("OnClick", function()
            if not m._isLeader then return end
            m._editMode = "LEADER"
            Theme:SetButtonActive(btnLeader, true, "default")
            Theme:SetButtonActive(m._btnOff, false, "default")
            Theme:SetButtonActive(m._btnAll, false, "default")
        end)

        local btnOff = Theme:CreateButton(m, 140, 22, L["Officers Only"], "default")
        local wOff = Theme:AutoFitButton(btnOff, 110, 14, 175)
        btnOff:SetPoint("LEFT", btnLeader, "RIGHT", 8, 0)
        btnOff:SetScript("OnClick", function()
            if not m._isLeader then return end
            m._editMode = "OFFICERS"
            Theme:SetButtonActive(btnLeader, false, "default")
            Theme:SetButtonActive(btnOff, true, "default")
            Theme:SetButtonActive(m._btnAll, false, "default")
        end)

        local btnAll = Theme:CreateButton(m, 154, 22, L["All Guild Members"], "default")
        local wAll = Theme:AutoFitButton(btnAll, 120, 14, 185)
        btnAll:SetPoint("LEFT", btnOff, "RIGHT", 8, 0)
        btnAll:SetScript("OnClick", function()
            if not m._isLeader then return end
            m._editMode = "ALL"
            Theme:SetButtonActive(btnLeader, false, "default")
            Theme:SetButtonActive(btnOff, false, "default")
            Theme:SetButtonActive(btnAll, true, "default")
        end)
        m:SetWidth(math.max(590, math.ceil(wLeader + wOff + wAll + 52)))
        m._btnLeader = btnLeader
        m._btnOff = btnOff
        m._btnAll = btnAll

        local permNote = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        permNote:SetPoint("TOPLEFT", 16, -334)
        permNote:SetPoint("TOPRIGHT", -16, -334)
        permNote:SetJustifyH("LEFT")
        permNote:SetWordWrap(true)
        permNote:SetText(L["All Clan Info & Diplomacy data stays strictly isolated inside your active guild bucket."])
        m.permNote = permNote

        local btnCancel = Theme:CreateButton(m, 88, 26, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 80, 14, 130)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 14)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnSync = Theme:CreateButton(m, 116, 26, L["Sync Intel"], "default")
        Theme:AutoFitButton(btnSync, 96, 14, 150)
        btnSync:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSync:SetScript("OnClick", function()
            if ns.Clan then
                ns.Clan:RequestIntelSync()
                ns.Clan:BroadcastFullIntel()
            end
        end)
        m.btnSync = btnSync

        local btnSave = Theme:CreateButton(m, 126, 26, L["Save & Broadcast"], "primary")
        Theme:AutoFitButton(btnSave, 110, 16, 175)
        btnSave:SetPoint("RIGHT", btnSync, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if not ns.Clan then return end
            if ns.Clan:SaveClanInfo(m.sumIn:GetText(), m.schIn:GetText(), m.rulIn:GetText(), m.conIn:GetText(), m._editMode) then
                m:Hide()
            end
        end)
        m.btnSave = btnSave

        local btnRecruit = Theme:CreateButton(m, 128, 26, L["Recruitment..."], "default")
        Theme:AutoFitButton(btnRecruit, 108, 14, 168)
        btnRecruit:SetPoint("BOTTOMLEFT", 16, 14)
        btnRecruit:SetScript("OnClick", function()
            m:Hide()
            if UI.OpenGuildRecruitmentModal then
                UI:OpenGuildRecruitmentModal()
            end
        end)
        m.btnRecruit = btnRecruit

        UI._clanInfoModalFrame = m
    end

    local info = ns.Clan and ns.Clan:GetClanInfo() or {}
    local pol = ns.Clan and ns.Clan.GetGuildHierarchyPolicy and ns.Clan:GetGuildHierarchyPolicy() or {}
    local canEdit, isOfficer = false, false
    if ns.Clan and ns.Clan.CanEditClanManagement then
        canEdit, isOfficer = ns.Clan:CanEditClanManagement()
    end
    local isLeader = (ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()) == true
    UI._clanInfoModalFrame._isOfficer = isOfficer
    UI._clanInfoModalFrame._isLeader = isLeader
    local curInfoMode = pol.infoMode or ((info.editMode == "ALL") and "ALL" or "OFFICERS")
    UI._clanInfoModalFrame._editMode = curInfoMode

    PrepareTopOverlayModal(UI._clanInfoModalFrame, 840)
    local ciPal = Theme:GetPalette()
    Theme:ApplyBackdrop(UI._clanInfoModalFrame, "window", ciPal)
    if UI._clanInfoModalFrame.title and ciPal then
        local tg = ciPal.textGold or ciPal.accent or { 1.0, 0.85, 0.30 }
        UI._clanInfoModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    Theme:StyleButton(UI._clanInfoModalFrame.topCloseBtn, "default")
    if UI._clanInfoModalFrame.helpBtn and UI._clanInfoModalFrame.helpBtn.RefreshTheme then
        UI._clanInfoModalFrame.helpBtn:RefreshTheme()
    end
    Theme:StyleButton(UI._clanInfoModalFrame.btnCancel, "default")
    Theme:StyleButton(UI._clanInfoModalFrame.btnSync, "default")
    Theme:StyleButton(UI._clanInfoModalFrame.btnSave, "primary")
    if UI._clanInfoModalFrame.btnRecruit then Theme:StyleButton(UI._clanInfoModalFrame.btnRecruit, "default") end

    local updater = (info.updatedBy and info.updatedBy ~= "") and info.updatedBy or "-"
    local age = (info.updatedAt and info.updatedAt > 0) and Compat.FormatRelativeTime(info.updatedAt, L) or "-"
    local dipAuth = (ns.Clan and ns.Clan.GetDiplomacyAuthoritySummary and ns.Clan:GetDiplomacyAuthoritySummary()) or L["Guild Leader Only"]
    UI._clanInfoModalFrame.metaLbl:SetText(string.format("|cff3fb950[%s]|r  ·  %s: %s (%s)  ·  %s", L["Guild-Isolated Scope"], L["Updated by"], updater, age, L["Diplomacy: %s"]:format(dipAuth)))

    UI._clanInfoModalFrame.sumIn:SetText(info.summary or "")
    UI._clanInfoModalFrame.schIn:SetText(info.schedule or "")
    UI._clanInfoModalFrame.rulIn:SetText(info.rules or "")
    UI._clanInfoModalFrame.conIn:SetText(info.contacts or "")

    for _, box in ipairs({ UI._clanInfoModalFrame.sumIn, UI._clanInfoModalFrame.schIn, UI._clanInfoModalFrame.rulIn, UI._clanInfoModalFrame.conIn }) do
        box:SetEnabled(canEdit)
        box:UpdatePlaceholder()
    end

    Theme:SetButtonActive(UI._clanInfoModalFrame._btnLeader, curInfoMode == "LEADER", "default")
    Theme:SetButtonActive(UI._clanInfoModalFrame._btnOff, curInfoMode == "OFFICERS" or curInfoMode == "RANK", "default")
    Theme:SetButtonActive(UI._clanInfoModalFrame._btnAll, curInfoMode == "ALL", "default")
    UI._clanInfoModalFrame._btnLeader:SetEnabled(isLeader)
    UI._clanInfoModalFrame._btnOff:SetEnabled(isLeader)
    UI._clanInfoModalFrame._btnAll:SetEnabled(isLeader)
    UI._clanInfoModalFrame.btnSave:SetEnabled(canEdit)
    UI._clanInfoModalFrame:Show()
    if UI._clanInfoModalFrame.Raise then UI._clanInfoModalFrame:Raise() end
end

function UI:_openDiplomacyModalImpl(prefillGuild, prefillStance, prefillFaction)
    if not UI._diplomacyModalFrame then
        local m = CreateFrame("Frame", "SocialCentralDiplomacyModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(486, 326)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_diplomacy" })
        table.insert(UISpecialFrames, "SocialCentralDiplomacyModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Guild Diplomacy Registry"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.guildIn then m.guildIn:ClearFocus() end
                if m.reasonIn then m.reasonIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        m.helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Guild Diplomacy Registry"],
            L["Marks another guild as Ally, Neutral, or Enemy so Spotter HUD alerts, Target Radar, and optional shared Allied Calendars know how to react."],
            L["Type the exact guild name (or click + Target Guild / Recent), choose Ally/Neutral/Enemy, add a reason, and click Save or Remove."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or topCloseBtn, "LEFT", -6, 0)

        local guildLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        guildLbl:SetPoint("TOPLEFT", 16, -46)
        guildLbl:SetText(L["Target Guild Name:"])

        local guildIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 48, placeholder = L["Exact guild name (e.g. Blackhand Clan)"] })
        guildIn:SetPoint("TOPLEFT", 16, -64)
        guildIn:SetPoint("RIGHT", -136, 0)
        m.guildIn = guildIn

        local recentGuildBtn = Theme:CreateButton(m, 68, 24, L["Recent"], "default")
        Theme:AutoFitButton(recentGuildBtn, 58, 12, 82)
        recentGuildBtn:SetPoint("TOPRIGHT", -16, -64)
        recentGuildBtn:SetScript("OnClick", function(selfBtn)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            local list = (ns.SocialPanels and ns.SocialPanels.GetRecentGuildSuggestions) and ns.SocialPanels:GetRecentGuildSuggestions(14) or {}
            MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                root:CreateTitle(L["Recent"])
                if #list == 0 then
                    root:CreateButton(L["None"], function() end)
                    return
                end
                for _, item in ipairs(list) do
                    local gName = item.guild
                    local stTag = item.stance == "ENEMY" and (" |cfff54747[" .. L["ENEMY"] .. "]|r")
                        or (item.stance == "ALLY" and (" |cff40d973[" .. L["ALLY"] .. "]|r") or "")
                    local srcTag = item.source and (" |cff9da7b5(" .. item.source .. ")|r") or ""
                    root:CreateButton("<" .. gName .. ">" .. stTag .. srcTag, function()
                        m.guildIn:SetText(gName)
                        if item.faction then m._prefillFaction = item.faction end
                    end)
                end
            end)
        end)
        m.recentGuildBtn = recentGuildBtn

        local tgtGuildBtn = Theme:CreateButton(m, 92, 24, L["+ Target Guild"], "default")
        Theme:AutoFitButton(tgtGuildBtn, 82, 12, 136)
        tgtGuildBtn:SetPoint("RIGHT", recentGuildBtn, "LEFT", -4, 0)
        guildIn:SetPoint("RIGHT", tgtGuildBtn, "LEFT", -6, 0)
        tgtGuildBtn:SetScript("OnClick", function()
            local ok, gName = pcall(GetGuildInfo, "target")
            local clean = ok and Safe.String(gName) or nil
            if clean and clean ~= "" then
                guildIn:SetText(clean)
            else
                ns:Print(L["Selected target has no readable guild."])
            end
        end)
        m.tgtGuildBtn = tgtGuildBtn

        guildIn:ClearAllPoints()
        guildIn:SetPoint("TOPLEFT", 16, -64)
        guildIn:SetPoint("RIGHT", tgtGuildBtn, "LEFT", -6, 0)

        local stanceLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        stanceLbl:SetPoint("TOPLEFT", 16, -104)
        stanceLbl:SetText(L["Diplomatic Stance:"])

        m._stance = "ENEMY"
        m._stanceBtns = {}
        local prevS
        for _, def in ipairs({
            { id = "ENEMY", label = L["Enemy Clan"] },
            { id = "ALLY", label = L["Ally Clan"] },
            { id = "NEUTRAL", label = L["Neutral (Clear)"] },
        }) do
            local sb = Theme:CreateButton(m, 112, 22, def.label, def.id == "ENEMY" and "danger" or "default")
            Theme:AutoFitButton(sb, 96, 14, 150)
            if not prevS then
                sb:SetPoint("TOPLEFT", 16, -124)
            else
                sb:SetPoint("LEFT", prevS, "RIGHT", 8, 0)
            end
            sb:SetScript("OnClick", function()
                m._stance = def.id
                for _, item in ipairs(m._stanceBtns) do
                    Theme:SetButtonActive(item.btn, m._stance == item.id, item.id == "ENEMY" and "danger" or "default")
                end
                if m.shareEventsCheck then
                    local canToggleShare = (m._stance == "ALLY") and (m._canShareEvents == true)
                    m.shareEventsCheck:SetEnabled(canToggleShare)
                    if m.shareEventsLbl then
                        m.shareEventsLbl:SetAlpha(canToggleShare and 1.0 or 0.45)
                    end
                end
                if m.btnSave then
                    m.btnSave:SetEnabled((m._canDip == true) or (m._canShareOnly == true and m._stance == "ALLY"))
                end
            end)
            table.insert(m._stanceBtns, { id = def.id, btn = sb })
            prevS = sb
        end

        local reasonLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        reasonLbl:SetPoint("TOPLEFT", 16, -162)
        reasonLbl:SetText(L["Reason / Notes (shared securely within your clan):"])

        local reasonIn = Theme:CreateEditBox(m, { height = 26, maxLetters = 90, placeholder = L["e.g. KoS griefing / Raiding coalition / Trade partner"] })
        reasonIn:SetPoint("TOPLEFT", 16, -180)
        reasonIn:SetPoint("TOPRIGHT", -16, -180)
        m.reasonIn = reasonIn

        local shareCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        shareCb:SetSize(22, 22)
        shareCb:SetPoint("TOPLEFT", 14, -210)
        local shareLbl = shareCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        shareLbl:SetPoint("LEFT", shareCb, "RIGHT", 4, 0)
        shareLbl:SetWidth(392)
        shareLbl:SetJustifyH("LEFT")
        shareLbl:SetWordWrap(true)
        shareLbl:SetText(L["Authorize shared Calendar & Events with this Allied Guild (requires both guilds)"])
        m.shareEventsCheck = shareCb
        shareCb._label = shareLbl
        m.shareEventsLbl = shareLbl
        AddHelp(
            m,
            shareLbl,
            L["Help: Allied Event Sharing Authorization"],
            L["Authorizes your guild to exchange Event Calls and calendar signups with this Allied Guild."],
            L["Sharing only becomes active after leadership or an appointed manager in BOTH guilds enables this authorization."]
        )

        local tipFs = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tipFs:SetPoint("TOPLEFT", shareCb, "BOTTOMLEFT", 2, -10)
        tipFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        tipFs:SetJustifyH("LEFT")
        tipFs:SetWordWrap(true)
        tipFs:SetText(L["Players from Enemy or Ally clans appearing on your screen will trigger Spotter alerts & Target Radar."])
        m.tipFs = tipFs

        local btnCancel = Theme:CreateButton(m, 88, 26, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 80, 14, 130)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 14)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnRemove = Theme:CreateButton(m, 92, 26, L["Remove"], "danger")
        Theme:AutoFitButton(btnRemove, 82, 14, 124)
        btnRemove:SetPoint("BOTTOMLEFT", 16, 14)
        btnRemove:Hide()
        btnRemove:SetScript("OnClick", function()
            local remKey = m._editingDipKey or m.guildIn:GetText()
            local remName = m._editingDipName or remKey
            if not remKey or remKey == "" then return end
            UI:OpenConfirmModal({
                title = L["Remove Diplomacy Entry"],
                message = L["Are you sure you want to remove <%s> from Guild Diplomacy?"]:format(remName or "?"),
                confirmText = L["Remove"],
                onConfirm = function()
                    if ns.Clan and ns.Clan.RemoveGuildDiplomacy then
                        ns.Clan:RemoveGuildDiplomacy(remKey)
                    end
                    m:Hide()
                end,
            })
        end)
        m.btnRemove = btnRemove

        local btnSave = Theme:CreateButton(m, 122, 26, L["Save & Broadcast"], "primary")
        Theme:AutoFitButton(btnSave, 108, 16, 175)
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        local function CommitDip()
            local allowEvtShare = (m._stance == "ALLY" and m.shareEventsCheck and m.shareEventsCheck:GetChecked()) and true or false
            if ns.Clan and ns.Clan:SetGuildStance(m.guildIn:GetText(), m._stance, m.reasonIn:GetText(), m._prefillFaction, allowEvtShare) then
                m:Hide()
            end
        end
        btnSave:SetScript("OnClick", CommitDip)
        reasonIn:SetScript("OnEnterPressed", CommitDip)
        m.btnSave = btnSave

        UI._diplomacyModalFrame = m
    end

    local canDip, authSummary = true, L["Guild Leader Only"]
    if ns.Clan and ns.Clan.CanManageDiplomacy then
        canDip, authSummary = ns.Clan:CanManageDiplomacy()
    end
    local canShare, shareSummary = canDip, authSummary
    if ns.Clan and ns.Clan.CanManageAlliedEventSharing then
        canShare, shareSummary = ns.Clan:CanManageAlliedEventSharing()
    end

    UI._diplomacyModalFrame._prefillFaction = prefillFaction
    UI._diplomacyModalFrame._stance = (prefillStance == "ALLY" or prefillStance == "NEUTRAL") and prefillStance or "ENEMY"
    local existingEntry = nil
    if prefillGuild and ns.Clan and ns.Clan.LookupGuildStance then
        local _, entry = ns.Clan:LookupGuildStance(prefillGuild)
        existingEntry = entry
    end
    local canShareOnly = (not canDip) and (canShare == true) and (existingEntry ~= nil and existingEntry.stance == "ALLY")
    UI._diplomacyModalFrame._canDip = (canDip == true)
    UI._diplomacyModalFrame._canShareOnly = canShareOnly
    UI._diplomacyModalFrame._canShareEvents = (canDip == true) or (canShare == true)

    PrepareTopOverlayModal(UI._diplomacyModalFrame, 840)
    local dipPal = Theme:GetPalette()
    Theme:ApplyBackdrop(UI._diplomacyModalFrame, "window", dipPal)
    if UI._diplomacyModalFrame.title and dipPal then
        local tg = dipPal.textGold or dipPal.accent or { 1.0, 0.85, 0.30 }
        UI._diplomacyModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    Theme:StyleButton(UI._diplomacyModalFrame.topCloseBtn, "default")
    if UI._diplomacyModalFrame.helpBtn and UI._diplomacyModalFrame.helpBtn.RefreshTheme then
        UI._diplomacyModalFrame.helpBtn:RefreshTheme()
    end
    Theme:StyleButton(UI._diplomacyModalFrame.btnCancel, "default")
    Theme:StyleButton(UI._diplomacyModalFrame.btnSave, "primary")
    Theme:StyleButton(UI._diplomacyModalFrame.tgtGuildBtn, "default")
    if UI._diplomacyModalFrame.recentGuildBtn then Theme:StyleButton(UI._diplomacyModalFrame.recentGuildBtn, "default") end
    if UI._diplomacyModalFrame.btnRemove then Theme:StyleButton(UI._diplomacyModalFrame.btnRemove, "danger") end
    for _, item in ipairs(UI._diplomacyModalFrame._stanceBtns) do
        Theme:SetButtonActive(item.btn, UI._diplomacyModalFrame._stance == item.id, item.id == "ENEMY" and "danger" or "default")
        if item.btn.SetEnabled then item.btn:SetEnabled(canDip) end
    end
    UI._diplomacyModalFrame.guildIn:SetText(prefillGuild or "")
    local existingReason = (existingEntry and existingEntry.reason) or ""
    UI._diplomacyModalFrame.reasonIn:SetText(existingReason)
    UI._diplomacyModalFrame._editingDipKey = (existingEntry and existingEntry.key) or nil
    UI._diplomacyModalFrame._editingDipName = (existingEntry and existingEntry.name) or nil
    if UI._diplomacyModalFrame.btnRemove then
        UI._diplomacyModalFrame.btnRemove:SetShown(canDip and existingEntry ~= nil and (existingEntry.stance == "ALLY" or existingEntry.stance == "ENEMY"))
    end
    UI._diplomacyModalFrame.guildIn:SetEnabled(canDip)
    UI._diplomacyModalFrame.reasonIn:SetEnabled(canDip)
    UI._diplomacyModalFrame.tgtGuildBtn:SetEnabled(canDip)
    if UI._diplomacyModalFrame.recentGuildBtn then UI._diplomacyModalFrame.recentGuildBtn:SetEnabled(canDip) end
    if UI._diplomacyModalFrame.shareEventsCheck then
        UI._diplomacyModalFrame.shareEventsCheck:SetChecked((existingEntry and existingEntry.shareEvents == true) and true or false)
        local shareEnabled = (UI._diplomacyModalFrame._stance == "ALLY") and (UI._diplomacyModalFrame._canShareEvents == true)
        UI._diplomacyModalFrame.shareEventsCheck:SetEnabled(shareEnabled)
        if Theme.StyleCheckbox then
            Theme:StyleCheckbox(UI._diplomacyModalFrame.shareEventsCheck, UI._diplomacyModalFrame.shareEventsLbl)
        end
        if UI._diplomacyModalFrame.shareEventsLbl then
            UI._diplomacyModalFrame.shareEventsLbl:SetAlpha(shareEnabled and 1.0 or 0.45)
        end
    end
    UI._diplomacyModalFrame.btnSave:SetEnabled(canDip or (canShareOnly and UI._diplomacyModalFrame._stance == "ALLY"))
    if canDip then
        UI._diplomacyModalFrame.tipFs:SetText("|cff3fb950" .. L["Diplomacy Authority: %s"]:format(authSummary) .. "|r  ·  " .. L["Players from Enemy or Ally clans appearing on your screen will trigger Spotter alerts & Target Radar."])
    elseif canShareOnly then
        UI._diplomacyModalFrame.tipFs:SetText("|cff58a6ff" .. L["Authorized to toggle shared Allied Events only (%s)."]:format(shareSummary) .. "|r")
    else
        UI._diplomacyModalFrame.tipFs:SetText("|cffff6666" .. L["Only guild leaders (%s) can define Allied or Enemy guilds."]:format(authSummary) .. "|r")
    end
    UI._diplomacyModalFrame:Show()
    if UI._diplomacyModalFrame.Raise then UI._diplomacyModalFrame:Raise() end
    if canDip then
        if not prefillGuild or prefillGuild == "" then
            UI._diplomacyModalFrame.guildIn:SetFocus()
        else
            UI._diplomacyModalFrame.reasonIn:SetFocus()
        end
    end
end

function UI:OpenClanInfoModal()
    OpenClanInfoModal()
end

function UI:OpenDiplomacyModal(prefillGuild, prefillStance, prefillFaction)
    OpenDiplomacyModal(prefillGuild, prefillStance, prefillFaction)
end

UI._modals = UI._modals or {}

function UI:OpenClanAbsenceModal()
    local f = UI._modals.clanAbsence
    if not f then
        local m = CreateFrame("Frame", "SocialCentralClanAbsenceModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(380, 210)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_clan_absence" })
        table.insert(UISpecialFrames, "SocialCentralClanAbsenceModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Guild Absence / Vacation"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Guild Absence / Vacation"],
            L["Lets guild officers and members know when you will be away and your expected return date so you are not marked inactive."],
            L["Enter your return date and optional reason, then click Save (synced across Guild Hub). Use Clear when you are back."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local dateLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dateLbl:SetPoint("TOPLEFT", 16, -46)
        dateLbl:SetText(L["Return Date (e.g. 15/12):"])
        local dateIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 18, placeholder = L["e.g. 15/12 or Next Week"] })
        dateIn:SetPoint("TOPLEFT", 16, -64)
        dateIn:SetPoint("TOPRIGHT", -16, -64)
        m.dateIn = dateIn

        local reasonLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        reasonLbl:SetPoint("TOPLEFT", 16, -98)
        reasonLbl:SetText(L["Reason (optional):"])
        local reasonIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 48, placeholder = L["e.g. Traveling, Work, Exam week"] })
        reasonIn:SetPoint("TOPLEFT", 16, -116)
        reasonIn:SetPoint("TOPRIGHT", -16, -116)
        m.reasonIn = reasonIn

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 76, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnClear = Theme:CreateButton(m, 96, 24, L["Clear"], "danger")
        Theme:AutoFitButton(btnClear, 84, 14, 136)
        btnClear:SetPoint("BOTTOMLEFT", 16, 12)
        btnClear:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.ClearMyAbsence then
                ns.Clan:ClearMyAbsence()
            end
            m:Hide()
        end)
        m.btnClear = btnClear

        local btnSave = Theme:CreateButton(m, 110, 24, L["Save"], "primary")
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SetMyAbsence then
                ns.Clan:SetMyAbsence(m.dateIn:GetText(), m.reasonIn:GetText())
            end
            m:Hide()
        end)
        m.btnSave = btnSave

        UI._modals.clanAbsence = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnClear, "danger")
    Theme:StyleButton(f.btnSave, "primary")

    local resolvedSelf = Compat.ResolvePlayerFullName and Compat.ResolvePlayerFullName()
    local selfKey = resolvedSelf and resolvedSelf.lookupKey or nil
    local curAbs = (selfKey and ns.Clan and ns.Clan.GetMemberAbsence) and ns.Clan:GetMemberAbsence(selfKey) or nil
    f.dateIn:SetText(curAbs and curAbs.untilDate or "")
    f.reasonIn:SetText(curAbs and curAbs.reason or "")
    f.btnClear:SetShown(curAbs ~= nil)
    f:Show()
    f:Raise()
end

function UI:OpenCreateGuildPollModal(onCreated)
    local f = UI._modals.guildPollCreate
    if not f then
        local m = CreateFrame("Frame", "SocialCentralCreatePollModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(410, 290)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 855)
        Theme:MakeMovable(m, { key = "modal_create_poll" })
        table.insert(UISpecialFrames, "SocialCentralCreatePollModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Create Guild Poll"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Create Guild Poll"],
            L["Creates an interactive multi-choice vote synced with online guildmates using Guild Sync."],
            L["Write a question, fill between 2 and 5 answer options, and click Create Poll to publish it."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local qLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        qLbl:SetPoint("TOPLEFT", 16, -44)
        qLbl:SetText(L["Question / Title:"])
        local qIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 48, placeholder = L["e.g. Next Raid Night or Loot Rule?"] })
        qIn:SetPoint("TOPLEFT", 16, -62)
        qIn:SetPoint("TOPRIGHT", -16, -62)
        m.qIn = qIn

        local oLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        oLbl:SetPoint("TOPLEFT", 16, -94)
        oLbl:SetText(L["Options (2 to 5 choices):"])
        m.optInputs = {}
        for i = 1, 5 do
            local oy = -112 - ((i - 1) * 27)
            local ob = Theme:CreateEditBox(m, { height = 22, maxLetters = 24, placeholder = L["Option %d"]:format(i) })
            ob:SetPoint("TOPLEFT", 16, oy)
            ob:SetPoint("TOPRIGHT", -16, oy)
            m.optInputs[i] = ob
        end

        local btnCancel = Theme:CreateButton(m, 84, 24, L["Cancel"], "default")
        Theme:AutoFitButton(btnCancel, 78, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnSave = Theme:CreateButton(m, 124, 24, L["Create Poll"], "primary")
        Theme:AutoFitButton(btnSave, 112, 16, 175)
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            local opts = {}
            for _, ob in ipairs(m.optInputs) do
                local val = Compat.Trim and Compat.Trim(ob:GetText() or "") or (ob:GetText() or "")
                if val ~= "" then opts[#opts + 1] = val end
            end
            if ns.Clan and ns.Clan.CreatePoll and ns.Clan:CreatePoll(m.qIn:GetText(), opts) then
                m:Hide()
                if type(m._onCreated) == "function" then m._onCreated() end
            end
        end)
        m.btnSave = btnSave

        UI._modals.guildPollCreate = m
        f = m
    end
    f._onCreated = onCreated
    PrepareTopOverlayModal(f, 855)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnSave, "primary")
    f.qIn:SetText("")
    for _, ob in ipairs(f.optInputs) do ob:SetText("") end
    f:Show()
    f:Raise()
    f.qIn:SetFocus()
end

function UI:OpenGuildPollsModal()
    local f = UI._modals.guildPolls
    if not f then
        local m = CreateFrame("Frame", "SocialCentralGuildPollsModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(450, 380)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_guild_polls" })
        table.insert(UISpecialFrames, "SocialCentralGuildPollsModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Guild Polls & Voting"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Guild Polls & Voting"],
            L["Displays active and closed guild polls so members can cast or change their vote directly in-game."],
            L["Click any option button to vote; officers can also start New Poll or Close / Delete finished votes."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local scroll = Theme:CreateScrollList(m, 118, function(rowParent, _, rowHeight)
            local row = CreateFrame("Frame", nil, rowParent, "BackdropTemplate")
            row:SetHeight(rowHeight)
            row.titleLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.titleLbl:SetPoint("TOPLEFT", 8, -6)
            row.titleLbl:SetPoint("TOPRIGHT", -64, -6)
            row.titleLbl:SetJustifyH("LEFT")
            row.titleLbl:SetWordWrap(false)

            row.metaLbl = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.metaLbl:SetPoint("TOPRIGHT", -8, -7)
            row.metaLbl:SetJustifyH("RIGHT")

            row.optBtns = {}
            for oi = 1, 5 do
                local ob = Theme:CreateButton(row, 180, 18, "", "default")
                ob:SetPoint("TOPLEFT", 8 + ((oi % 2 == 1) and 0 or 196), -26 - (math.floor((oi - 1) / 2) * 21))
                ob._pollOptIdx = oi
                ob:SetScript("OnClick", function(selfBtn)
                    if selfBtn._pollId and selfBtn._pollOptIdx and ns.Clan and ns.Clan.VotePoll then
                        ns.Clan:VotePoll(selfBtn._pollId, selfBtn._pollOptIdx)
                        UI:OpenGuildPollsModal()
                    end
                end)
                ob:Hide()
                row.optBtns[oi] = ob
            end
            row.delBtn = Theme:CreateButton(row, 62, 18, L["Close"], "danger")
            Theme:AutoFitButton(row.delBtn, 58, 12, 104)
            row.delBtn:SetPoint("BOTTOMRIGHT", -8, 6)
            row.delBtn:SetScript("OnClick", function(selfBtn)
                if selfBtn._pollId and ns.Clan and ns.Clan.CloseOrDeletePoll then
                    ns.Clan:CloseOrDeletePoll(selfBtn._pollId, selfBtn._pollClosed == true)
                    UI:OpenGuildPollsModal()
                end
            end)
            row.delBtn:Hide()
            return row
        end, function(row, item, _, pal)
            Theme:ApplyBackdrop(row, "inset", pal)
            row.titleLbl:SetText((item.closed and "|cff8b949e[" .. L["Closed"] .. "]|r " or "|cffffd24d") .. (item.title or "?") .. "|r")
            local voteCnt = item.totalVotes or 0
            row.metaLbl:SetText((voteCnt == 1) and L["1 vote"] or L["%d votes"]:format(voteCnt))
            for oi, ob in ipairs(row.optBtns) do
                local optTxt = item.options and item.options[oi]
                if optTxt then
                    local cnt = (item.counts and item.counts[oi]) or 0
                    local pct = ((item.totalVotes or 0) > 0) and math.floor((cnt / item.totalVotes) * 100 + 0.5) or 0
                    local mark = (item.myVote == oi) and "|cff3fb950[x]|r " or ""
                    Theme:StyleButton(ob, (item.myVote == oi) and "primary" or "default")
                    Theme:SetButtonText(ob, ("%s%s (%d%%)"):format(mark, optTxt, pct))
                    ob:SetEnabled(not item.closed)
                    ob._pollId = item.id
                    ob:Show()
                else
                    ob._pollId = nil
                    ob:Hide()
                end
            end
            local canManage = ns.Clan and ns.Clan.CanManagePolls and ns.Clan:CanManagePolls()
            row.delBtn:SetShown(canManage == true)
            if canManage then
                row.delBtn._pollId = item.id
                row.delBtn._pollClosed = (item.closed == true)
                Theme:StyleButton(row.delBtn, "danger")
                Theme:SetButtonText(row.delBtn, item.closed and L["Delete"] or L["Close"])
            else
                row.delBtn._pollId = nil
                row.delBtn._pollClosed = nil
            end
        end)
        scroll.container:SetPoint("TOPLEFT", 12, -40)
        scroll.container:SetPoint("BOTTOMRIGHT", -12, 44)
        m.scroll = scroll

        local btnNew = Theme:CreateButton(m, 130, 24, "+ " .. L["New Poll"], "primary")
        Theme:AutoFitButton(btnNew, 116, 16, 185)
        btnNew:SetPoint("BOTTOMLEFT", 12, 10)
        btnNew:SetScript("OnClick", function()
            UI:OpenCreateGuildPollModal(function()
                if UI._modals.guildPolls and UI._modals.guildPolls:IsShown() then
                    UI:OpenGuildPollsModal()
                end
            end)
        end)
        m.btnNew = btnNew

        local btnClose = Theme:CreateButton(m, 84, 24, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 76, 14, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -12, 10)
        btnClose:SetScript("OnClick", function() m:Hide() end)
        m.btnClose = btnClose

        UI._modals.guildPolls = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    Theme:StyleButton(f.btnNew, "primary")
    Theme:StyleButton(f.btnClose, "default")
    f.scroll:RefreshTheme()
    local canCreate = ns.Clan and ns.Clan.CanManagePolls and ns.Clan:CanManagePolls()
    f.btnNew:SetShown(canCreate == true)
    local polls = (ns.Clan and ns.Clan.GetPollsList) and ns.Clan:GetPollsList() or {}
    f.scroll:SetData(polls, L["No active Guild Polls yet."], false)
    f:Show()
    f:Raise()
end

function UI:OpenGuildRecruitmentModal()
    local f = UI._modals.guildRecruit
    if not f then
        local m = CreateFrame("Frame", "SocialCentralGuildRecruitModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(440, 310)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_guild_recruit" })
        table.insert(UISpecialFrames, "SocialCentralGuildRecruitModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["Guild Recruitment Card"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: Guild Recruitment Card"],
            L["Configures your guild's recruitment pitch, needed classes/roles, schedule, and minimum level — plus a quick /2 and /4 ad formatter."],
            L["Officers can toggle recruitment active, edit details and Save; anyone can click Copy /2 /4 Ad to copy a clean formatted post."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local recCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        recCb:SetSize(22, 22)
        recCb:SetPoint("TOPLEFT", 14, -42)
        local recLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        recLbl:SetPoint("LEFT", recCb, "RIGHT", 6, 0)
        recLbl:SetText(L["Guild is actively recruiting"])
        m.recCb = recCb
        m._recLbl = recLbl

        local rLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rLbl:SetPoint("TOPLEFT", 16, -74)
        rLbl:SetText(L["Needed Roles / Classes:"])
        local rIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 28, placeholder = L["e.g. Healers, Warlocks, Tanks"] })
        rIn:SetPoint("TOPLEFT", 16, -92)
        rIn:SetPoint("TOPRIGHT", -16, -92)
        m.rIn = rIn

        local sLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sLbl:SetPoint("TOPLEFT", 16, -124)
        sLbl:SetText(L["Raid / Activity Schedule:"])
        local sIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 36, placeholder = L["e.g. Tue/Thu 20:30 BRT"] })
        sIn:SetPoint("TOPLEFT", 16, -142)
        sIn:SetPoint("TOPRIGHT", -110, -142)
        m.sIn = sIn

        local lvLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lvLbl:SetPoint("TOPLEFT", sIn, "TOPRIGHT", 10, 18)
        lvLbl:SetText(L["Min Lv:"])
        local lvIn = Theme:CreateEditBox(m, { width = 56, height = 22, numeric = true, maxLetters = 2 })
        lvIn:SetPoint("TOPLEFT", sIn, "TOPRIGHT", 10, 0)
        m.lvIn = lvIn

        local pLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pLbl:SetPoint("TOPLEFT", 16, -174)
        pLbl:SetText(L["Recruitment Pitch:"])
        local pIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 90, placeholder = L["e.g. Friendly PvE/PvP guild clearing MC & BWL!"] })
        pIn:SetPoint("TOPLEFT", 16, -192)
        pIn:SetPoint("TOPRIGHT", -16, -192)
        m.pIn = pIn

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 76, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnCopy = Theme:CreateButton(m, 140, 24, L["Copy /2 /4 Ad"], "default")
        Theme:AutoFitButton(btnCopy, 118, 14, 175)
        btnCopy:SetPoint("BOTTOMLEFT", 16, 12)
        btnCopy:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.FormatGuildRecruitmentAd and UI.OpenCopyModal then
                UI:OpenCopyModal(ns.Clan:FormatGuildRecruitmentAd(), L["Copy Recruitment Ad"], L["Press Ctrl+C to copy and paste into Trade (/2) or World chat."])
            end
        end)
        m.btnCopy = btnCopy

        local btnSave = Theme:CreateButton(m, 118, 24, L["Save"], "primary")
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SaveGuildRecruitment then
                ns.Clan:SaveGuildRecruitment(m.recCb:GetChecked(), m.rIn:GetText(), m.sIn:GetText(), m.lvIn:GetText(), m.pIn:GetText())
            end
            m:Hide()
        end)
        m.btnSave = btnSave

        UI._modals.guildRecruit = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnCopy, "default")
    Theme:StyleButton(f.btnSave, "primary")

    local rec = (ns.Clan and ns.Clan.GetGuildRecruitment) and ns.Clan:GetGuildRecruitment() or {}
    local canEdit = (ns.Clan and ns.Clan.CanManagePolls and ns.Clan:CanManagePolls()) == true
    f.recCb:SetChecked(rec.recruiting == true)
    f.recCb:SetEnabled(canEdit)
    f.rIn:SetText(rec.roles or "")
    f.rIn:SetEnabled(canEdit)
    f.sIn:SetText(rec.schedule or "")
    f.sIn:SetEnabled(canEdit)
    f.lvIn:SetText(tostring(rec.minLevel or 1))
    f.lvIn:SetEnabled(canEdit)
    f.pIn:SetText(rec.pitch or "")
    f.pIn:SetEnabled(canEdit)
    f.btnSave:SetEnabled(canEdit)
    f:Show()
    f:Raise()
end

function UI:OpenMySocialProfileModal()
    local f = UI._modals.mySocialProfile
    if not f then
        local m = CreateFrame("Frame", "SocialCentralMyProfileModal", UIParent, "BackdropTemplate")
        m._scBlizzHeaderH = 34
        m:Hide()
        m:SetSize(478, 286)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 845)
        Theme:MakeMovable(m, { key = "modal_my_social_profile" })
        table.insert(UISpecialFrames, "SocialCentralMyProfileModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L["My Social Profile (Opt-In)"])
        m._title = title

        local closeX = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeX:SetPoint("TOPRIGHT", -8, -8)
        m.closeX = closeX
        m.topCloseBtn = closeX

        m.helpBtn = AddHelp(
            m,
            closeX,
            L["Help: My Social Profile"],
            L["Shares an optional voluntary badge (main role, play status, languages, schedule, short bio) shown in tooltips for friends and guildmates."],
            L["Check the share option to opt in, fill what you want others to see, and click Save. Uncheck anytime to stay private."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeX, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local enCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        enCb:SetSize(22, 22)
        enCb:SetPoint("TOPLEFT", 14, -42)
        local enLbl = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        enLbl:SetPoint("LEFT", enCb, "RIGHT", 6, 0)
        enLbl:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        enLbl:SetJustifyH("LEFT")
        enLbl:SetWordWrap(false)
        enLbl:SetText(L["Share my voluntary Social Profile in tooltips"])
        m.enCb = enCb
        m._enLbl = enLbl

        local roleLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        roleLbl:SetPoint("TOPLEFT", 16, -74)
        roleLbl:SetText(L["Main Role:"])
        m._role = "DPS"
        m._roleBtns = {}
        local prevR = roleLbl
        for _, rId in ipairs({ "TANK", "HEALER", "DPS" }) do
            local rb = Theme:CreateButton(m, 76, 22, ROLE_LABELS[rId] or rId, "default")
            Theme:AutoFitButton(rb, 66, 12, 108)
            rb:SetPoint("LEFT", prevR, "RIGHT", 8, 0)
            rb:SetScript("OnClick", function()
                m._role = rId
                for _, item in ipairs(m._roleBtns) do
                    Theme:SetButtonActive(item.btn, m._role == item.id, "default")
                end
            end)
            m._roleBtns[#m._roleBtns + 1] = { id = rId, btn = rb }
            prevR = rb
        end

        local avLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        avLbl:SetPoint("TOPLEFT", 16, -106)
        avLbl:SetText(L["Status:"])
        m._avail = "OPEN"
        m._availBtns = {}
        local prevA = avLbl
        for _, av in ipairs({
            { id = "OPEN", label = L["Open to Groups"] },
            { id = "QUEST", label = L["Questing"] },
            { id = "BUSY", label = L["Busy"] },
        }) do
            local ab = Theme:CreateButton(m, 96, 22, av.label, "default")
            Theme:AutoFitButton(ab, 66, 12, 168)
            ab:SetPoint("LEFT", prevA, "RIGHT", 6, 0)
            ab:SetScript("OnClick", function()
                m._avail = av.id
                for _, item in ipairs(m._availBtns) do
                    Theme:SetButtonActive(item.btn, m._avail == item.id, "default")
                end
            end)
            m._availBtns[#m._availBtns + 1] = { id = av.id, btn = ab }
            prevA = ab
        end

        local langLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        langLbl:SetPoint("TOPLEFT", 16, -138)
        langLbl:SetText(L["Languages & Play Hours:"])
        local langIn = Theme:CreateEditBox(m, { width = 120, height = 22, maxLetters = 18, placeholder = "PT / EN" })
        langIn:SetPoint("TOPLEFT", 16, -156)
        m.langIn = langIn

        local hrsIn = Theme:CreateEditBox(m, { height = 22, maxLetters = 28, placeholder = L["e.g. Weeknights 20:00-23:00"] })
        hrsIn:SetPoint("LEFT", langIn, "RIGHT", 8, 0)
        hrsIn:SetPoint("RIGHT", m, "RIGHT", -16, 0)
        m.hrsIn = hrsIn

        local bioLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bioLbl:SetPoint("TOPLEFT", 16, -188)
        bioLbl:SetText(L["Short Bio (optional):"])
        local bioIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 70, placeholder = L["e.g. Chill dungeon tank, Discord ready"] })
        bioIn:SetPoint("TOPLEFT", 16, -206)
        bioIn:SetPoint("TOPRIGHT", -16, -206)
        m.bioIn = bioIn

        local footRule = m:CreateTexture(nil, "ARTWORK", nil, 1)
        footRule:SetHeight(1)
        footRule:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 14, 44)
        footRule:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 44)
        footRule:SetColorTexture(0.68, 0.56, 0.28, 0.26)

        local btnCancel = Theme:CreateButton(m, 80, 24, L["Close"], "default")
        Theme:AutoFitButton(btnCancel, 76, 14, 126)
        btnCancel:SetPoint("BOTTOMRIGHT", -16, 12)
        btnCancel:SetScript("OnClick", function() m:Hide() end)
        m.btnCancel = btnCancel

        local btnSave = Theme:CreateButton(m, 118, 24, L["Save"], "primary")
        Theme:AutoFitButton(btnSave, 96, 16, 150)
        btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if ns.Clan and ns.Clan.SaveMySocialProfile then
                ns.Clan:SaveMySocialProfile({
                    enabled = m.enCb:GetChecked(),
                    role = m._role,
                    availability = m._avail,
                    langs = m.langIn:GetText(),
                    hours = m.hrsIn:GetText(),
                    bio = m.bioIn:GetText(),
                })
            end
            m:Hide()
        end)
        m.btnSave = btnSave

        UI._modals.mySocialProfile = m
        f = m
    end

    PrepareTopOverlayModal(f, 845)
    Theme:ApplyBackdrop(f, "window")
    Theme:StyleButton(f.closeX, "default")
    if f.helpBtn and f.helpBtn.RefreshTheme then f.helpBtn:RefreshTheme() end
    Theme:StyleButton(f.btnCancel, "default")
    Theme:StyleButton(f.btnSave, "primary")

    local prof = (ns.Clan and ns.Clan.GetMySocialProfile) and ns.Clan:GetMySocialProfile() or {}
    f.enCb:SetChecked(prof.enabled == true)
    f._role = prof.role or "DPS"
    f._avail = prof.availability or "OPEN"
    for _, item in ipairs(f._roleBtns) do
        Theme:SetButtonActive(item.btn, f._role == item.id, "default")
    end
    for _, item in ipairs(f._availBtns) do
        Theme:SetButtonActive(item.btn, f._avail == item.id, "default")
    end
    f.langIn:SetText(prof.langs or "PT/EN")
    f.hrsIn:SetText(prof.hours or "")
    f.bioIn:SetText(prof.bio or "")
    f:Show()
    f:Raise()
end


function UI:_openAllianceManagementModalImpl()
    if not UI._allianceModalFrame then
        local m = CreateFrame("Frame", "SocialCentralAllianceModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(520, 440)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if m.SetClipsChildren then m:SetClipsChildren(false) end
        Theme:MakeMovable(m, { key = "modal_alliance_mgmt" })
        table.insert(UISpecialFrames, "SocialCentralAllianceModal")

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetPoint("TOPRIGHT", -36, -14)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(L["Alliance Management & Whitelist"])
        m.title = title

        local topCloseBtn = Theme:CreateCloseButton(m, {
            size = 22,
            onClick = function()
                if m.nameIn then m.nameIn:ClearFocus() end
                if m.tokenIn then m.tokenIn:ClearFocus() end
                m:Hide()
            end,
        })
        topCloseBtn:SetPoint("TOPRIGHT", -8, -8)
        m.topCloseBtn = topCloseBtn

        local helpBtn = AddHelp(
            m,
            topCloseBtn,
            L["Help: Cross-Guild Alliance"],
            L["Configure private cross-guild communication, shared Alliance chat, and member permissions."],
            L["Only Guild Leaders and appointed Alliance Managers can access this configuration. Toggle access for guild members individually or enable for all."],
            "RIGHT",
            "LEFT",
            -6,
            0,
            { target = title }
        )
        m.helpBtn = helpBtn
        if helpBtn then
            title:ClearAllPoints()
            title:SetPoint("TOPLEFT", 16, -14)
            title:SetPoint("TOPRIGHT", helpBtn, "TOPLEFT", -6, -4)
        end

        -- Checkbox: Enable Alliance
        local chkEnabled = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        chkEnabled:SetSize(22, 22)
        chkEnabled:SetPoint("TOPLEFT", 16, -42)
        local chkLabel = chkEnabled:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        chkLabel:SetPoint("LEFT", chkEnabled, "RIGHT", 4, 0)
        chkLabel:SetText(L["Enable Cross-Guild Alliance"])
        chkEnabled._label = chkLabel
        m.chkEnabled = chkEnabled

        -- Alliance Name input
        local nameLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("TOPLEFT", 16, -70)
        nameLbl:SetText(L["Alliance Name:"])
        local nameIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 40, placeholder = L["e.g. Frost Wolf Coalition"] })
        nameIn:SetPoint("TOPLEFT", 16, -86)
        nameIn:SetPoint("TOPRIGHT", -16, -86)
        m.nameIn = nameIn

        -- Alliance Token input
        local tokenLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tokenLbl:SetPoint("TOPLEFT", 16, -114)
        tokenLbl:SetText(L["Alliance Key / Token:"])
        local tokenIn = Theme:CreateEditBox(m, { height = 24, maxLetters = 32, placeholder = L["e.g. FWC-SECRET-TOKEN"] })
        tokenIn:SetPoint("TOPLEFT", 16, -130)
        tokenIn:SetPoint("TOPRIGHT", -16, -130)
        m.tokenIn = tokenIn

        -- Access Mode buttons
        local modeLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        modeLbl:SetPoint("TOPLEFT", 16, -158)
        modeLbl:SetText(L["Access Mode:"])

        m._accessMode = "WHITELIST"
        local btnModeWl = Theme:CreateButton(m, 140, 22, L["Whitelist Only"], "default")
        btnModeWl:SetPoint("TOPLEFT", 16, -174)
        Theme:AutoFitButton(btnModeWl, 110, 14, 180)

        local btnModeAll = Theme:CreateButton(m, 140, 22, L["All Guild Members"], "default")
        btnModeAll:SetPoint("LEFT", btnModeWl, "RIGHT", 8, 0)
        Theme:AutoFitButton(btnModeAll, 110, 14, 180)

        btnModeWl:SetScript("OnClick", function()
            m._accessMode = "WHITELIST"
            Theme:SetButtonActive(btnModeWl, true, "default")
            Theme:SetButtonActive(btnModeAll, false, "default")
            m:RefreshMembers()
        end)
        btnModeAll:SetScript("OnClick", function()
            m._accessMode = "ALL"
            Theme:SetButtonActive(btnModeWl, false, "default")
            Theme:SetButtonActive(btnModeAll, true, "default")
            m:RefreshMembers()
        end)
        m.btnModeWl = btnModeWl
        m.btnModeAll = btnModeAll

        -- Member whitelist section
        local wlTitle = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        wlTitle:SetPoint("TOPLEFT", 16, -202)
        wlTitle:SetText(L["Guild Member Authorization:"])

        local memberHolder = CreateFrame("Frame", nil, m, "BackdropTemplate")
        memberHolder:SetPoint("TOPLEFT", 16, -218)
        memberHolder:SetPoint("BOTTOMRIGHT", -16, 44)
        Theme:ApplyBackdrop(memberHolder, "inset")
        m.memberHolder = memberHolder

        local function CreateMemberRow(parent, _, rHeight)
            local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
            row:SetHeight(rHeight)

            row.nameFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.nameFs:SetPoint("LEFT", 8, 0)
            row.nameFs:SetWidth(132)
            row.nameFs:SetJustifyH("LEFT")
            row.nameFs:SetWordWrap(false)

            row.metaFs = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.metaFs:SetPoint("LEFT", row.nameFs, "RIGHT", 6, 0)
            row.metaFs:SetJustifyH("LEFT")
            row.metaFs:SetWordWrap(false)

            row.btnToggle = Theme:CreateButton(row, 86, 20, L["Alliance Access"], "default")
            Theme:AutoFitButton(row.btnToggle, 70, 12, 134)
            row.btnToggle:SetPoint("RIGHT", -6, 0)
            row.btnToggle:SetScript("OnClick", function()
                local it = row.item
                if it and ns.Clan then
                    ns.Clan:SetMemberAllianceAccess(it.lookupKey, not it.authorized, it.isManager)
                    m:RefreshMembers()
                end
            end)

            row.btnMgr = Theme:CreateButton(row, 76, 20, L["Manager"], "default")
            Theme:AutoFitButton(row.btnMgr, 60, 12, 90)
            row.btnMgr:SetPoint("RIGHT", row.btnToggle, "LEFT", -6, 0)
            row.metaFs:SetPoint("RIGHT", row.btnMgr, "LEFT", -6, 0)
            row.btnMgr:SetScript("OnClick", function()
                local it = row.item
                local canMgr = ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
                if it and ns.Clan and canMgr then
                    ns.Clan:SetMemberAllianceAccess(it.lookupKey, it.authorized, not it.isManager)
                    m:RefreshMembers()
                end
            end)

            return row
        end

        local function UpdateMemberRow(row, item)
            row.item = item
            local cR, cG, cB = 1, 1, 1
            if item.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.classFile] then
                local cc = RAID_CLASS_COLORS[item.classFile]
                cR, cG, cB = cc.r, cc.g, cc.b
            end
            row.nameFs:SetTextColor(cR, cG, cB)
            row.nameFs:SetText(item.displayName or "?")

            local rankTag = (item.rank and item.rank ~= "") and (" · " .. item.rank) or ""
            local lvlTag = item.level and item.level > 0 and L["Lv %d"]:format(item.level) or ""
            row.metaFs:SetText(lvlTag .. rankTag)

            local isAuth = (m._accessMode == "ALL") or item.authorized
            if isAuth then
                Theme:SetButtonText(row.btnToggle, "|cff3fb950" .. L["Alliance Access"] .. "|r")
                Theme:SetButtonActive(row.btnToggle, true, "default")
            else
                Theme:SetButtonText(row.btnToggle, "|cff8b949e" .. L["Alliance Access"] .. "|r")
                Theme:SetButtonActive(row.btnToggle, false, "default")
            end
            row.btnToggle:SetEnabled(m._accessMode == "WHITELIST")

            local isGM = ns.Clan and ns.Clan.IsGuildLeader and ns.Clan:IsGuildLeader()
            row.btnMgr:SetShown(isGM == true)
            row.metaFs:ClearAllPoints()
            row.metaFs:SetPoint("LEFT", row.nameFs, "RIGHT", 6, 0)
            row.metaFs:SetPoint("RIGHT", isGM and row.btnMgr or row.btnToggle, "LEFT", -6, 0)
            if item.isManager then
                Theme:SetButtonText(row.btnMgr, "|cff58a6ff" .. L["Manager"] .. "|r")
                Theme:SetButtonActive(row.btnMgr, true, "default")
            else
                Theme:SetButtonText(row.btnMgr, "|cff8b949e" .. L["Manager"] .. "|r")
                Theme:SetButtonActive(row.btnMgr, false, "default")
            end
        end

        local memberScroll = Theme:CreateScrollList(memberHolder, 26, CreateMemberRow, UpdateMemberRow)
        memberScroll.container:SetAllPoints()
        m.memberScroll = memberScroll

        function m:RefreshMembers()
            if ns.Clan and ns.Clan.GetGuildMembersWithAllianceStatus then
                local list = ns.Clan:GetGuildMembersWithAllianceStatus()
                memberScroll:SetData(list)
            end
        end

        -- Bottom Buttons
        local btnClose = Theme:CreateButton(m, 88, 26, L["Close"], "default")
        Theme:AutoFitButton(btnClose, 80, 14, 130)
        btnClose:SetPoint("BOTTOMRIGHT", -16, 10)
        btnClose:SetScript("OnClick", function()
            if m.nameIn then m.nameIn:ClearFocus() end
            if m.tokenIn then m.tokenIn:ClearFocus() end
            m:Hide()
        end)
        m.btnClose = btnClose

        local btnSave = Theme:CreateButton(m, 140, 26, L["Save Configuration"], "primary")
        Theme:AutoFitButton(btnSave, 110, 16, 180)
        btnSave:SetPoint("RIGHT", btnClose, "LEFT", -8, 0)
        btnSave:SetScript("OnClick", function()
            if not ns.Clan then return end
            local isEnabled = m.chkEnabled:GetChecked() and true or false
            local aName = m.nameIn:GetText() or ""
            local aToken = m.tokenIn:GetText() or ""
            if ns.Clan:SaveAllianceConfig(isEnabled, aName, aToken, m._accessMode) then
                m:Hide()
            end
        end)
        m.btnSave = btnSave

        UI._allianceModalFrame = m
    end

    PrepareTopOverlayModal(UI._allianceModalFrame, 840)
    local alPal = Theme:GetPalette()
    Theme:ApplyBackdrop(UI._allianceModalFrame, "window", alPal)
    if UI._allianceModalFrame.title and alPal then
        local tg = alPal.textGold or alPal.accent or { 1.0, 0.85, 0.30 }
        UI._allianceModalFrame.title:SetTextColor(tg[1], tg[2], tg[3])
    end
    if UI._allianceModalFrame.memberHolder then
        Theme:ApplyBackdrop(UI._allianceModalFrame.memberHolder, "inset", alPal)
    end
    if UI._allianceModalFrame.memberScroll and UI._allianceModalFrame.memberScroll.RefreshTheme then
        UI._allianceModalFrame.memberScroll:RefreshTheme()
    end
    Theme:StyleButton(UI._allianceModalFrame.topCloseBtn, "default")
    if UI._allianceModalFrame.helpBtn and UI._allianceModalFrame.helpBtn.RefreshTheme then
        UI._allianceModalFrame.helpBtn:RefreshTheme()
    end
    if UI._allianceModalFrame.helpBtn and Theme.SyncSubtreeLayers then
        Theme:SyncSubtreeLayers(UI._allianceModalFrame, 8)
    end
    Theme:StyleButton(UI._allianceModalFrame.btnClose, "default")
    Theme:StyleButton(UI._allianceModalFrame.btnSave, "primary")

    local cfg = ns.Clan and ns.Clan.GetAllianceConfig and ns.Clan:GetAllianceConfig() or {}
    UI._allianceModalFrame.chkEnabled:SetChecked(cfg.enabled == true)
    if Theme.StyleCheckbox then
        Theme:StyleCheckbox(UI._allianceModalFrame.chkEnabled, UI._allianceModalFrame.chkEnabled._label)
    end
    UI._allianceModalFrame.nameIn:SetText(cfg.name or "")
    UI._allianceModalFrame.tokenIn:SetText(cfg.token or "")
    UI._allianceModalFrame._accessMode = (cfg.accessMode == "ALL") and "ALL" or "WHITELIST"

    Theme:SetButtonActive(UI._allianceModalFrame.btnModeWl, UI._allianceModalFrame._accessMode == "WHITELIST", "default")
    Theme:SetButtonActive(UI._allianceModalFrame.btnModeAll, UI._allianceModalFrame._accessMode == "ALL", "default")

    UI._allianceModalFrame:RefreshMembers()
    UI._allianceModalFrame:Show()
    if UI._allianceModalFrame.Raise then UI._allianceModalFrame:Raise() end
end



function UI:_openGuildRosterHistoryModalImpl()
    local m = UI._rosterHistoryModal
    if not m then
        m = CreateFrame("Frame", "SocialCentralRosterHistoryModal", UIParent, "BackdropTemplate")
        m:Hide()
        m._scBlizzHeaderH = 34
        m:SetSize(540, 420)
        m:SetPoint("CENTER")
        PrepareTopOverlayModal(m, 840)
        if Theme and Theme.MakeMovable then
            Theme:MakeMovable(m, { key = "rosterHistoryModal" })
        else
            m:SetMovable(true)
            m:SetClampedToScreen(true)
            m:RegisterForDrag("LeftButton")
        end
        if UISpecialFrames then
            local exists = false
            for _, fn in ipairs(UISpecialFrames) do
                if fn == "SocialCentralRosterHistoryModal" then exists = true; break end
            end
            if not exists then table.insert(UISpecialFrames, "SocialCentralRosterHistoryModal") end
        end
        Theme:ApplyBackdrop(m, "window")
        if Theme and Theme.RestoreWindowPosition then
            Theme:RestoreWindowPosition(m, "rosterHistoryModal")
        end

        m._filter = "ALL"
        m._query = ""

        local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText(L["Guild Roster History"])
        m.title = title

        local closeBtn = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        m.closeBtn = closeBtn

        m.helpBtn = AddHelp(
            m,
            closeBtn,
            L["Help: Guild Roster History"],
            L["Tracks guild members who joined, left, or changed ranks with timestamps and levels so officers can review recent roster activity."],
            L["Filter by Joins, Leaves, or Ranks, search by player name, adjust history retention (Keep:), or copy the filtered log."],
            "RIGHT",
            "LEFT",
            -4,
            0,
            { target = m }
        )
        title:SetPoint("TOPRIGHT", m.helpBtn or closeBtn, "LEFT", -8, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)

        local summary = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        summary:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
        summary:SetPoint("RIGHT", m.helpBtn or closeBtn, "LEFT", -8, 0)
        summary:SetJustifyH("LEFT")
        summary:SetWordWrap(false)
        m.summary = summary

        local bar = CreateFrame("Frame", nil, m)
        bar:SetPoint("TOPLEFT", 12, -52)
        bar:SetPoint("TOPRIGHT", -12, -52)
        bar:SetHeight(24)

        local clearBtn = Theme:CreateButton(bar, 24, 22, "", "danger")
        Theme:ConfigureIconButton(clearBtn, 24, 22, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", {
            size = 17,
            color = { 1.0, 0.45, 0.45 },
            title = L["Clear History"],
            desc = L["Shows recent guild joins, leaves, and rank changes observed on your character."],
        })
        clearBtn:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
        clearBtn:SetScript("OnClick", function()
            local list = ns.Clan and ns.Clan.GetRosterHistory and ns.Clan:GetRosterHistory() or {}
            if #list == 0 then return end
            UI:OpenConfirmModal({
                title = L["Clear History"],
                message = (#list == 1)
                    and L["Are you sure you want to clear this 1 saved guild roster history entry?"]
                    or L["Are you sure you want to clear all %d saved guild roster history entries?"]:format(#list),
                confirmText = L["Clear"],
                confirmVariant = "danger",
                onConfirm = function()
                    if ns.Clan and ns.Clan.ClearRosterHistory then
                        ns.Clan:ClearRosterHistory()
                    end
                    if m.Refresh then m:Refresh(true) end
                end,
            })
        end)
        m.clearBtn = clearBtn

        local copyBtn = Theme:CreateButton(bar, 24, 22, "", "default")
        Theme:ConfigureIconButton(copyBtn, 24, 22, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", {
            size = 14,
            title = L["Copy History"],
            desc = L["Click 'History' to view and optionally copy the recent Guild Roster changelog."],
        })
        copyBtn:SetPoint("RIGHT", clearBtn, "LEFT", -4, 0)
        copyBtn:SetScript("OnClick", function()
            local rows = m._filteredRows or {}
            if #rows == 0 then return end
            local kindMap = {
                JOINED = L["Joined Guild"],
                LEFT = L["Left Guild"],
                PROMOTED = L["Promoted"],
                DEMOTED = L["Demoted"],
                RANK = L["Rank Changed"],
            }
            local lines = {}
            for _, h in ipairs(rows) do
                local stamp = h.ts and date("%Y-%m-%d %H:%M", h.ts) or ""
                local kLbl = kindMap[h.kind] or h.kind or "?"
                local lvlTxt = (h.level and h.level > 0) and (" Lv" .. tostring(h.level)) or ""
                local det = (h.detail and h.detail ~= "") and (" (" .. h.detail .. ")") or ""
                local zTxt = (h.zone and h.zone ~= "") and (" · " .. h.zone) or ""
                lines[#lines + 1] = string.format("[%s] %s: %s%s%s%s", stamp, kLbl, h.name or "?", lvlTxt, det, zTxt)
            end
            UI:OpenCopyModal(table.concat(lines, "\n"), L["Guild Roster History"], L["Shows recent guild joins, leaves, and rank changes observed on your character."])
        end)
        m.copyBtn = copyBtn

        local limitHelp = AddHelp(
            bar,
            bar,
            L["Help: Guild Roster History Limit"],
            L["Controls how many recent guild joins, departures, and rank changes are stored locally (up to 500 lightweight entries, ~60 days retention)."],
            L["Pick a limit from the menu without impacting game performance; older entries are trimmed automatically."],
            "RIGHT",
            "RIGHT",
            -56,
            0
        )
        limitHelp:ClearAllPoints()
        limitHelp:SetPoint("RIGHT", copyBtn, "LEFT", -4, 0)

        local limitBtn = Theme:CreateButton(bar, 86, 22, L["Keep: %d"]:format(50) .. " v", "default")
        Theme:AutoFitButton(limitBtn, 72, 12, 118)
        limitBtn:SetPoint("RIGHT", limitHelp, "LEFT", -3, 0)
        limitBtn:SetScript("OnClick", function(selfBtn)
            local choices = { 25, 50, 100, 200 }
            local curLim = ns.Clan and ns.Clan.GetRosterHistoryLimit and ns.Clan:GetRosterHistoryLimit() or 50
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(selfBtn, function(_, root)
                    root:CreateTitle(L["History Limit"])
                    for _, n in ipairs(choices) do
                        local val = n
                        root:CreateRadio(L["%d entries"]:format(val), function()
                            return curLim == val
                        end, function()
                            if ns.Clan and ns.Clan.SetRosterHistoryLimit then
                                ns.Clan:SetRosterHistoryLimit(val)
                            end
                            if m.Refresh then m:Refresh(false) end
                        end)
                    end
                end)
            else
                local nextVal = choices[1]
                for idx, n in ipairs(choices) do
                    if n == curLim then nextVal = choices[(idx % #choices) + 1]; break end
                end
                if ns.Clan and ns.Clan.SetRosterHistoryLimit then
                    ns.Clan:SetRosterHistoryLimit(nextVal)
                end
                if m.Refresh then m:Refresh(false) end
            end
        end)
        m.limitBtn = limitBtn

        local filterDefs = {
            { id = "ALL", title = L["All"], tex = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", sz = 15, col = { 0.96, 0.76, 0.22 } },
            { id = "JOINED", title = L["Joined Guild"], tex = "Interface\\PaperDollInfoFrame\\Character-Plus", sz = 14, col = { 0.28, 0.88, 0.45 }, icoCol = { 0.45, 0.95, 0.55 } },
            { id = "LEFT", title = L["Left Guild"], tex = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", sz = 13, col = { 0.96, 0.35, 0.35 }, icoCol = { 1.0, 0.45, 0.45 } },
            { id = "RANK", title = L["Rank Changed"], tex = "Interface\\GroupFrame\\UI-Group-LeaderIcon", sz = 15, col = { 0.40, 0.78, 1.0 } },
        }
        m.filterBtns = {}
        local anchorRight = limitBtn
        for idx = #filterDefs, 1, -1 do
            local def = filterDefs[idx]
            local fBtn = Theme:CreateButton(bar, 24, 22, "", "default")
            fBtn._fId = def.id
            Theme:ConfigureIconButton(fBtn, 24, 22, def.tex, {
                size = def.sz,
                color = def.icoCol,
                toggle = true,
                active = (def.id == "ALL"),
                activeColor = def.col,
                title = def.title,
            })
            fBtn:SetPoint("RIGHT", anchorRight, "LEFT", -3, 0)
            fBtn:SetScript("OnClick", function()
                m._filter = def.id
                if m.Refresh then m:Refresh(true) end
            end)
            m.filterBtns[#m.filterBtns + 1] = fBtn
            anchorRight = fBtn
        end

        local histSearchBox = Theme:CreateEditBox(bar, {
            height = 22,
            placeholder = L["Search..."],
            clearButton = true,
            searchIcon = true,
        })
        histSearchBox:SetPoint("LEFT", bar, "LEFT", 0, 0)
        histSearchBox:SetPoint("RIGHT", anchorRight, "LEFT", -6, 0)
        histSearchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        histSearchBox:HookScript("OnTextChanged", function(self)
            m._query = Compat.Trim(self:GetText() or ""):lower()
            if m.Refresh then m:Refresh(true) end
        end)
        m.searchBox = histSearchBox

        local listHolder = CreateFrame("Frame", nil, m, "BackdropTemplate")
        listHolder:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
        listHolder:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -12, 12)
        Theme:ApplyBackdrop(listHolder, "inset")
        m.listHolder = listHolder

        local scroll = Theme:CreateScrollList(listHolder, 44, function(rowParent, _, rowHeight)
            local row = CreateFrame("Frame", nil, rowParent, "BackdropTemplate")
            row:SetHeight(rowHeight)

            row.stripe = row:CreateTexture(nil, "ARTWORK", nil, 2)
            row.stripe:SetWidth(3)
            row.stripe:SetPoint("TOPLEFT", 2, -4)
            row.stripe:SetPoint("BOTTOMLEFT", 2, 4)

            row.classIco = row:CreateTexture(nil, "ARTWORK", nil, 2)
            row.classIco:SetSize(22, 22)
            row.classIco:SetPoint("LEFT", 10, 0)
            row.classIco:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")

            row.timeTop = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.timeTop:SetPoint("TOPRIGHT", -8, -6)
            row.timeTop:SetJustifyH("RIGHT")

            row.timeBot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.timeBot:SetPoint("BOTTOMRIGHT", -8, 6)
            row.timeBot:SetJustifyH("RIGHT")

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.nameText:SetPoint("TOPLEFT", row.classIco, "TOPRIGHT", 8, 5)
            row.nameText:SetPoint("RIGHT", row.timeTop, "LEFT", -8, 0)
            row.nameText:SetJustifyH("LEFT")
            row.nameText:SetWordWrap(false)

            row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.subText:SetPoint("BOTTOMLEFT", row.classIco, "BOTTOMRIGHT", 8, -4)
            row.subText:SetPoint("RIGHT", row.timeBot, "LEFT", -8, 0)
            row.subText:SetJustifyH("LEFT")
            row.subText:SetWordWrap(false)
            return row
        end, function(row, item, idx, pal)
            if idx % 2 == 0 then
                Theme:ApplyBackdrop(row, "rowAlt", pal)
            else
                Theme:ApplyBackdrop(row, "row", pal)
            end
            local kind = item.kind or "RANK"
            local sr, sg, sb, badgeHex, badgeLbl = 0.40, 0.78, 1.0, "|cff58a6ff", L["Rank Changed"]
            if kind == "JOINED" then
                sr, sg, sb, badgeHex, badgeLbl = 0.25, 0.85, 0.42, "|cff3fb950", L["Joined Guild"]
            elseif kind == "LEFT" then
                sr, sg, sb, badgeHex, badgeLbl = 0.92, 0.32, 0.32, "|cfff54747", L["Left Guild"]
            elseif kind == "PROMOTED" then
                sr, sg, sb, badgeHex, badgeLbl = 0.30, 0.82, 1.0, "|cff58c4ff", L["Promoted"]
            elseif kind == "DEMOTED" then
                sr, sg, sb, badgeHex, badgeLbl = 0.98, 0.62, 0.22, "|cffff9b3d", L["Demoted"]
            end
            row.stripe:SetColorTexture(sr, sg, sb, 0.95)

            local coords = item.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.classFile]
            if coords then
                row.classIco:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                row.classIco:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
                row.classIco:SetAlpha(1.0)
                row.classIco:Show()
            else
                row.classIco:SetTexture("Interface\\Icons\\INV_Shirt_GuildTabard_01")
                row.classIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.classIco:SetAlpha(0.85)
                row.classIco:Show()
            end

            local nameHex = item.classFile and Compat.ClassHex(item.classFile) or "|cffffffff"
            local lvlPart = (item.level and item.level > 0) and (" |cff9da7b5" .. L["Lv %d"]:format(item.level) .. "|r") or ""
            row.nameText:SetText(nameHex .. tostring(item.name or "?") .. "|r" .. lvlPart)

            local subParts = { badgeHex .. badgeLbl .. "|r" }
            if item.detail and item.detail ~= "" then
                subParts[#subParts + 1] = "|cffe6edf3" .. tostring(item.detail) .. "|r"
            end
            if item.zone and item.zone ~= "" then
                subParts[#subParts + 1] = "|cff9da7b5" .. tostring(item.zone) .. "|r"
            end
            row.subText:SetText(table.concat(subParts, " · "))

            row.timeTop:SetText(item.ts and date("%d/%m %H:%M", item.ts) or "")
            row.timeTop:SetTextColor(0.84, 0.88, 0.94)
            row.timeBot:SetText(item.ts and Compat.FormatRelativeTime(item.ts, L) or "")
        end)
        scroll.container:ClearAllPoints()
        scroll.container:SetPoint("TOPLEFT", listHolder, "TOPLEFT", 4, -4)
        scroll.container:SetPoint("BOTTOMRIGHT", listHolder, "BOTTOMRIGHT", -4, 4)
        m.scroll = scroll

        function m:Refresh(resetScroll)
            local p = Theme:GetPalette()
            Theme:ApplyBackdrop(self, "window", p)
            Theme:ApplyBackdrop(self.listHolder, "inset", p)
            local tc = p.textGold or p.accent or { 1.0, 0.85, 0.25 }
            self.title:SetTextColor(tc[1], tc[2], tc[3])

            local lim = ns.Clan and ns.Clan.GetRosterHistoryLimit and ns.Clan:GetRosterHistoryLimit() or 50
            Theme:SetButtonText(self.limitBtn, L["Keep: %d"]:format(lim) .. " v")
            Theme:AutoFitButton(self.limitBtn, 72, 12, 118)

            for _, fBtn in ipairs(self.filterBtns) do
                Theme:SetIconToggle(fBtn, self._filter == fBtn._fId)
            end

            local all = (ns.Clan and ns.Clan.GetRosterHistory and ns.Clan:GetRosterHistory()) or {}
            local cJoin, cLeft, cRank = 0, 0, 0
            local filtered = {}
            local q = self._query or ""
            for _, h in ipairs(all) do
                local k = h.kind or "RANK"
                if k == "JOINED" then cJoin = cJoin + 1
                elseif k == "LEFT" then cLeft = cLeft + 1
                else cRank = cRank + 1 end

                local matchKind = (self._filter == "ALL")
                    or (self._filter == "JOINED" and k == "JOINED")
                    or (self._filter == "LEFT" and k == "LEFT")
                    or (self._filter == "RANK" and (k == "RANK" or k == "PROMOTED" or k == "DEMOTED"))
                if matchKind then
                    local matchQ = (q == "")
                        or tostring(h.name or ""):lower():find(q, 1, true)
                        or tostring(h.detail or ""):lower():find(q, 1, true)
                        or tostring(h.zone or ""):lower():find(q, 1, true)
                    if matchQ then
                        filtered[#filtered + 1] = h
                    end
                end
            end
            self._filteredRows = filtered
            local joinTxt = (cJoin == 1) and L["1 joined"] or string.format(L["%d joined"], cJoin)
            local leftTxt = (cLeft == 1) and L["1 left"] or string.format(L["%d left"], cLeft)
            local rankTxt = (cRank == 1) and L["1 rank"] or string.format(L["%d rank"], cRank)
            self.summary:SetText(string.format("%s · %s · %s  |cff8b949e(%d / %d)|r",
                joinTxt, leftTxt, rankTxt, #all, lim
            ))
            self.copyBtn:SetEnabled(#filtered > 0)
            self.clearBtn:SetEnabled(#all > 0)
            self.scroll:SetData(filtered, L["No guild roster changes recorded yet this session."], resetScroll)
        end

        ns:On("CLAN_UPDATED", function()
            if m and m:IsShown() then
                m:Refresh(false)
            end
        end)
        UI._rosterHistoryModal = m
    end

    PrepareTopOverlayModal(m, 840)
    Theme:ApplyBackdrop(m, "window")
    if m.listHolder then Theme:ApplyBackdrop(m.listHolder, "inset") end
    if m.closeBtn then Theme:StyleButton(m.closeBtn, "default") end
    if m.clearBtn then Theme:StyleButton(m.clearBtn, "danger") end
    if m.copyBtn then Theme:StyleButton(m.copyBtn, "default") end
    if m.limitBtn then Theme:StyleButton(m.limitBtn, "default") end
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    for _, fb in ipairs(m.filterBtns or {}) do
        Theme:StyleButton(fb, "default")
    end
    if m.scroll and m.scroll.RefreshTheme then m.scroll:RefreshTheme() end
    m:Show()
    m:Raise()
    m:Refresh(true)
end

local function ExecuteCommandModalEntry(entry)
    if type(entry) ~= "table" then return end
    if entry.isSocialCentral then
        local scFn = _G.SlashCmdList and _G.SlashCmdList.SOCIALCENTRAL
        if type(scFn) == "function" then
            if UI._commandsModalFrame then UI._commandsModalFrame:Hide() end
            pcall(scFn, tostring(entry.subArg or ""))
            return
        end
    elseif type(entry.slashFn) == "function" and entry.canExec then
        if UI._commandsModalFrame then UI._commandsModalFrame:Hide() end
        local eb = (_G.ChatEdit_GetLastActiveWindow and _G.ChatEdit_GetLastActiveWindow())
            or (_G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.editBox)
            or nil
        pcall(entry.slashFn, "", eb)
        return
    end
    if UI._commandsModalFrame then UI._commandsModalFrame:Hide() end
    PrefillCommandInActiveChat(entry.insert or entry.cmd or "")
end

function UI._CreateCommandsModalCard(content, onSelectEntry)
    local card = CreateFrame("Frame", nil, content, "BackdropTemplate")
    card:SetSize(710, 68)

    local stripe = card:CreateTexture(nil, "ARTWORK", nil, 1)
    stripe:SetWidth(3)
    stripe:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    stripe:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
    stripe:SetTexture(WHITE8X8)
    card.stripe = stripe

    local fillBtn = Theme:CreateButton(card, 112, 22, L["Fill in Chat"], "default")
    Theme:AutoFitButton(fillBtn, 90, 14, 190)
    fillBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -10)
    fillBtn:SetScript("OnClick", function()
        local entry = card._cmdEntry
        if not entry then return end
        if UI._commandsModalFrame then UI._commandsModalFrame:Hide() end
        PrefillCommandInActiveChat(entry.insert or entry.cmd or "")
    end)
    card.fillBtn = fillBtn

    local runBtn = Theme:CreateButton(card, 88, 22, L["Run"], "primary")
    Theme:AutoFitButton(runBtn, 72, 14, 150)
    runBtn:SetPoint("RIGHT", fillBtn, "LEFT", -6, 0)
    runBtn:SetScript("OnClick", function()
        if card._cmdEntry then
            onSelectEntry(card._cmdEntry)
        end
    end)
    card.runBtn = runBtn

    local cmdTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("heading"))
    cmdTxt:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -9)
    cmdTxt:SetJustifyH("LEFT")
    cmdTxt:SetWordWrap(true)
    card.cmdTxt = cmdTxt

    local descTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    descTxt:SetPoint("TOPLEFT", cmdTxt, "BOTTOMLEFT", 0, -4)
    descTxt:SetJustifyH("LEFT")
    descTxt:SetWordWrap(true)
    if descTxt.SetSpacing then descTxt:SetSpacing(2) end
    card.descTxt = descTxt

    local aliasTxt = card:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    aliasTxt:SetPoint("TOPLEFT", descTxt, "BOTTOMLEFT", 0, -4)
    aliasTxt:SetJustifyH("LEFT")
    aliasTxt:SetWordWrap(true)
    card.aliasTxt = aliasTxt

    return card
end

function UI._PopulateCommandsModal(m)
    m:SetSize(784, 594)
    m:SetPoint("CENTER")
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    if type(UISpecialFrames) == "table" then
        local hasSpec = false
        for _, fn in ipairs(UISpecialFrames) do
            if fn == "SocialCentralCommandsModal" then
                hasSpec = true
                break
            end
        end
        if not hasSpec then
            table.insert(UISpecialFrames, "SocialCentralCommandsModal")
        end
    end
    m._scBlizzHeaderH = 34
    Theme:PrepareTopOverlayModal(m, 855, { aboveShownModals = true })

    local solid = m:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetAllPoints()
    solid:SetTexture(WHITE8X8)
    solid:SetVertexColor(0.08, 0.08, 0.09, 1.0)
    m._solidOpaqueBg = solid

    local hdr = CreateFrame("Frame", nil, m)
    hdr:SetPoint("TOPLEFT", 14, -10)
    hdr:SetPoint("TOPRIGHT", -14, -10)
    hdr:SetHeight(26)

    local ico = Theme:CreateOfficialPortrait(hdr, "Interface\\Icons\\INV_Misc_Book_09", 24)
    ico:SetPoint("LEFT", hdr, "LEFT", 0, 0)

    local titleFs = hdr:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("title"))
    titleFs:SetPoint("LEFT", ico, "RIGHT", 8, 0)
    titleFs:SetText(L["Official & Addon Commands"])
    m.titleFs = titleFs

    local closeX = Theme:CreateCloseButton(hdr, { size = 22, onClick = function() m:Hide() end })
    closeX:SetPoint("RIGHT", hdr, "RIGHT", 2, 0)
    m.closeX = closeX

    local helpBtn = Theme:CreateHelpButton(
        hdr,
        L["Official & Addon Commands"],
        L["Replaces the classic /ajuda (/help) chat wall of text with an organized, searchable window separating Official WoW commands & tips from commands registered by SocialCentral and your other installed addons."],
        L["Switch tabs at the top, click category or addon chips to filter, type any word to search, click 'Fill in Chat' to prefill a command ready for arguments, or click 'Run' on safe addon shortcuts."],
        18,
        {
            target = m,
            steps = {
                {
                    title = L["Official Commands & Blizzard Tips"],
                    tag = "1/2 · " .. L["Zero Chat Spam"],
                    text = L["Every built-in WoW slash command (chat channels, group tools, combat/macro conditionals, system tools) and localized Blizzard keyboard tips live here without flooding your chat window."],
                    target = m,
                },
                {
                    title = L["Addons & Live Search"],
                    tag = "2/2 · " .. L["All Installed Addons"],
                    text = L["See every command from SocialCentral alongside slash commands automatically detected from your other installed addons (such as Questie, DBM, or Auctionator) and filter or run them in 1 click."],
                    target = m,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", closeX, "LEFT", -6, 0)
    m.helpBtn = helpBtn
    local cmdTextSizeBtn = Theme.CreateHeaderTextSizeButton and Theme:CreateHeaderTextSizeButton(hdr, {
        minWidth = 26,
        height = 22,
        maxWidth = 38,
        tooltipAnchor = "ANCHOR_BOTTOMLEFT",
    }) or nil
    if cmdTextSizeBtn then
        cmdTextSizeBtn:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
        m.textSizeBtn = cmdTextSizeBtn
    end
    titleFs:SetPoint("RIGHT", cmdTextSizeBtn or helpBtn, "LEFT", -8, 0)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)

    Theme:MakeMovable(m, {
        key = "commands_guide_modal",
        skipAutoRestore = true,
        handles = { hdr, m },
    })

    local tabOfficial = Theme:CreateButton(m, 168, 24, L["Official Commands"], "tab")
    Theme:AutoFitButton(tabOfficial, 138, 16, 260)
    tabOfficial:SetPoint("TOPLEFT", m, "TOPLEFT", 14, -42)

    local tabAddons = Theme:CreateButton(m, 168, 24, L["Addon Commands"], "tab")
    Theme:AutoFitButton(tabAddons, 138, 16, 260)
    tabAddons:SetPoint("LEFT", tabOfficial, "RIGHT", 6, 0)

    local countFs = m:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("meta"))
    countFs:SetPoint("RIGHT", m, "RIGHT", -16, 0)
    countFs:SetPoint("TOP", tabOfficial, "TOP", 0, -5)
    countFs:SetJustifyH("RIGHT")
    countFs:SetWordWrap(false)
    m._countFs = countFs

    local searchIn = Theme:CreateEditBox(m, {
        name = "SocialCentralCommandsSearchBox",
        width = 240,
        height = 24,
        maxLetters = 64,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search command, alias, addon or description..."],
    })
    searchIn:SetPoint("LEFT", tabAddons, "RIGHT", 10, 0)
    searchIn:SetPoint("RIGHT", countFs, "LEFT", -10, 0)
    m._searchIn = searchIn

    local filterBar = CreateFrame("Frame", nil, m, "BackdropTemplate")
    filterBar:SetPoint("TOPLEFT", tabOfficial, "BOTTOMLEFT", 0, -8)
    filterBar:SetPoint("TOPRIGHT", m, "TOPRIGHT", -14, -8)
    filterBar:SetHeight(28)
    m._filterBar = filterBar

    local listWrap = CreateFrame("Frame", nil, m, "BackdropTemplate")
    listWrap:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -8)
    listWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 46)
    m._listWrap = listWrap

    local sf = CreateFrame("ScrollFrame", "SocialCentralCommandsScroll", listWrap, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", listWrap, "TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", listWrap, "BOTTOMRIGHT", -22, 4)
    sf:EnableMouseWheel(true)
    Theme:StyleScrollFrame(sf)

    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(720, 1)
    sf:SetScrollChild(content)
    sf:SetScript("OnMouseWheel", function(selfSf, delta)
        local cur = selfSf:GetVerticalScroll() or 0
        local maxS = math.max(0, (content:GetHeight() or 0) - (selfSf:GetHeight() or 0))
        selfSf:SetVerticalScroll(math.max(0, math.min(maxS, cur - delta * 42)))
    end)

    local emptyLbl = content:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    emptyLbl:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -14)
    emptyLbl:SetPoint("TOPRIGHT", content, "TOPRIGHT", -12, -14)
    emptyLbl:SetJustifyH("LEFT")
    emptyLbl:SetWordWrap(true)
    emptyLbl:SetText(L["No commands match your current search or filter."])
    emptyLbl:Hide()
    m._emptyLbl = emptyLbl

    local footerCloseBtn = Theme:CreateButton(m, 88, 24, L["Close"], "default")
    Theme:AutoFitButton(footerCloseBtn, 72, 16, 130)
    footerCloseBtn:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -14, 11)
    footerCloseBtn:SetScript("OnClick", function() m:Hide() end)
    m._footerCloseBtn = footerCloseBtn

    local classicBtn = Theme:CreateButton(m, 164, 24, L["Classic Chat List"], "default")
    Theme:AutoFitButton(classicBtn, 128, 16, 250)
    classicBtn:SetPoint("RIGHT", footerCloseBtn, "LEFT", -8, 0)
    classicBtn:SetScript("OnClick", function()
        m:Hide()
        if ns.Chat and ns.Chat.RunClassicBlizzardHelpInChat then
            ns.Chat:RunClassicBlizzardHelpInChat()
        end
    end)
    m._classicBtn = classicBtn

    local footerInterceptCb = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
    footerInterceptCb:SetSize(22, 22)
    footerInterceptCb:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 12, 12)
    local footerCbLbl = footerInterceptCb:CreateFontString(nil, "OVERLAY", Theme:GetFontObject("body"))
    footerCbLbl:SetPoint("LEFT", footerInterceptCb, "RIGHT", 4, 0)
    footerCbLbl:SetPoint("RIGHT", classicBtn, "LEFT", -10, 0)
    footerCbLbl:SetJustifyH("LEFT")
    footerCbLbl:SetWordWrap(true)
    if footerCbLbl.SetMaxLines then footerCbLbl:SetMaxLines(2) end
    footerCbLbl:SetText(L["Open this window on /ajuda (/help) instead of chat spam"])
    local flw = (footerCbLbl.GetStringWidth and math.ceil(footerCbLbl:GetStringWidth() or 0)) or 240
    local maxCbLblW = math.max(180, (m:GetWidth() or 784) - 44 - (footerCloseBtn:GetWidth() or 88) - (classicBtn:GetWidth() or 164) - 34)
    if footerInterceptCb.SetHitRectInsets then
        footerInterceptCb:SetHitRectInsets(0, -(math.min(maxCbLblW, flw) + 8), 0, 0)
    end
    footerInterceptCb:SetScript("OnClick", function(selfCb)
        local on = selfCb:GetChecked() and true or false
        if ns.db and ns.db.settings then
            ns.db.settings.slashHelpWindowEnabled = on
        end
        ns:Emit("SETTINGS_UPDATED")
        if ns.Settings and ns.Settings.Refresh then
            ns.Settings:Refresh()
        end
    end)
    m._footerInterceptCb = footerInterceptCb
    m._footerCbLbl = footerCbLbl

    m._activeTab = "official"
    m._officialCat = "all"
    m._addonFilter = "all"
    m._cards = {}
    m._filterBtns = {}

    local function AcquireFilterButton(idx)
        local b = m._filterBtns[idx]
        if not b then
            b = Theme:CreateButton(filterBar, 88, 22, "", "default")
            m._filterBtns[idx] = b
        end
        return b
    end

    local function RefreshFilterBar(addonNames)
        local defs = {}
        if m._activeTab == "official" then
            defs = {
                { key = "all", label = L["All"] },
                { key = "chat", label = L["Chat"] },
                { key = "group", label = L["Group"] },
                { key = "macro", label = L["Macros & Combat"] },
                { key = "system", label = L["System"] },
                { key = "tips", label = L["WoW Tips"] },
            }
        else
            defs[#defs + 1] = { key = "all", label = L["All Addons"] }
            defs[#defs + 1] = { key = "SocialCentral", label = "SocialCentral" }
            for _, an in ipairs(addonNames or {}) do
                defs[#defs + 1] = { key = an, label = an }
            end
        end
        local shownBtns = {}
        local selVal = (m._activeTab == "official") and m._officialCat or m._addonFilter
        for i, fd in ipairs(defs) do
            local fb = AcquireFilterButton(i)
            fb._filterKey = fd.key
            Theme:SetButtonText(fb, fd.label)
            Theme:AutoFitButton(fb, 54, 14, 180)
            local isSel = (selVal == fd.key)
            Theme:StyleButton(fb, isSel and "primary" or "default")
            Theme:SetButtonActive(fb, isSel, isSel and "primary" or "default")
            fb:SetScript("OnClick", function()
                if m._activeTab == "official" then
                    m._officialCat = fb._filterKey
                else
                    m._addonFilter = fb._filterKey
                end
                m:RenderList(true)
            end)
            fb:Show()
            shownBtns[#shownBtns + 1] = fb
        end
        for i = #defs + 1, #m._filterBtns do
            m._filterBtns[i]:Hide()
        end
        local fh = Theme:FlowButtonGroup(filterBar, shownBtns, 6, 5, 4)
        filterBar:SetHeight(math.max(28, fh + 4))
    end

    function m:RenderList(resetScroll)
        local p = Theme:GetPalette()
        local catalog = (ns.Chat and ns.Chat.GetCommandsCatalog) and ns.Chat:GetCommandsCatalog() or { official = {}, addons = {}, addonNames = {} }
        RefreshFilterBar(catalog.addonNames)

        Theme:StyleButton(tabOfficial, "tab")
        Theme:SetButtonActive(tabOfficial, m._activeTab == "official", "tab")
        Theme:StyleButton(tabAddons, "tab")
        Theme:SetButtonActive(tabAddons, m._activeTab == "addons", "tab")

        local rawQ = Compat and Compat.Trim and Compat.Trim(searchIn:GetText() or "") or (searchIn:GetText() or "")
        local qFold = (ns.Chat and ns.Chat.FoldSearchText) and ns.Chat:FoldSearchText(rawQ) or rawQ:lower()

        local sourceList = (m._activeTab == "official") and (catalog.official or {}) or (catalog.addons or {})
        local filtered = {}
        for _, item in ipairs(sourceList) do
            local passCat = true
            if m._activeTab == "official" then
                passCat = (m._officialCat == "all") or (item.category == m._officialCat)
            else
                passCat = (m._addonFilter == "all") or (item.addonName == m._addonFilter)
            end
            if passCat then
                if qFold == "" then
                    filtered[#filtered + 1] = item
                else
                    local hay = tostring(item.cmd or "") .. " " .. tostring(item.desc or "") .. " " .. tostring(item.addonName or "") .. " " .. tostring(item.catLabel or "") .. " " .. table.concat(item.aliases or {}, " ")
                    local hFold = (ns.Chat and ns.Chat.FoldSearchText) and ns.Chat:FoldSearchText(hay) or hay:lower()
                    if hFold:find(qFold, 1, true) then
                        filtered[#filtered + 1] = item
                    end
                end
            end
        end

        countFs:SetText((#filtered == 1) and L["1 command"] or string.format(L["%d commands"], #filtered))
        if m._footerInterceptCb then
            local s = ns.db and ns.db.settings
            m._footerInterceptCb:SetChecked((not s) or (s.slashHelpWindowEnabled ~= false))
        end

        local wrapW = listWrap:GetWidth() or 756
        if wrapW < 400 then wrapW = 756 end
        local cw = math.max(400, math.floor(wrapW - 30))
        content:SetWidth(cw)

        if #filtered == 0 then
            for _, c in ipairs(m._cards) do c:Hide() end
            emptyLbl:Show()
            content:SetHeight(120)
            if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
            sf:SetVerticalScroll(0)
            return
        end
        emptyLbl:Hide()

        local yCursor = 2
        for idx, item in ipairs(filtered) do
            local card = m._cards[idx]
            if not card then
                card = UI._CreateCommandsModalCard(content, ExecuteCommandModalEntry)
                m._cards[idx] = card
            end
            card._cmdEntry = item
            Theme:ApplyBackdrop(card, (idx % 2 == 1) and "row" or "rowAlt", p)

            local isTip = (item.isTip == true)
            local canRun = (not isTip) and (item.canExec == true)
            card.fillBtn:SetShown(not isTip)
            card.runBtn:SetShown(canRun)
            if isTip then
                card.stripe:SetVertexColor(0.95, 0.78, 0.25, 0.85)
            elseif m._activeTab == "official" then
                card.stripe:SetVertexColor(0.98, 0.76, 0.24, 0.90)
            elseif item.isSocialCentral then
                card.stripe:SetVertexColor(0.28, 0.72, 1.00, 0.92)
            else
                card.stripe:SetVertexColor(0.68, 0.46, 0.96, 0.90)
            end

            local btnAreaW = 0
            if not isTip then
                Theme:SetButtonText(card.fillBtn, L["Fill in Chat"])
                local fw = Theme:AutoFitButton(card.fillBtn, 90, 14, 190) or 100
                Theme:StyleButton(card.fillBtn, canRun and "default" or "primary")
                btnAreaW = fw + 14
                if canRun then
                    Theme:SetButtonText(card.runBtn, L["Run"])
                    local rw = Theme:AutoFitButton(card.runBtn, 72, 14, 150) or 80
                    Theme:StyleButton(card.runBtn, "primary")
                    btnAreaW = btnAreaW + rw + 8
                end
            end

            local cardW = cw - 4
            local textW = math.max(220, cardW - 22 - btnAreaW - 10)
            card.cmdTxt:SetWidth(textW)
            card.descTxt:SetWidth(textW)
            card.aliasTxt:SetWidth(math.max(240, cardW - 24))
            if p and p.text then
                card.descTxt:SetTextColor(p.text[1], p.text[2], p.text[3])
            end
            if p and p.textMuted then
                card.aliasTxt:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
            end

            local badgeTag = (m._activeTab == "official")
                and ("  |cff9da7b5[" .. tostring(item.catLabel or L["Official WoW"]) .. "]|r")
                or ("  |cff58a6ff[" .. tostring(item.addonName or "Addon") .. "]|r")
            local cmdHex = isTip and "|cffffd24d" or (item.isSocialCentral and "|cff58d0ff" or "|cffffd24d")
            card.cmdTxt:SetText(cmdHex .. tostring(item.cmd or "?") .. "|r" .. badgeTag)
            card.descTxt:SetText(tostring(item.desc or ""))

            local extraAliases = {}
            local primLow = tostring(item.baseCmd or item.cmd or ""):lower()
            for _, al in ipairs(item.aliases or {}) do
                if tostring(al):lower() ~= primLow then
                    extraAliases[#extraAliases + 1] = al
                end
            end
            local hasAliases = (#extraAliases > 0)
            if hasAliases then
                card.aliasTxt:SetText(L["Also accepts:"] .. " " .. table.concat(extraAliases, ", "))
                card.aliasTxt:Show()
            else
                card.aliasTxt:SetText("")
                card.aliasTxt:Hide()
            end

            local cmdH = math.max(14, math.ceil((card.cmdTxt.GetStringHeight and card.cmdTxt:GetStringHeight()) or 14))
            local descH = math.max(14, math.ceil((card.descTxt.GetStringHeight and card.descTxt:GetStringHeight()) or 14))
            local alH = hasAliases and (math.max(12, math.ceil((card.aliasTxt.GetStringHeight and card.aliasTxt:GetStringHeight()) or 12)) + 4) or 0
            local cardH = math.max(isTip and 52 or 60, 10 + cmdH + 4 + descH + alH + 10)

            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -yCursor)
            card:SetSize(cardW, cardH)
            card:Show()
            yCursor = yCursor + cardH + 6
        end
        for idx = #filtered + 1, #m._cards do
            m._cards[idx]:Hide()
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

    function m:ApplyTheme()
        local p = Theme:GetPalette()
        Theme:ApplyBackdrop(m, "window", p)
        if m._solidOpaqueBg and p and p.windowBg then
            m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
        end
        if m.titleFs and p then
            local gc = p.textGold or p.accent or { 1.0, 0.85, 0.30 }
            m.titleFs:SetTextColor(gc[1], gc[2], gc[3])
        end
        if m._countFs and p and p.textMuted then
            m._countFs:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
        end
        if m._emptyLbl and p and p.textMuted then
            m._emptyLbl:SetTextColor(p.textMuted[1], p.textMuted[2], p.textMuted[3])
        end
        Theme:ApplyBackdrop(filterBar, "surface", p)
        Theme:ApplyBackdrop(listWrap, "inset", p)
        Theme:StyleButton(tabOfficial, "tab")
        Theme:SetButtonActive(tabOfficial, m._activeTab == "official", "tab")
        Theme:AutoFitButton(tabOfficial, 138, 16, 260)
        Theme:StyleButton(tabAddons, "tab")
        Theme:SetButtonActive(tabAddons, m._activeTab == "addons", "tab")
        Theme:AutoFitButton(tabAddons, 138, 16, 260)
        Theme:StyleButton(closeX, "default")
        if m.textSizeBtn then
            Theme:StyleButton(m.textSizeBtn, "default")
            Theme:AutoFitButton(m.textSizeBtn, 26, 8, 38)
            m.textSizeBtn:SetHeight(22)
        end
        Theme:AutoFitButton(footerCloseBtn, 72, 16, 150)
        Theme:StyleButton(footerCloseBtn, "default")
        Theme:AutoFitButton(classicBtn, 128, 16, 250)
        Theme:StyleButton(classicBtn, "default")
        if m._footerCbLbl and p and p.text then
            m._footerCbLbl:SetTextColor(p.text[1], p.text[2], p.text[3])
            if m._footerInterceptCb and m._footerInterceptCb.SetHitRectInsets then
                local w = (m._footerCbLbl.GetStringWidth and math.ceil(m._footerCbLbl:GetStringWidth() or 0)) or 240
                local lim = math.max(180, (m:GetWidth() or 784) - 44 - (footerCloseBtn:GetWidth() or 88) - (classicBtn:GetWidth() or 164) - 34)
                m._footerInterceptCb:SetHitRectInsets(0, -(math.min(lim, w) + 8), 0, 0)
            end
        end
        if helpBtn and helpBtn.RefreshTheme then helpBtn:RefreshTheme() end
        if Theme.StyleEditBox then Theme:StyleEditBox(searchIn) end
        local sb = sf.ScrollBar or (sf.GetName and sf:GetName() and _G[sf:GetName() .. "ScrollBar"]) or nil
        if sb then sb._scStyledSig = nil end
        Theme:StyleScrollFrame(sf)
        m:RenderList(false)
    end

    tabOfficial:SetScript("OnClick", function()
        m._activeTab = "official"
        m:RenderList(true)
    end)
    tabAddons:SetScript("OnClick", function()
        m._activeTab = "addons"
        m:RenderList(true)
    end)
    searchIn:HookScript("OnTextChanged", function()
        if not m:IsShown() then
            return
        end
        local txtNow = searchIn:GetText() or ""
        m._searchSeq = (m._searchSeq or 0) + 1
        if txtNow == "" or not (C_Timer and C_Timer.After) then
            m:RenderList(true)
            return
        end
        local seqSnap = m._searchSeq
        C_Timer.After(0.08, function()
            if m._searchSeq == seqSnap and m:IsShown() then
                m:RenderList(true)
            end
        end)
    end)
    m:HookScript("OnShow", function()
        m:RenderList(false)
    end)
    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            if m:IsShown() then
                m:ApplyTheme()
            end
        end)
    end
    ns:On("OFFICIAL_CHAT_FONT_CHANGED", function()
        if m:IsShown() then
            m:RenderList(false)
        end
    end)

    return m
end

function UI:_ensureCommandsModalImpl()
    if UI._commandsModalFrame and UI._commandsModalFrame._scBuiltOk then
        return UI._commandsModalFrame
    end
    local built = Theme:BuildAtomicFrame("SocialCentralCommandsModal", function()
        return CreateFrame("Frame", "SocialCentralCommandsModal", UIParent, "BackdropTemplate")
    end, UI._PopulateCommandsModal, function()
        UI._commandsModalFrame = nil
    end)
    UI._commandsModalFrame = built
    return built
end

function UI:_openCommandsModalImpl(tabKey, addonFilter)
    local m = UI._EnsureCommandsModal()
    if not m then
        return
    end
    if tabKey == "official" or tabKey == "addons" then
        m._activeTab = tabKey
    end
    if type(addonFilter) == "string" and addonFilter ~= "" then
        m._addonFilter = addonFilter
    else
        m._addonFilter = "all"
    end
    m._scBlizzHeaderH = 34
    Theme:PrepareTopOverlayModal(m, 855, { aboveShownModals = true })
    m:ApplyTheme()
    m:RenderList(true)
    m:Show()
    m:Raise()
end
