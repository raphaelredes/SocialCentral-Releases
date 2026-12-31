local _, ns = ...

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat

-- Official Blizzard-compliant Collectible & Resource Highlight engine.
-- Uses ONLY official client Classic Sparkle / Outline graphics CVars (restored on disable),
-- native MINIMAP_UPDATE_TRACKING events, and passive Soft-Target observation if enabled by user.
-- Zero terrain scanning, zero automation, zero nameplate CVar tampering, zero idle CPU.
local Gather = {
    initialized = false,
    pendingCVarSync = false,
    pendingPrompt = nil,
    activeNode = nil,
    activeProfTracking = {},
    learnedProfessions = { HERB = false, ORE = false, FISH = false },
    professionsScanReady = false,
    baselineTrackingCaptured = false,
    sessionPromptSnoozed = false,
    lastSoundAt = 0,
    lastAnnouncedGuid = nil,
    lastEventGuid = nil,
}
ns.GatherHighlight = Gather
table.insert(ns.modules, Gather)

local PLAY_SOUND_COOLDOWN = 3.0
local ALERT_SOUND_ID = 3175 -- UI Quest/Map ping sound (soft, unobtrusive)

-- Whitelisted official Soft-Target & sparkle CVars only (NEVER touches nameplateShow* CVars or quest/enemy Outline).
local MANAGED_CVAR_NAMES = {
    "SoftTargetInteract",
    "SoftTargetInteractArc",
    "SoftTargetInteractRange",
    "SoftTargetNameplateInteract",
    "SoftTargetIconGameObject",
    "SoftTargetIconInteract",
    "SoftTargetIconSize",
    "SoftTargetNameplateSize",
    "outlineModeShowLootEffectWhenDisabled",
}

local LEGACY_OUTLINE_CVARS = {
    "Outline",
    "graphicsOutlineMode",
    "OutlineEngineMode",
}

local CLASSIC_TRACKING_TEXTURES = {
    [133939] = { kind = "HERB", icon = "Interface\\Icons\\INV_Misc_Flower_02", labelKey = "Herb" },
    [136244] = { kind = "HERB", icon = "Interface\\Icons\\Trade_Herbalism", labelKey = "Herb" },
    [136025] = { kind = "ORE", icon = "Interface\\Icons\\Spell_Nature_Earthquake", labelKey = "Mineral / Ore" },
    [134708] = { kind = "ORE", icon = "Interface\\Icons\\Trade_Mining", labelKey = "Mineral / Ore" },
    [133883] = { kind = "FISH", icon = "Interface\\Icons\\INV_Misc_Fish_02", labelKey = "Fishing Pool" },
    [136245] = { kind = "FISH", icon = "Interface\\Icons\\Trade_Fishing", labelKey = "Fishing Pool" },
    [135725] = { kind = "TREASURE", icon = "Interface\\Icons\\Racial_Dwarf_FindTreasure", labelKey = "Treasure / Resource" },
}

local TRACKING_SPELL_IDS = {
    [2383]  = { kind = "HERB", icon = "Interface\\Icons\\INV_Misc_Flower_02", labelKey = "Herb" }, -- Find Herbs
    [2580]  = { kind = "ORE", icon = "Interface\\Icons\\Spell_Nature_Earthquake", labelKey = "Mineral / Ore" }, -- Find Minerals
    [43308] = { kind = "FISH", icon = "Interface\\Icons\\INV_Misc_Fish_02", labelKey = "Fishing Pool" }, -- Find Fish
    [2481]  = { kind = "TREASURE", icon = "Interface\\Icons\\Racial_Dwarf_FindTreasure", labelKey = "Treasure / Resource" }, -- Find Treasure
}

local TRACKING_CATEGORIES = {
    {
        kind = "HERB",
        fallbackIcon = "Interface\\Icons\\Trade_Herbalism",
        tokens = {
            "find herbs", "herbalism", "herb",
            "localizar ervas", "encontrar ervas", "herborismo", "ervas",
            "buscar hierbas", "encontrar hierbas", "herboristeria", "hierbas",
        },
    },
    {
        kind = "ORE",
        fallbackIcon = "Interface\\Icons\\Trade_Mining",
        tokens = {
            "find minerals", "mining", "minerals",
            "localizar minerios", "encontrar minerios", "mineracao", "minerios",
            "buscar minerales", "encontrar minerales", "mineria", "minerales",
        },
    },
    {
        kind = "FISH",
        fallbackIcon = "Interface\\Icons\\Trade_Fishing",
        tokens = {
            "find fish", "fishing",
            "localizar peixes", "encontrar peixes", "pescaria", "pesca", "cardume",
            "buscar bancos de peces", "encontrar peces", "peces",
        },
    },
    {
        kind = "TREASURE",
        fallbackIcon = "Interface\\Icons\\INV_Misc_Map_01",
        tokens = {
            "find treasure", "find timber", "treasure", "timber",
            "localizar tesouros", "tesouros", "madeira",
            "buscar tesoros", "tesoros", "madera",
        },
    },
}

-- Verified Classic / TBC / WotLK GameObject Entry IDs for gathering nodes & treasure chests.
-- Language-independent ground truth from UnitGUID("softinteract").
local NODE_ENTRY_IDS = {
    -- Herbs (Classic, TBC & WotLK)
    [1617] = "HERB",   -- Silverleaf
    [1618] = "HERB",   -- Peacebloom
    [1619] = "HERB",   -- Earthroot
    [1620] = "HERB",   -- Mageroyal
    [1621] = "HERB",   -- Briarthorn
    [1622] = "HERB",   -- Bruiseweed
    [1623] = "HERB",   -- Wild Steelbloom
    [1624] = "HERB",   -- Kingsblood
    [1628] = "HERB",   -- Grave Moss
    [2041] = "HERB",   -- Liferoot
    [2042] = "HERB",   -- Fadeleaf
    [2043] = "HERB",   -- Khadgar's Whisker
    [2044] = "HERB",   -- Wintersbite
    [2045] = "HERB",   -- Stranglekelp
    [2046] = "HERB",   -- Goldthorn
    [2866] = "HERB",   -- Firebloom
    [142140] = "HERB", -- Purple Lotus
    [142141] = "HERB", -- Arthas' Tears
    [142142] = "HERB", -- Sungrass
    [142143] = "HERB", -- Blindweed
    [142144] = "HERB", -- Ghost Mushroom
    [142145] = "HERB", -- Gromsblood
    [176583] = "HERB", -- Golden Sansam
    [176584] = "HERB", -- Dreamfoil
    [176586] = "HERB", -- Mountain Silversage
    [176587] = "HERB", -- Plaguebloom
    [176588] = "HERB", -- Icecap
    [176589] = "HERB", -- Black Lotus
    [181270] = "HERB", -- Felweed
    [190172] = "HERB", -- Icethorn

    -- Mining Veins & Deposits
    [324] = "ORE",     -- Small Thorium Vein
    [1731] = "ORE",    -- Copper Vein
    [1732] = "ORE",    -- Tin Vein
    [1733] = "ORE",    -- Silver Vein
    [1734] = "ORE",    -- Gold Vein
    [1735] = "ORE",    -- Iron Deposit
    [2040] = "ORE",    -- Mithril Deposit
    [2047] = "ORE",    -- Truesilver Deposit
    [165658] = "ORE",  -- Dark Iron Deposit
    [175404] = "ORE",  -- Rich Thorium Vein
    [181555] = "ORE",  -- Fel Iron Deposit
    [189978] = "ORE",  -- Cobalt Deposit

    -- Fishing Pools & Wreckage
    [180662] = "FISH", -- Schooner Wreckage
    [180685] = "FISH", -- Waterlogged Wreckage
    [180751] = "FISH", -- Floating Wreckage
    [180901] = "FISH", -- Bloodsail Wreckage

    -- Treasure Chests
    [2843] = "TREASURE",   -- Battered Chest
    [2850] = "TREASURE",   -- Solid Chest
    [2852] = "TREASURE",   -- Solid Chest
    [2855] = "TREASURE",   -- Solid Chest
    [75296] = "TREASURE",  -- Large Iron Bound Chest
    [106318] = "TREASURE", -- Battered Chest
    [106319] = "TREASURE", -- Battered Chest
}

local NODE_META_BY_KIND = {
    HERB = { icon = "Interface\\Icons\\Trade_Herbalism", labelKey = "Herb" },
    ORE = { icon = "Interface\\Icons\\Trade_Mining", labelKey = "Mineral / Ore" },
    FISH = { icon = "Interface\\Icons\\Trade_Fishing", labelKey = "Fishing Pool" },
    TREASURE = { icon = "Interface\\Icons\\INV_Misc_Map_01", labelKey = "Treasure / Resource" },
}

-- Strict padded-word / phrase tokens (all normalized accent-folded lowercase with punctuation replaced by single spaces).
local NODE_KEYWORDS = {
    HERB = {
        -- Classic Herbs (EN / PT-BR / ES)
        "peacebloom", "flor da paz", "botao da paz", "flor de paz",
        "silverleaf", "folha prata", "folha prateada", "hojaplata",
        "earthroot", "raiz telurica", "raiz de tierra",
        "mageroyal", "magia real", "magi real", "marregal",
        "briarthorn", "cravespinho", "brezospina",
        "stranglekelp", "ervamossa", "erva mossa", "alga estranguladora", "algas estranguladoras",
        "bruiseweed", "erva maculada", "hierba cardenal",
        "wild steelbloom", "steelbloom", "acoro", "aco flor", "acero salvaje",
        "grave moss", "musgo de tumba", "musgo de tumbas",
        "kingsblood", "sangue real", "sanguerregia", "sangre de reyes",
        "liferoot", "raiz da vida", "vidarraiz",
        "fadeleaf", "folha oculta", "palida",
        "goldthorn", "espinho de ouro", "espina de oro",
        "khadgar s whisker", "bigode de khadgar", "mostacho de khadgar", "vibrisa de khadgar",
        "wintersbite", "boquinha do inverno", "dente de inverno", "ivernalis",
        "firebloom", "flor de fogo", "botao de fogo", "ignidea", "flor de fuego",
        "purple lotus", "lotus roxo", "loto morado", "loto purpura",
        "arthas tears", "lagrimas de arthas",
        "sungrass", "ervassol", "solea",
        "blindweed", "cegavidro", "erva cega", "carolina",
        "ghost mushroom", "cogumelo fantasma", "champinon fantasma",
        "gromsblood", "sangue de grom", "sangre de grom",
        "golden sansam", "sansam dourado", "sansam dorado", "sansam",
        "dreamfoil", "folha de sonho", "folha dos sonhos", "hojasueno",
        "mountain silversage", "silversage", "salvia prata", "salvia prateada", "salvia silvestre", "salviargenta",
        "plaguebloom", "flor da peste", "pragonia", "musgopena",
        "icecap", "chapeu de gelo", "setelo",
        "black lotus", "lotus preto", "lotus negro", "loto negro",
        "bloodvine", "vinha sangrenta",
        -- TBC / WotLK / Cataclysm Herbs
        "felweed", "erva vil", "hierba vil",
        "dreaming glory", "gloria onirica", "gloria de ensueno",
        "ragveil", "veu rag", "capim rag", "velada",
        "flame cap", "chapeu de chama", "seta flamigera",
        "terocone", "tero cone", "teropina",
        "ancient lichen", "liquen anciao", "liquen antigo", "liquen antiguo",
        "netherbloom", "flor abissal", "flor do eter", "flor abisal",
        "nightmare vine", "vinha do pesadelo", "vid pesadilla",
        "mana thistle", "cardo de mana",
        "goldclover", "trevo dourado", "trevo de ouro", "trebol de oro",
        "tiger lily", "lirio tigre", "atirrio",
        "talandra s rose", "rosa de talandra",
        "adder s tongue", "lingua de vibora", "lengua de vibora",
        "deadnettle", "urtiga morta", "ortiga muerta",
        "firethorn", "espinho de fogo",
        "lichbloom", "flor de lich", "flor exanime",
        "icethorn", "espinho de gelo", "espina de hielo",
        "frost lotus", "lotus gelido", "loto de escarcha",
        "cinderbloom", "stormvine", "whiptail", "heartblossom", "twilight jasmine", "azshara s veil",
    },
    ORE = {
        -- Explicit mining containers/patterns (avoid matching bare "iron gate" / "gold coin" / "silver cup")
        "copper vein", "tin vein", "silver vein", "gold vein", "iron deposit",
        "mithril deposit", "mithril vein", "rich mithril", "ooze covered mithril",
        "truesilver", "veraprata", "dark iron deposit", "dark iron vein",
        "small thorium", "thorium vein", "rich thorium", "rich vein",
        "ooze covered vein", "ooze covered deposit", "ooze covered thorium", "ooze covered silver", "ooze covered gold", "ooze covered truesilver",
        "fel iron", "ferro vil", "hierro vil",
        "adamantite", "adamantita", "khorium", "korio",
        "cobalt deposit", "rich cobalt", "deposito de cobalto", "filon de cobalto",
        "saronite deposit", "rich saronite", "deposito de saronita", "filon de saronita",
        "titanium vein", "deposito de titanio", "filon de titanio",
        "obsidium", "obsidio", "elementium vein", "pyrite deposit", "pyrite vein",
        "veio de", "veio rico", "deposito de", "deposito rico",
        "filon de", "filon rico", "veta de", "veta rica",
        "mineral vein", "minerio de",
        "mithril", "mitril", "thorium", "torio", "saronite", "saronita", "cobalt", "cobalto",
    },
    FISH = {
        "school of", "mixed school", "sagefish school", "firefin snapper school",
        "blackmouth school", "stonescale eel swarm", "floating wreckage", "floating debris",
        "schooner wreckage", "waterlogged wreckage", "bloodsail wreckage",
        "muddy churned", "pure water", "pool of fire", "steam pump flotsam", "oil spill",
        "cardume", "enxame de enguias", "destrocos flutuantes", "destrocos encharcados",
        "destrocos da escuna", "destrocos da vela", "aguas agitadas", "agua turva", "agua pura",
        "mancha de oleo",
        "banco de", "enjambre de anguilas", "restos flotantes", "restos encharcados",
        "restos de goleta", "aguas revueltas",
    },
    TREASURE = {
        "battered chest", "solid chest", "sturdy chest", "bound chest", "locked chest",
        "treasure chest", "glinting chest", "arcane chest", "dark iron chest",
        "iron bound chest", "mithril bound chest", "strongbox", "footlocker", "heavy junkbox",
        "relic coffer", "bau desgastado", "bau macico", "bau reforcado", "bau trancado",
        "bau de tesouro", "bau do tesouro", "cofre de reliquias", "cofre reforcado",
        "cofre maltrecho", "cofre solido", "cofre reforzado", "cofre cerrado",
        "cofre de tesoro", "cofre del tesoro", "caixote trancado",
        "treasure", "tesouro", "tesoro", "bau", "chest", "arcon",
    },
}

-- Whole-word exclusions for world/quest/town props (checked BEFORE name whitelist when ID is unmapped).
local UTILITY_EXCLUSIONS = {
    "perigo", "danger", "wanted", "procura", "procura se", "procurado", "recompensa", "bounty",
    "cartaz", "poster", "aviso", "mural", "quadro", "tablon", "bulletin", "notice", "board", "lista",
    "sign", "signpost", "placa", "plaque", "tabuleta", "command", "map", "mapa", "note", "nota", "bilhete",
    "mailbox", "caixa de correio", "correio", "buzon",
    "anvil", "bigorna", "yunque", "forge", "forja", "fragua",
    "campfire", "fogueira", "hoguera", "bonfire",
    "portal", "summoning", "pedra de evocacao", "piedra de invocacion", "meeting stone",
    "chair", "cadeira", "silla", "stool", "banquinho", "bench", "banco",
    "door", "porta", "puerta", "gate", "portao", "verja", "elevator", "elevador",
    "crate", "caixa", "caja", "caixote", "barrel", "barril", "tonel", "keg",
    "ladder", "escada", "escalera", "lever", "alavanca", "palanca", "switch", "button", "botao",
    "book", "livro", "libro", "tome", "tomo", "letter", "carta", "journal", "diario", "diary", "scroll", "pergaminho",
    "candle", "vela", "torch", "tocha", "antorcha", "brazier", "braseiro",
    "bed", "cama", "tent", "tenda", "tienda", "altar", "shrine", "santuario", "statue", "estatua",
    "fountain", "fonte", "fuente", "table", "mesa", "mission table", "mesa de missoes",
    "guild vault", "cofre da guilda", "bank", "hearth", "cauldron", "caldeirao", "panela",
    "bell", "sino", "campana", "banner", "estandarte", "flag", "bandeira", "orb", "orbe",
    "cage", "jaula", "coffin", "caixao", "grave", "tumulo", "tomb", "urn", "urna",
    "rack", "estante", "well", "poco", "pozo", "flight", "teleporter", "teleport",
    "suprimento", "suprimentos", "suministro", "suministros", "municao", "municion", "ammo", "polvora", "gunpowder",
    "weapon", "weapons", "arma", "armas", "vase", "vaso", "jarro", "jarron", "garland", "guirlanda", "guirnalda",
    "armario", "cabinet", "wardrobe", "closet", "cadaver", "corpse", "esqueleto", "skeleton", "signpost", "poste",
}

local GATHER_ACCENT_FOLD = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
    ["é"] = "e", ["ê"] = "e", ["è"] = "e", ["ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
    ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ò"] = "o", ["ö"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
    ["ç"] = "c", ["ñ"] = "n",
}

local function StripLatinAccents(s)
    if type(s) ~= "string" or s == "" then
        return ""
    end
    local lower = (Compat and Compat.LowerUtf8 and Compat.LowerUtf8(s)) or s:lower()
    if lower:find("[\194-\244]") then
        lower = lower:gsub("[\194-\244][\128-\191]+", GATHER_ACCENT_FOLD)
    end
    return lower
end

local function ContainsAnyToken(haystackNorm, tokens)
    if not haystackNorm or haystackNorm == "" or not tokens then
        return false
    end
    for i = 1, #tokens do
        if haystackNorm:find(tokens[i], 1, true) then
            return true
        end
    end
    return false
end

local function BuildPaddedNorm(rawName)
    local norm = StripLatinAccents(rawName)
    if norm == "" then
        return "", ""
    end
    local cleaned = norm:gsub("[%p%c]+", " "):gsub("%s+", " "):gsub("^%s*(.-)%s*$", "%1")
    if cleaned == "" then
        return norm, ""
    end
    return norm, (" " .. cleaned .. " ")
end

local function ContainsPaddedToken(padded, tokens)
    if not padded or padded == "" or not tokens then
        return false
    end
    for i = 1, #tokens do
        if padded:find(" " .. tokens[i] .. " ", 1, true) then
            return true
        end
    end
    return false
end

local PROF_SKILL_LINE_TO_GATHER = {
    [182] = "HERB", -- Herbalism
    [186] = "ORE",  -- Mining
    [356] = "FISH", -- Fishing
}

local PROF_ICON_TO_GATHER = {
    [136244] = "HERB",
    [133939] = "HERB",
    [134708] = "ORE",
    [136025] = "ORE",
    [136248] = "ORE",
    [136245] = "FISH",
    [133883] = "FISH",
}

local PROF_NAME_TO_GATHER = {
    ["herbalism"] = "HERB",
    ["herborismo"] = "HERB",
    ["herboristeria"] = "HERB",
    ["coleta de ervas"] = "HERB",
    ["mining"] = "ORE",
    ["mineracao"] = "ORE",
    ["mineria"] = "ORE",
    ["fishing"] = "FISH",
    ["pesca"] = "FISH",
    ["pescaria"] = "FISH",
}

local function ClassifyProfessionGatherKind(name, icon, skillLineId)
    local slNum = skillLineId and tonumber(skillLineId) or nil
    if slNum and PROF_SKILL_LINE_TO_GATHER[slNum] then
        return PROF_SKILL_LINE_TO_GATHER[slNum]
    end
    local icoNum = icon and tonumber(icon) or nil
    if icoNum and PROF_ICON_TO_GATHER[icoNum] then
        return PROF_ICON_TO_GATHER[icoNum]
    end
    if type(icon) == "string" and icon ~= "" then
        local icoLow = StripLatinAccents(icon)
        if icoLow:find("trade_herbalism", 1, true) or icoLow:find("inv_misc_flower_02", 1, true) then
            return "HERB"
        elseif icoLow:find("trade_mining", 1, true) then
            return "ORE"
        elseif icoLow:find("trade_fishing", 1, true) then
            return "FISH"
        end
    end
    if type(name) == "string" and name ~= "" then
        local norm = StripLatinAccents(name):gsub("[%p%c]+", " "):gsub("%s+", " "):gsub("^%s*(.-)%s*$", "%1")
        if PROF_NAME_TO_GATHER[norm] then
            return PROF_NAME_TO_GATHER[norm]
        end
    end
    return nil
end

function Gather:UpdateCharacterProfessions()
    local nextLearned = { HERB = false, ORE = false, FISH = false }
    local scanConfirmed = false

    if GetProfessions and GetProfessionInfo then
        local okP, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
        if okP then
            local slots = {
                Safe.Value(p1),
                Safe.Value(p2),
                Safe.Value(p3),
                Safe.Value(p4),
                Safe.Value(p5),
                Safe.Value(p6),
            }
            for idx = 1, 6 do
                local pId = slots[idx]
                if pId ~= nil then
                    scanConfirmed = true
                    local okInfo, pName, pIcon, pRank, _, _, _, pSkillLine = pcall(GetProfessionInfo, pId)
                    if okInfo then
                        local rankNum = Safe.Number(pRank)
                        if rankNum == nil or rankNum >= 0 then
                            local gk = ClassifyProfessionGatherKind(Safe.String(pName), Safe.Value(pIcon), Safe.Number(pSkillLine))
                            if gk then
                                nextLearned[gk] = true
                            end
                        end
                    end
                end
            end
        end
    end

    if GetNumSkillLines and GetSkillLineInfo then
        local skillCount = Safe.Number(Safe.Call(GetNumSkillLines)) or 0
        if skillCount > 0 then
            scanConfirmed = true
            for i = 1, skillCount do
                local okS, sName, isHeader, _, sRank = pcall(GetSkillLineInfo, i)
                if okS and Safe.Value(isHeader) ~= true then
                    local cleanName = Safe.String(sName)
                    local rankNum = Safe.Number(sRank) or 0
                    if cleanName and cleanName ~= "" and rankNum > 0 then
                        local gk = ClassifyProfessionGatherKind(cleanName, nil, nil)
                        if gk then
                            nextLearned[gk] = true
                        end
                    end
                end
            end
        end
    end

    self.learnedProfessions = nextLearned
    if scanConfirmed then
        self.professionsScanReady = true
    end
    return nextLearned
end

function Gather:CanCharacterGatherCategory(category)
    if not category then
        return false
    end
    if category == "TREASURE" then
        return true
    end
    if category ~= "HERB" and category ~= "ORE" and category ~= "FISH" then
        return true
    end
    if not self.professionsScanReady then
        self:UpdateCharacterProfessions()
    end
    local profs = self.learnedProfessions
    return (type(profs) == "table" and profs[category] == true) and true or false
end

local function ExtractGameObjectEntryId(guid)
    if type(guid) ~= "string" or guid == "" then
        return nil
    end
    if not guid:find("^GameObject%-") and not guid:find("^Object%-") then
        return nil
    end
    local _, _, _, _, _, idStr = strsplit("-", guid)
    return tonumber(idStr)
end

local function IsInCombatNow()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end

local function SafeGetCVar(name)
    if not name then return nil end
    if C_CVar and C_CVar.GetCVarInfo then
        local ok, r1, _, _, _, isLocked, _, isReadOnly = pcall(C_CVar.GetCVarInfo, name)
        if ok and r1 ~= nil then
            if type(r1) == "table" then
                if r1.isLockedFromUser == true or r1.isReadOnly == true then
                    return nil
                end
                if r1.value ~= nil then
                    return tostring(r1.value)
                end
            else
                if isLocked == true or isReadOnly == true then
                    return nil
                end
                return tostring(r1)
            end
        end
    end
    if C_CVar and C_CVar.GetCVar then
        local ok, val = pcall(C_CVar.GetCVar, name)
        if ok and val ~= nil and type(val) ~= "table" then
            return tostring(val)
        end
    end
    if GetCVar then
        local ok, val = pcall(GetCVar, name)
        if ok and val ~= nil and type(val) ~= "table" then
            return tostring(val)
        end
    end
    return nil
end

local function SafeSetCVar(name, value)
    if type(name) ~= "string" or name == "" then
        return false
    end
    -- Hard compliance guard: never touch nameplate* CVars.
    if name:lower():find("^nameplate") then
        return false
    end
    if IsInCombatNow() then
        Gather.pendingCVarSync = true
        return false
    end
    local strVal = tostring(value)
    if C_CVar and C_CVar.SetCVar then
        local ok = pcall(C_CVar.SetCVar, name, strVal)
        return ok == true
    elseif SetCVar then
        local ok = pcall(SetCVar, name, strVal)
        return ok == true
    end
    return false
end

local function SnapshotAndApplySingleCVar(savedMap, name, targetVal)
    local cur = SafeGetCVar(name)
    if cur == nil then
        return false
    end
    if savedMap[name] == nil or tostring(savedMap[name]):find("^table:") then
        savedMap[name] = cur
    end
    if cur ~= tostring(targetVal) then
        return SafeSetCVar(name, targetVal)
    end
    return false
end

local function SnapshotAndRaiseMinCVar(savedMap, name, minVal)
    local cur = SafeGetCVar(name)
    if cur == nil then
        return false
    end
    if savedMap[name] == nil or tostring(savedMap[name]):find("^table:") then
        savedMap[name] = cur
    end
    if (tonumber(cur) or 0) < minVal then
        return SafeSetCVar(name, tostring(minVal))
    end
    return false
end

local function RestoreLegacyOutlineCVars(s)
    if not (s and type(s.gatherHighlightSavedCVars) == "table") then
        return
    end
    for i = 1, #LEGACY_OUTLINE_CVARS do
        local name = LEGACY_OUTLINE_CVARS[i]
        local prev = s.gatherHighlightSavedCVars[name]
        if prev ~= nil and not tostring(prev):find("^table:") then
            local cur = SafeGetCVar(name)
            if cur ~= nil and cur ~= tostring(prev) then
                SafeSetCVar(name, prev)
            end
        end
        s.gatherHighlightSavedCVars[name] = nil
    end
end

local function RestoreSavedCVars(s)
    if not (s and type(s.gatherHighlightSavedCVars) == "table") then
        return
    end
    if IsInCombatNow() then
        Gather.pendingCVarSync = true
        return
    end
    RestoreLegacyOutlineCVars(s)
    for i = 1, #MANAGED_CVAR_NAMES do
        local name = MANAGED_CVAR_NAMES[i]
        local prev = s.gatherHighlightSavedCVars[name]
        if prev ~= nil and not tostring(prev):find("^table:") then
            if name == "SoftTargetInteract" and tostring(prev) == "3" then
                prev = "1"
            elseif name == "SoftTargetIconInteract" and tostring(prev) == "0" then
                prev = "1"
            end
            local cur = SafeGetCVar(name)
            if cur ~= nil and cur ~= tostring(prev) then
                SafeSetCVar(name, prev)
            end
        end
    end
    s.gatherHighlightSavedCVars = nil
end

function Gather:SyncOfficialCVars()
    local s = ns.db and ns.db.settings
    if not s then
        return
    end
    if IsInCombatNow() then
        self.pendingCVarSync = true
        return
    end
    self.pendingCVarSync = false

    -- Always restore any legacy Outline overrides so quest targets and enemies keep normal outlines.
    RestoreLegacyOutlineCVars(s)

    local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
    local masterOn = addonOn and (s.gatherHighlightEnabled == true)
    local detectOn = masterOn and (s.gatherHighlightEnhanceRange ~= false)
    if not detectOn then
        RestoreSavedCVars(s)
        return
    end

    if type(s.gatherHighlightSavedCVars) ~= "table" then
        s.gatherHighlightSavedCVars = {}
    end
    local saved = s.gatherHighlightSavedCVars

    -- Official WoW Soft-Target forward world-object detection & overhead icon (herbs, ore, fish & chests).
    -- Arc = "1" targets forward view (matching "Nearby in front"); Range = "22" catches visible herbs without latching behind walls.
    local changed = false
    if SnapshotAndApplySingleCVar(saved, "SoftTargetInteract", "3") then changed = true end
    if SnapshotAndApplySingleCVar(saved, "SoftTargetInteractArc", "1") then changed = true end
    if SnapshotAndApplySingleCVar(saved, "SoftTargetInteractRange", "22") then changed = true end
    if SnapshotAndApplySingleCVar(saved, "SoftTargetNameplateInteract", "1") then changed = true end
    if SnapshotAndApplySingleCVar(saved, "SoftTargetIconGameObject", "1") then changed = true end
    if SnapshotAndApplySingleCVar(saved, "SoftTargetIconInteract", "1") then changed = true end
    if SnapshotAndRaiseMinCVar(saved, "SoftTargetIconSize", 36) then changed = true end
    if SnapshotAndRaiseMinCVar(saved, "SoftTargetNameplateSize", 32) then changed = true end
    SnapshotAndApplySingleCVar(saved, "outlineModeShowLootEffectWhenDisabled", "1")

    -- When Soft-Target CVars just switched ON, WoW spawns the softinteract target/plate on the next ticks.
    if changed and C_Timer and C_Timer.After then
        C_Timer.After(0.20, function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            local curS = ns.db and ns.db.settings
            if curS and curS.gatherHighlightEnabled == true and curS.gatherHighlightEnhanceRange ~= false then
                Gather:RefreshSoftInteractNode(nil, nil, true)
            end
        end)
    end
end

local function ReadTrackingInfoSafe(idx)
    if C_Minimap and C_Minimap.GetTrackingInfo then
        local ok, r1, r2, r3, r4 = pcall(C_Minimap.GetTrackingInfo, idx)
        if not ok then
            return nil
        end
        if type(r1) == "table" then
            return {
                name = Safe.String(r1.name),
                texture = Safe.Value(r1.texture),
                active = Safe.Value(r1.active) == true,
                category = Safe.Value(r1.category),
            }
        elseif type(r1) == "string" then
            return {
                name = Safe.String(r1),
                texture = Safe.Value(r2),
                active = Safe.Value(r3) == true,
                category = Safe.Value(r4),
            }
        end
    elseif GetTrackingInfo then
        local ok, rawName, tex, active, cat = pcall(GetTrackingInfo, idx)
        local name = ok and Safe.String(rawName) or nil
        if name then
            return {
                name = name,
                texture = Safe.Value(tex),
                active = Safe.Value(active) == true,
                category = Safe.Value(cat),
            }
        end
    end
    return nil
end

local function GetTrackingCountSafe()
    if C_Minimap and C_Minimap.GetNumTrackingTypes then
        local ok, count = pcall(C_Minimap.GetNumTrackingTypes)
        local n = ok and Safe.Number(count) or nil
        if n then
            return n
        end
    elseif GetNumTrackingTypes then
        local ok, count = pcall(GetNumTrackingTypes)
        local n = ok and Safe.Number(count) or nil
        if n then
            return n
        end
    end
    return 0
end

local function ClassifyTrackingName(name)
    local norm = StripLatinAccents(name)
    if norm == "" then
        return nil
    end
    for i = 1, #TRACKING_CATEGORIES do
        local cat = TRACKING_CATEGORIES[i]
        if ContainsAnyToken(norm, cat.tokens) then
            return cat.kind, cat.fallbackIcon
        end
    end
    return nil
end

local function ClassifyTrackingTexture(tex)
    if tex == nil then
        return nil
    end
    local numTex = tonumber(tex)
    if numTex and CLASSIC_TRACKING_TEXTURES[numTex] then
        local c = CLASSIC_TRACKING_TEXTURES[numTex]
        return c.kind, c.icon, L[c.labelKey]
    end
    if type(tex) == "string" and tex ~= "" then
        local norm = StripLatinAccents(tex)
        if norm:find("flower", 1, true) or norm:find("herb", 1, true) then
            return "HERB", tex, L["Herb"]
        elseif norm:find("earthquake", 1, true) or norm:find("mining", 1, true) or norm:find("mineral", 1, true) then
            return "ORE", tex, L["Mineral / Ore"]
        elseif norm:find("fish", 1, true) then
            return "FISH", tex, L["Fishing Pool"]
        elseif norm:find("treasure", 1, true) then
            return "TREASURE", tex, L["Treasure / Resource"]
        end
    end
    return nil
end

function Gather:HasAnyActiveProfTracking()
    for _, entry in pairs(self.activeProfTracking) do
        if entry and entry.active then
            return true
        end
    end
    return false
end

function Gather:GetSingleActiveTrackingKind()
    local foundKind = nil
    for _, entry in pairs(self.activeProfTracking) do
        if entry and entry.active and entry.kind then
            if foundKind and foundKind ~= entry.kind then
                return nil
            end
            foundKind = entry.kind
        end
    end
    return foundKind
end

function Gather:ScanProfessionTracking(promptMode)
    -- promptMode: "new_only" | "any_active" | "baseline"
    self:UpdateCharacterProfessions()
    local count = GetTrackingCountSafe()
    local nextActive = {}
    local newlyActivated = nil
    local firstActive = nil

    for i = 1, count do
        local info = ReadTrackingInfoSafe(i)
        if info and info.name and info.name ~= "" then
            local kind, fallbackIcon = ClassifyTrackingName(info.name)
            if not kind and info.texture then
                kind, fallbackIcon = ClassifyTrackingTexture(info.texture)
            end
            if kind and self:CanCharacterGatherCategory(kind) then
                local key = StripLatinAccents(info.name)
                if info.active then
                    local rec = {
                        kind = kind,
                        name = info.name,
                        texture = info.texture or fallbackIcon,
                        active = true,
                    }
                    nextActive[key] = rec
                    if not firstActive then
                        firstActive = rec
                    end
                    if promptMode == "new_only" and self.baselineTrackingCaptured and not self.activeProfTracking[key] and not newlyActivated then
                        newlyActivated = rec
                    end
                end
            end
        end
    end

    -- Forever / Classic fallback: single active spell-based tracking texture (e.g. Find Herbs / Find Minerals)
    if GetTrackingTexture then
        local okTex, rawTex = pcall(GetTrackingTexture)
        if okTex and rawTex ~= nil then
            local texVal = Safe.Value(rawTex)
            local cKind, cIcon, cLabel = ClassifyTrackingTexture(texVal)
            if cKind and self:CanCharacterGatherCategory(cKind) then
                local tKey = "classic:" .. cKind
                local rec = {
                    kind = cKind,
                    name = cLabel or L["Resource Tracking"],
                    texture = cIcon,
                    active = true,
                }
                nextActive[tKey] = rec
                if not firstActive then
                    firstActive = rec
                end
                if promptMode == "new_only" and self.baselineTrackingCaptured and not self.activeProfTracking[tKey] and not newlyActivated then
                    newlyActivated = rec
                end
            end
        end
    end

    -- Fallback 2: MiniMapTrackingIcon texture (for Forever UI variants showing classic tracking icon directly)
    local mmTrackIco = _G.MiniMapTrackingIcon
    if mmTrackIco and mmTrackIco.IsShown and mmTrackIco.GetTexture then
        local okVis, vis = pcall(mmTrackIco.IsShown, mmTrackIco)
        if okVis and vis then
            local okT, rawT = pcall(mmTrackIco.GetTexture, mmTrackIco)
            if okT and rawT ~= nil then
                local cKind, cIcon, cLabel = ClassifyTrackingTexture(Safe.Value(rawT))
                if cKind and self:CanCharacterGatherCategory(cKind) then
                    local tKey = "classic:" .. cKind
                    if not nextActive[tKey] then
                        local rec = {
                            kind = cKind,
                            name = cLabel or L["Resource Tracking"],
                            texture = cIcon,
                            active = true,
                        }
                        nextActive[tKey] = rec
                        if not firstActive then
                            firstActive = rec
                        end
                        if promptMode == "new_only" and self.baselineTrackingCaptured and not self.activeProfTracking[tKey] and not newlyActivated then
                            newlyActivated = rec
                        end
                    end
                end
            end
        end
    end

    -- Fallback 3: Player aura scan for tracking spells (2383 Herbs, 2580 Minerals, 43308 Fish, 2481 Treasure)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        for spId, spMeta in pairs(TRACKING_SPELL_IDS) do
            if self:CanCharacterGatherCategory(spMeta.kind) then
            local okA, auraData = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spId)
            if okA and type(auraData) == "table" then
                local tKey = "classic:" .. spMeta.kind
                if not nextActive[tKey] then
                    local spName = Safe.String(auraData.name)
                    if (not spName or spName == "") and C_Spell and C_Spell.GetSpellName then
                        local okN, sn = pcall(C_Spell.GetSpellName, spId)
                        if okN then spName = Safe.String(sn) end
                    end
                    local rec = {
                        kind = spMeta.kind,
                        name = (spName and spName ~= "") and spName or L[spMeta.labelKey],
                        texture = Safe.Value(auraData.icon) or spMeta.icon,
                        active = true,
                    }
                    nextActive[tKey] = rec
                    if not firstActive then
                        firstActive = rec
                    end
                    if promptMode == "new_only" and self.baselineTrackingCaptured and not self.activeProfTracking[tKey] and not newlyActivated then
                        newlyActivated = rec
                    end
                end
            end
            end
        end
    end

    self.activeProfTracking = nextActive
    self.baselineTrackingCaptured = true

    if promptMode == "new_only" and newlyActivated then
        self:MaybePromptFromTracking(newlyActivated)
    elseif promptMode == "any_active" and firstActive then
        self:MaybePromptFromTracking(firstActive)
    end
end

function Gather:HandleTrackingSpellCast(spellID)
    local cleanSpellID = Safe and Safe.Number and Safe.Number(spellID) or nil
    if not cleanSpellID then
        return
    end
    spellID = cleanSpellID
    local info = TRACKING_SPELL_IDS[spellID]
    local spellName = nil
    if C_Spell and C_Spell.GetSpellName then
        local okN, sn = pcall(C_Spell.GetSpellName, spellID)
        if okN then
            spellName = Safe.String(sn)
        end
    end
    local kind = info and info.kind
    local fallbackIcon = info and info.icon
    if not kind and spellName then
        kind, fallbackIcon = ClassifyTrackingName(spellName)
    end
    if not kind or not self:CanCharacterGatherCategory(kind) then
        return
    end
    local rec = {
        kind = kind,
        name = spellName or (info and L[info.labelKey]) or L["Resource Tracking"],
        texture = fallbackIcon or "Interface\\Icons\\Trade_Herbalism",
        active = true,
    }
    self.activeProfTracking["classic:" .. kind] = rec
    self:MaybePromptFromTracking(rec)
end

function Gather:MaybePromptFromTracking(trackInfo)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    if ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll() then
        return
    end
    local s = ns.db and ns.db.settings
    if not s or not trackInfo then
        return
    end
    if s.gatherHighlightEnabled == true
        or (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("gatherHighlightPromptAnswered"))
        or s.gatherHighlightPromptAnswered == true
    then
        if ns.GatherHighlightUI and ns.GatherHighlightUI.MaybePromptGatherTutorial then
            ns.GatherHighlightUI:MaybePromptGatherTutorial()
        end
        return
    end
    if self.sessionPromptSnoozed then
        return
    end
    local now = (GetTime and GetTime()) or 0
    if self._lastPromptEmitAt and (now - self._lastPromptEmitAt) < 0.5 then
        return
    end
    if IsInCombatNow() then
        self.pendingPrompt = trackInfo
        return
    end
    self._lastPromptEmitAt = now
    self.pendingPrompt = nil
    ns:Emit("GATHER_PROMPT_REQUESTED", trackInfo)
end

function Gather:SetEnabled(enabled, markAnswered)
    local s = ns.db and ns.db.settings
    if not s then
        return
    end
    local on = (enabled == true)
    s.gatherHighlightEnabled = on
    if markAnswered == true then
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown("gatherHighlightPromptAnswered", true)
        end
        s.gatherHighlightPromptAnswered = true
    end
    self:SyncUnitAndNodeEvents()
    self:SyncOfficialCVars()
    self:RefreshSoftInteractNode(nil, nil, true)
    ns:Emit("SETTINGS_UPDATED")
end

function Gather:DismissPrompt(permanent)
    if permanent then
        if ns.SetAccountTutorialShown then
            ns:SetAccountTutorialShown("gatherHighlightPromptAnswered", true)
        end
        if ns.db and ns.db.settings then
            ns.db.settings.gatherHighlightPromptAnswered = true
        end
        if SocialCentralDB and type(SocialCentralDB.settings) == "table" then
            SocialCentralDB.settings.gatherHighlightPromptAnswered = true
        end
    else
        self.sessionPromptSnoozed = true
    end
    self:SyncUnitAndNodeEvents()
end

local function ClassifyNodeObject(name, entryId)
    local idCat = entryId and NODE_ENTRY_IDS[entryId] or nil
    if idCat then
        local meta = NODE_META_BY_KIND[idCat]
        if meta then
            return idCat, meta.icon, L[meta.labelKey]
        end
    end

    local _, padded = BuildPaddedNorm(name)
    if padded == "" then
        return nil
    end

    -- Exact multi-word herbs/pools that contain words also present in utility exclusions ("grave moss", "banco de ...").
    local exactBeforeExcl = {
        { kind = "HERB", tokens = { "grave moss", "musgo de tumba", "musgo de tumbas" } },
        { kind = "FISH", tokens = { "banco de peces", "banco de pargos", "banco de bocanegra", "banco de sabiolas", "banco de anguilas", "banco de fuego", "banco mixto", "school of", "cardume", "enxame de enguias", "enjambre de anguilas" } },
        { kind = "TREASURE", tokens = { "cofre de reliquias", "relic coffer", "dark iron chest", "large iron bound chest", "mithril bound chest", "solid chest", "battered chest", "bau desgastado", "bau macico", "bau reforcado" } },
    }
    for i = 1, #exactBeforeExcl do
        local group = exactBeforeExcl[i]
        if ContainsPaddedToken(padded, group.tokens) then
            local meta = NODE_META_BY_KIND[group.kind]
            return group.kind, meta.icon, L[meta.labelKey]
        end
    end

    if ContainsPaddedToken(padded, UTILITY_EXCLUSIONS) then
        return nil
    end

    for _, kind in ipairs({ "HERB", "ORE", "FISH", "TREASURE" }) do
        if ContainsPaddedToken(padded, NODE_KEYWORDS[kind]) then
            local meta = NODE_META_BY_KIND[kind]
            return kind, meta.icon, L[meta.labelKey]
        end
    end

    return nil
end

local function MaybePlaySpotSound(category)
    local s = ns.db and ns.db.settings
    if not s or s.gatherHighlightSound ~= true then
        return
    end
    if category == "OBJECT" then
        return
    end
    if Compat and Compat.IsFocusSilenced and Compat.IsFocusSilenced() then
        return
    end
    local now = (GetTime and GetTime()) or 0
    if (now - (Gather.lastSoundAt or 0)) < PLAY_SOUND_COOLDOWN then
        return
    end
    Gather.lastSoundAt = now
    if PlaySound then
        pcall(PlaySound, ALERT_SOUND_ID, "SFX")
    end
end

local function IsSafeSoftInteractPlate(plate)
    if not plate or type(plate) ~= "table" then
        return false
    end
    if plate.IsForbidden then
        local okF, forb = pcall(plate.IsForbidden, plate)
        if not okF or forb then
            return false
        end
    end
    if plate.IsAnchoringRestricted then
        local okR, rest = pcall(plate.IsAnchoringRestricted, plate)
        if not okR or rest then
            return false
        end
    end
    return true
end

function Gather:FindSafeSoftInteractPlate(guid, hintUnit)
    if not C_NamePlate then
        return nil
    end
    if C_NamePlate.GetNamePlateForUnit then
        local okPl, pl = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract", false)
        if okPl and IsSafeSoftInteractPlate(pl) then
            return pl
        end
        if type(hintUnit) == "string" and hintUnit ~= "" and hintUnit ~= "softinteract" then
            local matchesHint = (Safe.Value(Safe.Call(UnitIsUnit, hintUnit, "softinteract")) == true)
                or (guid ~= nil and Safe.String(Safe.Call(UnitGUID, hintUnit)) == guid)
            if matchesHint then
                local okH, hPl = pcall(C_NamePlate.GetNamePlateForUnit, hintUnit, false)
                if okH and IsSafeSoftInteractPlate(hPl) then
                    return hPl
                end
            end
        end
    end
    if C_NamePlate.GetNamePlates then
        local okAll, plates = pcall(C_NamePlate.GetNamePlates, false)
        if okAll and type(plates) == "table" then
            for i = 1, #plates do
                local pl = plates[i]
                if IsSafeSoftInteractPlate(pl) then
                    local pUnit = Safe.String(pl.namePlateUnitToken)
                    if (not pUnit or pUnit == "") and pl.UnitFrame then
                        pUnit = Safe.String(pl.UnitFrame.unit)
                    end
                    if pUnit and pUnit ~= "" then
                        if pUnit == "softinteract"
                            or Safe.Value(Safe.Call(UnitIsUnit, pUnit, "softinteract")) == true
                            or (guid ~= nil and Safe.String(Safe.Call(UnitGUID, pUnit)) == guid)
                        then
                            return pl
                        end
                    end
                end
            end
        end
    end
    return nil
end

function Gather:RefreshSoftInteractNode(eventNewGuid, hintUnit, forceEmit)
    local isTaxi = (UnitOnTaxi and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitOnTaxi, "player")) == true)
    local isDeadOrGhost = (UnitIsDeadOrGhost and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsDeadOrGhost, "player")) == true)
        or (UnitIsDead and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsDead, "player")) == true)
        or (UnitIsGhost and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitIsGhost, "player")) == true)
    if isTaxi or isDeadOrGhost then
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end
    local s = ns.db and ns.db.settings
    if not s or s.gatherHighlightEnabled ~= true or s.gatherHighlightEnhanceRange == false then
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end

    local liveGuid = Safe.String(Safe.Call(UnitGUID, "softinteract"))
    local guid = liveGuid
    if (not guid or guid == "") and type(eventNewGuid) == "string" and eventNewGuid ~= "" then
        guid = Safe.String(eventNewGuid)
    end
    local exists = Safe.Value(Safe.Call(UnitExists, "softinteract")) == true
    if not exists and (not liveGuid or liveGuid == "") and not (type(eventNewGuid) == "string" and eventNewGuid ~= "") then
        self.lastEventGuid = nil
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end

    local name = Safe.String(Safe.Call(UnitName, "softinteract"))
    if name == UNKNOWNOBJECT or name == "" then
        name = nil
    end
    local isWorldObject = (guid ~= nil and (guid:find("^GameObject%-") ~= nil or guid:find("^Object%-") ~= nil))

    if not exists and not isWorldObject then
        self.lastEventGuid = nil
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end
    if UnitIsGameObject and (not isWorldObject) and Safe.Value(Safe.Call(UnitIsGameObject, "softinteract")) == false then
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end

    -- Never treat players, hostile enemies, friendly players/NPCs, or Creatures as collectible nodes.
    if Safe.Value(Safe.Call(UnitIsPlayer, "softinteract")) == true then
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end
    if guid then
        if guid:find("^Player%-") or guid:find("^Creature%-") or guid:find("^Pet%-") or guid:find("^Vehicle%-") then
            if self.activeNode ~= nil then
                self.activeNode = nil
                ns:Emit("GATHER_NODE_CHANGED", nil)
            end
            return
        end
    end
    if Safe.Value(Safe.Call(UnitCanAttack, "player", "softinteract")) == true or Safe.Value(Safe.Call(UnitIsFriend, "player", "softinteract")) == true then
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end

    local entryId = ExtractGameObjectEntryId(guid)
    local category, icon, catLabel = ClassifyNodeObject(name, entryId)

    if (not category) or (not self:CanCharacterGatherCategory(category)) then
        if self.activeNode ~= nil then
            self.activeNode = nil
            ns:Emit("GATHER_NODE_CHANGED", nil)
        end
        return
    end

    local plate = self:FindSafeSoftInteractPlate(guid, hintUnit)

    local displayName = name or catLabel or L["Collectible"]
    local node = {
        guid = guid or ("name:" .. displayName),
        name = displayName,
        category = category,
        icon = icon,
        categoryLabel = catLabel,
        plate = plate,
    }

    local prev = self.activeNode
    local isNewNode = (self.lastAnnouncedGuid ~= node.guid)
    if isNewNode then
        self.lastAnnouncedGuid = node.guid
        MaybePlaySpotSound(category)
    end

    local uiHasPlateGlow = (plate == nil)
        or (ns.GatherHighlightUI and ns.GatherHighlightUI.HasActivePlateGlow and ns.GatherHighlightUI:HasActivePlateGlow(plate) == true)
    local unchanged = (not forceEmit)
        and uiHasPlateGlow
        and prev
        and prev.guid == node.guid
        and prev.name == node.name
        and prev.category == node.category
        and prev.plate == node.plate
        and prev.icon == node.icon
    self.activeNode = node
    if not unchanged then
        ns:Emit("GATHER_NODE_CHANGED", node)
    end

    -- GameObject names or nameplates sometimes populate a few frames after PLAYER_SOFT_INTERACT_CHANGED fires.
    if (not name or not plate) and C_Timer and C_Timer.After then
        local retryGuid = node.guid
        local hadPlate = (plate ~= nil)
        local hadName = (name ~= nil)
        local retrySeq = (self._plateRetrySeq or 0) + 1
        self._plateRetrySeq = retrySeq
        local function RetryLateNodeInfo()
            if Gather._plateRetrySeq ~= retrySeq then
                return
            end
            if Gather.activeNode and Gather.activeNode.guid == retryGuid then
                local liveG = Safe.String(Safe.Call(UnitGUID, "softinteract"))
                if liveG ~= retryGuid and Safe.Value(Safe.Call(UnitExists, "softinteract")) ~= true then
                    Gather:RefreshSoftInteractNode()
                    return
                end
                local lateName = (not hadName) and Safe.String(Safe.Call(UnitName, "softinteract")) or nil
                local latePlate = (not hadPlate) and Gather:FindSafeSoftInteractPlate(retryGuid, nil) or nil
                if (lateName and lateName ~= "" and lateName ~= UNKNOWNOBJECT) or latePlate then
                    Gather:RefreshSoftInteractNode(nil, nil, true)
                end
            end
        end
        C_Timer.After(0.06, RetryLateNodeInfo)
        C_Timer.After(0.22, RetryLateNodeInfo)
    end
end

function Gather:SyncUnitAndNodeEvents()
    local s = ns.db and ns.db.settings
    local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
    local tipsOff = (ns.Theme and ns.Theme.IsTutorialsDismissedAll and ns.Theme:IsTutorialsDismissedAll()) == true
    local enabled = addonOn and (s ~= nil and s.gatherHighlightEnabled == true)
    local gatherPromptDone = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("gatherHighlightPromptAnswered"))
        or (s and s.gatherHighlightPromptAnswered == true)
    local needPromptEvents = addonOn and (not tipsOff) and (not enabled) and (not self.sessionPromptSnoozed) and (not gatherPromptDone)

    if self._evtFrame then
        if enabled then
            if not self._nodeEventsActive then
                self._nodeEventsActive = true
                pcall(self._evtFrame.RegisterEvent, self._evtFrame, "PLAYER_SOFT_INTERACT_CHANGED")
                pcall(self._evtFrame.RegisterEvent, self._evtFrame, "NAME_PLATE_UNIT_ADDED")
                pcall(self._evtFrame.RegisterEvent, self._evtFrame, "NAME_PLATE_UNIT_REMOVED")
            end
        elseif self._nodeEventsActive then
            self._nodeEventsActive = false
            pcall(self._evtFrame.UnregisterEvent, self._evtFrame, "PLAYER_SOFT_INTERACT_CHANGED")
            pcall(self._evtFrame.UnregisterEvent, self._evtFrame, "NAME_PLATE_UNIT_ADDED")
            pcall(self._evtFrame.UnregisterEvent, self._evtFrame, "NAME_PLATE_UNIT_REMOVED")
        end
    end

    if self._unitEvtFrame then
        if needPromptEvents then
            if not self._promptUnitEventsActive then
                self._promptUnitEventsActive = true
                if self._unitEvtFrame.RegisterUnitEvent then
                    pcall(self._unitEvtFrame.RegisterUnitEvent, self._unitEvtFrame, "UNIT_AURA", "player")
                    pcall(self._unitEvtFrame.RegisterUnitEvent, self._unitEvtFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")
                else
                    pcall(self._unitEvtFrame.RegisterEvent, self._unitEvtFrame, "UNIT_AURA")
                    pcall(self._unitEvtFrame.RegisterEvent, self._unitEvtFrame, "UNIT_SPELLCAST_SUCCEEDED")
                end
            end
        elseif self._promptUnitEventsActive then
            self._promptUnitEventsActive = false
            pcall(self._unitEvtFrame.UnregisterAllEvents, self._unitEvtFrame)
        end
    end
end

function Gather:Init()
    if self.initialized then
        return
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("gather") then
        self.initialized = true
        RestoreSavedCVars(ns.db and ns.db.settings)
        return
    end
    self.initialized = true

    local evtFrame = CreateFrame("Frame")
    evtFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    evtFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    evtFrame:RegisterEvent("MINIMAP_UPDATE_TRACKING")
    evtFrame:RegisterEvent("SKILL_LINES_CHANGED")
    evtFrame:RegisterEvent("CHAT_MSG_SKILL")
    evtFrame:RegisterEvent("SPELLS_CHANGED")
    evtFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    evtFrame:RegisterEvent("PLAYER_CONTROL_GAINED")
    evtFrame:RegisterEvent("PLAYER_DEAD")
    evtFrame:RegisterEvent("PLAYER_ALIVE")
    evtFrame:RegisterEvent("PLAYER_UNGHOST")
    self._evtFrame = evtFrame

    local unitEvtFrame = CreateFrame("Frame")
    self._unitEvtFrame = unitEvtFrame
    unitEvtFrame:SetScript("OnEvent", function(_, event, arg1, _, arg3)
        if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
            return
        end
        local unitArg = Safe and Safe.String and Safe.String(arg1) or nil
        if unitArg ~= "player" then
            return
        end
        if event == "UNIT_AURA" then
            if InCombatLockdown and InCombatLockdown() then
                return
            end
            local sCfg = ns.db and ns.db.settings
            if not sCfg or sCfg.gatherHighlightEnabled == true
                or (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("gatherHighlightPromptAnswered"))
                or sCfg.gatherHighlightPromptAnswered == true
                or Gather.sessionPromptSnoozed
            then
                Gather:SyncUnitAndNodeEvents()
                return
            end
            local nowMono = (GetTime and GetTime()) or 0
            if (nowMono - (Gather._lastAuraTrackScanAt or 0)) < 1.5 then
                return
            end
            Gather._lastAuraTrackScanAt = nowMono
            Gather:ScanProfessionTracking("new_only")
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local spellNum = Safe and Safe.Number and Safe.Number(arg3) or nil
            if spellNum then
                Gather:HandleTrackingSpellCast(spellNum)
            end
        end
    end)

    evtFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "PLAYER_ENTERING_WORLD" then
            local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
            Gather:SyncUnitAndNodeEvents()
            Gather:SyncOfficialCVars()
            Gather.lastAnnouncedGuid = nil
            Gather.lastEventGuid = nil
            Gather:RefreshSoftInteractNode()
            if not addonOn then
                return
            end
            Gather:UpdateCharacterProfessions()
            if C_Timer and C_Timer.After then
                C_Timer.After(1.2, function()
                    local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
                    if not addonOn then
                        return
                    end
                    Gather:UpdateCharacterProfessions()
                    local sNow = ns.db and ns.db.settings
                    local shouldScan = (sNow ~= nil and sNow.gatherHighlightEnabled == true)
                        or ((not Gather.sessionPromptSnoozed)
                            and not (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("gatherHighlightPromptAnswered"))
                            and not (sNow and sNow.gatherHighlightPromptAnswered == true))
                    if shouldScan then
                        Gather:ScanProfessionTracking("any_active")
                        Gather:RefreshSoftInteractNode()
                    end
                end)
            else
                if (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled() then
                    Gather:UpdateCharacterProfessions()
                    Gather:ScanProfessionTracking("any_active")
                    Gather:RefreshSoftInteractNode()
                end
            end
        elseif event == "SKILL_LINES_CHANGED" or event == "CHAT_MSG_SKILL" or event == "SPELLS_CHANGED" then
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            local sNow = ns.db and ns.db.settings
            local active = (sNow ~= nil and sNow.gatherHighlightEnabled == true)
            if active or ((not Gather.sessionPromptSnoozed)
                and not (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("gatherHighlightPromptAnswered"))
                and not (sNow and sNow.gatherHighlightPromptAnswered == true))
            then
                Gather:ScanProfessionTracking("baseline")
            end
            if active then
                Gather:RefreshSoftInteractNode(nil, nil, true)
            end
        elseif event == "PLAYER_DEAD" then
            Gather.lastAnnouncedGuid = nil
            Gather.lastEventGuid = nil
            if Gather.activeNode ~= nil then
                Gather.activeNode = nil
                ns:Emit("GATHER_NODE_CHANGED", nil)
            end
        elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
            local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
            local sNow = ns.db and ns.db.settings
            if addonOn and sNow ~= nil and sNow.gatherHighlightEnabled == true then
                Gather:RefreshSoftInteractNode()
            end
        elseif event == "ZONE_CHANGED_NEW_AREA" then
            Gather.lastAnnouncedGuid = nil
            Gather.lastEventGuid = nil
            local addonOn = (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled()
            local sNow = ns.db and ns.db.settings
            if addonOn and sNow ~= nil and sNow.gatherHighlightEnabled == true then
                Gather:RefreshSoftInteractNode()
            end
        elseif event == "MINIMAP_UPDATE_TRACKING" then
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            local sNow = ns.db and ns.db.settings
            local active = (sNow ~= nil and sNow.gatherHighlightEnabled == true)
            if active or ((not Gather.sessionPromptSnoozed)
                and not (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("gatherHighlightPromptAnswered"))
                and not (sNow and sNow.gatherHighlightPromptAnswered == true))
            then
                Gather:ScanProfessionTracking("new_only")
            end
            if active then
                Gather:RefreshSoftInteractNode()
            end
        elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
            local cleanGuid = Safe and Safe.String and Safe.String(arg2) or nil
            Gather.lastEventGuid = (cleanGuid and cleanGuid ~= "") and cleanGuid or nil
            Gather:RefreshSoftInteractNode(Gather.lastEventGuid)
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            local unitTok = Safe and Safe.String and Safe.String(arg1) or nil
            if unitTok and (Gather.activeNode ~= nil or (ns.GatherHighlightUI and ns.GatherHighlightUI.activePlate ~= nil))
                and C_NamePlate and C_NamePlate.GetNamePlateForUnit and ns.GatherHighlightUI and ns.GatherHighlightUI.HidePlateIfBound
            then
                local okPl, pl = pcall(C_NamePlate.GetNamePlateForUnit, unitTok)
                if okPl and pl then
                    ns.GatherHighlightUI:HidePlateIfBound(pl)
                end
            end
            if ns.db and ns.db.settings and ns.db.settings.gatherHighlightEnabled == true and unitTok == "softinteract" then
                Gather:RefreshSoftInteractNode()
            end
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            if UnitOnTaxi and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitOnTaxi, "player")) == true then
                return
            end
            local unitTok = Safe and Safe.String and Safe.String(arg1) or nil
            if unitTok and ns.db and ns.db.settings and ns.db.settings.gatherHighlightEnabled == true then
                local activeGuid = Gather.activeNode and Gather.activeNode.guid or nil
                if unitTok == "softinteract"
                    or (activeGuid and (Safe.Value(Safe.Call(UnitIsUnit, unitTok, "softinteract")) == true or Safe.String(Safe.Call(UnitGUID, unitTok)) == activeGuid))
                then
                    Gather:RefreshSoftInteractNode(nil, unitTok, true)
                end
            end
        elseif event == "PLAYER_CONTROL_GAINED" then
            if ((not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled())
                and not (UnitOnTaxi and Safe and Safe.Bool and Safe.Bool(Safe.Call(UnitOnTaxi, "player")) == true)
                and ns.db and ns.db.settings and ns.db.settings.gatherHighlightEnabled == true
                and C_Timer and C_Timer.After
            then
                C_Timer.After(0.25, function()
                    if ((not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled())
                        and ns.db and ns.db.settings and ns.db.settings.gatherHighlightEnabled == true
                    then
                        Gather:RefreshSoftInteractNode()
                    end
                end)
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if Gather.pendingCVarSync then
                Gather:SyncOfficialCVars()
            end
            if Gather.pendingPrompt then
                local pend = Gather.pendingPrompt
                Gather.pendingPrompt = nil
                if (not Compat or not Compat.IsAddonEnabled) or Compat.IsAddonEnabled() then
                    Gather:MaybePromptFromTracking(pend)
                end
            end
        end
    end)

    self:SyncUnitAndNodeEvents()

    ns:On("SETTINGS_UPDATED", function()
        Gather:SyncUnitAndNodeEvents()
        Gather:SyncOfficialCVars()
        Gather:RefreshSoftInteractNode()
    end)
end
