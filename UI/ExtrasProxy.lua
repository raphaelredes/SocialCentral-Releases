local _, ns = ...

local LOD_FOLDER = "SocialCentral_Extras"
local SocialMemoryUIProxy = {}
local DemoShowcaseProxy = {}
ns.SocialMemoryUI = SocialMemoryUIProxy
ns.DemoShowcase = DemoShowcaseProxy

local function LoadExtras(cb, queueSuffix)
    if ns.Compat and ns.Compat.IsAddonEnabled and not ns.Compat.IsAddonEnabled() then
        return false
    end
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) then
        if type(cb) == "function" then cb() end
        return true
    end
    return ns:LoadOnDemandModule(LOD_FOLDER, cb, { queueKey = ":extras" .. (queueSuffix or "") })
end

function SocialMemoryUIProxy:Open(opts)
    LoadExtras(function()
        if ns.SocialMemoryUI and ns.SocialMemoryUI ~= SocialMemoryUIProxy and ns.SocialMemoryUI.Open then
            ns.SocialMemoryUI:Open(opts)
        end
    end, ":mem")
end

function DemoShowcaseProxy:IsActive()
    return false
end

function DemoShowcaseProxy:Enable()
    LoadExtras(function()
        if ns.DemoShowcase and ns.DemoShowcase ~= DemoShowcaseProxy and ns.DemoShowcase.Enable then
            ns.DemoShowcase:Enable()
        end
    end, ":demo_on")
end

function DemoShowcaseProxy:Clear(silent)
    if ns.IsLoDPackLoaded and ns:IsLoDPackLoaded(LOD_FOLDER) and ns.DemoShowcase and ns.DemoShowcase ~= DemoShowcaseProxy then
        ns.DemoShowcase:Clear(silent)
    end
end

function DemoShowcaseProxy:Toggle()
    LoadExtras(function()
        if ns.DemoShowcase and ns.DemoShowcase ~= DemoShowcaseProxy and ns.DemoShowcase.Toggle then
            ns.DemoShowcase:Toggle()
        end
    end, ":demo_toggle")
end
