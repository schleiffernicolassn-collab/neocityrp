ESX = exports['es_extended']:getSharedObject()

RegisterCommand('neocity', function(src)
    if src == 0 then return end
    TriggerClientEvent('chat:addMessage', src, {
        color = { 255, 90, 200 },
        args = { '🏙️ ' .. Config.ServerName, 'Commandes utiles :' },
    })
    for _, line in ipairs(Config.HelpLines) do
        TriggerClientEvent('chat:addMessage', src, { args = { 'Neocity', line } })
    end
end, false)

RegisterCommand('tpneocity', function(src, args)
    if src == 0 then return end
    if not IsPlayerAceAllowed(src, Config.AcePermission) then
        TriggerClientEvent('esx:showNotification', src, '~r~Réservé aux admins.')
        return
    end
    local place = Config.Places[string.lower(args[1] or '')]
    if not place then
        TriggerClientEvent('chat:addMessage', src, { args = { 'Neocity',
            'Usage : /tpneocity hopital | police | parking | pompiers | mecano' } })
        return
    end
    TriggerClientEvent('neocity-core:client:teleport', src,
        { x = place.x, y = place.y, z = place.z, w = place.w })
end, false)

print('[neocity-core] Base Neocity chargee.')
