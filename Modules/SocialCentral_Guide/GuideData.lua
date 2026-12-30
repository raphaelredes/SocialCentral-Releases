local _, G = ...

-- Self-contained trilingual knowledge engine for SocialCentral_Guide (LoadOnDemand).
-- Zero L["..."] usage here so Locales/Locale.lua parses zero encyclopedia bytes at login.

local FOLD_UTF8 = {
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

function G.GetMainNs()
    local b = _G.SocialCentralGuideBridge
    return b and b.ns or nil
end

function G.GetLang()
    local scNs = G.GetMainNs()
    local pref = scNs and scNs.db and scNs.db.settings and scNs.db.settings.language
    if pref == "enUS" or pref == "ptBR" or pref == "esES" then
        return pref
    end
    local loc = GetLocale and GetLocale() or "enUS"
    if loc == "ptBR" or loc == "ptPT" then
        return "ptBR"
    elseif loc == "esES" or loc == "esMX" then
        return "esES"
    end
    return "enUS"
end

function G.Pick(enTxt, ptTxt, esTxt)
    local lang = G.GetLang()
    if lang == "ptBR" then
        return ptTxt or enTxt
    elseif lang == "esES" then
        return esTxt or enTxt
    end
    return enTxt
end

function G.Normalize(str)
    if type(str) ~= "string" or str == "" then
        return ""
    end
    local folded = str:gsub("[%z\1-\127\194-\244][\128-\191]*", function(ch)
        return FOLD_UTF8[ch] or ch
    end)
    folded = folded:lower()
    folded = folded:gsub("[%?%!%.,;:'\"%(%)%[%]{}%*`~]+", " ")
    folded = folded:gsub("%s+", " ")
    folded = folded:match("^%s*(.-)%s*$") or ""
    return folded
end

local STOP_WORDS = {
    ["a"] = true, ["o"] = true, ["e"] = true, ["de"] = true, ["do"] = true, ["da"] = true,
    ["em"] = true, ["no"] = true, ["na"] = true, ["para"] = true, ["pra"] = true, ["com"] = true,
    ["como"] = true, ["que"] = true, ["qual"] = true, ["onde"] = true, ["porque"] = true,
    ["por"] = true, ["uma"] = true, ["um"] = true, ["os"] = true, ["as"] = true, ["eu"] = true,
    ["the"] = true, ["is"] = true, ["it"] = true, ["to"] = true, ["of"] = true, ["for"] = true,
    ["in"] = true, ["on"] = true, ["my"] = true, ["me"] = true, ["how"] = true, ["do"] = true,
    ["what"] = true, ["where"] = true, ["why"] = true, ["can"] = true, ["does"] = true,
    ["el"] = true, ["la"] = true, ["los"] = true, ["las"] = true, ["y"] = true, ["en"] = true,
    ["por"] = true, ["que"] = true, ["como"] = true, ["donde"] = true, ["para"] = true,
    ["con"] = true, ["mi"] = true, ["una"] = true, ["uno"] = true, ["cual"] = true,
    ["sc"] = true, ["socialcentral"] = true, ["chromie"] = true, ["crona"] = true, ["cromi"] = true,
}

G.UI_TEXT = {
    enUS = {
        windowTitle = "Chromie — SocialCentral Encyclopedia",
        subtitle = "On-demand bronze-flight handbook · zero login cost",
        chromieName = "Chromie",
        topicsTitle = "Topics",
        allTopics = "All Topics",
        filterPlaceholder = "Filter topics or keywords...",
        topicsCountFmt = "%d topics",
        noTopicsMatch = "No topics match your filter.",
        askPlaceholder = "Ask Chromie anything (e.g. 'loot roll', 'notes', '/sc', 'radar', 'drag')...",
        askBtn = "Ask",
        clearBtn = "Clear",
        closeBtn = "Close",
        quickPromptsLabel = "Quick picks:",
        statusActive = "Currently ON",
        statusOff = "Currently OFF",
        relatedLabel = "Related topics:",
        commandsFound = "Matching slash commands:",
        openAction = "Open Window",
        settingsAction = "Open Settings",
        tourAction = "Run Guided Tour",
        prevHistory = "< Prev",
        nextHistory = "Next >",
        historyLabel = "Conversation",
        youAskedTag = "You asked:",
        welcomeTitle = "Hey there! Grab a seat by the hourglass!",
        welcomeBody = "I'm Chromie — and since you just popped open my encyclopedia, everything loaded on demand without slowing down your login! Type any question below, try a slash command like '/sc drops', or click any topic on the left.",
        noMatchTitle = "Ooh, that timeline's a bit fuzzy!",
        noMatchBody = "I spun my pocket watch twice and couldn't match '%s' directly. Try clicking one of the closest topics below, or ask with simpler keywords like 'chat', 'radar', 'loot', 'alts', or '/sc'!",
        youPrefix = "You asked:",
        helpTitle = "Chromie's Encyclopedia Guide",
        helpWhat = "A conversational handbook covering every SocialCentral tab, chat tool, alert, slash command, and safety feature — styled with Chromie's interactive parchment dialog and loaded cleanly on demand.",
        helpHow = "Filter or pick a topic on the left, read Chromie's parchment answer on the right (including live ON/OFF status and action buttons), or ask any question or '/sc' command in the bottom bar.",
        helpSidebarTitle = "Topics, Filter & Categories",
        helpSidebarWhat = "Instant index of all SocialCentral features, live green/amber active dots, category filters, and real-time search.",
        helpSidebarHow = "Type a keyword in the filter box or click a category chip, then click any topic to hear Chromie explain it inside the parchment bubble.",
        helpDialogTitle = "Chromie's Interactive Dialog & Actions",
        helpDialogWhat = "Shows Chromie's animated portrait beside her parchment speech bubble with live feature status, tips, matching '/sc' commands, and 1-click buttons to open windows, Settings, or tours.",
        helpDialogHow = "Use the bottom option buttons inside Chromie's bubble to launch features immediately or jump to related topics. Click Chromie's portrait anytime to replay her bronze greeting!",
        helpComposerTitle = "Ask Chromie & Quick Picks",
        helpComposerWhat = "Natural-language question bar with live suggestions, instant '/sc' command lookup, and 1-click starter shortcuts.",
        helpComposerHow = "Click any Quick Pick shortcut or type any question, word, or '/sc' command and press Enter or click Ask.",
        welcomeSpotTitle = "Ask Chromie Anything!",
        welcomeSpotTag = "Interactive Assistant",
        welcomeSpotBody = "Type any question, keyword (like 'loot', 'radar', or 'notes'), or '/sc' command right here! I answer inside the parchment speech bubble above with live status and buttons to jump straight to the right screen.\n\nYou can also filter topics on the left or click any [?] help button!",
        welcomeSpotDone = "Start Asking",
        welcomeSpotDisableFuture = "Don't show on future visits",
        welcomeSpotMoreLabel = "Tour Encyclopedia Areas >",
        tourSidebarTitle = "1. Filter & Browse Topics",
        tourSidebarBody = "Filter instantly by name or click a category chip to browse every SocialCentral feature. Green or amber dots show which features are active right now!",
        tourBubbleTitle = "2. Chromie's Parchment Dialog & Buttons",
        tourBubbleBody = "Every answer appears inside Chromie's comic speech bubble with clear tips, matching '/sc' commands, and interactive buttons to open windows, Settings, guided tours, or related topics.",
        tourHistoryTitle = "3. Conversation History & Quick Picks",
        tourHistoryBody = "Flip back and forth through your recent questions at the top, or click any Quick Pick chip above the question box for instant answers.",
        tourHeaderTitle = "4. Clear, Text Size & [?] Help",
        tourHeaderBody = "Clear resets the conversation, 'Aa' resizes text comfortably, and '[?]' lets Chromie spotlight any part of this Encyclopedia anytime — even if automatic startup prompts are off!",
        tipsLabel = "Good to know:",
        quirkPrefix = "Chromie's note:",
    },
    ptBR = {
        windowTitle = "Crona — Enciclopédia do SocialCentral",
        subtitle = "Manual sob demanda da revoada bronze · 0 de peso no login",
        chromieName = "Crona",
        topicsTitle = "Assuntos",
        allTopics = "Tudo",
        filterPlaceholder = "Filtrar assuntos ou palavras...",
        topicsCountFmt = "%d assuntos",
        noTopicsMatch = "Nenhum assunto encontrado para esse filtro.",
        askPlaceholder = "Pergunte qualquer coisa à Crona (ex: 'saque', 'notas', '/sc', 'radar', 'arrastar')...",
        askBtn = "Perguntar",
        clearBtn = "Limpar",
        closeBtn = "Fechar",
        quickPromptsLabel = "Atalhos:",
        statusActive = "Ativo agora",
        statusOff = "Desativado agora",
        relatedLabel = "Veja também:",
        commandsFound = "Comandos /sc parecidos:",
        openAction = "Abrir Tela",
        settingsAction = "Abrir Config",
        tourAction = "Iniciar Tour",
        prevHistory = "< Anterior",
        nextHistory = "Próximo >",
        historyLabel = "Conversa",
        youAskedTag = "Você perguntou:",
        welcomeTitle = "Opa, olá! Puxe uma cadeira perto da ampulheta!",
        welcomeBody = "Sou a Crona! Como você abriu minha enciclopédia agora, ela carregou só neste instante sem pesar nem um segundo no seu login. Escreva qualquer dúvida abaixo, teste um comando '/sc' ou clique em um tema à esquerda!",
        noMatchTitle = "Humm, essa linha temporal está meio embaçada!",
        noMatchBody = "Girei meu relógio de bolso duas vezes e não achei uma resposta exata para '%s'. Que tal um dos assuntos mais próximos abaixo, ou testar palavras curtas como 'chat', 'radar', 'saque', 'alts' ou '/sc'?",
        youPrefix = "Você perguntou:",
        helpTitle = "Como usar a Enciclopédia da Crona",
        helpWhat = "Um manual em forma de conversa explicando todas as abas, chats, alertas, comandos e proteções do SocialCentral — no mesmo estilo de balão interativo da Crona, carregado sob demanda.",
        helpHow = "Filtre ou escolha um assunto à esquerda, leia a resposta da Crona no pergaminho à direita (com status Ativo/Desativado e botões diretos) ou faça qualquer pergunta abaixo.",
        helpSidebarTitle = "Assuntos, Filtro e Categorias",
        helpSidebarWhat = "Índice rápido de todos os recursos do SocialCentral com pontos coloridos de status ativo/desativado, categorias e filtro em tempo real.",
        helpSidebarHow = "Digite uma palavra no filtro ou clique em uma categoria e depois selecione o tema para a Crona explicar no balão ao lado.",
        helpDialogTitle = "Diálogo Interativo da Crona e Botões",
        helpDialogWhat = "Exibe a Crona ao vivo com seu balão de pergaminho mostrando o status real do recurso, dicas práticas, comandos '/sc' e botões de ação direta.",
        helpDialogHow = "Use os botões na parte inferior do balão da Crona para abrir telas, Configurações, tours guiados ou assuntos relacionados. Clique no retrato da Crona para ouvir outra saudação!",
        helpComposerTitle = "Pergunte à Crona e Atalhos",
        helpComposerWhat = "Campo de pergunta livre com sugestões automáticas enquanto você digita, busca de comandos '/sc' e atalhos de acesso em 1 clique.",
        helpComposerHow = "Clique em um atalho rápido ou escreva sua dúvida, palavra-chave ou comando '/sc' e aperte Enter ou clique em Perguntar.",
        welcomeSpotTitle = "Pergunte Tudo à Crona!",
        welcomeSpotTag = "Assistente Interativa",
        welcomeSpotBody = "Digite aqui qualquer dúvida, palavra-chave (como 'saque', 'radar' ou 'notas') ou comando '/sc'! Eu respondo na hora dentro do balão de pergaminho acima e já mostro os botões para abrir a tela ou configuração certa.\n\nVocê também pode usar os filtros à esquerda ou clicar nos botões [?]!",
        welcomeSpotDone = "Começar a Perguntar",
        welcomeSpotDisableFuture = "Não mostrar nas próximas visitas",
        welcomeSpotMoreLabel = "Ver Áreas da Enciclopédia >",
        tourSidebarTitle = "1. Filtrar e Escolher Assuntos",
        tourSidebarBody = "Digite no filtro ou clique nas categorias para navegar por todo o SocialCentral. As bolinhas verdes e âmbar indicam na hora o que está ativo!",
        tourBubbleTitle = "2. Balão da Crona e Opções",
        tourBubbleBody = "Cada resposta aparece no balão de pergaminho da Crona com dicas, comandos '/sc' e botões para abrir janelas, Configurações, tours ou temas ligados.",
        tourHistoryTitle = "3. Histórico da Conversa e Atalhos",
        tourHistoryBody = "Navegue entre suas perguntas recentes no topo do painel ou clique nos atalhos acima da barra de pergunta para respostas instantâneas.",
        tourHeaderTitle = "4. Limpar, Tamanho da Letra e [?]",
        tourHeaderBody = "Limpar reinicia a conversa, 'Aa' ajusta o tamanho do texto com conforto e '[?]' abre este tour da Crona sempre que você quiser — mesmo com avisos automáticos desativados!",
        tipsLabel = "Dicas rápidas:",
        quirkPrefix = "Nota da Crona:",
    },
    esES = {
        windowTitle = "Cromi — Enciclopedia de SocialCentral",
        subtitle = "Manual bajo demanda del Vuelo Bronce · sin peso al entrar",
        chromieName = "Cromi",
        topicsTitle = "Temas",
        allTopics = "Todo",
        filterPlaceholder = "Filtrar temas o palabras...",
        topicsCountFmt = "%d temas",
        noTopicsMatch = "Ningún tema coincide con tu filtro.",
        askPlaceholder = "Pregúntale algo a Cromi (ej: 'botín', 'notas', '/sc', 'radar', 'arrastrar')...",
        askBtn = "Preguntar",
        clearBtn = "Limpiar",
        closeBtn = "Cerrar",
        quickPromptsLabel = "Atajos:",
        statusActive = "Activo ahora",
        statusOff = "Desactivado ahora",
        relatedLabel = "Temas relacionados:",
        commandsFound = "Comandos /sc relacionados:",
        openAction = "Abrir Ventana",
        settingsAction = "Abrir Ajustes",
        tourAction = "Ver Recorrido",
        prevHistory = "< Anterior",
        nextHistory = "Siguiente >",
        historyLabel = "Conversación",
        youAskedTag = "Preguntaste:",
        welcomeTitle = "¡Hola! ¡Toma asiento junto al reloj de arena!",
        welcomeBody = "¡Soy Cromi! Esta enciclopedia se carga solo cuando la abres para no frenar tu entrada al juego. Escribe cualquier duda abajo, prueba un comando '/sc' o elige un tema a la izquierda.",
        noMatchTitle = "¡Mmm, esa línea temporal se ve algo borrosa!",
        noMatchBody = "Giré mi reloj de bolsillo dos veces y no encontré nada exacto para '%s'. Prueba uno de los temas cercanos abajo o palabras simples como 'chat', 'radar', 'botín', 'alts' o '/sc'.",
        youPrefix = "Preguntaste:",
        helpTitle = "Cómo usar la Enciclopedia de Cromi",
        helpWhat = "Un manual interactivo con cada pestaña, herramienta de chat, alerta, comando /sc y protección de SocialCentral — con el bocadillo de pergamino de Cromi y carga bajo demanda.",
        helpHow = "Filtra o elige un tema a la izquierda, lee la respuesta de Cromi en el pergamino (con estado Activo/Desactivado y botones directos) o escribe tu pregunta abajo.",
        helpSidebarTitle = "Temas, Filtro y Categorías",
        helpSidebarWhat = "Índice rápido de todas las funciones de SocialCentral con puntos verdes/ámbar de estado activo, categorías y filtro en vivo.",
        helpSidebarHow = "Escribe una palabra en el filtro o pulsa una categoría y selecciona un tema para que Cromi lo explique en su bocadillo.",
        helpDialogTitle = "Diálogo Interactivo de Cromi y Botones",
        helpDialogWhat = "Muestra a Cromi junto a su bocadillo de pergamino con el estado real de la función, consejos, comandos '/sc' y botones de acceso directo.",
        helpDialogHow = "Usa los botones inferiores del bocadillo para abrir ventanas, Ajustes, recorridos guiados o temas relacionados. ¡Haz clic en el retrato de Cromi cuando quieras!",
        helpComposerTitle = "Preguntar a Cromi y Atajos",
        helpComposerWhat = "Barra de consulta natural con sugerencias en vivo, búsqueda de comandos '/sc' y botones rápidos de 1 clic.",
        helpComposerHow = "Pulsa un atajo rápido o escribe tu duda, palabra clave o comando '/sc' y presiona Enter o Preguntar.",
        welcomeSpotTitle = "¡Pregúntale Todo a Cromi!",
        welcomeSpotTag = "Asistente Interactiva",
        welcomeSpotBody = "¡Escribe aquí cualquier duda, palabra clave (como 'botín', 'radar' o 'notas') o comando '/sc'! Te respondo al instante en el pergamino de arriba con botones para abrir la pantalla o ajuste exacto.\n\n¡También puedes filtrar temas a la izquierda o pulsar cualquier botón [?]!",
        welcomeSpotDone = "Empezar a Preguntar",
        welcomeSpotDisableFuture = "No mostrar en próximas visitas",
        welcomeSpotMoreLabel = "Ver Áreas de la Enciclopedia >",
        tourSidebarTitle = "1. Filtrar y Explorar Temas",
        tourSidebarBody = "Filtra al instante o pulsa una categoría para explorar todo SocialCentral. Los puntos verde y ámbar muestran al momento qué está activo!",
        tourBubbleTitle = "2. Bocadillo de Cromi y Botones",
        tourBubbleBody = "Cada respuesta aparece en el pergamino clásico de Cromi con trucos, comandos '/sc' y botones para abrir ventanas, Ajustes, tours o temas relacionados.",
        tourHistoryTitle = "3. Historial de Chat y Atajos",
        tourHistoryBody = "Navega entre tus preguntas recientes arriba o usa los botones de atajo encima de la barra para respuestas al instante.",
        tourHeaderTitle = "4. Limpiar, Tamaño de Texto y [?]",
        tourHeaderBody = "Limpiar reinicia la charla, 'Aa' ajusta el tamaño del texto y '[?]' abre este recorrido de Cromi cuando quieras — ¡incluso con avisos automáticos desactivados!",
        tipsLabel = "Trucos rápidos:",
        quirkPrefix = "Apunte de Cromi:",
    },
}

function G.UiStr(k)
    local lang = G.GetLang()
    local tbl = G.UI_TEXT[lang] or G.UI_TEXT.enUS
    return tbl[k] or G.UI_TEXT.enUS[k] or tostring(k)
end

G.CATEGORIES = {
    { id = "all", icon = "Interface\\Icons\\INV_Misc_Book_09", label = { "All Topics", "Tudo", "Todo" } },
    { id = "basics", icon = "Interface\\Icons\\INV_Misc_PocketWatch_02", label = { "Start & Core", "Começo e Base", "Inicio y Base" } },
    { id = "chat", icon = "Interface\\Icons\\INV_Letter_15", label = { "Chat & Notes", "Chat e Notas", "Chat y Notas" } },
    { id = "social", icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", label = { "Social & Friends", "Social e Amigos", "Social y Amigos" } },
    { id = "group", icon = "Interface\\Icons\\INV_Shield_06", label = { "Guild, Group & Loot", "Guilda, Grupo e Saque", "Hermandad, Grupo y Botín" } },
    { id = "world", icon = "Interface\\Icons\\INV_Misc_Map_01", label = { "Alts, World & Builds", "Alts, Mundo e Builds", "Alts, Mundo y Builds" } },
    { id = "ui", icon = "Interface\\Icons\\INV_Gizmo_02", label = { "Radar, UI & Safety", "Radar, Visual e Segurança", "Radar, Interfaz y Seguridad" } },
}

local function IsModOn(modKey)
    local scNs = G.GetMainNs()
    if scNs and scNs.Compat and scNs.Compat.IsModuleEnabled then
        return scNs.Compat.IsModuleEnabled(modKey) == true
    end
    return true
end

local function GetSetting(key)
    local scNs = G.GetMainNs()
    local s = scNs and scNs.db and scNs.db.settings
    return s and s[key]
end

local function OpenHub(tabId)
    local scNs = G.GetMainNs()
    if not scNs then return end
    if scNs.NavigateToModule then
        scNs:NavigateToModule(tabId)
    elseif scNs.UI and scNs.UI.ShowHub then
        scNs.UI:ShowHub(tabId)
    end
end

local function OpenSettings(tabId, secKey)
    local scNs = G.GetMainNs()
    if scNs and scNs.Settings and scNs.Settings.Open then
        scNs.Settings:Open(tabId, secKey)
    end
end

G.TOPICS = {
    {
        id = "overview",
        cat = "basics",
        icon = "Interface\\AddOns\\SocialCentral\\Media\\icon",
        title = { "What SocialCentral Does (Big Picture)", "O que o SocialCentral Faz (Visão Geral)", "Qué hace SocialCentral (Vista General)" },
        keywords = "overview big picture start welcome what is socialcentral addon tabs hub visao geral inicio comecar vista general empezar",
        summary = {
            "SocialCentral is your all-in-one social hub for WoW Forever: smart floating chat, Watchlist, Guild Hub, Group Finder, Loot Roll & Tracker, Alts Vault, Target Radar, and handy quality-of-life helpers — all working cleanly without taint.",
            "O SocialCentral reúne tudo num lugar seguro para o WoW Forever: chat flutuante inteligente, Watchlist, Central da Guilda, Buscador de Grupo, Saques e Rolls, Cofre de Alts, Radar de Alvos e ferramentas práticas de dia a dia.",
            "SocialCentral reúne tu vida social en WoW Forever: chat flotante inteligente, Watchlist, Hermandad, Buscador de Grupo, Botín y Dados, Alts, Radar de Objetivos y utilidades diarias sin interferir con el cliente.",
        },
        tips = {
            { "Left-click Minimap opens Quick Reply by default (Shift+Click or Right-click opens Hub/menu), or use '[SC]' tabs on O/I/J/C or '/sc hub'.", "Clique no Minimapa abre a Resposta Rápida (Shift+Clique ou Direito abre o Hub/menu), ou use as abas '[SC]' em O/I/J/C ou '/sc hub'.", "Clic en el Minimapa abre Respuesta Rápida (Mayús+Clic o Clic derecho abre el Hub/menú), o usa las pestañas '[SC]' en O/I/J/C o '/sc hub'." },
            { "Every single setting row and header has a '[?]' button — click it anytime and I'll point right at it!", "Quase toda tela e opção tem um botão '[?]' — clique nele e eu aponto exatamente para onde mexer!", "Cada sección y ajuste tiene su botón '[?]' — púlsalo cuando quieras y señalaré justo el control!" },
        },
        quirk = { "No spoilers, but you're going to save a LOT of window-juggling time!", "Sem spoilers, mas você vai economizar um tempão sem abrir dez janelas!", "¡Sin rodeos: te vas a ahorrar muchísimo tiempo saltando entre ventanas!" },
        related = { "quickstart", "windows", "commands", "chromie" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.Compat and scNs.Compat.IsMainWindowEnabled and not scNs.Compat.IsMainWindowEnabled() then
                OpenSettings("overview", "windows")
                return
            end
            OpenHub("social")
        end,
        settingsTab = "overview",
        settingsSec = "windows",
        tourFn = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.Compat and scNs.Compat.IsMainWindowEnabled and not scNs.Compat.IsMainWindowEnabled() then
                OpenSettings("overview", "windows")
                return
            end
            if scNs and scNs.UI and scNs.UI.ShowHub then
                scNs.UI:ShowHub()
            end
        end,
    },
    {
        id = "quickstart",
        cat = "basics",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_02",
        title = { "First-Minute Setup Checklist", "Configuração em 1 Minuto", "Puesta a Punto en 1 Minuto" },
        keywords = "setup quickstart first time beginner start configure theme chat mode design official bubbles",
        summary = {
            "Three quick tweaks make SocialCentral feel tailor-made right away: pick your Chat Mode, choose your Chat Design (Official WoW minimalist by default, Inline Modern, or Speech Bubbles) & window theme, and adjust text size via '...'.",
            "Três ajustes rápidos deixam o addon com a sua cara logo de início: escolher o Modo de Chat, o Estilo do Chat (Oficial do WoW minimalista por padrão, Inline Moderno ou Balões) e o tema visual da janela.",
            "Tres ajustes rápidos lo dejan perfecto desde el primer minuto: elegir tu Modo de Chat, el Diseño del Chat (Oficial de WoW minimalista por defecto, Inline Moderno o Burbujas) y el tema visual.",
        },
        tips = {
            { "Prefer keeping Blizzard's normal chat? Right-click the Minimap button and switch to Official WoW Chat anytime — when you switch back to SC Chat later, you can pick a design right there (or check 'Remember my choice' to skip asking).", "Prefere o chat normal do WoW? Clique direito no Minimapa e troque para Chat Oficial do WoW na hora — ao voltar para o Chat SC depois, você pode escolher o visual na hora (ou marcar 'Lembrar escolha').", "¿Prefieres el chat normal del juego? Clic derecho en el Minimapa para cambiar — y al volver a SC Chat podrás elegir el diseño ahí mismo (o marcar 'Recordar elección')." },
            { "Want larger or crisper text? Click 'Aa' at the top right of SocialCentral, SC Chat, or Logs.", "Quer letra maior? Clique em 'Aa' no canto superior das janelas ou use '/sc text +'.", "¿Letra más grande? Pulsa 'Aa' arriba a la derecha o usa '/sc text +'." },
        },
        quirk = { "Future-you already thanked present-you for setting font size early!", "Seu eu do futuro já agradeceu por ajustar a letra agora!", "¡Tu yo del futuro ya te da las gracias por ajustar la fuente ahora!" },
        related = { "overview", "themes", "quickreply" },
        settingsTab = "general",
        settingsSec = "theme",
    },
    {
        id = "commands",
        cat = "basics",
        icon = "Interface\\Icons\\INV_Scroll_03",
        title = { "Slash Commands Guide (/sc & /al)", "Comandos de Chat (/sc e /al)", "Comandos de Chat (/sc y /al)" },
        keywords = "slash commands /sc /al /ajuda /sc help /sc ask /sc check /sc drops /sc config comandos atalhos",
        summary = {
            "Nearly every window has a fast chat shortcut starting with '/sc'. Type '/sc ' inside SC Chat for live autocomplete, or ask me directly right here by typing '/sc' plus a keyword!",
            "Quase toda função tem um atalho rápido começando com '/sc'. Ao digitar '/sc ' no SC Chat aparece a lista automática — ou pergunte direto aqui mesmo!",
            "Casi cada herramienta tiene un atajo con '/sc'. Al escribir '/sc ' en SC Chat verás sugerencias en vivo — ¡o consúltamelos aquí mismo!",
        },
        tips = {
            { "Handy daily hits: '/sc ask' (me!), '/sc qr' (SC Chat), '/sc runs' (dungeons), '/sc recipes' (crafts), '/sc drops' (loot), '/sc config' (Settings).", "Os mais usados: '/sc ask' (eu!), '/sc qr' (SC Chat), '/sc runs' (masmorras), '/sc recipes' (receitas), '/sc drops' (saques), '/sc config' (Config).", "Los más útiles: '/sc ask' (¡yo!), '/sc qr' (SC Chat), '/sc runs' (mazmorras), '/sc recipes' (recetas), '/sc drops' (botín), '/sc config'." },
            { "Use '/al <message>' to chat with allied guilds when Guild Diplomacy & Sync is enabled.", "Use '/al <mensagem>' para conversar com guildas aliadas quando a Aliança estiver ativa.", "Usa '/al <mensaje>' para hablar con hermandades aliadas si la Alianza está activa." },
        },
        quirk = { "I memorized every '/sc' command yesterday... or maybe next Tuesday!", "Decorei cada comando '/sc' ontem... ou talvez terça que vem!", "¡Me aprendí todos los '/sc' ayer... o tal vez el próximo martes!" },
        related = { "overview", "troubleshooting", "officialchat" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.UI and scNs.UI.OpenCommandsModal then
                scNs.UI:OpenCommandsModal("addons", "SocialCentral")
            end
        end,
    },
    {
        id = "windows",
        cat = "basics",
        icon = "Interface\\Icons\\UI_Chat",
        title = { "Official WoW Windows Integration (O, I, J, C)", "Abas [SC] nas Janelas do WoW (O, I, J, C)", "Pestañas [SC] en Ventanas de WoW (O, I, J, C)" },
        keywords = "windows embed native O I J C friends guild character group side tabs dock",
        summary = {
            "Instead of forcing extra windows on you, SocialCentral attaches clean '[SC]' side tabs directly inside Blizzard's Friends (O), Group (I), Guild (J), and Character (C) frames.",
            "Sem poluir a tela com janelas extras: o SocialCentral coloca abas discretas '[SC]' dentro das janelas oficiais Social (O), Grupo (I), Guilda (J) e Personagem (C).",
            "Sin llenar tu pantalla de ventanas extra: SocialCentral añade pestañas '[SC]' limpias dentro de Social (O), Grupo (I), Hermandad (J) y Personaje (C).",
        },
        tips = {
            { "You can enable or disable each individual window integration cleanly inside Settings -> Summary & Windows.", "Você pode ativar ou desativar a integração de cada janela separadamente em Config -> Resumo e Janelas.", "Puedes activar o desactivar la integración de cada ventana en Ajustes -> Resumen y Ventanas." },
            { "Clicking the standalone SocialCentral hub opens freely even during combat!", "Abrir a janela principal independente do SocialCentral funciona até durante o combate!", "¡La ventana principal independiente de SocialCentral puede abrirse incluso en combate!" },
        },
        quirk = { "Blizzard frames keep all their original magic — just with a bronze sparkle!", "As janelas do jogo continuam intactas — só ganharam um toque bronze!", "¡Las ventanas oficiales conservan toda su esencia, solo con un toque bronce!" },
        related = { "overview", "social", "lfg", "clan", "alts" },
        settingsTab = "overview",
        settingsSec = "windows",
    },
    {
        id = "chromie",
        cat = "basics",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        title = { "Chromie Guides, '[?]' Buttons & AddOn Modules", "Dicas da Crona, Botões '[?]' e Módulos", "Guías de Cromi, Botones '[?]' y Módulos" },
        keywords = "chromie crona cromi tutorial help ? disable tips popup load on demand module dicas baloes avisos desativar desligar pausar consejos activar desactivar peso tamanho leve memoria ram bloat quem e voce",
        stateFn = function()
            local scNs = G.GetMainNs()
            local off = scNs and scNs.Theme and scNs.Theme.IsTutorialsDismissedAll and scNs.Theme:IsTutorialsDismissedAll()
            return not off
        end,
        summary = {
            "Automatic first-time Chromie prompts introduce new tabs once and pause politely during combat. This Encyclopedia loads completely on demand — 0 RAM at login until you open it!",
            "Os balões automáticos apresentam cada área só na primeira visita e pausam sozinhos em combate. E esta Enciclopédia carrega apenas sob demanda — 0 de memória no login!",
            "Mis avisos automáticos presentan cada área solo la primera vez y se pausan en combate. Esta Enciclopedia solo se carga al abrirla — ¡0 de memoria al iniciar sesión!",
        },
        tips = {
            { "Clicking 'Disable all tips' only silences popups — '[?]' help buttons and me ('/sc ask') stay ready anytime!", "Clicar em 'Desativar todas as dicas' só silencia avisos automáticos — os botões '[?]' e eu ('/sc ask') continuamos disponíveis!", "Pulsar 'Desactivar todos los consejos' solo silencia avisos automáticos — ¡los '[?]' y '/sc ask' siguen activos!" },
            { "You can also toggle individual companion modules in Esc -> AddOns without touching saved data.", "Você também pode desligar sub-módulos opcionais em Esc -> AddOns sem perder nenhum dado salvo.", "También puedes desactivar submódulos opcionales en Esc -> AddOns sin perder tus datos." },
        },
        quirk = { "Even bronze dragons respect screen space!", "Até dragões de bronze respeitam uma tela limpa!", "¡Hasta los dragones bronce respetan una pantalla despejada!" },
        related = { "overview", "quickbar", "troubleshooting" },
        settingsTab = "general",
        settingsSec = "guides",
    },
    {
        id = "quickreply",
        cat = "chat",
        icon = "Interface\\Icons\\UI_Chat",
        title = { "SC Chat (Floating Quick Reply Window)", "SC Chat (Janela Flutuante de Chat)", "SC Chat (Ventana Flotante de Chat)" },
        keywords = "quick reply sc chat enter focus draft fade transparency lock dock whisper general design official wow inline bubbles minimalist rascunho cadeado travar borradores candado",
        stateFn = function() return IsModOn("chat") end,
        summary = {
            "Your customizable floating chat window! Official WoW Minimalist preserves Blizzard's translucent glass scrim (35% active -> Blizzard chat opacity after 5s idle) with rounded top folder tabs, while Inline Modern and Speech Bubbles start clearly visible (100% active) and fade smoothly to 50% after 15s idle — restoring full visibility immediately on hover, scroll, or typing.",
            "Sua janela flutuante de chat personalizável! O estilo Oficial do WoW Minimalista mantém o vidro translúcido clássico (35% ativo -> opacidade do Chat Oficial após 5s) com abas arredondadas no topo, enquanto Inline Moderno e Balões abrem bem nítidos (100% ativos) e suavizam para 50% após 15s sem uso — voltando na hora ao passar o mouse, rolar ou digitar.",
            "¡Tu ventana flotante de chat personalizable! Oficial de WoW Minimalista conserva el cristal translúcido clásico (35% activo -> opacidad del Chat Oficial tras 5s) con pestañas arriba, mientras que Inline Moderno y Burbujas se abren con total claridad (100% activos) y se atenúan al 50% tras 15s sin uso — recuperando su nitidez al instante al pasar el ratón, desplazar o escribir.",
        },
        tips = {
            { "Channels stay along the top row (General, Guild, Raid, World, Loot — and Party automatically when you join a group), while open whispers get their own class-colored row right below with first-name labels and wheel scrolling! Press ENTER or click the input box only when ready to type. Drafts stay saved per tab and channel across /reload, and sending frees your keys immediately!", "Os canais ficam na linha de cima (Geral, Guilda, Raide, Mundo, Saque — e Grupo só quando você está em grupo), e os sussurros abertos ganham uma linha própria abaixo com primeiro nome e cor da classe, rolando com a rodinha em qualquer aba! Aperte ENTER ou clique na caixa só para digitar. Rascunhos salvam por aba e canal entre /reload e deslogar, e enviar libera suas teclas na hora!", "Los canales quedan en la fila superior (General, Hermandad, Banda, Mundo, Botín — y Grupo solo cuando estás en grupo), mientras los susurros abiertos tienen su propia fila debajo con nombre de pila y color de clase, desplazables con la rueda en cualquier pestaña. Pulsa ENTER o haz clic solo al escribir. Tus borradores se guardan tras /reload y enviar libera tus teclas." },
            { "Use '...' in the top corner as your single menu for Chat Design (Official WoW, Inline Modern, or Speech Bubbles), Search (Ctrl+F), Feed Filters, Channels, Character History, Thread Actions, Text Size, Lock, Snap over Official Chat (and Revert to Previous Position), Open full conversation side-by-side, and Visibility & Transparency (per-design active/idle opacity & fade delay).", "Use '...' no canto superior como menu único para Estilo do Chat (Oficial do WoW, Inline Moderno ou Balões), Busca (Ctrl+F), Filtros, Canais, Histórico por Personagem, Ações, Letra, Trava, Encaixar no Chat Oficial (com opção de Reverter no mesmo botão), Abrir conversa completa mantendo esta janela aberta e Visibilidade e Transparência (opacidade e tempo por estilo).", "Usa '...' arriba a la derecha como menú único para Diseño del Chat (Oficial WoW, Inline Moderno o Burbujas), Buscar (Ctrl+F), Filtros, Canales, Historial, Acciones, Letra, Bloqueo, Acoplar al Chat Oficial (con opción de Revertir en el mismo botón), Abrir conversación completa sin cerrar esta ventana y Visibilidad y Transparencia (opacidad y tiempo por estilo)." },
            { "Click 'Say:' (or '/1:') right in the typing box (or right-click General / open '...') to switch channels and feed filters cleanly, and click the speech-bubble icon inside the typing bar for 1-click Quick Replies!", "Clique em 'Dizer:' (ou '/1:') direto na caixa de digitação (ou clique direito em Geral / abra '...') para trocar canais e filtros, e clique no balão dentro da caixa para Respostas Rápidas!", "¡Haz clic en 'Decir:' (o '/1:') en la caja (o clic derecho en General / abre '...') para cambiar canales y filtros, y pulsa el bocadillo en la caja para Respuestas Rápidas!" },
        },
        quirk = { "Wait till you notice each /s, /y, and /1 channel keeps its own separate draft!", "Espere só até notar que /s, /y e /1 guardam rascunhos separados!", "¡Espera a comprobar que /s, /y y /1 guardan borradores distintos!" },
        related = { "conversations", "notes", "combatlog", "mentions" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.QuickReply and scNs.QuickReply.OpenLatest then
                scNs.QuickReply:OpenLatest(false, true, false)
            end
        end,
        settingsTab = "notifications",
        settingsSec = "quickreply",
    },
    {
        id = "conversations",
        cat = "chat",
        icon = "Interface\\Icons\\INV_Letter_18",
        title = { "Conversations Tab, Folders & Private Rooms", "Conversas, Pastas e Salas Privadas", "Conversaciones, Carpetas y Salas Privadas" },
        keywords = "conversations chats rooms private group folders pin star archive formatting markdown Lv.?",
        stateFn = function() return IsModOn("chat") end,
        summary = {
            "A full desktop-style view of all your chats inside SocialCentral! Switch seamlessly between Official WoW inline lines, Inline Modern, or Speech Bubbles in Manage -> Chat Design, organize Custom Folders, run Private Rooms with Polls, and quote/react on any message.",
            "Uma visão completa de todas as suas conversas dentro do SocialCentral! Alterne entre linhas estilo Oficial do WoW, Inline Moderno ou Balões em Gerenciar -> Estilo do Chat, organize Pastas, crie Salas Privadas com Enquetes e cite ou reaja a qualquer mensagem.",
            "¡Una vista completa de todas tus conversaciones dentro de SocialCentral! Alterna entre líneas Oficial de WoW, Inline Moderno o Burbujas en Gestionar -> Diseño del Chat, organiza Carpetas, crea Salas Privadas con Encuestas y cita o reacciona a mensajes.",
        },
        tips = {
            { "General, World, Group, Guild, and Rooms default to your current character ('This char') — click the character filter button in the bar or the links inside empty tabs to read your alts' saved logs!", "Geral, Mundo, Grupo, Guilda e Salas mostram o histórico do personagem atual ('Este char') por padrão — use o filtro na barra ou os links dentro das abas vazias para ver logs de outros alts!", "General, Mundo, Grupo, Hermandad y Salas muestran tu personaje actual ('Este pj') por defecto — usa el filtro superior o los enlaces en pestañas vacías para ver tus alts!" },
            { "Right-click Send (or type '/sil') for quiet delivery without changing your active chat tab, or click 'Lv.?' on unknown whispers.", "Clique direito em Enviar (ou '/sil') para mandar sussurros sem trocar de aba, e clique em 'Lv.?' para checar nível/zona com segurança.", "Clic derecho en Enviar (o '/sil') envía en silencio, y 'Lv.?' consulta nivel y zona con seguridad." },
        },
        quirk = { "Pinned threads, disappearing messages, and quote replies — zero temporal paradoxes!", "Chats fixados, mensagens temporárias e respostas com citação — sem paradoxos!", "¡Fijados, mensajes temporales y citas — sin paradojas temporales!" },
        related = { "quickreply", "notes", "mentions" },
        openAction = function() OpenHub("chat") end,
        settingsTab = "notifications",
        settingsSec = "chat",
    },
    {
        id = "notes",
        cat = "chat",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        title = { "Personal Notes, Checklists & Reminders", "Notas Pessoais, Checklists e Lembretes", "Notas Personales, Listas y Recordatorios" },
        keywords = "notes personal saved messages reminders schedule checklist tags /schedule",
        stateFn = function() return IsModOn("chat") end,
        summary = {
            "Pinned at the top of Conversations (and optional in SC Chat), Personal Notes is your private Saved Messages space with #tags, interactive checklists, and timed or repeating reminders.",
            "Sempre no topo das Conversas (e opcional no SC Chat), Notas Pessoais é seu bloco particular com #tags, checklists clicáveis e lembretes com hora marcada ou repetição!",
            "Fija arriba en Conversaciones (y opcional en SC Chat), Notas Personales es tu espacio privado con #etiquetas, listas marcables y recordatorios puntuales o periódicos.",
        },
        tips = {
            { "Type '/schedule 15m Check vault' in Blizzard Chat or SC Chat, or click the clock/Schedule option inside any chat to open the scheduler (supports 30s, 25m, 2h, 20:00, tomorrow 09:00, Next Login, After Combat & repeats).", "Digite '/schedule 15m Ver leilão' no Chat Oficial ou SC Chat, ou clique no menu/relógio para abrir o agendador (aceita 30s, 25m, 2h, 20:00, amanhã 09:00, Próximo Login, Após Combate e repetições).", "Escribe '/schedule 15m Ver subasta' en el Chat Oficial o SC Chat, o abre el programador desde el menú/reloj (acepta 30s, 25m, 2h, 20:00, mañana 09:00, Próximo Inicio, Tras Combate y repeticiones)." },
            { "Switch between Personal Notes (auto floating popup + chime + note) and any writable Guild/Group/Whisper destination right at the top of the Schedule window!", "Alterne entre Lembrete Pessoal (popup automático + som + nota) e qualquer destino de Guilda, Grupo ou Sussurro direto no topo da janela de Agendamento!", "Cambia entre Recordatorio Personal (aviso emergente + sonido + nota) o cualquier destino de Hermandad, Grupo o Susurro arriba en la ventana de Programación." },
            { "Filter Notes in 1 click by Reminders, Checklists, Starred, or Links.", "Filtre suas notas em 1 clique por Lembretes, Checklists, Favoritas ou Links.", "Filtra notas en 1 clic por Recordatorios, Listas, Destacadas o Enlaces." },
        },
        quirk = { "Honestly, even Bronze Dragons write down raid times so we don't show up a century early!", "Até dragões de bronze anotam o horário da raide para não chegar um século adiantado!", "¡Incluso los dragones bronce anotamos los horarios de banda para no llegar un siglo antes!" },
        related = { "conversations", "quickreply" },
        openAction = function() OpenHub("chat") end,
    },
    {
        id = "mentions",
        cat = "chat",
        icon = "Interface\\Icons\\Spell_Holy_MindVision",
        title = { "Mentions & Keywords Radar (@Alerts)", "Radar de Menções e Palavras-Chave", "Radar de Menciones y Palabras Clave" },
        keywords = "mentions keywords @ alert trade dungeon trigger sound notifications /sc mentions",
        stateFn = function() return IsModOn("mentions") end,
        summary = {
            "Never miss someone calling your name, nickname, or a crafting/dungeon keyword in Guild, Group, Trade, or General! Matching messages collect in the Mentions thread with optional sound.",
            "Nunca mais perca alguém chamando seu apelido, uma receita ou uma masmorra no Comércio, Guilda ou Geral! Tudo cai direto na aba de Menções com alerta opcional.",
            "¡No vuelvas a perder una mención de tu apodo o palabras clave en Comercio, Hermandad o General! Se agrupan en Menciones con aviso opcional.",
        },
        tips = {
            { "Add nicknames or keywords like 'blacksmith', 'Ulduar', or 'tank' via '/sc mentions config'.", "Adicione apelidos ou palavras como 'ferreiro', 'tank' ou o nome de uma instância em '/sc mentions config'.", "Añade apodos o palabras clave como 'herrero', 'tanque' o una banda en '/sc mentions config'." },
        },
        quirk = { "Like having extra ears listening only for what actually matters to you!", "Como ter orelhas extras só para o que realmente te interessa!", "¡Como tener un oído extra solo para lo que te importa!" },
        related = { "quickreply", "spamshield", "notifications" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.SocialPanels and scNs.SocialPanels.OpenMentionKeywordsModal then
                scNs.SocialPanels:OpenMentionKeywordsModal()
            end
        end,
        settingsTab = "notifications",
        settingsSec = "mentions",
    },
    {
        id = "officialchat",
        cat = "chat",
        icon = "Interface\\Icons\\INV_Misc_Paper_01",
        title = { "Official WoW Chat Upgrades & Copy", "Melhorias no Chat Oficial e Copiar Texto", "Mejoras del Chat Oficial y Copiar" },
        keywords = "official chat copychat scrollbar short channel tags afk banner /sc copychat",
        stateFn = function()
            local scNs = G.GetMainNs()
            return scNs and scNs.Compat and scNs.Compat.IsOfficialChatMode and scNs.Compat.IsOfficialChatMode()
        end,
        summary = {
            "If you stick with Blizzard's Official Chat, SocialCentral enhances it gently: fast mouse-wheel scroll, Alt+Up/Down edit history, short channel labels ([G]/[P]), draggable '[SC]' shortcut button, and Copy Chat.",
            "Mesmo se preferir usar o Chat Oficial do WoW, o SocialCentral traz rolagem rápida, histórico com setinhas, siglas curtas ([G]/[P]), botão '[SC]' móvel e cópia de texto.",
            "Si prefieres el Chat Oficial de WoW, SocialCentral añade desplazamiento rápido, historial de flechas, etiquetas cortas, botón '[SC]' móvil y Copiar Chat.",
        },
        tips = {
            { "Run '/sc copychat' anytime (in either chat mode!) to highlight and copy recent chat lines cleanly.", "Use '/sc copychat' a qualquer momento para selecionar e copiar linhas recentes do chat com facilidade.", "Usa '/sc copychat' cuando quieras para copiar líneas recientes del chat cómodamente." },
        },
        quirk = { "Classic WoW feel, zero wrist strain!", "Jeitinho clássico, conforto moderno!", "¡Estilo clásico, comodidad moderna!" },
        related = { "quickreply", "spamshield", "commands" },
        settingsTab = "general",
        settingsSec = "official",
    },
    {
        id = "worldbubbles",
        cat = "chat",
        icon = "Interface\\Icons\\INV_Misc_Bubble_01",
        title = { "Styled World Speech Bubbles", "Balões de Fala Coloridos no Mundo", "Burbujas de Diálogo con Color" },
        keywords = "world bubbles speech class color heads city dungeon styling",
        stateFn = function() return IsModOn("worldbubbles") end,
        summary = {
            "Automatically polishes overhead speech bubbles in peaceful cities and PvE zones with readable backdrops, subtle class-tinted player names, and instant automatic fallback in PvP/restrictions.",
            "Deixa os balões de fala acima dos personagens em cidades e PvE mais legíveis, com nomes coloridos por classe e recuo seguro automático em combate ou áreas restritas.",
            "Embellece las burbujas sobre los personajes en ciudades y PvE con nombres por color de clase y retirada automática segura si hay restricciones.",
        },
        tips = {
            { "Toggle or pick class-name tinting in Settings -> General & Tools.", "Ajuste ou desative a cor por classe em Configurações -> Geral e Ferramentas.", "Activa o desactiva el tinte por clase en Ajustes -> General y Herramientas." },
        },
        quirk = { "Turns crowded Stormwind/Orgrimmar chatter into comic-book art!", "Transforma o papo na capital numa história em quadrinhos legível!", "¡Convierte las charlas de ciudad en viñetas súper legibles!" },
        related = { "notifications", "themes" },
        settingsTab = "general",
        settingsSec = "worldBubbles",
    },
    {
        id = "combatlog",
        cat = "chat",
        icon = "Interface\\Icons\\Ability_Warrior_Rampage",
        title = { "World Logs Tab & Combat / Addon Logs", "Aba Mundo e Registros de Combate/Addons", "Pestaña Mundo y Registros de Combate/Addons" },
        keywords = "combat log addon error origin world tab xp loot crafting logs",
        summary = {
            "No more drowning whispers in loot/XP spam! SC Chat & Conversations give Loot, Crafting, Progress, and System notices their own filterable 'World' tab, while Combat Log and '[Origin: Addon]' errors live in a dedicated Logs popup.",
            "Chega de perder conversas no meio de avisos de saque e XP! Saques, Profissões e Progresso ganham a aba própria 'Mundo' no chat, enquanto Combate e erros '[Origin: Addon]' ficam numa janela separada.",
            "¡Se acabó perder mensajes entre avisos de botín y XP! Botín, Profesiones y Progreso tienen su propia pestaña 'Mundo' en el chat, y Combate y '[Origin: Addon]' van en su ventana aparte.",
        },
        tips = {
            { "Open Combat & Addon Logs from SC Chat's '...' menu.", "Abra os Registros de Combate e Addons no menu '...' do SC Chat.", "Abre Registros de Combate y Addons desde el menú '...' de SC Chat." },
            { "Use the filter pills inside 'World' to isolate Loot, Crafting, XP, or System notices.", "Use os botões da aba 'Mundo' para isolar Saques, Receitas, XP ou avisos do Sistema.", "Usa los filtros dentro de 'Mundo' para aislar Botín, Recetas, XP o Sistema." },
        },
        quirk = { "Error origin labels even tell you WHICH addon sneezed!", "A etiqueta de origem mostra exatamente QUAL addon espirrou!", "¡La etiqueta de origen te dice exactamente QUÉ addon estornudó!" },
        related = { "quickreply", "spamshield", "loottracker" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.QuickReply and scNs.QuickReply.ToggleCombatLogFrame then
                scNs.QuickReply:ToggleCombatLogFrame()
            end
        end,
    },
    {
        id = "spamshield",
        cat = "chat",
        icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
        title = { "Anti-Spam Shield & Filtered Log (/sc spam)", "Escudo Anti-Spam e Registro (/sc spam)", "Escudo Anti-Spam y Registro (/sc spam)" },
        keywords = "spam anti-spam shield filter ignore gold seller flood bot filtered log",
        stateFn = function() return GetSetting("chatAntiSpamEnabled") == true end,
        summary = {
            "Quietly filters repetitive Trade floods, custom spam keywords, and Account Ignored messages from clogging your chats — without ever touching automated Blizzard reports.",
            "Silencia repetições excessivas de Comércio, palavras bloqueadas por você e jogadores da Lista de Ignorados antes que poluam suas conversas.",
            "Filtra silenciosamente repeticiones molestas de Comercio, palabras bloqueadas y mensajes de Ignorados antes de llenar tu chat.",
        },
        tips = {
            { "Think a legitimate message got caught? Type '/sc spam' to inspect every blocked line safely.", "Quer conferir se alguma mensagem útil foi barrada? Digite '/sc spam' para revisar o registro.", "¿Dudas si bloqueó algo válido? Escribe '/sc spam' para revisar lo filtrado." },
        },
        quirk = { "Zero spam in the timeline, zero bots spoiling the vibe!", "Menos poluição na tela, mais conversa de verdade!", "¡Menos ruido en tu pantalla y más conversación real!" },
        related = { "officialchat", "watchlist", "social" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.SocialPanels and scNs.SocialPanels.OpenFilteredChatModal then
                scNs.SocialPanels:OpenFilteredChatModal()
            end
        end,
        settingsTab = "general",
        settingsSec = "shield",
    },
    {
        id = "social",
        cat = "social",
        icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
        title = { "Social Tab, Personal Notes & Red Flags", "Aba Social, Cartão Social e Sinalizações", "Pestaña Social, Tarjetas y Avisos" },
        keywords = "social friends battlenet bnet card note nickname favorite avoid ignore flag",
        summary = {
            "Combines WoW Friends, Battle.net, Guildmates, and Watchlist in one searchable directory! Attach private Notes, Nicknames, Favorites, or Avoid warnings to any character across your whole account.",
            "Une Amigos do WoW, Battle.net, Guilda e Watchlist num só lugar! Salve notas particulares, apelidos, Favoritos ou avisos 'Evitar' vinculados ao personagem em toda a sua conta.",
            "Une Amigos, Battle.net, Hermandad y Watchlist en una vista! Guarda notas privadas, apodos, Favoritos o avisos de 'Evitar' sincronizados en tu cuenta.",
        },
        tips = {
            { "Left-click whispers, Right-click opens full actions (Invite, Watchlist, Edit Note, Trade History, Armory).", "Clique esquerdo sussurra; clique direito abre tudo (Convidar, Watchlist, Editar Nota, Trocas, Arsenal).", "Clic izquierdo susurra; clic derecho abre Invitar, Watchlist, Editar Nota, Historial o Armería." },
            { "Your Avoid warnings also show automatically inside Group Finder & player tooltips so you never forget an experience!", "Seus avisos de Evitar e Notas aparecem até no Buscador de Grupo e tooltips de jogadores!", "¡Tus avisos y Notas aparecen incluso en el Buscador de Grupo y descripciones de jugadores!" },
        },
        quirk = { "BattleTags and Officer Notes are NEVER written to disk — privacy first!", "BattleTags e Notas de Oficial NUNCA são salvos em arquivo — privacidade sempre!", "¡Los BattleTag y Notas de Oficial NUNCA se guardan en disco — privacidad total!" },
        related = { "watchlist", "socialmemory", "windows" },
        openAction = function() OpenHub("social") end,
    },
    {
        id = "watchlist",
        cat = "social",
        icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
        title = { "Watchlist & Safe /who Lookup", "Watchlist e Busca /who Segura", "Watchlist y Consultas /who Seguras" },
        keywords = "watchlist who /sc add /sc check /sc ignore /sc avoid /sc fav track offline player",
        stateFn = function() return IsModOn("watchlist") end,
        summary = {
            "Keep an eye on cross-faction acquaintances, PUG tanks/healers, or non-friend rivals without adding them to Friends. Uses manual click / '/sc check Name' honoring Blizzard's /who cooldowns!",
            "Acompanhe contatos de outra facção, bons players de PUG ou jogadores fora da lista de amigos. Usa cliques manuais ou '/sc check Nome' sempre respeitando o intervalo seguro do /who!",
            "Sigue a conocidos de otra facción, buenos jugadores de mazmorra o contactos fuera de amigos mediante clics manuales o '/sc check Nombre' respetando los límites de /who!",
        },
        tips = {
            { "Type '/sc add CharacterName' to add someone quickly, or click Check inside Watchlist.", "Digite '/sc add NomeDoPersonagem' ou clique no botão de checar na Watchlist quando quiser atualizar.", "Escribe '/sc add Nombre' o pulsa Comprobar dentro de Watchlist cuando quieras actualizar." },
        },
        quirk = { "100% manual & Blizzard-compliant — never runs silent automated /who loops!", "100% manual e seguro — jamais dispara /who automático escondido!", "¡100% manual y seguro — nunca lanza /who automáticos en segundo plano!" },
        related = { "social", "radar", "lfg" },
        openAction = function() OpenHub("watchlist") end,
        settingsTab = "overview",
        settingsSec = "windows",
    },
    {
        id = "nearby",
        cat = "social",
        icon = "Interface\\Icons\\Spell_Shadow_DetectLesserInvisibility",
        title = { "Friendly Nearby Players Tab", "Jogadores Amigáveis Próximos", "Jugadores Aliados Cercanos" },
        keywords = "nearby proximity around friends guildies passersby city dungeon",
        stateFn = function() return IsModOn("nearby") end,
        summary = {
            "Automatically notices friendly players around you in cities, hubs, and dungeons (strictly ignoring hostile/PvP targets), making it effortless to wave, inspect, whisper, or invite folks nearby.",
            "Lista jogadores amigáveis por perto em capitais, pontos de encontro e masmorras (ignorando totalmente inimigos/PvP), facilitando sussurrar, checar notas ou convidar.",
            "Muestra jugadores aliados cercanos en ciudades y encuentros (ignorando por completo enemigos/JcJ) para susurrar, ver notas o invitar en un toque.",
        },
        tips = {
            { "Filter by Friends, Guild, Allies, or click the trash button to clear old sightings.", "Filtre por Amigos, Guilda ou Aliados, ou limpe a lista quando mudar de área.", "Filtra por Amigos, Hermandad o Aliados, o limpia la lista cuando quieras." },
        },
        quirk = { "Great for spotting a guildmate running past before they vanish through a mage portal!", "Perfeito para achar um amigo da guilda antes que ele entre no portal de mago!", "¡Genial para pillar a un compañero de hermandad antes de que cruce un portal!" },
        related = { "radar", "social", "socialmemory" },
        openAction = function() OpenHub("nearby") end,
    },
    {
        id = "socialmemory",
        cat = "social",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_03",
        title = { "Shared History & Trades (/sc history & /sc trades)", "Histórico Compartilhado e Trocas (/sc history)", "Historial Compartido e Intercambios (/sc history)" },
        keywords = "history trades memory memoria trocas pug remember met before group loot together",
        stateFn = function() return IsModOn("socialmemory") end,
        summary = {
            "Ever whispered someone and wondered 'Where do we know each other from?' SocialCentral quietly remembers past dungeons run together and direct player trades across your account!",
            "Já olhou um nome e pensou 'De onde eu conheço essa pessoa?' O SocialCentral guarda automaticamente masmorras feitas juntos e trocas comerciais entre vocês!",
            "¿Alguna vez viste un nombre y pensaste 'De qué me suena'? ¡SocialCentral recuerda mazmorras compartidas e intercambios realizados juntos en tu cuenta!",
        },
        tips = {
            { "Type '/sc history Name' or '/sc trades' anytime — or click 'Shared History & Trades' right in a player's menu!", "Digite '/sc history Nome' ou '/sc trades' — ou abra direto pelo menu de qualquer jogador!", "Escribe '/sc history Nombre' o '/sc trades' — o ábrelo en el menú de cualquier jugador." },
        },
        quirk = { "Finally a time-keeper's memory built right into your UI!", "Memória de dragão de bronze na ponta dos dedos!", "¡Por fin una memoria digna de un dragón bronce en tu interfaz!" },
        related = { "social", "group", "nearby" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.SocialMemoryUI and scNs.SocialMemoryUI.Open then scNs.SocialMemoryUI:Open({ tab = "all" }) end
        end,
    },
    {
        id = "clan",
        cat = "group",
        icon = "Interface\\Icons\\INV_BannerPVP_02",
        title = { "Guild Hub, Events, Allies & Polls (J)", "Central da Guilda, Eventos, Aliados e Enquetes (J)", "Hermandad, Eventos, Alianzas y Encuestas (J)" },
        keywords = "guild clan alliance /al events calendar diplomacy polls vacation recruit opt-in",
        stateFn = function() return IsModOn("clan") end,
        summary = {
            "Upgrades WoW's Guild (J) panel with smart roster sorting, Guild Events Calendar, Enlistment/Vacations, Polls, Officer Diplomacy with Allied Guilds, and optional cross-guild '/al' chat!",
            "Turbinado para a aba Guilda (J): lista ordenada por Online/Nível/Cargo, Calendário de Eventos, Férias/Ausências, Enquetes, Diplomacia com Guildas Aliadas e chat '/al' opcional!",
            "Mejora la pestaña Hermandad (J) con lista ordenada, Calendario de Eventos, Vacaciones, Encuestas, Diplomacia entre Hermandades Aliadas y chat '/al' opcional!",
        },
        tips = {
            { "Guild Sync is opt-in and Guild-only — officers/leaders control allied diplomacy directly.", "O Sync da Guilda é opcional e exclusivo da guilda — líderes e oficiais gerenciam alianças e calendários compartilhados.", "El Sync de Hermandad es opcional y solo para tu hermandad — oficiales y líderes gestionan las alianzas." },
        },
        quirk = { "Allied guild coordination without juggling external spreadsheets!", "Organização de guilda e aliança sem precisar de dez planilhas abertas!", "¡Coordinación de hermandad y alianzas sin hojas de cálculo eternas!" },
        related = { "lfg", "windows", "commands" },
        openAction = function() OpenHub("clan") end,
        settingsTab = "general",
        settingsSec = "guild",
    },
    {
        id = "lfg",
        cat = "group",
        icon = "Interface\\Icons\\INV_Misc_GroupLookingForMore",
        title = { "Group Finder & Guild/Ally Broadcasts (I)", "Buscador de Grupo e Anúncios na Guilda (I)", "Buscador de Grupo y Anuncios (I)" },
        keywords = "lfg group finder dungeon broadcast applicant role level mirror bar I /sc lfg",
        stateFn = function() return IsModOn("lfg") end,
        summary = {
            "Adds instant activity categories, a live Guild/Allies Group Bulletin ('[SC] LFG'), class/role badges on applicants, and Watchlist/Avoid safety indicators right inside Blizzard's Group Finder (I).",
            "Adiciona categorias rápidas, mural de grupos da Guilda/Aliados, ícones de função/classe nos candidatos e alertas de Watchlist/Evitar direto no Buscador de Grupo (I).",
            "Añade categorías rápidas, tablón de Hermandad/Aliados, iconos de rol/clase en solicitantes y alertas de Watchlist/Evitar dentro del Buscador (I).",
        },
        tips = {
            { "Broadcast your group cleanly to Guild & Allies in 1 click from Minimap or Group Finder.", "Divulgue seu grupo na Guilda e Aliança em 1 clique pelo Minimapa ou pelo Buscador.", "Anuncia tu grupo en Hermandad y Alianzas en 1 clic desde el Minimapa o el Buscador." },
        },
        quirk = { "Zero sneaky whisper spam to strangers — only clean Guild/Ally coordination!", "Zero spam escondido para desconhecidos — só coordenação limpa com Guilda e Aliados!", "¡Cero spam oculto a desconocidos — solo coordinación limpia con tu gente!" },
        related = { "group", "clan", "watchlist", "windows" },
        openAction = function() OpenHub("lfg") end,
        settingsTab = "general",
        settingsSec = "lfg",
    },
    {
        id = "group",
        cat = "group",
        icon = "Interface\\Icons\\INV_Misc_Key_14",
        title = { "Active Group, Buff Matrix & Dungeon Runs (/sc runs)", "Grupo Atual, Buffs e Histórico de Masmorras (/sc runs)", "Grupo Actual, Beneficios e Historial (/sc runs)" },
        keywords = "group party raid buffs cooldown runs dungeons 5 per hour reset instances /sc runs /sc raidframes raid grid subgroup MT MA loot frames scale resize quadros grade subgrupo saque dps damage meter dano medidor masmorras",
        stateFn = function() return IsModOn("group") end,
        summary = {
            "See who's in your party/raid, reorganize Raid Grid subgroups (G1-G8), assign MT/MA and loot options outside combat, enlarge on-screen Party & Raid frames with a solo preview ('/sc raidframes'), track 5-instances/hour, and review completed runs in '/sc runs'!",
            "Veja quem está no grupo/raide, organize subgrupos na Grade G1-G8, defina Tanque/Assistente Principal e saque fora de combate, aumente os quadros de Grupo e Raide na tela com prévia solo ('/sc raidframes'), acompanhe o limite de 5 instâncias/hora e consulte o histórico em '/sc runs'!",
            "Revisa tu grupo/banda, reorganiza subgrupos en la Cuadrícula G1-G8, asigna Tanque/Asistente Principal y botín fuera de combate, agranda los marcos de Grupo y Banda con vista previa en solitario ('/sc raidframes'), vigila el límite de 5 estancias/hora y consulta '/sc runs'!",
        },
        tips = {
            { "Open anytime with '/sc group', resize frames & test solo preview via '/sc raidframes', or jump to run logs with '/sc runs'.", "Abra com '/sc group', ajuste o tamanho dos quadros com prévia solo em '/sc raidframes', ou vá ao histórico com '/sc runs'.", "Ábrelo con '/sc group', ajusta el tamaño con vista previa en '/sc raidframes', o salta al historial con '/sc runs'." },
            { "Hover the top-left corner of official Party/Raid frames (or solo preview) outside combat for a tiny - / + sizer, and enjoy automatic Quest Tracker collapsing in dungeons & raids plus subtle idle fading on Quick Bar, Combo Bar, and compact Who Has What!", "Passe o mouse no canto superior esquerdo dos quadros oficiais de Grupo/Raide (ou na prévia solo) fora de combate para um discreto - / +, além do recolhimento automático do Rastreador de Missões em masmorras e suavização por ociosidade na Barra Rápida, Combos e Quem Pegou o Quê!", "Pasa el ratón por la esquina superior izquierda de los marcos de Grupo/Banda (o vista previa) fuera de combate para ver un discreto - / +, además del plegado automático del Rastreador de Misiones en mazmorras y atenuación sutil en Barra Rápida, Combos y Quién Tiene Qué." },
        },
        quirk = { "Yes, I actually count your 5-per-hour instance locks so you don't get stuck outside!", "Sim, eu conto suas 5 instâncias por hora para você não bater com a cara na porta!", "¡Sí, cuento tus 5 estancias por hora para que no te quedes bloqueado en la puerta!" },
        related = { "lfg", "lootroll", "loottracker", "socialmemory" },
        openAction = function() OpenHub("group") end,
    },
    {
        id = "lootroll",
        cat = "group",
        icon = "Interface\\Icons\\INV_Misc_Dice_02",
        title = { "Modern Group Loot Roll & Results (/sc rolls)", "Janelas de Loot Roll e Resultados (/sc rolls)", "Ventanas de Tiradas de Botín (/sc rolls)" },
        keywords = "loot roll need greed disenchant dice winner /sc roll /sc rolls saque dados necessidade ganância desencantar botin necesidad codicia",
        stateFn = function() return IsModOn("lootroll") end,
        summary = {
            "Replaces default tiny loot bars with crisp, movable cards featuring big readable icons, clear Need / Greed / Disenchant buttons, timers, and a full past rolls log via '/sc rolls'.",
            "Substitui as barras antigas por cartões limpos e móveis com ícones grandes, botões bem claros de Necessidade / Ganância / Desencantar, barra de tempo e histórico em '/sc rolls'.",
            "Reemplaza las barras clásicas por tarjetas limpias con iconos grandes, botones claros de Necesidad / Codicia / Desencantar, temporizador e historial en '/sc rolls'.",
        },
        tips = {
            { "Want to test layout & positioning safely solo? Run '/sc roll preview prompt' then '/sc roll preview clear'!", "Quer testar a posição e visual dos cartões sozinho? Rode '/sc roll preview prompt' e depois '/sc roll preview clear'!", "¿Quieres probar la posición en solitario? Usa '/sc roll preview prompt' y luego '/sc roll preview clear'!" },
        },
        quirk = { "No more panic-clicking the wrong dice at 0.2 seconds left!", "Chega de clicar no dado errado quando falta meio segundo!", "¡Se acabó pulsar el dado equivocado con medio segundo en el reloj!" },
        related = { "loottracker", "group", "themes" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.LootRollUI and scNs.LootRollUI.OpenResultsWindow then scNs.LootRollUI:OpenResultsWindow() end
        end,
        settingsTab = "general",
        settingsSec = "lootroll",
    },
    {
        id = "loottracker",
        cat = "group",
        icon = "Interface\\Icons\\INV_Box_01",
        title = { "Group Loot Tracker (/sc drops)", "Rastreador de Saques do Grupo (/sc drops)", "Rastreador de Botín del Grupo (/sc drops)" },
        keywords = "drops loot tracker quempegou saques boss items party raid /sc drops bau drop botin jefe",
        stateFn = function() return IsModOn("loottracker") end,
        summary = {
            "Appears automatically only when your party has combinable progression items (such as Uldaman's Staff of Prehistoria), map/boss-interactive items, or dungeon/raid keys — leaving all equipment and dice rolls cleanly inside '/sc rolls' (Dice)!",
            "Aparece automaticamente apenas quando o grupo possui ou pega itens combináveis de progressão (como o Cajado da Pré-História em Uldaman), itens interativos de mapa/chefe ou chaves — deixando equipamentos e rolagens de dados exclusivamente em '/sc rolls' (ícone de Dados)!",
            "Aparece automáticamente solo cuando el grupo tiene o recoge objetos combinables de progresión (como el Bastón de Prehistoria en Uldaman), objetos interactivos de mapa/jefe o llaves — ¡dejando equipo y tiradas exclusivamente en '/sc rolls' (Dado)!",
        },
        tips = {
            { "Auto-appears only when relevant progression pieces or keys are held or looted (hiding cleanly outside instances and in dungeons without them). Toggle manually anytime with '/sc drops'.", "Aparece sozinho apenas quando existem peças de progressão ou chaves ativas (ficando oculto em masmorras comuns ou fora de instâncias). Abra/feche manualmente com '/sc drops'.", "Aparece solo cuando hay piezas de progresión o llaves activas (quedando oculto en mazmorras normales o fuera de estancia). Ábrelo o ciérralo con '/sc drops'." },
            { "Click the header arrow button (or double-click the title bar) anytime to collapse Who Has What into a small compact bar, or right-click the header to jump straight to Roll Results (Dice).", "Clique na seta do topo (ou dê duplo clique na barra de título) para recolher Quem Pegou em uma barrinha pequena, ou clique direito no cabeçalho para abrir Resultados dos Dados.", "Pulsa la flecha superior (o haz doble clic en el título) para plegar Quién Tiene en una barra pequeña, o haz clic derecho en el título para abrir Resultados de Dados." },
        },
        quirk = { "Answers 'Wait, who picked up the Staff half or boss key?' without cluttering your screen during normal loot rolls!", "Responde na hora 'Com quem ficou a outra parte do cajado ou a chave do chefe?' sem poluir sua tela com os dados de equipamento!", "¡Responde al instante '¿Quién lleva la mitad del bastón o la llave del jefe?' sin estorbar durante el reparto de equipo!" },
        related = { "lootroll", "group", "combatlog" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.LootTrackerUI and scNs.LootTrackerUI.ToggleWindow then scNs.LootTrackerUI:ToggleWindow() end
        end,
        settingsTab = "general",
        settingsSec = "loottracker",
    },
    {
        id = "alts",
        cat = "world",
        icon = "Interface\\Icons\\Achievement_Level_60",
        title = { "Account Alts, Gold, Vault & Recipes (C)", "Alts, Ouro Total, Cofre e Receitas (C)", "Alts, Oro Total, Baúl y Recetas (C)" },
        keywords = "alts gold rested xp bank bags vault mail recipes /sc alts /sc recipes character ouro cofre receitas correio baul recetas correo",
        stateFn = function() return IsModOn("alts") end,
        summary = {
            "Every character you log into automatically updates its rested XP, guild, zone, gold, bags/bank, known recipes, and incoming mail — all searchable across your account inside Alts (or Character 'C')!",
            "Cada alt que você logar atualiza sozinho XP descansado, zona, ouro somado da conta, bolsas/banco, receitas aprendidas e correio — tudo pesquisável na hora pela aba Alts (ou janela 'C')!",
            "Cada alt con el que entras actualiza su XP de descanso, zona, oro total, bolsas/banco, recetas y correo — ¡todo buscable al instante en Alts (o Personaje 'C')!",
        },
        tips = {
            { "Search '/sc recipes flask' from anywhere in chat to see which alt can craft it!", "Digite '/sc recipes <item>' no chat para descobrir qual personagem seu sabe fazer aquela receita!", "¡Escribe '/sc recipes <objeto>' para saber al instante qué personaje tuyo conoce la receta!" },
            { "Hover any item or recipe anywhere in Azeroth to see alt & bank counts in the tooltip.", "Passe o mouse em itens do jogo para ver quantas unidades cada alt tem guardado.", "Pasa el ratón sobre cualquier objeto para ver cuántos tienes repartidos en tus alts." },
        },
        quirk = { "Wait — WHICH alt had the 40 Arcane Dust? Check first, relog never!", "Pera — em QUAL alt estavam aqueles 40 Pós Arcanos? Ache sem precisar relogar!", "¿En QUÉ alt dejé los materiales? Descúbrelo al instante sin cambiar de personaje!" },
        related = { "talents", "windows", "overview" },
        openAction = function() OpenHub("alts") end,
        settingsTab = "general",
        settingsSec = "tooltips",
    },
    {
        id = "talents",
        cat = "world",
        icon = "Interface\\Icons\\Ability_Marksmanship",
        title = { "Chromie's Talent & Spec Guide (/sc talents)", "Guia de Talentos e Build da Crona (/sc talents)", "Guía de Talentos de Cromi (/sc talents)" },
        keywords = "talents builds spec pve pvp tank healer leveling /sc talents specialization talentos build arvore especializacao",
        stateFn = function() return IsModOn("talentguide") end,
        summary = {
            "Starting at Level 10, Chromie adds an interactive role bar directly inside the official Talents (N) window (and '/sc talents') to guide you step by step across PvE, Tank, Healer, Leveling, or PvP paths!",
            "A partir do nível 10, a Crona adiciona uma barra interativa de função direto na janela oficial de Talentos (N) (e '/sc talents') para guiar cada ponto entre PvE, Tank, Healer, Upar ou PvP!",
            "Desde nivel 10, Cromi añade una barra interactiva de rol directo en la ventana oficial de Talentos (N) (y '/sc talents') para guiarte paso a paso entre PvE, Tanque, Sanador, Leveo o JcJ!",
        },
        tips = {
            { "Includes step-by-step highlights and role picks without cluttering your screen.", "Inclui dicas por função e destaques limpos na árvore nativa do jogo.", "Incluye guías por rol y avisos visuales limpios sobre tu árbol nativo." },
        },
        quirk = { "Original Chromie-curated advice made specifically for WoW Forever!", "Conselhos originais da Crona pensados especialmente para o WoW Forever!", "¡Consejos originales de Cromi pensados especialmente para WoW Forever!" },
        related = { "skillcombo", "alts" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.TalentGuideUI and scNs.TalentGuideUI.OpenRolePickerModal then scNs.TalentGuideUI:OpenRolePickerModal() end
        end,
        settingsTab = "general",
        settingsSec = "talentguide",
    },
    {
        id = "skillcombo",
        cat = "world",
        icon = "Interface\\Icons\\INV_Misc_Gear_01",
        title = { "Skill Combiner & Action Bar (/sc combo)", "Combinador de Habilidades (/sc combo)", "Combinador de Habilidades (/sc combo)" },
        keywords = "skill combo macro cast bar suggest /sc combo spells abilities",
        stateFn = function() return IsModOn("skillcombo") end,
        summary = {
            "Discover smart multi-spell macro ideas tailored to your current class and create a compact quick-cast bar or clean macros safely outside combat via '/sc combo'!",
            "Sugere combinações úteis de magias e utilitários para a sua classe e permite montar botões ou macros práticos com segurança fora de combate via '/sc combo'!",
            "Te sugiere combinaciones prácticas de hechizos para tu clase y te ayuda a crear botones o macros limpias fuera de combate mediante '/sc combo'!",
        },
        tips = {
            { "Type '/sc combo suggest' to inspect curated class ideas in seconds.", "Digite '/sc combo suggest' para ver sugestões prontas da sua classe.", "Escribe '/sc combo suggest' para ver ideas listas para tu clase." },
        },
        quirk = { "Fewer finger cramps, smoother rotations — all legal 1-click Blizzard macros!", "Menos ginástica nos dedos, só macros seguras permitidas no jogo!", "¡Menos malabares con las teclas y macros totalmente legales!" },
        related = { "talents", "quickbar" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.SkillComboUI and scNs.SkillComboUI.OpenManager then
                scNs.SkillComboUI:OpenManager()
            end
        end,
        settingsTab = "general",
        settingsSec = "skillcombo",
    },
    {
        id = "radar",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Misc_Compass_01",
        title = { "Target & Proximity Radar HUD (/sc radar)", "Radar de Proximidade e Direção (/sc radar)", "Radar de Proximidad y Dirección (/sc radar)" },
        keywords = "radar hud arrow distance spotter targets watchlist friends ally blocked nameplate seta direcao flecha distancia",
        stateFn = function() return IsModOn("radar") end,
        summary = {
            "A compact directional pill that gently alerts you with arrow, stance, and distance when Watchlist, Friends, Guildmates, Allies, or Blocked players come near — strictly filtered so hostile PvP enemies stay excluded!",
            "Uma barra compacta com seta direcional e distância avisando quando contatos da Watchlist, Amigos, Guilda, Aliados ou Evitados passam por perto — sempre filtrando hostis/PvP fora!",
            "Una barra compacta con flecha de dirección y distancia que avisa cuando gente de Watchlist, Amigos, Hermandad, Aliados o Bloqueados está cerca — excluyendo siempre enemigos hostiles!",
        },
        tips = {
            { "Left-click the pill to whisper/inspect or choose actions; click '[X]' to dismiss that sighting cleanly.", "Clique na barra para ver ações rápidas ou no '[X]' para dispensar o aviso atual.", "Pulsa en la barra para ver acciones o '[X]' para descartar el aviso." },
            { "Tune audio cooldown, categories, or Nameplate badges in Settings -> Radar & Map.", "Configure categorias, som e ícones nas placas em Configurações -> Radar e Mapa.", "Ajusta categorías, sonido e indicadores sobre placas en Ajustes -> Radar y Mapa." },
        },
        quirk = { "Only points toward verified friendly timelines — never an unfair combat tracker!", "Só aponta para linhas amigáveis permitidas — zero trapaça!", "¡Solo señala contactos amistosos permitidos — nada de rastreo indebido!" },
        related = { "watchlist", "nearby", "notifications" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.ClanSpotterHUD and scNs.ClanSpotterHUD.Toggle then scNs.ClanSpotterHUD:Toggle() end
        end,
        settingsTab = "radar",
        settingsSec = "radar",
    },
    {
        id = "keeptracking",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Misc_Flower_02",
        title = { "Keep Tracking Helper (/sc tracking)", "Manter Rastreio Automático (/sc tracking)", "Mantener Rastreo Automático (/sc tracking)" },
        keywords = "tracking herbs minerals fish hunter detect keep /sc tracking",
        stateFn = function() return IsModOn("keeptracking") end,
        summary = {
            "Stops forgetting Find Herbs, Find Minerals, Find Fish, or Hunter tracks after dying or passing through portals! Remembers your choice per character and re-enables automatically or via 1-click button.",
            "Nunca mais esqueça Localizar Ervas, Minérios, Peixes ou rastreios de Caçador ao morrer ou sair de portais! Lembra por personagem e reativa sozinho ou em 1 clique.",
            "¡Olvídate de perder Buscar Hierbas, Minerales, Peces o rastreos tras morir o cruzar portales! Lo recuerda por personaje y lo reactiva automáticamente o en 1 clic.",
        },
        tips = {
            { "Configure per character via '/sc tracking config'.", "Escolha quais feitiços manter ativos em '/sc tracking config'.", "Elige qué hechizos mantener activos con '/sc tracking config'." },
        },
        quirk = { "Because walking past three Black Lotuses with tracking off hurts my soul too!", "Passar direto por três minérios ricos sem rastreio ativo dói na alma!", "¡Pasar al lado de tres vetas ricas con el rastreo apagado me duele hasta a mí!" },
        related = { "gather", "alts" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.KeepTracking and scNs.KeepTracking.OpenPicker then scNs.KeepTracking:OpenPicker() end
        end,
        settingsTab = "radar",
        settingsSec = "keepTracking",
    },
    {
        id = "gather",
        cat = "world",
        icon = "Interface\\Icons\\Racial_Dwarf_FindTreasure",
        title = { "Collectibles Highlight (Herbs, Ore, Pools & Chests)", "Destaque de Coletáveis (Ervas, Minérios, Cardumes e Baús)", "Resaltado de Coleccionables (Hierbas, Menas, Bancos y Cofres)" },
        keywords = "gather herbs ore mining fishing pools chests treasures sparkle highlight minimap coleta ervas minerios cardumes baus cofres recoleccion bancos",
        stateFn = function() return IsModOn("gather") end,
        summary = {
            "Highlights nearby herbs, ore veins, fishing pools, and chests with a crisp sparkling halo plus a 1-click floating toggle button, pairing naturally with Keep Tracking on farming routes.",
            "Destaca ervas, veios de minério, cardumes e baús próximos com um brilho nítido e um botão flutuante de 1 clique, trabalhando junto com o Manter Rastreio nas rotas de coleta.",
            "Resalta hierbas, menas, bancos de pesca y cofres cercanos con un brillo nítido y un botón flotante de 1 clic, junto con Mantener Rastreo en tus rutas de recolección.",
        },
        tips = {
            { "Toggle anytime via the floating Sparkles button, Quick Access Bar, or Settings -> Radar & Map.", "Alterne quando quiser pelo botão flutuante de Brilho, Barra de Acesso Rápido ou em Configurações -> Radar e Mapa.", "Alterna cuando quieras desde el botón flotante de Brillo, la Barra de Acceso Rápido o en Ajustes -> Radar y Mapa." },
        },
        quirk = { "Happy herbalists, full bags!", "Bolsas cheias, cronograma feliz!", "¡Bolsas llenas, cronograma feliz!" },
        related = { "keeptracking", "flighttimes" },
        settingsTab = "radar",
        settingsSec = "gather",
    },
    {
        id = "flighttimes",
        cat = "world",
        icon = "Interface\\Icons\\Ability_Mount_Gryphon_01",
        title = { "Flight Path Timer Bar", "Cronômetro de Rota de Voo", "Temporizador de Ruta de Vuelo" },
        keywords = "flight timer taxi bar mount gryphon wind rider travel",
        stateFn = function() return IsModOn("flighttimes") end,
        summary = {
            "Learns your real flight times between taxi nodes as you travel and displays a sleek remaining countdown bar while flying so you know if there's time to grab water!",
            "Aprende os tempos reais de cada voo conforme você viaja e mostra uma barrinha com o tempo restante enquanto voa — perfeito para saber se dá tempo de buscar água!",
            "Aprende la duración real de cada vuelo al viajar y muestra una barra con el tiempo restante en el aire — ¡ideal para saber si te da tiempo a por agua!",
        },
        tips = {
            { "The first time you fly an exact route it measures; every flight after shows exact countdown!", "Na primeira viagem ele cronometra; nas próximas já mostra a contagem regressiva exata!", "¡El primer vuelo mide el trayecto y en los siguientes ya ves la cuenta atrás exacta!" },
        },
        quirk = { "Not even the Bronze Dragonflight skips flight masters — wait, actually WE fly too!", "Nem os dragões escapam de saber quanto tempo falta para pousar!", "¡Hasta a los dragones nos gusta saber cuánto falta para aterrizar!" },
        related = { "gather", "alts" },
        settingsTab = "radar",
        settingsSec = "flightTimes",
    },
    {
        id = "notifications",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Misc_Bell_01",
        title = { "Toasts & Minimap Message Previews", "Notificações e Prévias no Minimapa", "Avisos Emergentes y Previsualización" },
        keywords = "toast preview notification sound mute bell friend online queue world buff som notificacao aviso alerta sininho campana",
        summary = {
            "Keeps two clean alert layers separate: floating Toasts (Friend online, Watchlist, Boss/Buff alerts, Invites) and compact Minimap Message Previews with a 1-click Mute bell!",
            "Separa dois avisos claros: Toasts flutuantes (amigo logou, Watchlist, buffs, convites) e Prévias compactas perto do Minimapa com botão de sininho para silenciar em 1 clique!",
            "Separa dos avisos limpios: tarjetas emergentes (amigo conectado, Watchlist, beneficios, invitaciones) y vistas previas cerca del Minimapa con campanita de silencio!",
        },
        tips = {
            { "Test alerts safely anytime via '/sc toast' or '/sc preview whisper'.", "Teste os dois visuais quando quiser com '/sc toast' ou '/sc preview whisper'.", "Prueba ambos estilos cuando quieras con '/sc toast' o '/sc preview whisper'." },
        },
        quirk = { "Polite alerts whisper when needed and step out of the way in raids/PvP!", "Alertas educados aparecem só quando ajudam e saem do caminho na raide/PvP!", "¡Alertas educadas que aparecen cuando ayudan y se apartan en banda o JcJ!" },
        related = { "quickreply", "mentions", "radar" },
        settingsTab = "notifications",
        settingsSec = "toast",
    },
    {
        id = "quickbar",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_02",
        title = { "Quick Access Bar (/sc bar)", "Barra de Acesso Rápido (/sc bar)", "Barra de Acceso Rápido (/sc bar)" },
        keywords = "quickbar quick access bar toolbar chromie button horizontal vertical lock barra rapida acesso atalhos",
        stateFn = function() return IsModOn("quickbar") end,
        summary = {
            "A sleek movable mini-bar hosting 1-click shortcuts to Social, Chat, Guild, Group, Alts, Nearby, plus a fixed Chromie medallion (Left-click opens this chat anytime; Shift+Click or Right-click toggles auto-tips!).",
            "Uma barrinha móvel elegante com atalhos de 1 clique para Social, Chat, Guilda, Grupo, Alts e Cercanos, além do botão fixo da Crona (Clique esquerdo abre este chat na hora; Shift+Clique ou Clique direito alterna as dicas!).",
            "Una barra móvil elegante con accesos rápidos a Social, Chat, Hermandad, Grupo y Alts, más el botón fijo de Cromi (Clic izquierdo abre este chat al instante; Shift+Clic o Clic derecho alterna los consejos!).",
        },
        tips = {
            { "Right-click any grip edge to rotate Horizontal/Vertical, Lock position, or pick which buttons show.", "Clique direito na barra para girar Horizontal/Vertical, travar posição ou personalizar ícones.", "Clic derecho para girar Horizontal/Vertical, bloquear posición o personalizar botones." },
        },
        quirk = { "Basically your Bronze-Flight control deck!", "Praticamente o painel de comando da revoada bronze!", "¡Básicamente tu panel de control del Vuelo Bronce!" },
        related = { "chromie", "themes" },
        settingsTab = "overview",
        settingsSec = "quickbar",
    },
    {
        id = "themes",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Misc_Gem_Topaz_02",
        title = { "Visual Themes, Font Size ('Aa') & Moving Windows", "Temas Visuais, Fonte ('Aa') e Mover Janelas", "Temas Visuales, Fuente ('Aa') y Mover Ventanas" },
        keywords = "theme obsidian blizzard native dark gold colors drag move resize Aa resetpos /sc text tema fonte tamanho cor arrastar mover idioma language portugues english espanol",
        summary = {
            "Pick Blizzard Classic, Obsidian Dark, or Modern Native — applies live across every window without reloading! Plus independent 'Aa' text sizing and smooth drag on headers, titles, and backgrounds.",
            "Alterne ao vivo entre Clássico da Blizzard, Obsidiana Escuro ou Nativo Moderno sem nem dar /reload! E ajuste a fonte 'Aa' independente da escala do WoW.",
            "Cambia en vivo entre Clásico, Obsidiana Oscuro o Nativo Moderno sin reiniciar! Además de tamaño de letra 'Aa' propio y arrastre cómodo desde encabezados o fondos.",
        },
        tips = {
            { "Every SocialCentral window drags from its header or card background. Ever lost a frame off-screen? Run '/sc resetpos'!", "Qualquer janela do SocialCentral pode ser arrastada pelo cabeçalho ou fundo. Sumiu alguma janela? Use '/sc resetpos'!", "Todas las ventanas se arrastran desde el encabezado o fondo. ¿Se perdió alguna? Usa '/sc resetpos'!" },
        },
        quirk = { "Obsidian-Bronze looks pretty sharp even next to my pocket watch, right?", "O estilo Obsidiana-Bronze combina até com o meu relógio de bolso!", "¡El estilo Obsidiana-Bronce queda genial hasta con mi reloj de bolsillo!" },
        related = { "quickstart", "troubleshooting", "overview" },
        openAction = function()
            local scNs = G.GetMainNs()
            if scNs and scNs.Theme and scNs.Theme.ShowThemeWelcomePicker then scNs.Theme:ShowThemeWelcomePicker(true) end
        end,
        settingsTab = "general",
        settingsSec = "theme",
    },
    {
        id = "backup",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Misc_Bag_10",
        title = { "Export, Import & Blizzard Policy Safety", "Backup, Exportar Dados e Segurança da Conta", "Copia de Seguridad y Seguridad de Cuenta" },
        keywords = "export import backup privacy safe ban taint blizzard policy addon privacidade seguranca seguro conta exportar",
        summary = {
            "Back up Watchlist, Favorites, Notes, and Chat Folders safely anytime via '/sc export'. Everything follows Blizzard's UI Policy 100%: zero automation, zero forbidden scans, zero BattleTag storage.",
            "Exporte sua Watchlist, Favoritos, Notas e Pastas com '/sc export'. E fique tranquilo: 100% dentro das regras oficiais — zero automação, zero varreduras proibidas, zero dados sensíveis em disco.",
            "Haz copias de Watchlist, Favoritos, Notas y Carpetas con '/sc export'. Y descansa tranquilo: 100% conforme a las normas — cero automatización, cero escaneos prohibidos, cero datos sensibles en disco.",
        },
        tips = {
            { "Find Export / Import buttons anytime in Settings -> General & Tools -> Data & Backup.", "Encontre Exportar / Importar sempre em Configurações -> Geral e Ferramentas.", "Encuentra Exportar / Importar en Ajustes -> General y Herramientas." },
        },
        quirk = { "Keeping your account safe is rule number zero in EVERY timeline!", "Manter sua conta 100% segura é a regra número zero em TODAS as linhas do tempo!", "¡Mantener tu cuenta segura es la regla número cero en TODAS las líneas temporales!" },
        related = { "social", "watchlist", "troubleshooting" },
        settingsTab = "general",
        settingsSec = "data",
    },
    {
        id = "troubleshooting",
        cat = "ui",
        icon = "Interface\\Icons\\INV_Gizmo_KhoriumPowerCore",
        title = { "Troubleshooting: Missing Window, Dragging or Prompts", "Solução Rápida: Janela Sumiu, Arraste ou Dicas", "Solución Rápida: Ventana Perdida, Arrastre o Avisos" },
        keywords = "help problem bug missing lost window offscreen reset stuck drag frozen reload restart sumiu arrastar mover travou reiniciar perdida arrastrar",
        summary = {
            "Something acting funny or scrolled off-screen? Most issues solve in 5 seconds: reset positions, switch chat mode, check combat pause, or try '/reload' (new textures need a full game restart).",
            "Alguma janela sumiu da tela ou algo pareceu estranho? Quase tudo se resolve em segundos: resetar posições, checar se está em combate, dar '/reload' ou conferir o botão da Crona!",
            "¿Se perdió una ventana o algo actúa raro? Casi todo se resuelve en segundos: restablecer posiciones, esperar al fin del combate, hacer '/reload' o revisar Ajustes!",
        },
        tips = {
            { "Missing window or off-screen? Run '/sc resetpos' (resets all standalone frame positions cleanly).", "Janela sumiu da tela? Use '/sc resetpos' para centralizar tudo de novo!", "¿Ventana fuera de pantalla? Usa '/sc resetpos' para devolverla al centro!" },
            { "SC Chat not moving? Check its top Padlock icon — it might be set to Position Locked or Fully Locked!", "SC Chat não arrasta? Confira o ícone do Cadeado no topo — ele pode estar travado!", "¿SC Chat no se mueve? Mira el Candado superior — quizá está bloqueado!" },
            { "Chromie paused mid-sentence? Automatic guides always step back during combat and resume ~2.5s after!", "A Crona sumiu na hora da luta? Eu sempre pauso em combate e volto logo depois que a poeira baixa!", "¿Cromi desapareció en combate? Siempre me aparto durante las peleas y regreso justo después!" },
        },
        quirk = { "No timeline glitch survives '/sc resetpos' and a cup of conjured water!", "Nenhum bug temporal resiste a um '/sc resetpos'!", "¡Ningún fallo temporal resiste un buen '/sc resetpos'!" },
        related = { "chromie", "themes", "quickreply", "commands" },
        settingsTab = "general",
        settingsSec = "theme",
    },
}

local TOPIC_INDEX = {}
for _, tp in ipairs(G.TOPICS) do
    TOPIC_INDEX[tp.id] = tp
end

local DIRECT_ALIASES = {
    overview = "overview", overview_header_help = "overview",
    mainframe = "overview", welcome = "overview",
    quickstart = "quickstart", setup = "quickstart",
    commands = "commands", slash = "commands", help = "commands",
    windows = "windows", embed = "windows", sidetabs = "windows",
    chromie = "chromie", guides = "chromie", tutorial = "chromie", guide = "chromie",
    quick_reply = "quickreply", quickreply = "quickreply", qr = "quickreply",
    winprompt_quickreplyfade = "quickreply", winprompt_dungeonchat = "quickreply",
    quick_reply_fade_prompt = "quickreply", winprompt_quickreply = "quickreply",
    conversations = "conversations", conversations_help = "conversations",
    chat = "conversations", rooms = "conversations", folders = "conversations",
    notes = "notes", personalnotes = "notes", reminders = "notes",
    mentions = "mentions", keywords = "mentions", winprompt_mentions = "mentions",
    officialchat = "officialchat", copychat = "officialchat", winprompt_otheraddonchat = "officialchat",
    worldbubbles = "worldbubbles", bubbles = "worldbubbles", winprompt_worldbubbles = "worldbubbles",
    combatlog = "combatlog", combat_log_help = "combatlog", combat_log_win = "combatlog",
    winprompt_combatlog = "combatlog", addons = "combatlog", logs = "combatlog",
    spamshield = "spamshield", antispam = "spamshield", spam = "spamshield", winprompt_antispam = "spamshield",
    social = "social", friends = "social", bnet = "social", card = "social",
    watchlist = "watchlist", who = "watchlist", watch = "watchlist",
    nearby = "nearby",
    socialmemory = "socialmemory", history = "socialmemory", trades = "socialmemory", memory = "socialmemory",
    clan = "clan", guild = "clan", diplomacy = "clan", ally = "clan", alliance = "clan", events = "clan",
    lfg = "lfg", bulletin = "lfg",
    group = "group", runs = "group", dungeon = "group", dungeons = "group", buffs = "group",
    lootroll = "lootroll", roll = "lootroll", rolls = "lootroll",
    loottracker = "loottracker", drops = "loottracker", heldloot = "loottracker",
    alts = "alts", alts_tab_help = "alts", vault = "alts", recipes = "alts", mail = "alts", character = "alts",
    talents = "talents", talent = "talents", build = "talents", spec = "talents",
    skillcombo = "skillcombo", combo = "skillcombo", macro = "skillcombo",
    radar = "radar", spotter = "radar",
    keeptracking = "keeptracking", keep_tracking_help = "keeptracking", tracking = "keeptracking",
    gather = "gather", gatherhighlight = "gather",
    flighttimes = "flighttimes", flight = "flighttimes",
    notifications = "notifications", toasts = "notifications", msgpreview = "notifications", previews = "notifications",
    quickbar = "quickbar", bar = "quickbar",
    themes = "themes", theme = "themes", appearance = "themes", textsize = "themes", drag = "themes",
    backup = "backup", export = "backup", import = "backup", privacy = "backup",
    troubleshooting = "troubleshooting", resetpos = "troubleshooting", bug = "troubleshooting",
}

local function ScoreField(hay, tokens, weight)
    if type(hay) ~= "string" or hay == "" then
        return 0
    end
    local score = 0
    for i = 1, #tokens do
        local tok = tokens[i]
        if #tok >= 2 then
            local pos = hay:find(tok, 1, true)
            if pos then
                if pos == 1 or hay:sub(pos - 1, pos - 1) == " " then
                    score = score + weight
                else
                    score = score + (weight * 0.6)
                end
            end
        end
    end
    return score
end

function G.GetTopicById(id)
    return id and TOPIC_INDEX[id] or nil
end

function G.ResolveTopicHint(rawHint)
    if type(rawHint) ~= "string" or rawHint == "" then
        return nil
    end
    local clean = G.Normalize(rawHint)
    if clean == "" then
        return nil
    end
    local noPrompt = clean:gsub("^prompt_", "")
    if DIRECT_ALIASES[noPrompt] then
        return G.GetTopicById(DIRECT_ALIASES[noPrompt])
    end
    for tok in noPrompt:gmatch("%S+") do
        if DIRECT_ALIASES[tok] then
            return G.GetTopicById(DIRECT_ALIASES[tok])
        end
    end
    return nil
end

function G.SearchSlashCommands(norm, tokens)
    local scNs = G.GetMainNs()
    local cat = scNs and scNs.SLASH_COMMAND_CATALOG
    local L = scNs and scNs.L
    if type(cat) ~= "table" then
        return {}
    end
    local wantSlash = (norm:sub(1, 1) == "/") or (norm:find("comando", 1, true) ~= nil) or (norm:find("command", 1, true) ~= nil) or (norm:find("slash", 1, true) ~= nil)
    local toks = tokens or {}
    if #toks == 0 then
        for w in norm:gmatch("%S+") do
            if #w >= 2 then
                toks[#toks + 1] = w
            end
        end
    end
    local hits = {}
    for _, row in ipairs(cat) do
        if row.helpCmd then
            local desc = (row.helpDescKey or row.descKey or "")
            local trDesc = (L and desc ~= "" and L[desc]) or desc
            local hay = G.Normalize((row.cmd or "") .. " " .. (row.sub or "") .. " " .. trDesc .. " " .. table.concat(row.aliases or {}, " "))
            local score = 0
            if wantSlash and norm == "/sc" then
                score = 1
            else
                for _, tok in ipairs(toks) do
                    local cleanT = tok:gsub("^/", "")
                    if #cleanT >= 2 and hay:find(cleanT, 1, true) then
                        score = score + 5
                    end
                end
            end
            if score > 0 then
                hits[#hits + 1] = { cmd = row.helpCmd, desc = trDesc, score = score }
            end
        end
    end
    table.sort(hits, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return tostring(a.cmd) < tostring(b.cmd)
    end)
    local out = {}
    for i = 1, math.min(#hits, 5) do
        out[i] = hits[i]
    end
    return out
end

local CHATTY_GREETINGS = {
    ["oi"] = true, ["ola"] = true, ["eae"] = true, ["eai"] = true, ["hi"] = true,
    ["hey"] = true, ["hello"] = true, ["hola"] = true, ["bom dia"] = true,
    ["boa tarde"] = true, ["boa noite"] = true, ["good morning"] = true,
    ["buenos dias"] = true, ["buenas"] = true, ["tudo bem"] = true, ["td bem"] = true,
}

local CHATTY_THANKS = {
    ["obrigado"] = true, ["obrigada"] = true, ["valeu"] = true, ["vlw"] = true,
    ["thanks"] = true, ["thank you"] = true, ["ty"] = true, ["gracias"] = true,
}

function G.Query(rawInput)
    local norm = G.Normalize(rawInput)
    if norm == "" then
        return { kind = "topic", topic = G.GetTopicById("overview"), related = G.GetTopicById("overview").related }
    end

    if CHATTY_GREETINGS[norm] then
        return {
            kind = "chat",
            title = G.Pick("Hey there! Great timing!", "Opa, olá! Chegou na hora certa!", "¡Hola! ¡Justo a tiempo!"),
            summary = G.Pick(
                "What would you like to check inside SocialCentral? Ask me anything by name, type a '/sc' command, or pick one of the popular topics below!",
                "O que você quer descobrir ou ajustar no SocialCentral hoje? Pode perguntar com suas palavras, digitar um comando '/sc' ou clicar em um dos atalhos abaixo!",
                "¿Qué quieres descubrir o configurar hoy en SocialCentral? Pregúntame con tus palabras, escribe un comando '/sc' o elige un tema abajo."
            ),
            related = { "quickstart", "quickreply", "alts", "radar", "commands" },
        }
    end

    if CHATTY_THANKS[norm] then
        return {
            kind = "chat",
            title = G.Pick("Anytime! See you across the timelines!", "Por nada! Nos vemos nas linhas do tempo!", "¡De nada! ¡Nos vemos en las líneas temporales!"),
            summary = G.Pick(
                "My pocket watch never runs out of sand when it comes to helping you. Just ask whenever another question pops up!",
                "Meu relógio de bolso nunca fica sem areia quando o assunto é ajudar. Sempre que pintar outra dúvida, é só chamar!",
                "¡Mi reloj de arena siempre tiene tiempo para ayudarte! Vuelve a preguntarme cuando quieras."
            ),
            related = { "overview", "quickbar", "chromie" },
        }
    end

    -- Exact topic ID or direct hint match first
    local direct = G.ResolveTopicHint(norm)
    if direct and not norm:find(" ", 1, true) then
        return { kind = "topic", topic = direct, related = direct.related, slashHits = G.SearchSlashCommands(norm) }
    end

    local tokens = {}
    for w in norm:gmatch("%S+") do
        if not STOP_WORDS[w] and #w >= 2 then
            tokens[#tokens + 1] = w
        end
    end
    if #tokens == 0 then
        for w in norm:gmatch("%S+") do
            if #w >= 2 then
                tokens[#tokens + 1] = w
            end
        end
    end

    local scored = {}
    for _, tp in ipairs(G.TOPICS) do
        local tTitle = G.Normalize(G.Pick(tp.title[1], tp.title[2], tp.title[3]))
        local tAllTitles = G.Normalize(tp.title[1] .. " " .. tp.title[2] .. " " .. tp.title[3])
        local tKw = G.Normalize(tp.keywords or "")
        local tSum = G.Normalize(G.Pick(tp.summary[1], tp.summary[2], tp.summary[3]))
        local s = 0
        if tTitle:find(norm, 1, true) or tKw:find(norm, 1, true) then
            s = s + 28
        end
        s = s + ScoreField(tTitle, tokens, 12)
        s = s + ScoreField(tAllTitles, tokens, 7)
        s = s + ScoreField(tKw, tokens, 8)
        s = s + ScoreField(tSum, tokens, 3)
        if direct and direct.id == tp.id then
            s = s + 16
        end
        if s > 0 then
            scored[#scored + 1] = { topic = tp, score = s }
        end
    end
    table.sort(scored, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return tostring(a.topic.id) < tostring(b.topic.id)
    end)

    local slashHits = G.SearchSlashCommands(norm, tokens)
    if #scored > 0 and scored[1].score >= 8 then
        local top = scored[1].topic
        local alts = {}
        for i = 2, math.min(#scored, 4) do
            alts[#alts + 1] = scored[i].topic.id
        end
        if #alts == 0 and type(top.related) == "table" then
            alts = top.related
        end
        return { kind = "topic", topic = top, related = alts, slashHits = slashHits }
    end

    if #slashHits > 0 then
        local cmdTopic = G.GetTopicById("commands")
        return { kind = "topic", topic = cmdTopic, related = { "overview", "troubleshooting" }, slashHits = slashHits }
    end

    local suggestions = {}
    for i = 1, math.min(#scored, 3) do
        suggestions[#suggestions + 1] = scored[i].topic.id
    end
    if #suggestions == 0 then
        suggestions = { "overview", "quickreply", "alts", "radar", "commands" }
    end
    return {
        kind = "fallback",
        query = rawInput,
        suggestions = suggestions,
    }
end
