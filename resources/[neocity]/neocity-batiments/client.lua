-- =====================================================================
--  NEOCITY-BATIMENTS - Client
--  IPL vanilla + props de decor locaux + blips batiments + diagnostic.
--  Aucun marqueur/menu sur les points de neocity-ems / neocity_jobspawns.
-- =====================================================================

local spawnedProps = {}   -- [buildingKey] = { entity, ... }
local buildingBlips = {}  -- [buildingKey] = blip
local requestedIpls = {}  -- [iplName] = true (charges par cette ressource)
local missingModels = {}  -- [modelName] = true (log une seule fois)
local iplSkippedBob74 = false

local function debugPrint(msg)
    if Config.Debug then
        print(('[neocity-batiments] %s'):format(msg))
    end
end

-- Notification : ESX si disponible, sinon notification native GTA.
local esxObject = nil
local function notify(msg)
    if GetResourceState('es_extended') == 'started' then
        if not esxObject then
            local ok, obj = pcall(function()
                return exports['es_extended']:getSharedObject()
            end)
            if ok then esxObject = obj end
        end
        if esxObject and esxObject.ShowNotification then
            esxObject.ShowNotification(msg)
            return
        end
    end
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandThefeedPostTicker(false, true)
end

RegisterNetEvent('neocity-batiments:notify', function(msg)
    if type(msg) == 'string' then notify(msg) end
end)

local function chatLine(msg)
    TriggerEvent('chat:addMessage', {
        color = { 80, 180, 255 },
        multiline = true,
        args = { 'Neocity Batiments', msg },
    })
end

-- ---------------------------------------------------------------------
-- IPL vanilla
-- ---------------------------------------------------------------------
local function loadIpls()
    if not Config.Ipl.enabled then
        debugPrint('IPL desactives dans la config.')
        return
    end
    if Config.Ipl.skipIfBob74 and GetResourceState('bob74_ipl') == 'started' then
        iplSkippedBob74 = true
        debugPrint('bob74_ipl detecte : il charge deja les interieurs, nos RequestIpl sont sautes (Config.Ipl.skipIfBob74).')
        return
    end
    for _, building in ipairs(Config.Buildings) do
        if building.enabled then
            for _, ipl in ipairs(building.ipls or {}) do
                if ipl.enabled and type(ipl.name) == 'string' then
                    if ipl.action == 'remove' then
                        RemoveIpl(ipl.name)
                        debugPrint(('IPL retire : %s (%s)'):format(ipl.name, building.key))
                    else
                        RequestIpl(ipl.name)
                        requestedIpls[ipl.name] = true
                        debugPrint(('IPL charge : %s (%s)'):format(ipl.name, building.key))
                    end
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------
-- Blips batiments
-- ---------------------------------------------------------------------
local function createBlips()
    if not Config.Blips.enabled then return end
    for _, building in ipairs(Config.Buildings) do
        local cfg = building.blip
        if building.enabled and cfg and cfg.enabled then
            local blip = AddBlipForCoord(cfg.coords.x, cfg.coords.y, cfg.coords.z)
            SetBlipSprite(blip, cfg.sprite or 1)
            SetBlipDisplay(blip, 4)
            SetBlipScale(blip, cfg.scale or 0.9)
            SetBlipColour(blip, cfg.color or 0)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(cfg.name or building.label)
            EndTextCommandSetBlipName(blip)
            buildingBlips[building.key] = blip
        end
    end
end

local function removeBlips()
    for _, blip in pairs(buildingBlips) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    buildingBlips = {}
end

-- ---------------------------------------------------------------------
-- Props de decor (locaux, par client, selon la distance)
-- ---------------------------------------------------------------------
local function spawnProp(buildingKey, prop)
    local model = joaat(prop.model)
    if not IsModelInCdimage(model) or not IsModelValid(model) then
        if not missingModels[prop.model] then
            missingModels[prop.model] = true
            print(('[neocity-batiments] Modele introuvable, prop ignore : %s (batiment %s)'):format(prop.model, buildingKey))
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
            print(('[neocity-batiments] Modele impossible a charger, prop ignore : %s (batiment %s)'):format(prop.model, buildingKey))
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

local function spawnBuildingProps(building)
    spawnedProps[building.key] = {}
    CreateThread(function()
        for _, prop in ipairs(building.props or {}) do
            -- Le joueur a pu s'eloigner pendant le chargement des modeles
            if not spawnedProps[building.key] then return end
            local obj = spawnProp(building.key, prop)
            if obj and spawnedProps[building.key] then
                spawnedProps[building.key][#spawnedProps[building.key] + 1] = obj
            elseif obj then
                DeleteEntity(obj)
            end
        end
        debugPrint(('Props spawn : %s (%d)'):format(building.key, spawnedProps[building.key] and #spawnedProps[building.key] or 0))
    end)
end

local function despawnBuildingProps(buildingKey)
    local list = spawnedProps[buildingKey]
    spawnedProps[buildingKey] = nil
    if list then
        for _, obj in ipairs(list) do
            if DoesEntityExist(obj) then DeleteEntity(obj) end
        end
    end
end

CreateThread(function()
    loadIpls()
    createBlips()
    debugPrint('Demarre. Commandes : /batiments, /batimentdebug, /batimentcoords (admin), /tpbatiment (admin).')
    while true do
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        if Config.Props.enabled then
            for _, building in ipairs(Config.Buildings) do
                if building.enabled then
                    local dist = #(pos - building.center)
                    if dist <= Config.Props.spawnDistance and not spawnedProps[building.key] then
                        spawnBuildingProps(building)
                    elseif dist > Config.Props.spawnDistance + Config.Props.despawnMargin
                        and spawnedProps[building.key] then
                        despawnBuildingProps(building.key)
                    end
                elseif spawnedProps[building.key] then
                    despawnBuildingProps(building.key)
                end
            end
        end
        Wait(Config.Props.checkIntervalMs or 1000)
    end
end)

-- ---------------------------------------------------------------------
-- Teleportations entree/sortie (desactivees par defaut, voir config)
-- ---------------------------------------------------------------------
local function teleportTo(point)
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        notify('Descends du vehicule pour entrer.')
        return
    end
    DoScreenFadeOut(300)
    Wait(350)
    SetEntityCoords(ped, point.x, point.y, point.z, false, false, false, false)
    SetEntityHeading(ped, point.w or 0.0)
    Wait(350)
    DoScreenFadeIn(300)
end

CreateThread(function()
    while true do
        local delay = 1000
        if Config.Teleports.enabled then
            local ped = PlayerPedId()
            local pos = GetEntityCoords(ped)
            for _, building in ipairs(Config.Buildings) do
                local tp = building.teleport
                if building.enabled and tp then
                    for _, side in ipairs({ 'enter', 'exit' }) do
                        local point = tp[side]
                        local dist = #(pos - vector3(point.x, point.y, point.z))
                        if dist < Config.Teleports.markerDistance then
                            delay = 0
                            DrawMarker(1, point.x, point.y, point.z - 1.0,
                                0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                1.2, 1.2, 0.4, 80, 180, 255, 140,
                                false, true, 2, false, nil, nil, false)
                            if dist < Config.Teleports.interactDistance then
                                BeginTextCommandDisplayHelp('STRING')
                                AddTextComponentSubstringPlayerName(
                                    side == 'enter' and '~INPUT_CONTEXT~ Entrer' or '~INPUT_CONTEXT~ Sortir')
                                EndTextCommandDisplayHelp(0, false, true, -1)
                                if IsControlJustReleased(0, 38) then
                                    teleportTo(side == 'enter' and tp.exit or tp.enter)
                                end
                            end
                        end
                    end
                end
            end
        end
        Wait(delay)
    end
end)

-- ---------------------------------------------------------------------
-- Commandes joueur
-- ---------------------------------------------------------------------
RegisterCommand('batiments', function()
    local pos = GetEntityCoords(PlayerPedId())
    local lines = {}
    for _, building in ipairs(Config.Buildings) do
        local dist = math.floor(#(pos - building.center) + 0.5)
        lines[#lines + 1] = ('- %s (%s) : %d m%s'):format(
            building.label, building.key, dist,
            building.enabled and '' or ' [desactive]')
    end
    chatLine('Batiments Neocity :\n' .. table.concat(lines, '\n'))
end, false)

RegisterCommand('batimentdebug', function()
    local pos = GetEntityCoords(PlayerPedId())
    local lines = {}
    if not Config.Ipl.enabled then
        lines[#lines + 1] = 'IPL : desactives dans la config'
    elseif iplSkippedBob74 then
        lines[#lines + 1] = 'IPL : geres par bob74_ipl (nos RequestIpl sautes)'
    else
        local iplStates = {}
        for name in pairs(requestedIpls) do
            iplStates[#iplStates + 1] = ('%s=%s'):format(name, IsIplActive(name) and 'actif' or 'INACTIF')
        end
        table.sort(iplStates)
        lines[#lines + 1] = 'IPL demandes : ' .. (#iplStates > 0 and table.concat(iplStates, ', ') or 'aucun')
    end
    for _, building in ipairs(Config.Buildings) do
        local dist = math.floor(#(pos - building.center) + 0.5)
        local count = spawnedProps[building.key] and #spawnedProps[building.key] or 0
        lines[#lines + 1] = ('- %s : %s, distance %d m, props spawn %d/%d, blip %s'):format(
            building.key,
            building.enabled and 'active' or 'desactive',
            dist, count, #(building.props or {}),
            buildingBlips[building.key] and 'oui' or 'non')
    end
    local missing = {}
    for model in pairs(missingModels) do missing[#missing + 1] = model end
    table.sort(missing)
    lines[#lines + 1] = 'Modeles introuvables : ' .. (#missing > 0 and table.concat(missing, ', ') or 'aucun')
    local text = table.concat(lines, '\n')
    print('[neocity-batiments] /batimentdebug\n' .. text)
    chatLine(text)
end, false)

-- Capture de coordonnees (permission verifiee cote serveur)
RegisterNetEvent('neocity-batiments:captureCoords', function()
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local line = ("{ model = 'NOM_DU_MODELE', coords = vector3(%.2f, %.2f, %.2f), heading = %.1f },")
        :format(pos.x, pos.y, pos.z, heading)
    print('[neocity-batiments] Position capturee, a coller dans config.lua (remplace NOM_DU_MODELE) :')
    print(line)
    chatLine('Position capturee (aussi dans le F8) :\n' .. line)
    notify('Coordonnees capturees : voir le chat et le F8.')
end)

-- Teleportation admin vers un batiment (permission verifiee cote serveur)
RegisterNetEvent('neocity-batiments:tpToBuilding', function(key)
    local building = Config.GetBuilding(key)
    if not building then return end
    teleportTo(building.tpPoint)
    notify('Teleportation : ' .. building.label)
end)

TriggerEvent('chat:addSuggestion', '/batiments', 'Liste les batiments Neocity et leur distance')
TriggerEvent('chat:addSuggestion', '/batimentdebug', 'Diagnostic batiments : IPL, props, modeles manquants')
TriggerEvent('chat:addSuggestion', '/batimentcoords', 'Admin : capture tes coordonnees pour placer un prop')
TriggerEvent('chat:addSuggestion', '/tpbatiment', 'Admin : te teleporte devant un batiment', {
    { name = 'batiment', help = 'ems, police, pompiers, mecano ou morgue' },
})

-- ---------------------------------------------------------------------
-- Nettoyage
-- ---------------------------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    for key in pairs(spawnedProps) do
        despawnBuildingProps(key)
    end
    removeBlips()
    if Config.Ipl.removeOnStop then
        for name in pairs(requestedIpls) do
            RemoveIpl(name)
        end
    end
end)
