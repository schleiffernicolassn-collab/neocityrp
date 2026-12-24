--[[
    Neocity Pompiers - Serveur
    Validation de tout : job, grade, service, distances reelles,
    cooldowns, montants. Le client ne fait qu'afficher et demander.
    Les cones du menu F6 sont crees ici (objets reseau) : visibles par
    tout le monde, supprimes a la demande, a la deconnexion et a
    l'arret de la ressource.
]]

ESX = exports['es_extended']:getSharedObject()

local onDuty = {}            -- [src] = true
local calls = {}             -- [id] = call
local nextCallId = 1
local lastAction = {}        -- [src] = { [action] = os.time() }
local vehicleCooldownUntil = {}
local playerCones = {}       -- [src] = { entity, ... }

local function notify(src, msg) TriggerClientEvent('esx:showNotification', src, msg) end
local function debugLog(msg)
    if Config.Debug then print('[neocity-pompiers] ' .. msg) end
end

local function isFirefighter(xPlayer)
    if not xPlayer or not xPlayer.job then return false end
    for _, name in ipairs(Config.JobAliases) do
        if xPlayer.job.name == name then return true end
    end
    return false
end

local function grade(xPlayer)
    return (xPlayer and xPlayer.job and xPlayer.job.grade) or 0
end

local function pedCoords(src)
    local ped = GetPlayerPed(src)
    if ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function distanceBetween(a, b)
    local ca, cb = pedCoords(a), pedCoords(b)
    if not ca or not cb then return 9999.0 end
    return #(ca - cb)
end

local function nearPoint(src, point, maxDist)
    local coords = pedCoords(src)
    if not coords or not point then return false end
    return #(coords - point) <= (maxDist or 5.0)
end

local function checkCooldown(src, action, seconds)
    lastAction[src] = lastAction[src] or {}
    local last = lastAction[src][action]
    if last and (os.time() - last) < seconds then
        return false, seconds - (os.time() - last)
    end
    return true
end

local function setCooldown(src, action)
    lastAction[src] = lastAction[src] or {}
    lastAction[src][action] = os.time()
end

local function requireFirefighter(src, action)
    local xPlayer = ESX.GetPlayerFromId(src)
    if not isFirefighter(xPlayer) then
        notify(src, '~r~Tu n\'es pas pompier.')
        return nil
    end
    if action and grade(xPlayer) < (Config.MinGrade[action] or 0) then
        notify(src, '~r~Ton grade ne permet pas cette action.')
        return nil
    end
    return xPlayer
end

local function requireOnDuty(src, action)
    local xPlayer = requireFirefighter(src, action)
    if not xPlayer then return nil end
    if not onDuty[src] then
        notify(src, '~r~Tu dois etre en service (caserne).')
        return nil
    end
    return xPlayer
end

local function syncDuty(src)
    TriggerClientEvent('neocity-pompiers:client:syncDuty', src, onDuty[src] == true)
end

local function sendCallsTo(src)
    for _, call in pairs(calls) do
        TriggerClientEvent('neocity-pompiers:client:newCall', src, call)
    end
end

RegisterNetEvent('neocity-pompiers:server:requestSync', function()
    syncDuty(source)
    if isFirefighter(ESX.GetPlayerFromId(source)) and onDuty[source] then
        sendCallsTo(source)
    end
end)

RegisterNetEvent('neocity-pompiers:server:debug', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    local dutyCount = 0
    for _ in pairs(onDuty) do dutyCount = dutyCount + 1 end
    debugLog(('debug joueur %s : job=%s pompier=%s grade=%d service=%s | pompiers en service=%d')
        :format(src, xPlayer and xPlayer.job and xPlayer.job.name or '?',
            tostring(isFirefighter(xPlayer)), grade(xPlayer),
            tostring(onDuty[src] == true), dutyCount))
end)

-- ---------------------------------------------------------------------------
-- Service
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-pompiers:server:toggleDuty', function()
    local src = source
    if not requireFirefighter(src, 'duty') then return end
    if not nearPoint(src, Config.Station.dutyPoint, 6.0) then
        notify(src, '~r~Tu dois etre a la caserne pour prendre ton service.')
        return
    end
    onDuty[src] = not onDuty[src] or nil
    syncDuty(src)
    notify(src, onDuty[src] and '🟢 Tu es en service. Bon courage, pompier.'
        or '🔴 Service termine.')
    if onDuty[src] then sendCallsTo(src) end
end)

-- ---------------------------------------------------------------------------
-- Garage (sortie validee ici, vehicule cree cote serveur comme les EMS)
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-pompiers:server:spawnVehicle', function(model)
    local src = source
    local xPlayer = requireOnDuty(src, 'garage')
    if not xPlayer then return end
    if not nearPoint(src, Config.Station.garagePoint, 8.0) then
        notify(src, '~r~Tu dois etre au garage de la caserne.')
        return
    end
    local vehicle = nil
    for _, v in ipairs(Config.Vehicles) do
        if v.model == model then vehicle = v break end
    end
    if not vehicle then return end
    if grade(xPlayer) < vehicle.minGrade then
        notify(src, '~r~Ton grade ne permet pas ce vehicule (grade ' .. vehicle.minGrade .. '+).')
        return
    end
    local now = os.time()
    if vehicleCooldownUntil[src] and vehicleCooldownUntil[src] > now then
        notify(src, ('~y~Attends encore %d s avant de ressortir un vehicule.')
            :format(vehicleCooldownUntil[src] - now))
        return
    end
    local spawn = Config.Station.vehicleSpawn
    for _, veh in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(veh) - vector3(spawn.x, spawn.y, spawn.z)) < 4.0 then
            notify(src, '~r~La sortie du garage est occupee.')
            return
        end
    end
    local veh = CreateVehicle(GetHashKey(vehicle.model),
        spawn.x, spawn.y, spawn.z, spawn.w, true, true)
    if veh == 0 then
        notify(src, '~r~Impossible de sortir le vehicule.')
        return
    end
    local plate = (Config.PlatePrefix .. src):sub(1, 8)
    SetVehicleNumberPlateText(veh, plate)
    if vehicle.color then
        SetVehicleColours(veh, vehicle.color, vehicle.color)
    end
    vehicleCooldownUntil[src] = now + Config.VehicleCooldown
    TriggerClientEvent('neocity-pompiers:client:vehicleSpawned', src,
        NetworkGetNetworkIdFromEntity(veh), plate)
    notify(src, '🚒 ' .. vehicle.label .. ' sorti du garage : ' .. plate)
end)

RegisterNetEvent('neocity-pompiers:server:returnVehicle', function(netId)
    local src = source
    if not requireOnDuty(src, 'garage') then return end
    if not nearPoint(src, Config.Station.garagePoint, 15.0) then
        notify(src, '~r~Tu dois etre pres du garage de la caserne pour ranger.')
        return
    end
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) then
        notify(src, '~r~Vehicule introuvable.')
        return
    end
    local plate = GetVehicleNumberPlateText(veh):gsub('%s+', '')
    if plate:sub(1, #Config.PlatePrefix) ~= Config.PlatePrefix then
        notify(src, '~r~Ce n\'est pas un vehicule de service pompiers.')
        return
    end
    local coords = pedCoords(src)
    if not coords or #(coords - GetEntityCoords(veh)) > 12.0 then
        notify(src, '~r~Tu es trop loin du vehicule.')
        return
    end
    DeleteEntity(veh)
    vehicleCooldownUntil[src] = nil
    notify(src, '🅿 Vehicule range au garage.')
end)

-- ---------------------------------------------------------------------------
-- Equipement (point equipement = atStation true ; F6 extincteur = false)
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-pompiers:server:takeEquipment', function(weaponName, atStation)
    local src = source
    local xPlayer = requireOnDuty(src, 'equipment')
    if not xPlayer then return end
    local entry = nil
    for _, item in ipairs(Config.Equipment.items) do
        if item.weapon == weaponName then entry = item break end
    end
    if not entry then return end
    if grade(xPlayer) < entry.minGrade then
        notify(src, '~r~Ton grade ne permet pas cet equipement (grade ' .. entry.minGrade .. '+).')
        return
    end
    if atStation then
        if not nearPoint(src, Config.Station.equipmentPoint, 6.0) then
            notify(src, '~r~Tu dois etre au point equipement de la caserne.')
            return
        end
    elseif entry.weapon ~= 'WEAPON_FIREEXTINGUISHER' then
        -- Depuis le menu F6, seul l'extincteur est rechargeable partout.
        notify(src, '~r~Cet equipement se prend a la caserne.')
        return
    end
    local ok, remaining = checkCooldown(src, 'equipment:' .. entry.weapon, Config.Equipment.cooldown)
    if not ok then
        notify(src, ('~y~Equipement : attends encore %d s.'):format(remaining))
        return
    end
    setCooldown(src, 'equipment:' .. entry.weapon)
    xPlayer.addWeapon(entry.weapon, entry.ammo)
    TriggerClientEvent('neocity-pompiers:client:equipWeapon', src, entry.weapon)
    notify(src, '🧯 ' .. entry.label .. ' en main.')
end)

-- ---------------------------------------------------------------------------
-- Cones synchronises (menu F6) : position calculee par le serveur,
-- devant le joueur, jamais depuis des coordonnees envoyees par le client.
-- ---------------------------------------------------------------------------
local function clearCones(src)
    local list = playerCones[src]
    playerCones[src] = nil
    local removed = 0
    if list then
        for _, obj in ipairs(list) do
            if DoesEntityExist(obj) then
                DeleteEntity(obj)
                removed = removed + 1
            end
        end
    end
    return removed
end

RegisterNetEvent('neocity-pompiers:server:placeCone', function()
    local src = source
    if not requireOnDuty(src, 'cone') then return end
    local ped = GetPlayerPed(src)
    if ped == 0 then return end
    if IsPedInAnyVehicle(ped, false) then
        notify(src, '~y~Descends de ton vehicule pour poser un cone.')
        return
    end
    local ok, remaining = checkCooldown(src, 'cone', Config.Cones.cooldown)
    if not ok then
        notify(src, ('~y~Attends encore %d s.'):format(remaining))
        return
    end
    playerCones[src] = playerCones[src] or {}
    -- Nettoie les cones deja supprimes (autre script, etc.)
    for i = #playerCones[src], 1, -1 do
        if not DoesEntityExist(playerCones[src][i]) then
            table.remove(playerCones[src], i)
        end
    end
    if #playerCones[src] >= Config.Cones.maxPerPlayer then
        notify(src, '~y~Maximum ' .. Config.Cones.maxPerPlayer .. ' cones. Retire-les avec le menu F6.')
        return
    end
    setCooldown(src, 'cone')
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local rad = math.rad(heading)
    -- 1,2 m devant le joueur ; z ajuste au sol approximatif (a verifier
    -- en jeu, voir README : positions de depart).
    local x = coords.x - math.sin(rad) * 1.2
    local y = coords.y + math.cos(rad) * 1.2
    local obj = CreateObject(GetHashKey(Config.Cones.model),
        x, y, coords.z - 1.0, true, true, false)
    if obj == 0 then
        notify(src, '~r~Impossible de poser le cone.')
        return
    end
    FreezeEntityPosition(obj, true)
    playerCones[src][#playerCones[src] + 1] = obj
    notify(src, ('🚧 Cone pose (%d/%d).'):format(#playerCones[src], Config.Cones.maxPerPlayer))
end)

RegisterNetEvent('neocity-pompiers:server:clearCones', function()
    local src = source
    if not requireFirefighter(src, 'cone') then return end
    local removed = clearCones(src)
    notify(src, removed > 0 and ('🧹 ' .. removed .. ' cone(s) retire(s).')
        or '~y~Tu n\'as aucun cone pose.')
end)

-- ---------------------------------------------------------------------------
-- Appels /pompiers et /18
-- ---------------------------------------------------------------------------
local function createCall(src, message)
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    message = tostring(message or ''):sub(1, Config.Calls.maxMessageLength)
    if message == '' then
        notify(src, 'Usage : /' .. Config.Calls.command .. ' ton message')
        return
    end
    local ok, remaining = checkCooldown(src, 'call', Config.Calls.cooldown)
    if not ok then
        notify(src, ('~y~Tu as deja appele les pompiers, attends %d s.'):format(remaining))
        return
    end
    setCooldown(src, 'call')
    local coords = pedCoords(src)
    if not coords then return end
    local call = {
        id = nextCallId, name = xPlayer.getName(), message = message,
        coords = { x = coords.x, y = coords.y, z = coords.z },
        accepted = false, from = src, createdAt = os.time(),
    }
    nextCallId = nextCallId + 1
    calls[call.id] = call
    local sent = 0
    for fireSrc in pairs(onDuty) do
        if isFirefighter(ESX.GetPlayerFromId(fireSrc)) then
            TriggerClientEvent('neocity-pompiers:client:newCall', fireSrc, call)
            sent = sent + 1
        end
    end
    notify(src, sent > 0 and '🚨 Les pompiers ont recu ton appel.'
        or '~y~Aucun pompier en service, ton appel est enregistre.')
    debugLog(('Appel #%d de %s : %s'):format(call.id, call.name, message))
end

RegisterCommand(Config.Calls.command, function(src, args)
    if src > 0 then createCall(src, table.concat(args, ' ')) end
end, false)
RegisterCommand(Config.Calls.alias, function(src, args)
    if src > 0 then createCall(src, table.concat(args, ' ')) end
end, false)

RegisterNetEvent('neocity-pompiers:server:acceptCall', function(callId)
    local src = source
    local xPlayer = requireOnDuty(src)
    if not xPlayer then return end
    local call = calls[tonumber(callId) or 0]
    if not call or call.accepted then return end
    call.accepted = true
    TriggerClientEvent('neocity-pompiers:client:setWaypoint', src, call.coords)
    for fireSrc in pairs(onDuty) do
        TriggerClientEvent('neocity-pompiers:client:callAccepted', fireSrc, call.id, xPlayer.getName())
    end
    if ESX.GetPlayerFromId(call.from) then
        notify(call.from, '🚒 Les pompiers sont en route.')
    end
end)

CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for id, call in pairs(calls) do
            if now - call.createdAt > Config.Calls.expireAfter then
                calls[id] = nil
                TriggerClientEvent('neocity-pompiers:client:callRemoved', -1, id)
            end
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Annonce caserne /annoncepompiers
-- ---------------------------------------------------------------------------
RegisterCommand(Config.Announce.command, function(src, args)
    if src <= 0 then return end
    if not requireOnDuty(src, 'announce') then return end
    local message = table.concat(args, ' '):sub(1, Config.Announce.maxLength)
    if message == '' then
        notify(src, 'Usage : /' .. Config.Announce.command .. ' ton message')
        return
    end
    local ok, remaining = checkCooldown(src, 'announce', Config.Announce.cooldown)
    if not ok then
        notify(src, ('~y~Attends encore %d s.'):format(remaining))
        return
    end
    setCooldown(src, 'announce')
    TriggerClientEvent('chat:addMessage', -1, {
        color = { 255, 80, 40 }, args = { '🚒 Pompiers Neocity', message },
    })
end, false)

-- ---------------------------------------------------------------------------
-- Chef de caserne (grade 3) : recrutement, grades, coffre
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-pompiers:server:boss', function(action, target)
    local src = source
    if not requireFirefighter(src, 'boss') then return end
    target = tonumber(target)
    local xTarget = target and ESX.GetPlayerFromId(target) or nil
    if not xTarget or distanceBetween(src, target) > 5.0 then
        notify(src, '~r~Joueur cible introuvable ou trop loin.')
        return
    end
    if action == 'recruit' then
        xTarget.setJob(Config.JobName, 0)
        notify(src, '✅ ' .. xTarget.getName() .. ' recrute chez les pompiers.')
        notify(target, '🚒 Tu as ete recrute chez les pompiers de Neocity.')
    elseif action == 'promote' and isFirefighter(xTarget) then
        local newGrade = math.min(grade(xTarget) + 1, Config.MaxGrade)
        xTarget.setJob(Config.JobName, newGrade)
        notify(src, '⬆ ' .. xTarget.getName() .. ' promu grade ' .. newGrade .. '.')
        notify(target, '⬆ Tu as ete promu grade ' .. newGrade .. ' chez les pompiers.')
    elseif action == 'demote' and isFirefighter(xTarget) then
        local newGrade = math.max(grade(xTarget) - 1, 0)
        xTarget.setJob(Config.JobName, newGrade)
        notify(src, '⬇ ' .. xTarget.getName() .. ' retrograde grade ' .. newGrade .. '.')
        notify(target, '⬇ Tu as ete retrograde grade ' .. newGrade .. ' chez les pompiers.')
    elseif action == 'fire' and isFirefighter(xTarget) then
        xTarget.setJob('unemployed', 0)
        onDuty[target] = nil
        syncDuty(target)
        notify(src, '❌ ' .. xTarget.getName() .. ' licencie.')
        notify(target, '❌ Tu as ete licencie des pompiers.')
    else
        notify(src, '~r~Action impossible sur ce joueur.')
    end
end)

RegisterNetEvent('neocity-pompiers:server:society', function(action, amount)
    local src = source
    local xPlayer = requireFirefighter(src, 'boss')
    if not xPlayer then return end
    amount = math.floor(tonumber(amount) or 0)
    -- Seuls les montants du menu sont acceptes (anti-triche).
    local allowed = false
    for _, value in ipairs(Config.Society.amounts) do
        if value == amount then allowed = true break end
    end
    if not allowed then return end
    if GetResourceState('esx_addonaccount') ~= 'started' then
        notify(src, '~r~Coffre indisponible : esx_addonaccount n\'est pas demarre.')
        return
    end
    TriggerEvent('esx_addonaccount:getSharedAccount', Config.Society.account,
        function(account)
            if not account then
                notify(src, '~r~Compte societe introuvable (importe sql/pompiers.sql).')
                return
            end
            if action == 'deposit' then
                if xPlayer.getMoney() >= amount then
                    xPlayer.removeMoney(amount)
                    account.addMoney(amount)
                    notify(src, ('💰 %d$ deposes. Coffre : %d$'):format(amount, account.money))
                else
                    notify(src, '~r~Pas assez d\'argent liquide.')
                end
            elseif action == 'withdraw' then
                if account.money >= amount then
                    account.removeMoney(amount)
                    xPlayer.addMoney(amount)
                    notify(src, ('💰 %d$ retires. Coffre : %d$'):format(amount, account.money))
                else
                    notify(src, '~r~Le coffre n\'a pas assez d\'argent.')
                end
            end
        end)
end)

-- ---------------------------------------------------------------------------
-- Nettoyage
-- ---------------------------------------------------------------------------
AddEventHandler('playerDropped', function()
    local src = source
    onDuty[src] = nil
    lastAction[src] = nil
    vehicleCooldownUntil[src] = nil
    clearCones(src)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(playerCones) do
        clearCones(src)
    end
end)

debugLog('Serveur charge.')
