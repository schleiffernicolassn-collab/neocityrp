fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'neocity_jobspawns'
author 'NeoCity'
description 'Spawns, garages, blips et /setgarage pour les métiers ESX Legacy (police, ambulance, pompiers, garagiste).'
version '3.1.1'

-- Dépendances déclarées : FiveM démarre es_extended et esx_menu_default
-- avant cette ressource, quel que soit l'ordre dans server.cfg.
dependencies {
    'es_extended',
    'esx_menu_default'
}

shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.lua'
