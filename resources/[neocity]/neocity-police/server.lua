--[[
    Neocity Police - Serveur
    Validation de tout : job, grade, service, distances reelles,
    cooldowns, montants. Le client ne fait qu'afficher et demander.
]]

ESX = exports['es_extended']:getSharedObject()

local onDuty = {}
local cuffed = {}       -- [target] = officer
local escorting = {}    -- [officer] = target
local calls = {}
local nextCallId = 1
local pendingFines = {} -- [target] = { from, amount, expiresAt }
local lastAction = {}
local vehicleCooldownUntil = {}

local function notify(src, msg) TriggerClientEvent('esx:showNotification', src, msg) end
local function debugLog(msg)
    if Config.Debug then print('[neocity-police] ' .. msg) end
end

local function isPolice(xPlayer)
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

local function requirePolice(src, action)
    local xPlayer = ESX.GetPlayerFromId(src)
    if not isPolice(xPlayer) then
        notify(src, '~r~Tu n\'es pas policier.')
        return nil
    end
    if action and grade(xPlayer) < (Config.MinGrade[action] or 0) then
        notify(src, '~r~Ton grade ne permet pas cette action.')
        return nil
    end
    return xPlayer
end

local function requireOnDuty(src, action)
    local xPlayer = requirePolice(src, action)
    if not xPlayer then return nil end
    if not onDuty[src] then
        notify(src, '~r~Tu dois être en service (commissariat).')
        return nil
    end
    return xPlayer
end

local function syncDuty(src)
    TriggerClientEvent('neocity-police:client:syncDuty', src, onDuty[src] == true)
end

RegisterNetEvent('neocity-police:server:requestSync', function()
    syncDuty(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if isPolice(xPlayer) and onDuty[source] then
        for _, call in pairs(calls) do
            TriggerClientEvent('neocity-police:client:newCall', source, call)
        end
    end
end)

-- Service
RegisterNetEvent('neocity-police:server:toggleDuty', function()
    local src = source
    if not requirePolice(src, 'duty') then return end
    if not nearPoint(src, Config.Station.dutyPoint, 6.0) then
        notify(src, '~r~Tu dois être au commissariat pour prendre ton service.')
        return
    end
    onDuty[src] = not onDuty[src] or nil
    syncDuty(src)
    notify(src, onDuty[src] and '🟢 Tu es en service. Bon courage, officier.'
        or '🔴 Service terminé.')
    if onDuty[src] then
        for _, call in pairs(calls) do
            TriggerClientEvent('neocity-police:client:newCall', src, call)
        end
    end
end)

-- Garage
RegisterNetEvent('neocity-police:server:spawnVehicle', function(model)
    local src = source
    local xPlayer = requireOnDuty(src, 'garage')
    if not xPlayer then return end
    if not nearPoint(src, Config.Station.garagePoint, 8.0) then
        notify(src, '~r~Tu dois être au garage du commissariat.')
        return
    end
    local vehicle = nil
    for _, v in ipairs(Config.Vehicles) do
        if v.model == model then vehicle = v break end
    end
    if not vehicle then return end
    if grade(xPlayer) < vehicle.minGrade then
        notify(src, '~r~Ton grade ne permet pas ce véhicule.')
        return
    end
    local now = os.time()
    if vehicleCooldownUntil[src] and vehicleCooldownUntil[src] > now then
        notify(src, ('~y~Attends encore %d s avant de ressortir un véhicule.')
            :format(vehicleCooldownUntil[src] - now))
        return
    end
    vehicleCooldownUntil[src] = now + Config.VehicleCooldown
    local plate = (Config.PlatePrefix .. src):sub(1, 8)
    local spawn = Config.Station.vehicleSpawn
    TriggerClientEvent('neocity-police:client:spawnVehicle', src, vehicle.model,
        { x = spawn.x, y = spawn.y, z = spawn.z, w = spawn.w }, plate)
end)

RegisterNetEvent('neocity-police:server:vehicleFailed', function()
    vehicleCooldownUntil[source] = os.time() + 1
end)

-- Armurerie
RegisterNetEvent('neocity-police:server:takeWeapon', function(weaponName)
    local src = source
    local xPlayer = requireOnDuty(src, 'armory')
    if not xPlayer then return end
    if not nearPoint(src, Config.Station.armoryPoint, 6.0) then
        notify(src, '~r~Tu dois être à l\'armurerie.')
        return
    end
    local entry = nil
    for _, w in ipairs(Config.Armory.weapons) do
        if w.weapon == weaponName then entry = w break end
    end
    if not entry then return end
    if grade(xPlayer) < entry.minGrade then
        notify(src, '~r~Ton grade ne permet pas cette arme.')
        return
    end
    local ok, remaining = checkCooldown(src, 'armory:' .. weaponName, Config.Armory.cooldown)
    if not ok then
        notify(src, ('~y~Armurerie : attends encore %d s pour cette arme.'):format(remaining))
        return
    end
    setCooldown(src, 'armory:' .. weaponName)
    xPlayer.addWeapon(entry.weapon, entry.ammo)
    if Config.Armory.armor and Config.Armory.armor > 0 then
        xPlayer.setArmor(Config.Armory.armor)
    end
    notify(src, '🔫 ' .. entry.label .. ' récupéré à l\'armurerie.')
end)

-- Actions sur joueur proche
RegisterNetEvent('neocity-police:server:action', function(action, target)
    local src = source
    if not requireOnDuty(src, 'cuff') then return end
    target = tonumber(target)
    if not target or target == src or not ESX.GetPlayerFromId(target) then return end
    if distanceBetween(src, target) > 4.0 then
        notify(src, '~r~Le joueur est trop loin.')
        return
    end
    local xTarget = ESX.GetPlayerFromId(target)

    if action == 'cuff' then
        if cuffed[target] then
            cuffed[target] = nil
            if escorting[src] == target then
                escorting[src] = nil
                TriggerClientEvent('neocity-police:client:setEscort', target, nil)
            end
            TriggerClientEvent('neocity-police:client:setCuffed', target, false)
            notify(src, '🔓 Menottes retirées.')
        else
            cuffed[target] = src
            TriggerClientEvent('neocity-police:client:setCuffed', target, true)
            notify(src, '🔗 Joueur menotté.')
        end
    elseif action == 'escort' then
        if not cuffed[target] then
            notify(src, '~r~Le joueur doit être menotté pour être escorté.')
            return
        end
        if escorting[src] == target then
            escorting[src] = nil
            TriggerClientEvent('neocity-police:client:setEscort', target, nil)
            notify(src, '🚶 Escorte arrêtée.')
        else
            escorting[src] = target
            TriggerClientEvent('neocity-police:client:setEscort', target, src)
            notify(src, '🚶 Tu escortes le joueur.')
        end
    elseif action == 'putVehicle' then
        if escorting[src] == target then escorting[src] = nil end
        TriggerClientEvent('neocity-police:client:putInVehicle', target)
    elseif action == 'outVehicle' then
        TriggerClientEvent('neocity-police:client:outOfVehicle', target)
    elseif action == 'search' then
        local items = {}
        for _, item in ipairs(xTarget.getInventory()) do
            if item.count and item.count > 0 then
                items[#items + 1] = item.label .. ' x' .. item.count
            end
        end
        local weapons = {}
        for _, weapon in ipairs(xTarget.getLoadout()) do
            weapons[#weapons + 1] = weapon.label or weapon.name
        end
        TriggerClientEvent('chat:addMessage', src, { args = { 'Fouille',
            ('%s | Argent : %d$ | Objets : %s | Armes : %s'):format(
                xTarget.getName(), xTarget.getMoney(),
                #items > 0 and table.concat(items, ', ') or 'rien',
                #weapons > 0 and table.concat(weapons, ', ') or 'aucune') } })
        notify(target, '🔎 Un policier te fouille.')
    elseif action == 'identity' then
        TriggerClientEvent('chat:addMessage', src, { args = { 'Identité',
            ('%s | Métier : %s (%s)'):format(xTarget.getName(),
                xTarget.job.label or xTarget.job.name,
                xTarget.job.grade_label or tostring(xTarget.job.grade)) } })
        notify(target, '🪪 Un policier contrôle ton identité.')
    end
end)

-- Amendes
RegisterNetEvent('neocity-police:server:fine', function(target, amount)
    local src = source
    local xPlayer = requireOnDuty(src, 'fine')
    if not xPlayer then return end
    target = tonumber(target)
    amount = math.floor(tonumber(amount) or 0)
    if not target or target == src or not ESX.GetPlayerFromId(target) then return end
    if distanceBetween(src, target) > 4.0 then
        notify(src, '~r~Le joueur est trop loin.')
        return
    end
    if amount < Config.Fines.minAmount or amount > Config.Fines.maxAmount then
        notify(src, ('~r~Amende entre %d$ et %d$.'):format(Config.Fines.minAmount, Config.Fines.maxAmount))
        return
    end
    local ok, remaining = checkCooldown(src, 'fine', Config.Fines.cooldown)
    if not ok then
        notify(src, ('~y~Attends encore %d s.'):format(remaining))
        return
    end
    setCooldown(src, 'fine')
    pendingFines[target] = {
        from = src, amount = amount,
        expiresAt = os.time() + Config.Fines.acceptTimeout,
    }
    TriggerClientEvent('neocity-police:client:fineRequest', target, xPlayer.getName(), amount)
    notify(src, ('🧾 Amende de %d$ envoyée, en attente de réponse.'):format(amount))
end)

RegisterNetEvent('neocity-police:server:fineAnswer', function(accepted)
    local src = source
    local fine = pendingFines[src]
    pendingFines[src] = nil
    if not fine or os.time() > fine.expiresAt then return end
    local xTarget = ESX.GetPlayerFromId(src)
    if not xTarget then return end
    if not accepted then
        notify(src, '🧾 Tu as refusé l\'amende.')
        if ESX.GetPlayerFromId(fine.from) then
            notify(fine.from, '~r~Le joueur a refusé l\'amende.')
        end
        return
    end
    if xTarget.getAccount('bank').money >= fine.amount then
        xTarget.removeAccountMoney('bank', fine.amount)
    elseif xTarget.getMoney() >= fine.amount then
        xTarget.removeMoney(fine.amount)
    else
        notify(src, '~r~Tu n\'as pas assez d\'argent pour payer l\'amende.')
        if ESX.GetPlayerFromId(fine.from) then
            notify(fine.from, '~r~Le joueur ne peut pas payer l\'amende.')
        end
        return
    end
    local paidToSociety = false
    if GetResourceState('esx_addonaccount') == 'started' then
        TriggerEvent('esx_addonaccount:getSharedAccount', Config.Fines.societyAccount,
            function(account)
                if account then
                    account.addMoney(fine.amount)
                    paidToSociety = true
                end
            end)
    end
    if not paidToSociety then
        local xOfficer = ESX.GetPlayerFromId(fine.from)
        if xOfficer then xOfficer.addMoney(fine.amount) end
    end
    notify(src, ('🧾 Amende de %d$ payée.'):format(fine.amount))
    if ESX.GetPlayerFromId(fine.from) then
        notify(fine.from, ('✅ Amende de %d$ payée.'):format(fine.amount))
    end
end)

-- Appels /police et /911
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
        notify(src, ('~y~Tu as déjà appelé la police, attends %d s.'):format(remaining))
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
    for officerSrc in pairs(onDuty) do
        if isPolice(ESX.GetPlayerFromId(officerSrc)) then
            TriggerClientEvent('neocity-police:client:newCall', officerSrc, call)
            sent = sent + 1
        end
    end
    notify(src, sent > 0 and '🚨 La police a reçu ton appel.'
        or '~y~Aucun policier en service, ton appel est enregistré.')
    debugLog(('Appel #%d de %s : %s'):format(call.id, call.name, message))
end

RegisterCommand(Config.Calls.command, function(src, args)
    if src > 0 then createCall(src, table.concat(args, ' ')) end
end, false)
RegisterCommand(Config.Calls.alias, function(src, args)
    if src > 0 then createCall(src, table.concat(args, ' ')) end
end, false)

-- Appel externe (bot accueil commissariat de neocity-bots)
AddEventHandler('neocity-police:server:externalCall', function(src, message)
    createCall(src, message)
end)

RegisterNetEvent('neocity-police:server:acceptCall', function(callId)
    local src = source
    local xPlayer = requireOnDuty(src)
    if not xPlayer then return end
    local call = calls[tonumber(callId) or 0]
    if not call or call.accepted then return end
    call.accepted = true
    TriggerClientEvent('neocity-police:client:setWaypoint', src, call.coords)
    for officerSrc in pairs(onDuty) do
        TriggerClientEvent('neocity-police:client:callAccepted', officerSrc, call.id, xPlayer.getName())
    end
    if ESX.GetPlayerFromId(call.from) then
        notify(call.from, '🚓 Un policier est en route.')
    end
end)

CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for id, call in pairs(calls) do
            if now - call.createdAt > Config.Calls.expireAfter then
                calls[id] = nil
                TriggerClientEvent('neocity-police:client:callRemoved', -1, id)
            end
        end
    end
end)

-- Annonce
RegisterNetEvent('neocity-police:server:announce', function(message)
    local src = source
    if not requireOnDuty(src, 'announce') then return end
    message = tostring(message or ''):sub(1, Config.Announce.maxLength)
    if message == '' then
        notify(src, '~y~Écris le message d\'annonce dans le menu F6.')
        return
    end
    local ok, remaining = checkCooldown(src, 'announce', Config.Announce.cooldown)
    if not ok then
        notify(src, ('~y~Attends encore %d s.'):format(remaining))
        return
    end
    setCooldown(src, 'announce')
    TriggerClientEvent('chat:addMessage', -1, {
        color = { 50, 110, 255 }, args = { '🚓 Police Neocity', message },
    })
end)

-- Boss
RegisterNetEvent('neocity-police:server:boss', function(action, target)
    local src = source
    if not requirePolice(src, 'boss') then return end
    target = tonumber(target)
    local xTarget = target and ESX.GetPlayerFromId(target) or nil
    if not xTarget or distanceBetween(src, target) > 5.0 then
        notify(src, '~r~Joueur cible introuvable ou trop loin.')
        return
    end
    if action == 'recruit' then
        xTarget.setJob(Config.JobName, 0)
        notify(src, '✅ ' .. xTarget.getName() .. ' recruté dans la police.')
        notify(target, '👮 Tu as été recruté dans la police de Neocity.')
    elseif action == 'promote' and isPolice(xTarget) then
        local newGrade = math.min(grade(xTarget) + 1, Config.MaxGrade)
        xTarget.setJob(Config.JobName, newGrade)
        notify(src, '⬆ ' .. xTarget.getName() .. ' promu grade ' .. newGrade .. '.')
        notify(target, '⬆ Tu as été promu grade ' .. newGrade .. '.')
    elseif action == 'demote' and isPolice(xTarget) then
        local newGrade = math.max(grade(xTarget) - 1, 0)
        xTarget.setJob(Config.JobName, newGrade)
        notify(src, '⬇ ' .. xTarget.getName() .. ' rétrogradé grade ' .. newGrade .. '.')
    elseif action == 'fire' and isPolice(xTarget) then
        xTarget.setJob('unemployed', 0)
        onDuty[target] = nil
        syncDuty(target)
        notify(src, '❌ ' .. xTarget.getName() .. ' licencié.')
        notify(target, '❌ Tu as été licencié de la police.')
    else
        notify(src, '~r~Action impossible sur ce joueur.')
    end
end)

RegisterNetEvent('neocity-police:server:society', function(action, amount)
    local src = source
    local xPlayer = requirePolice(src, 'boss')
    if not xPlayer then return end
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then
        notify(src, '~y~Saisis un montant dans le menu.')
        return
    end
    if GetResourceState('esx_addonaccount') ~= 'started' then
        notify(src, '~r~Coffre indisponible : esx_addonaccount n\'est pas démarré.')
        return
    end
    TriggerEvent('esx_addonaccount:getSharedAccount', Config.Fines.societyAccount,
        function(account)
            if not account then
                notify(src, '~r~Compte société introuvable (voir SQL).')
                return
            end
            if action == 'deposit' then
                if xPlayer.getMoney() >= amount then
                    xPlayer.removeMoney(amount)
                    account.addMoney(amount)
                    notify(src, ('💰 %d$ déposés. Coffre : %d$'):format(amount, account.money))
                else
                    notify(src, '~r~Pas assez d\'argent liquide.')
                end
            elseif action == 'withdraw' then
                if account.money >= amount then
                    account.removeMoney(amount)
                    xPlayer.addMoney(amount)
                    notify(src, ('💰 %d$ retirés. Coffre : %d$'):format(amount, account.money))
                else
                    notify(src, '~r~Le coffre n\'a pas assez d\'argent.')
                end
            end
        end)
end)

AddEventHandler('playerDropped', function()
    local src = source
    onDuty[src] = nil
    cuffed[src] = nil
    escorting[src] = nil
    pendingFines[src] = nil
    lastAction[src] = nil
    vehicleCooldownUntil[src] = nil
end)

debugLog('Serveur charge.')
