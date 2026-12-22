--[[
    Neocity Bots - Serveur
    Valide les interactions des bots : soins a l'hopital (prix,
    cooldown, distance) et plainte au commissariat (cree un appel
    pour les policiers en service via neocity-police).
]]

ESX = exports['es_extended']:getSharedObject()

local lastHeal = {}
local lastComplaint = {}

local function notify(src, msg) TriggerClientEvent('esx:showNotification', src, msg) end

local function nearBot(src, botKey, maxDist)
    local bot = Config.GetBot(botKey)
    if not bot then return false end
    local ped = GetPlayerPed(src)
    if ped == 0 then return false end
    local coords = GetEntityCoords(ped)
    local botCoords = vector3(bot.coords.x, bot.coords.y, bot.coords.z)
    return #(coords - botCoords) <= (maxDist or 5.0)
end

RegisterNetEvent('neocity-bots:server:heal', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end
    if not nearBot(src, 'hopital_accueil', 6.0) then
        notify(src, '~r~Tu dois être à l\'accueil de l\'hôpital.')
        return
    end
    local now = os.time()
    if lastHeal[src] and (now - lastHeal[src]) < Config.HospitalCare.cooldown then
        notify(src, ('~y~Tu viens d\'être soigné, reviens dans %d s.')
            :format(Config.HospitalCare.cooldown - (now - lastHeal[src])))
        return
    end
    local fee = Config.HospitalCare.fee
    if fee > 0 then
        if xPlayer.getMoney() >= fee then
            xPlayer.removeMoney(fee)
        elseif xPlayer.getAccount('bank').money >= fee then
            xPlayer.removeAccountMoney('bank', fee)
        else
            notify(src, ('~r~Les soins coûtent %d$, tu n\'as pas assez d\'argent.'):format(fee))
            return
        end
        notify(src, ('🏥 Soins payés : %d$.'):format(fee))
    end
    lastHeal[src] = now
    TriggerClientEvent('neocity-bots:client:heal', src)
end)

RegisterNetEvent('neocity-bots:server:complaint', function()
    local src = source
    if not ESX.GetPlayerFromId(src) then return end
    if not nearBot(src, 'police_accueil', 6.0) then
        notify(src, '~r~Tu dois être à l\'accueil du commissariat.')
        return
    end
    local now = os.time()
    if lastComplaint[src] and (now - lastComplaint[src]) < Config.Complaint.cooldown then
        notify(src, '~y~Tu as déjà déposé une plainte récemment.')
        return
    end
    lastComplaint[src] = now
    if GetResourceState('neocity-police') == 'started' then
        TriggerEvent('neocity-police:server:externalCall', src, Config.Complaint.message)
    else
        notify(src, '~y~Plainte enregistrée (aucun policier joignable).')
    end
end)

AddEventHandler('playerDropped', function()
    lastHeal[source] = nil
    lastComplaint[source] = nil
end)

if Config.Debug then
    print('[neocity-bots] Serveur charge : ' .. #Config.Bots .. ' bots.')
end
