local _, ns = ...

local Compat = ns.Compat
local Safe = ns.Safe
local LOD_FOLDER = "SocialCentral_Talents"
local TalentGuideUIProxy = {}
ns.TalentGuideUI = TalentGuideUIProxy

local function IsTalentGuideEnabled()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("talents") then
        return false
    end
    local s = ns.db and ns.db.settings
    if s and s.talentGuideEnabled == false then
        return false
    end
    return true
end

local function IsFrameShownSafe(fr)
    if not fr then return false end
    if Safe and Safe.MethodBool then
        if Safe.MethodBool(fr, "IsForbidden") then return false end
        return Safe.MethodBool(fr, "IsShown")
    end
    if fr.IsForbidden then
        local okF, forb = pcall(fr.IsForbidden, fr)
        if okF and forb then return false end
    end
    if fr.IsShown then
        local okS, sh = pcall(fr.IsShown, fr)
        return okS and sh == true
    end
    return false
end

local function LoadTalents(cb, silent, queueSuffix)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
        if type(cb) == "function" then cb() end
        return true
    end
    return ns:LoadOnDemandModule(LOD_FOLDER, function()
        if ns.TalentGuide and ns.TalentGuide.InvalidateCache then
            ns.TalentGuide:InvalidateCache()
        end
        if type(cb) == "function" then cb() end
    end, { silent = silent == true, queueKey = ":talents" .. (queueSuffix or "") })
end

function TalentGuideUIProxy:OpenRolePickerModal()
    LoadTalents(function()
        if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.OpenRolePickerModal then
            ns.TalentGuideUI:OpenRolePickerModal()
        end
    end, false, ":picker")
end

function TalentGuideUIProxy:RefreshOfficialWindow()
    if not IsTalentGuideEnabled() then return end
    if IsFrameShownSafe(_G.PlayerSpellsFrame) then
        LoadTalents(function()
            if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.RefreshOfficialWindow then
                ns.TalentGuideUI:RefreshOfficialWindow()
            end
        end, true, ":refresh")
    end
end

function TalentGuideUIProxy:ShowLevel10Welcome(force)
    if (not force) and not IsTalentGuideEnabled() then return end
    LoadTalents(function()
        if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.ShowLevel10Welcome then
            ns.TalentGuideUI:ShowLevel10Welcome(force)
        end
    end, false, ":lvl10")
end

function TalentGuideUIProxy:ShowOpenMenuGuide(force)
    if (not force) and not IsTalentGuideEnabled() then return end
    LoadTalents(function()
        if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.ShowOpenMenuGuide then
            ns.TalentGuideUI:ShowOpenMenuGuide(force)
        end
    end, false, ":guide")
end

local bootOwner = {}
local hookedSpells = false
local function HookPlayerSpellsFrame()
    if hookedSpells then return end
    local psf = _G.PlayerSpellsFrame
    if psf and psf.HookScript then
        if Safe and Safe.MethodBool and Safe.MethodBool(psf, "IsForbidden") then
            return
        end
        hookedSpells = true
        psf:HookScript("OnShow", function()
            if not IsTalentGuideEnabled() then
                return
            end
            LoadTalents(function()
                if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.RefreshOfficialWindow then
                    ns.TalentGuideUI:RefreshOfficialWindow()
                end
            end, true, ":refresh")
        end)
        if IsFrameShownSafe(psf) and IsTalentGuideEnabled() then
            LoadTalents(function()
                if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.RefreshOfficialWindow then
                    ns.TalentGuideUI:RefreshOfficialWindow()
                end
            end, true, ":refresh")
        end
    end
end

ns.RegisterEvent(bootOwner, "ADDON_LOADED", function(_, _, loaded)
    if loaded == "Blizzard_PlayerSpells" or loaded == "Blizzard_ClassTalentUI" or loaded == "Blizzard_TalentUI" then
        HookPlayerSpellsFrame()
    end
end)
ns.RegisterEvent(bootOwner, "PLAYER_ENTERING_WORLD", function()
    HookPlayerSpellsFrame()
end)
ns.RegisterEvent(bootOwner, "PLAYER_LEVEL_UP", function(_, _, newLvl)
    local lvl = (Safe and Safe.Number) and Safe.Number(newLvl) or nil
    if lvl == 10 and IsTalentGuideEnabled() then
        LoadTalents(function()
            if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.ShowLevel10Welcome then
                ns.TalentGuideUI:ShowLevel10Welcome(false)
            end
        end, true, ":lvl10")
    end
end)
