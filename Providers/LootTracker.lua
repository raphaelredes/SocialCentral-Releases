local ADDON_NAME, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat

-- Group Loot & Split-Piece Tracker engine for WoW: Forever (16001).
-- Records who looted, won, crafted, or received via trade each item in your group:
--   * Captures white/quest/chest items (e.g. Uldaman's Shaft of Tsol + Gni'kiv Medallion)
--     that bypass Blizzard's Need/Greed roll bar, alongside rolled gear and dungeon keys.
--   * Detects split combinable pieces held by different party members and emits local alerts
--     + 1-click polite /p draft builders (never automated chat spam).
--   * Fully opt-in via Esc -> AddOns (SocialCentral_Loot), Chromie intro prompt,
--     and Settings -> General & Tools -> Group Loot Tracker.
local LootTracker = {
    initialized = false,
    _eventsActive = false,
    _lootPatterns = nil,
    _pendingFirstPromptBuffer = {},
    _pendingPromptQueued = false,
    _sessionCache = nil,
    _bagScanQueued = false,
    _lastBagScanAt = 0,
    _lastBossName = nil,
    _lastBossAt = 0,
    _notifiedStates = {},
    _activeTrade = nil,
    _pendingClosingTrade = nil,
    _bagHeldMap = {},
    _bagResultsMap = {},
}
ns.LootTracker = LootTracker
table.insert(ns.modules, LootTracker)

local CItemInstantFn = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local CItemNameFn = C_Item and C_Item.GetItemNameByID
local CItemIconFn = C_Item and C_Item.GetItemIconByID
local CItemQualityFn = C_Item and C_Item.GetItemQualityByID
local CItemReqLoadFn = C_Item and C_Item.RequestLoadItemDataByID

local GetContNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local GetContItemID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
local GetContItemLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink

local ITEM_CLASS_KEY = (Enum and Enum.ItemClass and Enum.ItemClass.Key) or 13
local MAX_SESSION_ITEMS = 80
local MAX_PENDING_BUFFER = 16
local BAG_SCAN_MIN_INTERVAL = 0.75

-- Curated catalog of split combinable dungeon quest sets & single-holder keys.
local SPLIT_SET_DEFS = {
    {
        id = "uldaman_prehistoria",
        titleKey = "Uldaman: Staff of Prehistoria",
        zoneKey = "Uldaman",
        purposeKey = "Awakens Ironaya and opens the Hidden Chamber.",
        resultItemID = 7733,
        resultNameKey = "Staff of Prehistoria",
        resultNameHints = {
            "staff of prehistoria",
            "cajado da pre-historia",
            "cajado da pré-história",
            "cetro de la prehistoria",
            "baston de prehistoria",
            "bastón de prehistoria",
        },
        samePlayerRequired = true,
        parts = {
            {
                itemID = 7741,
                nameKey = "The Shaft of Tsol",
                sourceKey = "Revelosh",
                nameHints = { "shaft of tsol", "haste de tsol", "vara de tsol", "baston de tsol", "bastón de tsol" },
            },
            {
                itemID = 7740,
                nameKey = "Gni'kiv Medallion",
                sourceKey = "Baelog's Chest",
                nameHints = { "gni'kiv medallion", "medalhao de gni'kiv", "medalhão de gni'kiv", "medallon de gni'kiv", "medallón de gni'kiv", "amulet of gni'kiv" },
            },
        },
    },
    {
        id = "maraudon_scepter",
        titleKey = "Maraudon: Scepter of Celebras",
        zoneKey = "Maraudon",
        purposeKey = "Unlocks the direct portal shortcut to Earth Song Falls.",
        resultItemID = 17191,
        resultNameKey = "Scepter of Celebras",
        resultNameHints = { "scepter of celebras", "cetro de celebras" },
        samePlayerRequired = true,
        parts = {
            {
                itemID = 17702,
                nameKey = "Celebrian Rod",
                sourceKey = "Noxxion",
                nameHints = { "celebrian rod", "bastao celebriano", "bastão celebriano", "vara celedrina" },
            },
            {
                itemID = 17703,
                nameKey = "Celebrian Diamond",
                sourceKey = "Lord Vyletongue",
                nameHints = { "celebrian diamond", "diamante celebriano", "diamante celedrino" },
            },
        },
    },
    {
        id = "ubrs_seal",
        titleKey = "Blackrock Spire: Seal of Ascension",
        zoneKey = "Blackrock Spire",
        purposeKey = "Attunes and opens the doors into Upper Blackrock Spire.",
        resultItemID = 12344,
        resultNameKey = "Seal of Ascension",
        resultNameHints = { "seal of ascension", "selo da ascensao", "selo da ascensão", "sello de ascension", "sello de ascensión" },
        samePlayerRequired = true,
        parts = {
            {
                itemID = 12219,
                nameKey = "Unadorned Seal of Ascension",
                sourceKey = "LBRS Enemies",
                nameHints = { "unadorned seal of ascension", "selo da ascensao desadornado", "selo da ascensão desadornado", "sello de ascension sin adornos", "sello de ascensión sin adornos" },
            },
            {
                itemID = 12336,
                nameKey = "Gemstone of Spirestone",
                sourceKey = "Highlord Omokk",
                nameHints = { "gemstone of spirestone", "gem of spirestone", "gema de pico da lanca", "gema de cumbrerroca" },
            },
            {
                itemID = 12335,
                nameKey = "Gemstone of Smolderthorn",
                sourceKey = "War Master Voone",
                nameHints = { "gemstone of smolderthorn", "gem of smolderthorn", "gema de espinhorubra", "gema de ardiente" },
            },
            {
                itemID = 12337,
                nameKey = "Gemstone of Bloodaxe",
                sourceKey = "Overlord Wyrmthalak",
                nameHints = { "gemstone of bloodaxe", "gem of bloodaxe", "gema do machado sangrento", "gema de hacha de sangre" },
            },
        },
    },
    {
        id = "diremaul_gordok",
        titleKey = "Dire Maul North: Gordok Keys",
        zoneKey = "Dire Maul",
        purposeKey = "Unlocks inner doors and knot shackles during Tribute runs.",
        resultItemID = nil,
        samePlayerRequired = false,
        parts = {
            { itemID = 18266, nameKey = "Gordok Courtyard Key", sourceKey = "Fengus's Chest", nameHints = { "gordok courtyard key" } },
            { itemID = 18268, nameKey = "Gordok Inner Door Key", sourceKey = "Guard Mol'dar", nameHints = { "gordok inner door key" } },
            { itemID = 18250, nameKey = "Gordok Shackle Key", sourceKey = "Gordok Ogres", nameHints = { "gordok shackle key" } },
        },
    },
    {
        id = "tbc_arcatraz_key",
        titleKey = "Tempest Keep: Key to the Arcatraz",
        zoneKey = "Tempest Keep",
        purposeKey = "Unlocks the Arcatraz wing inside Tempest Keep.",
        resultItemID = 31084,
        resultNameKey = "Key to the Arcatraz",
        resultNameHints = { "key to the arcatraz" },
        samePlayerRequired = true,
        parts = {
            { itemID = 31085, nameKey = "Top Shard of the Arcatraz Key", sourceKey = "The Botanica", nameHints = { "top shard of the arcatraz key" } },
            { itemID = 31086, nameKey = "Bottom Shard of the Arcatraz Key", sourceKey = "The Mechanar", nameHints = { "bottom shard of the arcatraz key" } },
        },
    },
}

-- Map-interactive keys, boss-summoning triggers, and dungeon gate progression items.
local SINGLE_KEY_DEFS = {
    [6893] = { nameKey = "Workshop Key", zoneKey = "Gnomeregan", noteKey = "Opens Gnomeregan back entrance shortcut", nameHints = { "workshop key", "chave da oficina", "llave del taller" } },
    [7146] = { nameKey = "The Scarlet Key", zoneKey = "Scarlet Monastery", noteKey = "Opens Armory, Cathedral & Stratholme Live", nameHints = { "the scarlet key", "a chave escarlate", "la llave escarlata" } },
    [9240] = { nameKey = "Mallet of Zul'Farrak", zoneKey = "Zul'Farrak", noteKey = "Summons Gahz'rilla at the Gong", nameHints = { "mallet of zul'farrak", "malho de zul'farrak", "mazo de zul'farrak" } },
    [9241] = { nameKey = "Sacred Mallet", zoneKey = "The Hinterlands", noteKey = "Charge at Jintha'Alor altar for Zul'Farrak", nameHints = { "sacred mallet", "malho sagrado", "mazo sagrado" } },
    [10662] = { nameKey = "Egg of Hakkar", zoneKey = "Sunken Temple", noteKey = "Charge at the brazier to summon Avatar of Hakkar", nameHints = { "egg of hakkar", "ovo de hakkar", "huevo de hakkar" } },
    [10663] = { nameKey = "Filled Egg of Hakkar", zoneKey = "Sunken Temple", noteKey = "Summons Avatar of Hakkar in Sunken Temple", nameHints = { "filled egg of hakkar", "ovo de hakkar preenchido", "huevo de hakkar lleno" } },
    [10818] = { nameKey = "Yeh'kinya's Scroll", zoneKey = "Sunken Temple", noteKey = "Summons Avatar of Hakkar", nameHints = { "yeh'kinya's scroll", "pergaminho de yeh'kinya", "pergamino de yeh'kinya" } },
    [11000] = { nameKey = "Shadowforge Key", zoneKey = "Blackrock Depths", noteKey = "Opens main inner gates & shortcuts in BRD", nameHints = { "shadowforge key", "chave da umbraforja", "llave de forjatiniebla" } },
    [11078] = { nameKey = "Relic Coffer Key", zoneKey = "Blackrock Depths", noteKey = "Unlocks Black Vault coffers in BRD", nameHints = { "relic coffer key", "chave do cofre de reliquias", "chave do cofre de relíquias", "llave de arca de reliquias" } },
    [11140] = { nameKey = "Prison Cell Key", zoneKey = "Blackrock Depths", noteKey = "Opens prison doors inside BRD", nameHints = { "prison cell key", "chave da cela da prisao", "chave da cela da prisão", "llave de celda de prision" } },
    [11885] = { nameKey = "Shadowforge Torch", zoneKey = "Blackrock Depths", noteKey = "Lights the Lyceum braziers to open Magmus and Emperor door.", nameHints = { "shadowforge torch", "tocha da umbraforja", "antorcha de forjatiniebla" } },
    [12382] = { nameKey = "Key to the City", zoneKey = "Stratholme", noteKey = "Opens Service Gate to Undead Stratholme", nameHints = { "key to the city", "chave da cidade", "llave de la ciudad" } },
    [12534] = { nameKey = "Roughshod Pike", zoneKey = "Lower Blackrock Spire", noteKey = "Summons Urok Doomhowl at Urok's Tribute Pile.", nameHints = { "roughshod pike", "pique bruto", "pica tosca" } },
    [13302] = { nameKey = "Market Row Postbox Key", zoneKey = "Stratholme", noteKey = "Opens Stratholme postbox and summons Postmaster Malown.", nameHints = { "market row postbox key" } },
    [13303] = { nameKey = "Crusaders' Square Postbox Key", zoneKey = "Stratholme", noteKey = "Opens Stratholme postbox and summons Postmaster Malown.", nameHints = { "crusaders' square postbox key" } },
    [13304] = { nameKey = "Festival Lane Postbox Key", zoneKey = "Stratholme", noteKey = "Opens Stratholme postbox and summons Postmaster Malown.", nameHints = { "festival lane postbox key" } },
    [13305] = { nameKey = "Elders' Square Postbox Key", zoneKey = "Stratholme", noteKey = "Opens Stratholme postbox and summons Postmaster Malown.", nameHints = { "elders' square postbox key" } },
    [13306] = { nameKey = "King's Square Postbox Key", zoneKey = "Stratholme", noteKey = "Opens Stratholme postbox and summons Postmaster Malown.", nameHints = { "king's square postbox key" } },
    [13307] = { nameKey = "Fras Siabi's Postbox Key", zoneKey = "Stratholme", noteKey = "Opens Stratholme postbox and summons Postmaster Malown.", nameHints = { "fras siabi's postbox key" } },
    [13523] = { nameKey = "Blood of Innocents", zoneKey = "Scholomance", noteKey = "Summons Kirtonos the Herald at the brazier", nameHints = { "blood of innocents", "sangue dos inocentes", "sangre de los inocentes" } },
    [13704] = { nameKey = "Skeleton Key", zoneKey = "Scholomance", noteKey = "Unlocks Scholomance front entrance gate", nameHints = { "skeleton key", "chave-mestra", "llave maestra" } },
    [13873] = { nameKey = "Viewing Room Key", zoneKey = "Scholomance", noteKey = "Dropped by Rattlegore to unlock Viewing Room", nameHints = { "viewing room key", "chave da sala de visitas", "llave de la sala de vision" } },
    [16309] = { nameKey = "Drakefire Amulet", zoneKey = "Onyxia's Lair", noteKey = "Grants entry to Onyxia's Lair.", nameHints = { "drakefire amulet", "amuleto draconico", "amuleto de dracofuego" } },
    [17333] = { nameKey = "Aqual Quintessence", zoneKey = "Molten Core", noteKey = "Extinguishes Firelord runes to summon Majordomo Executus and Ragnaros.", nameHints = { "aqual quintessence", "quintessencia aqual", "quintaesencia acual" } },
    [18249] = { nameKey = "Crescent Key", zoneKey = "Dire Maul", noteKey = "Opens Dire Maul West and North doors", nameHints = { "crescent key", "chave do crescente", "llave creciente" } },
    [21986] = { nameKey = "Banner of Provocation", zoneKey = "Blackrock Depths", noteKey = "Summons Theldren in the Ring of Law arena.", nameHints = { "banner of provocation", "estandarte da provocacao", "estandarte de provocacion" } },
    [22057] = { nameKey = "Brazier of Invocation", zoneKey = "Upper Blackrock Spire", noteKey = "Summons Tier 0.5 dungeon bosses including Lord Valthalak.", nameHints = { "brazier of invocation", "braseiro da invocacao", "brasero de invocacion" } },
    [22115] = { nameKey = "Extra-Dimensional Ghost Revealer", zoneKey = "Stratholme", noteKey = "Reveals spirit encounters for Tier 0.5 bosses.", nameHints = { "extra-dimensional ghost revealer" } },
    [22754] = { nameKey = "Eternal Quintessence", zoneKey = "Molten Core", noteKey = "Extinguishes Firelord runes to summon Majordomo Executus and Ragnaros.", nameHints = { "eternal quintessence", "quintessencia eterna", "quintaesencia eterna" } },
    [24490] = { nameKey = "The Master's Key", zoneKey = "Karazhan", noteKey = "Unlocks Karazhan entrance gate.", nameHints = { "the master's key", "a chave do mestre", "la llave del maestro" } },
    [27991] = { nameKey = "Shadow Labyrinth Key", zoneKey = "Auchindoun", noteKey = "Unlocks Shadow Labyrinth door.", nameHints = { "shadow labyrinth key", "chave do labirinto das sombras", "llave del laberinto de las sombras" } },
    [30623] = { nameKey = "Reservoir Key", zoneKey = "Coilfang Reservoir", noteKey = "Unlocks Heroic Coilfang Reservoir dungeons.", nameHints = { "reservoir key" } },
    [30633] = { nameKey = "Auchenai Key", zoneKey = "Auchindoun", noteKey = "Unlocks Heroic Auchindoun dungeons.", nameHints = { "auchenai key" } },
    [30634] = { nameKey = "Warpforged Key", zoneKey = "Tempest Keep", noteKey = "Unlocks Heroic Tempest Keep dungeons.", nameHints = { "warpforged key" } },
    [30635] = { nameKey = "Key of Time", zoneKey = "Caverns of Time", noteKey = "Unlocks Heroic Caverns of Time dungeons.", nameHints = { "key of time" } },
    [30637] = { nameKey = "Flamewrought Key", zoneKey = "Hellfire Citadel", noteKey = "Unlocks Heroic Hellfire Citadel dungeons.", nameHints = { "flamewrought key" } },
    [32449] = { nameKey = "Essence-Infused Moonstone", zoneKey = "Sethekk Halls", noteKey = "Summons Anzu at the Raven's Claw.", nameHints = { "essence-infused moonstone" } },
    [267089] = { nameKey = "Krol'dok Compound Key", zoneKey = "Krol'dok Stronghold", noteKey = "Opens the shortcut door to Overlord Mugg.", nameHints = { "krol'dok compound key", "chave do complexo krol'dok", "llave del recinto krol'dok" } },
    [267137] = { nameKey = "Krol'dok Moulding", zoneKey = "Krol'dok Stronghold", noteKey = "Forges the Krol'dok Compound Key shortcut.", nameHints = { "krol'dok moulding" } },
    [267138] = { nameKey = "Krol'dok Moulding", zoneKey = "Krol'dok Stronghold", noteKey = "Forges the Krol'dok Compound Key shortcut.", nameHints = { "krol'dok moulding" } },
    [274029] = { nameKey = "Ornate Shackle Key", zoneKey = "Alcaz Prison", noteKey = "Frees Mason Connery from chains in Alcaz Prison.", nameHints = { "ornate shackle key" } },
    [275989] = { nameKey = "Tome of Dalaran", zoneKey = "City of Dalaran", noteKey = "Activates the Underbelly purple rune to summon secret boss Lyn the Ignored.", nameHints = { "tome of dalaran", "tomo de dalaran" } },
    [276561] = { nameKey = "Black Tome", zoneKey = "City of Dalaran", noteKey = "Charge at Ambermill Leyline Focus into Tome of Dalaran for secret boss.", nameHints = { "black tome", "tomo negro" } },
    [277507] = { nameKey = "Dalaran Sewer Key", zoneKey = "City of Dalaran", noteKey = "Unlocks the entrance gate to City of Dalaran.", nameHints = { "dalaran sewer key", "chave dos esgotos de dalaran", "llave de las cloacas de dalaran" } },
}

local PART_BY_ITEM_ID = {}
local RESULT_SET_BY_ITEM_ID = {}
local SET_BY_ID = {}
local PART_HINT_TO_DEF = {}
local RESULT_HINT_TO_SET = {}
local KEY_HINT_TO_ID = {}

for _, setDef in ipairs(SPLIT_SET_DEFS) do
    SET_BY_ID[setDef.id] = setDef
    if setDef.resultItemID then
        RESULT_SET_BY_ITEM_ID[setDef.resultItemID] = setDef
    end
    if type(setDef.resultNameHints) == "table" then
        for _, hint in ipairs(setDef.resultNameHints) do
            RESULT_HINT_TO_SET[hint] = setDef
        end
    end
    for _, part in ipairs(setDef.parts) do
        PART_BY_ITEM_ID[part.itemID] = { set = setDef, part = part }
        if type(part.nameHints) == "table" then
            for _, hint in ipairs(part.nameHints) do
                PART_HINT_TO_DEF[hint] = { set = setDef, part = part }
            end
        end
    end
end

for kId, keyDef in pairs(SINGLE_KEY_DEFS) do
    if type(keyDef.nameHints) == "table" then
        for _, hint in ipairs(keyDef.nameHints) do
            KEY_HINT_TO_ID[hint] = kId
        end
    end
end

local function LowerUtf8Safe(text)
    if not text or text == "" then return "" end
    if Compat and Compat.LowerUtf8 then
        return Compat.LowerUtf8(text)
    end
    return string.lower(text)
end

local function EscapeLuaPattern(text)
    return (text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local function TrimText(text)
    local clean = Safe.String(text)
    if not clean then return "" end
    return (clean:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function ExtractFirstItemLink(msg)
    if not msg then return nil end
    return msg:match("(|c%x%x%x%x%x%x%x%x|Hitem:[^|]+|h.-|h|r)")
        or msg:match("(|cn[^|]+:|Hitem:[^|]+|h.-|h|r)")
        or msg:match("(|Hitem:[^|]+|h.-|h)")
end

local function ExtractItemIdFromLink(link)
    if not link then return nil end
    local idStr = link:match("|Hitem:(%d+)")
    return idStr and tonumber(idStr) or nil
end

local function ExtractQualityFromLink(link)
    if not link then return nil end
    local hex = link:match("|cff(%x%x%x%x%x%x)|Hitem:")
    if not hex then return nil end
    local low = string.lower(hex)
    if low == "9d9d9d" then return 0
    elseif low == "ffffff" then return 1
    elseif low == "1eff00" then return 2
    elseif low == "0070dd" then return 3
    elseif low == "a335ee" then return 4
    elseif low == "ff8000" then return 5
    elseif low == "e6cc80" or low == "00ccff" then return 6
    end
    return nil
end

local function ResolveSafeItemMeta(itemRef)
    if not itemRef then return nil, nil, nil, nil, nil, nil, nil end
    local idNum, equipLoc, iconTex, classID, subClassID
    if CItemInstantFn then
        local ok, rId, _, _, rEq, rIcon, rClass, rSub = pcall(CItemInstantFn, itemRef)
        if ok then
            idNum = Safe.Number(rId)
            equipLoc = Safe.String(rEq)
            iconTex = Safe.Value(rIcon)
            classID = Safe.Number(rClass)
            subClassID = Safe.Number(rSub)
        end
    end
    if not idNum then
        local strRef = Safe.String(itemRef)
        if strRef then
            idNum = ExtractItemIdFromLink(strRef)
        end
    end
    local name, quality
    if idNum and CItemNameFn then
        local okN, nVal = pcall(CItemNameFn, idNum)
        if okN then name = Safe.String(nVal) end
    end
    if idNum and CItemQualityFn then
        local okQ, qVal = pcall(CItemQualityFn, idNum)
        if okQ then quality = Safe.Number(qVal) end
    end
    if idNum and not iconTex and CItemIconFn then
        local okI, tVal = pcall(CItemIconFn, idNum)
        if okI then iconTex = Safe.Value(tVal) end
    end
    local linkStr = Safe.String(itemRef)
    if linkStr then
        if not name or name == "" then
            name = linkStr:match("%[(.-)%]")
        end
        if quality == nil then
            quality = ExtractQualityFromLink(linkStr)
        end
    end
    if idNum and (not name or name == "") and CItemReqLoadFn then
        pcall(CItemReqLoadFn, idNum)
    end
    return idNum, name, quality, iconTex, classID, subClassID, equipLoc
end

local function BuildItemStackKey(itemLink, itemID, itemName)
    if itemLink then
        local idPart, sufPart = itemLink:match("|Hitem:(%d+):[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:|]*)")
        if idPart then
            local suf = (sufPart and sufPart ~= "" and sufPart ~= "0") and (":" .. sufPart) or ""
            return "id:" .. idPart .. suf
        end
    end
    if itemID and itemID > 0 then
        return "id:" .. tostring(itemID)
    end
    return "nm:" .. LowerUtf8Safe(itemName or "?")
end

local function IsSelfPronounToken(name)
    if not name or name == "" then return false end
    if _G.YOU and name == _G.YOU then return true end
    local low = LowerUtf8Safe(name)
    return low == "you" or low == "você" or low == "voce" or low == "tú" or low == "tu"
end

local function NormalizePlayerToken(rawName)
    local clean = Safe.String(rawName)
    if not clean then return nil end
    local hp = clean:match("|Hplayer:([^:|]+)")
    if hp and hp ~= "" then
        clean = hp
    end
    clean = clean:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^|]+:", ""):gsub("|r", "")
    clean = clean:gsub("%[", ""):gsub("%]", "")
    return (clean:gsub("^%s+", ""):gsub("[%s%.%!%,]+$", ""))
end

local function ResolveForeverDisplayName(rawName, guid)
    if not rawName or rawName == "" then return rawName end
    if Compat and Compat.ParseForeverFullName then
        local pf = Compat.ParseForeverFullName(rawName)
        if pf and pf.fullName and pf.fullName ~= "" then
            if not pf.surname or pf.surname == "" then
                if Compat.LookupForeverFullName then
                    local looked = Compat.LookupForeverFullName(pf.firstName, guid)
                    if looked and looked.fullName and looked.fullName ~= "" then
                        return looked.fullName
                    end
                end
                if ns.Group and type(ns.Group.members) == "table" then
                    local fLow = LowerUtf8Safe(pf.firstName)
                    local foundFull, foundCount = nil, 0
                    for _, m in ipairs(ns.Group.members) do
                        local mName = (type(m) == "table") and (m.fullName or m.displayName or m.name) or nil
                        if mName and mName ~= "" then
                            local mPf = Compat.ParseForeverFullName(mName)
                            if mPf and LowerUtf8Safe(mPf.firstName or "") == fLow then
                                foundFull = mPf.fullName
                                foundCount = foundCount + 1
                            end
                        end
                    end
                    if foundCount == 1 and foundFull then
                        return foundFull
                    end
                end
            end
            return pf.fullName
        end
    end
    return rawName
end

local function MakePlayerLookupKey(displayName)
    if not displayName or displayName == "" then return "" end
    if Compat and Compat.ParseCharacterFields then
        local lk = Compat.ParseCharacterFields(displayName)
        if lk and lk ~= "" then return lk end
    end
    return LowerUtf8Safe(displayName)
end

local function LookupGroupMemberClass(displayName, lk, guid)
    if guid and _G.GetPlayerInfoByGUID then
        local okG, _, gCls = pcall(_G.GetPlayerInfoByGUID, guid)
        if okG then
            local cleanG = Safe.String(gCls)
            if cleanG then return cleanG end
        end
    end
    if Compat and Compat.IsMe and Compat.IsMe(displayName, guid) then
        local _, rawCls = Safe.Call(UnitClass, "player")
        return Safe.String(rawCls)
    end
    if lk and ns.Store and ns.Store.socialByLookup and ns.Store.socialByLookup[lk] then
        local sCls = ns.Store.socialByLookup[lk].classFile
        if sCls and sCls ~= "" then return sCls end
    end
    if ns.Group and type(ns.Group.members) == "table" then
        local dispLow = displayName and LowerUtf8Safe(displayName) or nil
        for _, m in ipairs(ns.Group.members) do
            if type(m) == "table" and m.classFile and m.classFile ~= "" then
                local mLk = m.lookupKey or (m.fullName and MakePlayerLookupKey(m.fullName))
                if (lk and mLk == lk) or (dispLow and m.fullName and LowerUtf8Safe(m.fullName) == dispLow) or (dispLow and m.name and LowerUtf8Safe(m.name) == dispLow) then
                    return m.classFile
                end
            end
        end
    end
    return nil
end

local function GetMyFullNameAndClass()
    local myName = (Compat and Compat.MyFullName and Compat.MyFullName())
        or Safe.String(Safe.Call(UnitName, "player"))
        or "Player"
    local _, rawCls = Safe.Call(UnitClass, "player")
    return myName, Safe.String(rawCls)
end

local function FormatGlobalToPattern(globalFmt, defaultOrder)
    local fmt = Safe.String(globalFmt)
    if not fmt then return nil, defaultOrder end
    local actualOrder = {}
    local strFields = {}
    local numFields = {}
    if defaultOrder then
        for _, f in ipairs(defaultOrder) do
            if f == "count" or f == "roll" then
                numFields[#numFields + 1] = f
            else
                strFields[#strFields + 1] = f
            end
        end
    end
    local prepared = fmt:gsub("|HlootHistory:%%%d*%$?[du]|h", "\5")
    prepared = prepared:gsub("%%%%", "\4")
    local seqIdx = 0
    local strCursor = 0
    local numCursor = 0
    local token = prepared:gsub("%%(%d*)%$?([sdu])", function(posStr, conv)
        seqIdx = seqIdx + 1
        local idx = tonumber(posStr)
        local fieldName
        local isNumConv = (conv == "d" or conv == "u")
        if idx and defaultOrder and defaultOrder[idx] then
            fieldName = defaultOrder[idx]
        elseif isNumConv and defaultOrder then
            numCursor = numCursor + 1
            fieldName = numFields[numCursor] or defaultOrder[seqIdx] or ("num" .. tostring(#actualOrder + 1))
        elseif conv == "s" and defaultOrder then
            strCursor = strCursor + 1
            fieldName = strFields[strCursor] or defaultOrder[seqIdx] or ("cap" .. tostring(#actualOrder + 1))
        else
            fieldName = (defaultOrder and defaultOrder[seqIdx]) or ("cap" .. tostring(#actualOrder + 1))
        end
        local isNumField = (fieldName == "count" or fieldName == "roll")
        if isNumConv and not isNumField then
            numCursor = numCursor + 1
            fieldName = numFields[numCursor] or "count"
            isNumField = true
        elseif (not isNumConv) and isNumField then
            strCursor = strCursor + 1
            fieldName = strFields[strCursor] or "player"
            isNumField = false
        end
        actualOrder[#actualOrder + 1] = fieldName
        if isNumField then
            return "\2"
        elseif fieldName == "link" then
            return "\3"
        end
        return "\1"
    end)

    token = EscapeLuaPattern(token)
    token = token:gsub("%%%.$", "%%.?")
    token = token:gsub("\5", "|HlootHistory:%%d+|h")
    token = token:gsub("\4", "%%%%")
    token = token:gsub("\2", "(%%d+)")
    token = token:gsub("\3", "(.-|Hitem:[^|]+|h%%[.-%%]|h|?r?)")
    token = token:gsub("\1", "(.+)")
    return "^" .. token .. "%s*$", actualOrder
end

local function BuildLootPatterns(self)
    if self._lootPatterns then return self._lootPatterns end
    local defs = {
        { key = "LOOT_ITEM_CREATED_SELF_MULTIPLE", source = "CREATED", isSelf = true, order = { "link", "count" } },
        { key = "LOOT_ITEM_CREATED_SELF", source = "CREATED", isSelf = true, order = { "link" } },
        { key = "LOOT_ITEM_CREATED_MULTIPLE", source = "CREATED", isSelf = false, order = { "player", "link", "count" } },
        { key = "LOOT_ITEM_CREATED", source = "CREATED", isSelf = false, order = { "player", "link" } },
        { key = "LOOT_ROLL_YOU_WON_NO_SPAM_NEED_ROLE_BONUS", source = "WON", isSelf = true, order = { "roll", "link" } },
        { key = "LOOT_ROLL_YOU_WON_NO_SPAM_NEED", source = "WON", isSelf = true, order = { "roll", "link" } },
        { key = "LOOT_ROLL_YOU_WON_NO_SPAM_GREED", source = "WON", isSelf = true, order = { "roll", "link" } },
        { key = "LOOT_ROLL_YOU_WON_NO_SPAM_DE", source = "WON", isSelf = true, order = { "roll", "link" } },
        { key = "LOOT_ROLL_YOU_WON_NO_SPAM_DISENCHANT", source = "WON", isSelf = true, order = { "roll", "link" } },
        { key = "LOOT_ROLL_YOU_WON_NO_SPAM_TRANSMOG", source = "WON", isSelf = true, order = { "roll", "link" } },
        { key = "LOOT_ROLL_WON_NO_SPAM_NEED_ROLE_BONUS", source = "WON", isSelf = false, order = { "player", "roll", "link" } },
        { key = "LOOT_ROLL_WON_NO_SPAM_NEED", source = "WON", isSelf = false, order = { "player", "roll", "link" } },
        { key = "LOOT_ROLL_WON_NO_SPAM_GREED", source = "WON", isSelf = false, order = { "player", "roll", "link" } },
        { key = "LOOT_ROLL_WON_NO_SPAM_DE", source = "WON", isSelf = false, order = { "player", "roll", "link" } },
        { key = "LOOT_ROLL_WON_NO_SPAM_DISENCHANT", source = "WON", isSelf = false, order = { "player", "roll", "link" } },
        { key = "LOOT_ROLL_WON_NO_SPAM_TRANSMOG", source = "WON", isSelf = false, order = { "player", "roll", "link" } },
        { key = "LOOT_ROLL_YOU_WON", source = "WON", isSelf = true, order = { "link" } },
        { key = "LOOT_ROLL_WON", source = "WON", isSelf = false, order = { "player", "link" } },
        { key = "LOOT_ITEM_PUSHED_SELF_MULTIPLE", source = "LOOT", isSelf = true, order = { "link", "count" } },
        { key = "LOOT_ITEM_PUSHED_SELF", source = "LOOT", isSelf = true, order = { "link" } },
        { key = "LOOT_ITEM_SELF_MULTIPLE", source = "LOOT", isSelf = true, order = { "link", "count" } },
        { key = "LOOT_ITEM_SELF", source = "LOOT", isSelf = true, order = { "link" } },
        { key = "LOOT_ITEM_PUSHED_MULTIPLE", source = "LOOT", isSelf = false, order = { "player", "link", "count" } },
        { key = "LOOT_ITEM_PUSHED", source = "LOOT", isSelf = false, order = { "player", "link" } },
        { key = "LOOT_ITEM_MULTIPLE", source = "LOOT", isSelf = false, order = { "player", "link", "count" } },
        { key = "LOOT_ITEM", source = "LOOT", isSelf = false, order = { "player", "link" } },
    }
    local out = {}
    for _, def in ipairs(defs) do
        local gVal = _G[def.key]
        local pat, resolvedOrder = FormatGlobalToPattern(gVal, def.order)
        if pat then
            out[#out + 1] = {
                pattern = pat,
                source = def.source,
                isSelf = def.isSelf == true,
                order = resolvedOrder,
            }
        end
    end
    self._lootPatterns = out
    return out
end

local function MatchCatalogInfo(itemID, itemName, classID)
    local partInfo = itemID and PART_BY_ITEM_ID[itemID] or nil
    local resultSet = itemID and RESULT_SET_BY_ITEM_ID[itemID] or nil
    local keyInfo = itemID and SINGLE_KEY_DEFS[itemID] or nil
    if not (partInfo or resultSet or keyInfo) and itemName and itemName ~= "" then
        local low = LowerUtf8Safe(itemName)
        partInfo = PART_HINT_TO_DEF[low]
        if not partInfo then
            resultSet = RESULT_HINT_TO_SET[low]
        end
        if not (partInfo or resultSet) then
            local kMatchId = KEY_HINT_TO_ID[low]
            keyInfo = kMatchId and SINGLE_KEY_DEFS[kMatchId] or nil
        end
    end
    local isKeyItem = (classID == ITEM_CLASS_KEY)
    return partInfo, resultSet, keyInfo, false, isKeyItem
end

local function ComputeIsTrackedProgressionItem(partInfo, resultSet, keyInfo, classID)
    return (partInfo ~= nil) or (resultSet ~= nil) or (keyInfo ~= nil) or (classID == ITEM_CLASS_KEY)
end

local function ResolveZoneLabel()
    local cur = (Compat and Compat.CurrentZoneName and Compat.CurrentZoneName()) or ""
    if cur == "" and GetRealZoneText then
        cur = Safe.String(Safe.Call(GetRealZoneText)) or ""
    end
    return cur
end

local function GetCurrentInstanceContext()
    local inInst, instType = false, nil
    if IsInInstance then
        local okI, rIn, rType = pcall(IsInInstance)
        if okI and Safe.Bool(rIn) == true then
            local t = Safe.String(rType)
            if t == "party" or t == "raid" then
                inInst = true
                instType = t
            end
        end
    end
    local instName = ""
    if inInst and GetInstanceInfo then
        local okInfo, rName = pcall(GetInstanceInfo)
        if okInfo then
            instName = Safe.String(rName) or ""
        end
    end
    local curZone = ResolveZoneLabel()
    if instName == "" and inInst then
        instName = curZone
    end
    return inInst, instType, instName, curZone
end

local function DoesZoneKeyMatch(zoneKey, curZone, instName)
    if not zoneKey or zoneKey == "" then return false end
    local zA = LowerUtf8Safe(zoneKey)
    local zB = LowerUtf8Safe(L[zoneKey] or zoneKey)
    local cA = LowerUtf8Safe(curZone or "")
    local cB = LowerUtf8Safe(instName or "")
    if cA == "" and cB == "" then return false end
    local function matchPair(candidate, zoneTarget)
        if candidate == "" or zoneTarget == "" then return false end
        if candidate == zoneTarget then return true end
        if #zoneTarget >= 6 and candidate:find(zoneTarget, 1, true) then return true end
        if #candidate >= 6 and zoneTarget:find(candidate, 1, true) then return true end
        return false
    end
    return matchPair(cA, zA) or matchPair(cA, zB) or matchPair(cB, zA) or matchPair(cB, zB)
end

local function SplitSignatureSet(sig)
    local map = {}
    local count = 0
    if not sig or sig == "" or sig == "SOLO" then
        return map, 0
    end
    for tok in tostring(sig):gmatch("[^,]+") do
        if tok ~= "" then
            map[tok] = true
            count = count + 1
        end
    end
    return map, count
end

local function SignaturesSharePeer(sigA, sigB, myLk)
    if not sigA or not sigB or sigA == "SOLO" or sigB == "SOLO" then
        return false
    end
    local mapA = SplitSignatureSet(sigA)
    for tok in tostring(sigB):gmatch("[^,]+") do
        if tok ~= "" and tok ~= myLk and mapA[tok] then
            return true
        end
    end
    return false
end

local function CollectLiveSessionSetsAndItems(sess)
    local liveSets, liveItems = {}, {}
    for _, rec in ipairs((sess and sess.items) or {}) do
        if type(rec) == "table" and rec.source ~= "BAG" then
            if rec.itemID then
                liveItems[rec.itemID] = true
            end
            if rec.splitSetId then
                liveSets[rec.splitSetId] = true
            end
            if rec.resultSetId then
                liveSets[rec.resultSetId] = true
            end
        end
    end
    return liveSets, liveItems
end

local function PruneIrrelevantBagItems(sess, liveSets, liveItems, inInstNow, curZone, instName)
    if not (sess and type(sess.items) == "table") or #sess.items == 0 then
        return false
    end
    local changed = false
    for idx = #sess.items, 1, -1 do
        local rec = sess.items[idx]
        if type(rec) == "table" and rec.source == "BAG" then
            local keep = false
            local pInfo = rec.itemID and PART_BY_ITEM_ID[rec.itemID] or nil
            local rSet = rec.itemID and RESULT_SET_BY_ITEM_ID[rec.itemID] or nil
            local kInfo = rec.itemID and SINGLE_KEY_DEFS[rec.itemID] or nil
            local setId = rec.splitSetId or rec.resultSetId or (pInfo and pInfo.set.id) or (rSet and rSet.id)
            local zKey = (pInfo and pInfo.set.zoneKey) or (rSet and rSet.zoneKey) or (kInfo and kInfo.zoneKey)
            if (rec.itemID and liveItems[rec.itemID]) or (setId and liveSets[setId]) then
                keep = true
            elseif inInstNow and zKey and DoesZoneKeyMatch(zKey, curZone, instName) then
                keep = true
            end
            if not keep then
                if rec.entryKey and sess.byKey then
                    sess.byKey[rec.entryKey] = nil
                end
                table.remove(sess.items, idx)
                changed = true
            end
        end
    end
    return changed
end

local function BuildCurrentGroupSignature()
    if not (Compat and Compat.IsInGroup and Compat.IsInGroup()) then
        return "SOLO", 1
    end
    local keys = {}
    local function addUnit(u)
        if not (UnitExists and Safe.Bool(Safe.Call(UnitExists, u)) == true) then return end
        local uGuid = UnitGUID and Safe.String(Safe.Call(UnitGUID, u)) or nil
        local resolved = Compat and Compat.ResolveUnitFullName and Compat.ResolveUnitFullName(u, uGuid, nil, true)
        local nm = (resolved and resolved.fullName) or (UnitName and Safe.String(Safe.Call(UnitName, u)))
        if nm and nm ~= "" then
            keys[#keys + 1] = MakePlayerLookupKey(nm)
        end
    end
    addUnit("player")
    local isRaid = Compat and Compat.IsInRaid and Compat.IsInRaid()
    local count = (GetNumGroupMembers and Safe.Number(Safe.Call(GetNumGroupMembers))) or 0
    if isRaid then
        for i = 1, math.min(count, 40) do
            addUnit("raid" .. i)
        end
    else
        for i = 1, 4 do
            addUnit("party" .. i)
        end
    end
    table.sort(keys)
    return table.concat(keys, ","), math.max(1, #keys)
end

local function EnsureCharSession(self)
    if self._sessionCache and type(_G.SocialCentralCharDB) == "table" and _G.SocialCentralCharDB.lootTrackerSession == self._sessionCache then
        return self._sessionCache
    end
    if type(_G.SocialCentralCharDB) ~= "table" then
        if not self._sessionCache then
            self._sessionCache = {
                startedAt = time(),
                zone = ResolveZoneLabel(),
                groupSig = "SOLO",
                items = {},
                byKey = {},
            }
        end
        return self._sessionCache
    end
    local sess = _G.SocialCentralCharDB.lootTrackerSession
    if type(sess) ~= "table" then
        sess = {
            startedAt = time(),
            zone = ResolveZoneLabel(),
            groupSig = "SOLO",
            items = {},
            byKey = {},
        }
        _G.SocialCentralCharDB.lootTrackerSession = sess
    end
    if type(sess.items) ~= "table" then sess.items = {} end
    if type(sess.byKey) ~= "table" then sess.byKey = {} end
    -- Rebuild O(1) index cleanly if loaded after reload
    if #sess.items > 0 and next(sess.byKey) == nil then
        for idx, rec in ipairs(sess.items) do
            if type(rec) == "table" and rec.entryKey then
                sess.byKey[rec.entryKey] = rec
            end
            if idx >= MAX_SESSION_ITEMS then break end
        end
    end
    for idx = #sess.items, 1, -1 do
        local rec = sess.items[idx]
        if type(rec) == "table" then
            local mId, mName, mQual, mIcon, mCls, mSub, mEq = ResolveSafeItemMeta(rec.itemLink or rec.itemID)
            if mId and not rec.itemID then rec.itemID = mId end
            if mName and mName ~= "" and (not rec.itemName or rec.itemName == "" or rec.itemName == "?") then
                rec.itemName = mName
            end
            if mQual ~= nil then rec.quality = mQual end
            if mCls ~= nil then rec.classID = mCls end
            if mSub ~= nil then rec.subClassID = mSub end
            if mEq and mEq ~= "" then rec.equipLoc = mEq end
            if mIcon and (not rec.texture or rec.texture == "" or rec.texture == 0 or rec.texture == "Interface\\Icons\\INV_Misc_QuestionMark") then
                rec.texture = mIcon
            end
            local partInfo, resultSet, keyInfo, _, isKeyItem = MatchCatalogInfo(rec.itemID, rec.itemName, rec.classID)
            if not ComputeIsTrackedProgressionItem(partInfo, resultSet, keyInfo, rec.classID) then
                if rec.entryKey and sess.byKey then
                    sess.byKey[rec.entryKey] = nil
                end
                table.remove(sess.items, idx)
            else
                local isSpecial = (partInfo ~= nil) or (resultSet ~= nil) or (keyInfo ~= nil)
                rec.isSpecial = isSpecial
                rec.isKey = isKeyItem and true or nil
                rec.isQuest = nil
                rec.isRecipe = nil
                rec.splitSetId = partInfo and partInfo.set.id or nil
                rec.resultSetId = resultSet and resultSet.id or nil
                rec.keyZone = keyInfo and L[keyInfo.zoneKey] or (partInfo and L[partInfo.set.zoneKey]) or (resultSet and L[resultSet.zoneKey]) or nil
                rec.keyNote = keyInfo and L[keyInfo.noteKey] or (partInfo and L[partInfo.set.purposeKey]) or (resultSet and L[resultSet.purposeKey]) or nil
                rec.isImportant = true
            end
        else
            table.remove(sess.items, idx)
        end
    end
    if sess.hasGroupActivity == nil then
        local hasGrp = (sess.groupSig and sess.groupSig ~= "SOLO") or (sess.instanceZone and sess.instanceZone ~= "")
        if not hasGrp then
            for _, rec in ipairs(sess.items) do
                if type(rec) == "table" and rec.isSelf == false then
                    hasGrp = true
                    break
                end
            end
        end
        if hasGrp then
            sess.hasGroupActivity = true
        end
    end
    if sess.hasLiveGroupDrops == nil then
        local hasLive = false
        for _, rec in ipairs(sess.items) do
            if type(rec) == "table" and rec.source ~= "BAG" and (rec.isSelf == false or (sess.instanceZone and sess.instanceZone ~= "") or (sess.groupSig and sess.groupSig ~= "SOLO")) then
                hasLive = true
                break
            end
        end
        if hasLive then
            sess.hasLiveGroupDrops = true
        end
    end
    if not (Compat and Compat.IsInGroup and Compat.IsInGroup()) then
        sess.hasOutdoorGroupDrops = nil
    elseif sess.hasOutdoorGroupDrops then
        local hasOutdoorImp = false
        for _, rec in ipairs(sess.items) do
            if type(rec) == "table" and rec.source ~= "BAG" and rec.isImportant == true then
                hasOutdoorImp = true
                break
            end
        end
        if not hasOutdoorImp then
            sess.hasOutdoorGroupDrops = nil
        end
    end
    if #sess.items == 0 then
        sess.hasLiveGroupDrops = nil
        sess.hasOutdoorGroupDrops = nil
    end
    self._sessionCache = sess
    return sess
end

local function IsInPartyOrRaidInstanceNow()
    local inInst, instType = GetCurrentInstanceContext()
    return inInst, instType
end

local function RebuildByKeyIndex(sess)
    local map = {}
    for _, rec in ipairs(sess.items) do
        if type(rec) == "table" and rec.entryKey then
            map[rec.entryKey] = rec
        end
    end
    sess.byKey = map
end

local function PruneSessionItems(sess)
    while #sess.items > MAX_SESSION_ITEMS do
        table.remove(sess.items, #sess.items)
    end
    RebuildByKeyIndex(sess)
end

function LootTracker:IsFeatureAddonLoaded()
    if Compat and Compat.IsAddonModuleLoaded then
        return Compat.IsAddonModuleLoaded("loottracker")
    end
    return true
end

function LootTracker:HasAnsweredPrompt()
    if ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("lootTrackerPromptAnswered") then
        return true
    end
    return (ns.db and ns.db.settings and ns.db.settings.lootTrackerPromptAnswered == true) and true or false
end

function LootTracker:IsEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if not self:IsFeatureAddonLoaded() then
        return false
    end
    local s = ns.db and ns.db.settings
    return (s ~= nil and s.lootTrackerEnabled == true) and true or false
end

function LootTracker:IsFixedHudEnabled()
    if not self:IsEnabled() then
        return false
    end
    local s = ns.db and ns.db.settings
    return (not s) or (s.lootTrackerFixedHud ~= false)
end

function LootTracker:IsCompactModeEnabled()
    local s = ns.db and ns.db.settings
    return (not s) or (s.lootTrackerCompactMode ~= false)
end

function LootTracker:GetSession()
    return EnsureCharSession(self)
end

function LootTracker:SetHudDismissed(dismissed)
    local sess = EnsureCharSession(self)
    sess.hudDismissed = dismissed and true or nil
end

function LootTracker:ShouldAutoShowHud()
    if not self:IsFixedHudEnabled() then
        return false
    end
    local sess = EnsureCharSession(self)
    if sess.hudDismissed == true then
        return false
    end
    local inInst = IsInPartyOrRaidInstanceNow()
    local inGroup = Compat and Compat.IsInGroup and Compat.IsInGroup()
    if not inInst and not (inGroup and sess.hasOutdoorGroupDrops == true) then
        return false
    end
    local statuses = self.GetSplitSetStatuses and self:GetSplitSetStatuses() or nil
    if (type(statuses) == "table" and #statuses > 0) or #(sess.items or {}) > 0 then
        return true
    end
    return false
end

function LootTracker:SetEnabled(enabled, markPromptAnswered)
    local isOn = enabled and true or false
    if markPromptAnswered ~= false then
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown("lootTrackerPromptAnswered", true)
        end
        if ns.db and ns.db.settings then
            ns.db.settings.lootTrackerPromptAnswered = true
        end
        if SocialCentralDB and SocialCentralDB.settings then
            SocialCentralDB.settings.lootTrackerPromptAnswered = true
        end
    end
    if ns.db and ns.db.settings then
        ns.db.settings.lootTrackerEnabled = isOn
    end
    if SocialCentralDB and SocialCentralDB.settings then
        SocialCentralDB.settings.lootTrackerEnabled = isOn
    end
    if isOn and #self._pendingFirstPromptBuffer > 0 then
        local pending = self._pendingFirstPromptBuffer
        self._pendingFirstPromptBuffer = {}
        for _, pArgs in ipairs(pending) do
            self:RecordItemAcquisition(pArgs, true)
        end
    else
        self._pendingFirstPromptBuffer = {}
    end
    self._pendingPromptQueued = false
    if ns.Theme and ns.Theme.DismissNpcGuideSilently then
        ns.Theme:DismissNpcGuideSilently("loot_tracker_prompt")
    end
    self:SyncEvents()
    if isOn then
        self:ScanOwnBags(true)
    end
    if ns.Emit then
        ns:Emit("SETTINGS_UPDATED")
        ns:Emit("LOOT_TRACKER_UPDATED", isOn and "ENABLED" or "DISABLED")
    end
end

function LootTracker:SetEnabledFromPrompt(enabled)
    self:SetEnabled(enabled, true)
    if enabled and ns.LootTrackerUI and ns.LootTrackerUI.OpenWindow then
        ns.LootTrackerUI:OpenWindow()
    end
end

function LootTracker:ClearSession()
    local sess = EnsureCharSession(self)
    local inDungeonOrRaid, _, instName, curZone = GetCurrentInstanceContext()
    sess.items = {}
    sess.byKey = {}
    sess.startedAt = time()
    sess.zone = curZone
    sess.instanceZone = inDungeonOrRaid and ((instName ~= "" and instName) or curZone) or nil
    sess.wasInInstance = inDungeonOrRaid and true or nil
    sess.hudDismissed = nil
    sess.hasLiveGroupDrops = nil
    sess.hasOutdoorGroupDrops = nil
    local sig, cnt = BuildCurrentGroupSignature()
    sess.groupSig = sig
    sess.hasGroupActivity = (cnt >= 2 or (Compat and Compat.IsInGroup and Compat.IsInGroup()) or inDungeonOrRaid) and true or nil
    self._notifiedStates = {}
    if self:IsEnabled() and inDungeonOrRaid then
        self:ScanOwnBags(true)
    end
    if ns.Emit then
        ns:Emit("LOOT_TRACKER_UPDATED", "CLEARED")
    end
end

local function CheckAutoSessionReset(self, reason)
    if not self:IsEnabled() then return end
    local sess = EnsureCharSession(self)
    local curSig, curCnt = BuildCurrentGroupSignature()
    local prevSig = sess.groupSig or "SOLO"
    local inInst, _, instName, curZone = GetCurrentInstanceContext()
    local myName = GetMyFullNameAndClass()
    local myLk = MakePlayerLookupKey(myName)
    if reason == "RESET_INSTANCE" then
        self:ClearSession()
        return
    end
    if reason == "GROUP_JOINED_OR_CHANGED" then
        if curSig == "SOLO" then
            sess.groupSig = "SOLO"
            sess.hasOutdoorGroupDrops = nil
            if not inInst and prevSig ~= "SOLO" then
                sess.hudDismissed = nil
            end
        elseif prevSig == "SOLO" and curCnt >= 2 then
            if (not sess.hasLiveGroupDrops) or (time() - (sess.startedAt or 0)) > 180 or #(sess.items or {}) == 0 then
                self:ClearSession()
                return
            end
            sess.groupSig = curSig
            sess.hasGroupActivity = true
            sess.hudDismissed = nil
        else
            if (not inInst) and curCnt >= 2 and prevSig ~= curSig and not SignaturesSharePeer(prevSig, curSig, myLk) and (time() - (sess.startedAt or 0)) > 120 then
                self:ClearSession()
                return
            end
            sess.groupSig = curSig
            sess.hasGroupActivity = true
        end
    elseif inInst and (instName ~= "" or curZone ~= "") then
        local activeInst = (instName ~= "" and instName) or curZone
        sess.hasOutdoorGroupDrops = nil
        if sess.instanceZone and sess.instanceZone ~= "" and not DoesZoneKeyMatch(sess.instanceZone, curZone, activeInst) then
            self:ClearSession()
            return
        end
        if (not sess.instanceZone or sess.instanceZone == "") and #(sess.items or {}) > 0 and not sess.hasLiveGroupDrops then
            self:ClearSession()
            return
        end
        sess.instanceZone = activeInst
        sess.zone = (curZone ~= "" and curZone) or activeInst
        sess.wasInInstance = true
        sess.hasGroupActivity = true
        sess.hudDismissed = nil
    else
        if sess.wasInInstance then
            sess.wasInInstance = nil
            sess.hasOutdoorGroupDrops = nil
        end
        if sess.zone == "" and curZone ~= "" then
            sess.zone = curZone
        end
    end
    local liveSets, liveItems = CollectLiveSessionSetsAndItems(sess)
    PruneIrrelevantBagItems(sess, liveSets, liveItems, inInst, curZone, instName)
    if ns.Emit then
        ns:Emit("LOOT_TRACKER_UPDATED", "CONTEXT")
    end
end

local function HasCatalogItemsForZone(curZone, instName)
    for _, setDef in ipairs(SPLIT_SET_DEFS) do
        if DoesZoneKeyMatch(setDef.zoneKey, curZone, instName) then
            return true
        end
    end
    for _, keyDef in pairs(SINGLE_KEY_DEFS) do
        if DoesZoneKeyMatch(keyDef.zoneKey, curZone, instName) then
            return true
        end
    end
    return false
end

local function MaybePromptOnDungeonEntry(self)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
    if ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll() then return end
    if not self:IsFeatureAddonLoaded() then return end
    if self:IsEnabled() or self:HasAnsweredPrompt() or self._pendingPromptQueued then
        return
    end
    if not (Compat and Compat.IsInGroup and Compat.IsInGroup()) then
        return
    end
    local inInst, instType, instName, curZone = GetCurrentInstanceContext()
    if not (inInst and (instType == "party" or instType == "raid")) then
        return
    end
    if not HasCatalogItemsForZone(curZone, instName) then
        return
    end
    local zoneName = (curZone ~= "" and curZone) or instName or ResolveZoneLabel()
    if C_Timer and C_Timer.After then
        C_Timer.After(2.5, function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then return end
            if ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll() then return end
            if not LootTracker:IsFeatureAddonLoaded() then return end
            if LootTracker:IsEnabled() or LootTracker:HasAnsweredPrompt() or LootTracker._pendingPromptQueued then return end
            if not (Compat and Compat.IsInGroup and Compat.IsInGroup()) then return end
            LootTracker._pendingPromptQueued = true
            ns:Emit("LOOT_TRACKER_FIRST_PROMPT", {
                zoneName = zoneName,
                fromDungeonEntry = true,
            })
        end)
    end
end

local function FindSplitStatusesAndMaybeAlert(self, silent)
    local statuses = self:GetSplitSetStatuses()
    if silent then
        return statuses
    end
    local s = ns.db and ns.db.settings
    local allowToast = (not s) or (s.lootTrackerAlertSplitToast ~= false)
    local allowAutoOpen = (s ~= nil and s.lootTrackerAutoOpenOnSplit == true)
    local myName = GetMyFullNameAndClass()
    for _, st in ipairs(statuses) do
        if st.state == "SPLIT" or (st.state == "PARTIAL" and st.samePlayerRequired) then
            local notifyKey = st.id .. ":" .. st.state .. ":" .. tostring(st.signature or "")
            if not self._notifiedStates[notifyKey] then
                self._notifiedStates[notifyKey] = true
                if st.state == "SPLIT" then
                    local partsSummary = st.shortBreakdown or ""
                    local msg = string.format(L["%s — pieces are held by different players! (%s)"], L[st.titleKey] or st.id, partsSummary)
                    if ns.Print then
                        ns:Print("|cffff9b3d%s|r", msg)
                    end
                    if allowToast and ns.NotificationToast and ns.NotificationToast.PushNotification then
                        ns.NotificationToast:PushNotification({
                            id = "loottracker:split:" .. notifyKey,
                            kind = "LOOT_TRACKER",
                            sourceTag = L["Split Loot Alert"],
                            sender = L[st.zoneKey] or st.zone or "SocialCentral",
                            text = msg,
                            priority = 2,
                            minDuration = 10,
                            customIcon = st.alertIcon or "Interface\\Icons\\INV_Misc_QuestionMark",
                        })
                    end
                    if allowAutoOpen and not ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))) then
                        if ns.LootTrackerUI and ns.LootTrackerUI.OpenWindow then
                            ns.LootTrackerUI:OpenWindow(false, true)
                        end
                    end
                elseif st.state == "PARTIAL" and allowToast and ns.NotificationToast and ns.NotificationToast.PushNotification then
                    local soleHolder = st.soleHolderName or myName
                    local missingTxt = table.concat(st.missingNames or {}, ", ")
                    local msg = string.format(L["%s holds %s — let them pick up %s too!"], soleHolder, table.concat(st.heldNames or {}, ", "), missingTxt)
                    if ns.Print then
                        ns:Print("|cffffd24d%s:|r %s", L[st.titleKey] or st.id, msg)
                    end
                    ns.NotificationToast:PushNotification({
                        id = "loottracker:part:" .. notifyKey,
                        kind = "LOOT_TRACKER",
                        sourceTag = L["Key Piece"],
                        sender = soleHolder,
                        senderClass = st.soleHolderClass,
                        text = msg,
                        priority = 1,
                        minDuration = 8,
                        customIcon = st.alertIcon or "Interface\\Icons\\INV_Misc_QuestionMark",
                    })
                end
            end
        end
    end
    return statuses
end

function LootTracker:RecordItemAcquisition(info, suppressAlerts)
    if type(info) ~= "table" then return false end
    local itemLink = Safe.String(info.itemLink)
    local itemID, itemName, quality, iconTex, classID, subClassID, equipLoc = ResolveSafeItemMeta(itemLink or info.itemID)
    if not itemID and info.itemID then
        itemID = tonumber(info.itemID)
    end
    if not itemName or itemName == "" then
        itemName = Safe.String(info.itemName)
    end
    if not (itemName and itemName ~= "") and not (itemLink and itemLink ~= "") then
        return false
    end
    quality = (info.quality ~= nil and tonumber(info.quality)) or quality or 1
    local cleanRollChoice = Safe.String(info.rollChoice)
    local partInfo, resultSet, keyInfo, _, isKeyItem = MatchCatalogInfo(itemID, itemName, classID)
    local isImportant = ComputeIsTrackedProgressionItem(partInfo, resultSet, keyInfo, classID)
    -- Only combinable progression items, map/boss-interactive items, and keys belong in Who Has What.
    -- General loot rolls and equipment belong exclusively in the Dice (Loot Roll Results) window.
    if not isImportant then
        return false
    end

    local holderName = Safe.String(info.holderName)
    local isSelf = (info.isSelf == true)
    if isSelf or IsSelfPronounToken(holderName) then
        local myFull, myCls = GetMyFullNameAndClass()
        holderName = myFull
        info.holderClass = info.holderClass or myCls
        isSelf = true
    else
        holderName = ResolveForeverDisplayName(NormalizePlayerToken(holderName or "?"), Safe.String(info.holderGuid))
    end
    if not holderName or holderName == "" then
        holderName = "?"
    end
    local holderLk = MakePlayerLookupKey(holderName)
    local holderClass = Safe.String(info.holderClass) or LookupGroupMemberClass(holderName, holderLk, Safe.String(info.holderGuid))

    if not self:IsEnabled() then
        local inInstPrompt = IsInPartyOrRaidInstanceNow()
        if isImportant and self:IsFeatureAddonLoaded() and not self:HasAnsweredPrompt() and info.fromLiveGroup == true and ((not isSelf) or inInstPrompt) then
            local inGrp = Compat and Compat.IsInGroup and Compat.IsInGroup()
            if inGrp then
                if #self._pendingFirstPromptBuffer >= MAX_PENDING_BUFFER then
                    table.remove(self._pendingFirstPromptBuffer, 1)
                end
                local copy = {}
                for k, v in pairs(info) do copy[k] = v end
                copy.itemID = itemID
                copy.itemLink = itemLink
                copy.itemName = itemName
                copy.quality = quality
                copy.holderName = holderName
                copy.holderClass = holderClass
                copy.isSelf = isSelf
                self._pendingFirstPromptBuffer[#self._pendingFirstPromptBuffer + 1] = copy
                if not self._pendingPromptQueued then
                    self._pendingPromptQueued = true
                    ns:Emit("LOOT_TRACKER_FIRST_PROMPT", {
                        itemID = itemID,
                        itemLink = itemLink,
                        itemName = itemName or "?",
                        quality = quality,
                        texture = iconTex or "Interface\\Icons\\INV_Misc_QuestionMark",
                        holderName = holderName,
                        holderClass = holderClass,
                        isSpecial = (partInfo ~= nil or resultSet ~= nil or keyInfo ~= nil),
                    })
                end
            end
        end
        return false
    end

    local sess = EnsureCharSession(self)
    local inInstNow = IsInPartyOrRaidInstanceNow()
    local inGroupNow = (Compat and Compat.IsInGroup and Compat.IsInGroup()) == true
    local stackKey = BuildItemStackKey(itemLink, itemID, itemName)
    local entryKey = holderLk .. "::" .. stackKey
    local nowWall = tonumber(info.ts) or time()
    local addCount = math.max(1, tonumber(info.count) or 1)
    local sourceKind = Safe.String(info.source) or "LOOT"
    if sourceKind ~= "BAG" and ((not isSelf) or (info.fromLiveGroup == true) or inInstNow or inGroupNow) then
        sess.hasGroupActivity = true
        sess.hasLiveGroupDrops = true
        if (not inInstNow) and isImportant then
            sess.hasOutdoorGroupDrops = true
        end
    end

    local existing = sess.byKey[entryKey]
    if existing then
        -- Deduplicate overlapping LOOT_ITEM / ENCOUNTER_LOOT_RECEIVED / LOOT_ROLL_WON within 8 seconds
        local prevTs = tonumber(existing.lastEventAt) or 0
        local isDupRollOrEnc = (math.abs(nowWall - prevTs) <= 8)
            and ((existing._lastRawSource ~= sourceKind) or info.dedupSameWindow == true)
        if isDupRollOrEnc then
            if info.rollChoice and info.rollChoice ~= "" then
                existing.rollChoice = info.rollChoice
            end
            if sourceKind == "WON" or sourceKind == "MASTER" or sourceKind == "CREATED" then
                existing.source = sourceKind
            end
            if itemLink and (not existing.itemLink or existing.itemLink == "") then
                existing.itemLink = itemLink
            end
        else
            if sourceKind ~= "BAG" then
                existing.count = (tonumber(existing.count) or 1) + addCount
                existing.ts = nowWall
                existing.lastEventAt = nowWall
                existing._lastRawSource = sourceKind
            else
                existing.count = math.max(tonumber(existing.count) or 1, addCount)
            end
        end
        existing.holderName = holderName
        existing.holderClass = holderClass or existing.holderClass
        if classID ~= nil then existing.classID = classID end
        if subClassID ~= nil then existing.subClassID = subClassID end
        if equipLoc and equipLoc ~= "" then existing.equipLoc = equipLoc end
        if iconTex and (not existing.texture or existing.texture == "" or existing.texture == 0 or existing.texture == "Interface\\Icons\\INV_Misc_QuestionMark") then
            existing.texture = iconTex
        end
        existing.isKey = isKeyItem and true or existing.isKey
        existing.isQuest = nil
        existing.isRecipe = nil
        existing.isSpecial = (partInfo ~= nil) or (resultSet ~= nil) or (keyInfo ~= nil)
        existing.isImportant = true
        if partInfo then existing.splitSetId = partInfo.set.id end
        if resultSet then existing.resultSetId = resultSet.id end
        if keyInfo then
            existing.keyZone = L[keyInfo.zoneKey]
            existing.keyNote = L[keyInfo.noteKey]
        elseif partInfo then
            existing.keyZone = L[partInfo.set.zoneKey]
            existing.keyNote = L[partInfo.set.purposeKey]
        elseif resultSet then
            existing.keyZone = L[resultSet.zoneKey]
            existing.keyNote = L[resultSet.purposeKey]
        end
        -- Move refreshed pickup near top
        for idx, rec in ipairs(sess.items) do
            if rec == existing then
                if idx > 1 and sourceKind ~= "BAG" then
                    table.remove(sess.items, idx)
                    table.insert(sess.items, 1, existing)
                end
                break
            end
        end
    else
        local bossHint = Safe.String(info.bossName)
        if (not bossHint or bossHint == "") and (nowWall - (self._lastBossAt or 0)) <= 120 then
            bossHint = self._lastBossName
        end
        local rec = {
            entryKey = entryKey,
            stackKey = stackKey,
            itemID = itemID,
            itemLink = itemLink,
            itemName = itemName or "?",
            quality = quality,
            texture = iconTex or "Interface\\Icons\\INV_Misc_QuestionMark",
            classID = classID,
            subClassID = subClassID,
            equipLoc = equipLoc,
            count = addCount,
            holderName = holderName,
            holderLk = holderLk,
            holderClass = holderClass,
            isSelf = isSelf,
            source = sourceKind,
            rollChoice = cleanRollChoice,
            _lastRawSource = sourceKind,
            zone = ResolveZoneLabel(),
            bossName = bossHint,
            ts = nowWall,
            lastEventAt = nowWall,
            isImportant = true,
            isKey = isKeyItem and true or nil,
            isQuest = nil,
            isRecipe = nil,
            isSpecial = (partInfo ~= nil) or (resultSet ~= nil) or (keyInfo ~= nil),
            splitSetId = partInfo and partInfo.set.id or nil,
            resultSetId = resultSet and resultSet.id or nil,
            keyNote = keyInfo and L[keyInfo.noteKey] or (partInfo and L[partInfo.set.purposeKey]) or (resultSet and L[resultSet.purposeKey]) or nil,
            keyZone = keyInfo and L[keyInfo.zoneKey] or (partInfo and L[partInfo.set.zoneKey]) or (resultSet and L[resultSet.zoneKey]) or nil,
        }
        table.insert(sess.items, 1, rec)
        sess.byKey[entryKey] = rec
        PruneSessionItems(sess)
    end

    if (partInfo or resultSet or keyInfo) and not suppressAlerts then
        FindSplitStatusesAndMaybeAlert(self, false)
    end
    if ns.Emit then
        ns:Emit("LOOT_TRACKER_UPDATED", "ITEM")
    end
    return true
end

function LootTracker:ScanOwnBags(silent)
    if not self:IsEnabled() then return end
    if not (GetContNumSlots and (GetContItemID or GetContItemLink)) then return end
    local nowMono = (GetTime and GetTime()) or 0
    if not silent and (nowMono - (self._lastBagScanAt or 0)) < BAG_SCAN_MIN_INTERVAL then
        return
    end
    self._lastBagScanAt = nowMono

    local foundParts = {}
    local foundResults = {}
    local inGroup = Compat and Compat.IsInGroup and Compat.IsInGroup()
    local inInstNow, _, curInstName, curZone = GetCurrentInstanceContext()
    local sess = EnsureCharSession(self)
    local liveSets, liveItems = CollectLiveSessionSetsAndItems(sess)
    local myName, myCls = GetMyFullNameAndClass()
    local myLk = MakePlayerLookupKey(myName)
    local allowBagRecord = (inInstNow or inGroup) and true or false

    for bag = 0, 4 do
        local okN, numSlots = pcall(GetContNumSlots, bag)
        local n = okN and Safe.Number(numSlots) or 0
        for slot = 1, n do
            local itemID, link
            if GetContItemID then
                local okI, rId = pcall(GetContItemID, bag, slot)
                if okI then itemID = Safe.Number(rId) end
            end
            if not itemID and GetContItemLink then
                local okL, rL = pcall(GetContItemLink, bag, slot)
                if okL then link = Safe.String(rL) end
                if link then
                    itemID = ExtractItemIdFromLink(link)
                end
            end
            if itemID then
                local partInfo, resultSet, keyInfo = MatchCatalogInfo(itemID, nil, nil)
                local targetZoneKey = (partInfo and partInfo.set.zoneKey)
                    or (resultSet and resultSet.zoneKey)
                    or (keyInfo and keyInfo.zoneKey)
                local setId = (partInfo and partInfo.set.id) or (resultSet and resultSet.id) or nil
                local matchesActiveInst = inInstNow and targetZoneKey and DoesZoneKeyMatch(targetZoneKey, curZone, curInstName)
                local matchesLiveRun = (setId and liveSets[setId]) or liveItems[itemID]
                if (resultSet and (matchesActiveInst or matchesLiveRun)) or (allowBagRecord and (partInfo or keyInfo or resultSet) and (matchesActiveInst or matchesLiveRun)) then
                    if not link and GetContItemLink then
                        local okL, rL = pcall(GetContItemLink, bag, slot)
                        if okL then link = Safe.String(rL) end
                    end
                end
                if resultSet and (matchesActiveInst or matchesLiveRun) then
                    foundResults[resultSet.id] = { itemID = itemID, itemLink = link, holderName = myName, holderClass = myCls, holderLk = myLk }
                end
                if partInfo or keyInfo or resultSet then
                    foundParts[itemID] = (foundParts[itemID] or 0) + 1
                    if allowBagRecord and (matchesActiveInst or matchesLiveRun) then
                        self:RecordItemAcquisition({
                            itemID = itemID,
                            itemLink = link,
                            holderName = myName,
                            holderClass = myCls,
                            isSelf = true,
                            source = "BAG",
                            count = 1,
                        }, true)
                    end
                end
            end
        end
    end

    local hadTrackedBefore = (self._bagHeldMap and next(self._bagHeldMap) ~= nil) or (self._bagResultsMap and next(self._bagResultsMap) ~= nil)
    local hasTrackedNow = (next(foundParts) ~= nil) or (next(foundResults) ~= nil)
    if hadTrackedBefore or hasTrackedNow or allowBagRecord or (sess and sess.items and #sess.items > 0) then
        PruneIrrelevantBagItems(sess, liveSets, liveItems, inInstNow, curZone, curInstName)
    end
    self._bagHeldMap = foundParts
    self._bagResultsMap = foundResults
    if inInstNow and inGroup and not silent then
        FindSplitStatusesAndMaybeAlert(self, true)
    end
    if ns.Emit and (allowBagRecord or hadTrackedBefore or hasTrackedNow or (self.frame and self.frame.IsShown and self.frame:IsShown())) then
        ns:Emit("LOOT_TRACKER_UPDATED", "BAG")
    end
end

function LootTracker:ApplyTradeTransfer(fromName, fromLk, toName, toLk, toCls, itemLink, itemID, count)
    if not self:IsEnabled() then return false end
    local sess = EnsureCharSession(self)
    local cleanLink = Safe.String(itemLink)
    local idNum = tonumber(itemID) or (cleanLink and ExtractItemIdFromLink(cleanLink))
    local resolvedId, resolvedName, quality, iconTex, classID = ResolveSafeItemMeta(cleanLink or idNum)
    idNum = resolvedId or idNum
    if not (idNum or (resolvedName and resolvedName ~= "")) then return false end
    local partInfo, resultSet, keyInfo = MatchCatalogInfo(idNum, resolvedName, classID)
    if not ComputeIsTrackedProgressionItem(partInfo, resultSet, keyInfo, classID) then
        return false
    end
    local stackKey = BuildItemStackKey(cleanLink, idNum, resolvedName)
    local oldEntryKey = (fromLk or "") .. "::" .. stackKey
    local oldRec = sess.byKey[oldEntryKey]
    local moveQty = math.max(1, tonumber(count) or 1)
    if oldRec then
        local rem = (tonumber(oldRec.count) or 1) - moveQty
        if rem <= 0 then
            for i = #sess.items, 1, -1 do
                if sess.items[i] == oldRec then
                    table.remove(sess.items, i)
                    break
                end
            end
            sess.byKey[oldEntryKey] = nil
        else
            oldRec.count = rem
        end
    end
    return self:RecordItemAcquisition({
        itemID = idNum,
        itemLink = cleanLink,
        itemName = resolvedName,
        quality = quality,
        holderName = toName,
        holderClass = toCls,
        isSelf = (Compat and Compat.IsMe and Compat.IsMe(toName)) == true,
        source = "TRADE",
        count = moveQty,
    }, false)
end

function LootTracker:GetSessionItems(filterMode, searchQuery, playerFilterLk)
    local sess = EnsureCharSession(self)
    local items = sess.items or {}
    local mode = filterMode or "important"
    local q = TrimText(searchQuery)
    local qLow = q ~= "" and LowerUtf8Safe(q) or nil
    local pFilter = (playerFilterLk and playerFilterLk ~= "") and playerFilterLk or nil
    local out = {}
    for _, rec in ipairs(items) do
        if type(rec) == "table" then
            local passPlayer = (not pFilter) or (rec.holderLk == pFilter)
            local passQuery = true
            if qLow then
                local iLow = LowerUtf8Safe(rec.itemName or "")
                local hLow = LowerUtf8Safe(rec.holderName or "")
                local zLow = LowerUtf8Safe(rec.keyZone or rec.zone or "")
                passQuery = (iLow:find(qLow, 1, true) ~= nil)
                    or (hLow:find(qLow, 1, true) ~= nil)
                    or (zLow:find(qLow, 1, true) ~= nil)
            end
            if passPlayer and passQuery then
                out[#out + 1] = rec
            end
        end
    end
    return out
end

function LootTracker:GetPlayerSummaries(filterMode, searchQuery)
    local filtered = self:GetSessionItems(filterMode, searchQuery, nil)
    local byPlayer = {}
    local list = {}
    for _, rec in ipairs(filtered) do
        local pLk = rec.holderLk or MakePlayerLookupKey(rec.holderName or "?")
        local grp = byPlayer[pLk]
        if not grp then
            grp = {
                holderLk = pLk,
                holderName = rec.holderName or "?",
                holderClass = rec.holderClass,
                isSelf = rec.isSelf == true,
                totalItems = 0,
                specialCount = 0,
                questCount = 0,
                rarePlusCount = 0,
                latestTs = 0,
                items = {},
            }
            byPlayer[pLk] = grp
            list[#list + 1] = grp
        end
        grp.items[#grp.items + 1] = rec
        grp.totalItems = grp.totalItems + 1
        if rec.isSpecial then grp.specialCount = grp.specialCount + 1 end
        if rec.isQuest then grp.questCount = grp.questCount + 1 end
        if (rec.quality or 1) >= 3 then grp.rarePlusCount = grp.rarePlusCount + 1 end
        if (rec.ts or 0) > grp.latestTs then grp.latestTs = rec.ts or 0 end
    end
    for _, grp in ipairs(list) do
        table.sort(grp.items, function(a, b)
            if (a.isSpecial == true) ~= (b.isSpecial == true) then return a.isSpecial == true end
            if (a.isQuest == true) ~= (b.isQuest == true) then return a.isQuest == true end
            if (a.quality or 1) ~= (b.quality or 1) then return (a.quality or 1) > (b.quality or 1) end
            if (a.ts or 0) ~= (b.ts or 0) then return (a.ts or 0) > (b.ts or 0) end
            return tostring(a.itemName or "") < tostring(b.itemName or "")
        end)
    end
    table.sort(list, function(a, b)
        if a.specialCount ~= b.specialCount then return a.specialCount > b.specialCount end
        if a.questCount ~= b.questCount then return a.questCount > b.questCount end
        if a.totalItems ~= b.totalItems then return a.totalItems > b.totalItems end
        return tostring(a.holderName or "") < tostring(b.holderName or "")
    end)
    return list
end

function LootTracker:GetSplitSetStatuses()
    local sess = EnsureCharSession(self)
    local inInstNow, _, curInstName, curZone = GetCurrentInstanceContext()
    local byItemId = {}
    for _, rec in ipairs(sess.items or {}) do
        if type(rec) == "table" and rec.itemID then
            byItemId[rec.itemID] = byItemId[rec.itemID] or {}
            byItemId[rec.itemID][#byItemId[rec.itemID] + 1] = rec
        end
    end

    local out = {}
    for _, setDef in ipairs(SPLIT_SET_DEFS) do
        local heldParts = {}
        local missingParts = {}
        local holderMap = {}
        local holderList = {}
        local breakdownParts = {}
        local sigBits = {}
        local firstIcon = nil
        local hasLiveRec = false

        for _, part in ipairs(setDef.parts) do
            local recs = byItemId[part.itemID]
            local partName = (CItemNameFn and Safe.String(Safe.Call(CItemNameFn, part.itemID))) or L[part.nameKey]
            local partIcon = (CItemIconFn and Safe.Value(Safe.Call(CItemIconFn, part.itemID))) or nil
            if recs and #recs > 0 then
                local primary = recs[1]
                for _, cand in ipairs(recs) do
                    if cand.source ~= "BAG" then
                        hasLiveRec = true
                        primary = cand
                        break
                    end
                end
                local hName = primary.holderName or "?"
                local hLk = primary.holderLk or MakePlayerLookupKey(hName)
                if not firstIcon then firstIcon = primary.texture or partIcon end
                if not holderMap[hLk] then
                    holderMap[hLk] = { name = hName, classFile = primary.holderClass, lk = hLk }
                    holderList[#holderList + 1] = holderMap[hLk]
                end
                heldParts[#heldParts + 1] = {
                    itemID = part.itemID,
                    itemLink = primary.itemLink,
                    name = partName,
                    source = L[part.sourceKey],
                    holderName = hName,
                    holderClass = primary.holderClass,
                    holderLk = hLk,
                    texture = primary.texture or partIcon,
                }
                breakdownParts[#breakdownParts + 1] = (partName .. " -> " .. hName)
                sigBits[#sigBits + 1] = tostring(part.itemID) .. "=" .. hLk
            else
                missingParts[#missingParts + 1] = {
                    itemID = part.itemID,
                    name = partName,
                    source = L[part.sourceKey],
                    texture = partIcon,
                }
            end
        end

        local resRecs = setDef.resultItemID and byItemId[setDef.resultItemID] or nil
        if resRecs then
            for _, cand in ipairs(resRecs) do
                if cand.source ~= "BAG" then
                    hasLiveRec = true
                    break
                end
            end
        end
        local bagRes = (self._bagResultsMap and self._bagResultsMap[setDef.id]) or nil
        local zoneRelevant = inInstNow and DoesZoneKeyMatch(setDef.zoneKey, curZone, curInstName)
        if zoneRelevant or hasLiveRec then
            if (resRecs and #resRecs > 0) or bagRes then
                local winHolder = (resRecs and resRecs[1] and resRecs[1].holderName) or (bagRes and bagRes.holderName) or "?"
                local winClass = (resRecs and resRecs[1] and resRecs[1].holderClass) or (bagRes and bagRes.holderClass)
                local resIcon = (setDef.resultItemID and CItemIconFn and Safe.Value(Safe.Call(CItemIconFn, setDef.resultItemID))) or firstIcon
                local resName = (setDef.resultItemID and CItemNameFn and Safe.String(Safe.Call(CItemNameFn, setDef.resultItemID))) or (setDef.resultNameKey and L[setDef.resultNameKey]) or L[setDef.titleKey]
                out[#out + 1] = {
                    id = setDef.id,
                    titleKey = setDef.titleKey,
                    zoneKey = setDef.zoneKey,
                    purposeKey = setDef.purposeKey,
                    samePlayerRequired = setDef.samePlayerRequired == true,
                    state = "COMBINED",
                    resultName = resName,
                    resultLink = (resRecs and resRecs[1] and resRecs[1].itemLink) or (bagRes and bagRes.itemLink),
                    soleHolderName = winHolder,
                    soleHolderClass = winClass,
                    heldParts = heldParts,
                    missingParts = missingParts,
                    holders = holderList,
                    alertIcon = resIcon,
                    signature = "COMBINED:" .. tostring(winHolder),
                }
            elseif #heldParts > 0 then
                local state = "PARTIAL"
                if setDef.samePlayerRequired and #holderList >= 2 then
                    state = "SPLIT"
                elseif #missingParts == 0 then
                    state = "READY"
                end
                local includePartial = (state ~= "PARTIAL")
                    or (setDef.samePlayerRequired == true)
                    or (#heldParts >= 2)
                    or hasLiveRec
                if includePartial then
                    local heldNames = {}
                    for _, hp in ipairs(heldParts) do heldNames[#heldNames + 1] = hp.name end
                    local missingNames = {}
                    for _, mp in ipairs(missingParts) do missingNames[#missingNames + 1] = mp.name end
                    out[#out + 1] = {
                        id = setDef.id,
                        titleKey = setDef.titleKey,
                        zoneKey = setDef.zoneKey,
                        purposeKey = setDef.purposeKey,
                        samePlayerRequired = setDef.samePlayerRequired == true,
                        state = state,
                        totalParts = #setDef.parts,
                        heldParts = heldParts,
                        missingParts = missingParts,
                        heldNames = heldNames,
                        missingNames = missingNames,
                        holders = holderList,
                        soleHolderName = (#holderList == 1) and holderList[1].name or nil,
                        soleHolderClass = (#holderList == 1) and holderList[1].classFile or nil,
                        shortBreakdown = table.concat(breakdownParts, " · "),
                        alertIcon = firstIcon,
                        signature = table.concat(sigBits, "|"),
                    }
                end
            end
        end
    end

    -- Also expose important single-holder dungeon keys held during this run (only if zone-relevant or dropped live)
    for itemID, keyDef in pairs(SINGLE_KEY_DEFS) do
        local recs = byItemId[itemID]
        if recs and #recs > 0 then
            local rec = recs[1]
            local hasLiveKey = false
            for _, cand in ipairs(recs) do
                if cand.source ~= "BAG" then
                    hasLiveKey = true
                    rec = cand
                    break
                end
            end
            local keyZoneMatch = inInstNow and DoesZoneKeyMatch(keyDef.zoneKey, curZone, curInstName)
            if hasLiveKey or keyZoneMatch then
                local kIcon = (CItemIconFn and Safe.Value(Safe.Call(CItemIconFn, itemID))) or rec.texture
                out[#out + 1] = {
                    id = "key:" .. tostring(itemID),
                    isSingleKey = true,
                    titleKey = keyDef.nameKey,
                    zoneKey = keyDef.zoneKey,
                    purposeKey = keyDef.noteKey,
                    state = "KEY_HELD",
                    soleHolderName = rec.holderName or "?",
                    soleHolderClass = rec.holderClass,
                    heldParts = {
                        {
                            itemID = itemID,
                            itemLink = rec.itemLink,
                            name = rec.itemName or L[keyDef.nameKey],
                            holderName = rec.holderName or "?",
                            holderClass = rec.holderClass,
                            holderLk = rec.holderLk,
                            texture = kIcon,
                        },
                    },
                    missingParts = {},
                    holders = { { name = rec.holderName or "?", classFile = rec.holderClass, lk = rec.holderLk } },
                    alertIcon = kIcon,
                }
            end
        end
    end

    table.sort(out, function(a, b)
        local rank = { SPLIT = 1, PARTIAL = 2, READY = 3, KEY_HELD = 4, COMBINED = 5 }
        local ra, rb = rank[a.state] or 9, rank[b.state] or 9
        if ra ~= rb then return ra < rb end
        return tostring(a.id or "") < tostring(b.id or "")
    end)
    return out
end

function LootTracker:GetCounts()
    local sess = EnsureCharSession(self)
    local total = #(sess.items or {})
    local important, special = 0, 0
    for _, rec in ipairs(sess.items or {}) do
        if rec.isImportant then important = important + 1 end
        if rec.isSpecial then special = special + 1 end
    end
    return total, important, special
end

function LootTracker:BuildPartyNoticeDraft(setStatus)
    if type(setStatus) ~= "table" then return nil end
    local slash = (Compat and Compat.IsInRaid and Compat.IsInRaid()) and "/ra " or "/p "
    if Compat and Compat.IsInGroup and not Compat.IsInGroup() then
        slash = ""
    end
    local zoneTitle = L[setStatus.titleKey] or setStatus.id
    if setStatus.state == "SPLIT" then
        local bits = {}
        for _, hp in ipairs(setStatus.heldParts or {}) do
            bits[#bits + 1] = (hp.itemLink or hp.name) .. " -> " .. tostring(hp.holderName or "?")
        end
        return slash .. "[SC] " .. string.format(L["%s is split! %s"], zoneTitle, table.concat(bits, " | "))
    elseif setStatus.state == "PARTIAL" then
        local sole = setStatus.soleHolderName or "?"
        local heldTxt = table.concat(setStatus.heldNames or {}, ", ")
        local missTxt = table.concat(setStatus.missingNames or {}, ", ")
        return slash .. "[SC] " .. string.format(L["%s has %s — let %s pick up %s to combine!"], sole, heldTxt, sole, missTxt)
    elseif setStatus.state == "KEY_HELD" then
        local hp = setStatus.heldParts and setStatus.heldParts[1]
        return slash .. "[SC] " .. string.format(L["%s has %s"], tostring(setStatus.soleHolderName or "?"), (hp and (hp.itemLink or hp.name)) or zoneTitle)
    elseif setStatus.state == "COMBINED" then
        return slash .. "[SC] " .. string.format(L["%s is ready with %s!"], setStatus.resultLink or setStatus.resultName or zoneTitle, tostring(setStatus.soleHolderName or "?"))
    end
    return nil
end

function LootTracker:OpenChatDraft(text)
    if not text or text == "" then return false end
    local chatActive = (not Compat or not Compat.IsOfficialChatMode or not Compat.IsOfficialChatMode())
        and (not Compat or not Compat.IsModuleEnabled or Compat.IsModuleEnabled("chat"))
        and (not ns.db or not ns.db.settings or ns.db.settings.quickReplyEnabled ~= false)
    if chatActive and ns.QuickReply and ns.QuickReply.OpenThread and ns.Chat and ns.Chat.threads then
        local targetKey, body = nil, text
        if text:match("^/ra%s+") then
            if ns.Chat.threads["ch:raid"] then
                targetKey = "ch:raid"
                body = text:gsub("^/ra%s+", "", 1)
            end
        elseif text:match("^/p%s+") then
            local inInst = IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
            if inInst and ns.Chat.threads["ch:instance"] then
                targetKey = "ch:instance"
            elseif ns.Chat.threads["ch:party"] then
                targetKey = "ch:party"
            elseif ns.Chat.threads["ch:instance"] then
                targetKey = "ch:instance"
            end
            if targetKey then
                body = text:gsub("^/p%s+", "", 1)
            end
        elseif ns.Chat.threads["ch:general"] then
            targetKey = "ch:general"
            body = text
        end
        if targetKey and ns.QuickReply:OpenThread(targetKey, true, body) then
            return true
        end
    end
    if ChatFrameUtil and ChatFrameUtil.OpenChat then
        pcall(ChatFrameUtil.OpenChat, text)
        return true
    elseif ChatFrame_OpenChat then
        pcall(ChatFrame_OpenChat, text)
        return true
    end
    return false
end

function LootTracker:OnChatMsgLoot(rawMsg, rawGuid)
    if not self:IsFeatureAddonLoaded() then return end
    local msg = Safe.String(rawMsg)
    if not msg or not msg:find("|Hitem:", 1, true) then return end
    local inGroup = Compat and Compat.IsInGroup and Compat.IsInGroup()
    if not inGroup and not self:IsEnabled() then
        return
    end
    local senderGuid = Safe.String(rawGuid)
    local patterns = BuildLootPatterns(self)
    for _, pat in ipairs(patterns) do
        local c1, c2, c3 = msg:match(pat.pattern)
        if c1 then
            local caps = { c1, c2, c3 }
            local parsed = {}
            for i, field in ipairs(pat.order) do
                parsed[field] = caps[i]
            end
            for i = 1, #caps do
                local v = caps[i]
                if type(v) == "string" then
                    if v:find("Hitem:", 1, true) then
                        parsed.link = v
                        if pat.order[i] == "player" then
                            parsed.player = nil
                        end
                    elseif v:match("^%d+$") and pat.order[i] == "player" then
                        parsed.player = nil
                    end
                end
            end
            local link = parsed.link or ExtractFirstItemLink(msg)
            if link then
                local isSelf = (pat.isSelf == true) or (parsed.player and IsSelfPronounToken(NormalizePlayerToken(parsed.player)))
                local holderName = isSelf and GetMyFullNameAndClass() or NormalizePlayerToken(parsed.player)
                self:RecordItemAcquisition({
                    itemLink = link,
                    holderName = holderName,
                    holderGuid = senderGuid,
                    isSelf = isSelf,
                    source = pat.source,
                    count = tonumber(parsed.count) or 1,
                    fromLiveGroup = inGroup == true,
                    dedupSameWindow = (pat.source == "WON"),
                }, false)
            end
            return
        end
    end
end

local function SnapshotTradeItems()
    local pItems, tItems = {}, {}
    if GetTradePlayerItemLink then
        for i = 1, 6 do
            local okL, rawL = pcall(GetTradePlayerItemLink, i)
            local cleanL = okL and Safe.String(rawL) or nil
            if cleanL then
                local qty = 1
                if GetTradePlayerItemInfo then
                    local okQ, _, _, numQ = pcall(GetTradePlayerItemInfo, i)
                    if okQ then qty = math.max(1, Safe.Number(numQ) or 1) end
                end
                pItems[#pItems + 1] = { link = cleanL, itemID = ExtractItemIdFromLink(cleanL), count = qty }
            end
        end
    end
    if GetTradeTargetItemLink then
        for i = 1, 6 do
            local okL, rawL = pcall(GetTradeTargetItemLink, i)
            local cleanL = okL and Safe.String(rawL) or nil
            if cleanL then
                local qty = 1
                if GetTradeTargetItemInfo then
                    local okQ, _, _, numQ = pcall(GetTradeTargetItemInfo, i)
                    if okQ then qty = math.max(1, Safe.Number(numQ) or 1) end
                end
                tItems[#tItems + 1] = { link = cleanL, itemID = ExtractItemIdFromLink(cleanL), count = qty }
            end
        end
    end
    return pItems, tItems
end

local function CommitPendingTrade(self, draft)
    if not draft or draft.committed or draft.cancelled then return end
    draft.committed = true
    self._pendingClosingTrade = nil
    local pItems = draft._lastPlayerItems or draft.playerItems or {}
    local tItems = draft._lastTargetItems or draft.targetItems or {}
    local myName, myCls = GetMyFullNameAndClass()
    local myLk = MakePlayerLookupKey(myName)
    local peerName = draft.targetName or "?"
    local peerLk = MakePlayerLookupKey(peerName)
    local peerCls = LookupGroupMemberClass(peerName, peerLk, draft.targetGuid)
    for _, it in ipairs(pItems) do
        self:ApplyTradeTransfer(myName, myLk, peerName, peerLk, peerCls, it.link, it.itemID, it.count)
    end
    for _, it in ipairs(tItems) do
        self:ApplyTradeTransfer(peerName, peerLk, myName, myLk, myCls, it.link, it.itemID, it.count)
    end
end

function LootTracker:SyncEvents()
    local modLoaded = self:IsFeatureAddonLoaded()
    local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
    local wantActive = addonOn and modLoaded and (self:IsEnabled() or not self:HasAnsweredPrompt())
    if wantActive and not self._eventsActive then
        self._eventsActive = true
        ns.RegisterEvent(self, "CHAT_MSG_LOOT", function(_, _, msg, _, _, _, _, _, _, _, _, _, _, guid)
            self:OnChatMsgLoot(msg, guid)
        end)
        ns.RegisterEvent(self, "ENCOUNTER_END", function(_, _, _, encName)
            local cleanBoss = Safe.String(encName)
            if cleanBoss then
                self._lastBossName = cleanBoss
                self._lastBossAt = time()
            end
        end)
        ns.RegisterEvent(self, "ENCOUNTER_LOOT_RECEIVED", function(_, _, _, itemID, itemLink, qty, playerName, classFileName)
            if not self:IsEnabled() then return end
            if not (Compat and Compat.IsInGroup and Compat.IsInGroup()) then return end
            local cleanLink = Safe.String(itemLink)
            local cleanPlayer = Safe.String(playerName)
            if not cleanLink or not cleanPlayer then return end
            self:RecordItemAcquisition({
                itemID = Safe.Number(itemID),
                itemLink = cleanLink,
                holderName = cleanPlayer,
                holderClass = Safe.String(classFileName),
                isSelf = (Compat and Compat.IsMe and Compat.IsMe(cleanPlayer)) == true,
                source = "MASTER",
                count = Safe.Number(qty) or 1,
                fromLiveGroup = true,
                dedupSameWindow = true,
            }, false)
        end)
        ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", function()
            if not self:IsEnabled() or self._bagScanQueued then return end
            self._bagScanQueued = true
            if C_Timer and C_Timer.After then
                C_Timer.After(0.45, function()
                    LootTracker._bagScanQueued = false
                    LootTracker:ScanOwnBags(false)
                end)
            else
                LootTracker._bagScanQueued = false
                LootTracker:ScanOwnBags(false)
            end
        end)
        ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
            CheckAutoSessionReset(self, "ZONE")
            MaybePromptOnDungeonEntry(self)
            if self:IsEnabled() then
                self:ScanOwnBags(true)
            end
        end)
        ns.RegisterEvent(self, "ZONE_CHANGED_NEW_AREA", function()
            CheckAutoSessionReset(self, "ZONE")
            MaybePromptOnDungeonEntry(self)
        end)
        ns.RegisterEvent(self, "GROUP_ROSTER_UPDATE", function()
            CheckAutoSessionReset(self, "GROUP_JOINED_OR_CHANGED")
            if self:IsEnabled() and Compat and Compat.IsInGroup and Compat.IsInGroup() then
                self:ScanOwnBags(true)
            end
        end)
        ns.RegisterEvent(self, "CHAT_MSG_SYSTEM", function(_, _, rawMsg)
            local clean = Safe.String(rawMsg)
            if not clean then return end
            local resetFmt = Safe.String(_G.INSTANCE_RESET_SUCCESS)
            if resetFmt then
                if self._instanceResetFmtSrc ~= resetFmt then
                    self._instanceResetFmtSrc = resetFmt
                    local esc = EscapeLuaPattern(resetFmt)
                    self._instanceResetPat = "^" .. esc:gsub("%%%%s", ".+") .. "$"
                end
                if self._instanceResetPat and clean:find(self._instanceResetPat) then
                    CheckAutoSessionReset(self, "RESET_INSTANCE")
                end
            end
        end)
        ns.RegisterEvent(self, "TRADE_SHOW", function()
            local npcGuid = UnitGUID and Safe.String(Safe.Call(UnitGUID, "NPC")) or nil
            local resolved = Compat and Compat.ResolveUnitFullName and Compat.ResolveUnitFullName("NPC", npcGuid, nil, true)
            local peerName = (resolved and resolved.fullName)
                or (UnitName and Safe.String(Safe.Call(UnitName, "NPC")))
                or "?"
            self._activeTrade = { targetName = peerName, targetGuid = npcGuid, playerItems = {}, targetItems = {} }
        end)
        local function RefreshTradeSnapshot()
            if not self._activeTrade or self._activeTrade.committed then return end
            local pItems, tItems = SnapshotTradeItems()
            self._activeTrade.playerItems = pItems
            self._activeTrade.targetItems = tItems
            if #pItems > 0 or #tItems > 0 then
                self._activeTrade._lastPlayerItems = pItems
                self._activeTrade._lastTargetItems = tItems
            end
        end
        ns.RegisterEvent(self, "TRADE_PLAYER_ITEM_CHANGED", RefreshTradeSnapshot)
        ns.RegisterEvent(self, "TRADE_TARGET_ITEM_CHANGED", RefreshTradeSnapshot)
        ns.RegisterEvent(self, "TRADE_ACCEPT_UPDATE", function(_, _, pAcc, tAcc)
            RefreshTradeSnapshot()
            if self._activeTrade and Safe.Bool(pAcc) == true and Safe.Bool(tAcc) == true then
                self._activeTrade.bothAcceptedAt = time()
            end
        end)
        ns.RegisterEvent(self, "TRADE_CLOSED", function()
            local draft = self._activeTrade
            if draft and not draft.committed and not draft.cancelled then
                self._pendingClosingTrade = draft
                if draft.bothAcceptedAt and C_Timer and C_Timer.After then
                    C_Timer.After(0.55, function()
                        if LootTracker._pendingClosingTrade == draft then
                            CommitPendingTrade(LootTracker, draft)
                        end
                    end)
                end
            end
            self._activeTrade = nil
        end)
        ns.RegisterEvent(self, "UI_INFO_MESSAGE", function(_, _, _, msg)
            local cleanMsg = Safe.String(msg)
            local tradeDone = Safe.String(_G.ERR_TRADE_COMPLETE)
            if cleanMsg and tradeDone and cleanMsg == tradeDone and self._pendingClosingTrade then
                CommitPendingTrade(self, self._pendingClosingTrade)
            end
        end)
    elseif (not wantActive) and self._eventsActive then
        self._eventsActive = false
        for _, ev in ipairs({
            "CHAT_MSG_LOOT", "ENCOUNTER_END", "ENCOUNTER_LOOT_RECEIVED", "BAG_UPDATE_DELAYED",
            "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE",
            "CHAT_MSG_SYSTEM", "TRADE_SHOW", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED",
            "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "UI_INFO_MESSAGE",
        }) do
            ns.UnregisterEvent(self, ev)
        end
    end
end

function LootTracker:Init()
    if self.initialized then return end
    self.initialized = true
    if not self:IsFeatureAddonLoaded() then
        return
    end
    EnsureCharSession(self)
    self:SyncEvents()
    if ns.On then
        ns:On("SETTINGS_UPDATED", function()
            LootTracker:SyncEvents()
        end)
        ns:On("LOOT_ROLL_UPDATED", function(rollID)
            if not LootTracker:IsEnabled() or not (ns.LootRoll and ns.LootRoll.GetRollByID) then return end
            local rId = tonumber(rollID)
            if not rId then return end
            local rec = ns.LootRoll:GetRollByID(rId)
            if rec and rec.resolved and rec.winnerName and not rec.allPassed and not rec.isSimulated then
                LootTracker:RecordItemAcquisition({
                    itemID = rec.itemID,
                    itemLink = rec.link,
                    itemName = rec.name,
                    quality = rec.quality,
                    holderName = rec.winnerName,
                    holderClass = rec.winnerClass,
                    isSelf = rec.winnerIsMe == true,
                    source = (rec.isMasterLoot and "MASTER") or "WON",
                    rollChoice = rec.winnerChoice,
                    bossName = rec.bossName,
                    count = rec.count or 1,
                    dedupSameWindow = true,
                }, false)
            end
        end)
    end
    if self:IsEnabled() and Compat and Compat.IsInGroup and Compat.IsInGroup() then
        self:ScanOwnBags(true)
    end
end

function LootTracker:TrimRuntimeCaches(hardTrim)
    if type(self._pendingFirstPromptBuffer) == "table" and #self._pendingFirstPromptBuffer > (hardTrim and 0 or MAX_PENDING_BUFFER) then
        self._pendingFirstPromptBuffer = {}
    end
    local sess = self.session
    if type(sess) == "table" and type(sess.items) == "table" and #sess.items > MAX_SESSION_ITEMS then
        for i = #sess.items, MAX_SESSION_ITEMS + 1, -1 do
            local rem = sess.items[i]
            sess.items[i] = nil
            if type(rem) == "table" and rem.entryKey and type(sess.byKey) == "table" then
                sess.byKey[rem.entryKey] = nil
            end
        end
    end
end
