local _, ns = ...

local L = ns.L
local SettingsProxy = {}
ns.Settings = SettingsProxy

local LOD_FOLDER = "SocialCentral_Settings"
local hostPanel
local hostCategory
local hostSubPanels = {}
local hostRegistered = false
local subSpecDefs = {
    { id = "overview", labelKey = "Summary & Windows" },
    { id = "notifications", labelKey = "Notifications" },
    { id = "radar", labelKey = "Radar & Map" },
    { id = "general", labelKey = "General & Tools" },
}

local function IsCombatLocked()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end

local function EnsureHostRegistered()
    if hostRegistered then
        return
    end
    hostRegistered = true
    hostPanel = CreateFrame("Frame", "SocialCentralSettingsPanel", UIParent)
    hostPanel.name = "SocialCentral"

    hostPanel:HookScript("OnShow", function()
        if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
            return
        end
        ns:LoadOnDemandModule(LOD_FOLDER, function()
            if ns.Settings and ns.Settings ~= SettingsProxy and ns.Settings.AttachHost then
                ns.Settings:AttachHost(hostPanel, hostCategory, hostSubPanels, nil, nil, hostPanel)
            end
        end, { queueKey = ":panel" })
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        hostCategory = Settings.RegisterCanvasLayoutCategory(hostPanel, "SocialCentral")
        Settings.RegisterAddOnCategory(hostCategory)
        if Settings.RegisterCanvasLayoutSubcategory then
            for _, spec in ipairs(subSpecDefs) do
                local subLabel = L[spec.labelKey]
                local subFrame = CreateFrame("Frame", "SocialCentralSettingsSub_" .. spec.id, UIParent)
                subFrame.name = subLabel
                subFrame.parent = "SocialCentral"
                local tabId = spec.id
                subFrame:HookScript("OnShow", function()
                    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
                        return
                    end
                    ns:LoadOnDemandModule(LOD_FOLDER, function()
                        if ns.Settings and ns.Settings ~= SettingsProxy and ns.Settings.AttachHost then
                            ns.Settings:AttachHost(hostPanel, hostCategory, hostSubPanels, tabId, nil, subFrame)
                        end
                    end, { queueKey = ":" .. tabId })
                end)
                pcall(Settings.RegisterCanvasLayoutSubcategory, hostCategory, subFrame, subLabel)
                hostSubPanels[#hostSubPanels + 1] = subFrame
            end
        end
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(hostPanel)
        for _, spec in ipairs(subSpecDefs) do
            local subLabel = L[spec.labelKey]
            local subFrame = CreateFrame("Frame", "SocialCentralSettingsSub_" .. spec.id, UIParent)
            subFrame.name = subLabel
            subFrame.parent = "SocialCentral"
            local tabId = spec.id
            subFrame:HookScript("OnShow", function()
                if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
                    return
                end
                ns:LoadOnDemandModule(LOD_FOLDER, function()
                    if ns.Settings and ns.Settings ~= SettingsProxy and ns.Settings.AttachHost then
                        ns.Settings:AttachHost(hostPanel, hostCategory, hostSubPanels, tabId, nil, subFrame)
                    end
                end, { queueKey = ":" .. tabId })
            end)
            pcall(InterfaceOptions_AddCategory, subFrame)
            hostSubPanels[#hostSubPanels + 1] = subFrame
        end
    end
end

function SettingsProxy:Register()
    EnsureHostRegistered()
end

function SettingsProxy:Refresh()
    -- No-op until the on-demand Settings pack is loaded.
end

function SettingsProxy:Open(tabId, sectionKey)
    if IsCombatLocked() then
        ns:Print("%s", L["In Combat"])
        return
    end
    EnsureHostRegistered()
    ns:LoadOnDemandModule(LOD_FOLDER, function()
        if ns.Settings and ns.Settings ~= SettingsProxy then
            if ns.Settings.AttachHost then
                ns.Settings:AttachHost(hostPanel, hostCategory, hostSubPanels, nil, nil, nil, true)
            end
            if ns.Settings.Open then
                ns.Settings:Open(tabId, sectionKey)
            end
        end
    end, { queueKey = ":open" })
end

function SettingsProxy:Toggle()
    if IsCombatLocked() then
        ns:Print("%s", L["In Combat"])
        return
    end
    EnsureHostRegistered()
    ns:LoadOnDemandModule(LOD_FOLDER, function()
        if ns.Settings and ns.Settings ~= SettingsProxy then
            if ns.Settings.AttachHost then
                ns.Settings:AttachHost(hostPanel, hostCategory, hostSubPanels, nil, nil, nil, true)
            end
            if ns.Settings.Toggle then
                ns.Settings:Toggle()
            end
        end
    end, { queueKey = ":toggle" })
end
