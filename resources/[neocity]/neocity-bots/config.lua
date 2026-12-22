--[[
    Neocity Bots - Configuration
    Les bots (PNJ) de Neocity :
      - Hopital Pillbox : accueil (soins payants avec E), medecin,
        infirmiere qui patrouille dans le hall.
      - Commissariat Mission Row : accueil (deposer plainte avec E,
        cree un appel pour les policiers en service), garde a
        l'entree, policier en patrouille dehors.
      - Parkings : un voiturier a chaque parking (central, hopital,
        police). Le rangement lui-meme est gere par neocity-parkings :
        approche le voiturier et appuie sur E.
    Positions de depart : ajuste-les avec /botscoords en jeu.
    IMPORTANT : les positions des voituriers doivent rester les memes
    que "valet" dans neocity-parkings/config.lua.
]]

Config = {}

Config.SpawnDistance = 60.0
Config.DespawnDistance = 85.0
Config.NameDistance = 14.0
Config.InteractDistance = 2.5

-- Soins a l'accueil de l'hopital (bot)
Config.HospitalCare = {
    fee = 250,       -- prix des soins (0 = gratuit)
    cooldown = 120,  -- secondes entre deux soins
}

-- Plainte a l'accueil du commissariat (bot)
Config.Complaint = {
    cooldown = 120,
    message = 'Plainte déposée à l\'accueil du commissariat.',
}

Config.Bots = {
    -- ---------------------------------------------------------------
    -- HOPITAL PILLBOX
    {
        key = 'hopital_accueil',
        name = 'Accueil — Hôpital',
        model = 's_f_y_scrubs_01',
        coords = vector4(304.0, -586.0, 43.3, 250.0),
        scenario = 'WORLD_HUMAN_CLIPBOARD',
        interaction = 'soins',
        prompt = '[E] Se faire soigner',
    },
    {
        key = 'hopital_medecin',
        name = 'Dr Martin — Médecin',
        model = 's_m_m_doctor_01',
        coords = vector4(313.0, -594.0, 43.3, 180.0),
        scenario = 'WORLD_HUMAN_CLIPBOARD',
    },
    {
        key = 'hopital_infirmiere',
        name = 'Infirmière — Hôpital',
        model = 's_f_y_scrubs_01',
        coords = vector4(302.0, -590.0, 43.3, 90.0),
        patrol = {
            vector3(302.0, -590.0, 43.3),
            vector3(312.0, -592.0, 43.3),
            vector3(308.0, -586.0, 43.3),
        },
    },
    {
        key = 'hopital_ambulancier',
        name = 'Ambulancier — Hôpital',
        model = 's_m_m_paramedic_01',
        coords = vector4(296.0, -604.0, 43.3, 70.0),
        scenario = 'WORLD_HUMAN_STAND_MOBILE',
    },
    -- ---------------------------------------------------------------
    -- COMMISSARIAT MISSION ROW
    {
        key = 'police_accueil',
        name = 'Accueil — Commissariat',
        model = 's_f_y_cop_01',
        coords = vector4(437.0, -982.0, 30.7, 270.0),
        scenario = 'WORLD_HUMAN_CLIPBOARD',
        interaction = 'plainte',
        prompt = '[E] Déposer une plainte',
    },
    {
        key = 'police_garde',
        name = 'Officier — Entrée',
        model = 's_m_y_cop_01',
        coords = vector4(428.0, -980.0, 30.7, 180.0),
        scenario = 'WORLD_HUMAN_GUARD_STAND',
    },
    {
        key = 'police_patrouille',
        name = 'Officier — Patrouille',
        model = 's_m_y_cop_01',
        coords = vector4(425.0, -979.0, 30.7, 90.0),
        patrol = {
            vector3(425.0, -979.0, 30.7),
            vector3(435.0, -975.0, 30.7),
            vector3(430.0, -985.0, 30.7),
        },
    },
    -- ---------------------------------------------------------------
    -- VOITURIERS PARKINGS (positions = neocity-parkings/config.lua)
    {
        key = 'voiturier_central',
        name = 'Voiturier — Parking central',
        model = 's_m_y_valet_01',
        coords = vector4(215.0, -806.0, 30.7, 340.0),
        scenario = 'WORLD_HUMAN_STAND_MOBILE',
    },
    {
        key = 'voiturier_hopital',
        name = 'Voiturier — Parking hôpital',
        model = 's_m_y_valet_01',
        coords = vector4(289.0, -578.5, 43.3, 160.0),
        scenario = 'WORLD_HUMAN_STAND_MOBILE',
    },
    {
        key = 'voiturier_police',
        name = 'Voiturier — Parking police',
        model = 's_m_y_valet_01',
        coords = vector4(419.0, -986.0, 30.7, 90.0),
        scenario = 'WORLD_HUMAN_STAND_MOBILE',
    },
}

Config.Debug = true

function Config.GetBot(key)
    for _, bot in ipairs(Config.Bots) do
        if bot.key == key then return bot end
    end
    return nil
end
