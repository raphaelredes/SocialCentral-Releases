local _, ns = ...

local Compat = ns.Compat
local LOD_FOLDER = "SocialCentral_LootUI"

local LootRollUIProxy = {}
local LootTrackerUIProxy = {}
ns.LootRollUI = LootRollUIProxy
ns.LootTrackerUI = LootTrackerUIProxy

local function IsLootFeatureActive()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if Compat and Compat.IsAddonModuleLoaded and not (Compat.IsAddonModuleLoaded("lootroll") or Compat.IsAddonModuleLoaded("loottracker")) then
        return false
    end
    local s = ns.db and ns.db.settings
    if not s then
        return true
    end
    if s.lootRollHelperEnabled == true or s.lootTrackerEnabled == true or s.lootRollTrackChatRolls ~= false then
        return true
    end
    local answered = (ns.IsAccountTutorialShown and ns:IsAccountTutorialShown("lootRollPromptAnswered"))
        or (s.lootRollPromptAnswered == true)
    return not answered
end

local function IsLootRelevantNow()
    if not IsLootFeatureActive() then
        return false
    end
    if Compat and Compat.IsInGroup and Compat.IsInGroup() then
        return true
    end
    if IsInInstance then
        local ok, inInst = pcall(IsInInstance)
        if ok and inInst == true then
            return true
        end
    end
    if ns.LootRoll and ns.LootRoll.GetActiveCount and (ns.LootRoll:GetActiveCount() or 0) > 0 then
        return true
    end
    return false
end

local function LoadLootUI(cb, silent, queueSuffix)
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return false
    end
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
        if type(cb) == "function" then cb() end
        return true
    end
    return ns:LoadOnDemandModule(LOD_FOLDER, cb, { silent = silent == true, queueKey = ":loot" .. (queueSuffix or "") })
end

function LootRollUIProxy:OpenResultsWindow(arg)
    LoadLootUI(function()
        if ns.LootRollUI and ns.LootRollUI ~= LootRollUIProxy and ns.LootRollUI.OpenResultsWindow then
            ns.LootRollUI:OpenResultsWindow(arg)
        end
    end, false, ":results")
end

function LootRollUIProxy:ToggleResultsWindow(arg)
    LoadLootUI(function()
        if ns.LootRollUI and ns.LootRollUI ~= LootRollUIProxy and ns.LootRollUI.ToggleResultsWindow then
            ns.LootRollUI:ToggleResultsWindow(arg)
        end
    end, false, ":toggle")
end

function LootRollUIProxy:ShowActiveRollCard(arg)
    LoadLootUI(function()
        if ns.LootRollUI and ns.LootRollUI ~= LootRollUIProxy and ns.LootRollUI.ShowActiveRollCard then
            ns.LootRollUI:ShowActiveRollCard(arg)
        end
    end, true, ":card")
end

function LootRollUIProxy:SyncResultsButton()
    if IsLootRelevantNow() then
        LoadLootUI(nil, true, ":preload")
    end
end

function LootRollUIProxy:SyncCardLockVisual()
    -- No-op until loaded.
end

function LootRollUIProxy:SyncOfficialRollBarVisibility()
    if IsLootRelevantNow() then
        LoadLootUI(nil, true, ":preload")
    end
end

function LootRollUIProxy:ToggleResultsButtonVisibility()
    LoadLootUI(function()
        if ns.LootRollUI and ns.LootRollUI ~= LootRollUIProxy and ns.LootRollUI.ToggleResultsButtonVisibility then
            ns.LootRollUI:ToggleResultsButtonVisibility()
        end
    end, false, ":results_btn")
end

function LootTrackerUIProxy:OpenWindow()
    LoadLootUI(function()
        if ns.LootTrackerUI and ns.LootTrackerUI ~= LootTrackerUIProxy and ns.LootTrackerUI.OpenWindow then
            ns.LootTrackerUI:OpenWindow()
        end
    end, false, ":tracker_open")
end

function LootTrackerUIProxy:CloseWindow()
    -- Nothing open until loaded.
end

function LootTrackerUIProxy:ToggleWindow()
    LoadLootUI(function()
        if ns.LootTrackerUI and ns.LootTrackerUI ~= LootTrackerUIProxy and ns.LootTrackerUI.ToggleWindow then
            ns.LootTrackerUI:ToggleWindow()
        end
    end, false, ":tracker_toggle")
end

function LootTrackerUIProxy:Refresh(arg)
    if IsLootRelevantNow() then
        LoadLootUI(function()
            if ns.LootTrackerUI and ns.LootTrackerUI ~= LootTrackerUIProxy and ns.LootTrackerUI.Refresh then
                ns.LootTrackerUI:Refresh(arg)
            end
        end, true, ":tracker_refresh")
    end
end

function LootTrackerUIProxy:SetCompactMode(arg)
    LoadLootUI(function()
        if ns.LootTrackerUI and ns.LootTrackerUI ~= LootTrackerUIProxy and ns.LootTrackerUI.SetCompactMode then
            ns.LootTrackerUI:SetCompactMode(arg)
        end
    end, true, ":tracker_compact")
end

function LootTrackerUIProxy:SyncAutoVisibility()
    if IsLootRelevantNow() then
        LoadLootUI(nil, true, ":preload")
    end
end

local bootOwner = {}
local function MaybePreload()
    if Compat and Compat.IsAddonEnabled and not Compat.IsAddonEnabled() then
        return
    end
    if Compat and Compat.IsAddonModuleLoaded and not (Compat.IsAddonModuleLoaded("lootroll") or Compat.IsAddonModuleLoaded("loottracker")) then
        return
    end
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
        ns.UnregisterEvent(bootOwner, "GROUP_ROSTER_UPDATE")
        ns.UnregisterEvent(bootOwner, "START_LOOT_ROLL")
        ns.UnregisterEvent(bootOwner, "PLAYER_ENTERING_WORLD")
        return
    end
    if IsLootRelevantNow() then
        LoadLootUI(nil, true, ":preload")
    end
end

ns.RegisterEvent(bootOwner, "GROUP_ROSTER_UPDATE", MaybePreload)
ns.RegisterEvent(bootOwner, "START_LOOT_ROLL", MaybePreload)
ns.RegisterEvent(bootOwner, "PLAYER_ENTERING_WORLD", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.5, MaybePreload)
    else
        MaybePreload()
    end
end)
