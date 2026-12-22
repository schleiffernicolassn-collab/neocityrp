--[[
    Neocity Police - Client
    Marqueurs, menu F6, menottes/escorte, appels, amendes.
    Le serveur valide tout (job, grade, service, distances, montants).
]]

ESX = exports['es_extended']:getSharedObject()

local PlayerData = {}
local onDuty = false
local menuOpen = false
local calls = {}
local cuffed = false
local escortedBy = nil
local savedOutfit = nil
local pendingFine = false

local function notify(msg) ESX.ShowNotification(msg) end
local function debugLog(msg)
    if Config.Debug then print('[neocity-police] ' .. msg) end
end

local function isPolice()
    if not PlayerData.job then return false end
    for _, name in ipairs(Config.JobAliases) do
        if PlayerData.job.name == name then return true end
    end
    return false
end

local function myGrade()
    return (PlayerData.job and PlayerData.job.grade) or 0
end

local function closestPlayer(maxDist)
    local player, distance = ESX.Game.GetClosestPlayer()
    if player == -1 or distance > (maxDist or 3.0) then
        notify('~r~Aucun joueur assez proche.')
        return nil
    end
    return GetPlayerServerId(player)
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
exports('IsCuffed', function() return cuffed end)

RegisterNetEvent('esx:playerLoaded', function(xPlayer)
    PlayerData = xPlayer
    TriggerServerEvent('neocity-police:server:requestSync')
end)

RegisterNetEvent('esx:setJob', function(job)
    PlayerData.job = job
    if not isPolice() then onDuty = false end
end)

CreateThread(function()
    while not ESX.GetPlayerData().job do Wait(250) end
    PlayerData = ESX.GetPlayerData()
    TriggerServerEvent('neocity-police:server:requestSync')
    if Config.Station.blip.enabled then
        local c = Config.Station.dutyPoint
        local blip = AddBlipForCoord(c.x, c.y, c.z)
        SetBlipSprite(blip, Config.Station.blip.sprite)
        SetBlipColour(blip, Config.Station.blip.color)
        SetBlipScale(blip, Config.Station.blip.scale)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(Config.Station.name)
        EndTextCommandSetBlipName(blip)
    end
end)

RegisterNetEvent('neocity-police:client:syncDuty', function(state)
    onDuty = state == true
end)

-- ---------------------------------------------------------------------------
-- Menu generique NUI
-- ---------------------------------------------------------------------------
local function openMenu(title, subtitle, buttons, opts)
    opts = opts or {}
    menuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'open', title = title, subtitle = subtitle,
        buttons = buttons, showAmount = opts.showAmount,
        showMessage = opts.showMessage,
    })
end

local function closeMenu()
    menuOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
end

RegisterNUICallback('close', function(_, cb) closeMenu() cb('ok') end)

local function openMainMenu()
    if not isPolice() then
        notify('~r~Tu n\'es pas policier.')
        return
    end
    local buttons = {
        { id = 'cuff', label = '🔗 Menotter / démenotter le joueur proche' },
        { id = 'escort', label = '🚶 Escorter le joueur menotté' },
        { id = 'putVehicle', label = '🚓 Mettre le joueur dans le véhicule proche' },
        { id = 'outVehicle', label = '🚪 Sortir le joueur du véhicule' },
        { id = 'search', label = '🔎 Fouiller le joueur proche' },
        { id = 'identity', label = '🪪 Contrôler l\'identité du joueur proche' },
        { id = 'fineMenu', label = '🧾 Mettre une amende' },
        { id = 'callsMenu', label = '🚨 Appels en cours (' .. #calls .. ')' },
        { id = 'announce', label = '📢 Annonce police', disabled = myGrade() < Config.MinGrade.announce },
    }
    if myGrade() >= Config.MinGrade.boss then
        buttons[#buttons + 1] = { id = 'bossMenu', label = '👮 Bureau du chef (recruter, grades, coffre)' }
    end
    openMenu('🚓 Police Neocity',
        (onDuty and '🟢 En service' or '🟡 Hors service — prends ton service au commissariat'),
        buttons, { showMessage = true })
end

local function openFineMenu()
    local buttons = {}
    for _, amount in ipairs(Config.Fines.presetAmounts) do
        buttons[#buttons + 1] = { id = 'fine:' .. amount, label = '🧾 Amende de ' .. amount .. '$' }
    end
    buttons[#buttons + 1] = { id = 'fineCustom', label = '🧾 Amende au montant saisi ci-dessous' }
    buttons[#buttons + 1] = { id = 'back', label = '⬅ Retour' }
    openMenu('🧾 Amende', 'Joueur le plus proche, il devra accepter', buttons, { showAmount = true })
end

local function openCallsMenu()
    local buttons = {}
    if #calls == 0 then
        buttons[#buttons + 1] = { id = 'none', label = 'Aucun appel en cours ☕', disabled = true }
    end
    for _, call in ipairs(calls) do
        buttons[#buttons + 1] = {
            id = 'acceptCall:' .. call.id,
            label = '🚨 #' .. call.id .. ' ' .. call.name .. ' — ' .. call.message,
            disabled = call.accepted == true,
        }
    end
    buttons[#buttons + 1] = { id = 'back', label = '⬅ Retour' }
    openMenu('🚨 Appels police', 'Clique un appel pour mettre le GPS', buttons)
end

local function openBossMenu()
    openMenu('👮 Chef de police', 'Actions sur le joueur le plus proche', {
        { id = 'boss:recruit', label = '✅ Recruter le joueur proche' },
        { id = 'boss:promote', label = '⬆ Promouvoir le policier proche' },
        { id = 'boss:demote', label = '⬇ Rétrograder le policier proche' },
        { id = 'boss:fire', label = '❌ Licencier le policier proche' },
        { id = 'society:deposit', label = '💰 Déposer dans le coffre (montant ci-dessous)' },
        { id = 'society:withdraw', label = '💰 Retirer du coffre (montant ci-dessous)' },
        { id = 'back', label = '⬅ Retour' },
    }, { showAmount = true })
end

RegisterNUICallback('action', function(data, cb)
    cb('ok')
    local id = data.id or ''
    if id == 'back' then openMainMenu() return end
    if id == 'fineMenu' then openFineMenu() return end
    if id == 'callsMenu' then openCallsMenu() return end
    if id == 'bossMenu' then openBossMenu() return end
    if id == 'announce' then
        TriggerServerEvent('neocity-police:server:announce', data.message or '')
        closeMenu() return
    end
    local fineAmount = id:match('^fine:(%d+)$')
    if fineAmount or id == 'fineCustom' then
        local target = closestPlayer(3.0)
        if target then
            TriggerServerEvent('neocity-police:server:fine', target,
                fineAmount and tonumber(fineAmount) or tonumber(data.amount) or 0)
        end
        closeMenu() return
    end
    local callId = id:match('^acceptCall:(%d+)$')
    if callId then
        TriggerServerEvent('neocity-police:server:acceptCall', tonumber(callId))
        closeMenu() return
    end
    local bossAction = id:match('^boss:(%a+)$')
    if bossAction then
        local target = closestPlayer(3.0)
        if target then TriggerServerEvent('neocity-police:server:boss', bossAction, target) end
        closeMenu() return
    end
    local societyAction = id:match('^society:(%a+)$')
    if societyAction then
        TriggerServerEvent('neocity-police:server:society', societyAction, tonumber(data.amount) or 0)
        closeMenu() return
    end
    if id == 'cuff' or id == 'escort' or id == 'search' or id == 'identity'
        or id == 'putVehicle' or id == 'outVehicle' then
        local target = closestPlayer(3.0)
        if target then
            TriggerServerEvent('neocity-police:server:action', id, target)
        end
        closeMenu() return
    end
    -- Boutons des points du commissariat
    local vehicleModel = id:match('^vehicle:(.+)$')
    if vehicleModel then
        TriggerServerEvent('neocity-police:server:spawnVehicle', vehicleModel)
        closeMenu() return
    end
    local weapon = id:match('^weapon:(.+)$')
    if weapon then
        TriggerServerEvent('neocity-police:server:takeWeapon', weapon)
        closeMenu() return
    end
    if id == 'outfit:police' or id == 'outfit:civil' then
        TriggerEvent('neocity-police:client:outfit', id:sub(8))
        closeMenu() return
    end
    if id == 'duty' then
        TriggerServerEvent('neocity-police:server:toggleDuty')
        closeMenu() return
    end
end)

RegisterKeyMapping('neocitypolicemenu', 'Menu police Neocity', 'keyboard', Config.Keys.menu)
RegisterCommand('neocitypolicemenu', function()
    if menuOpen then closeMenu() else openMainMenu() end
end, false)

-- ---------------------------------------------------------------------------
-- Points du commissariat (marqueurs + touche E)
-- ---------------------------------------------------------------------------
local points = {
    { key = 'dutyPoint', label = '[E] Service police', action = function()
        openMenu('🚓 Service police', onDuty and 'Tu es en service' or 'Tu es hors service', {
            { id = 'duty', label = onDuty and '🔴 Quitter le service' or '🟢 Prendre le service' },
        })
    end },
    { key = 'cloakroomPoint', label = '[E] Vestiaire police', action = function()
        openMenu('👕 Vestiaire police', '', {
            { id = 'outfit:police', label = '👮 Tenue de police' },
            { id = 'outfit:civil', label = '👕 Tenue civile (restaurer)' },
        })
    end },
    { key = 'armoryPoint', label = '[E] Armurerie', action = function()
        local buttons = {}
        for _, w in ipairs(Config.Armory.weapons) do
            buttons[#buttons + 1] = {
                id = 'weapon:' .. w.weapon,
                label = '🔫 ' .. w.label .. (myGrade() < w.minGrade and (' (grade ' .. w.minGrade .. '+)') or ''),
                disabled = myGrade() < w.minGrade,
            }
        end
        openMenu('🔫 Armurerie', 'En service requis', buttons)
    end },
    { key = 'bossPoint', label = '[E] Bureau du chef', action = function()
        if myGrade() >= Config.MinGrade.boss then openBossMenu()
        else notify('~r~Réservé au chef de police.') end
    end },
    { key = 'garagePoint', label = '[E] Garage police', action = function()
        local buttons = {}
        for _, v in ipairs(Config.Vehicles) do
            buttons[#buttons + 1] = {
                id = 'vehicle:' .. v.model,
                label = '🚓 ' .. v.label .. (myGrade() < v.minGrade and (' (grade ' .. v.minGrade .. '+)') or ''),
                disabled = myGrade() < v.minGrade,
            }
        end
        openMenu('🚓 Garage police', 'En service requis', buttons)
    end },
}

CreateThread(function()
    while true do
        local delay = 750
        if isPolice() and not menuOpen then
            local pedCoords = GetEntityCoords(PlayerPedId())
            for _, point in ipairs(points) do
                local coords = Config.Station[point.key]
                local distance = #(pedCoords - coords)
                if distance < Config.MarkerDrawDistance then
                    delay = 0
                    DrawMarker(1, coords.x, coords.y, coords.z - 1.0,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6,
                        50, 110, 255, 160, false, true, 2, false, nil, nil, false)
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

-- Tenues
local function saveCurrentOutfit(ped)
    local outfit = {}
    for _, comp in ipairs({ 3, 4, 6, 8, 9, 11 }) do
        outfit[#outfit + 1] = { comp, GetPedDrawableVariation(ped, comp), GetPedTextureVariation(ped, comp) }
    end
    return outfit
end

AddEventHandler('neocity-police:client:outfit', function(name)
    local ped = PlayerPedId()
    if name == 'civil' then
        if savedOutfit then
            for _, part in ipairs(savedOutfit) do
                SetPedComponentVariation(ped, part[1], part[2], part[3], 0)
            end
            notify('Tenue civile restaurée.')
        else
            notify('~y~Aucune tenue civile sauvegardée.')
        end
        return
    end
    if not savedOutfit then savedOutfit = saveCurrentOutfit(ped) end
    local model = GetEntityModel(ped)
    local sex = (model == GetHashKey('mp_f_freemode_01')) and 'female' or 'male'
    local outfit = Config.Outfits.police[sex]
    for _, part in ipairs(outfit) do
        SetPedComponentVariation(ped, part[1], part[2], part[3], 0)
    end
    notify('👮 Tenue de police mise.')
end)

-- Sortie de vehicule (serveur valide, client fait apparaitre)
RegisterNetEvent('neocity-police:client:spawnVehicle', function(model, spawn, plate)
    ESX.Game.SpawnVehicle(model, vector3(spawn.x, spawn.y, spawn.z), spawn.w, function(vehicle)
        if vehicle and vehicle ~= 0 then
            SetVehicleNumberPlateText(vehicle, plate)
            SetPedIntoVehicle(PlayerPedId(), vehicle, -1)
            if Config.VehicleKeysEvent then
                TriggerEvent(Config.VehicleKeysEvent, plate)
            end
            notify('🚓 Véhicule de service sorti : ' .. plate)
        else
            notify('~r~Impossible de sortir le véhicule (place occupée ?).')
            TriggerServerEvent('neocity-police:server:vehicleFailed')
        end
    end)
end)

-- ---------------------------------------------------------------------------
-- Menottes / escorte / vehicule (cote joueur vise)
-- ---------------------------------------------------------------------------
local function loadAnim(dict)
    RequestAnimDict(dict)
    local timeout = 0
    while not HasAnimDictLoaded(dict) and timeout < 100 do
        Wait(10) timeout = timeout + 1
    end
    return HasAnimDictLoaded(dict)
end

RegisterNetEvent('neocity-police:client:setCuffed', function(state)
    cuffed = state == true
    local ped = PlayerPedId()
    if cuffed then
        notify('🔗 Tu es menotté.')
        if loadAnim('mp_arresting') then
            TaskPlayAnim(ped, 'mp_arresting', 'idle', 8.0, -8.0, -1, 49, 0.0, false, false, false)
        end
    else
        escortedBy = nil
        DetachEntity(ped, true, false)
        ClearPedTasks(ped)
        notify('🔓 Menottes retirées.')
    end
end)

RegisterNetEvent('neocity-police:client:setEscort', function(officerServerId)
    local ped = PlayerPedId()
    if officerServerId then
        escortedBy = officerServerId
        local officer = GetPlayerFromServerId(officerServerId)
        if officer ~= -1 then
            AttachEntityToEntity(ped, GetPlayerPed(officer), 11816,
                0.45, 0.45, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
        end
    else
        escortedBy = nil
        DetachEntity(ped, true, false)
    end
end)

RegisterNetEvent('neocity-police:client:putInVehicle', function()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local vehicle = ESX.Game.GetClosestVehicle(coords)
    if vehicle and vehicle ~= 0 and #(coords - GetEntityCoords(vehicle)) < 6.0 then
        DetachEntity(ped, true, false)
        escortedBy = nil
        for seat = 1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
            if IsVehicleSeatFree(vehicle, seat) then
                SetPedIntoVehicle(ped, vehicle, seat)
                return
            end
        end
        notify('~r~Aucune place libre dans le véhicule.')
    end
end)

RegisterNetEvent('neocity-police:client:outOfVehicle', function()
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 0)
    end
end)

CreateThread(function()
    while true do
        if cuffed then
            DisableControlAction(0, 21, true)  -- sprint
            DisableControlAction(0, 22, true)  -- saut
            DisableControlAction(0, 24, true)  -- attaque
            DisableControlAction(0, 25, true)  -- viser
            DisableControlAction(0, 47, true)  -- arme
            DisableControlAction(0, 58, true)
            DisableControlAction(0, 263, true)
            DisableControlAction(0, 264, true)
            DisableControlAction(0, 257, true)
            if not IsEntityPlayingAnim(PlayerPedId(), 'mp_arresting', 'idle', 3)
                and not IsPedInAnyVehicle(PlayerPedId(), false) then
                if loadAnim('mp_arresting') then
                    TaskPlayAnim(PlayerPedId(), 'mp_arresting', 'idle',
                        8.0, -8.0, -1, 49, 0.0, false, false, false)
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Appels + amendes
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-police:client:newCall', function(call)
    for _, existing in ipairs(calls) do
        if existing.id == call.id then return end
    end
    local blip = AddBlipForCoord(call.coords.x, call.coords.y, call.coords.z)
    SetBlipSprite(blip, Config.Calls.blipSprite)
    SetBlipColour(blip, Config.Calls.blipColor)
    SetBlipScale(blip, 1.0)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString('Appel police #' .. call.id)
    EndTextCommandSetBlipName(blip)
    call.blip = blip
    calls[#calls + 1] = call
    notify('🚨 Appel police #' .. call.id .. ' : ' .. call.message)
end)

RegisterNetEvent('neocity-police:client:callAccepted', function(callId, byName)
    for _, call in ipairs(calls) do
        if call.id == callId then
            call.accepted = true
            notify('🚓 Appel #' .. callId .. ' pris par ' .. byName)
        end
    end
end)

RegisterNetEvent('neocity-police:client:callRemoved', function(callId)
    for i = #calls, 1, -1 do
        if calls[i].id == callId then
            if calls[i].blip then RemoveBlip(calls[i].blip) end
            table.remove(calls, i)
        end
    end
end)

RegisterNetEvent('neocity-police:client:setWaypoint', function(coords)
    SetNewWaypoint(coords.x, coords.y)
end)

RegisterNetEvent('neocity-police:client:fineRequest', function(fromName, amount)
    pendingFine = true
    SendNUIMessage({
        type = 'fine', from = fromName, amount = amount,
        acceptKey = Config.Keys.accept, refuseKey = Config.Keys.refuse,
        timeout = Config.Fines.acceptTimeout,
    })
    CreateThread(function()
        local deadline = GetGameTimer() + Config.Fines.acceptTimeout * 1000
        while pendingFine and GetGameTimer() < deadline do
            if IsControlJustReleased(0, 246) then -- Y
                pendingFine = false
                SendNUIMessage({ type = 'fineHide' })
                TriggerServerEvent('neocity-police:server:fineAnswer', true)
            elseif IsControlJustReleased(0, 249) then -- N
                pendingFine = false
                SendNUIMessage({ type = 'fineHide' })
                TriggerServerEvent('neocity-police:server:fineAnswer', false)
            end
            Wait(0)
        end
        pendingFine = false
        SendNUIMessage({ type = 'fineHide' })
    end)
end)

-- Diagnostic + capture de coordonnees
RegisterCommand('policedebug', function()
    local coords = GetEntityCoords(PlayerPedId())
    local job = PlayerData.job and PlayerData.job.name or 'inconnu'
    local lines = {
        'Job ESX : ' .. job .. ' | policier reconnu : ' .. tostring(isPolice()),
        'Grade : ' .. myGrade() .. ' | en service : ' .. tostring(onDuty),
        ('Position : %.1f, %.1f, %.1f'):format(coords.x, coords.y, coords.z),
        ('Distance point de service : %.1f m'):format(#(coords - Config.Station.dutyPoint)),
        'Appels en cours : ' .. #calls,
    }
    for _, line in ipairs(lines) do
        print('[neocity-police] ' .. line)
        TriggerEvent('chat:addMessage', { args = { 'Police', line } })
    end
end, false)

RegisterCommand('policecoords', function()
    local coords = GetEntityCoords(PlayerPedId())
    local heading = GetEntityHeading(PlayerPedId())
    local line = ('vector4(%.1f, %.1f, %.1f, %.1f)'):format(coords.x, coords.y, coords.z, heading)
    print('[neocity-police] ' .. line)
    TriggerEvent('chat:addMessage', { args = { 'Police coords', line } })
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if menuOpen then SetNuiFocus(false, false) end
    for _, call in ipairs(calls) do
        if call.blip then RemoveBlip(call.blip) end
    end
    if cuffed then
        DetachEntity(PlayerPedId(), true, false)
        ClearPedTasks(PlayerPedId())
    end
end)

debugLog('Client charge.')
