--[[
    Neocity Parkings - Configuration
    3 parkings avec rangement de vehicules (sauvegarde dans
    data/parkings.json, par joueur) :
      - central  : parking central de Legion Square
      - hopital  : devant l'hopital Pillbox
      - police   : devant le commissariat Mission Row
    A chaque parking, un bot voiturier (neocity-bots) se tient au
    point "valet" : approche-le et appuie sur E pour ranger ou
    recuperer un vehicule. Un vehicule range a un parking peut etre
    recupere a n'importe lequel des trois.
    Positions de depart : ajuste-les en jeu avec /parkingcoords
    (place-toi a l'endroit voulu, tape la commande, copie la ligne).
]]

Config = {}

Config.Parkings = {
    {
        key = 'central',
        label = 'Parking central',
        valet = vector4(215.0, -806.0, 30.7, 340.0),
        vehicleSpawn = vector4(222.0, -798.0, 30.7, 160.0),
        blip = { sprite = 357, color = 5, scale = 0.9 },
    },
    {
        key = 'hopital',
        label = 'Parking de l\'hôpital',
        valet = vector4(289.0, -578.5, 43.3, 160.0),
        vehicleSpawn = vector4(284.0, -586.0, 43.3, 250.0),
        blip = { sprite = 357, color = 1, scale = 0.8 },
    },
    {
        key = 'police',
        label = 'Parking de la police',
        valet = vector4(419.0, -986.0, 30.7, 90.0),
        vehicleSpawn = vector4(413.0, -993.0, 30.7, 90.0),
        blip = { sprite = 357, color = 3, scale = 0.8 },
    },
}

Config.InteractionDistance = 3.0
Config.MarkerDrawDistance = 20.0

-- Rangement
Config.MaxStoredVehicles = 10
Config.StoreFee = 0      -- prix pour ranger (0 = gratuit)
Config.RetrieveFee = 0   -- prix pour recuperer (0 = gratuit)
Config.Cooldown = 5      -- secondes entre deux operations

-- Plaques de service interdites au rangement (prefixes).
-- Les vehicules EMS/police/pompiers/mecano de Neocity commencent
-- par NEO : ils ne peuvent pas etre ranges ici, c'est voulu.
Config.BlockedPlatePrefixes = { 'NEO' }

Config.Debug = true

function Config.GetParking(key)
    for _, parking in ipairs(Config.Parkings) do
        if parking.key == key then return parking end
    end
    return nil
end
