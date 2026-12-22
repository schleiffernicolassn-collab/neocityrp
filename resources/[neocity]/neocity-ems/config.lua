--[[
    Neocity EMS - Configuration
    ===========================
    Job EMS complet pour Neocity (ESX Legacy, job "ambulance").
    Modifie ce fichier, puis : restart neocity-ems
]]

Config = {}

-- Job ESX des EMS. Les alias acceptés permettent de fonctionner même si
-- ton job s'appelle "ems" dans la base au lieu de "ambulance".
Config.JobName = 'ambulance'
Config.JobAliases = { 'ambulance', 'ems' }
Config.MaxGrade = 3 -- grade le plus haut (voir sql/neocity-ems.sql)

-- Grade minimum par action (0 = tous les grades)
Config.MinGrade = {
    duty     = 0,
    garage   = 0,
    heal     = 0,
    revive   = 0,
    bill     = 0,
    pharmacy = 0,
    announce = 1,
    boss     = 3, -- recruter / promouvoir / licencier / coffre société
}

-- ---------------------------------------------------------------------------
-- Hôpitaux
-- ---------------------------------------------------------------------------
-- Coordonnées Pillbox reprises de neocity_jobspawns (spawn ambulance).
-- Les points vestiaire / pharmacie / bureau sont regroupés autour du spawn :
-- déplace-les dans ton mapping si besoin, ce sont de simples vector3.
Config.Hospitals = {
    {
        name = 'Hôpital Pillbox',
        dutyPoint     = vector3(298.7, -584.5, 43.3),  -- prise de service (E)
        cloakroomPoint= vector3(296.2, -584.5, 43.3),  -- vestiaire (E)
        pharmacyPoint = vector3(298.7, -582.0, 43.3),  -- pharmacie (E)
        bossPoint     = vector3(298.7, -587.0, 43.3),  -- bureau chef (E)
        garagePoint   = vector3(294.0, -607.6, 43.3),  -- garage (E)
        vehicleSpawn  = vector4(292.0, -610.1, 43.3, 70.0),
        helipadSpawn  = vector4(352.0, -588.0, 74.2, 70.0), -- toit Pillbox
        respawnPoint  = vector4(298.7, -584.5, 43.3, 70.0),
        blip = { enabled = true, sprite = 61, color = 1, scale = 0.9 },
    },
    {
        name = 'Centre médical de Sandy Shores',
        respawnPoint = vector4(1839.6, 3672.9, 34.3, 210.0),
        blip = { enabled = true, sprite = 61, color = 1, scale = 0.8 },
        -- pas de points de service ici : respawn + blip uniquement
    },
    {
        name = 'Centre médical de Paleto Bay',
        respawnPoint = vector4(-247.8, 6331.2, 32.4, 225.0),
        blip = { enabled = true, sprite = 61, color = 1, scale = 0.8 },
    },
}

Config.InteractionDistance = 2.2
Config.MarkerDrawDistance  = 18.0

-- ---------------------------------------------------------------------------
-- Véhicules de service (garage)
-- ---------------------------------------------------------------------------
Config.Vehicles = {
    { label = 'Ambulance',          model = 'ambulance', minGrade = 0 },
    { label = 'Fourgon médical',    model = 'speedo',    minGrade = 1 },
    { label = 'Hélicoptère médical',model = 'polmav',    minGrade = 2, helipad = true },
}
Config.PlatePrefix = 'NEOEMS'     -- plaque : NEOEMS + id joueur (max 8 car.)
Config.VehicleCooldown = 15       -- secondes entre deux sorties
-- Événement clés véhicule si tu utilises un système de clés (optionnel).
-- Exemples : 'vehiclekeys:client:SetOwner' (qb), laisse nil si aucun.
Config.VehicleKeysEvent = nil

-- ---------------------------------------------------------------------------
-- Tenues (vestiaire)
-- ---------------------------------------------------------------------------
-- Composants GTA : { composant, drawable, texture }
-- 3 = bras, 4 = jambes, 6 = chaussures, 8 = sous-vêtement, 9 = gilet,
-- 11 = haut. Ajuste selon tes vêtements streamés / EUP.
Config.Outfits = {
    civil = nil, -- nil = restaurer la tenue portée avant le vestiaire
    ems = {
        male = {
            { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 },
            { 8, 15, 0 }, { 9, 0, 0 }, { 11, 13, 3 },
        },
        female = {
            { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 },
            { 8, 15, 0 }, { 9, 0, 0 }, { 11, 13, 3 },
        },
    },
    medecin = {
        male = {
            { 3, 0, 0 }, { 4, 35, 0 }, { 6, 25, 0 },
            { 8, 15, 0 }, { 9, 0, 0 }, { 11, 13, 0 },
        },
        female = {
            { 3, 0, 0 }, { 4, 34, 0 }, { 6, 25, 0 },
            { 8, 15, 0 }, { 9, 0, 0 }, { 11, 13, 0 },
        },
    },
}

-- ---------------------------------------------------------------------------
-- Pharmacie / matériel
-- ---------------------------------------------------------------------------
-- Nécessite les items en base (voir sql/neocity-ems.sql).
-- Si un item n'existe pas, le serveur le signale proprement au lieu de planter.
Config.Pharmacy = {
    cooldown = 120, -- secondes entre deux retraits
    items = {
        { item = 'bandage',       label = 'Bandage',       amount = 5 },
        { item = 'medkit',        label = 'Kit médical',   amount = 2 },
        { item = 'defibrillator', label = 'Défibrillateur',amount = 1 },
    },
}

-- ---------------------------------------------------------------------------
-- Soins
-- ---------------------------------------------------------------------------
Config.Treatment = {
    maxDistance    = 3.0,
    healAmount     = 50,     -- points de vie rendus par un soin
    healDuration   = 4000,   -- ms d'animation
    healCooldown   = 10,
    reviveHealth   = 150,    -- vie après réanimation (max GTA = 200)
    reviveDuration = 8000,
    reviveCooldown = 30,
    -- Consommer un item par soin / réanimation (false par défaut pour que
    -- le script marche même sans les items en base).
    consumeItems   = false,
    healItem       = 'bandage',
    reviveItem     = 'medkit',
}

-- ---------------------------------------------------------------------------
-- Système de mort / respawn
-- ---------------------------------------------------------------------------
-- IMPORTANT : si tu as déjà esx_ambulancejob (ou un autre système de mort),
-- mets enabled = false, sinon les deux vont se battre.
Config.Death = {
    enabled = true,
    respawnTime = 300,          -- secondes avant de pouvoir respawn
    respawnTimeNoEMS = 60,      -- si aucun EMS en service, respawn plus vite
    callCooldown = 60,          -- entre deux appels depuis l'écran de mort
    respawnFee = 1000,           -- frais d'hôpital au respawn (0 = gratuit)
    -- Perte d'argent liquide à la mort au respawn (0 = rien)
    loseCashOnRespawn = 0,
}

-- ---------------------------------------------------------------------------
-- Appels d'urgence (/ems)
-- ---------------------------------------------------------------------------
Config.Calls = {
    command = 'ems',
    alias = 'appelmedic',
    acceptCommand = 'prendreappel',
    cooldown = 60,
    expireAfter = 300,
    maxMessageLength = 140,
    blipSprite = 153,
    blipColor = 1,
    waypointOnAccept = true,
}

-- ---------------------------------------------------------------------------
-- Facturation (avec acceptation du patient : Y = accepter, N = refuser)
-- ---------------------------------------------------------------------------
Config.Billing = {
    presetAmounts = { 500, 1000, 2500, 5000 }, -- prix élevés (choix Neocity)
    minAmount = 500,
    maxAmount = 5000,
    cooldown = 15,
    acceptTimeout = 30,        -- secondes pour que le patient réponde
    emsSharePercent = 30,      -- part du paramedic, reste -> société
    societyAccount = 'society_ambulance', -- esx_addonaccount (optionnel)
}

-- ---------------------------------------------------------------------------
-- Annonces + touches
-- ---------------------------------------------------------------------------
Config.Announce = { cooldown = 120, maxLength = 180 }

Config.Keys = {
    menu = 'F6',       -- menu EMS
    acceptCall = 'Y',  -- accepter un appel / une facture
    refuseBill = 'N',  -- refuser une facture
}

-- Messages de diagnostic dans la console (F8 + serveur).
-- Laisse true le temps de valider l'installation, puis false.
Config.Debug = true
