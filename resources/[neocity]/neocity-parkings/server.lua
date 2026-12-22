--[[
    Neocity Parkings - Serveur
    Rangement de vehicules par joueur, sauvegarde dans
    data/parkings.json (dans le dossier de la ressource).
    ATTENTION : si tu remplaces le dossier de la ressource par une
    nouvelle version, garde ton fichier data/parkings.json, sinon
    les vehicules ranges sont perdus.
]]

ESX = exports['es_extended']:getSharedObject()

local RESOURCE = GetCurrentResourceName()
local DATA_FILE = 'data/parkings.json'
local stored = {} -- [identifier] = { { plate, label, props }, ... }
local lastOperation = {}
local pendingRetrieve = {} -- [source] = vehicule sorti, en attente de confirmation

local function notify(src, msg) TriggerClientEvent('esx:showNotification', src, msg) end
local function debugLog(msg)
    if Config.Debug then print('[neocity-parkings] ' .. msg) end
end

local function loadData()
    local raw = LoadResourceFile(RESOURCE, DATA_FILE)
    if not raw or raw == '' then
        stored = {}
        debugLog('Aucun fichier de rangement, on part de zero.')
        return
    end
    local ok, decoded = pcall(json.decode, raw)
    if ok and type(decoded) == 'table' then
        stored = decoded
        local count = 0
        for _ in pairs(stored) do count = count + 1 end
        debugLog(('Rangement charge : %d joueur(s).'):format(count))
    else
        -- Fichier corrompu : on le sauvegarde au lieu de l'ecraser.
        SaveResourceFile(RESOURCE, 'data/parkings-corrompu-' .. os.time() .. '.json', raw, -1)
        stored = {}
        print('[neocity-parkings] ATTENTION : data/parkings.json illisible, copie de secours creee.')
    end
end

local function saveData()
    SaveResourceFile(RESOURCE, DATA_FILE, json.encode(stored), -1)
end

CreateThread(loadData)

local function nearParking(src, parkingKey)
    local parking = Config.GetParking(parkingKey)
    if not parking then return nil end
    local ped = GetPlayerPed(src)
    if ped == 0 then return nil end
    local coords = GetEntityCoords(ped)
    local valet = vector3(parking.valet.x, parking.valet.y, parking.valet.z)
    -- 12 m : le joueur peut etre dans son vehicule a cote du voiturier.
    if #(coords - valet) > 12.0 then return nil end
    return parking
end

local function checkCooldown(src)
    local now = os.time()
    if lastOperation[src] and (now - lastOperation[src]) < Config.Cooldown then
        notify(src, '~y~Le voiturier est occupé, attends quelques secondes.')
        return false
    end
    lastOperation[src] = now
    return true
end

local function charge(src, xPlayer, fee)
    if not fee or fee <= 0 then return true end
    if xPlayer.getMoney() >= fee then
        xPlayer.removeMoney(fee)
        return true
    end
    if xPlayer.getAccount('bank').money >= fee then
        xPlayer.removeAccountMoney('bank', fee)
        return true
    end
    notify(src, ('~r~Il te faut %d$ pour le parking.'):format(fee))
    return false
end

local function publicList(identifier)
    local list = {}
    for _, vehicle in ipairs(stored[identifier] or {}) do
        list[#list + 1] = { plate = vehicle.plate, label = vehicle.label }
    end
    return list
end

RegisterNetEvent('neocity-parkings:server:requestMenu', function(parkingKey)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    if not nearParking(src, parkingKey) then
        notify(src, '~r~Tu dois être près du voiturier du parking.')
        return
    end
    TriggerClientEvent('neocity-parkings:client:openMenu', src, parkingKey,
        publicList(xPlayer.identifier))
end)

RegisterNetEvent('neocity-parkings:server:store', function(parkingKey, props)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer or type(props) ~= 'table' then return end
    if not nearParking(src, parkingKey) then
        notify(src, '~r~Tu dois être près du voiturier du parking.')
        return
    end
    if not checkCooldown(src) then return end

    local plate = tostring(props.plate or ''):gsub('%s+', ' '):upper()
    local model = tonumber(props.model)
    if plate == '' or not model then
        notify(src, '~r~Véhicule illisible, rangement refusé.')
        return
    end
    for _, prefix in ipairs(Config.BlockedPlatePrefixes) do
        if plate:sub(1, #prefix) == prefix then
            notify(src, '~r~Les véhicules de service ne se rangent pas au parking public.')
            return
        end
    end

    local identifier = xPlayer.identifier
    stored[identifier] = stored[identifier] or {}
    if #stored[identifier] >= Config.MaxStoredVehicles then
        notify(src, ('~r~Tu as déjà %d véhicules rangés (maximum).'):format(Config.MaxStoredVehicles))
        return
    end
    for _, vehicle in ipairs(stored[identifier]) do
        if vehicle.plate == plate then
            notify(src, '~r~Un véhicule avec cette plaque est déjà rangé.')
            return
        end
    end
    if not charge(src, xPlayer, Config.StoreFee) then return end

    props.plate = plate
    stored[identifier][#stored[identifier] + 1] = {
        plate = plate,
        label = tostring(props.label or plate):sub(1, 40),
        props = props,
        storedAt = os.time(),
        parking = parkingKey,
    }
    saveData()
    TriggerClientEvent('neocity-parkings:client:stored', src, plate)
    debugLog(('%s a range %s au parking %s.'):format(xPlayer.getName(), plate, parkingKey))
end)

RegisterNetEvent('neocity-parkings:server:retrieve', function(parkingKey, plate)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    if not nearParking(src, parkingKey) then
        notify(src, '~r~Tu dois être près du voiturier du parking.')
        return
    end
    if not checkCooldown(src) then return end
    plate = tostring(plate or ''):upper()

    local identifier = xPlayer.identifier
    local list = stored[identifier] or {}
    local index = nil
    for i, vehicle in ipairs(list) do
        if vehicle.plate == plate then index = i break end
    end
    if not index then
        notify(src, '~r~Ce véhicule n\'est pas dans ton rangement.')
        return
    end
    if not charge(src, xPlayer, Config.RetrieveFee) then return end

    local vehicle = table.remove(list, index)
    pendingRetrieve[src] = vehicle
    saveData()
    TriggerClientEvent('neocity-parkings:client:spawnStored', src, parkingKey, vehicle.props)
    debugLog(('%s a recupere %s au parking %s.'):format(xPlayer.getName(), plate, parkingKey))
end)

-- Le client confirme que le vehicule est bien apparu.
RegisterNetEvent('neocity-parkings:server:spawnOk', function(plate)
    local src = source
    if pendingRetrieve[src] and pendingRetrieve[src].plate == tostring(plate or ''):upper() then
        pendingRetrieve[src] = nil
    end
end)

-- La sortie etait occupee : on remet le vehicule dans le rangement.
RegisterNetEvent('neocity-parkings:server:spawnFailed', function(plate)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    local vehicle = pendingRetrieve[src]
    pendingRetrieve[src] = nil
    if not xPlayer or not vehicle then return end
    stored[xPlayer.identifier] = stored[xPlayer.identifier] or {}
    stored[xPlayer.identifier][#stored[xPlayer.identifier] + 1] = vehicle
    saveData()
    notify(src, '~y~Sortie occupée : ton véhicule [' .. vehicle.plate
        .. '] est retourné dans le rangement, réessaie.')
end)

AddEventHandler('playerDropped', function()
    local src = source
    lastOperation[src] = nil
    -- Sortie non confirmee : le vehicule retourne dans le rangement.
    local vehicle = pendingRetrieve[src]
    pendingRetrieve[src] = nil
    if vehicle then
        local xPlayer = ESX.GetPlayerFromId(src)
        if xPlayer then
            stored[xPlayer.identifier] = stored[xPlayer.identifier] or {}
            stored[xPlayer.identifier][#stored[xPlayer.identifier] + 1] = vehicle
            saveData()
        end
    end
end)

debugLog('Serveur charge.')
