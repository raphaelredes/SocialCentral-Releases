local _, ns = ...

local Compat = ns.Compat
local LOD_FOLDER = "SocialCentral_Combos"
local SkillComboUIProxy = {}
ns.SkillComboUI = SkillComboUIProxy

local function HasSavedCombos()
    local combos = (ns.SkillCombo and ns.SkillCombo.GetCombos) and ns.SkillCombo:GetCombos() or nil
    if type(combos) == "table" and #combos > 0 then
        return true
    end
    return false
end

local function LoadCombosUI(cb, silent, queueSuffix)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
        if type(cb) == "function" then cb() end
        return true
    end
    return ns:LoadOnDemandModule(LOD_FOLDER, cb, { silent = silent == true, queueKey = ":combos" .. (queueSuffix or "") })
end

function SkillComboUIProxy:OpenManager(opts)
    LoadCombosUI(function()
        if ns.SkillComboUI and ns.SkillComboUI ~= SkillComboUIProxy and ns.SkillComboUI.OpenManager then
            ns.SkillComboUI:OpenManager(opts)
        end
    end, false, ":mgr")
end

function SkillComboUIProxy:RefreshComboBar()
    if HasSavedCombos() then
        LoadCombosUI(function()
            if ns.SkillComboUI and ns.SkillComboUI ~= SkillComboUIProxy and ns.SkillComboUI.RefreshComboBar then
                ns.SkillComboUI:RefreshComboBar()
            end
        end, true, ":bar")
    end
end

function SkillComboUIProxy:SyncAll()
    if HasSavedCombos() then
        LoadCombosUI(function()
            if ns.SkillComboUI and ns.SkillComboUI ~= SkillComboUIProxy and ns.SkillComboUI.SyncAll then
                ns.SkillComboUI:SyncAll()
            end
        end, true, ":sync")
    end
end

local bootOwner = {}
ns.RegisterEvent(bootOwner, "PLAYER_ENTERING_WORLD", function()
    ns.UnregisterEvent(bootOwner, "PLAYER_ENTERING_WORLD")
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("skillcombo") then
        return
    end
    if HasSavedCombos() and C_Timer and C_Timer.After then
        C_Timer.After(3.5, function()
            if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
                return
            end
            if Compat and Compat.IsAddonModuleLoaded and not Compat.IsAddonModuleLoaded("skillcombo") then
                return
            end
            if HasSavedCombos() then
                LoadCombosUI(function()
                    if ns.SkillComboUI and ns.SkillComboUI ~= SkillComboUIProxy and ns.SkillComboUI.SyncAll then
                        ns.SkillComboUI:SyncAll()
                    end
                end, true, ":sync")
            end
        end)
    end
end)
