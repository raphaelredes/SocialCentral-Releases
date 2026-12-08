local ADDON_NAME, ns = ...
local L = ns.L
local Compat = ns.Compat
local Safe = ns.Safe
local Theme = ns.Theme

local WorldChatBubbles = {}
ns.WorldChatBubbles = WorldChatBubbles

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local BUBBLE_CORNER_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bubble-corner"
local BUBBLE_TAIL_TEX = "Interface\\AddOns\\SocialCentral\\Media\\bubble-tail"
local TOAST_GLOW_TEX = "Interface\\AddOns\\SocialCentral\\Media\\toast-glow"

local FILL_ALPHA = 0.78
local TAIL_W = 10
local TAIL_H = 8
local BUBBLE_PAD_X = 20
local BUBBLE_PAD_Y = 12
local MIN_BUBBLE_W = 30
local MIN_BUBBLE_H = 24
local RECENT_SPEECH_TTL = 12.0
local MAX_RECENT_SPEECH = 32
local BURST_WINDOW_SEC = 0.85
local BURST_STEP_SEC = 0.03
local ACTIVE_STEP_SEC = 0.08

local bubbleStates = setmetatable({}, { __mode = "k" })
local activeStyled = {}
local recentSpeech = {}
local watchFrame = nil
local burstUntil = 0
local scanAccum = 0
local scanSeq = 0
local isBooted = false

local CHAT_EVENT_KIND = {
    CHAT_MSG_SAY = "SAY",
    CHAT_MSG_YELL = "YELL",
    CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "PARTY",
    CHAT_MSG_RAID_LEADER = "PARTY",
    CHAT_MSG_RAID_WARNING = "YELL",
    CHAT_MSG_INSTANCE_CHAT = "PARTY",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "PARTY",
    CHAT_MSG_MONSTER_SAY = "MONSTER",
    CHAT_MSG_MONSTER_YELL = "YELL",
    CHAT_MSG_MONSTER_PARTY = "MONSTER",
}

local function ReadBubbleCVarBool(cvarName)
    if C_CVar and C_CVar.GetCVarBool then
        local ok, val = pcall(C_CVar.GetCVarBool, cvarName)
        if ok then
            return val == true
        end
    elseif GetCVarBool then
        local ok, val = pcall(GetCVarBool, cvarName)
        if ok then
            return val == true
        end
    end
    return true
end

local function IsFeatureEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("chat") then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and s.worldChatBubblesStyled == false then
        return false
    end
    if (not ReadBubbleCVarBool("chatBubbles")) and (not ReadBubbleCVarBool("chatBubblesParty")) then
        return false
    end
    return true
end

local function IsClassColorEnabled()
    local s = ns.db and ns.db.settings
    if not s then
        return true
    end
    return s.worldChatBubblesClassColors ~= false
end

local function CanAccessObj(obj)
    if not obj then
        return false
    end
    if Safe and Safe.CanAccess and not Safe.CanAccess(obj) then
        return false
    end
    if obj.IsForbidden then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if (not okF) or forb ~= false then
            return false
        end
    end
    return true
end

local function SafeIsShown(obj)
    if not CanAccessObj(obj) or not obj.IsShown then
        return false
    end
    local ok, shown = pcall(obj.IsShown, obj)
    if not ok then
        return false
    end
    return (Safe and Safe.Bool and Safe.Bool(shown) == true) or (shown == true)
end

local function NormalizeSpeechKey(raw)
    if Safe and Safe.IsSecret and Safe.IsSecret(raw) then
        return nil
    end
    local s = (Safe and Safe.String) and Safe.String(raw) or nil
    if type(s) ~= "string" or s == "" then
        return nil
    end
    local cleaned = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
    cleaned = Compat and Compat.Trim and Compat.Trim(cleaned) or cleaned:match("^%s*(.-)%s*$")
    if not cleaned or cleaned == "" then
        return nil
    end
    if Compat and Compat.LowerUtf8 then
        return Compat.LowerUtf8(cleaned)
    end
    return string.lower(cleaned)
end

local function PruneRecentSpeech(nowMono)
    local count = 0
    local oldestKey, oldestTs = nil, nil
    for k, rec in pairs(recentSpeech) do
        if (not rec) or (nowMono - (rec.ts or 0)) > RECENT_SPEECH_TTL then
            recentSpeech[k] = nil
        else
            count = count + 1
            if (not oldestTs) or (rec.ts or 0) < oldestTs then
                oldestTs = rec.ts or 0
                oldestKey = k
            end
        end
    end
    while count > MAX_RECENT_SPEECH and oldestKey do
        recentSpeech[oldestKey] = nil
        count = count - 1
        oldestKey, oldestTs = nil, nil
        for k, rec in pairs(recentSpeech) do
            if (not oldestTs) or (rec.ts or 0) < oldestTs then
                oldestTs = rec.ts or 0
                oldestKey = k
            end
        end
    end
end

local function ResolveSpeakerClass(lookupKey, guid, isSelf)
    if isSelf then
        if UnitClass and Safe and Safe.Call then
            local _, cls = Safe.Call(UnitClass, "player")
            if type(cls) == "string" and cls ~= "" then
                return cls
            end
        end
        return nil
    end
    if guid and type(guid) == "string" and guid:sub(1, 7) == "Player-" and GetPlayerInfoByGUID then
        local okCls, _, engCls = pcall(GetPlayerInfoByGUID, guid)
        if okCls and Safe and Safe.String then
            engCls = Safe.String(engCls)
        end
        if type(engCls) == "string" and engCls ~= "" then
            return engCls
        end
    end
    if lookupKey and ns.Store then
        local entry = (guid and ns.Store.socialByGuid and ns.Store.socialByGuid[guid])
            or (ns.Store.socialByLookup and ns.Store.socialByLookup[lookupKey])
            or (ns.Store.socialDirectoryByLookup and ns.Store.socialDirectoryByLookup[lookupKey])
            or (ns.Store.nearby and ns.Store.nearby[lookupKey])
        if entry and type(entry.classFile) == "string" and entry.classFile ~= "" then
            return entry.classFile
        end
    end
    if ns.Group and ns.Group.members and lookupKey and ns.Group.members[lookupKey] then
        local gm = ns.Group.members[lookupKey]
        if gm and type(gm.classFile) == "string" and gm.classFile ~= "" then
            return gm.classFile
        end
    end
    return nil
end

local function RecordChatLineForBubble(eventName, msgRaw, authorRaw, guidRaw)
    if UnitOnTaxi and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitOnTaxi, "player")) == true then
        return
    end
    if not IsFeatureEnabled() then
        return
    end
    local kind = CHAT_EVENT_KIND[eventName]
    if not kind then
        return
    end
    local msg = Safe and Safe.String and Safe.String(msgRaw) or nil
    local key = NormalizeSpeechKey(msg)
    if not key then
        return
    end
    local author = Safe and Safe.String and Safe.String(authorRaw) or nil
    local guid = Safe and Safe.String and Safe.String(guidRaw) or nil
    local parsed = (author and Compat and Compat.ParseCharacterName) and Compat.ParseCharacterName(author) or nil
    local lookupKey = (parsed and parsed.lookupKey) or (author and NormalizeSpeechKey(author)) or nil
    local isSelf = false
    if kind ~= "MONSTER" and eventName ~= "CHAT_MSG_MONSTER_YELL" then
        if parsed and Compat and Compat.IsMe and Compat.IsMe(parsed.displayName, guid) then
            isSelf = true
        elseif author and Compat and Compat.IsMe and Compat.IsMe(author, guid) then
            isSelf = true
        end
    end
    local classFile = nil
    if (eventName ~= "CHAT_MSG_MONSTER_SAY") and (eventName ~= "CHAT_MSG_MONSTER_YELL") and (eventName ~= "CHAT_MSG_MONSTER_PARTY") then
        classFile = ResolveSpeakerClass(lookupKey, guid, isSelf)
    end
    local nowMono = (GetTime and GetTime()) or 0
    PruneRecentSpeech(nowMono)
    recentSpeech[key] = {
        kind = kind,
        isSelf = isSelf,
        classFile = classFile,
        ts = nowMono,
    }
end

local function ClassifyKindFromFontColor(fs)
    if not (fs and fs.GetTextColor) then
        return "SAY"
    end
    local ok, rRaw, gRaw, bRaw = pcall(fs.GetTextColor, fs)
    if not ok then
        return "SAY"
    end
    local r = Safe and Safe.Number and Safe.Number(rRaw)
    local g = Safe and Safe.Number and Safe.Number(gRaw)
    local b = Safe and Safe.Number and Safe.Number(bRaw)
    if not (r and g and b) then
        return "SAY"
    end
    if r > 0.85 and g < 0.45 and b < 0.45 then
        return "YELL"
    elseif b > 0.82 and r < 0.78 and g < 0.78 then
        return "PARTY"
    elseif r > 0.90 and g > 0.90 and b < 0.78 then
        return "MONSTER"
    end
    return "SAY"
end

local function ScanRegionVarargs(state, ...)
    local n = select("#", ...)
    for i = 1, n do
        local reg = select(i, ...)
        if CanAccessObj(reg) and reg.IsObjectType then
            local okT, isTex = pcall(reg.IsObjectType, reg, "Texture")
            if okT and isTex and (not state.ownedSet[reg]) and (not state.nativeSet[reg]) then
                local okA, rawA = pcall(reg.GetAlpha, reg)
                local origA = (okA and Safe and Safe.Number and Safe.Number(rawA)) or 1.0
                state.nativeSet[reg] = true
                state.nativeTextures[#state.nativeTextures + 1] = {
                    tex = reg,
                    origAlpha = origA,
                }
            end
        end
    end
end

local function ScanContainerHelper(container, state)
    ScanRegionVarargs(state, container:GetRegions())
end

local function ScanKidsVarargs(state, ...)
    local nk = select("#", ...)
    for k = 1, nk do
        local sub = select(k, ...)
        if sub and sub ~= state.child and CanAccessObj(sub) and sub.GetRegions then
            pcall(ScanContainerHelper, sub, state)
        end
    end
end

local function ScanContainerChildrenHelper(container, state)
    ScanKidsVarargs(state, container:GetChildren())
end

local function CollectTexturesFromContainer(container, state, depth)
    if not (CanAccessObj(container) and container.GetRegions) then
        return
    end
    pcall(ScanContainerHelper, container, state)
    if (depth or 0) < 2 and container.GetChildren then
        pcall(ScanContainerChildrenHelper, container, state)
    end
end

local function GetChildNineSlice(child)
    return child and child.NineSlice or nil
end

local function GetChildString(child)
    return child and child.String or nil
end

local function GetChildTail(child)
    return child and child.Tail or nil
end

local function CheckBackdropEdgeFields(child, tex)
    return tex == child.Center
        or tex == child.TopLeftCorner or tex == child.TopRightCorner
        or tex == child.BottomLeftCorner or tex == child.BottomRightCorner
        or tex == child.TopEdge or tex == child.BottomEdge
        or tex == child.LeftEdge or tex == child.RightEdge
end

local function IsBackdropEdgeOrCorner(child, tex)
    if not (child and tex) then
        return false
    end
    local ok, isEdge = pcall(CheckBackdropEdgeFields, child, tex)
    return ok and isEdge == true
end

local function FindNativeTailTexture(state)
    if state.nativeTailTex and CanAccessObj(state.nativeTailTex) then
        return state.nativeTailTex
    end
    local okT, tailObj = pcall(GetChildTail, state.child)
    if okT and CanAccessObj(tailObj) and tailObj.IsObjectType then
        local okObj, isTex = pcall(tailObj.IsObjectType, tailObj, "Texture")
        if okObj and isTex then
            state.nativeTailTex = tailObj
            return tailObj
        end
    end
    for i = 1, #state.nativeTextures do
        local rec = state.nativeTextures[i]
        local tex = rec and rec.tex
        if CanAccessObj(tex) and (not IsBackdropEdgeOrCorner(state.child, tex)) then
            if tex.GetTexture then
                local okP, rawP = pcall(tex.GetTexture, tex)
                local pStr = okP and Safe and Safe.String and Safe.String(rawP) or nil
                if pStr and string.find(string.lower(pStr), "tail", 1, true) then
                    state.nativeTailTex = tex
                    return tex
                end
            end
            if tex.GetAtlas then
                local okAt, rawAt = pcall(tex.GetAtlas, tex)
                local aStr = okAt and Safe and Safe.String and Safe.String(rawAt) or nil
                if aStr and string.find(string.lower(aStr), "tail", 1, true) then
                    state.nativeTailTex = tex
                    return tex
                end
            end
        end
    end
    if CanAccessObj(state.child) and state.child.GetBottom and state.child.GetHeight then
        local okCb, cbRaw = pcall(state.child.GetBottom, state.child)
        local okCh, chRaw = pcall(state.child.GetHeight, state.child)
        local childBottom = okCb and Safe and Safe.Number and Safe.Number(cbRaw)
        local childH = okCh and Safe and Safe.Number and Safe.Number(chRaw)
        if childBottom and childH and childH > 16 then
            for i = 1, #state.nativeTextures do
                local rec = state.nativeTextures[i]
                local tex = rec and rec.tex
                if CanAccessObj(tex) and (not IsBackdropEdgeOrCorner(state.child, tex)) and tex.GetWidth and tex.GetHeight and tex.GetBottom then
                    local okTw, twRaw = pcall(tex.GetWidth, tex)
                    local okTh, thRaw = pcall(tex.GetHeight, tex)
                    local okTb, tbRaw = pcall(tex.GetBottom, tex)
                    local tw = okTw and Safe and Safe.Number and Safe.Number(twRaw) or 0
                    local th = okTh and Safe and Safe.Number and Safe.Number(thRaw) or 0
                    local tb = okTb and Safe and Safe.Number and Safe.Number(tbRaw)
                    if tw >= 4 and tw <= 40 and th >= 4 and th <= 36 and th < (childH * 0.6) and tb and tb < (childBottom - 2) then
                        state.nativeTailTex = tex
                        return tex
                    end
                end
            end
        end
    end
    return nil
end

local function MuteNativeTextures(state)
    CollectTexturesFromContainer(state.outer, state, 1)
    CollectTexturesFromContainer(state.child, state, 1)
    local okNs, nsFrame = pcall(GetChildNineSlice, state.child)
    if okNs and nsFrame then
        CollectTexturesFromContainer(nsFrame, state, 2)
    end
    if state.fs and CanAccessObj(state.fs) and state.fs.GetDrawLayer and state.fs.SetDrawLayer then
        local okDl, dl, subL = pcall(state.fs.GetDrawLayer, state.fs)
        if okDl and dl == "BACKGROUND" then
            if not state.origFsLayer then
                state.origFsLayer = dl
                state.origFsSub = (Safe and Safe.Number and Safe.Number(subL)) or 0
            end
            pcall(state.fs.SetDrawLayer, state.fs, "OVERLAY", 2)
        end
    end
    for i = 1, #state.nativeTextures do
        local rec = state.nativeTextures[i]
        if rec and CanAccessObj(rec.tex) and rec.tex.SetAlpha then
            pcall(rec.tex.SetAlpha, rec.tex, 0)
        end
    end
end

local function RestoreNativeTextures(state)
    if not state then
        return
    end
    if state.origFsLayer and state.fs and CanAccessObj(state.fs) and state.fs.SetDrawLayer then
        pcall(state.fs.SetDrawLayer, state.fs, state.origFsLayer, state.origFsSub or 0)
        state.origFsLayer = nil
        state.origFsSub = nil
    end
    for i = 1, #state.nativeTextures do
        local rec = state.nativeTextures[i]
        if rec and CanAccessObj(rec.tex) and rec.tex.SetAlpha then
            pcall(rec.tex.SetAlpha, rec.tex, rec.origAlpha or 1.0)
        end
    end
    for i = 1, #state.ownedList do
        local tex = state.ownedList[i]
        if tex and tex.Hide then
            pcall(tex.Hide, tex)
        end
    end
    state.chromeShown = false
    state.lastSig = nil
end

local function MakeOwnedTexture(child, state, subLevel, texPath)
    local tex = child:CreateTexture(nil, "BACKGROUND", nil, subLevel)
    if texPath then
        tex:SetTexture(texPath)
    end
    state.ownedSet[tex] = true
    state.ownedList[#state.ownedList + 1] = tex
    return tex
end

local function CreateWorldBubbleState(outer, child, fs)
    local state = {
        outer = outer,
        child = child,
        fs = fs,
        nativeTextures = {},
        nativeSet = {},
        ownedList = {},
        ownedSet = {},
        chromeShown = false,
        lastSig = nil,
    }
    -- Virtual bounding box matching SC Chat bubble sizing cleanly around fs
    state.anchorBox = MakeOwnedTexture(child, state, -8, WHITE8X8)
    state.anchorBox:SetVertexColor(0, 0, 0, 0)

    state.topFill = MakeOwnedTexture(child, state, -6, WHITE8X8)
    state.botFill = MakeOwnedTexture(child, state, -6, WHITE8X8)
    state.midFill = MakeOwnedTexture(child, state, -6, WHITE8X8)
    state.tailFill = MakeOwnedTexture(child, state, -6, BUBBLE_TAIL_TEX)
    state.tailFill:SetTexCoord(1.0, 0.14, 0.13, 1.0)

    state.tlFill = MakeOwnedTexture(child, state, -6, BUBBLE_CORNER_TEX)
    state.tlFill:SetTexCoord(0, 1, 0, 1)
    state.trFill = MakeOwnedTexture(child, state, -6, BUBBLE_CORNER_TEX)
    state.trFill:SetTexCoord(1, 0, 0, 1)
    state.blFill = MakeOwnedTexture(child, state, -6, BUBBLE_CORNER_TEX)
    state.blFill:SetTexCoord(0, 1, 1, 0)
    state.brFill = MakeOwnedTexture(child, state, -6, BUBBLE_CORNER_TEX)
    state.brFill:SetTexCoord(1, 0, 1, 0)

    state.sheenStrip = MakeOwnedTexture(child, state, -5, WHITE8X8)

    state.fillList = {
        state.topFill, state.botFill, state.midFill,
        state.tlFill, state.trFill, state.blFill, state.brFill,
        state.tailFill,
    }

    return state
end

local function ResolveBubbleMeta(state)
    local kind = ClassifyKindFromFontColor(state.fs)
    local isSelf = false
    local classFile = nil
    if state.fs and CanAccessObj(state.fs) and state.fs.GetText then
        local okTxt, rawTxt = pcall(state.fs.GetText, state.fs)
        local txt = okTxt and Safe and Safe.String and Safe.String(rawTxt) or nil
        local key = NormalizeSpeechKey(txt)
        if key and recentSpeech[key] then
            local rec = recentSpeech[key]
            local nowMono = (GetTime and GetTime()) or 0
            if (nowMono - (rec.ts or 0)) <= RECENT_SPEECH_TTL then
                kind = rec.kind or kind
                isSelf = rec.isSelf == true
                classFile = rec.classFile
            end
        end
    end
    return kind, isSelf, classFile
end

local function ComputeCompactBubbleGeometry(state, rawW, rawH)
    local maxW = math.max(MIN_BUBBLE_W, math.floor(rawW + 0.5) - 4)
    local maxH = math.max(MIN_BUBBLE_H, math.floor(rawH + 0.5) - 4)
    local fs = state.fs
    if not (fs and CanAccessObj(fs)) then
        return maxW, maxH, "CENTER", false
    end

    local okSw, rawSw = pcall(fs.GetStringWidth, fs)
    local okSh, rawSh = pcall(fs.GetStringHeight, fs)
    local okFw, rawFw = pcall(fs.GetWidth, fs)
    local strW = okSw and Safe and Safe.Number and Safe.Number(rawSw) or 0
    local strH = okSh and Safe and Safe.Number and Safe.Number(rawSh) or 0
    local fsW = okFw and Safe and Safe.Number and Safe.Number(rawFw) or 0

    if strW <= 0 or strH <= 0 then
        return maxW, maxH, "CENTER", false
    end

    local textW = (fsW > 0) and math.min(strW, fsW) or strW
    local bw = math.max(MIN_BUBBLE_W, math.min(maxW, math.ceil(textW) + BUBBLE_PAD_X))
    local bh = math.max(MIN_BUBBLE_H, math.min(maxH, math.ceil(strH) + BUBBLE_PAD_Y))

    local alignKey = "CENTER"
    if fs.GetJustifyH then
        local okJ, jRaw = pcall(fs.GetJustifyH, fs)
        local jStr = okJ and Safe and Safe.String and Safe.String(jRaw) or nil
        if jStr == "LEFT" and fsW > 0 and bw < (fsW + 12) then
            alignKey = "LEFT"
        end
    end

    return bw, bh, alignKey, true
end

local function LayoutAndColorState(state, rawW, rawH)
    local child = state.child
    local fs = state.fs
    local bw, bh, alignKey, anchorToFs = ComputeCompactBubbleGeometry(state, rawW, rawH)
    local r = math.max(5, math.min(10, math.floor(bh * 0.42), math.floor(bw * 0.28)))

    local kind, isSelf, classFile = ResolveBubbleMeta(state)
    local useClass = IsClassColorEnabled()
    local pal = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    local palKey = (pal and pal.key) or "dark"
    local fr, fg, fb, sr, sg, sb, baseSheenA
    if Theme and Theme.GetBubbleStyleSpec then
        fr, fg, fb, sr, sg, sb, baseSheenA = Theme:GetBubbleStyleSpec({
            palette = pal,
            isSelf = isSelf,
            kind = kind,
            classFile = classFile,
            useClassColors = useClass,
        })
    else
        fr, fg, fb = 0.120, 0.128, 0.156
        sr, sg, sb = 0.30, 0.33, 0.40
        baseSheenA = 0.14
    end

    local midH = math.max(0, bh - (r * 2))
    local flatBottomSpan = math.max(0, bw - (r * 2))
    local showTail = false
    local tailTipOffset = 0
    local tailW = math.min(TAIL_W, flatBottomSpan)
    local nativeTail = (flatBottomSpan >= 8) and FindNativeTailTexture(state) or nil
    if nativeTail and SafeIsShown(nativeTail) and nativeTail.GetCenter then
        local okTc, txRaw = pcall(nativeTail.GetCenter, nativeTail)
        local tx = okTc and Safe and Safe.Number and Safe.Number(txRaw) or nil
        local boxCenterX = nil
        if anchorToFs and fs and CanAccessObj(fs) then
            if alignKey == "LEFT" and fs.GetLeft then
                local okFl, flRaw = pcall(fs.GetLeft, fs)
                local fsLeft = okFl and Safe and Safe.Number and Safe.Number(flRaw) or nil
                if fsLeft then
                    boxCenterX = fsLeft - math.floor(BUBBLE_PAD_X * 0.5) + (bw * 0.5)
                end
            elseif fs.GetCenter then
                local okFc, fcRaw = pcall(fs.GetCenter, fs)
                boxCenterX = okFc and Safe and Safe.Number and Safe.Number(fcRaw) or nil
            end
        elseif child and CanAccessObj(child) and child.GetCenter then
            local okCc, ccRaw = pcall(child.GetCenter, child)
            boxCenterX = okCc and Safe and Safe.Number and Safe.Number(ccRaw) or nil
        end
        if tx and boxCenterX then
            local dx = (tx - boxCenterX) + 16
            if math.abs(dx) <= (flatBottomSpan * 0.5 + 8) then
                showTail = true
                tailTipOffset = math.max(-(flatBottomSpan * 0.5), math.min(flatBottomSpan * 0.5, dx))
            end
        end
    end
    local tailSig = showTail and (tostring(math.floor(tailTipOffset * 0.5 + 0.5) * 2) .. (tailTipOffset > 0 and "R" or "L")) or "notail"

    local sig = tostring(bw) .. "x" .. tostring(bh) .. ":" .. tostring(r) .. ":" .. alignKey
        .. ":" .. (anchorToFs and "f1" or "f0") .. ":" .. palKey .. ":" .. (isSelf and "1" or "0")
        .. ":" .. tostring(classFile or "") .. ":" .. (useClass and "c1" or "c0") .. ":" .. tailSig
    if state.chromeShown and state.lastSig == sig then
        return
    end
    state.lastSig = sig

    state.anchorBox:ClearAllPoints()
    state.anchorBox:SetSize(bw, bh)
    if anchorToFs and fs and CanAccessObj(fs) then
        if alignKey == "LEFT" then
            state.anchorBox:SetPoint("LEFT", fs, "LEFT", -math.floor(BUBBLE_PAD_X * 0.5), 0)
        else
            state.anchorBox:SetPoint("CENTER", fs, "CENTER", 0, 0)
        end
    else
        state.anchorBox:SetPoint("CENTER", child, "CENTER", 0, 0)
    end
    state.anchorBox:Show()

    local box = state.anchorBox

    state.tlFill:ClearAllPoints()
    state.tlFill:SetSize(r, r)
    state.tlFill:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)

    state.trFill:ClearAllPoints()
    state.trFill:SetSize(r, r)
    state.trFill:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)

    state.blFill:ClearAllPoints()
    state.blFill:SetSize(r, r)
    state.blFill:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)

    state.brFill:ClearAllPoints()
    state.brFill:SetSize(r, r)
    state.brFill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)

    state.topFill:ClearAllPoints()
    state.topFill:SetPoint("TOPLEFT", box, "TOPLEFT", r, 0)
    state.topFill:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", -r, -r)

    state.botFill:ClearAllPoints()
    state.botFill:SetPoint("TOPLEFT", box, "BOTTOMLEFT", r, r)
    state.botFill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -r, 0)

    state.midFill:ClearAllPoints()
    if midH >= 1 then
        state.midFill:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -r)
        state.midFill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, r)
        state.midFill:Show()
    else
        state.midFill:Hide()
    end

    state.sheenStrip:ClearAllPoints()
    state.sheenStrip:SetPoint("TOPLEFT", box, "TOPLEFT", r + 1, -1)
    state.sheenStrip:SetPoint("TOPRIGHT", box, "TOPRIGHT", -(r + 1), -1)
    state.sheenStrip:SetHeight(1)
    state.sheenStrip:Show()

    state.tailFill:ClearAllPoints()
    if showTail and tailW >= 6 then
        state.tailFill:SetSize(tailW, TAIL_H)
        if tailTipOffset > 0 then
            state.tailFill:SetTexCoord(0.14, 1.0, 0.13, 1.0)
            local edgeOff = math.max(-(flatBottomSpan * 0.5) + tailW, math.min(flatBottomSpan * 0.5, math.floor(tailTipOffset + 1 + 0.5)))
            state.tailFill:SetPoint("TOPRIGHT", box, "BOTTOM", edgeOff, 0)
        else
            state.tailFill:SetTexCoord(1.0, 0.14, 0.13, 1.0)
            local edgeOff = math.max(-(flatBottomSpan * 0.5), math.min(flatBottomSpan * 0.5 - tailW, math.floor(tailTipOffset - 1 + 0.5)))
            state.tailFill:SetPoint("TOPLEFT", box, "BOTTOM", edgeOff, 0)
        end
        state.tailFill:Show()
    else
        state.tailFill:Hide()
    end

    for i = 1, #state.fillList do
        state.fillList[i]:SetVertexColor(fr, fg, fb, FILL_ALPHA)
    end
    state.sheenStrip:SetVertexColor(sr, sg, sb, (baseSheenA or 0.14) * 0.85)

    state.tlFill:Show()
    state.trFill:Show()
    state.blFill:Show()
    state.brFill:Show()
    state.topFill:Show()
    state.botFill:Show()
    state.chromeShown = true
end

local function SyncOneBubble(outer)
    if not CanAccessObj(outer) then
        return false
    end
    if not SafeIsShown(outer) then
        local existing = bubbleStates[outer]
        if existing and existing.chromeShown then
            RestoreNativeTextures(existing)
        end
        activeStyled[outer] = nil
        return false
    end
    local okCh, child = pcall(outer.GetChildren, outer)
    if (not okCh) or (not CanAccessObj(child)) or (not SafeIsShown(child)) then
        local existing = bubbleStates[outer]
        if existing and existing.chromeShown then
            RestoreNativeTextures(existing)
        end
        activeStyled[outer] = nil
        return false
    end
    local okFs, fs = pcall(GetChildString, child)
    if (not okFs) or (not CanAccessObj(fs)) then
        return false
    end
    local okW, rawW = pcall(child.GetWidth, child)
    local okH, rawH = pcall(child.GetHeight, child)
    local w = okW and Safe and Safe.Number and Safe.Number(rawW) or 0
    local h = okH and Safe and Safe.Number and Safe.Number(rawH) or 0
    if w < 16 or h < 14 then
        return false
    end

    local state = bubbleStates[outer]
    if state and state.child ~= child then
        RestoreNativeTextures(state)
        state = nil
    end
    if not state then
        state = CreateWorldBubbleState(outer, child, fs)
        bubbleStates[outer] = state
    else
        state.fs = fs
    end

    MuteNativeTextures(state)
    LayoutAndColorState(state, w, h)
    state.seenSeq = scanSeq
    activeStyled[outer] = state
    return true
end

local function RestoreAllBubbles()
    for outer, state in pairs(activeStyled) do
        if CanAccessObj(outer) then
            RestoreNativeTextures(state)
        end
        activeStyled[outer] = nil
    end
end

function WorldChatBubbles:MarkPromptAnswered()
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("worldBubblesPromptAnswered", true)
    elseif ns.db and ns.db.settings then
        ns.db.settings.worldBubblesPromptAnswered = true
    end
    if Theme and Theme.DismissNpcGuideSilently then
        Theme:DismissNpcGuideSilently("world_bubbles_prompt")
    end
end

function WorldChatBubbles:MaybeShowFirstBubblePrompt()
    if (not IsFeatureEnabled()) or (Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll()) then
        return
    end
    local s = ns.db and ns.db.settings
    if not s or s.worldChatBubblesStyled == false then
        return
    end
    local answered = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("worldBubblesPromptAnswered"))
        or (s.worldBubblesPromptAnswered == true)
    if answered or not (Theme and Theme.QueueNpcIntervention) then
        return
    end
    if self._promptQueuedThisSession then
        return
    end
    self._promptQueuedThisSession = true
    local function ResolveActiveBubbleTarget()
        for outer in pairs(activeStyled) do
            if SafeIsShown(outer) then
                return outer
            end
        end
        return nil
    end
    local decided = false
    Theme:QueueNpcIntervention({
        key = "world_bubbles_prompt",
        title = L["Overhead Chat Bubbles"],
        skipLabel = L["Use Game Default"],
        midActionLabel = L["Neutral Colors"],
        doneLabel = L["Keep Class Colors"],
        showSkipOnLast = true,
        defaultTarget = ResolveActiveBubbleTarget,
        isStillValid = function()
            local curS = ns.db and ns.db.settings
            local done = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("worldBubblesPromptAnswered"))
                or (curS and curS.worldBubblesPromptAnswered == true)
            return IsFeatureEnabled()
                and not (Theme and Theme.IsTutorialsDismissedAll and Theme:IsTutorialsDismissedAll())
                and (not done)
                and (not curS or curS.worldChatBubblesStyled ~= false)
        end,
        isAnchorVisible = function()
            return true
        end,
        steps = {
            {
                title = L["Overhead Chat Bubbles"],
                tag = "|cff6b3b09" .. L["Chat Bubble Design"] .. "|r",
                text = L["SocialCentral styled overhead speech bubbles to match your chat theme and highlight speaker class colors.\n|cff5c4a35Change anytime in Settings -> General & Tools.|r"],
                target = ResolveActiveBubbleTarget,
            },
        },
        detailSteps = {
            {
                title = L["Theme Sync & Class Highlights"],
                tag = "|cff1d4ed8" .. L["Chat Bubble Design"] .. "|r",
                text = L["Replaces default gray speech boxes with smooth borderless bubbles matching your active SocialCentral Theme (Blizzard, Classic Gold, or Modern), lightly translucent with speaker class color accents."],
                target = ResolveActiveBubbleTarget,
            },
            {
                title = L["Dungeon, Raid & PvP Safety"],
                tag = "|cff15803d" .. L["Where It Applies"] .. "|r",
                text = L["Works in cities and the open world. Inside Dungeons, Raids, and Battlegrounds, WoW protects overhead bubbles from addon edits, so official game bubbles appear automatically there with zero taint or errors."],
                target = ResolveActiveBubbleTarget,
            },
        },
        onSkip = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.worldChatBubblesStyled = false
            end
            WorldChatBubbles:MarkPromptAnswered()
            WorldChatBubbles:RefreshAll(true)
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onMidAction = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.worldChatBubblesStyled = true
                curS.worldChatBubblesClassColors = false
            end
            WorldChatBubbles:MarkPromptAnswered()
            WorldChatBubbles:RefreshAll(true)
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onComplete = function()
            decided = true
            local curS = ns.db and ns.db.settings
            if curS then
                curS.worldChatBubblesStyled = true
                curS.worldChatBubblesClassColors = true
            end
            WorldChatBubbles:MarkPromptAnswered()
            WorldChatBubbles:RefreshAll(true)
            ns:Emit("SETTINGS_UPDATED")
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
        onClose = function()
            if not decided then
                WorldChatBubbles:MarkPromptAnswered()
            end
        end,
    })
end

local function ScanActiveChatBubbles()
    if (not IsFeatureEnabled()) or (UnitOnTaxi and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitOnTaxi, "player")) == true) then
        RestoreAllBubbles()
        return
    end
    if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then
        return
    end
    local okList, list = pcall(C_ChatBubbles.GetAllChatBubbles)
    if (not okList) or type(list) ~= "table" then
        return
    end
    scanSeq = scanSeq + 1
    local styledAny = false
    for _, outer in ipairs(list) do
        if SyncOneBubble(outer) then
            styledAny = true
        end
    end
    if styledAny then
        WorldChatBubbles:MaybeShowFirstBubblePrompt()
    end
    for outer, state in pairs(activeStyled) do
        if (not state) or state.seenSeq ~= scanSeq then
            if CanAccessObj(outer) then
                RestoreNativeTextures(state)
            end
            activeStyled[outer] = nil
        end
    end
end

local function OnWatcherUpdate(self, elapsed)
    scanAccum = scanAccum + (elapsed or 0)
    local nowMono = (GetTime and GetTime()) or 0
    local inBurst = nowMono < burstUntil
    local step = inBurst and BURST_STEP_SEC or ACTIVE_STEP_SEC
    if scanAccum < step then
        return
    end
    scanAccum = 0
    ScanActiveChatBubbles()
    if (not inBurst) and next(activeStyled) == nil then
        self:SetScript("OnUpdate", nil)
    end
end

local function EnsureWatcherOnUpdate()
    if not watchFrame then
        return
    end
    if watchFrame:GetScript("OnUpdate") then
        return
    end
    scanAccum = 0
    watchFrame:SetScript("OnUpdate", OnWatcherUpdate)
end

local function TriggerBurstScan(duration)
    if (not IsFeatureEnabled()) or (UnitOnTaxi and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitOnTaxi, "player")) == true) then
        return
    end
    local nowMono = (GetTime and GetTime()) or 0
    local targetUntil = nowMono + (tonumber(duration) or BURST_WINDOW_SEC)
    if targetUntil > burstUntil then
        burstUntil = targetUntil
    end
    ScanActiveChatBubbles()
    EnsureWatcherOnUpdate()
end

function WorldChatBubbles:IsMonsterFleeEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("chat") then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and s.moduleChatEnabled == false then
        return false
    end
    return (not s) or s.monsterFleeBubble ~= false
end

function WorldChatBubbles:IsMonsterFleeFloatingTextEnabled()
    if not self:IsMonsterFleeEnabled() then
        return false
    end
    local s = ns.db and ns.db.settings
    return (not s) or s.monsterFleeFloatingText ~= false
end

local FLEE_BADGE_HOLD_SEC = 3.8
local FLEE_FLOAT_DURATION = 1.85
local FLEE_FLOAT_COOLDOWN = 1.5
local FLEE_FLOAT_RISE_Y = 70
local fleePlateByUnit = {}
local fleeFloatLastAt = {}

local function CanAccessNamePlate(plate)
    if (not plate) or type(plate) ~= "table" then
        return false
    end
    if Safe and Safe.IsSecret and Safe.IsSecret(plate) then
        return false
    end
    if plate.IsForbidden then
        local okF, forb = pcall(plate.IsForbidden, plate)
        if (not okF) or forb ~= false then
            return false
        end
    end
    return true
end

local function SafePlateIsShown(plate)
    if (not CanAccessNamePlate(plate)) or (not plate.IsShown) then
        return false
    end
    local ok, shown = pcall(plate.IsShown, plate)
    if not ok then
        return false
    end
    if Safe and Safe.IsSecret and Safe.IsSecret(shown) then
        return false
    end
    return shown == true
end

local function IsPlateAnchorSafe(plate)
    if not CanAccessNamePlate(plate) then
        return false
    end
    if plate.IsAnchoringRestricted then
        local okR, restricted = pcall(plate.IsAnchoringRestricted, plate)
        if (not okR) or restricted then
            return false
        end
    end
    return true
end

local function StripFleeArticle(lowName)
    if type(lowName) ~= "string" or lowName == "" then
        return nil
    end
    local s = lowName:gsub("^[¡!\"'%s]+", ""):gsub("[!%.%,%s]+$", "")
    s = s:gsub("^o%s+", ""):gsub("^a%s+", ""):gsub("^os%s+", ""):gsub("^as%s+", "")
    s = s:gsub("^um%s+", ""):gsub("^uma%s+", ""):gsub("^the%s+", "")
    s = s:gsub("^el%s+", ""):gsub("^la%s+", ""):gsub("^los%s+", ""):gsub("^las%s+", "")
    return (s ~= "") and s or nil
end

local function GetPlateUnitTokenSafe(plate)
    if not CanAccessNamePlate(plate) then
        return nil
    end
    local tok = Safe and Safe.String and Safe.String(plate.namePlateUnitToken) or nil
    if (not tok) and plate.UnitFrame then
        local uf = plate.UnitFrame
        if type(uf) == "table" and (not (Safe and Safe.IsSecret and Safe.IsSecret(uf))) then
            local okU, uRaw = pcall(function() return uf.unit end)
            if okU then
                tok = Safe and Safe.String and Safe.String(uRaw) or nil
            end
        end
    end
    return tok
end

local function GetSafePlateForUnit(unit)
    if (not unit) or (not C_NamePlate) then
        return nil
    end
    local cached = fleePlateByUnit[unit]
    if cached and IsPlateAnchorSafe(cached) and SafePlateIsShown(cached) then
        return cached
    end
    if C_NamePlate.GetNamePlateForUnit then
        local okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unit, false)
        if (not okP) or (not pl) then
            okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unit)
        end
        if okP and IsPlateAnchorSafe(pl) and SafePlateIsShown(pl) then
            fleePlateByUnit[unit] = pl
            return pl
        end
    end
    if C_NamePlate.GetNamePlates and UnitIsUnit then
        local okList, plates = pcall(C_NamePlate.GetNamePlates, false)
        if (not okList) or (type(plates) ~= "table") then
            okList, plates = pcall(C_NamePlate.GetNamePlates)
        end
        if okList and type(plates) == "table" then
            for i = 1, #plates do
                local pl = plates[i]
                if IsPlateAnchorSafe(pl) and SafePlateIsShown(pl) then
                    local tok = GetPlateUnitTokenSafe(pl)
                    if tok and (tok == unit or (Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsUnit, tok, unit)) == true)) then
                        fleePlateByUnit[unit] = pl
                        return pl
                    end
                end
            end
        end
    end
    return nil
end

local function CreateFleeBubbleFrame(parentFrame)
    local isPlateChild = (parentFrame ~= nil and parentFrame ~= UIParent)
    local f = CreateFrame("Frame", nil, parentFrame or UIParent)
    if isPlateChild then
        local pLvl = (parentFrame.GetFrameLevel and parentFrame:GetFrameLevel()) or 1
        f:SetFrameLevel(math.min(9500, math.max(180, pLvl + 65)))
    else
        f:SetFrameStrata("MEDIUM")
        f:SetFrameLevel(140)
        f:SetClampedToScreen(true)
    end
    f:EnableMouse(false)
    f:Hide()

    local function MakeTex(subLevel, path)
        local t = f:CreateTexture(nil, "BACKGROUND", nil, subLevel)
        if path then
            t:SetTexture(path)
        end
        return t
    end

    f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    f.glow:SetTexture(TOAST_GLOW_TEX)
    f.glow:SetBlendMode("ADD")
    f.glow:SetVertexColor(1.0, 0.36, 0.12, 0.45)

    f.topFill = MakeTex(-6, WHITE8X8)
    f.botFill = MakeTex(-6, WHITE8X8)
    f.midFill = MakeTex(-6, WHITE8X8)
    f.tlFill = MakeTex(-6, BUBBLE_CORNER_TEX)
    f.tlFill:SetTexCoord(0, 1, 0, 1)
    f.trFill = MakeTex(-6, BUBBLE_CORNER_TEX)
    f.trFill:SetTexCoord(1, 0, 0, 1)
    f.blFill = MakeTex(-6, BUBBLE_CORNER_TEX)
    f.blFill:SetTexCoord(0, 1, 1, 0)
    f.brFill = MakeTex(-6, BUBBLE_CORNER_TEX)
    f.brFill:SetTexCoord(1, 0, 1, 0)
    f.sheenStrip = MakeTex(-5, WHITE8X8)
    f.rimBot = MakeTex(-5, WHITE8X8)
    f.fillList = {
        f.topFill, f.botFill, f.midFill,
        f.tlFill, f.trFill, f.blFill, f.brFill,
    }

    f.ico = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.ico:SetSize(14, 14)
    f.ico:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    f.ico:SetPoint("LEFT", f, "LEFT", 7, 0)

    local fontObj = (Theme and Theme.GetFontObject and Theme:GetFontObject("highlight")) or "GameFontHighlightSmall"
    f.txt = f:CreateFontString(nil, "OVERLAY", fontObj)
    f.txt:SetJustifyH("LEFT")
    f.txt:SetWordWrap(false)
    f.txt:SetPoint("LEFT", f.ico, "RIGHT", 4, 0)
    f.txt:SetTextColor(1.0, 0.85, 0.28, 1.0)
    f.txt:SetShadowColor(0.0, 0.0, 0.0, 0.95)
    f.txt:SetShadowOffset(1, -1)
    if Theme and Theme.GetAddonChatFontSpec then
        local fPath, fSize = Theme:GetAddonChatFontSpec()
        if fPath and fSize then
            f.txt:SetFont(fPath, math.max(12, math.min(16, fSize)), "OUTLINE")
        end
    end
    return f
end

local function LayoutAndThemeFleeFrame(f, msgText)
    if Theme and Theme.GetAddonChatFontSpec and f.txt and f.txt.SetFont then
        local fPath, fSize = Theme:GetAddonChatFontSpec()
        if fPath and fSize then
            f.txt:SetFont(fPath, math.max(12, math.min(16, fSize)), "OUTLINE")
        end
    end
    f.txt:SetText(msgText or "")
    f.txt:SetWidth(0)
    local rawStrW = (f.txt.GetUnboundedStringWidth and f.txt:GetUnboundedStringWidth()) or f.txt:GetStringWidth() or 68
    local textH = math.max(13, math.ceil(f.txt:GetStringHeight() or 13))
    local bw = math.min(200, math.max(84, math.ceil(rawStrW) + 33))
    local bh = math.max(22, textH + 8)
    local r = math.max(5, math.min(7, math.floor(bh * 0.34)))
    local midH = math.max(0, bh - (r * 2))

    f:SetSize(bw, bh)
    f.glow:ClearAllPoints()
    f.glow:SetPoint("TOPLEFT", f, "TOPLEFT", -10, 7)
    f.glow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 10, -7)

    f.tlFill:ClearAllPoints(); f.tlFill:SetSize(r, r); f.tlFill:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.trFill:ClearAllPoints(); f.trFill:SetSize(r, r); f.trFill:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.blFill:ClearAllPoints(); f.blFill:SetSize(r, r); f.blFill:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    f.brFill:ClearAllPoints(); f.brFill:SetSize(r, r); f.brFill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)

    f.topFill:ClearAllPoints()
    f.topFill:SetPoint("TOPLEFT", f, "TOPLEFT", r, 0)
    f.topFill:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -r, -r)

    f.botFill:ClearAllPoints()
    f.botFill:SetPoint("TOPLEFT", f, "BOTTOMLEFT", r, r)
    f.botFill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -r, 0)

    f.midFill:ClearAllPoints()
    if midH >= 1 then
        f.midFill:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -r)
        f.midFill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, r)
        f.midFill:Show()
    else
        f.midFill:Hide()
    end

    f.sheenStrip:ClearAllPoints()
    f.sheenStrip:SetPoint("TOPLEFT", f, "TOPLEFT", r, -1)
    f.sheenStrip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -r, -1)
    f.sheenStrip:SetHeight(2)

    f.rimBot:ClearAllPoints()
    f.rimBot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", r, 1)
    f.rimBot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -r, 1)
    f.rimBot:SetHeight(1)

    local pal = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    local pKey = (pal and pal.key) or "dark"
    local fr, fg, fb = 0.145, 0.032, 0.038
    if pKey == "blizzard" then
        fr, fg, fb = 0.175, 0.052, 0.038
    elseif pKey == "native" then
        fr, fg, fb = 0.155, 0.030, 0.048
    end
    for i = 1, #f.fillList do
        f.fillList[i]:SetVertexColor(fr, fg, fb, 0.94)
    end
    f.sheenStrip:SetVertexColor(1.0, 0.48, 0.14, 0.92)
    f.rimBot:SetVertexColor(0.92, 0.22, 0.16, 0.72)
end

local function EnsurePlateFleeBubble(plate)
    WorldChatBubbles._plateFlees = WorldChatBubbles._plateFlees or setmetatable({}, { __mode = "k" })
    local f = WorldChatBubbles._plateFlees[plate]
    if not f then
        f = CreateFleeBubbleFrame(plate)
        WorldChatBubbles._plateFlees[plate] = f
    else
        local pLvl = (plate.GetFrameLevel and plate:GetFrameLevel()) or 1
        local wantLvl = math.min(9500, math.max(180, pLvl + 65))
        if f.GetFrameLevel and f:GetFrameLevel() < wantLvl then
            f:SetFrameLevel(wantLvl)
        end
    end
    return f
end

local function EvaluateFleeUnitCandidate(unit, npcLow, npcShortLow, guid, wantIsTarget)
    if not unit or not UnitExists then
        return nil, nil, -1
    end
    local exists = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitExists, unit))
    if not exists then
        return nil, nil, -1
    end
    local isDead = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsDead, unit))
    if isDead then
        return nil, nil, -1
    end
    local isFriend = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsFriend, "player", unit))
    local canAtk = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitCanAttack, "player", unit))
    if isFriend and not canAtk then
        return nil, nil, -1
    end

    local uGuid = Safe and Safe.String and Safe.String(Safe.Call(UnitGUID, unit))
    local uName = Safe and Safe.String and Safe.String(Safe.Call(UnitName, unit))
    local uLow = uName and NormalizeSpeechKey(uName) or nil
    local uShortLow = uLow and StripFleeArticle(uLow) or nil
    local hasIdentityHint = (guid and guid ~= "") or (npcLow and npcLow ~= "")
    local guidHit = (guid and guid ~= "" and uGuid and uGuid == guid) == true
    local exactNameHit = (npcLow and npcLow ~= "" and uLow and uLow == npcLow) == true
    local shortNameHit = (not exactNameHit) and (npcShortLow and npcShortLow ~= "" and uShortLow and uShortLow == npcShortLow) == true
    if hasIdentityHint and (not guidHit) and (not exactNameHit) and (not shortNameHit) then
        return nil, nil, -1
    end

    local hp = Safe and Safe.Number and Safe.Number(Safe.Call(UnitHealth, unit))
    local hpMax = Safe and Safe.Number and Safe.Number(Safe.Call(UnitHealthMax, unit))
    local ratio = (hp and hpMax and hpMax > 0) and math.max(0, math.min(1, hp / hpMax)) or nil
    local inCombat = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitAffectingCombat, unit)) == true
    if (not hasIdentityHint) and (not inCombat) and (not ratio or ratio > 0.35) then
        return nil, nil, -1
    end

    local score = guidHit and 1200 or (exactNameHit and 220 or (shortNameHit and 170 or 80))
    if wantIsTarget then
        score = score + 140
    elseif UnitIsUnit and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsUnit, unit, "target")) == true then
        score = score + 130
    end
    if inCombat then
        score = score + 100
    end
    if ratio then
        if ratio <= 0.22 then
            score = score + 600
        elseif ratio <= 0.35 then
            score = score + 450
        end
        score = score + math.floor((1.0 - ratio) * 100)
    end

    local safePlate = GetSafePlateForUnit(unit)
    if safePlate then
        score = score + 320
    end
    return unit, safePlate, score
end

local function ResolveEnemyFleeAnchor(npcLow, npcShortLow, guid)
    local bestUnit, bestPlate, bestScore = nil, nil, -1
    local seenUnits = {}
    local function consider(u, isTgt)
        if (not u) or u == "" or seenUnits[u] then
            return
        end
        seenUnits[u] = true
        local ru, rp, sc = EvaluateFleeUnitCandidate(u, npcLow, npcShortLow, guid, isTgt)
        if ru and sc > bestScore then
            bestUnit, bestPlate, bestScore = ru, rp, sc
        end
    end
    consider("target", true)
    consider("focus", false)
    consider("mouseover", false)
    consider("softenemy", false)
    for i = 1, 40 do
        consider("nameplate" .. tostring(i), false)
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local okList, plates = pcall(C_NamePlate.GetNamePlates, false)
        if (not okList) or (type(plates) ~= "table") then
            okList, plates = pcall(C_NamePlate.GetNamePlates)
        end
        if okList and type(plates) == "table" then
            for i = 1, #plates do
                local tok = GetPlateUnitTokenSafe(plates[i])
                if tok then
                    consider(tok, false)
                end
            end
        end
    end
    if bestUnit and (not bestPlate) then
        bestPlate = GetSafePlateForUnit(bestUnit)
    end
    if bestUnit and (not bestPlate) then
        local isTgtUnit = (bestUnit == "target")
            or (UnitIsUnit and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsUnit, bestUnit, "target")) == true)
        if isTgtUnit and _G.TargetFrame and CanAccessObj(_G.TargetFrame) and SafeIsShown(_G.TargetFrame) then
            return bestUnit, _G.TargetFrame, true
        end
    end
    return bestUnit, bestPlate, false
end

local function CreateFleeFloatingFrame()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(160, 30)
    f:SetFrameStrata("HIGH")
    f:SetFrameLevel(320)
    f:EnableMouse(false)
    f:Hide()

    f.ico = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.ico:SetSize(16, 16)
    f.ico:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    f.ico:SetPoint("LEFT", f, "LEFT", 0, 0)

    local fontObj = (Theme and Theme.GetFontObject and Theme:GetFontObject("title")) or "GameFontNormalLarge"
    f.txt = f:CreateFontString(nil, "OVERLAY", fontObj)
    f.txt:SetJustifyH("LEFT")
    f.txt:SetWordWrap(false)
    f.txt:SetPoint("LEFT", f.ico, "RIGHT", 5, 0)
    f.txt:SetTextColor(1.0, 0.82, 0.22, 1.0)
    f.txt:SetShadowColor(0.0, 0.0, 0.0, 0.98)
    f.txt:SetShadowOffset(1.5, -1.5)
    if Theme and Theme.GetAddonChatFontSpec then
        local fPath, fSize = Theme:GetAddonChatFontSpec()
        if fPath and fSize then
            f.txt:SetFont(fPath, math.max(18, math.min(24, fSize + 5)), "THICKOUTLINE")
        end
    end
    return f
end

local function HideAllFleeFloatingTexts()
    if WorldChatBubbles._activeFleeFloats then
        wipe(WorldChatBubbles._activeFleeFloats)
    end
    if WorldChatBubbles._fleeFloatPool then
        for _, ff in ipairs(WorldChatBubbles._fleeFloatPool) do
            if ff then
                ff._plateAnchor = nil
                ff._tgtAnchor = nil
                ff._inUse = nil
                ff:SetParent(UIParent)
                ff:SetScale(1)
                ff:Hide()
            end
        end
    end
end

local function ClearAllFleeBubbles()
    wipe(fleePlateByUnit)
    if WorldChatBubbles._activeFlees then
        wipe(WorldChatBubbles._activeFlees)
    end
    if WorldChatBubbles._fleePool then
        for _, f in ipairs(WorldChatBubbles._fleePool) do
            if f and f.Hide then
                f._curAnchor = nil
                f._lastAnchorBelow = nil
                f:SetScale(1)
                f:Hide()
            end
        end
    end
    if WorldChatBubbles._plateFlees then
        for _, pf in pairs(WorldChatBubbles._plateFlees) do
            if pf and pf.Hide then
                pf._curYOff = nil
                pf:SetScale(1)
                pf:Hide()
            end
        end
    end
    HideAllFleeFloatingTexts()
    if WorldChatBubbles._fleeWatcher then
        WorldChatBubbles._fleeWatcher._fastTick = false
        WorldChatBubbles._fleeWatcher:SetScript("OnUpdate", nil)
    end
end

local function ResolvePlateFleeYOffset(plate)
    local yOff = 2
    local badges = ns.ClanSpotter and ns.ClanSpotter.plateBadges or nil
    local b = badges and badges[plate] or nil
    if b and b.IsShown then
        local okS, bShown = pcall(b.IsShown, b)
        if okS and bShown == true then
            local bh = 20
            if b.GetHeight then
                local okH, hVal = pcall(b.GetHeight, b)
                if okH and type(hVal) == "number" and hVal > 0 then
                    bh = hVal
                end
            end
            yOff = math.ceil(bh) + 6
        end
    end
    return yOff
end

local function SpawnRisingFleeText(anchorFrame, isTgtFallback, labelText)
    if not WorldChatBubbles:IsMonsterFleeFloatingTextEnabled() then
        return
    end
    local pool = WorldChatBubbles._fleeFloatPool or {}
    WorldChatBubbles._fleeFloatPool = pool
    local active = WorldChatBubbles._activeFleeFloats or {}
    WorldChatBubbles._activeFleeFloats = active

    local ff = nil
    for i = 1, #pool do
        if pool[i] and (not pool[i]._inUse) then
            ff = pool[i]
            break
        end
    end
    if not ff then
        if #pool < 8 then
            ff = CreateFleeFloatingFrame()
            pool[#pool + 1] = ff
        elseif active[1] and active[1].frame then
            ff = active[1].frame
            table.remove(active, 1)
        end
    end
    if not ff then
        return
    end

    if Theme and Theme.GetAddonChatFontSpec and ff.txt and ff.txt.SetFont then
        local fPath, fSize = Theme:GetAddonChatFontSpec()
        if fPath and fSize then
            ff.txt:SetFont(fPath, math.max(18, math.min(24, fSize + 5)), "THICKOUTLINE")
        end
    end
    local txtStr = labelText or L["Fleeing!"]
    ff.txt:SetText(txtStr)
    ff.txt:SetWidth(0)
    local tw = (ff.txt.GetUnboundedStringWidth and ff.txt:GetUnboundedStringWidth()) or ff.txt:GetStringWidth() or 86
    local th = math.max(20, math.ceil(ff.txt:GetStringHeight() or 20))
    ff:SetSize(math.ceil(tw) + 24, th + 6)

    local usePlate = (not isTgtFallback) and anchorFrame and IsPlateAnchorSafe(anchorFrame) and SafePlateIsShown(anchorFrame)
    local useTgt = isTgtFallback and anchorFrame and CanAccessObj(anchorFrame) and SafeIsShown(anchorFrame)
    if usePlate then
        ff:SetParent(anchorFrame)
        local pLvl = (anchorFrame.GetFrameLevel and anchorFrame:GetFrameLevel()) or 1
        ff:SetFrameLevel(math.min(9600, math.max(260, pLvl + 95)))
        ff._plateAnchor = anchorFrame
        ff._tgtAnchor = nil
    elseif useTgt then
        ff:SetParent(UIParent)
        ff:SetFrameStrata("HIGH")
        ff:SetFrameLevel(320)
        ff._plateAnchor = nil
        ff._tgtAnchor = anchorFrame
    else
        ff:SetParent(UIParent)
        ff:SetFrameStrata("HIGH")
        ff:SetFrameLevel(320)
        ff._plateAnchor = nil
        ff._tgtAnchor = nil
    end

    local seq = (WorldChatBubbles._fleeFloatSeq or 0) + 1
    WorldChatBubbles._fleeFloatSeq = seq
    local lanes = { 1, -1, 0.45, -0.45 }
    local laneDir = lanes[((seq - 1) % #lanes) + 1]
    local baseY = usePlate and (ResolvePlateFleeYOffset(anchorFrame) + 18) or (useTgt and 24 or 115)
    local nowMono = (GetTime and GetTime()) or 0

    ff._inUse = true
    ff:SetScale(1.36)
    ff:SetAlpha(0.25)
    ff:ClearAllPoints()
    if ff._plateAnchor then
        ff:SetPoint("BOTTOM", ff._plateAnchor, "TOP", 0, baseY)
    elseif ff._tgtAnchor then
        ff:SetPoint("BOTTOM", ff._tgtAnchor, "TOP", 0, baseY)
    else
        ff:SetPoint("CENTER", UIParent, "CENTER", laneDir * 14, baseY)
    end
    ff:Show()

    active[#active + 1] = {
        frame = ff,
        spawnAt = nowMono,
        expiresAt = nowMono + FLEE_FLOAT_DURATION,
        baseY = baseY,
        laneDir = laneDir,
        plateAnchor = ff._plateAnchor,
        tgtAnchor = ff._tgtAnchor,
    }
end

local function SyncFleeFloatingTexts(nowMono)
    local active = WorldChatBubbles._activeFleeFloats
    if type(active) ~= "table" or #active == 0 then
        return false
    end
    local idx = 1
    while idx <= #active do
        local rec = active[idx]
        local ff = rec and rec.frame
        local plateBad = rec and rec.plateAnchor and ((not IsPlateAnchorSafe(rec.plateAnchor)) or (not SafePlateIsShown(rec.plateAnchor)))
        local tgtBad = rec and rec.tgtAnchor and ((not CanAccessObj(rec.tgtAnchor)) or (not SafeIsShown(rec.tgtAnchor)))
        if (not ff) or nowMono >= (rec.expiresAt or 0) or plateBad or tgtBad then
            if ff then
                ff._plateAnchor = nil
                ff._tgtAnchor = nil
                ff._inUse = nil
                ff:SetParent(UIParent)
                ff:SetScale(1)
                ff:Hide()
            end
            table.remove(active, idx)
        else
            local elapsed = math.max(0, nowMono - (rec.spawnAt or nowMono))
            local prog = math.min(1.0, elapsed / FLEE_FLOAT_DURATION)
            local scale = (elapsed < 0.16) and (1.36 - (0.36 * (elapsed / 0.16))) or 1.0
            local alpha = 1.0
            if elapsed < 0.08 then
                alpha = 0.25 + (0.75 * (elapsed / 0.08))
            elseif prog > 0.62 then
                alpha = math.max(0, (1.0 - prog) / 0.38)
            end
            local inv = 1.0 - prog
            local yRise = FLEE_FLOAT_RISE_Y * (1.0 - (inv * inv))
            local xDrift = (rec.laneDir or 1) * (18 * (prog ^ 0.8))

            ff:SetScale(scale)
            ff:SetAlpha(alpha)
            ff:ClearAllPoints()
            if rec.plateAnchor then
                ff:SetPoint("BOTTOM", rec.plateAnchor, "TOP", xDrift, (rec.baseY or 20) + yRise)
            elseif rec.tgtAnchor then
                ff:SetPoint("BOTTOM", rec.tgtAnchor, "TOP", xDrift, (rec.baseY or 24) + yRise)
            else
                ff:SetPoint("CENTER", UIParent, "CENTER", ((rec.laneDir or 1) * 14) + xDrift, (rec.baseY or 115) + yRise)
            end
            idx = idx + 1
        end
    end
    return #active > 0
end

local function SyncFleeBubbles()
    local list = WorldChatBubbles._activeFlees
    local pool = WorldChatBubbles._fleePool
    local nowMono = (GetTime and GetTime()) or 0
    local hasFloats = SyncFleeFloatingTexts(nowMono)
    if type(list) ~= "table" or #list == 0 then
        if WorldChatBubbles._fleePool then
            for _, f in ipairs(WorldChatBubbles._fleePool) do
                if f and f.Hide then
                    f._curAnchor = nil
                    f._lastAnchorBelow = nil
                    f:SetScale(1)
                    f:Hide()
                end
            end
        end
        if WorldChatBubbles._plateFlees then
            for _, pf in pairs(WorldChatBubbles._plateFlees) do
                if pf and pf.Hide then
                    pf._curYOff = nil
                    pf:SetScale(1)
                    pf:Hide()
                end
            end
        end
        if (not hasFloats) and WorldChatBubbles._fleeWatcher then
            WorldChatBubbles._fleeWatcher._fastTick = false
            WorldChatBubbles._fleeWatcher:SetScript("OnUpdate", nil)
        end
        return hasFloats, hasFloats
    end

    local idx = 1
    while idx <= #list do
        local rec = list[idx]
        local deadUnit = rec and rec.unit and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsDead, rec.unit)) == true
        if (not rec) or deadUnit or nowMono >= (rec.expiresAt or 0) then
            table.remove(list, idx)
        else
            local unit, anchorFrame, isTgtFrameFallback = ResolveEnemyFleeAnchor(rec.npcLow, rec.npcShortLow, rec.guid)
            local resolvedDead = unit and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsDead, unit)) == true
            if resolvedDead then
                table.remove(list, idx)
            else
                rec.unit = unit
                rec.anchor = anchorFrame
                rec.isFallback = isTgtFrameFallback
                if rec._pendingFloat then
                    rec._pendingFloat = false
                    SpawnRisingFleeText(anchorFrame, isTgtFrameFallback, rec.floatText)
                    hasFloats = true
                end
                idx = idx + 1
            end
        end
    end
    if #list == 0 and (not hasFloats) then
        ClearAllFleeBubbles()
        return false, false
    end

    pool = pool or {}
    WorldChatBubbles._fleePool = pool
    local usedAnchor = {}
    local usedPlates = {}
    local slotIdx = 0
    local needsFast = hasFloats
    local activePal = (Theme and Theme.GetPalette and Theme:GetPalette().key) or "dark"
    local pulseAlpha = 0.28 + 0.34 * math.abs(math.sin(nowMono * 4.5))
    for i = 1, #list do
        local rec = list[i]
        local validAnchor = false
        if rec.anchor then
            if rec.isFallback then
                validAnchor = CanAccessObj(rec.anchor) and SafeIsShown(rec.anchor)
            else
                validAnchor = IsPlateAnchorSafe(rec.anchor) and SafePlateIsShown(rec.anchor)
            end
        end
        if validAnchor and (not usedAnchor[rec.anchor]) then
            usedAnchor[rec.anchor] = true
            local age = math.max(0, nowMono - (rec.startedAt or nowMono))
            local rem = (rec.expiresAt or nowMono) - nowMono
            local alpha = (rem < 0.55) and math.max(0, rem / 0.55) or 1.0
            local popScale = 1.0
            if age < 0.18 then
                popScale = 1.24 - (0.24 * (age / 0.18))
                needsFast = true
            end
            if not rec.isFallback then
                local pFrame = EnsurePlateFleeBubble(rec.anchor)
                usedPlates[rec.anchor] = pFrame
                if pFrame._lastMsg ~= rec.text or pFrame._lastPal ~= activePal then
                    pFrame._lastMsg = rec.text
                    pFrame._lastPal = activePal
                    LayoutAndThemeFleeFrame(pFrame, rec.text)
                end
                pFrame:SetScale(popScale)
                pFrame:SetAlpha(alpha)
                if pFrame.glow then
                    pFrame.glow:SetAlpha(pulseAlpha * alpha)
                end
                local yOff = ResolvePlateFleeYOffset(rec.anchor)
                if pFrame._curYOff ~= yOff then
                    pFrame._curYOff = yOff
                    pFrame:ClearAllPoints()
                    pFrame:SetPoint("BOTTOM", rec.anchor, "TOP", 0, yOff)
                end
                pFrame:Show()
            else
                slotIdx = slotIdx + 1
                if slotIdx <= 4 then
                    local frame = pool[slotIdx]
                    if not frame then
                        frame = CreateFleeBubbleFrame(UIParent)
                        pool[slotIdx] = frame
                    end
                    if frame._lastMsg ~= rec.text or frame._lastPal ~= activePal then
                        frame._lastMsg = rec.text
                        frame._lastPal = activePal
                        LayoutAndThemeFleeFrame(frame, rec.text)
                    end
                    frame:SetScale(popScale)
                    frame:SetAlpha(alpha)
                    if frame.glow then
                        frame.glow:SetAlpha(pulseAlpha * alpha)
                    end
                    local anchorBelow = false
                    if UIParent and UIParent.GetTop and rec.anchor.GetTop then
                        local okT, aTop = pcall(rec.anchor.GetTop, rec.anchor)
                        local okU, uTop = pcall(UIParent.GetTop, UIParent)
                        if okT and okU and type(aTop) == "number" and type(uTop) == "number" and aTop > (uTop - 110) then
                            anchorBelow = true
                        end
                    end
                    if frame._curAnchor ~= rec.anchor or frame._lastAnchorBelow ~= anchorBelow then
                        frame._curAnchor = rec.anchor
                        frame._lastAnchorBelow = anchorBelow
                        frame:ClearAllPoints()
                        if anchorBelow then
                            frame:SetPoint("TOP", rec.anchor, "BOTTOM", -12, -10)
                        else
                            frame:SetPoint("BOTTOM", rec.anchor, "TOP", 0, 4)
                        end
                    end
                    frame:Show()
                end
            end
        end
    end
    for k = slotIdx + 1, #pool do
        if pool[k] and pool[k].Hide then
            pool[k]._curAnchor = nil
            pool[k]._lastAnchorBelow = nil
            pool[k]:SetScale(1)
            pool[k]:Hide()
        end
    end
    if WorldChatBubbles._plateFlees then
        for plate, pf in pairs(WorldChatBubbles._plateFlees) do
            if pf and pf ~= usedPlates[plate] and pf.Hide then
                pf._curYOff = nil
                pf:SetScale(1)
                pf:Hide()
            end
        end
    end
    return (#list > 0 or hasFloats), needsFast
end

local function OnFleeWatcherUpdate(selfFrame, elapsed)
    local step = selfFrame._fastTick and 0.033 or 0.055
    local acc = (selfFrame._fleeAccum or 0) + (elapsed or 0)
    if acc < step then
        selfFrame._fleeAccum = acc
        return
    end
    selfFrame._fleeAccum = 0
    local keepAlive, fastTick = SyncFleeBubbles()
    selfFrame._fastTick = fastTick == true
    if (not keepAlive) and selfFrame.SetScript then
        selfFrame:SetScript("OnUpdate", nil)
    end
end

local function UpdateFleeBubblesAndWatcher()
    local keepAlive, fastTick = SyncFleeBubbles()
    if keepAlive and WorldChatBubbles._fleeWatcher then
        WorldChatBubbles._fleeWatcher._fastTick = fastTick == true
        if not WorldChatBubbles._fleeWatcher:GetScript("OnUpdate") then
            WorldChatBubbles._fleeWatcher._fleeAccum = 0
            WorldChatBubbles._fleeWatcher:SetScript("OnUpdate", OnFleeWatcherUpdate)
        end
    end
end

function WorldChatBubbles:OnFleePlateAdded(unitToken)
    if not self:IsMonsterFleeEnabled() then
        return
    end
    if unitToken and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        local okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unitToken, false)
        if (not okP) or (not pl) then
            okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unitToken)
        end
        if okP and IsPlateAnchorSafe(pl) then
            fleePlateByUnit[unitToken] = pl
        end
    end
    if (self._activeFlees and #self._activeFlees > 0) or (self._activeFleeFloats and #self._activeFleeFloats > 0) then
        UpdateFleeBubblesAndWatcher()
    end
end

function WorldChatBubbles:OnFleePlateRemoved(unitToken)
    local removedPlate = unitToken and fleePlateByUnit[unitToken] or nil
    if unitToken then
        fleePlateByUnit[unitToken] = nil
    end
    if (not removedPlate) and unitToken and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        local okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unitToken, false)
        if (not okP) or (not pl) then
            okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unitToken)
        end
        if okP and pl then
            removedPlate = pl
        end
    end
    if removedPlate then
        if self._plateFlees and self._plateFlees[removedPlate] then
            self._plateFlees[removedPlate]._curYOff = nil
            self._plateFlees[removedPlate]:SetScale(1)
            self._plateFlees[removedPlate]:Hide()
        end
        if self._activeFleeFloats then
            for i = #self._activeFleeFloats, 1, -1 do
                local rec = self._activeFleeFloats[i]
                if rec and rec.plateAnchor == removedPlate then
                    if rec.frame then
                        rec.frame._plateAnchor = nil
                        rec.frame._inUse = nil
                        rec.frame:SetParent(UIParent)
                        rec.frame:SetScale(1)
                        rec.frame:Hide()
                    end
                    table.remove(self._activeFleeFloats, i)
                end
            end
        end
    end
    if (self._activeFlees and #self._activeFlees > 0) or (self._activeFleeFloats and #self._activeFleeFloats > 0) then
        UpdateFleeBubblesAndWatcher()
    end
end

function WorldChatBubbles:ShowMonsterFleeBubble(npcName, msgText, guid)
    if not self:IsMonsterFleeEnabled() then
        return
    end
    local cleanNpc = Safe and Safe.String and Safe.String(npcName) or nil
    if cleanNpc == "" then cleanNpc = nil end
    local npcLow = cleanNpc and NormalizeSpeechKey(cleanNpc) or nil
    local npcShortLow = npcLow and StripFleeArticle(npcLow) or nil
    local cleanGuid = Safe and Safe.String and Safe.String(guid) or nil
    if cleanGuid == "" then cleanGuid = nil end

    local badgeTxt = L["FLEEING!"]
    local floatTxt = L["Fleeing!"]
    local dedupKey = cleanGuid or npcLow or "_generic_flee"
    local nowMono = (GetTime and GetTime()) or 0
    local wantFloat = self:IsMonsterFleeFloatingTextEnabled()
        and ((not fleeFloatLastAt[dedupKey]) or (nowMono - fleeFloatLastAt[dedupKey]) >= FLEE_FLOAT_COOLDOWN)
    if wantFloat then
        fleeFloatLastAt[dedupKey] = nowMono
    end

    self._activeFlees = self._activeFlees or {}
    local list = self._activeFlees
    for i = 1, #list do
        local existing = list[i]
        if existing and ((cleanGuid and existing.guid == cleanGuid) or ((not cleanGuid) and npcLow and existing.npcLow == npcLow) or ((not cleanGuid) and (not npcLow) and existing.generic)) then
            existing.text = badgeTxt
            existing.floatText = floatTxt
            existing.npcShortLow = existing.npcShortLow or npcShortLow
            existing.startedAt = existing.startedAt or nowMono
            existing.expiresAt = nowMono + FLEE_BADGE_HOLD_SEC
            if wantFloat then
                existing._pendingFloat = true
            end
            UpdateFleeBubblesAndWatcher()
            return
        end
    end
    if #list >= 4 then
        table.remove(list, 1)
    end
    list[#list + 1] = {
        guid = cleanGuid,
        npcLow = npcLow,
        npcShortLow = npcShortLow,
        generic = (not cleanGuid) and (not npcLow),
        text = badgeTxt,
        floatText = floatTxt,
        startedAt = nowMono,
        expiresAt = nowMono + FLEE_BADGE_HOLD_SEC,
        _pendingFloat = wantFloat,
    }
    UpdateFleeBubblesAndWatcher()
end

function WorldChatBubbles:IsPlayerAfkBannerEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("chat") then
        return false
    end
    local s = ns.db and ns.db.settings
    return (not s) or s.playerAfkBanner ~= false
end

local function IsDefaultAfkReason(rawReason)
    if type(rawReason) ~= "string" then
        return true
    end
    local clean = (Compat and Compat.Trim and Compat.Trim(rawReason)) or rawReason:gsub("^%s*(.-)%s*$", "%1")
    if clean == "" then
        return true
    end
    local low = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(clean)) or clean:lower()
    if low == "ldt" or low == "afk" or low == "aus" or low == "ausente" or low == "away" then
        return true
    end
    if type(_G.DEFAULT_AFK_MESSAGE) == "string" and _G.DEFAULT_AFK_MESSAGE ~= "" then
        local defLow = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(_G.DEFAULT_AFK_MESSAGE)) or _G.DEFAULT_AFK_MESSAGE:lower()
        if low == defLow then
            return true
        end
    end
    return false
end

local function FormatAfkElapsedText(secRaw)
    local sec = math.max(0, math.floor(tonumber(secRaw) or 0))
    local hrs = math.floor(sec / 3600)
    local mins = math.floor((sec % 3600) / 60)
    local secs = sec % 60
    if hrs > 0 then
        return string.format("%d:%02d:%02d", hrs, mins, secs)
    end
    return string.format("%02d:%02d", mins, secs)
end

local function EnsureAfkBannerFrame()
    if WorldChatBubbles._afkBanner then
        return WorldChatBubbles._afkBanner
    end
    local f = CreateFrame("Frame", "SocialCentralAfkBanner", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(45)
    f:SetClampedToScreen(true)
    f:SetSize(296, 54)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 128)

    local solidBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints()
    solidBg:SetTexture(WHITE8X8)
    f._solidOpaqueBg = solidBg

    local topGlow = f:CreateTexture(nil, "ARTWORK", nil, 1)
    topGlow:SetHeight(2.5)
    topGlow:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -1)
    topGlow:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -1)
    topGlow:SetTexture(WHITE8X8)
    topGlow:SetVertexColor(1.0, 0.74, 0.22, 0.95)
    f.topGlow = topGlow

    if topGlow.CreateAnimationGroup then
        local ag = topGlow:CreateAnimationGroup()
        ag:SetLooping("REPEAT")
        local fadeDown = ag:CreateAnimation("Alpha")
        fadeDown:SetFromAlpha(0.95)
        fadeDown:SetToAlpha(0.45)
        fadeDown:SetDuration(1.1)
        fadeDown:SetOrder(1)
        local fadeUp = ag:CreateAnimation("Alpha")
        fadeUp:SetFromAlpha(0.45)
        fadeUp:SetToAlpha(0.95)
        fadeUp:SetDuration(1.1)
        fadeUp:SetOrder(2)
        f._pulseAnim = ag
    end

    local iconBox = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    iconBox:SetSize(28, 28)
    iconBox:SetPoint("LEFT", f, "LEFT", 11, 0)
    f.iconBox = iconBox

    local iconAura = iconBox:CreateTexture(nil, "BACKGROUND", nil, 0)
    iconAura:SetSize(38, 38)
    iconAura:SetPoint("CENTER", iconBox, "CENTER", 0, 0)
    iconAura:SetTexture("Interface\\AddOns\\SocialCentral\\Media\\toast-glow")
    iconAura:SetVertexColor(1.0, 0.74, 0.22, 0.35)
    f.iconAura = iconAura

    local ico = iconBox:CreateTexture(nil, "OVERLAY", nil, 2)
    ico:SetSize(20, 20)
    ico:SetPoint("CENTER", iconBox, "CENTER", 0, 0)
    ico:SetTexture(_G.FRIENDS_TEXTURE_AFK or "Interface\\FriendsFrame\\StatusIcon-Away")
    f.ico = ico

    local closeBtn = Theme and Theme.CreateButton and Theme:CreateButton(f, 18, 18, "X", "default") or CreateFrame("Button", nil, f)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -7, -7)
    closeBtn:SetScript("OnClick", function()
        WorldChatBubbles._afkDismissedSession = true
        WorldChatBubbles:HidePlayerAfkBanner()
    end)
    closeBtn:HookScript("OnEnter", function(btn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(btn, (Theme and Theme.GetResponsiveTooltipAnchor) and Theme:GetResponsiveTooltipAnchor(btn, "vertical") or "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:SetText(L["Hide AFK notice for now"], 1, 1, 1)
        GameTooltip:AddLine(L["Hides this banner until you return and go Away (AFK) again."], 0.85, 0.88, 0.92, true)
        GameTooltip:Show()
    end)
    closeBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    f.closeBtn = closeBtn

    if Theme and Theme.CreateHelpButton then
        local helpBtn = Theme:CreateHelpButton(
            f,
            L["Help: On-Screen AFK / LDT Banner"],
            L["Displays a clear floating SocialCentral status banner above your character whenever you are marked Away (AFK / LDT), replacing repetitive system chat lines."],
            L["Drag anywhere to reposition (saved per resolution). Type '/afk reason' to display a custom note, move/type '/afk' to return, or click [X] to hide temporarily. Toggle anytime in Settings > Chat."],
            18
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
        f.helpBtn = helpBtn
    end

    local titleFont = (Theme and Theme.GetFontObject and Theme:GetFontObject("header")) or "GameFontNormal"
    local titleTxt = f:CreateFontString(nil, "OVERLAY", titleFont)
    titleTxt:SetJustifyH("LEFT")
    titleTxt:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 10, -1)
    titleTxt:SetTextColor(1.0, 0.84, 0.34, 1.0)
    f.titleTxt = titleTxt

    local subFont = (Theme and Theme.GetFontObject and Theme:GetFontObject("small")) or "GameFontHighlightSmall"
    local subTxt = f:CreateFontString(nil, "OVERLAY", subFont)
    subTxt:SetJustifyH("LEFT")
    subTxt:SetPoint("TOPLEFT", titleTxt, "BOTTOMLEFT", 0, -2)
    subTxt:SetTextColor(0.86, 0.89, 0.94, 1.0)
    f.subTxt = subTxt

    if Theme and Theme.MakeMovable then
        Theme:MakeMovable(f, {
            key = "afk_banner",
            allowLockedRestore = true,
            onReset = function(w)
                w:ClearAllPoints()
                w:SetPoint("CENTER", UIParent, "CENTER", 0, 128)
            end,
        })
        if not (Theme.GetSavedWindowPosition and Theme:GetSavedWindowPosition("afk_banner")) then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", 0, 128)
        end
    end

    WorldChatBubbles._afkBanner = f
    return f
end

local function LayoutAndStyleAfkBanner()
    local f = WorldChatBubbles._afkBanner
    if not f then return end

    local pal = (Theme and Theme.GetPalette and Theme:GetPalette()) or nil
    if Theme and Theme.ApplyBackdrop then
        Theme:ApplyBackdrop(f, "window", pal)
        Theme:ApplyBackdrop(f.iconBox, "inset", pal)
    end
    local wBg = pal and pal.windowBg
    if f._solidOpaqueBg then
        if wBg then
            f._solidOpaqueBg:SetVertexColor(wBg[1], wBg[2], wBg[3], 1.0)
        else
            f._solidOpaqueBg:SetVertexColor(0.08, 0.09, 0.12, 1.0)
        end
    end
    if Theme and Theme.StyleButton and f.closeBtn then
        Theme:StyleButton(f.closeBtn, "default")
    end

    if Theme and Theme.GetAddonChatFontSpec then
        local fPath, fSize, fFlags = Theme:GetAddonChatFontSpec()
        if fPath and fSize then
            f.titleTxt:SetFont(fPath, math.max(13, math.min(20, fSize + 1)), fFlags or "")
            f.subTxt:SetFont(fPath, math.max(11, math.min(16, fSize - 1)), fFlags or "")
        end
    end

    local titleStr = L["Away (AFK)"]
    local reason = WorldChatBubbles._afkCustomReason
    if type(reason) == "string" and reason ~= "" and not IsDefaultAfkReason(reason) then
        titleStr = titleStr .. " · " .. reason
    end
    f.titleTxt:SetText(titleStr)

    local enteredAt = WorldChatBubbles._afkEnteredAt or time()
    local elapsedStr = FormatAfkElapsedText(math.max(0, time() - enteredAt))
    f.subTxt:SetText(string.format(L["Away for %s · Move or type /afk to return"], elapsedStr))

    f.titleTxt:SetWidth(0)
    f.subTxt:SetWidth(0)
    local tw1 = (f.titleTxt.GetUnboundedStringWidth and f.titleTxt:GetUnboundedStringWidth()) or f.titleTxt:GetStringWidth() or 120
    local tw2 = (f.subTxt.GetUnboundedStringWidth and f.subTxt:GetUnboundedStringWidth()) or f.subTxt:GetStringWidth() or 180
    local maxTextW = math.min(420, math.max(150, math.ceil(math.max(tw1 + 44, tw2))))
    f.titleTxt:SetWidth(math.max(120, maxTextW - 44))
    f.subTxt:SetWidth(maxTextW)

    local th1 = math.max(16, math.ceil(f.titleTxt:GetStringHeight() or 16))
    local th2 = math.max(14, math.ceil(f.subTxt:GetStringHeight() or 14))
    local boxW = math.max(264, maxTextW + 66)
    local boxH = math.max(52, th1 + th2 + 20)
    if math.abs((f:GetWidth() or 0) - boxW) > 1 or math.abs((f:GetHeight() or 0) - boxH) > 1 then
        f:SetSize(boxW, boxH)
    end
    if f:IsShown() and (not f._scDragging) and Theme and Theme.ClampFrameToScreen then
        Theme:ClampFrameToScreen(f, 8)
    end
end

local function StopAfkTicker()
    if WorldChatBubbles._afkTicker and WorldChatBubbles._afkTicker.Cancel then
        WorldChatBubbles._afkTicker:Cancel()
    end
    WorldChatBubbles._afkTicker = nil
end

function WorldChatBubbles:HidePlayerAfkBanner()
    StopAfkTicker()
    local f = self._afkBanner
    if f then
        if f._pulseAnim and f._pulseAnim.Stop then
            f._pulseAnim:Stop()
        end
        if f:IsShown() then
            f:Hide()
        end
    end
end

function WorldChatBubbles:ShowPlayerAfkBanner()
    if not self:IsPlayerAfkBannerEnabled() or self._afkDismissedSession then
        self:HidePlayerAfkBanner()
        return
    end
    local f = EnsureAfkBannerFrame()
    LayoutAndStyleAfkBanner()
    if not f:IsShown() then
        local restored = Theme and Theme.RestoreWindowPosition and Theme:RestoreWindowPosition(f, "afk_banner", false, { allowLockedRestore = true })
        if not restored then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", 0, 128)
        end
        f:Show()
    end
    if f._pulseAnim and not f._pulseAnim:IsPlaying() then
        f._pulseAnim:Play()
    end
    if not self._afkTicker and C_Timer and C_Timer.NewTicker then
        self._afkTicker = C_Timer.NewTicker(1.0, function()
            if not WorldChatBubbles._afkActive or not WorldChatBubbles:IsPlayerAfkBannerEnabled() or WorldChatBubbles._afkDismissedSession then
                WorldChatBubbles:HidePlayerAfkBanner()
                return
            end
            LayoutAndStyleAfkBanner()
        end)
    end
end

function WorldChatBubbles:OnAfkSystemLine(isEntering, reasonText)
    if not self:IsPlayerAfkBannerEnabled() then
        return
    end
    local monoNow = (GetTime and GetTime()) or 0
    if isEntering then
        self._afkSysFallbackActive = true
        self._afkSysGuardUntil = monoNow + 1.0
        if not self._afkActive then
            self._afkActive = true
            self._afkEnteredAt = time()
            self._afkDismissedSession = false
        end
        self._afkCustomReason = (not IsDefaultAfkReason(reasonText)) and reasonText or nil
        self:ShowPlayerAfkBanner()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.4, function()
                if WorldChatBubbles and WorldChatBubbles.SyncPlayerAfkBanner then
                    WorldChatBubbles:SyncPlayerAfkBanner()
                end
            end)
        end
    else
        self._afkSysFallbackActive = false
        self._afkSysGuardUntil = 0
        self._afkActive = false
        self._afkEnteredAt = nil
        self._afkCustomReason = nil
        self._afkDismissedSession = false
        self:HidePlayerAfkBanner()
    end
end

function WorldChatBubbles:SyncPlayerAfkBanner()
    if not self:IsPlayerAfkBannerEnabled() then
        self:HidePlayerAfkBanner()
        return
    end
    local resolvedAfk = nil
    if UnitIsAFK then
        local okU, rawU = pcall(UnitIsAFK, "player")
        if okU and not (Safe and Safe.IsSecret and Safe.IsSecret(rawU)) then
            resolvedAfk = (Safe and Safe.Bool and Safe.Bool(rawU) == true) or (rawU == true)
        end
    end

    if resolvedAfk == true then
        if not self._afkActive then
            self._afkActive = true
            self._afkEnteredAt = time()
            self._afkDismissedSession = false
        end
        self:ShowPlayerAfkBanner()
    elseif resolvedAfk == false then
        local monoNow = (GetTime and GetTime()) or 0
        if self._afkSysGuardUntil and monoNow < self._afkSysGuardUntil and self._afkSysFallbackActive then
            self:ShowPlayerAfkBanner()
            return
        end
        self._afkSysFallbackActive = false
        self._afkActive = false
        self._afkEnteredAt = nil
        self._afkCustomReason = nil
        self._afkDismissedSession = false
        self:HidePlayerAfkBanner()
    elseif self._afkSysFallbackActive then
        self:ShowPlayerAfkBanner()
    else
        self:HidePlayerAfkBanner()
    end
end

function WorldChatBubbles:RefreshAll(forceRestyle)
    if not self:IsMonsterFleeEnabled() then
        ClearAllFleeBubbles()
    else
        if not self:IsMonsterFleeFloatingTextEnabled() then
            HideAllFleeFloatingTexts()
        end
        if forceRestyle then
            if self._fleePool then
                for _, f in ipairs(self._fleePool) do
                    if f then f._lastPal = nil end
                end
            end
            if self._plateFlees then
                for _, pf in pairs(self._plateFlees) do
                    if pf then pf._lastPal = nil end
                end
            end
            UpdateFleeBubblesAndWatcher()
        end
    end
    self:SyncPlayerAfkBanner()
    if not IsFeatureEnabled() then
        RestoreAllBubbles()
        if watchFrame then
            watchFrame:SetScript("OnUpdate", nil)
        end
        burstUntil = 0
        return
    end
    if forceRestyle then
        for _, state in pairs(activeStyled) do
            if state then
                state.lastSig = nil
            end
        end
    end
    TriggerBurstScan(0.45)
end

function WorldChatBubbles:TrimRuntimeCaches()
    local nowMono = (GetTime and GetTime()) or 0
    if type(recentSpeech) == "table" and next(recentSpeech) ~= nil then
        local c = 0
        for k, rec in pairs(recentSpeech) do
            if type(rec) ~= "table" or (nowMono - (tonumber(rec.ts) or 0)) > RECENT_SPEECH_TTL then
                recentSpeech[k] = nil
            else
                c = c + 1
            end
        end
        if c == 0 or c > MAX_RECENT_SPEECH then
            recentSpeech = {}
        end
    end
    if type(activeStyled) == "table" and next(activeStyled) == nil then
        activeStyled = {}
    end
    if watchFrame and watchFrame.GetScript and watchFrame:GetScript("OnUpdate") then
        if (not IsFeatureEnabled()) or (next(activeStyled) == nil and nowMono >= (burstUntil or 0)) then
            watchFrame:SetScript("OnUpdate", nil)
        end
    end
    if self._fleeWatcher and self._fleeWatcher.GetScript and self._fleeWatcher:GetScript("OnUpdate") then
        if (not self._activeFlees) or #self._activeFlees == 0 then
            ClearAllFleeBubbles()
        end
    end
end

function WorldChatBubbles:Init()
    if isBooted then
        return
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("chat") then
        isBooted = true
        return
    end
    isBooted = true
    watchFrame = CreateFrame("Frame")
    WorldChatBubbles._fleeWatcher = CreateFrame("Frame")

    for evName in pairs(CHAT_EVENT_KIND) do
        local ev = evName
        ns.RegisterEvent(WorldChatBubbles, ev, function(_, _, msgRaw, authorRaw, ...)
            if not IsFeatureEnabled() then
                return
            end
            local guidRaw = select(10, ...)
            RecordChatLineForBubble(ev, msgRaw, authorRaw, guidRaw)
            TriggerBurstScan(BURST_WINDOW_SEC)
        end)
    end

    ns.RegisterEvent(WorldChatBubbles, "CHAT_MSG_MONSTER_EMOTE", function(_, _, msgRaw, authorRaw, ...)
        if not WorldChatBubbles:IsMonsterFleeEnabled() then
            return
        end
        if ns.Chat and ns.Chat.IsMonsterFleeEmote then
            local isFlee, bubbleTxt, parsedNpc = ns.Chat:IsMonsterFleeEmote(msgRaw, authorRaw)
            if isFlee then
                local guidRaw = Safe and Safe.String and Safe.String(select(10, ...)) or nil
                WorldChatBubbles:ShowMonsterFleeBubble(parsedNpc or authorRaw, bubbleTxt, guidRaw)
            end
        end
    end)
    ns.RegisterEvent(WorldChatBubbles, "NAME_PLATE_UNIT_ADDED", function(_, _, unitToken)
        local u = Safe and Safe.String and Safe.String(unitToken) or nil
        WorldChatBubbles:OnFleePlateAdded(u)
    end)
    ns.RegisterEvent(WorldChatBubbles, "PLAYER_TARGET_CHANGED", function()
        if (WorldChatBubbles._activeFlees and #WorldChatBubbles._activeFlees > 0)
            or (WorldChatBubbles._activeFleeFloats and #WorldChatBubbles._activeFleeFloats > 0)
        then
            UpdateFleeBubblesAndWatcher()
        end
    end)
    ns.RegisterEvent(WorldChatBubbles, "CVAR_UPDATE", function(_, _, cvarRaw)
        local cvarName = Safe and Safe.String and Safe.String(cvarRaw) or nil
        if cvarName == "nameplateShowEnemies" and WorldChatBubbles._activeFlees and #WorldChatBubbles._activeFlees > 0 then
            UpdateFleeBubblesAndWatcher()
        end
    end)
    for _, remEv in ipairs({ "NAME_PLATE_UNIT_REMOVED", "FORBIDDEN_NAME_PLATE_UNIT_ADDED" }) do
        ns.RegisterEvent(WorldChatBubbles, remEv, function(_, _, unitToken)
            local u = Safe and Safe.String and Safe.String(unitToken) or nil
            WorldChatBubbles:OnFleePlateRemoved(u)
        end)
    end

    ns.RegisterEvent(WorldChatBubbles, "PLAYER_FLAGS_CHANGED", function(_, _, unitToken)
        local u = Safe and Safe.String and Safe.String(unitToken) or nil
        if u == "player" or not u then
            WorldChatBubbles:SyncPlayerAfkBanner()
        end
    end)

    ns.RegisterEvent(WorldChatBubbles, "PLAYER_ENTERING_WORLD", function()
        ClearAllFleeBubbles()
        RestoreAllBubbles()
        wipe(recentSpeech)
        WorldChatBubbles:SyncPlayerAfkBanner()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.35, function()
                WorldChatBubbles:SyncPlayerAfkBanner()
                if IsFeatureEnabled() then
                    TriggerBurstScan(0.5)
                end
            end)
        end
    end)

    if ns.On then
        ns:On("SETTINGS_UPDATED", function()
            WorldChatBubbles:RefreshAll(true)
        end)
    end
    if Theme and Theme.RegisterListener then
        Theme:RegisterListener(function()
            WorldChatBubbles:RefreshAll(true)
        end)
    end
end

table.insert(ns.modules, WorldChatBubbles)
