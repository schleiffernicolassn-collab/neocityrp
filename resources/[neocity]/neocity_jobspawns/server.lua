-- neocity_jobspawns v3.1.0 — serveur
-- Spawns, garages et blips des métiers NeoCity (ESX Legacy).
-- Toutes les actions sensibles sont validées ici : métier (alias compris),
-- distance, plaque, modèle et cooldowns. Le client ne fait qu'afficher.

local ESX = exports['es_extended']:getSharedObject()
local RESOURCE = GetCurrentResourceName()
local FILE = 'garages.json'

local positions = {}        -- positions custom (garages.json), noms canoniques
local vehicleCooldown = {}  -- [source] = os.time() de la dernière sortie
local spawnCooldown = {}    -- [source] = os.time() du dernier /spawnmetier
local pendingVehicle = {}   -- [source] = { job, model, at } sortie en cours
local lastGarageRequest = {} -- [source] = GetGameTimer() anti-spam
local lastReturn = {}       -- [source] = GetGameTimer() anti-spam retour

local function notify(src, message)
    TriggerClientEvent('neocity:notify', src, message)
end

local function isFiniteNumber(value)
    return type(value) == 'number' and value == value
        and value ~= math.huge and value ~= -math.huge
end

-- Position valide : coordonnées finies (NaN / infini rejetés), bornes larges
-- mais réalistes pour la map, cap (h) optionnel mais fini s'il est présent.
local function validPos(pos)
    return type(pos) == 'table'
        and isFiniteNumber(pos.x) and isFiniteNumber(pos.y) and isFiniteNumber(pos.z)
        and math.abs(pos.x) < 10000 and math.abs(pos.y) < 10000
        and pos.z > -1000 and pos.z < 5000
        and (pos.h == nil or isFiniteNumber(pos.h))
end

local function normalizeHeading(heading)
    if not isFiniteNumber(heading) then return 0.0 end
    return (heading % 360.0 + 360.0) % 360.0
end

local VALID_KINDS = { garage = true, vehicle = true, spawn = true }

-- Ne conserve du garages.json que des entrées propres : jobs connus
-- (alias convertis en nom canonique), types connus, positions valides.
-- Protège contre un fichier édité à la main ou corrompu partiellement.
local function sanitizePositions(data)
    local clean = {}
    if type(data) ~= 'table' then return clean end
    for job, kinds in pairs(data) do
        local canonical = Config.CanonicalJob(job)
        if canonical and type(kinds) == 'table' then
            for kind, pos in pairs(kinds) do
                if VALID_KINDS[kind] and validPos(pos) then
                    clean[canonical] = clean[canonical] or {}
                    clean[canonical][kind] = {
                        x = pos.x, y = pos.y, z = pos.z,
                        h = normalizeHeading(pos.h)
                    }
                end
            end
        end
    end
    return clean
end

-- Chargement des positions sauvegardées.
-- Si garages.json n'existe pas encore (premier démarrage), on tente de le
-- créer avec {} : selon les hébergeurs SaveResourceFile crée le fichier ou
-- non, donc en cas d'échec on l'écrit clairement dans la console et le
-- README explique comment le créer à la main. Le zip de mise à jour ne
-- contient volontairement pas de garages.json pour ne jamais écraser les
-- positions custom existantes.
do
    local raw = LoadResourceFile(RESOURCE, FILE)
    if raw and raw ~= '' then
        local ok, decoded = pcall(json.decode, raw)
        if ok and type(decoded) == 'table' then
            positions = sanitizePositions(decoded)
        else
            print(('[neocity_jobspawns] ATTENTION : %s est illisible (JSON invalide). '
                .. 'Une copie a été sauvegardée dans garages.json.bak, '
                .. 'les positions par défaut du config seront utilisées.'):format(FILE))
            SaveResourceFile(RESOURCE, 'garages.json.bak', raw, -1)
            positions = {}
        end
    else
        positions = {}
        if not SaveResourceFile(RESOURCE, FILE, '{}', -1) then
            print(('[neocity_jobspawns] ATTENTION : impossible de créer %s automatiquement. '
                .. 'Créez un fichier %s contenant {} dans le dossier de la ressource, '
                .. 'sinon /setgarage ne pourra pas sauvegarder les positions.'):format(FILE, FILE))
        end
    end
end

-- Diagnostic de démarrage (Config.Debug) : si ces lignes n'apparaissent pas
-- dans la console serveur, la ressource n'a tout simplement pas démarré
-- (mauvais nom de dossier, ensure absent, dépendance manquante...).
if Config.Debug then
    local jobs, aliases = {}, {}
    for job in pairs(Config.Jobs) do jobs[#jobs + 1] = job end
    table.sort(jobs)
    for alias, canonical in pairs(Config.JobAliases) do
        aliases[#aliases + 1] = alias .. '->' .. canonical
    end
    table.sort(aliases)
    local customCount = 0
    for _ in pairs(positions) do customCount = customCount + 1 end
    print(('[neocity_jobspawns] serveur démarré, version %s, framework ESX Legacy (es_extended : %s, esx_menu_default : %s)')
        :format(GetResourceMetadata(RESOURCE, 'version', 0) or '?',
            GetResourceState('es_extended'), GetResourceState('esx_menu_default')))
    print('[neocity_jobspawns] jobs connus : ' .. table.concat(jobs, ', ')
        .. ' | alias : ' .. table.concat(aliases, ', '))
    print(('[neocity_jobspawns] positions custom chargées depuis %s : %d métier(s). '
        .. 'Diagnostic en jeu : /neocitydebug (console F8 côté joueur).')
        :format(FILE, customCount))
end

local function sendPositions(src)
    TriggerClientEvent('neocity:garagesSync', src, positions)
end

-- Métier canonique du joueur, ou nil si son job ESX n'est pas géré ici.
local function playerJob(src)
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer or not xPlayer.job then return nil end
    return Config.CanonicalJob(xPlayer.job.name)
end

local function jobPoint(job, kind)
    local custom = positions[job] and positions[job][kind]
    if custom then return vector3(custom.x, custom.y, custom.z) end
    local cfg = Config.Jobs[job]
    if kind == 'vehicle' then
        local v = cfg.vehicleSpawn
        return vector3(v.x, v.y, v.z)
    end
    local v = cfg[kind]
    return vector3(v.x, v.y, v.z)
end

local function playerDistanceTo(src, point)
    local ped = GetPlayerPed(src)
    if ped == 0 then return nil end
    return #(GetEntityCoords(ped) - point)
end

-- Demande des positions (connexion / restart). Anti-spam léger : 1 par seconde.
RegisterNetEvent('neocity:requestGarages', function()
    local src = source
    local now = GetGameTimer()
    if lastGarageRequest[src] and now - lastGarageRequest[src] < 1000 then return end
    lastGarageRequest[src] = now
    sendPositions(src)
end)

-- /setgarage <métier> [garage|vehicle|spawn] — admins (ACE neocity.setgarage).
-- Accepte les alias (fire, ems, mecano, lspd...) et les majuscules.
RegisterCommand('setgarage', function(src, args)
    if src == 0 then
        print('[neocity_jobspawns] Utilise /setgarage en jeu, pas depuis la console.')
        return
    end
    if not IsPlayerAceAllowed(src, 'neocity.setgarage') then
        notify(src, 'Permission admin requise (ACE neocity.setgarage).')
        return
    end

    local job = Config.CanonicalJob(args[1])
    local kind = args[2] and string.lower(args[2]) or 'garage'
    if not job or not VALID_KINDS[kind] then
        notify(src, 'Usage : /setgarage police|ambulance|firefighter|mechanic [garage|vehicle|spawn] (alias acceptés : lspd, ems, fire, mecano)')
        return
    end

    TriggerClientEvent('neocity:capturePosition', src, job, kind)
end, false)

RegisterNetEvent('neocity:savePosition', function(job, kind, pos)
    local src = source
    if not IsPlayerAceAllowed(src, 'neocity.setgarage') then return end

    local canonical = Config.CanonicalJob(job)
    local normalizedKind = type(kind) == 'string' and string.lower(kind) or nil
    if not canonical or not VALID_KINDS[normalizedKind] or not validPos(pos) then
        notify(src, 'Position refusée : métier, type ou coordonnées invalides.')
        return
    end

    local distance = playerDistanceTo(src, vector3(pos.x, pos.y, pos.z))
    if not distance or distance > 8.0 then
        notify(src, 'Position refusée : tu es trop loin du point à enregistrer.')
        return
    end

    positions[canonical] = positions[canonical] or {}
    positions[canonical][normalizedKind] = {
        x = pos.x, y = pos.y, z = pos.z, h = normalizeHeading(pos.h)
    }

    if SaveResourceFile(RESOURCE, FILE, json.encode(positions), -1) then
        TriggerClientEvent('neocity:garagesSync', -1, positions)
        notify(src, ('Position « %s » du métier %s sauvegardée.'):format(normalizedKind, Config.Jobs[canonical].label))
    else
        notify(src, 'Erreur de sauvegarde sur le serveur : vérifie que garages.json existe et est accessible en écriture.')
        print('[neocity_jobspawns] SaveResourceFile a échoué pour ' .. FILE)
    end
end)

-- /spawnmetier : téléportation au spawn du métier, avec cooldown anti-abus.
RegisterNetEvent('neocity:jobSpawn', function()
    local src = source
    local job = playerJob(src)
    if not job then
        notify(src, 'Ton métier n\'a pas de point de spawn NeoCity.')
        return
    end

    local ped = GetPlayerPed(src)
    if ped ~= 0 and GetVehiclePedIsIn(ped, false) ~= 0 then
        notify(src, 'Descends du véhicule avant d\'utiliser /spawnmetier.')
        return
    end

    local cooldown = Config.JobSpawnCooldown or 60
    local now = os.time()
    if spawnCooldown[src] and now - spawnCooldown[src] < cooldown then
        local remaining = cooldown - (now - spawnCooldown[src])
        notify(src, ('Attends encore %d seconde%s avant de réutiliser /spawnmetier.'):format(remaining, remaining > 1 and 's' or ''))
        return
    end

    spawnCooldown[src] = now
    TriggerClientEvent('neocity:teleportJob', src, job)
end)

-- Sortie de véhicule de service. Chaque refus est expliqué au joueur.
RegisterNetEvent('neocity:vehicleRequest', function(model)
    local src = source
    if type(model) ~= 'string' then return end

    local job = playerJob(src)
    if not job then
        notify(src, 'Ton métier n\'a pas de garage NeoCity.')
        return
    end
    local cfg = Config.Jobs[job]

    local ped = GetPlayerPed(src)
    if ped == 0 then return end
    if GetVehiclePedIsIn(ped, false) ~= 0 then
        notify(src, 'Descends de ton véhicule avant d\'en sortir un autre.')
        return
    end

    local distance = playerDistanceTo(src, jobPoint(job, 'garage'))
    if not distance or distance > 8.0 then
        notify(src, 'Tu es trop loin du garage pour sortir un véhicule.')
        return
    end

    local allowed = false
    for _, vehicle in ipairs(cfg.vehicles) do
        if vehicle.model == model then allowed = true break end
    end
    if not allowed then
        notify(src, 'Ce modèle n\'est pas autorisé pour ton métier.')
        return
    end

    -- Sortie déjà occupée (vérification serveur, avant tout cooldown).
    local spawnPoint = jobPoint(job, 'vehicle')
    for _, entity in ipairs(GetAllVehicles()) do
        if DoesEntityExist(entity) and #(GetEntityCoords(entity) - spawnPoint) < 4.0 then
            notify(src, 'Sortie du garage occupée, dégage le véhicule qui gêne.')
            return
        end
    end

    local cooldown = Config.VehicleCooldown or 5
    local now = os.time()
    if vehicleCooldown[src] and now - vehicleCooldown[src] < cooldown then
        local remaining = cooldown - (now - vehicleCooldown[src])
        notify(src, ('Attends encore %d seconde%s avant de ressortir un véhicule.'):format(remaining, remaining > 1 and 's' or ''))
        return
    end

    vehicleCooldown[src] = now
    pendingVehicle[src] = { job = job, model = model, at = now }

    -- Plaque unique par joueur connecté : NEO + id serveur (8 caractères max).
    local plate = ('%s%05d'):format(string.upper(Config.PlatePrefix or 'NEO'), src % 100000)
    TriggerClientEvent('neocity:createVehicle', src, job, model, plate)
end)

-- Le client confirme la création : le cooldown normal s'applique.
RegisterNetEvent('neocity:vehicleCreated', function()
    pendingVehicle[source] = nil
end)

-- Le client signale un échec de création (sortie occupée entre-temps,
-- modèle qui ne charge pas...). On ne punit pas le joueur : le cooldown
-- restant est réduit à 1 seconde. Validé par la demande en attente pour
-- éviter qu'un client modifié s'en serve pour annuler le cooldown à volonté.
RegisterNetEvent('neocity:vehicleFailed', function()
    local src = source
    local pending = pendingVehicle[src]
    if not pending then return end
    pendingVehicle[src] = nil
    if os.time() - pending.at <= 20 and vehicleCooldown[src] then
        local cooldown = Config.VehicleCooldown or 5
        vehicleCooldown[src] = os.time() - math.max(cooldown - 1, 0)
    end
end)

local function isServicePlate(plate)
    if type(plate) ~= 'string' then return false end
    local cleaned = string.upper((plate:gsub('%s+', '')))
    local prefix = string.upper(Config.PlatePrefix or 'NEO')
    -- NEOCITY = anciennes plaques v3.0, toujours acceptées au retour.
    return cleaned == 'NEOCITY' or cleaned:sub(1, #prefix) == prefix
end

-- Retour du véhicule : validation complète côté serveur, puis suppression
-- par le serveur lui-même (le client ne supprime plus rien tout seul).
RegisterNetEvent('neocity:returnVehicle', function(netId)
    local src = source

    local nowMs = GetGameTimer()
    if lastReturn[src] and nowMs - lastReturn[src] < 2000 then return end
    lastReturn[src] = nowMs

    local job = playerJob(src)
    if not job then
        notify(src, 'Ton métier n\'a pas de garage NeoCity.')
        return
    end
    if type(netId) ~= 'number' then return end

    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        notify(src, 'Véhicule introuvable sur le serveur, réessaie dans quelques secondes.')
        return
    end

    local ped = GetPlayerPed(src)
    if ped == 0 or GetVehiclePedIsIn(ped, false) ~= vehicle
        or GetPedInVehicleSeat(vehicle, -1) ~= ped then
        notify(src, 'Tu dois être le conducteur du véhicule pour le ranger.')
        return
    end

    if not isServicePlate(GetVehicleNumberPlateText(vehicle)) then
        notify(src, 'Ce véhicule n\'est pas un véhicule de service NeoCity.')
        return
    end

    local modelHash = GetEntityModel(vehicle)
    local allowed = false
    for _, entry in ipairs(Config.Jobs[job].vehicles) do
        if GetHashKey(entry.model) == modelHash then allowed = true break end
    end
    if not allowed then
        notify(src, 'Ce modèle ne correspond pas aux véhicules de ton métier.')
        return
    end

    if #(GetEntityCoords(vehicle) - jobPoint(job, 'garage')) > 10.0 then
        notify(src, 'Tu es trop loin du garage pour ranger le véhicule.')
        return
    end

    for seat = 0, 6 do
        if GetPedInVehicleSeat(vehicle, seat) ~= 0 then
            notify(src, 'Un passager est encore à bord, fais-le descendre d\'abord.')
            return
        end
    end

    -- Tout est valide : le conducteur descend, puis le serveur supprime le
    -- véhicule après avoir revérifié qu'il est bien vide.
    TriggerClientEvent('neocity:leaveVehicleForReturn', src, netId)
    SetTimeout(1600, function()
        if not DoesEntityExist(vehicle) then return end
        for seat = -1, 6 do
            if GetPedInVehicleSeat(vehicle, seat) ~= 0 then
                notify(src, 'Retour annulé : quelqu\'un est encore dans le véhicule.')
                return
            end
        end
        DeleteEntity(vehicle)
        notify(src, 'Véhicule rangé. Merci pour ton service !')
    end)
end)

AddEventHandler('playerDropped', function()
    local src = source
    vehicleCooldown[src] = nil
    spawnCooldown[src] = nil
    pendingVehicle[src] = nil
    lastGarageRequest[src] = nil
    lastReturn[src] = nil
end)
