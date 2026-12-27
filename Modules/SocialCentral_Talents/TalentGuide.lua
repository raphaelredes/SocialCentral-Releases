local ns = (SocialCentralModuleBridge and SocialCentralModuleBridge.ns) or select(2, ...)

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Safe = ns.Safe
local Compat = ns.Compat

local TalentGuide = {
    initialized = false,
    _pendingWelcome = false,
    _sessionWelcomeShown = false,
    _lastKnownLevel = nil,
    _recCache = nil,
    _recDirty = true,
    _traitSnap = nil,
    _traitDirty = true,
}
ns.TalentGuide = TalentGuide
table.insert(ns.modules, TalentGuide)

local function IsCombatLocked()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end

local function GetSettings()
    return (ns.db and type(ns.db.settings) == "table") and ns.db.settings or nil
end

local function GetCharDB()
    if type(_G.SocialCentralCharDB) ~= "table" then
        _G.SocialCentralCharDB = {}
    end
    return _G.SocialCentralCharDB
end

local ACCENT_ASCII = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
    ["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
    ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
    ["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
    ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
    ["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
    ["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
    ["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

local function NormalizeText(raw)
    local s = Safe.String(raw)
    if not s or s == "" then return "" end
    if Compat and Compat.LowerUtf8 then
        s = Compat.LowerUtf8(s)
    else
        s = s:lower()
    end
    s = s:gsub("\226\128\153", "'")
    s = s:gsub("\226\128\147", "-"):gsub("\226\128\148", "-")
    s = s:gsub("[\195][\128-\191]", function(seq)
        return ACCENT_ASCII[seq] or seq
    end)
    s = s:gsub("[%z\1-\31|]", " "):gsub("%s+", " "):gsub("^%s*(.-)%s*$", "%1")
    return s
end

-- Curated WoW Forever (16001) class talent education and 51-point role builds across all 9 classic classes.
-- Authored strictly around native WoW Forever mechanics; zero third-party site mentions.
local CLASS_PROFILES = {
    WARRIOR = {
        classNameKey = "Warrior",
        summaryKey = "Warrior talents decide whether you absorb boss hits with a shield (Protection), unleash heavy two-handed strikes and PvP control (Arms), or fight at high speed with rapid Fury attacks.",
        roles = {
            {
                id = "dps_arms",
                comboRole = "DPS",
                labelKey = "2H Melee DPS & PvP (Arms)",
                descKey = "Heavy two-handed weapon strikes, strong bleed synergy, and reliable burst for leveling, dungeons, and PvP.",
                icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 1,
                        budget = 31,
                        keywords = {
                            { "mortal strike", "golpe mortal" },
                            { "sweeping strikes", "golpes amplos", "golpes de barrido" },
                            { "weaponmaster", "mestre de armas", "maestro de armas" },
                            { "two-handed weapon specialization", "especializacao em armas de duas maos", "especializacion en armas de dos manos" },
                            { "impale", "empalar" },
                            { "deep wounds", "feridas profundas", "heridas profundas" },
                            { "bloodthrill", "sede de sangue aprimorada", "frenesi sangriento" },
                            { "spearing strike", "golpe perfurante", "golpe de lanza" },
                            { "anger management", "controle da raiva", "control de ira" },
                            { "improved overpower", "sobrepujar aprimorado", "abrumar mejorado" },
                            { "improved tactical mastery", "maestria tatica aprimorada", "maestria tactica mejorada", "tactical mastery" },
                            { "improved rend", "dilacerar aprimorado", "desgarrar mejorado" },
                            { "improved slam", "batida aprimorada", "embate mejorado" },
                            { "improved heroic strike", "golpe heroico aprimorado", "golpe heroico mejorado" },
                            { "improved charge", "investida aprimorada", "cargar mejorado" },
                            { "deflection", "deflexao", "deflexion" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 20,
                        keywords = {
                            { "cruelty", "crueldade", "crueldad" },
                            { "unbridled wrath", "ira desenfreada", "colera desenfrenada" },
                            { "enrage", "enfurecer", "enfurecimiento" },
                            { "reckless swings", "golpes imprudentes", "tajos temerarios" },
                            { "furious precision", "precisao furiosa", "precision furiosa" },
                            { "blood craze", "frenesi sangrento", "mania sangrienta" },
                            { "piercing howl", "uivo perfurante", "aullido perforador" },
                            { "lingering rage", "raiva persistente", "ira persistente" },
                            { "booming voice", "voz estrondosa", "voz retumbante" },
                        },
                    },
                },
                avoidKeywords = {
                    { "shield specialization", "especializacao em escudo", "especializacion en escudos" },
                    { "anticipation", "antecipacao", "anticipacion" },
                    { "defiance", "desafio" },
                    { "improved revenge", "revanche aprimorada", "revancha mejorada" },
                    { "last stand", "ultimo recurso", "ultima carga" },
                    { "master of defense", "mestre da defesa", "maestro de defensa" },
                    { "vanguard", "vanguarda", "vanguardia" },
                    { "shield slam", "escudada", "embate con escudo" },
                    { "bastion", "bastiao" },
                },
            },
            {
                id = "dps_fury",
                comboRole = "DPS",
                labelKey = "Fast Melee DPS & Leveling (Fury)",
                descKey = "High critical chance, rapid Rage generation, and self-healing sustain with Bloodthirst.",
                icon = "Interface\\Icons\\Ability_Warrior_InnerRage",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 33,
                treePlan = {
                    {
                        tab = 2,
                        budget = 33,
                        keywords = {
                            { "bloodthirst", "sede de sangue", "sed de sangre" },
                            { "flurry", "aluviao", "rafaga", "rajada" },
                            { "death wish", "desejo de morte", "deseo de muerte" },
                            { "dual wield specialization", "especializacao em empunhadura dupla", "especializacion en doble empunadura" },
                            { "gore drinker", "bebedor de sangue", "bebedor de sangre" },
                            { "reckless swings", "golpes imprudentes", "tajos temerarios" },
                            { "improved whirlwind", "redemoinho aprimorado", "torbellino mejorado" },
                            { "enrage", "enfurecer", "enfurecimiento" },
                            { "furious precision", "precisao furiosa", "precision furiosa" },
                            { "cruelty", "crueldade", "crueldad" },
                            { "unbridled wrath", "ira desenfreada", "colera desenfrenada" },
                            { "improved execute", "executar aprimorado", "ejecutar mejorado" },
                            { "improved berserker rage", "raiva incontrolada aprimorada", "ira rabiosa mejorada" },
                            { "lingering rage", "raiva persistente", "ira persistente" },
                            { "blood craze", "frenesi sangrento", "mania sangrienta" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 18,
                        keywords = {
                            { "impale", "empalar" },
                            { "deep wounds", "feridas profundas", "heridas profundas" },
                            { "spearing strike", "golpe perfurante", "golpe de lanza" },
                            { "anger management", "controle da raiva", "control de ira" },
                            { "improved overpower", "sobrepujar aprimorado", "abrumar mejorado" },
                            { "improved tactical mastery", "maestria tatica aprimorada", "maestria tactica mejorada", "tactical mastery" },
                            { "improved rend", "dilacerar aprimorado", "desgarrar mejorado" },
                            { "improved heroic strike", "golpe heroico aprimorado", "golpe heroico mejorado" },
                            { "deflection", "deflexao", "deflexion" },
                        },
                    },
                },
                avoidKeywords = {
                    { "two-handed weapon specialization", "especializacao em armas de duas maos", "especializacion en armas de dos manos" },
                    { "shield specialization", "especializacao em escudo", "especializacion en escudos" },
                    { "anticipation", "antecipacao", "anticipacion" },
                    { "defiance", "desafio" },
                    { "improved revenge", "revanche aprimorada", "revancha mejorada" },
                    { "last stand", "ultimo recurso", "ultima carga" },
                    { "master of defense", "mestre da defesa", "maestro de defensa" },
                    { "vanguard", "vanguarda", "vanguardia" },
                    { "shield slam", "escudada", "embate con escudo" },
                    { "bastion", "bastiao" },
                },
            },
            {
                id = "tank",
                comboRole = "TANK",
                labelKey = "Tank (Protection)",
                descKey = "Shield mitigation, high threat generation, and survival cooldowns for leading dungeons and raids.",
                icon = "Interface\\Icons\\INV_Shield_06",
                primaryTab = 3,
                secondaryTab = 2,
                primaryBudget = 32,
                treePlan = {
                    {
                        tab = 3,
                        budget = 32,
                        keywords = {
                            { "shield slam", "escudada", "embate con escudo" },
                            { "bastion", "bastiao" },
                            { "defiance", "desafio" },
                            { "vanguard", "vanguarda", "vanguardia" },
                            { "master of defense", "mestre da defesa", "maestro de defensa" },
                            { "last stand", "ultimo recurso", "ultima carga" },
                            { "shield specialization", "especializacao em escudo", "especializacion en escudos" },
                            { "focused rage", "raiva concentrada", "ira enfocada" },
                            { "improved revenge", "revanche aprimorada", "revancha mejorada" },
                            { "anticipation", "antecipacao", "anticipacion" },
                            { "toughness", "resistencia", "entereza" },
                            { "concussion blow", "golpe de concussao", "golpe de conmocion" },
                            { "improved shield wall", "muralha de escudo aprimorada", "muro de escudo mejorado" },
                            { "iron will", "vontade de ferro", "voluntad de hierro" },
                            { "improved bloodrage", "raiva sangrenta aprimorada", "ira sangrienta mejorada" },
                            { "improved thunder clap", "trovoada aprimorada", "atronar mejorado" },
                            { "improved sunder armor", "fender armadura aprimorado", "hender armadura mejorado" },
                            { "improved shield bash", "golpe de escudo aprimorado", "azote de escudo mejorado" },
                            { "one-handed weapon specialization", "especializacao em armas de uma mao", "especializacion en armas de una mano" },
                            { "improved shield block", "bloquear com escudo aprimorado", "bloqueo con escudo mejorado" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 16,
                        keywords = {
                            { "cruelty", "crueldade", "crueldad" },
                            { "unbridled wrath", "ira desenfreada", "colera desenfrenada" },
                            { "enrage", "enfurecer", "enfurecimiento" },
                            { "furious precision", "precisao furiosa", "precision furiosa" },
                            { "lingering rage", "raiva persistente", "ira persistente" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 3,
                        keywords = {
                            { "deflection", "deflexao", "deflexion" },
                            { "improved heroic strike", "golpe heroico aprimorado", "golpe heroico mejorado" },
                        },
                    },
                },
                avoidKeywords = {
                    { "dual wield specialization", "especializacao em empunhadura dupla", "especializacion en doble empunadura" },
                    { "bloodthirst", "sede de sangue", "sed de sangre" },
                    { "mortal strike", "golpe mortal" },
                    { "reckless swings", "golpes imprudentes", "tajos temerarios" },
                    { "sweeping strikes", "golpes amplos", "golpes de barrido" },
                    { "two-handed weapon specialization", "especializacao em armas de duas maos", "especializacion en armas de dos manos" },
                },
            },
        },
    },
    PALADIN = {
        classNameKey = "Paladin",
        summaryKey = "Paladin talents channel the Light into dedicated party healing (Holy), sturdy shield tanking with Holy threat (Protection), or high-impact melee damage and solo leveling (Retribution).",
        roles = {
            {
                id = "dps_ret",
                comboRole = "DPS",
                labelKey = "Melee DPS & Solo Leveling (Retribution)",
                descKey = "Fast solo questing and burst Holy melee damage powered by Seals, Judgements, and Holy Strike.",
                icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 3,
                        budget = 31,
                        keywords = {
                            { "unsealed wrath", "ira deslacrada", "ira desatada" },
                            { "seal of command", "selo de comando", "sello de orden" },
                            { "vengeance", "vinganca", "venganza" },
                            { "champion of the light", "campeao da luz", "campeon de la luz" },
                            { "sacred arbiter", "arbitro sagrado" },
                            { "two-handed weapon specialization", "especializacao em armas de duas maos", "especializacion en armas de dos manos" },
                            { "sanctity aura", "aura de santidade", "aura de santidad" },
                            { "pursuit of justice", "busca pela justica", "busqueda de la justicia" },
                            { "conviction", "conviccao", "conviccion" },
                            { "sanctified judgement", "julgamento santificado", "sentencia santificada" },
                            { "improved judgement", "julgamento aprimorado", "sentencia mejorada" },
                            { "benediction", "bencao", "bendicion" },
                            { "sanctified retribution", "retribuicao santificada", "reprension santificada" },
                            { "eye for an eye", "olho por olho", "ojo por ojo" },
                            { "repentance", "contricao", "arrepentimiento" },
                            { "unyielding faith", "fe inabalavel", "fe inflexible" },
                            { "improved blessing of might", "bencao do poder aprimorada", "bendicion de poderio mejorada" },
                            { "deflection", "deflexao", "deflexion" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 12,
                        keywords = {
                            { "holy conduit", "condutor sagrado", "conducto sagrado" },
                            { "improved seals", "selos aprimorados", "sellos mejorados" },
                            { "divine strength", "forca divina", "fuerza divina" },
                            { "divine intellect", "intelecto divino" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 8,
                        keywords = {
                            { "precision", "precisao", "precision" },
                            { "divine intellect", "intelecto divino" },
                            { "redoubt", "reduto", "baluarte" },
                            { "guardian's favor", "favor do guardiao", "favor del guardian" },
                            { "toughness", "resistencia", "entereza" },
                        },
                    },
                },
                avoidKeywords = {
                    { "holy shield", "escudo sagrado", "escudo sagrado" },
                    { "shieldsworn", "juramentado do escudo", "escudo jurado" },
                    { "iron creed", "credo de ferro", "credo de hierro" },
                    { "improved righteous fury", "furia integra aprimorada", "furia recta mejorada" },
                    { "templar's bulwark", "baluarte do templario", "baluarte templario" },
                    { "one-handed weapon specialization", "especializacao em armas de uma mao", "especializacion en armas de una mano" },
                    { "spiritual focus", "foco espiritual", "enfoque espiritual" },
                    { "healing light", "luz curativa", "luz sanadora" },
                    { "illumination", "iluminacao", "iluminacion" },
                    { "holy shock", "choque sagrado" },
                    { "light's vigil", "vigilia da luz", "vigilia de la luz" },
                },
            },
            {
                id = "tank_prot",
                comboRole = "TANK",
                labelKey = "Tank (Protection)",
                descKey = "Strong multi-target Holy threat, spell blocking, and group protection for dungeons and raids.",
                icon = "Interface\\Icons\\Spell_Holy_DevotionAura",
                primaryTab = 2,
                secondaryTab = 3,
                primaryBudget = 35,
                treePlan = {
                    {
                        tab = 2,
                        budget = 35,
                        keywords = {
                            { "shieldsworn", "juramentado do escudo", "escudo jurado" },
                            { "holy shield", "escudo sagrado" },
                            { "iron creed", "credo de ferro", "credo de hierro" },
                            { "improved righteous fury", "furia integra aprimorada", "furia recta mejorada" },
                            { "blessing of kings", "bencao dos reis", "bendicion de reyes" },
                            { "templar's bulwark", "baluarte do templario", "baluarte templario" },
                            { "one-handed weapon specialization", "especializacao em armas de uma mao", "especializacion en armas de una mano" },
                            { "redoubt", "reduto", "baluarte" },
                            { "precision", "precisao", "precision" },
                            { "toughness", "resistencia", "entereza" },
                            { "anticipation", "antecipacao", "anticipacion" },
                            { "reckoning", "acerto de contas", "ajuste de cuentas" },
                            { "blessing of sanctuary", "bencao do santuario", "bendicion de salvaguardia" },
                            { "guardian's favor", "favor do guardiao", "favor del guardian" },
                            { "divine intellect", "intelecto divino" },
                            { "stoicism", "estoicismo" },
                            { "swift judgement", "julgamento veloz", "sentencia veloz" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 16,
                        keywords = {
                            { "sacred arbiter", "arbitro sagrado" },
                            { "pursuit of justice", "busca pela justica", "busqueda de la justicia" },
                            { "conviction", "conviccao", "conviccion" },
                            { "improved judgement", "julgamento aprimorado", "sentencia mejorada" },
                            { "benediction", "bencao", "bendicion" },
                            { "eye for an eye", "olho por olho", "ojo por ojo" },
                            { "sanctified judgement", "julgamento santificado", "sentencia santificada" },
                            { "swift judgement", "julgamento veloz", "sentencia veloz" },
                        },
                    },
                },
                avoidKeywords = {
                    { "two-handed weapon specialization", "especializacao em armas de duas maos", "especializacion en armas de dos manos" },
                    { "seal of command", "selo de comando", "sello de orden" },
                    { "spiritual focus", "foco espiritual", "enfoque espiritual" },
                    { "healing light", "luz curativa", "luz sanadora" },
                    { "illumination", "iluminacao", "iluminacion" },
                    { "holy shock", "choque sagrado" },
                    { "light's vigil", "vigilia da luz", "vigilia de la luz" },
                },
            },
            {
                id = "healer_holy",
                comboRole = "HEALER",
                labelKey = "Healer (Holy)",
                descKey = "Mana-efficient single-target and tank healing with critical mana refunds and instant Holy Shock.",
                icon = "Interface\\Icons\\Spell_Holy_HolyBolt",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 34,
                treePlan = {
                    {
                        tab = 1,
                        budget = 34,
                        keywords = {
                            { "light's vigil", "vigilia da luz", "vigilia de la luz" },
                            { "holy shock", "choque sagrado" },
                            { "illumination", "iluminacao", "iluminacion" },
                            { "divine favor", "favor divino" },
                            { "boundless light", "luz ilimitada" },
                            { "holy power", "poder sagrado" },
                            { "infusion of light", "infusao de luz", "infusion de luz" },
                            { "oath of light", "juramento da luz", "juramento de luz" },
                            { "healing light", "luz curativa", "luz sanadora" },
                            { "spiritual focus", "foco espiritual", "enfoque espiritual" },
                            { "reverence", "reverencia" },
                            { "purifying power", "poder purificador" },
                            { "divine precision", "precisao divina", "precision divina" },
                            { "consecrated ground", "solo consagrado", "suelo consagrado" },
                            { "holy conduit", "condutor sagrado", "conducto sagrado" },
                            { "divine intellect", "intelecto divino" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 5,
                        keywords = {
                            { "divine intellect", "intelecto divino" },
                            { "guardian's favor", "favor do guardiao", "favor del guardian" },
                            { "redoubt", "reduto", "baluarte" },
                            { "improved devotion aura", "aura de devocao aprimorada", "aura de devocion mejorada" },
                            { "precision", "precisao", "precision" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 12,
                        keywords = {
                            { "pursuit of justice", "busca pela justica", "busqueda de la justicia" },
                            { "conviction", "conviccao", "conviccion" },
                            { "improved judgement", "julgamento aprimorado", "sentencia mejorada" },
                            { "benediction", "bencao", "bendicion" },
                        },
                    },
                },
                avoidKeywords = {
                    { "divine strength", "forca divina", "fuerza divina" },
                    { "improved righteous fury", "furia integra aprimorada", "furia recta mejorada" },
                    { "holy shield", "escudo sagrado" },
                    { "shieldsworn", "juramentado do escudo", "escudo jurado" },
                    { "two-handed weapon specialization", "especializacao em armas de duas maos", "especializacion en armas de dos manos" },
                    { "seal of command", "selo de comando", "sello de orden" },
                },
            },
        },
    },
    HUNTER = {
        classNameKey = "Hunter",
        summaryKey = "Hunter talents let you empower your pet into a personal tank for effortless soloing (Beast Mastery), maximize long-range sniper shots (Marksmanship), or weave melee strikes and traps (Survival).",
        roles = {
            {
                id = "leveling_bm",
                comboRole = "DPS",
                labelKey = "Solo Leveling & Pet Master (Beast Mastery)",
                descKey = "Turns your pet into a tough damage and threat partner for smooth, safe leveling from 10 to 60.",
                icon = "Interface\\Icons\\Ability_Hunter_BeastTaming",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 1,
                        budget = 31,
                        keywords = {
                            { "bestial wrath", "ira bestial", "colera de las bestias" },
                            { "frenzy", "frenesi" },
                            { "intimidation", "intimidacao", "intimidacion" },
                            { "summon hawk", "evocar falcao", "invocar halcon" },
                            { "ferocity", "ferocidade", "ferocidad" },
                            { "unleashed fury", "furia desatada" },
                            { "deadly aspects", "aspectos mortais", "aspectos letales" },
                            { "focused fire", "fogo concentrado", "fuego enfocado" },
                            { "bestial discipline", "disciplina bestial" },
                            { "bestial swiftness", "rapidez bestial", "presteza bestial" },
                            { "pathfinding", "desbravamento", "encontrar el camino" },
                            { "endurance training", "treino de resistencia", "entrenamiento en entereza" },
                            { "improved mend pet", "curar ajudante aprimorado", "aliviar mascota mejorado" },
                            { "thick hide", "pele grossa", "pellejo grueso" },
                            { "spirit bond", "vinculo espiritual" },
                            { "improved aspect of the monkey", "aspecto do macaco aprimorado", "aspecto del mono mejorado" },
                            { "improved revive pet", "reviver ajudante aprimorado", "revivir mascota mejorado" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 20,
                        keywords = {
                            { "mortal shots", "tiros mortais", "disparos mortales" },
                            { "lethal attacks", "lethal shots", "ataques letais", "tiros letais", "ataques letales", "disparos letales" },
                            { "efficiency", "eficiencia" },
                            { "rapid killing", "abate rapido", "matanza rapida" },
                            { "hawk eye", "olho de aguia", "ojo de halcon" },
                            { "aimed shot", "tiro certo", "disparo de punteria" },
                            { "careful aim", "mira cuidadosa", "punteria cuidadosa" },
                        },
                    },
                },
                avoidKeywords = {
                    { "lone wolf", "lobo solitario" },
                    { "sniper shot", "tiro de franco-atirador", "disparo de francotirador" },
                    { "strider kick", "chute do andarilho", "patada de zancudo" },
                    { "savage strikes", "golpes selvagens", "golpes salvajes" },
                },
            },
            {
                id = "dps_mm",
                comboRole = "DPS",
                labelKey = "Ranged DPS (Marksmanship)",
                descKey = "High critical ranged damage, party attack power aura, and hard-hitting Aimed and Sniper Shots.",
                icon = "Interface\\Icons\\Ability_Marksmanship",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 39,
                treePlan = {
                    {
                        tab = 2,
                        budget = 39,
                        keywords = {
                            { "sniper shot", "tiro de franco-atirador", "disparo de francotirador" },
                            { "trueshot aura", "aura de tiro certeiro", "aura de disparo certero" },
                            { "ranged weapon specialization", "especializacao em armas de longo alcance", "especializacion en armas a distancia" },
                            { "mortal shots", "tiros mortais", "disparos mortales" },
                            { "lethal attacks", "lethal shots", "ataques letais", "tiros letais", "ataques letales", "disparos letales" },
                            { "aimed shot", "tiro certo", "disparo de punteria" },
                            { "rapid killing", "abate rapido", "matanza rapida" },
                            { "rapid recuperation", "recuperacao rapida", "recuperacion rapida" },
                            { "careful aim", "mira cuidadosa", "punteria cuidadosa" },
                            { "barrage", "barragem", "tromba" },
                            { "improved stings", "picadas aprimoradas", "picaduras mejoradas" },
                            { "improved arcane shot", "tiro arcano aprimorado", "disparo arcano mejorado" },
                            { "efficiency", "eficiencia" },
                            { "hawk eye", "olho de aguia", "ojo de halcon" },
                            { "scatter shot", "tiro de dispersao", "disparo de dispersion" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 7,
                        keywords = {
                            { "deadly aspects", "aspectos mortais", "aspectos letales" },
                            { "focused fire", "fogo concentrado", "fuego enfocado" },
                            { "pathfinding", "desbravamento", "encontrar el camino" },
                            { "endurance training", "treino de resistencia", "entrenamiento en entereza" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 5,
                        keywords = {
                            { "improved tracking", "rastreamento aprimorado", "rastreo mejorado" },
                            { "monster slaying", "matador de monstros", "matanza de monstruos" },
                            { "humanoid slaying", "matador de humanoides", "matanza de humanoides" },
                        },
                    },
                },
                avoidKeywords = {
                    { "savage strikes", "golpes selvagens", "golpes salvajes" },
                    { "strider kick", "chute do andarilho", "patada de zancudo" },
                    { "lacerating strikes", "golpes dilacerantes", "golpes lacerantes" },
                    { "expose prey", "expor presa", "exponer presa" },
                    { "bestial wrath", "ira bestial", "colera de las bestias" },
                    { "summon hawk", "evocar falcao", "invocar halcon" },
                    { "lone wolf", "lobo solitario" },
                },
            },
            {
                id = "dps_sv",
                comboRole = "DPS",
                labelKey = "Traps, Melee-Weave & PvP (Survival)",
                descKey = "Agile crowd control, in-combat traps, Strider Kick mobility, and strong close-range burst.",
                icon = "Interface\\Icons\\Ability_Hunter_SwiftStrike",
                primaryTab = 3,
                secondaryTab = 2,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 3,
                        budget = 31,
                        keywords = {
                            { "lacerating strikes", "golpes dilacerantes", "golpes lacerantes" },
                            { "strider kick", "chute do andarilho", "patada de zancudo" },
                            { "expose prey", "expor presa", "exponer presa" },
                            { "survivalist's discipline", "disciplina de sobrevivente", "disciplina de supervivencia" },
                            { "predator's edge", "fio do predador", "filo del depredador" },
                            { "surefooted", "pe firme", "pies de plomo" },
                            { "savage strikes", "golpes selvagens", "golpes salvajes" },
                            { "resourcefulness", "engenhosidade", "recursos" },
                            { "clever traps", "armadilhas inteligentes", "trampas inteligentes" },
                            { "deterrence", "coibicao", "disuasion" },
                            { "counterattack", "contra-ataque", "contraataque" },
                            { "survivalist", "sobrevivente", "superviviente" },
                            { "improved tracking", "rastreamento aprimorado", "rastreo mejorado" },
                            { "monster slaying", "matador de monstros", "matanza de monstruos" },
                            { "humanoid slaying", "matador de humanoides", "matanza de humanoides" },
                            { "lightning reflexes", "reflexos relampago", "reflejos de relampago" },
                            { "killer instinct", "instinto assassino", "instinto asesino" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 20,
                        keywords = {
                            { "trueshot aura", "aura de tiro certeiro", "aura de disparo certero" },
                            { "mortal shots", "tiros mortais", "disparos mortales" },
                            { "lethal attacks", "lethal shots", "ataques letais", "tiros letais", "ataques letales", "disparos letales" },
                            { "rapid killing", "abate rapido", "matanza rapida" },
                            { "careful aim", "mira cuidadosa", "punteria cuidadosa" },
                            { "efficiency", "eficiencia" },
                            { "lone wolf", "lobo solitario" },
                            { "aimed shot", "tiro certo", "disparo de punteria" },
                        },
                    },
                },
                avoidKeywords = {
                    { "bestial wrath", "ira bestial", "colera de las bestias" },
                    { "summon hawk", "evocar falcao", "invocar halcon" },
                    { "focused fire", "fogo concentrado", "fuego enfocado" },
                },
            },
        },
    },
    ROGUE = {
        classNameKey = "Rogue",
        summaryKey = "Rogue talents focus your Energy and Combo Points into lethal dual-dagger poisons (Assassination), consistent melee brawling and cleave (Combat), or stealth burst and control (Subtlety).",
        roles = {
            {
                id = "dps_combat",
                comboRole = "DPS",
                labelKey = "Leveling & Sustained DPS (Combat)",
                descKey = "Reliable weapon hits, parry Riposte counterattacks, Blade Flurry cleave, and Adrenaline Rush.",
                icon = "Interface\\Icons\\Ability_BackStab",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 35,
                treePlan = {
                    {
                        tab = 2,
                        budget = 35,
                        keywords = {
                            { "adrenaline rush", "adrenalina", "subidon de adrenalina" },
                            { "blade flurry", "rajada de laminas", "aluvion de acero" },
                            { "dual wield specialization", "especializacao em empunhadura dupla", "especializacion en doble empunadura" },
                            { "precision", "precisao", "precision" },
                            { "efficient strikes", "golpes eficientes" },
                            { "coup de grace", "golpe de misericordia", "golpe de gracia" },
                            { "riposte", "ripostar", "contragolpe" },
                            { "aggression", "agressao", "agresion" },
                            { "hack and slash", "cortar e retalhar", "tajar y rebanar" },
                            { "sword specialization", "especializacao em espadas", "especializacion en espadas" },
                            { "weapon expertise", "pericia em armas", "pericia con armas" },
                            { "vitality", "vitalidade", "vitalidad" },
                            { "deflection", "deflexao", "deflexion" },
                            { "endurance", "resistencia", "aguante" },
                            { "improved sinister strike", "golpe sinistro aprimorado", "golpe siniestro mejorado" },
                            { "lightning reflexes", "reflexos relampago", "reflejos de relampago" },
                            { "improved sprint", "disparada aprimorada", "sprint mejorado" },
                            { "composure", "compostura" },
                            { "flawless execution", "execucao impecavel", "ejecucion impecable" },
                            { "improved kick", "chute aprimorado", "patada mejorada" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 16,
                        keywords = {
                            { "malice", "malicia" },
                            { "lethality", "letalidade", "letalidad" },
                            { "improved slice and dice", "retalhar aprimorado", "hacer picadillo mejorado" },
                            { "ruthlessness", "implacabilidade", "crueldad" },
                            { "vigor", "vigor" },
                            { "blood splatter", "respingo de sangue", "salpicadura de sangre" },
                            { "cold blood", "sangue frio", "sangre fria" },
                            { "remorseless attacks", "ataques impiedosos" },
                            { "improved gouge", "soco aprimorado", "gubia mejorada" },
                        },
                    },
                },
                avoidKeywords = {
                    { "improved backstab", "punhalada pelas costas aprimorada", "punalada mejorada" },
                    { "improved ambush", "emboscada aprimorada", "emboscada mejorada" },
                    { "mutilate", "mutilar" },
                    { "death mark", "marca da morte", "marca de la muerte" },
                    { "camouflage", "camuflagem", "camuflaje" },
                    { "puncturing wounds", "ferimentos perfurantes", "heridas punzantes" },
                },
            },
            {
                id = "dps_assa",
                comboRole = "DPS",
                labelKey = "Daggers & Poisons (Assassination)",
                descKey = "Fast dual-dagger Mutilate combos, deadly poison procs, and guaranteed Cold Blood crits.",
                icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",
                primaryTab = 1,
                secondaryTab = 3,
                primaryBudget = 32,
                treePlan = {
                    {
                        tab = 1,
                        budget = 32,
                        keywords = {
                            { "mutilate", "mutilar" },
                            { "venom", "veneno" },
                            { "seal fate", "selar destino", "sellar destino" },
                            { "cold blood", "sangue frio", "sangre fria" },
                            { "vile poisons", "venenos vis", "venenos viles" },
                            { "lethality", "letalidade", "letalidad" },
                            { "relentless strikes", "golpes implacaveis", "golpes despiadados" },
                            { "ruthlessness", "implacabilidade", "crueldad" },
                            { "malice", "malicia" },
                            { "murder", "homicidio", "asesinato" },
                            { "improved poisons", "venenos aprimorados", "venenos mejorados" },
                            { "improved slice and dice", "retalhar aprimorado", "hacer picadillo mejorado" },
                            { "vigor", "vigor" },
                            { "blood splatter", "respingo de sangue", "salpicadura de sangre" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 11,
                        keywords = {
                            { "opportunity", "oportunidade", "oportunidad" },
                            { "initiative", "iniciativa" },
                            { "master of deception", "mestre do engodo", "maestro del engano" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 8,
                        keywords = {
                            { "precision", "precisao", "precision" },
                            { "puncturing wounds", "ferimentos perfurantes", "heridas punzantes" },
                            { "coup de grace", "golpe de misericordia", "golpe de gracia" },
                            { "efficient strikes", "golpes eficientes" },
                            { "lightning reflexes", "reflexos relampago", "reflejos de relampago" },
                            { "deflection", "deflexao", "deflexion" },
                        },
                    },
                },
                avoidKeywords = {
                    { "hack and slash", "cortar e retalhar", "tajar y rebanar" },
                    { "adrenaline rush", "adrenalina", "subidon de adrenalina" },
                    { "death mark", "marca da morte", "marca de la muerte" },
                    { "hemorrhage", "hemorragia" },
                },
            },
            {
                id = "dps_sub",
                comboRole = "DPS",
                labelKey = "Stealth Burst & PvP (Subtlety)",
                descKey = "Ambush control, bleed pressure, mobility tricks, and the explosive Death Mark finisher.",
                icon = "Interface\\Icons\\Ability_Stealth",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 3,
                        budget = 31,
                        keywords = {
                            { "death mark", "marca da morte", "marca de la muerte" },
                            { "boot knife", "faca na bota", "cuchillo en la bota" },
                            { "hemorrhage", "hemorragia" },
                            { "preparation", "preparacao", "preparacion" },
                            { "premeditation", "premeditacao", "premeditacion" },
                            { "serrated blades", "serrate blades", "laminas serrilhadas", "hojas dentadas" },
                            { "opportunity", "oportunidade", "oportunidad" },
                            { "dirty deeds", "golpes sujos", "trucos sucios" },
                            { "initiative", "iniciativa" },
                            { "ghostly strike", "golpe fantasmagorico", "golpe fantasmal" },
                            { "camouflage", "camuflagem", "camuflaje" },
                            { "master of deception", "mestre do engodo", "maestro del engano" },
                            { "elusiveness", "elusividade", "esquiva" },
                            { "sinister calling", "chamado sinistro", "llamada siniestra" },
                            { "quick getaway", "fuga rapida", "huida rapida" },
                            { "heightened senses", "sentidos agucados", "sentidos agudizados" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 12,
                        keywords = {
                            { "malice", "malicia" },
                            { "ruthlessness", "implacabilidade", "crueldad" },
                            { "improved gouge", "soco aprimorado", "gubia mejorada" },
                            { "improved slice and dice", "retalhar aprimorado", "hacer picadillo mejorado" },
                            { "murder", "homicidio", "asesinato" },
                            { "remorseless attacks", "ataques impiedosos" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 8,
                        keywords = {
                            { "precision", "precisao", "precision" },
                            { "coup de grace", "golpe de misericordia", "golpe de gracia" },
                            { "efficient strikes", "golpes eficientes" },
                            { "lightning reflexes", "reflexos relampago", "reflejos de relampago" },
                            { "deflection", "deflexao", "deflexion" },
                        },
                    },
                },
                avoidKeywords = {
                    { "mutilate", "mutilar" },
                    { "adrenaline rush", "adrenalina", "subidon de adrenalina" },
                    { "vile poisons", "venenos vis", "venenos viles" },
                },
            },
        },
    },
    PRIEST = {
        classNameKey = "Priest",
        summaryKey = "Priest talents shape you into a proactive shield and Penance healer (Discipline), a pure high-output group healer (Holy), or a relentless Shadow damage dealer for solo and raids (Shadow).",
        roles = {
            {
                id = "dps_shadow",
                comboRole = "DPS",
                labelKey = "Ranged DPS & Solo Leveling (Shadow)",
                descKey = "Smooth solo questing and raid utility with Spirit Tap mana sustain, Mind Flay, and Shadowform.",
                icon = "Interface\\Icons\\Spell_Shadow_Shadowform",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 38,
                treePlan = {
                    {
                        tab = 3,
                        budget = 38,
                        keywords = {
                            { "shadowform", "forma de sombra", "forma de las sombras" },
                            { "darkness", "escuridao", "oscuridad" },
                            { "dark inspiration", "inspiracao sombria", "inspiracion oscura" },
                            { "shadow weaving", "tecelagem sombria", "tejido de las sombras" },
                            { "vampiric embrace", "abraco vampirico", "abrazo vampirico" },
                            { "mind flay", "acoite mental", "tortura mental" },
                            { "improved mind flay", "acoite mental aprimorado", "tortura mental mejorada" },
                            { "devouring contagion", "contagio devorador" },
                            { "shadow focus", "foco sombrio", "enfoque de las sombras" },
                            { "improved shadow word: pain", "palavra sombria: dor aprimorada", "palabra de las sombras: dolor mejorada" },
                            { "improved mind blast", "impacto mental aprimorado", "explosion mental mejorada" },
                            { "spirit tap", "transfusao de espirito", "transfusion de espiritu" },
                            { "shadow power", "poder sombrio", "poder de las sombras" },
                            { "shadow reach", "alcance sombrio", "alcance de las sombras" },
                            { "shadow affinity", "afinidade sombria", "afinidad con las sombras" },
                            { "early demise", "fim precoce", "ocaso prematuro" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 13,
                        keywords = {
                            { "twin disciplines", "disciplinas gemeas", "disciplinas gemelas" },
                            { "mental strength", "forca mental", "fuerza mental" },
                            { "meditation", "meditacao", "meditacion" },
                            { "inner focus", "foco interior", "enfoque interno" },
                            { "silent resolve", "resolucao silenciosa", "resolucion silenciosa" },
                            { "mental agility", "agilidade mental", "agilidad mental" },
                            { "wand specialization", "especializacao em varinhas", "especializacion en varitas" },
                            { "power in light", "poder na luz", "poder en la luz" },
                            { "holy precision", "precisao sagrada", "precision sagrada" },
                            { "martyrdom", "martirio" },
                        },
                    },
                },
                avoidKeywords = {
                    { "improved renew", "renovar aprimorado", "renovar mejorado" },
                    { "holy specialization", "especializacao sagrada", "especializacion sagrada" },
                    { "divine fury", "furia divina" },
                    { "healing prayers", "preces de cura", "rezos de sanacion" },
                    { "lightwell", "fonte de luz", "pozo de luz" },
                    { "prayer of mending", "prece da recomposicao", "rezo de alivio" },
                    { "inspiration", "inspiracao", "inspiracion" },
                    { "spiritual healing", "cura espiritual", "sanacion espiritual" },
                    { "penance", "penitencia" },
                    { "power infusion", "infusao de poder", "infusion de poder" },
                },
            },
            {
                id = "healer_disc",
                comboRole = "HEALER",
                labelKey = "Shields & Hybrid Healer (Discipline)",
                descKey = "Cooldown-free Power Word: Shield absorbs, burst Penance heals, Divine Aegis wards, and Power Infusion.",
                icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 1,
                        budget = 31,
                        keywords = {
                            { "power infusion", "infusao de poder", "infusion de poder" },
                            { "divine aegis", "egide divina", "egida divina" },
                            { "penance", "penitencia" },
                            { "soul warding", "protecao da alma", "resguardo del alma" },
                            { "renewed hope", "esperanca renovada", "esperanza renovada" },
                            { "meditation", "meditacao", "meditacion" },
                            { "inner focus", "foco interior", "enfoque interno" },
                            { "mental strength", "forca mental", "fuerza mental" },
                            { "mental agility", "agilidade mental", "agilidad mental" },
                            { "twin disciplines", "disciplinas gemeas", "disciplinas gemelas" },
                            { "improved power word: shield", "palavra de poder: escudo aprimorada", "palabra de poder: escudo mejorada" },
                            { "silent resolve", "resolucao silenciosa", "resolucion silenciosa" },
                            { "power in light", "poder na luz", "poder en la luz" },
                            { "holy precision", "precisao sagrada", "precision sagrada" },
                            { "improved inner fire", "fogo interior aprimorado", "fuego interno mejorado" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 20,
                        keywords = {
                            { "divine fury", "furia divina" },
                            { "holy specialization", "especializacao sagrada", "especializacion sagrada" },
                            { "improved healing", "cura aprimorada", "sanacion mejorada" },
                            { "litany of light", "ladainha da luz", "letania de la luz" },
                            { "inspiration", "inspiracao", "inspiracion" },
                            { "twilight focus", "foco do crepusculo", "enfoque crepuscular" },
                            { "spiritual guidance", "orientacao espiritual", "guia espiritual" },
                            { "improved renew", "renovar aprimorado", "renovar mejorado" },
                            { "holy binding", "vinculo sagrado", "atadura sagrada" },
                            { "spirit of redemption", "espirito da redencao", "espiritu de redencion" },
                            { "spell warding", "protecao contra feiticos", "resguardo contra hechizos" },
                        },
                    },
                },
                avoidKeywords = {
                    { "shadowform", "forma de sombra", "forma de las sombras" },
                    { "mind flay", "acoite mental", "tortura mental" },
                    { "darkness", "escuridao", "oscuridad" },
                    { "shadow focus", "foco sombrio", "enfoque de las sombras" },
                    { "spirit tap", "transfusao de espirito", "transfusion de espiritu" },
                    { "wand specialization", "especializacao em varinhas", "especializacion en varitas" },
                },
            },
            {
                id = "healer_holy",
                comboRole = "HEALER",
                labelKey = "Pure Group Healer (Holy)",
                descKey = "Strong direct heals, Prayer of Mending bounces, and deep mana efficiency for dungeons and raids.",
                icon = "Interface\\Icons\\Spell_Holy_GreaterHeal",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 35,
                treePlan = {
                    {
                        tab = 2,
                        budget = 35,
                        keywords = {
                            { "prayer of mending", "prece da recomposicao", "rezo de alivio" },
                            { "spiritual healing", "cura espiritual", "sanacion espiritual" },
                            { "spiritual guidance", "orientacao espiritual", "guia espiritual" },
                            { "litany of light", "ladainha da luz", "letania de la luz" },
                            { "inspiration", "inspiracao", "inspiracion" },
                            { "improved healing", "cura aprimorada", "sanacion mejorada" },
                            { "divine fury", "furia divina" },
                            { "holy specialization", "especializacao sagrada", "especializacion sagrada" },
                            { "holy reach", "alcance sagrado" },
                            { "twilight focus", "foco do crepusculo", "enfoque crepuscular" },
                            { "improved renew", "renovar aprimorado", "renovar mejorado" },
                            { "healing prayers", "preces de cura", "rezos de sanacion" },
                            { "holy binding", "vinculo sagrado", "atadura sagrada" },
                            { "spirit of redemption", "espirito da redencao", "espiritu de redencion" },
                            { "spell warding", "protecao contra feiticos", "resguardo contra hechizos" },
                            { "holy nova", "nova sagrada" },
                            { "blessed recovery", "recuperacao abencoada", "recuperacion bendita" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 16,
                        keywords = {
                            { "meditation", "meditacao", "meditacion" },
                            { "inner focus", "foco interior", "enfoque interno" },
                            { "mental strength", "forca mental", "fuerza mental" },
                            { "twin disciplines", "disciplinas gemeas", "disciplinas gemelas" },
                            { "silent resolve", "resolucao silenciosa", "resolucion silenciosa" },
                            { "mental agility", "agilidade mental", "agilidad mental" },
                            { "power in light", "poder na luz", "poder en la luz" },
                            { "holy precision", "precisao sagrada", "precision sagrada" },
                        },
                    },
                },
                avoidKeywords = {
                    { "shadowform", "forma de sombra", "forma de las sombras" },
                    { "mind flay", "acoite mental", "tortura mental" },
                    { "darkness", "escuridao", "oscuridad" },
                    { "shadow focus", "foco sombrio", "enfoque de las sombras" },
                    { "spirit tap", "transfusao de espirito", "transfusion de espiritu" },
                    { "wand specialization", "especializacao em varinhas", "especializacion en varitas" },
                },
            },
        },
    },
    SHAMAN = {
        classNameKey = "Shaman",
        summaryKey = "Shaman talents let you blast enemies with Lightning Overload and critical shocks (Elemental), fight up close with enchanted weapons and instant Maelstrom Weapon spells (Enhancement), or heal groups with Riptide, Water Shield, and Chain Heal (Restoration).",
        roles = {
            {
                id = "dps_enh",
                comboRole = "DPS",
                labelKey = "Melee DPS & Leveling (Enhancement)",
                descKey = "Strong melee strikes, Stormstrike bursts, and instant Maelstrom Weapon spells for fast leveling.",
                icon = "Interface\\Icons\\Spell_Nature_LightningShield",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 34,
                treePlan = {
                    {
                        tab = 2,
                        budget = 34,
                        keywords = {
                            { "rage of the farseer", "furia do clarividente", "ira del clarividente" },
                            { "maelstrom weapon", "arma da voragem", "arma voragine" },
                            { "stormstrike", "ataque da tempestade", "golpe de tormenta" },
                            { "improved stormstrike", "ataque da tempestade aprimorado", "golpe de tormenta mejorado" },
                            { "flurry", "aluviao", "rafaga", "rajada" },
                            { "mental dexterity", "destreza mental" },
                            { "mental quickness", "rapidez mental", "presteza mental" },
                            { "thundering strikes", "golpes trovejantes", "golpes atronadores" },
                            { "shamanistic focus", "foco xamanico", "enfoque chamanico" },
                            { "elemental weapons", "armas elementais", "armas elementales" },
                            { "spirit weapons", "armas espirituais", "armas espirituales" },
                            { "weapon mastery", "maestria em armas", "maestria con armas" },
                            { "ancestral knowledge", "conhecimento ancestral", "conocimiento ancestral" },
                            { "dual wield", "empunhadura dupla", "doble empunadura" },
                            { "improved ghost wolf", "lobo fantasma aprimorado", "lobo fantasmal mejorado" },
                            { "guardian totems", "totens guardioes", "totems guardianes" },
                            { "toughness", "resistencia", "entereza" },
                            { "improved lightning shield", "escudo de raios aprimorado", "escudo de relampagos mejorado" },
                            { "anticipation", "antecipacao", "anticipacion" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 17,
                        keywords = {
                            { "concussion", "concussao", "conmocion" },
                            { "convection", "conveccao", "conveccion" },
                            { "elemental devastation", "devastacao elemental", "devastacion elemental" },
                            { "call of flame", "chamado da chama", "llamada de las llamas" },
                            { "elemental focus", "foco elemental", "enfoque elemental" },
                            { "trial by fire", "prova de fogo", "prueba de fuego" },
                            { "reverberation", "reverberacao", "reverberacion" },
                            { "elemental reach", "alcance elemental" },
                            { "improved fire nova", "nova de fogo aprimorada", "nova de fuego mejorada" },
                            { "earthbound", "preso a terra", "vinculado a la tierra" },
                        },
                    },
                },
                avoidKeywords = {
                    { "tidal focus", "foco das mares", "enfoque de las mareas" },
                    { "improved healing wave", "onda curativa aprimorada", "ola de sanacion mejorada" },
                    { "healing way", "caminho da cura", "camino de sanacion" },
                    { "purification", "purificacao", "purificacion" },
                    { "riptide", "contracorrente", "marea viva" },
                    { "mana tide totem", "totem de mare de mana", "totem marea de mana" },
                    { "ancestral healing", "cura ancestral", "sanacion ancestral" },
                    { "shield specialization", "especializacao em escudo", "especializacion en escudos" },
                },
            },
            {
                id = "dps_ele",
                comboRole = "DPS",
                labelKey = "Ranged Caster DPS (Elemental)",
                descKey = "Explosive Lightning Overload procs, Water Shield sustain, and massive critical Lightning bursts from range.",
                icon = "Interface\\Icons\\Spell_Nature_Lightning",
                primaryTab = 1,
                secondaryTab = 3,
                primaryBudget = 31,
                treePlan = {
                    {
                        tab = 1,
                        budget = 31,
                        keywords = {
                            { "lightning mastery", "elemental mastery", "maestria em raios", "maestria elemental", "maestria en relampagos" },
                            { "elemental fury", "furia elemental" },
                            { "lightning overload", "sobrecarga de raios", "sobrecarga de relampagos" },
                            { "call of thunder", "chamado do trovao", "llamada del trueno" },
                            { "elemental focus", "foco elemental", "enfoque elemental" },
                            { "elemental alacrity", "alacridade elemental", "celeridad elemental" },
                            { "concussion", "concussao", "conmocion" },
                            { "convection", "conveccao", "conveccion" },
                            { "call of flame", "chamado da chama", "llamada de las llamas" },
                            { "reverberation", "reverberacao", "reverberacion" },
                            { "eye of the storm", "olho da tempestade", "ojo de la tormenta" },
                            { "elemental reach", "alcance elemental" },
                            { "improved fire nova", "nova de fogo aprimorada", "nova de fuego mejorada" },
                            { "trial by fire", "prova de fogo", "prueba de fuego" },
                            { "earthbound", "preso a terra", "vinculado a la tierra" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 11,
                        keywords = {
                            { "water shield", "escudo de agua" },
                            { "mindfulness", "atencao plena", "mente alerta" },
                            { "tidal focus", "foco das mares", "enfoque de las mareas" },
                            { "totemic focus", "foco totemico", "enfoque totemico" },
                            { "tidal mastery", "maestria das mares", "maestria en mareas" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 9,
                        keywords = {
                            { "thundering strikes", "golpes trovejantes", "golpes atronadores" },
                            { "ancestral knowledge", "conhecimento ancestral", "conocimiento ancestral" },
                        },
                    },
                },
                avoidKeywords = {
                    { "stormstrike", "ataque da tempestade", "golpe de tormenta" },
                    { "maelstrom weapon", "arma da voragem", "arma voragine" },
                    { "flurry", "aluviao", "rafaga", "rajada" },
                    { "elemental weapons", "armas elementais", "armas elementales" },
                    { "shield specialization", "especializacao em escudo", "especializacion en escudos" },
                    { "improved healing wave", "onda curativa aprimorada", "ola de sanacion mejorada" },
                    { "healing way", "caminho da cura", "camino de sanacion" },
                    { "ancestral healing", "cura ancestral", "sanacion ancestral" },
                    { "riptide", "contracorrente", "marea viva" },
                },
            },
            {
                id = "healer_resto",
                comboRole = "HEALER",
                labelKey = "Healer (Restoration)",
                descKey = "Instant Riptide + Chain Heal synergy, Water Shield mana sustain, Mindfulness regen, and Mana Tide support.",
                icon = "Interface\\Icons\\Spell_Nature_MagicImmunity",
                primaryTab = 3,
                secondaryTab = 2,
                primaryBudget = 41,
                treePlan = {
                    {
                        tab = 3,
                        budget = 41,
                        keywords = {
                            { "riptide", "contracorrente", "marea viva" },
                            { "nature's swiftness", "rapidez da natureza", "presteza de la naturaleza" },
                            { "mana tide totem", "totem de mare de mana", "totem marea de mana" },
                            { "purification", "purificacao", "purificacion" },
                            { "water shield", "escudo de agua" },
                            { "earth shield", "escudo de terra", "escudo de tierra" },
                            { "healing way", "caminho da cura", "camino de sanacion" },
                            { "mindfulness", "atencao plena", "mente alerta" },
                            { "tidal mastery", "maestria das mares", "maestria en mareas" },
                            { "tidal focus", "foco das mares", "enfoque de las mareas" },
                            { "improved healing wave", "onda curativa aprimorada", "ola de sanacion mejorada" },
                            { "ancestral healing", "cura ancestral", "sanacion ancestral" },
                            { "restorative totems", "totens restauradores" },
                            { "healing focus", "foco de cura", "enfoque de sanacion" },
                            { "totemic focus", "foco totemico", "enfoque totemico" },
                            { "natural grace", "graca natural", "gracia natural" },
                            { "healing grace", "graca da cura", "gracia de sanacion" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 10,
                        keywords = {
                            { "ancestral knowledge", "conhecimento ancestral", "conocimiento ancestral" },
                            { "thundering strikes", "golpes trovejantes", "golpes atronadores" },
                        },
                    },
                },
                avoidKeywords = {
                    { "convection", "conveccao", "conveccion" },
                    { "concussion", "concussao", "conmocion" },
                    { "call of flame", "chamado da chama", "llamada de las llamas" },
                    { "reverberation", "reverberacao", "reverberacion" },
                    { "elemental fury", "furia elemental" },
                    { "elemental focus", "foco elemental", "enfoque elemental" },
                    { "lightning overload", "sobrecarga de raios", "sobrecarga de relampagos" },
                    { "lightning mastery", "maestria em raios", "maestria en relampagos" },
                    { "elemental mastery", "maestria elemental" },
                    { "stormstrike", "ataque da tempestade", "golpe de tormenta" },
                    { "maelstrom weapon", "arma da voragem", "arma voragine" },
                    { "flurry", "aluviao", "rafaga", "rajada" },
                    { "elemental weapons", "armas elementais", "armas elementales" },
                    { "shield specialization", "especializacao em escudo", "especializacion en escudos" },
                    { "mental dexterity", "destreza mental" },
                },
            },
        },
    },
    MAGE = {
        classNameKey = "Mage",
        summaryKey = "Mage talents define whether you control mobs safely with slows and freezes (Frost), ignite massive critical Fire chains (Fire), or empower rapid mana-fueled bursts (Arcane).",
        roles = {
            {
                id = "leveling_frost",
                comboRole = "DPS",
                labelKey = "Leveling, Control & PvP (Frost)",
                descKey = "Safest leveling and dungeon control with slows, Ice Barrier shields, Shatter crits, and AoE farming.",
                icon = "Interface\\Icons\\Spell_Frost_FrostBolt02",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 33,
                treePlan = {
                    {
                        tab = 3,
                        budget = 33,
                        keywords = {
                            { "ice barrier", "barreira de gelo", "barrera de hielo" },
                            { "icy veins", "veias gelidas", "venas heladas" },
                            { "ice block", "bloco de gelo", "bloque de hielo" },
                            { "shatter", "estilhacar", "trizar" },
                            { "winter's chill", "frio do inverno", "escalofrio invernal" },
                            { "fingers of frost", "dedos de gelo", "dedos de escarcha" },
                            { "ice lance", "lanca de gelo", "lanza de hielo" },
                            { "elemental precision", "precision", "precisao elemental", "precision elemental" },
                            { "improved frostbolt", "seta de gelo aprimorada", "descarga de escarcha mejorada" },
                            { "ice shards", "estilhacos de gelo", "fragmentos de hielo" },
                            { "piercing ice", "gelo perfurante", "hielo penetrante" },
                            { "arctic reach", "alcance artico" },
                            { "cold snap", "ruptura fria", "mordedura fria" },
                            { "improved cone of cold", "cone de frio aprimorado", "cono de frio mejorado" },
                            { "improved blizzard", "nevasca aprimorada", "ventisca mejorada" },
                            { "frostbite", "ulceracao", "mordedura de escarcha" },
                            { "frost channeling", "canalizacao gelida", "canalizacion de escarcha" },
                            { "improved frost nova", "nova congelante aprimorada", "nova de escarcha mejorada" },
                            { "permafrost", "permacongelamento", "escarcha permanente" },
                            { "frost warding", "protecao gelida", "resguardo de escarcha" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 18,
                        keywords = {
                            { "arcane concentration", "concentracao arcana", "concentracion arcana" },
                            { "arcane meditation", "meditacao arcana", "meditacion arcana" },
                            { "arcane subtlety", "sutileza arcana" },
                            { "magic absorption", "absorcao de magia", "absorcion de magia" },
                            { "arcane impact", "impacto arcano" },
                            { "improved channeling", "canalizacao aprimorada", "canalizacion mejorada" },
                            { "arcane resilience", "resiliencia arcana" },
                            { "wand specialization", "especializacao em varinhas", "especializacion en varitas" },
                        },
                    },
                },
                avoidKeywords = {
                    { "incineration", "incineracao", "incineracion" },
                    { "ignite", "incendiar", "ignicion" },
                    { "pyroblast", "ignimpacto", "piroexplosion" },
                    { "combustion", "combustao", "combustion" },
                    { "heating up", "esquentando", "calentamiento" },
                    { "improved scorch", "calcinar aprimorado", "agostar mejorado" },
                    { "improved fireball", "improved fire ball", "bola de fogo aprimorada", "bola de fuego mejorada" },
                },
            },
            {
                id = "dps_fire",
                comboRole = "DPS",
                labelKey = "Burst Caster DPS (Fire)",
                descKey = "High critical strikes, Ignite burn damage, Heating Up procs, and explosive Pyroblasts.",
                icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 33,
                treePlan = {
                    {
                        tab = 2,
                        budget = 33,
                        keywords = {
                            { "combustion", "combustao", "combustion" },
                            { "fire power", "poder de fogo", "poder de fuego" },
                            { "critical mass", "massa critica", "masa critica" },
                            { "ignite", "incendiar", "ignicion" },
                            { "heating up", "esquentando", "calentamiento" },
                            { "master of elements", "mestre dos elementos", "maestro de los elementos" },
                            { "improved scorch", "calcinar aprimorado", "agostar mejorado" },
                            { "pyroblast", "ignimpacto", "piroexplosion" },
                            { "incineration", "incineracao", "incineracion" },
                            { "accelerant", "acelerador" },
                            { "improved fireball", "improved fire ball", "bola de fogo aprimorada", "bola de fuego mejorada" },
                            { "improved fire blast", "impacto de fogo aprimorado", "explosion de fuego mejorada" },
                            { "flame throwing", "arremesso de chamas", "lanzamiento de llamas" },
                            { "burning soul", "alma ardente", "alma en llamas" },
                            { "blast wave", "onda de impacto", "ola explosiva" },
                            { "impact", "impacto" },
                            { "improved flamestrike", "golpe flamejante aprimorado", "fogazo mejorado" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 18,
                        keywords = {
                            { "arcane concentration", "concentracao arcana", "concentracion arcana" },
                            { "arcane meditation", "meditacao arcana", "meditacion arcana" },
                            { "arcane subtlety", "sutileza arcana" },
                            { "arcane impact", "impacto arcano" },
                            { "magic absorption", "absorcao de magia", "absorcion de magia" },
                            { "improved channeling", "canalizacao aprimorada", "canalizacion mejorada" },
                            { "missile barrage", "barragem de misseis", "aluvion de misiles" },
                            { "arcane blast", "impacto arcano", "explosion arcana" },
                        },
                    },
                },
                avoidKeywords = {
                    { "improved frostbolt", "seta de gelo aprimorada", "descarga de escarcha mejorada" },
                    { "ice shards", "estilhacos de gelo", "fragmentos de hielo" },
                    { "shatter", "estilhacar", "trizar" },
                    { "winter's chill", "frio do inverno", "escalofrio invernal" },
                    { "ice barrier", "barreira de gelo", "barrera de hielo" },
                    { "icy veins", "veias gelidas", "venas heladas" },
                    { "frostbite", "ulceracao", "mordedura de escarcha" },
                },
            },
            {
                id = "dps_arcane",
                comboRole = "DPS",
                labelKey = "Focused Caster DPS (Arcane)",
                descKey = "Mana efficiency, Presence of Mind instant casts, Arcane Power burst, and smooth cooldown reduction.",
                icon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 40,
                treePlan = {
                    {
                        tab = 1,
                        budget = 40,
                        keywords = {
                            { "arcane power", "poder arcano" },
                            { "presence of mind", "presenca de espirito", "presencia mental" },
                            { "arcane instability", "instabilidade arcana", "inestabilidad arcana" },
                            { "arcane mind", "mente arcana" },
                            { "arcane meditation", "meditacao arcana", "meditacion arcana" },
                            { "arcane concentration", "concentracao arcana", "concentracion arcana" },
                            { "arcane blast", "impacto arcano", "explosion arcana" },
                            { "missile barrage", "barragem de misseis", "aluvion de misiles" },
                            { "arcane impact", "impacto arcano" },
                            { "arcane wrath", "ira arcana", "colera arcana" },
                            { "arcane geometry", "geometria arcana" },
                            { "arcane subtlety", "sutileza arcana" },
                            { "improved counterspell", "contrafeitico aprimorado", "contrahechizo mejorado" },
                            { "arcane focus", "foco arcano", "enfoque arcano" },
                            { "arcane resilience", "resiliencia arcana" },
                            { "magic absorption", "absorcao de magia", "absorcion de magia" },
                            { "arcane shielding", "escudo arcano" },
                            { "improved channeling", "canalizacao aprimorada", "canalizacion mejorada" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 11,
                        keywords = {
                            { "incineration", "incineracao", "incineracion" },
                            { "burning soul", "alma ardente", "alma en llamas" },
                            { "accelerant", "acelerador" },
                            { "improved fireball", "improved fire ball", "bola de fogo aprimorada", "bola de fuego mejorada" },
                            { "critical mass", "massa critica", "masa critica" },
                            { "ignite", "incendiar", "ignicion" },
                            { "impact", "impacto" },
                        },
                    },
                },
                avoidKeywords = {
                    { "improved frostbolt", "seta de gelo aprimorada", "descarga de escarcha mejorada" },
                    { "ice barrier", "barreira de gelo", "barrera de hielo" },
                    { "frostbite", "ulceracao", "mordedura de escarcha" },
                    { "winter's chill", "frio do inverno", "escalofrio invernal" },
                },
            },
        },
    },
    WARLOCK = {
        classNameKey = "Warlock",
        summaryKey = "Warlock talents let you melt targets with accelerated curses and self-healing drains (Affliction), command a resilient demon companion (Demonology), or unleash direct Fire and Shadow bursts (Destruction).",
        roles = {
            {
                id = "leveling_aff",
                comboRole = "DPS",
                labelKey = "DoT DPS & Solo Leveling (Affliction)",
                descKey = "Effortless zero-downtime questing with instant Corruption, Life Tap sustain, and Wrack acceleration.",
                icon = "Interface\\Icons\\Spell_Shadow_DeathCoil",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 39,
                treePlan = {
                    {
                        tab = 1,
                        budget = 39,
                        keywords = {
                            { "wrack", "suplicio", "tormento" },
                            { "shadow mastery", "maestria em sombra", "maestria de las sombras" },
                            { "pandemic", "pandemia" },
                            { "malevolence", "malevolencia" },
                            { "nightfall", "anoitecer", "ocaso" },
                            { "siphon life", "sugar vida", "succionar vida" },
                            { "dark pact", "pacto sombrio", "pacto oscuro" },
                            { "soul siphon", "sifao da alma", "sifon de almas" },
                            { "amplify curse", "amplificar maldicao", "amplificar maldicion" },
                            { "suppression", "supressao", "supresion" },
                            { "improved corruption", "corrupcao aprimorada", "corrupcion mejorada" },
                            { "improved life tap", "conversao de vida aprimorada", "transfusion de vida mejorada" },
                            { "improved bane of agony", "ruina da agonia aprimorada", "agonia mejorada" },
                            { "curse of exhaustion", "maldicao da exaustao", "maldicion de agotamiento" },
                            { "drain soul", "drenar alma" },
                            { "malediction", "maledicao", "malediccion" },
                            { "grim reach", "alcance sinistro", "alcance macabro" },
                            { "soul harvest", "colheita de almas", "cosecha de almas" },
                            { "fel concentration", "concentracao vil", "concentracion vil" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 12,
                        keywords = {
                            { "demonic sacrifice", "sacrificio demoniaco" },
                            { "demonic aegis", "egide demoniaca", "egida demoniaca" },
                            { "fel vitality", "vitalidade vil" },
                            { "demonic embrace", "abraco demoniaco", "abrazo demoniaco" },
                            { "fel domination", "dominacao vil", "dominacion vil" },
                            { "unholy power", "poder profano" },
                            { "restraint", "contencao", "contencion" },
                        },
                    },
                },
                avoidKeywords = {
                    { "conflagrate", "conflagrar" },
                    { "incinerate", "incinerar" },
                    { "emberstorm", "tempestade de brasas", "tormenta de brasas" },
                    { "molten skin", "pele derretida", "piel de magma" },
                    { "agonizing flames", "chamas agonizantes", "llamas agonizantes" },
                },
            },
            {
                id = "leveling_demo",
                comboRole = "DPS",
                labelKey = "Demon Master & Survivability (Demonology)",
                descKey = "Supercharges your demon tank, shares incoming damage via Soul Link, and boosts spell power.",
                icon = "Interface\\Icons\\Spell_Shadow_Metamorphosis",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 36,
                treePlan = {
                    {
                        tab = 2,
                        budget = 36,
                        keywords = {
                            { "demonic pact", "pacto demoniaco" },
                            { "soul link", "vinculo animico", "enlace de alma" },
                            { "demonic knowledge", "conhecimento demoniaco", "conocimiento demoniaco" },
                            { "demonic sacrifice", "sacrificio demoniaco" },
                            { "demonic embrace", "abraco demoniaco", "abrazo demoniaco" },
                            { "unholy power", "poder profano" },
                            { "fel vitality", "vitalidade vil" },
                            { "demonic energies", "energias demoniacas" },
                            { "master summoner", "mestre evocador", "maestro invocador" },
                            { "demonic brand", "marca demoniaca" },
                            { "decimation", "dizimacao", "diezmar" },
                            { "master demonologist", "mestre demonologista", "maestro demonologo" },
                            { "fel domination", "dominacao vil", "dominacion vil" },
                            { "restraint", "contencao", "contencion" },
                            { "improved imp", "diabrete aprimorado", "diablillo mejorado" },
                            { "improved voidwalker", "emissario do caos aprimorado", "abisario mejorado" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 15,
                        keywords = {
                            { "improved corruption", "corrupcao aprimorada", "corrupcion mejorada" },
                            { "suppression", "supressao", "supresion" },
                            { "improved life tap", "conversao de vida aprimorada", "transfusion de vida mejorada" },
                            { "fel concentration", "concentracao vil", "concentracion vil" },
                            { "grim reach", "alcance sinistro", "alcance macabro" },
                            { "nightfall", "anoitecer", "ocaso" },
                            { "improved drains", "drenos aprimorados", "drenajes mejorados" },
                            { "drain soul", "drenar alma" },
                        },
                    },
                },
                avoidKeywords = {
                    { "wrack", "suplicio", "tormento" },
                    { "pandemic", "pandemia" },
                    { "conflagrate", "conflagrar" },
                    { "bane of havoc", "ruina da devastacao", "aterrar de estrago" },
                },
            },
            {
                id = "dps_destro",
                comboRole = "DPS",
                labelKey = "Fire & Shadow Burst DPS (Destruction)",
                descKey = "Big critical spells with Immolate, Incinerate, Conflagrate, and Bane of Havoc cleave.",
                icon = "Interface\\Icons\\Spell_Shadow_RainOfFire",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 34,
                treePlan = {
                    {
                        tab = 3,
                        budget = 34,
                        keywords = {
                            { "incinerate", "incinerar" },
                            { "bane of havoc", "ruina da devastacao", "aterrar de estrago" },
                            { "conflagrate", "conflagrar" },
                            { "shadow and flame", "sombra e chama", "sombra y llamas" },
                            { "ruin", "ruina" },
                            { "shadowburn", "queimadura sombria", "quemadura de las sombras" },
                            { "fire and brimstone", "fogo e enxofre", "fuego y azufre" },
                            { "agonizing flames", "chamas agonizantes", "llamas agonizantes" },
                            { "bane", "perdicao" },
                            { "aftermath", "consequencia", "secuelas" },
                            { "cataclysm", "cataclismo" },
                            { "emberstorm", "tempestade de brasas", "tormenta de brasas" },
                            { "devastation", "devastacao", "devastacion" },
                            { "intensity", "intensidade", "intensidad" },
                            { "immolate", "imolacao", "inmolar" },
                            { "molten skin", "pele derretida", "piel de magma" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 10,
                        keywords = {
                            { "suppression", "supressao", "supresion" },
                            { "improved life tap", "conversao de vida aprimorada", "transfusion de vida mejorada" },
                            { "improved drains", "drenos aprimorados", "drenajes mejorados" },
                            { "improved corruption", "corrupcao aprimorada", "corrupcion mejorada" },
                        },
                    },
                    {
                        tab = 2,
                        budget = 7,
                        keywords = {
                            { "unholy power", "poder profano" },
                            { "demonic energies", "energias demoniacas" },
                            { "demonic embrace", "abraco demoniaco", "abrazo demoniaco" },
                        },
                    },
                },
                avoidKeywords = {
                    { "wrack", "suplicio", "tormento" },
                    { "pandemic", "pandemia" },
                    { "siphon life", "sugar vida", "succionar vida" },
                    { "soul link", "vinculo animico", "enlace de alma" },
                    { "demonic pact", "pacto demoniaco" },
                },
            },
        },
    },
    DRUID = {
        classNameKey = "Druid",
        summaryKey = "Druid is the ultimate hybrid: talents specialize your Bear form for tanking (Feral), Cat form for fast melee damage (Feral), Moonkin magic for ranged DPS (Balance), or nature HoTs for healing (Restoration).",
        roles = {
            {
                id = "dps_cat",
                comboRole = "DPS",
                labelKey = "Cat Melee DPS & Leveling (Feral)",
                descKey = "Fast movement speed, zero-mana Cat form questing, Shifting Power energy sustain, and strong bleed damage.",
                icon = "Interface\\Icons\\Ability_Druid_CatForm",
                primaryTab = 2,
                secondaryTab = 3,
                primaryBudget = 34,
                treePlan = {
                    {
                        tab = 2,
                        budget = 34,
                        keywords = {
                            { "shifting power", "poder cambiante", "poder cambiador" },
                            { "leader of the pack", "lider da matilha", "lider de la manada" },
                            { "predatory discipline", "disciplina predatoria", "disciplina depredadora" },
                            { "rend and tear", "dilacerar e rasgar", "desgarrar y rasgar" },
                            { "blood frenzy", "frenesi sangrento", "frenesi sangriento" },
                            { "predatory strikes", "golpes predatorios", "golpes depredadores" },
                            { "sharpened claws", "garras afiadas", "garras afiladas" },
                            { "savage fury", "furia selvagem", "furia salvaje" },
                            { "shredding attacks", "ataques retalhadores", "ataques trituradores" },
                            { "feral swiftness", "feline swiftness", "rapidez feral", "celeridad feral" },
                            { "ferocity", "ferocidade", "ferocidad" },
                            { "furor", "furor" },
                            { "faerie fire", "fogo feerico", "fuego feerico" },
                            { "berserk", "frenesi", "rabia" },
                            { "heart of the wild", "coracao das selvas", "corazon de lo salvaje" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 10,
                        keywords = {
                            { "heart of the wild", "coracao das selvas", "corazon de lo salvaje" },
                            { "naturalist", "naturalista" },
                            { "furor", "furor" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 7,
                        keywords = {
                            { "genesis", "genese" },
                            { "nature's majesty", "majestade da natureza", "majestad de la naturaleza" },
                            { "overgrowth", "supercrescimento", "sobrecrecimiento" },
                        },
                    },
                },
                avoidKeywords = {
                    { "thick hide", "pele grossa", "pellejo grueso" },
                    { "primal tenacity", "tenacidade primeva", "tenacidad primigenia" },
                    { "protector of the pack", "protetor da matilha", "protector de la manada" },
                    { "primal bite", "mordida primeva", "mordedura primigenia" },
                    { "natural instinct", "instinto natural" },
                    { "feral instinct", "instinto feral" },
                    { "lacerate", "lacerar" },
                    { "swiftmend", "recomposicao rapida", "alivio presto" },
                    { "wild growth", "crescimento silvestre", "crecimiento salvaje" },
                    { "bloom", "florescer", "floracion" },
                    { "moonkin form", "forma de luniscante", "forma de lechucico" },
                },
            },
            {
                id = "tank_bear",
                comboRole = "TANK",
                labelKey = "Bear Tank (Feral)",
                descKey = "Massive health and armor in Bear form with strong Maul and Lacerate dungeon/raid threat.",
                icon = "Interface\\Icons\\Ability_Racial_BearForm",
                primaryTab = 2,
                secondaryTab = 3,
                primaryBudget = 41,
                treePlan = {
                    {
                        tab = 2,
                        budget = 41,
                        keywords = {
                            { "leader of the pack", "lider da matilha", "lider de la manada" },
                            { "protector of the pack", "protetor da matilha", "protector de la manada" },
                            { "primal bite", "mordida primeva", "mordedura primigenia" },
                            { "lacerate", "lacerar" },
                            { "natural reaction", "reacao natural", "reaccion natural" },
                            { "natural instinct", "instinto natural" },
                            { "feral charge", "investida feral", "carga feral" },
                            { "thick hide", "pele grossa", "pellejo grueso" },
                            { "feral instinct", "instinto feral" },
                            { "ferocity", "ferocidade", "ferocidad" },
                            { "furor", "furor" },
                            { "sharpened claws", "garras afiadas", "garras afiladas" },
                            { "predatory strikes", "golpes predatorios", "golpes depredadores" },
                            { "savage fury", "furia selvagem", "furia salvaje" },
                            { "rend and tear", "dilacerar e rasgar", "desgarrar y rasgar" },
                            { "brutal impact", "impacto brutal" },
                            { "feral swiftness", "feline swiftness", "rapidez feral", "celeridad feral" },
                            { "primal fury", "furia primeva", "furia primigenia" },
                            { "survival of the fittest", "sobrevivencia do mais apto", "supervivencia del mas fuerte" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 10,
                        keywords = {
                            { "heart of the wild", "coracao das selvas", "corazon de lo salvaje" },
                            { "naturalist", "naturalista" },
                        },
                    },
                },
                avoidKeywords = {
                    { "shredding attacks", "ataques retalhadores", "ataques trituradores" },
                    { "shifting power", "poder cambiante", "poder cambiador" },
                    { "swiftmend", "recomposicao rapida", "alivio presto" },
                    { "wild growth", "crescimento silvestre", "crecimiento salvaje" },
                    { "bloom", "florescer", "floracion" },
                    { "moonkin form", "forma de luniscante", "forma de lechucico" },
                },
            },
            {
                id = "dps_balance",
                comboRole = "DPS",
                labelKey = "Ranged Caster DPS (Balance)",
                descKey = "Lunar and Solar spellcasting powered by Moonfire, Insect Swarm, Eclipse charges, and Starfire.",
                icon = "Interface\\Icons\\Spell_Nature_StarFall",
                primaryTab = 1,
                secondaryTab = 3,
                primaryBudget = 38,
                treePlan = {
                    {
                        tab = 1,
                        budget = 38,
                        keywords = {
                            { "moonkin form", "forma de luniscante", "forma de lechucico" },
                            { "eclipse", "eclipse" },
                            { "dreamstate", "estado onirico", "estado de sueno" },
                            { "nature's grace", "graca da natureza", "gracia de la naturaleza" },
                            { "vengeance", "vinganca", "venganza" },
                            { "insect swarm", "enxame de insetos", "enjambre de insectos" },
                            { "starlight wrath", "ira da luz estelar", "colera de la luz estelar" },
                            { "genesis", "genese" },
                            { "moonglow", "brilho lunar", "resplandor lunar" },
                            { "moon and stars", "lua e estrelas", "luna y estrellas" },
                            { "nature's majesty", "majestade da natureza", "majestad de la naturaleza" },
                            { "nature's reach", "alcance da natureza", "alcance de la naturaleza" },
                            { "improved starfire", "fogo estelar aprimorado", "fuego estelar mejorado" },
                            { "moonfury", "furia lunar" },
                            { "improved wrath", "ira aprimorada", "colera mejorada" },
                            { "improved moonfire", "fogo lunar aprimorado", "fuego lunar mejorado" },
                            { "overgrowth", "supercrescimento", "sobrecrecimiento" },
                            { "nature's splendor", "esplendor da natureza", "esplendor de la naturaleza" },
                        },
                    },
                    {
                        tab = 3,
                        budget = 13,
                        keywords = {
                            { "heart of the wild", "coracao das selvas", "corazon de lo salvaje" },
                            { "naturalist", "naturalista" },
                            { "nature's focus", "foco da natureza", "enfoque de la naturaleza" },
                            { "reflection", "reflexao", "reflexion" },
                        },
                    },
                },
                avoidKeywords = {
                    { "ferocity", "ferocidade", "ferocidad" },
                    { "thick hide", "pele grossa", "pellejo grueso" },
                    { "feral swiftness", "rapidez feral", "celeridad feral" },
                    { "shredding attacks", "ataques retalhadores", "ataques trituradores" },
                    { "shifting power", "poder cambiante", "poder cambiador" },
                    { "primal bite", "mordida primeva", "mordedura primigenia" },
                    { "leader of the pack", "lider da matilha", "lider de la manada" },
                    { "swiftmend", "recomposicao rapida", "alivio presto" },
                    { "wild growth", "crescimento silvestre", "crecimiento salvaje" },
                },
            },
            {
                id = "healer_resto",
                comboRole = "HEALER",
                labelKey = "Healer (Restoration)",
                descKey = "Proactive Heal-over-Time coverage with Rejuvenation, Wild Growth, and instant Swiftmend saves.",
                icon = "Interface\\Icons\\Spell_Nature_HealingTouch",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 40,
                treePlan = {
                    {
                        tab = 3,
                        budget = 40,
                        keywords = {
                            { "wild growth", "crescimento silvestre", "crecimiento salvaje" },
                            { "swiftmend", "recomposicao rapida", "alivio presto" },
                            { "bloom", "florescer", "floracion" },
                            { "nature's swiftness", "rapidez da natureza", "presteza de la naturaleza" },
                            { "gift of nature", "dom da natureza", "don de la naturaleza" },
                            { "improved rejuvenation", "rejuvenescer aprimorado", "rejuvenecimiento mejorado" },
                            { "tranquil spirit", "espirito tranquilo", "espiritu tranquilo" },
                            { "reflection", "reflexao", "reflexion" },
                            { "naturalist", "naturalista" },
                            { "nature's focus", "foco da natureza", "enfoque de la naturaleza" },
                            { "improved healing touch", "toque de cura aprimorado", "toque de sanacion mejorado" },
                            { "subtlety", "sutileza" },
                            { "improved mark of the wild", "marca do indomado aprimorada", "marca de lo salvaje mejorada" },
                            { "heart of the wild", "coracao das selvas", "corazon de lo salvaje" },
                            { "living spirit", "espirito vivo", "espiritu vivo" },
                            { "improved regrowth", "recrescimento aprimorado", "recrecimiento mejorado" },
                            { "natural shapeshifter", "transmorfo natural", "cambiaformas natural" },
                            { "improved tranquility", "tranquilidade aprimorada", "tranquilidad mejorada" },
                        },
                    },
                    {
                        tab = 1,
                        budget = 11,
                        keywords = {
                            { "nature's splendor", "esplendor da natureza", "esplendor de la naturaleza" },
                            { "genesis", "genese" },
                            { "moonglow", "brilho lunar", "resplandor lunar" },
                            { "nature's majesty", "majestade da natureza", "majestad de la naturaleza" },
                        },
                    },
                },
                avoidKeywords = {
                    { "ferocity", "ferocidade", "ferocidad" },
                    { "thick hide", "pele grossa", "pellejo grueso" },
                    { "feral swiftness", "rapidez feral", "celeridad feral" },
                    { "shredding attacks", "ataques retalhadores", "ataques trituradores" },
                    { "shifting power", "poder cambiante", "poder cambiador" },
                    { "primal bite", "mordida primeva", "mordedura primigenia" },
                    { "protector of the pack", "protetor da matilha", "protector de la manada" },
                    { "leader of the pack", "lider da matilha", "lider de la manada" },
                    { "moonkin form", "forma de luniscante", "forma de lechucico" },
                    { "eclipse", "eclipse" },
                    { "furor", "furor" },
                },
            },
        },
    },
}

local CLASS_ORDER = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

function TalentGuide:IsEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    local s = GetSettings()
    return (not s) or (s.talentGuideEnabled ~= false)
end

function TalentGuide:IsAutoLevel10Enabled()
    local s = GetSettings()
    if s and s.tutorialDismissAll == true then
        return false
    end
    return self:IsEnabled() and ((not s) or (s.talentGuideAutoLevel10 ~= false))
end

function TalentGuide:IsGlowEnabled()
    local s = GetSettings()
    return self:IsEnabled() and ((not s) or (s.talentGuideShowGlow ~= false))
end

function TalentGuide:IsChromieAvailable()
    local Theme = ns.Theme
    if not Theme or type(Theme.ShowNpcGuide) ~= "function" then
        return false
    end
    if Theme.IsChromieAddonEnabled and not Theme:IsChromieAddonEnabled() then
        return false
    end
    return true
end

function TalentGuide:GetPlayerLevel()
    if not UnitLevel then return 1 end
    return Safe.Number(Safe.Call(UnitLevel, "player")) or 1
end

function TalentGuide:GetPlayerClass()
    if not UnitClass then return nil, nil end
    local ok, loc, eng = pcall(UnitClass, "player")
    if not ok then return nil, nil end
    return Safe.String(eng), Safe.String(loc)
end

function TalentGuide:GetClassProfile(classFile)
    local cf = classFile
    if not cf then
        cf = self:GetPlayerClass()
    end
    return (cf and CLASS_PROFILES[cf]) or nil
end

function TalentGuide:GetAllClassSummaries()
    local out = {}
    for _, cf in ipairs(CLASS_ORDER) do
        local p = CLASS_PROFILES[cf]
        if p then
            out[#out + 1] = {
                classFile = cf,
                classNameKey = p.classNameKey,
                summaryKey = p.summaryKey,
                roles = p.roles,
            }
        end
    end
    return out
end

function TalentGuide:GetSelectedRoleId()
    local cdb = GetCharDB()
    return Safe.String(cdb.talentGuideRole)
end

function TalentGuide:GetSelectedRole()
    local prof = self:GetClassProfile()
    if not prof or type(prof.roles) ~= "table" then return nil end
    local rid = self:GetSelectedRoleId()
    if not rid or rid == "" then return nil end
    for _, r in ipairs(prof.roles) do
        if r.id == rid then
            return r
        end
    end
    return nil
end

function TalentGuide:GetPreferredComboRole()
    local r = self:GetSelectedRole()
    return r and r.comboRole or nil
end

function TalentGuide:InvalidateTraits()
    self._traitDirty = true
    self._traitSnap = nil
end

function TalentGuide:InvalidateCache()
    self._recDirty = true
    self._recCache = nil
    self._traitDirty = true
    self._traitSnap = nil
end

function TalentGuide:SetSelectedRole(roleId)
    local cdb = GetCharDB()
    if type(roleId) == "string" and roleId ~= "" then
        cdb.talentGuideRole = roleId
        cdb.talentGuideIntroShown = true
    else
        cdb.talentGuideRole = nil
    end
    self:InvalidateCache()
    ns:Emit("TALENT_GUIDE_UPDATED")
    ns:Emit("SKILL_COMBO_UPDATED")
end

function TalentGuide:MarkIntroShown()
    local cdb = GetCharDB()
    cdb.talentGuideIntroShown = true
    if ns.SetAccountTutorialShown then
        ns:SetAccountTutorialShown("talentGuideIntroAck", true)
    else
        local s = GetSettings()
        if s then
            s.talentGuideIntroAck = true
        end
    end
end

function TalentGuide:HasIntroBeenShown()
    local cdb = GetCharDB()
    if cdb.talentGuideIntroShown == true then
        return true
    end
    if ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("talentGuideIntroAck") then
        return true
    end
    return false
end

local function IsSafeFrameObj(obj)
    if type(obj) ~= "table" then
        return false
    end
    if type(obj.IsForbidden) == "function" then
        local okF, forb = pcall(obj.IsForbidden, obj)
        if not okF or forb then
            return false
        end
    end
    return true
end

local function SafeIsFrameShown(obj)
    if not IsSafeFrameObj(obj) or type(obj.IsShown) ~= "function" then
        return false
    end
    local ok, shown = pcall(obj.IsShown, obj)
    return ok and Safe.Value(shown) == true or false
end

local function SafeCallBooleanMethod(obj, methodName)
    if not IsSafeFrameObj(obj) or type(obj[methodName]) ~= "function" then
        return false
    end
    local ok, res = pcall(obj[methodName], obj)
    return ok and Safe.Value(res) == true or false
end

local function ResolveOfficialTalentConfigID()
    local activeSpecGroup
    if type(C_SpecializationInfo) == "table" and type(C_SpecializationInfo.GetActiveSpecGroup) == "function" then
        activeSpecGroup = Safe.Number(Safe.Call(C_SpecializationInfo.GetActiveSpecGroup))
    end

    local candidates = {
        _G.PlayerSpellsFrame and _G.PlayerSpellsFrame.TalentsFrame or nil,
        _G.ClassTalentFrame and _G.ClassTalentFrame.TalentsTab or nil,
    }
    for _, tf in ipairs(candidates) do
        if SafeIsFrameShown(tf) and not SafeCallBooleanMethod(tf, "IsInspecting") then
            if type(tf.GetConfigID) == "function" then
                local okCfg, cfgID = pcall(tf.GetConfigID, tf)
                local numCfg = okCfg and Safe.Number(cfgID) or nil
                if numCfg and numCfg > 0 then
                    return numCfg, activeSpecGroup
                end
            end
        end
    end

    if type(C_ClassTalents) == "table" and type(C_ClassTalents.GetActiveConfigID) == "function" then
        local numCfg = Safe.Number(Safe.Call(C_ClassTalents.GetActiveConfigID))
        if numCfg and numCfg > 0 then
            return numCfg, activeSpecGroup
        end
    end

    if activeSpecGroup and type(C_SpecializationInfo) == "table" and type(C_SpecializationInfo.GetCombatConfigIDForSpecGroup) == "function" then
        local numCfg = Safe.Number(Safe.Call(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, activeSpecGroup))
        if numCfg and numCfg > 0 then
            return numCfg, activeSpecGroup
        end
    end

    return nil, activeSpecGroup
end

local function ResolveSpellDisplayFromID(spellID)
    if not spellID or spellID <= 0 or type(C_Spell) ~= "table" then
        return nil, nil
    end
    local name, icon
    if type(C_Spell.GetSpellName) == "function" then
        local okN, sName = pcall(C_Spell.GetSpellName, spellID)
        if okN then
            name = Safe.String(sName)
        end
    end
    if type(C_Spell.GetSpellTexture) == "function" then
        local okT, sTex = pcall(C_Spell.GetSpellTexture, spellID)
        if okT then
            icon = Safe.Value(sTex)
        end
    end
    return name, icon
end

local function ResolveNodeDisplay(T, configID, info)
    if type(T.GetEntryInfo) ~= "function" or type(T.GetDefinitionInfo) ~= "function" then
        return nil, nil, nil, {}
    end
    local candidateEntries = {}
    local seenEntry = {}
    local activeEntryID = type(info.activeEntry) == "table" and Safe.Number(info.activeEntry.entryID) or nil
    if activeEntryID and activeEntryID > 0 then
        candidateEntries[#candidateEntries + 1] = activeEntryID
        seenEntry[activeEntryID] = true
    end
    if type(info.entryIDs) == "table" then
        for _, eid in ipairs(info.entryIDs) do
            local nid = Safe.Number(eid)
            if nid and nid > 0 and not seenEntry[nid] then
                candidateEntries[#candidateEntries + 1] = nid
                seenEntry[nid] = true
            end
        end
    end

    local primaryName, primaryIcon, primarySpellID
    local allNormNames = {}
    local seenNorm = {}
    for _, entryID in ipairs(candidateEntries) do
        local okE, entry = pcall(T.GetEntryInfo, configID, entryID)
        local defID = (okE and type(entry) == "table") and Safe.Number(entry.definitionID) or nil
        if defID and defID > 0 then
            local okD, def = pcall(T.GetDefinitionInfo, defID)
            if okD and type(def) == "table" then
                local spellID = Safe.Number(def.overriddenSpellID) or Safe.Number(def.spellID)
                local ovName = Safe.String(def.overrideName)
                local ovIcon = Safe.Value(def.overrideIcon)
                local spName, spIcon = ResolveSpellDisplayFromID(spellID)
                local nm = (ovName and ovName ~= "") and ovName or spName
                local ic = ovIcon or spIcon
                if (not primaryName or primaryName == "") and nm and nm ~= "" then
                    primaryName = nm
                end
                if (not primaryIcon) and ic then
                    primaryIcon = ic
                end
                if (not primarySpellID) and spellID then
                    primarySpellID = spellID
                end
                if nm and nm ~= "" then
                    local norm = NormalizeText(nm)
                    if norm ~= "" and not seenNorm[norm] then
                        seenNorm[norm] = true
                        allNormNames[#allNormNames + 1] = norm
                    end
                end
                if spName and spName ~= "" then
                    local normS = NormalizeText(spName)
                    if normS ~= "" and not seenNorm[normS] then
                        seenNorm[normS] = true
                        allNormNames[#allNormNames + 1] = normS
                    end
                end
            end
        end
    end

    return primaryName, primaryIcon, primarySpellID, allNormNames
end

local function ReadTraitConditions(T, configID, info, groupSpent)
    local hasCondAPI = (type(T.GetConditionInfo) == "function")
    if type(info.conditionIDs) ~= "table" or #info.conditionIDs == 0 then
        return true, false
    end
    local hasAnyChecked = false
    for _, cid in ipairs(info.conditionIDs) do
        local condID = Safe.Number(cid)
        if condID and condID > 0 and hasCondAPI then
            local okC, cond = pcall(T.GetConditionInfo, configID, condID)
            if okC and type(cond) == "table" then
                hasAnyChecked = true
                local isMet = Safe.Value(cond.isMet)
                if isMet == false then
                    return false, true
                elseif isMet == nil then
                    local req = Safe.Number(cond.spentAmountRequired)
                    if req and groupSpent and groupSpent < req then
                        return false, true
                    end
                end
            end
        end
    end
    return true, hasAnyChecked
end

local function ComputeAxisGrid(nodes, key)
    local vals, seen = {}, {}
    for _, item in ipairs(nodes) do
        local v = item[key]
        if v and not seen[v] then
            seen[v] = true
            vals[#vals + 1] = v
        end
    end
    if #vals == 0 then
        return 0, 1
    end
    table.sort(vals)
    local step = nil
    for i = 2, #vals do
        local gap = vals[i] - vals[i - 1]
        if gap > 0.5 and (not step or gap < step) then
            step = gap
        end
    end
    return vals[1] or 0, step or 1
end

local function ReadTreeCurrencyTotals(T, configID, treeID, excludeStaged)
    if type(T.GetTreeCurrencyInfo) ~= "function" then
        return nil, nil
    end
    local ok, list = pcall(T.GetTreeCurrencyInfo, configID, treeID, excludeStaged and true or false)
    if not ok or type(list) ~= "table" or #list == 0 then
        return nil, nil
    end
    local qtySum, spentSum = 0, 0
    for _, entry in ipairs(list) do
        if type(entry) == "table" then
            qtySum = qtySum + (Safe.Number(entry.quantity) or 0)
            spentSum = spentSum + (Safe.Number(entry.spent) or 0)
        end
    end
    return qtySum, spentSum
end

local function BuildTraitSnapshot(self)
    if (not self._traitDirty) and self._traitSnap ~= nil then
        if self._traitSnap == false then
            return nil
        end
        return self._traitSnap
    end

    local T = _G.C_Traits
    if type(T) ~= "table" or type(T.GetConfigInfo) ~= "function" or type(T.GetTreeNodes) ~= "function"
        or type(T.GetNodeInfo) ~= "function" or type(T.GetGroupDisplayInfoByTreeID) ~= "function" then
        self._traitDirty = false
        self._traitSnap = false
        return nil
    end

    local configID, activeSpecGroup = ResolveOfficialTalentConfigID()
    if not configID or configID <= 0 then
        -- Keep _traitDirty = true so login races recover as soon as traits initialize.
        return nil
    end

    local okCfg, cfg = pcall(T.GetConfigInfo, configID)
    local treeID = (okCfg and type(cfg) == "table" and type(cfg.treeIDs) == "table") and Safe.Number(cfg.treeIDs[1]) or nil
    if not treeID or treeID <= 0 then
        return nil
    end

    local okDisp, displays = pcall(T.GetGroupDisplayInfoByTreeID, treeID)
    if not okDisp or type(displays) ~= "table" or #displays == 0 then
        return nil
    end

    local groups = {}
    for i, d in ipairs(displays) do
        if type(d) == "table" then
            local gid = Safe.Number(d.groupID)
            if gid and gid > 0 then
                local gName = Safe.String(d.displayName)
                groups[#groups + 1] = {
                    tab = i,
                    groupID = gid,
                    order = Safe.Number(d.orderIndex) or i,
                    name = (gName and gName ~= "") and gName or nil,
                    icon = Safe.Value(d.icon),
                    pointsSpent = 0,
                    committedSpent = 0,
                    nodes = {},
                    talents = {},
                }
            end
        end
    end
    if #groups == 0 then
        return nil
    end

    table.sort(groups, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        return a.groupID < b.groupID
    end)

    local groupIdxById = {}
    local groupIDs = {}
    for idx, g in ipairs(groups) do
        g.tab = idx
        if not g.name then
            g.name = L["Tree %d"]:format(idx)
        end
        groupIdxById[g.groupID] = idx
        groupIDs[#groupIDs + 1] = g.groupID
    end

    local groupCurSpent = {}
    if type(T.GetGroupCurrencyInfo) == "function" and #groupIDs > 0 then
        local okGC, gCurList = pcall(T.GetGroupCurrencyInfo, configID, groupIDs)
        if okGC and type(gCurList) == "table" then
            for _, ci in ipairs(gCurList) do
                if type(ci) == "table" and ci.traitNodeGroupID and type(ci.currencyInfos) == "table" then
                    local c1 = ci.currencyInfos[1]
                    local gid = Safe.Number(ci.traitNodeGroupID)
                    if gid and type(c1) == "table" then
                        groupCurSpent[gid] = Safe.Number(c1.spent) or 0
                    end
                end
            end
        end
    end

    local okNodes, nodeIDs = pcall(T.GetTreeNodes, treeID)
    if not okNodes or type(nodeIDs) ~= "table" then
        return nil
    end

    local stagedFlag = false
    if type(T.ConfigHasStagedChanges) == "function" then
        local okS, hasStaged = pcall(T.ConfigHasStagedChanges, configID)
        stagedFlag = (okS and Safe.Value(hasStaged) == true) or false
    end

    local liveUnspent, liveCurSpent = ReadTreeCurrencyTotals(T, configID, treeID, false)
    local committedUnspent, committedCurSpent = ReadTreeCurrencyTotals(T, configID, treeID, true)

    local nodeInfoByID = {}
    local groupSpentNodes = {}
    local groupCommittedNodes = {}
    local anyStagedNodeDiff = false
    local anyCanPurchaseTrue = false

    for _, rawNodeID in ipairs(nodeIDs) do
        local nodeID = Safe.Number(rawNodeID)
        if nodeID and nodeID > 0 then
            local okI, info = pcall(T.GetNodeInfo, configID, nodeID)
            if okI and type(info) == "table" and Safe.Value(info.isVisible) ~= false then
                local px = Safe.Number(info.posX)
                local py = Safe.Number(info.posY)
                if px and py then
                    local targetIdx
                    if type(info.groupIDs) == "table" then
                        for _, rawGid in ipairs(info.groupIDs) do
                            local gid = Safe.Number(rawGid)
                            if gid and groupIdxById[gid] then
                                targetIdx = groupIdxById[gid]
                                break
                            end
                        end
                    end
                    local rawMaxRanks = Safe.Number(info.maxRanks)
                    if targetIdx and (rawMaxRanks == nil or rawMaxRanks > 0) then
                        local committedRank = Safe.Number(info.ranksPurchased)
                        if committedRank == nil then
                            committedRank = Safe.Number(info.activeRank) or 0
                        end
                        local currentRank = Safe.Number(info.currentRank)
                        if currentRank == nil then
                            currentRank = committedRank
                        end
                        if currentRank ~= committedRank then
                            anyStagedNodeDiff = true
                        end
                        local canPurchase = Safe.Value(info.canPurchaseRank)
                        if canPurchase == true then
                            anyCanPurchaseTrue = true
                        end
                        local item = {
                            nodeID = nodeID,
                            info = info,
                            posX = px,
                            posY = py,
                            rank = math.max(0, currentRank),
                            committedRank = math.max(0, committedRank),
                            maxRank = math.max(1, rawMaxRanks or 1),
                            canPurchase = canPurchase,
                            meetsEdge = (Safe.Value(info.meetsEdgeRequirements) ~= false),
                        }
                        nodeInfoByID[nodeID] = item
                        local grpNodes = groups[targetIdx].nodes
                        grpNodes[#grpNodes + 1] = item
                        groupSpentNodes[targetIdx] = (groupSpentNodes[targetIdx] or 0) + item.rank
                        groupCommittedNodes[targetIdx] = (groupCommittedNodes[targetIdx] or 0) + item.committedRank
                    end
                end
            end
        end
    end

    local hasPendingChanges = stagedFlag or anyStagedNodeDiff
    if liveUnspent ~= nil and committedUnspent ~= nil and liveUnspent ~= committedUnspent then
        hasPendingChanges = true
    end

    local totalSpent, committedSpent = 0, 0
    for idx, g in ipairs(groups) do
        local nodeSpent = groupSpentNodes[idx] or 0
        local nodeComm = groupCommittedNodes[idx] or 0
        local curSpent = groupCurSpent[g.groupID]
        if hasPendingChanges then
            g.pointsSpent = nodeSpent
        elseif curSpent and curSpent > 0 and nodeSpent == 0 then
            g.pointsSpent = curSpent
        else
            g.pointsSpent = nodeSpent
        end
        g.committedSpent = (curSpent and curSpent > 0 and not hasPendingChanges) and curSpent or nodeComm
        totalSpent = totalSpent + g.pointsSpent
        committedSpent = committedSpent + g.committedSpent
    end

    local unspent = liveUnspent
    if unspent == nil then
        unspent = committedUnspent
    end
    if unspent == nil then
        if type(UnitCharacterPoints) == "function" then
            unspent = Safe.Number(Safe.Call(UnitCharacterPoints, "player")) or 0
        else
            unspent = 0
        end
    end
    if committedUnspent == nil then
        committedUnspent = unspent
    end
    local stagedDelta = totalSpent - committedSpent
    if hasPendingChanges and stagedDelta ~= 0 and unspent == committedUnspent and (committedUnspent > 0 or stagedDelta < 0) then
        unspent = math.max(0, committedUnspent - stagedDelta)
    end
    unspent = math.max(0, unspent)
    committedUnspent = math.max(0, committedUnspent)

    local prereqParentsByNode = {}
    local visualEdgeType = (_G.Enum and _G.Enum.TraitEdgeType and _G.Enum.TraitEdgeType.VisualOnly) or nil
    for srcNodeID, item in pairs(nodeInfoByID) do
        local edges = item.info.visibleEdges
        if type(edges) == "table" then
            for _, edge in ipairs(edges) do
                if type(edge) == "table" then
                    local dstID = Safe.Number(edge.targetNode)
                    local eType = Safe.Value(edge.type)
                    local isVisualOnly = (visualEdgeType ~= nil and eType == visualEdgeType)
                    if dstID and dstID ~= srcNodeID and nodeInfoByID[dstID] and not isVisualOnly then
                        local parents = prereqParentsByNode[dstID]
                        if not parents then
                            parents = {}
                            prereqParentsByNode[dstID] = parents
                        end
                        parents[#parents + 1] = srcNodeID
                    end
                end
            end
        end
    end

    for idx, g in ipairs(groups) do
        local minX, stepX = ComputeAxisGrid(g.nodes, "posX")
        local minY, stepY = ComputeAxisGrid(g.nodes, "posY")
        table.sort(g.nodes, function(a, b)
            if math.abs(a.posY - b.posY) > 0.5 then
                return a.posY < b.posY
            end
            if math.abs(a.posX - b.posX) > 0.5 then
                return a.posX < b.posX
            end
            return a.nodeID < b.nodeID
        end)

        local talents = g.talents
        for orderNum, item in ipairs(g.nodes) do
            local tier = math.max(1, math.floor((item.posY - minY) / stepY + 0.5) + 1)
            local col = math.max(1, math.floor((item.posX - minX) / stepX + 0.5) + 1)
            local nm, icon, spellID, allNormNames = ResolveNodeDisplay(T, configID, item.info)
            local condsMet, hasCondChecked = ReadTraitConditions(T, configID, item.info, g.pointsSpent)
            local tierReq = math.max(0, (tier - 1) * 5)
            local reqOk = item.meetsEdge and condsMet
            if not hasCondChecked then
                reqOk = reqOk and (g.pointsSpent >= tierReq)
            end

            local learnable
            if item.rank >= item.maxRank then
                learnable = false
            elseif unspent > 0 and anyCanPurchaseTrue then
                learnable = (item.canPurchase == true)
            elseif unspent > 0 and item.canPurchase ~= nil and not hasPendingChanges then
                learnable = (item.canPurchase == true) and reqOk
            else
                -- When unspent == 0, C_Traits sets canPurchaseRank = false across all nodes; fall back to rank + edge + tier gate.
                learnable = reqOk
            end

            if nm and nm ~= "" then
                if not g.icon and icon and tier == 1 and orderNum == 1 then
                    g.icon = icon
                end
                talents[#talents + 1] = {
                    tab = idx,
                    groupID = g.groupID,
                    index = orderNum,
                    nodeID = item.nodeID,
                    name = nm,
                    normName = NormalizeText(nm),
                    allNormNames = allNormNames,
                    icon = icon,
                    spellID = spellID,
                    tier = tier,
                    column = col,
                    coordKey = tostring(tier) .. ":" .. tostring(col),
                    rank = item.rank,
                    committedRank = item.committedRank,
                    maxRank = item.maxRank,
                    isExceptional = (item.maxRank == 1),
                    _meetsEdge = item.meetsEdge,
                    _condsMet = condsMet,
                    prereqNodeIDs = prereqParentsByNode[item.nodeID],
                    learnable = learnable,
                }
            end
        end
    end

    if committedCurSpent and committedCurSpent > 0 and committedSpent == 0 then
        committedSpent = committedCurSpent
    end
    if liveCurSpent and liveCurSpent > 0 and totalSpent == 0 then
        totalSpent = liveCurSpent
    end

    local snap = {
        isTraitSystem = true,
        configID = configID,
        treeID = treeID,
        activeSpecGroup = activeSpecGroup,
        groups = groups,
        unspent = unspent,
        committedUnspent = committedUnspent,
        totalSpent = totalSpent,
        committedSpent = committedSpent,
        hasPendingChanges = hasPendingChanges,
        prereqParentsByNode = prereqParentsByNode,
    }
    self._traitDirty = false
    self._traitSnap = snap
    return snap
end

function TalentGuide:GetPointSummary()
    local snap = BuildTraitSnapshot(self)
    if snap then
        return {
            isTraitSystem = true,
            unspent = snap.unspent or 0,
            committedUnspent = snap.committedUnspent or 0,
            hasPendingChanges = snap.hasPendingChanges == true,
            totalSpent = snap.totalSpent or 0,
            committedSpent = snap.committedSpent or 0,
            activeSpecGroup = snap.activeSpecGroup,
        }
    end
    local _, legacySpent = self:GetAllLiveTrees()
    local legacyUnspent = self:GetUnspentPoints()
    return {
        isTraitSystem = false,
        unspent = legacyUnspent,
        committedUnspent = legacyUnspent,
        hasPendingChanges = false,
        totalSpent = legacySpent or 0,
        committedSpent = legacySpent or 0,
        activeSpecGroup = nil,
    }
end

function TalentGuide:GetUnspentPoints()
    local snap = BuildTraitSnapshot(self)
    if snap then
        return math.max(0, snap.unspent or 0)
    end
    if type(GetUnspentTalentPoints) == "function" then
        local ok, pts = pcall(GetUnspentTalentPoints)
        local n = ok and Safe.Number(pts) or nil
        if n ~= nil then
            return math.max(0, n)
        end
    end
    if type(UnitCharacterPoints) == "function" then
        local ok, pts = pcall(UnitCharacterPoints, "player")
        local n = ok and Safe.Number(pts) or nil
        if n ~= nil then
            return math.max(0, n)
        end
    end
    return 0
end

function TalentGuide:GetTalentKeybind()
    local rawKey
    if type(GetBindingKey) == "function" then
        local ok, k1 = pcall(GetBindingKey, "TOGGLETALENTS")
        if ok then
            rawKey = Safe.String(k1)
        end
    end
    if rawKey and rawKey ~= "" then
        if type(GetBindingText) == "function" then
            local okT, txt = pcall(GetBindingText, rawKey, "KEY_")
            local clean = okT and Safe.String(txt) or nil
            if clean and clean ~= "" then
                return clean
            end
        end
        return rawKey
    end
    return "N"
end

function TalentGuide:GetLiveTreeInfo(tabIdx)
    local snap = BuildTraitSnapshot(self)
    if snap and snap.groups and snap.groups[tabIdx] then
        local g = snap.groups[tabIdx]
        return {
            tab = g.tab,
            groupID = g.groupID,
            name = g.name,
            icon = g.icon,
            pointsSpent = g.pointsSpent or 0,
            committedSpent = g.committedSpent or 0,
        }
    end
    if type(GetTalentTabInfo) ~= "function" then
        return nil
    end
    local ok, a, b, c, d, e = pcall(GetTalentTabInfo, tabIdx)
    if not ok then
        return nil
    end
    local name, icon, spent
    local numA = Safe.Number(a)
    if numA ~= nil then
        -- Extended signature: (id, name, description, iconTexture, pointsSpent)
        name = Safe.String(b)
        icon = Safe.Value(d)
        spent = Safe.Number(e) or 0
    else
        -- Classic / Forever 16001 signature: (name, iconTexture, pointsSpent, fileName)
        name = Safe.String(a)
        icon = Safe.Value(b)
        spent = Safe.Number(c) or 0
    end
    return {
        tab = tabIdx,
        name = (name and name ~= "") and name or (L["Tree %d"]:format(tabIdx)),
        icon = icon,
        pointsSpent = spent or 0,
    }
end

function TalentGuide:GetAllLiveTrees()
    local snap = BuildTraitSnapshot(self)
    if snap and snap.groups then
        local out = {}
        local totalSpent = 0
        for idx, g in ipairs(snap.groups) do
            out[idx] = {
                tab = g.tab,
                groupID = g.groupID,
                name = g.name,
                icon = g.icon,
                pointsSpent = g.pointsSpent or 0,
                committedSpent = g.committedSpent or 0,
            }
            totalSpent = totalSpent + (g.pointsSpent or 0)
        end
        return out, totalSpent
    end
    local out = {}
    local numTabs = 3
    if type(GetNumTalentTabs) == "function" then
        local n = Safe.Number(Safe.Call(GetNumTalentTabs))
        if n and n > 0 then
            numTabs = n
        end
    end
    local totalSpent = 0
    for t = 1, numTabs do
        local info = self:GetLiveTreeInfo(t)
        if info then
            out[t] = info
            totalSpent = totalSpent + (info.pointsSpent or 0)
        end
    end
    return out, totalSpent
end

local function ReadTalentPrereqs(tabIdx, talIdx)
    if type(GetTalentPrereqs) ~= "function" then
        return true, nil
    end
    local ok, p1, p2, p3, p4, p5, p6, p7, p8, p9 = pcall(GetTalentPrereqs, tabIdx, talIdx)
    if not ok then
        return true, nil
    end
    local raw = { p1, p2, p3, p4, p5, p6, p7, p8, p9 }
    local allMet = true
    local unmetCoords = nil
    local i = 1
    while raw[i] ~= nil do
        local pTier = Safe.Number(raw[i])
        local pCol = Safe.Number(raw[i + 1])
        local isMet = Safe.Value(raw[i + 2])
        if pTier and pCol and not (isMet == true or isMet == 1) then
            allMet = false
            unmetCoords = unmetCoords or {}
            unmetCoords[#unmetCoords + 1] = tostring(pTier) .. ":" .. tostring(pCol)
        end
        i = i + 3
    end
    return allMet, unmetCoords
end

function TalentGuide:GetLiveTalents(tabIdx)
    local snap = BuildTraitSnapshot(self)
    if snap and snap.groups and snap.groups[tabIdx] then
        local g = snap.groups[tabIdx]
        return g.talents or {}, g.pointsSpent or 0
    end

    local out = {}
    if type(GetNumTalents) ~= "function" or type(GetTalentInfo) ~= "function" then
        return out, 0
    end
    local treeInfo = self:GetLiveTreeInfo(tabIdx)
    local tabPts = (treeInfo and treeInfo.pointsSpent) or 0
    local numT = Safe.Number(Safe.Call(GetNumTalents, tabIdx)) or 0
    local anyTruthyAvail = false
    for idx = 1, numT do
        local ok, tName, tIcon, tier, col, rank, maxRank, isExceptional, available = pcall(GetTalentInfo, tabIdx, idx)
        if ok then
            local nm = Safe.String(tName)
            local r = Safe.Number(rank) or 0
            local mx = Safe.Number(maxRank) or 1
            local tr = Safe.Number(tier) or 1
            local cl = Safe.Number(col) or 1
            local availVal = Safe.Value(available)
            if availVal == true or availVal == 1 then
                anyTruthyAvail = true
            end
            local prereqsMet, unmetCoords = ReadTalentPrereqs(tabIdx, idx)
            if nm and nm ~= "" then
                out[#out + 1] = {
                    tab = tabIdx,
                    index = idx,
                    name = nm,
                    normName = NormalizeText(nm),
                    icon = Safe.Value(tIcon),
                    tier = tr,
                    column = cl,
                    coordKey = tostring(tr) .. ":" .. tostring(cl),
                    rank = r,
                    maxRank = mx,
                    isExceptional = (Safe.Value(isExceptional) == true),
                    _availVal = availVal,
                    _prereqsMet = prereqsMet,
                    unmetCoords = unmetCoords,
                    learnable = false,
                }
            end
        end
    end
    for _, tal in ipairs(out) do
        local tierReq = math.max(0, ((tal.tier or 1) - 1) * 5)
        if anyTruthyAvail then
            -- Trust WoW Forever's live meetsPrereq flag so custom milestone tiers stay exact.
            local availOk = (tal._availVal == true or tal._availVal == 1)
            tal.learnable = (tal.rank < tal.maxRank) and (tal._prereqsMet ~= false) and availOk
        else
            tal.learnable = (tal.rank < tal.maxRank) and (tabPts >= tierReq) and (tal._prereqsMet ~= false) and (tal._availVal ~= false)
        end
    end
    return out, tabPts
end

local function TalentExactMatch(tal, kw)
    if not kw or kw == "" then
        return false
    end
    if tal.allNormNames and #tal.allNormNames > 0 then
        for _, nm in ipairs(tal.allNormNames) do
            if nm == kw then
                return true
            end
        end
        return false
    end
    return tal.normName == kw
end

local function TalentWordMatch(tal, kw)
    if not kw or #kw < 6 then
        return false
    end
    local paddedKw = " " .. kw .. " "
    if tal.allNormNames and #tal.allNormNames > 0 then
        for _, nm in ipairs(tal.allNormNames) do
            if (" " .. nm .. " "):find(paddedKw, 1, true) then
                return true
            end
        end
        return false
    end
    return (" " .. (tal.normName or "") .. " "):find(paddedKw, 1, true) ~= nil
end

local function MatchEntryExact(tal, entry)
    if type(entry) == "string" then
        return TalentExactMatch(tal, entry)
    end
    if type(entry) == "table" then
        for _, kw in ipairs(entry) do
            if TalentExactMatch(tal, kw) then
                return true
            end
        end
    end
    return false
end

local function MatchEntryWord(tal, entry)
    if type(entry) == "string" then
        return TalentWordMatch(tal, entry)
    end
    if type(entry) == "table" then
        for _, kw in ipairs(entry) do
            if TalentWordMatch(tal, kw) then
                return true
            end
        end
    end
    return false
end

local function MatchKeywordIndex(tal, keywords)
    if type(keywords) ~= "table" then
        return nil
    end
    for i, entry in ipairs(keywords) do
        if MatchEntryExact(tal, entry) then
            return i
        end
    end
    for i, entry in ipairs(keywords) do
        if MatchEntryWord(tal, entry) then
            return i
        end
    end
    return nil
end

local function IsAvoidedTalent(tal, avoidKeywords, matchedIdx)
    if matchedIdx ~= nil or type(avoidKeywords) ~= "table" then
        return false
    end
    for _, entry in ipairs(avoidKeywords) do
        if MatchEntryExact(tal, entry) then
            return true
        end
    end
    return false
end

local function ScoreTalentForRole(tal, role, stepKeywords, prereqBoostMap, prereqBoostNodes)
    local matchIdx = MatchKeywordIndex(tal, stepKeywords)
    local isAvoided = IsAvoidedTalent(tal, role and role.avoidKeywords, matchIdx)
    local isPrereq = (prereqBoostMap and tal.coordKey and prereqBoostMap[tal.coordKey])
        or (prereqBoostNodes and tal.nodeID and prereqBoostNodes[tal.nodeID])
    local score

    if isAvoided then
        score = -5000 + (tal.tier or 1) * 5 - (tal.index or 0) * 0.01
        return score, false, true
    end

    if matchIdx then
        local count = (type(stepKeywords) == "table" and #stepKeywords) or 0
        -- Earlier entries carry higher priority so defining capstones and core role picks snap in immediately when unlocked.
        score = 1000 + math.max(0, (count - matchIdx) * 25)
        if tal.rank > 0 and tal.rank < tal.maxRank then
            score = score + 120
        end
        if tal.maxRank == 1 then
            score = score + 60
        end
        if isPrereq then
            score = score + 80
        end
        score = score + (tal.tier or 1) * 10 - (tal.index or 0) * 0.01
        return score, true, false
    end

    if isPrereq then
        score = 850 + ((tal.rank > 0 and tal.rank < tal.maxRank) and 60 or 0) + (tal.tier or 1) * 10 - (tal.index or 0) * 0.01
        return score, false, false
    end

    score = 100 + ((tal.rank > 0 and tal.rank < tal.maxRank) and 45 or 0) + (tal.tier or 1) * 10 - (tal.index or 0) * 0.01
    return score, false, false
end

local function EvaluateTabCandidate(self, role, tabIdx, stepKeywords)
    local talents = self:GetLiveTalents(tabIdx)
    local prereqBoostMap = {}
    local prereqBoostNodes = {}
    local nodeToTal = {}
    for _, tal in ipairs(talents) do
        if tal.nodeID then
            nodeToTal[tal.nodeID] = tal
        end
    end

    for _, tal in ipairs(talents) do
        if (not tal.learnable) and tal.rank < tal.maxRank then
            local lockedMatchIdx = MatchKeywordIndex(tal, stepKeywords)
            local lockedAvoided = IsAvoidedTalent(tal, role and role.avoidKeywords, lockedMatchIdx)
            if (not lockedAvoided) and (lockedMatchIdx ~= nil or (tal.maxRank == 1 and (tal.tier or 1) >= 5)) then
                if type(tal.unmetCoords) == "table" then
                    for _, ck in ipairs(tal.unmetCoords) do
                        prereqBoostMap[ck] = true
                    end
                end
                if type(tal.prereqNodeIDs) == "table" and tal.nodeID then
                    local queue = { tal.nodeID }
                    local visited = { [tal.nodeID] = true }
                    local head = 1
                    local hops = 0
                    while head <= #queue and hops < 12 do
                        local curID = queue[head]
                        head = head + 1
                        hops = hops + 1
                        local curTal = nodeToTal[curID]
                        if curTal and type(curTal.prereqNodeIDs) == "table" then
                            for _, parentID in ipairs(curTal.prereqNodeIDs) do
                                if not visited[parentID] then
                                    visited[parentID] = true
                                    prereqBoostNodes[parentID] = true
                                    queue[#queue + 1] = parentID
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local best = nil
    local bestScore = -99999
    local bestMatched = false
    local bestAvoided = true
    for _, tal in ipairs(talents) do
        if tal.learnable then
            local sc, matched, avoided = ScoreTalentForRole(tal, role, stepKeywords, prereqBoostMap, prereqBoostNodes)
            if sc > bestScore then
                best = tal
                bestScore = sc
                bestMatched = matched
                bestAvoided = avoided
            end
        end
    end

    return best, bestScore, bestMatched, bestAvoided
end

function TalentGuide:GetNextRecommendation(forceRefresh)
    if forceRefresh then
        self._traitDirty = true
        self._traitSnap = nil
        self._recDirty = true
        self._recCache = nil
    elseif (not self._recDirty) then
        return self._recCache
    end
    self._recDirty = false
    self._recCache = nil

    local role = self:GetSelectedRole()
    if not role then
        return nil
    end

    local ptSummary = self:GetPointSummary()
    local trees, totalSpent = self:GetAllLiveTrees()
    local unspent = ptSummary.unspent or 0

    if unspent <= 0 and (totalSpent or 0) >= 51 then
        return nil
    end

    local primaryTab = role.primaryTab or 1
    local numTrees = math.max(3, #trees)
    local plan = role.treePlan
    if type(plan) ~= "table" or #plan == 0 then
        plan = {
            { tab = primaryTab, budget = role.primaryBudget or 31, keywords = role.priorityKeywords },
            { tab = role.secondaryTab or ((primaryTab == 1) and 2 or 1), budget = 51, keywords = role.priorityKeywords },
        }
    end

    local chosenTab, chosenBest, chosenMatched
    local fallbackAvoidTab, fallbackAvoidBest, fallbackAvoidMatched

    -- Pass 1: follow the role's 51-point treePlan budgets in priority order.
    for _, step in ipairs(plan) do
        local tabIdx = step.tab
        local tabSpent = (trees[tabIdx] and trees[tabIdx].pointsSpent) or 0
        if tabIdx and tabSpent < (step.budget or 51) then
            local best, _, matched, avoided = EvaluateTabCandidate(self, role, tabIdx, step.keywords)
            if best then
                if not avoided then
                    chosenTab = tabIdx
                    chosenBest = best
                    chosenMatched = matched
                    break
                elseif not fallbackAvoidBest then
                    fallbackAvoidTab = tabIdx
                    fallbackAvoidBest = best
                    fallbackAvoidMatched = matched
                end
            end
        end
    end

    -- Pass 2: if planned caps were already filled (e.g. off-spec points spent while leveling) yet points remain,
    -- still stay within the planned trees (avoiding unplanned off-role trees) before falling back.
    if not chosenBest then
        local visitedTabs = {}
        for _, step in ipairs(plan) do
            local tabIdx = step.tab
            if tabIdx and not visitedTabs[tabIdx] then
                visitedTabs[tabIdx] = true
                local best, _, matched, avoided = EvaluateTabCandidate(self, role, tabIdx, step.keywords)
                if best then
                    if not avoided then
                        chosenTab = tabIdx
                        chosenBest = best
                        chosenMatched = matched
                        break
                    elseif not fallbackAvoidBest then
                        fallbackAvoidTab = tabIdx
                        fallbackAvoidBest = best
                        fallbackAvoidMatched = matched
                    end
                end
            end
        end

        if not chosenBest then
            for tabIdx = 1, numTrees do
                if not visitedTabs[tabIdx] then
                    local best, _, matched, avoided = EvaluateTabCandidate(self, role, tabIdx, nil)
                    if best then
                        if not avoided then
                            chosenTab = tabIdx
                            chosenBest = best
                            chosenMatched = matched
                            break
                        elseif not fallbackAvoidBest then
                            fallbackAvoidTab = tabIdx
                            fallbackAvoidBest = best
                            fallbackAvoidMatched = matched
                        end
                    end
                end
            end
        end
    end

    if not chosenBest and fallbackAvoidBest then
        chosenTab = fallbackAvoidTab
        chosenBest = fallbackAvoidBest
        chosenMatched = fallbackAvoidMatched
    end

    if chosenBest and chosenTab then
        local tInfo = trees[chosenTab] or self:GetLiveTreeInfo(chosenTab)
        local reasonKey
        if chosenBest.maxRank == 1 and (chosenBest.tier or 1) >= 5 and chosenMatched and chosenTab == primaryTab then
            reasonKey = "Keystone milestone talent for your chosen role — grab this as soon as it unlocks!"
        elseif chosenTab ~= primaryTab then
            reasonKey = "Strong complementary talent from your secondary tree to round out your build."
        elseif chosenMatched then
            reasonKey = "Core priority talent that directly powers up your chosen role."
        elseif (chosenBest.rank or 0) > 0 then
            reasonKey = "Finish ranking up this talent before moving deeper into the tree."
        else
            reasonKey = "Helps you advance deeper into your main tree toward major role unlocks."
        end
        local rec = {
            tab = chosenTab,
            groupID = tInfo and tInfo.groupID or chosenBest.groupID,
            tabName = (tInfo and tInfo.name) or (L["Tree %d"]:format(chosenTab)),
            index = chosenBest.index,
            nodeID = chosenBest.nodeID,
            name = chosenBest.name,
            normName = chosenBest.normName,
            allNormNames = chosenBest.allNormNames,
            icon = chosenBest.icon,
            spellID = chosenBest.spellID,
            tier = chosenBest.tier,
            column = chosenBest.column,
            rank = chosenBest.rank,
            committedRank = chosenBest.committedRank,
            maxRank = chosenBest.maxRank,
            role = role,
            reasonKey = reasonKey,
            unspent = unspent,
            committedUnspent = ptSummary.committedUnspent or unspent,
            totalSpent = totalSpent,
            committedSpent = ptSummary.committedSpent or totalSpent,
            hasPendingChanges = ptSummary.hasPendingChanges == true,
            isTraitSystem = ptSummary.isTraitSystem == true,
            activeSpecGroup = ptSummary.activeSpecGroup,
        }
        self._recCache = rec
        return rec
    end
    return nil
end

function TalentGuide:ShouldAutoTriggerLevel10()
    if not self:IsAutoLevel10Enabled() then
        return false
    end
    if self:GetPlayerLevel() < 10 then
        return false
    end
    if self:GetSelectedRoleId() then
        return false
    end
    if self:HasIntroBeenShown() then
        return false
    end
    if self:GetUnspentPoints() <= 0 then
        return false
    end
    return true
end

function TalentGuide:TryTriggerLevel10Welcome(forceFromLevelUp)
    if self._sessionWelcomeShown then
        return
    end
    if ns.Theme and ns.Theme.IsNpcGuideShown and ns.Theme:IsNpcGuideShown("talent_guide_level10_intro") then
        return
    end
    if not forceFromLevelUp and not self:ShouldAutoTriggerLevel10() then
        return
    end
    if forceFromLevelUp then
        if not self:IsAutoLevel10Enabled() then return end
        if self:GetSelectedRoleId() or self:HasIntroBeenShown() then return end
    end
    if IsCombatLocked() then
        self._pendingWelcome = true
        return
    end
    self._pendingWelcome = false
    self._sessionWelcomeShown = true
    if ns.TalentGuideUI and ns.TalentGuideUI.ShowLevel10Welcome then
        ns.TalentGuideUI:ShowLevel10Welcome(false)
    end
end

function TalentGuide:Init()
    if self.initialized then return end
    self.initialized = true
    self._lastKnownLevel = self:GetPlayerLevel()

    local function FlushTraitOrTalentStateChanged()
        TalentGuide._traitUpdateQueued = false
        local checkWelcome = TalentGuide._traitUpdateCheckWelcome == true
        TalentGuide._traitUpdateCheckWelcome = false
        if not TalentGuide:IsEnabled() then
            TalentGuide._pendingWelcome = false
            return
        end
        TalentGuide:InvalidateCache()
        ns:Emit("TALENT_GUIDE_UPDATED")
        if checkWelcome and TalentGuide:ShouldAutoTriggerLevel10() then
            if C_Timer and C_Timer.After then
                C_Timer.After(0.6, function()
                    if TalentGuide:IsEnabled() then
                        TalentGuide:TryTriggerLevel10Welcome(false)
                    end
                end)
            end
        end
    end

    local function OnTraitOrTalentStateChanged(checkWelcome)
        if not TalentGuide:IsEnabled() then
            TalentGuide._pendingWelcome = false
            return
        end
        if checkWelcome then
            TalentGuide._traitUpdateCheckWelcome = true
        end
        if C_Timer and C_Timer.After then
            if not TalentGuide._traitUpdateQueued then
                TalentGuide._traitUpdateQueued = true
                C_Timer.After(0, FlushTraitOrTalentStateChanged)
            end
        else
            FlushTraitOrTalentStateChanged()
        end
    end

    local ev = CreateFrame("Frame")
    ns.RegisterEvent(ev, "PLAYER_ENTERING_WORLD", function()
        if not TalentGuide._prunedOtherClasses then
            local myCf = TalentGuide:GetPlayerClass()
            if myCf and CLASS_PROFILES[myCf] then
                TalentGuide._prunedOtherClasses = true
                for cfKey, prof in pairs(CLASS_PROFILES) do
                    if cfKey ~= myCf and type(prof) == "table" then
                        prof.roles = nil
                    end
                end
            end
        end
        TalentGuide._lastKnownLevel = TalentGuide:GetPlayerLevel()
        TalentGuide:InvalidateCache()
        if not TalentGuide:IsEnabled() then
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(2.8, function()
                if not TalentGuide:IsEnabled() then return end
                TalentGuide:InvalidateCache()
                ns:Emit("TALENT_GUIDE_UPDATED")
                TalentGuide:TryTriggerLevel10Welcome(false)
            end)
        end
    end)

    ns.RegisterEvent(ev, "PLAYER_LEVEL_UP", function(_, _, newLevel)
        local lvl = Safe.Number(newLevel) or TalentGuide:GetPlayerLevel()
        local prev = TalentGuide._lastKnownLevel or (lvl - 1)
        TalentGuide._lastKnownLevel = lvl
        TalentGuide:InvalidateCache()
        if not TalentGuide:IsEnabled() then
            return
        end
        if lvl >= 10 then
            if C_Timer and C_Timer.After then
                C_Timer.After(0.9, function()
                    if not TalentGuide:IsEnabled() then return end
                    TalentGuide:InvalidateCache()
                    ns:Emit("TALENT_GUIDE_UPDATED")
                    if prev < 10 or TalentGuide:ShouldAutoTriggerLevel10() then
                        TalentGuide:TryTriggerLevel10Welcome(true)
                    end
                end)
            else
                ns:Emit("TALENT_GUIDE_UPDATED")
                TalentGuide:TryTriggerLevel10Welcome(true)
            end
        end
    end)

    ns.RegisterEvent(ev, "CHARACTER_POINTS_CHANGED", function()
        OnTraitOrTalentStateChanged(true)
    end)

    ns.RegisterEvent(ev, "PLAYER_TALENT_UPDATE", function()
        OnTraitOrTalentStateChanged(false)
    end)

    ns.RegisterEvent(ev, "TRAIT_CONFIG_UPDATED", function()
        OnTraitOrTalentStateChanged(false)
    end)

    ns.RegisterEvent(ev, "TRAIT_NODE_CHANGED", function()
        OnTraitOrTalentStateChanged(false)
    end)

    ns.RegisterEvent(ev, "TRAIT_TREE_CURRENCY_INFO_UPDATED", function()
        OnTraitOrTalentStateChanged(true)
    end)

    ns.RegisterEvent(ev, "ACTIVE_COMBAT_CONFIG_CHANGED", function()
        OnTraitOrTalentStateChanged(false)
    end)

    ns.RegisterEvent(ev, "PLAYER_SPECIALIZATION_CHANGED", function()
        OnTraitOrTalentStateChanged(false)
    end)

    ns.RegisterEvent(ev, "PLAYER_REGEN_ENABLED", function()
        if TalentGuide._pendingWelcome then
            if not TalentGuide:IsEnabled() then
                TalentGuide._pendingWelcome = false
                return
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(2.4, function()
                    if TalentGuide._pendingWelcome and TalentGuide:IsEnabled() and not IsCombatLocked() then
                        TalentGuide:TryTriggerLevel10Welcome(false)
                    end
                end)
            end
        end
    end)

    ns:On("SETTINGS_UPDATED", function()
        TalentGuide:InvalidateCache()
        if not TalentGuide:IsAutoLevel10Enabled() then
            TalentGuide._pendingWelcome = false
        end
    end)

    self._eventFrame = ev
end
