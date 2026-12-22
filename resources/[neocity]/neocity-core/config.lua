--[[
    Neocity Core - Configuration
    Base du serveur : bienvenue, aide, teleportations admin.
    Permission admin (server.cfg) :
      add_ace group.admin neocity.admin allow
]]

Config = {}

Config.ServerName = 'Neocity'
Config.WelcomeMessage = 'Bienvenue sur Neocity ! Tape /neocity pour voir les commandes.'
Config.AcePermission = 'neocity.admin'

-- Lieux pour /tpneocity <lieu> (admin)
Config.Places = {
    hopital = vector4(295.5, -581.5, 43.3, 160.0),
    police = vector4(428.9, -981.0, 30.7, 90.0),
    parking = vector4(215.0, -806.0, 30.7, 340.0),
    pompiers = vector4(200.0, -1648.0, 29.8, 230.0),
    mecano = vector4(-200.0, -1307.0, 31.3, 270.0),
}

Config.HelpLines = {
    '/ems <message> — appeler les EMS',
    '/police <message> — appeler la police',
    'F6 — menu de ton métier (EMS ou police, en service)',
    'Parking central / hôpital / police — parle au voiturier (E) pour ranger ton véhicule',
    'Hôpital — bot accueil pour te faire soigner (E)',
    'Commissariat — bot accueil pour déposer plainte (E)',
    '/spawnmetier — aller au point de spawn de ton métier',
}
