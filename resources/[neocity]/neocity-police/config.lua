--[[
    Neocity Police - Configuration
    Job police complet (ESX Legacy, job "police").
    Coordonnees de depart : commissariat Mission Row, reprises de
    neocity_jobspawns (spawn + garage). Les points interieurs sont des
    positions de depart : place-toi a l'endroit voulu, tape /policecoords
    en jeu et copie la ligne affichee ici.
]]

Config = {}

Config.JobName = 'police'
Config.JobAliases = { 'police', 'lspd', 'sheriff', 'bcso' }
Config.MaxGrade = 3

Config.MinGrade = {
    duty = 0, garage = 0, armory = 0, cuff = 0, fine = 0,
    announce = 1, boss = 3,
}

Config.Station = {
    name = 'Commissariat - Mission Row',
    dutyPoint     = vector3(441.0, -982.0, 30.7),
    cloakroomPoint= vector3(452.0, -988.0, 30.7),
    armoryPoint   = vector3(451.5, -980.0, 30.7),
    bossPoint     = vector3(448.0, -978.0, 30.7),
    garagePoint   = vector3(454.6, -1017.4, 28.4),
    vehicleSpawn  = vector4(446.3, -1025.1, 28.6, 5.0),
    blip = { enabled = false, sprite = 60, color = 3, scale = 0.9 },
    -- blip desactive : neocity-batiments affiche deja le commissariat.
    -- Mets enabled = true si tu retires neocity-batiments.
}

Config.InteractionDistance = 2.2
Config.MarkerDrawDistance = 18.0

Config.Vehicles = {
    { label = 'Police Cruiser', model = 'police',  minGrade = 0 },
    { label = 'Police Buffalo', model = 'police2', minGrade = 1 },
    { label = 'Police SUV',     model = 'police3', minGrade = 2 },
    { label = 'Police Interceptor', model = 'police4', minGrade = 3 },
}
Config.PlatePrefix = 'NEOPOL'
Config.VehicleCooldown = 15
Config.VehicleKeysEvent = nil

-- Armurerie : armes donnees par grade, munitions incluses.
Config.Armory = {
    cooldown = 60,
    weapons = {
        { label = 'Taser',          weapon = 'WEAPON_STUNGUN',      ammo = 10,  minGrade = 0 },
        { label = 'Matraque',       weapon = 'WEAPON_NIGHTSTICK',   ammo = 0,   minGrade = 0 },
        { label = 'Lampe torche',   weapon = 'WEAPON_FLASHLIGHT',   ammo = 0,   minGrade = 0 },
        { label = 'Pistolet',       weapon = 'WEAPON_PISTOL',       ammo = 120, minGrade = 1 },
        { label = 'Pistolet combat',weapon = 'WEAPON_COMBATPISTOL', ammo = 120, minGrade = 2 },
        { label = 'Carabine',       weapon = 'WEAPON_CARBINERIFLE', ammo = 180, minGrade = 3 },
    },
    -- Gilet pare-balles donne avec l'armurerie (0 = aucun)
    armor = 100,
}

-- Tenues vestiaire : { composant, drawable, texture }
Config.Outfits = {
    police = {
        male   = { { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 0, 0 }, { 11, 55, 0 } },
        female = { { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 }, { 8, 15, 0 }, { 9, 0, 0 }, { 11, 48, 0 } },
    },
}

Config.Calls = {
    command = 'police',
    alias = '911',
    cooldown = 60,
    expireAfter = 300,
    maxMessageLength = 140,
    blipSprite = 153,
    blipColor = 3,
}

-- Amendes : le joueur vise accepte (Y) ou refuse (N).
Config.Fines = {
    presetAmounts = { 250, 500, 1000, 2500 },
    minAmount = 50,
    maxAmount = 5000,
    cooldown = 15,
    acceptTimeout = 30,
    societyAccount = 'society_police',
}

Config.Announce = { cooldown = 120, maxLength = 180 }
Config.Keys = { menu = 'F6', accept = 'Y', refuse = 'N' }
Config.Debug = true
