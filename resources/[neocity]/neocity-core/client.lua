ESX = exports['es_extended']:getSharedObject()

RegisterNetEvent('esx:playerLoaded', function()
    Wait(3000)
    ESX.ShowNotification('🏙️ ' .. Config.WelcomeMessage)
    TriggerEvent('chat:addMessage', {
        color = { 255, 90, 200 },
        args = { Config.ServerName, Config.WelcomeMessage },
    })
end)

RegisterNetEvent('neocity-core:client:teleport', function(coords)
    local ped = PlayerPedId()
    SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, false)
    SetEntityHeading(ped, coords.w or 0.0)
end)
