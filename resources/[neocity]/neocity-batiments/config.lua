-- =====================================================================
--  NEOCITY-BATIMENTS - Configuration
-- =====================================================================
--  Ce script NE CREE PAS de vrai interieur de batiment : un script Lua
--  seul ne peut pas fabriquer les murs d'un hopital ou d'un commissariat.
--  Il fait trois choses reelles :
--    1. Il charge les interieurs DEJA presents dans GTA V (IPL vanilla),
--       par exemple l'interieur de l'hopital Pillbox et celui du
--       commissariat de Mission Row.
--    2. Il pose des props de decor (lits, bureaux, chaises d'attente,
--       cones...) autour et dans ces batiments.
--    3. Il ajoute les blips des batiments sur la carte.
--  Pour un interieur sur mesure, il faut un MLO / pack mapping
--  (fichiers ymap/ytyp/ydr, faits avec CodeWalker) : voir le README.
--
--  ANTI-DOUBLON avec tes autres ressources Neocity :
--    - neocity-ems gere deja le service, le vestiaire, le garage EMS et
--      le blip hopital (sprite 61) : le blip EMS est donc DESACTIVE ici
--      par defaut, et aucun marqueur n'est pose sur ses points.
--    - neocity_jobspawns gere les garages et blips de garage (sprite 357,
--      visibles seulement par le metier concerne) : les blips ici sont
--      ceux des BATIMENTS, visibles par tout le monde, avec d'autres
--      icones. Aucun prop ne bloque les sorties de garage connues.
-- =====================================================================

Config = {}

-- Affiche des lignes de diagnostic dans le F8 (demarrage, IPL, props).
-- Passe a false quand tout marche.
Config.Debug = true

-- Permission ACE pour les commandes admin (/batimentcoords, /tpbatiment).
-- Dans server.cfg, par exemple :
--   add_ace group.admin neocity.batiments allow
Config.AcePermission = 'neocity.batiments'

-- ---------------------------------------------------------------------
-- IPL (interieurs vanilla de GTA V)
-- ---------------------------------------------------------------------
Config.Ipl = {
    enabled = true,
    -- Si bob74_ipl est installe, il charge deja ces interieurs :
    -- on saute alors nos RequestIpl pour eviter tout conflit.
    skipIfBob74 = true,
    -- RemoveIpl a l'arret de la ressource. Laisse false si un autre
    -- script (bob74_ipl, MLO...) utilise les memes IPL, sinon tu
    -- dechargerais son interieur en arretant cette ressource.
    removeOnStop = false,
}

-- ---------------------------------------------------------------------
-- Props de decor
-- ---------------------------------------------------------------------
Config.Props = {
    enabled = true,
    -- Distance (m) au centre du batiment a partir de laquelle les props
    -- apparaissent. Ils disparaissent a spawnDistance + despawnMargin.
    spawnDistance = 80.0,
    despawnMargin = 20.0,
    checkIntervalMs = 1000,
}

-- ---------------------------------------------------------------------
-- Blips batiments (visibles par tout le monde)
-- Sprites verifies : 60 police, 61 hopital, 942 caserne, 402 reparation.
-- ---------------------------------------------------------------------
Config.Blips = {
    enabled = true,
}

-- ---------------------------------------------------------------------
-- Points d'entree/sortie en teleportation (marqueur + touche E)
-- Desactives par defaut : l'hopital Pillbox et le commissariat de
-- Mission Row sont des interieurs vanilla ou l'on entre a pied une fois
-- l'IPL charge, la teleportation n'y est pas necessaire. Active-la
-- seulement si une porte te bloque, et ajuste les coords avec
-- /batimentcoords. Aucun faux interieur n'est simule.
-- ---------------------------------------------------------------------
Config.Teleports = {
    enabled = false,
    markerDistance = 15.0, -- distance d'affichage du marqueur
    interactDistance = 1.8, -- distance pour appuyer sur E
}

-- =====================================================================
--  LES BATIMENTS
--  Chaque batiment peut etre active/desactive independamment.
--  Les positions de props sont des positions DE DEPART prudentes,
--  decalees des garages/marqueurs connus : ajuste-les en jeu avec
--  /batimentcoords (place-toi a l'endroit voulu, tape la commande,
--  copie la ligne affichee dans le F8/chat ici).
--  Format d'un prop : { model = 'nom_du_modele', coords = vector3(x,y,z),
--                       heading = cap, ground = true/false }
--  ground = true pose le prop au sol automatiquement (exterieur).
--  Laisse ground absent/false pour les props d'interieur (z exact).
-- =====================================================================
Config.Buildings = {
    -- ---------------------------------------------------------------
    {
        key = 'ems',
        label = 'Hopital Pillbox (EMS)',
        enabled = true,
        -- Centre du batiment (interieur Pillbox : 307.168, -590.807, 43.280)
        center = vector3(307.17, -590.81, 43.28),
        -- Point public sur pour /tpbatiment : devant l'entree, decale du
        -- point de service neocity-ems (298.7, -584.5, 43.3).
        tpPoint = vector4(295.5, -581.5, 43.3, 160.0),
        blip = {
            -- DESACTIVE par defaut : neocity-ems affiche deja le blip
            -- hopital. Active-le seulement si tu retires celui de l'EMS.
            enabled = false,
            coords = vector3(307.17, -590.81, 43.28),
            sprite = 61, color = 1, scale = 0.9,
            name = 'Hopital Pillbox',
        },
        ipls = {
            -- Interieur vanilla de l'hopital Pillbox (rc12b_default,
            -- le meme que charge bob74_ipl dans son module Pillbox).
            { name = 'rc12b_default', enabled = true },
        },
        teleport = {
            enter = vector4(298.0, -583.0, 43.3, 70.0),   -- dehors
            exit = vector4(307.17, -590.81, 43.28, 250.0), -- dedans
        },
        props = {
            -- Salle d'attente / accueil (interieur, a ajuster)
            { model = 'prop_waiting_seat_01', coords = vector3(304.5, -587.5, 43.28), heading = 250.0 },
            { model = 'prop_waiting_seat_01', coords = vector3(304.5, -589.5, 43.28), heading = 250.0 },
            { model = 'prop_wait_bench_01',   coords = vector3(302.5, -593.5, 43.28), heading = 160.0 },
            { model = 'prop_desk_01',         coords = vector3(306.5, -585.8, 43.28), heading = 70.0 },
            { model = 'prop_off_chair_01',    coords = vector3(307.3, -585.0, 43.28), heading = 250.0 },
            { model = 'prop_printer_01',      coords = vector3(308.5, -585.5, 43.28), heading = 250.0 },
            { model = 'prop_cabinet_02b',     coords = vector3(309.5, -586.5, 43.28), heading = 250.0 },
            { model = 'prop_watercooler',     coords = vector3(303.0, -586.0, 43.28), heading = 70.0 },
            { model = 'prop_pot_01',          coords = vector3(301.8, -588.0, 43.28), heading = 0.0 },
            { model = 'prop_vend_soda_01',    coords = vector3(310.5, -593.0, 43.28), heading = 160.0 },
            { model = 'prop_vend_snak_01',    coords = vector3(311.8, -593.4, 43.28), heading = 160.0 },
            -- Zone de soins (lits + materiel)
            { model = 'v_med_bed1',           coords = vector3(313.0, -597.0, 43.28), heading = 180.0 },
            { model = 'v_med_bed1',           coords = vector3(315.5, -597.0, 43.28), heading = 180.0 },
            { model = 'prop_ld_health_pack',  coords = vector3(314.2, -596.2, 43.75), heading = 0.0 },
            { model = 'xm_prop_x17_bag_med_01a', coords = vector3(312.0, -595.5, 43.28), heading = 40.0 },
            -- Exterieur : zone ambulances, decalee de la sortie garage
            -- (292.0, -610.1) pour ne jamais bloquer les vehicules.
            { model = 'prop_roadcone02a',     coords = vector3(300.0, -613.0, 43.3), heading = 0.0, ground = true },
            { model = 'prop_roadcone02a',     coords = vector3(300.0, -605.0, 43.3), heading = 0.0, ground = true },
            { model = 'prop_barrier_work05',  coords = vector3(302.5, -609.0, 43.3), heading = 90.0, ground = true },
            { model = 'prop_bin_01a',         coords = vector3(296.5, -580.0, 43.3), heading = 0.0, ground = true },
            { model = 'prop_bench_01a',       coords = vector3(293.5, -579.5, 43.3), heading = 160.0, ground = true },
        },
    },
    -- ---------------------------------------------------------------
    {
        key = 'police',
        label = 'Commissariat Mission Row (Police)',
        enabled = true,
        center = vector3(442.43, -985.07, 29.89), -- interieur MRPD vanilla
        tpPoint = vector4(428.9, -981.0, 30.7, 90.0), -- devant l'entree
        blip = {
            enabled = true,
            coords = vector3(428.9, -984.5, 30.7),
            sprite = 60, color = 3, scale = 0.9,
            name = 'Commissariat - Mission Row',
        },
        ipls = {
            -- Interieur vanilla du commissariat de Mission Row.
            -- ATTENTION : si tu installes un MLO commissariat qui remplace
            -- cet interieur, desactive cette ligne (le MLO te dira quels
            -- IPL retirer, souvent justement v_policedept).
            { name = 'v_policedept', enabled = true },
        },
        teleport = {
            enter = vector4(428.9, -981.0, 30.7, 90.0),
            exit = vector4(442.43, -985.07, 29.89, 270.0),
        },
        props = {
            { model = 'prop_desk_01',        coords = vector3(437.0, -981.5, 30.69), heading = 90.0 },
            { model = 'prop_off_chair_01',   coords = vector3(437.8, -981.5, 30.69), heading = 270.0 },
            { model = 'prop_wait_bench_01',  coords = vector3(434.5, -979.5, 30.69), heading = 180.0 },
            { model = 'prop_cabinet_02b',    coords = vector3(439.0, -983.5, 30.69), heading = 90.0 },
            { model = 'prop_vend_coffe_01',  coords = vector3(433.5, -983.0, 30.69), heading = 90.0 },
            { model = 'prop_watercooler',    coords = vector3(433.5, -981.0, 30.69), heading = 90.0 },
            { model = 'prop_pot_01',         coords = vector3(431.5, -980.0, 30.69), heading = 0.0 },
            -- Exterieur, decale du garage police (454.6, -1017.4)
            { model = 'prop_roadcone02a',    coords = vector3(461.0, -1014.0, 28.4), heading = 0.0, ground = true },
            { model = 'prop_roadcone02a',    coords = vector3(461.0, -1020.0, 28.4), heading = 0.0, ground = true },
            { model = 'prop_barrier_work05', coords = vector3(463.5, -1017.0, 28.4), heading = 90.0, ground = true },
            { model = 'prop_bin_01a',        coords = vector3(427.0, -979.0, 30.7), heading = 0.0, ground = true },
        },
    },
    -- ---------------------------------------------------------------
    {
        key = 'pompiers',
        label = 'Caserne de pompiers',
        enabled = true,
        center = vector3(205.5, -1651.1, 29.8),
        tpPoint = vector4(200.0, -1648.0, 29.8, 230.0),
        blip = {
            enabled = true,
            coords = vector3(205.5, -1651.1, 29.8),
            sprite = 942, color = 1, scale = 0.9,
            name = 'Caserne de pompiers',
        },
        ipls = {
            -- Pas d'IPL vanilla connu pour cette caserne : aucun interieur
            -- n'est simule. Un interieur caserne demande un MLO.
        },
        teleport = nil, -- pas d'interieur reel : pas de teleportation
        props = {
            { model = 'prop_wait_bench_01',  coords = vector3(208.5, -1648.5, 29.8), heading = 230.0, ground = true },
            { model = 'prop_cabinet_02b',    coords = vector3(210.0, -1653.0, 29.8), heading = 50.0, ground = true },
            { model = 'prop_desk_01',        coords = vector3(203.0, -1654.5, 29.8), heading = 50.0, ground = true },
            { model = 'prop_off_chair_01',   coords = vector3(202.2, -1655.2, 29.8), heading = 230.0, ground = true },
            { model = 'prop_pallet_02a',     coords = vector3(212.0, -1646.0, 29.8), heading = 0.0, ground = true },
            -- Decales du garage pompiers (201.8, -1645.0)
            { model = 'prop_roadcone02a',    coords = vector3(196.0, -1641.0, 29.8), heading = 0.0, ground = true },
            { model = 'prop_roadcone02a',    coords = vector3(196.0, -1648.0, 29.8), heading = 0.0, ground = true },
            { model = 'prop_barrier_work05', coords = vector3(194.0, -1644.5, 29.8), heading = 90.0, ground = true },
            { model = 'prop_bin_01a',        coords = vector3(207.0, -1646.5, 29.8), heading = 0.0, ground = true },
        },
    },
    -- ---------------------------------------------------------------
    {
        key = 'mecano',
        label = 'Garage mecano',
        enabled = true,
        center = vector3(-205.6, -1310.7, 31.3),
        tpPoint = vector4(-200.0, -1307.0, 31.3, 270.0),
        blip = {
            enabled = true,
            coords = vector3(-205.6, -1310.7, 31.3),
            sprite = 402, color = 5, scale = 0.9,
            name = 'Garage mecano',
        },
        ipls = {
            -- Pas d'IPL vanilla retenu pour ce garage.
        },
        teleport = nil,
        props = {
            { model = 'prop_toolchest_01',   coords = vector3(-209.0, -1308.0, 31.3), heading = 90.0, ground = true },
            { model = 'prop_toolchest_01',   coords = vector3(-209.0, -1310.0, 31.3), heading = 90.0, ground = true },
            { model = 'prop_pallet_02a',     coords = vector3(-210.5, -1314.0, 31.3), heading = 20.0, ground = true },
            { model = 'prop_desk_01',        coords = vector3(-202.0, -1314.5, 31.3), heading = 270.0, ground = true },
            { model = 'prop_off_chair_01',   coords = vector3(-201.2, -1314.5, 31.3), heading = 90.0, ground = true },
            { model = 'prop_vend_soda_02',   coords = vector3(-200.5, -1312.5, 31.3), heading = 270.0, ground = true },
            -- Decales du garage mecano (-188.4, -1290.0)
            { model = 'prop_roadcone02a',    coords = vector3(-183.0, -1286.0, 31.3), heading = 0.0, ground = true },
            { model = 'prop_roadcone02a',    coords = vector3(-183.0, -1293.0, 31.3), heading = 0.0, ground = true },
            { model = 'prop_barrier_work05', coords = vector3(-180.5, -1289.5, 31.3), heading = 90.0, ground = true },
            { model = 'prop_bin_01a',        coords = vector3(-198.0, -1306.0, 31.3), heading = 0.0, ground = true },
        },
    },
    -- ---------------------------------------------------------------
    {
        -- Morgue / coroner : interieur vanilla reel, mais DESACTIVE par
        -- defaut (annexe EMS optionnelle). Mets enabled = true si tu
        -- veux l'ouvrir au RP (autopsies, identification...).
        key = 'morgue',
        label = 'Morgue (coroner)',
        enabled = false,
        center = vector3(249.72, -1368.73, 33.24), -- interieur v_coroner
        tpPoint = vector4(240.0, -1375.0, 33.7, 90.0),
        blip = {
            enabled = false,
            coords = vector3(249.72, -1368.73, 33.24),
            sprite = 61, color = 40, scale = 0.8,
            name = 'Morgue',
        },
        ipls = {
            -- Sequence connue : retirer la version "off", charger "on"
            -- + les props exterieurs (coronertrash).
            { name = 'Coroner_Int_off', enabled = true, action = 'remove' },
            { name = 'Coroner_Int_on', enabled = true },
            { name = 'coronertrash', enabled = true },
        },
        teleport = {
            enter = vector4(240.0, -1375.0, 33.7, 90.0),
            exit = vector4(249.72, -1368.73, 33.24, 270.0),
        },
        props = {
            { model = 'v_med_bed1',          coords = vector3(252.0, -1370.0, 33.24), heading = 180.0 },
            { model = 'v_med_bed1',          coords = vector3(254.5, -1370.0, 33.24), heading = 180.0 },
            { model = 'prop_cabinet_02b',    coords = vector3(246.0, -1371.0, 33.24), heading = 90.0 },
        },
    },
}

-- Alias acceptes par /tpbatiment
Config.Aliases = {
    ems = 'ems', ambulance = 'ems', hopital = 'ems', pillbox = 'ems',
    police = 'police', lspd = 'police', commissariat = 'police', mrpd = 'police',
    pompiers = 'pompiers', pompier = 'pompiers', firefighter = 'pompiers', caserne = 'pompiers',
    mecano = 'mecano', mechanic = 'mecano', garage = 'mecano',
    morgue = 'morgue', coroner = 'morgue',
}

-- Retrouve un batiment par sa cle ou un alias (utilise client + serveur)
function Config.GetBuilding(name)
    if type(name) ~= 'string' then return nil end
    local key = Config.Aliases[string.lower(name)] or string.lower(name)
    for _, building in ipairs(Config.Buildings) do
        if building.key == key then return building end
    end
    return nil
end
