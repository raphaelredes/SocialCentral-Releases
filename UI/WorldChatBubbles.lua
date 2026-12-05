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
    local s = (Safe and Safe.String and Safe.String(raw)) or (type(raw) == "string" and raw or nil)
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
            return (not done) and (not curS or curS.worldChatBubblesStyled ~= false)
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
    if not IsFeatureEnabled() then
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
    if not IsFeatureEnabled() then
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

function WorldChatBubbles:RefreshAll(forceRestyle)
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

function WorldChatBubbles:Init()
    if isBooted then
        return
    end
    isBooted = true
    watchFrame = CreateFrame("Frame")

    for evName in pairs(CHAT_EVENT_KIND) do
        local ev = evName
        ns.RegisterEvent(WorldChatBubbles, ev, function(_, _, msgRaw, authorRaw, ...)
            local guidRaw = select(10, ...)
            RecordChatLineForBubble(ev, msgRaw, authorRaw, guidRaw)
            TriggerBurstScan(BURST_WINDOW_SEC)
        end)
    end

    ns.RegisterEvent(WorldChatBubbles, "PLAYER_ENTERING_WORLD", function()
        RestoreAllBubbles()
        wipe(recentSpeech)
        if C_Timer and C_Timer.After then
            C_Timer.After(0.35, function()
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
