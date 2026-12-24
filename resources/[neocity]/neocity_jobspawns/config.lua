-- neocity_jobspawns v3.1.1 — configuration
-- Les positions définies ici sont les valeurs par défaut : dès qu'un admin
-- utilise /setgarage, la position est sauvegardée dans garages.json et
-- remplace celle du config, sans qu'il soit nécessaire de toucher ce fichier.

Config = {}

-- Mode diagnostic : messages de démarrage dans les consoles serveur et
-- client (F8), alerte si le job du joueur n'est pas reconnu.
-- Laissé à true pour cette livraison afin de diagnostiquer le problème
-- « aucun blip ni marqueur » ; passe-le à false une fois le serveur OK.
-- La commande /neocitydebug reste disponible dans tous les cas.
Config.Debug = true

-- Distance (en mètres) à laquelle le marqueur du garage devient utilisable (touche E).
Config.GarageDistance = 3.0

-- Délai (en secondes) entre deux sorties de véhicule de service.
-- Si la sortie échoue côté client (sortie occupée, modèle qui ne charge pas...),
-- le délai restant est réduit à 1 seconde au lieu d'attendre tout le cooldown.
Config.VehicleCooldown = 5

-- Délai (en secondes) entre deux utilisations de /spawnmetier (anti-abus RP).
Config.JobSpawnCooldown = 60

-- Préfixe de plaque des véhicules de service. La plaque complète est
-- préfixe + id serveur du joueur, ex. NEO00042 (unique par joueur connecté).
-- Les anciennes plaques « NEOCITY » restent reconnues au retour du véhicule.
Config.PlatePrefix = 'NEO'

-- Alias de noms de jobs ESX -> job NeoCity.
-- Si dans ta base ESX le job s'appelle « fire » au lieu de « firefighter »,
-- « ems » au lieu de « ambulance », etc., tout fonctionne quand même :
-- blips, garage, /spawnmetier et /setgarage acceptent les deux noms.
-- Ajoute tes propres alias ici si besoin, ex. bcso = 'police'.
Config.JobAliases = {
    fire    = 'firefighter',
    ems     = 'ambulance',
    mecano  = 'mechanic',
    lspd    = 'police',
    sheriff = 'police'
}

-- Métiers dont le garage est géré par une autre ressource : neocity-ems
-- possède le garage ambulance, neocity-police le garage police et
-- neocity-pompiers le garage caserne (mêmes coordonnées, touche E,
-- véhicules par grade). On désactive donc blip + marqueur + menu garage
-- pour ces métiers dans CETTE ressource afin d'éviter deux menus sur le
-- même point. /spawnmetier reste actif.
-- Mets un métier à false si tu retires sa ressource dédiée.
Config.GarageHandledElsewhere = {
    ambulance = true,
    police = true,
    firefighter = true -- garage géré par neocity-pompiers
}

Config.Blips = {
    enabled    = true,
    onlyOwnJob = true, -- true = chaque joueur ne voit que le blip de son métier
    sprite     = 357,
    scale      = 0.8,
    colors     = { police = 3, ambulance = 1, firefighter = 1, mechanic = 5 }
}

Config.Jobs = {
    police = {
        label = 'Police',
        spawn = vector4(425.1, -979.5, 30.7, 90.0),
        garage = vector3(454.6, -1017.4, 28.4),
        vehicleSpawn = vector4(446.3, -1025.1, 28.6, 5.0),
        vehicles = {
            { label = 'Police Cruiser', model = 'police' },
            { label = 'Police Buffalo', model = 'police2' },
            { label = 'Police SUV',     model = 'police3' }
        }
    },
    ambulance = {
        label = 'EMS',
        spawn = vector4(298.7, -584.5, 43.3, 70.0),
        garage = vector3(294.0, -607.6, 43.3),
        vehicleSpawn = vector4(292.0, -610.1, 43.3, 70.0),
        vehicles = {
            { label = 'Ambulance', model = 'ambulance' }
        }
    },
    firefighter = {
        label = 'Pompiers',
        spawn = vector4(205.5, -1651.1, 29.8, 230.0),
        garage = vector3(201.8, -1645.0, 29.8),
        vehicleSpawn = vector4(199.1, -1642.0, 29.8, 225.0),
        vehicles = {
            { label = 'Camion de pompiers', model = 'firetruk' }
        }
    },
    mechanic = {
        label = 'Garagiste',
        spawn = vector4(-205.6, -1310.7, 31.3, 270.0),
        garage = vector3(-188.4, -1290.0, 31.3),
        vehicleSpawn = vector4(-182.6, -1288.2, 31.3, 90.0),
        vehicles = {
            { label = 'Dépanneuse',   model = 'towtruck' },
            { label = 'Dépanneuse 2', model = 'towtruck2' }
        }
    }
}

-- Renvoie le nom de job NeoCity (« canonique ») correspondant à un nom de job
-- ESX, alias compris, ou nil si le métier n'est pas géré par la ressource.
-- Utilisé côté client ET serveur pour que les deux parlent toujours des
-- mêmes noms (police / ambulance / firefighter / mechanic).
function Config.CanonicalJob(name)
    if type(name) ~= 'string' then return nil end
    local lowered = string.lower(name)
    local canonical = Config.JobAliases[lowered] or lowered
    if Config.Jobs[canonical] then return canonical end
    return nil
end
