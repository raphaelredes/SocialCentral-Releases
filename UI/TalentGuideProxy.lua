local _, ns = ...

local Compat = ns.Compat
local Safe = ns.Safe
local LOD_FOLDER = "SocialCentral_Talents"
local TalentGuideUIProxy = {}
ns.TalentGuideUI = TalentGuideUIProxy

local function LoadTalents(cb, silent)
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
        if type(cb) == "function" then cb() end
        return true
    end
    return ns:LoadOnDemandModule(LOD_FOLDER, function()
        if ns.TalentGuide and ns.TalentGuide.InvalidateCache then
            ns.TalentGuide:InvalidateCache()
        end
        if type(cb) == "function" then cb() end
    end, { silent = silent == true, queueKey = ":talents" })
end

function TalentGuideUIProxy:OpenRolePickerModal()
    LoadTalents(function()
        if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.OpenRolePickerModal then
            ns.TalentGuideUI:OpenRolePickerModal()
        end
    end)
end

function TalentGuideUIProxy:RefreshOfficialWindow()
    if _G.PlayerSpellsFrame and _G.PlayerSpellsFrame.IsShown and _G.PlayerSpellsFrame:IsShown() then
        LoadTalents(function()
            if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.RefreshOfficialWindow then
                ns.TalentGuideUI:RefreshOfficialWindow()
            end
        end, true)
    end
end

function TalentGuideUIProxy:ShowLevel10Welcome(force)
    LoadTalents(function()
        if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.ShowLevel10Welcome then
            ns.TalentGuideUI:ShowLevel10Welcome(force)
        end
    end)
end

function TalentGuideUIProxy:ShowOpenMenuGuide(force)
    LoadTalents(function()
        if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.ShowOpenMenuGuide then
            ns.TalentGuideUI:ShowOpenMenuGuide(force)
        end
    end)
end

local bootOwner = {}
local hookedSpells = false
local function HookPlayerSpellsFrame()
    if hookedSpells then return end
    local psf = _G.PlayerSpellsFrame
    if psf and psf.HookScript then
        hookedSpells = true
        psf:HookScript("OnShow", function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            LoadTalents(function()
                if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.RefreshOfficialWindow then
                    ns.TalentGuideUI:RefreshOfficialWindow()
                end
            end, true)
        end)
        if psf.IsShown and psf:IsShown() and not (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled()) then
            LoadTalents(function()
                if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.RefreshOfficialWindow then
                    ns.TalentGuideUI:RefreshOfficialWindow()
                end
            end, true)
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
    if lvl == 10 and not (Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled()) then
        LoadTalents(function()
            if ns.TalentGuideUI and ns.TalentGuideUI ~= TalentGuideUIProxy and ns.TalentGuideUI.ShowLevel10Welcome then
                ns.TalentGuideUI:ShowLevel10Welcome(false)
            end
        end, true)
    end
end)
