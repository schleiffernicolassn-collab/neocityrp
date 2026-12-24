--[[
    Neocity Pompiers - Configuration
    Job pompier complet (ESX Legacy, job "firefighter").
    Coordonnees reprises de neocity_jobspawns (caserne existante) :
      spawn 205.5, -1651.1, 29.8, 230
      garage 201.8, -1645.0, 29.8
      sortie vehicule 199.1, -1642.0, 29.8, 225
    Les autres points (service, vestiaire, equipement, bureau du chef)
    et le decor sont des positions de DEPART autour de la caserne :
    place-toi a l'endroit voulu, tape /pompierscoords en jeu et copie
    la ligne affichee ici (ou envoie-la a Muse).
    IMPORTANT mapping : un script ne cree pas d'interieur de caserne.
    Sans MLO (mapping fait par un mappeur), on utilise la caserne deja
    presente dans GTA + du decor (props) + des points d'interaction.
]]

Config = {}

Config.JobName = 'firefighter'
-- Alias acceptes si ton job ESX s'appelle autrement dans la base.
Config.JobAliases = { 'firefighter', 'fire', 'pompier', 'pompiers' }
Config.MaxGrade = 3

-- Grades (voir sql/pompiers.sql) :
--   0 Pompier | 1 Caporal | 2 Sergent | 3 Chef de caserne
Config.MinGrade = {
    duty = 0, garage = 0, equipment = 0, cone = 0,
    announce = 1, boss = 3,
}

Config.Station = {
    name = 'Caserne de pompiers',
    -- Points d'interaction (positions de depart, ajustables)
    dutyPoint      = vector3(205.5, -1651.1, 29.8),  -- = spawn jobspawns
    cloakroomPoint = vector3(208.0, -1653.0, 29.8),  -- pres de l'armoire batiments
    equipmentPoint = vector3(210.0, -1650.0, 29.8),
    bossPoint      = vector3(203.0, -1653.0, 29.8),  -- pres du bureau batiments
    garagePoint    = vector3(201.8, -1645.0, 29.8),  -- = garage jobspawns
    vehicleSpawn   = vector4(199.1, -1642.0, 29.8, 225.0),
    blip = {
        -- DESACTIVE par defaut : neocity-batiments affiche deja le blip
        -- caserne (sprite 942) et neocity_jobspawns desactive le sien
        -- grace a GarageHandledElsewhere.firefighter = true.
        -- Mets enabled = true seulement si tu retires neocity-batiments.
        enabled = false, sprite = 942, color = 1, scale = 0.9,
    },
}

Config.InteractionDistance = 2.2
Config.MarkerDrawDistance = 18.0

-- Vehicules par grade. Modeles GTA d'origine uniquement :
--   firetruk = camion de pompiers, lifeguard = SUV de secours,
--   rumpo = fourgon d'intervention, granger = SUV du chef.
-- Pas d'ambulance : c'est le vehicule des EMS (neocity-ems).
-- color = couleur GTA appliquee a la sortie (27 = rouge), nil = origine.
Config.Vehicles = {
    { label = 'Camion de pompiers',    model = 'firetruk',  minGrade = 0, color = nil },
    { label = 'SUV de secours',        model = 'lifeguard', minGrade = 1, color = 27 },
    { label = 'Fourgon d\'intervention', model = 'rumpo',   minGrade = 2, color = 27 },
    { label = 'SUV du chef de caserne', model = 'granger',  minGrade = 3, color = 27 },
}
Config.PlatePrefix = 'NEOFEU' -- plaque = NEOFEU + ton id serveur (8 max)
Config.VehicleCooldown = 15   -- secondes entre deux sorties
Config.VehicleKeysEvent = nil -- ex. 'vehiclekeys:client:SetOwner' si tu as un script de cles

-- Equipement (point equipement + menu F6 pour l'extincteur).
-- Armes/outils GTA d'origine : extincteur, lampe torche, hache.
Config.Equipment = {
    cooldown = 60, -- secondes avant de reprendre le meme equipement
    items = {
        { label = 'Extincteur',  weapon = 'WEAPON_FIREEXTINGUISHER', ammo = 2000, minGrade = 0 },
        { label = 'Lampe torche', weapon = 'WEAPON_FLASHLIGHT',      ammo = 0,    minGrade = 0 },
        { label = 'Hache',        weapon = 'WEAPON_HATCHET',         ammo = 0,    minGrade = 1 },
    },
}

-- Tenues vestiaire par grade : { composant, drawable, texture }
-- Composants : 3 bras, 4 pantalon, 6 chaussures, 8 t-shirt, 9 gilet, 11 haut.
-- Ce sont des tenues de DEPART : mets la tenue que tu veux avec ton menu
-- vetements, tape /pompierstenue et copie la ligne affichee ici.
Config.Outfits = {
    [0] = { -- Pompier
        male   = { { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 0, 0 }, { 11, 55, 0 } },
        female = { { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 0, 0 }, { 11, 48, 0 } },
    },
    [1] = { -- Caporal (gilet en plus)
        male   = { { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 1, 0 }, { 11, 55, 0 } },
        female = { { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 1, 0 }, { 11, 48, 0 } },
    },
    [2] = { -- Sergent
        male   = { { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 1, 0 }, { 11, 55, 1 } },
        female = { { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 1, 0 }, { 11, 48, 1 } },
    },
    [3] = { -- Chef de caserne
        male   = { { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 1, 0 }, { 11, 55, 2 } },
        female = { { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 1, 0 }, { 11, 48, 2 } },
    },
}

-- Decor caserne (props locaux, spawn seulement pres du joueur).
-- Modeles GTA connus, deja utilises par neocity-batiments mais places
-- ici a d'autres endroits pour ne pas doubler son decor.
-- Mets enabled = false si tu installes un jour un MLO caserne.
Config.Props = {
    enabled = true,
    spawnDistance = 60.0,   -- les props apparaissent sous cette distance
    despawnMargin = 20.0,   -- ... et disparaissent au-dela (+ marge)
    checkIntervalMs = 1000,
    list = {
        { model = 'prop_fire_exting_1a', coords = vector3(206.5, -1650.0, 29.8), heading = 230.0, ground = true },
        { model = 'prop_fire_exting_1a', coords = vector3(209.5, -1651.0, 29.8), heading = 230.0, ground = true },
        { model = 'prop_toolchest_01',   coords = vector3(209.0, -1646.0, 29.8), heading = 50.0,  ground = true },
        { model = 'hei_prop_heist_box',  coords = vector3(211.0, -1648.0, 29.8), heading = 0.0,   ground = true },
        { model = 'hei_prop_heist_box',  coords = vector3(212.0, -1649.0, 29.8), heading = 30.0,  ground = true },
        -- Cones + barriere decales de la sortie vehicule (199.1, -1642.0)
        { model = 'prop_roadcone02a',    coords = vector3(203.0, -1640.5, 29.8), heading = 0.0,   ground = true },
        { model = 'prop_roadcone02a',    coords = vector3(205.0, -1641.5, 29.8), heading = 0.0,   ground = true },
        { model = 'prop_barrier_work05', coords = vector3(204.5, -1643.0, 29.8), heading = 90.0,  ground = true },
    },
}

-- Cones poses via le menu F6 (synchronises, valides par le serveur).
Config.Cones = {
    model = 'prop_roadcone02a',
    maxPerPlayer = 10,
    cooldown = 2, -- secondes entre deux cones
}

-- Appels /pompiers et /18 (numero des pompiers en France).
Config.Calls = {
    command = 'pompiers',
    alias = '18',
    cooldown = 60,        -- secondes entre deux appels du meme joueur
    expireAfter = 300,    -- l'appel disparait apres 5 minutes
    maxMessageLength = 140,
    blipSprite = 153,     -- meme sprite d'appel que police/EMS
    blipColor = 1,        -- rouge
}

-- Annonce caserne : /annoncepompiers ton message (grade 1+ en service)
Config.Announce = { command = 'annoncepompiers', cooldown = 120, maxLength = 180 }

-- Coffre de la caserne (menu chef, grade 3).
-- Necessite esx_addonaccount + le compte society_firefighter (SQL).
-- Sans esx_addonaccount, le coffre repond simplement "indisponible".
Config.Society = {
    account = 'society_firefighter',
    amounts = { 100, 500, 1000 }, -- montants proposes dans le menu chef
}

Config.Keys = { menu = 'F6' }
Config.Debug = true
