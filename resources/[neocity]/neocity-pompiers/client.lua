--[[
    Neocity Pompiers - Client
    Marqueurs caserne, menus esx_menu_default, menu F6, decor props,
    appels. Le serveur valide tout (job, grade, service, distances,
    cooldowns). F6 ne s'ouvre que pour les pompiers : il ne gene donc
    ni le menu EMS ni le menu police, qui ont la meme touche.
]]

ESX = exports['es_extended']:getSharedObject()

local RESOURCE = GetCurrentResourceName()
local PlayerData = {}
local onDuty = false
local menuOpen = false
local calls = {}        -- [id] = { id, name, message, coords, blip, accepted }
local savedOutfit = nil
local stationBlip = nil
local spawnedProps = nil -- nil = pas spawn, table = liste d'entites
local missingModels = {}

local function notify(msg) ESX.ShowNotification(msg) end
local function debugLog(msg)
    if Config.Debug then print('[neocity-pompiers] ' .. msg) end
end

local function isFirefighter()
    if not PlayerData.job then return false end
    for _, name in ipairs(Config.JobAliases) do
        if PlayerData.job.name == name then return true end
    end
    return false
end

local function myGrade()
    return (PlayerData.job and PlayerData.job.grade) or 0
end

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

exports('IsOnDuty', function() return onDuty end)

-- ---------------------------------------------------------------------------
-- Menus esx_menu_default
-- ---------------------------------------------------------------------------
local function closeMenu()
    menuOpen = false
    if ESX.UI and ESX.UI.Menu then
        ESX.UI.Menu.Close('default', RESOURCE, 'main')
    end
end

-- elements : { { label = '...', value = '...' }, ... }
-- onSelect(value) est appele au clic ; le menu se ferme avant.
local function openMenu(title, elements, onSelect)
    if not ESX.UI or not ESX.UI.Menu then
        notify('~r~esx_menu_default est requis pour les menus pompiers.')
        return
    end
    menuOpen = true
    ESX.UI.Menu.Open('default', RESOURCE, 'main', {
        title = title,
        align = 'top-left',
        elements = elements,
    }, function(data, menu)
        menu.close()
        menuOpen = false
        if onSelect then onSelect(data.current.value) end
    end, function(_, menu)
        menu.close()
        menuOpen = false
    end)
end

-- ---------------------------------------------------------------------------
-- Tenues
-- ---------------------------------------------------------------------------
local function saveCurrentOutfit(ped)
    local outfit = {}
    for _, comp in ipairs({ 3, 4, 6, 8, 9, 11 }) do
        outfit[#outfit + 1] = { comp, GetPedDrawableVariation(ped, comp), GetPedTextureVariation(ped, comp) }
    end
    return outfit
end

local function applyOutfit(name)
    local ped = PlayerPedId()
    if name == 'civil' then
        if savedOutfit then
            for _, part in ipairs(savedOutfit) do
                SetPedComponentVariation(ped, part[1], part[2], part[3], 0)
            end
            notify('Tenue civile restauree.')
        else
            notify('~y~Aucune tenue civile sauvegardee.')
        end
        return
    end
    if not savedOutfit then savedOutfit = saveCurrentOutfit(ped) end
    local sex = (GetEntityModel(ped) == GetHashKey('mp_f_freemode_01')) and 'female' or 'male'
    local gradeOutfit = Config.Outfits[myGrade()] or Config.Outfits[0]
    for _, part in ipairs(gradeOutfit[sex]) do
        SetPedComponentVariation(ped, part[1], part[2], part[3], 0)
    end
    notify('🚒 Tenue de pompier mise (grade ' .. myGrade() .. ').')
end

-- ---------------------------------------------------------------------------
-- Menus des points caserne + F6
-- ---------------------------------------------------------------------------
local function openDutyMenu()
    openMenu('🚒 Service pompiers', {
        { label = onDuty and '🔴 Quitter le service' or '🟢 Prendre le service', value = 'duty' },
    }, function()
        TriggerServerEvent('neocity-pompiers:server:toggleDuty')
    end)
end

local function openCloakroomMenu()
    openMenu('👕 Vestiaire pompiers', {
        { label = '🚒 Tenue de pompier (grade ' .. myGrade() .. ')', value = 'fire' },
        { label = '👕 Tenue civile (restaurer)', value = 'civil' },
    }, function(value) applyOutfit(value) end)
end

local function openEquipmentMenu()
    local elements = {}
    for _, item in ipairs(Config.Equipment.items) do
        elements[#elements + 1] = {
            label = item.label .. (myGrade() < item.minGrade and (' (grade ' .. item.minGrade .. '+)') or ''),
            value = item.weapon,
        }
    end
    openMenu('🧯 Equipement (en service requis)', elements, function(value)
        TriggerServerEvent('neocity-pompiers:server:takeEquipment', value, true)
    end)
end

local function openGarageMenu()
    local elements = {}
    for _, vehicle in ipairs(Config.Vehicles) do
        elements[#elements + 1] = {
            label = '🚒 ' .. vehicle.label .. (myGrade() < vehicle.minGrade and (' (grade ' .. vehicle.minGrade .. '+)') or ''),
            value = 'vehicle:' .. vehicle.model,
        }
    end
    elements[#elements + 1] = { label = '🅿 Ranger le vehicule de service proche', value = 'return' }
    openMenu('🚒 Garage caserne (en service requis)', elements, function(value)
        if value == 'return' then
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local vehicle = ESX.Game.GetClosestVehicle(coords)
            if vehicle and vehicle ~= 0 and #(coords - GetEntityCoords(vehicle)) < 12.0 then
                TriggerServerEvent('neocity-pompiers:server:returnVehicle',
                    NetworkGetNetworkIdFromEntity(vehicle))
            else
                notify('~r~Aucun vehicule assez proche a ranger.')
            end
            return
        end
        local model = value:match('^vehicle:(.+)$')
        if model then
            if IsPedInAnyVehicle(PlayerPedId(), false) then
                notify('~y~Descends de ton vehicule avant d\'en sortir un autre.')
                return
            end
            local spawn = Config.Station.vehicleSpawn
            if IsAnyVehicleNearPoint(spawn.x, spawn.y, spawn.z, 3.5) then
                notify('~y~Sortie du garage occupee, degage le vehicule qui gene.')
                return
            end
            TriggerServerEvent('neocity-pompiers:server:spawnVehicle', model)
        end
    end)
end

local function openCallsMenu()
    local elements = {}
    local count = 0
    for _, call in pairs(calls) do
        count = count + 1
        elements[#elements + 1] = {
            label = ('🚨 #%d %s — %s%s'):format(call.id, call.name, call.message,
                call.accepted and ' (pris)' or ''),
            value = 'call:' .. call.id,
        }
    end
    if count == 0 then
        elements[#elements + 1] = { label = 'Aucun appel en cours ☕', value = 'none' }
    end
    openMenu('🚨 Appels pompiers', elements, function(value)
        local callId = value:match('^call:(%d+)$')
        if callId then
            TriggerServerEvent('neocity-pompiers:server:acceptCall', tonumber(callId))
        end
    end)
end

local function openBossMenu()
    local elements = {
        { label = '✅ Recruter le joueur proche', value = 'boss:recruit' },
        { label = '⬆ Promouvoir le pompier proche', value = 'boss:promote' },
        { label = '⬇ Retrograder le pompier proche', value = 'boss:demote' },
        { label = '❌ Licencier le pompier proche', value = 'boss:fire' },
    }
    for _, amount in ipairs(Config.Society.amounts) do
        elements[#elements + 1] = { label = ('💰 Deposer %d$ dans le coffre'):format(amount), value = 'deposit:' .. amount }
        elements[#elements + 1] = { label = ('💰 Retirer %d$ du coffre'):format(amount), value = 'withdraw:' .. amount }
    end
    openMenu('🚒 Chef de caserne', elements, function(value)
        local bossAction = value:match('^boss:(%a+)$')
        if bossAction then
            local player, distance = ESX.Game.GetClosestPlayer()
            if player == -1 or distance > 3.0 then
                notify('~r~Aucun joueur assez proche.')
                return
            end
            TriggerServerEvent('neocity-pompiers:server:boss', bossAction, GetPlayerServerId(player))
            return
        end
        local action, amount = value:match('^(%a+):(%d+)$')
        if action then
            TriggerServerEvent('neocity-pompiers:server:society', action, tonumber(amount))
        end
    end)
end

local function openMainMenu()
    -- Silencieux si pas pompier : F6 sert aussi aux menus EMS/police.
    if not isFirefighter() then return end
    local callCount = 0
    for _ in pairs(calls) do callCount = callCount + 1 end
    local elements = {
        { label = '🧯 Sortir / recharger l\'extincteur', value = 'extinguisher' },
        { label = '🚧 Poser un cone devant moi', value = 'cone' },
        { label = '🧹 Retirer mes cones', value = 'clearCones' },
        { label = ('🚨 Appels en cours (%d)'):format(callCount), value = 'calls' },
        { label = '📢 Annonce : /' .. Config.Announce.command .. ' ton message', value = 'announce' },
    }
    if myGrade() >= Config.MinGrade.boss then
        elements[#elements + 1] = { label = '🚒 Bureau du chef (recruter, grades, coffre)', value = 'boss' }
    end
    openMenu('🚒 Pompiers Neocity — ' .. (onDuty and '🟢 en service' or '🟡 hors service'),
        elements, function(value)
            if value == 'extinguisher' then
                TriggerServerEvent('neocity-pompiers:server:takeEquipment',
                    'WEAPON_FIREEXTINGUISHER', false)
            elseif value == 'cone' then
                TriggerServerEvent('neocity-pompiers:server:placeCone')
            elseif value == 'clearCones' then
                TriggerServerEvent('neocity-pompiers:server:clearCones')
            elseif value == 'calls' then
                openCallsMenu()
            elseif value == 'boss' then
                openBossMenu()
            elseif value == 'announce' then
                notify('📢 Tape dans le chat : /' .. Config.Announce.command .. ' ton message')
            end
        end)
end

RegisterKeyMapping('neocitypompiersmenu', 'Menu pompiers Neocity', 'keyboard', Config.Keys.menu)
RegisterCommand('neocitypompiersmenu', function()
    if menuOpen then closeMenu() else openMainMenu() end
end, false)

-- ---------------------------------------------------------------------------
-- Points caserne (marqueurs + touche E), pompiers uniquement
-- ---------------------------------------------------------------------------
local points = {
    { key = 'dutyPoint',      label = '[E] Service pompiers',  action = openDutyMenu },
    { key = 'cloakroomPoint', label = '[E] Vestiaire pompiers', action = openCloakroomMenu },
    { key = 'equipmentPoint', label = '[E] Equipement',         action = openEquipmentMenu },
    { key = 'bossPoint',      label = '[E] Bureau du chef',     action = function()
        if myGrade() >= Config.MinGrade.boss then openBossMenu()
        else notify('~r~Reserve au chef de caserne (grade 3).') end
    end },
    { key = 'garagePoint',    label = '[E] Garage caserne',     action = openGarageMenu },
}

CreateThread(function()
    while true do
        local delay = 750
        if isFirefighter() and not menuOpen then
            local pedCoords = GetEntityCoords(PlayerPedId())
            for _, point in ipairs(points) do
                local coords = Config.Station[point.key]
                local distance = #(pedCoords - coords)
                if distance < Config.MarkerDrawDistance then
                    delay = 0
                    DrawMarker(1, coords.x, coords.y, coords.z - 1.0,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6,
                        255, 80, 40, 160, false, true, 2, false, nil, nil, false)
                    if distance < Config.InteractionDistance then
                        drawText3D(coords, point.label)
                        if IsControlJustReleased(0, 38) then point.action() end
                    end
                end
            end
        end
        Wait(delay)
    end
end)

-- ---------------------------------------------------------------------------
-- Decor props (locaux, seulement pres du joueur, nettoyes a l'arret)
-- ---------------------------------------------------------------------------
local function spawnProp(prop)
    local model = joaat(prop.model)
    if not IsModelInCdimage(model) or not IsModelValid(model) then
        if not missingModels[prop.model] then
            missingModels[prop.model] = true
            print('[neocity-pompiers] Modele introuvable, prop ignore : ' .. prop.model)
        end
        return nil
    end
    RequestModel(model)
    local deadline = GetGameTimer() + 3000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do
        Wait(10)
    end
    if not HasModelLoaded(model) then
        if not missingModels[prop.model] then
            missingModels[prop.model] = true
            print('[neocity-pompiers] Modele impossible a charger, prop ignore : ' .. prop.model)
        end
        return nil
    end
    local obj = CreateObject(model, prop.coords.x, prop.coords.y, prop.coords.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if obj == 0 or not DoesEntityExist(obj) then return nil end
    SetEntityHeading(obj, prop.heading or 0.0)
    if prop.ground then
        PlaceObjectOnGroundProperly(obj)
        SetEntityHeading(obj, prop.heading or 0.0)
    end
    FreezeEntityPosition(obj, true)
    SetEntityCollision(obj, true, true)
    SetEntityAsMissionEntity(obj, true, true)
    return obj
end

local function despawnProps()
    if spawnedProps then
        for _, obj in ipairs(spawnedProps) do
            if DoesEntityExist(obj) then DeleteEntity(obj) end
        end
    end
    spawnedProps = nil
end

CreateThread(function()
    while true do
        if Config.Props.enabled then
            local dist = #(GetEntityCoords(PlayerPedId()) - Config.Station.dutyPoint)
            if dist <= Config.Props.spawnDistance and not spawnedProps then
                spawnedProps = {}
                for _, prop in ipairs(Config.Props.list) do
                    -- Le joueur a pu s'eloigner pendant le chargement
                    if not spawnedProps then break end
                    local obj = spawnProp(prop)
                    if obj and spawnedProps then
                        spawnedProps[#spawnedProps + 1] = obj
                    elseif obj then
                        DeleteEntity(obj)
                    end
                end
                debugLog('Decor caserne spawn : ' .. (spawnedProps and #spawnedProps or 0) .. ' props.')
            elseif dist > Config.Props.spawnDistance + Config.Props.despawnMargin and spawnedProps then
                despawnProps()
            end
        elseif spawnedProps then
            despawnProps()
        end
        Wait(Config.Props.checkIntervalMs or 1000)
    end
end)

-- ---------------------------------------------------------------------------
-- Blip caserne (desactive par defaut, voir config : batiments le fait)
-- ---------------------------------------------------------------------------
local function createStationBlip()
    if stationBlip or not Config.Station.blip.enabled then return end
    local c = Config.Station.dutyPoint
    stationBlip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(stationBlip, Config.Station.blip.sprite)
    SetBlipColour(stationBlip, Config.Station.blip.color)
    SetBlipScale(stationBlip, Config.Station.blip.scale)
    SetBlipAsShortRange(stationBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(Config.Station.name)
    EndTextCommandSetBlipName(stationBlip)
end

-- ---------------------------------------------------------------------------
-- Evenements serveur -> client
-- ---------------------------------------------------------------------------
RegisterNetEvent('esx:playerLoaded', function(xPlayer)
    PlayerData = xPlayer
    createStationBlip()
    TriggerServerEvent('neocity-pompiers:server:requestSync')
end)

RegisterNetEvent('esx:setJob', function(job)
    PlayerData.job = job
    if not isFirefighter() then onDuty = false end
end)

CreateThread(function()
    while not ESX.GetPlayerData().job do Wait(250) end
    PlayerData = ESX.GetPlayerData()
    createStationBlip()
    TriggerServerEvent('neocity-pompiers:server:requestSync')
end)

RegisterNetEvent('neocity-pompiers:client:syncDuty', function(state)
    onDuty = state == true
end)

RegisterNetEvent('neocity-pompiers:client:equipWeapon', function(weaponName)
    SetCurrentPedWeapon(PlayerPedId(), GetHashKey(weaponName), true)
end)

RegisterNetEvent('neocity-pompiers:client:vehicleSpawned', function(netId, plate)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
        SetPedIntoVehicle(PlayerPedId(), vehicle, -1)
        if Config.VehicleKeysEvent then
            TriggerEvent(Config.VehicleKeysEvent, plate)
        end
    end
end)

RegisterNetEvent('neocity-pompiers:client:newCall', function(call)
    if calls[call.id] then return end
    local blip = AddBlipForCoord(call.coords.x, call.coords.y, call.coords.z)
    SetBlipSprite(blip, Config.Calls.blipSprite)
    SetBlipColour(blip, Config.Calls.blipColor)
    SetBlipScale(blip, 1.0)
    SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString('Appel pompiers #' .. call.id)
    EndTextCommandSetBlipName(blip)
    call.blip = blip
    calls[call.id] = call
    notify('🚨 Appel pompiers #' .. call.id .. ' : ' .. call.message)
end)

RegisterNetEvent('neocity-pompiers:client:callAccepted', function(callId, byName)
    local call = calls[callId]
    if call then
        call.accepted = true
        if call.blip then SetBlipFlashes(call.blip, false) end
        notify('🚒 Appel #' .. callId .. ' pris par ' .. byName)
    end
end)

RegisterNetEvent('neocity-pompiers:client:callRemoved', function(callId)
    local call = calls[callId]
    if call then
        if call.blip then RemoveBlip(call.blip) end
        calls[callId] = nil
    end
end)

RegisterNetEvent('neocity-pompiers:client:setWaypoint', function(coords)
    SetNewWaypoint(coords.x, coords.y)
end)

-- ---------------------------------------------------------------------------
-- Diagnostic + captures (coords, tenue)
-- ---------------------------------------------------------------------------
RegisterCommand('pompiersdebug', function()
    local coords = GetEntityCoords(PlayerPedId())
    local callCount = 0
    for _ in pairs(calls) do callCount = callCount + 1 end
    local lines = {
        'Job ESX : ' .. (PlayerData.job and PlayerData.job.name or 'inconnu')
            .. ' | pompier reconnu : ' .. tostring(isFirefighter()),
        'Grade : ' .. myGrade() .. ' | en service : ' .. tostring(onDuty),
        ('Position : %.1f, %.1f, %.1f'):format(coords.x, coords.y, coords.z),
        ('Distance point de service : %.1f m'):format(#(coords - Config.Station.dutyPoint)),
        ('Distance garage : %.1f m'):format(#(coords - Config.Station.garagePoint)),
        'Decor props : ' .. (spawnedProps and (#spawnedProps .. ' spawn') or 'non spawn (trop loin ?)')
            .. ' | blip caserne ici : ' .. tostring(Config.Station.blip.enabled)
            .. ' (sinon neocity-batiments)',
        'Appels en cours : ' .. callCount,
    }
    for _, line in ipairs(lines) do
        print('[neocity-pompiers] ' .. line)
        TriggerEvent('chat:addMessage', { args = { 'Pompiers', line } })
    end
    TriggerServerEvent('neocity-pompiers:server:debug')
end, false)

RegisterCommand('pompierscoords', function(_, args)
    local coords = GetEntityCoords(PlayerPedId())
    local heading = GetEntityHeading(PlayerPedId())
    local label = table.concat(args, ' ')
    if label == '' then label = 'point' end
    local v3 = ('vector3(%.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z)
    local v4 = ('vector4(%.2f, %.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z, heading)
    print(('[neocity-pompiers] COORDS %s = %s | %s'):format(label, v3, v4))
    TriggerEvent('chat:addMessage', {
        color = { 255, 120, 60 },
        args = { '[Pompiers coords] ' .. label, v4 },
    })
    notify('~g~Coords capturees : ' .. label .. ' (detail dans F8)')
end, false)

RegisterCommand('pompierstenue', function()
    local ped = PlayerPedId()
    local isFemale = GetEntityModel(ped) == GetHashKey('mp_f_freemode_01')
    local lines = {}
    for _, comp in ipairs({ 3, 4, 6, 8, 9, 11 }) do
        lines[#lines + 1] = ('{ %d, %d, %d }'):format(comp,
            GetPedDrawableVariation(ped, comp),
            GetPedTextureVariation(ped, comp))
    end
    local snippet = (isFemale and 'female' or 'male')
        .. ' = { ' .. table.concat(lines, ', ') .. ' },'
    print('[neocity-pompiers] TENUE ' .. snippet)
    for _, prop in ipairs({ 0, 1, 2, 6, 7 }) do
        local idx = GetPedPropIndex(ped, prop)
        if idx ~= -1 then
            print(('[neocity-pompiers] TENUE prop %d = %d texture %d')
                :format(prop, idx, GetPedPropTextureIndex(ped, prop)))
        end
    end
    TriggerEvent('chat:addMessage', {
        color = { 255, 120, 60 },
        args = { '[Pompiers tenue]', snippet },
    })
    notify('~g~Tenue capturee (detail dans F8)')
end, false)

CreateThread(function()
    TriggerEvent('chat:addSuggestion', '/' .. Config.Calls.command,
        'Appeler les pompiers', { { name = 'message', help = 'Decris ton urgence' } })
    TriggerEvent('chat:addSuggestion', '/' .. Config.Calls.alias,
        'Appeler les pompiers (18)', { { name = 'message', help = 'Decris ton urgence' } })
    TriggerEvent('chat:addSuggestion', '/' .. Config.Announce.command,
        'Annonce pompiers (grade 1+ en service)', { { name = 'message', help = 'Ton annonce' } })
    TriggerEvent('chat:addSuggestion', '/pompiersdebug', 'Diagnostic du script pompiers Neocity')
    TriggerEvent('chat:addSuggestion', '/pompierscoords', 'Capturer tes coordonnees pour la config pompiers',
        { { name = 'nom', help = 'Ex : duty, vestiaire, garage, equipement' } })
    TriggerEvent('chat:addSuggestion', '/pompierstenue', 'Capturer ta tenue actuelle pour la config pompiers')
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= RESOURCE then return end
    if menuOpen then closeMenu() end
    despawnProps()
    if stationBlip then RemoveBlip(stationBlip) stationBlip = nil end
    for _, call in pairs(calls) do
        if call.blip then RemoveBlip(call.blip) end
    end
    calls = {}
end)

debugLog('Client charge.')
