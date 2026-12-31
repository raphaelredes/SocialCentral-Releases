local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L
local Safe = ns.Safe
local Compat = ns.Compat
local Store = ns.Store
local Theme = ns.Theme

-- Minimalist Shared History & Trades modal (All / Trades / Players + per-player timeline).
local SocialMemoryUI = {
    frame = nil,
    _tab = "all",
    _query = "",
    _playerKey = nil,
    _playerName = nil,
    _rows = {},
    _themeListenerAdded = false,
    _appliedPalKey = nil,
}

ns.SocialMemoryUI = SocialMemoryUI
table.insert(ns.modules, SocialMemoryUI)

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ICON_HISTORY = "Interface\\Icons\\INV_Misc_PocketWatch_01"
local ICON_TRADE = "Interface\\Icons\\INV_Misc_Coin_02"
local ICON_DUNGEON = "Interface\\Icons\\INV_Misc_Key_14"
local ICON_DUEL = "Interface\\Icons\\Ability_DualWield"
local ICON_PLAYER = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend"
local ICON_ENCHANT = "Interface\\Icons\\INV_Enchant_EssenceCosmicGreater"
local MAX_ROW_ITEM_CHIPS = 8

local TRADE_FILTER_OPTIONS = {
    { id = "all", labelKey = "All Trades" },
    { id = "received", labelKey = "Items Received" },
    { id = "gave", labelKey = "Items Given" },
    { id = "gold", labelKey = "With Gold" },
    { id = "enchant", labelKey = "Enchants" },
}

SocialMemoryUI._tradeFilter = SocialMemoryUI._tradeFilter or "all"

local function ResolveSafeFontObject(preferred, fallback)
    if _G[preferred] then return preferred end
    return fallback
end

local function FormatNetGoldBalance(netCopper)
    local cp = tonumber(netCopper) or 0
    if cp == 0 then return nil end
    local absStr = (Compat and Compat.FormatMoney) and Compat.FormatMoney(math.abs(cp)) or (tostring(math.floor(math.abs(cp) / 10000)) .. "g")
    if cp > 0 then
        return "|cff56d364+" .. absStr .. "|r"
    end
    return "|cffffa657-" .. absStr .. "|r"
end

local function FormatWhen(ts)
    local t = tonumber(ts) or 0
    if t <= 0 then return "" end
    local dTxt = date("%d/%m %H:%M", t) or ""
    if Compat and Compat.FormatRelativeTime then
        return dTxt .. " (" .. Compat.FormatRelativeTime(t, L) .. ")"
    end
    return dTxt
end

local function FormatShortWhen(ts)
    local t = tonumber(ts) or 0
    if t <= 0 then return "" end
    return date("%d/%m %H:%M", t) or ""
end

local function FormatTradeTooltipLines(tr, tip)
    if type(tr) ~= "table" or not tip then return end
    local mem = ns.SocialMemory
    local clsHex = (tr.pc and Compat and Compat.ClassHex) and Compat.ClassHex(tr.pc) or "|cffffffff"
    tip:AddLine(L["Trade"] .. " — " .. clsHex .. (tr.p or "?") .. "|r", 1.0, 0.85, 0.25)
    local whenTxt = FormatWhen(tr.ts)
    local locTxt = (tr.z and tr.z ~= "") and (whenTxt .. " · " .. tr.z) or whenTxt
    if locTxt ~= "" then
        tip:AddLine(locTxt, 0.72, 0.78, 0.86, true)
    end
    if tr.me and tr.me ~= "" then
        local myHex = (tr.mc and Compat and Compat.ClassHex) and Compat.ClassHex(tr.mc) or "|cffc9d1d9"
        tip:AddLine(L["Character"] .. ": " .. myHex .. tr.me .. "|r", 0.65, 0.72, 0.80, true)
    end
    local function AddSide(titleTxt, r, g, b, items, copper)
        local hasItems = type(items) == "table" and #items > 0
        local cp = tonumber(copper) or 0
        if not hasItems and cp <= 0 then return end
        tip:AddLine(" ", 1, 1, 1)
        tip:AddLine(titleTxt, r, g, b)
        if hasItems then
            for i = 1, #items do
                local it = items[i]
                if type(it) == "table" then
                    local info = (mem and mem.ResolveTradeItemInfo) and mem:ResolveTradeItemInfo(it) or {
                        name = it.n or "?",
                        qualityHex = "|cffffffff",
                        count = math.max(1, tonumber(it.cnt) or 1),
                        enchant = it.enc,
                        isEnchantService = (type(it.enc) == "string" and it.enc ~= "" and (not it.id or it.id == 0)),
                    }
                    local texPrefix = (info.icon and info.icon ~= "") and ("|T" .. tostring(info.icon) .. ":13:13:0:-1|t ") or ""
                    if info.isEnchantService then
                        local itemSuffix = (info.targetItemName and info.targetItemName ~= "" and info.targetItemName ~= info.enchant)
                            and (" |cff9da7b5(" .. info.targetItemName .. ")|r")
                            or ""
                        tip:AddLine("  " .. texPrefix .. "|cff70e070[" .. (info.enchant or info.name or "?") .. "]|r" .. itemSuffix, 0.7, 0.95, 0.7, true)
                    else
                        local cnt = (info.count > 1) and (" x" .. tostring(info.count)) or ""
                        local enc = (info.enchant and info.enchant ~= "") and (" |cff70e070(" .. info.enchant .. ")|r") or ""
                        tip:AddLine("  " .. texPrefix .. info.qualityHex .. "[" .. (info.name or "?") .. "]|r" .. cnt .. enc, 1, 1, 1, true)
                    end
                end
            end
        end
        if cp > 0 then
            local mStr = (Compat and Compat.FormatMoney) and Compat.FormatMoney(cp) or tostring(cp)
            tip:AddLine("  |T" .. ICON_TRADE .. ":12:12:0:-1|t " .. mStr, 1.0, 0.86, 0.35, true)
        end
    end
    AddSide(L["Gave"] .. ":", 1.0, 0.65, 0.34, tr.g, tr.mg)
    AddSide(L["Received"] .. ":", 0.34, 0.85, 0.42, tr.r, tr.mr)
    tip:AddLine(" ", 1, 1, 1)
    tip:AddLine(L["Hover an item to inspect · Shift+Click item to link · Right-click for options"], 0.65, 0.75, 0.88, true)
end

local function BuildTradeCopyString(tr)
    if type(tr) ~= "table" then return "" end
    local mem = ns.SocialMemory
    local lines = {}
    lines[#lines + 1] = string.format("%s — %s (%s · %s)", L["Trade"], tostring(tr.p or "?"), FormatShortWhen(tr.ts), tostring(tr.z or ""))
    if tr.me and tr.me ~= "" then
        lines[#lines + 1] = L["Character"] .. ": " .. tr.me
    end
    local function AppendCopySide(lbl, items, copper)
        local parts = {}
        if type(items) == "table" then
            for i = 1, #items do
                local it = items[i]
                if type(it) == "table" then
                    local info = (mem and mem.ResolveTradeItemInfo) and mem:ResolveTradeItemInfo(it) or {
                        name = it.n or "?",
                        count = math.max(1, tonumber(it.cnt) or 1),
                        enchant = it.enc,
                        isEnchantService = (type(it.enc) == "string" and it.enc ~= "" and (not it.id or it.id == 0)),
                    }
                    if info.isEnchantService then
                        local itemSuffix = (info.targetItemName and info.targetItemName ~= "" and info.targetItemName ~= info.enchant)
                            and (" (" .. info.targetItemName .. ")")
                            or ""
                        parts[#parts + 1] = "[" .. (info.enchant or info.name or "?") .. "]" .. itemSuffix
                    else
                        local cnt = (info.count > 1) and (" x" .. tostring(info.count)) or ""
                        local enc = (info.enchant and info.enchant ~= "") and (" (" .. info.enchant .. ")") or ""
                        parts[#parts + 1] = "[" .. (info.name or "?") .. "]" .. cnt .. enc
                    end
                end
            end
        end
        local cp = tonumber(copper) or 0
        if cp > 0 then
            local g = math.floor(cp / 10000)
            local s = math.floor((cp % 10000) / 100)
            local c = cp % 100
            parts[#parts + 1] = string.format("%dg %ds %dc", g, s, c)
        end
        if #parts > 0 then
            lines[#lines + 1] = lbl .. ": " .. table.concat(parts, ", ")
        end
    end
    AppendCopySide(L["Gave"], tr.g, tr.mg)
    AppendCopySide(L["Received"], tr.r, tr.mr)
    return table.concat(lines, "\n")
end

local function InsertTextIntoActiveChat(textToInsert)
    if type(textToInsert) ~= "string" or textToInsert == "" then
        return false
    end
    local blizzFocused = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
        or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
        or nil
    if blizzFocused and ((blizzFocused.IsVisible and not blizzFocused:IsVisible()) or (blizzFocused.HasFocus and not blizzFocused:HasFocus())) then
        blizzFocused = nil
    end
    if blizzFocused then
        if _G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink then
            local ok, res = pcall(_G.ChatFrameUtil.InsertLink, textToInsert)
            if ok and res ~= false then return true end
        elseif _G.ChatEdit_InsertLink then
            local ok, res = pcall(_G.ChatEdit_InsertLink, textToInsert)
            if ok and res ~= false then return true end
        end
    end

    local hubVisible = (ns.UI and ns.UI.IsChatTabVisible and ns.UI:IsChatTabVisible()) == true
    local hubBox = Theme and Theme._activeChatReplyBox or nil
    if hubVisible and hubBox and hubBox.IsVisible and hubBox:IsVisible() and (not hubBox.IsEnabled or hubBox:IsEnabled()) and hubBox.Insert then
        local cur = hubBox.GetText and hubBox:GetText() or ""
        local pos = hubBox.GetCursorPosition and hubBox:GetCursorPosition() or #cur
        local ins = ((pos > 0 and cur:sub(pos, pos) ~= " ") and " " or "") .. textToInsert .. " "
        hubBox:Insert(ins)
        if hubBox.SetFocus and not (InCombatLockdown and InCombatLockdown()) then
            pcall(hubBox.SetFocus, hubBox)
        end
        if Theme and Theme.SetLastActiveWindow then
            Theme:SetLastActiveWindow("hub_chat")
        end
        return true
    end

    local qr = ns.QuickReply
    if qr and qr.frame and qr.frame:IsShown() then
        if qr.IsOfficialOnlyThread and qr:IsOfficialOnlyThread() and qr.ActivateDockedOfficialInput then
            if qr:ActivateDockedOfficialInput("") then
                local activeEb = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow and _G.ChatFrameUtil.GetActiveWindow())
                    or (_G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow())
                    or _G.ChatFrame1EditBox
                if activeEb and activeEb.Insert then
                    local cur = activeEb.GetText and activeEb:GetText() or ""
                    local pos = activeEb.GetCursorPosition and activeEb:GetCursorPosition() or #cur
                    local ins = ((pos > 0 and cur:sub(pos, pos) ~= " ") and " " or "") .. textToInsert .. " "
                    pcall(activeEb.Insert, activeEb, ins)
                end
                return true
            end
        elseif qr.frame.inputBox and qr.frame.inputBox.IsVisible and qr.frame.inputBox:IsVisible()
            and (not qr.frame.inputBox.IsEnabled or qr.frame.inputBox:IsEnabled())
            and qr.frame.inputBox.Insert
        then
            local qBox = qr.frame.inputBox
            local cur = qBox.GetText and qBox:GetText() or ""
            local pos = qBox.GetCursorPosition and qBox:GetCursorPosition() or #cur
            local ins = ((pos > 0 and cur:sub(pos, pos) ~= " ") and " " or "") .. textToInsert .. " "
            qBox:Insert(ins)
            if qr.FocusInputBox then
                qr:FocusInputBox()
                if qBox.SetCursorPosition then
                    qBox:SetCursorPosition(#(qBox:GetText() or ""))
                end
            end
            if Theme and Theme.SetLastActiveWindow then
                Theme:SetLastActiveWindow("quick_reply")
            end
            return true
        end
    end

    if _G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink then
        local ok, res = pcall(_G.ChatFrameUtil.InsertLink, textToInsert)
        if ok and res then return true end
    elseif _G.ChatEdit_InsertLink then
        local ok, res = pcall(_G.ChatEdit_InsertLink, textToInsert)
        if ok and res then return true end
    end

    if _G.ChatFrameUtil and _G.ChatFrameUtil.OpenChat then
        pcall(_G.ChatFrameUtil.OpenChat, textToInsert .. " ")
        return true
    elseif _G.ChatFrame_OpenChat then
        pcall(_G.ChatFrame_OpenChat, textToInsert .. " ")
        return true
    end
    return false
end

local function RaiseDressUpAboveModal()
    local df = _G.DressUpFrame
    if not (df and df.IsShown and df:IsShown()) then
        return
    end
    if (InCombatLockdown and InCombatLockdown()) or (df.IsProtected and df:IsProtected()) then
        return
    end
    if not df._scOrigStrataHooked and df.HookScript then
        df._scOrigStrataHooked = true
        df:HookScript("OnHide", function(selfDf)
            if selfDf._scRestoreStrata and not (InCombatLockdown and InCombatLockdown()) then
                pcall(selfDf.SetFrameStrata, selfDf, selfDf._scRestoreStrata)
                selfDf._scRestoreStrata = nil
            end
        end)
    end
    if not df._scRestoreStrata and df.GetFrameStrata then
        df._scRestoreStrata = df:GetFrameStrata()
    end
    pcall(df.SetFrameStrata, df, "FULLSCREEN_DIALOG")
    local baseLvl = (SocialMemoryUI.frame and SocialMemoryUI.frame.GetFrameLevel and SocialMemoryUI.frame:GetFrameLevel()) or 840
    if df.SetFrameLevel then
        pcall(df.SetFrameLevel, df, math.min(9500, math.max(9050, baseLvl + 60)))
    end
    if df.Raise then
        pcall(df.Raise, df)
    end
end

local function TryOnTradeItem(info)
    if not info then return false end
    local tryLink = info.link or info.hyperlink
    if not tryLink or tryLink == "" then
        return false
    end
    local done = false
    if _G.DressUpItemLink then
        local ok, res = pcall(_G.DressUpItemLink, tryLink)
        done = ok and res ~= false
        if (not done) and info.hyperlink then
            ok, res = pcall(_G.DressUpItemLink, info.hyperlink)
            done = ok and res ~= false
        end
    end
    if (not done) and _G.DressUpLink then
        local ok, res = pcall(_G.DressUpLink, tryLink)
        done = ok and res ~= false
    end
    if done then
        RaiseDressUpAboveModal()
        return true
    end
    if not info.isDressable and ns.Print then
        ns:Print("%s", L["This item type cannot be previewed in the Dressing Room."])
    end
    return false
end

local function InspectTradeItem(info, owner)
    if not info then return false end
    local fullLink = info.link
    local hyper = info.hyperlink or (info.lookupItemID and info.lookupItemID > 0 and ("item:" .. tostring(info.lookupItemID)) or nil)
    if not (hyper and fullLink) then
        return false
    end
    if _G.ChatFrame_OnHyperlinkShow then
        pcall(_G.ChatFrame_OnHyperlinkShow, owner, hyper, fullLink, "LeftButton")
    elseif _G.SetItemRef and not (InCombatLockdown and InCombatLockdown()) then
        pcall(_G.SetItemRef, hyper, fullLink, "LeftButton", owner)
    end
    local tipRef = _G.ItemRefTooltip
    if tipRef and tipRef.IsShown and tipRef:IsShown() then
        if tipRef.SetFrameStrata and not (InCombatLockdown and InCombatLockdown()) then
            pcall(tipRef.SetFrameStrata, tipRef, "TOOLTIP")
        end
        if tipRef.Raise then
            pcall(tipRef.Raise, tipRef)
        end
    end
    return true
end

local function PopulateItemChipTooltip(chip, info)
    if not (chip and info and GameTooltip) then return end
    GameTooltip:SetOwner(chip, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local shown = false
    if info.link and GameTooltip.SetHyperlink then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, info.link)
        shown = ok and (GameTooltip:NumLines() or 0) > 0
    end
    if (not shown) and info.hyperlink and GameTooltip.SetHyperlink then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, info.hyperlink)
        shown = ok and (GameTooltip:NumLines() or 0) > 0
    end
    if (not shown) and info.lookupItemID and info.lookupItemID > 0 and GameTooltip.SetItemByID then
        local ok = pcall(GameTooltip.SetItemByID, GameTooltip, info.lookupItemID)
        shown = ok and (GameTooltip:NumLines() or 0) > 0
    end
    if not shown then
        GameTooltip:AddLine(info.qualityHex .. (info.targetItemName or info.name or "?") .. "|r", info.r or 1, info.g or 1, info.b or 1, true)
        if info.lookupItemID and info.lookupItemID > 0 then
            GameTooltip:AddLine(L["Loading item details from WoW database..."], 0.72, 0.78, 0.86, true)
        end
    end
    if info.isEnchantService and info.enchant then
        GameTooltip:AddLine(" ", 1, 1, 1)
        GameTooltip:AddLine(L["Trade Enchantment"] .. ": |cff70e070" .. info.enchant .. "|r", 0.44, 0.90, 0.44, true)
    elseif info.enchant and info.enchant ~= "" then
        GameTooltip:AddLine(L["Enchant"] .. ": |cff70e070" .. info.enchant .. "|r", 0.44, 0.90, 0.44, true)
    end
    if (info.count or 1) > 1 then
        GameTooltip:AddLine(L["Traded Quantity"] .. ": |cffffffffx" .. tostring(info.count) .. "|r", 0.85, 0.90, 0.96, true)
    end
    if shown and ((IsModifiedClick and IsModifiedClick("COMPAREITEMS")) or (IsShiftKeyDown and IsShiftKeyDown())) then
        if _G.GameTooltip_ShowCompareItem then
            pcall(_G.GameTooltip_ShowCompareItem, GameTooltip)
        end
    end
    GameTooltip:AddLine(" ", 1, 1, 1)
    GameTooltip:AddLine(L["Click: Inspect · Shift+Click: Mention in Chat"], 0.62, 0.74, 0.88, true)
    if info.isDressable then
        GameTooltip:AddLine(L["Ctrl+Click: Try On in Dressing Room"], 0.52, 0.84, 0.65, true)
    end
    GameTooltip:AddLine(L["Hold Shift to compare · Right-click for more actions"], 0.56, 0.66, 0.78, true)
    GameTooltip:Show()
end

local function OpenPlayerActions(name, lk, classFile)
    if not name or name == "" then return end
    if SocialMemoryUI.frame and SocialMemoryUI.frame.Hide then
        SocialMemoryUI.frame:Hide()
    end
    if ns.Chat and ns.Chat.OpenPreferredConversation then
        ns.Chat:OpenPreferredConversation({
            targetName = name,
            lookupKey = lk,
            classFile = classFile,
            autoProbe = true,
        })
    elseif Compat and Compat.Whisper then
        Compat.Whisper(name)
    end
end

local function BuildFeedRows()
    local mem = ns.SocialMemory
    if not mem then return {} end
    local q = SocialMemoryUI._query ~= "" and SocialMemoryUI._query or nil
    local qFold = q and ((Compat.LowerUtf8 and Compat.LowerUtf8(q)) or q:lower()) or nil

    if SocialMemoryUI._playerKey then
        local out = {}
        local pRec = mem:GetPlayerRecord(SocialMemoryUI._playerKey)
        local pName = (pRec and pRec.n) or SocialMemoryUI._playerName or SocialMemoryUI._playerKey
        local pClass = pRec and pRec.c or nil
        local seenTrades = {}

        if pRec and type(pRec.events) == "table" then
            for i = 1, #pRec.events do
                local ev = pRec.events[i]
                if type(ev) == "table" then
                    local tr = ev.tradeId and mem:GetTradeById(ev.tradeId) or nil
                    if ev.tradeId then seenTrades[ev.tradeId] = true end
                    local titleTxt = ev.text or "?"
                    local subTxt = ev.sub or ev.zone or ""
                    if tr then
                        subTxt = mem:FormatTradeSummaryText(tr)
                    end
                    local matchOk = true
                    if qFold then
                        if tr and mem.TradeMatchesQuery then
                            matchOk = mem:TradeMatchesQuery(tr, qFold)
                        else
                            local rawHay = (titleTxt or "") .. " " .. (subTxt or "") .. " " .. (ev.zone or "")
                            local hay = (Compat.LowerUtf8 and Compat.LowerUtf8(rawHay)) or rawHay:lower()
                            matchOk = hay:find(qFold, 1, true) ~= nil
                        end
                    end
                    if matchOk then
                        out[#out + 1] = {
                            rowType = ev.kind or "social",
                            ts = ev.ts or 0,
                            zone = ev.zone or "",
                            title = titleTxt,
                            sub = subTxt,
                            playerName = pName,
                            playerKey = SocialMemoryUI._playerKey,
                            classFile = pClass,
                            trade = tr,
                        }
                    end
                end
            end
        end

        local pTrades = mem:GetPlayerTrades(SocialMemoryUI._playerKey)
        for i = 1, #pTrades do
            local tr = pTrades[i]
            if type(tr) == "table" and not seenTrades[tr.id] then
                local subTxt = mem:FormatTradeSummaryText(tr)
                local matchOk = true
                if qFold then
                    if mem.TradeMatchesQuery then
                        matchOk = mem:TradeMatchesQuery(tr, qFold)
                    else
                        local rawHay = L["Trade"] .. " " .. (subTxt or "") .. " " .. (tr.z or "")
                        local hay = (Compat.LowerUtf8 and Compat.LowerUtf8(rawHay)) or rawHay:lower()
                        matchOk = hay:find(qFold, 1, true) ~= nil
                    end
                end
                if matchOk then
                    out[#out + 1] = {
                        rowType = "trade",
                        ts = tr.ts or 0,
                        zone = tr.z or "",
                        title = L["Trade"],
                        sub = subTxt,
                        playerName = tr.p or pName,
                        playerKey = tr.pk or SocialMemoryUI._playerKey,
                        classFile = tr.pc or pClass,
                        trade = tr,
                    }
                end
            end
        end

        table.sort(out, function(a, b)
            if (a.ts or 0) ~= (b.ts or 0) then return (a.ts or 0) > (b.ts or 0) end
            return tostring(a.title or "") < tostring(b.title or "")
        end)
        return out
    end

    if SocialMemoryUI._tab == "trades" then
        local trades = mem:GetAllTrades(q, SocialMemoryUI._tradeFilter)
        local out = {}
        for i = 1, #trades do
            local tr = trades[i]
            out[#out + 1] = {
                rowType = "trade",
                ts = tr.ts or 0,
                zone = tr.z or "",
                title = L["Trade"] .. ": " .. (tr.p or "?"),
                sub = mem:FormatTradeSummaryText(tr),
                playerName = tr.p,
                playerKey = tr.pk,
                classFile = tr.pc,
                trade = tr,
            }
        end
        return out
    elseif SocialMemoryUI._tab == "players" then
        local list = mem:GetRememberedPlayersList(q)
        local allTrades = mem:GetAllTrades(nil)
        local latestTradeByPk = {}
        for i = 1, #allTrades do
            local tr = allTrades[i]
            if type(tr) == "table" and tr.pk and not latestTradeByPk[tr.pk] then
                latestTradeByPk[tr.pk] = tr
            end
        end
        local out = {}
        for i = 1, #list do
            local rec = list[i]
            local parts = {}
            if (rec.runs or 0) > 0 then
                parts[#parts + 1] = (rec.runs == 1) and ("1 " .. L["Dungeon"]) or (tostring(rec.runs) .. " " .. L["Dungeons"])
            end
            if (rec.trades or 0) > 0 then
                parts[#parts + 1] = (rec.trades == 1) and ("1 " .. L["Trade"]) or (tostring(rec.trades) .. " " .. L["Trades"])
            end
            if (rec.duels or 0) > 0 then
                parts[#parts + 1] = (rec.duels == 1) and ("1 " .. L["Duel"]) or (tostring(rec.duels) .. " " .. L["Duels"])
            end
            if rec.fAt and rec.fAt > 0 then
                parts[#parts + 1] = L["Since %s"]:format(date("%d/%m/%Y", rec.fAt) or "")
            end
            local sub = table.concat(parts, " · ")
            out[#out + 1] = {
                rowType = "player",
                ts = rec.lAt or 0,
                zone = rec.lZ or "",
                title = rec.n or rec.k or "?",
                sub = sub,
                lastMilestone = (rec.lSum and rec.lSum ~= "") and (L["Last"] .. ": " .. rec.lSum) or nil,
                playerName = rec.n or rec.k,
                playerKey = rec.k,
                classFile = rec.c,
                playerRec = rec,
                latestTrade = rec.k and latestTradeByPk[rec.k] or nil,
            }
        end
        return out
    else
        local out = {}
        local seenTrades = {}
        local trades = mem:GetAllTrades(q)
        for i = 1, math.min(#trades, 60) do
            local tr = trades[i]
            if tr.id then seenTrades[tr.id] = true end
            out[#out + 1] = {
                rowType = "trade",
                ts = tr.ts or 0,
                zone = tr.z or "",
                title = L["Trade"] .. ": " .. (tr.p or "?"),
                sub = mem:FormatTradeSummaryText(tr),
                playerName = tr.p,
                playerKey = tr.pk,
                classFile = tr.pc,
                trade = tr,
            }
        end
        local players = mem:GetRememberedPlayersList(nil)
        for i = 1, #players do
            local rec = players[i]
            if type(rec.events) == "table" then
                for j = 1, #rec.events do
                    local ev = rec.events[j]
                    if type(ev) == "table" and not (ev.tradeId and seenTrades[ev.tradeId]) and ev.kind ~= "trade" then
                        local matchOk = true
                        if qFold then
                            local rawHay = (rec.n or "") .. " " .. (ev.text or "") .. " " .. (ev.sub or "") .. " " .. (ev.zone or "")
                            local hay = (Compat.LowerUtf8 and Compat.LowerUtf8(rawHay)) or rawHay:lower()
                            matchOk = hay:find(qFold, 1, true) ~= nil
                        end
                        if matchOk then
                            local sub = ev.sub and ev.sub ~= "" and ev.sub or (ev.zone or "")
                            out[#out + 1] = {
                                rowType = ev.kind or "run",
                                ts = ev.ts or 0,
                                zone = ev.zone or "",
                                title = (rec.n or "?") .. " — " .. (ev.text or "?"),
                                eventText = ev.text or "?",
                                sub = sub,
                                playerName = rec.n or rec.k,
                                playerKey = rec.k,
                                classFile = rec.c,
                            }
                        end
                    end
                end
            end
        end
        table.sort(out, function(a, b)
            if (a.ts or 0) ~= (b.ts or 0) then return (a.ts or 0) > (b.ts or 0) end
            return tostring(a.title or "") < tostring(b.title or "")
        end)
        while #out > 140 do
            table.remove(out)
        end
        return out
    end
end

local function OpenPlayerTimeline(playerKey, playerName)
    if not playerKey then return end
    SocialMemoryUI._savedListQuery = SocialMemoryUI._query or ""
    SocialMemoryUI._query = ""
    SocialMemoryUI._playerKey = playerKey
    SocialMemoryUI._playerName = playerName
    local f = SocialMemoryUI.frame
    if f and f.searchBox and f.searchBox.SetText then
        f.searchBox:SetText("")
    end
    SocialMemoryUI:Refresh(true)
end

local function OpenMemoryRowMenu(anchor, item)
    if not (anchor and item and MenuUtil and MenuUtil.CreateContextMenu) then
        return
    end
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        local t = root:CreateTitle(item.playerName or item.title or L["Shared History & Trades"])
        if ns.Theme and ns.Theme.AttachMenuElevationInitializer then ns.Theme:AttachMenuElevationInitializer(t, anchor) end
        if item.playerKey and not SocialMemoryUI._playerKey then
            root:CreateButton(L["View Player Timeline"], function()
                OpenPlayerTimeline(item.playerKey, item.playerName)
            end)
        end
        if item.playerName and item.playerName ~= "" then
            root:CreateButton(L["Whisper"], function()
                OpenPlayerActions(item.playerName, item.playerKey, item.classFile)
            end)
            root:CreateButton(L["Edit Social Card"], function()
                if ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
                    ns.SocialPanels:OpenSocialMetaModal(item.playerName, item.playerKey, {
                        displayName = item.playerName,
                        lookupKey = item.playerKey,
                    })
                end
            end)
        end
        if item.trade and ns.SocialMemory and ns.SocialMemory.BuildTradeChatShareText then
            root:CreateButton(L["Share in Chat"], function()
                local shareTxt = ns.SocialMemory:BuildTradeChatShareText(item.trade)
                if shareTxt ~= "" then
                    InsertTextIntoActiveChat(shareTxt)
                end
            end)
        end
        if item.trade and ns.UI and ns.UI.OpenCopyModal then
            root:CreateButton(L["Copy Trade Details"], function()
                ns.UI:OpenCopyModal(BuildTradeCopyString(item.trade), L["Copy Trade Details"], L["Press Ctrl+C to copy this trade record."])
            end)
        end
        if item.trade and item.trade.id and ns.SocialMemory and ns.SocialMemory.DeleteTrade then
            root:CreateDivider()
            root:CreateButton("|cffff5555" .. L["Delete Trade Entry"] .. "|r", function()
                if ns.UI and ns.UI.OpenConfirmModal then
                    ns.UI:OpenConfirmModal({
                        title = L["Delete Trade Entry"],
                        message = L["Are you sure you want to delete this trade record with %s?"]:format(item.playerName or "?"),
                        confirmText = L["Delete"],
                        confirmVariant = "danger",
                        onConfirm = function()
                            ns.SocialMemory:DeleteTrade(item.trade.id)
                        end,
                    })
                else
                    ns.SocialMemory:DeleteTrade(item.trade.id)
                end
            end)
        end
    end)
end

local function BuildTradeFilterButtonLabel(filterId)
    for _, opt in ipairs(TRADE_FILTER_OPTIONS) do
        if opt.id == filterId then
            return L[opt.labelKey] .. "  v"
        end
    end
    return L["All Trades"] .. "  v"
end

local function OpenTradeFilterMenu(anchor)
    if not (anchor and MenuUtil and MenuUtil.CreateContextMenu) then
        return
    end
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        local t = root:CreateTitle(L["Filter Trades"])
        if ns.Theme and ns.Theme.AttachMenuElevationInitializer then ns.Theme:AttachMenuElevationInitializer(t, anchor) end
        for _, opt in ipairs(TRADE_FILTER_OPTIONS) do
            root:CreateRadio(L[opt.labelKey], function()
                return (SocialMemoryUI._tradeFilter or "all") == opt.id
            end, function()
                SocialMemoryUI._tradeFilter = opt.id
                SocialMemoryUI:Refresh(true)
            end)
        end
    end)
end

local function OpenItemContextMenu(anchor, itemInfo, rowItem)
    if not (anchor and itemInfo and MenuUtil and MenuUtil.CreateContextMenu) then
        return
    end
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        local cntBadge = ((itemInfo.count or 1) > 1) and (" x" .. tostring(itemInfo.count)) or ""
        local t = root:CreateTitle(itemInfo.qualityHex .. (itemInfo.name or "?") .. "|r" .. cntBadge)
        if ns.Theme and ns.Theme.AttachMenuElevationInitializer then ns.Theme:AttachMenuElevationInitializer(t, anchor) end
        if itemInfo.link then
            root:CreateButton(L["Link in Chat"], function()
                InsertTextIntoActiveChat(itemInfo.link)
            end)
        end
        if itemInfo.isDressable then
            root:CreateButton(L["Try On"], function()
                TryOnTradeItem(itemInfo)
            end)
        end
        if itemInfo.hyperlink or (itemInfo.lookupItemID and itemInfo.lookupItemID > 0) then
            root:CreateButton(L["Inspect Item"], function()
                InspectTradeItem(itemInfo, anchor)
            end)
        end
        local searchTerm = itemInfo.targetItemName or itemInfo.name
        if searchTerm and searchTerm ~= "" and searchTerm ~= "?" then
            root:CreateButton(L["Filter history by this item"], function()
                SocialMemoryUI._query = searchTerm
                local f = SocialMemoryUI.frame
                if f and f.searchBox and f.searchBox.SetText then
                    f.searchBox:SetText(searchTerm)
                end
                SocialMemoryUI:Refresh(true)
            end)
            if (not Compat.IsModuleEnabled or Compat.IsModuleEnabled("alts") ~= false)
                and ns.UI and ns.UI.SetAltsNavigation and ns.UI.ShowHub
            then
                root:CreateButton(L["Search in My Alts"], function()
                    if SocialMemoryUI.frame and SocialMemoryUI.frame.Hide then
                        SocialMemoryUI.frame:Hide()
                    end
                    ns.UI:SetAltsNavigation({
                        altSubTab = "items",
                        altAllAlts = true,
                        altBagSource = "all",
                        altSearch = searchTerm,
                    })
                    ns.UI:ShowHub("alts")
                end)
            end
        end
        if ns.UI and ns.UI.OpenCopyModal then
            root:CreateButton(L["Copy Link"], function()
                ns.UI:OpenCopyModal(itemInfo.link or itemInfo.name or "", L["Copy Link"], L["Press Ctrl+C to copy this item link."])
            end)
        end
        if rowItem then
            root:CreateDivider()
            if rowItem.playerKey and not SocialMemoryUI._playerKey then
                root:CreateButton(L["View Player Timeline"], function()
                    OpenPlayerTimeline(rowItem.playerKey, rowItem.playerName)
                end)
            end
            if rowItem.playerName and rowItem.playerName ~= "" then
                root:CreateButton(L["Whisper"], function()
                    OpenPlayerActions(rowItem.playerName, rowItem.playerKey, rowItem.classFile)
                end)
            end
            if rowItem.trade and ns.SocialMemory and ns.SocialMemory.BuildTradeChatShareText then
                root:CreateButton(L["Share in Chat"], function()
                    local shareTxt = ns.SocialMemory:BuildTradeChatShareText(rowItem.trade)
                    if shareTxt ~= "" then
                        InsertTextIntoActiveChat(shareTxt)
                    end
                end)
            end
        end
    end)
end

local function CreateRowItemChip(parentRow)
    local chip = CreateFrame("Button", nil, parentRow, "BackdropTemplate")
    chip:Hide()
    chip:SetHeight(24)
    chip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    chip:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = WHITE8X8,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    chip:SetBackdropColor(0.08, 0.10, 0.14, 0.90)
    chip:SetBackdropBorderColor(0.55, 0.58, 0.64, 0.65)

    local ico = chip:CreateTexture(nil, "ARTWORK")
    ico:SetSize(18, 18)
    ico:SetPoint("LEFT", 3, 0)
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    chip.ico = ico

    local encBadge = chip:CreateTexture(nil, "OVERLAY")
    encBadge:SetSize(9, 9)
    encBadge:SetPoint("TOPLEFT", ico, "TOPLEFT", -1, 1)
    encBadge:SetTexture(ICON_ENCHANT)
    encBadge:SetTexCoord(0.10, 0.90, 0.10, 0.90)
    encBadge:Hide()
    chip.encBadge = encBadge

    local cntLbl = chip:CreateFontString(nil, "OVERLAY", ResolveSafeFontObject("NumberFontNormalSmall", "GameFontHighlightSmall"))
    cntLbl:SetPoint("BOTTOMRIGHT", ico, "BOTTOMRIGHT", 2, -2)
    cntLbl:SetJustifyH("RIGHT")
    cntLbl:SetWordWrap(false)
    if cntLbl.SetShadowOffset then
        cntLbl:SetShadowOffset(1, -1)
        cntLbl:SetShadowColor(0, 0, 0, 0.95)
    end
    cntLbl:Hide()
    chip.cntLbl = cntLbl

    local nameLbl = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameLbl:SetPoint("LEFT", ico, "RIGHT", 4, 0)
    nameLbl:SetPoint("RIGHT", chip, "RIGHT", -5, 0)
    nameLbl:SetJustifyH("LEFT")
    nameLbl:SetWordWrap(false)
    chip.nameLbl = nameLbl

    chip:SetScript("OnEnter", function(selfChip)
        local info = selfChip._itemInfo
        if not info then return end
        local qr, qg, qb = info.r or 0.85, info.g or 0.88, info.b or 0.92
        selfChip:SetBackdropColor(qr * 0.22, qg * 0.22, qb * 0.22, 0.96)
        selfChip:SetBackdropBorderColor(qr, qg, qb, 1.0)
        PopulateItemChipTooltip(selfChip, info)
    end)
    chip:SetScript("OnLeave", function(selfChip)
        local info = selfChip._itemInfo
        local qr, qg, qb = (info and info.r) or 0.55, (info and info.g) or 0.58, (info and info.b) or 0.64
        selfChip:SetBackdropColor(qr * 0.14, qg * 0.14, qb * 0.14, 0.86)
        selfChip:SetBackdropBorderColor(qr, qg, qb, 0.68)
        if GameTooltip and GameTooltip:IsOwned(selfChip) then
            GameTooltip:Hide()
        end
        if _G.ShoppingTooltip1 and _G.ShoppingTooltip1.Hide then _G.ShoppingTooltip1:Hide() end
        if _G.ShoppingTooltip2 and _G.ShoppingTooltip2.Hide then _G.ShoppingTooltip2:Hide() end
    end)
    chip:SetScript("OnClick", function(selfChip, btn)
        local info = selfChip._itemInfo
        if not info then return end
        if btn == "RightButton" then
            OpenItemContextMenu(selfChip, info, selfChip._rowItem)
            return
        end
        local isLinkMod = (IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown())
        if isLinkMod then
            local toInsert = info.link or ("[" .. (info.name or "?") .. "]")
            InsertTextIntoActiveChat(toInsert)
            return
        end
        local isDressMod = (IsModifiedClick and IsModifiedClick("DRESSUP")) or (IsControlKeyDown and IsControlKeyDown())
        if isDressMod then
            TryOnTradeItem(info)
            return
        end
        InspectTradeItem(info, selfChip)
    end)
    return chip
end

local function CreateRowGoldPill(parentRow)
    local pill = CreateFrame("Button", nil, parentRow, "BackdropTemplate")
    pill:Hide()
    pill:SetHeight(20)
    pill:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = WHITE8X8,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    pill:SetBackdropColor(0.22, 0.17, 0.05, 0.84)
    pill:SetBackdropBorderColor(0.88, 0.70, 0.24, 0.65)

    local ico = pill:CreateTexture(nil, "ARTWORK")
    ico:SetSize(13, 13)
    ico:SetPoint("LEFT", 4, 0)
    ico:SetTexture(ICON_TRADE)
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pill.ico = ico

    local lbl = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", ico, "RIGHT", 3, 0)
    lbl:SetPoint("RIGHT", pill, "RIGHT", -5, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    pill.lbl = lbl

    pill:SetScript("OnEnter", function(selfPill)
        if GameTooltip and selfPill._goldLabel then
            GameTooltip:SetOwner(selfPill, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(selfPill._goldTitle or L["Gold"], 1.0, 0.86, 0.35)
            GameTooltip:AddLine(selfPill._goldLabel, 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    pill:SetScript("OnLeave", function(selfPill)
        if GameTooltip and GameTooltip:IsOwned(selfPill) then
            GameTooltip:Hide()
        end
    end)
    return pill
end

local function CreateOverflowChip(parentRow)
    local ov = CreateFrame("Button", nil, parentRow, "BackdropTemplate")
    ov:Hide()
    ov:SetHeight(20)
    ov:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    ov:SetBackdrop({
        bgFile = WHITE8X8,
        edgeFile = WHITE8X8,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    ov:SetBackdropColor(0.14, 0.16, 0.22, 0.90)
    ov:SetBackdropBorderColor(0.45, 0.55, 0.72, 0.70)

    local lbl = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("CENTER", 0, 0)
    lbl:SetWordWrap(false)
    ov.lbl = lbl

    ov:SetScript("OnEnter", function(selfOv)
        if not (GameTooltip and selfOv._overflowItems and #selfOv._overflowItems > 0) then
            return
        end
        GameTooltip:SetOwner(selfOv, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["More Traded Items"], 1.0, 0.85, 0.25)
        for _, info in ipairs(selfOv._overflowItems) do
            local texPrefix = (info.icon and info.icon ~= "") and ("|T" .. tostring(info.icon) .. ":13:13:0:-1|t ") or ""
            local cnt = ((info.count or 1) > 1) and (" x" .. tostring(info.count)) or ""
            GameTooltip:AddLine(texPrefix .. info.qualityHex .. "[" .. (info.name or "?") .. "]|r" .. cnt, 1, 1, 1, true)
        end
        GameTooltip:AddLine(" ", 1, 1, 1)
        GameTooltip:AddLine(L["Click to view full trade summary"], 0.65, 0.75, 0.88, true)
        GameTooltip:Show()
    end)
    ov:SetScript("OnLeave", function(selfOv)
        if GameTooltip and GameTooltip:IsOwned(selfOv) then
            GameTooltip:Hide()
        end
    end)
    ov:SetScript("OnClick", function(selfOv, btn)
        local rowIt = selfOv._rowItem
        if not rowIt then return end
        if btn == "RightButton" then
            OpenMemoryRowMenu(selfOv, rowIt)
        elseif rowIt.trade and ns.UI and ns.UI.OpenCopyModal then
            ns.UI:OpenCopyModal(BuildTradeCopyString(rowIt.trade), L["Copy Trade Details"], L["Press Ctrl+C to copy this trade record."])
        end
    end)
    return ov
end

local function LayoutTradeSideStrip(row, item, yTop, chipH, iconSz, sideLabel, sideColorHex, sideRGB, itemsList, copper, dirSlot, goldSlot, chipCursor, startX, rowRightLimit)
    local mem = ns.SocialMemory
    local dirLbl = row.dirLabels[dirSlot]
    local x = startX
    if dirLbl and sideLabel and sideLabel ~= "" then
        dirLbl:ClearAllPoints()
        dirLbl:SetWidth(0)
        dirLbl:SetText(sideColorHex .. sideLabel .. ":|r")
        local dirW = math.max(46, math.ceil((dirLbl:GetStringWidth() or 54) + 2))
        dirLbl:SetWidth(dirW)
        local lblY = yTop - math.floor((chipH - 12) * 0.5)
        dirLbl:SetPoint("TOPLEFT", row, "TOPLEFT", x, lblY)
        dirLbl:Show()
        x = x + dirW + 5
    end

    local cp = tonumber(copper) or 0
    if cp > 0 then
        local pill = row.goldPills[goldSlot]
        if pill then
            local mStr = (Compat and Compat.FormatMoney) and Compat.FormatMoney(cp) or (tostring(math.floor(cp / 10000)) .. "g")
            pill:SetHeight(chipH)
            pill:SetWidth(300)
            pill.lbl:SetText("|cffffd24d" .. mStr .. "|r")
            local pW = math.min(115, math.max(54, math.ceil((pill.lbl:GetStringWidth() or 32) + 26)))
            pill:SetWidth(pW)
            pill:ClearAllPoints()
            pill:SetPoint("TOPLEFT", row, "TOPLEFT", x, yTop)
            pill._goldLabel = mStr
            pill._goldTitle = sideLabel
            pill:Show()
            x = x + pW + 5
        end
    end

    local list = type(itemsList) == "table" and itemsList or nil
    if not list or #list == 0 then
        return chipCursor, x
    end

    local ovUsed = nil
    for i = 1, #list do
        local it = list[i]
        if type(it) == "table" then
            local info = (mem and mem.ResolveTradeItemInfo) and mem:ResolveTradeItemInfo(it) or {
                name = it.n or "?",
                qualityHex = "|cffffffff",
                r = 1,
                g = 1,
                b = 1,
                icon = "Interface\\Icons\\INV_Misc_QuestionMark",
                count = math.max(1, tonumber(it.cnt) or 1),
            }
            local chip = (chipCursor <= MAX_ROW_ITEM_CHIPS) and row.itemChips[chipCursor] or nil
            local hasMoreAfter = (i < #list)
            local reserveOv = hasMoreAfter and 52 or 0
            local avail = rowRightLimit - x - reserveOv
            if not chip or avail < (iconSz + 42) then
                ovUsed = ovUsed or {}
                ovUsed[#ovUsed + 1] = info
            else
                chip:SetHeight(chipH)
                chip.ico:SetSize(iconSz, iconSz)
                chip.ico:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                chip.encBadge:SetShown(info.isEnchantService == true or (info.enchant ~= nil and info.enchant ~= ""))
                if (info.count or 1) > 1 then
                    chip.cntLbl:SetText("x" .. tostring(info.count))
                    chip.cntLbl:Show()
                else
                    chip.cntLbl:Hide()
                end
                local labelBody = info.qualityHex .. (info.name or "?") .. "|r"
                if info.enchant and info.enchant ~= "" and not info.isEnchantService then
                    labelBody = labelBody .. " |cff70e070+|r"
                end
                chip:SetWidth(400)
                chip.nameLbl:SetText(labelBody)
                local rawTxtW = math.ceil((chip.nameLbl.GetUnboundedStringWidth and chip.nameLbl:GetUnboundedStringWidth() or chip.nameLbl:GetStringWidth() or 48) + 2)
                local maxChipW = (#list == 1 and avail > 240) and math.min(285, avail) or math.min(205, avail)
                local chipW = math.min(maxChipW, math.max(iconSz + 38, iconSz + rawTxtW + 14))
                chip:SetWidth(chipW)
                chip:ClearAllPoints()
                chip:SetPoint("TOPLEFT", row, "TOPLEFT", x, yTop)
                local qr, qg, qb = info.r or 0.65, info.g or 0.68, info.b or 0.74
                chip:SetBackdropColor(qr * 0.14, qg * 0.14, qb * 0.14, 0.86)
                chip:SetBackdropBorderColor(qr, qg, qb, 0.68)
                chip._itemInfo = info
                chip._rowItem = item
                chip:Show()
                x = x + chipW + 5
                chipCursor = chipCursor + 1
            end
        end
    end

    local ov = row.overflowChips and row.overflowChips[goldSlot]
    if ovUsed and #ovUsed > 0 and ov then
        ov:SetHeight(chipH)
        ov:SetWidth(120)
        ov.lbl:SetText("|cffffd24d+" .. tostring(#ovUsed) .. "|r")
        local ovW = math.max(36, math.ceil((ov.lbl:GetStringWidth() or 20) + 14))
        ov:SetWidth(ovW)
        ov:ClearAllPoints()
        ov:SetPoint("TOPLEFT", row, "TOPLEFT", math.min(x, rowRightLimit - ovW), yTop)
        ov._overflowItems = ovUsed
        ov._rowItem = item
        ov:Show()
        x = x + ovW + 5
    end
    return chipCursor, x
end

local function EnsureModal()
    if SocialMemoryUI.frame then
        return SocialMemoryUI.frame
    end
    local m = CreateFrame("Frame", "SocialCentralHistoryModal", UIParent, "BackdropTemplate")
    m:Hide()
    m._scBlizzHeaderH = 35
    m:SetSize(660, 500)
    m:SetPoint("CENTER")
    m:EnableMouse(true)
    table.insert(UISpecialFrames, "SocialCentralHistoryModal")
    Theme:MakeMovable(m, { key = "modal_social_memory", handles = { m } })

    local bg = m:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    bg:SetTexture(WHITE8X8)
    m._solidOpaqueBg = bg

    local titleIco = Theme:CreateOfficialPortrait(m, ICON_HISTORY, 24)
    titleIco:SetPoint("TOPLEFT", 12, -9)
    m.titleIco = titleIco

    local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", titleIco, "RIGHT", 8, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetText(L["Shared History & Trades"])
    m.title = title

    local topClose = Theme:CreateCloseButton(m, { size = 22, onClick = function() m:Hide() end })
    topClose:SetPoint("TOPRIGHT", -8, -8)
    m.topCloseBtn = topClose

    local helpBtn = Theme:CreateHelpButton(
        m,
        L["Help: Shared History & Trades"],
        L["Passively remembers completed trades with real WoW items (icons, quality & enchants), shared dungeon/raid runs, and duels."],
        L["Hover any item for WoW stats (hold Shift to compare), Click to inspect, Shift+Click to mention in chat, Ctrl+Click to try on gear, or Right-Click for more actions."],
        18,
        {
            target = m,
            steps = {
                {
                    title = L["Help: Shared History & Trades"],
                    tag = "1/4 · " .. L["History"],
                    text = L["Browse all recent Trades, Dungeons/Raids, and Duels, switch tabs, or filter trades by direction, gold, and enchants."],
                    target = function() return m.controlsBar end,
                },
                {
                    title = L["Instant Search"],
                    tag = "2/4 · " .. L["Search"],
                    text = L["Type any player name, traded item, enchant, character alt, gold, or dungeon/zone to filter immediately."],
                    target = function() return m.searchBox end,
                },
                {
                    title = L["Interactive WoW Item Chips"],
                    tag = "3/4 · " .. L["Items"],
                    text = L["Hover any traded item for full WoW database stats and comparison; Click to inspect, Shift+Click to link in chat, Ctrl+Click to preview gear, or Right-Click to find across your Alts."],
                    target = function() return m.scroll and m.scroll.container end,
                },
                {
                    title = L["Player Timeline & Gold Balance"],
                    tag = "4/4 · " .. L["Actions"],
                    text = L["See net trade gold balance here or click any player row to inspect their complete timeline of runs, trades, and duels."],
                    target = function() return m.summaryStrip end,
                },
            },
        }
    )
    helpBtn:SetPoint("RIGHT", topClose, "LEFT", -6, 0)
    m.helpBtn = helpBtn

    title:SetPoint("RIGHT", helpBtn, "LEFT", -8, 0)

    local headerRule = m:CreateTexture(nil, "ARTWORK", nil, 1)
    headerRule:SetHeight(1)
    headerRule:SetPoint("TOPLEFT", 12, -38)
    headerRule:SetPoint("TOPRIGHT", -12, -38)
    headerRule:SetTexture(WHITE8X8)
    m._headerRule = headerRule

    local controlsBar = CreateFrame("Frame", nil, m)
    controlsBar:SetPoint("TOPLEFT", 12, -46)
    controlsBar:SetPoint("TOPRIGHT", -12, -46)
    controlsBar:SetHeight(26)
    m.controlsBar = controlsBar

    local tabDefs = {
        { id = "all", label = L["All"] },
        { id = "trades", label = L["Trades"] },
        { id = "players", label = L["Players"] },
    }
    local tabBtns = {}
    local prevTab = nil
    for _, td in ipairs(tabDefs) do
        local tb = Theme:CreateButton(controlsBar, 74, 22, td.label, "default")
        Theme:AutoFitButton(tb, 56, 14, 118)
        tb._tabId = td.id
        if not prevTab then
            tb:SetPoint("LEFT", controlsBar, "LEFT", 0, 0)
        else
            tb:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        end
        tb:SetScript("OnClick", function()
            SocialMemoryUI._savedListQuery = nil
            SocialMemoryUI._playerKey = nil
            SocialMemoryUI._playerName = nil
            SocialMemoryUI._tab = td.id
            SocialMemoryUI:Refresh(true)
        end)
        tabBtns[#tabBtns + 1] = tb
        prevTab = tb
    end
    m.tabBtns = tabBtns

    local backBtn = Theme:CreateButton(controlsBar, 94, 22, "< " .. L["Back"], "default")
    Theme:AutoFitButton(backBtn, 72, 14, 128)
    backBtn:SetPoint("LEFT", controlsBar, "LEFT", 0, 0)
    backBtn:SetScript("OnClick", function()
        local prevQ = SocialMemoryUI._savedListQuery or ""
        SocialMemoryUI._savedListQuery = nil
        SocialMemoryUI._playerKey = nil
        SocialMemoryUI._playerName = nil
        SocialMemoryUI._query = prevQ
        if m.searchBox and m.searchBox.SetText then
            m.searchBox:SetText(prevQ)
        end
        SocialMemoryUI:Refresh(true)
    end)
    backBtn:Hide()
    m.backBtn = backBtn

    local searchBox = Theme:CreateEditBox(controlsBar, {
        width = 210,
        height = 23,
        maxLetters = 48,
        clearButton = true,
        searchIcon = true,
        placeholder = L["Search player, item, or zone..."],
    })
    searchBox:SetPoint("RIGHT", controlsBar, "RIGHT", 0, 0)
    searchBox:HookScript("OnTextChanged", function(selfBox)
        local q = Compat.CleanInput and Compat.CleanInput(selfBox:GetText() or "") or (selfBox:GetText() or "")
        if q == SocialMemoryUI._query then return end
        SocialMemoryUI._query = q
        if C_Timer and C_Timer.After then
            local seq = (selfBox._scSeq or 0) + 1
            selfBox._scSeq = seq
            C_Timer.After(0.08, function()
                if selfBox._scSeq == seq and m:IsShown() then
                    SocialMemoryUI:Refresh(true)
                end
            end)
        else
            SocialMemoryUI:Refresh(true)
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    m.searchBox = searchBox

    local tradeFilterBtn = Theme:CreateButton(controlsBar, 126, 22, BuildTradeFilterButtonLabel(SocialMemoryUI._tradeFilter), "default")
    Theme:AutoFitButton(tradeFilterBtn, 96, 14, 178)
    tradeFilterBtn:SetPoint("RIGHT", searchBox, "LEFT", -6, 0)
    tradeFilterBtn:SetScript("OnClick", function(selfBtn)
        OpenTradeFilterMenu(selfBtn)
    end)
    tradeFilterBtn:Hide()
    m.tradeFilterBtn = tradeFilterBtn

    local summaryStrip = CreateFrame("Frame", nil, m)
    summaryStrip:SetPoint("TOPLEFT", controlsBar, "BOTTOMLEFT", 0, -4)
    summaryStrip:SetPoint("TOPRIGHT", controlsBar, "BOTTOMRIGHT", 0, -4)
    summaryStrip:SetHeight(20)
    m.summaryStrip = summaryStrip

    local summaryLbl = summaryStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summaryLbl:SetPoint("LEFT", 2, 0)
    summaryLbl:SetJustifyH("LEFT")
    summaryLbl:SetWordWrap(false)
    m.summaryLbl = summaryLbl

    local playerWhisperBtn = Theme:CreateButton(summaryStrip, 76, 19, L["Whisper"], "default")
    Theme:AutoFitButton(playerWhisperBtn, 62, 12, 110)
    playerWhisperBtn:SetPoint("RIGHT", summaryStrip, "RIGHT", 0, 0)
    playerWhisperBtn:SetScript("OnClick", function()
        if SocialMemoryUI._playerName then
            OpenPlayerActions(SocialMemoryUI._playerName, SocialMemoryUI._playerKey)
        end
    end)
    playerWhisperBtn:Hide()
    m.playerWhisperBtn = playerWhisperBtn

    local playerCardBtn = Theme:CreateButton(summaryStrip, 84, 19, L["Social Card"], "default")
    Theme:AutoFitButton(playerCardBtn, 72, 12, 124)
    playerCardBtn:SetPoint("RIGHT", playerWhisperBtn, "LEFT", -4, 0)
    playerCardBtn:SetScript("OnClick", function()
        if SocialMemoryUI._playerName and ns.SocialPanels and ns.SocialPanels.OpenSocialMetaModal then
            ns.SocialPanels:OpenSocialMetaModal(SocialMemoryUI._playerName, SocialMemoryUI._playerKey, {
                displayName = SocialMemoryUI._playerName,
                lookupKey = SocialMemoryUI._playerKey,
            })
        end
    end)
    playerCardBtn:Hide()
    m.playerCardBtn = playerCardBtn

    summaryLbl:SetPoint("RIGHT", playerCardBtn, "LEFT", -8, 0)

    local scroll = Theme:CreateScrollList(m, 74, function(rowParent, _, rowHeight)
        local row = CreateFrame("Button", nil, rowParent, "BackdropTemplate")
        row:SetHeight(rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        row.ico = row:CreateTexture(nil, "ARTWORK")
        row.ico:SetSize(22, 22)
        row.ico:SetPoint("TOPLEFT", 10, -8)
        row.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        row.timeLbl = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.timeLbl:SetPoint("TOPRIGHT", -10, -9)
        row.timeLbl:SetJustifyH("RIGHT")
        row.timeLbl:SetWordWrap(false)

        row.titleLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.titleLbl:SetPoint("LEFT", row.ico, "RIGHT", 8, 1)
        row.titleLbl:SetPoint("RIGHT", row.timeLbl, "LEFT", -8, 0)
        row.titleLbl:SetJustifyH("LEFT")
        row.titleLbl:SetWordWrap(false)

        row.subLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.subLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 40, -30)
        row.subLbl:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.subLbl:SetJustifyH("LEFT")
        row.subLbl:SetWordWrap(false)

        row.hintLbl = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.hintLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 40, -50)
        row.hintLbl:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.hintLbl:SetJustifyH("LEFT")
        row.hintLbl:SetWordWrap(false)
        row.hintLbl:Hide()

        row.dirLabels = {}
        for d = 1, 2 do
            local dl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            dl:SetJustifyH("LEFT")
            dl:SetWordWrap(false)
            dl:Hide()
            row.dirLabels[d] = dl
        end

        row.goldPills = {}
        for g = 1, 2 do
            row.goldPills[g] = CreateRowGoldPill(row)
        end

        row.itemChips = {}
        for c = 1, MAX_ROW_ITEM_CHIPS do
            row.itemChips[c] = CreateRowItemChip(row)
        end

        row.overflowChips = {
            CreateOverflowChip(row),
            CreateOverflowChip(row),
        }

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(row)
        hl:SetColorTexture(1.0, 0.85, 0.45, 0.08)
        row._scHoverHl = hl

        row:SetScript("OnClick", function(selfBtn, btn)
            local it = selfBtn._item
            if not it then return end
            if btn == "RightButton" then
                OpenMemoryRowMenu(selfBtn, it)
                return
            end
            if it.playerKey and not SocialMemoryUI._playerKey then
                OpenPlayerTimeline(it.playerKey, it.playerName)
            elseif it.trade and ns.UI and ns.UI.OpenCopyModal then
                ns.UI:OpenCopyModal(BuildTradeCopyString(it.trade), L["Copy Trade Details"], L["Press Ctrl+C to copy this trade record."])
            end
        end)

        row:SetScript("OnEnter", function(selfBtn)
            local p = Theme:GetPalette()
            if selfBtn._scHoverHl then
                if selfBtn._foreverRowHl then
                    selfBtn._scHoverHl:Hide()
                else
                    local ac = p.accent or { 1.0, 0.85, 0.45 }
                    selfBtn._scHoverHl:SetColorTexture(ac[1], ac[2], ac[3], 0.09)
                    selfBtn._scHoverHl:Show()
                end
            end
            local it = selfBtn._item
            if not (it and GameTooltip) then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            if it.trade then
                FormatTradeTooltipLines(it.trade, GameTooltip)
            elseif it.playerRec then
                local clsHex = (it.classFile and Compat and Compat.ClassHex) and Compat.ClassHex(it.classFile) or "|cffffffff"
                GameTooltip:AddLine(clsHex .. (it.playerName or "?") .. "|r", 1, 0.85, 0.25)
                if it.sub and it.sub ~= "" then
                    GameTooltip:AddLine(it.sub, 0.88, 0.92, 0.96, true)
                end
                if it.lastMilestone and it.lastMilestone ~= "" then
                    GameTooltip:AddLine(it.lastMilestone, 0.72, 0.78, 0.86, true)
                end
                GameTooltip:AddLine(L["Click to view player timeline · Right-click for actions"], 0.65, 0.75, 0.88, true)
            else
                GameTooltip:AddLine(it.title or "?", 1, 0.85, 0.25, true)
                if it.sub and it.sub ~= "" then
                    GameTooltip:AddLine(it.sub, 0.88, 0.92, 0.96, true)
                end
                local metaLine = FormatWhen(it.ts)
                if it.zone and it.zone ~= "" then
                    metaLine = (metaLine ~= "") and (metaLine .. " · " .. it.zone) or it.zone
                end
                if metaLine ~= "" then
                    GameTooltip:AddLine(metaLine, 0.70, 0.76, 0.84, true)
                end
                GameTooltip:AddLine(L["Right-click for actions"], 0.65, 0.75, 0.88, true)
            end
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function(selfBtn)
            if GameTooltip and GameTooltip:IsOwned(selfBtn) then
                GameTooltip:Hide()
            end
        end)

        return row
    end, function(row, item, idx, pal)
        row._item = item
        row._baseKind = (idx % 2 == 0) and "rowAlt" or "row"
        Theme:ApplyBackdrop(row, row._baseKind, pal)

        for d = 1, 2 do
            if row.dirLabels[d] then row.dirLabels[d]:Hide() end
        end
        for g = 1, 2 do
            if row.goldPills[g] then row.goldPills[g]:Hide() end
        end
        for c = 1, MAX_ROW_ITEM_CHIPS do
            if row.itemChips[c] then
                row.itemChips[c]._itemInfo = nil
                row.itemChips[c]:Hide()
            end
        end
        if row.overflowChips then
            for ovIdx = 1, 2 do
                if row.overflowChips[ovIdx] then
                    row.overflowChips[ovIdx]._overflowItems = nil
                    row.overflowChips[ovIdx]:Hide()
                end
            end
        end
        row.subLbl:Hide()
        row.hintLbl:Hide()

        local tex = ICON_HISTORY
        if item.rowType == "trade" then
            tex = ICON_TRADE
        elseif item.rowType == "run" then
            tex = ICON_DUNGEON
        elseif item.rowType == "duel" then
            tex = ICON_DUEL
        elseif item.rowType == "player" then
            tex = ICON_PLAYER
        end
        row.ico:SetTexture(tex)
        if item.rowType == "trade" and item.trade then
            row.ico:SetSize(20, 20)
            row.ico:ClearAllPoints()
            row.ico:SetPoint("TOPLEFT", 10, -7)
        else
            row.ico:SetSize(22, 22)
            row.ico:ClearAllPoints()
            row.ico:SetPoint("TOPLEFT", 10, -9)
        end

        local clsHex = (item.classFile and Compat and Compat.ClassHex) and Compat.ClassHex(item.classFile) or ""
        local titleDisp = item.title or "?"
        if clsHex ~= "" and item.playerName and item.playerName ~= "" and item.rowType == "player" then
            titleDisp = clsHex .. item.playerName .. "|r"
        elseif item.rowType == "trade" then
            local peerDisp = (clsHex ~= "" and item.playerName and item.playerName ~= "")
                and (clsHex .. item.playerName .. "|r")
                or (item.playerName or "?")
            if SocialMemoryUI._playerKey then
                titleDisp = L["Trade"]
            else
                titleDisp = L["Trade"] .. ": " .. peerDisp
            end
            local tr = item.trade
            if tr and tr.me and tr.me ~= "" then
                local meHex = (tr.mc and Compat and Compat.ClassHex) and Compat.ClassHex(tr.mc) or "|cff9da7b5"
                titleDisp = titleDisp .. "  |cff6e7681·|r  " .. meHex .. tr.me .. "|r"
            end
        elseif clsHex ~= "" and item.playerName and item.playerName ~= "" and item.eventText and not SocialMemoryUI._playerKey then
            titleDisp = clsHex .. item.playerName .. "|r — " .. item.eventText
        end
        row.titleLbl:SetText(titleDisp)
        row.titleLbl:ClearAllPoints()
        row.titleLbl:SetPoint("LEFT", row.ico, "RIGHT", 8, 1)
        row.titleLbl:SetPoint("RIGHT", row.timeLbl, "LEFT", -8, 0)

        local whenStr = FormatShortWhen(item.ts)
        if item.zone and item.zone ~= "" and not SocialMemoryUI._playerKey then
            whenStr = (whenStr ~= "") and (item.zone .. " · " .. whenStr) or item.zone
        end
        row.timeLbl:SetText(whenStr)

        local rowW = (row.GetWidth and row:GetWidth() and row:GetWidth() > 160) and row:GetWidth() or 612
        local rowRightLimit = rowW - 10
        local stripStartX = 38

        if item.rowType == "trade" and item.trade then
            local tr = item.trade
            local hasGave = (type(tr.g) == "table" and #tr.g > 0) or ((tonumber(tr.mg) or 0) > 0)
            local hasRec = (type(tr.r) == "table" and #tr.r > 0) or ((tonumber(tr.mr) or 0) > 0)
            local chipCursor = 1
            if hasGave and hasRec then
                chipCursor = LayoutTradeSideStrip(row, item, -29, 20, 15, L["Gave"], "|cffffa657", { 1, 0.65, 0.34 }, tr.g, tr.mg, 1, 1, chipCursor, stripStartX, rowRightLimit)
                LayoutTradeSideStrip(row, item, -51, 20, 15, L["Received"], "|cff56d364", { 0.34, 0.85, 0.42 }, tr.r, tr.mr, 2, 2, chipCursor, stripStartX, rowRightLimit)
            elseif hasGave then
                LayoutTradeSideStrip(row, item, -34, 28, 20, L["Gave"], "|cffffa657", { 1, 0.65, 0.34 }, tr.g, tr.mg, 1, 1, chipCursor, stripStartX, rowRightLimit)
            elseif hasRec then
                LayoutTradeSideStrip(row, item, -34, 28, 20, L["Received"], "|cff56d364", { 0.34, 0.85, 0.42 }, tr.r, tr.mr, 1, 1, chipCursor, stripStartX, rowRightLimit)
            else
                row.subLbl:SetText(item.zone or "")
                row.subLbl:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
                row.subLbl:Show()
            end
        elseif item.rowType == "player" then
            row.subLbl:SetText(item.sub and item.sub ~= "" and item.sub or (item.zone or ""))
            row.subLbl:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
            row.subLbl:Show()
            local lt = item.latestTrade
            if lt then
                local hasRecSide = (type(lt.r) == "table" and #lt.r > 0) or ((tonumber(lt.mr) or 0) > 0)
                local showSideItems = hasRecSide and lt.r or lt.g
                local showSideCopper = hasRecSide and lt.mr or lt.mg
                local sideLbl = hasRecSide and L["Received"] or L["Gave"]
                local sideHex = hasRecSide and "|cff56d364" or "|cffffa657"
                if (type(showSideItems) == "table" and #showSideItems > 0) or (tonumber(showSideCopper) or 0) > 0 then
                    LayoutTradeSideStrip(row, item, -48, 21, 16, sideLbl, sideHex, { 0.72, 0.78, 0.86 }, showSideItems, showSideCopper, 1, 1, 1, 40, rowRightLimit)
                elseif item.lastMilestone then
                    row.hintLbl:SetText(item.lastMilestone)
                    row.hintLbl:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
                    row.hintLbl:Show()
                end
            elseif item.lastMilestone then
                row.hintLbl:SetText(item.lastMilestone)
                row.hintLbl:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
                row.hintLbl:Show()
            end
        else
            row.subLbl:SetText(item.sub and item.sub ~= "" and item.sub or (item.zone or ""))
            row.subLbl:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
            row.subLbl:Show()
            local hTxt = (item.playerKey and not SocialMemoryUI._playerKey)
                and L["Click to view player timeline · Right-click for actions"]
                or L["Right-click for actions"]
            row.hintLbl:SetText(hTxt)
            row.hintLbl:SetTextColor(pal.textMuted[1], pal.textMuted[2], pal.textMuted[3])
            row.hintLbl:Show()
        end
    end)
    scroll.container:SetPoint("TOPLEFT", summaryStrip, "BOTTOMLEFT", 0, -6)
    scroll.container:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -12, 42)
    m.scroll = scroll

    local clearBtn = Theme:CreateButton(m, 90, 24, L["Clear..."], "danger")
    Theme:AutoFitButton(clearBtn, 72, 14, 140)
    clearBtn:SetPoint("BOTTOMLEFT", 12, 10)
    clearBtn:SetScript("OnClick", function()
        if not ns.SocialMemory then return end
        local pKey = SocialMemoryUI._playerKey
        local pName = SocialMemoryUI._playerName
        local isTradesOnly = (not pKey and SocialMemoryUI._tab == "trades")
        local msgTxt
        if pKey then
            msgTxt = L["Are you sure you want to clear all saved history and trades for %s?"]:format(pName or pKey)
        elseif isTradesOnly then
            msgTxt = L["Are you sure you want to clear all saved trade records?"]
        else
            msgTxt = L["Are you sure you want to clear all saved shared history and trade records?"]
        end
        local doClear = function()
            if pKey then
                ns.SocialMemory:ClearPlayerHistory(pKey)
                SocialMemoryUI._playerKey = nil
                SocialMemoryUI._playerName = nil
            elseif isTradesOnly then
                ns.SocialMemory:ClearAll("trades")
            else
                ns.SocialMemory:ClearAll("all")
            end
            SocialMemoryUI:Refresh(true)
        end
        if ns.UI and ns.UI.OpenConfirmModal then
            ns.UI:OpenConfirmModal({
                title = L["Clear"],
                message = msgTxt,
                confirmText = L["Clear"],
                confirmVariant = "danger",
                onConfirm = doClear,
            })
        else
            doClear()
        end
    end)
    m.clearBtn = clearBtn

    local closeBtn = Theme:CreateButton(m, 88, 24, L["Close"], "default")
    Theme:AutoFitButton(closeBtn, 76, 14, 130)
    closeBtn:SetPoint("BOTTOMRIGHT", -12, 10)
    closeBtn:SetScript("OnClick", function() m:Hide() end)
    m.closeBtn = closeBtn

    m:HookScript("OnHide", function()
        local gt = _G.GameTooltip
        local Safe = ns.Safe
        if gt and (not Safe or Safe.MethodBool(gt, "IsForbidden") ~= true) and (not Safe or Safe.MethodBool(gt, "IsShown") == true) then
            local okOwnFn, getOwnerFn = false, gt.GetOwner
            if Safe and Safe.Field then
                okOwnFn, getOwnerFn = Safe.Field(gt, "GetOwner")
            else
                okOwnFn = (getOwnerFn ~= nil)
            end
            if okOwnFn and type(getOwnerFn) == "function" then
                local okOwn, owner = pcall(getOwnerFn, gt)
                if okOwn and owner and (not Safe or not Safe.IsSecret(owner)) then
                    local cur = owner
                    for _ = 1, 16 do
                        if not cur or (Safe and (Safe.IsSecret(cur) or Safe.MethodBool(cur, "IsForbidden") == true)) then
                            break
                        end
                        if cur == m then
                            pcall(gt.Hide, gt)
                            if _G.ShoppingTooltip1 and _G.ShoppingTooltip1.Hide then pcall(_G.ShoppingTooltip1.Hide, _G.ShoppingTooltip1) end
                            if _G.ShoppingTooltip2 and _G.ShoppingTooltip2.Hide then pcall(_G.ShoppingTooltip2.Hide, _G.ShoppingTooltip2) end
                            break
                        end
                        local okPfn, getParFn = false, cur.GetParent
                        if Safe and Safe.Field then
                            okPfn, getParFn = Safe.Field(cur, "GetParent")
                        else
                            okPfn = (getParFn ~= nil)
                        end
                        if not okPfn or type(getParFn) ~= "function" then break end
                        local okP, par = pcall(getParFn, cur)
                        if not okP then break end
                        cur = par
                    end
                end
            end
        end
    end)

    SocialMemoryUI.frame = m
    return m
end

function SocialMemoryUI:ApplyTheme()
    local m = self.frame
    if not m then return end
    local p = Theme:GetPalette()
    self._appliedPalKey = p and p.key or "__default"
    Theme:ApplyBackdrop(m, "window", p)
    if m._solidOpaqueBg and p and p.windowBg then
        m._solidOpaqueBg:SetVertexColor(p.windowBg[1], p.windowBg[2], p.windowBg[3], 1.0)
    end
    local titleCol = p.textGold or p.accent or { 1.0, 0.85, 0.25 }
    if m.title then
        m.title:SetTextColor(titleCol[1], titleCol[2], titleCol[3])
    end
    if m._headerRule then
        local isBlizz = Theme:IsBlizzard(p)
        if isBlizz then
            m._headerRule:Hide()
        else
            local rc = p.surfaceBorder or p.windowBorder or { 0.45, 0.40, 0.30 }
            m._headerRule:SetColorTexture(rc[1], rc[2], rc[3], 0.45)
            m._headerRule:Show()
        end
    end
    Theme:StyleButton(m.topCloseBtn, "default")
    if m.helpBtn and m.helpBtn.RefreshTheme then m.helpBtn:RefreshTheme() end
    Theme:StyleButton(m.backBtn, "default")
    if m.tradeFilterBtn then
        Theme:StyleButton(m.tradeFilterBtn, "default")
        Theme:SetButtonActive(m.tradeFilterBtn, (not self._playerKey) and (self._tab == "trades") and ((self._tradeFilter or "all") ~= "all"), "default")
    end
    Theme:StyleButton(m.playerCardBtn, "default")
    Theme:StyleButton(m.playerWhisperBtn, "default")
    Theme:StyleButton(m.clearBtn, "danger")
    Theme:StyleButton(m.closeBtn, "default")
    if Theme.StyleEditBox and m.searchBox then
        Theme:StyleEditBox(m.searchBox)
    end
    if m.tabBtns then
        for _, tb in ipairs(m.tabBtns) do
            Theme:StyleButton(tb, "tab")
            Theme:SetButtonActive(tb, (not self._playerKey) and (self._tab == tb._tabId), "tab")
        end
    end
    if m.scroll then
        m.scroll:RefreshTheme()
        if m.scroll.Render then
            m.scroll:Render()
        end
    end
end

function SocialMemoryUI:Refresh(resetScroll)
    local m = EnsureModal()
    local curPal = Theme:GetPalette()
    local curPalKey = curPal and curPal.key or "__default"
    if self._appliedPalKey ~= curPalKey then
        self:ApplyTheme()
    end

    local isPlayerView = (self._playerKey ~= nil)
    if m.tabBtns then
        for _, tb in ipairs(m.tabBtns) do
            tb:SetShown(not isPlayerView)
            Theme:StyleButton(tb, "tab")
            Theme:SetButtonActive(tb, (not isPlayerView) and (self._tab == tb._tabId), "tab")
        end
    end
    m.backBtn:SetShown(isPlayerView)
    if m.tradeFilterBtn then
        local showFilter = (not isPlayerView) and (self._tab == "trades")
        m.tradeFilterBtn:SetShown(showFilter)
        Theme:SetButtonText(m.tradeFilterBtn, BuildTradeFilterButtonLabel(self._tradeFilter or "all"))
        Theme:AutoFitButton(m.tradeFilterBtn, 96, 14, 178)
        Theme:SetButtonActive(m.tradeFilterBtn, showFilter and ((self._tradeFilter or "all") ~= "all"), "default")
    end
    m.playerCardBtn:SetShown(isPlayerView)
    m.playerWhisperBtn:SetShown(isPlayerView)
    m.summaryLbl:ClearAllPoints()
    m.summaryLbl:SetPoint("LEFT", m.summaryStrip, "LEFT", 2, 0)
    if isPlayerView then
        m.summaryLbl:SetPoint("RIGHT", m.playerCardBtn, "LEFT", -8, 0)
    else
        m.summaryLbl:SetPoint("RIGHT", m.summaryStrip, "RIGHT", -2, 0)
    end

    local rows = BuildFeedRows()
    self._rows = rows

    if isPlayerView then
        local rec = ns.SocialMemory and ns.SocialMemory:GetPlayerRecord(self._playerKey) or nil
        local pDisp = (rec and rec.n) or self._playerName or self._playerKey
        self._playerName = pDisp
        m.title:SetText(L["History"] .. ": " .. tostring(pDisp))
        local parts = {}
        if rec and rec.fAt and rec.fAt > 0 then
            parts[#parts + 1] = L["Since %s"]:format(date("%d/%m/%Y", rec.fAt) or "")
        end
        if rec then
            if (rec.runs or 0) > 0 then parts[#parts + 1] = tostring(rec.runs) .. " " .. ((rec.runs == 1) and L["Dungeon"] or L["Dungeons"]) end
            if (rec.trades or 0) > 0 then parts[#parts + 1] = tostring(rec.trades) .. " " .. ((rec.trades == 1) and L["Trade"] or L["Trades"]) end
            if (rec.duels or 0) > 0 then
                parts[#parts + 1] = string.format("%d %s (%d-%d)", rec.duels, (rec.duels == 1) and L["Duel"] or L["Duels"], rec.duelsW or 0, rec.duelsL or 0)
            end
        end
        local pTrades = (ns.SocialMemory and ns.SocialMemory.GetPlayerTrades) and ns.SocialMemory:GetPlayerTrades(self._playerKey) or {}
        if #pTrades > 0 and ns.SocialMemory and ns.SocialMemory.ComputeTradeStats then
            local pStats = ns.SocialMemory:ComputeTradeStats(pTrades)
            local netTxt = FormatNetGoldBalance(pStats.netGold)
            if netTxt then
                parts[#parts + 1] = L["Net Gold"] .. ": " .. netTxt
            end
        end
        m.summaryLbl:SetText(#parts > 0 and table.concat(parts, " · ") or L["No shared history recorded for this player yet."])
    else
        m.title:SetText(L["Shared History & Trades"])
        local memList = (ns.SocialMemory and ns.SocialMemory.GetRememberedPlayersList) and ns.SocialMemory:GetRememberedPlayersList() or {}
        local tradeList = (ns.SocialMemory and ns.SocialMemory.GetAllTrades) and ns.SocialMemory:GetAllTrades((self._tab == "trades") and (self._query ~= "" and self._query or nil) or nil, (self._tab == "trades") and self._tradeFilter or nil) or {}
        local sumParts = {
            string.format("%d %s", #memList, (#memList == 1) and L["Player"] or L["Players"]),
            string.format("%d %s", #tradeList, (#tradeList == 1) and L["Trade"] or L["Trades"]),
        }
        if #tradeList > 0 and ns.SocialMemory and ns.SocialMemory.ComputeTradeStats then
            local stats = ns.SocialMemory:ComputeTradeStats(tradeList)
            local netTxt = FormatNetGoldBalance(stats.netGold)
            if netTxt then
                sumParts[#sumParts + 1] = L["Net Gold"] .. ": " .. netTxt
            end
        end
        m.summaryLbl:SetText(table.concat(sumParts, " · "))
    end

    local emptyMsg = L["No shared history recorded yet. Dungeons, trades, and duels appear here automatically."]
    if isPlayerView then
        emptyMsg = L["No shared history recorded for this player yet."]
    elseif self._tab == "trades" then
        emptyMsg = L["No completed trades recorded yet."]
    end

    m.scroll:SetData(rows, emptyMsg, resetScroll == true)
    if m.clearBtn then
        m.clearBtn:SetEnabled(#rows > 0)
    end
end

function SocialMemoryUI:Open(opts)
    local m = EnsureModal()
    opts = opts or {}
    self._savedListQuery = nil
    if opts.playerKey or opts.displayName then
        local raw = opts.playerKey or opts.displayName
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(raw)
        self._playerKey = (parsed and parsed.lookupKey) or (Compat.LowerUtf8 and Compat.LowerUtf8(raw) or raw:lower())
        self._playerName = opts.displayName or (parsed and parsed.displayName) or raw
        self._query = ""
    elseif opts.queryOrPlayer then
        local parsed = Compat.ParseCharacterName and Compat.ParseCharacterName(opts.queryOrPlayer)
        local lk = parsed and parsed.lookupKey
        local rec = (lk and ns.SocialMemory and ns.SocialMemory.GetPlayerRecord) and ns.SocialMemory:GetPlayerRecord(lk) or nil
        if rec then
            self._playerKey = rec.k or lk
            self._playerName = rec.n or (parsed and parsed.displayName) or opts.queryOrPlayer
            self._query = ""
        else
            self._playerKey = nil
            self._playerName = nil
            self._tab = "all"
            self._query = opts.queryOrPlayer
        end
    else
        self._playerKey = nil
        self._playerName = nil
        self._tab = opts.tab or self._tab or "all"
        self._query = opts.query or ""
    end

    if m.searchBox and m.searchBox.SetText then
        m.searchBox:SetText(self._query or "")
    end

    if Theme.PrepareTopOverlayModal then
        Theme:PrepareTopOverlayModal(m, 840)
    end
    self:Refresh(true)
    m:Show()
    m:Raise()
end

function SocialMemoryUI:Init()
    ns:On("SOCIAL_MEMORY_UPDATED", function()
        if SocialMemoryUI.frame and SocialMemoryUI.frame:IsShown() then
            SocialMemoryUI:Refresh(false)
        end
    end)
    ns:On("SOCIAL_MEMORY_ITEM_LOADED", function()
        if SocialMemoryUI.frame and SocialMemoryUI.frame:IsShown() then
            SocialMemoryUI:Refresh(false)
        end
    end)
    if not self._themeListenerAdded and Theme and Theme.RegisterListener then
        self._themeListenerAdded = true
        Theme:RegisterListener(function()
            if SocialMemoryUI.frame and SocialMemoryUI.frame:IsShown() then
                SocialMemoryUI:ApplyTheme()
            end
        end)
    end
end
