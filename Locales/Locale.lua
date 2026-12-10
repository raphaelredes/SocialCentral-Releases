local _, ns = ...

-- Trilingual localization core:
--   English (enUS/enGB built-in zero-overhead fallback)
--   Portuguese (ptBR/ptPT) & Spanish (esES/esMX) loaded on demand via dedicated packs.
-- Respects the player's chosen language/textLocale in World of Warcraft Options.
local fallbackMemoCount = 0
local L = setmetatable({}, {
    __index = function(tbl, key)
        if type(key) ~= "string" then
            return key
        end
        local mapped = key
        if key:find("lan", 1, true) or key:find("LAN", 1, true) then
            mapped = key
                :gsub("%f[%w]Clans%f[%W]", "Guilds")
                :gsub("%f[%w]Clan%f[%W]", "Guild")
                :gsub("%f[%w]CLANS%f[%W]", "GUILDS")
                :gsub("%f[%w]CLAN%f[%W]", "GUILD")
                :gsub("%f[%w]clans%f[%W]", "guilds")
                :gsub("%f[%w]clan%f[%W]", "guild")
        end
        if #key <= 140 and fallbackMemoCount < 2500 then
            fallbackMemoCount = fallbackMemoCount + 1
            rawset(tbl, key, mapped)
        end
        return mapped
    end,
})

ns.L = L

local locale = (GetLocale and GetLocale()) or "enUS"
local textOpt = (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("textLocale")) or (GetCVar and GetCVar("textLocale"))
if type(textOpt) == "string" and textOpt ~= "" and textOpt ~= "system" then
    locale = textOpt
end

ns.detectedLocale = locale
ns.langOverridden = false
local charLang = type(SocialCentralCharDB) == "table"
    and SocialCentralCharDB.useCharProfile == true
    and type(SocialCentralCharDB.settings) == "table"
    and SocialCentralCharDB.settings.language
local langPref = (charLang == "enUS" or charLang == "ptBR" or charLang == "esES") and charLang
    or (type(SocialCentralDB) == "table" and type(SocialCentralDB.settings) == "table" and SocialCentralDB.settings.language)
if langPref == "enUS" or langPref == "ptBR" or langPref == "esES" then
    locale = langPref
    ns.langOverridden = true
end

ns.activeLocale = locale
if locale == "ptBR" or locale == "ptPT" then
    ns.activeLangLabel = "Português"
elseif locale == "esES" or locale == "esMX" then
    ns.activeLangLabel = "Español"
else
    ns.activeLangLabel = "English"
end

local function LoadLocalePack(addonFolder)
    if _G then
        _G["SocialCentralLocaleBridge"] = L
    end
    local loader = (C_AddOns and C_AddOns.LoadAddOn) or (_G and _G.LoadAddOn)
    if type(loader) == "function" then
        local ok, loaded, reason = pcall(loader, addonFolder)
        if (not ok or not loaded) and reason == "DISABLED" then
            local enabler = (C_AddOns and C_AddOns.EnableAddOn) or (_G and _G.EnableAddOn)
            if type(enabler) == "function" then
                local pName = UnitName and UnitName("player")
                if (not issecretvalue or not issecretvalue(pName)) and type(pName) == "string" and pName ~= "" then
                    pcall(enabler, addonFolder, pName)
                end
                pcall(enabler, addonFolder)
                pcall(loader, addonFolder)
            end
        end
    end
    if _G then
        _G["SocialCentralLocaleBridge"] = nil
    end
end

if locale == "ptBR" or locale == "ptPT" then
    LoadLocalePack("SocialCentral_Locale_ptBR")
elseif locale == "esES" or locale == "esMX" then
    LoadLocalePack("SocialCentral_Locale_esES")
else
    L["Need (Roll)"] = "Need"
    L["RollBtnNeed"] = "Need"
    L["RollBtnGreed"] = "Greed"
    L["RollBtnDE"] = "DE"
    L["ImportantShort"] = "Imp"
    L["ChromieResume1"] = "Now, where were we? Oh, right — right here!"
    L["ChromieResume2"] = "Whew, what a fight! Picking up right where we left off:"
    L["ChromieResume3"] = "The timelines have settled! Let's see, we were right here:"
    L["ChromieResume4"] = "Time-out complete! Continuing our tour:"
    L["ChromieResume5"] = "Back in timeline sync! Picking up right here:"
    L["ChromieResume6"] = "Sands of time aligned again! Continuing from here:"
    L["ChromieResume7"] = "Battle handled! Let's jump right back in:"
    L["ChromieResume8"] = "Temporal anchor restored! Right where we stopped:"
    L["ChromieFlavor1"] = "Time flies when you're having fun!"
    L["ChromieFlavor2"] = "Wait, have we met before... or tomorrow?"
    L["ChromieFlavor3"] = "Keeping an eye on the timeline!"
    L["ChromieFlavor4"] = "Every second in the hourglass counts!"
    L["ChromieFlavor5"] = "Ooh, my hourglass is tingling — ready when you are!"
    L["ChromieFlavor6"] = "No rushing the sands, we've got all the time in Azeroth!"
    L["ChromieTourAsk1"] = "Hey there! Want a 15-second look around %s?"
    L["ChromieTourAsk2"] = "Ooh, %s is open! Care for a quick bronze-flight tour?"
    L["ChromieTourAsk3"] = "First time visiting %s? I can point out the best tricks!"
    L["QuickBarOffTag"] = "OFF"
end
