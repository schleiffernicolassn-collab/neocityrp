--[[
    Neocity EMS - Serveur
    =====================
    Toutes les actions sont validées ici : job, grade, service, distance
    réelle (coords serveur), cooldowns, montants. Le client ne fait
    qu'afficher et demander.
]]

ESX = exports['es_extended']:getSharedObject()

local onDuty = {}            -- [source] = true
local deadPlayers = {}       -- [source] = { time = os.time() }
local calls = {}             -- [id] = { ... }
local nextCallId = 1
local pendingTreatment = {}  -- [source EMS] = { kind, target, startedAt }
local pendingBills = {}      -- [source patient] = { from, amount, expiresAt }
local lastAction = {}        -- [source] = { [action] = os.time() }
local vehicleCooldownUntil = {}
local carryPairs = {}        -- [source EMS] = source patient porté

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
local function debugLog(msg)
    if Config.Debug then print(('[neocity-ems] %s'):format(msg)) end
end

local function notify(src, msg)
    TriggerClientEvent('esx:showNotification', src, msg)
end

local function isEMS(xPlayer)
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

local function distanceBetween(srcA, srcB)
    local a, b = pedCoords(srcA), pedCoords(srcB)
    if not a or not b then return 9999.0 end
    return #(a - b)
end

local function nearPoint(src, point, maxDist)
    local coords = pedCoords(src)
    if not coords or not point then return false end
    return #(coords - point) <= (maxDist or 5.0)
end

local function nearAnyPoint(src, key, maxDist)
    for _, hospital in ipairs(Config.Hospitals) do
        if hospital[key] and nearPoint(src, hospital[key], maxDist) then
            return hospital
        end
    end
    return nil
end

-- Retourne true si l'action est autorisée, sinon false + secondes restantes.
local function checkCooldown(src, action, seconds)
    lastAction[src] = lastAction[src] or {}
    local last = lastAction[src][action]
    if last then
        local remaining = seconds - (os.time() - last)
        if remaining > 0 then return false, remaining end
    end
    return true
end

local function setCooldown(src, action)
    lastAction[src] = lastAction[src] or {}
    lastAction[src][action] = os.time()
end

local function requireEMS(src, action)
    local xPlayer = ESX.GetPlayerFromId(src)
    if not isEMS(xPlayer) then
        notify(src, '~r~Tu n\'es pas EMS.')
        return nil
    end
    if action and grade(xPlayer) < (Config.MinGrade[action] or 0) then
        notify(src, '~r~Ton grade ne permet pas cette action.')
        return nil
    end
    return xPlayer
end

local function requireOnDuty(src, action)
    local xPlayer = requireEMS(src, action)
    if not xPlayer then return nil end
    if not onDuty[src] then
        notify(src, '~r~Tu dois être en service (point de service à l\'hôpital).')
        return nil
    end
    return xPlayer
end

local function onDutyCount()
    local count = 0
    for src in pairs(onDuty) do
        local xPlayer = ESX.GetPlayerFromId(src)
        if xPlayer and isEMS(xPlayer) then count = count + 1 end
    end
    return count
end

local function syncDuty(src)
    TriggerClientEvent('neocity-ems:client:syncDuty', src, onDuty[src] == true)
end

-- Termine un portage impliquant ce joueur (patient ou EMS), des deux côtés.
local function clearCarryFor(src)
    for ems, patient in pairs(carryPairs) do
        if ems == src or patient == src then
            carryPairs[ems] = nil
            if ESX.GetPlayerFromId(ems) then
                TriggerClientEvent('neocity-ems:client:stopCarry', ems)
            end
            if ESX.GetPlayerFromId(patient) then
                TriggerClientEvent('neocity-ems:client:stopBeingCarried', patient)
            end
        end
    end
end

exports('IsOnDuty', function(src) return onDuty[src] == true end)
exports('GetOnDutyCount', function() return onDutyCount() end)
exports('IsDead', function(src) return deadPlayers[src] ~= nil end)

-- ---------------------------------------------------------------------------
-- Service (duty)
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:toggleDuty', function()
    local src = source
    local xPlayer = requireEMS(src, 'duty')
    if not xPlayer then return end
    if not nearAnyPoint(src, 'dutyPoint', 5.0) then
        notify(src, '~r~Tu dois être au point de service de l\'hôpital.')
        return
    end
    onDuty[src] = not onDuty[src] or nil
    syncDuty(src)
    if onDuty[src] then
        notify(src, '~g~Service pris. Bon service, ' .. xPlayer.getName() .. ' !')
        debugLog(('%s (%s) prend son service'):format(xPlayer.getName(), src))
    else
        notify(src, '~y~Service terminé.')
    end
end)

-- Le client demande son état (connexion / restart de la ressource)
RegisterNetEvent('neocity-ems:server:requestSync', function()
    syncDuty(source)
end)

-- ---------------------------------------------------------------------------
-- Garage
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:requestVehicle', function(model)
    local src = source
    local xPlayer = requireOnDuty(src, 'garage')
    if not xPlayer then return end

    local vehicleConfig
    for _, v in ipairs(Config.Vehicles) do
        if v.model == model then vehicleConfig = v break end
    end
    if not vehicleConfig then
        notify(src, '~r~Véhicule inconnu.')
        return
    end
    if grade(xPlayer) < vehicleConfig.minGrade then
        notify(src, '~r~Grade insuffisant pour ce véhicule.')
        return
    end

    local hospital = nearAnyPoint(src, 'garagePoint', 8.0)
    if not hospital then
        notify(src, '~r~Tu dois être au garage de l\'hôpital.')
        return
    end

    local now = os.time()
    if vehicleCooldownUntil[src] and vehicleCooldownUntil[src] > now then
        notify(src, ('~r~Attends encore %s s avant de ressortir un véhicule.')
            :format(vehicleCooldownUntil[src] - now))
        return
    end

    local spawn = vehicleConfig.helipad and hospital.helipadSpawn or hospital.vehicleSpawn
    if not spawn then
        notify(src, '~r~Aucun point de sortie configuré pour ce véhicule.')
        return
    end

    -- Sortie occupée ?
    for _, veh in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(veh) - vector3(spawn.x, spawn.y, spawn.z)) < 4.0 then
            notify(src, '~r~La sortie du garage est occupée.')
            return
        end
    end

    local veh = CreateVehicle(GetHashKey(model), spawn.x, spawn.y, spawn.z, spawn.w, true, true)
    if veh == 0 then
        notify(src, '~r~Impossible de sortir le véhicule.')
        return
    end
    local plate = (Config.PlatePrefix .. src):sub(1, 8)
    SetVehicleNumberPlateText(veh, plate)
    vehicleCooldownUntil[src] = now + Config.VehicleCooldown
    TriggerClientEvent('neocity-ems:client:vehicleSpawned', src, NetworkGetNetworkIdFromEntity(veh), plate)
    notify(src, '~g~' .. vehicleConfig.label .. ' sorti du garage.')
end)

RegisterNetEvent('neocity-ems:server:returnVehicle', function(netId)
    local src = source
    if not requireOnDuty(src, 'garage') then return end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if veh == 0 or not DoesEntityExist(veh) then
        notify(src, '~r~Véhicule introuvable.')
        return
    end
    local plate = GetVehicleNumberPlateText(veh):gsub('%s+', '')
    if plate:sub(1, #Config.PlatePrefix) ~= Config.PlatePrefix and plate ~= 'NEOCITY' then
        notify(src, '~r~Ce n\'est pas un véhicule de service EMS.')
        return
    end
    local coords = pedCoords(src)
    if not coords or #(coords - GetEntityCoords(veh)) > 12.0 then
        notify(src, '~r~Tu es trop loin du véhicule.')
        return
    end
    DeleteEntity(veh)
    vehicleCooldownUntil[src] = nil
    notify(src, '~g~Véhicule rangé au garage.')
end)

-- ---------------------------------------------------------------------------
-- Pharmacie
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:pharmacy', function()
    local src = source
    local xPlayer = requireOnDuty(src, 'pharmacy')
    if not xPlayer then return end
    if not nearAnyPoint(src, 'pharmacyPoint', 5.0) then
        notify(src, '~r~Tu dois être à la pharmacie de l\'hôpital.')
        return
    end
    local ok, remaining = checkCooldown(src, 'pharmacy', Config.Pharmacy.cooldown)
    if not ok then
        notify(src, ('~r~Pharmacie : attends encore %s s.'):format(remaining))
        return
    end

    local given, missing = {}, {}
    for _, entry in ipairs(Config.Pharmacy.items) do
        local item = xPlayer.getInventoryItem(entry.item)
        if not item then
            missing[#missing + 1] = entry.item
        elseif xPlayer.canCarryItem and not xPlayer.canCarryItem(entry.item, entry.amount) then
            notify(src, '~r~Tu ne peux pas porter plus de ' .. entry.label .. '.')
        else
            xPlayer.addInventoryItem(entry.item, entry.amount)
            given[#given + 1] = ('%sx %s'):format(entry.amount, entry.label)
        end
    end

    if #given > 0 then
        setCooldown(src, 'pharmacy')
        notify(src, '~g~Matériel récupéré : ' .. table.concat(given, ', '))
    end
    if #missing > 0 then
        notify(src, '~r~Items absents de la base : ' .. table.concat(missing, ', ')
            .. ' (importe sql/neocity-ems.sql)')
        debugLog('Items manquants en base : ' .. table.concat(missing, ', '))
    end
end)

-- ---------------------------------------------------------------------------
-- Appels d'urgence
-- ---------------------------------------------------------------------------
local function createCall(src, message)
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    message = tostring(message or ''):sub(1, Config.Calls.maxMessageLength)
    if message == '' then message = 'Besoin d\'aide médicale !' end

    local ok, remaining = checkCooldown(src, 'call', Config.Calls.cooldown)
    if not ok then
        notify(src, ('~r~Tu as déjà appelé les EMS. Réessaie dans %s s.'):format(remaining))
        return
    end

    local coords = pedCoords(src)
    if not coords then return end
    setCooldown(src, 'call')

    local id = nextCallId
    nextCallId = nextCallId + 1
    calls[id] = {
        id = id, caller = src, name = xPlayer.getName(),
        coords = coords, message = message,
        createdAt = os.time(), acceptedBy = nil,
    }

    local count = onDutyCount()
    if count == 0 then
        notify(src, '~y~Aucun EMS en service pour le moment. Ton appel est enregistré.')
    else
        notify(src, '~g~Appel envoyé aux EMS en service (' .. count .. ').')
    end

    for emsSrc in pairs(onDuty) do
        local ems = ESX.GetPlayerFromId(emsSrc)
        if ems and isEMS(ems) then
            local emsCoords = pedCoords(emsSrc)
            local dist = emsCoords and math.floor(#(emsCoords - coords)) or 0
            notify(emsSrc, ('~r~[EMS] Appel #%s à %sm : %s'):format(id, dist, message))
            TriggerClientEvent('chat:addMessage', emsSrc, {
                color = { 220, 50, 50 },
                args = { '[EMS] Appel #' .. id, xPlayer.getName() .. ' : ' .. message
                    .. '  (touche ' .. Config.Keys.acceptCall .. ' pour accepter)' },
            })
            TriggerClientEvent('neocity-ems:client:newCall', emsSrc, {
                id = id, name = xPlayer.getName(), message = message,
                coords = { x = coords.x, y = coords.y, z = coords.z },
            })
        end
    end
    debugLog(('Appel #%s de %s : %s'):format(id, xPlayer.getName(), message))
end

RegisterCommand(Config.Calls.command, function(src, args)
    if src == 0 then return end
    createCall(src, table.concat(args, ' '))
end, false)

if Config.Calls.alias and Config.Calls.alias ~= '' then
    RegisterCommand(Config.Calls.alias, function(src, args)
        if src == 0 then return end
        createCall(src, table.concat(args, ' '))
    end, false)
end

-- Appel depuis l'écran de mort
RegisterNetEvent('neocity-ems:server:callFromDeath', function()
    local src = source
    if not deadPlayers[src] then return end
    createCall(src, 'Je suis inconscient, j\'ai besoin d\'un EMS !')
end)

local function acceptCall(src, callId)
    local xPlayer = requireOnDuty(src, nil)
    if not xPlayer then return end

    local call
    if callId and calls[callId] and not calls[callId].acceptedBy then
        call = calls[callId]
    else
        -- dernier appel non accepté
        for id = nextCallId - 1, 1, -1 do
            if calls[id] and not calls[id].acceptedBy then call = calls[id] break end
        end
    end
    if not call then
        notify(src, '~y~Aucun appel en attente.')
        return
    end

    call.acceptedBy = src
    notify(src, '~g~Appel #' .. call.id .. ' accepté. GPS posé sur le patient.')
    if ESX.GetPlayerFromId(call.caller) then
        notify(call.caller, '~g~Un EMS est en route vers toi (' .. xPlayer.getName() .. ').')
    end
    TriggerClientEvent('neocity-ems:client:callAccepted', src, call.id,
        { x = call.coords.x, y = call.coords.y, z = call.coords.z })
    for emsSrc in pairs(onDuty) do
        if emsSrc ~= src then
            TriggerClientEvent('neocity-ems:client:callTaken', emsSrc, call.id)
        end
    end
end

RegisterNetEvent('neocity-ems:server:acceptCall', function(callId)
    acceptCall(source, tonumber(callId))
end)

RegisterCommand(Config.Calls.acceptCommand, function(src)
    if src == 0 then return end
    acceptCall(src, nil)
end, false)

RegisterCommand('annulerems', function(src)
    if src == 0 then return end
    for id, call in pairs(calls) do
        if call.caller == src then
            calls[id] = nil
            for emsSrc in pairs(onDuty) do
                TriggerClientEvent('neocity-ems:client:callTaken', emsSrc, id)
            end
            notify(src, '~y~Appel EMS annulé.')
            return
        end
    end
    notify(src, '~y~Tu n\'as aucun appel en cours.')
end, false)

-- Expiration des appels + factures
CreateThread(function()
    while true do
        Wait(10000)
        local now = os.time()
        for id, call in pairs(calls) do
            if now - call.createdAt > Config.Calls.expireAfter then
                calls[id] = nil
                for emsSrc in pairs(onDuty) do
                    TriggerClientEvent('neocity-ems:client:callTaken', emsSrc, id)
                end
                if ESX.GetPlayerFromId(call.caller) then
                    notify(call.caller, '~y~Ton appel EMS a expiré. Rappelle avec /'
                        .. Config.Calls.command .. ' si besoin.')
                end
            end
        end
        for patient, bill in pairs(pendingBills) do
            if now > bill.expiresAt then
                pendingBills[patient] = nil
                TriggerClientEvent('neocity-ems:client:billClosed', patient)
                if ESX.GetPlayerFromId(bill.from) then
                    notify(bill.from, '~y~Facture expirée sans réponse du patient.')
                end
            end
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Soins : soin léger + réanimation (2 étapes, durée vérifiée côté serveur)
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:startTreatment', function(kind, target)
    local src = source
    target = tonumber(target)
    if kind ~= 'heal' and kind ~= 'revive' then return end
    local xPlayer = requireOnDuty(src, kind)
    if not xPlayer then return end
    if not target or target == src or not ESX.GetPlayerFromId(target) then
        notify(src, '~r~Patient invalide.')
        return
    end
    if distanceBetween(src, target) > Config.Treatment.maxDistance then
        notify(src, '~r~Patient trop loin.')
        return
    end

    local cooldown = kind == 'heal' and Config.Treatment.healCooldown
        or Config.Treatment.reviveCooldown
    local ok, remaining = checkCooldown(src, kind, cooldown)
    if not ok then
        notify(src, ('~r~Attends encore %s s.'):format(remaining))
        return
    end

    local targetPed = GetPlayerPed(target)
    local targetHealth = targetPed ~= 0 and GetEntityHealth(targetPed) or 0
    if kind == 'heal' then
        if deadPlayers[target] or targetHealth <= 0 then
            notify(src, '~r~Ce patient est inconscient : réanime-le d\'abord.')
            return
        end
        if targetHealth >= 200 then
            notify(src, '~y~Ce patient est déjà en pleine forme.')
            return
        end
    else
        if not deadPlayers[target] and targetHealth > 0 then
            notify(src, '~y~Ce patient n\'est pas inconscient.')
            return
        end
    end

    if Config.Treatment.consumeItems then
        local itemName = kind == 'heal' and Config.Treatment.healItem
            or Config.Treatment.reviveItem
        local item = xPlayer.getInventoryItem(itemName)
        if not item or item.count < 1 then
            notify(src, '~r~Il te manque : ' .. itemName .. ' (pharmacie de l\'hôpital).')
            return
        end
    end

    pendingTreatment[src] = { kind = kind, target = target, startedAt = GetGameTimer() }
    local duration = kind == 'heal' and Config.Treatment.healDuration
        or Config.Treatment.reviveDuration
    TriggerClientEvent('neocity-ems:client:playTreatment', src, kind, duration)
end)

RegisterNetEvent('neocity-ems:server:completeTreatment', function()
    local src = source
    local pending = pendingTreatment[src]
    pendingTreatment[src] = nil
    if not pending then return end

    local xPlayer = requireOnDuty(src, pending.kind)
    if not xPlayer then return end
    local target = pending.target
    local xTarget = ESX.GetPlayerFromId(target)
    if not xTarget then return end

    local duration = pending.kind == 'heal' and Config.Treatment.healDuration
        or Config.Treatment.reviveDuration
    if GetGameTimer() - pending.startedAt < duration - 500 then
        debugLog(('Traitement trop rapide refusé pour %s'):format(src))
        return
    end
    if distanceBetween(src, target) > Config.Treatment.maxDistance + 1.0 then
        notify(src, '~r~Patient trop loin, soin interrompu.')
        return
    end

    if Config.Treatment.consumeItems then
        local itemName = pending.kind == 'heal' and Config.Treatment.healItem
            or Config.Treatment.reviveItem
        local item = xPlayer.getInventoryItem(itemName)
        if not item or item.count < 1 then return end
        xPlayer.removeInventoryItem(itemName, 1)
    end

    setCooldown(src, pending.kind)
    if pending.kind == 'heal' then
        TriggerClientEvent('neocity-ems:client:applyHeal', target, Config.Treatment.healAmount)
        notify(src, '~g~Patient soigné.')
        notify(target, '~g~Un EMS t\'a soigné.')
    else
        deadPlayers[target] = nil
        clearCarryFor(target)
        TriggerClientEvent('neocity-ems:client:applyRevive', target, Config.Treatment.reviveHealth)
        notify(src, '~g~Patient réanimé.')
        notify(target, '~g~Un EMS t\'a réanimé.')
    end
end)

RegisterNetEvent('neocity-ems:server:cancelTreatment', function()
    pendingTreatment[source] = nil
end)

-- ---------------------------------------------------------------------------
-- Portage / mise en véhicule
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:carry', function(target)
    local src = source
    target = tonumber(target)
    if not requireOnDuty(src, nil) then return end
    if not target or target == src or not ESX.GetPlayerFromId(target) then return end
    if distanceBetween(src, target) > Config.Treatment.maxDistance then
        notify(src, '~r~Patient trop loin.')
        return
    end
    local ped = GetPlayerPed(target)
    local health = ped ~= 0 and GetEntityHealth(ped) or 200
    if not deadPlayers[target] and health > 120 then
        notify(src, '~y~Ce patient peut marcher, pas besoin de le porter.')
        return
    end
    carryPairs[src] = target
    TriggerClientEvent('neocity-ems:client:startCarry', src, target)
    TriggerClientEvent('neocity-ems:client:beingCarried', target, src)
end)

RegisterNetEvent('neocity-ems:server:stopCarry', function(target)
    local src = source
    target = tonumber(target)
    if not target or carryPairs[src] ~= target then return end
    clearCarryFor(src)
end)

RegisterNetEvent('neocity-ems:server:putInVehicle', function(target, netId)
    local src = source
    target = tonumber(target)
    if not requireOnDuty(src, nil) then return end
    if not target or not ESX.GetPlayerFromId(target) then return end
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) then
        notify(src, '~r~Véhicule introuvable.')
        return
    end
    local coords = pedCoords(src)
    if not coords or #(coords - GetEntityCoords(veh)) > 8.0 then
        notify(src, '~r~Tu es trop loin du véhicule.')
        return
    end
    if distanceBetween(src, target) > 6.0 then
        notify(src, '~r~Patient trop loin.')
        return
    end
    if carryPairs[src] ~= target then
        notify(src, '~r~Tu ne portes pas ce patient.')
        return
    end
    carryPairs[src] = nil
    TriggerClientEvent('neocity-ems:client:stopCarry', src)
    TriggerClientEvent('neocity-ems:client:putInVehicle', target, netId)
    notify(src, '~g~Patient installé dans le véhicule.')
end)

RegisterNetEvent('neocity-ems:server:takeOutVehicle', function(target)
    local src = source
    target = tonumber(target)
    if not requireOnDuty(src, nil) then return end
    if not target or not ESX.GetPlayerFromId(target) then return end
    if distanceBetween(src, target) > 8.0 then
        notify(src, '~r~Patient trop loin.')
        return
    end
    TriggerClientEvent('neocity-ems:client:takeOutVehicle', target)
    notify(src, '~g~Patient sorti du véhicule.')
end)

-- ---------------------------------------------------------------------------
-- Mort / respawn
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:playerDied', function()
    local src = source
    if not Config.Death.enabled then return end
    if not deadPlayers[src] then
        deadPlayers[src] = { time = os.time() }
        local xPlayer = ESX.GetPlayerFromId(src)
        debugLog(('%s est inconscient'):format(xPlayer and xPlayer.getName() or src))
    end
    local required = onDutyCount() > 0 and Config.Death.respawnTime
        or Config.Death.respawnTimeNoEMS
    TriggerClientEvent('neocity-ems:client:deathTimer', src, required, onDutyCount())
end)

RegisterNetEvent('neocity-ems:server:requestRespawn', function()
    local src = source
    if not Config.Death.enabled then return end
    local dead = deadPlayers[src]
    if not dead then return end
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    local required = onDutyCount() > 0 and Config.Death.respawnTime
        or Config.Death.respawnTimeNoEMS
    local elapsed = os.time() - dead.time
    if elapsed < required - 2 then
        notify(src, ('~r~Respawn possible dans %s s. Appelle les EMS !')
            :format(required - elapsed))
        TriggerClientEvent('neocity-ems:client:deathTimer', src, required - elapsed, onDutyCount())
        return
    end

    deadPlayers[src] = nil
    clearCarryFor(src)

    -- Frais d'hôpital : banque d'abord, puis liquide, sans bloquer le respawn
    local fee = Config.Death.respawnFee
    if fee > 0 then
        local bank = xPlayer.getAccount('bank').money
        local fromBank = math.min(bank, fee)
        if fromBank > 0 then xPlayer.removeAccountMoney('bank', fromBank) end
        local rest = fee - fromBank
        if rest > 0 then
            local cash = xPlayer.getMoney()
            local fromCash = math.min(cash, rest)
            if fromCash > 0 then xPlayer.removeMoney(fromCash) end
        end
        notify(src, ('~y~Frais d\'hôpital : %s$'):format(fee))
    end
    if Config.Death.loseCashOnRespawn > 0 then
        local lose = math.min(xPlayer.getMoney(), Config.Death.loseCashOnRespawn)
        if lose > 0 then xPlayer.removeMoney(lose) end
    end

    -- Hôpital le plus proche
    local coords = pedCoords(src)
    local best, bestDist
    for _, hospital in ipairs(Config.Hospitals) do
        if hospital.respawnPoint and coords then
            local d = #(coords - vector3(hospital.respawnPoint.x,
                hospital.respawnPoint.y, hospital.respawnPoint.z))
            if not bestDist or d < bestDist then best, bestDist = hospital, d end
        end
    end
    best = best or Config.Hospitals[1]
    local p = best.respawnPoint
    TriggerClientEvent('neocity-ems:client:respawn', src,
        { x = p.x, y = p.y, z = p.z, w = p.w }, best.name)
end)

-- ---------------------------------------------------------------------------
-- Facturation avec acceptation du patient
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:createBill', function(target, amount)
    local src = source
    target = tonumber(target)
    amount = math.floor(tonumber(amount) or 0)
    local xPlayer = requireOnDuty(src, 'bill')
    if not xPlayer then return end
    if not target or target == src or not ESX.GetPlayerFromId(target) then
        notify(src, '~r~Patient invalide.')
        return
    end
    if amount < Config.Billing.minAmount or amount > Config.Billing.maxAmount then
        notify(src, ('~r~Montant entre %s$ et %s$.')
            :format(Config.Billing.minAmount, Config.Billing.maxAmount))
        return
    end
    if distanceBetween(src, target) > Config.Treatment.maxDistance + 2.0 then
        notify(src, '~r~Patient trop loin.')
        return
    end
    if pendingBills[target] then
        notify(src, '~y~Ce patient a déjà une facture en attente.')
        return
    end
    local ok, remaining = checkCooldown(src, 'bill', Config.Billing.cooldown)
    if not ok then
        notify(src, ('~r~Attends encore %s s avant de refacturer.'):format(remaining))
        return
    end
    setCooldown(src, 'bill')
    pendingBills[target] = {
        from = src, amount = amount,
        expiresAt = os.time() + Config.Billing.acceptTimeout,
    }
    notify(src, ('~y~Facture de %s$ envoyée, en attente du patient...'):format(amount))
    TriggerClientEvent('neocity-ems:client:billPrompt', target, amount, xPlayer.getName())
end)

RegisterNetEvent('neocity-ems:server:answerBill', function(accepted)
    local src = source -- le patient
    local bill = pendingBills[src]
    if not bill then return end
    pendingBills[src] = nil
    TriggerClientEvent('neocity-ems:client:billClosed', src)

    local xPatient = ESX.GetPlayerFromId(src)
    local xEMS = ESX.GetPlayerFromId(bill.from)
    if not xPatient then return end

    if not accepted then
        notify(src, '~y~Facture refusée.')
        if xEMS then notify(bill.from, '~r~Le patient a refusé la facture.') end
        return
    end

    local bank = xPatient.getAccount('bank').money
    local cash = xPatient.getMoney()
    if bank + cash < bill.amount then
        notify(src, '~r~Fonds insuffisants pour payer cette facture.')
        if xEMS then notify(bill.from, '~r~Le patient n\'a pas les fonds.') end
        return
    end
    local fromBank = math.min(bank, bill.amount)
    if fromBank > 0 then xPatient.removeAccountMoney('bank', fromBank) end
    local rest = bill.amount - fromBank
    if rest > 0 then xPatient.removeMoney(rest) end
    notify(src, ('~g~Facture de %s$ payée. Merci !'):format(bill.amount))

    if not xEMS then return end
    local emsShare = math.floor(bill.amount * Config.Billing.emsSharePercent / 100)
    local societyShare = bill.amount - emsShare

    local function payEMS(amount)
        if amount > 0 then xEMS.addAccountMoney('bank', amount) end
        notify(bill.from, ('~g~Facture payée : +%s$ sur ton compte.'):format(amount))
    end

    if societyShare > 0 and GetResourceState('esx_addonaccount') == 'started' then
        TriggerEvent('esx_addonaccount:getSharedAccount', Config.Billing.societyAccount,
            function(account)
                if account then
                    account.addMoney(societyShare)
                    payEMS(emsShare)
                else
                    payEMS(bill.amount) -- pas de compte société : tout à l'EMS
                end
            end)
    else
        payEMS(bill.amount)
    end
end)

-- ---------------------------------------------------------------------------
-- Annonce EMS
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:announce', function(message)
    local src = source
    local xPlayer = requireOnDuty(src, 'announce')
    if not xPlayer then return end
    message = tostring(message or ''):sub(1, Config.Announce.maxLength)
    if message == '' then return end
    local ok, remaining = checkCooldown(src, 'announce', Config.Announce.cooldown)
    if not ok then
        notify(src, ('~r~Attends encore %s s avant une nouvelle annonce.'):format(remaining))
        return
    end
    setCooldown(src, 'announce')
    TriggerClientEvent('neocity-ems:client:announce', -1, message, xPlayer.getName())
end)

-- ---------------------------------------------------------------------------
-- Boss : recrutement, grades, coffre société, liste de service
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:bossAction', function(action, target)
    local src = source
    target = tonumber(target)
    local xPlayer = requireOnDuty(src, 'boss')
    if not xPlayer then return end
    if not target or not ESX.GetPlayerFromId(target) then
        notify(src, '~r~Joueur invalide.')
        return
    end
    if target ~= src and distanceBetween(src, target) > 5.0 then
        notify(src, '~r~Joueur trop loin.')
        return
    end
    local xTarget = ESX.GetPlayerFromId(target)
    local targetName = xTarget.getName()

    if action == 'hire' then
        if isEMS(xTarget) then
            notify(src, '~y~Ce joueur est déjà EMS.')
            return
        end
        xTarget.setJob(Config.JobName, 0)
        notify(src, '~g~' .. targetName .. ' recruté comme EMS.')
        notify(target, '~g~Tu as été recruté dans les EMS de Neocity !')
    elseif action == 'promote' then
        if not isEMS(xTarget) then notify(src, '~r~Ce joueur n\'est pas EMS.') return end
        local newGrade = grade(xTarget) + 1
        if newGrade > (Config.MaxGrade or 3) then
            notify(src, '~y~Grade maximum déjà atteint.')
            return
        end
        xTarget.setJob(Config.JobName, newGrade)
        notify(src, ('~g~%s promu au grade %s.'):format(targetName, newGrade))
        notify(target, ('~g~Tu as été promu EMS grade %s !'):format(newGrade))
    elseif action == 'demote' then
        if not isEMS(xTarget) then notify(src, '~r~Ce joueur n\'est pas EMS.') return end
        local newGrade = grade(xTarget) - 1
        if newGrade < 0 then notify(src, '~y~Grade minimum déjà atteint.') return end
        xTarget.setJob(Config.JobName, newGrade)
        notify(src, ('~y~%s rétrogradé au grade %s.'):format(targetName, newGrade))
        notify(target, ('~y~Tu as été rétrogradé EMS grade %s.'):format(newGrade))
    elseif action == 'fire' then
        if not isEMS(xTarget) then notify(src, '~r~Ce joueur n\'est pas EMS.') return end
        if target == src then notify(src, '~r~Tu ne peux pas te licencier toi-même.') return end
        onDuty[target] = nil
        syncDuty(target)
        xTarget.setJob('unemployed', 0)
        notify(src, '~y~' .. targetName .. ' licencié des EMS.')
        notify(target, '~r~Tu as été licencié des EMS.')
    end
end)

RegisterNetEvent('neocity-ems:server:societyMoney', function(action, amount)
    local src = source
    amount = math.floor(tonumber(amount) or 0)
    local xPlayer = requireOnDuty(src, 'boss')
    if not xPlayer then return end
    if amount <= 0 or amount > 100000 then
        notify(src, '~r~Montant invalide.')
        return
    end
    if GetResourceState('esx_addonaccount') ~= 'started' then
        notify(src, '~r~esx_addonaccount n\'est pas démarré : pas de coffre société.')
        return
    end
    TriggerEvent('esx_addonaccount:getSharedAccount', Config.Billing.societyAccount,
        function(account)
            if not account then
                notify(src, '~r~Compte société introuvable (voir sql/neocity-ems.sql).')
                return
            end
            if action == 'deposit' then
                if xPlayer.getAccount('bank').money < amount then
                    notify(src, '~r~Fonds insuffisants sur ton compte.')
                    return
                end
                xPlayer.removeAccountMoney('bank', amount)
                account.addMoney(amount)
                notify(src, ('~g~%s$ déposés dans le coffre EMS.'):format(amount))
            elseif action == 'withdraw' then
                if account.money < amount then
                    notify(src, '~r~Le coffre EMS ne contient pas cette somme.')
                    return
                end
                account.removeMoney(amount)
                xPlayer.addAccountMoney('bank', amount)
                notify(src, ('~g~%s$ retirés du coffre EMS.'):format(amount))
            end
        end)
end)

RegisterNetEvent('neocity-ems:server:requestDutyList', function()
    local src = source
    if not requireEMS(src, nil) then return end
    local list = {}
    for emsSrc in pairs(onDuty) do
        local xPlayer = ESX.GetPlayerFromId(emsSrc)
        if xPlayer and isEMS(xPlayer) then
            list[#list + 1] = {
                name = xPlayer.getName(),
                grade = grade(xPlayer),
                gradeLabel = xPlayer.job.grade_label or '',
            }
        end
    end
    TriggerClientEvent('neocity-ems:client:dutyList', src, list)
end)

-- ---------------------------------------------------------------------------
-- Diagnostic + nettoyage
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:server:debug', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    local msg = ('job=%s grade=%s service=%s EMS en service=%s')
        :format(xPlayer.job.name, grade(xPlayer), tostring(onDuty[src] == true), onDutyCount())
    print(('[neocity-ems] DEBUG %s (%s) : %s'):format(xPlayer.getName(), src, msg))
    notify(src, '~b~[EMS DEBUG] ' .. msg)
end)

AddEventHandler('playerDropped', function()
    local src = source
    onDuty[src] = nil
    deadPlayers[src] = nil
    pendingTreatment[src] = nil
    pendingBills[src] = nil
    lastAction[src] = nil
    vehicleCooldownUntil[src] = nil
    clearCarryFor(src)
    for id, call in pairs(calls) do
        if call.caller == src then
            calls[id] = nil
            for emsSrc in pairs(onDuty) do
                TriggerClientEvent('neocity-ems:client:callTaken', emsSrc, id)
            end
        end
    end
end)

CreateThread(function()
    Wait(1000)
    print('[neocity-ems] Job EMS Neocity démarré (ESX Legacy, job "'
        .. Config.JobName .. '"). Debug = ' .. tostring(Config.Debug))
    if GetResourceState('esx_ambulancejob') == 'started' and Config.Death.enabled then
        print('[neocity-ems] ATTENTION : esx_ambulancejob est démarré en même temps.'
            .. ' Désactive-le ou mets Config.Death.enabled = false.')
    end
end)
