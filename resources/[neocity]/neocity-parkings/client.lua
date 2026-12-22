--[[
    Neocity Parkings - Client
    Blips, marqueurs au pied des bots voituriers, menu de rangement.
    Le serveur valide et sauvegarde (data/parkings.json).
]]

ESX = exports['es_extended']:getSharedObject()

local menuOpen = false
local currentParking = nil

local function notify(msg) ESX.ShowNotification(msg) end

local function drawText3D(coords, text)
    local onScreen, x, y = World3dToScreen2d(coords.x, coords.y, coords.z + 0.4)
    if not onScreen then return end
    SetTextScale(0.35, 0.35)
    SetTextFont(4)
    SetTextProportional(true)
    SetTextColour(255, 255, 255, 255)
    SetTextOutline()
    SetTextEntry('STRING')
    SetTextCentre(true)
    AddTextComponentString(text)
    DrawText(x, y)
end

CreateThread(function()
    for _, parking in ipairs(Config.Parkings) do
        local blip = AddBlipForCoord(parking.valet.x, parking.valet.y, parking.valet.z)
        SetBlipSprite(blip, parking.blip.sprite)
        SetBlipColour(blip, parking.blip.color)
        SetBlipScale(blip, parking.blip.scale)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(parking.label)
        EndTextCommandSetBlipName(blip)
    end
end)

local function closeMenu()
    menuOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
end

RegisterNUICallback('close', function(_, cb) closeMenu() cb('ok') end)

RegisterNUICallback('action', function(data, cb)
    cb('ok')
    local id = data.id or ''
    if id == 'store' then
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle == 0 or GetPedInVehicleSeat(vehicle, -1) ~= ped then
            notify('~r~Tu dois être conducteur du véhicule à ranger.')
            closeMenu()
            return
        end
        local props = ESX.Game.GetVehicleProperties(vehicle)
        TriggerServerEvent('neocity-parkings:server:store', currentParking, props)
        closeMenu()
        return
    end
    local plate = id:match('^retrieve:(.+)$')
    if plate then
        TriggerServerEvent('neocity-parkings:server:retrieve', currentParking, plate)
        closeMenu()
        return
    end
end)

-- Le serveur envoie la liste des vehicules ranges : on ouvre le menu.
RegisterNetEvent('neocity-parkings:client:openMenu', function(parkingKey, stored)
    local parking = Config.GetParking(parkingKey)
    if not parking then return end
    currentParking = parkingKey
    local buttons = {}
    local ped = PlayerPedId()
    local inVehicle = IsPedInAnyVehicle(ped, false)
    buttons[#buttons + 1] = {
        id = 'store',
        label = '🅿 Ranger mon véhicule' .. (Config.StoreFee > 0 and (' (' .. Config.StoreFee .. '$)') or ''),
        disabled = not inVehicle,
    }
    if not stored or #stored == 0 then
        buttons[#buttons + 1] = { id = 'none', label = 'Aucun véhicule rangé', disabled = true }
    else
        for _, vehicle in ipairs(stored) do
            buttons[#buttons + 1] = {
                id = 'retrieve:' .. vehicle.plate,
                label = '🚗 Récupérer : ' .. (vehicle.label or vehicle.plate)
                    .. ' [' .. vehicle.plate .. ']'
                    .. (Config.RetrieveFee > 0 and (' (' .. Config.RetrieveFee .. '$)') or ''),
            }
        end
    end
    menuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'open',
        title = '🅿 ' .. parking.label,
        subtitle = inVehicle and 'Le voiturier peut ranger ton véhicule'
            or 'Monte dans un véhicule pour le ranger',
        buttons = buttons,
    })
end)

-- Ouverture depuis le bot voiturier (neocity-bots) ou le marqueur ci-dessous.
RegisterNetEvent('neocity-parkings:client:requestMenu', function(parkingKey)
    TriggerServerEvent('neocity-parkings:server:requestMenu', parkingKey)
end)

-- Le serveur a range le vehicule : on le fait disparaitre.
RegisterNetEvent('neocity-parkings:client:stored', function(plate)
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then
        TaskLeaveVehicle(ped, vehicle, 0)
        Wait(600)
        ESX.Game.DeleteVehicle(vehicle)
    end
    notify('🅿 Véhicule rangé [' .. plate .. ']. Le voiturier s\'en occupe.')
end)

-- Le serveur a sorti un vehicule range : on le fait apparaitre.
RegisterNetEvent('neocity-parkings:client:spawnStored', function(parkingKey, props)
    local parking = Config.GetParking(parkingKey)
    if not parking then return end
    local spawn = parking.vehicleSpawn
    ESX.Game.SpawnVehicle(props.model, vector3(spawn.x, spawn.y, spawn.z), spawn.w,
        function(vehicle)
            if vehicle and vehicle ~= 0 then
                ESX.Game.SetVehicleProperties(vehicle, props)
                SetPedIntoVehicle(PlayerPedId(), vehicle, -1)
                TriggerServerEvent('neocity-parkings:server:spawnOk', props.plate)
                notify('🚗 Voici ton véhicule [' .. (props.plate or '') .. ']. Bonne route !')
            else
                notify('~r~La place de sortie est occupée, réessaie.')
                TriggerServerEvent('neocity-parkings:server:spawnFailed', props.plate)
            end
        end)
end)

-- Marqueurs + touche E au pied des voituriers.
CreateThread(function()
    while true do
        local delay = 750
        if not menuOpen then
            local pedCoords = GetEntityCoords(PlayerPedId())
            for _, parking in ipairs(Config.Parkings) do
                local valet = vector3(parking.valet.x, parking.valet.y, parking.valet.z)
                local distance = #(pedCoords - valet)
                if distance < Config.MarkerDrawDistance then
                    delay = 0
                    DrawMarker(1, valet.x, valet.y, valet.z - 1.0,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.4, 1.4, 0.6,
                        255, 90, 200, 150, false, true, 2, false, nil, nil, false)
                    if distance < Config.InteractionDistance then
                        drawText3D(valet, '[E] ' .. parking.label .. ' — voiturier')
                        if IsControlJustReleased(0, 38) then
                            TriggerServerEvent('neocity-parkings:server:requestMenu', parking.key)
                        end
                    end
                end
            end
        end
        Wait(delay)
    end
end)

RegisterCommand('parkingdebug', function()
    local coords = GetEntityCoords(PlayerPedId())
    for _, parking in ipairs(Config.Parkings) do
        local valet = vector3(parking.valet.x, parking.valet.y, parking.valet.z)
        local line = ('%s : voiturier a %.1f m'):format(parking.label, #(coords - valet))
        print('[neocity-parkings] ' .. line)
        TriggerEvent('chat:addMessage', { args = { 'Parkings', line } })
    end
end, false)

RegisterCommand('parkingcoords', function()
    local coords = GetEntityCoords(PlayerPedId())
    local heading = GetEntityHeading(PlayerPedId())
    local line = ('vector4(%.1f, %.1f, %.1f, %.1f)'):format(coords.x, coords.y, coords.z, heading)
    print('[neocity-parkings] ' .. line)
    TriggerEvent('chat:addMessage', { args = { 'Parking coords', line } })
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and menuOpen then
        SetNuiFocus(false, false)
    end
end)
