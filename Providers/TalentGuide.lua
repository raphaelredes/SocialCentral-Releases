local _, ns = ...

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

local function NormalizeText(raw)
    local s = Safe.String(raw)
    if not s or s == "" then return "" end
    if Compat and Compat.LowerUtf8 then
        s = Compat.LowerUtf8(s)
    else
        s = s:lower()
    end
    s = s:gsub("[%z\1-\31|]", " "):gsub("^%s*(.-)%s*$", "%1")
    return s
end

-- Curated WoW Forever (16001) class talent education and role guidance across all 9 classic classes.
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
                priorityKeywords = {
                    "mortal strike", "golpe mortal",
                    "sweeping strikes", "golpes amplos", "golpes de barrido",
                    "bloodthrill", "overpower", "sobrepujar", "abrumar",
                    "impale", "empalar", "deep wounds", "feridas profundas", "heridas profundas",
                    "anger management", "controle da raiva", "control de ira",
                    "weaponmaster", "mestre de armas", "maestro de armas",
                    "deflection", "deflex", "parry", "rend", "dilacerar", "desgarrar",
                    "cruelty", "crueldade", "crueldad",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "bloodthirst", "sede de sangue", "sed de sangre",
                    "death wish", "desejo de morte", "deseo de muerte",
                    "flurry", "aluv", "rajada", "enrage", "enfurec",
                    "cruelty", "crueldade", "crueldad",
                    "unbridled wrath", "ira desenfreada", "dual wield", "empunhadura dupla", "doble empu",
                    "reckless", "imprud", "booming voice", "battle shout", "grito de batalha",
                },
            },
            {
                id = "tank",
                comboRole = "TANK",
                labelKey = "Tank (Protection)",
                descKey = "Shield mitigation, high threat generation, and survival cooldowns for leading dungeons and raids.",
                icon = "Interface\\Icons\\INV_Shield_06",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 31,
                priorityKeywords = {
                    "shield slam", "escudada", "embate con escudo",
                    "last stand", "último recurso", "ultimo recurso", "última carga",
                    "defiance", "desafio", "desaf",
                    "toughness", "resistência", "resistencia", "entereza",
                    "anticipation", "antecipa", "shield specialization", "especialização em escudo",
                    "shield block", "bloquear com escudo", "revenge", "revanche", "revancha",
                    "sunder", "fender", "taunt", "provocar", "concussion", "concuss",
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
                priorityKeywords = {
                    "unsealed wrath", "ira deslacrada", "seal of command", "selo de comando", "sello de orden",
                    "vengeance", "vingança", "venganza", "sanctity aura", "aura de santidade",
                    "conviction", "convicção", "convicción", "pursuit of justice", "busca pela justiça",
                    "benediction", "bênção", "bendición", "deflection", "deflex",
                    "judgement", "julgamento", "sentencia", "crusader", "cruzado",
                    "two-handed", "duas mãos", "dos manos", "holy strike", "golpe sagrado",
                    "divine strength", "força divina", "fuerza divina",
                },
            },
            {
                id = "tank_prot",
                comboRole = "TANK",
                labelKey = "Tank (Protection)",
                descKey = "Strong multi-target Holy threat, spell blocking, and group protection for dungeons and raids.",
                icon = "Interface\\Icons\\Spell_Holy_DevotionAura",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 31,
                priorityKeywords = {
                    "shieldsworn", "holy shield", "escudo sagrado",
                    "blessing of sanctuary", "bênção do santuário", "bendición de salvaguardia",
                    "redoubt", "reduto", "baluarte", "reckoning", "acerto de contas",
                    "shield specialization", "especialização em escudo", "toughness", "resistência", "resistencia",
                    "righteous fury", "fúria íntegra", "furia recta", "seal of fury", "selo da fúria",
                    "anticipation", "antecipa", "precision", "precisão", "precisión",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "light's vigil", "vigília da luz", "vigilia de la luz",
                    "holy shock", "choque sagrado", "illumination", "iluminação", "iluminación",
                    "divine favor", "favor divino", "holy power", "poder sagrado",
                    "divine intellect", "intelecto divino", "spiritual focus", "foco espiritual",
                    "healing light", "luz curativa", "sanación", "oath of light", "champion of the light",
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
                priorityKeywords = {
                    "bestial wrath", "ira bestial", "cólera de las bestias",
                    "intimidation", "intimidação", "intimidación",
                    "frenzy", "frenesi", "ferocity", "ferocidade", "ferocidad",
                    "unleashed fury", "fúria desatada", "furia desatada",
                    "aspect of the hawk", "aspecto do falcão", "aspecto del halcón",
                    "endurance", "resistência", "thick hide", "pele grossa", "pathfinding", "summon hawk",
                },
            },
            {
                id = "dps_mm",
                comboRole = "DPS",
                labelKey = "Ranged DPS (Marksmanship)",
                descKey = "High critical ranged damage, party attack power aura, and hard-hitting Aimed and Sniper Shots.",
                icon = "Interface\\Icons\\Ability_Marksmanship",
                primaryTab = 2,
                secondaryTab = 3,
                primaryBudget = 31,
                priorityKeywords = {
                    "sniper shot", "franco-atirador", "francotirador",
                    "trueshot aura", "aura de tiro certeiro", "aura de disparo certero",
                    "aimed shot", "tiro certo", "disparo de puntería",
                    "lethal shots", "tiros letais", "disparos letales",
                    "mortal shots", "tiros mortais", "disparos mortales",
                    "barrage", "barragem", "ranged weapon", "arma de longo alcance",
                    "efficiency", "eficiência", "eficiencia", "lone wolf", "lobo solit",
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
                priorityKeywords = {
                    "strider kick", "chute do andarilho", "patada de zancudo",
                    "wyvern sting", "picada de serpe", "lightning reflexes", "reflexos relâmpago",
                    "killer instinct", "instinto assassino", "savage strikes", "golpes selvagens",
                    "surefooted", "pé firme", "clever traps", "armadilhas", "trampas",
                    "humanoid slaying", "monster slaying", "survivalist", "sobreviv",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "adrenaline rush", "adrenalina", "blade flurry", "rajada de lâminas", "aluvión de acero",
                    "weapon expertise", "perícia em armas", "precision", "precisão", "precisión",
                    "riposte", "ripostar", "contragolpe", "dual wield", "empunhadura dupla",
                    "sinister strike", "golpe sinistro", "golpe siniestro",
                    "aggression", "agressão", "agresión", "deflection", "deflex", "sprint", "disparada",
                },
            },
            {
                id = "dps_assa",
                comboRole = "DPS",
                labelKey = "Daggers & Poisons (Assassination)",
                descKey = "Fast dual-dagger Mutilate combos, deadly poison procs, and guaranteed Cold Blood crits.",
                icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 31,
                priorityKeywords = {
                    "mutilate", "mutilar", "cold blood", "sangue frio", "sangre fría",
                    "seal fate", "selar destino", "sellar destino",
                    "lethality", "letalidade", "letalidad", "malice", "malícia", "malicia",
                    "ruthlessness", "implacabilidade", "relentless strikes", "golpes implacáveis",
                    "vile poisons", "venenos vis", "venom", "veneno", "eviscerate", "eviscerar",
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
                priorityKeywords = {
                    "death mark", "marca da morte", "marca de la muerte",
                    "preparation", "preparação", "preparación", "premeditation", "premedita",
                    "hemorrhage", "hemorragia", "serrated blades", "lâminas serrilhadas",
                    "opportunity", "oportunidade", "oportunidad", "master of deception", "mestre do engodo",
                    "camouflage", "camuflagem", "camuflaje", "initiative", "iniciativa", "elusiveness",
                },
            },
        },
    },
    PRIEST = {
        classNameKey = "Priest",
        summaryKey = "Priest talents shape you into a proactive shield and damage-to-heal caster (Discipline), a pure high-output group healer (Holy), or a relentless Shadow damage dealer for solo and raids (Shadow).",
        roles = {
            {
                id = "dps_shadow",
                comboRole = "DPS",
                labelKey = "Ranged DPS & Solo Leveling (Shadow)",
                descKey = "Smooth solo questing and raid utility with Spirit Tap mana sustain, Mind Flay, and Shadowform.",
                icon = "Interface\\Icons\\Spell_Shadow_Shadowform",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 31,
                priorityKeywords = {
                    "shadowform", "forma de sombra", "forma de las sombras",
                    "vampiric embrace", "abraço vampírico", "abrazo vampírico",
                    "mind flay", "açoite mental", "tortura mental",
                    "shadow weaving", "tecelagem sombria", "tejido de las sombras",
                    "spirit tap", "transfusão de espírito", "transfus",
                    "darkness", "escuridão", "oscuridad", "shadow word: pain", "palavra sombria",
                    "mind blast", "impacto mental", "explosión mental", "shadow reach", "alcance sombrio",
                },
            },
            {
                id = "healer_disc",
                comboRole = "HEALER",
                labelKey = "Shields & Hybrid Healer (Discipline)",
                descKey = "Absorbs damage before it hits and converts Penance/Smite damage into ally healing.",
                icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
                primaryTab = 1,
                secondaryTab = 2,
                primaryBudget = 31,
                priorityKeywords = {
                    "penance", "penitência", "penitencia", "power infusion", "infusão de poder",
                    "atonement", "expiação", "expiación",
                    "inner focus", "foco interior", "enfoque interno",
                    "meditation", "meditação", "meditación", "mental agility", "agilidade mental",
                    "power word: shield", "palavra de poder: escudo", "palabra de poder: escudo",
                    "wand", "varinha", "varita", "unbreakable will",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "lightwell", "fonte de luz", "spiritual guidance", "orientação espiritual",
                    "spiritual healing", "cura espiritual", "sanación espiritual",
                    "inspiration", "inspiração", "inspiración",
                    "holy specialization", "especialização sagrada", "renew", "renovar",
                    "divine fury", "fúria divina", "healing focus", "foco de cura", "healing prayers",
                },
            },
        },
    },
    SHAMAN = {
        classNameKey = "Shaman",
        summaryKey = "Shaman talents let you blast enemies with Lightning and guaranteed Lava Burst crits (Elemental), fight up close with enchanted weapons and instant spells (Enhancement), or heal groups with Riptide and Chain Heal (Restoration).",
        roles = {
            {
                id = "dps_enh",
                comboRole = "DPS",
                labelKey = "Melee DPS & Leveling (Enhancement)",
                descKey = "Strong melee strikes, Stormstrike bursts, and instant Maelstrom Weapon spells for fast leveling.",
                icon = "Interface\\Icons\\Spell_Nature_LightningShield",
                primaryTab = 2,
                secondaryTab = 1,
                primaryBudget = 31,
                priorityKeywords = {
                    "stormstrike", "ataque da tempestade", "golpe de tormenta",
                    "maelstrom", "voragem", "vorágine",
                    "flurry", "aluv", "rajada", "elemental weapons", "armas elementais",
                    "weapon mastery", "maestria em armas", "thundering strikes", "golpes trovejantes",
                    "ancestral knowledge", "conhecimento ancestral", "shield specialization",
                    "ghost wolf", "lobo fantasma", "shamanistic", "ira xam", "chamán",
                },
            },
            {
                id = "dps_ele",
                comboRole = "DPS",
                labelKey = "Ranged Caster DPS (Elemental)",
                descKey = "Explosive Lightning Overload procs and guaranteed critical Lava Burst combos from range.",
                icon = "Interface\\Icons\\Spell_Nature_Lightning",
                primaryTab = 1,
                secondaryTab = 3,
                primaryBudget = 31,
                priorityKeywords = {
                    "elemental mastery", "maestria elemental", "maestría elemental",
                    "lava burst", "estouro de lava", "ráfaga de lava",
                    "lightning mastery", "maestria em raios", "elemental fury", "fúria elemental",
                    "clearcasting", "elemental focus", "foco elemental",
                    "call of thunder", "chamado do trovão", "concussion", "concuss", "convection", "convec",
                },
            },
            {
                id = "healer_resto",
                comboRole = "HEALER",
                labelKey = "Healer (Restoration)",
                descKey = "Instant Riptide healing, Earth Shield tank protection, Chain Heal, and Mana Tide totem support.",
                icon = "Interface\\Icons\\Spell_Nature_MagicImmunity",
                primaryTab = 3,
                secondaryTab = 1,
                primaryBudget = 31,
                priorityKeywords = {
                    "riptide", "contracorrente", "marea viva",
                    "mana tide", "maré de mana", "marea de maná",
                    "nature's swiftness", "rapidez da natureza", "presteza de la naturaleza",
                    "purification", "purificação", "purificación",
                    "tidal mastery", "maestria das marés", "tidal focus", "foco das marés",
                    "ancestral healing", "cura ancestral", "healing way", "earth shield", "escudo de terra",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "ice barrier", "barreira de gelo", "barrera de hielo",
                    "ice block", "bloco de gelo", "bloque de hielo",
                    "icy veins", "veias gélidas", "venas heladas",
                    "shatter", "estilhaçar", "trizar", "winter's chill", "frio do inverno",
                    "ice shards", "estilhaços de gelo", "piercing ice", "gelo perfurante",
                    "frostbite", "ulceração", "improved frostbolt", "seta de gelo", "elemental precision",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "combustion", "combustão", "combustión", "pyroblast", "ignimpacto", "piroexplosión",
                    "ignite", "incendiar", "ignición", "critical mass", "massa crítica",
                    "fire power", "poder de fogo", "poder de fuego", "improved scorch", "calcinar", "agostar",
                    "blast wave", "onda de impacto", "master of elements", "mestre dos elementos",
                    "improved fireball", "bola de fogo", "flame throwing", "fire blast", "impacto de fogo",
                },
            },
            {
                id = "dps_arcane",
                comboRole = "DPS",
                labelKey = "Focused Caster DPS (Arcane)",
                descKey = "Mana efficiency, Presence of Mind instant casts, Arcane Power burst, and smooth cooldown reduction.",
                icon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
                primaryTab = 1,
                secondaryTab = 3,
                primaryBudget = 31,
                priorityKeywords = {
                    "arcane power", "poder arcano", "presence of mind", "presença de espírito", "presencia mental",
                    "arcane instability", "instabilidade arcana", "arcane meditation", "meditação arcana",
                    "arcane concentration", "concentração arcana", "clearcasting",
                    "arcane mind", "mente arcana", "arcane focus", "foco arcano", "subtlety", "sutileza",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "wrack", "suplício", "tormento", "dark pact", "pacto sombrio",
                    "shadow mastery", "maestria em sombra", "siphon life", "sugar vida",
                    "nightfall", "anoitecer", "ocaso", "improved corruption", "corrupção", "corrupción",
                    "suppression", "supressão", "supresión", "improved life tap", "conversão de vida",
                    "curse of exhaustion", "agony", "agonia", "agonía", "drain soul", "drenar alma",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "soul link", "vínculo anímico", "enlace de alma", "demonic pact", "pacto demoníaco",
                    "demonic sacrifice", "sacrifício demoníaco", "master demonologist", "mestre demonologista",
                    "fel domination", "dominação vil", "unholy power", "poder profano",
                    "demonic embrace", "abraço demoníaco", "improved voidwalker", "emissário do caos",
                    "fel intellect", "fel stamina", "vigor vil",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "conflagrate", "conflagrar", "bane of havoc", "ruína da devastação",
                    "ruin", "ruína", "emberstorm", "tempestade de brasas",
                    "shadowburn", "queimadura sombria", "devastation", "devastação", "devastación",
                    "bane", "perdição", "improved shadow bolt", "seta sombria", "immolate", "imolação",
                    "intensity", "intensidade", "cataclysm", "cataclismo",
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
                descKey = "Fast movement speed, zero-mana Cat form questing, high bleed damage, and Berserk burst.",
                icon = "Interface\\Icons\\Ability_Druid_CatForm",
                primaryTab = 2,
                secondaryTab = 3,
                primaryBudget = 31,
                priorityKeywords = {
                    "berserk", "frenesi", "rabia", "leader of the pack", "líder da matilha", "líder de la manada",
                    "heart of the wild", "coração das selvas", "corazón de lo salvaje",
                    "feral swiftness", "rapidez feral", "célere", "ferocity", "ferocidade", "ferocidad",
                    "sharpened claws", "garras afiadas", "predatory strikes", "golpes predatórios",
                    "blood frenzy", "frenesi sangrento", "savage fury", "fúria selvagem", "faerie fire",
                },
                avoidKeywords = {
                    "thick hide", "pele grossa", "pellejo grueso",
                    "primal tenacity", "tenacidade", "protector of the pack",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "leader of the pack", "líder da matilha", "heart of the wild", "coração das selvas",
                    "thick hide", "pele grossa", "pellejo grueso",
                    "feral charge", "investida feral", "ferocity", "ferocidade", "ferocidad",
                    "feral aggression", "agressão feral", "feline swiftness", "feral swiftness",
                    "sharpened claws", "garras afiadas", "savage fury", "fúria selvagem",
                    "survival", "sobreviv", "natural reaction", "protector",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "moonkin", "luniscante", "lechúcico", "eclipse",
                    "vengeance", "vingança", "venganza", "moonfury", "fúria lunar",
                    "insect swarm", "enxame de insetos", "enjambre de insectos",
                    "nature's grace", "graça da natureza", "moonglow", "brilho lunar",
                    "improved wrath", "ira", "improved starfire", "fogo estelar", "moonfire", "fogo lunar",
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
                primaryBudget = 31,
                priorityKeywords = {
                    "swiftmend", "recomposição rápida", "alivio presto", "wild growth", "crescimento silvestre",
                    "nature's swiftness", "rapidez da natureza", "gift of nature", "dom da natureza",
                    "improved rejuvenation", "rejuvenescer", "rejuvenecimiento",
                    "reflection", "reflexão", "reflexión", "tranquil spirit", "espírito tranquilo",
                    "furor", "improved mark", "marca do indomado", "nature's focus",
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

local function TalentMatchesKeyword(tal, kw)
    if not kw or kw == "" then
        return false
    end
    if tal.allNormNames and #tal.allNormNames > 0 then
        for _, nm in ipairs(tal.allNormNames) do
            if nm:find(kw, 1, true) then
                return true
            end
        end
        return false
    end
    local nm = tal.normName or ""
    return nm:find(kw, 1, true) ~= nil
end

local function ScoreTalentForRole(tal, role, prereqBoostMap, prereqBoostNodes)
    local score = 0
    local matchedKeyword = false

    if type(role.avoidKeywords) == "table" then
        for _, kw in ipairs(role.avoidKeywords) do
            if TalentMatchesKeyword(tal, kw) then
                score = score - 180
                break
            end
        end
    end

    if type(role.priorityKeywords) == "table" then
        local count = #role.priorityKeywords
        for i, kw in ipairs(role.priorityKeywords) do
            if TalentMatchesKeyword(tal, kw) then
                -- Earlier keywords carry higher weight so iconic capstones and core talents always lead.
                score = score + 140 + math.max(0, (count - i) * 3)
                matchedKeyword = true
                break
            end
        end
    end

    -- If this learnable talent unlocks a priority talent below it, boost it so we path cleanly into capstones.
    if (prereqBoostMap and tal.coordKey and prereqBoostMap[tal.coordKey])
        or (prereqBoostNodes and tal.nodeID and prereqBoostNodes[tal.nodeID]) then
        score = score + 115
        matchedKeyword = true
    end

    if tal.maxRank == 1 then
        score = score + 75
    end
    if tal.rank > 0 and tal.rank < tal.maxRank then
        score = score + 55
    end
    -- Progress cleanly down unlocked tiers toward milestone and capstone talents.
    score = score + (tal.tier or 1) * 14
    -- Slight deterministic tie-breaker by lower index so sorting is always strict and stable.
    score = score - (tal.index or 0) * 0.01

    return score, matchedKeyword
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

    local primaryTab = role.primaryTab or 1
    local secondaryTab = role.secondaryTab or ((primaryTab == 1) and 2 or 1)
    local budget = role.primaryBudget or 31
    local primarySpent = (trees[primaryTab] and trees[primaryTab].pointsSpent) or 0

    local tabOrder
    if primarySpent < budget then
        tabOrder = { primaryTab, secondaryTab }
    else
        tabOrder = { secondaryTab, primaryTab }
    end
    local numTrees = math.max(3, #trees)
    for t = 1, numTrees do
        if t ~= tabOrder[1] and t ~= tabOrder[2] then
            tabOrder[#tabOrder + 1] = t
        end
    end

    for orderIdx, tabIdx in ipairs(tabOrder) do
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
                local _, isPrio = ScoreTalentForRole(tal, role, nil, nil)
                if isPrio or tal.maxRank == 1 then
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
        for _, tal in ipairs(talents) do
            if tal.learnable then
                local sc, matched = ScoreTalentForRole(tal, role, prereqBoostMap, prereqBoostNodes)
                if sc > bestScore then
                    best = tal
                    bestScore = sc
                    bestMatched = matched
                end
            end
        end
        if best then
            local tInfo = trees[tabIdx] or self:GetLiveTreeInfo(tabIdx)
            local reasonKey
            if best.maxRank == 1 and best.tier >= 5 then
                reasonKey = "Keystone milestone talent for your chosen role — grab this as soon as it unlocks!"
            elseif bestMatched then
                reasonKey = "Core priority talent that directly powers up your chosen role."
            elseif best.rank > 0 then
                reasonKey = "Finish ranking up this talent before moving deeper into the tree."
            elseif orderIdx == 1 and tabIdx == primaryTab then
                reasonKey = "Helps you advance deeper into your main tree toward major role unlocks."
            else
                reasonKey = "Strong complementary talent from your secondary tree to round out your build."
            end
            local rec = {
                tab = tabIdx,
                groupID = tInfo and tInfo.groupID or best.groupID,
                tabName = (tInfo and tInfo.name) or (L["Tree %d"]:format(tabIdx)),
                index = best.index,
                nodeID = best.nodeID,
                name = best.name,
                normName = best.normName,
                allNormNames = best.allNormNames,
                icon = best.icon,
                spellID = best.spellID,
                tier = best.tier,
                column = best.column,
                rank = best.rank,
                committedRank = best.committedRank,
                maxRank = best.maxRank,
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
