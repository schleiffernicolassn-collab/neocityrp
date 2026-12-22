-- =====================================================================
--  NEOCITY-BATIMENTS - Serveur
--  Uniquement les commandes admin (permission ACE verifiee ici) :
--  le reste (IPL, props, blips) est 100 % client, aucun argent, aucun
--  item, aucun vehicule ne transite par cette ressource.
-- =====================================================================

local function notify(src, msg)
    TriggerClientEvent('neocity-batiments:notify', src, msg)
end

local function isAdmin(src)
    return src == 0 or IsPlayerAceAllowed(src, Config.AcePermission)
end

-- /batimentcoords : capture tes coordonnees pour placer un prop.
-- Le resultat s'affiche dans ton chat et ton F8, pret a coller dans
-- config.lua.
RegisterCommand('batimentcoords', function(src)
    if src == 0 then
        print('[neocity-batiments] /batimentcoords se tape en jeu, pas dans la console.')
        return
    end
    if not isAdmin(src) then
        notify(src, 'Permission admin requise (' .. Config.AcePermission .. ').')
        return
    end
    TriggerClientEvent('neocity-batiments:captureCoords', src)
end, false)

-- /tpbatiment [ems|police|pompiers|mecano|morgue]
-- Te teleporte devant le batiment pour le tester.
RegisterCommand('tpbatiment', function(src, args)
    if src == 0 then
        print('[neocity-batiments] /tpbatiment se tape en jeu, pas dans la console.')
        return
    end
    if not isAdmin(src) then
        notify(src, 'Permission admin requise (' .. Config.AcePermission .. ').')
        return
    end
    local building = Config.GetBuilding(args[1])
    if not building then
        notify(src, 'Usage : /tpbatiment ems | police | pompiers | mecano | morgue')
        return
    end
    TriggerClientEvent('neocity-batiments:tpToBuilding', src, building.key)
end, false)

CreateThread(function()
    local names = {}
    for _, building in ipairs(Config.Buildings) do
        names[#names + 1] = building.key .. (building.enabled and '' or ' (desactive)')
    end
    print(('[neocity-batiments] Demarre v1.0.0 - batiments : %s'):format(table.concat(names, ', ')))
    print(('[neocity-batiments] Commandes admin : /batimentcoords, /tpbatiment (ACE %s)'):format(Config.AcePermission))
end)
