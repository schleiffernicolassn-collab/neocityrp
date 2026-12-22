--[[
    Neocity Bots - Client
    Fait apparaitre les bots pres du joueur, affiche leur nom,
    gere les patrouilles et les interactions E (soins / plainte).
    Les voituriers sont visuels ici : le rangement est dans
    neocity-parkings (meme point, touche E).
]]

ESX = exports['es_extended']:getSharedObject()

local spawned = {} -- [key] = { ped, bot, patrolIndex }

local function debugLog(msg)
    if Config.Debug then print('[neocity-bots] ' .. msg) end
end

local function drawText3D(coords, text, scale)
    local onScreen, x, y = World3dToScreen2d(coords.x, coords.y, coords.z)
    if not onScreen then return end
    SetTextScale(scale or 0.32, scale or 0.32)
    SetTextFont(4)
    SetTextProportional(true)
    SetTextColour(255, 255, 255, 255)
    SetTextOutline()
    SetTextEntry('STRING')
    SetTextCentre(true)
    AddTextComponentString(text)
    DrawText(x, y)
end

local function loadModel(model)
    local hash = GetHashKey(model)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then
        print('[neocity-bots] Modele inconnu, bot ignore : ' .. model)
        return nil
    end
    RequestModel(hash)
    local timeout = 0
    while not HasModelLoaded(hash) and timeout < 100 do
        Wait(10)
        timeout = timeout + 1
    end
    if not HasModelLoaded(hash) then return nil end
    return hash
end

local function spawnBot(bot)
    local hash = loadModel(bot.model)
    if not hash then return end
    local ped = CreatePed(4, hash, bot.coords.x, bot.coords.y, bot.coords.z,
        bot.coords.w, false, true)
    SetModelAsNoLongerNeeded(hash)
    if not ped or ped == 0 then return end
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCombatAttributes(ped, 46, true)
    if bot.patrol then
        SetEntityInvincible(ped, true)
    else
        FreezeEntityPosition(ped, true)
        if bot.scenario then
            TaskStartScenarioInPlace(ped, bot.scenario, 0, true)
        end
    end
    spawned[bot.key] = { ped = ped, bot = bot, patrolIndex = 1 }
    debugLog('Bot apparu : ' .. bot.name)
end

local function deleteBot(key)
    local entry = spawned[key]
    if entry and DoesEntityExist(entry.ped) then
        DeleteEntity(entry.ped)
    end
    spawned[key] = nil
end

-- Apparition / disparition selon la distance du joueur.
CreateThread(function()
    while true do
        local pedCoords = GetEntityCoords(PlayerPedId())
        for _, bot in ipairs(Config.Bots) do
            local botCoords = vector3(bot.coords.x, bot.coords.y, bot.coords.z)
            local distance = #(pedCoords - botCoords)
            if distance < Config.SpawnDistance and not spawned[bot.key] then
                spawnBot(bot)
            elseif distance > Config.DespawnDistance and spawned[bot.key] then
                deleteBot(bot.key)
            end
        end
        Wait(1000)
    end
end)

-- Patrouilles : le bot marche d'un point a l'autre, en boucle.
CreateThread(function()
    while true do
        for _, entry in pairs(spawned) do
            local bot = entry.bot
            if bot.patrol and DoesEntityExist(entry.ped) then
                local target = bot.patrol[entry.patrolIndex]
                local coords = GetEntityCoords(entry.ped)
                if #(coords - target) < 1.2 then
                    entry.patrolIndex = entry.patrolIndex % #bot.patrol + 1
                    target = bot.patrol[entry.patrolIndex]
                    TaskGoStraightToCoord(entry.ped, target.x, target.y, target.z,
                        1.0, -1, 0.0, 0.1)
                elseif GetScriptTaskStatus(entry.ped, 0x7D8F4411) == 7 then
                    -- Aucune tache en cours : relancer la marche.
                    TaskGoStraightToCoord(entry.ped, target.x, target.y, target.z,
                        1.0, -1, 0.0, 0.1)
                end
            end
        end
        Wait(1500)
    end
end)

-- Noms au-dessus de la tete + interactions E.
CreateThread(function()
    while true do
        local delay = 500
        local pedCoords = GetEntityCoords(PlayerPedId())
        for _, entry in pairs(spawned) do
            if DoesEntityExist(entry.ped) then
                local botCoords = GetEntityCoords(entry.ped)
                local distance = #(pedCoords - botCoords)
                if distance < Config.NameDistance then
                    delay = 0
                    drawText3D(vector3(botCoords.x, botCoords.y, botCoords.z + 1.05),
                        entry.bot.name, 0.32)
                    if entry.bot.interaction and distance < Config.InteractDistance then
                        drawText3D(vector3(botCoords.x, botCoords.y, botCoords.z + 0.72),
                            entry.bot.prompt or '[E] Parler', 0.36)
                        if IsControlJustReleased(0, 38) then
                            if entry.bot.interaction == 'soins' then
                                TriggerServerEvent('neocity-bots:server:heal')
                            elseif entry.bot.interaction == 'plainte' then
                                TriggerServerEvent('neocity-bots:server:complaint')
                            end
                        end
                    end
                end
            end
        end
        Wait(delay)
    end
end)

-- Soins valides par le serveur.
RegisterNetEvent('neocity-bots:client:heal', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    ESX.ShowNotification('🏥 Tu as été soigné à l\'accueil de l\'hôpital.')
end)

RegisterCommand('botsdebug', function()
    local count = 0
    local pedCoords = GetEntityCoords(PlayerPedId())
    for _, bot in ipairs(Config.Bots) do
        local botCoords = vector3(bot.coords.x, bot.coords.y, bot.coords.z)
        local line = ('%s : a %.0f m, %s'):format(bot.name,
            #(pedCoords - botCoords), spawned[bot.key] and 'present' or 'absent (trop loin)')
        print('[neocity-bots] ' .. line)
        TriggerEvent('chat:addMessage', { args = { 'Bots', line } })
        if spawned[bot.key] then count = count + 1 end
    end
    TriggerEvent('chat:addMessage', { args = { 'Bots',
        count .. ' bot(s) present(s) pres de toi sur ' .. #Config.Bots } })
end, false)

RegisterCommand('botscoords', function()
    local coords = GetEntityCoords(PlayerPedId())
    local heading = GetEntityHeading(PlayerPedId())
    local line = ('vector4(%.1f, %.1f, %.1f, %.1f)'):format(coords.x, coords.y, coords.z, heading)
    print('[neocity-bots] ' .. line)
    TriggerEvent('chat:addMessage', { args = { 'Bots coords', line } })
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for key in pairs(spawned) do deleteBot(key) end
end)

debugLog('Client charge : ' .. #Config.Bots .. ' bots configures.')
