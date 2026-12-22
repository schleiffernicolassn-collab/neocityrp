--[[
    Neocity EMS - Client
    ====================
    Marqueurs, blips, menu F6 (NUI), animations, écran de mort, portage.
    Aucune décision importante ici : le serveur valide tout.
]]

ESX = exports['es_extended']:getSharedObject()

local PlayerData = {}
local onDuty = false
local menuOpen = false
local calls = {}        -- [id] = { id, name, message, coords, blip, accepted }
local dutyList = {}
local carrying = nil    -- server id du patient porté
local carriedBy = nil   -- server id de l'EMS qui me porte
local pendingBill = false
local isDead = false
local deathRemaining = 0
local savedOutfit = nil
local lastTreatmentTarget = nil

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
local function notify(msg)
    ESX.ShowNotification(msg)
end

local function debugLog(msg)
    if Config.Debug then print('[neocity-ems] ' .. msg) end
end

local function isEMS()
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
    return GetPlayerServerId(player), distance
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

local function loadAnim(dict)
    RequestAnimDict(dict)
    local timeout = 0
    while not HasAnimDictLoaded(dict) and timeout < 100 do
        Wait(10)
        timeout = timeout + 1
    end
    return HasAnimDictLoaded(dict)
end

exports('IsOnDuty', function() return onDuty end)
exports('IsDead', function() return isDead end)

-- ---------------------------------------------------------------------------
-- Initialisation ESX
-- ---------------------------------------------------------------------------
RegisterNetEvent('esx:playerLoaded', function(xPlayer)
    PlayerData = xPlayer
    TriggerServerEvent('neocity-ems:server:requestSync')
    debugLog(('Joueur chargé, job = %s'):format(PlayerData.job and PlayerData.job.name or '?'))
end)

RegisterNetEvent('esx:setJob', function(job)
    PlayerData.job = job
    if not isEMS() then onDuty = false end
    debugLog(('Job mis à jour : %s grade %s'):format(job.name, job.grade))
end)

CreateThread(function()
    while not ESX.GetPlayerData().job do Wait(250) end
    PlayerData = ESX.GetPlayerData()
    TriggerServerEvent('neocity-ems:server:requestSync')
end)

RegisterNetEvent('neocity-ems:client:syncDuty', function(state)
    onDuty = state == true
    if menuOpen then
        SendNUIMessage({ type = 'dutyUpdate', onDuty = onDuty })
    end
end)

-- ---------------------------------------------------------------------------
-- Blips hôpitaux (visibles par tout le monde : si tu ne les vois pas,
-- la ressource n'est pas démarrée, c'est le premier diagnostic)
-- ---------------------------------------------------------------------------
CreateThread(function()
    for _, hospital in ipairs(Config.Hospitals) do
        if hospital.blip and hospital.blip.enabled and hospital.respawnPoint then
            local blip = AddBlipForCoord(hospital.respawnPoint.x,
                hospital.respawnPoint.y, hospital.respawnPoint.z)
            SetBlipSprite(blip, hospital.blip.sprite or 61)
            SetBlipColour(blip, hospital.blip.color or 1)
            SetBlipScale(blip, hospital.blip.scale or 0.9)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(hospital.name)
            EndTextCommandSetBlipName(blip)
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Menu F6 (NUI)
-- ---------------------------------------------------------------------------
local function callsForMenu()
    local list = {}
    for _, call in pairs(calls) do
        list[#list + 1] = {
            id = call.id, name = call.name, message = call.message,
            accepted = call.accepted == true,
        }
    end
    table.sort(list, function(a, b) return a.id > b.id end)
    return list
end

local function openMenu(section)
    if not isEMS() then
        notify(('~r~Tu n\'es pas EMS (job actuel : %s).')
            :format(PlayerData.job and PlayerData.job.name or 'inconnu'))
        return
    end
    menuOpen = true
    SetNuiFocus(true, true)
    TriggerServerEvent('neocity-ems:server:requestDutyList')
    SendNUIMessage({
        type = 'open',
        section = section or 'actions',
        name = PlayerData.name or GetPlayerName(PlayerId()),
        grade = myGrade(),
        gradeLabel = PlayerData.job.grade_label or '',
        onDuty = onDuty,
        isBoss = myGrade() >= Config.MinGrade.boss,
        vehicles = Config.Vehicles,
        presets = Config.Billing.presetAmounts,
        calls = callsForMenu(),
        dutyList = dutyList,
        carrying = carrying ~= nil,
    })
end

local function closeMenu()
    menuOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
end

RegisterCommand('+emsmenu', function()
    if isDead then return end
    if menuOpen then closeMenu() else openMenu() end
end, false)
RegisterCommand('-emsmenu', function() end, false)
RegisterKeyMapping('+emsmenu', 'Menu EMS Neocity', 'keyboard', Config.Keys.menu)

RegisterNUICallback('close', function(_, cb)
    closeMenu()
    cb('ok')
end)

RegisterNetEvent('neocity-ems:client:dutyList', function(list)
    dutyList = list or {}
    if menuOpen then
        SendNUIMessage({ type = 'dutyList', dutyList = dutyList })
    end
end)

-- Tenues
local outfitComponents = { 3, 4, 6, 8, 9, 11 }
local function applyOutfit(name)
    local ped = PlayerPedId()
    if name == 'civil' then
        if savedOutfit then
            for _, comp in ipairs(outfitComponents) do
                local saved = savedOutfit[comp]
                if saved then
                    SetPedComponentVariation(ped, comp, saved[1], saved[2], 0)
                end
            end
            notify('~g~Tenue civile remise.')
        else
            notify('~y~Aucune tenue civile sauvegardée.')
        end
        return
    end
    local outfit = Config.Outfits[name]
    if not outfit then return end
    if not savedOutfit then
        savedOutfit = {}
        for _, comp in ipairs(outfitComponents) do
            savedOutfit[comp] = {
                GetPedDrawableVariation(ped, comp),
                GetPedTextureVariation(ped, comp),
            }
        end
    end
    local isFemale = GetEntityModel(ped) == GetHashKey('mp_f_freemode_01')
    local components = isFemale and outfit.female or outfit.male
    for _, entry in ipairs(components) do
        SetPedComponentVariation(ped, entry[1], entry[2], entry[3], 0)
    end
    notify('~g~Tenue ' .. name .. ' enfilée.')
end

local function nearestServiceVehicle()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local best, bestDist
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        local plate = GetVehicleNumberPlateText(veh):gsub('%s+', '')
        if plate:sub(1, #Config.PlatePrefix) == Config.PlatePrefix or plate == 'NEOCITY' then
            local dist = #(coords - GetEntityCoords(veh))
            if dist < 10.0 and (not bestDist or dist < bestDist) then
                best, bestDist = veh, dist
            end
        end
    end
    return best
end

RegisterNUICallback('action', function(data, cb)
    cb('ok')
    local action = data.action

    if action == 'heal' or action == 'revive' then
        local target = closestPlayer(Config.Treatment.maxDistance)
        if target then
            lastTreatmentTarget = target
            closeMenu()
            TriggerServerEvent('neocity-ems:server:startTreatment', action, target)
        end
    elseif action == 'bill' then
        local target = closestPlayer(Config.Treatment.maxDistance + 2.0)
        if target then
            TriggerServerEvent('neocity-ems:server:createBill', target, tonumber(data.amount) or 0)
            closeMenu()
        end
    elseif action == 'announce' then
        TriggerServerEvent('neocity-ems:server:announce', tostring(data.message or ''))
        closeMenu()
    elseif action == 'acceptCall' then
        TriggerServerEvent('neocity-ems:server:acceptCall', tonumber(data.id))
        closeMenu()
    elseif action == 'duty' then
        TriggerServerEvent('neocity-ems:server:toggleDuty')
    elseif action == 'vehicle' then
        TriggerServerEvent('neocity-ems:server:requestVehicle', tostring(data.model or ''))
        closeMenu()
    elseif action == 'returnVehicle' then
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        if veh == 0 then veh = nearestServiceVehicle() end
        if veh and veh ~= 0 then
            TriggerServerEvent('neocity-ems:server:returnVehicle',
                NetworkGetNetworkIdFromEntity(veh))
            closeMenu()
        else
            notify('~r~Aucun véhicule de service à proximité.')
        end
    elseif action == 'pharmacy' then
        TriggerServerEvent('neocity-ems:server:pharmacy')
    elseif action == 'outfit' then
        applyOutfit(tostring(data.outfit or 'civil'))
    elseif action == 'carry' then
        if carrying then
            TriggerServerEvent('neocity-ems:server:stopCarry', carrying)
        else
            local target = closestPlayer(Config.Treatment.maxDistance)
            if target then
                TriggerServerEvent('neocity-ems:server:carry', target)
            end
        end
        closeMenu()
    elseif action == 'putInVehicle' then
        if not carrying then
            notify('~r~Tu ne portes aucun patient.')
            return
        end
        local veh = nearestServiceVehicle()
        if not veh then
            -- sinon véhicule le plus proche, quel qu'il soit
            local coords = GetEntityCoords(PlayerPedId())
            local bestDist
            for _, v in ipairs(GetGamePool('CVehicle')) do
                local dist = #(coords - GetEntityCoords(v))
                if dist < 8.0 and (not bestDist or dist < bestDist) then
                    veh, bestDist = v, dist
                end
            end
        end
        if veh then
            TriggerServerEvent('neocity-ems:server:putInVehicle', carrying,
                NetworkGetNetworkIdFromEntity(veh))
            closeMenu()
        else
            notify('~r~Aucun véhicule à proximité.')
        end
    elseif action == 'takeOutVehicle' then
        local target = closestPlayer(8.0)
        if target then
            TriggerServerEvent('neocity-ems:server:takeOutVehicle', target)
            closeMenu()
        end
    elseif action == 'boss' then
        local target = closestPlayer(5.0)
        if target then
            TriggerServerEvent('neocity-ems:server:bossAction',
                tostring(data.bossAction or ''), target)
        end
    elseif action == 'society' then
        TriggerServerEvent('neocity-ems:server:societyMoney',
            tostring(data.societyAction or ''), tonumber(data.amount) or 0)
    elseif action == 'refreshDuty' then
        TriggerServerEvent('neocity-ems:server:requestDutyList')
    end
end)

-- ---------------------------------------------------------------------------
-- Points d'interaction à l'hôpital
-- ---------------------------------------------------------------------------
local points = {
    { key = 'dutyPoint',      label = '[E] Prendre / quitter le service', color = { 50, 200, 100 } },
    { key = 'cloakroomPoint', label = '[E] Vestiaire',                    color = { 80, 160, 255 } },
    { key = 'pharmacyPoint',  label = '[E] Pharmacie (matériel)',         color = { 255, 255, 255 } },
    { key = 'bossPoint',      label = '[E] Bureau du chef',               color = { 255, 200, 60 } },
    { key = 'garagePoint',    label = '[E] Garage EMS',                   color = { 255, 80, 80 } },
}

CreateThread(function()
    while true do
        local sleep = 750
        if isEMS() and not isDead then
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            for _, hospital in ipairs(Config.Hospitals) do
                for _, point in ipairs(points) do
                    local pointCoords = hospital[point.key]
                    if pointCoords then
                        local dist = #(coords - pointCoords)
                        if dist < Config.MarkerDrawDistance then
                            sleep = 0
                            DrawMarker(1, pointCoords.x, pointCoords.y, pointCoords.z - 1.0,
                                0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6,
                                point.color[1], point.color[2], point.color[3], 140,
                                false, true, 2, false, nil, nil, false)
                            if dist < Config.InteractionDistance then
                                drawText3D(pointCoords, point.label)
                                if not menuOpen and IsControlJustReleased(0, 38) then -- E
                                    if point.key == 'dutyPoint' then
                                        TriggerServerEvent('neocity-ems:server:toggleDuty')
                                    elseif point.key == 'cloakroomPoint' then
                                        openMenu('vestiaire')
                                    elseif point.key == 'pharmacyPoint' then
                                        TriggerServerEvent('neocity-ems:server:pharmacy')
                                    elseif point.key == 'bossPoint' then
                                        openMenu('boss')
                                    elseif point.key == 'garagePoint' then
                                        local veh = GetVehiclePedIsIn(ped, false)
                                        if veh ~= 0 then
                                            TriggerServerEvent('neocity-ems:server:returnVehicle',
                                                NetworkGetNetworkIdFromEntity(veh))
                                        else
                                            openMenu('garage')
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

-- ---------------------------------------------------------------------------
-- Véhicule de service
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:client:vehicleSpawned', function(netId, plate)
    local veh
    local timeout = 0
    while timeout < 50 do
        veh = NetworkGetEntityFromNetworkId(netId)
        if veh ~= 0 and DoesEntityExist(veh) then break end
        Wait(100)
        timeout = timeout + 1
    end
    if not veh or veh == 0 then return end
    SetVehicleFuelLevel(veh, 100.0)
    SetVehicleEngineOn(veh, true, true, false)
    TaskWarpPedIntoVehicle(PlayerPedId(), veh, -1)
    if Config.VehicleKeysEvent then
        TriggerEvent(Config.VehicleKeysEvent, plate)
    end
end)

-- ---------------------------------------------------------------------------
-- Appels d'urgence
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:client:newCall', function(call)
    if calls[call.id] and calls[call.id].blip then
        RemoveBlip(calls[call.id].blip)
    end
    local blip = AddBlipForCoord(call.coords.x, call.coords.y, call.coords.z)
    SetBlipSprite(blip, Config.Calls.blipSprite)
    SetBlipColour(blip, Config.Calls.blipColor)
    SetBlipScale(blip, 1.0)
    SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextCommandSubstringPlayerName('Appel EMS #' .. call.id)
    EndTextCommandSetBlipName(blip)
    calls[call.id] = {
        id = call.id, name = call.name, message = call.message,
        coords = call.coords, blip = blip, accepted = false,
    }
    PlaySoundFrontend(-1, 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET', true)
    if menuOpen then SendNUIMessage({ type = 'calls', calls = callsForMenu() }) end
end)

RegisterNetEvent('neocity-ems:client:callAccepted', function(callId, coords)
    local call = calls[callId]
    if call then
        call.accepted = true
        if call.blip then
            SetBlipFlashes(call.blip, false)
            SetBlipColour(call.blip, 2) -- vert
        end
    end
    if Config.Calls.waypointOnAccept then
        SetNewWaypoint(coords.x, coords.y)
    end
    if menuOpen then SendNUIMessage({ type = 'calls', calls = callsForMenu() }) end
end)

RegisterNetEvent('neocity-ems:client:callTaken', function(callId)
    local call = calls[callId]
    if call and call.blip then RemoveBlip(call.blip) end
    calls[callId] = nil
    if menuOpen then SendNUIMessage({ type = 'calls', calls = callsForMenu() }) end
end)

RegisterCommand('+emsaccept', function()
    if pendingBill then
        pendingBill = false
        TriggerServerEvent('neocity-ems:server:answerBill', true)
    elseif isEMS() and onDuty then
        TriggerServerEvent('neocity-ems:server:acceptCall', nil)
    end
end, false)
RegisterCommand('-emsaccept', function() end, false)
RegisterKeyMapping('+emsaccept', 'EMS : accepter appel / facture', 'keyboard', Config.Keys.acceptCall)

RegisterCommand('+emsrefuse', function()
    if pendingBill then
        pendingBill = false
        TriggerServerEvent('neocity-ems:server:answerBill', false)
    end
end, false)
RegisterCommand('-emsrefuse', function() end, false)
RegisterKeyMapping('+emsrefuse', 'EMS : refuser une facture', 'keyboard', Config.Keys.refuseBill)

-- ---------------------------------------------------------------------------
-- Soins
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:client:playTreatment', function(kind, duration)
    local ped = PlayerPedId()
    local label = kind == 'heal' and 'Soin en cours...' or 'Réanimation en cours...'
    SendNUIMessage({ type = 'progress', duration = duration, label = label })

    if kind == 'revive' and loadAnim('mini@cpr@char_a@cpr_str') then
        TaskPlayAnim(ped, 'mini@cpr@char_a@cpr_str', 'cpr_pumpchest',
            8.0, -8.0, duration, 1, 0, false, false, false)
    else
        TaskStartScenarioInPlace(ped, 'CODE_HUMAN_MEDIC_TEND_TO_DEAD', 0, true)
    end

    local startedAt = GetGameTimer()
    local cancelled = false
    while GetGameTimer() - startedAt < duration do
        Wait(150)
        if isDead or IsEntityDead(ped) then cancelled = true break end
        if lastTreatmentTarget then
            local targetPed = GetPlayerPed(GetPlayerFromServerId(lastTreatmentTarget))
            if targetPed ~= 0 then
                local dist = #(GetEntityCoords(ped) - GetEntityCoords(targetPed))
                if dist > Config.Treatment.maxDistance + 1.5 then
                    cancelled = true
                    notify('~r~Patient trop loin, soin interrompu.')
                    break
                end
            end
        end
    end

    ClearPedTasks(ped)
    SendNUIMessage({ type = 'progressDone' })
    if cancelled then
        TriggerServerEvent('neocity-ems:server:cancelTreatment')
    else
        TriggerServerEvent('neocity-ems:server:completeTreatment')
    end
    lastTreatmentTarget = nil
end)

RegisterNetEvent('neocity-ems:client:applyHeal', function(amount)
    local ped = PlayerPedId()
    SetEntityHealth(ped, math.min(200, GetEntityHealth(ped) + amount))
    ClearPedBloodDamage(ped)
end)

local function revivePed(coords, heading, health)
    local ped = PlayerPedId()
    isDead = false
    menuOpen = false
    deathRemaining = 0
    carriedBy = nil
    DetachEntity(ped, true, false)
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'deathHide' })
    NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, heading or 0.0, true, false)
    ped = PlayerPedId()
    SetEntityHealth(ped, health or 200)
    SetEntityInvincible(ped, false)
    FreezeEntityPosition(ped, false)
    ClearPedTasksImmediately(ped)
    ClearPedBloodDamage(ped)
    ClearPedWetness(ped)
end

RegisterNetEvent('neocity-ems:client:applyRevive', function(health)
    local coords = GetEntityCoords(PlayerPedId())
    revivePed(coords, GetEntityHeading(PlayerPedId()), health)
    notify('~g~Tu as été réanimé par les EMS.')
end)

-- ---------------------------------------------------------------------------
-- Portage / véhicule patient
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:client:startCarry', function(target)
    carrying = target
    local ped = PlayerPedId()
    if loadAnim('missfinale_c2mcs_1') then
        TaskPlayAnim(ped, 'missfinale_c2mcs_1', 'fin_c2_mcs_1_camman',
            8.0, -8.0, -1, 49, 0, false, false, false)
    end
    notify('~b~Patient porté. Menu F6 : poser ou mettre en véhicule.')
end)

RegisterNetEvent('neocity-ems:client:beingCarried', function(by)
    carriedBy = by
    local ped = PlayerPedId()
    local carrierPed = GetPlayerPed(GetPlayerFromServerId(by))
    if carrierPed == 0 then return end
    ClearPedTasksImmediately(ped)
    AttachEntityToEntity(ped, carrierPed, 0, 0.27, 0.15, 0.63,
        0.5, 0.5, 180.0, false, false, false, false, 2, false)
    if loadAnim('nm') then
        TaskPlayAnim(ped, 'nm', 'firemans_carry', 8.0, -8.0, -1, 33, 0, false, false, false)
    end
end)

RegisterNetEvent('neocity-ems:client:stopCarry', function()
    carrying = nil
    ClearPedSecondaryTask(PlayerPedId())
end)

local function reapplyDeathAnim()
    if not isDead or carriedBy then return end
    local ped = PlayerPedId()
    if not IsPedInAnyVehicle(ped, false) and loadAnim('dead') then
        TaskPlayAnim(ped, 'dead', 'dead_a', 8.0, -8.0, -1, 1, 0, false, false, false)
    end
end

RegisterNetEvent('neocity-ems:client:stopBeingCarried', function()
    carriedBy = nil
    local ped = PlayerPedId()
    DetachEntity(ped, true, false)
    ClearPedTasksImmediately(ped)
    reapplyDeathAnim()
end)

RegisterNetEvent('neocity-ems:client:putInVehicle', function(netId)
    local ped = PlayerPedId()
    carriedBy = nil
    DetachEntity(ped, true, false)
    local veh = NetworkGetEntityFromNetworkId(netId)
    if veh == 0 or not DoesEntityExist(veh) then return end
    local seat
    for _, s in ipairs({ 1, 2, 0 }) do
        if IsVehicleSeatFree(veh, s) then seat = s break end
    end
    if seat ~= nil then
        TaskWarpPedIntoVehicle(ped, veh, seat)
    end
end)

RegisterNetEvent('neocity-ems:client:takeOutVehicle', function()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then
        TaskLeaveVehicle(ped, veh, 0)
        Wait(1500)
        reapplyDeathAnim()
    end
end)

RegisterCommand('poserpatient', function()
    if carrying then
        TriggerServerEvent('neocity-ems:server:stopCarry', carrying)
    end
end, false)

-- ---------------------------------------------------------------------------
-- Facture reçue + annonce
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:client:billPrompt', function(amount, fromName)
    pendingBill = true
    SendNUIMessage({
        type = 'bill', amount = amount, from = fromName,
        acceptKey = Config.Keys.acceptCall, refuseKey = Config.Keys.refuseBill,
        timeout = Config.Billing.acceptTimeout,
    })
    PlaySoundFrontend(-1, 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET', true)
end)

RegisterNetEvent('neocity-ems:client:billClosed', function()
    pendingBill = false
    SendNUIMessage({ type = 'billHide' })
end)

RegisterNetEvent('neocity-ems:client:announce', function(message, fromName)
    notify('~b~[EMS] ' .. message)
    TriggerEvent('chat:addMessage', {
        color = { 80, 160, 255 },
        args = { '[EMS] ' .. fromName, message },
    })
end)

-- ---------------------------------------------------------------------------
-- Mort / respawn
-- ---------------------------------------------------------------------------
RegisterNetEvent('neocity-ems:client:deathTimer', function(remaining, emsCount)
    deathRemaining = remaining
    SendNUIMessage({
        type = 'deathShow', remaining = remaining, emsCount = emsCount,
    })
end)

RegisterNetEvent('neocity-ems:client:respawn', function(coords, hospitalName)
    revivePed(vector3(coords.x, coords.y, coords.z), coords.w, 200)
    notify('~g~Tu te réveilles à : ' .. hospitalName)
end)

RegisterNUICallback('deathCall', function(_, cb)
    cb('ok')
    TriggerServerEvent('neocity-ems:server:callFromDeath')
end)

RegisterNUICallback('deathRespawn', function(_, cb)
    cb('ok')
    TriggerServerEvent('neocity-ems:server:requestRespawn')
end)

-- Boutons de la facture (utiles quand le curseur est actif, ex. inconscient)
RegisterNUICallback('billAnswer', function(data, cb)
    cb('ok')
    if pendingBill then
        pendingBill = false
        TriggerServerEvent('neocity-ems:server:answerBill', data.accepted == true)
    end
end)

CreateThread(function()
    if not Config.Death.enabled then return end
    while true do
        Wait(400)
        local ped = PlayerPedId()
        if not isDead and (IsEntityDead(ped) or GetEntityHealth(ped) <= 0) then
            isDead = true
            menuOpen = false
            local coords = GetEntityCoords(ped)
            local heading = GetEntityHeading(ped)
            local inVehicle = IsPedInAnyVehicle(ped, false)
            Wait(800)
            -- On ressuscite techniquement le ped (état mort géré par le
            -- serveur) pour éviter le respawn automatique de spawnmanager.
            NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, heading, true, false)
            ped = PlayerPedId()
            SetEntityHealth(ped, 200)
            SetEntityInvincible(ped, true)
            if inVehicle then
                -- reste dans le véhicule, inconscient
            else
                reapplyDeathAnim()
            end
            SetNuiFocus(true, true)
            TriggerServerEvent('neocity-ems:server:playerDied')
            debugLog('Mort détectée, écran de mort affiché')
        end
    end
end)

-- Compte à rebours + blocage des contrôles pendant la mort
CreateThread(function()
    while true do
        if isDead then
            if deathRemaining > 0 then
                deathRemaining = deathRemaining - 1
                SendNUIMessage({ type = 'deathUpdate', remaining = deathRemaining })
            end
            Wait(1000)
        else
            Wait(500)
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Commandes utilitaires + diagnostic
-- ---------------------------------------------------------------------------
RegisterCommand('emsdebug', function()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local msg = ('job=%s grade=%s service=%s mort=%s coords=%.1f, %.1f, %.1f')
        :format(PlayerData.job and PlayerData.job.name or '?', myGrade(),
            tostring(onDuty), tostring(isDead), coords.x, coords.y, coords.z)
    print('[neocity-ems] DEBUG ' .. msg)
    notify('~b~[EMS DEBUG] ' .. msg)
    TriggerServerEvent('neocity-ems:server:debug')
end, false)


-- ---------------------------------------------------------------------------
-- Capture pour adaptation au serveur (coords + tenue)
-- ---------------------------------------------------------------------------
-- /emscoords [nom] : affiche ta position en vector3/vector4 prêts à coller
-- dans config.lua (console F8 + chat). Exemple : /emscoords duty
RegisterCommand('emscoords', function(_, args)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local label = table.concat(args, ' ')
    if label == '' then label = 'point' end
    local v3 = ('vector3(%.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z)
    local v4 = ('vector4(%.2f, %.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z, heading)
    print(('[neocity-ems] COORDS %s = %s | %s'):format(label, v3, v4))
    TriggerEvent('chat:addMessage', {
        color = { 80, 200, 120 },
        args = { '[EMS coords] ' .. label, v4 },
    })
    notify('~g~Coords capturées : ' .. label .. ' (détail dans F8)')
end, false)

-- /emstenue : affiche les composants de ta tenue actuelle au format
-- Config.Outfits, prêts à coller (console F8 + chat).
-- Mets ta tenue EMS rêvée (avec ton menu vêtements), puis tape la commande.
RegisterCommand('emstenue', function()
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
    print('[neocity-ems] TENUE ' .. snippet)
    for _, prop in ipairs({ 0, 1, 2, 6, 7 }) do
        local idx = GetPedPropIndex(ped, prop)
        if idx ~= -1 then
            print(('[neocity-ems] TENUE prop %d = %d texture %d')
                :format(prop, idx, GetPedPropTextureIndex(ped, prop)))
        end
    end
    TriggerEvent('chat:addMessage', {
        color = { 80, 200, 120 },
        args = { '[EMS tenue]', snippet },
    })
    notify('~g~Tenue capturée (détail dans F8)')
end, false)

CreateThread(function()
    TriggerEvent('chat:addSuggestion', '/' .. Config.Calls.command,
        'Appeler les EMS', { { name = 'message', help = 'Décris ton urgence' } })
    TriggerEvent('chat:addSuggestion', '/' .. Config.Calls.acceptCommand,
        'EMS : accepter le dernier appel')
    TriggerEvent('chat:addSuggestion', '/annulerems', 'Annuler ton appel EMS')
    TriggerEvent('chat:addSuggestion', '/emsdebug', 'Diagnostic du script EMS Neocity')
    TriggerEvent('chat:addSuggestion', '/poserpatient', 'EMS : poser le patient porté')
    TriggerEvent('chat:addSuggestion', '/emscoords', 'Capturer tes coordonnées pour la config EMS',
        { { name = 'nom', help = 'Ex : duty, vestiaire, garage, pharmacie' } })
    TriggerEvent('chat:addSuggestion', '/emstenue', 'Capturer ta tenue actuelle pour la config EMS')
end)
