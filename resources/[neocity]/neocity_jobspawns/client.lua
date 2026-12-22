-- neocity_jobspawns v3.1.0 — client
-- Spawns, garages et blips des métiers NeoCity (ESX Legacy).

local ESX = exports['es_extended']:getSharedObject()
local RESOURCE = GetCurrentResourceName()

local currentJob = nil -- toujours le nom canonique (voir Config.CanonicalJob)
local rawJob = nil     -- nom de job ESX brut, pour le diagnostic
local positions = {}   -- positions custom reçues du serveur (garages.json)
local blips = {}
local menuOpen = false
local lastReturnAt = 0 -- anti double-appui sur E au retour du véhicule
local lastWarnedJob = nil -- évite de répéter l'alerte job non reconnu

local function debugPrint(message)
    if Config.Debug then
        print('[neocity_jobspawns] ' .. message)
    end
end

local function knownJobsList()
    local names = {}
    for job in pairs(Config.Jobs) do names[#names + 1] = job end
    table.sort(names)
    local aliases = {}
    for alias, canonical in pairs(Config.JobAliases) do
        aliases[#aliases + 1] = alias .. '->' .. canonical
    end
    table.sort(aliases)
    return table.concat(names, ', '), table.concat(aliases, ', ')
end

do
    local jobs, aliases = knownJobsList()
    debugPrint(('client démarré, version %s, framework ESX Legacy (es_extended : %s, esx_menu_default : %s)')
        :format(GetResourceMetadata(RESOURCE, 'version', 0) or '?',
            GetResourceState('es_extended'), GetResourceState('esx_menu_default')))
    debugPrint('jobs connus : ' .. jobs .. ' | alias : ' .. aliases)
    debugPrint('si aucun blip ni marqueur en jeu : tape /neocitydebug et regarde la console F8.')
end

local function notify(message)
    if type(message) == 'string' and ESX and ESX.ShowNotification then
        ESX.ShowNotification(message)
    end
end

RegisterNetEvent('neocity:notify', notify)

-- Position effective d'un job : position custom (garages.json) si elle existe,
-- sinon celle du config. Renvoie nil si le job est inconnu (plus de crash).
local function coord(job, kind)
    local canonical = Config.CanonicalJob(job)
    if not canonical then return nil end

    local custom = positions[canonical] and positions[canonical][kind]
    if type(custom) == 'table'
        and type(custom.x) == 'number'
        and type(custom.y) == 'number'
        and type(custom.z) == 'number' then
        return vector4(custom.x, custom.y, custom.z, type(custom.h) == 'number' and custom.h or 0.0)
    end

    local cfg = Config.Jobs[canonical]
    if kind == 'vehicle' then return cfg.vehicleSpawn end
    return cfg[kind]
end

local function removeBlips()
    for _, blip in ipairs(blips) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    blips = {}
end

local function refreshBlips()
    removeBlips()
    if not Config.Blips.enabled then return end

    for job, cfg in pairs(Config.Jobs) do
        if (not Config.Blips.onlyOwnJob or job == currentJob) and not (Config.GarageHandledElsewhere and Config.GarageHandledElsewhere[job]) then
            local v = coord(job, 'garage')
            if v then
                local blip = AddBlipForCoord(v.x, v.y, v.z)
                SetBlipSprite(blip, Config.Blips.sprite)
                SetBlipDisplay(blip, 4)
                SetBlipScale(blip, Config.Blips.scale)
                SetBlipColour(blip, Config.Blips.colors[job] or 0)
                SetBlipAsShortRange(blip, true)
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentString('Garage ' .. cfg.label .. ' - NeoCity')
                EndTextCommandSetBlipName(blip)
                blips[#blips + 1] = blip
            end
        end
    end
end

local function closeGarageMenu()
    if ESX.UI and ESX.UI.Menu and ESX.UI.Menu.Close then
        pcall(ESX.UI.Menu.Close, 'default', RESOURCE, 'garage')
    end
    menuOpen = false
end

-- Met à jour le métier courant (nom canonique, alias résolus).
-- Ferme le menu garage s'il était ouvert : il ne doit pas survivre
-- à un changement de métier.
local function setCurrentJob(jobName)
    rawJob = type(jobName) == 'string' and jobName or nil
    local canonical = Config.CanonicalJob(jobName)
    if canonical ~= currentJob and menuOpen then
        closeGarageMenu()
    end
    currentJob = canonical

    if rawJob and not canonical and lastWarnedJob ~= rawJob then
        lastWarnedJob = rawJob
        local jobs, aliases = knownJobsList()
        -- Message volontairement toujours affiché (pas seulement en Debug) :
        -- c'est LA cause la plus probable d'un « aucun blip ni marqueur ».
        print(('[neocity_jobspawns] ATTENTION : ton job ESX « %s » n\'est pas reconnu, '
            .. 'donc aucun blip ni marqueur ne s\'affichera. Jobs attendus : %s. '
            .. 'Alias acceptés : %s. Corrige le nom du job dans ESX (table jobs) '
            .. 'ou ajoute un alias dans Config.JobAliases. Tape /neocitydebug pour vérifier.')
            :format(rawJob, jobs, aliases))
    elseif canonical then
        lastWarnedJob = nil
        if Config.GarageHandledElsewhere and Config.GarageHandledElsewhere[canonical] then
            debugPrint(('job reconnu : %s (ESX : %s), garage géré par une autre ressource (neocity-ems / neocity-police) : pas de blip/marqueur ici, /spawnmetier reste actif.')
                :format(canonical, rawJob or '?'))
        else
            debugPrint(('job reconnu : %s (ESX : %s), blip et marqueur du garage actifs.')
                :format(canonical, rawJob or '?'))
        end
    end

    refreshBlips()
end

RegisterNetEvent('neocity:garagesSync', function(data)
    if type(data) ~= 'table' then return end
    positions = data
    refreshBlips()
end)

-- Le serveur demande la position actuelle du joueur (commande /setgarage).
RegisterNetEvent('neocity:capturePosition', function(job, kind)
    local ped = PlayerPedId()
    local v = GetEntityCoords(ped)
    TriggerServerEvent('neocity:savePosition', job, kind, {
        x = v.x, y = v.y, z = v.z, h = GetEntityHeading(ped)
    })
end)

RegisterNetEvent('esx:playerLoaded', function(player)
    setCurrentJob(player and player.job and player.job.name or nil)
    TriggerServerEvent('neocity:requestGarages')
end)

RegisterNetEvent('esx:setJob', function(job)
    setCurrentJob(job and job.name or nil)
end)

-- Cas d'un restart de la ressource alors que le joueur est déjà en jeu :
-- esx:playerLoaded ne sera pas rejoué, on récupère le job directement.
CreateThread(function()
    -- On attend que le job soit chargé, même si ce n'est pas un métier
    -- NeoCity : les positions doivent être demandées dans tous les cas,
    -- au cas où le joueur changerait de métier ensuite.
    while true do
        local playerData = ESX.GetPlayerData and ESX.GetPlayerData() or nil
        if playerData and playerData.job and playerData.job.name then
            setCurrentJob(playerData.job.name)
            TriggerServerEvent('neocity:requestGarages')
            break
        end
        Wait(500)
    end
end)

RegisterCommand('spawnmetier', function()
    TriggerServerEvent('neocity:jobSpawn')
end, false)

-- Diagnostic en jeu : à taper quand « rien ne fonctionne ».
-- Affiche dans le chat (et en notification) le job ESX, sa reconnaissance,
-- la position du garage utilisée et l'état du menu/blips.
RegisterCommand('neocitydebug', function()
    local playerData = ESX.GetPlayerData and ESX.GetPlayerData() or nil
    local esxJob = playerData and playerData.job and playerData.job.name or rawJob
    local canonical = Config.CanonicalJob(esxJob)
    local jobs, aliases = knownJobsList()

    local lines = {}
    lines[#lines + 1] = ('Version %s | es_extended : %s | esx_menu_default : %s')
        :format(GetResourceMetadata(RESOURCE, 'version', 0) or '?',
            GetResourceState('es_extended'), GetResourceState('esx_menu_default'))
    lines[#lines + 1] = 'Job ESX actuel : ' .. tostring(esxJob or 'inconnu (pas encore chargé ?)')
    if canonical then
        lines[#lines + 1] = 'Job NeoCity reconnu : ' .. canonical .. ' OK'
        if Config.GarageHandledElsewhere and Config.GarageHandledElsewhere[canonical] then
            lines[#lines + 1] = 'Garage : géré par neocity-ems ou neocity-police (Config.GarageHandledElsewhere) -> aucun blip/marqueur garage ici, c\'est voulu, /spawnmetier reste actif'
        end
        local garage = coord(canonical, 'garage')
        local source = (positions[canonical] and positions[canonical].garage)
            and 'garages.json (position custom)' or 'config.lua (position par défaut)'
        if garage then
            local distance = #(GetEntityCoords(PlayerPedId()) - vector3(garage.x, garage.y, garage.z))
            lines[#lines + 1] = ('Garage : x=%.1f y=%.1f z=%.1f (%s), tu es à %.1f m (marqueur visible à moins de 20 m, touche E à moins de %.1f m)')
                :format(garage.x, garage.y, garage.z, source, distance, Config.GarageDistance)
        else
            lines[#lines + 1] = 'Garage : AUCUNE position trouvée, vérifie config.lua / garages.json'
        end
    else
        lines[#lines + 1] = 'Job NeoCity : NON RECONNU -> aucun blip ni marqueur, c\'est normal tant que le job n\'est pas corrigé'
        lines[#lines + 1] = 'Jobs attendus : ' .. jobs .. ' | alias : ' .. aliases
    end
    lines[#lines + 1] = ('Blips affichés : %d (onlyOwnJob=%s, donc 1 seul blip : celui de ton métier) | menu garage ouvert : %s')
        :format(#blips, tostring(Config.Blips.onlyOwnJob), menuOpen and 'oui' or 'non')

    for _, line in ipairs(lines) do
        print('[neocity_jobspawns] ' .. line)
        TriggerEvent('chat:addMessage', {
            color = { 0, 160, 255 },
            args = { 'NeoCity Debug', line }
        })
    end
    notify(canonical
        and ('NeoCity : job ' .. canonical .. ' reconnu, voir le chat / F8 pour le détail.')
        or 'NeoCity : job NON RECONNU, voir le chat / F8 pour le détail.')
end, false)

RegisterNetEvent('neocity:teleportJob', function(job)
    local v = coord(job, 'spawn')
    if not v then
        notify('Point de spawn du métier introuvable.')
        return
    end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        notify('Descends du véhicule avant de te téléporter.')
        return
    end

    DoScreenFadeOut(300)
    Wait(350)
    SetEntityCoords(ped, v.x, v.y, v.z, false, false, false, false)
    SetEntityHeading(ped, v.w or 0.0)
    Wait(350)
    DoScreenFadeIn(300)
    notify('Bienvenue au travail !')
end)

local function helpText(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function openGarage(job)
    local canonical = Config.CanonicalJob(job)
    if not canonical then return end

    -- Si le menu a été fermé de l'extérieur (autre ressource, Échap...),
    -- menuOpen peut être resté à true : on vérifie l'état réel avant de bloquer.
    if menuOpen then
        local stillOpen = false
        if ESX.UI and ESX.UI.Menu and ESX.UI.Menu.IsOpen then
            local ok, result = pcall(ESX.UI.Menu.IsOpen, 'default', RESOURCE, 'garage')
            stillOpen = ok and result and true or false
        end
        if stillOpen then return end
        menuOpen = false
    end

    if not ESX.UI or not ESX.UI.Menu then
        notify('esx_menu_default est requis pour ouvrir le garage.')
        return
    end

    local cfg = Config.Jobs[canonical]
    local elements = {}
    for _, vehicle in ipairs(cfg.vehicles or {}) do
        elements[#elements + 1] = { label = vehicle.label, value = vehicle.model }
    end
    if #elements == 0 then
        notify('Aucun véhicule configuré pour ce métier.')
        return
    end

    menuOpen = true
    ESX.UI.Menu.Open('default', RESOURCE, 'garage', {
        title = 'Garage ' .. cfg.label,
        align = 'top-left',
        elements = elements
    }, function(data, menu)
        local model = data.current.value
        menu.close()
        menuOpen = false

        -- Vérifications rapides AVANT la demande au serveur, pour ne pas
        -- déclencher le cooldown si la sortie est déjà occupée.
        if IsPedInAnyVehicle(PlayerPedId(), false) then
            notify('Descends de ton véhicule avant d\'en sortir un autre.')
            return
        end
        local spawnPoint = coord(canonical, 'vehicle')
        if spawnPoint and IsAnyVehicleNearPoint(spawnPoint.x, spawnPoint.y, spawnPoint.z, 3.5) then
            notify('Sortie du garage occupée, dégage le véhicule qui gêne.')
            return
        end

        TriggerServerEvent('neocity:vehicleRequest', model)
    end, function(_, menu)
        menu.close()
        menuOpen = false
    end)
end

-- Échec de sortie côté client : on prévient le serveur pour qu'il réduise
-- le cooldown au lieu de punir le joueur pour un échec technique.
local function vehicleFailed(message)
    notify(message)
    TriggerServerEvent('neocity:vehicleFailed')
end

RegisterNetEvent('neocity:createVehicle', function(job, model, plate)
    local canonical = Config.CanonicalJob(job)
    if not canonical or canonical ~= currentJob or type(model) ~= 'string' then
        TriggerServerEvent('neocity:vehicleFailed')
        return
    end

    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        vehicleFailed('Descends de ton véhicule avant d\'en sortir un autre.')
        return
    end

    local p = coord(canonical, 'vehicle')
    if not p then
        vehicleFailed('Point de sortie du véhicule introuvable.')
        return
    end
    if IsAnyVehicleNearPoint(p.x, p.y, p.z, 3.5) then
        vehicleFailed('Sortie du garage occupée, dégage le véhicule qui gêne.')
        return
    end

    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        vehicleFailed('Modèle de véhicule invalide : ' .. model)
        return
    end

    RequestModel(hash)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do
        Wait(50)
    end
    if not HasModelLoaded(hash) then
        vehicleFailed('Le véhicule n\'a pas pu être chargé, réessaie.')
        return
    end

    -- Le joueur a pu s'éloigner du garage pendant le chargement du modèle.
    local garage = coord(canonical, 'garage')
    if garage and #(GetEntityCoords(ped) - vector3(garage.x, garage.y, garage.z)) > 15.0 then
        SetModelAsNoLongerNeeded(hash)
        vehicleFailed('Tu t\'es trop éloigné du garage.')
        return
    end

    local vehicle = CreateVehicle(hash, p.x, p.y, p.z, p.w or 0.0, true, false)
    SetModelAsNoLongerNeeded(hash)
    if vehicle == 0 or not DoesEntityExist(vehicle) then
        vehicleFailed('La création du véhicule a échoué, réessaie.')
        return
    end

    -- Plaque unique par joueur (NEO + id serveur), fournie par le serveur.
    SetVehicleNumberPlateText(vehicle, type(plate) == 'string' and plate or 'NEOCITY')
    SetVehicleOnGroundProperly(vehicle)
    SetVehicleDoorsLocked(vehicle, 1) -- déverrouillé
    SetVehicleNeedsToBeHotwired(vehicle, false)
    SetVehicleEngineOn(vehicle, true, true, false)
    SetPedIntoVehicle(ped, vehicle, -1)

    TriggerServerEvent('neocity:vehicleCreated')
    notify('Véhicule de service sorti. Bonne patrouille !')
end)

-- Le serveur a validé le retour du véhicule : on descend, il le supprimera
-- ensuite lui-même après avoir revérifié qu'il est vide.
RegisterNetEvent('neocity:leaveVehicleForReturn', function(netId)
    local ped = PlayerPedId()
    local vehicle = type(netId) == 'number' and NetToVeh(netId) or 0
    if vehicle ~= 0 and DoesEntityExist(vehicle) and IsPedInVehicle(ped, vehicle, false) then
        TaskLeaveVehicle(ped, vehicle, 0)
    end
end)

local function isServicePlate(plate)
    if type(plate) ~= 'string' then return false end
    local cleaned = string.upper((plate:gsub('%s+', '')))
    local prefix = string.upper(Config.PlatePrefix or 'NEO')
    return cleaned == 'NEOCITY' or cleaned:sub(1, #prefix) == prefix
end

-- Boucle principale : marqueur du garage du métier courant.
CreateThread(function()
    while true do
        local delay = 1000
        if currentJob and Config.Jobs[currentJob] and not (Config.GarageHandledElsewhere and Config.GarageHandledElsewhere[currentJob]) then
            local ped = PlayerPedId()
            local garage = coord(currentJob, 'garage')
            if garage then
                local distance = #(GetEntityCoords(ped) - vector3(garage.x, garage.y, garage.z))
                if distance < 20.0 then
                    delay = 0
                    DrawMarker(1, garage.x, garage.y, garage.z - 1.0,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        1.4, 1.4, 0.45, 0, 160, 255, 140,
                        false, true, 2, false, nil, nil, false)

                    if distance < Config.GarageDistance then
                        if IsPedInAnyVehicle(ped, false) then
                            helpText('~INPUT_CONTEXT~ Ranger le véhicule de service')
                            if IsControlJustReleased(0, 38) then
                                local vehicle = GetVehiclePedIsIn(ped, false)
                                if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
                                    if isServicePlate(GetVehicleNumberPlateText(vehicle)) then
                                        local now = GetGameTimer()
                                        if now - lastReturnAt > 2000 then
                                            lastReturnAt = now
                                            -- Suppression validée et effectuée côté serveur.
                                            TriggerServerEvent('neocity:returnVehicle', VehToNet(vehicle))
                                        end
                                    else
                                        notify('Ce véhicule n\'est pas un véhicule de service NeoCity.')
                                    end
                                else
                                    notify('Tu dois être le conducteur pour ranger le véhicule.')
                                end
                            end
                        else
                            helpText('~INPUT_CONTEXT~ Ouvrir le garage')
                            if IsControlJustReleased(0, 38) then
                                openGarage(currentJob)
                            end
                        end
                    end
                end
            end
        end
        Wait(delay)
    end
end)

-- Arrêt / restart de la ressource : on ne laisse ni menu fantôme ni blips.
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= RESOURCE then return end
    closeGarageMenu()
    removeBlips()
end)
