local enabledBySrc = {}

AddEventHandler("playerDropped", function()
    enabledBySrc[source] = nil
end)

RegisterNetEvent("prop_inspector:toggleRequest", function()
    local src = source

    if not IsPlayerAceAllowed(src, "propinspector.use") then
        TriggerClientEvent("prop_inspector:noPerm", src)
        return
    end

    enabledBySrc[src] = not enabledBySrc[src]
    TriggerClientEvent("prop_inspector:setEnabled", src, enabledBySrc[src])
end)
