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
local RECENT_SPEECH_TTL = 10.0
local MAX_RECENT_SPEECH = 20
local BURST_WINDOW_SEC = 0.85
local BURST_STEP_SEC = 0.08
local ACTIVE_STEP_SEC = 0.15

local bubbleStates = setmetatable({}, { __mode = "k" })
local activeStyled = {}
local recentSpeech = {}
local recentSpeechCount = 0
local enemyPlateCheckCacheAt = -1
local enemyPlateCheckCacheVal = false
local watchFrame = nil
local burstUntil = 0
local scanAccum = 0
local lastBubbleScanAt = 0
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
    local cleaned = s
    if s:find("|", 1, true) then
        cleaned = s:gsub("|cn[%a%d_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    end
    cleaned = Compat and Compat.Trim and Compat.Trim(cleaned) or cleaned:match("^%s*(.-)%s*$")
    if not cleaned or cleaned == "" then
        return nil
    end
    if Compat and Compat.LowerUtf8 then
        return Compat.LowerUtf8(cleaned)
    end
    return string.lower(cleaned)
end

local function PruneRecentSpeech(nowMono, force)
    if (not force) and recentSpeechCount < MAX_RECENT_SPEECH then
        return
    end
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
    recentSpeechCount = count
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
    local lookupKey, dispName
    if author and Compat and Compat.ParseCharacterFields then
        local lk, _, dn = Compat.ParseCharacterFields(author)
        lookupKey, dispName = lk, dn
    elseif author and Compat and Compat.ParseCharacterName then
        local parsed = Compat.ParseCharacterName(author)
        lookupKey = parsed and parsed.lookupKey or nil
        dispName = parsed and parsed.displayName or nil
    end
    lookupKey = lookupKey or (author and NormalizeSpeechKey(author)) or nil
    local isSelf = false
    if kind ~= "MONSTER" and eventName ~= "CHAT_MSG_MONSTER_YELL" then
        if dispName and Compat and Compat.IsMe and Compat.IsMe(dispName, guid) then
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
    local isNewKey = (recentSpeech[key] == nil)
    if isNewKey then
        PruneRecentSpeech(nowMono, false)
    end
    if recentSpeech[key] == nil then
        recentSpeechCount = recentSpeechCount + 1
    end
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
    state.nativeMuted = false
    state.lastMuteCheckAt = 0
    state.lastRawTxt = nil
    state.lastW = nil
    state.lastH = nil
    state.lastPalKey = nil
    state.lastUseClass = nil
    state.lastMetaHit = nil
    state.lastMetaTries = 0
    state.lastMetaTryAt = 0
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

local function ResolveBubbleMeta(state, curRawTxt)
    local kind = ClassifyKindFromFontColor(state.fs)
    local isSelf = false
    local classFile = nil
    local metaHit = false
    local txt = curRawTxt
    if txt == nil and state.fs and CanAccessObj(state.fs) and state.fs.GetText then
        local okTxt, rawTxt = pcall(state.fs.GetText, state.fs)
        txt = okTxt and Safe and Safe.String and Safe.String(rawTxt) or nil
    end
    local key = NormalizeSpeechKey(txt)
    if key and recentSpeech[key] then
        local rec = recentSpeech[key]
        local nowMono = (GetTime and GetTime()) or 0
        if (nowMono - (rec.ts or 0)) <= RECENT_SPEECH_TTL then
            kind = rec.kind or kind
            isSelf = rec.isSelf == true
            classFile = rec.classFile
            metaHit = true
        end
    end
    return kind, isSelf, classFile, metaHit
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

local function LayoutAndColorState(state, rawW, rawH, curRawTxt)
    local child = state.child
    local fs = state.fs
    local pal = Theme and Theme.GetPalette and Theme:GetPalette() or nil
    local palKey = (pal and pal.key) or "dark"
    local useClass = IsClassColorEnabled()
    local qW = math.floor((rawW or 0) + 0.5)
    local qH = math.floor((rawH or 0) + 0.5)
    local nowMono = (GetTime and GetTime()) or 0
    local needMetaRetry = (state.lastMetaHit == false) and ((state.lastMetaTries or 0) < 3) and ((nowMono - (state.lastMetaTryAt or 0)) >= 0.15)
    if state.chromeShown
        and state.lastSig ~= nil
        and state.lastW == qW
        and state.lastH == qH
        and state.lastPalKey == palKey
        and state.lastUseClass == useClass
        and state.lastRawTxt == curRawTxt
        and not needMetaRetry
    then
        return
    end
    local textChanged = (state.lastRawTxt ~= curRawTxt)
    state.lastW = qW
    state.lastH = qH
    state.lastPalKey = palKey
    state.lastUseClass = useClass
    state.lastRawTxt = curRawTxt
    if textChanged then
        state.lastMetaTries = 0
    end

    local bw, bh, alignKey, anchorToFs = ComputeCompactBubbleGeometry(state, rawW, rawH)
    local r = math.max(5, math.min(10, math.floor(bh * 0.42), math.floor(bw * 0.28)))

    local kind, isSelf, classFile, metaHit = ResolveBubbleMeta(state, curRawTxt)
    state.lastMetaHit = metaHit
    state.lastMetaTryAt = nowMono
    state.lastMetaTries = metaHit and 0 or ((state.lastMetaTries or 0) + 1)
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

    local curRawTxt = nil
    if fs and CanAccessObj(fs) and fs.GetText then
        local okTxt, rawTxt = pcall(fs.GetText, fs)
        if okTxt then
            curRawTxt = Safe and Safe.String and Safe.String(rawTxt) or nil
        end
    end
    local nowMono = (GetTime and GetTime()) or 0
    local textChanged = (curRawTxt ~= state.lastRawTxt)
    if (not state.nativeMuted) or textChanged or (not state.lastMuteCheckAt) or (nowMono - state.lastMuteCheckAt) >= 1.5 then
        MuteNativeTextures(state)
        state.nativeMuted = true
        state.lastMuteCheckAt = nowMono
    end
    LayoutAndColorState(state, w, h, curRawTxt)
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
    lastBubbleScanAt = nowMono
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
    if (nowMono - lastBubbleScanAt) >= BURST_STEP_SEC then
        lastBubbleScanAt = nowMono
        ScanActiveChatBubbles()
    end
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

local FLEE_BADGE_HOLD_SEC = 3.0
local FLEE_FLOAT_WAIT_SEC = 2.4
local FLEE_FLOAT_DURATION = 1.55
local FLEE_FLOAT_COOLDOWN = 1.2
local FLEE_FLOAT_BASE_Y = -10
local FLEE_BASE_FONT_PX = 32
local fleePlateByUnit = {}
local fleeFloatLastAt = {}
local fleePlateLastFloatAt = setmetatable({}, { __mode = "k" })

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

local function SafePlateNotHidden(plate)
    if not CanAccessNamePlate(plate) then
        return false
    end
    if plate.IsShown then
        local ok, shown = pcall(plate.IsShown, plate)
        if ok and (not (Safe and Safe.IsSecret and Safe.IsSecret(shown))) and shown == false then
            return false
        end
    end
    return true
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

local function EnsureFleeHostFrame()
    if WorldChatBubbles._fleeHost then
        return WorldChatBubbles._fleeHost
    end
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetAllPoints(UIParent)
    host:SetFrameStrata("LOW")
    host:SetFrameLevel(320)
    host:EnableMouse(false)
    host:Show()
    WorldChatBubbles._fleeHost = host
    return host
end

function WorldChatBubbles:IsEnemyNameplateDisplayPossible()
    if not self:IsMonsterFleeEnabled() then
        return false
    end
    local nowMono = (GetTime and GetTime()) or 0
    if enemyPlateCheckCacheAt >= 0 and (nowMono - enemyPlateCheckCacheAt) < 0.25 then
        return enemyPlateCheckCacheVal
    end
    enemyPlateCheckCacheAt = nowMono
    if not ReadBubbleCVarBool("nameplateShowEnemies") then
        enemyPlateCheckCacheVal = false
        return false
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local okList, plates = pcall(C_NamePlate.GetNamePlates, false)
        if (not okList) or (type(plates) ~= "table") then
            okList, plates = pcall(C_NamePlate.GetNamePlates)
        end
        if okList and type(plates) == "table" and #plates > 0 then
            for i = 1, #plates do
                if IsPlateAnchorSafe(plates[i]) then
                    enemyPlateCheckCacheVal = true
                    return true
                end
            end
            enemyPlateCheckCacheVal = false
            return false
        end
    end
    enemyPlateCheckCacheVal = true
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
        if CanAccessObj(uf) and type(uf) == "table" then
            local okU, uRaw = Safe.Field(uf, "unit")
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
    if C_NamePlate.GetNamePlateForUnit then
        local okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unit, false)
        if (not okP) or (not pl) then
            okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, unit)
        end
        if okP and IsPlateAnchorSafe(pl) and SafePlateNotHidden(pl) then
            if unit:sub(1, 9) == "nameplate" then
                fleePlateByUnit[unit] = pl
            end
            return pl
        end
    end
    if unit:sub(1, 9) == "nameplate" then
        local cached = fleePlateByUnit[unit]
        if cached and IsPlateAnchorSafe(cached) and SafePlateNotHidden(cached) then
            local cTok = GetPlateUnitTokenSafe(cached)
            if cTok == unit then
                return cached
            end
        end
        fleePlateByUnit[unit] = nil
    end
    if C_NamePlate.GetNamePlates and UnitIsUnit then
        local okList, plates = pcall(C_NamePlate.GetNamePlates, false)
        if (not okList) or (type(plates) ~= "table") then
            okList, plates = pcall(C_NamePlate.GetNamePlates)
        end
        if okList and type(plates) == "table" then
            for i = 1, #plates do
                local pl = plates[i]
                if IsPlateAnchorSafe(pl) and SafePlateNotHidden(pl) then
                    local tok = GetPlateUnitTokenSafe(pl)
                    if tok and (tok == unit or (Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsUnit, tok, unit)) == true)) then
                        if tok:sub(1, 9) == "nameplate" then
                            fleePlateByUnit[tok] = pl
                        end
                        return pl
                    end
                end
            end
        end
    end
    return nil
end

local function ResolveOfficialDamageFont()
    if type(_G.DAMAGE_TEXT_FONT) == "string" and _G.DAMAGE_TEXT_FONT ~= "" then
        return _G.DAMAGE_TEXT_FONT
    end
    if type(_G.STANDARD_TEXT_FONT) == "string" and _G.STANDARD_TEXT_FONT ~= "" then
        return _G.STANDARD_TEXT_FONT
    end
    return "Fonts\\FRIZQT__.TTF"
end

local function ApplyFleeCombatTextStyle(txtFs, fontSize)
    if not txtFs then
        return
    end
    local fPath = ResolveOfficialDamageFont()
    local sizeNum = fontSize or FLEE_BASE_FONT_PX
    if txtFs.SetFont then
        local okFont = pcall(txtFs.SetFont, txtFs, fPath, sizeNum, "OUTLINE")
        if not okFont then
            local fallbackPath = (type(_G.STANDARD_TEXT_FONT) == "string" and _G.STANDARD_TEXT_FONT ~= "" and _G.STANDARD_TEXT_FONT)
                or "Fonts\\FRIZQT__.TTF"
            pcall(txtFs.SetFont, txtFs, fallbackPath, sizeNum, "OUTLINE")
        end
    end
    txtFs:SetTextColor(1.0, 0.82, 0.0, 1.0)
    txtFs:SetShadowColor(0.0, 0.0, 0.0, 0.85)
    txtFs:SetShadowOffset(1.0, -1.0)
end

local function ComputeFleePopScale(elapsed)
    if elapsed < 0.06 then
        return 0.60 + (0.44 * (elapsed / 0.06))
    elseif elapsed < 0.19 then
        return 1.04 - (0.34 * ((elapsed - 0.06) / 0.13))
    end
    return 0.70
end

local function CreateFleeSteadyTextFrame()
    local host = EnsureFleeHostFrame()
    local f = CreateFrame("Frame", nil, host)
    f:SetSize(220, 44)
    f:SetFrameLevel(330)
    f:EnableMouse(false)
    f:Hide()

    local box = CreateFrame("Frame", nil, f)
    box:SetSize(220, 44)
    box:SetPoint("CENTER", f, "CENTER", 0, 0)
    box:EnableMouse(false)
    f.scaleBox = box

    local fontObj = (Theme and Theme.GetFontObject and Theme:GetFontObject("title")) or "GameFontNormalLarge"
    f.txt = box:CreateFontString(nil, "OVERLAY", fontObj)
    f.txt:SetJustifyH("CENTER")
    f.txt:SetWordWrap(false)
    f.txt:SetPoint("CENTER", box, "CENTER", 0, 0)
    ApplyFleeCombatTextStyle(f.txt, FLEE_BASE_FONT_PX)
    return f
end

local function EnsurePlateFleeText(plate)
    WorldChatBubbles._plateFlees = WorldChatBubbles._plateFlees or setmetatable({}, { __mode = "k" })
    local f = WorldChatBubbles._plateFlees[plate]
    if not f then
        f = CreateFleeSteadyTextFrame()
        WorldChatBubbles._plateFlees[plate] = f
    end
    return f
end

local function EvaluateFleeUnitCandidate(unit, npcLow, npcShortLow, guid, wantIsTarget, excludePlates)
    if not unit or not UnitExists then
        return nil, nil, -1
    end
    local exists = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitExists, unit))
    if not exists then
        return nil, nil, -1
    end
    local deadFn = UnitIsDeadOrGhost or UnitIsDead
    local isDead = deadFn and Safe and Safe.Bool and Safe.Bool(Safe.Call(deadFn, unit))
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
    local canVerifyGuid = (guid ~= nil and guid ~= "" and uGuid ~= nil)
    local canVerifyName = (npcLow ~= nil and npcLow ~= "" and uLow ~= nil)
    local canVerifyIdentity = canVerifyGuid or canVerifyName
    local guidHit = canVerifyGuid and (uGuid == guid)
    local exactNameHit = canVerifyName and (uLow == npcLow)
    local shortNameHit = (not exactNameHit) and (npcShortLow and npcShortLow ~= "" and uShortLow and uShortLow == npcShortLow) == true
    if canVerifyGuid and (not guidHit) then
        return nil, nil, -1
    end
    if (not canVerifyGuid) and canVerifyName and (not exactNameHit) and (not shortNameHit) then
        return nil, nil, -1
    end

    local hp = Safe and Safe.Number and Safe.Number(Safe.Call(UnitHealth, unit))
    local hpMax = Safe and Safe.Number and Safe.Number(Safe.Call(UnitHealthMax, unit))
    local ratio = (hp and hpMax and hpMax > 0) and math.max(0, math.min(1, hp / hpMax)) or nil
    local inCombat = Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitAffectingCombat, unit)) == true
    if ((not hasIdentityHint) or (not canVerifyIdentity)) and (not inCombat) and (not ratio or ratio > 0.35) then
        return nil, nil, -1
    end

    local score = guidHit and 1200 or (exactNameHit and 220 or (shortNameHit and 170 or (canVerifyIdentity and 80 or 40)))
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
        if excludePlates and excludePlates[safePlate] then
            score = score - 1000
        end
    end
    return unit, safePlate, score
end

local function ResolveEnemyFleeAnchor(npcLow, npcShortLow, guid, excludePlates)
    local bestUnit, bestPlate, bestScore = nil, nil, -1
    local seenUnits = {}
    local function consider(u, isTgt)
        if (not u) or u == "" or seenUnits[u] then
            return
        end
        seenUnits[u] = true
        local ru, rp, sc = EvaluateFleeUnitCandidate(u, npcLow, npcShortLow, guid, isTgt, excludePlates)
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
    return bestUnit, bestPlate
end

local function CreateFleeFloatingFrame()
    local host = EnsureFleeHostFrame()
    local f = CreateFrame("Frame", nil, host)
    f:SetSize(220, 44)
    f:SetFrameLevel(340)
    f:EnableMouse(false)
    f:Hide()

    local box = CreateFrame("Frame", nil, f)
    box:SetSize(220, 44)
    box:SetPoint("CENTER", f, "CENTER", 0, 0)
    box:EnableMouse(false)
    f.scaleBox = box

    local fontObj = (Theme and Theme.GetFontObject and Theme:GetFontObject("title")) or "GameFontNormalLarge"
    f.txt = box:CreateFontString(nil, "OVERLAY", fontObj)
    f.txt:SetJustifyH("CENTER")
    f.txt:SetWordWrap(false)
    f.txt:SetPoint("CENTER", box, "CENTER", 0, 0)
    ApplyFleeCombatTextStyle(f.txt, FLEE_BASE_FONT_PX)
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
                ff._inUse = nil
                if ff.scaleBox then
                    ff.scaleBox:SetScale(1)
                end
                ff:SetScale(1)
                ff:Hide()
            end
        end
    end
end

local function ClearAllFleeBubbles()
    wipe(fleePlateByUnit)
    wipe(fleePlateLastFloatAt)
    if WorldChatBubbles._activeFlees then
        wipe(WorldChatBubbles._activeFlees)
    end
    if WorldChatBubbles._plateFlees then
        for _, pf in pairs(WorldChatBubbles._plateFlees) do
            if pf and pf.Hide then
                pf._curAnchored = nil
                if pf.scaleBox then
                    pf.scaleBox:SetScale(1)
                end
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

local function SpawnRisingFleeText(plateFrame, labelText)
    if not WorldChatBubbles:IsMonsterFleeFloatingTextEnabled() then
        return false
    end
    if (not plateFrame) or (not IsPlateAnchorSafe(plateFrame)) or (not SafePlateNotHidden(plateFrame)) then
        return false
    end
    local nowMono = (GetTime and GetTime()) or 0
    local lastPlateAt = fleePlateLastFloatAt[plateFrame]
    if lastPlateAt and (nowMono - lastPlateAt) < FLEE_FLOAT_COOLDOWN then
        return true
    end
    fleePlateLastFloatAt[plateFrame] = nowMono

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
        return false
    end

    ApplyFleeCombatTextStyle(ff.txt, FLEE_BASE_FONT_PX)
    local txtStr = labelText or L["Fleeing!"]
    ff.txt:SetText(txtStr)
    ff.txt:SetWidth(0)
    local tw = (ff.txt.GetUnboundedStringWidth and ff.txt:GetUnboundedStringWidth()) or ff.txt:GetStringWidth() or 120
    local th = math.max(28, math.ceil(ff.txt:GetStringHeight() or 32))
    local boxW = math.ceil(tw) + 16
    local boxH = th + 8
    ff:SetSize(boxW, boxH)
    if ff.scaleBox then
        ff.scaleBox:SetSize(boxW, boxH)
        ff.scaleBox:SetScale(ComputeFleePopScale(0))
    end

    ff._plateAnchor = plateFrame
    local seq = (WorldChatBubbles._fleeFloatSeq or 0) + 1
    WorldChatBubbles._fleeFloatSeq = seq
    local lanes = { 0, 1, -1, 0.6, -0.6 }
    local laneDir = lanes[((seq - 1) % #lanes) + 1]
    local baseY = FLEE_FLOAT_BASE_Y

    ff._inUse = true
    ff:SetScale(1)
    ff:SetAlpha(0.5)
    ff:ClearAllPoints()
    local okPt = pcall(ff.SetPoint, ff, "CENTER", plateFrame, "CENTER", laneDir * 5, baseY)
    if not okPt then
        ff._plateAnchor = nil
        ff._inUse = nil
        ff:Hide()
        return false
    end
    ff:Show()

    active[#active + 1] = {
        frame = ff,
        spawnAt = nowMono,
        expiresAt = nowMono + FLEE_FLOAT_DURATION,
        baseY = baseY,
        laneDir = laneDir,
        plateAnchor = plateFrame,
    }
    return true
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
        local plateBad = (not rec) or (not rec.plateAnchor) or (not IsPlateAnchorSafe(rec.plateAnchor)) or (not SafePlateNotHidden(rec.plateAnchor))
        if (not plateBad) and rec.plateAnchor.IsVisible then
            local okVis, isVis = pcall(rec.plateAnchor.IsVisible, rec.plateAnchor)
            if okVis and (not (Safe and Safe.IsSecret and Safe.IsSecret(isVis))) and isVis == false then
                plateBad = true
            end
        end
        if (not ff) or nowMono >= (rec.expiresAt or 0) or plateBad then
            if ff then
                ff._plateAnchor = nil
                ff._inUse = nil
                if ff.scaleBox then
                    ff.scaleBox:SetScale(1)
                end
                ff:SetScale(1)
                ff:Hide()
            end
            table.remove(active, idx)
        else
            local elapsed = math.max(0, nowMono - (rec.spawnAt or nowMono))
            local prog = math.min(1.0, elapsed / FLEE_FLOAT_DURATION)
            local scale = ComputeFleePopScale(elapsed)
            local alpha = 1.0
            if elapsed < 0.05 then
                alpha = 0.50 + (0.50 * (elapsed / 0.05))
            elseif prog > 0.64 then
                alpha = math.max(0, (1.0 - prog) / 0.36)
            end
            local yRise = (86 * prog) - (30 * prog * prog)
            local xDrift = (rec.laneDir or 0) * (5 + (22 * prog))

            if ff.scaleBox then
                ff.scaleBox:SetScale(scale)
            end
            ff:SetAlpha(alpha)
            ff:ClearAllPoints()
            local okPt = pcall(ff.SetPoint, ff, "CENTER", rec.plateAnchor, "CENTER", xDrift, (rec.baseY or FLEE_FLOAT_BASE_Y) + yRise)
            if not okPt then
                ff._plateAnchor = nil
                ff._inUse = nil
                ff:Hide()
                table.remove(active, idx)
            else
                idx = idx + 1
            end
        end
    end
    return #active > 0
end

local function SyncFleeBubbles()
    local list = WorldChatBubbles._activeFlees
    local nowMono = (GetTime and GetTime()) or 0
    local hasFloats = SyncFleeFloatingTexts(nowMono)
    local useFloatingMode = WorldChatBubbles:IsMonsterFleeFloatingTextEnabled()
    if type(list) ~= "table" or #list == 0 then
        if WorldChatBubbles._plateFlees then
            for _, pf in pairs(WorldChatBubbles._plateFlees) do
                if pf and pf.Hide then
                    pf._curAnchored = nil
                    if pf.scaleBox then
                        pf.scaleBox:SetScale(1)
                    end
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

    local busyPlates = {}
    if WorldChatBubbles._activeFleeFloats then
        for i = 1, #WorldChatBubbles._activeFleeFloats do
            local af = WorldChatBubbles._activeFleeFloats[i]
            if af and af.plateAnchor and (nowMono - (af.spawnAt or 0)) < FLEE_FLOAT_COOLDOWN then
                busyPlates[af.plateAnchor] = true
            end
        end
    end

    local deadFn = UnitIsDeadOrGhost or UnitIsDead
    local idx = 1
    while idx <= #list do
        local rec = list[idx]
        local deadUnit = rec and rec.unit and deadFn and Safe and Safe.Bool and Safe.Bool(Safe.Call(deadFn, rec.unit)) == true
        if (not rec) or deadUnit or nowMono >= (rec.expiresAt or 0) then
            table.remove(list, idx)
        else
            local unit, plateFrame = ResolveEnemyFleeAnchor(rec.npcLow, rec.npcShortLow, rec.guid, busyPlates)
            local resolvedDead = unit and deadFn and Safe and Safe.Bool and Safe.Bool(Safe.Call(deadFn, unit)) == true
            if resolvedDead then
                table.remove(list, idx)
            else
                rec.unit = unit
                rec.anchor = plateFrame
                if plateFrame then
                    busyPlates[plateFrame] = true
                end
                if useFloatingMode then
                    if rec._pendingFloat and plateFrame then
                        if SpawnRisingFleeText(plateFrame, rec.floatText) then
                            rec._pendingFloat = false
                            hasFloats = true
                        end
                    end
                    if not rec._pendingFloat then
                        table.remove(list, idx)
                    else
                        idx = idx + 1
                    end
                else
                    rec._pendingFloat = false
                    idx = idx + 1
                end
            end
        end
    end
    if #list == 0 and (not hasFloats) then
        ClearAllFleeBubbles()
        return false, false
    end

    local usedAnchor = {}
    local usedPlates = {}
    local needsFast = hasFloats
    if not useFloatingMode then
        for i = 1, #list do
            local rec = list[i]
            local validPlate = rec.anchor and IsPlateAnchorSafe(rec.anchor) and SafePlateNotHidden(rec.anchor)
            if validPlate and (not usedAnchor[rec.anchor]) then
                usedAnchor[rec.anchor] = true
                local age = math.max(0, nowMono - (rec.startedAt or nowMono))
                local rem = (rec.expiresAt or nowMono) - nowMono
                local alpha = (rem < 0.55) and math.max(0, rem / 0.55) or 1.0
                local popScale = ComputeFleePopScale(age)
                if age < 0.19 then
                    needsFast = true
                end
                local pFrame = EnsurePlateFleeText(rec.anchor)
                usedPlates[rec.anchor] = pFrame
                local labelTxt = rec.floatText or L["Fleeing!"]
                if pFrame._lastMsg ~= labelTxt then
                    pFrame._lastMsg = labelTxt
                    ApplyFleeCombatTextStyle(pFrame.txt, FLEE_BASE_FONT_PX)
                    pFrame.txt:SetText(labelTxt)
                    pFrame.txt:SetWidth(0)
                    local tw = (pFrame.txt.GetUnboundedStringWidth and pFrame.txt:GetUnboundedStringWidth()) or pFrame.txt:GetStringWidth() or 120
                    local th = math.max(28, math.ceil(pFrame.txt:GetStringHeight() or 32))
                    local boxW = math.ceil(tw) + 16
                    local boxH = th + 8
                    pFrame:SetSize(boxW, boxH)
                    if pFrame.scaleBox then
                        pFrame.scaleBox:SetSize(boxW, boxH)
                    end
                end
                if pFrame.scaleBox then
                    pFrame.scaleBox:SetScale(popScale)
                end
                pFrame:SetAlpha(alpha)
                if not pFrame._curAnchored then
                    pFrame._curAnchored = true
                    pFrame:ClearAllPoints()
                    local okPt = pcall(pFrame.SetPoint, pFrame, "CENTER", rec.anchor, "CENTER", 0, -4)
                    if not okPt then
                        pFrame._curAnchored = nil
                        pFrame:Hide()
                    end
                end
                if pFrame._curAnchored then
                    pFrame:Show()
                end
            end
        end
    end
    if WorldChatBubbles._plateFlees then
        for plate, pf in pairs(WorldChatBubbles._plateFlees) do
            if pf and pf ~= usedPlates[plate] and pf.Hide then
                pf._curAnchored = nil
                if pf.scaleBox then
                    pf.scaleBox:SetScale(1)
                end
                pf:SetScale(1)
                pf:Hide()
            end
        end
    end
    return (#list > 0 or hasFloats), needsFast
end

local function OnFleeWatcherUpdate(selfFrame, elapsed)
    local step = selfFrame._fastTick and 0.016 or 0.050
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
    if unitToken and unitToken:sub(1, 9) == "nameplate" and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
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
            self._plateFlees[removedPlate]._curAnchored = nil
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
                        if rec.frame.scaleBox then
                            rec.frame.scaleBox:SetScale(1)
                        end
                        rec.frame:ClearAllPoints()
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
    if not ReadBubbleCVarBool("nameplateShowEnemies") then
        if not self._fleePlateHintShownSession then
            self._fleePlateHintShownSession = true
            if ns and ns.Print then
                ns:Print(L["Enemy fleeing alert kept in chat: press V to enable Enemy Nameplates so 'Fleeing!' floats directly over enemies."])
            end
        end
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
    local nowMono = (GetTime and GetTime()) or 0
    local useFloating = self:IsMonsterFleeFloatingTextEnabled()
    local holdSec = useFloating and FLEE_FLOAT_WAIT_SEC or FLEE_BADGE_HOLD_SEC
    local wantFloat = useFloating
    if wantFloat and cleanGuid then
        if fleeFloatLastAt[cleanGuid] and (nowMono - fleeFloatLastAt[cleanGuid]) < FLEE_FLOAT_COOLDOWN then
            wantFloat = false
        else
            local c = 0
            for k, ts in pairs(fleeFloatLastAt) do
                if (nowMono - (ts or 0)) > 15 then
                    fleeFloatLastAt[k] = nil
                else
                    c = c + 1
                end
            end
            if c > 30 then
                wipe(fleeFloatLastAt)
            end
            fleeFloatLastAt[cleanGuid] = nowMono
        end
    end

    self._activeFlees = self._activeFlees or {}
    local list = self._activeFlees
    for i = 1, #list do
        local existing = list[i]
        local sameGuid = existing and cleanGuid and existing.guid == cleanGuid
        local sameInstantRepeat = existing and (not cleanGuid) and (not existing.guid)
            and ((npcLow and existing.npcLow == npcLow) or ((not npcLow) and existing.generic))
            and (nowMono - (existing.lastEventAt or existing.startedAt or 0)) < 0.15
        if sameGuid or sameInstantRepeat then
            existing.text = badgeTxt
            existing.floatText = floatTxt
            existing.npcShortLow = existing.npcShortLow or npcShortLow
            existing.startedAt = existing.startedAt or nowMono
            existing.lastEventAt = nowMono
            existing.expiresAt = nowMono + holdSec
            if wantFloat then
                existing._pendingFloat = true
            end
            UpdateFleeBubblesAndWatcher()
            return
        end
    end
    if #list >= 6 then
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
        lastEventAt = nowMono,
        expiresAt = nowMono + holdSec,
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
    if s and s.moduleChatEnabled == false then
        return false
    end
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

local AFK_WATCH_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_02"
local AFK_DOT_TEX = "Interface\\AddOns\\SocialCentral\\Media\\dot"
local AFK_WHISPER_KEYS = {
    "I'll watch the timeline while you're gone.",
    "No rush — time is literally on our side.",
    "Your future self says to grab some water!",
    "Even bronze dragons pause for a breather.",
}
local AFK_MOTE_SPECS = {
    { x = 0.28, y = 0.22, sz = 3, dx = 10, dy = 24, dur = 4.6, delay = 0.0, r = 1.00, g = 0.84, b = 0.36, peak = 0.72 },
    { x = 0.42, y = 0.16, sz = 2, dx = -6, dy = 20, dur = 5.4, delay = 0.9, r = 0.98, g = 0.68, b = 0.24, peak = 0.60 },
    { x = 0.56, y = 0.26, sz = 3, dx = 8, dy = 22, dur = 4.2, delay = 1.7, r = 0.38, g = 0.88, b = 0.95, peak = 0.58 },
    { x = 0.72, y = 0.18, sz = 2, dx = -9, dy = 26, dur = 5.8, delay = 0.5, r = 1.00, g = 0.82, b = 0.30, peak = 0.66 },
    { x = 0.84, y = 0.28, sz = 3, dx = -5, dy = 20, dur = 4.9, delay = 2.2, r = 0.96, g = 0.64, b = 0.22, peak = 0.55 },
    { x = 0.64, y = 0.34, sz = 2, dx = 11, dy = 18, dur = 3.9, delay = 2.8, r = 1.00, g = 0.88, b = 0.48, peak = 0.68 },
    { x = 0.35, y = 0.38, sz = 2, dx = 7, dy = 17, dur = 5.1, delay = 1.3, r = 0.35, g = 0.84, b = 0.92, peak = 0.48 },
    { x = 0.91, y = 0.20, sz = 2, dx = -8, dy = 24, dur = 6.0, delay = 3.1, r = 1.00, g = 0.78, b = 0.30, peak = 0.62 },
}

local function CreateAfkPulseAg(region, fromA, toA, durSec, startDelay)
    if not (region and region.CreateAnimationGroup) then return nil end
    local ag = region:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local a1 = ag:CreateAnimation("Alpha")
    a1:SetFromAlpha(fromA)
    a1:SetToAlpha(toA)
    a1:SetDuration(durSec)
    a1:SetSmoothing("IN_OUT")
    a1:SetOrder(1)
    if startDelay and startDelay > 0 then
        a1:SetStartDelay(startDelay)
    end
    local a2 = ag:CreateAnimation("Alpha")
    a2:SetFromAlpha(toA)
    a2:SetToAlpha(fromA)
    a2:SetDuration(durSec)
    a2:SetSmoothing("IN_OUT")
    a2:SetOrder(2)
    return ag
end

local function CreateAfkMoteAg(region, spec)
    if not (region and region.CreateAnimationGroup) then return nil end
    local ag = region:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local move = ag:CreateAnimation("Translation")
    move:SetOffset(spec.dx, spec.dy)
    move:SetDuration(spec.dur)
    move:SetSmoothing("IN_OUT")
    move:SetOrder(1)
    if spec.delay and spec.delay > 0 then
        move:SetStartDelay(spec.delay)
    end
    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0.0)
    fadeIn:SetToAlpha(spec.peak)
    fadeIn:SetDuration(spec.dur * 0.40)
    fadeIn:SetSmoothing("OUT")
    fadeIn:SetOrder(1)
    if spec.delay and spec.delay > 0 then
        fadeIn:SetStartDelay(spec.delay)
    end
    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(spec.peak)
    fadeOut:SetToAlpha(0.0)
    fadeOut:SetDuration(spec.dur * 0.60)
    fadeOut:SetSmoothing("IN")
    fadeOut:SetOrder(1)
    fadeOut:SetStartDelay((spec.delay or 0) + (spec.dur * 0.40))
    return ag
end

local function CreateAfkFiligreeCorner(parent, corner, color)
    local h = parent:CreateTexture(nil, "OVERLAY", nil, 3)
    local v = parent:CreateTexture(nil, "OVERLAY", nil, 3)
    h:SetTexture(WHITE8X8)
    v:SetTexture(WHITE8X8)
    h:SetSize(12, 1)
    v:SetSize(1, 12)
    h:SetVertexColor(color[1], color[2], color[3], 0.72)
    v:SetVertexColor(color[1], color[2], color[3], 0.72)
    if corner == "TOPLEFT" then
        h:SetPoint("TOPLEFT", parent, "TOPLEFT", 3, -3)
        v:SetPoint("TOPLEFT", parent, "TOPLEFT", 3, -3)
    elseif corner == "TOPRIGHT" then
        h:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -3, -3)
        v:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -3, -3)
    elseif corner == "BOTTOMLEFT" then
        h:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 3, 3)
        v:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 3, 3)
    else
        h:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -3, 3)
        v:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -3, 3)
    end
    return { h = h, v = v }
end

local function EnsureAfkBannerFrame()
    if WorldChatBubbles._afkBanner then
        return WorldChatBubbles._afkBanner
    end
    local f = CreateFrame("Frame", "SocialCentralAfkBanner", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:Hide()
    f._scNoBlizzHeader = true
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(45)
    f:SetClampedToScreen(true)
    f:SetSize(386, 108)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    f._gpuAnims = {}

    -- 100% opaque obsidian-bronze base + subtle gradient atmosphere (Rule #12)
    local solidBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    solidBg:SetAllPoints()
    solidBg:SetTexture(WHITE8X8)
    solidBg:SetVertexColor(0.06, 0.05, 0.04, 1.0)
    f._solidOpaqueBg = solidBg

    local gradBg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    gradBg:SetPoint("TOPLEFT", 1, -1)
    gradBg:SetPoint("BOTTOMRIGHT", -1, 1)
    gradBg:SetTexture(WHITE8X8)
    f._gradBg = gradBg

    local warmWash = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    warmWash:SetSize(152, 106)
    warmWash:SetPoint("LEFT", f, "LEFT", -18, 0)
    warmWash:SetTexture(TOAST_GLOW_TEX)
    warmWash:SetBlendMode("ADD")
    warmWash:SetVertexColor(0.98, 0.72, 0.22, 0.26)
    f._warmWash = warmWash

    local innerRim = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    innerRim:SetPoint("TOPLEFT", 4, -4)
    innerRim:SetPoint("BOTTOMRIGHT", -4, 4)
    innerRim:EnableMouse(false)
    if innerRim.SetBackdrop then
        innerRim:SetBackdrop({ edgeFile = WHITE8X8, edgeSize = 1 })
        innerRim:SetBackdropBorderColor(0.88, 0.68, 0.26, 0.26)
    end
    f._innerRim = innerRim

    -- Split radiant temporal hairline beam on top (center diamond + fading wings)
    local topWingL = f:CreateTexture(nil, "OVERLAY", nil, 4)
    topWingL:SetHeight(2)
    topWingL:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -1)
    topWingL:SetPoint("RIGHT", f, "TOP", -4, -2)
    topWingL:SetTexture(WHITE8X8)
    f._topWingL = topWingL

    local topWingR = f:CreateTexture(nil, "OVERLAY", nil, 4)
    topWingR:SetHeight(2)
    topWingR:SetPoint("LEFT", f, "TOP", 4, -2)
    topWingR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -1)
    topWingR:SetTexture(WHITE8X8)
    f._topWingR = topWingR

    local topDiamond = f:CreateTexture(nil, "OVERLAY", nil, 5)
    topDiamond:SetSize(7, 7)
    topDiamond:SetPoint("CENTER", f, "TOP", 0, -2)
    topDiamond:SetTexture(WHITE8X8)
    topDiamond:SetBlendMode("ADD")
    topDiamond:SetRotation(math.pi * 0.25)
    topDiamond:SetVertexColor(1.0, 0.90, 0.56, 0.95)
    f._topDiamond = topDiamond

    local topGlowAg = CreateAfkPulseAg(topDiamond, 0.55, 1.0, 1.8, 0)
    if topGlowAg then f._gpuAnims[#f._gpuAnims + 1] = topGlowAg end
    f._pulseAnim = topGlowAg

    -- Soft bronze-to-teal bottom shimmer line
    local botShimmer = f:CreateTexture(nil, "OVERLAY", nil, 3)
    botShimmer:SetHeight(1)
    botShimmer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 1)
    botShimmer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 1)
    botShimmer:SetTexture(WHITE8X8)
    f._botShimmer = botShimmer

    local botAg = CreateAfkPulseAg(botShimmer, 0.28, 0.80, 2.4, 0.9)
    if botAg then f._gpuAnims[#f._gpuAnims + 1] = botAg end

    -- Corner filigree ticks
    local filCol = { 0.95, 0.76, 0.30 }
    f._corners = {
        CreateAfkFiligreeCorner(f, "TOPLEFT", filCol),
        CreateAfkFiligreeCorner(f, "TOPRIGHT", filCol),
        CreateAfkFiligreeCorner(f, "BOTTOMLEFT", filCol),
        CreateAfkFiligreeCorner(f, "BOTTOMRIGHT", filCol),
    }

    -- 8 ultra-light drifting "Sands of Time" GPU motes (zero Lua OnUpdate)
    f._motes = {}
    for i = 1, #AFK_MOTE_SPECS do
        local sp = AFK_MOTE_SPECS[i]
        local mote = f:CreateTexture(nil, "ARTWORK", nil, 0)
        mote:SetSize(sp.sz + 2, sp.sz + 2)
        mote:SetTexture(AFK_DOT_TEX)
        mote:SetBlendMode("ADD")
        mote:SetVertexColor(sp.r, sp.g, sp.b, 1.0)
        mote:SetAlpha(0.0)
        mote._relX = sp.x
        mote._relY = sp.y
        mote:SetPoint("CENTER", f, "BOTTOMLEFT", math.floor(386 * sp.x), math.floor(108 * sp.y))
        local mAg = CreateAfkMoteAg(mote, sp)
        if mAg then f._gpuAnims[#f._gpuAnims + 1] = mAg end
        f._motes[i] = mote
    end

    -- Left hero pedestal: breathing temporal aura + Chromie 3D medallion (fallback watch icon when Chromie disabled)
    local halo = f:CreateTexture(nil, "ARTWORK", nil, 1)
    halo:SetSize(108, 108)
    halo:SetPoint("LEFT", f, "LEFT", -2, 0)
    halo:SetTexture(TOAST_GLOW_TEX)
    halo:SetBlendMode("ADD")
    halo:SetVertexColor(1.0, 0.78, 0.28, 0.45)
    f._heroHalo = halo

    if halo.CreateAnimationGroup then
        local hAg = halo:CreateAnimationGroup()
        hAg:SetLooping("REPEAT")
        local hA1 = hAg:CreateAnimation("Alpha")
        hA1:SetFromAlpha(0.26)
        hA1:SetToAlpha(0.56)
        hA1:SetDuration(2.2)
        hA1:SetSmoothing("IN_OUT")
        hA1:SetOrder(1)
        local hA2 = hAg:CreateAnimation("Alpha")
        hA2:SetFromAlpha(0.56)
        hA2:SetToAlpha(0.26)
        hA2:SetDuration(2.2)
        hA2:SetSmoothing("IN_OUT")
        hA2:SetOrder(2)
        local hS1 = hAg:CreateAnimation("Scale")
        if hS1.SetOrigin then pcall(hS1.SetOrigin, hS1, "CENTER", 0, 0) end
        if hS1.SetScaleFrom then pcall(hS1.SetScaleFrom, hS1, 0.93, 0.93) elseif hS1.SetScale then pcall(hS1.SetScale, hS1, 1.07, 1.07) end
        if hS1.SetScaleTo then pcall(hS1.SetScaleTo, hS1, 1.07, 1.07) end
        hS1:SetDuration(2.2)
        hS1:SetSmoothing("IN_OUT")
        hS1:SetOrder(1)
        local hS2 = hAg:CreateAnimation("Scale")
        if hS2.SetOrigin then pcall(hS2.SetOrigin, hS2, "CENTER", 0, 0) end
        if hS2.SetScaleFrom then pcall(hS2.SetScaleFrom, hS2, 1.07, 1.07) elseif hS2.SetScale then pcall(hS2.SetScale, hS2, 0.93, 0.93) end
        if hS2.SetScaleTo then pcall(hS2.SetScaleTo, hS2, 0.93, 0.93) end
        hS2:SetDuration(2.2)
        hS2:SetSmoothing("IN_OUT")
        hS2:SetOrder(2)
        f._gpuAnims[#f._gpuAnims + 1] = hAg
    end

    if Theme and Theme.CreateChromiePortraitMedallion then
        local port = Theme:CreateChromiePortraitMedallion(f, {
            size = 78,
            interactive = false,
            showNamePill = false,
        })
        port:SetPoint("LEFT", f, "LEFT", 13, 0)
        port:SetFrameLevel((f:GetFrameLevel() or 45) + 4)
        f.chromiePort = port
        halo:ClearAllPoints()
        halo:SetPoint("CENTER", port, "CENTER", 0, 0)
    else
        local iconBox = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        iconBox:SetSize(64, 64)
        iconBox:SetPoint("LEFT", f, "LEFT", 16, 0)
        iconBox:EnableMouse(false)
        local ico = iconBox:CreateTexture(nil, "OVERLAY", nil, 2)
        ico:SetSize(48, 48)
        ico:SetPoint("CENTER", iconBox, "CENTER", 0, 0)
        ico:SetTexture(AFK_WATCH_ICON)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.iconBox = iconBox
        f.ico = ico
    end

    -- Top-right controls: [?] and [X]
    local closeBtn = (Theme and Theme.CreateCloseButton and Theme:CreateCloseButton(f, { size = 18 }))
        or (Theme and Theme.CreateButton and Theme:CreateButton(f, 18, 18, "X", "default"))
        or CreateFrame("Button", nil, f)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, -9)
    closeBtn:SetFrameLevel((f:GetFrameLevel() or 45) + 12)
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
            L["Displays an atmospheric Bronze Dragonflight AFK card with Chromie's 3D portrait, drifting golden sands, a live stopwatch, your custom '/afk' note, and rotating time whispers (replaces repetitive chat lines with lightweight GPU animations)."],
            L["Drag anywhere to reposition (saved per resolution). Type '/afk reason' to display a custom note, move/type '/afk' to return, or click [X] to hide temporarily. Toggle anytime in Settings > Chat."],
            16
        )
        helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
        helpBtn:SetFrameLevel((f:GetFrameLevel() or 45) + 12)
        f.helpBtn = helpBtn
    end

    local leftReserve = (f.chromiePort and 105) or 94
    local watchIco = f:CreateTexture(nil, "OVERLAY", nil, 4)
    watchIco:SetSize(13, 13)
    watchIco:SetTexture(AFK_WATCH_ICON)
    watchIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    watchIco:SetPoint("TOPLEFT", f, "TOPLEFT", leftReserve, -14)
    f.watchIco = watchIco

    local eyebrowFont = (Theme and Theme.GetFontObject and Theme:GetFontObject("small")) or "GameFontHighlightSmall"
    local eyebrowTxt = f:CreateFontString(nil, "OVERLAY", eyebrowFont)
    eyebrowTxt:SetJustifyH("LEFT")
    eyebrowTxt:SetWordWrap(false)
    eyebrowTxt:SetPoint("LEFT", watchIco, "RIGHT", 5, 0)
    eyebrowTxt:SetPoint("RIGHT", f.helpBtn or f.closeBtn, "LEFT", -6, 0)
    eyebrowTxt:SetTextColor(0.98, 0.80, 0.32, 1.0)
    f.eyebrowTxt = eyebrowTxt

    local titleFont = (Theme and Theme.GetFontObject and Theme:GetFontObject("header")) or "GameFontNormalLarge"
    local timerTxt = f:CreateFontString(nil, "OVERLAY", titleFont)
    timerTxt:SetJustifyH("LEFT")
    timerTxt:SetWordWrap(false)
    timerTxt:SetShadowColor(0, 0, 0, 0.92)
    timerTxt:SetShadowOffset(1, -1)
    timerTxt:SetPoint("TOPLEFT", watchIco, "BOTTOMLEFT", 0, -2)
    timerTxt:SetTextColor(1.0, 0.96, 0.84, 1.0)
    f.timerTxt = timerTxt

    local noteFont = (Theme and Theme.GetFontObject and Theme:GetFontObject("small")) or "GameFontHighlightSmall"
    local noteTxt = f:CreateFontString(nil, "OVERLAY", noteFont)
    noteTxt:SetJustifyH("LEFT")
    noteTxt:SetWordWrap(true)
    noteTxt:SetPoint("TOPLEFT", timerTxt, "BOTTOMLEFT", 0, -2)
    noteTxt:SetTextColor(0.95, 0.88, 0.68, 1.0)
    noteTxt:Hide()
    f.noteTxt = noteTxt

    local sep = f:CreateTexture(nil, "OVERLAY", nil, 2)
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", timerTxt, "BOTTOMLEFT", 0, -6)
    sep:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    sep:SetTexture(WHITE8X8)
    f._sep = sep

    local whisperTxt = f:CreateFontString(nil, "OVERLAY", noteFont)
    whisperTxt:SetJustifyH("LEFT")
    whisperTxt:SetWordWrap(true)
    whisperTxt:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -5)
    whisperTxt:SetTextColor(0.78, 0.84, 0.90, 0.92)
    f.whisperTxt = whisperTxt

    local hintTxt = f:CreateFontString(nil, "OVERLAY", noteFont)
    hintTxt:SetJustifyH("LEFT")
    hintTxt:SetWordWrap(false)
    hintTxt:SetPoint("TOPLEFT", whisperTxt, "BOTTOMLEFT", 0, -2)
    hintTxt:SetTextColor(0.62, 0.68, 0.76, 0.88)
    hintTxt:SetText(L["Move or type /afk to return"])
    f.hintTxt = hintTxt

    if Theme and Theme.MakeMovable then
        Theme:MakeMovable(f, {
            key = "afk_banner",
            allowLockedRestore = true,
            onReset = function(w)
                w:ClearAllPoints()
                w:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
            end,
        })
        if not (Theme.GetSavedWindowPosition and Theme:GetSavedWindowPosition("afk_banner")) then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
        end
    end

    f:HookScript("OnHide", function(selfF)
        if WorldChatBubbles._afkTicker and WorldChatBubbles._afkTicker.Cancel then
            WorldChatBubbles._afkTicker:Cancel()
        end
        WorldChatBubbles._afkTicker = nil
        if selfF._gpuAnims then
            for i = 1, #selfF._gpuAnims do
                local ag = selfF._gpuAnims[i]
                if ag and ag.Stop then
                    pcall(ag.Stop, ag)
                end
            end
        end
        if selfF.chromiePort and selfF.chromiePort.Clear then
            selfF.chromiePort:Clear()
        end
    end)

    WorldChatBubbles._afkBanner = f
    return f
end

local function ApplyAfkGpuAnims(f, play)
    if not (f and f._gpuAnims) then return end
    for i = 1, #f._gpuAnims do
        local ag = f._gpuAnims[i]
        if ag then
            if play then
                if ag.IsPlaying and not ag:IsPlaying() and ag.Play then
                    pcall(ag.Play, ag)
                end
            else
                if ag.Stop then
                    pcall(ag.Stop, ag)
                end
            end
        end
    end
end

local function RepositionAfkMotes(f, w, h)
    if not (f and f._motes) then return end
    for i = 1, #f._motes do
        local m = f._motes[i]
        if m then
            m:ClearAllPoints()
            m:SetPoint("CENTER", f, "BOTTOMLEFT", math.floor(w * m._relX), math.floor(h * m._relY))
        end
    end
end

local function LayoutAndStyleAfkBanner(tickerOnly)
    local f = WorldChatBubbles._afkBanner
    if not f then return end

    local pal = (Theme and Theme.GetPalette and Theme:GetPalette()) or nil
    local pKey = tostring(pal and pal.key or "dark")
    local chromieOn = (not Theme or not Theme.IsChromieAddonEnabled or Theme:IsChromieAddonEnabled()) == true
    local fPath, fSize, fFlags = nil, nil, nil
    if Theme and Theme.GetAddonChatFontSpec then
        fPath, fSize, fFlags = Theme:GetAddonChatFontSpec()
    end
    local styleSig = pKey .. ":" .. tostring(fPath or "") .. ":" .. tostring(fSize or 0) .. ":" .. tostring(fFlags or "") .. ":" .. (chromieOn and "1" or "0")
    local needStyle = (not tickerOnly) or (f._afkThemeSig ~= styleSig)
    if needStyle then
        f._afkThemeSig = styleSig
        local acc = (pal and pal.accent) or { 0.96, 0.74, 0.24 }
        local gc = (pal and (pal.textGold or pal.accent)) or { 1.0, 0.84, 0.34 }
        local mc = (pal and pal.textMuted) or { 0.66, 0.72, 0.80 }
        local isBlizz = (pKey == "blizzard")
        local isDark = (pKey == "dark")

        if f.SetBackdrop then
            f:SetBackdrop({ edgeFile = WHITE8X8, edgeSize = 1 })
            f:SetBackdropBorderColor(acc[1], acc[2], acc[3], isBlizz and 0.82 or 0.90)
        end
        if f._solidOpaqueBg then
            if isDark then
                f._solidOpaqueBg:SetVertexColor(0.055, 0.068, 0.095, 1.0)
            elseif isBlizz then
                f._solidOpaqueBg:SetVertexColor(0.055, 0.048, 0.040, 1.0)
            else
                f._solidOpaqueBg:SetVertexColor(0.075, 0.060, 0.042, 1.0)
            end
        end
        if f._gradBg and Theme and Theme.ApplySafeGradient then
            if isDark then
                Theme:ApplySafeGradient(f._gradBg, "VERTICAL", 0.05, 0.065, 0.095, 0.96, 0.14, 0.125, 0.10, 0.96)
            elseif isBlizz then
                Theme:ApplySafeGradient(f._gradBg, "VERTICAL", 0.05, 0.042, 0.032, 0.96, 0.165, 0.122, 0.068, 0.96)
            else
                Theme:ApplySafeGradient(f._gradBg, "VERTICAL", 0.065, 0.052, 0.036, 0.96, 0.20, 0.145, 0.078, 0.96)
            end
        end
        if f._innerRim and f._innerRim.SetBackdropBorderColor then
            f._innerRim:SetBackdropBorderColor(gc[1], gc[2], gc[3], 0.28)
        end
        if Theme and Theme.ApplySafeGradient then
            if f._topWingL then
                Theme:ApplySafeGradient(f._topWingL, "HORIZONTAL", gc[1], gc[2], gc[3], 0.0, gc[1], gc[2], gc[3], 0.95)
            end
            if f._topWingR then
                Theme:ApplySafeGradient(f._topWingR, "HORIZONTAL", gc[1], gc[2], gc[3], 0.95, gc[1], gc[2], gc[3], 0.0)
            end
            if f._botShimmer then
                Theme:ApplySafeGradient(f._botShimmer, "HORIZONTAL", 0.34, 0.84, 0.92, 0.0, gc[1], gc[2], gc[3], 0.65)
            end
            if f._sep then
                Theme:ApplySafeGradient(f._sep, "HORIZONTAL", gc[1], gc[2], gc[3], 0.62, gc[1], gc[2], gc[3], 0.0)
            end
        end
        if f._topDiamond then
            f._topDiamond:SetVertexColor(1.0, 0.92, 0.62, 0.95)
        end
        if f._corners then
            for _, c in ipairs(f._corners) do
                c.h:SetVertexColor(gc[1], gc[2], gc[3], 0.78)
                c.v:SetVertexColor(gc[1], gc[2], gc[3], 0.78)
            end
        end
        if f.eyebrowTxt then
            f.eyebrowTxt:SetTextColor(gc[1], gc[2], gc[3], 1.0)
        end
        if f.hintTxt then
            f.hintTxt:SetTextColor(mc[1], mc[2], mc[3], 0.90)
        end
        if f.helpBtn and f.helpBtn.RefreshTheme then
            f.helpBtn:RefreshTheme()
        end
        if fPath and fSize then
            f.eyebrowTxt:SetFont(fPath, math.max(10, math.min(13, fSize - 2)), fFlags or "")
            f.timerTxt:SetFont(fPath, math.max(24, math.min(30, fSize + 13)), (fFlags and fFlags ~= "") and fFlags or "OUTLINE")
            f.noteTxt:SetFont(fPath, math.max(11, math.min(14, fSize - 1)), fFlags or "")
            f.whisperTxt:SetFont(fPath, math.max(10, math.min(13, fSize - 2)), fFlags or "")
            f.hintTxt:SetFont(fPath, math.max(10, math.min(12, fSize - 3)), fFlags or "")
        else
            local baseF = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
            pcall(f.timerTxt.SetFont, f.timerTxt, baseF, 26, "OUTLINE")
        end
    end

    local eyebrowStr = string.upper(L["Away (AFK)"])
    if chromieOn then
        eyebrowStr = eyebrowStr .. "  |cff47d7ea·  " .. L["Sands of Time"] .. "|r"
    end
    local eyebrowChanged = (f._lastEyebrowStr ~= eyebrowStr)
    if eyebrowChanged then
        f._lastEyebrowStr = eyebrowStr
        f.eyebrowTxt:SetText(eyebrowStr)
    end

    local enteredAt = WorldChatBubbles._afkEnteredAt or time()
    local elapsedSec = math.max(0, time() - enteredAt)
    local elapsedStr = FormatAfkElapsedText(elapsedSec)
    local elapsedChanged = (f._lastElapsedStr ~= elapsedStr)
    local elapsedLenChanged = (#elapsedStr ~= (f._lastElapsedLen or -1))
    if elapsedChanged then
        f._lastElapsedStr = elapsedStr
        f._lastElapsedLen = #elapsedStr
        f.timerTxt:SetText(elapsedStr)
    end

    local reason = WorldChatBubbles._afkCustomReason
    local hasReason = (type(reason) == "string" and reason ~= "" and not IsDefaultAfkReason(reason))
    local noteStr = hasReason and ('"' .. reason .. '"') or ""
    local noteChanged = (f._lastNoteStr ~= noteStr)
    if noteChanged then
        f._lastNoteStr = noteStr
        if hasReason then
            f.noteTxt:SetText(noteStr)
            f.noteTxt:Show()
            f._sep:ClearAllPoints()
            f._sep:SetPoint("TOPLEFT", f.noteTxt, "BOTTOMLEFT", 0, -6)
            f._sep:SetPoint("RIGHT", f, "RIGHT", -16, 0)
        else
            f.noteTxt:Hide()
            f.noteTxt:SetText("")
            f._sep:ClearAllPoints()
            f._sep:SetPoint("TOPLEFT", f.timerTxt, "BOTTOMLEFT", 0, -6)
            f._sep:SetPoint("RIGHT", f, "RIGHT", -16, 0)
        end
    end

    local whisperIdx = (math.floor(elapsedSec / 25) % #AFK_WHISPER_KEYS) + 1
    local whisperStr = chromieOn and L[AFK_WHISPER_KEYS[whisperIdx]] or ""
    local whisperChanged = (f._lastWhisperStr ~= whisperStr)
    if whisperChanged then
        f._lastWhisperStr = whisperStr
        if chromieOn then
            f.whisperTxt:SetText(whisperStr)
            f.whisperTxt:Show()
            f.hintTxt:ClearAllPoints()
            f.hintTxt:SetPoint("TOPLEFT", f.whisperTxt, "BOTTOMLEFT", 0, -2)
        else
            f.whisperTxt:Hide()
            f.whisperTxt:SetText("")
            f.hintTxt:ClearAllPoints()
            f.hintTxt:SetPoint("TOPLEFT", f._sep, "BOTTOMLEFT", 0, -5)
        end
    end

    if needStyle or eyebrowChanged or elapsedLenChanged or noteChanged or whisperChanged then
        local leftReserve = (f.chromiePort and 105) or 94
        local rightPad = 20
        f.timerTxt:SetWidth(0)
        f.noteTxt:SetWidth(0)
        f.whisperTxt:SetWidth(0)
        f.hintTxt:SetWidth(0)
        local wEye = ((f.eyebrowTxt.GetUnboundedStringWidth and f.eyebrowTxt:GetUnboundedStringWidth()) or f.eyebrowTxt:GetStringWidth() or 120) + 56
        local wTim = (f.timerTxt.GetUnboundedStringWidth and f.timerTxt:GetUnboundedStringWidth()) or f.timerTxt:GetStringWidth() or 90
        local wNote = hasReason and ((f.noteTxt.GetUnboundedStringWidth and f.noteTxt:GetUnboundedStringWidth()) or f.noteTxt:GetStringWidth() or 120) or 0
        local wWhisp = chromieOn and ((f.whisperTxt.GetUnboundedStringWidth and f.whisperTxt:GetUnboundedStringWidth()) or f.whisperTxt:GetStringWidth() or 180) or 0
        local wHint = (f.hintTxt.GetUnboundedStringWidth and f.hintTxt:GetUnboundedStringWidth()) or f.hintTxt:GetStringWidth() or 160
        local textW = math.min(340, math.max(228, math.ceil(math.max(wEye, wTim, wNote, wWhisp, wHint))))

        f.timerTxt:SetWidth(textW)
        if hasReason then f.noteTxt:SetWidth(textW) end
        if chromieOn then f.whisperTxt:SetWidth(textW) end
        f.hintTxt:SetWidth(textW)

        local hEye = math.max(14, math.ceil(f.eyebrowTxt:GetStringHeight() or 14))
        local hTim = math.max(26, math.ceil(f.timerTxt:GetStringHeight() or 26))
        local hNote = hasReason and (math.max(13, math.ceil(f.noteTxt:GetStringHeight() or 13)) + 2) or 0
        local hWhisp = chromieOn and (math.max(13, math.ceil(f.whisperTxt:GetStringHeight() or 13)) + 2) or 0
        local hHint = math.max(12, math.ceil(f.hintTxt:GetStringHeight() or 12))
        local boxW = math.max(368, leftReserve + textW + rightPad)
        local boxH = math.max(106, 14 + hEye + 2 + hTim + hNote + 12 + hWhisp + hHint + 14)

        if math.abs((f:GetWidth() or 0) - boxW) > 1 or math.abs((f:GetHeight() or 0) - boxH) > 1 then
            f:SetSize(boxW, boxH)
            RepositionAfkMotes(f, boxW, boxH)
        end
        if f:IsShown() and (not f._scDragging) and Theme and Theme.ClampFrameToScreen then
            Theme:ClampFrameToScreen(f, 8)
        end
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
        ApplyAfkGpuAnims(f, false)
        if f.chromiePort and f.chromiePort.Clear then
            f.chromiePort:Clear()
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
    local wasHidden = not f:IsShown()
    if wasHidden then
        local restored = Theme and Theme.RestoreWindowPosition and Theme:RestoreWindowPosition(f, "afk_banner", false, { allowLockedRestore = true })
        if not restored then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
        end
        f:Show()
    end
    if f.chromiePort then
        if f.chromiePort.SyncLevels then
            f.chromiePort:SyncLevels()
        end
        local chromieOn = (not Theme or not Theme.IsChromieAddonEnabled or Theme:IsChromieAddonEnabled()) == true
        if chromieOn and (wasHidden or (f.chromiePort.model and not f.chromiePort.model._loadedOk)) then
            if f.chromiePort.LoadModel then
                f.chromiePort:LoadModel()
            end
        elseif not chromieOn and f.chromiePort.Clear then
            f.chromiePort:Clear()
        end
    end
    ApplyAfkGpuAnims(f, true)
    if not self._afkTicker and C_Timer and C_Timer.NewTicker then
        self._afkTicker = C_Timer.NewTicker(1.0, function()
            if not WorldChatBubbles._afkActive or not WorldChatBubbles:IsPlayerAfkBannerEnabled() or WorldChatBubbles._afkDismissedSession then
                WorldChatBubbles:HidePlayerAfkBanner()
                return
            end
            LayoutAndStyleAfkBanner(true)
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
            if self._plateFlees then
                for _, pf in pairs(self._plateFlees) do
                    if pf then pf._lastMsg = nil end
                end
            end
            UpdateFleeBubblesAndWatcher()
        end
    end
    if forceRestyle and self._afkBanner then
        self._afkBanner._afkThemeSig = nil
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
            recentSpeechCount = 0
        else
            recentSpeechCount = c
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
        if ((not self._activeFlees) or #self._activeFlees == 0)
            and ((not self._activeFleeFloats) or #self._activeFleeFloats == 0)
        then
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
        if cvarName == "nameplateShowEnemies" then
            enemyPlateCheckCacheAt = -1
            if WorldChatBubbles._activeFlees and #WorldChatBubbles._activeFlees > 0 then
                UpdateFleeBubblesAndWatcher()
            end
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
        wipe(fleeFloatLastAt)
        ClearAllFleeBubbles()
        RestoreAllBubbles()
        recentSpeech = {}
        recentSpeechCount = 0
        enemyPlateCheckCacheAt = -1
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
